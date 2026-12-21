-- FrogLib MapPins: an addon's own pins on the world map, drawn the way EllesmereUI draws its map markers
-- (ForeverEssentials MapTravel): plain frames of ours on a layer frame of ours over the map's canvas, so they pan and
-- zoom with it, placed when a data provider of ours hears that the map has shown, changed map, zoomed or resized (the
-- map calls each provider sealed off from its own code). Never the map's own pins or pin pools: acquiring or
-- releasing one runs the map's code from ours, which marks its scroll container dirty under our taint, and Blizzard's
-- quest pins read that just before a call that's protected in combat. No hooks on the map, and nothing of Blizzard's
-- is written: the map's ID, the canvas's size and scale and its pin levels are only read. The map is never opened,
-- moved or super-tracked from here either (each taints it): Link makes a map pin link for chat, whose click is the
-- player's own, so the game's code opens the map.
--
--   local set = FrogLib.MapPins.New({
--       level = "PIN_FRAME_LEVEL_AREA_POI",    -- the map's pin level the set's layer sits at
--       kinds = {                              -- each kind of pin, its frames pooled apart
--           dot = {
--               Create = function(parent) return frame end, -- made on the layer; mouse scripts are its own
--               Setup = function(frame, data) end,          -- given each time it's placed (size, look)
--               screen = true,     -- the same size on screen at every zoom (else it zooms with the map)
--               pass = "RightButton", -- a button its clicks pass on to the map (set out of combat: protected)
--               raise = 1,         -- 1 (the default): at the level named; 0: one below it
--           },
--       },
--       Draw = function(set, mapID) set:Add("dot", x, y, data) end, -- the pins for that map (x, y 0-1)
--       OnShow = fn, OnHide = fn, OnMapChanged = fn(mapID),          -- optional: the map's own news, sealed off
--       pad = true,     -- optional: the soft cursor hovers these pins too (give them OnEnter/OnLeave in Create)
--   })
--   set:Enable(true)   -- the provider on the map (made the first time; waits for the map's addon if need be)
--   set:Refresh()      -- drawn again now, if the map is open
--   set:Enable(false)  -- off the map, with OnHide if it was open (not from inside one of its callbacks)
--
--   MapPins.Tip(pin, title, lines)  -- a pin's tooltip (lines: { text, ... }, colour codes welcome)
--   MapPins.HideTip(pin)            -- hidden, if it's that pin's
--
-- The tooltip is a frame of ours, never GameTooltip, as EllesmereUI's map pins do: the map's soft cursor shows its
-- own pins on GameTooltip, and Blizzard's tooltip code run from ours runs tainted. Like Ellesmere's, it isn't shown
-- in a fight in a raid, battleground or arena, where frame reads in tainted code come back secret.
--
-- The gamepad: Forever's gamepad UI moves a soft cursor of its own over the map, not the mouse, and only the map's
-- own pins hear it. The pins of sets made with pad = true get their OnEnter and OnLeave from it here instead: one
-- watcher for all such sets (so only one pin is ever hovered), the pin nearest the soft cursor within its own size,
-- looked for again only when the cursor, the canvas or the pins moved. Only read: the soft cursor's place and whether
-- it shows. The mouse hovers those pins through the watcher too (their scripts are moved aside as they're made), so
-- of pins that overlap, the one whose middle is nearest wins, where the game would give the top one.
--
-- OpenMap (another addon) draws its stitched world as frames on the same canvas, up to a level its API gives
-- (OpenMapAPI.ArtTopLevel): while its map shows, a set's layer sits above that, else at the level asked for. Only
-- OpenMap's API is read; the layer is our own frame.
--
-- A change of map comes as several of the map's calls in a row (its size, the map, its overlays refreshing all
-- providers): the pins are only drawn again when the map, the canvas's size or the addon's data (Refresh) changed,
-- and always the first time after the map opens. Nothing is drawn, and no map news passed on, while it's hidden.

local MapPins = FrogLib:Module("MapPins", 4) -- 2: the gamepad's soft cursor hovers pins (pad = true); Tip; 3: the
-- mouse hovers those pins through the same watcher, nearest middle first; 4: over OpenMap's stitched map
if not MapPins then return end

local Set = {}
Set.__index = Set

local unpassed = {} -- frames whose clicks are still to be passed on to the map, waiting for the end of combat
local passer

local function PassLater()
    if not passer then
        passer = CreateFrame("Frame")
        passer:SetScript("OnEvent", function(self)
            self:UnregisterAllEvents()
            for frame, button in pairs(unpassed) do frame:SetPassThroughButtons(button) end
            wipe(unpassed)
        end)
    end
    passer:RegisterEvent("PLAYER_REGEN_ENABLED")
end

-- The canvas's size and scale (the widget's own scale: nothing of the map's code runs).
local function Canvas(layer)
    local canvas = layer:GetParent()
    local width, height = canvas:GetSize()
    return canvas, width, height, math.max(0.01, canvas:GetScale())
end

local padPins = {} -- [pin] = its set, for the pins of sets the watcher hovers (pad = true)

-- The layer's level: the map's own for the set's pins, or above OpenMap's stitched art while that shows.
local function Lift(self)
    local level = self.baseLevel
    local api = OpenMapAPI
    if api and api.IsStitched and api.ArtTopLevel then
        local stitchedOk, stitched = pcall(api.IsStitched)
        local topOk, top = pcall(api.ArtTopLevel)
        if stitchedOk and stitched and topOk and type(top) == "number" and top + 2 > level then level = top + 2 end
    end
    if self.layer:GetFrameLevel() == level then return end
    self.layer:SetFrameLevel(level)
    for kind, pool in pairs(self.pools) do -- the pins drawn already, with it
        local raise = math.max(0, self.kinds[kind].raise or 1)
        for i = 1, pool.used do pool[i]:SetFrameLevel(level + raise) end
    end
end

local function Anchor(frame, canvas, width, height, scale)
    frame:ClearAllPoints()
    if frame.mapScreen then
        frame:SetScale(1 / scale)
        frame:SetPoint("CENTER", canvas, "TOPLEFT", frame.mapX * width * scale, -frame.mapY * height * scale)
    else
        frame:SetScale(1)
        frame:SetPoint("CENTER", canvas, "TOPLEFT", frame.mapX * width, -frame.mapY * height)
    end
end

-- A pin of `kind` at x, y (0-1) on the map shown, given `data` (its kind's Setup has it). Only from Draw.
function Set:Add(kind, x, y, data)
    local spec = self.kinds[kind]
    local pool = self.pools[kind]
    pool.used = pool.used + 1
    local frame = pool[pool.used]
    if not frame then
        frame = spec.Create(self.layer)
        frame.mapScreen = spec.screen and true or false
        if self.spec.pad and frame:GetScript("OnEnter") then
            -- Hovered by the watcher alone. The pin keeps its mouse motion, so what's under it isn't hovered.
            frame.padEnter, frame.padLeave = frame:GetScript("OnEnter"), frame:GetScript("OnLeave")
            frame:SetScript("OnEnter", nil)
            frame:SetScript("OnLeave", nil)
            padPins[frame] = self
        end
        if spec.pass then
            if InCombatLockdown() then
                unpassed[frame] = spec.pass
                PassLater()
            else
                frame:SetPassThroughButtons(spec.pass)
            end
        end
        pool[pool.used] = frame
    end
    frame.mapX, frame.mapY = x, y
    frame:SetFrameLevel(self.layer:GetFrameLevel() + math.max(0, spec.raise or 1)) -- (the layer's can change: Lift)
    if spec.Setup then spec.Setup(frame, data) end
    Anchor(frame, Canvas(self.layer))
    frame:Show()
    return frame
end

local padSets = {}      -- [set] = true: sets on the map that the soft cursor hovers (spec.pad)
local padPin, padOwner  -- the pin it's on, and that pin's set
local padWatcher        -- a frame of ours on the canvas: it only runs while the map is open
local padDirty = true   -- pins drawn, hidden or zoomed since the last look
local padLastX, padLastY, padLastLeft, padLastTop
local softX, softY, mouseX, mouseY
local softInUse = false

-- The gamepad's soft cursor's place (GetCursorPosition's units) while it's in use: the gamepad UI is on, it shows and
-- it moved more lately than the mouse; else nil. anyway: its place whenever it shows, for a rule of the caller's own.
function MapPins.SoftCursor(anyway)
    local cursor = SoftCursor
    local x, y
    if cursor and cursor:IsShown() and InputUtil and InputUtil.IsGamepadUIEnabled
        and InputUtil.IsGamepadUIEnabled() then
        x, y = cursor:GetCenter()
    end
    if not x then
        softX, softInUse = nil, false
        return nil
    end
    local scale = cursor:GetEffectiveScale()
    x, y = x * scale, y * scale
    local nowMouseX, nowMouseY = GetCursorPosition()
    if x ~= softX or y ~= softY then
        softInUse = true
    elseif nowMouseX ~= mouseX or nowMouseY ~= mouseY then
        softInUse = false
    end
    softX, softY, mouseX, mouseY = x, y, nowMouseX, nowMouseY
    if softInUse or anyway then return x, y end
end

-- The pin the watcher hovers is let go (its OnLeave).
local function PadLetGo()
    local pin = padPin
    if not pin then return end
    padPin, padOwner = nil, nil
    if pin.padLeave then pin.padLeave(pin) end
end

-- A set's pins are about to be hidden or given other data: let go of its one, and look again.
local function PadLeave(self)
    padDirty = true
    if padOwner == self then PadLetGo() end
end

local PAD_EVERY = 0.05
local PAD_SLACK = 6 -- pixels past a pin's edge that still count as on it

local padFocus -- with the mouse: the pin it's on (the top frame under it), when that's one of these pins

local function PadCheck()
    local cursorX, cursorY = MapPins.SoftCursor()
    local slack = PAD_SLACK
    if not cursorX then
        cursorX, cursorY = GetCursorPosition()
        slack = 0
    end
    -- The map pans under a still cursor: its canvas moving counts as the cursor moving. A window opening over the pin
    -- under a still mouse takes the mouse off it, as the game would.
    local canvas = padWatcher:GetParent()
    local left, top = canvas:GetLeft(), canvas:GetTop()
    local covered = padFocus and not padFocus:IsMouseMotionFocus()
    if not (padDirty or covered) and cursorX == padLastX and cursorY == padLastY and left == padLastLeft
        and top == padLastTop then
        return
    end
    padLastX, padLastY, padLastLeft, padLastTop, padDirty = cursorX, cursorY, left, top, false
    padFocus = nil
    local best, bestSet, bestDistance
    for set in pairs(padSets) do
        for _, pool in pairs(set.pools) do
            for i = 1, pool.used do
                local pin = pool[i]
                local x, y = pin:GetCenter()
                if x and pin.padEnter then
                    local scale = pin:GetEffectiveScale()
                    local half = math.max(pin:GetWidth(), pin:GetHeight()) * 0.5 * scale
                    local reach = half + slack * scale
                    local dx, dy = x * scale - cursorX, y * scale - cursorY
                    -- Asked only of the pins the mouse is inside (one or two): no table, unlike GetMouseFoci.
                    if slack == 0 and not padFocus and math.abs(dx) <= half and math.abs(dy) <= half
                        and pin:IsMouseMotionFocus() then
                        padFocus = pin
                    end
                    local distance = dx * dx + dy * dy
                    if distance <= reach * reach and (not bestDistance or distance < bestDistance) then
                        best, bestSet, bestDistance = pin, set, distance
                    end
                end
            end
        end
    end
    -- The mouse hovers only while it's on one of these pins (not on the bare map, a window over it or the map's own
    -- pins); then the nearest middle wins, or that pin if the mouse is in a corner of it, outside every pin's round.
    if slack == 0 then
        if not padFocus then
            best = nil
        elseif not best then
            best, bestSet = padFocus, padPins[padFocus]
        end
    end
    if best == padPin then return end
    PadLetGo()
    if best then
        padPin, padOwner = best, bestSet
        best.padEnter(best)
    end
end

local function PadTick(_, sinceLast)
    padWatcher.elapsed = padWatcher.elapsed + sinceLast
    if padWatcher.elapsed < PAD_EVERY then return end
    padWatcher.elapsed = 0
    PadCheck()
end

-- A set on or off the map: the watcher runs while any set the soft cursor hovers is on.
local function PadWatch(self, on)
    if on and self.spec.pad then
        padSets[self] = true
    else
        padSets[self] = nil
        PadLeave(self)
    end
    if not padWatcher then
        if not next(padSets) then return end
        padWatcher = CreateFrame("Frame", nil, self.layer:GetParent())
        padWatcher.elapsed = 0
        padWatcher:SetScript("OnHide", function()
            padLastX = nil
            PadLetGo()
        end)
    end
    padWatcher:SetScript("OnUpdate", next(padSets) and PadTick or nil)
end

------------------------------------------------------------------------------
-- A pin's tooltip (module 2)
------------------------------------------------------------------------------

local tip, tipOwner
local TIP_WIDTH = 280

local function Tip()
    if tip then return tip end
    tip = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    tip:SetFrameStrata("TOOLTIP")
    tip:SetClampedToScreen(true)
    tip:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 14,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    tip:SetBackdropColor(0.03, 0.03, 0.04, 0.92)
    tip:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    tip.title = tip:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    tip.title:SetPoint("TOPLEFT", 10, -9)
    tip.title:SetJustifyH("LEFT")
    tip.text = tip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tip.text:SetPoint("TOPLEFT", tip.title, "BOTTOMLEFT", 0, -5)
    tip.text:SetJustifyH("LEFT")
    tip.text:SetSpacing(2)
    tip:Hide()
    return tip
end

local function Fighting()
    if not InCombatLockdown() then return false end
    local _, kind = IsInInstance()
    return kind == "raid" or kind == "pvp" or kind == "arena"
end

function MapPins.Tip(pin, title, lines)
    if Fighting() then return end
    local frame = Tip()
    tipOwner = pin
    frame.title:SetWidth(0)
    frame.text:SetWidth(0)
    frame.title:SetText(title or "")
    local body = lines and #lines > 0 and table.concat(lines, "\n") or ""
    frame.text:SetText(body)
    frame.text:SetShown(body ~= "")
    frame:ClearAllPoints()
    frame:SetPoint("BOTTOMLEFT", pin, "TOPRIGHT", 4, 0)
    -- Shown before it's measured: a hidden frame's strings measure wrong (EllesmereUI found it; nothing draws
    -- before this returns). Measured unconstrained (the widest line), then wrapped at TIP_WIDTH.
    frame:Show()
    local bodyWidth = body ~= "" and frame.text:GetStringWidth() or 0
    local width = math.min(TIP_WIDTH, math.max(frame.title:GetStringWidth(), bodyWidth))
    frame.title:SetWidth(width)
    frame.text:SetWidth(width)
    local height = frame.title:GetStringHeight() + (body ~= "" and frame.text:GetStringHeight() + 5 or 0)
    frame:SetSize(width + 20, height + 18)
end

function MapPins.HideTip(pin)
    if tip and tipOwner == pin then
        tipOwner = nil
        tip:Hide()
    end
end

-- The map closing, the set going off or its pins drawn afresh: the pin of this set the mouse was on is let go (its
-- OnLeave), as a frame hiding under the mouse isn't always told. GameTooltip hid with its owner; ours doesn't.
local function LetGoOfTip(self)
    local pin = tipOwner
    if pin and self.layer and pin:GetParent() == self.layer then
        local Leave = pin.padLeave or pin:GetScript("OnLeave")
        if Leave then Leave(pin) end
        MapPins.HideTip(pin)
    end
end

-- Drawn again from scratch at the next chance (the map closed, or the pins were taken off).
local function Forget(self)
    self.drawnMap = nil
end

local function HideAll(self)
    PadLeave(self)
    LetGoOfTip(self)
    for _, pool in pairs(self.pools) do
        for i = 1, #pool do pool[i]:Hide() end
        pool.used = 0
    end
    Forget(self)
end

-- Every pin for the map shown, made again, unless nothing they're drawn from has changed since the last time.
local function Draw(self)
    local map = self.provider:GetMap()
    if not (map and map:IsShown()) then return end
    local mapID = map:GetMapID()
    local width, height = map:GetCanvas():GetSize()
    Lift(self) -- (each time: OpenMap's art is built over several frames after the map first opens)
    if mapID == self.drawnMap and width == self.drawnWidth and height == self.drawnHeight
        and self.drawnData == self.data then
        return
    end
    self.drawnMap, self.drawnWidth, self.drawnHeight, self.drawnData = mapID, width, height, self.data
    PadLeave(self)
    LetGoOfTip(self)
    for _, pool in pairs(self.pools) do pool.used = 0 end
    if mapID then
        local ok, err = pcall(self.spec.Draw, self, mapID)
        if not ok and geterrorhandler then geterrorhandler()(err) end
    end
    for _, pool in pairs(self.pools) do
        for i = pool.used + 1, #pool do pool[i]:Hide() end
    end
end

-- A zoom: the pins that keep their size on screen are scaled and placed again (the rest zoom with the canvas).
local function Rescale(self)
    padDirty = true
    local canvas, width, height, scale = Canvas(self.layer)
    for _, pool in pairs(self.pools) do
        for i = 1, pool.used do
            if pool[i].mapScreen then Anchor(pool[i], canvas, width, height, scale) end
        end
    end
end

local function Build(self)
    local map = WorldMapFrame
    if self.provider or not (map and map.AddDataProvider and map.GetCanvas and MapCanvasDataProviderMixin) then
        return self.provider ~= nil
    end
    local layer = CreateFrame("Frame", nil, map:GetCanvas())
    layer:SetAllPoints()
    -- One below the level the map gives that kind of its own pins (only read), so a pin's raise of 1 is that level.
    local ok, level = pcall(function() return map:GetPinFrameLevelsManager():GetValidFrameLevel(self.spec.level) end)
    self.baseLevel = (ok and type(level) == "number" and level or 2000) - 1
    layer:SetFrameLevel(self.baseLevel)
    self.layer = layer
    local spec, set = self.spec, self
    local provider = CreateFromMixins(MapCanvasDataProviderMixin)
    provider.RemoveAllData = function() HideAll(set) end
    provider.RefreshAllData = function() Draw(set) end
    provider.OnMapChanged = function()
        if spec.OnMapChanged and map:IsShown() then spec.OnMapChanged(map:GetMapID()) end
        Draw(set)
    end
    provider.OnCanvasScaleChanged = function() Rescale(set) end
    provider.OnCanvasSizeChanged = function() Draw(set) end
    -- OpenMap's map on or off while ours are drawn (its menu, or a map it doesn't stitch): the layer follows.
    local api = OpenMapAPI
    if api and api.RegisterCallback then
        pcall(api.RegisterCallback, set, "OpenMap_StitchedChanged", function() Lift(set) end)
    end
    provider.OnShow = function()
        Forget(set)
        if spec.OnShow then spec.OnShow() end
    end
    provider.OnHide = function()
        Forget(set)
        PadLeave(set)
        LetGoOfTip(set)
        if spec.OnHide then spec.OnHide() end
    end
    self.provider = provider
    return true
end

function Set:Enable(on)
    self.wanted = on and true or false
    if not on then
        if self.added then
            local open = WorldMapFrame:IsShown()
            WorldMapFrame:RemoveDataProvider(self.provider)
            self.added = false
            if open and self.spec.OnHide then self.spec.OnHide() end
        end
        if self.layer then
            PadWatch(self, false)
            HideAll(self)
        end
        return
    end
    if not Build(self) then
        -- The world map loads with the game on Forever; waited for only if it hasn't yet.
        if not self.waiter then
            local set = self
            self.waiter = CreateFrame("Frame")
            self.waiter:SetScript("OnEvent", function(frame, _, name)
                if name ~= "Blizzard_WorldMap" then return end
                frame:UnregisterAllEvents()
                if set.wanted then set:Enable(true) end
            end)
        end
        self.waiter:RegisterEvent("ADDON_LOADED")
        return
    end
    if not self.added then
        WorldMapFrame:AddDataProvider(self.provider)
        self.added = true
        PadWatch(self, true)
        if WorldMapFrame:IsShown() then
            if self.spec.OnShow then self.spec.OnShow() end
            Draw(self)
        end
    end
end

-- The addon's data changed: drawn again now if the map is open (else the next time it opens).
function Set:Refresh()
    self.data = (self.data or 0) + 1
    if self.added and WorldMapFrame:IsShown() then Draw(self) end
end

-- Whether the world map is open (and the set on it).
function Set:Shown()
    return self.added and WorldMapFrame:IsShown() or false
end

function MapPins.New(spec)
    local set = setmetatable({ spec = spec, kinds = spec.kinds, pools = {}, data = 0 }, Set)
    for kind in pairs(spec.kinds) do set.pools[kind] = { used = 0 } end
    return set
end

-- A map pin link for chat (x, y 0-1), as /way prints them, or nil where the game allows no waypoint. Clicked, the
-- game places its own waypoint pin there and opens the map on it: the player's click, so the game's code does it.
function MapPins.Link(mapID, x, y)
    if not (mapID and x and y) then return nil end
    if C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(mapID) then return nil end
    return string.format("|cffffff00|Hworldmap:%d:%d:%d|h[%s]|h|r", mapID, math.floor(x * 10000 + 0.5),
        math.floor(y * 10000 + 0.5), MAP_PIN_HYPERLINK or "Map Pin")
end
