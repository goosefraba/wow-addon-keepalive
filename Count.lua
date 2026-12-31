-- Counts what you cast in real play, all time: ns.db.stats.
--
--   * Casts: the game tells addons about your own casts, also in combat. Exact.
--   * Blooms: not visible in combat. Worked out from your casts: a Rejuvenation or Regrowth that was
--     not renewed before its time was up has run out and bloomed.
--   * Healing per spell: from the game's own damage meter, which can be read after a fight.
--   * Fights, records and the streak: group fights only, healing yourself alone is no achievement.
--   * Deaths: seen by the ticker, in your party only.

local _, ns = ...

local Count = {}
ns.Count = Count

local issecret = ns.issecret
local LATE = 0.3        -- seconds a renewal may be early and still counts as "ran out": latency
local CLICK = 0.2       -- seconds between a click on one of our icons and its cast

local Units             -- further down: the unit tokens of your whole group
local running = {}      -- "rejuv|party1" -> { ends, unit, name }
local sent = {}         -- cast GUID -> target, from the start of a cast to its end
local clicked = {}      -- last click on one of our icons: unit, spell, time
local counted = {}      -- damage meter session -> healing already added, or true: finished with it
local open = {}         -- damage meter session -> { fight, day, bestStreak }: fights written in this session
local last              -- the newest of them
local dead = {}         -- unit -> true, as the ticker last saw it
local deaths = 0        -- in the fight that is not written yet
local pending, generation = {}, 0 -- one snapshot per pull, even if the next one has started
local grouped, active
local KEEP_FIGHTS = 1000
local where             -- place and kind at the start of the fight
local encounter         -- the boss fight going on, or over but not written yet: { over, won }
local RECORD_SECONDS = 20 -- shorter fights say nothing about healing per second

local function Numbers(saved)
    local clean = {}
    if type(saved) == "table" then
        for key, value in pairs(saved) do
            if type(key) == "string" and type(value) == "number" and value >= 0 then clean[key] = value end
        end
    end
    return clean
end

-- mine, all: healing in group fights, yours and everybody's. clean: fights in which nobody died.
local DAY = { "fights", "clean", "deaths", "seconds", "mine", "all", "casts", "blooms" }
local FIGHT = { "time", "heal", "seconds", "all", "deaths" }
local RUN = { "time", "total", "deaths" }

local function Filled(saved, keys)
    local numbers, clean = Numbers(saved), {}
    for _, key in ipairs(keys) do clean[key] = numbers[key] or 0 end
    return clean
end

local KINDS = { raid = true, dungeon = true, world = true, pvp = true }

local function IsCode(text, mark)
    return type(text) == "string" and text:match("^" .. mark .. "[%w%-_]+$") ~= nil
end

-- plain: without the replay, for records and the like.
local function Fight(saved, plain)
    if type(saved) ~= "table" then return nil end
    local fight = Filled(saved, FIGHT)
    fight.name = type(saved.name) == "string" and saved.name or "Fight"
    fight.place = type(saved.place) == "string" and saved.place or nil -- since 0.19.0
    fight.kind = KINDS[saved.kind] and saved.kind or nil -- since 0.20.0, as the next two
    if type(saved.boss) == "boolean" then fight.boss = saved.boss end
    fight.won = saved.won == true or nil
    fight.unresolved = saved.unresolved == true or nil
    if plain then return fight end
    fight.review = ns.Review.Clean(saved.review)
    -- since 0.22.0: the fight to play again (Replay.lua), how others healed it, who sent it, why it has no replay
    fight.from = type(saved.from) == "string" and saved.from or nil
    if fight.from and fight.from ~= "a friend" and type(saved.replyTo) == "string" and #saved.replyTo <= 96
        and not saved.replyTo:find("[%c|]") and saved.replyTo:gsub("%-.*", "") == fight.from then
        fight.replyTo = saved.replyTo
    end
    fight.why = fight.unresolved and "the outcome was not recorded" or type(saved.why) == "string" and saved.why or nil
    if IsCode(saved.replay, "KA1") and ns.Replay.Decode(saved.replay) then
        fight.replay, fight.recorded, fight.runs = saved.replay, Numbers(saved).recorded, {}
        for _, run in ipairs(type(saved.runs) == "table" and saved.runs or {}) do
            if type(run) == "table" and type(run.name) == "string" and IsCode(run.code, "KR1")
                and ns.Replay.DecodeRun(run.code) == ns.Replay.ID(saved.replay) then
                local clean = Filled(run, RUN)
                clean.name, clean.code, clean.me, clean.wipe = run.name, run.code, run.me == true or nil, run.wipe == true or nil
                fight.runs[#fight.runs + 1] = clean
            end
        end
    end
    return fight
end
Count.CleanFight = Fight

-- Saved data may be damaged or missing.
local function Load()
    local saved = type(ns.db.stats) == "table" and ns.db.stats or {}
    local single = Numbers(saved)
    local best = type(saved.best) == "table" and saved.best or {}
    local stats = { since = single.since or time(), casts = Numbers(saved.casts), heal = Numbers(saved.heal),
        blooms = single.blooms or 0, renewed = single.renewed or 0, streak = single.streak or 0, bestStreak = single.bestStreak or 0,
        days = {}, fights = {}, best = { heal = Fight(best.heal, true), hps = Fight(best.hps, true) } }
    for key, day in pairs(type(saved.days) == "table" and saved.days or {}) do
        if type(key) == "string" and key:match("^%d%d%d%d%-%d%d%-%d%d$") and type(day) == "table" then
            stats.days[key] = Filled(day, DAY)
            stats.days[key].heal = Numbers(day.heal)
        end
    end
    for _, entry in ipairs(type(saved.fights) == "table" and saved.fights or {}) do
        stats.fights[#stats.fights + 1] = Fight(entry)
        ns.Review.Trim(stats.fights)
    end
    ns.db.stats = stats
end

function Count.Reset()
    ns.Review.Reset()
    ns.db.stats = nil
    running, open, last, deaths = {}, {}, nil, 0
    pending, generation, encounter = {}, generation + 1, nil
    Load()
end

local function DayKey(when)
    return date("%Y-%m-%d", when)
end

local function Today()
    local days, key = ns.db.stats.days, DayKey(time())
    if not days[key] then
        days[key] = Filled(nil, DAY)
        days[key].heal = {}
    end
    return days[key]
end

local function Bloomed()
    local stats, day = ns.db.stats, Today()
    stats.blooms, day.blooms = stats.blooms + 1, day.blooms + 1
end

-- Same fields as Trial.Totals(), and since: when counting began.
function Count.Totals()
    return ns.db.stats
end

---------------------------------------------------------------------------------------------------
-- Casts and Blooms
---------------------------------------------------------------------------------------------------

local TOUCH = ns.SPELLS[4]
local byID = {}
for _, entry in ipairs({ { "rejuv", ns.SPELLS[1] }, { "regrowth", ns.SPELLS[2] }, { "wild", ns.SPELLS[3] },
    { "touch", TOUCH }, { "swift", ns.SWIFTMEND }, { "tranq", ns.GROUP[2] }, { "innervate", ns.GROUP[4] } }) do
    for _, id in ipairs(entry[2].ids) do byID[id] = entry[1] end
end

-- Every rank of Healing Touch below your highest counts as the small one.
local function KeyOf(id)
    local key = byID[id]
    if key == "touch" and id ~= TOUCH.ids[ns.HighestRank(TOUCH) or 0] then return "small" end
    return key
end

-- "First Surname", and the first name alone. Forever gives the surname as the second result.
local function ReadableName(unit)
    if not UnitExists(unit) then return nil end
    local first, surname = UnitName(unit)
    if issecret(first) or issecret(surname) or type(first) ~= "string" or first == "" then return nil end
    if type(surname) ~= "string" or surname == "" then return first, first end
    return first .. " " .. surname, first
end
Count.ReadableName = ReadableName

-- A party unit if possible, otherwise the name, nil when the game does not say.
local function WhoGets(target, spellKey)
    if issecret(target) or type(target) ~= "string" or target == "" then
        return clicked.spell == spellKey and GetTime() - clicked.time < CLICK and clicked.unit or nil
    end
    target = target:gsub("%-.*", "") -- "-Realm"
    local byFirst
    for _, unit in ipairs(Units()) do
        local full, first = ReadableName(unit)
        if full == target then return unit end
        if first == target then byFirst = byFirst or unit end
    end
    return byFirst or target
end

-- Our own icons know whom they are for even when the game hides the name.
function Count.Clicked(unit, spellKey)
    clicked.unit, clicked.spell, clicked.time = unit, spellKey, GetTime()
end

local function IsUnit(who)
    for _, unit in ipairs(Units()) do
        if unit == who then return true end
    end
    return false
end

local function StartHot(key, who)
    local plan = ns.Plan(key)
    if not who or not plan or plan.bloom <= 0 then return end -- without the talent there is nothing to count
    local stats, slot, now = ns.db.stats, key .. "|" .. who, GetTime()
    local old = running[slot]
    if old then
        if now < old.ends - LATE then stats.renewed = stats.renewed + 1 else Bloomed() end
    end
    running[slot] = { ends = now + plan.duration, unit = IsUnit(who) and who or nil, name = IsUnit(who) and (ReadableName(who)) or nil }
end

-- Called by the ticker. The HoTs of a dead player are gone without a Bloom.
function Count.Sweep()
    local now = GetTime()
    for slot, hot in pairs(running) do
        if hot.unit and (not UnitExists(hot.unit) or UnitIsDeadOrGhost(hot.unit)) then
            running[slot] = nil
        elseif now >= hot.ends then
            running[slot] = nil
            Bloomed()
        end
    end
    Count.WatchDeaths()
end

---------------------------------------------------------------------------------------------------
-- Deaths in your party
---------------------------------------------------------------------------------------------------

local function IsDead(unit)
    return UnitExists(unit) and UnitIsDeadOrGhost(unit) and not (UnitIsFeignDeath and UnitIsFeignDeath(unit)) and true or false
end

local function AddDeaths(entry, count)
    if count == 0 then return end
    local fight, day, stats = entry.fight, entry.day, ns.db.stats
    if fight.deaths == 0 then
        day.clean = day.clean - 1
        stats.streak, stats.bestStreak = 0, entry.bestStreak
    end
    fight.deaths, day.deaths = fight.deaths + count, day.deaths + count
end

-- Everybody in your group, also when fewer are on screen.
function Units()
    if not IsInRaid() then return ns.PARTY end
    local units = {}
    for i = 1, math.min(40, GetNumGroupMembers()) do units[i] = "raid" .. i end
    return units
end
Count.Units = Units

function Count.WatchDeaths()
    for _, unit in ipairs(Units()) do
        local now = IsDead(unit)
        if now and not dead[unit] then
            ns.Record.Died(unit)
            ns.Try("death timeline", ns.Review.Died, unit)
            -- Once you are dead the fight is over for you and already written, but the others may still die in it.
            if not active and not InCombatLockdown() and dead.player and pending[#pending] then
                local pull = pending[#pending]
                pull.deaths = pull.deaths + 1
            elseif last and not active and not InCombatLockdown() and dead.player and time() - last.fight.time < 120 then
                AddDeaths(last, 1)
                ns.Record.Publish(last)
            else
                deaths = deaths + 1
            end
        end
        dead[unit] = now
    end
    dead.player = IsDead("player") -- in a raid you are on the list under another name
end

-- party1 may be somebody else now: keep only what is certainly still the same player.
local function CheckRoster()
    ns.Review.Roster()
    dead = { player = IsDead("player") }
    for _, unit in ipairs(Units()) do dead[unit] = IsDead(unit) end
    for slot, hot in pairs(running) do
        if hot.unit and hot.unit ~= "player" and (not hot.name or (ReadableName(hot.unit)) ~= hot.name) then running[slot] = nil end
    end
end

local function OnSent(_, target, cast, id)
    if issecret(id) or issecret(cast) then return end
    local key = KeyOf(id) or ns.Tools.CureKey(id)
    if not key or not cast then return end
    local who = WhoGets(target, key)
    if key == "rejuv" or key == "regrowth" then sent[cast] = who end
    ns.Try("fight review", ns.Review.Sent, cast, key, who)
end

local function OnFailed(_, cast)
    if not issecret(cast) and cast then
        sent[cast] = nil
        ns.Try("fight review", ns.Review.Failed, cast)
    end
end

local function OnSucceeded(_, cast, id)
    if issecret(id) or issecret(cast) then return end
    local key = KeyOf(id)
    local action = key or ns.Tools.CureKey(id)
    if action then ns.Try("fight review", ns.Review.Success, cast, id, action, sent[cast]) end
    if not key then return end
    local casts = ns.db.stats.casts
    casts[key] = (casts[key] or 0) + 1
    local day = Today()
    day.casts = day.casts + 1
    if key == "rejuv" or key == "regrowth" then
        StartHot(key, sent[cast])
        sent[cast] = nil
    end
end

---------------------------------------------------------------------------------------------------
-- Healing per spell, from the game's damage meter
---------------------------------------------------------------------------------------------------

-- By name, because the healing part of a spell can have another ID than the cast.
local function HealKey(id)
    local name = C_Spell.GetSpellName(id)
    if issecret(name) or type(name) ~= "string" then return nil end
    if name == "Bloom" then return "bloom" end
    for spellID, key in pairs(byID) do
        if spellID == id or C_Spell.GetSpellName(spellID) == name then return key end
    end
end

local function Readable(value, kind)
    if issecret(value) or type(value) ~= kind then return nil end
    return value
end

local INSTANCES = { raid = "raid", party = "dungeon", none = "world", pvp = "pvp", arena = "pvp" }

local function Where()
    local name, instance = GetInstanceInfo()
    local kind = INSTANCES[Readable(instance, "string") or ""]
    local place = (kind == "raid" or kind == "dungeon") and Readable(name, "string") or Readable(GetRealZoneText(), "string")
    return { place = place ~= "" and place or nil, kind = kind }
end

-- Bosses have a start and an end of their own. The end can come after yours: you died, the others fight on.
local function OnEncounter(event, ...)
    if event == "ENCOUNTER_START" then
        encounter = {}
    elseif encounter then
        encounter.over, encounter.won = true, Readable((select(5, ...)), "number") == 1
        if encounter.entry then
            encounter.entry.fight.won = encounter.won or nil
            encounter.entry.fight.unresolved = nil
            ns.Record.Publish(encounter.entry)
            encounter = nil
            ns.RefreshHealing()
        end
    end
end

-- gained: healing not written down before. The same fight can be read again when it went on.
local function WriteFight(session, gained, pull)
    local stats, id = ns.db.stats, session.sessionID
    local entry = open[id]
    if not entry then
        local name, spot = Readable(session.name, "string"), pull and pull.where or Where()
        entry = { day = Today(), bestStreak = stats.bestStreak,
            fight = { time = pull and pull.time or time(), name = name and name ~= "" and name or "Fight", place = spot.place, kind = spot.kind, heal = 0, seconds = 0, all = 0, deaths = 0 } }
        open[id], last = entry, entry
        stats.fights[#stats.fights + 1] = entry.fight
        ns.Review.Trim(stats.fights)
        if #stats.fights > KEEP_FIGHTS then table.remove(stats.fights, 1) end
        entry.day.fights, entry.day.clean = entry.day.fights + 1, entry.day.clean + 1
        stats.streak = stats.streak + 1
        stats.bestStreak = math.max(stats.bestStreak, stats.streak)
    end
    local fight, day = entry.fight, entry.day
    if pull then
        if pull.encounter then
            entry.encounter, pull.encounter.entry = pull.encounter, entry
            fight.boss, fight.won = true, pull.encounter.won or nil
            fight.unresolved = not pull.encounter.over or nil
        elseif fight.boss == nil then
            fight.boss = false
        end
        AddDeaths(entry, pull.deaths)
    end
    local group = C_DamageMeter.GetCombatSessionFromID(id, Enum.DamageMeterType.HealingDone)
    local seconds = math.max(fight.seconds, Readable(session.durationSeconds, "number") or 0)
    local all = math.max(fight.all + gained, group and Readable(group.totalAmount, "number") or 0)
    day.mine, day.seconds, day.all = day.mine + gained, day.seconds + seconds - fight.seconds, day.all + all - fight.all
    fight.heal, fight.seconds, fight.all = fight.heal + gained, seconds, all

    local best = stats.best
    if not best.heal or fight.heal > best.heal.heal then best.heal = Fight(fight, true) end
    if seconds >= RECORD_SECONDS and (not best.hps or fight.heal / seconds > best.hps.heal / best.hps.seconds) then best.hps = Fight(fight, true) end
end

-- Returns the healing that was not counted before.
local function ReadSession(id)
    local source = C_DamageMeter.GetCombatSessionSourceFromID(id, Enum.DamageMeterType.HealingDone, UnitGUID("player"))
    local sums = {}
    for _, spell in ipairs(source and source.combatSpells or {}) do
        if not issecret(spell.spellID) and not issecret(spell.totalAmount) then
            local key = HealKey(spell.spellID) or "other"
            sums[key] = (sums[key] or 0) + spell.totalAmount
        end
    end
    local before, heal, today, gained = counted[id] or {}, ns.db.stats.heal, nil, 0
    local delta = {}
    for key, sum in pairs(sums) do
        local new = sum - (before[key] or 0)
        if new > 0 then
            today = today or Today().heal
            heal[key] = (heal[key] or 0) + new
            today[key] = (today[key] or 0) + new
            before[key] = sum
            delta[key] = new
            gained = gained + new
        end
    end
    counted[id] = before
    return gained, delta
end

-- The meter may still be closing the last session. Wait a full second after the
-- most recent end, then align pulls to new sessions in order (including zero heals).
-- A continuation of an already counted session only consumes a pull if it grew.
local function ReadMeter(ticket)
    if ticket ~= generation or InCombatLockdown() or active then return end
    local sessions = C_DamageMeter.GetAvailableCombatSessions()
    local todo, newest = {}, nil
    for _, session in ipairs(sessions) do
        local id = Readable(session.sessionID, "number")
        if id then
            if not newest or id > newest then newest = id end
            if counted[id] ~= true then todo[#todo + 1] = session end
        end
    end
    table.sort(todo, function(a, b) return a.sessionID < b.sessionID end)
    local changed = {}
    for _, session in ipairs(todo) do
        local id = session.sessionID
        local fresh = not counted[id]
        local gained, sums = ReadSession(id)
        if fresh or gained > 0 then changed[#changed + 1] = { session = session, gained = gained, sums = sums } end
    end
    local pulls = pending
    pending, last = {}, nil
    for i, item in ipairs(changed) do
        local pull = #pulls == #changed and pulls[i] or nil
        local session, gained = item.session, item.gained
        local id = session.sessionID
        if gained > 0 and (pull and pull.grouped or not pull and IsInGroup()) then
            local continuing = open[id] ~= nil
            WriteFight(session, gained, pull)
            if pull then ns.Try("recording the fight", ns.Record.Finish, session, open[id], pull.record) end
            -- A resumed or ambiguous meter session cannot be attributed to just one pull.
            if continuing then open[id].fight.review = nil
            elseif pull then ns.Try("fight review", ns.Review.Finish, open[id].fight, pull, item.sums) end
        end
        if i == #changed and pull then last = open[id] end
    end
    for _, session in ipairs(todo) do
        local id = session.sessionID
        if id ~= newest then counted[id], open[id] = true, nil end
    end
    ns.RefreshHealing()
end

---------------------------------------------------------------------------------------------------
-- For the dashboard
---------------------------------------------------------------------------------------------------

local DAY_SECONDS = 24 * 60 * 60

-- The last n days, oldest first, also those without healing: { time, heal, fights }.
function Count.Days(n)
    local noon, list = date("*t", time()), {}
    noon.hour, noon.min, noon.sec, noon.isdst = 12, 0, 0, nil -- noon, so the change to summer time skips no day
    noon = time(noon)
    for i = n - 1, 0, -1 do
        local when = noon - i * DAY_SECONDS
        local day, heal = ns.db.stats.days[DayKey(when)], 0
        for _, amount in pairs(day and day.heal or {}) do heal = heal + amount end
        list[#list + 1] = { time = when, heal = heal, fights = day and day.fights or 0, key = DayKey(when) }
    end
    return list
end

-- Fights from before 0.20.0 have no kind: it is taken from another fight at the same place.
local function KindFinder()
    local known = {}
    for _, fight in ipairs(ns.db.stats.fights) do
        if fight.place and fight.kind then known[fight.place] = fight.kind end
    end
    return function(fight) return fight.kind or known[fight.place or ""] end
end

-- Newest first. Every filter may be nil. kind: "raid", "dungeon", "world", or "friends": those you were sent;
-- boss: true or false.
function Count.Fights(kind, boss, place)
    local fights, list, KindOf = kind == "friends" and ns.Share.Inbox() or ns.db.stats.fights, {}, KindFinder()
    for i = #fights, 1, -1 do
        local fight = fights[i]
        if (not kind or kind == "friends" or KindOf(fight) == kind) and (boss == nil or fight.boss == boss) and (not place or fight.place == place) then
            list[#list + 1] = fight
        end
    end
    return list
end

-- The places of these fights and how many there are, the latest first.
function Count.Places(kind, boss)
    local places, byName = { total = 0 }, {}
    for _, fight in ipairs(Count.Fights(kind, boss)) do
        places.total = places.total + 1
        if fight.place then
            if not byName[fight.place] then
                byName[fight.place] = { name = fight.place, count = 0 }
                places[#places + 1] = byName[fight.place]
            end
            byName[fight.place].count = byName[fight.place].count + 1
        end
    end
    return places
end

-- days: 1 is today only, nil all time.
function Count.Summary(days)
    local stats = ns.db.stats
    local sum = Filled(nil, DAY)
    sum.heal, sum.total = {}, 0
    local function Add(day)
        for _, key in ipairs(DAY) do sum[key] = sum[key] + day[key] end
        for key, amount in pairs(day.heal) do sum.heal[key] = (sum.heal[key] or 0) + amount end
    end
    if days then
        for _, entry in ipairs(Count.Days(days)) do
            if stats.days[entry.key] then Add(stats.days[entry.key]) end
        end
    else
        for _, day in pairs(stats.days) do Add(day) end
        -- Counted since 0.10.0, the days only since 0.13.0.
        sum.heal, sum.blooms, sum.casts = stats.heal, stats.blooms, 0
        for _, n in pairs(stats.casts) do sum.casts = sum.casts + n end
    end
    for _, amount in pairs(sum.heal) do sum.total = sum.total + amount end
    return sum
end

function Count.BestDay()
    local best
    for key, day in pairs(ns.db.stats.days) do
        local heal = 0
        for _, amount in pairs(day.heal) do heal = heal + amount end
        if heal > 0 and (not best or heal > best.heal) then
            local y, m, d = key:match("(%d+)-(%d+)-(%d+)")
            best = { heal = heal, time = time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12 }) }
        end
    end
    return best
end

-- Ranks for all the healing you ever did. Roughly: a dungeon at level 60 is a few hundred thousand.
Count.RANKS = {
    { 0, "Seed" }, { 5e4, "Sprout" }, { 25e4, "Sapling" }, { 1e6, "Young Oak" }, { 5e6, "Great Oak" },
    { 15e6, "Ancient of Life" }, { 5e7, "Heart of the Grove" }, { 15e7, "World Tree" },
}

-- Returns the rank's name, the share of the way to the next one, the healing still missing and the next name.
function Count.Rank(total)
    for i = #Count.RANKS, 1, -1 do
        local rank, following = Count.RANKS[i], Count.RANKS[i + 1]
        if total >= rank[1] then
            if not following then return rank[2], 1 end
            return rank[2], (total - rank[1]) / (following[1] - rank[1]), following[1] - total, following[2]
        end
    end
end

-- false: the game's damage meter is switched off or missing, so no healing can be counted.
function Count.HasMeter()
    if not (C_DamageMeter and C_DamageMeter.GetAvailableCombatSessions) then return false end
    return not C_DamageMeter.IsDamageMeterAvailable or (C_DamageMeter.IsDamageMeterAvailable()) and true or false
end

---------------------------------------------------------------------------------------------------

function Count.Start()
    Load()
    local events = CreateFrame("Frame")
    local hasMeter = C_DamageMeter and C_DamageMeter.GetAvailableCombatSessions and true or false
    if hasMeter then
        events:RegisterEvent("DAMAGE_METER_RESET")
        -- Fights from before a /reload are already in the numbers.
        ns.Try("healing statistics", function()
            for _, session in ipairs(C_DamageMeter.GetAvailableCombatSessions()) do counted[session.sessionID] = true end
        end)
    end
    events:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
    events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    events:RegisterUnitEvent("UNIT_SPELLCAST_FAILED", "player")
    events:RegisterUnitEvent("UNIT_SPELLCAST_FAILED_QUIET", "player")
    events:RegisterUnitEvent("UNIT_SPELLCAST_INTERRUPTED", "player")
    events:RegisterEvent("GROUP_ROSTER_UPDATE")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:RegisterEvent("ENCOUNTER_START")
    events:RegisterEvent("ENCOUNTER_END")
    CheckRoster() -- who is dead already did not die in the next fight
    events:SetScript("OnEvent", function(_, event, ...)
        if event == "ENCOUNTER_START" or event == "ENCOUNTER_END" then
            ns.Try("healing statistics", OnEncounter, event, ...)
        elseif event == "UNIT_SPELLCAST_SENT" then
            ns.Try("cast statistics", OnSent, ...)
        elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
            ns.Try("cast statistics", OnSucceeded, ...)
        elseif event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_FAILED_QUIET" or event == "UNIT_SPELLCAST_INTERRUPTED" then
            ns.Try("cast statistics", OnFailed, ...)
        elseif event == "GROUP_ROSTER_UPDATE" then
            ns.Try("cast statistics", CheckRoster)
        elseif event == "DAMAGE_METER_RESET" then
            counted, open, last = {}, {}, nil -- the numbering may start again
            if encounter and encounter.entry then encounter = nil end
            pending, generation = {}, generation + 1
        elseif event == "PLAYER_REGEN_DISABLED" then
            deaths, active, grouped, where = 0, true, IsInGroup(), nil
            if encounter and encounter.over then encounter = nil end
            ns.Try("healing statistics", function() where = Where() end)
            ns.Try("recording the fight", ns.Record.Begin)
            if hasMeter then ns.Try("fight review", ns.Review.Begin) end
        else
            if active then ns.Try("cast statistics", Count.WatchDeaths) end
            local _, record = ns.Try("recording the fight", ns.Record.End)
            local _, review = ns.Try("fight review", ns.Review.End)
            if hasMeter then
                if not active then grouped = IsInGroup() end
                pending[#pending + 1] = { time = time(), grouped = grouped, where = where,
                    encounter = encounter, deaths = deaths, record = record, review = review }
                generation = generation + 1
                local ticket = generation
                C_Timer.After(1, function() ns.Try("healing statistics", ReadMeter, ticket) end)
            end
            if encounter and encounter.over then encounter = nil end
            active, deaths, where = false, 0, nil
        end
    end)
end
