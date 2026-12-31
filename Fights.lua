-- The "Group fights" page of the "My healing" window: every real fight, by day and place, with filters.
-- The fights come from Count.lua, the page is opened by Dashboard.lua. A click on a fight opens it (Fight.lua).

local _, ns = ...

local UI = ns.UI
local Text = UI.Text

local TOP, BOTTOM = -106, 16
local PLACES_WIDTH, GAP = 196, 8
local ROW = 20
local HEAD, FOOT = 28, 28 -- inside a box, above and below the rows
local KINDS = { { nil, "All" }, { "raid", "Raids" }, { "dungeon", "Dungeons" }, { "world", "Open world" }, { "friends", "From friends" } }
local FOES = { { nil, "Bosses and trash", 130 }, { true, "Only bosses", 100 }, { false, "Only trash", 100 } }
local GREEN, RED, GOLD, WHITE = { 0.5, 0.9, 0.5 }, { 1, 0.45, 0.4 }, { 1, 0.82, 0.2 }, { 1, 1, 1 }

local function Color(text, color) text:SetTextColor(color[1], color[2], color[3]) end

-- One button per choice; the chosen one is bright. choose(value)
local function CreateChoice(page, x, y, choices, width, choose)
    local buttons = {}
    for i, choice in ipairs(choices) do
        local wide = choice[3] or width
        buttons[i] = UI.Button(page, choice[2], wide, function() choose(choice[1]) end)
        buttons[i]:SetPoint("TOPLEFT", x, y)
        x = x + wide + 6
    end
    function buttons.Paint(value)
        for i, choice in ipairs(choices) do buttons[i].Look(choice[1] == value and "main" or "plain") end
    end
    return buttons
end

local function CreateBox(page, x, width, height, title)
    local box = UI.Panel(page, width, height)
    box:SetPoint("TOPLEFT", x, TOP)
    box.title = Text(box, "GameFontNormal")
    box.title:SetPoint("TOPLEFT", 10, -8)
    box.title:SetText(title)
    box.size = math.floor((height - HEAD - FOOT) / ROW)
    box.rows = {}
    return box
end

local function CreateRow(box, i, kind)
    local row = CreateFrame(kind, nil, box)
    row:SetSize(box:GetWidth() - 12, ROW)
    row:SetPoint("TOPLEFT", 6, -HEAD - (i - 1) * ROW)
    row.back = row:CreateTexture(nil, "BACKGROUND")
    row.back:SetAllPoints()
    box.rows[i] = row
    return row
end

local function Right(row, x)
    local text = Text(row, "GameFontHighlightSmall")
    text:SetPoint("RIGHT", x, 0)
    return text
end

local function CreatePlaces(page, height, choose)
    local box = CreateBox(page, 20, PLACES_WIDTH, height, "Places")
    for i = 1, box.size do
        local row = CreateRow(box, i, "Button")
        local light = row:CreateTexture(nil, "HIGHLIGHT")
        light:SetAllPoints()
        light:SetColorTexture(0.6, 1, 0.6, 0.12)
        row.name = Text(row, "GameFontHighlightSmall", PLACES_WIDTH - 56, "LEFT")
        row.name:SetWordWrap(false)
        row.name:SetPoint("LEFT", 5, 0)
        row.count = Text(row, "GameFontDisableSmall")
        row.count:SetPoint("RIGHT", -5, 0)
        row:SetScript("OnClick", function() choose(row.place) end)
    end
    box.pager = UI.Pager(box, box.size, 6, 4, function() page.Refresh() end)
    function box.Refresh(places, chosen)
        local all, list = places.total, {}
        list[1] = { name = "All places", count = all }
        for i, place in ipairs(places) do list[i + 1] = { place = place.name, name = place.name, count = place.count } end
        local skipped = box.pager.Skip(#list)
        for i, row in ipairs(box.rows) do
            local entry = list[skipped + i]
            row:SetShown(entry ~= nil)
            if entry then
                row.place = entry.place
                row.name:SetText(entry.name)
                row.count:SetText(entry.count)
                local on = entry.place == chosen
                row.back:SetColorTexture(0.3, 0.8, 0.35, on and 0.3 or 0)
            end
        end
    end
    return box
end

-- Puts a line with day and place before the fights it belongs to.
local function WithHeadings(fights)
    local list, last = {}, nil
    for _, fight in ipairs(fights) do
        local heading = date("%d.%m.%Y", fight.time) .. (fight.place and ", " .. fight.place or "")
        if heading ~= last then
            list[#list + 1] = { heading = heading }
            last = heading
        end
        list[#list + 1] = fight
    end
    return list
end

local function CreateList(page, width, height, open)
    local box = CreateBox(page, 20 + PLACES_WIDTH + GAP, width, height, "Fights")
    for _, column in ipairs({ { "length", -216 }, { "healing", -164 }, { "per sec.", -110 }, { "deaths", -62 }, { "result", -10 } }) do
        local text = Text(box, "GameFontDisableSmall")
        if column[1] == "healing" then box.heal = text end
        if column[1] == "per sec." then box.hps = text end
        text:SetPoint("TOPRIGHT", column[2], -10)
        text:SetText(column[1])
    end
    box.from = Text(box, "GameFontDisableSmall")
    box.from:SetPoint("TOPRIGHT", -110, -10)
    box.from:SetText("from")
    for i = 1, box.size do
        local row = CreateRow(box, i, "Button")
        row.from = Text(row, "GameFontHighlightSmall", 99, "RIGHT")
        row.from:SetPoint("RIGHT", -104, 0)
        row.from:SetWordWrap(false)
        row.light = row:CreateTexture(nil, "HIGHLIGHT")
        row.light:SetAllPoints()
        row.light:SetColorTexture(0.6, 1, 0.6, 0.12)
        row.play = row:CreateTexture(nil, "ARTWORK") -- this one can be played again
        row.play:SetSize(16, 16)
        row.play:SetPoint("LEFT", 34, 0)
        row.play:SetTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up")
        row.when = Text(row, "GameFontDisableSmall")
        row.when:SetPoint("LEFT", 5, 0)
        row.name = Text(row, "GameFontHighlightSmall", width - 12 - 54 - 254, "LEFT")
        row.name:SetWordWrap(false)
        row.name:SetPoint("LEFT", 54, 0)
        row.heading = Text(row, "GameFontNormalSmall")
        row.heading:SetPoint("LEFT", 5, 0)
        row.length, row.heal, row.hps, row.deaths, row.result = Right(row, -210), Right(row, -158), Right(row, -104), Right(row, -56), Right(row, -4)
        row:SetScript("OnClick", function() if row.fight then open(row.fight) end end)
        row:SetScript("OnEnter", function() if row.fight then ns.ShowFightTip(row) end end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    box.empty = Text(box, "GameFontDisableSmall", width - 60, "CENTER")
    box.empty:SetPoint("CENTER")
    box.pager = UI.Pager(box, box.size, 6, 4, function() page.Refresh() end)

    local function Fill(row, fight, striped)
        row.fight = not fight.heading and fight or nil
        row.back:SetColorTexture(1, 1, 1, fight.heading and 0.09 or striped and 0.03 or 0)
        row.heading:SetText(fight.heading or "")
        row.play:SetShown(fight.replay ~= nil)
        row.light:SetAlpha(fight.heading and 0 or 1)
        for _, part in ipairs({ row.when, row.name, row.length, row.heal, row.hps, row.deaths, row.result }) do part:SetShown(not fight.heading) end
        row.from:SetShown(fight.from ~= nil)
        if fight.heading then return end
        if fight.from then
            row.heal:Hide()
            row.hps:Hide()
            row.from:SetText(fight.replyTo and fight.from or "Pasted code")
        end
        row.when:SetText(date("%H:%M", fight.time))
        row.name:SetText(fight.name)
        Color(row.name, fight.boss and GOLD or WHITE)
        row.length:SetText(ns.Trial.Minutes(math.floor(fight.seconds)))
        row.heal:SetText(fight.from and "-" or ns.ShortNumber(fight.heal))
        row.hps:SetText(not fight.from and fight.seconds > 0 and ns.ShortNumber(fight.heal / fight.seconds) or "-")
        row.deaths:SetText(fight.deaths)
        Color(row.deaths, fight.deaths == 0 and GREEN or RED)
        row.result:SetText(fight.unresolved and "..." or fight.boss and (fight.won and "won" or "lost") or "")
        Color(row.result, fight.won and GREEN or RED)
    end
    function box.Refresh(fights, filtered, friends)
        box.from:SetShown(friends)
        box.heal:SetShown(not friends)
        box.hps:SetShown(not friends)
        box.title:SetText(#fights == 1 and "1 fight" or #fights .. " fights")
        local list = WithHeadings(fights)
        local skipped = box.pager.Skip(#list)
        for i, row in ipairs(box.rows) do
            local fight = list[skipped + i]
            row:SetShown(fight ~= nil)
            if fight then Fill(row, fight, i % 2 == 1) else row.fight = nil end
        end
        box.empty:SetShown(#fights == 0)
        box.empty:SetText(friends and "Nobody has sent you a fight yet. A friend with KeepAlive opens one of their group fights and sends it to you, or gives you its code."
            or filtered and "No fight fits. Choose another kind, or all places."
            or "Heal in a group fight and it shows up here as soon as the fight is over.")
    end
    return box
end

-- open(fight): shows one of them.
function ns.CreateFightsPage(frame, width, height, back, open)
    local page = CreateFrame("Frame", nil, frame)
    page:SetAllPoints()
    page:Hide()
    local kind, boss, place
    -- Another filter: start at the newest fight. The place stays if it still has fights.
    local function Start()
        page.list.pager.skipped, page.places.pager.skipped = 0, 0
        page.Refresh()
    end
    page.kinds = CreateChoice(page, 20, -40, KINDS, 84, function(value) kind = value Start() end)
    page.foes = CreateChoice(page, 20, -72, FOES, 100, function(value) boss = value Start() end)
    page.back = UI.Button(page, "Overview", 100, back)
    page.back:SetPoint("TOPRIGHT", -20, -40)
    page.enter = UI.Button(page, "Enter a code", 100, function()
        page.box.Ask("Paste the code of a fight or a result (Ctrl+V), then Enter", function(text)
            local fight = ns.Share.Import(text)
            if fight then open(fight) end
        end)
    end)
    page.enter:SetPoint("TOPRIGHT", -20, -72)
    page.box = UI.TextBox(page, 380)
    page.box:SetPoint("CENTER", 0, 40)
    local tall = height + TOP - BOTTOM
    page.places = CreatePlaces(page, tall, function(value)
        place = value
        page.list.pager.skipped = 0
        page.Refresh()
    end)
    page.list = CreateList(page, width - 40 - PLACES_WIDTH - GAP, tall, open)

    function page.Refresh()
        local places, known = ns.Count.Places(kind, boss), false
        for _, entry in ipairs(places) do known = known or entry.name == place end
        if not known then place = nil end
        page.kinds.Paint(kind)
        page.foes.Paint(boss)
        page.places.Refresh(places, place)
        page.list.Refresh(ns.Count.Fights(kind, boss, place), kind ~= nil or boss ~= nil, kind == "friends")
    end
    return page
end
