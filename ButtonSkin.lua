-- FrogLib ButtonSkin: FrogUI's button looks, for any button or icon frame with an `icon` texture
-- (action buttons, FrogUI's totem timers). look.style: "square", "cropped" (a wide icon: look.crop % of
-- the button's height off its top and bottom each, 10 when left out), "rounded" (the cooldown
-- manager's rounded mask and thin frame), "circle", "diamond", "hexagon", "shield" (masks of
-- FrogLib's own), or "classic" (below). The icon sits in a border (look.border pixels,
-- look.borderColor): the dark backing showing round it. look.zoom: the % of the icon's own edge
-- trimmed off each side (8 when left out). `look` is the addon's settings table, read live for the
-- border, zoom and crop; the style is set when a button is first dressed (a /reload changes it).
-- What's kept per button lives in this part's own table, never on Blizzard's (secure) buttons.

local ADDON = ...
local ButtonSkin = FrogLib:Module("ButtonSkin", 3) -- 2: state off the buttons, SetSlot/IsClassic; Blizzard's
-- flash, borders and highlights fitted to the icon; 3: cropped and the shapes, look.zoom and look.crop, Face
if not ButtonSkin then return end

local issecret = FrogLib.issecret
local max, min = math.max, math.min
local MASK = "UI-HUD-CoolDownManager-Mask"
local OVERLAY = "UI-HUD-CoolDownManager-IconOverlay"
local SWIPE = "Interface\\HUD\\UI-HUD-CoolDownManager-Icon-Swipe"
local COOLDOWNS = { "cooldown", "chargeCooldown", "lossOfControlCooldown" }
-- Blizzard's own effects on an action button, drawn at their atlas's size from the corner: the red
-- auto-attack flash, the equipped item's border, the new-action and proc highlights. Fitted to the icon.
local EFFECTS = { "Flash", "Border", "NewActionTexture", "SpellHighlightTexture" }
local OVER_ICON = { "GetHighlightTexture", "GetCheckedTexture", "GetPushedTexture" }
local FRAME_ART = { "SlotArt", "SlotBackground" }
-- Text Blizzard ties to the button's corners, which a cropped button's band takes instead.
local TEXT = { "HotKey", "Count", "Name" }
local ZOOM, CROP = 8, 10 -- look.zoom and look.crop when left out, in %

-- The masks of the shaped looks, by style: white, the shape in the alpha channel, as wide or as tall as their square
-- (Media\Shapes, from _tools\make_button_shapes.py). In whichever copy won: one inside an addon (Libs\FrogLib),
-- or FrogLib on its own.
local SHAPES_HOME = (ADDON == "FrogLib" and "Interface\\AddOns\\FrogLib\\"
    or ("Interface\\AddOns\\" .. ADDON .. "\\Libs\\FrogLib\\")) .. "Media\\Shapes\\"
ButtonSkin.SHAPES = {
    circle = SHAPES_HOME .. "Circle.tga", diamond = SHAPES_HOME .. "Diamond.tga",
    hexagon = SHAPES_HOME .. "Hexagon.tga", shield = SHAPES_HOME .. "Shield.tga",
}
local SHAPES = ButtonSkin.SHAPES
-- For the same inset a shape's sides come in less than its box's (a diamond's 1/sqrt(2) as far, a regular hexagon's
-- sqrt(3)/2, the shield's 0.9, as it's 0.9 of its square wide): its icon goes further in, so its border looks as
-- thick as a square's. Buffs in a shape use it too.
ButtonSkin.INSET_SCALE = { diamond = 2 ^ 0.5, hexagon = 2 / 3 ^ 0.5, shield = 1 / 0.9 }
local INSET_SCALE = ButtonSkin.INSET_SCALE

-- [button] = { look, style, classic, cropped, mask, outer, overlay, back, ring, slot }
ButtonSkin.states = ButtonSkin.states or setmetatable({}, { __mode = "k" })
ButtonSkin.masked = ButtonSkin.masked or setmetatable({}, { __mode = "k" }) -- [region] = masked already
local states, masked = ButtonSkin.states, ButtonSkin.masked

-- The border's inset (the shape's), how far the face's band sits in from the top and bottom (a cropped
-- button's, else 0), and how tall the icon inside the border is for its width (for its crop).
local function Measure(button, state)
    local look = state.look
    local inset = (look.border or 0) * (INSET_SCALE[state.style] or 1)
    if not state.cropped then return inset, 0, 1 end
    local width, height = button:GetSize()
    if not (width and height) or issecret(width) or issecret(height) or width - 2 * inset < 1 then
        return inset, 0, 1
    end
    -- At least a pixel of icon, whatever the crop and border.
    local band = max(0, min(height * (look.crop or CROP) / 100, (height - 2 * inset - 1) / 2))
    return inset, band, (height - 2 * band - 2 * inset) / (width - 2 * inset)
end

-- Inside the border, on the face.
local function Fit(region, button, inset, band)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", button, "TOPLEFT", inset, -(inset + band))
    region:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -inset, inset + band)
end

-- The masks, once per region: the icon's (inside the border) for the icon and its highlights, or
-- `mask` (the backing's, the whole face).
local function Mask(region, button, mask)
    mask = mask or states[button].mask
    if not (mask and region and region.AddMaskTexture) or masked[region] then return end
    masked[region] = true
    pcall(region.AddMaskTexture, region, mask)
end

-- The overlay frame is sized from the button (Edit Mode's icon size changes it); it reaches a
-- little past the icon, 9 and 8 of a 50px icon.
local function FitOverlay(button)
    local state = states[button]
    local overlay = state and state.overlay
    if not overlay then return end
    local width, height = button:GetSize()
    overlay:ClearAllPoints()
    overlay:SetPoint("TOPLEFT", button, "TOPLEFT", -width * 9 / 50, height * 8 / 50)
    overlay:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", width * 9 / 50, -height * 8 / 50)
end

-- How far a dressed button's face sits in from its top and its bottom, in its own units: a cropped button's band,
-- else 0 (FrogUI's and Kit's wells fit it).
function ButtonSkin.Band(button)
    local state = states[button]
    if not (state and state.look and state.cropped) then return 0 end
    local _, band = Measure(button, state)
    return band
end

-- Whether the button wears the Classic look.
function ButtonSkin.IsClassic(button)
    local state = states[button]
    return state ~= nil and state.classic == true
end

-- The region a dressed button's look fills (its backing): the whole button, or a cropped one's band. Text that
-- belongs on the icon can be anchored to it. nil for the Classic look or a button not dressed.
function ButtonSkin.Face(button)
    local state = states[button]
    if not (state and state.look) or state.classic then return nil end
    return state.back
end

-- The icon's size inside the Classic slot (FrogUI's wells: 36/42 of the step to the next button, as Classic's 36px
-- icons sat 42 apart); nil: the whole button. Returns whether it changed.
function ButtonSkin.SetSlot(button, size)
    local state = states[button]
    if not state then
        state = {}
        states[button] = state
    end
    if state.slot == size then return false end
    state.slot = size
    return true
end

function ButtonSkin.Slot(button)
    local state = states[button]
    return state and state.slot or nil
end

------------------------------------------------------------------------------
-- The Classic look: the 1.x slot ring (UI-Quickslot2, half strength) over the icon, the open socket faint behind,
-- and the old pressed, highlight and checked art, as Classic Era draws them. Sized from the button.
------------------------------------------------------------------------------

local QUICKSLOT, QUICKSLOT_EMPTY = "Interface\\Buttons\\UI-Quickslot2", "Interface\\Buttons\\UI-Quickslot"
local RING_CROP = { 0.1875, 0.796875 }

local function Slot(button)
    return ButtonSkin.Slot(button) or button:GetWidth()
end

local function SlotArt(region, button, file, size, alpha, crop, layer, sub)
    if not region then return end
    local width = Slot(button)
    region:SetTexture(file)
    local low, high = crop and crop[1] or 0, crop and crop[2] or 1
    region:SetTexCoord(low, high, low, high)
    region:ClearAllPoints()
    region:SetPoint("CENTER", button, "CENTER", 0, 0)
    region:SetSize(width * size, width * size)
    region:SetVertexColor(1, 1, 1)
    region:SetAlpha(alpha)
    region:SetDrawLayer(layer, sub)
end

function ButtonSkin.ClassicRestyle(button)
    local state = states[button]
    if not state then return end
    for _, key in ipairs(FRAME_ART) do
        if button[key] then button[key]:SetAlpha(0) end
    end
    local icon, width = button.icon, Slot(button)
    icon:ClearAllPoints()
    icon:SetPoint("CENTER", button, "CENTER", 0, 0)
    icon:SetSize(width, width)
    local ring = state.ring or (button.GetNormalTexture and button:GetNormalTexture())
    SlotArt(ring, button, QUICKSLOT, 40 / 36, 0.5, RING_CROP, "OVERLAY", 0)
    SlotArt(state.back, button, QUICKSLOT_EMPTY, 66 / 36, 0.4, nil, "BACKGROUND", -1)
    local pushed = button.GetPushedTexture and button:GetPushedTexture()
    if pushed then
        pushed:SetTexture("Interface\\Buttons\\UI-Quickslot-Depress")
        pushed:SetTexCoord(0, 1, 0, 1)
    end
    -- Everything else over the icon, at its size.
    for _, get in ipairs(OVER_ICON) do
        local region = button[get] and button[get](button)
        if region then
            region:ClearAllPoints()
            region:SetAllPoints(icon)
        end
    end
    for _, key in ipairs(COOLDOWNS) do
        if button[key] then
            button[key]:ClearAllPoints()
            button[key]:SetAllPoints(icon)
        end
    end
    for _, key in ipairs(EFFECTS) do
        local region = button[key]
        if region then
            region:ClearAllPoints()
            region:SetAllPoints(icon)
        end
    end
end

local function ClassicSkin(button, state)
    local icon = button.icon
    if button.IconMask then pcall(icon.RemoveMaskTexture, icon, button.IconMask) end
    icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
    state.back = button:CreateTexture(nil, "BACKGROUND", nil, -1)
    -- A plain frame has no normal texture to carry the ring.
    if not (button.GetNormalTexture and button:GetNormalTexture()) then
        state.ring = button:CreateTexture(nil, "OVERLAY")
    end
    if button.SetHighlightTexture then
        button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    end
    local checked = button.GetCheckedTexture and button:GetCheckedTexture()
    if checked then
        checked:SetTexture("Interface\\Buttons\\CheckButtonHilight")
        checked:SetBlendMode("ADD")
        checked:SetTexCoord(0, 1, 0, 1)
    end
    ButtonSkin.ClassicRestyle(button)
    if button.UpdateButtonArt then hooksecurefunc(button, "UpdateButtonArt", ButtonSkin.ClassicRestyle) end
    -- Edit Mode's icon size: the slot art follows.
    button:HookScript("OnSizeChanged", ButtonSkin.ClassicRestyle)
end

------------------------------------------------------------------------------
-- The other looks
------------------------------------------------------------------------------

-- Blizzard's effects inside the border, cut to the shape by the icon's mask.
local function FitEffects(button, inset, band)
    for _, key in ipairs(EFFECTS) do
        local region = button[key]
        if region then
            Fit(region, button, inset, band)
            Mask(region, button)
        end
    end
end

-- The parts Blizzard puts back whenever it redraws a button (UpdateButtonArt): its frame art
-- and its pushed texture.
local function Restyle(button)
    for _, key in ipairs(FRAME_ART) do
        if button[key] then button[key]:SetAlpha(0) end
    end
    local normal = button.GetNormalTexture and button:GetNormalTexture()
    if normal then normal:SetAlpha(0) end
    local pushed = button.GetPushedTexture and button:GetPushedTexture()
    if pushed then
        pushed:SetColorTexture(1, 1, 1, 0.25)
        Fit(pushed, button, Measure(button, states[button]))
        Mask(pushed, button)
    end
end

-- The icon's own art trimmed by the zoom, and a cropped icon's top and bottom so it keeps its proportions.
local function Crop(button, state, ratio)
    local zoom = (state.look.zoom or ZOOM) / 100
    local low, high = zoom, 1 - zoom
    if state.cropped then
        local half = min(0.5, (high - low) * ratio / 2) -- (a band taller than wide stretches the icon a little)
        button.icon:SetTexCoord(low, high, 0.5 - half, 0.5 + half)
    else
        button.icon:SetTexCoord(low, high, low, high)
    end
end

-- A cropped button's text on its band: whatever of the key, count and macro name Blizzard tied to the button itself
-- keeps its points and offsets, on the band instead. Blizzard ties the key to the button again whenever the bindings
-- change (UpdateHotkeys), so this runs after that too.
local points = {} -- one text's points while they're moved (reused)
local function TextOnBand(button)
    local back = states[button].back
    for _, key in ipairs(TEXT) do
        local text = button[key]
        local count = text and text.GetNumPoints and text:GetNumPoints() or 0
        local moved = false
        for i = 1, count do
            local point, relativeTo, relativePoint, x, y = text:GetPoint(i)
            if relativeTo == button then moved = true end
            local base = (i - 1) * 5
            points[base + 1], points[base + 2], points[base + 3], points[base + 4], points[base + 5] =
                point, relativeTo == button and back or relativeTo, relativePoint, x, y
        end
        if moved then
            text:ClearAllPoints()
            for i = 1, count do
                local base = (i - 1) * 5
                text:SetPoint(points[base + 1], points[base + 2], points[base + 3], points[base + 4], points[base + 5])
            end
        end
    end
end

-- A cropped button's proc glow, which Blizzard makes at its first proc, 1.4 times the button each way (and never
-- sizes again): 1.4 times the band tall instead. Once, for every button (ShowAlert is the spell alert manager's).
local function FitAlert(_, button)
    local state = states[button]
    local alert = state and state.cropped and button.SpellActivationAlert
    if not alert then return end
    local width, height = button:GetSize()
    if issecret(width) or issecret(height) then return end
    local _, band = Measure(button, state)
    alert:SetSize(width * 1.4, (height - 2 * band) * 1.4)
end

-- Dresses `button` in `look` (once; later calls do nothing).
function ButtonSkin.Skin(button, look)
    local state = states[button]
    if (state and state.look) or not button.icon then return end
    if not state then
        state = {}
        states[button] = state
    end
    state.look = look
    local style = look.style
    state.style = style
    if style == "classic" then
        state.classic = true
        ClassicSkin(button, state)
        return
    end
    local shape = SHAPES[style]
    state.cropped = style == "cropped"

    local icon = button.icon
    if button.IconMask then pcall(icon.RemoveMaskTexture, icon, button.IconMask) end

    -- Behind the icon, the face (the whole button, or a cropped one's band): the border round it, and the look of
    -- an empty slot.
    local back = button:CreateTexture(nil, "BACKGROUND", nil, -8)
    back:SetAllPoints(button)
    state.back = back

    if style == "rounded" or shape then
        local mask = button:CreateMaskTexture()
        local outer = button:CreateMaskTexture()
        if shape then
            mask:SetTexture(shape, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            outer:SetTexture(shape, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        else
            mask:SetAtlas(MASK)
            outer:SetAtlas(MASK)
        end
        mask:SetAllPoints(icon)
        outer:SetAllPoints(back)
        state.mask, state.outer = mask, outer
        Mask(icon, button)
        Mask(back, button, outer)
    end
    if style == "rounded" then
        local overlay = button:CreateTexture(nil, "OVERLAY", nil, -1)
        overlay:SetAtlas(OVERLAY)
        state.overlay = overlay
        FitOverlay(button)
        button:HookScript("OnSizeChanged", FitOverlay)
    end

    local highlight = button.GetHighlightTexture and button:GetHighlightTexture()
    if highlight then
        highlight:SetColorTexture(1, 1, 1, 0.15)
        Mask(highlight, button)
    end
    local checked = button.GetCheckedTexture and button:GetCheckedTexture()
    if checked then
        checked:SetColorTexture(1, 0.82, 0.3, 0.3)
        Mask(checked, button)
    end
    -- The swipe in the look's shape: the cooldown manager's rounded one, or the shape's own mask.
    local swipe = shape or (style == "rounded" and SWIPE)
    for _, key in ipairs(COOLDOWNS) do
        local cd = button[key]
        if cd and swipe and cd.SetSwipeTexture then pcall(cd.SetSwipeTexture, cd, swipe) end
        if cd and style == "circle" and cd.SetUseCircularEdge then pcall(cd.SetUseCircularEdge, cd, true) end
    end

    if state.cropped then
        -- The key and count's own frame over the button, and the text tied to the button itself, on the band.
        local overlay = button.TextOverlayContainer
        if overlay then
            overlay:ClearAllPoints()
            overlay:SetAllPoints(back)
        end
        TextOnBand(button)
        if button.UpdateHotkeys then hooksecurefunc(button, "UpdateHotkeys", TextOnBand) end
        local alerts = _G.ActionButtonSpellAlertManager
        if not ButtonSkin.alertsHooked and alerts and alerts.ShowAlert then
            ButtonSkin.alertsHooked = true
            hooksecurefunc(alerts, "ShowAlert", FitAlert)
        end
        -- The band is a share of the button's height. (Edit Mode's icon size scales an action button's container,
        -- not the button: this is for frames sized directly, such as Kit's totem timers.)
        button:HookScript("OnSizeChanged", ButtonSkin.Refit)
    end

    Restyle(button)
    if button.UpdateButtonArt then hooksecurefunc(button, "UpdateButtonArt", Restyle) end
    ButtonSkin.Refit(button)
end

-- The border's thickness and colour, the zoom and the crop, on a dressed button (live, from its look).
function ButtonSkin.Refit(button)
    local state = states[button]
    if not (state and state.look) or state.classic then return end
    local color = state.look.borderColor
    local back = state.back
    back:SetColorTexture(color.r, color.g, color.b, color.a or 0.9)
    local inset, band, ratio = Measure(button, state)
    if state.cropped then
        back:ClearAllPoints()
        back:SetPoint("TOPLEFT", button, "TOPLEFT", 0, -band)
        back:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 0, band)
    end
    Fit(button.icon, button, inset, band)
    Crop(button, state, ratio)
    for _, get in ipairs(OVER_ICON) do
        local region = button[get] and button[get](button)
        if region then Fit(region, button, inset, band) end
    end
    for _, key in ipairs(COOLDOWNS) do
        if button[key] then Fit(button[key], button, inset, band) end
    end
    FitEffects(button, inset, band)
end
