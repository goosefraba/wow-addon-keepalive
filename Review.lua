-- Local notes only. Nothing here goes into a replay or a result code.
local _, ns = ...
local Review = {}
ns.Review = Review

local WINDOW, DEATHS, LINES, KEEP = 15, 12, 30, 60
local live, pool, sampled
local secret = ns.issecret
local spells = { "rejuv", "regrowth", "wild", "touch", "swift", "tranq" }
Review.spells = spells
Review.labels = { rejuv = "Rejuvenation", regrowth = "Regrowth", wild = "Wild Growth",
    touch = "Healing Touch", small = "Healing Touch (low)", swift = "Swiftmend", tranq = "Tranquility",
    innervate = "Innervate", Curse = "Remove Curse", Poison = "Poison cure" }

local function Number(n, limit)
    if not secret(n) and type(n) == "number" and n >= 0 and n <= (limit or 1e10) then return n end
end

local function Name(text)
    if not secret(text) and type(text) == "string" and #text <= 96 and not text:find("[%c|]") then return text end
end

local function ReadMana()
    return Number(UnitPower("player", Enum.PowerType.Mana)), Number(UnitPowerMax("player", Enum.PowerType.Mana))
end

-- Keep only a fresh pre-pull reading. Combat mana may be opaque.
function Review.Sample()
    if not ns.db.manaReview or live or InCombatLockdown() or not IsInGroup() then return end
    local now = GetTime()
    if sampled and now - sampled < 0.5 then return end
    sampled, pool = now, ReadMana()
end

local function Ready()
    if not ns.HighestRank(ns.GROUP[4]) or not C_Spell.GetSpellCooldown then return end
    local ok, cd = pcall(C_Spell.GetSpellCooldown, 29166)
    if ok and not secret(cd) and type(cd) == "table" and not secret(cd.isEnabled) and not secret(cd.isActive)
        and cd.isEnabled and cd.isActive == false then return true end
end

local function Cost(id)
    if not C_Spell.GetSpellPowerCost then return end
    local ok, costs = pcall(C_Spell.GetSpellPowerCost, id)
    if not ok or secret(costs) or type(costs) ~= "table" then return end
    for _, row in ipairs(costs) do
        if not secret(row) and type(row) == "table" and Number(row.type) == Enum.PowerType.Mana then
            if secret(row.costPerSec) or (row.costPerSec or 0) > 0 then return end
            return Number(row.cost)
        end
    end
end

function Review.Reset() live, pool, sampled = nil, nil, nil end

local function Roster()
    local ids = {}
    for _, unit in ipairs(ns.Count.Units()) do
        if UnitExists(unit) then
            local guid = UnitGUID(unit)
            if secret(guid) or type(guid) ~= "string" then return end
            ids[#ids + 1] = unit .. "=" .. guid
        end
    end
    return table.concat(ids, ",")
end

function Review.Begin()
    live = nil
    if not IsInGroup() or not (ns.db.manaReview or ns.db.deathReview) then return end
    live = { start = GetTime(), roster = Roster(), events = {}, hits = {}, hots = {}, sent = {}, deaths = ns.db.deathReview and {} or nil }
    if ns.db.manaReview then
        local first = ReadMana()
        if not first and sampled and live.start - sampled <= 2 then first = pool end
        live.mana = { first = first, casts = {}, spent = {}, missing = {}, heal = {}, lost = 0, early = 0, uses = 0 }
    end
    pool, sampled = nil, nil
end

local function Unit(unit)
    if secret(unit) or type(unit) ~= "string" then return end
    if ns.IsMe(unit) then return "player" end
    if unit:match("^party[1-4]$") or unit:match("^raid%d%d?$") then return unit end
end

function Review.Roster()
    if not live then return end
    local roster = Roster()
    if not roster or roster ~= live.roster then
        live.hits, live.events, live.hots, live.sent = {}, {}, {}, {}
        live.roster = roster
    end
end

local function Add(t, kind, key, unit)
    if not live.deaths then return end
    local events = live.events
    if #events >= 64 then table.remove(events, 1) end
    events[#events + 1] = { time = t, kind = kind, key = key, unit = unit }
end

function Review.Hit(unit)
    if not live or not live.deaths or secret(unit) or type(unit) ~= "string" or (unit ~= "player" and ns.IsMe(unit)) then return end
    unit = Unit(unit)
    if not unit then return end
    local list = live.hits[unit] or {}
    live.hits[unit] = list
    if #list == LINES then table.remove(list, 1) end
    list[#list + 1] = GetTime()
end

function Review.Sent(cast, key, unit)
    if not live or not key or not cast then return end
    unit = Unit(unit)
    live.sent[cast] = { unit = unit, key = key }
    Add(GetTime(), "attempt", key, unit)
end

function Review.Failed(cast)
    local sent = live and live.sent[cast]
    if not sent then return end
    live.sent[cast] = nil
    Add(GetTime(), "failed", sent.key, sent.unit)
end

local function Expired(hot)
    Add(hot.ends, hot.bloom and "bloom" or "expired", hot.key, hot.unit)
end

function Review.Success(cast, id, key, target)
    if not live then return end
    local now, sent, mana = GetTime(), live.sent[cast], live.mana
    if cast then live.sent[cast] = nil end
    local unit = sent and sent.unit or Unit(target)
    Add(now, "cast", key, unit)
    if key == "innervate" then
        if mana then mana.uses = mana.uses + 1 end
        return
    end
    if key == "Poison" or key == "Curse" then return end
    local cost = mana and Cost(id)
    if mana then
        local row = key == "small" and "touch" or key
        mana.casts[row] = (mana.casts[row] or 0) + 1
        mana.spent[row] = (mana.spent[row] or 0) + (cost or 0)
        if not cost then mana.missing[row] = true end
    end
    if not unit or (key ~= "regrowth" and key ~= "rejuv") then return end
    local plan = ns.Plan(key)
    if not plan then return end
    local slot = unit .. key
    local old = live.hots[slot]
    if old and old.ends <= now then
        Expired(old)
    elseif old and old.ends > now + 0.3 then
        Add(now, "refresh", key, unit)
        if mana then
            mana.early = mana.early + 1
            if old.cost then
                -- A proportional estimate. Regrowth also has an immediate heal.
                mana.lost = mana.lost + old.cost * (old.ends - now) / old.duration
            else
                mana.unknownLoss = true
            end
        end
    end
    live.hots[slot] = { unit = unit, key = key, ends = now + plan.duration, duration = plan.duration,
        bloom = plan.bloom > 0, cost = cost }
end

function Review.Died(unit)
    if not live then return end
    local now, victim = GetTime(), Unit(unit)
    for slot, hot in pairs(live.hots) do
        if hot.unit == victim then
            if hot.ends <= now then Expired(hot) end
            live.hots[slot] = nil
        end
    end
    local deaths = live.deaths
    if not deaths or #deaths >= DEATHS then return end
    local rows = {}
    local function Push(at, kind, key, who)
        if at >= now - WINDOW and at <= now then
            rows[#rows + 1] = { age = now - at, kind = kind, key = key, order = #rows + 1,
                target = who and (who == victim and "victim" or "other") or nil }
        end
    end
    for _, at in ipairs(live.hits[victim] or {}) do Push(at, "hit") end
    for _, e in ipairs(live.events) do
        if e.unit == victim or (e.kind ~= "expired" and e.kind ~= "bloom" and e.kind ~= "refresh") then
            Push(e.time, e.kind, e.key, e.unit)
        end
    end
    table.sort(rows, function(a, b) return a.age > b.age or a.age == b.age and a.order < b.order end)
    local clipped = #rows > LINES
    while #rows > LINES do table.remove(rows, 1) end
    deaths[#deaths + 1] = { unit = victim, name = Name(ns.Count.ReadableName(unit)) or victim,
        time = now - live.start, rows = rows, clipped = clipped }
end

function Review.End()
    local notes = live
    live = nil
    if not notes then return end
    local mana = notes.mana
    if mana then
        mana.seconds = GetTime() - notes.start
        mana.last, mana.max = ReadMana()
        if mana.max and mana.max > 0 and mana.last and mana.last < mana.max * 0.3 and Ready() then
            mana.available = true
        end
    end
    if mana and not next(mana.casts) and mana.uses == 0 then mana = nil end
    if not mana and (not notes.deaths or #notes.deaths == 0) then return end
    return { deaths = notes.deaths, mana = mana }
end

-- Sanitize local saves and cap their size. Only an anonymous replay row is kept
-- for the practice view. Names are never substituted into the shared replay.
local kinds = { hit = true, attempt = true, failed = true, cast = true, expired = true, bloom = true, refresh = true }
function Review.Clean(notes)
    if type(notes) ~= "table" then return end
    local out, m = {}, notes.mana
    if type(m) == "table" and Number(m.seconds, 86400) then
        local copy = { casts = {}, spent = {}, missing = {}, heal = {}, available = m.available == true, unknownLoss = m.unknownLoss == true }
        for _, key in ipairs({ "first", "last", "max", "seconds" }) do copy[key] = Number(m[key]) end
        for _, key in ipairs({ "lost", "early", "uses" }) do copy[key] = Number(m[key]) or 0 end
        for _, key in ipairs(spells) do
            if type(m.casts) == "table" and Number(m.casts[key]) and m.casts[key] > 0 then
                copy.casts[key] = m.casts[key]
                copy.spent[key] = type(m.spent) == "table" and Number(m.spent[key]) or 0
                copy.heal[key] = type(m.heal) == "table" and Number(m.heal[key]) or 0
                copy.missing[key] = type(m.missing) == "table" and m.missing[key] == true
            end
        end
        out.mana = copy
    end
    for i = 1, DEATHS do
        local d = type(notes.deaths) == "table" and notes.deaths[i]
        if type(d) == "table" and Name(d.name) and Number(d.time, 86400) and type(d.rows) == "table" then
            local copy = { name = d.name, time = d.time, rows = {}, who = Number(d.who, 40), clipped = d.clipped == true }
            for j = 1, LINES do
                local row = d.rows[j]
                if type(row) == "table" and kinds[row.kind] and Number(row.age, WINDOW) and (row.kind == "hit" or Review.labels[row.key]) then
                    copy.rows[#copy.rows + 1] = { kind = row.kind, key = row.key, age = row.age,
                        target = (row.target == "victim" or row.target == "other") and row.target or nil }
                end
            end
            out.deaths = out.deaths or {}
            out.deaths[#out.deaths + 1] = copy
        end
    end
    if out.deaths or out.mana then return out end
end

function Review.Finish(fight, pull, sums)
    local notes = pull.review
    if not notes then return end
    if notes.mana then notes.mana.heal = sums end
    local rec = pull.record
    for _, death in ipairs(notes.deaths or {}) do
        if rec and rec.order and rec.index[death.unit] then death.who = rec.order[rec.index[death.unit]] end
    end
    fight.review = Review.Clean(notes)
end

function Review.Trim(fights)
    if #fights > KEEP then fights[#fights - KEEP].review = nil end
end

-- Compare only healing with a matching, fully priced set of successful casts.
function Review.Rates(mana)
    local rates = { spent = 0, heal = 0, rows = {} }
    for _, key in ipairs(spells) do
        if mana.casts[key] then
            local cost, heal = mana.spent[key], mana.heal[key]
            local rate = not mana.missing[key] and cost > 0 and heal / cost or nil
            local row = { key = key, cost = cost, heal = heal, rate = rate, count = mana.casts[key] }
            rates.rows[#rates.rows + 1] = row
            if rate then
                rates.spent, rates.heal = rates.spent + cost, rates.heal + heal
                if not rates.best or rate > rates.best.rate then rates.best = row end
                if not rates.worst or rate < rates.worst.rate then rates.worst = row end
            elseif mana.missing[key] then rates.partial = true end
        end
    end
    if rates.spent > 0 then rates.average = rates.heal / rates.spent end
    return rates
end

function Review.Previous(fight)
    if not fight.boss then return end
    local previous
    for _, other in ipairs(ns.db.stats.fights) do
        if other == fight then return previous end
        if other.boss and other.name == fight.name and other.place == fight.place then
            local rates = other.review and other.review.mana and Review.Rates(other.review.mana)
            previous = rates and not rates.partial and rates.average or nil
        end
    end
end
