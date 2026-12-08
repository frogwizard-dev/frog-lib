-- FrogLib Threat: your lead on a unit, for threat text (FrogPlates, EnmityList), and the game's own threat %
-- (FrogPlates, FrogFrames).

local Threat = FrogLib:Module("Threat", 8) -- 2: Short, FormatGap, SetGapText; 3: secret checks first;
-- 4: your group looked up once a frame, not for every plate; 5: your target's plate read through "target";
-- 6: other plates through focus or mouseover (asked for: wide); 7: SetPercentText; 8: Capture and Lines (a fight's
-- snapshot kept raw, worded only when the report is asked for)
if not Threat then return end

local issecret, Safe = FrogLib.issecret, FrogLib.Safe

-- The group's unit tokens in the order they're looked at: your pet, then each member and their
-- pet. The raid list is made the first time you're in a raid, rather than joined up on every look.
local RAID
local PARTY = { "pet", "party1", "partypet1", "party2", "partypet2", "party3", "partypet3", "party4", "partypet4" }

-- Everyone else in your group who's there, pets too. The same for every plate, so worked out at
-- most once a frame (GetTime stays the same through one), and again if someone joins or leaves.
local others, otherCount, othersAt, groupSize = {}, 0

local function Others()
    local now, size = GetTime(), GetNumGroupMembers()
    if now == othersAt and size == groupSize then return otherCount end
    othersAt, groupSize = now, size
    local tokens, last = PARTY, 9
    if IsInRaid() then
        if not RAID then
            RAID = { "pet" }
            for i = 1, 40 do RAID[2 * i], RAID[2 * i + 1] = "raid" .. i, "raidpet" .. i end
        end
        tokens, last = RAID, 2 * size + 1
    end
    local count = 0
    for i = 1, last do
        local who = tokens[i]
        if UnitExists(who) and Safe(UnitIsUnit(who, "player")) == false then
            count = count + 1
            others[count] = who
        end
    end
    otherCount = count
    return count
end

-- Tokens threat may read plainly through, after "target", best first. Only plain ones: the game refuses to find the
-- plate of a "target of" token (targettarget, pettarget, party1target...), raising an error.
local READABLE = { "focus", "mouseover" }
local MAP_EVERY = 0.25 -- seconds a plate -> token map stands (your target's plate is looked up on every call)

-- [plate frame] = the first token above showing that mob, made at most four times a second.
local byPlate, mappedAt = {}, -1

-- A token's plate, or nil (guarded: the game raises an error for tokens it won't look up).
local function PlateOf(token)
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, token)
    if ok then return plate end
    return nil
end

local function MapPlates()
    local now = GetTime()
    if now - mappedAt < MAP_EVERY then return end
    mappedAt = now
    wipe(byPlate)
    for i = 1, #READABLE do
        local token = READABLE[i]
        if Safe(UnitExists(token)) == true then
            local plate = PlateOf(token)
            if plate ~= nil and byPlate[plate] == nil then byPlate[plate] = token end
        end
    end
end

-- The token to read a unit's threat through: threat reads as secret through a nameplate token but plainly through
-- "target" (EllesmereUI found it in game), so your target's plate is read as your target, and another plate through
-- whichever of your focus or mouseover shows that mob, if `wide`
-- (secret through them too where the game hides threat; the callers check). A plate's token is matched by its plate
-- frame (whether two units are the same can itself be secret where threat is). Wide is for callers that look a few
-- times a second (EnmityList): per threat event per plate, in a raid each lead read means asking all 80 others.
function Threat.Readable(unit, wide)
    if unit == "target" or type(unit) ~= "string" then return unit end
    if C_NamePlate and C_NamePlate.GetNamePlateForUnit and unit:find("^nameplate") then
        local plate = C_NamePlate.GetNamePlateForUnit(unit)
        if plate == nil then return unit end
        if plate == C_NamePlate.GetNamePlateForUnit("target") then return "target" end
        if not wide then return unit end
        MapPlates()
        -- Checked again: the token may have moved to another mob since the map was made.
        local token = byPlate[plate]
        if token and PlateOf(token) == plate then return token end
        return unit
    end
    if Safe(UnitIsUnit(unit, "target")) == true then return "target" end
    return unit
end

-- Your threat minus the highest of anyone else in your group, pets too: ahead when positive. nil
-- when the game hides your threat, or you're alone with no one else on it. wide: as Readable.
function Threat.Gap(unit, wide)
    unit = Threat.Readable(unit, wide)
    local _, _, _, _, mine = UnitDetailedThreatSituation("player", unit)
    if issecret(mine) or mine == nil then return nil end
    local best
    for i = 1, Others() do
        local _, _, _, _, theirs = UnitDetailedThreatSituation(others[i], unit)
        if not issecret(theirs) and theirs ~= nil and theirs > 0 and (not best or theirs > best) then best = theirs end
    end
    -- In a group with nobody else on it yet, your lead is all of your threat.
    if not best then return IsInGroup() and mine or nil end
    return mine - best
end

-- A threat number kept short: "840", "12.5k", "1.2m".
function Threat.Short(amount)
    local size = math.abs(amount)
    if size >= 1000000 then return string.format("%.1fm", amount / 1000000) end
    if size >= 1000 then return string.format("%.1fk", amount / 1000) end
    return tostring(math.floor(amount + 0.5))
end

-- "+1.2k" ahead, "-340" behind, and true when you're ahead.
function Threat.FormatGap(gap)
    local ahead = gap >= 0
    return (ahead and "+" or "") .. Threat.Short(gap), ahead
end

-- The gap into a font string, in the colour `ahead` or `behind` ({ r, g, b } tables).
function Threat.SetGapText(fontString, gap, ahead, behind)
    local text, isAhead = Threat.FormatGap(gap)
    local color = isAhead and ahead or behind
    fontString:SetTextColor(color.r, color.g, color.b)
    fontString:SetText(text)
end

-- A number as "130%" into a font string; empty for none. A hidden one goes in untouched (the game
-- writes it, though it can't be read or tested), so its 0 can't be left out.
local function WritePercent(fontString, value)
    if not issecret(value) and (value == nil or value == 0) then
        fontString:SetText("")
    elseif not pcall(fontString.SetFormattedText, fontString, "%.0f%%", value) then
        fontString:SetText("")
    end
end

-- The game's own threat number, as its target frame shows it with threatShowNumeric on: while you're
-- tanking, your threat as a share of the next highest (130% = 30% ahead), otherwise your share of what
-- would pull it. Works where the game hides threat from addons, as the numbers are only written. Two
-- font strings in one spot: `lead` shows while you're tanking, `share` while you're not (whether you are
-- can be hidden too). Coloured by the game's threat colours when your threat state can be read, white
-- when it can't. false: you aren't on its threat list (as far as the game lets that be seen).
function Threat.SetPercentText(lead, share, unit)
    unit = Threat.Readable(unit)
    local situation = UnitThreatSituation("player", unit)
    local plainSituation = not issecret(situation)
    if plainSituation and situation == nil then return false end
    local tanking, _, _, raw = UnitDetailedThreatSituation("player", unit)
    if not issecret(tanking) and tanking == nil then return false end
    WritePercent(lead, UnitThreatPercentageOfLead("player", unit))
    WritePercent(share, raw)
    if issecret(tanking) then
        lead:SetAlphaFromBoolean(tanking, 1, 0)
        share:SetAlphaFromBoolean(tanking, 0, 1)
    else
        lead:SetAlpha(tanking and 1 or 0)
        share:SetAlpha(tanking and 0 or 1)
    end
    local r, g, b = 1, 1, 1
    if plainSituation and GetThreatStatusColor then r, g, b = GetThreatStatusColor(situation) end
    lead:SetTextColor(r, g, b)
    share:SetTextColor(r, g, b)
    return true
end

local function Describe(value)
    if issecret(value) then return "hidden by the game" end -- first: comparing a secret to nil raises
    if value == nil then return "none" end
    return tostring(value)
end

local function Name(unit)
    if GetUnitName then
        local ok, name = pcall(GetUnitName, unit, true)
        -- Secret first: a hidden name mustn't be tested, or used in the report's text.
        if ok and not issecret(name) and name then return name end
    end
    return Safe(UnitName(unit)) or "?"
end

-- What the game lets addons see of the threat on the unit, as it reads (any of it may be secret), into `into` (a
-- table kept for it, or nil for a new one): taken once a second in a fight, worded by Lines only if a report is asked
-- for.
function Threat.Capture(unit, into)
    into = into or {}
    unit = Threat.Readable(unit)
    local _, status, percent, _, mine = UnitDetailedThreatSituation("player", unit)
    into.name, into.mine, into.percent, into.status = Name(unit), mine, percent, status
    into.situation, into.grouped, into.gap = UnitThreatSituation("player", unit), IsInGroup(), Threat.Gap(unit)
    local raid = IsInRaid()
    local prefix, count = raid and "raid" or "party", 0
    for i = 1, raid and GetNumGroupMembers() or 4 do
        local who = prefix .. i
        if UnitExists(who) then
            local _, _, theirPercent, _, theirs = UnitDetailedThreatSituation(who, unit)
            count = count + 1
            local row = into[count] or {}
            into[count] = row
            row.who, row.name, row.threat, row.percent = who, Name(who), theirs, theirPercent
        end
    end
    for i = #into, count + 1, -1 do into[i] = nil end
    return into
end

-- A capture's lines of text, for a threat report.
function Threat.Lines(seen)
    local lines = {
        string.format("on %s: your threat %s (%s%%, status %s, situation %s); in a group: %s; lead shown: %s",
            seen.name, Describe(seen.mine), Describe(seen.percent), Describe(seen.status), Describe(seen.situation),
            tostring(seen.grouped), Describe(seen.gap)),
    }
    for _, row in ipairs(seen) do
        lines[#lines + 1] = string.format("   %s (%s): threat %s (%s%%)", row.who, row.name, Describe(row.threat),
            Describe(row.percent))
    end
    return lines
end

function Threat.Snapshot(unit)
    return Threat.Lines(Threat.Capture(unit))
end
