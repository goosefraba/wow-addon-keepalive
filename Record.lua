-- Records real group fights so they can be played again (Replay.lua).
--
-- During a fight the game tells addons who was hit and when (UNIT_COMBAT), but the amounts are secret. How much
-- damage each player took stands in the damage meter afterwards. Both together make the fight: each hit gets
-- its share of the damage. Health is not known either, every player starts at full health.

local _, ns = ...

local Record = {}
ns.Record = Record

local issecret = ns.issecret
local KEEP, KEEP_TRASH = 100, 25    -- fights with a replay: bosses stay longer than trash
local MOST_HITS = 12000
local REFRESH = 5                   -- seconds between two looks at the group, out of combat
local MANA_LOW, MANA_HIGH, MANA_USUAL = 6000, 20000, 13000
local TRIAL_TICK, TRIAL_COST, TRIAL_HEALTH = 300, 300, 4000 -- Rejuvenation and you in Trial.lua

local roster, looked = nil, 0       -- everybody in the group, as seen out of combat
local running                       -- Count owns each completed recording until its meter read

local function Readable(value, kind)
    if issecret(value) or type(value) ~= kind then return nil end
    return value
end

---------------------------------------------------------------------------------------------------
-- The group
---------------------------------------------------------------------------------------------------

local function Member(unit, i)
    local full, first = ns.Count.ReadableName(unit)
    local _, file = UnitClass(unit)
    local max = Readable(UnitHealthMax(unit), "number")
    local group = IsInRaid() and Readable((select(3, GetRaidRosterInfo(i))), "number") or IsInRaid() and math.ceil(i / 5) or 1
    return { unit = unit, name = full, first = first, guid = Readable(UnitGUID(unit), "string"), file = Readable(file, "string"),
        max = max and max > 1 and max or nil, group = group, tank = Readable(UnitGroupRolesAssigned(unit), "string") == "TANK", me = ns.IsMe(unit) }
end

-- Values the game hides right now are kept from the last look.
local function Look()
    looked = GetTime()
    local units = ns.Count.Units()
    if not IsInGroup() or #units > ns.Replay.MOST_PLAYERS then
        roster = nil
        return
    end
    local before = {}
    for _, member in ipairs(roster or {}) do before[member.unit] = member end
    roster = {}
    for i, unit in ipairs(units) do
        if UnitExists(unit) then
            local member, old = Member(unit, i), before[unit]
            if old and ((member.guid and member.guid == old.guid)
                or (not member.guid or not old.guid) and member.name and member.name == old.name) then
                for _, key in ipairs({ "name", "first", "guid", "file", "max" }) do member[key] = member[key] or old[key] end
            end
            roster[#roster + 1] = member
        end
    end
end

-- Called by the ticker.
function Record.Tick()
    if running or InCombatLockdown() or GetTime() - looked < REFRESH then return end
    Look()
end

---------------------------------------------------------------------------------------------------
-- The fight
---------------------------------------------------------------------------------------------------

function Record.Begin()
    Look()
    running = nil
    if not roster or #roster < 2 then return end
    local units, index = {}, {}
    for i, member in ipairs(roster) do
        local unit = {}
        for key, value in pairs(member) do unit[key] = value end
        units[i] = unit
        -- You are hit as "player"; in a raid the other name for you would count each hit twice.
        index[member.me and "player" or member.unit] = i
    end
    running = { start = GetTime(), units = units, index = index, hits = {} }
end

local function OnHit(unit, action, flag)
    if not issecret(action) and action == "WOUND" then
        ns.Tools.Hit(unit)
        ns.Try("death timeline", ns.Review.Hit, unit)
    end
    if not running or issecret(unit) or issecret(action) then return end
    local who = running.index[unit]
    if not who or action ~= "WOUND" then return end
    if #running.hits >= MOST_HITS then running.overflow = true return end
    running.hits[#running.hits + 1] = { t = GetTime() - running.start, who = who, flag = Readable(flag, "string") }
end

-- The same unit may be somebody else now. Then nobody can tell who was hit.
local function OnRoster()
    if not running then return end
    if #running.units ~= GetNumGroupMembers() then running = nil return end
    for _, member in ipairs(running.units) do
        local guid = Readable(UnitGUID(member.unit), "string")
        local index = member.unit:match("^raid(%d+)$")
        local group = index and Readable((select(3, GetRaidRosterInfo(tonumber(index)))), "number")
        if not UnitExists(member.unit) or guid and member.guid and guid ~= member.guid or group and group ~= member.group then
            running = nil
            return
        end
        local name = ns.Count.ReadableName(member.unit)
        if name and member.name and name ~= member.name then
            running = nil
            return
        end
    end
end

function Record.Died(unit)
    local who = running and running.index[ns.IsMe(unit) and "player" or unit]
    if who then running.units[who].died = running.units[who].died or GetTime() - running.start end
end

function Record.End()
    if not running then return end
    running.seconds = GetTime() - running.start
    local record = running
    running = nil
    return record
end

---------------------------------------------------------------------------------------------------
-- After the fight
---------------------------------------------------------------------------------------------------

-- Damage taken per unit. Found by ID, by name, or by a class only one of them has.
local function Totals(record, session)
    local kind, totals = Enum.DamageMeterType.DamageTaken, {}
    local found = kind and C_DamageMeter.GetCombatSessionFromID(session.sessionID, kind)
    local length = Readable(session.durationSeconds, "number") or record.seconds
    local part = length > 0 and math.min(1, record.seconds / length) or 1 -- the fight may have gone on without you
    -- Evaluate all candidates before claiming a row. A weak fallback must never displace
    -- an exact identity, even when the meter lists a departed player first.
    local matches = {}
    for _, source in ipairs(found and found.combatSources or {}) do
        local amount = Readable(source.totalAmount, "number")
        local guid = Readable(source.sourceGUID, "string")
        local name = Readable(source.name, "string")
        local file = Readable(source.classFilename, "string")
        local mine = Readable(source.isLocalPlayer, "boolean")
        name = name and name:gsub("%-.*", "")
        if name == "" then name = nil end
        if guid == "" then guid = nil end
        local best, who = 0, nil
        for i, member in ipairs(record.units) do
            local rank = 0
            if guid and member.guid then
                if guid == member.guid then rank = 5 end
            elseif mine == true then
                if member.me then rank = 4 end
            elseif not (mine == false and member.me) and (not file or not member.file or file == member.file) then
                if name and member.name then
                    if member.name == name then rank = 3 elseif member.first == name then rank = 2 end
                elseif not name and not guid and file and file == member.file then
                    rank = 1
                end
            end
            if rank > best then best, who = rank, i elseif rank == best then who = nil end
        end
        if not amount or amount > 0 and not who then record.incomplete = true end
        if amount and amount > 0 and who then
            local prior = matches[who]
            if not prior or best > prior.rank then
                matches[who] = { rank = best, amount = amount }
            elseif best == prior.rank then
                prior.amount = nil -- ambiguous even at the best rank
            end
        end
    end
    for i, match in pairs(matches) do
        if match.amount then totals[i] = match.amount * part end
        if not match.amount or match.rank < 3 then record.incomplete = true end
    end
    for _, hit in ipairs(record.hits) do
        if not totals[hit.who] then record.incomplete = true end
    end
    record.partial = length > record.seconds + 2
    return totals
end

-- How much one of your Rejuvenation ticks heals compared to the trial, and how long your mana lasts: whoever
-- plays your fight has your strength in it.
local function Strength(record)
    local plan, me = ns.Plan("rejuv"), nil
    for _, member in ipairs(record.units) do me = member.me and member or me end
    local tick = plan and #plan > 0 and (plan[#plan] - plan.bloom) / #plan or 0
    local scale = tick > 0 and TRIAL_TICK / tick or me and me.max and TRIAL_HEALTH / me.max or 1
    local rank = ns.HighestRank(ns.SPELLS[1])
    local costs = rank and C_Spell.GetSpellPowerCost and C_Spell.GetSpellPowerCost(ns.SPELLS[1].ids[rank])
    local cost = costs and costs[1] and Readable(costs[1].cost, "number")
    local most = Readable(UnitPowerMax("player", Enum.PowerType.Mana), "number")
    local mana = cost and cost > 0 and most and most / cost * TRIAL_COST or MANA_USUAL
    return scale, math.max(MANA_LOW, math.min(MANA_HIGH, math.floor(mana / 10) * 10)), ns.ExtraTime("rejuv") > 0
end

local function FillHealth(units)
    local known, count = 0, 0
    for _, unit in ipairs(units) do
        if unit.max then known, count = known + unit.max / (unit.tank and 1.7 or 1), count + 1 end
    end
    local usual = count > 0 and known / count or TRIAL_HEALTH
    for _, unit in ipairs(units) do unit.max = unit.max or usual * (unit.tank and 1.7 or 1) end
end

-- Only the newest fights keep their replay, the text would fill the saved file.
local function Trim()
    local fights, kept, trash = ns.db.stats.fights, 0, 0
    for i = #fights, 1, -1 do
        local fight = fights[i]
        if fight.replay then
            if not fight.boss then trash = trash + 1 end
            if kept >= KEEP or not fight.boss and trash > KEEP_TRASH and kept + KEEP_TRASH > KEEP then
                fight.replay, fight.runs = nil, nil
            else
                kept = kept + 1
            end
        end
    end
end

-- Called when the meter was read. fight: the saved fight. When it went on after it was read, the longer part stays.
function Record.Publish(entry)
    local fight = entry.fight
    local code = entry.pendingCode or fight.replay
    if not code or entry.encounter and not entry.encounter.over then return end
    local updated = ns.Replay.WithOutcome(code, fight.won, fight.deaths)
    if updated ~= fight.replay then fight.runs = nil end
    fight.replay, entry.pendingCode, fight.why = updated, nil, nil
    Trim()
end

function Record.Finish(session, entry, record)
    local fight = entry.fight
    if not record or record.seconds <= (fight.recorded or 0) then return end
    FillHealth(record.units)
    record.name, record.place, record.boss, record.won, record.deaths = fight.name, fight.place, fight.boss, fight.won, fight.deaths
    record.scale, record.mana, record.long = Strength(record)
    record.others = fight.seconds > 0 and math.max(0, fight.all - fight.heal) / fight.seconds or 0
    local totals = Totals(record, session)
    record.order = {}
    local code, why = ns.Replay.Build(record, totals, record.order)
    fight.why = not code and why or nil
    if not code then return end
    fight.replay, fight.recorded, fight.runs = code, math.floor(record.seconds), nil
    if entry.encounter and not entry.encounter.over then
        entry.pendingCode, fight.replay, fight.why = code, nil, "waiting for the boss fight to end"
    else
        Trim()
    end
end

function Record.Start()
    local events = CreateFrame("Frame")
    events:RegisterEvent("UNIT_COMBAT")
    events:RegisterEvent("GROUP_ROSTER_UPDATE")
    events:SetScript("OnEvent", function(_, event, ...)
        if event == "UNIT_COMBAT" then
            ns.Try("recording the fight", OnHit, ...)
        else
            looked = 0
            ns.Try("recording the fight", OnRoster)
        end
    end)
end
