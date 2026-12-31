-- Optional live overlays. Secret values go from the client to its own widgets.
local _, ns = ...
local Tools = {}
ns.Tools = Tools

local empty, known, hits = {}, {}, {}
local function Cure(id, label, kind, color)
    return { key = kind, dispel = kind, label = label, ids = { id }, color = color }
end
local curse = Cure(2782, "Remove Curse", "Curse", { 0.79, 0.39, 1 })
local poison = Cure(2893, "Abolish Poison", "Poison", { 0.24, 1, 0.35 })
local cure = Cure(8946, "Cure Poison", "Poison", poison.color)

function Tools.CureKey(id)
    if id == curse.ids[1] then return "Curse" end
    if id == poison.ids[1] or id == cure.ids[1] then return "Poison" end
end

function Tools.Spells()
    known = {}
    if ns.HighestRank(curse) then known[#known + 1] = curse end
    if ns.HighestRank(poison) then known[#known + 1] = poison
    elseif ns.HighestRank(cure) then known[#known + 1] = cure end
end

function Tools.Cleanses(simulated)
    if not ns.db.cleanse then return empty end
    return known
end

local function Container(parent)
    local box = CreateFrame("AuraContainer", nil, parent, "CustomAuraContainerTemplate")
    box:SetAllPoints()
    box:EnableMouse(false)
    return box
end

-- HARMFUL|RAID asks the client for dispellable debuffs. No addon code reads a
-- harmful aura or chooses the spell at click time. Each slot has a fixed target and spell.
local function Dispel(host, spell)
    local slot = CreateFrame("Frame", nil, host)
    slot.ghost = slot:CreateTexture(nil, "BACKGROUND")
    slot.ghost:SetAllPoints()
    slot.ghost:SetTexture(C_Spell.GetSpellTexture(spell.ids[1]))
    slot.ghost:SetDesaturated(true)
    local function Lit(button)
        button:SetAllPoints(slot)
        button:EnableMouse(false)
        local bg = button:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(unpack(spell.color))
        local icon = button:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOPLEFT", 3, -3)
        icon:SetPoint("BOTTOMRIGHT", -3, 3)
        icon:SetTexture(C_Spell.GetSpellTexture(spell.ids[1]))
    end
    if host.unit then
        local box = Container(slot)
        slot.container = box
        box:AddAuraSlot("cure", "HARMFUL|RAID", {
            candidateFilters = { includeDispelTypes = { [spell.dispel] = true } },
            initializeFrame = Lit,
        })
        box:SetUnit(host.unit)
    else
        local sample = CreateFrame("Frame", nil, slot)
        Lit(sample)
    end
    return slot
end

-- An independent player-only aura stays accurate even if the primary icon is
-- allowed to display another druid's HoT. The client picks the last-three-second
-- border, so we never read a duration or try to enumerate protected effects.
local function Ring(box, width)
    local size = math.floor(width * 1.65 + 0.5)
    local ring = ("|TInterface\\Buttons\\UI-ActionButton-Border:%d:%d:0:0:64:64:0:64:0:64:255:196:20|t"):format(size, size)
    box.formatter:SetBreakpoints({ { threshold = 0, format = ring }, { threshold = 3.01, format = "" } })
    box.size = width
end

local function Cue(host, slot, kind)
    local box = Container(slot)
    box:SetFrameLevel(slot:GetFrameLevel() + 22)
    local ids = {}
    for _, id in ipairs(slot.spell.ids) do ids[id] = true end
    if kind == "bloom" then
        box.formatter = C_StringUtil.CreateNumericRuleFormatter()
        Ring(box, slot:GetWidth())
    end
    box:AddAuraSlot(kind, "HELPFUL|PLAYER", {
        candidateFilters = { includeSpellIDs = ids },
        initializeFrame = function(button)
            button:SetAllPoints(box)
            button:EnableMouse(false)
            if kind == "bloom" then
                local text = ns.UI.Text(button, "GameFontHighlightSmall")
                text:SetPoint("CENTER")
                button:SetDurationText(text, { textFormatter = box.formatter })
            else
                local mark = button:CreateTexture(nil, "OVERLAY")
                if kind == "mine" then
                    mark:SetSize(5, 5)
                    mark:SetPoint("TOPLEFT", 1, -1)
                    mark:SetColorTexture(0.25, 1, 0.92, 1)
                else
                    mark:SetSize(9, 9)
                    mark:SetPoint("BOTTOMRIGHT", 1, -1)
                    mark:SetTexture(C_Spell.GetSpellTexture(ns.SWIFTMEND.ids[1]) or ns.SWIFTMEND.icon)
                end
            end
        end,
    })
    box:SetUnit(host.unit)
    return box
end

local function EnableCue(host, slot, kind, on)
    local box = slot[kind]
    if on and not box then
        box = Cue(host, slot, kind)
        slot[kind] = box
    end
    if not box then return end
    box:SetShown(on and true or false)
    if on and box.formatter and box.size ~= slot:GetWidth() then
        Ring(box, slot:GetWidth())
    end
end

function Tools.UpdateCues(host)
    if not host.unit or InCombatLockdown() then return end
    local db = ns.db
    for i = 1, 3 do
        local slot = host.slots[i]
        if slot and slot:IsShown() then
            EnableCue(host, slot, "mine", db.ownHots)
            if i < 3 then
                local plan = ns.Plan(slot.spell.key)
                EnableCue(host, slot, "swift", db.swiftCue and ns.HighestRank(ns.SWIFTMEND))
                EnableCue(host, slot, "bloom", db.bloomCue and plan and plan.bloom > 0)
            end
        end
    end
end

function Tools.Refresh(host)
    for _, slot in ipairs(host.slots) do
        if slot.mine then slot.mine:UpdateAllAuras() end
        if slot.swift then slot.swift:UpdateAllAuras() end
        if slot.bloom then slot.bloom:UpdateAllAuras() end
    end
    for _, slot in pairs(host.cures or empty) do
        if slot.container then slot.container:UpdateAllAuras() end
    end
end

-- A cyan strip grows from the actual health edge, separately from estimated HoTs.
-- The calculator's third result excludes my own cast. Do not subtract secret totals.
local function PaintIncoming(host)
    local bar, health = host.prediction, host.health
    local calc = bar.calc
    if health ~= bar.health then
        bar.clip:ClearAllPoints()
        bar.clip:SetAllPoints(health)
        bar.health = health
    end
    local fill = health:GetStatusBarTexture()
    if not fill then return end
    local vertical, reverse = health:GetOrientation() == "VERTICAL", health:GetReverseFill()
    local length = vertical and health:GetHeight() or health:GetWidth()
    if ns.issecret(length) or type(length) ~= "number" or length <= 0 then return end
    if fill ~= bar.fill or length ~= bar.length or vertical ~= bar.vertical or reverse ~= bar.reverse then
        bar:ClearAllPoints()
        bar:SetOrientation(vertical and "VERTICAL" or "HORIZONTAL")
        bar:SetReverseFill(reverse)
        if vertical then
            bar:SetSize(5, length)
            bar:SetPoint(reverse and "TOPRIGHT" or "BOTTOMRIGHT", fill, reverse and "BOTTOMRIGHT" or "TOPRIGHT")
        else
            bar:SetSize(length, 5)
            bar:SetPoint(reverse and "TOPRIGHT" or "TOPLEFT", fill, reverse and "TOPLEFT" or "TOPRIGHT")
        end
        bar.fill, bar.length, bar.vertical, bar.reverse = fill, length, vertical, reverse
    end
    UnitGetDetailedHealPrediction(host.unit, "player", calc)
    local _, _, others = calc:GetIncomingHeals()
    bar:SetMinMaxValues(0, calc:GetMaximumHealth())
    bar:SetValue(others)
    bar:Show()
    return true
end

function Tools.Predict(host)
    local bar = host.prediction
    if not bar then return end
    if not ns.db.incoming or not host.health then bar:Hide() return end
    local ok, shown = pcall(PaintIncoming, host)
    if not ok or not shown then bar:Hide() end -- restrictions can change by zone or unit
end

local function SetupPrediction(host)
    if host.prediction or type(CreateUnitHealPredictionCalculator) ~= "function"
        or type(UnitGetDetailedHealPrediction) ~= "function" then return end
    local clip = CreateFrame("Frame", nil, host)
    clip:SetClipsChildren(true)
    local bar = CreateFrame("StatusBar", nil, clip, "DisableUntrustedLayoutScriptsTemplate")
    bar:Hide()
    bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    bar:SetStatusBarColor(0.15, 0.86, 1, 0.92)
    bar.clip, bar.calc = clip, CreateUnitHealPredictionCalculator()
    host.prediction = bar
end

function Tools.Layout(host, shown, place)
    if host.demo and host.demo.everything then return end
    for _, slot in pairs(host.cures or empty) do slot:Hide() end
    for i, spell in ipairs(Tools.Cleanses()) do
        host.cures = host.cures or {}
        local id = spell.ids[1]
        local slot = host.cures[id] or Dispel(host, spell)
        host.cures[id] = slot
        place(slot, host, shown + i - 1, host.raid)
        slot.ghost:SetAlpha(ns.db.click and 0.25 or 0)
        slot:Show()
    end
    if not host.unit then return end
    if ns.db.incoming then ns.Try("incoming healing", SetupPrediction, host) end
    Tools.Predict(host)
    if ns.db.recentHits and not host.hit then
        host.hit = host:CreateTexture(nil, "OVERLAY")
        host.hit:SetPoint("TOPLEFT", 2, -2)
        host.hit:SetPoint("TOPRIGHT", -2, -2)
        host.hit:SetHeight(3)
        host.hit:SetColorTexture(1, 0.33, 0.09, 1)
    end
    if ns.db.priorityMark and not host.star and host.raid ~= "priority" then
        host.star = host:CreateTexture(nil, "OVERLAY")
        host.star:SetSize(14, 14)
        host.star:SetPoint("TOPLEFT", -5, 5)
        host.star:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
    end
    Tools.UpdateCues(host)
end

function Tools.ClearHits() hits = {} end

function Tools.Hit(unit)
    if not ns.db.recentHits or ns.issecret(unit) or type(unit) ~= "string" then return end
    if unit == "player" and ns.RaidMode() then unit = ns.MyRaidUnit() or unit end
    if unit == "player" or unit:match("^party%d$") or unit:match("^raid%d%d?$") then hits[unit] = GetTime() end
end

function Tools.Tick(host)
    if host.hit then
        local at = ns.db.recentHits and hits[host.unit]
        host.hit:SetAlpha(at and math.max(0, 1 - (GetTime() - at) / 2) or 0)
    end
    if host.star then host.star:SetShown(ns.db.priorityMark and ns.Priority.Marked(host.unit)) end
end
