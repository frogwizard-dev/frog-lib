-- FrogLib Unit: what the unit frames and bars print about a unit, and their text templates' words
-- (FrogLib.Text) for it. Anything here may come back secret: it's only handed on (to a widget, or
-- SetFormattedText through the templates), never tested.

local Unit = FrogLib:Module("Unit", 8) -- 2: IsPlayer; secret checks first; 3: the pet's happiness and care; 4: opts.values;
-- 5: InRange, Status; 6: Level as the game's target frame (effective level, skull on corpses, colour only if attackable);
-- 7: DifficultyColor; 8: UsesHealth
if not Unit then return end

local issecret, Safe = FrogLib.issecret, FrogLib.Safe
local Text, Color = FrogLib.Text, FrogLib.Color

Unit.SKULL = "|TInterface\\TargetingFrame\\UI-TargetingFrame-Skull:0|t"
local NOT_SPECIFIED = 10 -- creature type id
local NONE, COLORED = {}, { color = true }

-- The name as the game's own frames show it (on Forever with the surname: GetUnitName's second
-- argument; UnitName gives only the first name), or nil.
function Unit.Name(unit)
    if GetUnitName then
        local ok, name = pcall(GetUnitName, unit, true)
        if ok and (issecret(name) or name ~= nil) then return name end
    end
    return (UnitName(unit))
end

-- The level as text ("60"), "??" when it's too high to show. opts.color: as the game's target frame
-- (TargetFrameMixin:CheckLevel): the effective level, a skull for a corpse or one too high, the colour for
-- how hard it is for you only on something you can attack, gold on everything else (your own level plain).
-- A secret level passes through as it is; a secret corpse or attackable reads as no.
local GOLD = { r = 1, g = 0.82, b = 0 }

-- Classic's own difficulty colours, for when the game's table or its helpers are missing.
local DIFFICULTY = {
    impossible = { r = 1, g = 0.1, b = 0.1 }, verydifficult = { r = 1, g = 0.5, b = 0.25 },
    difficult = { r = 1, g = 0.82, b = 0 }, standard = { r = 0.25, g = 0.75, b = 0.25 },
    trivial = { r = 0.5, g = 0.5, b = 0.5 },
}
local BY_ENUM = { [0] = "trivial", "standard", "difficult", "verydifficult", "impossible" } -- RelativeContentDifficulty

local function Colour(key)
    local own = QuestDifficultyColors and QuestDifficultyColors[key]
    return (type(own) == "table" and own.r and own) or DIFFICULTY[key]
end

-- The colour for how hard a unit (of the given level, or its own) is for you: red, orange, yellow, green or grey.
-- Asks the game first (as its target frame does), then works it out from the levels as Classic did.
function Unit.DifficultyColor(unit, level)
    local get = C_PlayerInfo and C_PlayerInfo.GetContentDifficultyCreatureForPlayer
    if get and unit then
        local ok, difficulty = pcall(get, unit)
        local key = ok and BY_ENUM[Safe(difficulty)]
        if key then return Colour(key) end
    end
    level = level or Safe(UnitEffectiveLevel and UnitEffectiveLevel(unit) or UnitLevel(unit))
    local mine = Safe(UnitEffectiveLevel and UnitEffectiveLevel("player") or UnitLevel("player"))
    if type(level) ~= "number" or type(mine) ~= "number" then return Colour("difficult") end
    if level <= 0 then return Colour("impossible") end
    local diff = level - mine
    if diff >= 5 then return Colour("impossible") end
    if diff >= 3 then return Colour("verydifficult") end
    if diff >= -4 then return Colour("difficult") end
    local range = UnitQuestTrivialLevelRange and Safe(UnitQuestTrivialLevelRange("player"))
    if type(range) ~= "number" then -- green down to one above Classic's grey level
        local grey = mine <= 5 and 0 or mine <= 39 and (mine - math.floor(mine / 10) - 5)
            or mine <= 59 and (mine - math.floor(mine / 5) - 1) or mine - 9
        range = mine - grey - 1
    end
    return Colour(-diff <= range and "standard" or "trivial")
end

function Unit.Level(unit, opts)
    local level = UnitEffectiveLevel and UnitEffectiveLevel(unit) or UnitLevel(unit)
    if issecret(level) then return level end
    local colored = opts and opts.color
    if colored and UnitIsUnit and Safe(UnitIsUnit(unit, "player")) then colored = false end
    if colored and Safe(UnitIsCorpse(unit)) then return Unit.SKULL end
    if type(level) ~= "number" or level <= 0 then return colored and Unit.SKULL or "??" end
    if not colored then return tostring(level) end
    local color = GOLD
    if Safe(UnitCanAttack("player", unit)) then
        color = Unit.DifficultyColor(unit, level)
    end
    return Color.Wrap(tostring(level), color.r, color.g, color.b)
end

-- Ours from the two numbers, when the game can't work it out (an older client).
local function Ratio(value, max)
    if issecret(value) or issecret(max) or type(value) ~= "number" or type(max) ~= "number" or max <= 0 then
        return 0
    end
    return value / max * 100
end

local function Scale()
    return CurveConstants and CurveConstants.ScaleTo100
end

-- 0 to 100.
function Unit.HealthPercent(unit)
    if UnitHealthPercent and Scale() then
        local ok, percent = pcall(UnitHealthPercent, unit, true, Scale())
        if ok and (issecret(percent) or percent ~= nil) then return percent end
    end
    return Ratio(UnitHealth(unit), UnitHealthMax(unit))
end

-- 0 to 100 (kind: which power, by number; the unit's own by default). "Unmodified" is false, as
-- UnitPower's own default: the power as it's shown (rage out of 100), like the value and max words.
function Unit.PowerPercent(unit, kind)
    if UnitPowerPercent and Scale() then
        local ok, percent = pcall(UnitPowerPercent, unit, kind, false, Scale())
        if ok and (issecret(percent) or percent ~= nil) then return percent end
    end
    return Ratio(UnitPower(unit, kind), UnitPowerMax(unit, kind))
end

-- Whether unit is you: true, false, or nil when the game hides it (and your GUIDs too).
function Unit.IsPlayer(unit)
    local same = UnitIsUnit(unit, "player")
    if not issecret(same) then return same and true or false end
    local unitGUID, playerGUID = UnitGUID(unit), UnitGUID("player")
    if issecret(unitGUID) or issecret(playerGUID) or unitGUID == nil then return nil end
    return unitGUID == playerGUID
end

-- Whether the unit is near enough to help: true, false, or a secret yes/no for SetAlphaFromBoolean. grouped: a group
-- member, by the game's group range check (unchecked, as you or someone elsewhere in the world, counts as near);
-- anyone else by the follow distance, out of combat only (CheckInteractDistance is blocked in combat).
function Unit.InRange(unit, grouped)
    if grouped and UnitInRange then
        local inRange, checked = UnitInRange(unit)
        if issecret(inRange) then return inRange end
        if issecret(checked) or checked then return inRange and true or false end
        return true
    end
    if CheckInteractDistance and not InCombatLockdown() then
        local ok, near = pcall(CheckInteractDistance, unit, 4)
        if ok and issecret(near) then return near end
        if ok and near ~= nil then return near and true or false end
    end
    return true
end

-- Why a unit has no health to show: "Offline", "Ghost" or "Dead" (the game's own words) and whether it's offline;
-- nil while it's alive and here.
function Unit.Status(unit)
    if Safe(UnitIsConnected(unit)) == false then return PLAYER_OFFLINE or "Offline", true end
    if Safe(UnitIsDeadOrGhost(unit)) then
        return Safe(UnitIsGhost(unit)) and (GHOST or "Ghost") or (DEAD or "Dead"), false
    end
    return nil
end

-- Forever has them in C_PetInfo (the old game had globals); either, whichever this client has.
local function PetCall(name, ...)
    local Call = (C_PetInfo and C_PetInfo[name]) or _G[name]
    if not Call then return nil end
    local ok, first, second, third = pcall(Call, ...)
    if not ok then return nil end
    return first, second, third
end

-- The game's face for each happiness.
Unit.HAPPINESS_ATLAS = { "UI-PetMad", "UI-PetNeutral", "UI-PetHappiness" }

-- Only for a hunter's pet: a warlock's has no happiness (and the game says "happy" for it).
local function HunterPet()
    if not HasPetUI then return UnitExists("pet") end
    local has, isHunterPet = HasPetUI()
    return has and isHunterPet and true or false
end

-- happiness (1 unhappy, 2 content, 3 happy), damage percentage, loyalty rate; nil without a hunter's pet.
function Unit.PetHappiness()
    if not HunterPet() then return nil end
    local happiness, damage, loyalty = PetCall("GetPetHappiness")
    happiness = Safe(happiness)
    if not Unit.HAPPINESS_ATLAS[happiness] then return nil end
    return happiness, Safe(damage), Safe(loyalty)
end

-- Its loyalty's name.
function Unit.PetLoyalty()
    if not HunterPet() then return nil end
    local name = Safe((PetCall("GetPetLoyalty")))
    if type(name) ~= "string" or name == "" then return nil end
    return name
end

-- Total training points, and used.
function Unit.PetTraining()
    if not HunterPet() then return nil end
    local total, used = PetCall("GetPetTrainingPoints")
    total, used = Safe(total), Safe(used)
    if type(total) ~= "number" or total <= 0 then return nil end
    return total, used or 0
end

-- A list of the foods it eats.
function Unit.PetFood()
    if not HunterPet() then return nil end
    local first, second, third = PetCall("GetPetFoodTypes")
    local list = type(first) == "table" and first or { first, second, third } -- C_PetInfo's is a table
    local foods = {}
    for _, food in ipairs(list) do
        if type(food) == "string" and food ~= "" then foods[#foods + 1] = food end
    end
    return #foods > 0 and foods or nil
end

-- "Mana", "Rage", "Energy"... as the game prints it: the global string named by the power's token,
-- or the token tidied up ("" when it can't tell).
function Unit.PowerTypeName(unit, kind)
    local token
    if not issecret(kind) and kind ~= nil then
        for name, value in pairs(Enum and Enum.PowerType or NONE) do
            if value == kind then token = name:gsub("(%l)(%u)", "%1_%2"):upper() end
        end
    end
    if not token then
        local _, unitToken = UnitPowerType(unit)
        if issecret(unitToken) or type(unitToken) ~= "string" then return "" end
        token = unitToken
    end
    local text = _G[token]
    if type(text) == "string" then return text end
    return (token:sub(1, 1) .. token:sub(2):lower():gsub("_", " "))
end

-- A player's class ("Paladin", in its colour if `colored`), anything else's creature type ("Beast");
-- "" for "Not specified" or when it can't be told. A secret one is shown as it is (uncoloured).
function Unit.ClassText(unit, colored)
    local player = UnitIsPlayer(unit)
    if issecret(player) then return "" end
    if player then
        local name, file = UnitClass(unit)
        if issecret(name) then return name end
        if type(name) ~= "string" then return "" end
        if colored then return Color.ClassText(name, file) end
        return name
    end
    local kind, id = UnitCreatureType(unit)
    if issecret(kind) then return kind end
    if type(kind) ~= "string" then return "" end
    if not issecret(id) and id == NOT_SPECIFIED then return "" end
    return kind
end

------------------------------------------------------------------------------
-- Template words: percent is the unit's health
------------------------------------------------------------------------------

Unit.WORDS = {
    name = "text", level = "text", class = "text", powertype = "text",
    value = "number", max = "number", percent = "percent",
    power = "number", powermax = "number", powerpercent = "percent",
}
local POWER_WORDS = { power = true, powermax = true, powerpercent = true, powertype = true }
local HEALTH_WORDS = { value = true, max = true, percent = true, level = true } -- (level: a skull once dead)
local AS_POWER = { value = "power", max = "powermax", percent = "powerpercent" }

-- Each word's value for a unit: looked up only when a template uses it, so a missing function only
-- blanks its word.
local GET = {
    name = function(unit) return Unit.Name(unit) end,
    level = function(unit, opts) return Unit.Level(unit, opts.levelColor and COLORED or nil) end,
    class = function(unit, opts) return Unit.ClassText(unit, opts.classColor) end,
    value = function(unit) return UnitHealth(unit) end,
    max = function(unit) return UnitHealthMax(unit) end,
    percent = function(unit) return Unit.HealthPercent(unit) end,
    power = function(unit, opts) return UnitPower(unit, opts.kind) end,
    powermax = function(unit, opts) return UnitPowerMax(unit, opts.kind) end,
    powerpercent = function(unit, opts) return Unit.PowerPercent(unit, opts.kind) end,
    powertype = function(unit, opts) return Unit.PowerTypeName(unit, opts.kind) end,
}

local function Uses(template, words)
    if type(template) ~= "string" then return false end
    local uses = Text.Compile(template, Unit.WORDS).uses
    for word in pairs(words) do
        if uses[word] then return true end
    end
    return false
end

-- Whether a template shows any of the power words.
function Unit.UsesPower(template) return Uses(template, POWER_WORDS) end

-- Whether a health event changes a template's text: it shows value, max or percent, or the level (coloured, it turns to
-- a skull on a corpse).
function Unit.UsesHealth(template) return Uses(template, HEALTH_WORDS) end

local values = {}

-- A sample's value for a word: its class coloured from fake.classFile ("PALADIN").
local function Fake(fake, word, source, opts)
    local value = fake[source]
    if value == nil then value = fake[word] end
    if type(value) == "table" then return nil end
    if source == "class" and type(value) == "string" and opts.classColor then
        value = Color.ClassText(value, fake.classFile)
    end
    return value
end

-- The template filled in for the unit (an empty one hides the font string), and whether it went in.
-- opts.power: value, max and percent are the unit's power (a power bar's text); opts.kind: which power.
-- opts.values: words' values the caller read a moment ago ({ value, max }, maybe secret), not asked for again.
function Unit.SetText(fontString, template, unit, opts)
    opts = opts or NONE
    if type(template) ~= "string" or not template:find("%S") then
        fontString:Hide()
        return false
    end
    local compiled = Text.Compile(template, Unit.WORDS)
    for word in pairs(compiled.uses) do
        local source = (opts.power and AS_POWER[word]) or word
        local value
        -- opts.fake: the words' values for a sample (no unit); with opts.power, its power words if it has them.
        if opts.fake then
            value = Fake(opts.fake, word, source, opts)
        elseif unit and GET[source] then
            local given = opts.values and opts.values[source]
            if issecret(given) or given ~= nil then
                value = given
            else
                local ok, got = pcall(GET[source], unit, opts)
                if ok then value = got end
            end
        end
        values[word] = value
    end
    local ok = Text.Set(fontString, template, values, Unit.WORDS)
    for word in pairs(values) do values[word] = nil end
    return ok
end
