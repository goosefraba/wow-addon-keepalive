-- How much healing a running HoT still has to give.
--
-- The time left on a HoT is secret, so the addon never learns the number it shows. It prepares a
-- list "this many seconds left = this text" out of combat and hands it to the client, which picks
-- the line itself. The amounts are estimates for your highest rank, without critical heals.

local _, ns = ...

local issecret = (type(issecretvalue) == "function") and issecretvalue or function() return false end

-- Talent tree nodes of the Forever druid tree.
local NODE = { genesis = 104924, giftOfNature = 104916, improvedRejuvenation = 104914, splendor = 104928, bloom = 104918 }

-- total: healing per rank as in the tooltip. perTick: share of bonus healing added to every tick.
local HEAL = {
    rejuv = { total = { 32, 48, 92, 128, 168, 204, 284, 376, 496, 644, 776 },
        perTick = 0.20, tick = 3, duration = 12, splendor = 3, bloom = true },
    regrowth = { total = { 91, 154, 224, 294, 364, 476, 616, 791, 994 },
        perTick = 0.071, tick = 3, duration = 21, splendor = 6, bloom = true },
    -- Ticks start big and get smaller. The game does not say by how much: taper is an assumption.
    wild = { total = { 336, 490, 679 }, perTick = 0.066, tick = 1, duration = 7, taper = 0.1 },
}

local SPIRIT = 5
local stats = { healing = 0, spirit = 0 }
local plans = {}
local formatters = {}

-- Keeps the last readable value: stats may be secret in combat.
local function ReadStats()
    local ok, healing = pcall(GetSpellBonusHealing)
    if ok and not issecret(healing) and type(healing) == "number" then stats.healing = healing end
    local ok2, _, spirit = pcall(UnitStat, "player", SPIRIT)
    if ok2 and not issecret(spirit) and type(spirit) == "number" then stats.spirit = spirit end
end

local function TalentRank(node)
    local ok, rank = pcall(function()
        local config = C_ClassTalents.GetActiveConfigID()
        local info = config and C_Traits.GetNodeInfo(config, node)
        return info and (info.currentRank or info.activeRank)
    end)
    if ok and not issecret(rank) and type(rank) == "number" then return rank end
    return 0
end

-- Seconds Nature's Splendor adds to this HoT, 0 without the talent.
function ns.ExtraTime(key)
    local extra = HEAL[key] and HEAL[key].splendor
    return extra and TalentRank(NODE.splendor) > 0 and extra or 0
end

-- A step starts at its breakpoint. Put it just after the tick so a heal
-- due at exactly 3 seconds no longer counts once only 3 seconds remain.
local function TickStart(plan, left)
    return (left - 1) * plan.tick + 0.00001
end

-- The client evaluates these curves on an opaque duration. The only consumers
-- of the resulting numbers are native StatusBars. Zero time means no aura.
local function ForecastCurve(plan, component)
    local curve = C_CurveUtil.CreateCurve()
    curve:SetType(Enum.LuaCurveType.Step)
    curve:AddPoint(0, 0)
    for left, total in ipairs(plan) do
        local x = TickStart(plan, left)
        local value = total
        if component == "ticks" then value = (total - plan.bloom) / plan.full end
        if component == "bloom" then value = plan.bloom / plan.full end
        curve:AddPoint(x, value)
    end
    return curve
end

local function BuildPlan(key, rank)
    local heal = HEAL[key]
    local ticks = heal.duration / heal.tick
    local perTick = heal.total[rank] / ticks + heal.perTick * stats.healing
    perTick = perTick * (1 + 0.02 * TalentRank(NODE.genesis)) * (1 + 0.02 * TalentRank(NODE.giftOfNature))
    if key == "rejuv" then perTick = perTick * (1 + 0.05 * TalentRank(NODE.improvedRejuvenation)) end
    local extra = ns.ExtraTime(key)
    ticks = ticks + extra / heal.tick

    local plan = { tick = heal.tick, duration = ticks * heal.tick, extra = extra, bloom = 0 }
    if heal.bloom and TalentRank(NODE.bloom) > 0 then plan.bloom = stats.spirit end
    -- plan[n]: healing still to come with n ticks left.
    local sum = plan.bloom
    for left = 1, ticks do
        local weight = heal.taper and 1 + (left - (ticks + 1) / 2) * heal.taper or 1
        sum = sum + perTick * weight
        plan[left] = math.floor(sum + 0.5)
    end
    plan.full = plan[ticks]
    return plan
end

local function Short(amount)
    if amount < 1000 then return tostring(amount) end
    return ("%.1fk"):format(amount / 1000)
end
ns.ShortAmount = Short

-- Returns true when any number changed.
function ns.UpdatePlans()
    ReadStats()
    local changed = false
    for _, spell in ipairs(ns.SPELLS) do
        local rank = HEAL[spell.key] and ns.HighestRank(spell)
        local plan = rank and HEAL[spell.key].total[rank] and BuildPlan(spell.key, rank) or nil
        local signature = plan and table.concat(plan, ",") .. "/" .. plan.duration .. "/" .. plan.bloom or "none"
        local previous = plans[spell.key]
        if not previous or previous.signature ~= signature then
            if plan then
                plan.ticksCurve = ForecastCurve(plan, "ticks")
                plan.bloomCurve = plan.bloom > 0 and ForecastCurve(plan, "bloom") or nil
                plan.totalCurve = ForecastCurve(plan, "total")
            end
            plans[spell.key] = { plan = plan, signature = signature }
            changed = true
        end
    end
    return changed
end

function ns.Plan(key)
    return plans[key] and plans[key].plan
end

function ns.Stats()
    return stats.healing, stats.spirit, TalentRank(NODE.bloom) > 0
end

-- With "seconds" left there are ceil(seconds / tick) ticks to come.
function ns.HealingLeft(key, seconds)
    local plan = ns.Plan(key)
    if not plan or seconds <= 0 then return 0 end
    return plan[math.min(#plan, math.ceil(seconds / plan.tick))]
end

-- Options for SetDurationText; nil means the client's own seconds.
function ns.TextOptions(spell)
    local mode, plan = ns.db.number, ns.Plan(spell.key)
    if mode == "seconds" or (mode == "healing" and not plan) then return nil end
    local rules = {}
    if mode == "off" then
        rules[1] = { threshold = 0, format = "" }
    else
        for left = 1, #plan do
            rules[left] = { threshold = left == 1 and 0 or TickStart(plan, left), format = Short(plan[left]) }
        end
    end
    local formatter = formatters[spell.key] or C_StringUtil.CreateNumericRuleFormatter()
    formatters[spell.key] = formatter
    formatter:SetBreakpoints(rules)
    return { textFormatter = formatter }
end

---------------------------------------------------------------------------------------------------
-- The lighter stretch on the health bar: healing still to come, starting where the health ends
---------------------------------------------------------------------------------------------------

-- Every visible segment is an addon-owned bar with a fixed 0..1 range. With
-- tick estimates, aura buttons supply clocks only. A simple timer fallback
-- uses its own native fill as the anchor if a clock cannot be bound.
-- The transparent native ruler still normalizes the full heal against maximum HP.
-- Wild Growth starts at the health edge. Both potential Blooms follow all ticks.
local GONE, SPAN = 0.01, 1024

function ns.CreateHealRuler(parent, chained)
    local ruler = CreateFrame("StatusBar", nil, parent, chained and "DisableUntrustedLayoutScriptsTemplate" or nil)
    ruler:EnableMouse(false)
    ruler:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    ruler:SetStatusBarColor(1, 1, 1, 0)
    ruler:SetMinMaxValues(0, 1)
    ruler:SetValue(0)
    return ruler
end

-- Pass even a secret maximum straight to the client's StatusBar. Do not divide by
-- it in Lua or inspect the size of the fill. These setters are allowed secret arguments.
function ns.SetHealRuler(ruler, maximum, amount)
    ruler:SetMinMaxValues(0, maximum)
    ruler:SetValue(amount)
end

-- Corners of the side where a bar grows, and the matching corners of what is attached there.
local GROWS = {
    right = { "TOPRIGHT", "BOTTOMRIGHT", "TOPLEFT", "BOTTOMLEFT" },
    left = { "TOPLEFT", "BOTTOMLEFT", "TOPRIGHT", "BOTTOMRIGHT" },
    up = { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" },
    down = { "BOTTOMLEFT", "BOTTOMRIGHT", "TOPLEFT", "TOPRIGHT" },
}

local function AttachSizer(sizer, fill, grows)
    local p = GROWS[grows]
    sizer:ClearAllPoints()
    sizer:SetPoint(p[3], fill, p[1])
    sizer:SetPoint(p[4], fill, p[2])
end

local GOLD = { 1, 0.73, 0.16 }

local function CreatePart(clip, spell, live)
    local part = { spell = spell, sizer = CreateFrame("Frame", nil, clip, live and "DisableUntrustedLayoutScriptsTemplate" or nil) }
    if live then
        part.sizer:SetSize(SPAN, SPAN)
        part.ruler = ns.CreateHealRuler(clip, true)
        part.ruler:SetAllPoints(part.sizer)
    else
        part.sizer:SetSize(GONE, GONE)
    end
    local bar = CreateFrame("StatusBar", nil, clip, live and "DisableUntrustedLayoutScriptsTemplate" or nil)
    bar:EnableMouse(false)
    bar:SetAllPoints(part.ruler and part.ruler:GetStatusBarTexture() or part.sizer)
    bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    part.bar, part.fill = bar, bar:GetStatusBarTexture()
    return part
end

-- Forever reuses the same opaque duration object for assignments, refreshes
-- and clears. Obtain it from our timer while the client is configuring the
-- button. No aura data, time, stack count or aura visibility is read in Lua.
local function ReadClock(timer)
    local clock = timer:GetTimerDuration()
    if not issecret(clock) then return clock end
end

function ns.BindClock(owner)
    local ok, clock = pcall(ReadClock, owner.timer)
    if ok and clock then owner.clock = clock end
    return owner.clock
end

local function AddClock(glow, part, filter, unit)
    local source = CreateFrame("AuraContainer", nil, glow.clip, "CustomAuraContainerTemplate")
    source:SetAllPoints(glow.clip)
    source:EnableMouse(false)
    source:SetAlpha(0)
    part.source = source
    local ids = {}
    for _, id in ipairs(part.spell.ids) do ids[id] = true end
    source:AddAuraSlot(part.spell.key, filter, {
        candidateFilters = { includeSpellIDs = ids },
        initializeFrame = function(button)
            button:SetAllPoints(source)
            button:EnableMouse(false)
            local timer = CreateFrame("StatusBar", nil, button)
            timer:SetAllPoints(part.ruler:GetStatusBarTexture())
            timer:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
            timer:SetStatusBarColor(unpack(ns.db.colorGlow))
            timer:EnableMouse(false)
            part.timer, part.timerFill = timer, timer:GetStatusBarTexture()
            button:SetDurationBar(timer, { direction = Enum.StatusBarTimerDirection.RemainingTime })
            ns.BindClock(part)
        end,
    })
    source:SetUnit(unit)
end

function ns.CreateGlow(host, filter)
    local clip = CreateFrame("Frame", nil, host)
    clip:Hide()
    clip:SetClipsChildren(true)
    local glow = { clip = clip, parts = {}, grows = "right" }
    for i, spell in ipairs(ns.HOTS) do
        local part = CreatePart(clip, spell, host.unit)
        if i < 3 then
            part.bloom = CreatePart(clip, spell, host.unit)
            part.bloom.final = true
        end
        glow.parts[i] = part
        if host.unit then AddClock(glow, part, filter, host.unit) end
    end
    local r, g, w = unpack(glow.parts)
    glow.chain = { w, r, g, r.bloom, g.bloom }
    for i = 2, #glow.chain do
        local part = glow.chain[i]
        part.anchor = glow.chain[i - 1].fill
        AttachSizer(part.sizer, part.anchor, "right")
    end
    host.glow = glow
    ns.ColorGlow(host)
end

-- health: a status bar of the party frame, or { region, fill, width } in the test fight.
function ns.AttachGlow(host, health)
    local glow = host.glow
    if not glow then return end
    glow.health, glow.retry, glow.ready, glow.issue = nil, nil, nil, nil
    glow.capacity, glow.length = nil, nil
    glow.clip:Hide()
    -- A protected overlay would lock the party frame's health bar during combat: rather show nothing.
    if not health or glow.clip:IsProtected() then return end
    local region = health.region or health
    glow.clip:ClearAllPoints()
    glow.clip:SetAllPoints(region)
    glow.clip:SetFrameStrata(region:GetFrameStrata())
    glow.clip:SetFrameLevel(region:GetFrameLevel() + 1)
    glow.health = health
    glow.fill = nil
    ns.UpdateGlow(host)
end

local function SetForecast(part, plan, slot)
    -- Prefer the same clock that drives the visible number. The independent
    -- health overlay also tracks spells whose icons are disabled in raids.
    local clock = slot and slot:IsShown() and (slot.clock or ns.BindClock(slot))
        or part.clock or ns.BindClock(part)
    if not clock then return false end
    part.bar:SetValue(clock:EvaluateRemainingDuration(plan.ticksCurve))
    if part.bloom then
        if plan.bloomCurve then
            part.bloom.bar:SetValue(clock:EvaluateRemainingDuration(plan.bloomCurve))
        else
            part.bloom.bar:SetValue(0)
        end
    end
    if slot and slot.lineReady and ns.db.strips then
        slot.line:SetValue(clock:EvaluateRemainingDuration(plan.totalCurve))
    end
    return true
end

local function ClearPart(part)
    part.bar:SetValue(0)
    if part.bloom then part.bloom.bar:SetValue(0) end
end

-- The length of a ruler is fixed. For a 200 px bar, a full heal of 500 and
-- 2000 max HP, the native fill is SPAN * (500 * 200 / SPAN) / 2000 = 50 px.
-- The clip limits the sum to missing health, even if a single HoT can top off a unit.
local function SizeForecast(host, glow, length, refresh)
    local maximum = UnitHealthMax(host.unit)
    local hidden = issecret(maximum)
    if not hidden and (type(maximum) ~= "number" or maximum <= 0) then
        return false, "is waiting for maximum HP"
    end
    local capacity = hidden and "hidden" or maximum
    local changed = refresh or glow.capacity ~= capacity or glow.length ~= length
    local usable, partial = false, false
    for _, part in ipairs(glow.chain) do
        local plan = ns.Plan(part.spell.key)
        local amount = plan and plan.full or 0
        if changed or part.amount ~= amount or part.retry then
            local ok = pcall(ns.SetHealRuler, part.ruler, maximum, amount * length / SPAN)
            part.retry = not ok
            if ok then part.amount = amount end
        end
        if part.retry then partial = true end
        if part.amount and part.amount > 0 then usable = true end
    end
    glow.capacity, glow.length = capacity, length
    if partial then return usable, "is retrying a spell's estimate" end
    return true
end

local function LayoutGlow(host, glow, health, refresh)
    local fill, grows, length = health.fill, "right", health.width
    if not health.region then
        if health:IsForbidden() then return false, "is waiting for the health bar" end
        fill = health:GetStatusBarTexture()
        local vertical, reverse = health:GetOrientation() == "VERTICAL", health:GetReverseFill()
        grows = vertical and (reverse and "down" or "up") or (reverse and "left" or "right")
        if vertical then length = health:GetHeight() else length = health:GetWidth() end
        -- A Blizzard or third-party health frame can use a different UI scale.
        local scale, own = health:GetEffectiveScale(), glow.clip:GetEffectiveScale()
        if not issecret(length) and type(length) == "number" and not issecret(scale) and not issecret(own) and own > 0 then
            length = length * scale / own
        else
            if vertical then length = glow.clip:GetHeight() else length = glow.clip:GetWidth() end
        end
    end
    if not fill then return false, "has no health fill" end
    if issecret(length) or type(length) ~= "number" or length <= 0 then
        return glow.ready, "is waiting for the bar size"
    end
    if glow.fill ~= fill or glow.grows ~= grows then
        AttachSizer(glow.chain[1].sizer, fill, grows)
        glow.fill = fill
    end
    local vertical = grows == "up" or grows == "down"
    if glow.grows ~= grows or glow.relink then
        for i = 2, #glow.chain do
            local part, previous = glow.chain[i], glow.chain[i - 1]
            local edge = previous.simple and previous.timerFill or previous.fill
            if part.anchor ~= edge or glow.grows ~= grows then
                AttachSizer(part.sizer, edge, grows)
                part.anchor = edge
            end
        end
        glow.relink = nil
    end
    if glow.grows ~= grows then
        for _, part in ipairs(glow.chain) do
            local orientation, reverse = vertical and "VERTICAL" or "HORIZONTAL", grows == "left" or grows == "down"
            if part.ruler then
                part.ruler:SetOrientation(orientation)
                part.ruler:SetReverseFill(reverse)
                if part.timer then part.timer:SetOrientation(orientation) part.timer:SetReverseFill(reverse) end
            end
            part.bar:SetOrientation(orientation)
            part.bar:SetReverseFill(reverse)
        end
        glow.grows = grows
    end

    if host.unit then return SizeForecast(host, glow, length, refresh) end
    -- Trial and edit mode have plain, unrestricted bars and simulated health.
    for _, part in ipairs(glow.chain) do
        local share = host.demo.share[part.spell.key] or 0
        local size = math.max(GONE, length * math.min(1, share))
        if part.size ~= size or part.vertical ~= vertical then
            if vertical then part.sizer:SetHeight(size) else part.sizer:SetWidth(size) end
            part.size, part.vertical = size, vertical
        end
    end
    return true
end

-- If a client cannot supply a duration handle, retain its native timer on
-- that spell. The fallback runs in the aura container, separately from all
-- other spells. The status command distinguishes it from tick estimates.
local function PaintForecast(host, glow)
    glow.fallback = false
    for i, part in ipairs(glow.parts) do
        local plan, slot = ns.Plan(part.spell.key), host.slots[i]
        local simple = false
        if plan then
            local ok, active = pcall(SetForecast, part, plan, slot)
            simple = not ok or not active
        end
        if not plan or simple then
            ClearPart(part)
            if slot and slot.line then slot.line:SetValue(0) end
        end
        if part.simple ~= simple then
            part.source:SetAlpha(simple and 1 or 0)
            part.simple, glow.relink = simple, true
            if slot and slot.ruler then
                slot.simple = simple
                slot.ruler:SetValue(simple and slot.lineReady and ns.db.strips and plan.full or 0)
            end
        end
        if simple then glow.fallback = true end
    end
end

function ns.UpdateGlow(host, refresh)
    local glow = host.glow
    if not glow then return end
    if host.unit and (ns.db.strips or ns.db.glow) then PaintForecast(host, glow) end
    if not glow.health then return end
    if not ns.db.glow then
        glow.capacity, glow.retry, glow.issue = nil, nil, nil
        glow.clip:Hide()
        return
    end
    if not refresh and glow.retry and GetTime() < glow.retry then return end
    local ok, ready, issue = pcall(LayoutGlow, host, glow, glow.health, refresh)
    if not ok then
        ready, issue = false, "is waiting for access to the bar"
    end
    glow.ready, glow.issue = ready, issue
    glow.retry = issue and GetTime() + 1 or nil
    glow.clip:SetAlpha(ns.db.glowAlpha / 100)
    glow.clip:SetShown(ready and true or false)
end

function ns.ColorGlow(host)
    if not host.glow then return end
    for _, part in ipairs(host.glow.chain) do
        local c = part.final and ns.db.splitBloom and GOLD or ns.db.colorGlow
        part.bar:SetStatusBarColor(c[1], c[2], c[3], 1)
        if part.timer and not InCombatLockdown() then
            pcall(part.timer.SetStatusBarColor, part.timer, c[1], c[2], c[3], 1)
        end
    end
end

function ns.FilterGlow(host, filter)
    if not host.glow then return end
    for _, part in ipairs(host.glow.parts) do
        if part.source then part.source:SetAuraSlotFilterString(part.spell.key, filter) end
    end
end
