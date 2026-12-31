-- Real fights to play again: turns what was recorded (Record.lua) into a short text, and the text into a fight
-- for the rules of Trial.lua. No frames and no game functions here, so it runs outside WoW too.
--
--   * A fight, "KA1...": the players, who was hit when and how hard, how much the other healers healed.
--     Players are named by their class, real names are not in it.
--   * A run, "KR1...": the clicks of whoever healed it. The rules never roll dice, so the clicks are enough to
--     see the whole run again and to work out its score. Nobody has to believe a score that was sent.
--
-- The text only has letters, digits, "-" and "_", so it survives chat and addon messages.

local _, ns = ...

local Trial = ns.Trial
local Replay = {}
ns.Replay = Replay

local SHORTEST, LONGEST = 15, 600   -- seconds
local MOST_PLAYERS, MOST_GROUPS = 20, 4
local MOST_HITS, MOST_CLICKS = 2000, 2200 -- four letters per click plus header and pauses
local MOST_LETTERS = 9000
local RULES = 2 -- raise it when the rules in Trial.lua change: old runs would play out differently
Replay.MOST_PLAYERS, Replay.MOST_LETTERS = MOST_PLAYERS, MOST_LETTERS

---------------------------------------------------------------------------------------------------
-- Numbers as letters
---------------------------------------------------------------------------------------------------

local LETTERS = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-_"
local valueOf = {}
for i = 1, 64 do valueOf[LETTERS:sub(i, i)] = i - 1 end

local function Digits(value, count)
    value = math.max(0, math.min(64 ^ count - 1, math.floor(value + 0.5)))
    local text = ""
    for _ = 1, count do
        local digit = value % 64
        text = LETTERS:sub(digit + 1, digit + 1) .. text
        value = (value - digit) / 64
    end
    return text
end

-- Four letters from a text: they catch damaged texts and tell fights apart.
local function Checksum(text)
    local sum = 7
    for i = 1, #text do sum = (sum * 31 + text:byte(i)) % 16777213 end
    return Digits(sum, 4)
end

-- Reads a text from left to right. Errors end up in the pcall of the callers below.
local function Reader(text)
    local at = 1
    return function(count)
        local value = 0
        for _ = 1, count do
            value = value * 64 + (valueOf[text:sub(at, at)] or error("damaged"))
            at = at + 1
        end
        return value
    end, function() return at > #text end
end

local NAME_BYTES = 40

-- No color codes, no line breaks, and no half letters at the end (one letter can take several bytes).
local function CleanName(name)
    name = type(name) == "string" and name:gsub("[%c|]", "") or ""
    local cut = NAME_BYTES
    while cut > 0 and (name:byte(cut + 1) or 0) >= 128 and name:byte(cut + 1) < 192 do cut = cut - 1 end
    return name:sub(1, cut)
end

local function PutName(name)
    name = CleanName(name)
    local parts = { Digits(#name, 1) }
    for i = 1, #name do parts[#parts + 1] = Digits(name:byte(i), 2) end
    return table.concat(parts)
end

local function TakeName(Take)
    local letters = {}
    for i = 1, Take(1) do letters[i] = string.char(Take(2) % 256) end
    return CleanName(table.concat(letters))
end

-- One letter for the damage of a hit: 64 steps of 11 % each.
local SMALLEST, GROWTH = 20, 1.11
local function DamageStep(damage)
    return math.max(0, math.min(63, math.floor(math.log(math.max(1, damage) / SMALLEST) / math.log(GROWTH) + 0.5)))
end
local damageOf = {}
for step = 0, 63 do damageOf[step] = math.floor(SMALLEST * GROWTH ^ step + 0.5) end

-- The text of a fight or run, checked: what is between "KA1" and the checksum, or nil and why not.
local function Open(text, mark)
    if type(text) ~= "string" or #text > MOST_LETTERS then return nil, "this is not a KeepAlive code." end
    text = text:gsub("%s", "")
    if not text:match("^" .. mark .. "[%w%-_]+$") or #text < 12 then return nil, "this is not a KeepAlive code." end
    if Checksum(text:sub(1, -5)) ~= text:sub(-4) then return nil, "the code is damaged: part of it is missing or changed." end
    return text:sub(4, -5), text
end

-- Short name of a fight. A run carries the one it belongs to.
function Replay.ID(code) return code:sub(-4) end

-- Only for our own freshly encoded recording. A boss may die after the meter closes
-- for a dead healer. Do not send that recording until we know the outcome.
function Replay.WithOutcome(code, won, deaths)
    local flags = valueOf[code:sub(4, 4)]
    flags = flags - flags % 4 + flags % 2 + (won and 2 or 0)
    if flags < 32 then flags = flags + 32 end
    local text = code:sub(1, 3) .. Digits(flags, 1) .. code:sub(5, 10) .. Digits(deaths, 1) .. code:sub(12, -5)
    return text .. Checksum(text)
end

---------------------------------------------------------------------------------------------------
-- From the recording to the text
---------------------------------------------------------------------------------------------------

local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID", "DEATHKNIGHT", "MONK", "DEMONHUNTER", "EVOKER" }
local classNumber = {}
for i, file in ipairs(CLASSES) do classNumber[file] = i end

local WEIGHTS = { CRITICAL = 2, CRUSHING = 1.5, GLANCING = 0.7 }
local TOGETHER = { 0.1, 0.3, 0.5, 1, 1.5, 2, 3, 4, 6, 8 } -- seconds: hits on a player this close become one
local MOST_IN_ONE = 0.85 -- of the maximum health, for those who lived: the share of each hit is only estimated

-- Main tank first, you second, then the others in their old order.
local function Order(units, totals)
    local tank, me
    for i, unit in ipairs(units) do if unit.me then me = i end end
    if not me then return nil end
    for pass = 1, 2 do -- somebody with the tank role, otherwise whoever took the most damage
        for i, unit in ipairs(units) do
            if i ~= me and (pass == 2 or unit.tank) and (not tank or pass == 1 and (totals[i] or 0) > (totals[tank] or 0)
                or pass == 2 and not units[tank].tank and (totals[i] or 0) > (totals[tank] or 0)) then tank = i end
        end
    end
    if not tank then return nil end
    local order = { tank, me }
    for i = 1, #units do if i ~= tank and i ~= me then order[#order + 1] = i end end
    return order
end

-- Raid groups get the numbers 1 to 4. More groups than that (ten players in six groups): five by five.
local function Groups(units, order)
    local number, count = {}, 0
    for group = 1, 8 do
        for _, unit in ipairs(units) do
            if unit.group == group and not number[group] then
                count = count + 1
                number[group] = count
            end
        end
    end
    local groups = {}
    for place, i in ipairs(order) do
        groups[place] = count <= MOST_GROUPS and number[units[i].group] or math.ceil(place / 5)
    end
    return groups
end

-- Each hit gets its share of all the damage the player took.
local function Amounts(record, totals)
    local weights, hits, rough = {}, {}, false
    for _, hit in ipairs(record.hits) do weights[hit.who] = (weights[hit.who] or 0) + (WEIGHTS[hit.flag] or 1) end
    for _, hit in ipairs(record.hits) do
        local total = totals[hit.who] or 0
        if total > 0 and hit.t <= record.seconds then
            hits[#hits + 1] = { t = hit.t, who = hit.who, damage = total * (WEIGHTS[hit.flag] or 1) / weights[hit.who] }
        end
    end
    for who, total in pairs(totals) do -- damage, but no hit seen: spread it out
        if total > 0 and not weights[who] then
            rough = true
            local till = record.units[who].died or record.seconds
            local count = math.max(1, math.floor(till / (record.units[who].tank and 2 or 3)))
            for n = 1, count do hits[#hits + 1] = { t = (n - (who % 5) / 5) * till / count, who = who, damage = total / count } end
        end
    end
    return hits, rough
end

local function Merge(hits, seconds)
    local merged, open = {}, {}
    for _, hit in ipairs(hits) do
        local last = open[hit.who]
        if last and hit.t - last.t < seconds then
            last.damage = last.damage + hit.damage
        else
            last = { t = hit.t, who = hit.who, damage = hit.damage }
            open[hit.who] = last
            merged[#merged + 1] = last
        end
    end
    return merged
end

-- record: seconds, hits = { t, who, flag }, units = { file, max, group, tank, me, died }, name, place, boss, won,
-- deaths, scale (real numbers to those of the trial), mana (already in those of the trial), long,
-- others (what the other healers healed per second). totals: damage taken per unit.
-- Returns the text, or nil and why there is none.
function Replay.Build(record, totals, orderOut)
    local units = record.units
    if record.seconds < SHORTEST then return nil, "shorter than 15 seconds" end
    if #units < 2 or #units > MOST_PLAYERS then return nil, "only for groups of 2 to 20 players" end
    local order = Order(units, totals)
    if not order then return nil, "no group" end
    if record.seconds > LONGEST then return nil, "longer than the 10-minute replay limit" end
    if record.overflow then return nil, "too many hits for a complete recording" end
    local seconds = math.ceil(record.seconds)
    local hits, rough = Amounts(record, totals)
    if #hits == 0 then return nil, "nobody took damage" end

    local place, groups = {}, Groups(units, order)
    for i, unit in ipairs(order) do place[unit] = i end
    for i, hit in ipairs(hits) do hit.order = i end
    table.sort(hits, function(a, b)
        if a.t ~= b.t then return a.t < b.t end
        return a.order < b.order
    end)
    local merged
    for _, together in ipairs(TOGETHER) do
        merged = Merge(hits, together)
        if #merged <= MOST_HITS then break end
    end

    if #merged > MOST_HITS then return nil, "too many hits for a complete replay" end
    local scale = record.scale
    local parts = { "KA1", Digits((record.boss and 1 or 0) + (record.won and 2 or 0) + (rough and 4 or 0) + (record.long and 8 or 0)
        + (record.incomplete and 16 or 0) + (record.partial and 32 or 0), 1),
        Digits(seconds, 2), Digits(record.mana / 10, 2), Digits((record.others or 0) * scale, 2), Digits(record.deaths or 0, 1),
        PutName(record.name), PutName(record.place), Digits(#order, 1) }
    local function Put(text) parts[#parts + 1] = text end
    local most = {}
    for i, index in ipairs(order) do
        local unit = units[index]
        local max = math.max(500, math.min(40000, unit.max * scale))
        most[i] = unit.died and math.huge or max * MOST_IN_ONE
        Put(Digits(classNumber[unit.file] or 0, 1))
        Put(Digits(max / 10, 2))
        Put(Digits((groups[i] - 1) * 2 + (unit.tank and 1 or 0), 1))
        Put(Digits(unit.died and math.max(1, unit.died) or 0, 2))
    end
    local at, body, count = 0, {}, 0 -- at: tenths of a second
    for _, hit in ipairs(merged) do
        local when = math.max(1, math.floor(hit.t * 10 + 0.5))
        if when <= seconds * 10 then
            while when - at > 62 do -- 63: nothing happens for 6.3 seconds
                body[#body + 1], at = Digits(63, 1), at + 63
            end
            local who = place[hit.who]
            -- A pause can jump a little too far.
            local step = math.max(0, when - at)
            body[#body + 1] = Digits(step, 1) .. Digits(who, 1) .. Digits(DamageStep(math.min(most[who], hit.damage * scale)), 1)
            at, count = at + step, count + 1
        end
    end
    Put(Digits(count, 2))
    Put(table.concat(body))
    local text = table.concat(parts)
    if orderOut then for unit, i in pairs(place) do orderOut[unit] = i end end
    return text .. Checksum(text)
end

---------------------------------------------------------------------------------------------------
-- From the text to the fight
---------------------------------------------------------------------------------------------------

local function ClassName(file)
    return file and file:sub(1, 1) .. file:sub(2):lower() or "Player"
end

-- "Tank", "You", "Mage", "Mage 2": the sentences of the trial say "the Mage".
local function NamePlayers(players)
    local count = {}
    for i, player in ipairs(players) do
        local name = i == 1 and "Tank" or i == 2 and "You" or player.tank and "Tank" or ClassName(player.file)
        count[name] = (count[name] or 0) + 1
        player.name = count[name] > 1 and name .. " " .. count[name] or name
    end
end

-- The text may come from anybody: everything is checked. Returns nil and why when it is no good.
function Replay.Decode(text)
    local body, code = Open(text, "KA1")
    if not body then return nil, code end
    local ok, fight = pcall(function()
        local Take, AtEnd = Reader(body)
        local flags = Take(1)
        local function Flag(bit) return math.floor(flags / bit) % 2 == 1 end
        local fight = { code = code, id = Replay.ID(code), boss = Flag(1), won = Flag(2), rough = Flag(4), long = Flag(8), incomplete = Flag(16), partial = Flag(32),
            seconds = Take(2), mana = Take(2) * 10, others = Take(2), deaths = Take(1), name = TakeName(Take), place = TakeName(Take), players = {}, hits = {} }
        local count = Take(1)
        assert(fight.seconds >= SHORTEST and fight.seconds <= LONGEST and fight.mana >= 1000 and count >= 2 and count <= MOST_PLAYERS)
        local members = {}
        for i = 1, count do
            local file, max, side, died = CLASSES[Take(1)], Take(2) * 10, Take(1), Take(2)
            local group = math.floor(side / 2) + 1
            members[group] = (members[group] or 0) + 1
            assert(max >= 500 and group <= MOST_GROUPS and members[group] <= 5)
            fight.players[i] = { file = file, max = max, group = group, tank = side % 2 == 1 or i == 1, died = died > 0 and died or nil }
        end
        local tenths, hits = 0, Take(2)
        assert(hits >= 1 and hits <= MOST_HITS)
        for i = 1, hits do
            local step = Take(1)
            while step == 63 do
                tenths = tenths + 63
                step = Take(1)
            end
            tenths = tenths + step
            local who, damage = Take(1), damageOf[Take(1)]
            assert(who >= 1 and who <= count and tenths <= fight.seconds * 10)
            fight.hits[i] = { t = tenths / 10, who = who, damage = damage }
        end
        assert(AtEnd())
        if fight.name == "" then fight.name = "Fight" end
        NamePlayers(fight.players)
        return fight
    end)
    if not ok then return nil, "the code is damaged: it makes no fight." end
    return fight
end

---------------------------------------------------------------------------------------------------
-- Announcements: in the real fight you saw damage coming, here a line of text has to say it
---------------------------------------------------------------------------------------------------

local QUIET = 2.5       -- seconds between two announcements, so each can be read
local BLAST = { window = 1, share = 0.07, players = 3, of = 0.25, ahead = 3.5, again = 8 }
local CRUSH = { share = 0.35, ahead = 3, again = 10 }
local FOCUS = { window = 6, share = 0.4, hits = 3, ahead = 1.5, again = 10 }

local function FindEvents(fight, hits)
    local events, players = {}, fight.players
    local function Announce(hit, kind, ahead, text, who)
        local t = hit.t - ahead
        if t < 0.5 then return nil end
        for _, event in ipairs(events) do
            if math.abs(event.t - t) < QUIET then return nil end
        end
        events[#events + 1] = { t = t, kind = kind, text = text, who = who, impact = hit.t }
        return events[#events]
    end

    -- Many hit at once. When it keeps coming, one line is enough and the rest is expected.
    local last
    for i, hit in ipairs(hits) do
        if not hit.event then
            local struck, count, till = {}, 0, i
            for n = i, #hits do
                if hits[n].t > hit.t + BLAST.window then break end
                till = n
                local who = hits[n].who
                if not struck[who] and hits[n].damage >= players[who].max * BLAST.share then struck[who], count = true, count + 1 end
            end
            if struck[hit.who] and count >= math.max(BLAST.players, math.ceil(#players * BLAST.of)) then
                local event = last and hit.t - last.seen < BLAST.again and last.event
                    or Announce(hit, "blast", BLAST.ahead, "AoE damage is coming: " .. (count == #players and "everyone gets" or count .. " players get") .. " hit!")
                if event then
                    if not event.groups then
                        event.groups = {}
                        for who in pairs(struck) do event.groups[players[who].group] = true end
                    end
                    last = { seen = hit.t, event = event }
                    for n = i, till do
                        if struck[hits[n].who] and not hits[n].event then hits[n].event = event end
                    end
                end
            end
        end
    end

    local crushed, focused = {}, {}
    for i, hit in ipairs(hits) do
        local player, who = players[hit.who], hit.who
        if not hit.event and player.tank and hit.damage >= player.max * CRUSH.share then
            local before = crushed[who]
            hit.event = before and hit.t - before.t < CRUSH.again and before.event
                or Announce(hit, "crush", CRUSH.ahead, who == 2 and "A crushing blow on YOU is coming!" or "Crushing blow on the " .. player.name .. " is coming!", who)
            if hit.event then crushed[who] = { t = hit.t, event = hit.event } end
        elseif not hit.event and not player.tank and not (focused[who] and hit.t - focused[who] < FOCUS.again) then
            local mine, sum = {}, 0
            for n = i, #hits do
                if hits[n].t > hit.t + FOCUS.window then break end
                if hits[n].who == who and not hits[n].event then mine[#mine + 1], sum = hits[n], sum + hits[n].damage end
            end
            if #mine >= FOCUS.hits and sum >= player.max * FOCUS.share then
                local event = Announce(hit, "focus", FOCUS.ahead, who == 2 and "YOU are being attacked!" or "The " .. player.name .. " is being attacked!", who)
                if event then
                    focused[who] = hit.t
                    for _, other in ipairs(mine) do other.event = event end
                end
            end
        end
    end
    table.sort(events, function(a, b) return a.t < b.t end)
    return events
end

-- A fight for the rules of the trial.
-- A separate, unscored practice window. Start fresh at most 15 seconds
-- before the death. Preserve other players' hits and the original time spacing.
function Replay.Window(fight, death)
    if not death or not fight.players[death.who] or death.time <= 0 or death.time > fight.seconds then return end
    local start = math.max(0, death.time - 15)
    local window = { seconds = death.time - start, mana = fight.mana, others = fight.others, long = fight.long,
        name = "Practice   •   " .. fight.players[death.who].name, place = "", partial = fight.partial,
        incomplete = fight.incomplete, rough = fight.rough, players = {}, deaths = 0, hits = {}, window = true }
    for i, player in ipairs(fight.players) do
        local copy = {}
        for k, v in pairs(player) do copy[k] = v end
        local died = player.died
        copy.died = died and died > start and died <= death.time and died - start or nil
        if copy.died then window.deaths = window.deaths + 1 end
        window.players[i] = copy
    end
    for _, hit in ipairs(fight.hits) do
        if hit.t >= start and hit.t <= death.time then
            window.hits[#window.hits + 1] = { t = hit.t - start, who = hit.who, damage = hit.damage }
        end
    end
    if #window.hits > 0 then return window end
end

function Replay.Start(fight)
    local hits, players = {}, {}
    for i, hit in ipairs(fight.hits) do hits[i] = { t = hit.t, who = hit.who, damage = hit.damage } end
    local events = FindEvents(fight, hits)
    for _, hit in ipairs(hits) do
        -- from: since when you could know it. Blows on a tank never surprise anybody.
        hit.from = hit.event and hit.event.t or fight.players[hit.who].tank and 0 or nil
    end
    for i, player in ipairs(fight.players) do
        players[i] = { name = player.name, max = player.max, group = player.group, file = player.file, role = player.tank and "TANK" or i == 2 and "HEALER" or "DAMAGER" }
    end
    return Trial.Start({ name = fight.name, real = fight, deaths = fight.deaths, length = fight.seconds, mana = fight.mana, others = fight.others,
        wipe = math.max(3, math.ceil(#players / 3)) }, players, { hits = hits, events = events }, fight.long)
end

---------------------------------------------------------------------------------------------------
-- Runs: the clicks of whoever healed it
---------------------------------------------------------------------------------------------------

local CLICKS = { "rejuv", "regrowth", "wild", "tranq", "swift", "touch", "small", "innervate", "cancel" }
local clickNumber, FOR_ONE = {}, { rejuv = true, regrowth = true, swift = true, touch = true, small = true }
for i, key in ipairs(CLICKS) do clickNumber[key] = i end

function Replay.EncodeRun(fight, log)
    if #log > MOST_CLICKS then return nil, "Not saved. Over 2,200 clicks." end
    local parts, at = { "KR1", Digits(RULES, 1), fight.id }, 0
    for _, click in ipairs(log) do
        while click.step - at > 4095 do -- 0: no click, only time
            parts[#parts + 1], at = Digits(4095, 2) .. Digits(0, 2), at + 4095
        end
        parts[#parts + 1] = Digits(click.step - at, 2) .. Digits(clickNumber[click.key], 1) .. Digits(click.who or 0, 1)
        at = click.step
    end
    local text = table.concat(parts)
    return text .. Checksum(text)
end

-- Returns the ID of the fight and the clicks, or nil and why not.
function Replay.DecodeRun(text)
    local body, why = Open(text, "KR1")
    if not body then return nil, why end
    local log, id = {}, body:sub(2, 5)
    local ok = pcall(function()
        local Take, AtEnd = Reader(body)
        assert(Take(1) == RULES)
        Take(4)
        local step = 0
        while not AtEnd() do
            step = step + Take(2)
            local index, who = Take(1), Take(1)
            local key = CLICKS[index]
            assert(key or index == 0 and who == 0)
            assert(step <= LONGEST * 10 and #log < MOST_CLICKS and who <= MOST_PLAYERS)
            if key then
                assert(who > 0 or not FOR_ONE[key])
                log[#log + 1] = { step = step, key = key, who = who > 0 and who or nil }
            end
        end
    end)
    if not ok then return nil, "this result comes from another version of KeepAlive, or it is damaged." end
    return id, log
end

-- Plays a run to its end. Returns the score, or nil when the clicks do not fit the fight.
function Replay.Result(fight, log)
    for _, click in ipairs(log) do
        if click.who and not fight.players[click.who] then return nil end
    end
    local game = Replay.Start(fight)
    while not game.over do
        Trial.Follow(game, log)
        Trial.Step(game)
    end
    if (game.followed or 0) ~= #log or #game.log ~= #log then return nil end
    return Trial.Score(game), game
end

-- A high score is only useful if a friend can reproduce it from the saved clicks.
function Replay.Verify(fight, game, score)
    local code, why = Replay.EncodeRun(fight, game.log)
    if not code then return nil, why end
    local id, log = Replay.DecodeRun(code)
    if id == fight.id and #log == #game.log then
        local again, copy = Replay.Result(fight, log)
        if again and again.total == score.total and again.wipe == score.wipe and again.deaths == score.deaths
            and copy.steps == game.steps and copy.mana == game.mana and copy.healed == game.healed then return code end
    end
    return nil, "Not saved. Replay mismatch."
end
