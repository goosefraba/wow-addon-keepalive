-- The healer trial: rules, fight script, coach and score. No frames here, so the whole game can be
-- run outside WoW (see .claude/tests/bots.py). TrialWindow.lua draws it.
--
-- A fight is made from its code ("2-48213" = level 2, seed 48213) before it starts and moves in
-- fixed steps, so everybody with the same code gets exactly the same fight.
--
-- Replay.lua makes fights for the same rules out of real ones: with up to 20 players in several raid groups.
-- Player 1 is always the main tank and player 2 is you.

local _, ns = ...

local Trial = {}
ns.Trial = Trial

local STEP = 0.1
local GCD = 1.5
local DOUBLE_CLICK = 0.4    -- the same click again this soon is an accident, not a second cast
local LOOK_AHEAD = 4        -- seconds of announced damage and running HoTs that count for "who needs it"
local DANGER = 0.45
Trial.STEP, Trial.GCD, Trial.DANGER = STEP, GCD, DANGER

-- Round numbers near level 60, the same for everyone: the trial measures decisions, not gear.
local REGEN = 45
local SPELLS = {
    rejuv = { name = "Rejuvenation", cost = 300, cast = 0, tick = 3, duration = 12, per = { 300, 300, 300, 300 }, bloom = 250 },
    regrowth = { name = "Regrowth", cost = 600, cast = 2, direct = 1100, tick = 3, duration = 21,
        per = { 170, 170, 170, 170, 170, 170, 170 }, bloom = 250 },
    wild = { name = "Wild Growth", cost = 550, cast = 3, cooldown = 6, tick = 1, duration = 7,
        per = { 190, 175, 160, 145, 130, 115, 100 } },
    tranq = { name = "Tranquility", cost = 900, channel = 10, cooldown = 1000, tick = 2, amount = 650 },
    -- Heals as much as the whole Rejuvenation or Regrowth on the target would, and leaves it running.
    swift = { name = "Swiftmend", cost = 250, cast = 0, cooldown = 15 },
    touch = { name = "Healing Touch", cost = 700, cast = 3, direct = 2500 },
    small = { name = "Small Healing Touch", cost = 190, cast = 2, direct = 700 },
    -- On yourself: gives back this share of your whole mana, spread over the duration.
    innervate = { name = "Innervate", cost = 100, cast = 0, cooldown = 1000, duration = 20, gives = 0.5 },
}
Trial.SPELLS = SPELLS

-- With Nature's Splendor: more ticks of the same size. Everything else is the same table.
local LONG = {}
for key, spell in pairs(SPELLS) do LONG[key] = spell end
for key, extra in pairs({ rejuv = 1, regrowth = 2 }) do
    local long = {}
    for name, value in pairs(SPELLS[key]) do long[name] = value end
    long.per = { unpack(SPELLS[key].per) }
    for _ = 1, extra do long.per[#long.per + 1] = long.per[1] end
    long.duration = #long.per * long.tick
    LONG[key] = long
end

local PLAYERS = {
    { name = "Tank", max = 7000 },
    { name = "You", max = 4000 },
    { name = "Mage", max = 3700 },
    { name = "Rogue", max = 4200, roams = true },
    { name = "Hunter", max = 4200, roams = true },
}

-- The menu shows these in this order, with a heading whenever the group changes. New fights go at the
-- end: their position is the first number of the fight code.
Trial.LEVELS = {
    { group = "Training", icon = "Interface\\Icons\\Spell_Nature_Rejuvenation",
        about = "One problem at a time. Learn what each spell is for.",
        name = "Warm-up", length = 60, mana = 9000, gap = { 7.5, 9.5 }, power = 0.9, pair = 0,
        bag = { "blast", "focus", "scratch", "bleed", "crush" } },
    { group = "Training", icon = "Interface\\Icons\\Ability_Warrior_DefensiveStance",
        about = "A normal dungeon group with a few nasty surprises.",
        name = "Dungeon", length = 90, mana = 9000, gap = { 6.5, 8.5 }, power = 0.94, pair = 0.15,
        bag = { "blast", "blast", "focus", "focus", "scratch", "scratch", "bleed", "crush", "away" } },
    { group = "Training", icon = "Interface\\Icons\\Spell_Fire_SelfDestruct",
        about = "Several problems at once. Decide who can wait.",
        name = "Chaos", length = 120, mana = 13000, gap = { 6, 8 }, power = 0.96, pair = 0.25,
        bag = { "blast", "blast", "blast", "focus", "focus", "scratch", "scratch", "bleed", "bleed", "crush", "away" } },
    -- hopeless: nobody can win it. The score is the seconds you lasted, so it has statistics of its own.
    -- ramp, rush: how much harder the hits and how much faster the events get, per second.
    { group = "Cannot be won", icon = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01", hopeless = true, ramp = 0.006, rush = 0.012,
        about = "Too much for one healer, on purpose. How long can you hold out?",
        name = "Meltdown", length = 300, mana = 13000, gap = { 5.5, 7 }, power = 0.8, pair = 0.25,
        bag = { "blast", "blast", "blast", "focus", "focus", "bleed", "bleed", "crush", "crush", "away" } },
}

---------------------------------------------------------------------------------------------------
-- The fight script
---------------------------------------------------------------------------------------------------

-- Own random numbers: math.random cannot be repeated on every client.
local function Random(seed)
    local state = seed * 7919 % 2147483646 + 1
    local function Next()
        state = state * 16807 % 2147483647
        return state / 2147483647
    end
    for _ = 1, 5 do Next() end
    return function(low, high) return low + Next() * (high - low) end
end

-- "2-48213", or "2-48213N" for a fight with Nature's Splendor: whoever plays a code gets the same HoTs.
-- Returns level, seed and whether the HoTs are the long ones.
function Trial.ParseCode(code)
    local level, seed, long = tostring(code or ""):match("^%s*(%d+)%-(%d+)([nN]?)%s*$")
    level, seed = tonumber(level), tonumber(seed)
    if level and Trial.LEVELS[level] and seed >= 1 and seed <= 99999 then return level, seed, long ~= "" end
end

local function BuildScript(level, seed)
    local rules, random = Trial.LEVELS[level], Random(seed * 3 + level)
    local script = { events = {}, hits = {} }
    local function Power(t) return rules.power * (1 + (rules.ramp or 0) * t) end

    local function Hit(event, t, who, damage)
        if t <= rules.length then
            script.hits[#script.hits + 1] = { t = t, who = who, damage = math.floor(damage * Power(t)), from = event and event.t, event = event }
        end
    end
    local function Event(t, kind, text, who, impact)
        local event = { t = t, kind = kind, text = text, who = who, impact = impact }
        script.events[#script.events + 1] = event
        return event
    end

    local make = {}
    function make.blast(t)
        local event = Event(t, "blast", "AoE damage is coming: everyone gets hit!", nil, t + 3.5)
        for who = 1, #PLAYERS do Hit(event, t + 3.5, who, random(1000, 1350)) end
    end
    function make.focus(t)
        local who = math.floor(random(2, 5.999))
        local event = Event(t, "focus", "An enemy runs to " .. (who == 2 and "YOU" or "the " .. PLAYERS[who].name) .. "!", who, t + 1.5)
        for i = 0, 3 do Hit(event, t + 1.5 + i * 1.3, who, random(520, 700)) end
    end
    function make.crush(t)
        local event = Event(t, "crush", "Crushing blow on the Tank is coming!", 1, t + 3)
        Hit(event, t + 3, 1, random(2700, 3300))
    end
    function make.bleed(t)
        local who = math.floor(random(2, 5.999))
        local event = Event(t, "bleed", (who == 2 and "You are" or "The " .. PLAYERS[who].name .. " is") .. " bleeding.", who, t + 1)
        for i = 1, 10 do Hit(event, t + i, who, random(170, 220)) end
    end
    -- Looks like trouble, but nothing follows: not worth much mana.
    function make.scratch(t)
        Hit(nil, t, math.floor(random(2, 5.999)), random(700, 1050))
    end
    function make.away(t)
        local who = math.floor(random(4, 5.999))
        local event = Event(t, "away", "The " .. PLAYERS[who].name .. " runs out of range.", who)
        event.ends = t + 5
        Hit(event, t + 1.5, who, random(900, 1300))
    end

    local bag, last = {}, nil
    local function Draw()
        if #bag == 0 then for i, kind in ipairs(rules.bag) do bag[i] = kind end end
        local i = math.floor(random(1, #bag + 0.999))
        if bag[i] == last then i = i % #bag + 1 end
        last = table.remove(bag, i)
        return last
    end

    local t = 4
    while t < rules.length - 6 do
        make[Draw()](t)
        if random(0, 1) < rules.pair then make[Draw()](t + 1) end
        t = t + random(rules.gap[1], rules.gap[2]) / (1 + (rules.rush or 0) * t)
    end
    -- Steady blows on the tank: no warning needed, everybody knows they come.
    for time = 2, rules.length, 2 do
        script.hits[#script.hits + 1] = { t = time, who = 1, damage = math.floor(random(330, 460) * Power(time)), from = 0 }
    end
    for i, hit in ipairs(script.hits) do hit.order = i end
    table.sort(script.hits, function(a, b)
        if a.t ~= b.t then return a.t < b.t end
        return a.order < b.order
    end)
    table.sort(script.events, function(a, b) return a.t < b.t end)
    return script
end

-- rules: an entry of LEVELS or a real fight, with others = what the other healers heal per second.
-- players: name, max, for a real fight also group, file, role. long: with Nature's Splendor.
function Trial.Start(rules, players, script, long)
    local game = {
        rules = rules, spells = long and LONG or SPELLS, length = rules.length, log = {},
        script = script, steps = 0, t = 0, ready = 0, mana = rules.mana, maxMana = rules.mana,
        cooldown = { wild = 0, tranq = 0, swift = 0, innervate = 0 }, players = {}, nextHit = 1, nextEvent = 1,
        casts = {}, episodes = {}, moments = {}, count = { casts = {}, heal = {}, blooms = 0, renewed = 0, cancelled = 0 }, healed = 0, wasted = 0, deaths = 0, started = {},
    }
    for i, player in ipairs(players) do
        game.players[i] = { index = i, name = player.name, max = player.max, hp = player.max, hots = {}, lowest = 1,
            group = player.group or 1, file = player.file, role = player.role }
    end
    return game
end

function Trial.New(level, seed, long)
    local game = Trial.Start(Trial.LEVELS[level], PLAYERS, BuildScript(level, seed), long)
    game.level, game.seed, game.code = level, seed, level .. "-" .. seed .. (long and "N" or "")
    return game
end

---------------------------------------------------------------------------------------------------
-- Who needs help
---------------------------------------------------------------------------------------------------

local function Reachable(player)
    return not player.dead and not player.away
end

-- Health share a few seconds from now, as far as you can know it: running HoTs, announced damage.
local function Outlook(game, player)
    local now, till, damage, healing = game.t, game.t + LOOK_AHEAD, 0, 0
    for i = game.nextHit, #game.script.hits do
        local hit = game.script.hits[i]
        if hit.t > till then break end
        if hit.who == player.index and hit.from and hit.from <= now then damage = damage + hit.damage end
    end
    for key, hot in pairs(player.hots) do
        local spell = game.spells[key]
        for n = hot.done + 1, #spell.per do
            if hot.start + n * spell.tick <= till then healing = healing + spell.per[n] end
        end
    end
    return math.min(1, (math.min(player.max, player.hp + healing) - damage) / player.max)
end
Trial.Outlook = Outlook

local function CountBelow(game, share, group)
    local count = 0
    for _, player in ipairs(game.players) do
        if player.group == group and Reachable(player) and Outlook(game, player) < share then count = count + 1 end
    end
    return count
end

-- group: only there, nil for everybody.
local function Neediest(game, group)
    local worst, outlook
    for _, player in ipairs(game.players) do
        if Reachable(player) and (not group or player.group == group) then
            local o = Outlook(game, player)
            if not outlook or o < outlook then worst, outlook = player, o end
        end
    end
    return worst, outlook or 1
end

-- The raid group with the most players below this share, somebody to cast Wild Growth on there, and how many.
local function WorstGroup(game, share, affected)
    local best, most = game.players[2].group, affected and -1 or 0
    local seen = {}
    for _, player in ipairs(game.players) do
        if not seen[player.group] and (not affected or affected[player.group]) then
            seen[player.group] = true
            local count = CountBelow(game, share, player.group)
            if count > most then best, most = player.group, count end
        end
    end
    local player = Neediest(game, best)
    return player and player.index, most
end

-- Does this cast help this player? Group heals only reach one raid group.
local function Helps(cast, player)
    if cast.who then return cast.who == player.index end
    return cast.group == player.group
end

-- Sentences about players: "You were", "the Mage was", "on yourself".
local function Is(player, you, other)
    return player.index == 2 and "You " .. you or "The " .. player.name .. " " .. other
end
local function On(player)
    return player.index == 2 and "yourself" or "the " .. player.name
end

local function Percent(player)
    return math.floor(player.hp / player.max * 100 + 0.5) .. "%"
end

-- What Swiftmend would heal on this player, or nil without one of your HoTs. Always the plain HoT: whether
-- Nature's Splendor counts for it is not known.
local function SwiftAmount(player)
    local spell = player.hots.rejuv and SPELLS.rejuv or player.hots.regrowth and SPELLS.regrowth
    if not spell then return nil end
    local sum = 0
    for _, amount in ipairs(spell.per) do sum = sum + amount end
    return sum
end

-- What a good healer would do now: spell, player index, reason. nil means: wait.
function Trial.Advise(game)
    local worst, outlook = Neediest(game)
    if not worst then return nil end
    local function Can(key)
        return game.mana >= SPELLS[key].cost and (game.cooldown[key] or 0) <= game.t
    end
    local hurtest, hurt = WorstGroup(game, 0.8)
    if CountBelow(game, 0.5, game.players[2].group) >= 3 and Can("tranq") then
        return "tranq", nil, "Three or more in danger: this is what Tranquility is for."
    end
    if Can("innervate") and game.length - game.t > 12
        and (game.mana < SPELLS.regrowth.cost or outlook >= 0.65 and game.mana < game.maxMana * 0.5) then
        return "innervate", nil, "Half of your mana is gone and nobody is in danger: Innervate."
    end
    local missing = (1 - outlook) * worst.max -- after running HoTs and announced damage
    if outlook < 0.5 then
        if SwiftAmount(worst) and Can("swift") then
            return "swift", worst.index, Is(worst, "are", "is") .. " in danger and has your HoT: Swiftmend heals at once."
        end
        if not worst.hots.rejuv and Can("rejuv") and (worst.hp / worst.max > 0.4 or Can("swift")) then
            return "rejuv", worst.index, Is(worst, "are", "is") .. " in danger: instant HoT first"
                .. (Can("swift") and ", then Swiftmend." or ".")
        end
        if missing > SPELLS.touch.direct and worst.hp / worst.max > 0.35 and worst.hots.rejuv and Can("touch") then
            return "touch", worst.index, Is(worst, "are", "is") .. " missing a lot and can wait 3 seconds: big Healing Touch."
        end
        if Can("regrowth") then return "regrowth", worst.index, Is(worst, "are", "is") .. " in danger: Regrowth heals at once." end
        if not worst.hots.rejuv and Can("rejuv") then return "rejuv", worst.index, Is(worst, "are", "is") .. " in danger." end
    end
    local now = game.alert
    if now and now.impact and game.t < now.impact then
        if now.kind == "blast" and now.impact - game.t <= SPELLS.wild.cast + 0.5 and Can("wild") then
            return "wild", WorstGroup(game, 0.95, now.groups) or worst.index, "AoE damage is coming: start Wild Growth now, it lands right after the hit."
        end
        local player = now.who and game.players[now.who]
        if player and Reachable(player) and not player.hots.rejuv and Can("rejuv") then
            return "rejuv", player.index, "Damage on " .. On(player) .. " is announced: put a HoT there first."
        end
    end
    if hurt >= 3 and Can("wild") then return "wild", hurtest, hurt .. " players need healing: Wild Growth." end
    -- In a reconstruction the other healers already tend the lowest bars. Save
    -- mana for announced damage and emergencies if they can cover this gap soon.
    if outlook >= 0.65 and (game.rules.others or 0) > 0 and missing <= (game.bank or 0) + game.rules.others * 2 then
        return nil, nil, "The other healers can cover this. Save your mana."
    end
    if outlook < 0.8 then
        if not worst.hots.rejuv and Can("rejuv") then
            return "rejuv", worst.index, Is(worst, "need", "needs") .. " healing: Rejuvenation is enough for now."
        end
        if outlook < 0.65 and not worst.hots.regrowth and Can("regrowth") then
            return "regrowth", worst.index, Is(worst, "keep", "keeps") .. " losing health: add Regrowth."
        end
        if outlook < 0.7 and missing > SPELLS.touch.direct * 0.95 and Can("touch") then
            return "touch", worst.index, "Both HoTs are running and a lot is missing: big Healing Touch."
        end
        if outlook < 0.75 and missing > SPELLS.small.direct * 1.2 and Can("small") then
            return "small", worst.index, "The HoTs are running: a small Healing Touch closes the gap cheaply."
        end
    end
    local tank = game.players[1]
    if Reachable(tank) and not tank.hots.rejuv and Can("rejuv") and tank.hp < tank.max * 0.97 then
        return "rejuv", 1, "The tank is always being hit: keep Rejuvenation running."
    end
    return nil, nil, "Nobody needs you right now: save your mana."
end

-- How good a choice is at this moment, 0 to 1, with a sentence when it is a poor one.
local function Judge(game, key, target)
    local worst, outlook = Neediest(game)
    if key == "wild" then
        local n = CountBelow(game, 0.85, target.group)
        local value = n >= 3 and 1 or n == 2 and 0.6 or n == 1 and 0.3 or 0.1
        return value, ("Wild Growth with only %d hurt: single HoTs are cheaper."):format(n)
    elseif key == "tranq" then
        local n = CountBelow(game, 0.65, game.players[2].group)
        return n >= 3 and 1 or n == 2 and 0.6 or 0.1, ("Tranquility with only %d in trouble: keep it for emergencies."):format(n)
    elseif key == "innervate" then
        local share = math.floor(game.mana / game.maxMana * 100 + 0.5)
        if share > 70 then return 0.3, ("Innervate at %d%% mana: too early, most of it is wasted."):format(share) end
        if outlook < 0.4 and game.mana >= SPELLS.regrowth.cost then
            return 0.4, ("Innervate while %s at %s: a heal was needed first."):format(worst.index == 2 and "you were" or "the " .. worst.name .. " was", Percent(worst))
        end
        return 1
    end
    local spell, mine = game.spells[key], Outlook(game, target)
    local missing, low = (1 - mine) * target.max, target.hp / target.max
    if key == "swift" and mine > 0.6 and low > 0.5 then
        return 0.3, ("Swiftmend on %s at %s: keep it for someone in danger."):format(On(target), Percent(target))
    elseif key == "touch" and missing < spell.direct * 0.6 then
        return 0.2, ("Big Healing Touch on %s at %s: most of it is wasted, the small one is enough."):format(On(target), Percent(target))
    elseif key == "touch" and low < 0.3 and (game.cooldown.swift <= game.t or low < 0.2) then
        return 0.4, ("Healing Touch on %s at %s: 3 seconds are too long there."):format(On(target), Percent(target))
    elseif key == "small" and missing < spell.direct * 0.6 then
        return 0.3, ("Small Healing Touch on %s at %s: that will be overhealing."):format(On(target), Percent(target))
    elseif key == "small" and low < 0.35 and game.mana > SPELLS.regrowth.cost then
        return 0.4, ("Small Healing Touch on %s at %s: far too little for someone in danger."):format(On(target), Percent(target))
    end
    local hot = target.hots[key]
    local urgent = key == "regrowth" and mine < 0.6
    if hot and hot.start + spell.duration - game.t > spell.tick and not urgent then
        return 0.2, ("%s on %s was still running: renewing early throws away its healing and Bloom."):format(spell.name, On(target))
    end
    if mine <= outlook + 0.12 then
        if outlook > 0.93 and target.index ~= 1 then
            return 0.3, ("%s on %s at %s: that will be overhealing."):format(spell.name, On(target), Percent(target))
        end
        return 1
    end
    if target.index == 1 and not hot and outlook > 0.55 then return 1 end -- the tank's HoT may run ahead
    return math.max(0, 1 - (mine - outlook) * 1.6),
        ("%s on %s at %s. %s at %s and needed it more."):format(spell.name, On(target), Percent(target), Is(worst, "were", "was"), Percent(worst))
end

---------------------------------------------------------------------------------------------------
-- Playing
---------------------------------------------------------------------------------------------------

-- icon: a spell or event kind, the card shows its picture.
local function Note(game, weight, icon, text)
    local moment = { t = game.t, weight = weight, icon = icon, text = text }
    game.moments[#game.moments + 1] = moment
    return moment
end

local function Add(sums, key, amount)
    sums[key] = (sums[key] or 0) + amount
end

-- key: the spell that heals, or "bloom", for the statistics.
local function Heal(game, player, amount, key)
    if player.dead then return end
    local used = math.min(amount, player.max - player.hp)
    player.hp = player.hp + used
    game.healed = game.healed + used
    Add(game.count.heal, key, used)
    game.wasted = game.wasted + amount - used
end

local function PutHot(game, player, key)
    if player.dead then return end
    if player.hots[key] and SPELLS[key].bloom then game.count.renewed = game.count.renewed + 1 end
    player.hots[key] = { start = game.t, ends = game.t + game.spells[key].duration, done = 0 }
end

local function Finish(game, key, target)
    local spell = SPELLS[key]
    Add(game.count.casts, key, 1)
    if key == "wild" then
        for _, player in ipairs(game.players) do
            if Reachable(player) and player.group == target.group then PutHot(game, player, "wild") end
        end
    elseif key == "innervate" then
        game.innervated = game.t + spell.duration
    else
        if key == "swift" then Heal(game, target, SwiftAmount(target) or 0, key) end
        if spell.direct then Heal(game, target, spell.direct, key) end
        if spell.per then PutHot(game, target, key) end
    end
    game.mana = game.mana - spell.cost
    if spell.cooldown then game.cooldown[key] = game.t + spell.cooldown end
end

local function Begin(game, key, target)
    local spell = SPELLS[key]
    local value, why = Judge(game, key, target)
    local who = key ~= "wild" and target and target.index or nil -- nil: for the whole group
    local entry = { t = game.t, key = key, who = who, group = (target or game.players[2]).group, value = value }
    game.casts[#game.casts + 1] = entry
    if value < 0.5 then entry.note = Note(game, 1 - value, key, why) end
    if key ~= "innervate" then game.started[#game.started + 1] = entry end -- started: what helps somebody
    game.ready = game.t + GCD
    game.queue = nil
    if spell.channel then
        Add(game.count.casts, key, 1)
        game.mana = game.mana - spell.cost
        game.cooldown[key] = game.t + spell.cooldown
        game.casting = { key = key, start = game.t, ends = game.t + spell.channel, channel = true, done = 0 }
    elseif spell.cast > 0 then
        game.casting = { key = key, target = target, start = game.t, ends = game.t + spell.cast, entry = entry }
    else
        Finish(game, key, target)
    end
end

-- Returns true when the spell starts or is queued, otherwise false and the reason. A click is never
-- refused because it is a bad choice (Judge only notes that) or because you are still busy.
local function Cast(game, key, who)
    local spell, target = SPELLS[key], who and game.players[who]
    if game.over then return false end
    -- Wild Growth heals the group of whoever you cast it on. "aim" keeps that while the cast waits.
    local aim = who
    if key == "wild" and (not target or target.group == game.players[2].group) then target = game.players[2] end
    if key == "wild" or key == "tranq" or key == "innervate" then who = nil end
    if game.players[2].dead then return false, "You are dead" end
    if who and target.dead then return false, target.name .. " is dead" end
    local free = math.max(game.ready, game.casting and not game.casting.channel and game.casting.ends or 0)
    if (game.cooldown[key] or 0) > math.max(game.t, free) then return false, spell.name .. " is not ready" end
    if free > game.t + 0.001 then
        local last = game.casts[#game.casts]
        if not (last.key == key and last.who == who and game.t - last.t < DOUBLE_CLICK) then
            -- The latest click counts. Only Innervate is not pushed out by it: the other spell follows.
            local waiting = game.queue
            if waiting and waiting.key == "innervate" and key ~= "innervate" then
                waiting.after = { key = key, who = aim }
            else
                game.queue = { key = key, who = aim }
            end
        end
        return true
    end
    if who and target.away then return false, target.name .. " is out of range" end
    if key == "swift" and not SwiftAmount(target) then
        return false, "Swiftmend needs your Rejuvenation or Regrowth on " .. On(target)
    end
    if game.mana < spell.cost then return false, "Not enough mana" end
    game.casting = nil -- a new spell ends Tranquility, as in the game
    Begin(game, key, key ~= "tranq" and target or nil)
    return true
end

-- Every click that counted goes into game.log, so the same fight can be played again without you.
function Trial.Cast(game, key, who)
    local ok, why = Cast(game, key, who)
    if ok then game.log[#game.log + 1] = { step = game.steps, key = key, who = who } end
    return ok, why
end

local function Remove(list, item)
    for i = #list, 1, -1 do
        if list[i] == item then table.remove(list, i) end
    end
end

-- Stops the current cast and forgets the next one. A stopped cast costs no mana and counts neither as
-- a mistake nor as help. Returns false when there was nothing to stop.
function Trial.Cancel(game)
    local casting = game.casting
    if game.over or not (casting or game.queue) then return false end
    game.log[#game.log + 1] = { step = game.steps, key = "cancel" }
    game.queue, game.casting = nil, nil
    if not casting or casting.channel then return true end -- Tranquility is paid for when it starts
    local entry = casting.entry
    game.count.cancelled = game.count.cancelled + 1
    game.ready = game.t
    Remove(game.casts, entry)
    Remove(game.started, entry)
    Remove(game.moments, entry.note)
    for _, player in ipairs(game.players) do
        local episode = player.episode
        if episode and episode.by == entry then episode.delay, episode.by = nil, nil end
    end
    for _, event in ipairs(game.script.events) do
        if event.by == entry then event.ready, event.by = nil, nil end
    end
    return true
end

-- The clicks of somebody else: call it before each step.
function Trial.Follow(game, log)
    game.followed = game.followed or 0
    while log[game.followed + 1] and log[game.followed + 1].step <= game.steps do
        game.followed = game.followed + 1
        local click = log[game.followed]
        if click.key == "cancel" then Trial.Cancel(game) else Trial.Cast(game, click.key, click.who) end
    end
end

-- Second result: the cast that helps, if it can still be cancelled.
local function IsHelpOnTheWay(game, player)
    local casting = game.casting
    local all = casting and (casting.key == "wild" or casting.key == "tranq")
    if casting and (casting.target == player or all and (casting.target or game.players[2]).group == player.group) then return true, casting.entry end
    return Outlook(game, player) > DANGER + 0.1
end

local function StepEvents(game)
    game.alerts = game.alerts or {}
    while game.script.events[game.nextEvent] and game.script.events[game.nextEvent].t <= game.t + 0.001 do
        local event = game.script.events[game.nextEvent]
        game.nextEvent = game.nextEvent + 1
        game.alert = event
        if event.kind == "away" then game.players[event.who].awayUntil = event.ends end
    end
    for _, player in ipairs(game.players) do
        player.away = player.awayUntil ~= nil and game.t < player.awayUntil
    end
end

local BLOWS = { blast = "the AoE damage", focus = "the announced attack", bleed = "the bleeding", crush = "the crushing blow" }

-- The fight is over when the Tank or you die, or three players (more in a raid: rules.wipe).
local function IsWipe(game)
    return game.players[1].dead or game.players[2].dead or game.deaths >= (game.rules.wipe or 3)
end

local function Kill(game, player, hit)
    player.hp, player.dead, player.hots = 0, true, {}
    game.deaths = game.deaths + 1
    local last
    for i = #game.started, 1, -1 do
        if game.t - game.started[i].t < 4 then last = game.started[i] end
    end
    local doing = "You started no spell in the 4 seconds before."
    if last then
        doing = "Just before, you cast " .. SPELLS[last.key].name .. (last.who and " on " .. On(game.players[last.who]) or "") .. "."
    end
    local blow = hit.event and BLOWS[hit.event.kind]
    if IsWipe(game) and not game.fallen then
        game.fallen = player.index <= 2 and Is(player, "died", "died") or game.deaths .. " players died"
    end
    Note(game, 3, "death", Is(player, "died", "died") .. (blow and " from " .. blow or "") .. (game.fallen and ", a wipe. " or ". ") .. doing)
    for _, episode in ipairs(game.episodes) do
        if episode.player == player and not episode.delay then episode.delay = 10 end
    end
end

local function StepHits(game)
    while game.script.hits[game.nextHit] and game.script.hits[game.nextHit].t <= game.t + 0.001 do
        local hit = game.script.hits[game.nextHit]
        local player = game.players[hit.who]
        if not player.dead then
            player.hp = player.hp - hit.damage
            if player.hp <= 0 then Kill(game, player, hit) end
        end
        game.nextHit = game.nextHit + 1
    end
end

local function StepHots(game)
    for _, player in ipairs(game.players) do
        for _, key in ipairs({ "rejuv", "regrowth", "wild" }) do
            local hot, spell = player.hots[key], game.spells[key]
            while hot and hot.done < #spell.per and hot.start + (hot.done + 1) * spell.tick <= game.t + 0.001 do
                hot.done = hot.done + 1
                Heal(game, player, spell.per[hot.done], key)
            end
            if hot and hot.done == #spell.per then
                player.hots[key] = nil
                if spell.bloom then
                    game.count.blooms = game.count.blooms + 1
                    Heal(game, player, spell.bloom, "bloom")
                end
            end
        end
    end
end

local function StepCasting(game)
    local casting = game.casting
    if casting and casting.channel then
        local spell = SPELLS[casting.key]
        while casting.start + (casting.done + 1) * spell.tick <= game.t + 0.001 and casting.start + (casting.done + 1) * spell.tick <= casting.ends + 0.001 do
            casting.done = casting.done + 1
            for _, player in ipairs(game.players) do
                if Reachable(player) and player.group == game.players[2].group then Heal(game, player, spell.amount, casting.key) end
            end
        end
    end
    if casting and casting.ends <= game.t + 0.001 then
        game.casting = nil
        if not casting.channel then
            if casting.key == "wild" or Reachable(casting.target) then
                Finish(game, casting.key, casting.target)
            else
                game.message = casting.target.name .. (casting.target.dead and " died" or " ran out of range")
            end
        end
    end
    if game.queue and (not game.casting or game.casting.channel) and game.ready <= game.t + 0.001 then
        local queued = game.queue
        game.queue = nil
        local ok, why = Cast(game, queued.key, queued.who)
        if not ok then game.message = why end
        game.queue = queued.after
    end
end

-- Measures how long someone in danger waits until you start something for them.
local function StepEpisodes(game)
    for _, player in ipairs(game.players) do
        local share = player.hp / player.max
        player.lowest = math.min(player.lowest, share)
        local episode = player.episode
        if episode and not episode.delay then
            for i = #game.started, 1, -1 do
                local cast = game.started[i]
                if cast.t < episode.t then break end
                if Helps(cast, player) then episode.delay, episode.by = cast.t - episode.t, cast end
            end
            if not episode.delay then
                local helped, by = IsHelpOnTheWay(game, player)
                if helped then episode.delay, episode.by = game.t - episode.t, by end
            end
        end
        if episode and (player.dead or player.away or share > DANGER + 0.1) then
            if not episode.delay then episode.delay = game.t - episode.t end
            if episode.delay > 3.5 and not player.dead then
                Note(game, 1.5, "danger", ("%s in danger for %.1f seconds before you helped."):format(Is(player, "were", "was"), episode.delay))
            end
            player.episode = nil
        elseif not episode and not player.dead and not player.away and share < DANGER then
            local helped, by = IsHelpOnTheWay(game, player)
            player.episode = { t = game.t, player = player, delay = helped and 0 or nil, by = by }
            game.episodes[#game.episodes + 1] = player.episode
        end
    end
end

-- Second result: the cast that made it true, if it was one.
local function Has(player, start, till, game, group, affected)
    if not group and (player.hots.rejuv or player.hots.regrowth) then return true end
    for _, cast in ipairs(game.started) do
        local helps = group and not cast.who and (not affected or affected[cast.group]) or not group and Helps(cast, player)
        if cast.t >= start and cast.t <= till and helps then return true, cast end
    end
    return false
end

-- Were you ready when the announced damage landed?
local function StepForesight(game)
    for _, event in ipairs(game.script.events) do
        if event.impact and event.ready == nil and event.t <= game.t then
            local late = event.impact + (event.kind == "crush" and 0 or 1.5)
            local player = event.who and game.players[event.who]
            if event.kind == "blast" then
                local there, by = Has(game.players[2], event.t, late, game, true, event.groups)
                if there then event.ready, event.by = true, by end
            elseif player.dead then
                event.ready = false
            else
                local there, by = Has(player, event.t, late, game)
                if there then event.ready, event.by = true, by end
            end
            if event.ready == nil and game.t >= late then
                event.ready = false
                Note(game, 0.8, event.kind, event.kind == "blast" and "AoE damage was announced, but no group heal was started for it."
                    or event.kind == "crush" and "The crushing blow was announced, but the Tank had no HoT."
                    or event.kind == "bleed" and Is(player, "were", "was") .. " bleeding without a HoT."
                    or "The attack on " .. On(player) .. " was announced, but no HoT was there.")
            end
        end
    end
end

-- The other healers of a real fight: they give what they gave then, to whoever is lowest now.
local OTHERS_WAIT, OTHERS_AT_ONCE, OTHERS_MOST = 5, 3, 0.35

local function StepOthers(game)
    local rate = game.rules.others or 0
    if rate <= 0 then return end
    game.bank = math.min(rate * OTHERS_WAIT, (game.bank or 0) + rate * STEP)
    if game.steps % 10 ~= 0 then return end
    for _ = 1, OTHERS_AT_ONCE do
        local lowest
        for _, player in ipairs(game.players) do
            if not player.dead and player.hp < player.max * 0.95 and (not lowest or player.hp / player.max < lowest.hp / lowest.max) then lowest = player end
        end
        if not lowest then return end
        local amount = math.floor(math.min(game.bank, lowest.max - lowest.hp, lowest.max * OTHERS_MOST))
        if amount < 1 then return end
        lowest.hp, game.bank = lowest.hp + amount, game.bank - amount
    end
end

function Trial.Step(game)
    if game.over then return end
    game.steps = game.steps + 1
    game.t = game.steps * STEP
    StepEvents(game)
    StepHits(game)
    StepHots(game)
    StepOthers(game)
    StepCasting(game)
    StepEpisodes(game)
    StepForesight(game)
    local innervate = SPELLS.innervate
    local extra = (game.innervated or 0) > game.t and game.maxMana * innervate.gives / innervate.duration or 0
    game.mana = math.min(game.maxMana, game.mana + (REGEN + extra) * STEP)
    if IsWipe(game) then
        game.over, game.wipe = true, true
    elseif game.t >= game.length - 0.001 then
        game.over = true
    end
end

---------------------------------------------------------------------------------------------------
-- Score
---------------------------------------------------------------------------------------------------

Trial.PARTS = {
    { key = "alive", label = "Keeping people alive", weight = 35,
        tip = "Look at the lowest health first. A HoT on someone in danger beats any other cast." },
    { key = "choice", label = "Right spell, right player", weight = 25,
        tip = "Before each cast ask: who loses health next? Three or more hurt: Wild Growth. One in danger: Swiftmend on your HoT, or Regrowth. Otherwise Rejuvenation." },
    { key = "speed", label = "Reaction in danger", weight = 15,
        tip = "Don't start long casts on healthy players: you can't react while casting." },
    { key = "mana", label = "Little overhealing", weight = 15,
        tip = "Small scratches can wait. Let HoTs run out: that also triggers Bloom." },
    { key = "ready", label = "Ready for announced damage", weight = 10,
        tip = "Start Wild Growth while AoE damage is still being announced: it then lands right after the hit." },
}
Trial.GRADES = {
    { 90, "S", "Guardian of the Grove" }, { 80, "A", "Steady Hand" }, { 65, "B", "Growing Healer" },
    { 50, "C", "Budding Healer" }, { 0, "D", "Fresh Seedling" },
}

function Trial.Grade(total)
    for _, grade in ipairs(Trial.GRADES) do
        if total >= grade[1] then return grade[2], grade[3] end
    end
end

-- 100 at "best" or better, 0 at "worst" or worse.
local function Scale(value, best, worst)
    return math.max(0, math.min(1, (worst - value) / (worst - best))) * 100
end

function Trial.Score(game)
    local result = { code = game.code, level = game.level, rules = game.rules, wipe = game.wipe or false, fallen = game.fallen, deaths = game.deaths, parts = {}, count = game.count }
    local parts = result.parts
    local lasted = game.t / game.length
    parts.alive = game.wipe and 40 * lasted * lasted or math.max(0, 100 - 35 * game.deaths)

    local sum = 0
    for _, cast in ipairs(game.casts) do sum = sum + cast.value end
    local played = #game.casts > 0
    parts.choice = played and sum / #game.casts * 100 or 0

    local delay = 0
    for _, episode in ipairs(game.episodes) do delay = delay + math.min(10, episode.delay or game.t - episode.t) end
    result.reaction = #game.episodes > 0 and delay / #game.episodes or 0
    parts.speed = played and Scale(result.reaction, 1.5, 5) or 0

    local all = game.healed + game.wasted
    result.overheal = all > 0 and game.wasted / all or 0
    parts.mana = all > 0 and Scale(result.overheal, 0.2, 0.65) or 0

    local ready, announced = 0, 0
    for _, event in ipairs(game.script.events) do
        if event.ready ~= nil then
            announced = announced + 1
            if event.ready then ready = ready + 1 end
        end
    end
    parts.ready = announced > 0 and ready / announced * 100 or game.rules.real and played and 100 or 0

    local total = 0
    for _, part in ipairs(Trial.PARTS) do
        parts[part.key] = math.floor(parts[part.key] + 0.5)
        total = total + parts[part.key] * part.weight / 100
    end
    if game.wipe then total = total * (0.4 + 0.4 * lasted) end
    local hopeless = game.rules.hopeless
    result.hopeless = hopeless
    result.total = math.floor(hopeless and game.t or total + 0.5)
    result.grade, result.title = Trial.Grade(result.total)

    -- The moments that cost most, in the order they happened, one per sentence.
    table.sort(game.moments, function(a, b)
        if a.weight ~= b.weight then return a.weight > b.weight end
        return a.t < b.t
    end)
    result.moments = {}
    local seen = {}
    for _, moment in ipairs(game.moments) do
        if #result.moments < 3 and not seen[moment.text] then
            seen[moment.text] = true
            result.moments[#result.moments + 1] = moment
        end
    end
    table.sort(result.moments, function(a, b) return a.t < b.t end)

    local weakest
    for _, part in ipairs(Trial.PARTS) do
        local lost = (100 - parts[part.key]) * part.weight
        if lost > 0 and not (hopeless and part.key == "alive") and (not weakest or lost > weakest.lost) then weakest = { lost = lost, tip = part.tip } end
    end
    result.tip = weakest and weakest.tip or hopeless and "Nothing to improve here. It just cannot be won."
        or game.rules.real and "Nothing to improve here." or "Nothing to improve here. Try the next level."
    return result
end

function Trial.Minutes(seconds)
    return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

function Trial.ShareText(result)
    local level = result.rules.name
    if result.hopeless then
        return ("KeepAlive Healer Trial, %s: a fight nobody can win. I held out for %s. Can you last longer? /keepalive trial %s"):format(
            level, Trial.Minutes(result.total), result.code)
    end
    local deaths = result.deaths == 0 and "Nobody died" or result.deaths == 1 and "1 death" or result.deaths .. " deaths"
    if result.rules.real then
        return ("KeepAlive: I healed a real fight again, %s (reconstruction): %d/100, grade %s. %s%s, %d%% overhealing. In the real fight: %s."):format(
            level, result.total, result.grade, result.wipe and "Wipe, " or "", deaths, math.floor(result.overheal * 100 + 0.5),
            result.rules.deaths == 0 and "nobody died" or result.rules.deaths == 1 and "1 death" or result.rules.deaths .. " deaths")
    end
    local wasted = result.overheal and (", %d%% overhealing"):format(math.floor(result.overheal * 100 + 0.5)) or ""
    return ("KeepAlive Healer Trial, %s: %d/100, grade %s, %s. %s%s%s. Beat me in the same fight: /keepalive trial %s"):format(
        level, result.total, result.grade, result.title, result.wipe and "Wipe, " or "", deaths, wasted, result.code)
end

---------------------------------------------------------------------------------------------------
-- Earlier tries
---------------------------------------------------------------------------------------------------

Trial.CHART = 20            -- scores in the chart
Trial.RECENT = 10           -- fights that count for "what to work on"
local KEEP = 300

local function IsEntry(entry)
    if type(entry) ~= "table" or not Trial.LEVELS[entry.level] or type(entry.parts) ~= "table" then return false end
    for _, key in ipairs({ "time", "total", "deaths" }) do
        if type(entry[key]) ~= "number" then return false end
    end
    for _, part in ipairs(Trial.PARTS) do
        if type(entry.parts[part.key]) ~= "number" then return false end
    end
    return Trial.ParseCode(entry.code) == entry.level
end

-- Saved data may be damaged or from another version: keeps only what can be shown, oldest first.
function Trial.CleanHistory(saved)
    local history = {}
    if type(saved) == "table" then
        for _, entry in ipairs(saved) do
            if IsEntry(entry) then history[#history + 1] = entry end
        end
    end
    return history
end

function Trial.Record(history, result, when)
    local parts, moments = {}, {}
    for _, part in ipairs(Trial.PARTS) do parts[part.key] = result.parts[part.key] end
    for i, moment in ipairs(result.moments or {}) do moments[i] = { t = moment.t, icon = moment.icon, text = moment.text } end
    history[#history + 1] = { time = when, level = result.level, code = result.code, total = result.total,
        wipe = result.wipe, fallen = result.fallen, deaths = result.deaths, parts = parts, count = result.count,
        reaction = result.reaction, overheal = result.overheal, moments = moments, tip = result.tip }
    while #history > KEEP do table.remove(history, 1) end
end

-- An earlier try as a result again, for the card. Reaction, overhealing and the moments are only known since 0.22.0.
function Trial.Past(entry)
    local rules, moments = Trial.LEVELS[entry.level], {}
    for _, moment in ipairs(type(entry.moments) == "table" and entry.moments or {}) do
        if type(moment) == "table" and type(moment.t) == "number" and type(moment.text) == "string" and #moments < 3 then moments[#moments + 1] = moment end
    end
    local count = type(entry.count) == "table" and entry.count or {}
    local grade, title = Trial.Grade(entry.total)
    return { past = true, time = entry.time, code = entry.code, level = entry.level, rules = rules, hopeless = rules.hopeless, total = entry.total,
        grade = grade, title = title, wipe = entry.wipe == true, fallen = type(entry.fallen) == "string" and entry.fallen or nil, deaths = entry.deaths, parts = entry.parts,
        count = { blooms = type(count.blooms) == "number" and count.blooms or 0, renewed = type(count.renewed) == "number" and count.renewed or 0 },
        reaction = type(entry.reaction) == "number" and entry.reaction or nil, overheal = type(entry.overheal) == "number" and entry.overheal or nil,
        moments = moments, tip = type(entry.tip) == "string" and entry.tip or nil }
end

-- What was cast in all scored fights together. Fights from before 0.10.0 have no count.
function Trial.Totals(history)
    local totals = { fights = 0, casts = {}, heal = {}, blooms = 0, renewed = 0, cancelled = 0 }
    for _, entry in ipairs(history) do
        local level = Trial.LEVELS[entry.level]
        local count = not (level and level.hopeless) and type(entry.count) == "table" and entry.count
        if count then
            totals.fights = totals.fights + 1
            for _, list in ipairs({ "casts", "heal" }) do
                for key, value in pairs(type(count[list]) == "table" and count[list] or {}) do
                    if type(value) == "number" then Add(totals[list], key, value) end
                end
            end
            for _, key in ipairs({ "blooms", "renewed", "cancelled" }) do
                if type(count[key]) == "number" then totals[key] = totals[key] + count[key] end
            end
        end
    end
    return totals
end

-- level: nil for all fights.
function Trial.Summary(history, level)
    local tries = {}
    for _, entry in ipairs(history) do
        -- Seconds and points cannot be averaged: without a level only the scored fights.
        if entry.level == level or not level and not Trial.LEVELS[entry.level].hopeless then tries[#tries + 1] = entry end
    end
    local summary = { count = #tries, best = 0, average = 0, wipes = 0, scores = {}, latest = {}, parts = {} }
    local sum = 0
    for i, entry in ipairs(tries) do
        sum = sum + entry.total
        summary.best = math.max(summary.best, entry.total)
        if entry.wipe then summary.wipes = summary.wipes + 1 end
        if i > #tries - Trial.CHART then summary.scores[#summary.scores + 1] = entry.total end
        summary.latest[#tries - i + 1] = entry
    end
    if #tries == 0 then return summary end
    summary.average = math.floor(sum / #tries + 0.5)
    local recent, most = math.min(#tries, Trial.RECENT), 0
    for _, part in ipairs(Trial.PARTS) do
        local total = 0
        for i = 1, recent do total = total + summary.latest[i].parts[part.key] end
        summary.parts[part.key] = math.floor(total / recent + 0.5)
        local lost = (100 - summary.parts[part.key]) * part.weight
        -- A few points are not worth a lesson.
        local pointless = level and Trial.LEVELS[level].hopeless and part.key == "alive"
        if not pointless and lost > most and summary.parts[part.key] < 95 then summary.weakest, most = part, lost end
    end
    return summary
end
