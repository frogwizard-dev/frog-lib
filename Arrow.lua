-- FrogLib Arrow: an arrow to follow (Media\Arrow.tga, 64x64): it turns to point at a place, green when it's ahead,
-- through yellow to red when it's behind you, with a line of text under it (how far) and a smaller one (what's there).
-- Drag it to move it (locked, with clickThrough, the mouse goes through it). Positions and facing the game keeps
-- secret (instances) hide it. Nothing is made until an addon calls Arrow.New, and it only ticks (about 30 times a
-- second) while it shows, doing nothing while you stand still. First FrogRoute's; LevelRoute's too.
--
--   local arrow = FrogLib.Arrow.New("MyArrow", {
--       point = function() return saved end,     -- { x, y }: its centre in UIParent pixels, or nil (above the centre)
--       save = function(point) saved = point end, -- where it was dragged to
--       locked = function() return false end,   -- true while it can't be dragged
--       clickThrough = true,                    -- locked, it takes no mouse at all (default: it still does)
--   })
--   arrow:SetTarget(north, west, instance, label) -- a place in UnitPosition's order; nil hides the arrow
--   arrow:SetText(function(yards) return text end) -- the line under it (default "123 yd")
--   arrow:Elsewhere(text)                         -- shown instead when the place is on another map
--   arrow.frame:Show()

local ADDON = ...
local Arrow = FrogLib:Module("Arrow", 3) -- 1 was the old shared arrow (gone in 1.11.0): an old copy still loaded
-- can't win; 3: idle while you stand still, clickThrough, the words drag it too
if not Arrow then return end

-- Its art is in whichever copy won: one inside an addon (Libs\FrogLib), or FrogLib on its own.
local TEXTURE = (ADDON == "FrogLib" and "Interface\\AddOns\\FrogLib\\"
    or ("Interface\\AddOns\\" .. ADDON .. "\\Libs\\FrogLib\\")) .. "Media\\Arrow"
local issecret = FrogLib.issecret

-- 0: straight ahead (green) .. pi: behind (red), through yellow.
local function Color(angle)
    local fraction = math.abs(angle) / math.pi
    if fraction < 0.5 then return fraction * 2, 1, 0.2 end
    return 1, 1 - (fraction - 0.5) * 2, 0.2
end

-- The player's position (north, west, instance), or nil where the game won't say.
local function Player()
    local north, west, _, instance = UnitPosition("player")
    if not north or issecret(north) then return end
    return north, west, instance
end

local function Facing()
    local facing = GetPlayerFacing()
    if facing and not issecret(facing) then return facing end
end

-- The angle to turn the arrow by (radians, counter-clockwise) for a place `north` and `west` of
-- you, facing `facing`.
local function Angle(north, west, facing)
    local angle = math.atan2(west, north) - facing
    return (angle + math.pi) % (2 * math.pi) - math.pi
end

local Methods = {}

local function Yards(distance) return string.format("%d yd", distance) end

-- What changes about 30 times a second is written only when it's different.
local function ShowTexture(arrow, shown)
    if arrow.textureShown == shown then return end
    arrow.textureShown = shown
    arrow.texture:SetShown(shown)
end

local function SetDistance(arrow, text)
    if arrow.lastText == text then return end
    arrow.lastText = text
    arrow.distance:SetText(text)
end

-- A place, in UnitPosition's order (north, west, and its instance); nil hides the arrow.
function Methods:SetTarget(north, west, instance, label)
    if north ~= self.north or west ~= self.west or instance ~= self.instance then
        self.north, self.west, self.instance = north, west, instance
        self.lastAngle, self.stale = nil, true
    end
    if self.labelText ~= label then
        self.labelText = label
        self.label:SetText(label or "")
    end
    local boxShown = north and true or false
    if self.boxShown ~= boxShown then
        self.boxShown = boxShown
        self.box:SetAlpha(boxShown and 1 or 0)
    end
    if not north then
        ShowTexture(self, false)
        SetDistance(self, "")
    end
end

-- Format(yards) -> the line under the arrow (default "123 yd").
function Methods:SetText(Format) self.Format = Format end

-- Shown instead of the arrow when the place is on another map.
function Methods:Elsewhere(text)
    self.elsewhere = text
    self.stale = true
end

function Methods:Place()
    local frame = self.frame
    if self.opts.clickThrough then frame:EnableMouse(not (self.opts.locked and self.opts.locked())) end
    frame:ClearAllPoints()
    local point = self.opts.point and self.opts.point()
    if point then
        -- Saved in UIParent's units; a point's offsets are in the frame's own, which its scale changes.
        local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
        frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", point[1] / scale, point[2] / scale)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 260)
    end
end

local function Update(arrow)
    if not arrow.north then return end
    local north, west, instance = Player()
    local facing = Facing()
    -- Where you were and which way you faced last time: the same, and nothing to do.
    local seen = arrow.seen
    if not arrow.stale and seen[1] == north and seen[2] == west and seen[3] == instance and seen[4] == facing then
        return
    end
    arrow.stale = false
    seen[1], seen[2], seen[3], seen[4] = north, west, instance, facing
    if not north or not facing then -- the game won't say: no arrow, and no guess at where it is either
        ShowTexture(arrow, false)
        SetDistance(arrow, "")
    elseif instance == arrow.instance then
        local ahead, across = arrow.north - north, arrow.west - west
        local angle = Angle(ahead, across, facing)
        ShowTexture(arrow, true)
        if angle ~= arrow.lastAngle then
            arrow.lastAngle = angle
            arrow.texture:SetRotation(angle)
            arrow.texture:SetVertexColor(Color(angle))
        end
        SetDistance(arrow, (arrow.Format or Yards)(math.sqrt(ahead * ahead + across * across)))
    else
        ShowTexture(arrow, false)
        SetDistance(arrow, arrow.elsewhere or "")
    end
end

-- Hidden till it's shown. opts.point() -> { x, y }: its saved centre in UIParent pixels, or nil (above
-- the centre); opts.save({ x, y }) where it was dragged to; opts.locked() -> true while it can't be dragged.
function Arrow.New(name, opts)
    opts = opts or {}
    local frame = CreateFrame("Frame", name, UIParent)
    frame:Hide()
    frame:SetSize(56, 56)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    local arrow = setmetatable({ frame = frame, opts = opts, textureShown = false, boxShown = false, seen = {},
        stale = true },
        { __index = Methods })
    frame:SetScript("OnDragStart", function()
        if not (opts.locked and opts.locked()) then frame:StartMoving() end
    end)
    frame:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local x, y = frame:GetCenter()
        if opts.save then opts.save({ x * scale, y * scale }) end
        frame:SetUserPlaced(false)
        arrow:Place()
    end)
    arrow.texture = frame:CreateTexture(nil, "ARTWORK")
    arrow.texture:SetTexture(TEXTURE)
    arrow.texture:SetAllPoints()
    arrow.texture:Hide()
    -- The words under it.
    arrow.box = CreateFrame("Frame", nil, frame)
    arrow.box:SetPoint("TOP", frame, "BOTTOM", 0, -2)
    arrow.box:SetSize(220, 30)
    arrow.distance = arrow.box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    arrow.distance:SetPoint("TOP")
    arrow.label = arrow.box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    arrow.label:SetPoint("TOP", arrow.distance, "BOTTOM", 0, -2)
    arrow.label:SetWidth(220)
    arrow.label:SetWordWrap(false)
    arrow.label:SetTextColor(0.75, 0.75, 0.78)
    arrow.box:SetAlpha(0)
    -- The words drag it too: with the arrow hidden ("on another continent") they're all there is to grab.
    frame:SetHitRectInsets(-82, -82, 0, -34)
    -- About 30 times a second while it shows, on a ticker, so nothing runs on the frames between.
    local ticker
    local function Tick() Update(arrow) end
    frame:SetScript("OnShow", function() ticker = ticker or C_Timer.NewTicker(0.03, Tick) end)
    frame:SetScript("OnHide", function()
        if ticker then ticker:Cancel() end
        ticker = nil
    end)
    arrow:Place()
    return arrow
end
