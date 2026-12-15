-- FrogLib Gauge: FFXIV gauges (XIVPlayer, XIVTarget, XIVExp, EnmityList, XIVParty) in three styles: "line", a
-- hair-thin bright line with a soft glow and a spark at the fill's end (the modern target bar), "framed", a capsule
-- in a gold rim with a dark track and a glossy fill (the classic HP/MP/TP bar), both with round ends, and "pale", the
-- party list's: a flat bar with square ends in a one-pixel light border over a dark track. Gauges keep their methods
-- in this part's tables, so a newer copy's apply.

local Gauge = FrogLib:Module("Gauge", 6) -- 2: incoming heals; 3: an unchanged colour isn't painted again;
-- 4: "pale" style, lost health draining (EnableLag); 5: an unchanged shield colour isn't painted again, caps
-- given their alpha, gradient colours made once; 6: SetHiddenColor
if not Gauge then return end

local WHITE = "Interface\\Buttons\\WHITE8X8"
local SPARK = "Interface\\CastingBar\\UI-CastingBar-Spark"
local DISC = "Interface\\CharacterFrame\\TempPortraitAlphaMask" -- a soft-edged white circle
local SMOOTH = Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.ExponentialEaseOut
local IMMEDIATE = Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.Immediate

local GOLD_TOP = { 0.92, 0.80, 0.50 }
local GOLD_BOTTOM = { 0.66, 0.51, 0.27 }
local PALE_EDGE = { 0.80, 0.85, 0.90, 0.95 } -- the party list's thin light border
-- The gradients' colours, made once rather than on every layout (a target change lays plates out).
local RIM_BOTTOM = CreateColor(GOLD_BOTTOM[1], GOLD_BOTTOM[2], GOLD_BOTTOM[3], 1)
local RIM_TOP = CreateColor(GOLD_TOP[1], GOLD_TOP[2], GOLD_TOP[3], 1)
local PALE_RIM = CreateColor(PALE_EDGE[1], PALE_EDGE[2], PALE_EDGE[3], PALE_EDGE[4])
local PALE_TRACK = { 0.03, 0.05, 0.09, 0.75 }
local RIM = 2 -- gold rim thickness in the framed style
-- Parts by key, so the loops over them make no new tables.
local RIM_PARTS = { "rim", "rimL", "rimR" }
local LINE_PARTS = { "glowTop", "glowBottom", "spark" }
local SHEENS = { "sheen", "sheenL", "sheenR" }
local CAPS = { "startCap", "endCap" }
local SHIELDS = { "ahead", "over" }
local ROUND_PARTS = { "startCap", "endCap", "trackCap", "trackCapL", "rimL", "rimR" } -- off in the pale style

Gauge.Methods = Gauge.Methods or {}
local Methods = Gauge.Methods
Gauge.Meta = Gauge.Meta or {}
Gauge.Meta.__index = Methods
-- The shield methods alone, for another addon's own bars (FrogTarget's): they need .bar, a
-- StatusBar, and AnchorAbsorb() again whenever its fill texture is replaced.
Gauge.Absorb = Gauge.Absorb or {}
local Absorb = Gauge.Absorb

local function Texture(bar, layer, sublevel, file)
    local texture = bar:CreateTexture(nil, layer, nil, sublevel)
    if not texture:SetTexture(file or WHITE) then texture:SetTexture(WHITE) end
    return texture
end

-- A round end: an ordinary texture cut to a circle by a mask, so it can carry the same bar
-- texture or gradient as the straight part it finishes.
local function Cap(bar, layer, sublevel)
    local cap = Texture(bar, layer, sublevel)
    local mask = bar:CreateMaskTexture()
    mask:SetTexture(DISC, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    cap:AddMaskTexture(mask)
    cap.mask = mask
    return cap
end

-- A round end on `point` of `region`, only its outer half drawn: an overlap with the straight part
-- would show as a darker circle once the gauge is faded, as each piece is blended on its own.
local function PlaceCap(cap, region, point, side, diameter)
    cap:ClearAllPoints()
    cap:SetSize(diameter / 2, diameter)
    cap:SetPoint(side == "left" and "RIGHT" or "LEFT", region, point)
    cap.mask:ClearAllPoints()
    cap.mask:SetSize(diameter, diameter)
    cap.mask:SetPoint("CENTER", region, point)
end

local function Glow(bar, fill, side)
    local glow = Texture(bar, "ARTWORK", 1)
    glow:SetBlendMode("ADD")
    if side == "TOP" then
        glow:SetPoint("BOTTOMLEFT", fill, "TOPLEFT")
        glow:SetPoint("BOTTOMRIGHT", fill, "TOPRIGHT")
    else
        glow:SetPoint("TOPLEFT", fill, "BOTTOMLEFT")
        glow:SetPoint("TOPRIGHT", fill, "BOTTOMRIGHT")
    end
    return glow
end

-- gauge.bar is the StatusBar to place.
function Gauge.New(parent)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetStatusBarTexture(WHITE)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    local gauge = setmetatable({ bar = bar, style = "line", h = 3 }, Gauge.Meta)

    -- Framed style: gold rim capsule (hidden in the line style).
    gauge.rim = Texture(bar, "BACKGROUND", -8)
    gauge.rimL = Cap(bar, "BACKGROUND", -8)
    gauge.rimR = Cap(bar, "BACKGROUND", -8)

    -- Track for the missing part.
    gauge.track = Texture(bar, "BACKGROUND", -4)
    gauge.trackCap = Cap(bar, "BACKGROUND", -4)
    gauge.trackCapL = Cap(bar, "BACKGROUND", -4)

    -- Round ends of the fill itself, drawn with the bar texture (see SetTexture); all ends are
    -- placed in Layout and Anchor, once the height is known.
    gauge.startCap = Cap(bar, "ARTWORK", 0)
    gauge.endCap = Cap(bar, "ARTWORK", 0)

    -- Line style: glow above and below, spark at the fill's end.
    local fill = bar:GetStatusBarTexture()
    gauge.glowTop = Glow(bar, fill, "TOP")
    gauge.glowBottom = Glow(bar, fill, "BOTTOM")
    gauge.spark = Texture(bar, "OVERLAY", 0, SPARK)
    gauge.spark:SetBlendMode("ADD")

    -- Framed style: glossy highlight along the top of the fill, carried round both ends by
    -- sharing each end's circular mask.
    local clear, shine = CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, 0.4)
    gauge.sheen = Texture(bar, "ARTWORK", 3)
    gauge.sheen:SetGradient("VERTICAL", clear, shine)
    gauge.sheenL = Texture(bar, "ARTWORK", 3)
    gauge.sheenL:SetGradient("VERTICAL", clear, shine)
    gauge.sheenL:SetPoint("TOPLEFT", gauge.startCap, "TOPLEFT")
    gauge.sheenL:SetPoint("TOPRIGHT", gauge.startCap, "TOPRIGHT")
    gauge.sheenL:AddMaskTexture(gauge.startCap.mask)
    gauge.sheenR = Texture(bar, "ARTWORK", 3)
    gauge.sheenR:SetGradient("VERTICAL", clear, shine)
    gauge.sheenR:AddMaskTexture(gauge.endCap.mask)

    gauge:Anchor()
    gauge:Layout()
    return gauge
end

-- Its colour painted again, changed or not: the style and height decide how it's drawn, and a new
-- fill texture may not carry the old one's.
local function Repaint(gauge)
    if gauge.hiding then
        gauge:SetHiddenColor(unpack(gauge.hiddenColor))
        return
    end
    if not gauge.color then return end
    gauge.repaint = true
    gauge:SetColor(unpack(gauge.color))
end

-- Everything that follows the fill's edge; the fill texture is replaced when the bar
-- texture changes, so this re-runs then.
function Methods:Anchor()
    local fill = self.bar:GetStatusBarTexture()
    self.glowTop:ClearAllPoints()
    self.glowBottom:ClearAllPoints()
    self.glowTop:SetPoint("BOTTOMLEFT", fill, "TOPLEFT")
    self.glowTop:SetPoint("BOTTOMRIGHT", fill, "TOPRIGHT")
    self.glowBottom:SetPoint("TOPLEFT", fill, "BOTTOMLEFT")
    self.glowBottom:SetPoint("TOPRIGHT", fill, "BOTTOMRIGHT")
    self.spark:ClearAllPoints()
    self.spark:SetPoint("CENTER", fill, "RIGHT")
    PlaceCap(self.endCap, fill, "RIGHT", "right", self.h)
    self.sheenR:ClearAllPoints()
    self.sheenR:SetPoint("TOPLEFT", self.endCap, "TOPLEFT")
    self.sheenR:SetPoint("TOPRIGHT", self.endCap, "TOPRIGHT")
    self.sheen:ClearAllPoints()
    self.sheen:SetPoint("TOPLEFT", fill, "TOPLEFT")
    self.sheen:SetPoint("TOPRIGHT", fill, "TOPRIGHT")
    if self.heal then self.heal:Anchor() end
    if self.absorb then self:AnchorAbsorb() end
    if self.lag then self:AnchorLag() end
end

function Methods:Layout()
    local height, framed = self.h, self.style ~= "line"
    local pale = self.style == "pale"
    self.bar:SetHeight(height)

    -- Dark border around the fill: 1px in the line style, 2px inside the gold rim.
    local pad = framed and 2 or 1
    self.track:ClearAllPoints()
    self.track:SetPoint("TOPLEFT", 0, pad)
    self.track:SetPoint("BOTTOMRIGHT", 0, -pad)
    if framed then
        self.track:SetVertexColor(0.07, 0.05, 0.03, 0.95)
    else
        self.track:SetVertexColor(0, 0, 0, 0.45)
    end
    self.trackCap:SetVertexColor(self.track:GetVertexColor())
    self.trackCapL:SetVertexColor(self.track:GetVertexColor())
    PlaceCap(self.trackCap, self.bar, "RIGHT", "right", height + pad * 2)
    PlaceCap(self.trackCapL, self.bar, "LEFT", "left", height + pad * 2)
    self.trackCapL:SetShown(framed)

    local outer = pad + RIM
    self.rim:ClearAllPoints()
    self.rim:SetPoint("TOPLEFT", 0, outer)
    self.rim:SetPoint("BOTTOMRIGHT", 0, -outer)
    -- The rim's ends are exactly as tall as its straight part, so the same gradient lines up.
    local bottom, top = RIM_BOTTOM, RIM_TOP
    self.rim:SetGradient("VERTICAL", bottom, top)
    PlaceCap(self.rimL, self.bar, "LEFT", "left", height + outer * 2)
    PlaceCap(self.rimR, self.bar, "RIGHT", "right", height + outer * 2)
    self.rimL:SetGradient("VERTICAL", bottom, top)
    self.rimR:SetGradient("VERTICAL", bottom, top)
    for _, key in ipairs(RIM_PARTS) do self[key]:SetShown(framed) end

    PlaceCap(self.startCap, self.bar, "LEFT", "left", height)
    PlaceCap(self.endCap, self.bar:GetStatusBarTexture(), "RIGHT", "right", height)
    self.endCap:SetShown(not pale)
    self.trackCap:Show()

    -- The glow suits a hair-thin line; capped so a thick bar in line style doesn't turn into
    -- a haze, and faded further the thicker the bar (see SetColor).
    local glow = math.min(4, math.max(2, height + 1))
    self.glowTop:SetHeight(glow)
    self.glowBottom:SetHeight(glow)
    self.glowAlpha = 0.45 * math.max(0.3, math.min(1, 3 / height))
    self.spark:SetSize(math.min(12, math.max(8, height * 2)), height + glow * 2)
    for _, key in ipairs(LINE_PARTS) do self[key]:SetShown(not framed) end

    local sheenHeight = math.max(1, math.floor(height * 0.45))
    for _, key in ipairs(SHEENS) do
        local sheen = self[key]
        sheen:SetHeight(sheenHeight)
        sheen:SetShown(framed and not pale)
    end
    if pale then self:LayoutPale() else self.startCap:Show() end

    Repaint(self)
end

-- The pale style: square ends (no caps), the dark track the bar's own size and a light border one screen pixel
-- round it.
function Methods:LayoutPale()
    local pixel = FrogLib.Pixel(self.bar)
    for _, key in ipairs(ROUND_PARTS) do self[key]:Hide() end
    self.track:ClearAllPoints()
    self.track:SetAllPoints(self.bar)
    self.track:SetVertexColor(PALE_TRACK[1], PALE_TRACK[2], PALE_TRACK[3], PALE_TRACK[4])
    self.rim:ClearAllPoints()
    self.rim:SetPoint("TOPLEFT", self.bar, "TOPLEFT", -pixel, pixel)
    self.rim:SetPoint("BOTTOMRIGHT", self.bar, "BOTTOMRIGHT", pixel, -pixel)
    self.rim:SetGradient("VERTICAL", PALE_RIM, PALE_RIM)
    self.rim:Show()
end

-- "line", "framed" or "pale".
function Methods:SetStyle(style)
    self.style = style
    self:Layout()
end

function Methods:SetHeight(height)
    self.h = height
    self:Layout()
end

-- The fill's round ends use a thin slice of the same texture, so a shaded or glossy bar
-- texture carries its vertical shading into the curve.
function Methods:SetTexture(path)
    self.texture = path
    self.bar:SetStatusBarTexture(path)
    if self.heal then self.heal:SetTexture(path) end
    for _, key in ipairs(CAPS) do
        local cap = self[key]
        if not cap:SetTexture(path) then cap:SetTexture(WHITE) end
        cap:SetTexCoord(0, 0.02, 0, 1)
    end
    self:Anchor()
    Repaint(self)
end

-- Line style draws the core lighter than the tint so it reads as a lit line, with the glow
-- carrying the colour; framed style uses the colour as-is under its sheen. Asked on every health
-- update, so the same colour again is left as it is.
function Methods:SetColor(r, g, b)
    local color = self.color
    if color and not self.repaint and not self.hiding and color[1] == r and color[2] == g and color[3] == b then return end
    self.repaint = nil
    if self.hiding then
        self.hiding = nil
        self.glowTop:SetAlpha(1)
        self.glowBottom:SetAlpha(1)
    end
    if color then
        color[1], color[2], color[3] = r, g, b
    else
        self.color = { r, g, b }
    end
    local coreR, coreG, coreB = r, g, b
    if self.style == "line" then
        coreR, coreG, coreB = r + (1 - r) * 0.35, g + (1 - g) * 0.35, b + (1 - b) * 0.35
    end
    self.bar:SetStatusBarColor(coreR, coreG, coreB)
    -- Alpha given too: with three arguments EllesmereUI measured the vertex alpha coming out wrong.
    self.startCap:SetVertexColor(coreR, coreG, coreB, 1)
    self.endCap:SetVertexColor(coreR, coreG, coreB, 1)
    -- Two colour objects per gauge, made once (SetGradient only reads them).
    local near, far = self.glowNear, self.glowFar
    if not near then
        near, far = CreateColor(r, g, b, 0), CreateColor(r, g, b, 0)
        self.glowNear, self.glowFar = near, far
    end
    near:SetRGBA(r, g, b, self.glowAlpha or 0.45)
    far:SetRGBA(r, g, b, 0)
    self.glowTop:SetGradient("VERTICAL", near, far)
    self.glowBottom:SetGradient("VERTICAL", far, near)
    self.spark:SetVertexColor(r + (1 - r) * 0.6, g + (1 - g) * 0.6, b + (1 - b) * 0.6, 0.9)
end

-- A colour the game hides (Color.Unit's for a hidden class: secret r, g, b): handed as it is to the fill, its ends and
-- the spark, as nothing may be worked out from it. So the line style's core isn't lightened, and the glow (a
-- gradient, which the game won't make from a hidden colour) is off until the next SetColor. Kept for a repaint.
function Methods:SetHiddenColor(r, g, b)
    local kept = self.hiddenColor
    if kept then
        kept[1], kept[2], kept[3] = r, g, b
    else
        self.hiddenColor = { r, g, b }
    end
    self.hiding = true
    self.bar:SetStatusBarColor(r, g, b)
    self.startCap:SetVertexColor(r, g, b, 1)
    self.endCap:SetVertexColor(r, g, b, 1)
    self.spark:SetVertexColor(r, g, b, 0.9)
    self.glowTop:SetAlpha(0)
    self.glowBottom:SetAlpha(0)
end

-- Values may be secret; StatusBar setters accept them directly. With the lag on, the fill moves at once and the lag
-- bar eases after it.
function Methods:SetValues(value, max, instant)
    self.bar:SetMinMaxValues(0, max)
    local lag = self.lag
    if lag then
        self.bar:SetValue(value, IMMEDIATE)
        lag.bar:SetMinMaxValues(0, max)
        lag.bar:SetValue(value, instant and IMMEDIATE or SMOOTH)
    else
        self.bar:SetValue(value, instant and IMMEDIATE or SMOOTH)
    end
end

------------------------------------------------------------------------------
-- Lost health draining (optional: EnableLag once): FFXIV's party list shows what a hit took as a red stretch past
-- the fill that drains away. A second bar eases to each new value while the fill jumps there, clipped to the
-- missing part, so only a loss shows (after a heal it's behind the fill). Values can be secret: nothing's added up.
------------------------------------------------------------------------------

function Methods:EnableLag(r, g, b)
    if self.lag then return end
    local bar = self.bar
    local clip = CreateFrame("Frame", nil, bar)
    clip:SetClipsChildren(true)
    clip:SetFrameLevel(bar:GetFrameLevel()) -- over the bar (its child), under incoming heals and shields
    local lagBar = CreateFrame("StatusBar", nil, clip)
    lagBar:SetStatusBarTexture(WHITE)
    lagBar:SetMinMaxValues(0, 1)
    lagBar:SetValue(0)
    lagBar:SetAllPoints(bar)
    self.lag = { clip = clip, bar = lagBar }
    self:AnchorLag()
    self:SetLagColor(r or 0.85, g or 0.2, b or 0.15)
end

-- Follows the fill's edge (re-run when the fill texture is replaced: Anchor).
function Methods:AnchorLag()
    local lag = self.lag
    if not lag then return end
    lag.clip:ClearAllPoints()
    lag.clip:SetPoint("TOPLEFT", self.bar:GetStatusBarTexture(), "TOPRIGHT")
    lag.clip:SetPoint("BOTTOMRIGHT", self.bar, "BOTTOMRIGHT")
end

function Methods:SetLagColor(r, g, b)
    if self.lag then self.lag.bar:SetStatusBarColor(r, g, b, 0.9) end
end

------------------------------------------------------------------------------
-- Absorb shields (optional: EnableAbsorb once, then SetAbsorb)
------------------------------------------------------------------------------

-- A shield fills the missing part from the fill's edge (or the incoming heals' end), and what doesn't
-- fit lies over the fill's right end. The amount can be secret, so it's split by clipping:
--   ahead: a bar starting at the fill's edge, clipped to the missing part -> min(shield, missing)
--   over:  a right-to-left bar across the gauge, clipped to the fill      -> max(0, shield - missing)
-- (With heals in the way, the part they push past the end only shows once they land.)
local SHIELD_STRIPES = "Interface\\RaidFrame\\Shield-Overlay" -- Blizzard's diagonal shield stripes

local function ShieldBar(parent)
    local shield = CreateFrame("StatusBar", nil, parent)
    shield:SetStatusBarTexture(WHITE)
    shield:SetMinMaxValues(0, 1)
    shield:SetValue(0)
    local stripes = shield:CreateTexture(nil, "ARTWORK", nil, 1)
    shield.hasStripes = stripes:SetTexture(SHIELD_STRIPES, "REPEAT", "REPEAT") and true or false
    stripes:SetHorizTile(true)
    stripes:SetVertTile(true)
    stripes:SetAllPoints(shield:GetStatusBarTexture())
    shield.stripes = stripes
    return shield
end

function Absorb:EnableAbsorb()
    if self.absorb then return end
    local bar = self.bar
    local shields = {}
    shields.missClip = CreateFrame("Frame", nil, bar)
    shields.missClip:SetClipsChildren(true)
    shields.ahead = ShieldBar(shields.missClip)
    shields.fillClip = CreateFrame("Frame", nil, bar)
    shields.fillClip:SetClipsChildren(true)
    shields.over = ShieldBar(shields.fillClip)
    shields.over:SetReverseFill(true)
    shields.over:SetAllPoints(bar)
    shields.missClip:SetFrameLevel(bar:GetFrameLevel() + 2)
    shields.fillClip:SetFrameLevel(bar:GetFrameLevel() + 2)
    -- The ahead bar is as long as the whole gauge, so a full-size shield can reach its end.
    bar:HookScript("OnSizeChanged", function(_, width) shields.ahead:SetWidth(width) end)
    shields.ahead:SetWidth(bar:GetWidth())
    self.absorb = shields
    self:AnchorAbsorb()
    self:SetAbsorbColor(1, 1, 1)
end

-- Follows the fill's edge; re-run when the fill texture is replaced (see Anchor).
function Absorb:AnchorAbsorb()
    local shields = self.absorb
    if not shields then return end
    local bar, fill = self.bar, self.bar:GetStatusBarTexture()
    local heal = self.heal
    local edge = (heal and heal.shown) and heal:End() or fill
    shields.missClip:ClearAllPoints()
    shields.missClip:SetPoint("TOPLEFT", fill, "TOPRIGHT")
    shields.missClip:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT")
    shields.ahead:ClearAllPoints()
    shields.ahead:SetPoint("TOPLEFT", edge, "TOPRIGHT")
    shields.ahead:SetPoint("BOTTOMLEFT", edge, "BOTTOMRIGHT")
    shields.fillClip:ClearAllPoints()
    shields.fillClip:SetPoint("TOPLEFT", bar, "TOPLEFT")
    shields.fillClip:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
end

-- Faint fill with bright stripes; a plainer, stronger fill if the stripe texture is missing.
function Absorb:SetAbsorbColor(r, g, b)
    local shields = self.absorb
    if not shields then return end
    -- Asked on every health update by some addons: the same colour again is left as it is.
    if shields.r == r and shields.g == g and shields.b == b then return end
    shields.r, shields.g, shields.b = r, g, b
    for _, key in ipairs(SHIELDS) do
        local shield = shields[key]
        shield:SetStatusBarColor(r, g, b, shield.hasStripes and 0.25 or 0.55)
        shield.stripes:SetVertexColor(r, g, b, 0.85)
    end
end

function Absorb:SetAbsorb(value, max)
    local shields = self.absorb
    if not shields then return end
    for _, key in ipairs(SHIELDS) do
        local shield = shields[key]
        shield:SetMinMaxValues(0, max)
        shield:SetValue(value)
    end
end

function Absorb:ShowAbsorb(shown)
    local shields = self.absorb
    if not shields then return end
    shields.missClip:SetShown(shown)
    shields.fillClip:SetShown(shown)
end

------------------------------------------------------------------------------
-- Incoming heals (optional: EnableHeal once, then UpdateHeal)
------------------------------------------------------------------------------

-- FrogLib.Predict's bars from the fill's edge, under any shield (which starts where they end):
-- your heals on their way, then everyone else's, in Blizzard's teal (its own frames' colour, yours
-- a touch stronger). They ease like the fill, so as a heal lands the fill grows into it.
local HEAL_COLOR = { 0.0, 0.659, 0.608 } -- Blizzard's HEAL_PREDICTION_COLOR
local HEAL_ALPHA = { mine = 0.8, others = 0.6 }

function Methods:EnableHeal()
    if self.heal then return end
    self.heal = FrogLib.Predict.New(self.bar, { parts = { "mine", "others" }, ease = true, level = 1 })
    if self.texture then self.heal:SetTexture(self.texture) end
    self:SetHealColor(unpack(HEAL_COLOR))
    if self.absorb then self:AnchorAbsorb() end
end

function Methods:UpdateHeal(unit, instant)
    if self.heal then self.heal:Update(unit, instant) end
end

function Methods:ShowHeal(shown)
    local heal = self.heal
    if not heal then return end
    shown = shown and true or false
    if heal.shown == shown then return end
    heal:SetShown(shown)
    if self.absorb then self:AnchorAbsorb() end
end

function Methods:SetHealColor(r, g, b)
    local heal = self.heal
    if not heal then return end
    for key, alpha in pairs(HEAL_ALPHA) do heal:SetColor(key, r, g, b, alpha) end
end

for name, method in pairs(Absorb) do Methods[name] = method end
