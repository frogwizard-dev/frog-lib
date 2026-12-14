-- FrogLib CVar: game settings several addons want changed, in layers, with yours put back once none
-- wants a change (FrogFish's interact key settings while a pole is on, more on top while the line's
-- out). The highest layer wanting a setting wins. Your own setting stays in each addon's saved
-- variables until it's back, so it comes back even after a crash or a reload in a fight.

local CVar = FrogLib:Module("CVar", 3) -- 2: the combat waiter listens only while something waits; 3: no needless
-- writes and none in a fight (a reload's logout and load too), ours again after a loading screen, the game's default
-- kept as yours under the gamepad interface, GetYours/SetYours
if not CVar then return end

CVar.wants = CVar.wants or {}       -- [owner] = { layer =, values = { [name] = value } }
CVar.original = CVar.original or {} -- [name] = the setting before any of ours: put back once none wants it
CVar.yours = CVar.yours or {}       -- [name] = yours where it isn't that (a temporary gamepad value): kept, and put
                                    -- back at logout
CVar.stores = CVar.stores or {}     -- [store] = true

local function Saved(name, value)
    for store in pairs(CVar.stores) do store[name] = value end
end

-- Numbers as numbers: the game hands back "15.000000" for 15, and every needless write fires CVAR_UPDATE, which
-- runs Blizzard's CVar callbacks under the writer's taint.
local function Same(now, value)
    value = tostring(value)
    return now == value or (tonumber(now) ~= nil and tonumber(now) == tonumber(value))
end

-- Under the gamepad interface the game lays temporary values over these (Blizzard_Gamepad/Core.lua,
-- SetupCVarsForInputMode). One read then is put back while you play (it's what the game wants for now), but kept as
-- yours, and written back at logout for good, it would outlast the gamepad interface: the game's default is instead.
local TEMPORARY = {}
for name in ([[
    SoftTargetEnemy SoftTargetFriend SoftTargetIconEnemy SoftTargetIconFriend SoftTargetWithLocked
    SoftTargetMatchLocked SoftTargetIconInteract SoftTargetNameplateEnemy SoftTargetNameplateInteract
    SoftTargetTooltipEnemy SoftTargetTooltipFriend SoftTargetInteract SoftTargetInteractRange SoftTargetIconGameObject
    SoftTargetEnemyArc SoftTargetFriendArc SoftTargetInteractArc SoftTargetForce SoftTargetNameplateSize
    TargetAutoEnemy TargetAutoFriend TargetEnemyAttacker TargetAutoLock
]]):gmatch("%S+") do TEMPORARY[name] = true end

-- Yours of a setting held now: kept in the stores, put back at logout.
local function Kept(name)
    local yours = CVar.yours[name]
    if yours ~= nil then return yours end
    return CVar.original[name]
end

local function Take(name, now)
    CVar.original[name] = now
    if TEMPORARY[name] and FrogLib.Util.GamepadUI() then
        local ok, default = pcall(C_CVar.GetCVarDefault, name)
        if ok and default ~= nil and not Same(now, default) then CVar.yours[name] = default end
    end
    Saved(name, Kept(name))
end

local function Release(name)
    CVar.original[name], CVar.yours[name] = nil, nil
    Saved(name, nil)
end

-- The value winning now, and its owner (nil: yours).
function CVar.Wanted(name)
    local winner, winnerLayer, winnerOwner
    for owner, want in pairs(CVar.wants) do
        local value = want.values[name]
        if value ~= nil and (not winnerLayer or want.layer > winnerLayer) then
            winner, winnerLayer, winnerOwner = value, want.layer, owner
        end
    end
    return winner, winnerOwner
end

local pending
local waiter

local function Apply()
    if InCombatLockdown() then
        -- Once the fight ends; the waiter listens only while something waits.
        if not waiter then
            waiter = CreateFrame("Frame")
            waiter:SetScript("OnEvent", function(self)
                self:UnregisterEvent("PLAYER_REGEN_ENABLED")
                if pending then
                    pending = nil
                    Apply()
                end
            end)
        end
        pending = true
        waiter:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    local names = {}
    for _, want in pairs(CVar.wants) do
        for name in pairs(want.values) do names[name] = true end
    end
    for name in pairs(CVar.original) do names[name] = true end
    for name in pairs(names) do
        local now = GetCVar(name)
        if now ~= nil then -- a setting this client hasn't got is left out
            local wanted = CVar.Wanted(name)
            if wanted ~= nil then
                if CVar.original[name] == nil then Take(name, now) end
                if not Same(now, wanted) then pcall(SetCVar, name, wanted) end
            elseif CVar.original[name] ~= nil then
                if not Same(now, CVar.original[name]) then pcall(SetCVar, name, CVar.original[name]) end
                Release(name)
            end
        end
    end
end

-- Once, when the addon's saved variables are loaded. store: a table in them, kept up to date with your own
-- settings. What a last session left changed (a crash, a reload in a fight) goes back once nothing wants it and
-- you're out of combat.
function CVar.Register(owner, store)
    local left = false
    for name, value in pairs(store) do
        if CVar.original[name] == nil then -- unless this session has it already
            local now = GetCVar(name)
            if now ~= nil and not Same(now, value) then
                CVar.original[name] = tostring(value)
                Saved(name, CVar.original[name])
                left = true
            end
        end
    end
    wipe(store)
    for name in pairs(CVar.original) do store[name] = Kept(name) end
    CVar.stores[store] = true
    if left then Apply() end
end

-- An owner's wanted settings ({ [cvar] = value }; owners are any strings, "FrogFish:fish"), replacing
-- its last; nil: none any more. Applied at once, or once combat ends.
function CVar.Want(owner, layer, values)
    if values and next(values) then
        CVar.wants[owner] = { layer = layer or 0, values = values }
    else
        CVar.wants[owner] = nil
    end
    Apply()
end

-- Your own value of a setting these layers hold now, or nil.
function CVar.GetYours(name)
    return Kept(name)
end

-- Another keeper's record of your own setting (Kit's, with FrogFish fishing beside it), for one these layers hold
-- now: put back after them in place of what they found set.
function CVar.SetYours(name, value)
    if CVar.original[name] == nil or value == nil then return end
    value = tostring(value)
    if CVar.original[name] == value and CVar.yours[name] == nil then return end
    CVar.original[name], CVar.yours[name] = value, nil
    Saved(name, value)
end

-- The game can put a setting back on its own (account settings arriving late, a loading screen resetting
-- SoftTargetIconGameObject, the gamepad interface laying its temporary values on or taking them off): while anything's
-- wanted, ours go back over it (unchanged ones aren't written).
CVar.events = CVar.events or CreateFrame("Frame")
CVar.events:RegisterEvent("PLAYER_ENTERING_WORLD")
CVar.events:RegisterEvent("VARIABLES_LOADED")
pcall(CVar.events.RegisterEvent, CVar.events, "INPUT_DEVICE_INTERFACE_TRANSITION")
CVar.events:SetScript("OnEvent", function(_, event)
    if not next(CVar.wants) then return end
    if event == "INPUT_DEVICE_INTERFACE_TRANSITION" then C_Timer.After(0.5, Apply) else Apply() end
end)

-- Logging out (a reload too): every setting back as yours, so nothing's left changed in the game's own files. One
-- that's back leaves the stores, so the next login has nothing to put back; in a fight (a reload) nothing is written
-- and the stores keep them all for the next load.
CVar.logout = CVar.logout or CreateFrame("Frame")
CVar.logout:RegisterEvent("PLAYER_LOGOUT")
CVar.logout:SetScript("OnEvent", function()
    if InCombatLockdown() then return end
    for name in pairs(CVar.original) do
        local value, now = Kept(name), GetCVar(name)
        if now ~= nil and not Same(now, value) then pcall(SetCVar, name, value) end
        if Same(GetCVar(name), value) then Saved(name, nil) end
    end
end)
