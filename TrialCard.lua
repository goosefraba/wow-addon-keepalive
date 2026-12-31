-- The result card of the healer trial: grade, facts, skills, costly moments, sharing.
-- It is made to be shared as a picture: "Screenshot" hides the buttons and shows the fight code instead.
-- The same card shows earlier tries (result.past) and real fights that were played again (result.rules.real).

local _, ns = ...

local UI = ns.UI
local Text = UI.Text
local LEFT, INNER = 20, UI.WIDTH - 40
local REVEAL = 0.8 -- seconds until the bars and the score have counted up

local GOLD, GREEN, ORANGE, RED = { 1, 0.82, 0 }, { 0.35, 0.8, 0.4 }, { 1, 0.65, 0.25 }, { 0.95, 0.35, 0.3 }

-- Pictures for moments that are not about one of your spells.
local EVENT_ICONS = {
    blast = "Interface\\Icons\\Spell_Fire_SelfDestruct",
    focus = "Interface\\Icons\\Ability_Warrior_Charge",
    crush = "Interface\\Icons\\Ability_Warrior_SavageBlow",
    bleed = "Interface\\Icons\\Ability_Rogue_Rupture",
    death = "Interface\\Icons\\Spell_Shadow_DeathScream",
    danger = "Interface\\Icons\\Spell_Holy_SealOfSacrifice",
}

local function MomentIcon(key)
    local spells = { rejuv = ns.SPELLS[1], regrowth = ns.SPELLS[2], wild = ns.SPELLS[3], touch = ns.SPELLS[4],
        small = ns.SPELLS[4], swift = ns.SWIFTMEND, tranq = ns.GROUP[2], innervate = ns.GROUP[4] }
    local spell = spells[key]
    if spell then return C_Spell.GetSpellTexture(spell.ids[1]) or spell.icon end
    return EVENT_ICONS[key] or EVENT_ICONS.danger
end

local function ValueColor(value)
    return value >= 90 and GREEN or value >= 65 and { 0.8, 0.8, 0.3 } or value >= 40 and ORANGE or RED
end

local function Heading(page, label, y)
    local text = Text(page, "GameFontNormal")
    text:SetPoint("TOPLEFT", LEFT, y)
    text:SetText(label)
    return text
end

---------------------------------------------------------------------------------------------------
-- The parts, from top to bottom
---------------------------------------------------------------------------------------------------

local function CreateHero(page)
    local hero = UI.Panel(page, INNER, 106)
    hero:SetPoint("TOPLEFT", LEFT, -38)
    hero.tint = hero:CreateTexture(nil, "BORDER", nil, 1)
    hero.tint:SetPoint("TOPLEFT", 1, -1)
    hero.tint:SetPoint("BOTTOMRIGHT", -1, 1)
    hero.tint:SetColorTexture(1, 1, 1, 1)

    local badge = CreateFrame("Frame", nil, hero)
    badge:SetSize(78, 78)
    badge:SetPoint("LEFT", 14, 0)
    hero.ring = badge:CreateTexture(nil, "BACKGROUND")
    hero.ring:SetAllPoints()
    local inside = badge:CreateTexture(nil, "BORDER")
    inside:SetPoint("TOPLEFT", 3, -3)
    inside:SetPoint("BOTTOMRIGHT", -3, 3)
    inside:SetColorTexture(0.04, 0.06, 0.04, 1)
    page.grade = Text(badge, "GameFontNormalHuge")
    page.grade:SetPoint("CENTER", 0, 0)
    page.grade:SetTextScale(2.2)

    page.skull = badge:CreateTexture(nil, "ARTWORK") -- instead of a grade when the fight cannot be won
    page.skull:SetPoint("TOPLEFT", 3, -3)
    page.skull:SetPoint("BOTTOMRIGHT", -3, 3)
    page.skull:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    page.title = Text(hero, "GameFontNormalLarge")
    page.title:SetPoint("TOPLEFT", 106, -16)
    page.name = Text(hero, "GameFontHighlight")
    page.name:SetPoint("TOPLEFT", 106, -40)
    page.code = Text(hero, "GameFontDisableSmall", INNER - 205, "LEFT")
    page.code:SetPoint("TOPLEFT", 106, -58)
    page.copyCode = UI.Button(hero, "Copy code", 72, function() page.copyBox.Copy(page.result.code) end)
    page.copyCode:SetHeight(18)
    page.copyCode:SetPoint("TOPLEFT", page, "TOPLEFT", LEFT, -10)
    page.note = Text(hero, "GameFontNormalSmall", INNER - 194, "LEFT")
    page.note:SetPoint("LEFT", 106, -31)

    page.total = Text(hero, "GameFontNormalHuge")
    page.total:SetPoint("TOP", hero, "TOPRIGHT", -44, -44)
    page.total:SetTextScale(1.5)
    page.total:SetTextColor(1, 1, 1)
    local of = Text(hero, "GameFontDisableSmall")
    of:SetPoint("TOP", hero, "TOPRIGHT", -44, -78)
    of:SetText("of 100")
    page.of = of
    page.hero = hero
end

local function CreateFacts(page)
    page.facts = {}
    local width = (INNER - 3 * 8) / 4
    for i, label in ipairs({ "deaths", "reaction", "overhealing", "blooms" }) do
        local tile = UI.Panel(page, width, 44)
        tile:SetPoint("TOPLEFT", LEFT + (i - 1) * (width + 8), -152)
        tile.value = Text(tile, "GameFontNormalLarge")
        tile.value:SetPoint("TOP", 0, -5)
        local text = Text(tile, "GameFontDisableSmall")
        text:SetPoint("BOTTOM", 0, 4)
        text:SetText(label)
        tile.label = text
        page.facts[i] = tile
    end
end

local function CreateSkills(page)
    page.meters = {}
    for i, part in ipairs(ns.Trial.PARTS) do
        local y = -208 - (i - 1) * 19
        local label = Text(page, "GameFontHighlightSmall")
        label:SetPoint("TOPLEFT", LEFT + 2, y)
        label:SetText(part.label)
        local meter = UI.Meter(page, 160, 10, 1, 1, 1)
        meter:SetPoint("TOPLEFT", LEFT + 184, y - 1)
        meter.text:ClearAllPoints()
        meter.text:SetPoint("RIGHT", page, "TOPLEFT", LEFT + INNER - 2, y - 6)
        meter.label = label
        page.meters[i] = meter
    end
end

local function CreateMoments(page)
    page.lesson = Heading(page, "What cost you most", -310)
    page.moments = {}
    for i = 1, 3 do
        local row = UI.Panel(page, INNER, 36)
        row:SetPoint("TOPLEFT", LEFT, -328 - (i - 1) * 39)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(26, 26)
        row.icon:SetPoint("LEFT", 5, 0)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.time = Text(row, "GameFontNormalSmall")
        row.time:SetPoint("LEFT", 38, 0)
        row.text = Text(row, "GameFontHighlightSmall", INNER - 78, "LEFT")
        row.text:SetPoint("LEFT", 70, 0)
        page.moments[i] = row
    end
end

local function CreateTip(page)
    local tip = UI.Panel(page, INNER, 62)
    page.tip = tip
    local accent = tip:CreateTexture(nil, "ARTWORK")
    accent:SetPoint("TOPLEFT")
    accent:SetPoint("BOTTOMLEFT")
    accent:SetWidth(3)
    accent:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
    tip.text = Text(tip, "GameFontHighlightSmall", INNER - 24, "LEFT")
    tip.text:SetPoint("LEFT", 14, 0)
end

-- The text to copy, only there after a click on "Copy text" or "Copy code".
local function CreateCopyBox(page)
    page.copyBox = UI.TextBox(page, INNER)
    page.copyBox:SetPoint("BOTTOMLEFT", LEFT, 72)
    page.copy = page.copyBox.edit
end

---------------------------------------------------------------------------------------------------
-- Sharing
---------------------------------------------------------------------------------------------------

local function Post(result, channel)
    local there = channel == "PARTY" and IsInGroup() or channel == "GUILD" and IsInGuild()
    if not there then
        ns.Print(channel == "PARTY" and "you are not in a group." or "you are not in a guild.")
    elseif C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then
        ns.Print("the game does not let addons chat right now. Copy the text instead.")
    else
        ns.Try("posting the result", C_ChatInfo.SendChatMessage, ns.Trial.ShareText(result), channel)
    end
end

local function SetPhoto(page, on)
    page.buttons:SetShown(not on)
    page.photo:SetShown(on)
    page.photographing = on
end

-- The picture is taken after the buttons are gone from the screen.
local function TakePhoto(page)
    if page.photographing then return end
    page.copyBox:Hide()
    SetPhoto(page, true)
    C_Timer.After(0.1, function() Screenshot() end)
    C_Timer.After(3, function() SetPhoto(page, false) end) -- in case the game never answers
end

-- Two sets of buttons at the same place: what to do next, and after "Share" the ways to share.
local function ShowSharing(page, on)
    for _, row in pairs(page.rows) do row:SetShown(not on and row == page.main) end
    page.sharing:SetShown(on)
    page.copyBox:Hide()
    if not on then return end
    for button, possible in pairs({ [page.toParty] = IsInGroup(), [page.toGuild] = IsInGuild() }) do
        button:SetEnabled(possible and true or false)
        button:SetAlpha(possible and 1 or 0.4)
    end
end

-- list: label, what it does, look. Fills the whole width with buttons of the same size.
local function ButtonRow(box, y, list)
    local width, buttons = (INNER - (#list - 1) * 8) / #list, {}
    for i, entry in ipairs(list) do
        buttons[i] = UI.Button(box, entry[1], width, entry[2], entry[3])
        buttons[i]:SetPoint("BOTTOMLEFT", LEFT + (i - 1) * (width + 8), y)
    end
    return unpack(buttons)
end

local function CreateButtons(page, actions)
    page.buttons = CreateFrame("Frame", nil, page)
    page.buttons:SetAllPoints()
    -- What to do next depends on what the card shows. page.main is the set on screen.
    page.rows = {}
    for _, kind in ipairs({ "new", "past", "real", "seen" }) do
        page.rows[kind] = CreateFrame("Frame", nil, page.buttons)
        page.rows[kind]:SetAllPoints()
        page.rows[kind]:Hide()
    end
    local function Share() ShowSharing(page, true) end
    page.sharing = CreateFrame("Frame", nil, page.buttons)
    page.sharing:SetAllPoints()

    ButtonRow(page.rows.new, 44, {
        { "Try again", function() actions.again(page.result) end, "main" },
        { "New fight", actions.new },
    })
    local _, _, share = ButtonRow(page.rows.new, 14, {
        { "Choose a fight", function() actions.open("fights") end },
        { "My stats", function() actions.open("stats", page.result.level) end },
        { "Share...", Share },
    })
    page.share = share
    ButtonRow(page.rows.past, 44, {
        { "Back to My stats", function() actions.open("stats") end, "main" },
        { "Play it again", function() actions.again(page.result) end },
    })
    ButtonRow(page.rows.past, 14, { { "Share...", Share } })
    ButtonRow(page.rows.real, 44, {
        { "Back to the fight", function() actions.back() end, "main" },
        { "Try again", function() actions.again(page.result) end },
    })
    page.sendBack, page.shareReal = ButtonRow(page.rows.real, 14, { { "Send result", function() actions.sendBack() end }, { "Share...", Share } })
    ButtonRow(page.rows.seen, 44, {
        { "Back to the fight", function() actions.back() end, "main" },
        { "Watch again", function() actions.again(page.result) end },
    })

    page.toParty, page.toGuild = ButtonRow(page.sharing, 44, {
        { "To party", function() Post(page.result, "PARTY") end },
        { "To guild", function() Post(page.result, "GUILD") end },
        { "Copy text", function() page.copyBox.Copy(ns.Trial.ShareText(page.result)) end },
        { "Screenshot", function() TakePhoto(page) end },
    })
    ButtonRow(page.sharing, 14, { { "Back", function() ShowSharing(page, false) end } })

    page.photo = Text(page, "GameFontNormal")
    page.photo:SetPoint("BOTTOM", 0, 34)
    page.photo:Hide()
    local listener = CreateFrame("Frame")
    listener:RegisterEvent("SCREENSHOT_SUCCEEDED")
    listener:RegisterEvent("SCREENSHOT_FAILED")
    listener:SetScript("OnEvent", function(_, event)
        if not page.photographing then return end
        SetPhoto(page, false)
        ns.Print(event == "SCREENSHOT_SUCCEEDED" and "saved in the Screenshots folder of your WoW Forever installation."
            or "the game could not save the screenshot.")
    end)
end

---------------------------------------------------------------------------------------------------
-- Filling it
---------------------------------------------------------------------------------------------------

-- share: 0 to 1, how far the score has counted up.
local function PaintScore(page, share)
    local r = page.result
    local total = math.floor(r.total * share + 0.5)
    page.total:SetText(r.hopeless and ns.Trial.Minutes(total) or total)
    for i, part in ipairs(ns.Trial.PARTS) do
        local value = r.parts[part.key]
        page.meters[i]:SetValue(value * share / 100)
        page.meters[i].text:SetText(math.floor(value * share + 0.5))
    end
end

local function Reveal(page)
    local time = 0
    PaintScore(page, 0)
    page:SetScript("OnUpdate", function(_, elapsed)
        time = math.min(REVEAL, time + elapsed)
        PaintScore(page, 1 - (1 - time / REVEAL) ^ 3)
        if time >= REVEAL then page:SetScript("OnUpdate", nil) end
    end)
end

local DIM = { 0.7, 0.7, 0.7 }

local function Note(result, info)
    if result.unsaved then return result.unsaved, ORANGE end
    if info.watched then return "How " .. info.name .. " healed it", DIM end
    if result.past then
        local when = date("%d.%m.%Y %H:%M", result.time)
        if info.tries > 1 then
            return when .. ", best of your " .. info.tries .. " tries: " .. (result.hopeless and ns.Trial.Minutes(info.best) or info.best), DIM
        end
        return when, DIM
    end
    if result.practice then return "Practice with hints, not counted", ORANGE end
    if result.hopeless then
        if not info.best then return "Your first try", GREEN end
        if result.total > info.best then return "Your longest!  +" .. ns.Trial.Minutes(result.total - info.best), GREEN end
        return "Your longest: " .. ns.Trial.Minutes(info.best), DIM
    end
    if not info.best then return "Your first score in this fight", GREEN end
    if result.total > info.best then return "New best!  +" .. result.total - info.best, GREEN end
    if result.total == info.best then return "Equals your best", GREEN end
    return "Your best: " .. info.best, DIM
end

-- value: nil when an earlier version did not write it down.
local function SetFact(tile, value, color)
    if not value then value, color = "-", { 0.6, 0.6, 0.6 } end
    tile.value:SetText(value)
    tile.value:SetTextColor(unpack(color))
end

local function ShowMoments(page, moments)
    for i, row in ipairs(page.moments) do
        local moment = moments[i]
        row:SetShown(moment ~= nil)
        if moment then
            row.icon:SetTexture(MomentIcon(moment.icon))
            row.time:SetText(("%d:%02d"):format(math.floor(moment.t / 60), math.floor(moment.t % 60)))
            row.text:SetText(moment.text)
        end
    end
    page.lesson:SetText(#moments > 0 and "What cost you most" or page.result.past and not page.result.tip and "The mistakes of this try were not saved"
        or page.result.count.casts and not next(page.result.count.casts) and "No spells cast"
        or "No costly moments recorded")
    page.tip:ClearAllPoints()
    page.tip:SetPoint("TOPLEFT", LEFT, -328 - #moments * 39 - (#moments > 0 and 3 or 0))
end

-- actions: again(result), new(), open(page), and for real fights back(), sendBack().
-- info: name of the player, best: score before this fight or nil, tries: of the same code, for an earlier one,
-- watched: the run of a friend, from: who sent the fight.
function ns.CreateTrialCard(frame, actions)
    local page = CreateFrame("Frame", nil, frame)
    page:SetAllPoints()
    CreateHero(page)
    CreateFacts(page)
    CreateSkills(page)
    CreateMoments(page)
    CreateTip(page)
    CreateButtons(page, actions)
    CreateCopyBox(page)

    function page.Fill(result, info)
        page.result = result
        local level, hopeless, real = result.rules, result.hopeless, result.rules.real
        local c = hopeless and RED or UI.GRADE_COLORS[result.grade]
        page.grade:SetText(hopeless and "" or result.grade)
        page.skull:SetShown(hopeless or false)
        page.skull:SetTexture(level.icon)
        page.of:SetText(hopeless and "survived" or "of 100")
        page.grade:SetTextColor(c[1], c[2], c[3])
        page.hero.ring:SetColorTexture(c[1], c[2], c[3], 1)
        page.hero.tint:SetGradient("HORIZONTAL", CreateColor(c[1], c[2], c[3], 0.3), CreateColor(c[1], c[2], c[3], 0))
        page.title:SetText(hopeless and "Against all odds" or result.title)
        page.title:SetTextColor(c[1], c[2], c[3])
        page.name:SetText(info.name)
        page.code:SetText(real and ((real.partial and "Partial reconstruction" or "Reconstruction")
            .. (real.rough and " / simulated timing" or real.incomplete and " / uncertain damage" or " / " .. level.name)) or level.name .. ", fight " .. result.code)
        page.code:SetWordWrap(false)
        page.copyCode:SetShown(not real)
        local note, color = Note(result, info)
        page.note:SetText(note)
        page.note:SetTextColor(unpack(color))

        SetFact(page.facts[1], result.wipe and "Wipe" or result.deaths == 0 and "None" or result.deaths,
            result.wipe and RED or result.deaths == 0 and GREEN or ORANGE)
        page.facts[1].label:SetText(result.wipe and result.fallen or "deaths")
        SetFact(page.facts[2], result.reaction and ("%.1f s"):format(result.reaction), ValueColor(result.parts.speed))
        SetFact(page.facts[3], result.overheal and ("%d%%"):format(math.floor(result.overheal * 100 + 0.5)), ValueColor(result.parts.mana))
        -- How many Rejuvenations and Regrowths ran out, out of those that ended.
        local blooms, ended = result.count.blooms, result.count.blooms + result.count.renewed
        SetFact(page.facts[4], ended > 0 and blooms .. "/" .. ended or "-", ended > 0 and ValueColor(blooms / ended * 100) or { 0.6, 0.6, 0.6 })
        for i, part in ipairs(ns.Trial.PARTS) do page.meters[i]:SetStatusBarColor(unpack(ValueColor(result.parts[part.key]))) end
        for i, part in ipairs(ns.Trial.PARTS) do -- nobody can keep them alive there
            local shown = not (hopeless and part.key == "alive")
            page.meters[i]:SetShown(shown)
            page.meters[i].label:SetShown(shown)
        end
        ShowMoments(page, result.moments)
        local then_ = real and (real.deaths == 0 and "nobody died." or real.deaths == 1 and "one player died." or real.deaths .. " players died.")
        page.tip.text:SetText((real and "|cffffd100In the real fight|r " .. then_ .. " " or "") .. (result.tip and "|cffffd100Next time:|r " .. result.tip or ""))
        page.tip:SetShown(real ~= nil or result.tip ~= nil)

        page.main = page.rows[info.watched and "seen" or real and "real" or result.past and "past" or "new"]
        page.sendBack:SetShown(info.from ~= nil and not result.practice and not result.unsaved)
        page.sendBack:SetText(info.replyTo and (#info.from <= 16 and "Send to " .. info.from or "Send result to sender") or "Copy result")
        page.copy:SetText(ns.Trial.ShareText(result))
        SetPhoto(page, false)
        page.photo:SetText(real and "A reconstructed fight in KeepAlive" or "Can you beat this?  /keepalive trial " .. result.code)
        ShowSharing(page, false)
        page.share:SetShown(not result.practice)
        page.shareReal:SetShown(not result.practice and not result.unsaved)
        Reveal(page)
    end
    return page
end
