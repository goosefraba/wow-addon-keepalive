-- "My healing": your real healing as a dashboard. All numbers come from Count.lua; nothing is counted here.

local _, ns = ...

local UI = ns.UI
local Text, Icon = UI.Text, UI.Icon

local WIDTH, HEIGHT = 720, 606
local LEFT, GAP = 20, 8
local INNER = WIDTH - 2 * LEFT
local HALF = (INNER - GAP) / 2
local PERIODS = { { 1, "Today" }, { 7, "7 days" }, { 30, "30 days" }, { nil, "All time" } }
local CHART_MOST, CHART_HEIGHT = 30, 104
local SPELL_ROWS, RECENT_ROWS = 8, 6
local GOLD, GREEN, RED = { 1, 0.82, 0.2 }, { 0.5, 0.9, 0.5 }, { 1, 0.45, 0.4 }

-- Healing per spell as the damage meter tells them apart: it does not know the ranks of Healing Touch.
local SPELLS = {
    { key = "rejuv", label = "Rejuvenation", spell = ns.SPELLS[1], color = { 0.65, 0.42, 0.9 } },
    { key = "regrowth", label = "Regrowth", spell = ns.SPELLS[2], color = { 0.35, 0.75, 0.35 } },
    { key = "bloom", label = "Bloom", icon = "Interface\\Icons\\INV_Misc_Herb_Felblossom", color = { 0.9, 0.45, 0.65 } },
    { key = "wild", label = "Wild Growth", spell = ns.SPELLS[3], color = { 0.85, 0.7, 0.25 } },
    { key = "swift", label = "Swiftmend", spell = ns.SWIFTMEND, color = { 0.3, 0.75, 0.65 } },
    { key = "touch", label = "Healing Touch", spell = ns.SPELLS[4], color = { 0.35, 0.6, 0.9 } },
    { key = "tranq", label = "Tranquility", spell = ns.GROUP[2], color = { 0.55, 0.8, 0.9 } },
    { key = "other", label = "Everything else", icon = "Interface\\Icons\\INV_Potion_54", color = { 0.55, 0.55, 0.55 } },
}

local window

-- 950, 12.3k, 312k, 4.56M
local function Short(n)
    n = math.floor(n + 0.5)
    if n < 1000 then return tostring(n) end
    if n < 99950 then return ("%.1fk"):format(n / 1000) end
    if n < 999500 then return ("%.0fk"):format(n / 1000) end
    return ("%.2fM"):format(n / 1000000)
end
ns.ShortNumber = Short

local function Share(part, all)
    return all > 0 and math.floor(part / all * 100 + 0.5) .. "%" or "-"
end

local function PerSecond(heal, seconds)
    return seconds > 0 and Short(heal / seconds) or "-"
end

local function Box(parent, x, y, width, height, title)
    local box = UI.Panel(parent, width, height)
    box:SetPoint("TOPLEFT", x, y)
    if title then
        box.title = Text(box, "GameFontNormal")
        box.title:SetPoint("TOPLEFT", 10, -8)
        box.title:SetText(title)
    end
    return box
end

local function Stripe(row, index)
    if index % 2 == 0 then return end
    local back = row:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(1, 1, 1, 0.04)
end

local function OneLine(parent, font, width)
    local text = Text(parent, font, width, "LEFT")
    text:SetWordWrap(false)
    return text
end

---------------------------------------------------------------------------------------------------
-- The boxes
---------------------------------------------------------------------------------------------------

-- Your rank for all the healing you ever did, and how far the next one is.
local function CreateRank(frame, y)
    local box = Box(frame, LEFT, y, INNER, 62)
    Icon(box, 42, "Interface\\Icons\\Spell_Nature_HealingTouch"):SetPoint("LEFT", 10, 0)
    box.name = Text(box, "GameFontNormalLarge")
    box.name:SetPoint("TOPLEFT", 64, -9)
    box.total = Text(box, "GameFontHighlight")
    box.total:SetPoint("TOPRIGHT", -12, -11)
    box.way = UI.Meter(box, INNER - 76, 16, 0.35, 0.65, 0.35)
    box.way:SetPoint("BOTTOMLEFT", 64, 10)
    function box.Refresh()
        local total = ns.Count.Summary().total
        local name, way, missing, following = ns.Count.Rank(total)
        box.name:SetText(name)
        box.total:SetText(Short(total) .. " healed in total")
        box.way:SetValue(way)
        box.way.text:SetText(following and Short(missing) .. " more to " .. following or "The highest rank there is")
    end
    return box
end

local function CreateTiles(frame, y)
    local labels = { "healing", "per second", "of all healing", "group fights", "nobody died", "blooms" }
    local width = (INNER - (#labels - 1) * GAP) / #labels
    local tiles = {}
    for i, label in ipairs(labels) do
        local tile = Box(frame, LEFT + (i - 1) * (width + GAP), y, width, 50)
        tile.value = Text(tile, "GameFontNormalLarge")
        tile.value:SetPoint("TOP", 0, -8)
        tile.label = Text(tile, "GameFontDisableSmall")
        tile.label:SetPoint("BOTTOM", 0, 6)
        tile.label:SetText(label)
        tiles[i] = tile
    end
    function tiles.Refresh(sum)
        tiles[1].value:SetText(Short(sum.total))
        tiles[2].value:SetText(PerSecond(sum.mine, sum.seconds))
        tiles[3].value:SetText(Share(sum.mine, sum.all))
        tiles[4].value:SetText(sum.fights)
        tiles[5].value:SetText(Share(sum.clean, sum.fights))
        tiles[6].value:SetText(sum.blooms)
    end
    return tiles
end

local function ShowDay(bar)
    GameTooltip:SetOwner(bar, "ANCHOR_TOP")
    GameTooltip:SetText(date("%d.%m.%Y", bar.day.time), 1, 1, 1)
    GameTooltip:AddLine(Short(bar.day.heal) .. " healing")
    GameTooltip:AddLine(bar.day.fights == 1 and "1 group fight" or bar.day.fights .. " group fights")
    GameTooltip:Show()
end

local function CreateChart(frame, x, y, height)
    local box = Box(frame, x, y, HALF, height, "Healing per day")
    box.most = Text(box, "GameFontDisableSmall")
    box.most:SetPoint("TOPRIGHT", -10, -10)
    box.first = Text(box, "GameFontDisableSmall")
    box.first:SetPoint("BOTTOMLEFT", 10, 8)
    local today = Text(box, "GameFontDisableSmall")
    today:SetPoint("BOTTOMRIGHT", -10, 8)
    today:SetText("today")
    local ground = box:CreateTexture(nil, "ARTWORK")
    ground:SetPoint("BOTTOMLEFT", 10, 25)
    ground:SetSize(HALF - 20, 1)
    ground:SetColorTexture(0.5, 0.6, 0.5, 0.5)
    box.bars = {}
    for i = 1, CHART_MOST do
        local bar = CreateFrame("Frame", nil, box)
        bar:EnableMouse(true)
        bar:SetScript("OnEnter", ShowDay)
        bar:SetScript("OnLeave", function() GameTooltip:Hide() end)
        bar.fill = bar:CreateTexture(nil, "ARTWORK")
        bar.fill:SetPoint("BOTTOMLEFT")
        box.bars[i] = bar
    end
    -- period: days, nil all time. A single day would be a single bar, so it is shown among its neighbours.
    function box.Refresh(period)
        local count = (period or CHART_MOST) > 14 and CHART_MOST or 14
        local days, most = ns.Count.Days(count), 0
        for _, day in ipairs(days) do most = math.max(most, day.heal) end
        local step = (HALF - 20) / count
        for i, bar in ipairs(box.bars) do
            local day = days[i]
            bar:SetShown(day ~= nil)
            if day then
                bar.day = day
                bar:ClearAllPoints()
                bar:SetPoint("BOTTOMLEFT", 10 + (i - 1) * step, 26)
                bar:SetSize(step, CHART_HEIGHT) -- as high as the chart, so short bars are easy to point at
                bar.fill:SetShown(day.heal > 0)
                bar.fill:SetSize(step - (count > 14 and 2 or 5), math.max(2, CHART_HEIGHT * day.heal / math.max(1, most)))
                local inside = not period or i > count - period
                local color = day.heal == most and GOLD or GREEN
                bar.fill:SetColorTexture(color[1], color[2], color[3], inside and 0.85 or 0.3)
            end
        end
        box.first:SetText(date("%d.%m.", days[1].time))
        box.most:SetText(most > 0 and "best: " .. Short(most) or "")
    end
    return box
end

local function CreateSpells(frame, x, y, height)
    local box = Box(frame, x, y, HALF, height, "Your healing by spell")
    box.rows = {}
    for i = 1, SPELL_ROWS do
        local row = CreateFrame("Frame", nil, box)
        row:SetSize(HALF - 12, 18)
        row:SetPoint("TOPLEFT", 6, -27 - (i - 1) * 18)
        Stripe(row, i)
        row.icon = Icon(row, 14, "")
        row.icon:SetPoint("LEFT", 4, 0)
        row.name = OneLine(row, "GameFontHighlightSmall", 96)
        row.name:SetPoint("LEFT", 23, 0)
        row.bar = UI.Meter(row, 112, 10, 0.3, 0.7, 0.3)
        row.bar:SetPoint("LEFT", 122, 0)
        row.heal = Text(row, "GameFontHighlightSmall")
        row.heal:SetPoint("RIGHT", -42, 0)
        row.share = Text(row, "GameFontNormalSmall")
        row.share:SetPoint("RIGHT", -4, 0)
        box.rows[i] = row
    end
    box.empty = Text(box, "GameFontDisableSmall", HALF - 40)
    box.empty:SetPoint("CENTER")
    function box.Refresh(sum)
        local list = {}
        for i, entry in ipairs(SPELLS) do
            local amount = sum.heal[entry.key] or 0
            if amount > 0 then list[#list + 1] = { entry = entry, amount = amount, index = i } end
        end
        table.sort(list, function(a, b)
            if a.amount ~= b.amount then return a.amount > b.amount end
            return a.index < b.index
        end)
        for i, row in ipairs(box.rows) do
            local item = list[i]
            row:SetShown(item ~= nil)
            if item then
                local entry, color = item.entry, item.entry.color
                row.icon:SetTexture(entry.icon or C_Spell.GetSpellTexture(entry.spell.ids[1]) or entry.spell.icon)
                row.name:SetText(entry.label)
                row.bar:SetStatusBarColor(color[1], color[2], color[3])
                row.bar:SetValue(item.amount / list[1].amount)
                row.heal:SetText(Short(item.amount))
                row.share:SetText(Share(item.amount, sum.total))
            end
        end
        box.empty:SetShown(#list == 0)
        box.empty:SetText("No healing in this time.")
    end
    return box
end

local function CreateRecords(frame, x, y, height)
    local box = Box(frame, x, y, HALF, height, "Your records")
    box.rows = {}
    for i, label in ipairs({ "Most healing in a fight", "Most healing per second", "Best day", "Fights in a row without a death" }) do
        local row = CreateFrame("Frame", nil, box)
        row:SetSize(HALF - 12, 33)
        row:SetPoint("TOPLEFT", 6, -28 - (i - 1) * 34)
        Stripe(row, i)
        local name = Text(row, "GameFontHighlightSmall")
        name:SetPoint("TOPLEFT", 6, -4)
        name:SetText(label)
        row.note = OneLine(row, "GameFontDisableSmall", 220)
        row.note:SetPoint("BOTTOMLEFT", 6, 4)
        row.value = Text(row, "GameFontNormalLarge")
        row.value:SetPoint("RIGHT", -8, 0)
        box.rows[i] = row
    end
    local function Fill(row, value, note, when)
        row.value:SetText(value or "-")
        local fresh = when and date("%Y-%m-%d", when) == date("%Y-%m-%d", time())
        row.note:SetText(not value and "nothing yet" or not when and note
            or (fresh and "|cffffd133today|r" or date("%d.%m.%Y", when)) .. (note and ", " .. note or ""))
    end
    function box.Refresh()
        local stats = ns.Count.Totals()
        local heal, hps, day = stats.best.heal, stats.best.hps, ns.Count.BestDay()
        Fill(box.rows[1], heal and Short(heal.heal), heal and heal.name, heal and heal.time)
        Fill(box.rows[2], hps and PerSecond(hps.heal, hps.seconds), hps and hps.name, hps and hps.time)
        Fill(box.rows[3], day and Short(day.heal), nil, day and day.time)
        Fill(box.rows[4], stats.bestStreak > 0 and stats.bestStreak, "now: " .. stats.streak)
    end
    return box
end

local function ShowFight(row)
    local fight = row.fight
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetText(fight.name)
    if fight.place then GameTooltip:AddLine(fight.place, 1, 0.82, 0) end
    GameTooltip:AddLine(date("%d.%m.%Y %H:%M", fight.time), 0.7, 0.7, 0.7)
    if fight.from then
        GameTooltip:AddLine("From " .. fight.from, 1, 1, 1)
    else
        GameTooltip:AddLine(("%s healing in %s"):format(Short(fight.heal), ns.Trial.Minutes(math.floor(fight.seconds))), 1, 1, 1)
        GameTooltip:AddLine(Share(fight.heal, fight.all) .. " of all healing", 1, 1, 1)
    end
    if fight.boss then GameTooltip:AddLine(fight.won and "Boss fight, won" or "Boss fight, lost", 1, 1, 1) end
    GameTooltip:AddLine(fight.replay and "Click: details, play it again, send it" or "Click: details", 0.5, 0.9, 0.5)
    GameTooltip:Show()
end
ns.ShowFightTip = ShowFight

local function CreateRecent(frame, x, y, height)
    local box = Box(frame, x, y, HALF, height, "Your group fights")
    for _, column in ipairs({ { "healing", -110 }, { "per sec.", -50 }, { "deaths", -10 } }) do
        local text = Text(box, "GameFontDisableSmall")
        text:SetPoint("TOPRIGHT", column[2], -10)
        text:SetText(column[1])
    end
    box.rows = {}
    for i = 1, RECENT_ROWS do
        local row = CreateFrame("Button", nil, box)
        row:SetSize(HALF - 12, 19)
        row:SetPoint("TOPLEFT", 6, -28 - (i - 1) * 19.5)
        Stripe(row, i)
        row:SetScript("OnClick", function() if row.fight then ns.ShowFight(row.fight) end end)
        row.when = Text(row, "GameFontDisableSmall")
        row.when:SetPoint("LEFT", 4, 0)
        row.name = OneLine(row, "GameFontHighlightSmall", 104)
        row.name:SetPoint("LEFT", 74, 0)
        row.heal, row.hps, row.deaths = Text(row, "GameFontHighlightSmall"), Text(row, "GameFontHighlightSmall"), Text(row, "GameFontHighlightSmall")
        row.heal:SetPoint("RIGHT", -104, 0)
        row.hps:SetPoint("RIGHT", -44, 0)
        row.deaths:SetPoint("RIGHT", -4, 0)
        row:SetScript("OnEnter", ShowFight)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        box.rows[i] = row
    end
    box.pager = UI.Pager(box, RECENT_ROWS, 6, 4, function() box.Refresh() end)
    box.empty = Text(box, "GameFontDisableSmall", HALF - 40)
    box.empty:SetPoint("CENTER")
    box.empty:SetText("Heal in a group fight and it shows up here as soon as the fight is over.")
    function box.Refresh()
        local fights = ns.Count.Totals().fights
        local skipped = box.pager.Skip(#fights)
        for i, row in ipairs(box.rows) do
            local fight = fights[#fights + 1 - i - skipped]
            row.fight = fight
            row:SetShown(fight ~= nil)
            if fight then
                row.when:SetText(date("%d.%m. %H:%M", fight.time))
                row.name:SetText(fight.name)
                row.heal:SetText(Short(fight.heal))
                row.hps:SetText(PerSecond(fight.heal, fight.seconds))
                row.deaths:SetText(fight.deaths)
                local color = fight.deaths == 0 and GREEN or RED
                row.deaths:SetTextColor(color[1], color[2], color[3])
            end
        end
        box.empty:SetShown(#fights == 0)
    end
    return box
end

---------------------------------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------------------------------

local function CreateWindow()
    local frame = UI.Window("KeepAliveHealing", "My healing", WIDTH, HEIGHT)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)

    local page = CreateFrame("Frame", nil, frame)
    page:SetAllPoints()
    frame.overview = page
    local function Open(name)
        frame.overview:SetShown(name == "overview")
        frame.fights:SetShown(name == "fights")
        frame.fight:SetShown(name == "fight")
        frame.Refresh()
    end
    function frame.Open(fight)
        frame.fight.Open(fight)
        Open("fight")
    end
    frame.fight = ns.CreateFightPage(frame, WIDTH, function() Open("fights") end)
    frame.fights = ns.CreateFightsPage(frame, WIDTH, HEIGHT, function() Open("overview") end, frame.Open)

    frame.period = 2 -- index into PERIODS
    frame.periods = {}
    for i, period in ipairs({ PERIODS[1], PERIODS[2], PERIODS[3], PERIODS[4] }) do
        local button = UI.Button(page, period[2], 84, function()
            frame.period = i
            frame.Refresh()
        end)
        button:SetPoint("TOPLEFT", LEFT + (i - 1) * 90, -40)
        frame.periods[i] = button
    end
    frame.allFights = UI.Button(page, "Group fights", 110, function() Open("fights") end)
    frame.allFights:SetPoint("TOPRIGHT", -LEFT - 106, -40)
    frame.casts = UI.Button(page, "My casts", 100, function() ns.OpenTrial("", "casts") end)
    frame.casts:SetPoint("TOPRIGHT", -LEFT, -40)

    frame.rank = CreateRank(page, -72)
    frame.tiles = CreateTiles(page, -142)
    frame.chart = CreateChart(page, LEFT, -200, 178)
    frame.spells = CreateSpells(page, LEFT + HALF + GAP, -200, 178)
    frame.records = CreateRecords(page, LEFT, -386, 170)
    frame.recent = CreateRecent(page, LEFT + HALF + GAP, -386, 170)
    frame.note = Text(page, "GameFontDisableSmall", INNER, "LEFT")
    frame.note:SetPoint("BOTTOMLEFT", LEFT, 12)

    function frame.Refresh()
        if frame.fights:IsShown() then return frame.fights.Refresh() end
        if frame.fight:IsShown() then return frame.fight.Refresh() end
        local period = PERIODS[frame.period][1]
        local sum = ns.Count.Summary(period)
        for i, button in ipairs(frame.periods) do button.Look(i == frame.period and "main" or "plain") end
        frame.rank.Refresh()
        frame.tiles.Refresh(sum)
        frame.chart.Refresh(period)
        frame.spells.Refresh(sum)
        frame.records.Refresh()
        frame.recent.Refresh()
        frame.note:SetText(not ns.Count.HasMeter() and "|cffff7366The game's damage meter is not available, so no healing can be counted.|r"
            or "Counted since " .. date("%d.%m.%Y", ns.Count.Totals().since) .. ", after each fight, from the game's damage meter. "
            .. "Fights, deaths and records: only in a group.")
    end
    return frame
end

function ns.HideHealing()
    if window and window:IsShown() then window:Hide() return true end
end

-- show: true opens it, nil switches.
function ns.ToggleHealing(show)
    if not window then
        local ok, frame = ns.Try("healing dashboard", CreateWindow)
        if not ok then return end
        window = frame
    end
    if window:IsShown() and not show then
        window:Hide()
        return
    end
    window:Show()
    ns.Try("healing dashboard", window.Refresh)
end

-- Opens the window at one fight.
function ns.ShowFight(fight)
    ns.ToggleHealing(true)
    if window then ns.Try("healing dashboard", window.Open, fight) end
end

-- After a fight was counted: keeps an open window up to date.
function ns.RefreshHealing()
    if window and window:IsShown() then ns.Try("healing dashboard", window.Refresh) end
end
