-- Local details of a single group fight.
local _, ns = ...
local UI, Review = ns.UI, ns.Review
local GREEN, RED, GREY, GOLD = { 0.56, 0.93, 0.63 }, { 1, 0.55, 0.44 }, { 0.76, 0.8, 0.76 }, { 1, 0.82, 0.2 }
local PER_PAGE = 11

local function Text(box, x, y, width, font, align)
    local text = UI.Text(box, font or "GameFontHighlight", width, align or "LEFT")
    text:SetPoint("TOPLEFT", x, -y)
    text:SetWordWrap(false)
    return text
end

local function Label(box, x, y, width, value)
    local label = Text(box, x, y, width, "GameFontNormalSmall")
    label:SetText(value)
end

local function Nav(box, label, x, y, action)
    local button = UI.Button(box, label, 82, action)
    button:SetPoint("TOPLEFT", x, -y)
    return button
end

local function Rows(box, n, columns, top, height)
    local rows = {}
    for i = 1, n do
        local row = CreateFrame("Frame", nil, box)
        row:SetPoint("TOPLEFT", 12, -top - (i - 1) * height)
        row:SetSize(646, height)
        if i % 2 == 1 then
            local tint = row:CreateTexture(nil, "BACKGROUND")
            tint:SetAllPoints()
            tint:SetColorTexture(0.35, 0.44, 0.35, 0.18)
        end
        for j, col in ipairs(columns) do
            row[j] = Text(row, col[1], math.floor((height - 13) / 2), col[2], nil, col[3])
        end
        rows[i] = row
    end
    return rows
end

local actions = { attempt = "Tried", cast = "Cast", hit = "Took damage", failed = "Failed / interrupted",
    expired = "Expected expiry", bloom = "Expected Bloom", refresh = "Early refresh" }

local function Deaths(panel)
    local box = CreateFrame("Frame", nil, panel)
    box:SetAllPoints()
    local title = Text(box, 18, 60, 446, "GameFontNormalLarge")
    local detail = Text(box, 18, 88, 630, "GameFontHighlightSmall")
    local rows = Rows(box, PER_PAGE, { { 8, 74 }, { 92, 178 }, { 276, 164 }, { 446, 192 } }, 136, 24)
    box.rows = rows
    Label(box, 20, 116, 80, "Before")
    Label(box, 104, 116, 170, "Event")
    Label(box, 288, 116, 160, "Your spell")
    Label(box, 458, 116, 170, "Target")
    local count = Text(box, 18, 415, 420, "GameFontHighlightSmall")
    local note = Text(box, 18, 452, 636, "GameFontDisableSmall")
    local practice = Text(box, 18, 486, 410, "GameFontHighlightSmall")
    box.play = UI.Button(box, "Practice last 15 seconds", 196, function()
        if box.death then ns.PlayReal(box.fight, true, nil, box.death) end
    end, "main")
    box.play:SetPoint("TOPRIGHT", -18, -476)

    local function Show(index, page)
        local fight, deaths = box.fight, box.fight.review.deaths
        local death = deaths[index]
        box.death, box.index, box.page = death, index, page
        title:SetText(("Death %d of %d     %s"):format(index, #deaths, death.name))
        detail:SetText(("Died %.1f s into the fight. Hit times and your spell events were observed."):format(death.time))
        box.prev:SetShown(index > 1)
        box.next:SetShown(index < #deaths)
        local offset, total = page * PER_PAGE, #death.rows
        for i, row in ipairs(rows) do
            local e = death.rows[offset + i]
            row:SetShown(e ~= nil)
            if e then
                row[1]:SetText(("%.1f s"):format(e.age))
                row[2]:SetText(actions[e.kind])
                local estimate = e.kind == "expired" or e.kind == "bloom" or e.kind == "refresh"
                local color = estimate and GOLD or (e.kind == "failed" or e.kind == "hit") and RED or e.kind == "cast" and GREEN or GREY
                row[2]:SetTextColor(unpack(color))
                row[3]:SetText(Review.labels[e.key] or "")
                row[4]:SetText((e.kind == "hit" or e.target == "victim") and death.name or e.target == "other" and "Another player" or "Unconfirmed")
            end
        end
        local caption = total > 0 and ("Events %d–%d of %d"):format(offset + 1, math.min(total, offset + PER_PAGE), total)
            or "No events were visible before this death."
        count:SetText(caption .. (death.clipped and "   •   Latest events only" or ""))
        note:SetText("Gold events are estimates from spell timers. A successful cast does not confirm that a heal landed.")
        box.older:SetShown(page > 0)
        box.newer:SetShown(offset + PER_PAGE < total)
        local replay = fight.replay and ns.Replay.Decode(fight.replay)
        local window = replay and ns.Replay.Window(replay, death)
        box.play:SetShown(window ~= nil)
        if window then
            box.play:SetText(("Practice last %.0f seconds"):format(window.seconds))
            practice:SetText(("Play as healer   •   Watch %s   •   Unscored"):format(window.players[death.who].name))
        else
            practice:SetText("No matching replay for this window.")
        end
        box.footer:SetText(window and "Reconstructed damage, starting at full health and mana. Timing may be approximate." or "")
    end
    box.prev = Nav(box, "Previous", 488, 54, function() Show(box.index - 1, 0) end)
    box.next = Nav(box, "Next", 578, 54, function() Show(box.index + 1, 0) end)
    box.older = Nav(box, "Earlier", 488, 406, function() Show(box.index, box.page - 1) end)
    box.newer = Nav(box, "Later", 578, 406, function() Show(box.index, box.page + 1) end)
    box.footer = Text(box, 18, 518, 630, "GameFontDisableSmall")
    function box.Open(fight)
        box.fight = fight
        Show(1, 0)
    end
    return box
end

local function Forecast(m, rates)
    if m.first and m.last and m.seconds > 0 then
        local drain = m.first - m.last
        if drain <= 0 then return "No net mana loss over this fight." end
        return ("About %.0f s left at this fight's net drain of %.1f mana/s."):format(m.last * m.seconds / drain, drain / m.seconds)
    end
    if m.max and rates.spent > 0 and not rates.partial then
        return ("One full pool lasts about %.0f s at this healing pace, ignoring regeneration."):format(m.max * m.seconds / rates.spent)
    end
    return "Not enough mana readings to estimate time remaining."
end

local function Mana(panel)
    local box = CreateFrame("Frame", nil, panel)
    box:SetAllPoints()
    box.title = Text(box, 18, 60, 630, "GameFontNormalLarge")
    box.comparison = Text(box, 18, 86, 630)
    Label(box, 20, 120, 166, "Healing spell")
    Label(box, 224, 120, 76, "Casts")
    Label(box, 322, 120, 72, "Healing")
    Label(box, 428, 120, 80, "Est. mana")
    Label(box, 548, 120, 110, "Heal / mana")
    box.rows = Rows(box, 6, { { 8, 190 }, { 212, 74 }, { 310, 100 }, { 416, 106 }, { 536, 94 } }, 142, 28)
    box.efficiency = Text(box, 18, 326, 640)
    box.timing = Text(box, 18, 356, 640)
    box.early = Text(box, 18, 386, 640)
    box.uses = Text(box, 18, 416, 640)
    box.note = Text(box, 18, 461, 640, "GameFontNormalSmall")
    local help = Text(box, 18, 486, 640, "GameFontDisableSmall")
    help:SetText("Estimates use spell costs and meter healing. Unpriced spells and separate Bloom healing are excluded.")
    help = Text(box, 18, 509, 640, "GameFontDisableSmall")
    help:SetText("Early refresh cost uses the remaining duration. Regrowth also has a direct heal, so this may overstate loss.")
    function box.Open(fight)
        local m = fight.review.mana
        local rates, before = Review.Rates(m), Review.Previous(fight)
        box.title:SetText(rates.average and ("%.2f healing per mana   •   %.0f estimated mana spent"):format(rates.average, rates.spent)
            or "Healing per mana unavailable")
        if before and rates.average and not rates.partial then
            box.comparison:SetText(("Previous %s   %.2f healing per mana   (%+.2f this fight)"):format(fight.name, before, rates.average - before))
        else
            box.comparison:SetText(fight.boss and "No comparable reading for the previous pull of this boss." or "Mana use during this group fight")
        end
        for i, row in ipairs(box.rows) do
            local data = rates.rows[i]
            row:SetShown(data ~= nil)
            if data then
                row[1]:SetText(Review.labels[data.key])
                row[2]:SetText(data.count)
                row[3]:SetText(ns.ShortNumber(data.heal))
                row[4]:SetText(m.missing[data.key] and "Unknown" or ("%.0f"):format(data.cost))
                row[5]:SetText(data.rate and ("%.2f"):format(data.rate) or "—")
                row[5]:SetTextColor(unpack(data == rates.best and GREEN or data == rates.worst and RED or GREY))
            end
        end
        local best, worst = rates.best, rates.worst
        box.efficiency:SetText(best and best ~= worst and ("Most efficient   %s      •      Least efficient   %s"):format(Review.labels[best.key], Review.labels[worst.key])
            or "No efficiency difference to compare.")
        box.timing:SetText(Forecast(m, rates))
        box.early:SetText(("Early refreshes   %d     •     %s"):format(m.early, m.unknownLoss and "Cost unavailable"
            or ("About %.0f mana worth of HoT time replaced"):format(m.lost)))
        box.uses:SetText(("Innervate   %d uses"):format(m.uses) .. (m.available and "   •   Ready when you finished below 30% mana. Possible missed use." or ""))
        box.note:SetText(rates.partial and "Some spell costs were unavailable. Totals cover fully priced spells only."
            or #rates.rows == 0 and "No supported healing casts recorded." or "Only supported healing spells with recorded casts are included.")
    end
    return box
end

function ns.CreateReviewPage(page, width)
    local panel = UI.Panel(page, width - 40, 550)
    panel:SetPoint("TOPLEFT", 20, -40)
    panel:SetFrameLevel(page:GetFrameLevel() + 40)
    panel:EnableMouse(true)
    panel:Hide()
    local title = Text(panel, 18, 16, 500, "GameFontNormalLarge")
    panel.back = UI.Button(panel, "Back to fight", 115, function() panel:Hide() end)
    panel.back:SetPoint("TOPRIGHT", -16, -10)
    panel.deaths, panel.mana = Deaths(panel), Mana(panel)
    function panel.Open(mode)
        local fight = page.fight
        if not fight or not fight.review or not fight.review[mode] then return end
        title:SetText((mode == "mana" and "Mana" or "Last 15 seconds") .. "   •   " .. fight.name)
        panel.deaths:SetShown(mode == "deaths")
        panel.mana:SetShown(mode == "mana")
        panel[mode].Open(fight)
        panel:Show()
    end
    return panel
end
