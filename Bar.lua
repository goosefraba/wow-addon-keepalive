-- The group bar: one button each for Wild Growth and Tranquility, because both heal the whole party,
-- one for Swiftmend, because its cooldown counts for the whole party, Innervate, and your mana below them.
--
-- The addon cannot count hurt players (health is secret), so every button carries one small light
-- per party member. Each light is switched by the client; you see at a glance how many are lit.
--
-- The bar holds protected buttons: it is only moved, shown or hidden out of combat. Lights and
-- cooldowns are ordinary child frames and keep working during a fight.

local _, ns = ...

local GROUP = {
    { key = "wildAt", show = "barWild", label = "Wild Growth", icon = 236153, ids = { 408120, 1238214, 1238215 } },
    { key = "tranqAt", show = "barTranq", label = "Tranquility", icon = 136107, ids = { 740, 8918, 9862, 9863 } },
    -- Lit: in danger, the same limit as the strong frame border. A click casts it on your target.
    { key = "danger", show = "barSwift", label = "Swiftmend", single = true, icon = ns.SWIFTMEND.icon, ids = ns.SWIFTMEND.ids },
    -- plain: no lights, it is about your own mana.
    { key = "innervate", show = "barInnervate", label = "Innervate", plain = true, icon = 136048, ids = { 29166 } },
}
ns.GROUP = GROUP

local LIGHT_HEIGHT = 6
local LIGHT_COUNT = 5
local SPACING = 4
local MANA_HEIGHT = 12
local MANA_LOW = 25
local MANA_TEXT_MIN = 0.7 -- below this size a shorter wording is better
local ALONE_X, ALONE_Y = -340, -150 -- from the middle of the screen, when there are no party frames

local bar
local signature

function ns.CreateLight(parent)
    local light = CreateFrame("Frame", nil, parent)
    local back = light:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0, 0, 0, 0.6)
    light.range = CreateFrame("Frame", nil, light)
    light.range:SetAllPoints()
    light.lit = CreateFrame("Frame", nil, light.range)
    light.lit:SetAllPoints()
    light.lit:SetAlpha(0)
    light.color = light.lit:CreateTexture(nil, "ARTWORK")
    light.color:SetPoint("TOPLEFT", 1, -1)
    light.color:SetPoint("BOTTOMRIGHT", -1, 1)
    return light
end

-- Everything that changes in combat goes on button.art, so no protected frame is touched.
local function DressButton(button, spell)
    button.spell = spell
    local art = CreateFrame("Frame", nil, button)
    art:SetAllPoints()
    local back = art:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0, 0, 0, 1)
    local icon = art:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetTexture(C_Spell.GetSpellTexture(spell.ids[1]) or spell.icon)
    button.cooldown = CreateFrame("Cooldown", nil, art, "CooldownFrameTemplate")
    button.cooldown:SetAllPoints(icon)
    button.cooldown:EnableMouse(false)
    button.cooldown:SetDrawEdge(false)
    button.cooldown:SetDrawBling(false)
    button.lights = {}
    for i = 1, spell.plain and 0 or LIGHT_COUNT do button.lights[i] = ns.CreateLight(art) end
    ns.AddHighlight(button)
end

local function SizeButton(button, size)
    button:SetSize(size, size)
    local width = size / LIGHT_COUNT
    for i, light in ipairs(button.lights) do
        light:SetSize(width, LIGHT_HEIGHT)
        light:ClearAllPoints()
        light:SetPoint("BOTTOMLEFT", button.cooldown, "TOPLEFT", (i - 1) * width - 1, 2)
    end
end

local manas = {} -- on the real bar and on the stand-ins

function ns.DressMana()
    for _, mana in ipairs(manas) do
        ns.StyleBar(mana)
        mana:SetStatusBarColor(unpack(ns.db.colorMana))
    end
end

-- An ordinary child frame, so it may change in combat. Your mana may be secret: the client draws it.
local function CreateMana(parent)
    local mana = CreateFrame("StatusBar", nil, parent)
    mana:SetPoint("BOTTOMLEFT")
    mana:SetPoint("BOTTOMRIGHT")
    mana:SetHeight(MANA_HEIGHT)
    manas[#manas + 1] = mana
    ns.DressMana()
    mana:SetMinMaxValues(0, 100)
    local back = mana:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0, 0, 0, 0.7)
    mana.text = mana:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    mana.text:SetPoint("CENTER")
    mana.ruler = mana:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall") -- only measures, never shown
    mana.ruler:Hide()
    parent.mana = mana
end

local MANA_TEXTS = { percent = { "%.0f%%" }, value = { "%d" }, both = { "%d (%.0f%%)", "%.0f%%" } }
local manaMax = 5000 -- the last one that could be read

-- Picks the longest wording that fits the bar and shrinks it if needed: first the word "Mana" goes, then the
-- value next to the percentage. The real text may be secret, so the widest one possible is measured instead.
local function FitMana(mana, kind, word)
    if mana.wanted == kind and mana.word == word and mana.fullMana == manaMax and mana.fitted == mana.room then return end
    mana.wanted, mana.word, mana.fullMana, mana.fitted = kind, word, manaMax, mana.room
    local wordings = {}
    for _, wording in ipairs(MANA_TEXTS[kind]) do
        if word then wordings[#wordings + 1] = "Mana " .. wording end
        wordings[#wordings + 1] = wording
    end
    for i, wording in ipairs(wordings) do
        local value = wording:find("%d", 1, true)
        mana.ruler:SetText(value and wording:format(manaMax, 100) or wording:format(100))
        local scale = math.min(1, mana.room / math.max(1, mana.ruler:GetStringWidth()))
        if scale >= MANA_TEXT_MIN or i == #wordings then
            mana.format, mana.needsValue, mana.needsPercent = wording, value ~= nil, wording:find("%%", 1, true) ~= nil
            mana.text:SetTextScale(math.max(0.5, scale))
            return
        end
    end
end

-- value and percent may be secret and are handed on untouched.
local function WriteMana(mana, value, percent)
    local kind, word = ns.db.barManaText, ns.db.barManaWord
    if mana.always then kind, word = "percent", true end
    mana.text:SetShown(kind ~= "off")
    if kind == "off" then return end
    FitMana(mana, kind, word)
    if not mana.needsValue then
        mana.text:SetFormattedText(mana.format, percent)
    elseif mana.needsPercent then
        mana.text:SetFormattedText(mana.format, value, percent)
    else
        mana.text:SetFormattedText(mana.format, value)
    end
end

local function ReadManaMax()
    local max = UnitPowerMax("player", Enum.PowerType.Mana)
    if not ns.issecret(max) and type(max) == "number" and max > 0 then manaMax = max end
end

local function CreateBar()
    bar = CreateFrame("Frame", nil, UIParent, "SecureFrameTemplate")
    bar:Hide()
    bar:SetFrameStrata("MEDIUM")
    bar:SetFrameLevel(90)
    bar.buttons = {}
    for i, spell in ipairs(GROUP) do
        local button = CreateFrame("Button", nil, bar, "SecureActionButtonTemplate")
        button:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
        button:SetAttribute("useOnKeyDown", false)
        button:SetAttribute("type", "spell")
        DressButton(button, spell)
        bar.buttons[i] = button
    end
    CreateMana(bar)
    ns.MakeMovable(bar, { key = "barPos", secure = true })
end

-- In a raid each group has its own Wild Growth button (Raid.lua).
local function OnStrips(spell, raid)
    return raid and spell.key == "wildAt" and ns.CastsOnGroups()
end

local function Wanted(spell)
    return ns.db[spell.show] and ns.Knows(spell) and not OnStrips(spell, ns.RaidMode())
end

local function WantedInTest(spell)
    return ns.db[spell.show] and not OnStrips(spell, ns.TestFrame() and ns.TestFrame().raid)
end

-- Lays out the wanted buttons in a row; returns how many there are.
local function Arrange(frame, size, wanted, mana)
    local shown, lift = 0, mana and MANA_HEIGHT + 2 or 0
    for _, button in ipairs(frame.buttons) do
        if wanted(button.spell) then
            SizeButton(button, size)
            button:ClearAllPoints()
            button:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", shown * (size + SPACING), lift)
            button:Show()
            shown = shown + 1
        else
            button:Hide()
        end
    end
    local width = math.max(1, shown * (size + SPACING) - SPACING)
    frame:SetSize(width, size + LIGHT_HEIGHT + 2 + lift)
    frame.mana.room = math.max(1, width - 2)
    frame.mana:SetShown(mana)
    frame:SetShown(shown > 0)
    return shown
end

-- Where the group bar goes unless you moved it. sample: the sample party, only in edit mode.
local function FindPlace(sample)
    if sample and sample.raid then return sample end
    if ns.RaidFrame() then return ns.RaidFrame() end
    local best, bestTop
    for _, button in pairs(ns.FindButtons()) do
        local top = button:GetTop()
        if top and not ns.issecret(top) then
            top = top * button:GetEffectiveScale()
            if not bestTop or top > bestTop then best, bestTop = button, top end
        end
    end
    if best then return best end
    if sample and (ns.db.party or not ns.db.barAlone) then return sample end
end

local function Put(frame, anchor)
    local db = ns.db
    frame:ClearAllPoints()
    if db.barPos then
        frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", db.barPos.x, db.barPos.y)
    elseif anchor then
        frame:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, SPACING + (anchor ~= ns.RaidFrame() and not anchor.raid and db.side == "top" and db.size + 2 or 0))
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", ALONE_X, ALONE_Y)
    end
end

local function Apply()
    local db = ns.db
    for _, button in ipairs(bar.buttons) do
        button:SetAttribute("spell", (ns.SpellName(button.spell)))
        button:SetAttribute("unit", button.spell.key == "wildAt" and db.wildOn or button.spell.single and "target"
            or button.spell.plain and "player" or nil)
    end
    Arrange(bar, db.barSize, Wanted, db.barMana)
end

-- Out of combat only. Cheap enough for the ticker: nothing happens while the signature is the same.
-- In edit mode a stand-in with simulated players takes the place of the real bar.
-- force: place it again although nothing changed, after it was moved.
function ns.SyncBar(force)
    if InCombatLockdown() then return end
    if force then signature = nil end
    local db, sample = ns.db, ns.TestFrame()
    local anchor = FindPlace(sample)
    local want = db.enabled and not ns.Hidden() and (db.barAlone or IsInGroup())
    local parts = { "off" }
    if want or sample then
        parts = { sample and "sample" or "real", tostring(anchor), db.side, db.size, db.barSize, db.wildOn, tostring(db.barMana) }
        if db.barPos then parts[#parts + 1] = db.barPos.x .. "," .. db.barPos.y end
        for _, spell in ipairs(GROUP) do parts[#parts + 1] = Wanted(spell) and ns.SpellName(spell) or "-" end
    end
    local now = table.concat(parts, ";")
    if now == signature then return end
    signature = now
    if sample then
        if bar then bar:Hide() end
        Put(sample.group, anchor)
    elseif want then
        if not bar then CreateBar() end
        Apply()
        Put(bar, anchor)
        ns.UpdateCooldowns()
        ns.PaintMana()
    elseif bar then
        bar:Hide()
    end
end

function ns.BarShown()
    return bar ~= nil and bar:IsShown()
end

function ns.UpdateCooldowns()
    if not ns.BarShown() then return end
    for _, button in ipairs(bar.buttons) do
        local rank = ns.HighestRank(button.spell)
        if rank then
            local duration = C_Spell.GetSpellCooldownDuration(button.spell.ids[rank], true)
            if duration then button.cooldown:SetCooldownFromDurationObject(duration) end
        end
    end
end

-- The percentage may be secret and is handed on untouched.
function ns.PaintMana()
    if not ns.BarShown() or not ns.db.barMana then return end
    local percent = UnitPowerPercent("player", Enum.PowerType.Mana, false, CurveConstants.ScaleTo100)
    bar.mana:SetValue(percent, Enum.StatusBarInterpolation.ExponentialEaseOut)
    ReadManaMax()
    WriteMana(bar.mana, UnitPower("player", Enum.PowerType.Mana), percent)
end

-- The alpha may be secret and is handed on untouched.
function ns.PaintBar()
    if not ns.BarShown() then return end
    local color, far = ns.db.colorMissing, ns.db.far / 100
    for _, button in ipairs(bar.buttons) do
        for i, light in ipairs(button.lights) do
            -- Tranquility only reaches your own group, also in a raid. Who is in danger there, the panels show.
            local unit = ns.PARTY[i]
            local there = ns.Eligible(unit) and not (ns.RaidMode() and button.spell.single)
            light:SetShown(there)
            if there then
                light.color:SetColorTexture(color[1], color[2], color[3], 1)
                light.lit:SetAlpha(UnitHealthPercent(unit, true, ns.curves[button.spell.key]))
                if unit == "player" then
                    light.range:SetAlpha(1)
                else
                    light.range:SetAlphaFromBoolean((UnitInRange(unit)), 1, far)
                end
            end
        end
    end
end

---------------------------------------------------------------------------------------------------
-- Test fight and healer trial
---------------------------------------------------------------------------------------------------

function ns.CreateDemoBar(parent, onClick)
    local demoBar = CreateFrame("Frame", nil, parent)
    demoBar:SetPoint("BOTTOMLEFT", parent, "TOPLEFT", 0, SPACING)
    demoBar.buttons = {}
    for i, spell in ipairs(GROUP) do
        local button = CreateFrame("Button", nil, demoBar)
        DressButton(button, spell)
        button:SetScript("OnClick", function() onClick(spell.key) end)
        demoBar.buttons[i] = button
    end
    CreateMana(demoBar)
    return demoBar
end

-- everything: the trial, which shows it all whatever the settings say.
function ns.LayoutDemoBar(demoBar, size, everything)
    demoBar.mana.always = everything
    Arrange(demoBar, size, everything and function() return true end or WantedInTest, everything or ns.db.barMana)
end

function ns.DemoCooldown(demoBar, key, seconds)
    for _, button in ipairs(demoBar.buttons) do
        if button.spell.key == key then button.cooldown:SetCooldown(GetTime(), seconds) end
    end
end

-- mana: 0 to 1. innervate: seconds it still runs, the trial shows them.
function ns.PaintDemoBar(demoBar, players, mana, innervate)
    local percent = math.floor(mana * 100 + 0.5)
    demoBar.mana:SetValue(percent, Enum.StatusBarInterpolation.ExponentialEaseOut)
    ReadManaMax()
    WriteMana(demoBar.mana, math.floor(mana * manaMax + 0.5), percent)
    if innervate then
        demoBar.mana.text:SetText(("Innervate %d s: %d%%"):format(math.ceil(innervate), percent))
        demoBar.mana:SetStatusBarColor(0.35, 0.75, 1)
    elseif percent < MANA_LOW then demoBar.mana:SetStatusBarColor(0.9, 0.35, 0.2) else demoBar.mana:SetStatusBarColor(unpack(ns.db.colorMana)) end
    local color = ns.db.colorMissing
    for _, button in ipairs(demoBar.buttons) do
        for i, light in ipairs(button.lights) do
            local demo = players[i]
            light:SetShown(demo ~= nil and not (demoBar.raid and button.spell.single))
            if demo then
                light.color:SetColorTexture(color[1], color[2], color[3], 1)
                light.lit:SetAlpha(ns.curves[button.spell.key]:Evaluate(demo.health))
                light.range:SetAlpha(demo.away and ns.db.far / 100 or 1)
            end
        end
    end
end
