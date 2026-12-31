-- The healer trial on screen: the window and the fight. The menu is in TrialMenu.lua, the result card in
-- TrialCard.lua, all rules are in Trial.lua.
-- The players are stand-ins with the normal KeepAlive overlay, so the trial also teaches the overlay.
-- Nothing here is protected; the window closes by itself when a real fight starts.
-- Real fights (Replay.lua) are played in it too: up to five players in the same rows, a raid in the raid's grid.
-- Whoever watches the run of a friend sees the same window, only that the friend's clicks come from a list.

local _, ns = ...

local UI = ns.UI
local Text, Button, Meter = UI.Text, UI.Button, UI.Meter
local WIDTH, HEIGHT = UI.WIDTH, UI.HEIGHT
local ROWS_TOP = -152
local BAR_SIZE = 40
local KEYS = { rejuv = 1, regrowth = 2, wild = 3 }  -- index in ns.SPELLS
local GROUP_KEYS = { wildAt = "wild", tranqAt = "tranq", innervate = "innervate" }
local BAR_KEYS = { wild = "wildAt", tranq = "tranqAt", swift = "danger", innervate = "innervate" }
local BAR_INDEX = { wild = 1, tranq = 2, innervate = 4 } -- index in ns.GROUP
-- What a right click on an icon casts, and the icon (index in ns.SPELLS) for spells without their own.
local RIGHT = { rejuv = "swift", regrowth = "swift", touch = "small" }
local ICONS = { rejuv = 1, regrowth = 2, touch = 4, small = 4 }
local RIGHT_SPELLS = { swift = true, small = true }
local ALERT_TIME = 4

local frame
local boards = {}             -- "party" and "raid": the stand-ins, as hosts and rows
local hosts, rows = {}, {}    -- of the board on screen
local game, result
local restoreHealing, restoreOptions
local real                    -- a real fight: { fight = saved fight, replay, hints, run = whose clicks, log }
local level, hints = 1, false
local countdown, waited, message, messageUntil = nil, 0, nil, 0
local pause -- seconds until the card appears, after a wipe
local WIPE_PAUSE = 3
local function WipeRule()
    local most = game.rules.wipe or 3
    return "The fight is over when the Tank or you die, or " .. (most == 3 and "three" or most) .. " players."
end

local function Hinting()
    if real then return real.hints end
    return hints
end

local function NewSeed() return math.random(1, 99999) end

local function History()
    local history = ns.Trial.CleanHistory(ns.db.trialHistory)
    ns.db.trialHistory = history
    return history
end

local function Best(forLevel)
    local best = ns.db.trialBest
    local value = type(best) == "table" and best[forLevel]
    return type(value) == "number" and value or nil
end

---------------------------------------------------------------------------------------------------
-- The fight
---------------------------------------------------------------------------------------------------

local function Say(text)
    message, messageUntil = text, GetTime() + 1.5
end

local function Press(key, who)
    if not game or countdown or game.over then return end
    if real and real.log then return Say("You are watching") end
    local ok, why = ns.Trial.Cast(game, key, who)
    if not ok and why then Say(why) end
end

-- How long the HoTs of this fight last and how much they heal.
local function FitRows(fight)
    for i, player in ipairs(fight.players) do
        local demo = hosts[i].demo
        for key in pairs(KEYS) do
            local spell = fight.spells[key]
            local sum = spell.bloom or 0
            for _, amount in ipairs(spell.per) do sum = sum + amount end
            demo.share[key], demo.times[key] = sum / player.max, spell.duration
            demo.full[key], demo.bloom[key] = sum, (spell.bloom or 0) / sum
        end
        ns.FitHealing(hosts[i])
    end
end

local function CreateRow(board, i, parent, raid)
    local demo = {
        full = {}, ticks = {}, bloom = {},
        name = "", health = 1, hots = {}, share = {}, times = {}, width = ns.ROW_WIDTH, everything = true, raid = raid, group = 1,
        onClick = function(_, spell, right) Press(right and RIGHT[spell.key] or spell.key, i) end,
    }
    local example = ns.Trial.SPELLS
    for key in pairs(KEYS) do demo.share[key], demo.times[key] = 0.3, example[key].duration end
    local row, host = ns.CreateSimRow(parent, i, nil, demo, not raid and ROWS_TOP or nil)
    local mark = Text(host, "GameFontNormalHuge")
    if raid then mark:SetPoint("RIGHT", row, "RIGHT", -6, 0) else mark:SetPoint("RIGHT", row, "LEFT", -90, 0) end
    mark:SetText("!")
    mark:SetTextColor(1, 0.5, 0.1)
    mark:Hide()
    row.mark = mark
    board.rows[i], board.hosts[i] = row, host
end

local function CreateBoard(raid)
    local board = { rows = {}, hosts = {}, raid = raid }
    if raid then
        board.holder = CreateFrame("Frame", nil, frame)
        board.holder.everything = true
        board.holder.strips = ns.CreateSampleStrips(board.holder, 4, function(group)
            for i, player in ipairs(game and game.players or {}) do
                if player.group == group then return Press("wild", i) end
            end
        end)
    end
    for i = 1, raid and ns.Replay.MOST_PLAYERS or 5 do CreateRow(board, i, board.holder or frame, raid) end
    return board
end

-- The lines below the players move down when a raid needs more room, and the window grows.
local function Arrange(extra, width)
    frame.legend:SetPoint("TOP", 0, -378 - extra)
    frame.cast:SetPoint("TOP", 0, -400 - extra)
    frame.hint:SetPoint("TOP", 0, -426 - extra)
    frame:SetSize(width, HEIGHT + extra)
    frame.alert:SetWidth(width - 30)
end

local ROWS_HEIGHT = 216 -- what five rows take

local function UseBoard()
    local raid = #game.players > 5
    for _, player in ipairs(game.players) do raid = raid or player.group > 1 end
    local key = raid and "raid" or "party"
    if not boards[key] then
        boards[key] = CreateBoard(raid)
        ns.ApplySettings()
    end
    for other, board in pairs(boards) do
        if other ~= key then for i, row in ipairs(board.rows) do row:Hide() board.hosts[i]:Hide() end end
        if board.holder then board.holder:SetShown(raid) end
    end
    local board = boards[key]
    hosts, rows = board.hosts, board.rows
    local used = {}
    for i, player in ipairs(game.players) do
        local demo = hosts[i].demo
        demo.name, demo.group, demo.file, demo.role, demo.drawn = player.name, player.group, player.file, player.role, nil
        used[i] = hosts[i]
    end
    frame.holder, frame.group.raid = board.holder, raid
    FitRows(game)
    if not raid then return end
    local holder = board.holder
    holder.mine = game.players[2].group
    ns.LayoutSampleRaid(holder, used)
    for _, host in ipairs(used) do ns.DressSample(host) end
    -- Large panels: smaller rather than off the screen.
    local width, height = holder:GetWidth(), holder:GetHeight()
    local scale = math.min(1, (UIParent:GetWidth() - 80) / width, (UIParent:GetHeight() * 0.96 - HEIGHT + ROWS_HEIGHT) / height)
    scale = math.max(0.1, scale)
    holder:SetScale(scale)
    holder:ClearAllPoints()
    holder:SetPoint("TOP", frame, "TOP", 0, (ROWS_TOP + 4) / scale)
end

local function FightSize()
    local holder = frame.holder
    if not holder then return 0, WIDTH end
    local scale = holder:GetScale()
    return math.max(0, math.ceil(holder:GetHeight() * scale) - ROWS_HEIGHT), math.max(WIDTH, math.ceil(holder:GetWidth() * scale) + 40)
end

-- The icon and bars use the same sum of unpaid ticks and the final Bloom.
local function PaintHots(host, player)
    for key, index in pairs(KEYS) do
        local spell, hot, icon = game.spells[key], player.hots[key], host.slots[index].hot
        host.demo.hots[key] = hot and hot.ends or nil
        if hot then
            if icon.started ~= hot.start then
                icon.started = hot.start
                icon.cooldown:SetCooldown(GetTime() - (game.t - hot.start), spell.duration)
            end
            local left = spell.bloom or 0
            for n = hot.done + 1, #spell.per do left = left + spell.per[n] end
            host.demo.ticks[key] = (left - (spell.bloom or 0)) / host.demo.full[key]
            if ns.db.number == "healing" then icon.text:SetText(ns.ShortAmount(left))
            else icon.text:SetText(ns.db.number == "seconds" and math.ceil(hot.ends - game.t) or "") end
            icon:Show()
        elseif icon:IsShown() then
            icon.started = nil
            icon:Hide()
        end
    end
end

local function PointAt(key, who)
    local pointer = frame.pointer
    local target
    if key == "wild" and frame.holder then
        target = frame.holder.strips[game.players[who or 2].group]
    elseif BAR_INDEX[key] then
        target = frame.group.buttons[BAR_INDEX[key]]
    elseif key == "swift" then
        target = hosts[who].slots[game.players[who].hots.rejuv and ICONS.rejuv or ICONS.regrowth]
    elseif key then
        target = hosts[who].slots[ICONS[key]]
    end
    local right = RIGHT_SPELLS[key] or false
    pointer.right:SetShown(right)
    pointer.shine:SetColorTexture(right and 0.3 or 1, right and 0.8 or 1, right and 1 or 0.3, 0.55)
    if pointer.target == target then return end
    pointer.target = target
    pointer:ClearAllPoints()
    if target then pointer:SetAllPoints(target) end
    pointer:SetShown(target ~= nil)
end

-- Everything that moves, on every frame: the fight itself only moves every 0.1 seconds.
local function Glide(elapsed)
    local now = game.t + (countdown and 0 or waited)
    for i = 1, #game.players do ns.GlideSimRow(hosts[i], now, elapsed) end
    local casting = game.casting
    if casting then
        local done = math.min(1, (now - casting.start) / (casting.ends - casting.start))
        frame.cast:SetValue(casting.channel and 1 - done or done)
    end
end

local function Paint()
    local simulated = {}
    for i, player in ipairs(game.players) do
        local demo = hosts[i].demo
        demo.health, demo.away, demo.deadUntil = player.hp / player.max, player.away, player.dead or nil
        PaintHots(hosts[i], player)
        ns.PaintSimRow(hosts[i])
        if player.group == game.players[2].group then simulated[#simulated + 1] = demo end
    end
    if frame.holder then
        for k, group in ipairs(frame.holder.groups) do ns.PaintSampleStrip(frame.holder.strips[k], group.players) end
    end
    ns.PaintDemoBar(frame.group, simulated, game.mana / game.maxMana,
        (game.innervated or 0) > game.t and game.innervated - game.t or nil)

    local alert = game.alert
    local active = alert and game.t - alert.t < ALERT_TIME
    frame.alert:SetText(active and alert.text or "")
    for i in ipairs(game.players) do
        rows[i].mark:SetShown(active and (alert.who == i or (not alert.who and not game.players[i].dead)) or false)
    end

    local hopeless = game.rules.hopeless
    frame.time:SetText(ns.Trial.Minutes(math.floor(hopeless and game.t or game.length - game.t)))
    local casting = game.casting
    frame.cast:SetShown(casting ~= nil)
    if casting then
        local queued = game.queue and ", next: " .. ns.Trial.SPELLS[game.queue.key].name or ""
        frame.cast.text:SetText(ns.Trial.SPELLS[casting.key].name .. queued)
    end
    for key, ready in pairs(game.cooldown) do
        local seen = frame.cooldowns[key]
        if ready > game.t and seen ~= ready then
            frame.cooldowns[key] = ready
            ns.DemoCooldown(frame.group, BAR_KEYS[key], ready - game.t)
            if key == "wild" and frame.holder then
                for _, strip in ipairs(frame.holder.strips) do strip.cooldown:SetCooldown(GetTime(), ready - game.t) end
            end
        end
    end

    if game.message then
        Say(game.message)
        game.message = nil
    end
    local key, who, reason
    if Hinting() then
        key, who, reason = ns.Trial.Advise(game)
        PointAt(not casting and key or nil, who)
        if RIGHT_SPELLS[key] then reason = "|cff60d0ffRight click:|r " .. reason end
    end
    if countdown then
        frame.hint:SetText("Get ready: " .. math.ceil(countdown) .. "\n" .. (hopeless and "Nobody can win this. Hold out as long as you can!" or WipeRule()))
    elseif message and GetTime() < messageUntil then
        frame.hint:SetText("|cffff8080" .. message .. "|r")
    else
        frame.hint:SetText(reason or "")
    end
end

-- Returns true when there was a cast to stop.
local function CancelCast()
    if not game or countdown or real and real.log or not ns.Trial.Cancel(game) then return false end
    Say("Cancelled")
    Paint()
    return true
end

-- As in the game: Escape or moving stops a cast. Without a cast, Escape closes the window as usual.
-- Never in combat: the window is closed then.
local function ListenForCancel()
    frame:EnableKeyboard(true)
    frame:SetPropagateKeyboardInput(true)
    frame:SetScript("OnKeyDown", function(self, key)
        if InCombatLockdown() then return end
        self:SetPropagateKeyboardInput(not (key == "ESCAPE" and CancelCast()))
    end)
    local listener = CreateFrame("Frame")
    listener:RegisterEvent("PLAYER_STARTED_MOVING")
    listener:SetScript("OnEvent", CancelCast)
end

local function ShowPage(page)
    frame.menu.Show(page)
    frame.card:SetShown(page == "card")
    frame.fight:SetShown(page == "fight")
    local playing = page == "fight"
    for i, row in ipairs(rows) do
        row:SetShown(playing and i <= #game.players)
        hosts[i]:SetShown(playing and i <= #game.players)
    end
    if frame.holder then frame.holder:SetShown(playing) end
    if playing then Arrange(FightSize()) else Arrange(0, WIDTH) end
    frame.group:SetShown(page == "fight")
    PointAt(nil)
end

local FinishFight, ShowCard

local function Tick(_, elapsed)
    if pause then
        pause = pause - elapsed
        Glide(elapsed)
        if pause <= 0 then
            pause = nil
            ShowCard()
        end
        return
    end
    if not game or game.over then return end
    if countdown then
        countdown = countdown - elapsed
        if countdown <= 0 then countdown = nil end
        Paint()
        Glide(elapsed)
        return
    end
    -- A freeze (loading, alt-tab) pauses the fight instead of skipping ahead.
    waited = math.min(waited + elapsed, 0.5)
    local moved = false
    while waited >= ns.Trial.STEP and not game.over do
        waited = waited - ns.Trial.STEP
        if real and real.log then ns.Trial.Follow(game, real.log) end
        ns.Trial.Step(game)
        moved = true
    end
    if game.over then
        FinishFight()
        return
    end
    if moved then Paint() end
    Glide(elapsed)
end

local function Launch(newGame, title)
    game, result = newGame, nil
    UseBoard()
    countdown, waited, message, pause = 3, 0, nil, nil
    frame.cooldowns = {}
    for _, button in ipairs(frame.group.buttons) do button.cooldown:SetCooldown(0, 0) end
    for _, strip in ipairs(frame.holder and frame.holder.strips or {}) do strip.cooldown:SetCooldown(0, 0) end
    frame.name:SetText(title .. (Hinting() and ", practice with hints" or ""))
    local replay = real and real.replay
    frame.source:SetText(replay and ((replay.partial and "Partial reconstruction" or "Reconstruction")
        .. (replay.rough and " / simulated timing" or "") .. (replay.incomplete and " / uncertain damage" or "")) or "")
    if replay and replay.window then
        frame.source:SetText(replay.rough and "Simulated timing   •   Full health and mana" or "Reconstructed damage   •   Full health and mana")
    end
    frame.toEnd:SetShown(real ~= nil and real.log ~= nil)
    ShowPage("fight")
    ns.LayoutDemoBar(frame.group, BAR_SIZE, true)
    Paint()
end

local function StartFight(forLevel, seed, long)
    level, real = forLevel, nil
    Launch(ns.Trial.New(forLevel, seed, long), ns.Trial.LEVELS[forLevel].name .. (long and ", Nature's Splendor" or ""))
end

local function StartReal(what)
    real = what
    local replay = what.replay
    Launch(ns.Replay.Start(replay), what.run and what.run.name .. " heals " .. replay.name or replay.name .. (replay.place ~= "" and ", " .. replay.place or ""))
end

-- A fight of your own: with your talent.
local function StartNew(forLevel)
    StartFight(forLevel, NewSeed(), ns.ExtraTime("rejuv") > 0)
end

-- forLevel: the fight the statistics start with.
local function OpenMenu(page, forLevel)
    if forLevel then frame.menu.pages.stats.Choose(forLevel) end
    game, result, countdown, pause, real = nil, nil, nil, nil, nil
    ShowPage(page)
end

-- An earlier try as a card again.
local function ShowPast(entry)
    local tries, best = 0, entry.total
    for _, other in ipairs(History()) do
        if other.code == entry.code then tries, best = tries + 1, math.max(best, other.total) end
    end
    level, result, real = entry.level, ns.Trial.Past(entry), nil
    frame.card.Fill(result, { name = ns.PlayerName(), best = best, tries = tries })
    ShowPage("card")
end

local function PlayCode(code)
    local forLevel, seed, long = ns.Trial.ParseCode(code)
    if forLevel then
        StartFight(forLevel, seed, long)
    else
        ns.Print("a fight code looks like this: 2-48213")
    end
end

local function CreateMenu()
    return ns.CreateTrialMenu(frame, {
        play = StartNew,
        playCode = PlayCode,
        showPast = ShowPast,
        best = Best,
        history = History,
        hints = function() return hints end,
        setHints = function(on) hints = on end,
        open = OpenMenu,
    })
end

-- Counts the try at once, so it is not lost when the window is closed before the card appears.
function FinishFight()
    result = ns.Trial.Score(game)
    result.practice = Hinting()
    local r, best = result, not real and Best(result.level) or nil
    if real then
        local before = ns.Share.MyRun(real.fight)
        best = not real.replay.window and before and before.total
        if not real.log and not r.practice then
            local code, why = ns.Replay.Verify(real.replay, game, r)
            if code then
                ns.Share.AddRun(real.fight, ns.Share.MakeRun("You", true, code, r))
            else
                r.unsaved = why
            end
        end
    end
    r.before = best
    if not real and not r.practice then
        ns.Trial.Record(History(), r, time())
        if not best or r.total > best then
            if type(ns.db.trialBest) ~= "table" then ns.db.trialBest = {} end
            ns.db.trialBest[r.level] = r.total
        end
    end
    if not r.wipe then return ShowCard() end
    Paint()
    PointAt(nil)
    frame.cast:Hide()
    frame.alert:SetText("Wipe: " .. r.fallen .. ".")
    frame.hint:SetText(WipeRule())
    pause = WIPE_PAUSE
end

function ns.PlayerName()
    local name = UnitName("player")
    if ns.issecret(name) or type(name) ~= "string" then return "Druid" end
    return name
end

function ShowCard()
    local r, run = result, real and real.run
    frame.card.Fill(r, { name = run and run.name or ns.PlayerName(), best = r.before, watched = run ~= nil, from = real and real.fight.from, replyTo = real and real.fight.replyTo })
    ShowPage("card")
end

local function CreateCard()
    return ns.CreateTrialCard(frame, {
        again = function(r)
            if real then StartReal(real) else StartFight(ns.Trial.ParseCode(r.code)) end
        end,
        back = function()
            frame:Hide()
        end,
        sendBack = function()
            local mine = ns.Share.MyRun(real.fight)
            if not mine then return end
            if real.fight.replyTo then ns.Share.Send(mine.code, real.fight.replyTo, "your best result")
            else frame.card.copyBox.Copy(mine.code) end
        end,
        new = function() StartNew(level) end,
        open = OpenMenu,
    })
end

---------------------------------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------------------------------

local function CreateWindow()
    frame = UI.Window("KeepAliveTrial", "KeepAlive Trials", WIDTH, HEIGHT)
    frame:SetFrameStrata("MEDIUM")
    frame:SetFrameLevel(50)

    local fight = CreateFrame("Frame", nil, frame)
    fight:SetAllPoints()
    frame.fight = fight
    frame.name = Text(fight, "GameFontHighlightSmall", WIDTH - 102, "LEFT")
    frame.name:SetWordWrap(false)
    frame.source = Text(fight, "GameFontNormalSmall")
    frame.source:SetPoint("BOTTOM", 0, 68)
    frame.name:SetPoint("TOPLEFT", 14, -36)
    frame.time = Text(fight, "GameFontNormalLarge")
    frame.time:SetPoint("TOPRIGHT", -16, -34)
    frame.alert = Text(fight, "GameFontNormalLarge", WIDTH - 30, "CENTER")
    frame.alert:SetPoint("TOP", 0, -58)
    frame.alert:SetTextColor(1, 0.6, 0.2)
    local legend = Text(fight, "GameFontDisableSmall", WIDTH - 40, "CENTER")
    frame.legend = legend
    legend:SetPoint("TOP", 0, -378)
    legend:SetText("Right click: Swiftmend on a HoT, small heal on Healing Touch")
    frame.cast = Meter(fight, 250, 16, 0.9, 0.7, 0.2)
    frame.cast:SetPoint("TOP", 0, -400)
    frame.cast:EnableMouse(true)
    frame.cast:SetScript("OnMouseDown", CancelCast)
    local cancel = Text(fight, "GameFontDisableSmall", WIDTH - 40, "CENTER")
    cancel:SetPoint("BOTTOM", 0, 44)
    cancel:SetText("Cancel a cast: Escape, move, or click the cast bar")
    frame.hint = Text(fight, "GameFontHighlight", WIDTH - 40, "CENTER")
    frame.hint:SetPoint("TOP", 0, -426)
    frame.giveUp = Button(fight, "Give up", 90, function()
        if real then frame:Hide() else OpenMenu("fights") end
    end)
    frame.giveUp:SetPoint("BOTTOM", 0, 12)
    -- Watching: straight to the card.
    frame.toEnd = Button(fight, "To the result", 100, function()
        if not game or not real or not real.log then return end
        countdown = nil
        while not game.over do
            ns.Trial.Follow(game, real.log)
            ns.Trial.Step(game)
        end
        FinishFight()
    end, "main")
    frame.toEnd:SetPoint("BOTTOM", 104, 12)

    frame.group = ns.CreateDemoBar(frame, function(key)
        if GROUP_KEYS[key] then
            Press(GROUP_KEYS[key])
        else
            Say("Right-click a running HoT next to a player")
        end
    end)
    frame.group:ClearAllPoints()
    frame.group:SetPoint("TOP", 0, -84)
    frame.cooldowns = {}
    boards.party = CreateBoard(false)
    hosts, rows = boards.party.hosts, boards.party.rows

    frame.pointer = CreateFrame("Frame", nil, frame)
    frame.pointer:SetFrameLevel(300)
    frame.pointer:EnableMouse(false)
    frame.pointer.shine = frame.pointer:CreateTexture(nil, "ARTWORK")
    frame.pointer.shine:SetAllPoints()
    frame.pointer.right = Text(frame.pointer, "GameFontNormalLarge")
    frame.pointer.right:SetPoint("CENTER")
    frame.pointer.right:SetText("R")
    frame.pointer:Hide()

    frame.menu, frame.card = CreateMenu(), CreateCard()
    ns.Try("cancelling a cast", ListenForCancel)
    frame:SetScript("OnUpdate", function(...) ns.Try("healer trial", Tick, ...) end)
    frame:SetScript("OnHide", function(self)
        local running = game ~= nil or countdown ~= nil
        game, countdown, pause = nil, nil, nil
        -- Still shown itself: the whole interface was hidden (ALT+Z, a cutscene). Come back to the menu.
        if self:IsShown() then
            if running then OpenMenu("fights") end
            return
        end
        local healing, options, fight = restoreHealing, restoreOptions, real and real.fight
        restoreHealing, restoreOptions, real = nil, nil, nil
        if InCombatLockdown() then return end
        if options then ns.ToggleOptions() end
        if healing then
            if fight then ns.ShowFight(fight) else ns.ToggleHealing(true) end
        end
    end)
    ns.MakeMovable(frame, { key = "trialPos", point = "CENTER", x = 0, y = 20 })
end

function ns.StopTrial()
    if frame and frame:IsShown() then
        restoreHealing, restoreOptions = nil, nil
        frame:Hide()
        ns.Print("healer trial closed: a real fight started.")
    end
end

local function GetWindow()
    if not frame then
        if not ns.Try("healer trial", CreateWindow) then return nil end
        ns.ApplySettings()
    end
    return frame
end

local function ShowTrial()
    restoreHealing = ns.HideHealing() or restoreHealing
    restoreOptions = ns.HideOptions() or restoreOptions
    frame:Show()
end

-- A real fight. run: one of fight.runs to watch, nil to heal it yourself, withHints: practice.
function ns.PlayReal(fight, withHints, run, death)
    if InCombatLockdown() then
        ns.Print("the healer trial does not open during combat, try again after the fight.")
        return
    end
    local replay, why = ns.Replay.Decode(fight.replay)
    if death and replay then
        replay = ns.Replay.Window(replay, death)
        if not replay then return ns.Print("No recorded hits in this window.") end
        withHints, run = true, nil
    end
    local what = replay and { fight = fight, replay = replay, hints = withHints or false, run = run }
    if run and what then
        local id, log = ns.Replay.DecodeRun(run.code)
        if id ~= replay.id or not ns.Replay.Result(replay, log) then
            what, why = nil, id and "this result does not fit its fight." or log
        else
            what.log = log
        end
    end
    if not what then return ns.Print(why) end
    if not GetWindow() then return end
    ShowTrial()
    StartReal(what)
end

-- With a code it starts that fight at once. With a page it opens there instead of closing the window.
function ns.OpenTrial(code, page)
    if InCombatLockdown() then
        ns.Print("the healer trial does not open during combat, try again after the fight.")
        return
    end
    local forLevel, seed, long = ns.Trial.ParseCode(code)
    if code ~= "" and not forLevel then
        ns.Print("a fight code looks like this: 2-48213")
        return
    end
    if not frame then
        if not GetWindow() then return end
    elseif frame:IsShown() and code == "" and not page then
        frame:Hide()
        return
    end
    ShowTrial()
    if forLevel then
        hints = false
        StartFight(forLevel, seed, long)
    else
        OpenMenu(page or "fights")
    end
end
