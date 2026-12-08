-- FrogLib News: what's new in an addon. A little after the first login since it updated, a What's new box shows
-- its patch notes since the version the player last saw, one box for every addon that updated. Under the gamepad
-- interface (no pad button closes a window of ours without taking the game's buttons) one line in chat instead.
-- The settings' What's new page (UI.Window's wopts.news) keeps that version's notes and the two before; its
-- Options > AddOns page shows this version's.
-- The notes are the addon's ns.news, which publish.ps1 writes into its News.lua from CHANGELOG.md:
-- { { "0.2.5", "- **Name**: what changed\n- ..." }, ... }, newest first. A version they don't cover (a release
-- made without them, as Lorebound's weekly quest list is) tells nothing new: its notes are the ones already told.

local News = FrogLib:Module("News", 1)
if not News then return end

News.notes = News.notes or {}     -- addon -> its ns.news
News.waiting = News.waiting or {} -- { addon, saved, version, seen, since, command }: told after login

local GOLD = "|cffffd100"
local BOX_WIDTH, BOX_HEIGHT = 540, 480

local function Meta(addon, field)
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local value = get and get(addon, field)
    return value and value ~= "" and value or nil
end

-- One line of CHANGELOG.md as the game shows it: **bold** in `bold` (gold), `code` and a link's address dropped,
-- a "|" kept as text.
function News.Line(text, bold)
    text = text:gsub("|", "||")
    text = text:gsub("%*%*(.-)%*%*", function(inner) return (bold or GOLD) .. inner .. "|r" end)
    text = text:gsub("`([^`]*)`", "%1")
    text = text:gsub("%[([^%]]*)%]%([^%)]*%)", "%1")
    return text
end

-- The addon's notes, newest first, at most `limit` versions and none from `since` on: { { version = "0.2.5",
-- { text =, bullet =, indent = }, ... }, ... }. A "- " line starts a bullet, a blank line ends a paragraph, a line
-- under a paragraph joins it.
function News.Paragraphs(addon, limit, bold, since)
    local versions = {}
    for i, entry in ipairs(News.notes[addon] or {}) do
        if (limit and i > limit) or (since and entry[1] == since) then break end
        local paragraphs = { version = entry[1] }
        local open
        for raw in ((entry[2] or "") .. "\n"):gmatch("([^\n]*)\n") do
            local line = raw:gsub("\r$", "")
            local spaces, rest = line:match("^(%s*)[-*] (.*)$")
            local heading = line:match("^#+%s*(.*)$")
            if line:match("^%s*$") then
                open = nil
            elseif spaces then
                open = { text = rest, bullet = true, indent = math.floor(#spaces / 2) }
                table.insert(paragraphs, open)
            elseif heading then
                table.insert(paragraphs, { text = "**" .. heading .. "**" })
                open = nil
            elseif open then
                open.text = open.text .. " " .. strtrim(line)
            else
                open = { text = strtrim(line) }
                table.insert(paragraphs, open)
            end
        end
        for _, paragraph in ipairs(paragraphs) do paragraph.text = News.Line(paragraph.text, bold) end
        versions[#versions + 1] = paragraphs
    end
    return versions
end

-- Lays the notes out down `parent` from its top, `width` wide: each version's number, then its paragraphs.
-- Returns their height as measured now. Each line hangs under the one before, so where the game wraps them at
-- the page's own scale (an Options page is measured before it has one) they still stack without gaps or overlaps.
function News.Fill(parent, addon, width, limit, since)
    local y, last, lastX = 0, nil, 0
    local function Place(text, x, gap)
        if last then
            text:SetPoint("TOPLEFT", last, "BOTTOMLEFT", x - lastX, -gap)
            y = y + gap
        else
            text:SetPoint("TOPLEFT", x, 0)
        end
        y = y + text:GetStringHeight()
        last, lastX = text, x
    end
    for _, paragraphs in ipairs(News.Paragraphs(addon, limit, nil, since)) do
        local heading = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        heading:SetText(paragraphs.version)
        Place(heading, 0, 20)
        for _, paragraph in ipairs(paragraphs) do
            local x = paragraph.bullet and (paragraph.indent * 14 + 14) or 0
            local text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            text:SetWidth(width - x)
            text:SetJustifyH("LEFT")
            text:SetText(paragraph.text)
            Place(text, x, 6)
            if paragraph.bullet then
                local dot = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                dot:SetPoint("TOPRIGHT", text, "TOPLEFT", -4, 0)
                dot:SetText("•")
            end
        end
    end
    return y
end

local function Title(addon) return Meta(addon, "Title") or addon end

local function GamepadUI()
    local Util = FrogLib.Util
    return Util and Util.GamepadUI and Util.GamepadUI() or false
end

-- Under the gamepad interface, a line in chat for each addon told.
local function Lines(items)
    for _, item in ipairs(items) do
        local line = GOLD .. Title(item.addon) .. "|r updated to " .. item.version
        if item.command then line = line .. " - what's new: " .. item.command end
        FrogLib.Util.Say(line)
    end
end

-- The box: our own frame on UIParent, made the first time an update has something to show. Close, Escape or the
-- gamepad interface coming on (then a line each in chat) hides it. Escape is its own key handler, not
-- UISpecialFrames: with our name on that list, Blizzard's pass closing windows ran as ours for each one after it.
local function Box()
    if News.box then return News.box end
    local box = CreateFrame("Frame", "FrogWizardWhatsNew", UIParent, "BasicFrameTemplateWithInset")
    box:SetSize(BOX_WIDTH, BOX_HEIGHT)
    box:SetDontSavePosition(true)
    box:SetPoint("CENTER")
    box:SetFrameStrata("HIGH") -- under settings windows, the game menu and popups
    box:SetToplevel(true)
    box:SetClampedToScreen(true)
    box:SetMovable(true)
    box:EnableMouse(true)
    box:RegisterForDrag("LeftButton")
    box:SetScript("OnDragStart", box.StartMoving)
    box:SetScript("OnDragStop", box.StopMovingOrSizing)
    -- Every key goes on to the game but Escape, and that one only out of combat (where keys can be kept).
    box:EnableKeyboard(true)
    box:SetScript("OnKeyDown", function(self, key)
        if key ~= "ESCAPE" or InCombatLockdown() then return end
        self:SetPropagateKeyboardInput(false)
        self:Hide()
    end)
    box:RegisterEvent("INPUT_DEVICE_INTERFACE_TRANSITION")
    box:SetScript("OnEvent", function(self)
        C_Timer.After(0, function()
            if self:IsShown() and GamepadUI() then
                self:Hide()
                Lines(self.items)
            end
        end)
    end)
    local title = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", 0, -5)
    title:SetText("What's new")
    box.scroll = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
    box.scroll:SetPoint("TOPLEFT", 18, -36)
    box.scroll:SetPoint("BOTTOMRIGHT", -36, 46)
    local bar = rawget(box.scroll, "ScrollBar")
    if bar then
        box.scroll:HookScript("OnScrollRangeChanged", function(_, _, range) bar:SetShown((range or 0) > 0.5) end)
        bar:Hide()
    end
    local close = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
    close:SetSize(100, 24)
    close:SetPoint("BOTTOMRIGHT", -14, 12)
    close:SetText(CLOSE or "Close")
    close:SetScript("OnClick", function() box:Hide() end)
    box:Hide()
    News.box = box
    return box
end

-- Each addon told: its name and settings command, then its notes since the version last seen. Out of combat only.
local function ShowBox(items)
    local box = Box()
    local width = BOX_WIDTH - 60
    local body = CreateFrame("Frame", nil, box.scroll) -- afresh each time (an addon loaded later can update too)
    body:SetSize(width, 10)
    if box.body then box.body:Hide() end
    box.body, box.items = body, items
    box.scroll:SetScrollChild(body)
    local y = 0
    for i, item in ipairs(items) do
        local name = body:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        name:SetPoint("TOPLEFT", 0, -(y + (i > 1 and 24 or 0)))
        name:SetText(Title(item.addon))
        y = y + (i > 1 and 24 or 0) + name:GetStringHeight()
        if item.command then
            local hint = body:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            hint:SetPoint("BOTTOMLEFT", name, "BOTTOMRIGHT", 10, 2)
            hint:SetText("settings: " .. item.command)
        end
        local notes = CreateFrame("Frame", nil, body)
        notes:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -10)
        notes:SetWidth(width)
        local height = News.Fill(notes, item.addon, width, not item.since and 1 or nil, item.since)
        notes:SetHeight(math.max(1, height))
        y = y + 10 + height
    end
    body:SetHeight(y + 8)
    box.scroll:SetVerticalScroll(0)
    box:SetPropagateKeyboardInput(true)
    box:Show()
    box:Raise()
end

-- The box, or under the gamepad interface a line each, and only then each version marked as seen: a logout before
-- they show tells them next time. Not in a fight or a cinematic (which closes every window): a little after it.
local function Flush()
    if InCombatLockdown() or (InCinematic and InCinematic()) then
        local wait = News.wait or CreateFrame("Frame")
        News.wait = wait
        wait:RegisterEvent("PLAYER_REGEN_ENABLED")
        wait:RegisterEvent("CINEMATIC_STOP")
        wait:SetScript("OnEvent", function(self)
            self:UnregisterAllEvents()
            C_Timer.After(3, Flush)
        end)
        return
    end
    local items = News.waiting
    News.waiting = {}
    if #items == 0 then return end
    local gamepad, box = GamepadUI(), News.box
    if not gamepad and box and box:IsShown() then -- still open: these join it
        for _, item in ipairs(box.items) do items[#items + 1] = item end
    end
    table.sort(items, function(first, second) return Title(first.addon) < Title(second.addon) end)
    if gamepad then Lines(items) else ShowBox(items) end
    for _, item in ipairs(items) do item.saved.newsSeen = item.seen end
end

-- A little after the loading screen goes (PLAYER_LOGIN comes while it's still up), past the game's own windows and
-- lines.
local function Announce(item)
    table.insert(News.waiting, item)
    if News.timing then return end
    News.timing = true
    local function Later()
        C_Timer.After(8, function()
            News.timing = nil
            Flush()
        end)
    end
    if IsLoggedIn and IsLoggedIn() then
        Later()
    else
        local waiter = CreateFrame("Frame")
        waiter:RegisterEvent("LOADING_SCREEN_DISABLED")
        waiter:SetScript("OnEvent", function(self)
            self:UnregisterAllEvents()
            Later()
        end)
    end
end

-- Once the addon's saved variables are ready (its ADDON_LOADED). notes: its ns.news; saved: its saved variables,
-- which keep the newest notes told of (newsSeen: their version, which is the .toc's but in a release made without
-- them); fresh: that table was only now made (a new install: nothing to tell); command: the slash command that opens
-- its settings ("/xivparty"), or nil when they have no What's new page.
function News.Add(addon, notes, saved, fresh, command)
    if type(notes) == "table" and notes[1] then News.notes[addon] = notes end
    local own = News.notes[addon]
    if not (own and type(saved) == "table") then return end
    local newest = own[1][1]
    if saved.newsSeen == newest then return end
    if fresh then
        saved.newsSeen = newest
        return
    end
    -- Since the notes last told of; told of none yet (the first version with this box): the newest alone.
    Announce({ addon = addon, saved = saved, version = Meta(addon, "Version") or newest, seen = newest,
        since = saved.newsSeen, command = command })
end

function News.HasNotes(addon)
    return News.notes[addon] ~= nil
end
