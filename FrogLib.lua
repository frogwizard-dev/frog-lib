-- FrogLib: the code Frog Wizard's addons share. Each addon carries a copy in Libs\FrogLib (the
-- packager adds frog-lib's latest release; _tools\sync_froglib.py does it locally; never edit a
-- copy), and it also loads on its own as the FrogLib addon. With several loaded, the newest copy
-- of each part wins, so a newer part must stay compatible with the old.

local MINOR = 4 -- 2: PixelSnap (1 shipped in the first releases of the addons); 3: Pixel survives a 0 screen height;
-- 4: AuraHidden

local lib = _G.FrogLib
if lib and (lib.minor or 0) >= MINOR then return end
lib = lib or {}
_G.FrogLib = lib
lib.minor = MINOR
lib.modules = lib.modules or {}

-- A part's table to fill in, or nil when a copy of it as new (the same or a higher minor) has loaded.
function lib:Module(name, minor)
    local part = self.modules[name]
    if part and (part.minor or 0) >= minor then return nil end
    part = part or {}
    part.minor = minor
    self.modules[name] = part
    self[name] = part
    return part
end

-- Midnight hides some combat values from addons ("secret values"): they can be handed to the
-- game's widgets, but not compared or used in arithmetic.
lib.issecret = issecretvalue or function() return false end

-- The value, or nil when the game hides it.
function lib.Safe(value)
    if lib.issecret(value) then return nil end
    return value
end

-- Whether the game keeps a spell's aura from addons just now (in combat, in an instance): such an aura reads as
-- missing rather than as an error, so it's asked before an aura is looked up.
function lib.AuraHidden(spellID)
    local Ask = C_Secrets and C_Secrets.ShouldSpellAuraBeSecret
    if not Ask then return false end
    local ok, hidden = pcall(Ask, spellID)
    return ok and hidden == true
end

-- One screen pixel in the frame's units. Mid display change the screen can read 0 tall: the last real height stands.
local screenHeight = 768
function lib.Pixel(frame)
    local _, height = GetPhysicalScreenSize()
    if type(height) == "number" and height > 0 then screenHeight = height end
    return 768 / screenHeight / frame:GetEffectiveScale()
end

-- Keeps a texture exactly where it's put (no pixel snapping).
function lib.NoSnap(region)
    if region and region.SetSnapToPixelGrid then
        region:SetSnapToPixelGrid(false)
        region:SetTexelSnappingBias(0)
    end
end

-- Lays a region out on whole screen pixels, its texture unsnapped: crisp 1px borders sized in pixels.
function lib.PixelSnap(region)
    if region and region.SetRoundLayoutToNearestPixel then region:SetRoundLayoutToNearestPixel(true) end
    lib.NoSnap(region)
end

function lib.Loaded(addon)
    local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    return isLoaded ~= nil and isLoaded(addon) and true or false
end
