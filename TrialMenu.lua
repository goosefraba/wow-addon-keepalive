-- The menu of the healer trial: choose a fight, look at earlier tries, read what each spell is for.
-- The fights come from Trial.LEVELS and the numbers from Trial.Summary(); nothing is decided here.

local _, ns = ...

local UI = ns.UI

UI.WIDTH, UI.HEIGHT = 420, 588
UI.GRADE_COLORS = { S = { 1, 0.82, 0.2 }, A = { 0.4, 1, 0.4 }, B = { 0.4, 0.8, 1 }, C = { 1, 0.7, 0.3 }, D = { 0.7, 0.7, 0.7 } }
local LEFT = 20
local INNER = UI.WIDTH - 2 * LEFT

local Text, Icon = UI.Text, UI.Icon

local function Heading(page, label, y)
    local text = Text(page, "GameFontNormal")
    text:SetPoint("TOPLEFT", LEFT, y)
    text:SetText(label)
    return text
end

local function Page(frame)
    local page = CreateFrame("Frame", nil, frame)
    page:SetAllPoints()
    return page
end

local function SetGrade(text, total)
    local grade = ns.Trial.Grade(total)
    text:SetText(grade)
    text:SetTextColor(unpack(UI.GRADE_COLORS[grade]))
end

---------------------------------------------------------------------------------------------------
-- Page 1: choose a fight
---------------------------------------------------------------------------------------------------

local CARD_HEIGHT, CARD_STEP = 62, 68

local function CreateFightCard(page, index, level, y, play)
    local card = UI.Panel(page, INNER, CARD_HEIGHT, "Button")
    card:SetPoint("TOPLEFT", LEFT, y)
    card:SetScript("OnClick", function() play(index) end)
    Icon(card, 44, level.icon):SetPoint("LEFT", 13, 0)
    local name = Text(card, "GameFontNormalLarge")
    name:SetPoint("TOPLEFT", 74, -8)
    name:SetText(level.name)
    local length = Text(card, "GameFontDisableSmall")
    length:SetPoint("LEFT", name, "RIGHT", 8, 0)
    length:SetText(level.hopeless and "no score" or ns.Trial.Minutes(level.length))
    local about = Text(card, "GameFontHighlightSmall", 210, "LEFT")
    about:SetPoint("TOPLEFT", 74, -28)
    about:SetText(level.about)
    card.grade = Text(card, "GameFontNormalHuge")
    card.grade:SetPoint("TOP", card, "TOPRIGHT", -42, -9)
    card.best = Text(card, "GameFontHighlightSmall")
    card.best:SetPoint("BOTTOM", card, "BOTTOMRIGHT", -42, 9)
    return card
end

local function CreateFights(frame, actions)
    local page = Page(frame)
    page.cards = {}
    local y, group = -70, nil
    for i, level in ipairs(ns.Trial.LEVELS) do
        if level.group ~= group then
            group = level.group
            Heading(page, group, y)
            y = y - 20
        end
        page.cards[i] = CreateFightCard(page, i, level, y, actions.play)
        y = y - CARD_STEP
    end

    page.hints = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
    page.hints:SetSize(24, 24)
    page.hints:SetPoint("TOPLEFT", LEFT, y - 4)
    page.hints:SetScript("OnClick", function(self) actions.setHints(self:GetChecked() and true or false) end)
    local label = Text(page, "GameFontHighlight")
    label:SetPoint("LEFT", page.hints, "RIGHT", 4, 0)
    label:SetText("Show me what to do (not counted)")

    local function PlayCode()
        page.code:ClearFocus()
        actions.playCode(page.code:GetText())
    end
    local friend = Text(page, "GameFontHighlight")
    friend:SetPoint("TOPLEFT", LEFT + 4, y - 43)
    friend:SetText("Play a friend's fight, code:")
    page.code = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
    page.code:SetSize(90, 22)
    page.code:SetPoint("TOPLEFT", 215, y - 38)
    page.code:SetAutoFocus(false)
    page.code:SetMaxLetters(8)
    page.code:SetScript("OnEnterPressed", PlayCode)
    page.code:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    UI.Button(page, "Play", 80, PlayCode, "main"):SetPoint("TOPLEFT", 320, y - 37)
    local explain = Text(page, "GameFontDisableSmall", INNER - 8, "LEFT")
    explain:SetPoint("TOPLEFT", LEFT + 4, y - 67)
    explain:SetText("Same code, same fight: compare your scores. The code is on the result card and in My stats, ready to copy.")

    local coach = UI.Panel(page, INNER, 88)
    coach:SetPoint("BOTTOMLEFT", LEFT, 18)
    page.coachTitle = Text(coach, "GameFontNormal")
    page.coachTitle:SetPoint("TOPLEFT", 12, -12)
    page.coach = Text(coach, "GameFontHighlightSmall", INNER - 24, "LEFT")
    page.coach:SetPoint("TOPLEFT", 12, -32)
    page.coach:SetSpacing(2)

    function page.Refresh()
        page.hints:SetChecked(actions.hints())
        for i, card in ipairs(page.cards) do
            local best, hopeless = actions.best(i), ns.Trial.LEVELS[i].hopeless
            card.best:SetText(not best and "not played" or hopeless and "longest " .. ns.Trial.Minutes(best) or "best " .. best)
            if best and not hopeless then SetGrade(card.grade, best) else card.grade:SetText("") end
        end
        local summary = ns.Trial.Summary(actions.history())
        if summary.weakest then
            page.coachTitle:SetText("Work on: " .. summary.weakest.label)
            page.coach:SetText(summary.weakest.tip)
        elseif summary.count > 0 then
            page.coachTitle:SetText("Nothing left to teach you here")
            page.coach:SetText("Try a harder fight, or send a friend your code.")
        else
            page.coachTitle:SetText("Keep five players alive")
            page.coach:SetText("You are scored on decisions, not on gear: who you heal, with what, how fast, and how much mana you waste. "
                .. "New here? Start with Warm-up and the hints.")
        end
    end
    return page
end

---------------------------------------------------------------------------------------------------
-- Page 2: earlier tries
---------------------------------------------------------------------------------------------------

local CHART_HEIGHT, RECENT_ROWS = 64, 8
local LINE = 0.9 -- height of the line in the chart: an S, or your longest time
local SURVIVED_COLOR = { 0.9, 0.45, 0.35 }

local function CreateTile(page, index, label, y)
    local width = (INNER - 3 * 8) / 4
    local tile = UI.Panel(page, width, 46)
    tile:SetPoint("TOPLEFT", LEFT + (index - 1) * (width + 8), y or -100)
    tile.value = Text(tile, "GameFontNormalLarge")
    tile.value:SetPoint("TOP", 0, -6)
    local text = Text(tile, "GameFontDisableSmall")
    text:SetPoint("BOTTOM", 0, 5)
    text:SetText(label)
    tile.label = text
    return tile
end

local function CreateChart(page)
    local chart = UI.Panel(page, INNER, CHART_HEIGHT + 12)
    chart:SetPoint("TOPLEFT", LEFT, -172)
    local top = chart:CreateTexture(nil, "ARTWORK")
    top:SetPoint("BOTTOMLEFT", 6, 6 + CHART_HEIGHT * LINE)
    top:SetSize(INNER - 12, 1)
    top:SetColorTexture(1, 0.82, 0.2, 0.35)
    chart.bars = {}
    local step = (INNER - 12) / ns.Trial.CHART
    for i = 1, ns.Trial.CHART do
        local bar = chart:CreateTexture(nil, "OVERLAY")
        bar:SetPoint("BOTTOMLEFT", 6 + (i - 1) * step, 6)
        bar:SetSize(step - 3, 1)
        chart.bars[i] = bar
    end
    return chart
end

-- A click shows the try again as a card, a click on its code copies that.
local function CreateRecentRow(page, index, show, copy)
    local row = CreateFrame("Button", nil, page)
    row:SetSize(INNER, 19)
    row:SetPoint("TOPLEFT", LEFT, -382 - (index - 1) * 20)
    if index % 2 == 1 then
        local back = row:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints()
        back:SetColorTexture(1, 1, 1, 0.04)
    end
    local light = row:CreateTexture(nil, "HIGHLIGHT")
    light:SetAllPoints()
    light:SetColorTexture(0.6, 1, 0.6, 0.12)
    local function Column(x)
        local text = Text(row, "GameFontHighlightSmall")
        text:SetPoint("LEFT", x, 0)
        return text
    end
    row.when, row.name, row.grade, row.total, row.note = Column(6), Column(96), Column(190), Column(212), Column(250)
    row.copy = CreateFrame("Button", nil, row)
    row.copy:SetSize(76, 19)
    row.copy:SetPoint("RIGHT")
    local mark = row.copy:CreateTexture(nil, "HIGHLIGHT")
    mark:SetAllPoints()
    mark:SetColorTexture(0.6, 1, 0.6, 0.25)
    row.copy:SetScript("OnClick", function() copy(row.code) end)
    row.copy:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Copy this code")
        GameTooltip:AddLine("A friend who plays it gets exactly the same fight.", 1, 1, 1)
        GameTooltip:Show()
    end)
    row.copy:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row.codeText = Text(row.copy, "GameFontHighlightSmall")
    row.codeText:SetPoint("RIGHT", -6, 0)
    row:SetScript("OnClick", function() show(row.entry) end)
    return row
end

local function CreateStats(frame, actions)
    local page = Page(frame)
    local shownLevel -- nil: all fights

    page.filters = {}
    local choices = { { name = "All scored" } }
    for i, level in ipairs(ns.Trial.LEVELS) do choices[i + 1] = { name = level.name, level = i } end
    local width = math.floor((INNER - (#choices - 1) * 6) / #choices)
    for i, choice in ipairs(choices) do
        page.filters[i] = UI.Button(page, choice.name, width, function()
            page.Choose(choice.level)
            page.Refresh()
        end)
        page.filters[i]:SetPoint("TOPLEFT", LEFT + (i - 1) * (width + 6), -68)
    end

    page.tiles = {}
    for i = 1, 4 do page.tiles[i] = CreateTile(page, i, "") end
    page.chartTitle = Heading(page, "", -154)
    page.chart = CreateChart(page)

    Heading(page, "Average of your last " .. ns.Trial.RECENT .. " fights", -256)
    page.meters = {}
    for i = 1, #ns.Trial.PARTS do
        local y = -274 - (i - 1) * 17
        local label = Text(page, "GameFontHighlightSmall")
        label:SetPoint("TOPLEFT", LEFT + 6, y)
        page.meters[i] = UI.Meter(page, 190, 12, 0.3, 0.7, 0.3)
        page.meters[i]:SetPoint("TOPLEFT", LEFT + INNER - 190, y)
        page.meters[i].label = label
    end

    page.recent = Heading(page, "", -366)
    page.rows = {}
    for i = 1, RECENT_ROWS do page.rows[i] = CreateRecentRow(page, i, actions.showPast, function(code) page.copyBox.Copy(code) end) end
    page.copyBox = UI.TextBox(page, 260)
    page.copyBox:SetPoint("CENTER", 0, -60)

    page.pager = UI.Pager(page, RECENT_ROWS, LEFT, 16, function() page.Refresh() end)

    function page.Choose(level) shownLevel, page.pager.skipped = level, 0 end

    local SCORED, SURVIVED = { "fights", "best", "average", "wipes" }, { "tries", "longest", "average", "last try" }

    function page.Refresh()
        local summary = ns.Trial.Summary(actions.history(), shownLevel)
        -- Nobody wins such a fight: times instead of scores, and who fell instead of a grade.
        local hopeless = shownLevel and ns.Trial.LEVELS[shownLevel].hopeless
        local Show = hopeless and ns.Trial.Minutes or tostring
        for i, tile in ipairs(page.tiles) do tile.label:SetText((hopeless and SURVIVED or SCORED)[i]) end
        page.chartTitle:SetText(hopeless and "Your last " .. ns.Trial.CHART .. " tries, the line is your longest"
            or "Your last " .. ns.Trial.CHART .. " scores, newest on the right")
        for i, button in ipairs(page.filters) do 
            local on = shownLevel == choices[i].level
            button:SetEnabled(not on)
            button.Look(on and "main" or "plain")
        end
        local played = summary.count > 0
        page.tiles[1].value:SetText(summary.count)
        -- The longest time was saved before the tries themselves were.
        local best = hopeless and math.max(summary.best, actions.best(shownLevel) or 0) or summary.best
        page.tiles[2].value:SetText(best > 0 and Show(best) or played and Show(0) or "-")
        page.tiles[3].value:SetText(played and Show(summary.average) or "-")
        page.tiles[4].value:SetText(not hopeless and summary.wipes or played and Show(summary.latest[1].total) or "-")
        for i, bar in ipairs(page.chart.bars) do
            local total = summary.scores[i]
            bar:SetShown(total ~= nil)
            if total then
                local c = not hopeless and UI.GRADE_COLORS[ns.Trial.Grade(total)]
                    or total >= best and UI.GRADE_COLORS.S or SURVIVED_COLOR
                bar:SetColorTexture(c[1], c[2], c[3], 0.85)
                bar:SetHeight(math.max(2, CHART_HEIGHT * (hopeless and LINE * total / math.max(1, best) or total / 100)))
            end
        end
        local row = 0
        for _, part in ipairs(ns.Trial.PARTS) do
            if not (hopeless and part.key == "alive") then
                row = row + 1
                local value, meter = summary.parts[part.key], page.meters[row]
                meter.label:SetText(part.label)
                meter:SetValue((value or 0) / 100)
                meter.text:SetText(value or "-")
                if summary.weakest == part then meter:SetStatusBarColor(0.9, 0.6, 0.2)
                else meter:SetStatusBarColor(0.3, 0.7, 0.3) end
            end
        end
        for i, meter in ipairs(page.meters) do
            meter:SetShown(i <= row)
            meter.label:SetShown(i <= row)
        end
        page.recent:SetText(played and "Your fights: click one for its result, or its code to copy it"
            or "Nothing here yet. Finish a fight without hints and it shows up here.")
        local skipped = page.pager.Skip(summary.count)
        for i, row in ipairs(page.rows) do
            local entry = summary.latest[skipped + i]
            row:SetShown(entry ~= nil)
            if entry then
                row.code, row.entry = entry.code, entry
                row.codeText:SetText(entry.code)
                row.when:SetText(date("%d.%m. %H:%M", entry.time))
                row.name:SetText(ns.Trial.LEVELS[entry.level].name)
                if hopeless then row.grade:SetText("") else SetGrade(row.grade, entry.total) end
                row.total:SetText(Show(entry.total))
                row.note:SetText(hopeless and (type(entry.fallen) == "string" and entry.fallen or "") or entry.wipe and "wipe" or entry.deaths == 0 and "nobody died"
                    or entry.deaths == 1 and "1 death" or entry.deaths .. " deaths")
            end
        end
    end
    return page
end

---------------------------------------------------------------------------------------------------
-- Page 3: what you cast, in real play and in the trials
---------------------------------------------------------------------------------------------------

local SOURCES = { { "real", "Real play" }, { "trials", "Trials" } }
local CAST_STEP = 24
local CASTS_AT, HEALING_AT = LEFT + INNER - 84, LEFT + INNER - 6 -- right edges of the two columns

local function CreateCastRow(page, index, label, spell)
    local row = CreateFrame("Frame", nil, page)
    row:SetSize(INNER, CAST_STEP)
    row:SetPoint("TOPLEFT", LEFT, -122 - (index - 1) * CAST_STEP)
    if index % 2 == 1 then
        local back = row:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints()
        back:SetColorTexture(1, 1, 1, 0.04)
    end
    Icon(row, 18, C_Spell.GetSpellTexture(spell.ids[1]) or spell.icon):SetPoint("LEFT", 4, 0)
    local name = Text(row, "GameFontHighlightSmall")
    name:SetPoint("LEFT", 28, 0)
    name:SetText(label)
    row.bar = UI.Meter(row, 100, 10, 0.3, 0.7, 0.3)
    row.bar:SetPoint("LEFT", 152, 0)
    row.casts = Text(row, "GameFontHighlightSmall")
    row.casts:SetPoint("RIGHT", row, "LEFT", CASTS_AT - LEFT, 0)
    row.heal = Text(row, "GameFontHighlightSmall")
    row.heal:SetPoint("RIGHT", row, "LEFT", HEALING_AT - LEFT, 0)
    return row
end

local function Share(part, all)
    return all > 0 and math.floor(part / all * 100 + 0.5) .. "%" or "-"
end

local function CreateCasts(frame, actions)
    local page = Page(frame)
    local source -- "real" or "trials"; until you choose, real play if there is any

    page.sources = {}
    for i, entry in ipairs(SOURCES) do
        page.sources[i] = UI.Button(page, entry[2], (INNER - 6) / 2, function()
            source = entry[1]
            page.Refresh()
        end)
        page.sources[i]:SetPoint("TOPLEFT", LEFT + (i - 1) * (INNER + 6) / 2, -68)
    end

    page.total = Heading(page, "", -104)
    for _, column in ipairs({ { "casts", CASTS_AT }, { "healing", HEALING_AT } }) do
        local text = Text(page, "GameFontDisableSmall")
        text:SetPoint("TOPRIGHT", page, "TOPLEFT", column[2], -106)
        text:SetText(column[1])
    end
    local list = { { "rejuv", "Rejuvenation", ns.SPELLS[1] }, { "regrowth", "Regrowth", ns.SPELLS[2] },
        { "wild", "Wild Growth", ns.SPELLS[3] }, { "swift", "Swiftmend", ns.SWIFTMEND },
        { "touch", "Healing Touch", ns.SPELLS[4] }, { "small", "Small Healing Touch", ns.SPELLS[4] },
        { "tranq", "Tranquility", ns.GROUP[2] }, { "innervate", "Innervate", ns.GROUP[4] } }
    page.rows = {}
    for i, entry in ipairs(list) do page.rows[entry[1]] = CreateCastRow(page, i, entry[2], entry[3]) end

    Heading(page, "Bloom", -326)
    page.tiles = {}
    for i, label in ipairs({ "blooms", "renewed early", "ran out", "of your healing" }) do
        page.tiles[i] = CreateTile(page, i, label, -344)
    end
    page.about = Text(page, "GameFontHighlightSmall", INNER, "LEFT")
    page.about:SetPoint("TOPLEFT", LEFT, -402)
    page.about:SetSpacing(3)
    page.note = Text(page, "GameFontDisableSmall", INNER, "LEFT")
    page.note:SetPoint("TOPLEFT", LEFT, -462)
    page.note:SetSpacing(3)

    -- Two clicks, so nobody loses the numbers by accident.
    local armed = 0
    local function Disarm()
        armed = 0
        page.reset:SetText("Start over")
    end
    page.reset = UI.Button(page, "Start over", 90, function()
        if GetTime() < armed then
            Disarm()
            ns.Count.Reset()
            page.Refresh()
        else
            armed = GetTime() + 3
            page.reset:SetText("Click again")
            C_Timer.After(3, Disarm)
        end
    end)
    page.reset:SetPoint("BOTTOMRIGHT", -LEFT, 14)

    function page.Refresh()
        local real = ns.Count.Totals()
        if not source and next(real.casts) then source = "real" end
        local isReal = source == "real"
        local totals = isReal and real or ns.Trial.Totals(actions.history())
        for i, entry in ipairs(SOURCES) do page.sources[i].Look((entry[1] == "real") == isReal and "main" or "plain") end

        local casts, most, healing = 0, 1, 0
        for key in pairs(page.rows) do
            local n = totals.casts[key] or 0
            casts, most = casts + n, math.max(most, n)
        end
        for _, amount in pairs(totals.heal) do healing = healing + amount end
        page.total:SetText(casts == 0 and "Nothing counted yet" or casts == 1 and "1 spell" or casts .. " spells")
        for key, row in pairs(page.rows) do
            local n = totals.casts[key] or 0
            row.bar:SetValue(n / most)
            row.casts:SetText(n)
            row.heal:SetText(key == "innervate" and "" or Share(totals.heal[key] or 0, healing))
        end
        -- The damage meter does not tell the ranks apart.
        if isReal and healing > 0 then page.rows.small.heal:SetText("see above") end

        local ended = totals.blooms + totals.renewed
        page.tiles[1].value:SetText(totals.blooms)
        page.tiles[2].value:SetText(totals.renewed)
        page.tiles[3].value:SetText(Share(totals.blooms, ended))
        page.tiles[4].value:SetText(Share(totals.heal.bloom or 0, healing))
        page.about:SetText("When your Rejuvenation or Regrowth runs out, Bloom heals once more. Renewing too early throws that away."
            .. (totals.cancelled and totals.cancelled > 0 and "\nCasts you cancelled: " .. totals.cancelled or ""))
        page.note:SetText(isReal and "Since " .. date("%d.%m.%Y", totals.since) .. ". Blooms are worked out from your casts, the game does not "
            .. "show them. Healing comes from the game's damage meter" .. (healing > 0 and "." or ": nothing recorded there yet.") .. " Start over also empties My healing."
            or totals.fights .. (totals.fights == 1 and " fight" or " fights") .. " counted, without practice fights and those before version 0.10.")
        page.reset:SetShown(isReal)
    end
    return page
end

---------------------------------------------------------------------------------------------------
-- Page 4: what each spell is for
---------------------------------------------------------------------------------------------------

local function CreateGuide(frame)
    local page = Page(frame)
    local hot, group = ns.SPELLS, ns.GROUP
    local guide = {
        { hot[1], "Instant. First answer to steady damage. Keep it on the tank." },
        { hot[2], "2 seconds. Heals at once: for someone in danger." },
        { ns.SWIFTMEND, "Right-click a running HoT. Instant, every 15 seconds." },
        { hot[4], "Left click: big, 3 seconds. Right click: small, 2 seconds." },
        { hot[3], "3 seconds. Three or more hurt, or AoE damage is coming." },
        { group[2], "Once per fight. Three or more in danger." },
        { group[4], "Once per fight, at half mana: gives back the other half." },
    }
    for i, line in ipairs(guide) do
        local y = -72 - (i - 1) * 39
        local spell = line[1]
        Icon(page, 32, C_Spell.GetSpellTexture(spell.ids[1]) or spell.icon):SetPoint("TOPLEFT", LEFT, y)
        local name = Text(page, "GameFontNormal")
        name:SetPoint("TOPLEFT", LEFT + 42, y - 2)
        name:SetText(spell.label)
        local text = Text(page, "GameFontHighlightSmall", INNER - 46, "LEFT")
        text:SetPoint("TOPLEFT", LEFT + 42, y - 18)
        text:SetText(line[2])
    end
    Heading(page, "How you are scored", -352)
    for i, part in ipairs(ns.Trial.PARTS) do
        local y = -371 - (i - 1) * 17
        local weight = Text(page, "GameFontNormalSmall", 36, "RIGHT")
        weight:SetPoint("TOPLEFT", LEFT, y)
        weight:SetText(part.weight .. "%")
        local label = Text(page, "GameFontHighlightSmall")
        label:SetPoint("TOPLEFT", LEFT + 46, y)
        label:SetText(part.label)
    end
    local watch = Text(page, "GameFontHighlightSmall", INNER, "LEFT")
    watch:SetPoint("TOPLEFT", LEFT, -466)
    watch:SetSpacing(3)
    watch:SetText("The orange warning at the top tells you about big hits before they land. Small scratches have no warning "
        .. "and can wait. An orange ! marks who is about to be hit. Spells are simplified: everyone heals for the same amounts.")
    function page.Refresh() end
    return page
end

---------------------------------------------------------------------------------------------------
-- Tabs
---------------------------------------------------------------------------------------------------

local TABS = { { "fights", "Fights" }, { "stats", "My stats" }, { "casts", "My casts" }, { "guide", "Spell guide" } }

local function CreateTab(parent, index, label, onClick)
    local width = INNER / #TABS
    local tab = CreateFrame("Button", nil, parent)
    tab:SetSize(width, 24)
    tab:SetPoint("TOPLEFT", LEFT + (index - 1) * width, -34)
    tab.text = Text(tab, "GameFontNormal")
    tab.text:SetPoint("CENTER")
    tab.text:SetText(label)
    tab.line = tab:CreateTexture(nil, "ARTWORK")
    tab.line:SetPoint("BOTTOMLEFT")
    tab.line:SetSize(width, 2)
    local light = tab:CreateTexture(nil, "HIGHLIGHT")
    light:SetAllPoints()
    light:SetColorTexture(0.6, 1, 0.6, 0.12)
    tab:SetScript("OnClick", onClick)
    return tab
end

-- actions: play(level), playCode(code), showPast(entry), best(level), history(), hints(), setHints(on), open(page)
-- Returns the pages by name; menu.Show(name) shows one of them, or none.
function ns.CreateTrialMenu(frame, actions)
    local menu = { pages = { fights = CreateFights(frame, actions), stats = CreateStats(frame, actions), casts = CreateCasts(frame, actions), guide = CreateGuide(frame) } }
    menu.bar = CreateFrame("Frame", nil, frame)
    menu.bar:SetAllPoints()
    menu.tabs = {}
    for i, tab in ipairs(TABS) do
        menu.tabs[i] = CreateTab(menu.bar, i, tab[2], function() actions.open(tab[1]) end)
    end
    function menu.Show(name)
        for key, page in pairs(menu.pages) do page:SetShown(key == name) end
        menu.bar:SetShown(menu.pages[name] ~= nil)
        if not menu.pages[name] then return end
        for i, tab in ipairs(TABS) do
            local on = tab[1] == name
            menu.tabs[i].line:SetColorTexture(0.5, 0.9, 0.5, on and 1 or 0.2)
            menu.tabs[i].text:SetTextColor(on and 1 or 0.6, on and 1 or 0.6, on and 1 or 0.6)
        end
        menu.pages[name].Refresh()
    end
    return menu
end
