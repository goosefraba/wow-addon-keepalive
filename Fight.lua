-- One real group fight in the "My healing" window: what happened, how it was healed again, and what you can do
-- with it: play it, send it, watch how a friend healed it. Opened from the list in Fights.lua.

local _, ns = ...

local UI = ns.UI
local Text = UI.Text

local LEFT, GAP = 20, 8
local ROW, DAMAGE_ROWS, RUN_ROWS = 22, 10, 8
local BOXES_TOP, BOXES_HEIGHT = -196, 258
local GREEN, RED, GOLD, WHITE, GREY = { 0.5, 0.9, 0.5 }, { 1, 0.45, 0.4 }, { 1, 0.82, 0.2 }, { 1, 1, 1 }, { 0.7, 0.7, 0.7 }

local function Color(text, color) text:SetTextColor(color[1], color[2], color[3]) end

local function Box(page, x, width, title)
    local box = UI.Panel(page, width, BOXES_HEIGHT)
    box:SetPoint("TOPLEFT", x, BOXES_TOP)
    box.title = Text(box, "GameFontNormal")
    box.title:SetPoint("TOPLEFT", 10, -8)
    box.title:SetText(title)
    box.empty = Text(box, "GameFontDisableSmall", width - 50, "CENTER")
    box.empty:SetPoint("CENTER")
    box.rows = {}
    return box
end

local function Row(box, i, width, height)
    height = height or ROW
    local row = CreateFrame("Frame", nil, box)
    row:SetSize(width - 12, height)
    row:SetPoint("TOPLEFT", 6, -30 - (i - 1) * height)
    box.rows[i] = row
    return row
end

local function CreateTiles(page, width)
    local tiles, wide = {}, (width - 5 * GAP) / 6
    for i = 1, 6 do
        local tile = UI.Panel(page, wide, 46)
        tile:SetPoint("TOPLEFT", LEFT + (i - 1) * (wide + GAP), -138)
        tile.value = Text(tile, "GameFontNormalLarge")
        tile.value:SetPoint("TOP", 0, -6)
        tile.label = Text(tile, "GameFontDisableSmall")
        tile.label:SetPoint("BOTTOM", 0, 5)
        tiles[i] = tile
    end
    function tiles.Set(i, label, value, color)
        tiles[i].label:SetText(label)
        tiles[i].value:SetText(value)
        Color(tiles[i].value, color or WHITE)
    end
    return tiles
end

local function CreateDamage(page, width)
    local box = Box(page, LEFT, width, "Who took the damage")
    box.pager = UI.Pager(box, DAMAGE_ROWS, 6, 4, function() page.Refresh() end)
    box.pager.newer:SetText("Prev")
    box.pager.older:SetText("Next")
    for i = 1, DAMAGE_ROWS do
        local row = Row(box, i, width, 20)
        row.name = Text(row, "GameFontHighlightSmall")
        row.name:SetPoint("LEFT", 5, 0)
        row.bar = UI.Meter(row, 110, 12, 0.75, 0.4, 0.3)
        row.bar:SetPoint("LEFT", 104, 0)
        row.died = Text(row, "GameFontDisableSmall")
        row.died:SetPoint("RIGHT", -5, 0)
        Color(row.died, RED)
    end
    function box.Refresh(replay)
        local took, all, order = {}, 0, {}
        for _, hit in ipairs(replay and replay.hits or {}) do took[hit.who], all = (took[hit.who] or 0) + hit.damage, all + hit.damage end
        for who in ipairs(replay and replay.players or {}) do
            took[who] = took[who] or 0
            order[#order + 1] = who
        end
        local skipped = box.pager.Skip(#order)
        table.sort(order, function(a, b) return took[a] > took[b] or took[a] == took[b] and a < b end)
        for i, row in ipairs(box.rows) do
            local who = order[skipped + i]
            row:SetShown(who ~= nil)
            if who then
                local player = replay.players[who]
                row.name:SetText(player.name)
                row.bar:SetValue(took[who] / math.max(1, took[order[1]]))
                row.bar.text:SetText(took[who] > 0 and math.floor(took[who] / all * 100 + 0.5) .. "%" or "No data")
                row.died:SetText(player.died and "died at " .. ns.Trial.Minutes(player.died) or "")
            end
        end
        box.empty:SetShown(#order == 0)
    end
    return box
end

local function CreateRuns(page, x, width, watch)
    local box = Box(page, x, width, "Healed again")
    for i = 1, RUN_ROWS do
        local row = Row(box, i, width)
        row.name = Text(row, "GameFontHighlightSmall", 124, "LEFT")
        row.name:SetWordWrap(false)
        row.name:SetPoint("LEFT", 5, 0)
        row.grade = Text(row, "GameFontNormal")
        row.grade:SetPoint("LEFT", 134, 0)
        row.total = Text(row, "GameFontHighlightSmall")
        row.total:SetPoint("LEFT", 154, 0)
        row.note = Text(row, "GameFontDisableSmall")
        row.note:SetPoint("LEFT", 182, 0)
        row.watch = UI.Button(row, "Watch", 60, function() watch(row.run) end)
        row.watch:SetHeight(18)
        row.watch:SetPoint("RIGHT", -2, 0)
    end
    function box.Refresh(fight)
        local runs = fight.runs or {}
        for i, row in ipairs(box.rows) do
            local run = runs[i]
            row.run = run
            row:SetShown(run ~= nil)
            if run then
                local grade = ns.Trial.Grade(run.total)
                row.name:SetText(run.name)
                row.grade:SetText(grade)
                row.grade:SetTextColor(unpack(UI.GRADE_COLORS[grade]))
                row.total:SetText(run.total)
                row.note:SetText(run.wipe and "wipe" or run.deaths == 0 and "nobody died" or run.deaths == 1 and "1 death" or run.deaths .. " deaths")
            end
        end
        box.empty:SetShown(#runs == 0)
        box.empty:SetText(fight.replyTo and "Play it, then send your result to " .. fight.from .. "."
            or fight.from and "Play it, then copy your result to share it."
            or "Play this fight again, or send it to a friend. What they send back shows up here, and you can watch how they healed it.")
    end
    return box
end

-- All buttons and the field for a name, below the boxes.
local function CreateActions(page, width)
    local y = BOXES_TOP - BOXES_HEIGHT - 12
    page.play = UI.Button(page, "Play this fight", 150, function() page.Play(false) end, "main")
    page.play:SetPoint("TOPLEFT", LEFT, y)
    page.practice = UI.Button(page, "Practice with hints", 140, function() page.Play(true) end)
    page.practice:SetPoint("TOPLEFT", LEFT + 158, y)
    page.sendBack = UI.Button(page, "", 190, function()
        local mine = ns.Share.MyRun(page.fight)
        if not mine then return end
        if page.fight.replyTo then ns.Share.Send(mine.code, page.fight.replyTo, "your best result")
        else page.copyBox.Copy(mine.code) end
    end)
    page.sendBack:SetPoint("TOPRIGHT", -LEFT, y)

    local label = Text(page, "GameFontHighlight")
    label:SetPoint("TOPLEFT", LEFT, y - 42)
    label:SetText("Let a friend try it:")
    page.label = label
    page.toGroup = UI.Button(page, "Send to my group", 130, function() ns.Share.Send(page.fight.replay, nil, "the fight") end)
    page.toGroup:SetPoint("TOPLEFT", LEFT + 128, y - 36)
    page.name = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
    page.name:SetSize(150, 22)
    page.name:SetPoint("TOPLEFT", LEFT + 276, y - 37)
    page.name:SetAutoFocus(false)
    page.name:SetMaxLetters(48)
    local function ToPlayer()
        page.name:ClearFocus()
        ns.Share.Send(page.fight.replay, page.name:GetText(), "the fight")
    end
    page.name:SetScript("OnEnterPressed", ToPlayer)
    page.name:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    page.toPlayer = UI.Button(page, "Send to this player", 130, ToPlayer)
    page.toPlayer:SetPoint("TOPLEFT", LEFT + 434, y - 36)
    page.copyCode = UI.Button(page, "Copy code", 90, function() page.copyBox.Copy(page.fight.replay) end)
    page.copyCode:SetPoint("TOPRIGHT", -LEFT, y - 36)
    page.copyBox = UI.TextBox(page, 360)
    page.copyBox:SetPoint("CENTER", 0, -60)

    page.note = Text(page, "GameFontDisableSmall", width, "LEFT")
    page.note:SetPoint("TOPLEFT", LEFT, y - 70)
    page.note:SetSpacing(2)
end

local function Explanation(replay)
    if not replay then return "" end
    local timing = replay.rough and "Some hit times are simulated." or "Uses recorded hit times."
    return timing .. " Hit sizes and other healers' choices are estimates. Everyone starts at full health."
        .. (replay.incomplete and " Some damage could not be matched reliably." or "")
        .. (replay.partial and " Only part of the fight was recorded." or "")
end

-- A name the game shows right now, to fill in the field.
local function TargetName()
    if not (UnitExists("target") and UnitIsPlayer("target")) then return nil end
    return (ns.Count.ReadableName("target"))
end

function ns.CreateFightPage(frame, width, back)
    local page = CreateFrame("Frame", nil, frame)
    page:SetAllPoints()
    page:Hide()
    local inner = width - 2 * LEFT
    local half = (inner - GAP) / 2
    page.back = UI.Button(page, "Back to the list", 120, back)
    page.back:SetPoint("TOPRIGHT", -LEFT, -40)
    page.title = Text(page, "GameFontNormalHuge", inner - 140, "LEFT")
    page.title:SetWordWrap(false)
    page.title:SetPoint("TOPLEFT", LEFT, -46)
    page.about = Text(page, "GameFontHighlightSmall", inner, "LEFT")
    page.about:SetPoint("TOPLEFT", LEFT, -78)
    page.about:SetWordWrap(false)
    page.quality = Text(page, "GameFontNormalSmall")
    page.quality:SetPoint("TOPRIGHT", -LEFT, -102)
    page.result = Text(page, "GameFontNormal")
    page.result:SetPoint("TOPLEFT", LEFT, -100)
    page.tiles = CreateTiles(page, inner)
    page.damage = CreateDamage(page, half)
    page.runs = CreateRuns(page, LEFT + half + GAP, half, function(run) ns.PlayReal(page.fight, false, run) end)
    CreateActions(page, inner)
    function page.Play(hints) ns.PlayReal(page.fight, hints) end

    page.deaths = UI.Button(page, "Deaths", 82, function() page.review.Open("deaths") end)
    page.mana = UI.Button(page, "Mana", 76, function() page.review.Open("mana") end)
    page.mana:SetPoint("TOPRIGHT", -LEFT - 126, -40)
    page.review = ns.CreateReviewPage(page, width)
    function page.Open(fight)
        page.review:Hide()
        page.fight = fight
        page.damage.pager.skipped = 0
        page.name:SetText(TargetName() or "")
    end

    function page.Refresh()
        local fight = page.fight
        local replay = fight.replay and ns.Replay.Decode(fight.replay) or nil
        local mana = ns.db.manaReview and fight.review and fight.review.mana
        local deaths = ns.db.deathReview and fight.review and fight.review.deaths
        if page.review:IsShown() and ((not mana and page.review.mana:IsShown()) or (not deaths and page.review.deaths:IsShown())) then
            page.review:Hide()
        end
        page.mana:SetShown(mana and true or false)
        page.deaths:SetShown(deaths and true or false)
        page.deaths:ClearAllPoints()
        page.deaths:SetPoint("TOPRIGHT", -LEFT - 126 - (mana and 82 or 0), -40)
        page.title:SetWidth(inner - 140 - (mana and 82 or 0) - (deaths and 88 or 0))
        page.title:SetText(fight.name)
        Color(page.title, fight.boss and GOLD or WHITE)
        page.about:SetText((fight.replyTo and fight.from .. " sent you this fight, " or fight.from and "Pasted code, " or "") .. date("%d.%m.%Y %H:%M", fight.time) .. (fight.place and ", " .. fight.place or ""))
        page.quality:SetText(replay and ((replay.partial and "Partial reconstruction" or "Reconstruction")
            .. (replay.incomplete and "  /  uncertain damage" or "")
            .. (replay.rough and "  /  simulated timing" or "  /  recorded timing")) or "")
        page.result:SetText(fight.unresolved and "Outcome unknown" or fight.boss and (fight.won and "Boss defeated" or "The boss won") or fight.deaths == 0 and "Nobody died" or "")
        Color(page.result, (fight.won or not fight.boss) and GREEN or RED)

        local tiles, Short = page.tiles, ns.ShortNumber
        tiles.Set(1, "length", ns.Trial.Minutes(math.floor(fight.seconds)))
        tiles.Set(2, "players", replay and #replay.players or "-")
        tiles.Set(3, "deaths", fight.deaths, fight.deaths == 0 and GREEN or RED)
        local mine = not fight.from
        tiles.Set(4, "your healing", mine and Short(fight.heal) or "-")
        tiles.Set(5, "per second", mine and fight.seconds > 0 and Short(fight.heal / fight.seconds) or "-")
        tiles.Set(6, "of all healing", mine and fight.all > 0 and math.floor(fight.heal / fight.all * 100 + 0.5) .. "%" or "-")

        page.damage.Refresh(replay)
        page.damage.empty:SetText("This fight cannot be played again: " .. (fight.why or "it was not recorded, or it is too old") .. ".")
        page.runs.Refresh(fight)
        for _, part in ipairs({ page.play, page.practice, page.label, page.toGroup, page.name, page.toPlayer, page.copyCode }) do part:SetShown(replay ~= nil) end
        page.runs:SetShown(replay ~= nil)
        local answer = replay and fight.from and ns.Share.MyRun(fight)
        page.sendBack:SetShown(answer and true or false)
        page.sendBack:SetText(fight.replyTo and (#fight.from <= 16 and "Send to " .. fight.from or "Send result to sender") or "Copy result")
        page.note:SetText(Explanation(replay))
        Color(page.note, GREY)
    end
    return page
end
