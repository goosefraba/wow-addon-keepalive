-- Real fights between friends: sending a fight, sending back how you healed it, and the fights you were sent.
--
-- Both travel as the texts of Replay.lua, in pieces, as addon messages that only KeepAlive can read. The same
-- text can be copied and pasted instead. Whatever arrives is checked by Replay.lua, and a result is worked out
-- here from the clicks: nobody can send a score.

local _, ns = ...

local Share = {}
ns.Share = Share

local issecret = ns.issecret
local PREFIX = "KeepAlive"
local PIECE = 230                   -- letters per message, 255 is the limit of the game
local BURST, FAST, SLOW = 8, 0.15, 1.1 -- the game lets a few messages through at once, then about one per second
local RETRY, RETRIES = 2, 20
local KEEP, KEEP_EACH = 30, 10      -- fights you were sent: in all, and from the same player
local KEEP_RUNS = 8
local OPEN_MOST, OPEN_TIME = 6, 90  -- unfinished deliveries, and seconds until one is given up
local RESULT = { ok = 0, throttle = 3, channelThrottle = 8, locked = 11, offline = 12 }
local LETTERS = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-_"

---------------------------------------------------------------------------------------------------
-- The fights you were sent, and the runs of every fight
---------------------------------------------------------------------------------------------------

function Share.Inbox()
    return ns.db.inbox
end

-- The saved fight with this ID: your own or one you were sent.
local function Find(id)
    for _, list in ipairs({ ns.db.inbox, ns.db.stats.fights }) do
        for _, fight in ipairs(list) do
            if fight.replay and ns.Replay.ID(fight.replay) == id then return fight end
        end
    end
end

-- Runs, the best first. Of everybody only one: your own best, the latest of a friend.
function Share.AddRun(fight, run)
    local runs = fight.runs or {}
    for i = #runs, 1, -1 do
        if runs[i].me == run.me and (run.me or runs[i].name == run.name) then
            if run.me and runs[i].total >= run.total then return end
            table.remove(runs, i)
        end
    end
    runs[#runs + 1] = run
    table.sort(runs, function(a, b)
        if a.total ~= b.total then return a.total > b.total end
        return a.time < b.time
    end)
    while #runs > KEEP_RUNS do
        local last = #runs
        table.remove(runs, runs[last].me and last - 1 or last)
    end
    fight.runs = runs
end

-- result: from Trial.Score.
function Share.MakeRun(name, me, code, result)
    return { name = name, me = me or nil, code = code, time = time(), total = result.total, deaths = result.deaths, wipe = result.wipe or nil }
end

function Share.MyRun(fight)
    for _, run in ipairs(fight.runs or {}) do
        if run.me then return run end
    end
end

local function Keep(fight)
    local inbox, mine = ns.db.inbox, 0
    inbox[#inbox + 1] = fight
    for i = #inbox, 1, -1 do
        if inbox[i].from == fight.from then
            mine = mine + 1
            if mine > KEEP_EACH then table.remove(inbox, i) end
        end
    end
    while #inbox > KEEP do table.remove(inbox, 1) end
end

-- from: who sent it, nil when it was pasted. Returns the fight it was about, or nil and what is wrong.
local function Take(text, from, replyTo)
    text = text:gsub("%s", "")
    if text:sub(1, 3) == "KR1" then
        local id, log = ns.Replay.DecodeRun(text)
        if not id then return nil, log end
        local fight = Find(id)
        if not fight then return nil, "this is a result for a fight you do not have (any more)." end
        local replay = ns.Replay.Decode(fight.replay)
        local result = replay and ns.Replay.Result(replay, log)
        if not result then return nil, "this result does not fit its fight." end
        local name = from or "A friend"
        Share.AddRun(fight, Share.MakeRun(name, false, text, result))
        return fight, ("%s healed %s: %d of 100, %s."):format(name, fight.name, result.total, result.wipe and "a wipe" or result.deaths == 0 and "nobody died" or "deaths: " .. result.deaths)
    end
    local replay, why = ns.Replay.Decode(text)
    if not replay then return nil, why end
    local known = Find(replay.id)
    if known then return known, "you already have this fight.", true end
    local fight = { time = time(), name = replay.name, place = replay.place ~= "" and replay.place or nil, boss = replay.boss, won = replay.won or nil,
        deaths = replay.deaths, seconds = replay.seconds, heal = 0, all = 0, from = from or "a friend", replyTo = replyTo, replay = replay.code }
    Keep(fight)
    return fight, ("%s sent you a fight: %s%s. You find it in My healing, Group fights, From friends."):format(from or "A friend", fight.name, fight.place and ", " .. fight.place or "")
end

-- A pasted text. Returns the fight to show, or nil.
function Share.Import(text)
    local fight, message = Take(text, nil)
    ns.Print(fight and message:gsub("^A friend sent you a fight", "new fight") or message)
    return fight
end

---------------------------------------------------------------------------------------------------
-- Sending
---------------------------------------------------------------------------------------------------

local job

local function Finish(message)
    job = nil
    ns.Print(message)
end

local function GroupChannel()
    if not IsInGroup() then return end
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    return IsInRaid() and "RAID" or "PARTY"
end

-- Bind every part of a group delivery to the same recipients. If we cannot
-- identify everyone, the player can still whisper or copy the fight instead.
local function Roster()
    local members = {}
    for _, unit in ipairs(ns.Count.Units()) do
        if UnitExists(unit) then
            local guid = UnitGUID(unit)
            if issecret(guid) or type(guid) ~= "string" or guid == "" then return end
            members[#members + 1] = guid .. "/" .. (ns.Count.ReadableName(unit) or "")
        end
    end
    if #members < 2 or #members ~= GetNumGroupMembers() then return end
    table.sort(members)
    return table.concat(members, "|")
end

local function CheckJob()
    if job and not job.target and (job.channel ~= GroupChannel() or job.members ~= Roster()) then
        Finish("your group changed. Sending stopped.")
    end
end

local function Step(delivery)
    if delivery ~= job then return end -- a callback from a cancelled delivery
    local function Resume() Step(delivery) end
    if InCombatLockdown() then return C_Timer.After(RETRY, Resume) end
    CheckJob()
    if not job then return end
    local i = job.at + 1
    local piece = job.text:sub((i - 1) * PIECE + 1, i * PIECE)
    local message = job.id .. LETTERS:sub(i + 1, i + 1) .. LETTERS:sub(job.count + 1, job.count + 1) .. piece
    local ok, result = pcall(C_ChatInfo.SendAddonMessage, PREFIX, message, job.channel, job.target)
    if issecret(result) or type(result) ~= "number" then result = RESULT.ok end
    if not ok or result == RESULT.locked then return Finish("the game does not let addons talk right now. Try again after the fight, or copy the code.") end
    if result == RESULT.offline then return Finish(job.target .. " is not online.") end
    if result == RESULT.throttle or result == RESULT.channelThrottle then
        job.tries = job.tries + 1
        if job.tries > RETRIES then return Finish("the game takes no more messages right now. Try again in a minute.") end
        return C_Timer.After(RETRY, Resume)
    end
    if result ~= RESULT.ok then return Finish("it could not be sent. Is the name right? You can also copy the code.") end
    job.at, job.tries = i, 0
    if job.at >= job.count then return Finish(job.done) end
    C_Timer.After(job.at < BURST and FAST or SLOW, Resume)
end

-- target: the name of a player, nil for your group. what: "the fight" or "your result".
function Share.Send(text, target, what)
    if job then return ns.Print("still sending, one moment.") end
    target = target and strtrim(target) or nil
    local channel, members = "WHISPER", nil
    if target == "" then return ns.Print("write the name of the player first.") end
    if not target then
        if not IsInGroup() then return ns.Print("you are not in a group.") end
        channel, members = GroupChannel(), Roster()
        if not members then return ns.Print("cannot confirm your group. Try again after combat or copy the code.") end
    end
    job = { members = members, text = text, id = ns.Replay.ID(text), count = math.ceil(#text / PIECE), at = 0, tries = 0, channel = channel, target = target,
        done = what .. " is on its way to " .. (target or "your group") .. ". Only players with KeepAlive get it." }
    local seconds = math.ceil(math.min(job.count, BURST) * FAST + math.max(0, job.count - BURST) * SLOW)
    if seconds > 3 then ns.Print(("sending %s, about %d seconds."):format(what, seconds)) end
    Step(job)
end

---------------------------------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------------------------------

local coming, waiting = {}, {} -- unfinished deliveries; complete ones that wait for the end of the fight

function Share.Clear()
    coming, waiting = {}, {}
end

local function Unpack()
    if not ns.db.receive then return Share.Clear() end
    if InCombatLockdown() then return end
    local list = waiting
    waiting = {}
    for _, parcel in ipairs(list) do
        local fight, message, known = Take(parcel.text, parcel.from, parcel.replyTo)
        -- Your own messages to the group come back to you, too: nothing to say about a fight you have.
        if fight and not known then
            ns.Print(message)
            ns.RefreshHealing()
        end
    end
end

local function OnMessage(prefix, message, channel, sender)
    if issecret(prefix) or prefix ~= PREFIX or not ns.db.receive then return end
    if issecret(message) or issecret(sender) or type(message) ~= "string" or type(sender) ~= "string" then return end
    if issecret(channel) or not channel or channel ~= "WHISPER" and channel ~= GroupChannel() then return end
    if #message > PIECE + 6 or #sender > 96 or sender:find("[%c|]") then return end
    local id, at, count, piece = message:match("^([%w%-_][%w%-_][%w%-_][%w%-_])([%w%-_])([%w%-_])([%w%-_]+)$")
    if not id then return end
    at, count = LETTERS:find(at, 1, true) - 1, LETTERS:find(count, 1, true) - 1
    if at < 1 or at > count or count * PIECE > ns.Replay.MOST_LETTERS + PIECE then return end
    local name, open, now = sender:gsub("%-.*", ""):gsub("[%c|]", ""):sub(1, 48), 0, GetTime()
    for key, parcel in pairs(coming) do
        if now - parcel.time > OPEN_TIME then coming[key] = nil else open = open + 1 end
    end
    if name == "" or name == "a friend" then return end
    local key = channel .. "|" .. sender .. "|" .. id
    local parcel = coming[key]
    if not parcel then
        if open >= OPEN_MOST or #waiting >= OPEN_MOST then return end
        parcel = { count = count, pieces = {}, got = 0 }
        coming[key] = parcel
    end
    parcel.time = now
    if parcel.count ~= count or parcel.pieces[at] then return end
    parcel.pieces[at], parcel.got = piece, parcel.got + 1
    if parcel.got < count then return end
    coming[key] = nil
    local text = table.concat(parcel.pieces)
    if ns.Replay.ID(text) ~= id or #waiting >= OPEN_MOST then return end
    waiting[#waiting + 1] = { text = text, from = name, replyTo = sender }
    Unpack()
end

function Share.Start()
    local inbox = {}
    for _, saved in ipairs(type(ns.db.inbox) == "table" and ns.db.inbox or {}) do
        local fight = ns.Count.CleanFight(saved)
        if fight and fight.replay and fight.from then inbox[#inbox + 1] = fight end
    end
    ns.db.inbox = inbox
    if not (C_ChatInfo and C_ChatInfo.SendAddonMessage and C_ChatInfo.RegisterAddonMessagePrefix) then return end
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    local events = CreateFrame("Frame")
    events:RegisterEvent("GROUP_ROSTER_UPDATE")
    events:RegisterEvent("GROUP_LEFT")
    events:RegisterEvent("CHAT_MSG_ADDON")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:SetScript("OnEvent", function(_, event, ...)
        if event == "CHAT_MSG_ADDON" then ns.Try("receiving a fight", OnMessage, ...)
        elseif event == "PLAYER_REGEN_ENABLED" then ns.Try("receiving a fight", Unpack)
        elseif event == "GROUP_LEFT" and job and not job.target then Finish("you left the group. Sending stopped.")
        else ns.Try("sending a fight", CheckJob) end
    end)
end
