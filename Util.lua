-- FrogLib Util: small things every addon needs.

local Util = FrogLib:Module("Util", 7) -- 2: Knows; 3: Say, Warn, printing waits out combat; 4: Pattern, GamepadUI;
-- 5: SpellIDTooltips; 6: Say writes to the chat frame itself, not through print(); 7: EscapeCloses (from UI)
if not Util then return end

local BANK = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player

local checks -- made on the first call (each is a function and its arguments after the spell)

-- Whether the character has a spell: learned (talents and passives too) or in its spellbook.
function Util.Knows(spellID)
    if not checks then
        local book = C_SpellBook
        checks = {
            { IsPlayerSpell },
            { book and book.IsSpellKnown, BANK },
            { book and book.IsSpellInSpellBook, BANK, false },
            { IsSpellKnown },
        }
    end
    for i = 1, #checks do
        local check = checks[i]
        if check[1] then
            local ok, known = pcall(check[1], spellID, check[2], check[3])
            if ok and not FrogLib.issecret(known) and known == true then return true end
        end
    end
    return false
end

-- Fills in what saved settings are missing from the defaults, into nested tables too; what's
-- already set is kept.
function Util.CopyDefaults(defaults, saved)
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            if type(saved[key]) ~= "table" then saved[key] = {} end
            Util.CopyDefaults(value, saved[key])
        elseif saved[key] == nil then
            saved[key] = value
        end
    end
end

-- source's values over target's, nested tables too.
function Util.Merge(source, target)
    for key, value in pairs(source) do
        if type(value) == "table" then
            if type(target[key]) ~= "table" then target[key] = {} end
            Util.Merge(value, target[key])
        else
            target[key] = value
        end
    end
end

-- A Lua pattern reading a chat line's values back out by the game's template (%s, %d as captures; whole: anchored at
-- the end too, which a template ending in %s needs), the order its captures hold (numbered %2$s; else nil), kinds.
local MAGIC = "[%^%$%(%)%%%.%[%]%*%+%-%?]"
function Util.Pattern(template, whole)
    local parts, order, kinds, numbered, captures = { "^" }, {}, {}, false, 0
    local i, size = 1, #template
    while i <= size do
        local start, stop, index, kind = template:find("^%%(%d+)%$([sd])", i)
        if not start then start, stop, kind = template:find("^%%[%-%d%.]*([sdi%%])", i) end
        if not start then -- a lone % or any other character, matched as it is
            local char = template:sub(i, i)
            parts[#parts + 1] = char:find(MAGIC) and "%" .. char or char
            i = i + 1
        elseif kind == "%" then
            parts[#parts + 1] = "%%"
            i = stop + 1
        else
            captures = captures + 1
            order[captures] = tonumber(index) or captures
            numbered = numbered or index ~= nil
            kinds[captures] = kind == "s" and "s" or "d"
            parts[#parts + 1] = kind == "s" and "(.-)" or "(%-?%d+)"
            i = stop + 1
        end
    end
    if whole then parts[#parts + 1] = "$" end
    return table.concat(parts), numbered and order or nil, kinds
end

-- Whether the game's gamepad interface is on (it has frames of its own: the roll frames, the bags).
function Util.GamepadUI()
    local enabled = InputUtil and InputUtil.IsGamepadUIEnabled
    return enabled ~= nil and enabled() == true
end

-- A deep copy (the value itself when it isn't a table).
function Util.Copy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, item in pairs(value) do copy[key] = Util.Copy(item) end
    return copy
end

-- A line in chat. In combat it waits for combat to end, the lines in the order they came: a line printed in combat
-- taints the chat history (EllesmereUI found it on Forever). Written straight to the chat frame: print()'s handler
-- taints it (EllesmereUI 10).
local function Write(text)
    local chat = DEFAULT_CHAT_FRAME
    if chat and chat.AddMessage then chat:AddMessage(tostring(text)) else print(text) end
end

local held, waiter -- the lines waiting, and the frame that waits for the end of combat
function Util.Say(text)
    if not InCombatLockdown() then
        Write(text)
        return
    end
    held = held or {}
    held[#held + 1] = text
    if not waiter then
        waiter = CreateFrame("Frame")
        waiter:SetScript("OnEvent", function(self)
            self:UnregisterAllEvents()
            local lines = held or {}
            held = nil
            for _, line in ipairs(lines) do Write(line) end
        end)
    end
    waiter:RegisterEvent("PLAYER_REGEN_ENABLED")
end

-- A refusal the player should see now ("not in combat"): in combat, in the game's red error text over the screen
-- (as EllesmereUI does: no chat), otherwise in chat.
function Util.Warn(text)
    if InCombatLockdown() and UIErrorsFrame then
        UIErrorsFrame:AddMessage(text, 1, 0.3, 0.3, 1)
    else
        FrogLib.Util.Say(text)
    end
end

-- Escape closes a window by a key handler of its own, not UISpecialFrames: with our name on that list,
-- Blizzard's pass closing windows read it and ran as ours for each window after it. Every other key goes on to
-- the game. Keys are only taken out of combat, where the window can be told to pass them on first (that call is
-- restricted in a fight); a window first shown in a fight takes them once it ends. Caught in a fight while not passing
-- keys on (a fight starting in the frame after an Escape), it stops taking keys till then rather than swallow every
-- one: EnableKeyboard is only blocked on protected frames. The window's OnEvent and OnKeyDown are its.
function Util.EscapeCloses(window)
    local passing, set = false, false
    local function TakeKeys()
        if InCombatLockdown() then
            if not passing and set then
                window:EnableKeyboard(false)
                set = false
            end
            window:RegisterEvent("PLAYER_REGEN_ENABLED")
            return
        end
        window:UnregisterEvent("PLAYER_REGEN_ENABLED")
        if not passing then
            window:SetPropagateKeyboardInput(true)
            passing = true
        end
        if set then return end
        set = true
        window:EnableKeyboard(true)
        window:SetScript("OnKeyDown", function(self, key)
            if key ~= "ESCAPE" or InCombatLockdown() then return end
            self:SetPropagateKeyboardInput(false) -- this Escape is ours: no game menu after it
            passing = false
            self:Hide()
            C_Timer.After(0, TakeKeys)
        end)
    end
    window:SetScript("OnEvent", function(self, event)
        if event == "PLAYER_REGEN_ENABLED" then TakeKeys() end
    end)
    window:HookScript("OnShow", TakeKeys)
    if window:IsShown() then TakeKeys() end
end

-- "Spell ID: 123" on aura and spell tooltips, so adding a spell to a list is "hover, read, type". Each addon passes a
-- function saying whether its player wants the line; it shows while any of them does, once however many ask. The
-- askers live on the shared Util table and the hook looks AddSpellID up on each call, so a newer copy takes over.
function Util.SpellIDTooltips(wanted)
    if not (TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum.TooltipDataType) then return end
    Util.idAskers = Util.idAskers or {}
    table.insert(Util.idAskers, wanted)
    if Util.idHooked then return end
    Util.idHooked = true
    local function AddID(tooltip, data) FrogLib.Util.AddSpellID(tooltip, data) end
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.UnitAura, AddID)
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Spell, AddID)
end

function Util.AddSpellID(tooltip, data)
    local id = data and data.id
    if FrogLib.issecret(id) or not id then return end
    for _, wanted in ipairs(Util.idAskers) do
        if wanted() then
            tooltip:AddLine("Spell ID: " .. id, 0.5, 0.8, 1)
            return
        end
    end
end

-- print(...) under the addon's coloured name, through Say: ns.Print = FrogLib.Util.Printer("FrogTarget", "ffd100").
-- Say is looked up on each call, so a newer FrogLib copy loaded by another addon reaches printers made before it.
function Util.Printer(title, hex)
    local prefix = "|cff" .. hex .. title .. "|r:"
    return function(...)
        local parts = { prefix }
        for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
        FrogLib.Util.Say(table.concat(parts, " "))
    end
end
