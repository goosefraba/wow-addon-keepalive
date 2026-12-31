-- KeepAlive: party healing overlay for druids on WoW Forever.
--
-- Health and auras are secret in combat, so nothing here reads or compares them:
--   * "hurt" is a step curve the client evaluates on the hidden health; the (secret) result goes
--     straight into SetAlpha / SetVertexColor.
--   * "HoT missing" is a marker that is always drawn UNDER Blizzard's own aura slot. While the HoT
--     is up, its opaque icon covers the marker; when it drops, the marker is visible again.
-- Click-to-cast uses separate protected buttons on the party frames themselves: they take the unit
-- from the frame, so a click lands on the right player even when the group is reordered in combat.

local ADDON, ns = ...

local issecret = (type(issecretvalue) == "function") and issecretvalue or function() return false end

local DEFAULTS = {
    enabled = true,
    click = true,         -- clicking a slot casts its HoT on that player
    cleanse = false,      -- optional indicators and fixed, secure dispel buttons
    recentHits = false,
    incoming = false,     -- incoming casts from other healers
    ownHots = false,
    bloomCue = false,
    swiftCue = false,
    priority = false,     -- separate movable focus panel
    priorityMark = false, -- mark focused players on their usual frames
    autoTanks = true,     -- only used when either priority feature is enabled
    priorityPos = false,
    deathReview = true,   -- local post-fight notes, never included in a share
    manaReview = true,
    anyCaster = false,    -- false: only your own HoTs count
    show_rejuv = true,
    show_regrowth = true,
    show_wild = true,
    show_touch = true,
    swift = true,         -- right-click on a HoT icon casts Swiftmend
    touchRank = 4,        -- right-click on Healing Touch casts this rank
    rejuv = 80,           -- health % below which a missing Rejuvenation is shown
    regrowth = 60,        -- same for Regrowth: lower, because it is expensive
    hurt = 80,            -- subtle frame border below this
    danger = 45,          -- strong frame border below this
    number = "healing",   -- what the HoT icon says: healing, seconds or off
    glow = true,          -- lighter stretch on the health bar: healing still to come
    glowAlpha = 45,
    splitBloom = true,   -- color the final heal separately, without changing its size
    strips = true,        -- the same as thin lines at the bottom of the frame
    barWild = true,
    barTranq = true,
    barSwift = true,
    barInnervate = true,
    barMana = true,
    barManaText = "percent",
    barManaWord = true,   -- the word "Mana" in front
    wildAt = 75,          -- a light on the group bar is lit below this health %
    tranqAt = 50,
    wildOn = "player",
    barSize = 34,
    barAlone = true,      -- show the group bar without a group too
    barPos = false,       -- false: above the party frames, otherwise { x, y }
    party = true,         -- our own player panels; false: the icons sit on the party frames you have
    partyAlone = true,
    partyWidth = 150,
    partyHeight = 38,
    partyGap = 6,         -- between two panels
    partyPad = 6,         -- inside, between the edge and what is written there
    partyName = true,
    partyRole = "icon",
    partyClass = "off",
    partyHealth = true,   -- the health in percent
    partyColor = "green", -- "green": colorHealth for everybody, the name is from before there was a choice
    partyAlpha = 90,
    partyFar = 50,        -- strength of the whole panel when the player is out of range
    farSign = true,       -- symbol next to a player who is out of range
    partyPos = false,     -- false: default place
    raidShow = "all",     -- in a raid: everybody (up to 20 players), only your own group, or nothing
    raidColumns = 2,      -- raid groups side by side
    raidWidth = 90,
    raidHeight = 30,
    raidGap = 4,
    raidSize = 20,        -- of the icons
    raidSide = "right",
    raidTouch = true,     -- an icon for Healing Touch next to each player
    raidWild = false,     -- ... and for Wild Growth
    raidHeads = true,     -- Wild Growth button above each group
    raidHealth = false,
    raidPos = false,
    receive = true,       -- fights and results other players send you
    trialPos = false,
    locked = false,       -- true: SHIFT and dragging moves nothing
    minimap = true,
    minimapAngle = 205,   -- degrees around the minimap, 0 is right
    side = "right",
    size = 24,
    ghost = 30,           -- strength of the dim icon that shows where a click casts
    far = 25,             -- strength of a missing HoT when the player is out of range
    colorMissing = { 1, 0.15, 0.15 },
    colorHurt = { 1, 0.75, 0.1 },
    colorDanger = { 1, 0.1, 0.1 },
    colorGlow = { 0.75, 1, 0.75 },
    colorHealth = { 0.2, 0.5, 0.2 },
    colorBack = { 0.08, 0.08, 0.08 },
    colorMana = { 0.2, 0.4, 0.9 },
    colorRejuv = { 0.75, 0.45, 1 },
    colorRegrowth = { 0.35, 0.9, 0.35 },
    colorWild = { 1, 0.85, 0.3 },
    barStyle = "flat",
}

local LIMITS = {
    rejuv = { 1, 100 }, regrowth = { 1, 100 }, hurt = { 1, 100 }, danger = { 1, 100 },
    wildAt = { 1, 100 }, tranqAt = { 1, 100 }, size = { 12, 60 }, barSize = { 20, 80 },
    ghost = { 5, 100 }, far = { 5, 100 }, glowAlpha = { 10, 100 }, touchRank = { 1, 10 },
    minimapAngle = { 0, 360 },
    raidColumns = { 1, 4 }, raidWidth = { 50, 200 }, raidHeight = { 16, 60 }, raidGap = { 0, 20 }, raidSize = { 12, 40 },
    partyWidth = { 70, 300 }, partyHeight = { 20, 80 }, partyGap = { 0, 40 }, partyPad = { 0, 20 }, partyAlpha = { 10, 100 }, partyFar = { 10, 100 },
}
local CHOICES = {
    side = { right = true, left = true, top = true, bottom = true, inside = true },
    raidShow = { all = true, group = true, off = true },
    raidSide = { right = true, left = true, top = true, bottom = true, inside = true },
    number = { healing = true, seconds = true, off = true },
    wildOn = { player = true, target = true },
    barManaText = { off = true, percent = true, value = true, both = true },
    partyRole = { off = true, icon = true, text = true },
    partyClass = { off = true, icon = true, text = true },
    partyColor = { green = true, class = true },
    barStyle = { flat = true, glossy = true, soft = true },
}

-- Every rank, lowest first: the player may cast a lower rank to save mana.
-- Every spell has an icon to click next to each player. Wild Growth has no red marker there: how
-- many players are hurt matters, and the lights on the group bar show that.
local HOTS = {
    { key = "rejuv", label = "Rejuvenation", icon = 136081, line = "colorRejuv",
      ids = { 774, 1058, 1430, 2090, 2091, 3627, 8910, 9839, 9840, 9841, 25299 } },
    { key = "regrowth", label = "Regrowth", icon = 136085, line = "colorRegrowth",
      ids = { 8936, 8938, 8939, 8940, 8941, 9750, 9856, 9857, 9858 } },
    { key = "wild", label = "Wild Growth", icon = 236153, line = "colorWild",
      ids = { 408120, 1238214, 1238215 } },
}
-- Healing Touch comes last and is no HoT: just an icon to click, without any of the HoT displays.
-- Left click: highest rank. Right click: the cheap rank from the settings.
local TOUCH = { key = "touch", label = "Healing Touch", icon = 136041, direct = true,
    ids = { 5185, 5186, 5187, 5188, 5189, 6778, 8903, 9758, 9888, 9889, 25297 } }
local SPELLS = { HOTS[1], HOTS[2], HOTS[3], TOUCH }
-- Has no icon of its own next to the players: it needs your HoT there, so it sits on the HoT icons.
local SWIFTMEND = { key = "danger", label = "Swiftmend", icon = 134914, ids = { 18562 } }

local PARTY = { "player", "party1", "party2", "party3", "party4" }
local RAID = {}
for i = 1, 20 do RAID[i] = "raid" .. i end
local UNITS = PARTY -- whom the overlay shows now: SyncMode() changes it, out of combat only

-- Health at or just above zero is dead (or a ghost on 1 HP): no marker.
local DEAD_EDGE = 0.002
local GAP = 2
ns.GAP = GAP
local BORDER = 2
local LINE_HEIGHT = 3
local SCAN_INTERVAL = 0.3

local db
local hosts = {}        -- unit -> host
local testHosts         -- hosts of the sample on screen, or nil
local simHosts = {}     -- all hosts on stand-in frames: test fight and healer trial
local testFrame         -- the sample on screen: the party or the raid
local testRow           -- the stand-in frame that uses your real spells
local clickSets = {}    -- party button (or testRow) -> its protected click buttons
local layoutDirty = false
local plansDirty = false
local textMode            -- the "number" setting the aura buttons were last given
local started = false
local errors = {}       -- label -> first error text
local curves = {}

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff7fd47fKeepAlive|r: " .. tostring(msg))
end

-- Runs a client call; a failure is kept for /keepalive status and printed once, so a refused call
-- never turns into an error on every health update.
local function Try(label, fn, ...)
    local ok, a, b = pcall(fn, ...)
    if ok then return true, a, b end
    if not errors[label] then
        errors[label] = tostring(a)
        Print("|cffff6060" .. label .. " failed|r: " .. errors[label])
    end
    return false
end

ns.Try, ns.issecret, ns.Print = Try, issecret, Print
ns.SPELLS, ns.HOTS, ns.PARTY, ns.LIMITS, ns.curves = SPELLS, HOTS, PARTY, LIMITS, curves
ns.SWIFTMEND = SWIFTMEND

---------------------------------------------------------------------------------------------------
-- Curves
---------------------------------------------------------------------------------------------------

-- A step curve point rules from its own x upwards, until the next point.
local function BuildCurves()
    for _, key in ipairs({ "rejuv", "regrowth", "wildAt", "tranqAt", "danger" }) do
        local curve = curves[key] or C_CurveUtil.CreateCurve()
        curve:ClearPoints()
        curve:SetType(Enum.LuaCurveType.Step)
        curve:AddPoint(0, 0)
        curve:AddPoint(DEAD_EDGE, 1)
        curve:AddPoint(db[key] / 100, 0)
        curves[key] = curve
    end

    local border = curves.border or C_CurveUtil.CreateColorCurve()
    border:ClearPoints()
    border:SetType(Enum.LuaCurveType.Step)
    local hurt, danger = db.hurt / 100, db.danger / 100
    local h, d = db.colorHurt, db.colorDanger
    border:AddPoint(0, CreateColor(d[1], d[2], d[3], 0))
    border:AddPoint(DEAD_EDGE, CreateColor(d[1], d[2], d[3], 1))
    if hurt > danger then
        border:AddPoint(danger, CreateColor(h[1], h[2], h[3], 0.45))
        border:AddPoint(hurt, CreateColor(h[1], h[2], h[3], 0))
    else
        border:AddPoint(danger, CreateColor(d[1], d[2], d[3], 0))
    end
    curves.border = border
end

---------------------------------------------------------------------------------------------------
-- Hosts: one overlay per unit token
---------------------------------------------------------------------------------------------------

local function Filter()
    return db.anyCaster and "HELPFUL" or "HELPFUL|PLAYER"
end

local function IDMap(ids)
    local map = {}
    for _, id in ipairs(ids) do map[id] = true end
    return map
end

-- Returns false only when the client clearly says no rank is known.
local function Knows(spell)
    local isKnown = C_SpellBook and C_SpellBook.IsSpellKnown
    if not isKnown then return true end
    for _, id in ipairs(spell.ids) do
        local ok, known = pcall(isKnown, id)
        if not ok or issecret(known) or known then return true end
    end
    return false
end

-- Index of the highest rank you know, or nil.
local function HighestRank(spell)
    local isKnown = C_SpellBook and C_SpellBook.IsSpellKnown
    if not isKnown then return nil end
    for rank = #spell.ids, 1, -1 do
        local ok, known = pcall(isKnown, spell.ids[rank])
        if ok and not issecret(known) and known then return rank end
    end
end

-- A raid has less room: Healing Touch and Wild Growth have switches of their own there.
local RAID_SWITCHES = { touch = "raidTouch", wild = "raidWild" }

local function Wanted(spell, raid)
    return db[raid and RAID_SWITCHES[spell.key] or "show_" .. spell.key]
end

local function Active(spell, raid)
    if raid == "priority" then return (not spell.direct or db.click) and Knows(spell) end
    if spell.direct and not db.click then return false end -- it only exists to be clicked
    return Wanted(spell, raid) and Knows(spell)
end

-- How many icons a player in a raid has. Simulated players also have those you have not learned.
-- everything: a raid in the trial. Wild Growth is on the strips there, the others are always needed.
local function Simulated(spell, raid, everything)
    return everything and not (raid and spell.key == "wild") or Wanted(spell, raid)
end

function ns.RaidIcons(simulated, everything)
    local count = 0
    for _, spell in ipairs(SPELLS) do
        if simulated and Simulated(spell, true, everything) or Active(spell, true) then count = count + 1 end
    end
    return count + (everything and 0 or #ns.Tools.Cleanses(simulated))
end

-- Which side of a player the icons are on, and how large they are.
local function Side(raid)
    if raid == "priority" then return "right", 34 end
    if raid then
        local size = db.raidSize
        if db.raidSide == "inside" and db.cleanse then
            -- All secure hit areas stay inside their own raid column.
            size = math.min(size, math.floor(db.raidWidth / math.max(1, ns.RaidIcons(true))) - GAP)
        end
        return db.raidSide, size
    end
    return db.side, db.size
end

-- What a right click on this spell's icon casts: a spell name or ID and its label, or nil.
local function RightClick(spell)
    if spell.dispel then return nil end
    if spell.direct then
        local highest = HighestRank(spell)
        if not highest or highest < 2 then return nil end
        local rank = math.min(db.touchRank, highest - 1)
        return spell.ids[rank], spell.label .. " (rank " .. rank .. ")"
    elseif spell.key ~= "wild" and db.swift and HighestRank(SWIFTMEND) then
        return SWIFTMEND.ids[1], SWIFTMEND.label
    end
end

ns.Knows, ns.HighestRank = Knows, HighestRank

local function AddHighlight(button)
    local light = button:CreateTexture(nil, "HIGHLIGHT")
    light:SetAllPoints()
    light:SetColorTexture(1, 1, 1, 0.35)
end

ns.AddHighlight = AddHighlight

local function BuildHotIcon(frame)
    local back = frame:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0, 0, 0, 1)

    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local cooldown = CreateFrame("Cooldown", nil, frame, "CooldownFrameTemplate")
    cooldown:SetAllPoints(icon)
    cooldown:EnableMouse(false)
    cooldown:SetReverse(true)
    cooldown:SetDrawEdge(false)
    cooldown:SetDrawBling(false)
    cooldown:SetHideCountdownNumbers(true)

    local textHolder = CreateFrame("Frame", nil, frame)
    textHolder:SetAllPoints()
    textHolder:SetFrameLevel(cooldown:GetFrameLevel() + 2)
    local text = textHolder:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    text:SetPoint("CENTER")
    return icon, cooldown, text
end

-- Live lines use estimated HP directly. Only the simple timer needs a
-- ruler whose length represents the full spell. Test rows use fractions.
local function CreateLine(parent, slot, anchor)
    local line = CreateFrame("StatusBar", nil, parent)
    line:SetAllPoints(anchor or slot.sizer)
    line:EnableMouse(false)
    line:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    line:SetStatusBarColor(unpack(db[slot.spell.line]))
    return line
end

-- Runs once per aura button, inside Blizzard's creation callback: the only moment the button may
-- be touched while auras are restricted. Scripts must not be set on it.
local function BuildAuraButton(button, slot)
    button:SetAllPoints(slot.container)
    button:EnableMouse(false)
    local icon, cooldown, text = BuildHotIcon(button)
    button:SetIcon(icon)
    button:SetDurationCooldown(cooldown)
    slot.button, slot.text = button, text
    if slot.priority or not Try("healing numbers", function() button:SetDurationText(text, ns.TextOptions(slot.spell)) end) then
        button:SetDurationText(text)
    end
    Try("healing lines", function()
        -- A native time bar remains available if a client cannot supply a duration for curves.
        slot.timer = CreateLine(button, slot, slot.ruler:GetStatusBarTexture())
        button:SetDurationBar(slot.timer, { direction = Enum.StatusBarTimerDirection.RemainingTime })
        ns.BindClock(slot)
    end)
end

local function CreateAuraContainer(host, slot, spell)
    local container = CreateFrame("AuraContainer", nil, slot, "CustomAuraContainerTemplate")
    slot.container = container
    container:SetAllPoints(slot)
    container:SetFrameLevel(slot:GetFrameLevel() + 10)
    container:EnableMouse(false)
    container:AddAuraSlot("hot", Filter(), {
        candidateFilters = { includeSpellIDs = IDMap(spell.ids) },
        initializeFrame = function(button) Try("aura button", BuildAuraButton, button, slot) end,
    })
    container:SetUnit(host.unit)
end

-- Demo players have no auras: a plain frame plays the HoT and a plain button takes the click.
local function CreateDemoHot(host, slot, spell, texture)
    if not spell.direct then
        local hot = CreateFrame("Frame", nil, slot)
        hot:SetAllPoints(slot)
        hot:SetFrameLevel(slot:GetFrameLevel() + 10)
        hot.icon, hot.cooldown, hot.text = BuildHotIcon(hot)
        hot.icon:SetTexture(texture)
        hot.line = CreateLine(hot, slot)
        slot.line = hot.line
        hot.line:SetMinMaxValues(0, 1)
        hot:Hide()
        slot.hot = hot
    end

    local button = CreateFrame("Button", nil, slot)
    button:SetAllPoints(slot)
    button:SetFrameLevel(slot:GetFrameLevel() + 30)
    AddHighlight(button)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetScript("OnClick", function(_, mouse) host.demo.onClick(host, spell, mouse == "RightButton") end)
    slot.demoButton = button
end

local function CreateMarker(slot, texture)
    -- Always there when clicking is on: health is secret, so a click target that only exists while
    -- the player is hurt is impossible, and an invisible one would be a trap.
    slot.ghost = slot:CreateTexture(nil, "BACKGROUND")
    slot.ghost:SetAllPoints()
    slot.ghost:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    slot.ghost:SetTexture(texture)
    slot.ghost:SetDesaturated(true)

    -- range alpha > health alpha > textures, so the two secret alphas multiply. The HoT icon is
    -- outside this chain: if it faded, the marker underneath would shine through.
    slot.range = CreateFrame("Frame", nil, slot)
    slot.range:SetAllPoints()
    slot.missing = CreateFrame("Frame", nil, slot.range)
    slot.missing:SetAllPoints()
    slot.missing:SetAlpha(0)

    slot.edge = slot.missing:CreateTexture(nil, "BACKGROUND")
    slot.edge:SetAllPoints()
    local icon = slot.missing:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", BORDER, -BORDER)
    icon:SetPoint("BOTTOMRIGHT", -BORDER, BORDER)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetTexture(texture)
    icon:SetDesaturated(true)
    icon:SetVertexColor(0.75, 0.6, 0.6)
end

local function CreateSlot(host, spell, index)
    local slot = CreateFrame("Frame", nil, host)
    slot.spell, slot.priority = spell, host.raid == "priority"
    local texture = C_Spell.GetSpellTexture(spell.ids[1]) or spell.icon

    local y = BORDER + (index - 1) * (LINE_HEIGHT + 1)
    if host.unit and not spell.direct then
        slot.ruler = ns.CreateHealRuler(host)
        slot.ruler:SetPoint("BOTTOMLEFT", BORDER, y)
        slot.ruler:SetPoint("BOTTOMRIGHT", -BORDER, y)
        slot.ruler:SetHeight(LINE_HEIGHT)
        slot.line = CreateLine(slot, slot, slot.ruler)
        slot.line:SetMinMaxValues(0, 1)
        slot.line:SetValue(0)
    elseif not host.unit then
        slot.sizer = CreateFrame("Frame", nil, host)
        slot.sizer:SetPoint("BOTTOMLEFT", BORDER, y)
        slot.sizer:SetSize(1, LINE_HEIGHT)
    end
    CreateMarker(slot, texture)

    if host.unit then
        if not spell.direct then CreateAuraContainer(host, slot, spell) end
    else
        CreateDemoHot(host, slot, spell, texture)
    end
    return slot
end

local function CreateBorder(host)
    local frame = CreateFrame("Frame", nil, host)
    frame:SetAllPoints()
    local parts = {}
    for i = 1, 4 do
        parts[i] = frame:CreateTexture(nil, "OVERLAY")
        parts[i]:SetColorTexture(1, 1, 1, 1)
        parts[i]:SetVertexColor(1, 1, 1, 0)
    end
    parts[1]:SetPoint("TOPLEFT"); parts[1]:SetPoint("TOPRIGHT"); parts[1]:SetHeight(BORDER)
    parts[2]:SetPoint("BOTTOMLEFT"); parts[2]:SetPoint("BOTTOMRIGHT"); parts[2]:SetHeight(BORDER)
    parts[3]:SetPoint("TOPLEFT", 0, -BORDER); parts[3]:SetPoint("BOTTOMLEFT", 0, BORDER); parts[3]:SetWidth(BORDER)
    parts[4]:SetPoint("TOPRIGHT", 0, -BORDER); parts[4]:SetPoint("BOTTOMRIGHT", 0, BORDER); parts[4]:SetWidth(BORDER)
    frame.parts = parts
    return frame
end

-- demo is only set in test mode: demo.health (0..1) replaces the unit's real health. A host without
-- a unit is a demo player whose HoTs are simulated too.
-- "Come closer": on the overlay, not on the panel, so it stays bright when the panel fades.
local FAR_ICON = "Interface\\Icons\\Ability_Rogue_Sprint"

local function CreateSign(host)
    local sign = CreateFrame("Frame", nil, host)
    sign:SetAlpha(0)
    local edge = sign:CreateTexture(nil, "BACKGROUND")
    edge:SetAllPoints()
    edge:SetColorTexture(1, 0.6, 0.1, 1)
    local icon = sign:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetTexture(FAR_ICON)
    return sign
end

local function CreateHost(unit, parent, demo, raid)
    local host = CreateFrame("Frame", nil, parent)
    host:Hide()
    host:SetFrameStrata("MEDIUM")
    host:SetFrameLevel(100)
    host.unit = unit
    host.demo = demo
    host.raid = raid or false
    host.border = CreateBorder(host)
    host.sign = CreateSign(host)
    host.slots = {}
    for i, spell in ipairs(SPELLS) do
        local ok, slot = Try(spell.label .. " slot", CreateSlot, host, spell, i)
        if ok then host.slots[i] = slot end
    end
    Try("healing on the health bar", ns.CreateGlow, host, Filter())
    return host
end

local POINTS = {
    --          slot point,     host point,    x step, y step, x0, y0
    right  = { "LEFT",        "RIGHT",        1,  0,  GAP, 0 },
    left   = { "RIGHT",       "LEFT",        -1,  0, -GAP, 0 },
    top    = { "BOTTOMLEFT",  "TOPLEFT",      1,  0,  0, GAP },
    bottom = { "TOPLEFT",     "BOTTOMLEFT",   1,  0,  0, -GAP },
    inside = { "BOTTOMRIGHT", "BOTTOMRIGHT", -1,  0, -GAP, GAP },
}

-- n: how many slots are already placed. Overlay slots and click buttons share this, so they line up.
local function PlaceSlot(frame, anchor, n, raid)
    local side, size = Side(raid)
    local p = POINTS[side] or POINTS.right
    local step = n * (size + GAP)
    frame:SetSize(size, size)
    frame:ClearAllPoints()
    frame:SetPoint(p[1], anchor, p[2], p[5] + p[3] * step, p[6] + p[4] * step)
end

-- "1.2k" has to fit on a small icon.
local NUMBER_FITS = 24

local function FitNumber(slot, raid)
    local text = slot.hot and slot.hot.text or slot.text
    if not text then return end
    local _, size = Side(raid)
    -- Part of an aura button: if the game refuses, the number only stays larger.
    pcall(text.SetTextScale, text, math.min(1, size / NUMBER_FITS) * (raid and 0.85 or 1))
end

local function LayoutHost(host)
    -- On the side where no spell icons are.
    local side, size = Side(host.raid)
    local left = side ~= "left"
    size = math.max(12, size - 2)
    host.sign:SetSize(size, size)
    host.sign:ClearAllPoints()
    if host.raid then -- no room between the columns of a raid: it covers the edge of the panel
        host.sign:SetPoint(left and "LEFT" or "RIGHT", left and BORDER or -BORDER, 0)
    else
        host.sign:SetPoint(left and "RIGHT" or "LEFT", host, left and "LEFT" or "RIGHT", left and -GAP - 1 or GAP + 1, 0)
    end
    local shown = 0
    for i = 1, #SPELLS do
        local slot = host.slots[i]
        if slot then
            -- The test fight also shows spells you have not learned.
            local simulated = host.demo and host.demo.hots
            -- The healer trial needs every spell, whatever the settings say.
            local everything = host.demo and host.demo.everything
            local click = everything or db.click
            if simulated and Simulated(slot.spell, host.raid, everything) or Active(slot.spell, host.raid) then
                PlaceSlot(slot, host, shown, host.raid)
                FitNumber(slot, host.raid)
                slot.ghost:SetShown(click or host.raid == "priority")
                if slot.demoButton then slot.demoButton:SetShown(click) end
                slot:Show()
                shown = shown + 1
            else
                slot:Hide()
            end
        end
    end
    Try("healing tools", ns.Tools.Layout, host, shown, PlaceSlot)
end

local function PaintLook(host)
    local c = db.colorMissing
    local touchable = not InCombatLockdown() -- native fallback timers belong to aura buttons
    if host.demo and host.demo.everything and not host.raid then ns.PaintFill(host.demo.bar, unpack(db.colorHealth)) end
    for i = 1, #SPELLS do
        local slot = host.slots[i]
        if slot then
            slot.edge:SetColorTexture(c[1], c[2], c[3], 1)
            slot.ghost:SetAlpha(db.ghost / 100)
            if touchable and slot.line then
                local l = db[slot.spell.line]
                Try("healing lines", slot.line.SetStatusBarColor, slot.line, l[1], l[2], l[3])
                if slot.timer then Try("healing lines", slot.timer.SetStatusBarColor, slot.timer, l[1], l[2], l[3]) end
            end
        end
    end
end

-- A full line means the HoT would heal the player's whole health bar.
local function SizeLines(host)
    if host.unit then
        local maximum = UnitHealthMax(host.unit)
        local valid = issecret(maximum) or type(maximum) == "number" and maximum > 0
        for i = 1, #HOTS do
            local slot = host.slots[i]
            if slot and slot.ruler then
                local plan = db.strips and valid and ns.Plan(slot.spell.key)
                slot.lineReady = not not plan
                if plan then
                    slot.line:SetMinMaxValues(0, maximum)
                    ns.SetHealRuler(slot.ruler, maximum, slot.simple and plan.full or 0)
                else
                    slot.ruler:SetValue(0)
                    slot.line:SetValue(0)
                end
            end
        end
        return
    end
    for i = 1, #HOTS do
        local slot = host.slots[i]
        if slot then
            local share = host.demo.share[slot.spell.key] or 0
            local length = db.strips and (host.demo.width - 2 * BORDER) * math.min(1, share) or 0
            slot.sizer:SetSize(math.max(0.01, length), length > 0 and LINE_HEIGHT or 0.01)
        end
    end
end

local function Evaluate(host, curve)
    if host.demo then return curve:Evaluate(host.demo.health) end
    return UnitHealthPercent(host.unit, true, curve)
end

-- The results may be secret: they are handed on untouched, never tested or compared.
local function PaintHealth(host)
    for i = 1, #SPELLS do
        local slot = host.slots[i]
        if slot and curves[slot.spell.key] then slot.missing:SetAlpha(Evaluate(host, curves[slot.spell.key])) end
    end
    local r, g, b, a = Evaluate(host, curves.border):GetRGBA()
    for _, part in ipairs(host.border.parts) do part:SetVertexColor(r, g, b, a) end
end

-- Whether somebody is in range is always secret: the client picks the strength.
local function PaintRange(host)
    host.sign:SetShown(db.farSign)
    if host.demo then
        host.sign:SetAlpha(host.demo.away and not host.demo.deadUntil and 1 or 0)
    elseif not ns.IsMe(host.unit) then
        host.sign:SetAlphaFromBoolean((UnitInRange(host.unit)), 0, 1)
    end
    for i = 1, #SPELLS do
        local slot = host.slots[i]
        if slot and slot.range then
            if host.demo then
                slot.range:SetAlpha(host.demo.away and db.far / 100 or 1)
            elseif ns.IsMe(host.unit) then
                slot.range:SetAlpha(1)
            else
                slot.range:SetAlphaFromBoolean((UnitInRange(host.unit)), 1, db.far / 100)
            end
        end
    end
end

local function RefreshAuras(host)
    for i = 1, #SPELLS do
        local slot = host.slots[i]
        if slot and slot.container then slot.container:UpdateAllAuras() end
    end
    if host.glow then
        for _, part in ipairs(host.glow.parts) do
            if part.source then part.source:UpdateAllAuras() end
        end
    end
    ns.Tools.Refresh(host)
end

---------------------------------------------------------------------------------------------------
-- Finding the party frames to draw on
---------------------------------------------------------------------------------------------------

local function UnitOf(button)
    local unit = button.GetAttribute and button:GetAttribute("unit")
    if issecret(unit) or type(unit) ~= "string" then unit = button.unit end
    if issecret(unit) or type(unit) ~= "string" then return nil end
    return unit
end

local OWN, ELLESMERE, COMPACT, CLASSIC = 1, 2, 3, 4

-- Returns the party buttons that exist and, at the same index, which addon/style each belongs to.
local function Candidates()
    local list, family = {}, {}
    local function Add(button, kind)
        if button then
            list[#list + 1] = button
            family[#list] = kind
        end
    end
    local own = ns.PartyPanels()
    if own then -- only these: while they are hidden the icons do not jump to other frames
        for _, button in ipairs(own) do Add(button, OWN) end
        return list, family
    end
    Add(_G.ERFPartySelfButton, ELLESMERE)
    for i = 1, 5 do Add(_G["ERFPartyHeaderUnitButton" .. i], ELLESMERE) end
    for i = 1, 5 do Add(_G["CompactPartyFrameMember" .. i], COMPACT) end
    for i = 1, 4 do Add(PartyFrame and PartyFrame["MemberFrame" .. i], CLASSIC) end
    if ns.RaidMode() then
        for group = 1, 8 do
            for i = 1, 5 do Add(_G["CompactRaidGroup" .. group .. "Member" .. i], COMPACT) end
        end
        for i = 1, #RAID do Add(_G["CompactRaidFrame" .. i], COMPACT) end
    end
    return list, family
end

-- First visible frame per unit: our own panels, or EllesmereUI's, then Blizzard's.
local function FindButtons()
    local found = {}
    for _, button in ipairs((Candidates())) do
        if button:IsVisible() then
            local unit = UnitOf(button)
            if unit and not found[unit] then found[unit] = button end
        end
    end
    return found
end

local function Eligible(unit)
    return UnitExists(unit) and UnitIsConnected(unit) and not UnitIsDeadOrGhost(unit)
end

local healthBars = setmetatable({}, { __mode = "k" })

-- The health bar inside a party button.
local function HealthBarOf(button)
    if healthBars[button] then return healthBars[button] end
    local bar = button.healthBar or (button.HealthBarContainer and button.HealthBarContainer.HealthBar)
    if not bar then
        local first
        for _, child in ipairs({ button:GetChildren() }) do
            pcall(function()
                bar = bar or child._euiHealth -- EllesmereUI's own pointer to its health bar
                if not first and child:GetObjectType() == "StatusBar" then first = child end
            end)
        end
        bar = bar or first
    end
    healthBars[button] = bar
    return bar
end

local function AttachHost(host, button)
    host:ClearAllPoints()
    host:SetAllPoints(button)
    SizeLines(host)
    local health = HealthBarOf(button)
    Try("healing on the health bar", ns.AttachGlow, host, health)
    host.health = health
    Try("incoming healing", ns.Tools.Predict, host)
end

ns.FindButtons, ns.Eligible = FindButtons, Eligible

---------------------------------------------------------------------------------------------------
-- Click to cast: protected buttons. They can only be created, moved, shown or hidden out of combat.
---------------------------------------------------------------------------------------------------

local function SpellName(spell)
    local name = C_Spell.GetSpellName(spell.ids[1])
    if issecret(name) or type(name) ~= "string" then return nil end
    return name
end

ns.SpellName = SpellName

-- Out of combat only: during a fight a tooltip is in the way.
local function ShowClickTip(button)
    if InCombatLockdown() then return end
    local _, right = RightClick(button.spell)
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:SetText(button.spell.label, 1, 1, 1)
    if right then GameTooltip:AddLine("Right click: " .. right) end
    GameTooltip:Show()
end

-- unit is only given for the test row; on a party frame the button asks its parent for the unit.
local function CreateClickButton(parent, unit, spell)
    -- Created without a parent first: the gamepad UI hooks CreateFrame and would touch the parent.
    local button = CreateFrame("Button", nil, nil, "SecureActionButtonTemplate")
    button.spell = spell
    button:Hide()
    button:SetParent(parent)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(130)
    button:RegisterForClicks("LeftButtonDown", "LeftButtonUp", "RightButtonDown", "RightButtonUp")
    button:SetAttribute("useOnKeyDown", false)
    button:SetAttribute("type", "spell")
    if unit then
        button:SetAttribute("unit", unit)
    else
        button:SetAttribute("useparent-unit", true)
    end
    AddHighlight(button)
    button:SetScript("OnEnter", ShowClickTip)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:SetScript("PreClick", function(_, mouse)
        if mouse == "LeftButton" then ns.Count.Clicked(unit or UnitOf(parent), spell.key) end
    end)
    return button
end

-- Without a spell for it, a right click still reaches the party frame and opens its menu.
local function SetRightClick(button, spell)
    button:SetAttribute("type2", spell and "spell" or "")
    button:SetAttribute("spell2", spell or "")
    if spell then
        Try("click pass-through", button.SetPassThroughButtons, button, "MiddleButton")
    else
        Try("click pass-through", button.SetPassThroughButtons, button, "RightButton", "MiddleButton")
    end
end

-- The party frame can be scaled, the overlay is not: undo the difference so both line up.
local function ScaleFor(parent)
    local own, base = parent:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if issecret(own) or issecret(base) or not (own > 0 and base > 0) then return 1 end
    return base / own
end

-- What the set should look like; a set is only touched when this changes.
local function ClickSignature(scale, raid)
    local side, size = Side(raid)
    local parts = { side, size, ("%.3f"):format(scale) }
    for i = 1, #SPELLS do
        parts[#parts + 1] = Active(SPELLS[i], raid) and SpellName(SPELLS[i]) or "-"
        parts[#parts + 1] = tostring(RightClick(SPELLS[i]) or "-")
    end
    for _, spell in ipairs(ns.Tools.Cleanses()) do parts[#parts + 1] = spell.ids[1] end
    return table.concat(parts, ";")
end

local function ApplyClickSet(set, parent, scale, raid)
    local shown = 0
    for i = 1, #SPELLS do
        local button, name = set[i], SpellName(SPELLS[i])
        if Active(SPELLS[i], raid) then
            button:SetScale(scale)
            PlaceSlot(button, parent, shown, raid)
            shown = shown + 1
            -- By name, so the client picks the highest rank you know.
            button:SetAttribute("spell", name)
            SetRightClick(button, (RightClick(SPELLS[i])))
            button:SetShown(name ~= nil)
        else
            button:Hide()
        end
    end
    -- Fixed spell per button. The aura may light up in combat, its binding never changes.
    for _, button in pairs(set.cures or {}) do button:Hide() end
    set.cures = set.cures or {}
    for _, spell in ipairs(ns.Tools.Cleanses()) do
        local key = spell.key
        local button = set.cures[key] or CreateClickButton(parent, set.unit, spell)
        set.cures[key] = button
        button.spell = spell
        button:SetScale(scale)
        PlaceSlot(button, parent, shown, raid)
        shown = shown + 1
        button:SetAttribute("spell", spell.ids[1])
        SetRightClick(button, nil)
        button:Show()
    end
end

local function SyncClickSet(parent, want, unit, priority)
    local set = clickSets[parent]
    if not want then
        if set and set.signature ~= "off" then
            set.signature = "off"
            for i = 1, #SPELLS do set[i]:Hide() end
            for _, button in pairs(set.cures or {}) do button:Hide() end
        end
        return
    end
    if not set then
        set = { unit = unit }
        for i = 1, #SPELLS do set[i] = CreateClickButton(parent, unit, SPELLS[i]) end
        clickSets[parent] = set
    end
    local scale = ScaleFor(parent)
    local raid = priority and "priority" or not unit and ns.RaidMode()
    local signature = ClickSignature(scale, raid)
    if set.signature ~= signature then
        set.signature = signature
        ApplyClickSet(set, parent, scale, raid)
    end
end

-- Every button of the party frame style in use gets its set, also the ones still hidden, so a
-- player who joins during a fight is clickable at once.
local function SyncClicks()
    if InCombatLockdown() then return end
    local list, family = Candidates()
    local active
    for i, button in ipairs(list) do
        if button:IsVisible() and (not active or family[i] < active) then active = family[i] end
    end
    if not active and (family[1] == OWN or family[1] == ELLESMERE) then active = family[1] end
    local want, wanted = db.enabled and db.click and not ns.Hidden(), {}
    for i, button in ipairs(list) do
        if want and family[i] == active then wanted[button] = true end
    end
    local focus = ns.Priority.Panels()
    for _, panel in ipairs(focus) do if want then wanted[panel] = true end end
    for parent in pairs(clickSets) do -- also those on party frames no longer in use
        if parent ~= testRow and not wanted[parent] then SyncClickSet(parent, false) end
    end
    for _, button in ipairs(list) do
        if wanted[button] then SyncClickSet(button, true) end
    end
    for _, panel in ipairs(focus) do if wanted[panel] then SyncClickSet(panel, true, nil, true) end end
    if testRow then SyncClickSet(testRow, db.click and testRow:IsVisible(), "player") end
end

local UpdateDemoTimes -- further down, with the sample party

-- The lengths that depend on how much a HoT heals.
local function FitHealing(host)
    Try("healing lines", SizeLines, host)
    Try("healing on the health bar", ns.UpdateGlow, host)
    Try("healing on the health bar", ns.ColorGlow, host)
end
ns.FitHealing = FitHealing

-- New stats, talents, ranks or number setting: hand the client new texts and line lengths. Aura
-- buttons are only touched out of combat.
local function RefreshPlans()
    plansDirty = InCombatLockdown()
    if plansDirty then return end
    local changed = ns.UpdatePlans()
    if changed then
        ns.Priority.Dirty()
        for _, host in pairs(hosts) do Try("healing tools", ns.Tools.UpdateCues, host) end
    end
    if changed or textMode ~= db.number then
        textMode = db.number
        local function Apply(host)
            for i = 1, #SPELLS do
                local slot = host.slots[i]
                if slot and slot.button and slot.text then slot.button:SetDurationText(slot.text, ns.TextOptions(slot.spell)) end
            end
        end
        -- A refusal (auras can be restricted outside combat too) is tried again at the next change.
        for _, host in pairs(hosts) do
            if not Try("healing numbers", Apply, host) then textMode = nil end
        end
        for _, host in ipairs(simHosts) do
            if not Try("healing numbers", Apply, host) then textMode = nil end
        end
    end
    UpdateDemoTimes()
    for _, host in pairs(hosts) do FitHealing(host) end
    for _, host in ipairs(simHosts) do FitHealing(host) end
end

-- In a raid everybody has a "raid" token, you too. Which one is yours may be hidden during a fight.
local myRaidUnit

local function FindMe()
    local index = IsInRaid() and UnitInRaid("player")
    if issecret(index) then return end
    myRaidUnit = type(index) == "number" and "raid" .. index or nil
end

function ns.IsMe(unit) return unit == "player" or unit == myRaidUnit end
function ns.MyRaidUnit() return myRaidUnit end
function ns.RaidMode() return UNITS == RAID end
-- In a raid and told to stay out of it.
function ns.Hidden() return IsInRaid() and db.raidShow == "off" end

local AddHost -- further down, with the events
local tooMany = false

-- Whom to show: your party, or a raid of up to 20. In a larger raid your own group: "party1" to "party4" are its
-- members there. Protected panels hang on this, so it never changes during a fight.
local function SyncMode()
    FindMe()
    if InCombatLockdown() then return end
    local all = IsInRaid() and db.raidShow == "all"
    local fits = all and GetNumGroupMembers() <= #RAID
    if all and not fits and db.enabled and not tooMany then
        Print(("this raid has more than %d players: you see your own group."):format(#RAID))
    end
    tooMany = all and not fits
    local units = fits and RAID or PARTY
    if units == UNITS then return end
    for _, unit in ipairs(units) do if not hosts[unit] then AddHost(unit) end end
    UNITS = units
end

local function Place()
    Try("raid", SyncMode)
    Try("player panels", ns.SyncParty)
    Try("raid panels", ns.SyncRaid)
    Try("raid panels", ns.TickRaid)
    Try("player panels", ns.TickParty)
    Try("priority panel", ns.Priority.Sync)
    local found, raid = (db.enabled and not ns.Hidden()) and FindButtons() or {}, ns.RaidMode()
    for unit, host in pairs(hosts) do
        local button = host.raid == raid and found[unit]
        if button and Eligible(unit) then
            if host.button ~= button then
                host.button = button
                Try("placement", AttachHost, host, button)
            end
            if not host:IsShown() then
                host:Show()
                Try("health display", PaintHealth, host)
                Try("incoming healing", ns.Tools.Predict, host)
            end
            Try("range display", PaintRange, host)
            ns.Tools.Tick(host)
            Try("healing on the health bar", ns.UpdateGlow, host)
        elseif host:IsShown() then
            host:Hide()
        end
    end
    Try("click buttons", SyncClicks)
    Try("group bar", ns.SyncBar)
    Try("moving panels", ns.SyncMoves)
    Try("group bar lights", ns.PaintBar)
    Try("cast statistics", ns.Count.Sweep)
    Try("recording the fight", ns.Record.Tick)
    Try("fight review", ns.Review.Sample)
    if plansDirty and not InCombatLockdown() then RefreshPlans() end
end

-- auras: ask the client for the HoTs again too.
local function RefreshAll(auras)
    if auras then ns.Priority.Dirty() end
    Place()
    for _, host in pairs(hosts) do
        if host:IsShown() then
            Try("health display", PaintHealth, host)
            if auras then
                Try("aura refresh", RefreshAuras, host)
                Try("healing on the health bar", ns.UpdateGlow, host, true)
            end
            Try("healing lines", SizeLines, host)
        end
    end
end

-- Never in combat: the click buttons could not follow, and a click would cast the wrong HoT.
local function LayoutAll()
    layoutDirty = InCombatLockdown()
    if layoutDirty then return end
    ns.Tools.Spells()
    ns.Priority.Dirty()
    for _, host in pairs(hosts) do LayoutHost(host) end
    for _, host in ipairs(simHosts) do LayoutHost(host) end
end

local LayoutSample -- further down, with the sample party

-- value: of the setting that changed, if it was only one. Numbers and colors change nothing about which HoTs
-- are shown, and while a slider is dragged this runs many times.
local function ApplySettings(value)
    BuildCurves()
    LayoutAll()
    if testFrame and not InCombatLockdown() then Try("edit mode", LayoutSample) end
    for _, host in pairs(hosts) do PaintLook(host) end
    for _, host in ipairs(simHosts) do
        PaintLook(host)
        Try("test display", PaintHealth, host)
    end
    RefreshPlans()
    RefreshAll(type(value) ~= "number" and type(value) ~= "table")
    Try("player panels", ns.PaintParty)
    -- Another bar style may bring a new fill for the stretch to start at.
    for _, host in pairs(hosts) do Try("healing on the health bar", ns.UpdateGlow, host) end
    Try("mana display", ns.DressMana)
    Try("mana display", ns.PaintMana)
    Try("minimap icon", ns.SyncMinimap)
    Try("edit mode", ns.PaintEdit)
end
ns.ApplySettings = ApplySettings

-- A priority row uses the same aura and click layout as an ordinary unit, with larger icons.
function ns.PriorityHost(panel, unit)
    local host = panel.overlay or CreateHost(unit, panel, nil, "priority")
    panel.overlay = host
    host:SetAllPoints(panel)
    LayoutHost(host)
    PaintLook(host)
    SizeLines(host)
    host.health = panel.healthBar
    Try("healing on the health bar", ns.ColorGlow, host)
    Try("healing on the health bar", ns.AttachGlow, host, host.health)
    for _, slot in ipairs(host.slots) do
        if slot.container then slot.container:SetAuraSlotFilterString("hot", Filter()) end
    end
    Try("healing on the health bar", ns.FilterGlow, host, Filter())
    Try("aura refresh", RefreshAuras, host)
    host:Show()
end

function ns.PaintPriorityHost(host, refresh)
    if refresh then Try("healing lines", SizeLines, host) end
    PaintHealth(host)
    PaintRange(host)
    ns.Tools.Tick(host)
    Try("healing on the health bar", ns.UpdateGlow, host, refresh)
end

---------------------------------------------------------------------------------------------------
-- Test mode: a small simulated fight, plus one row that uses your real spells on yourself
---------------------------------------------------------------------------------------------------

local ROW_WIDTH, ROW_HEIGHT, ROW_STEP = 130, 38, 44
local DEMO_STEP = 0.1       -- seconds between updates
local DEMO_GLIDE = 10       -- how fast a bar follows the health: higher is faster
local DEMO_CAST = 2.2       -- the demo healer casts this often
local DEMO_IDLE = 10        -- ... and takes over this long after your last click
local DEMO_REVIVE = 5

-- All per second or as a share of full health. hit/every: size and seconds between random hits.
local DEMO_PLAYERS = {
    { name = "Tank",   class = "Warrior", file = "WARRIOR", role = "TANK", health = 0.90, drain = 0.012, hit = { 0.05, 0.12 }, every = { 2, 4 } },
    { name = "Mage",   class = "Mage", file = "MAGE", role = "DAMAGER", health = 0.70, drain = 0,     hit = { 0.15, 0.30 }, every = { 6, 12 } },
    { name = "Priest", class = "Priest", file = "PRIEST", role = "DAMAGER", health = 0.50, drain = 0,     hit = { 0.15, 0.30 }, every = { 6, 12 } },
    { name = "Rogue",  class = "Rogue", file = "ROGUE", role = "DAMAGER", health = 0.95, drain = 0,     hit = { 0.15, 0.30 }, every = { 6, 12 }, roams = true },
}
-- The sample raid. Other healers are there too (regen), and one player is you.
local DEMO_RAID_REGEN = 0.012
local DEMO_RAID = {}
for i, player in ipairs({ { "Tank", "WARRIOR" }, { "Rogue", "ROGUE" }, { "Mage", "MAGE" }, { "Hunter", "HUNTER" }, { "You", "DRUID" },
    { "Offtank", "WARRIOR" }, { "Priest", "PRIEST" }, { "Warlock", "WARLOCK" }, { "Shaman", "SHAMAN" }, { "Paladin", "PALADIN" } }) do
    for half = 0, 1 do
        local tank = i == 1 or i == 6
        DEMO_RAID[i + half * 10] = { name = half == 1 and i ~= 5 and player[1] .. " 2" or half == 1 and "Druid" or player[1], file = player[2],
            role = tank and "TANK" or (i == 5 or i >= 9 or i == 7) and "HEALER" or "DAMAGER", health = 0.5 + (i * 7 + half * 3) % 10 / 20,
            drain = tank and 0.02 or 0, hit = { 0.12, 0.35 }, every = { 8, 20 }, roams = i == 4, group = math.ceil(i / 5) + half * 2 }
    end
end
local DEMO_HOTS = {
    rejuv = { instant = 0, perSecond = 0.025, duration = 12 },
    regrowth = { instant = 0.18, perSecond = 0.012, duration = 21 },
    wild = { instant = 0, perSecond = 0.025, duration = 7 },
}
local DEMO_BLOOM = 0.04                  -- heals when a Rejuvenation or Regrowth runs out
local DEMO_HEALTH = 4000                 -- only to turn shares into readable numbers
local DEMO_WILD_COOLDOWN = 6
local DEMO_SWIFT = { heal = 0.3, cooldown = 15 }
local DEMO_TOUCH = { big = 0.45, small = 0.15 }
local DEMO_TRANQ = { duration = 10, perSecond = 0.05, cooldown = 60 }
local DEMO_INNERVATE = { duration = 20, cooldown = 60 }

local clock, lastClick, nextCast = 0, -DEMO_IDLE, 0
local wildReady, tranqReady, tranqUntil, swiftReady = 0, 0, 0, 0
local innervateReady, innervateUntil = 0, 0

-- What the sample players share: how long each HoT lasts with your talents, and how much it heals in all.
local demoTimes, demoShare = {}, {}

-- Share of full health a demo HoT still heals with this many seconds left.
local function DemoLeft(key, seconds)
    return DEMO_HOTS[key].perSecond * seconds + (key ~= "wild" and DEMO_BLOOM or 0)
end

function UpdateDemoTimes()
    for key, hot in pairs(DEMO_HOTS) do
        demoTimes[key] = hot.duration + ns.ExtraTime(key)
        demoShare[key] = DemoLeft(key, demoTimes[key])
    end
end

local function Between(range)
    return range[1] + math.random() * (range[2] - range[1])
end

local function SlotOf(host, key)
    for i = 1, #SPELLS do
        local slot = host.slots[i]
        if slot and slot.spell.key == key then return slot end
    end
end

local function DemoSwift(host)
    local demo = host.demo
    if clock < swiftReady or demo.deadUntil or demo.away or not (demo.hots.rejuv or demo.hots.regrowth) then return false end
    swiftReady = clock + DEMO_SWIFT.cooldown
    ns.DemoCooldown(testFrame.group, "danger", DEMO_SWIFT.cooldown)
    demo.health = math.min(1, demo.health + DEMO_SWIFT.heal)
    return true
end

local function DemoCast(host, spell, right)
    local demo, hot = host.demo, DEMO_HOTS[spell.key]
    if demo.deadUntil or demo.away then return false end
    if spell.direct then
        demo.health = math.min(1, demo.health + (right and DEMO_TOUCH.small or DEMO_TOUCH.big))
        return true
    end
    demo.health = math.min(1, demo.health + hot.instant)
    demo.hots[spell.key] = clock + demoTimes[spell.key]
    local slot = SlotOf(host, spell.key)
    slot.hot.cooldown:SetCooldown(GetTime(), demoTimes[spell.key])
    slot.hot:Show()
    return true
end

-- group: in the sample raid, whom Wild Growth heals. Your own is the first.
local function DemoGroupCast(key, group)
    if key == "wildAt" and clock >= wildReady then
        wildReady = clock + DEMO_WILD_COOLDOWN
        ns.DemoCooldown(testFrame.group, key, DEMO_WILD_COOLDOWN)
        for _, strip in ipairs(testFrame.strips or {}) do strip.cooldown:SetCooldown(GetTime(), DEMO_WILD_COOLDOWN) end
        for _, host in ipairs(testHosts) do
            if host.demo.hots and (host.demo.group or 1) == (group or 1) then DemoCast(host, SPELLS[3]) end
        end
        return true
    elseif key == "tranqAt" and clock >= tranqReady then
        tranqReady, tranqUntil = clock + DEMO_TRANQ.cooldown, clock + DEMO_TRANQ.duration
        ns.DemoCooldown(testFrame.group, key, DEMO_TRANQ.cooldown)
        return true
    elseif key == "innervate" and clock >= innervateReady then
        innervateReady, innervateUntil = clock + DEMO_INNERVATE.cooldown, clock + DEMO_INNERVATE.duration
        ns.DemoCooldown(testFrame.group, key, DEMO_INNERVATE.cooldown)
        return true
    end
end

local function DemoClick(host, spell, right)
    lastClick = clock
    if spell.key == "wild" then
        DemoGroupCast("wildAt", host.demo.group)
    elseif right and not spell.direct then
        DemoSwift(host)
    else
        DemoCast(host, spell, right)
    end
end

local function DemoGroupClick(key)
    lastClick = clock
    if key == "danger" then
        Print("here, right-click a running HoT next to a player to cast Swiftmend.")
    else
        DemoGroupCast(key)
    end
end

local function DemoHurtCount(limit, group)
    local count = 0
    for _, host in ipairs(testHosts) do
        local demo = host.demo
        if demo.hots and (demo.group or 1) == group and not demo.deadUntil and demo.health < limit / 100 then count = count + 1 end
    end
    return count
end

-- Heals like the overlay suggests: the lowest player who shows a red slot.
local function DemoHealer()
    if clock - lastClick < DEMO_IDLE or clock < nextCast then return end
    if clock < tranqUntil then return end -- channelling
    nextCast = clock + DEMO_CAST / #testHosts * (testFrame.raid and 3 or #testHosts)
    for _, spell in ipairs(ns.GROUP) do
        if not spell.single and not spell.plain and db[spell.show] then
            for group = 1, spell.key == "wildAt" and testFrame.raid and #testFrame.groups or 1 do
                if DemoHurtCount(db[spell.key], group) >= 3 and DemoGroupCast(spell.key, group) then return end
            end
        end
    end
    local best, bestSpell
    for _, host in ipairs(testHosts) do
        if host.demo.hots and host.demo.health < db.danger / 100 and db.swift and DemoSwift(host) then return end
    end
    for _, host in ipairs(testHosts) do
        local demo = host.demo
        if demo.hots and not demo.deadUntil and not demo.away and not (best and best.demo.health <= demo.health) then
            for i = 1, #SPELLS do
                local spell = SPELLS[i]
                if db[spell.key] and not spell.direct and Wanted(spell, host.raid) and not demo.hots[spell.key] and demo.health < db[spell.key] / 100 then
                    best, bestSpell = host, spell
                    break
                end
            end
        end
    end
    if best then DemoCast(best, bestSpell) end
end

local function DemoStepPlayer(host, elapsed)
    local demo = host.demo
    if demo.deadUntil then
        if clock < demo.deadUntil then return end
        demo.deadUntil, demo.health = nil, 0.6
    end
    local change = ((demo.raid and DEMO_RAID_REGEN or 0) - demo.drain) * elapsed
    for _, spell in ipairs(HOTS) do
        local ends = demo.hots[spell.key]
        if ends then
            local hot = SlotOf(host, spell.key).hot
            if clock >= ends then
                demo.hots[spell.key] = nil
                hot:Hide()
                if spell.key ~= "wild" then change = change + DEMO_BLOOM end
            else
                change = change + DEMO_HOTS[spell.key].perSecond * elapsed
                local left = ends - clock
                if db.number == "healing" then
                    hot.text:SetText(ns.ShortAmount(math.floor(DemoLeft(spell.key, left) * DEMO_HEALTH + 0.5)))
                else
                    hot.text:SetText(db.number == "seconds" and math.ceil(left) or "")
                end
            end
        end
    end
    if clock < tranqUntil and not demo.away and (demo.group or 1) == 1 then change = change + DEMO_TRANQ.perSecond * elapsed end
    if clock >= demo.nextHit then
        change = change - Between(demo.hit)
        demo.nextHit = clock + Between(demo.every)
    end
    demo.health = math.max(0, math.min(1, demo.health + change))
    demo.away = demo.roams and clock % 16 > 11
    if demo.health <= 0 then
        demo.deadUntil = clock + DEMO_REVIVE
        for _, spell in ipairs(HOTS) do
            demo.hots[spell.key] = nil
            SlotOf(host, spell.key).hot:Hide()
        end
    end
end

-- now: the clock its HoT end times refer to.
-- Runs on every frame, so the bars glide although the fight itself moves in steps of 0.1 seconds.
local function GlideSimRow(host, now, elapsed)
    local demo = host.demo
    local gap = demo.health - (demo.drawn or demo.health)
    demo.drawn = math.abs(gap) < 0.002 and demo.health or demo.drawn + gap * (1 - math.exp(-DEMO_GLIDE * elapsed))
    demo.bar:SetWidth(math.max(1, demo.width * demo.drawn))
    if not demo.hots then return end
    for i, spell in ipairs(HOTS) do
        local key = spell.key
        local remaining = math.max(0, (demo.hots[key] or now) - now)
        local ticks, bloom = 0, 0
        if remaining > 0 then
            if demo.everything then
                ticks, bloom = demo.ticks[key], demo.bloom[key]
            else
                ticks = DEMO_HOTS[key].perSecond * remaining / demo.share[key]
                if key ~= "wild" then bloom = DEMO_BLOOM / demo.share[key] end
            end
        end
        local part, slot = host.glow and host.glow.parts[i], host.slots[i]
        if part then
            part.bar:SetValue(ticks)
            if part.bloom then part.bloom.bar:SetValue(bloom) end
        end
        if slot then slot.hot.line:SetValue(ticks + bloom) end
    end
end

local function PaintSimRow(host)
    local demo = host.demo
    if demo.face then
        ns.PaintFaceHealth(demo.face, demo.health * 100, demo.deadUntil and "dead")
        demo.art:SetAlpha(demo.away and db.partyFar / 100 or 1)
    elseif demo.deadUntil then
        demo.label:SetText(demo.name .. " dead")
    else
        demo.label:SetText(("%s %d%%%s"):format(demo.name, math.floor(demo.health * 100 + 0.5),
            demo.away and " far" or ""))
    end
    PaintHealth(host)
    PaintRange(host)
end

local function DemoStep(elapsed)
    clock = clock + elapsed
    for _, host in ipairs(testHosts) do
        if host.demo.hots then
            DemoStepPlayer(host, elapsed)
        else
            -- Your real row stays low, so both red slots are there for the real icons to cover.
            host.demo.health = 0.4 + 0.15 * math.sin(clock / 2)
        end
    end
    DemoHealer()
    local players = {}
    for _, host in ipairs(testHosts) do
        PaintSimRow(host)
        if host.demo.hots and (host.demo.group or 1) == 1 then players[#players + 1] = host.demo end
    end
    for k, group in ipairs(testFrame.groups or {}) do ns.PaintSampleStrip(testFrame.strips[k], group.players) end
    local mana = 0.5 + 0.2 * math.sin(clock / 9)
    ns.PaintDemoBar(testFrame.group, players, clock < innervateUntil and mana + 0.3 or mana)
end

local function CreateSimRow(parent, index, unit, demo, top)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(ROW_WIDTH, ROW_HEIGHT)
    row:SetPoint("TOP", 0, (top or 0) - (index - 1) * ROW_STEP)
    local back = row:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(db.colorBack[1], db.colorBack[2], db.colorBack[3], 0.9)
    -- The real row carries a protected button, so what changes in combat sits on a child of its own.
    local art = CreateFrame("Frame", nil, row)
    art:SetAllPoints()
    demo.art, demo.back = art, back
    demo.bar = art:CreateTexture(nil, "ARTWORK")
    demo.bar:SetPoint("TOPLEFT")
    demo.bar:SetPoint("BOTTOMLEFT")
    ns.PaintFill(demo.bar, unpack(db.colorHealth))
    local words = CreateFrame("Frame", nil, art)
    words:SetAllPoints()
    words:SetFrameLevel(art:GetFrameLevel() + 10)
    demo.label = words:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    demo.label:SetPoint("CENTER")
    if not demo.everything or demo.raid then demo.face = ns.CreateFace(art, demo.raid) end -- the trial keeps its simple label
    local host = CreateHost(unit, parent, demo, demo.raid)
    host:SetAllPoints(row)
    host:Show()
    host.row = row
    Try("healing on the health bar", ns.AttachGlow, host, { region = art, fill = demo.bar, width = ROW_WIDTH })
    simHosts[#simHosts + 1] = host
    return row, host
end
ns.CreateSimRow, ns.PaintSimRow, ns.GlideSimRow, ns.ROW_WIDTH = CreateSimRow, PaintSimRow, GlideSimRow, ROW_WIDTH

local editSize = 5

-- The strips and panels of a raid made of stand-ins. hosts: up to 20 of them, each with demo.group.
local function LayoutSampleRaid(frame, hosts)
    local groups = { used = 0 }
    for _, host in ipairs(hosts) do groups.used = math.max(groups.used, host.demo.group) end
    for k = 1, groups.used do groups[k] = { players = {} } end
    for _, host in ipairs(hosts) do
        local group = groups[host.demo.group]
        group[#group + 1] = host
        group.players[#group.players + 1] = host.demo
    end
    frame.groups = groups
    for k, strip in ipairs(frame.strips) do
        strip:SetShown(groups[k] ~= nil)
        ns.NameStrip(strip, "Group " .. k .. (k == (frame.mine or 1) and " (you)" or ""), db.raidHeads or frame.everything or false)
    end
    ns.PlaceRaid(frame, groups, function(host) return host.row end, frame.strips, true, frame.everything)
end

-- Name, colors and width of a stand-in, like a real panel.
local function DressSample(host)
    local demo, width = host.demo, host.raid and db.raidWidth or db.partyWidth
    demo.width = width
    if host.glow and host.glow.health then host.glow.health.width = width end
    demo.back:SetColorTexture(db.colorBack[1], db.colorBack[2], db.colorBack[3], 0.9)
    demo.back:SetAlpha(db.partyAlpha / 100)
    local r, g, b = ns.PanelColor(demo.file)
    ns.PaintFill(demo.bar, r, g, b, db.partyAlpha / 100)
    ns.PaintFace(demo.face, demo)
end
ns.LayoutSampleRaid, ns.DressSample = LayoutSampleRaid, DressSample

-- The samples look like the real panels: same size, distances, names and colors.
function LayoutSample()
    if testFrame.raid then
        LayoutSampleRaid(testFrame, testHosts)
        for _, host in ipairs(testHosts) do DressSample(host) end
        ns.LayoutDemoBar(testFrame.group, db.barSize)
        return
    end
    testFrame:SetSize(db.partyWidth, ns.PartyHeight())
    for i, host in ipairs(testHosts) do
        local row = host.row
        row:SetSize(db.partyWidth, db.partyHeight)
        row:ClearAllPoints()
        row:SetPoint("TOP", 0, -(i - 1) * (db.partyHeight + db.partyGap))
        DressSample(host)
    end
    ns.LayoutDemoBar(testFrame.group, db.barSize)
end

-- A sample on screen: the frame, its group bar, and the stand-ins move by dragging any part.
local function CreateSample(raid)
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()
    frame:EnableMouse(true)
    frame.raid = raid
    frame.group = ns.CreateDemoBar(frame, DemoGroupClick)
    frame.group:EnableMouse(true)
    frame.group.raid = raid
    frame.hosts = {}
    UpdateDemoTimes()
    for i, player in ipairs(raid and DEMO_RAID or DEMO_PLAYERS) do
        local _, host = CreateSimRow(frame, i, nil, {
            name = player.name, health = player.health, drain = player.drain, hit = player.hit,
            every = player.every, roams = player.roams, hots = {}, nextHit = Between(player.every),
            class = player.class, file = player.file, role = player.role, raid = raid, group = player.group,
            onClick = DemoClick, share = demoShare, times = demoTimes, width = ROW_WIDTH,
        })
        frame.hosts[i] = host
    end
    if raid then
        frame.strips = ns.CreateSampleStrips(frame, 4, function(k)
            lastClick = clock
            DemoGroupCast("wildAt", k)
        end)
    else
        testRow, frame.hosts[#frame.hosts + 1] = CreateSimRow(frame, #frame.hosts + 1, "player",
            { name = "You, real", class = "Druid", file = "DRUID", role = "HEALER", health = 0.4, width = ROW_WIDTH })
    end

    local parts, group = { frame }, { frame.group }
    for _, host in ipairs(frame.hosts) do
        for _, slot in pairs(host.slots) do parts[#parts + 1] = slot.demoButton end
    end
    for _, strip in ipairs(frame.strips or {}) do parts[#parts + 1] = strip end
    for _, button in ipairs(frame.group.buttons) do group[#group + 1] = button end
    ns.MakeMovable(frame, raid and { key = "raidPos", point = "CENTER", x = ns.RAID_X, y = ns.RAID_Y, label = "Raid panels", below = true, drag = parts }
        or { key = "partyPos", point = "CENTER", x = ns.PARTY_X, y = ns.PARTY_Y, label = "Player panels", below = true, drag = parts })
    ns.MakeMovable(frame.group, { key = "barPos", label = "Group bar", drag = group })

    local waited = 0
    frame:SetScript("OnUpdate", function(_, elapsed)
        waited = waited + elapsed
        if waited >= DEMO_STEP then
            -- A long freeze (loading, alt-tab) must not kill everyone in one step.
            Try("test display", DemoStep, math.min(waited, 0.5))
            waited = 0
        end
        for _, host in ipairs(testHosts) do Try("test display", GlideSimRow, host, clock + waited, elapsed) end
    end)
    return frame
end

local samples = {} -- raid or not -> frame

local function UseSample()
    local raid = editSize > 5
    samples[raid] = samples[raid] or CreateSample(raid)
    testFrame, testHosts = samples[raid], {}
    for i, host in ipairs(testFrame.hosts) do
        local there = i <= editSize
        if there then testHosts[i] = host end
        host:SetShown(there)
        host.row:SetShown(there)
    end
end

function ns.TestFrame()
    return testFrame and testFrame:IsShown() and testFrame or nil
end

-- Edit mode: the overlay only lives on party frames, so alone there is nothing to see. This shows a
-- sample party or raid and the group bar with simulated players instead. Out of combat only.
-- size: 5, 10 or 20 sample players; without it the last one, or what fits the raid you are in.
function ns.ShowEdit(on, size)
    if on then
        if testFrame then
            ns.StopMoving()
            testFrame:Hide()
        end
        editSize = size or ns.RaidMode() and editSize == 5 and (GetNumGroupMembers() > 10 and 20 or 10) or editSize
        UseSample()
        testFrame:Show()
        for _, host in ipairs(testHosts) do Try("aura refresh", RefreshAuras, host) end
        ApplySettings()
    elseif testFrame then
        ns.StopMoving()
        testFrame:Hide()
        ns.Priority.Dirty()
        Place()
        ns.PaintEdit()
    end
    ns.RefreshOptions()
end

function ns.EditSize() return editSize end

---------------------------------------------------------------------------------------------------
-- Commands
---------------------------------------------------------------------------------------------------

-- Settings and /keepalive status both report the version WoW loaded from the TOC.
function ns.VersionLabel()
    if C_AddOns and type(C_AddOns.GetAddOnMetadata) == "function" then
        local ok, version = pcall(C_AddOns.GetAddOnMetadata, ADDON, "Version")
        if ok and not issecret(version) and type(version) == "string" and version ~= "" then
            return "v" .. version
        end
    end
    return "Version unknown"
end

local function Status()
    Print(("%s, %s. Rejuvenation below %d%%, Regrowth below %d%%, border below %d%% / %d%%, %s.")
        :format(ns.VersionLabel(), db.enabled and "on" or "off", db.rejuv, db.regrowth, db.hurt, db.danger,
            db.anyCaster and "any druid's HoTs count" or "only your own HoTs count"))
    local found = FindButtons()
    for _, unit in ipairs(UNITS) do
        if UnitExists(unit) then
            local button, host = found[unit], hosts[unit]
            Print(("  %s: %s, overlay %s"):format(unit,
                button and ("frame " .. (button:GetName() or "unnamed")) or "no visible party frame",
                host and host:IsShown() and "shown" or "hidden"))
        end
    end
    local ready = 0
    for parent, set in pairs(clickSets) do
        if parent ~= testRow and set.signature ~= "off" then ready = ready + 1 end
    end
    Print(("  click to cast: %s, ready on %d party frames."):format(db.click and "on" or "off", ready))
    local healing, spirit, bloom = ns.Stats()
    Print(("  counting with %d bonus healing and %s."):format(healing,
        bloom and ("Bloom for %d (your Spirit)"):format(spirit) or "no Bloom talent"))
    for _, spell in ipairs(SPELLS) do
        local plan = ns.Plan(spell.key)
        if not Knows(spell) then
            Print("  " .. spell.label .. " is hidden: not learned, or not in your current talents.")
        elseif plan then
            Print(("  a full %s: %d healing over %d seconds%s."):format(spell.label, plan.full, plan.duration,
                plan.extra > 0 and (", %d of them from Nature's Splendor"):format(plan.extra) or ""))
        end
    end
    for _, spell in ipairs({ HOTS[1], TOUCH }) do
        local _, right = RightClick(spell)
        Print(("  right click on %s: %s."):format(spell.label, right or "nothing (spell not learned, or switched off)"))
    end
    for _, spell in ipairs(ns.GROUP) do
        Print(("  group bar, %s: %s."):format(spell.label, not Knows(spell) and "not learned, or not in your current talents"
            or not db[spell.show] and "switched off in the settings" or ns.BarShown() and "shown" or "hidden"))
    end
    for _, unit in ipairs(UNITS) do
        local host = hosts[unit]
        if host and host:IsShown() then
            local glow = host.glow
            Print(("  %s: healing on the health bar %s%s"):format(unit,
                not glow and "could not be built" or glow.health and not db.glow and "is off"
                    or glow.issue or glow.health and not glow.ready and "is waiting for access to the bar"
                    or glow.health and glow.fallback and "is using simple timers" or glow.health and "works"
                    or glow.clip:IsProtected() and "is locked by the game" or "found no health bar",
                host:IsProtected() and ", overlay is locked in combat" or ""))
        end
    end
    if C_Secrets and C_Secrets.ShouldAurasBeSecret then
        Print("  auras restricted right now: " .. tostring(C_Secrets.ShouldAurasBeSecret()))
    end
    if next(errors) then
        for label, text in pairs(errors) do Print("  |cffff6060" .. label .. "|r: " .. text) end
    else
        Print("  no errors.")
    end
end

local function Help()
    Print("/keepalive  -  settings window")
    Print("/keepalive edit  -  shows everything with a sample party, to move it and try it alone; edit 10 or edit 20 with a raid")
    Print("/keepalive status  -  frames found, healing numbers and errors")
    Print("/keepalive healing  -  dashboard of your real healing")
    Print("/keepalive trial  -  healer training with a score; trial 2-48213 plays a friend's fight")
    Print("Hold SHIFT and drag to move a panel, also in a fight. The minimap menu locks them. /keepalive move reset puts them back.")
    Print("/keepalive on, off, reset")
end

local function SetFilters()
    local function Apply(host)
        for i = 1, #SPELLS do
            local slot = host.slots[i]
            if slot and slot.container then slot.container:SetAuraSlotFilterString("hot", Filter()) end
        end
        ns.FilterGlow(host, Filter())
    end
    for _, host in pairs(hosts) do Try("filter change", Apply, host) end
    for _, host in ipairs(simHosts) do Try("filter change", Apply, host) end
end

local function Valid(key, value)
    local default, limit, choices = DEFAULTS[key], LIMITS[key], CHOICES[key]
    if key == "priorityPos" or key == "barPos" or key == "partyPos" or key == "raidPos" or key == "trialPos" then
        return value == false or (type(value) == "table" and type(value.x) == "number" and type(value.y) == "number")
    end
    if type(value) ~= type(default) then return false end
    if limit then return value >= limit[1] and value <= limit[2] end
    if choices then return choices[value] == true end
    if type(default) == "table" then
        for i = 1, 3 do
            if type(value[i]) ~= "number" or value[i] < 0 or value[i] > 1 then return false end
        end
    end
    return true
end

local function Default(key)
    local value = DEFAULTS[key]
    return type(value) == "table" and { value[1], value[2], value[3] } or value
end

local refusedAt = -100

-- Returns false when the value is invalid or must wait for the end of the fight.
function ns.SetOption(key, value)
    if DEFAULTS[key] == nil or not Valid(key, value) then return false end
    if InCombatLockdown() and not ns.CALM[key] then
        if GetTime() - refusedAt > 3 then -- once, not for every step of a slider
            refusedAt = GetTime()
            Print("that can't be changed during combat, try again after the fight.")
        end
        return false
    end
    db[key] = value
    if key == "receive" and not value then ns.Share.Clear() end
    if key == "manaReview" or key == "deathReview" then ns.RefreshHealing() end
    if key == "anyCaster" then SetFilters() end
    ApplySettings(value)
    return true
end

-- Fills in all colors at once. Out of combat only: the lines of the HoTs could not follow.
function ns.UseTheme(index)
    local theme = ns.THEMES[index]
    if not theme then return false end
    if InCombatLockdown() then
        Print("that can't be changed during combat, try again after the fight.")
        return false
    end
    for key, color in pairs(theme.colors) do db[key] = { color[1], color[2], color[3] } end
    db.partyColor = "green" -- with class colors the theme would not show on the bars
    ApplySettings(theme)
    return true
end

-- These move, show or hide protected buttons.
local NOT_IN_COMBAT = { edit = true, test = true, trial = true, move = true, on = true, off = true, reset = true }

-- After an update with new files the game may not find them until you log out or start it again.
local function Complete()
    return ns.Tools and ns.Priority and ns.Review and ns.CreateReviewPage and ns.UI and ns.THEMES and ns.Count and ns.Record and ns.Replay and ns.Share and ns.CreateFightPage and ns.CreateFightsPage and ns.ToggleHealing and ns.PaintEdit and ns.MakeMovable and ns.SyncParty and ns.CreateGlow and ns.SyncBar and ns.SyncRaid and ns.ToggleOptions and ns.Trial and ns.CreateTrialMenu and ns.CreateTrialCard
        and ns.OpenTrial and ns.SyncMinimap and true or false
end
local NEEDS_RESTART = "|cffff6060was updated and is not complete yet.|r Log out to the character screen and back in. If this stays, close the game and start it again."

-- Switched on, but the icons have no party frame to sit on.
local function WhyEmpty()
    if ns.Hidden() then return " It is set to stay hidden in raids: /keepalive, page Raids." end
    if next(FindButtons()) then return "" end
    if IsInGroup() then return " But I can't find your party frames: the icons only work on the party frames of Blizzard and EllesmereUI." end
    return " You are alone, so there are no party frames for the icons yet. /keepalive edit shows them with a sample party."
end

local BY_COMMAND = {} -- commands are not case-sensitive, the names of the settings are
for key in pairs(LIMITS) do BY_COMMAND[key:lower()] = key end

local function Command(input)
    if not started then
        Print(Complete() and "only runs on a druid." or NEEDS_RESTART)
        return
    end
    local cmd, arg = strtrim(input or ""):match("^(%S*)%s*(.-)$")
    cmd, arg = cmd:lower(), arg:lower()
    if NOT_IN_COMBAT[cmd] and InCombatLockdown() then
        Print("/keepalive " .. cmd .. " does not work during combat, try again after the fight.")
        return
    end
    if cmd == "" then
        ns.ToggleOptions()
    elseif cmd == "edit" or cmd == "test" then
        local size = arg == "raid" and 10 or arg == "party" and 5 or (arg == "5" or arg == "10" or arg == "20") and tonumber(arg) or nil
        ns.ShowEdit(size ~= nil or not ns.TestFrame(), size)
    elseif cmd == "status" then
        Status()
    elseif cmd == "move" then
        if arg == "reset" then
            ns.ResetPositions()
            Print("everything is back in its place.")
        else
            Print("hold SHIFT and drag a panel, or open /keepalive edit and drag them. /keepalive move reset puts them back.")
        end
    elseif cmd == "healing" or cmd == "stats" then
        ns.ToggleHealing()
    elseif cmd == "trial" then
        ns.OpenTrial(arg)
    elseif cmd == "on" or cmd == "off" then
        ns.SetOption("enabled", cmd == "on")
        ns.RefreshOptions()
        Print(cmd .. "." .. (cmd == "on" and WhyEmpty() or ""))
    elseif cmd == "reset" then
        ns.StopMoving()
        for key in pairs(DEFAULTS) do db[key] = Default(key) end
        db.pins = {}
        ns.ResetPositions()
        SetFilters()
        ApplySettings()
        ns.RefreshOptions()
        Print("settings reset.")
    elseif BY_COMMAND[cmd] then
        -- Quick way to set a number without opening the window, e.g. /keepalive rejuv 70
        cmd = BY_COMMAND[cmd]
        local n = tonumber(arg)
        if n and ns.SetOption(cmd, math.floor(n + 0.5)) then
            ns.RefreshOptions()
            Print(("%s set to %d."):format(cmd, db[cmd]))
        elseif not n or not Valid(cmd, math.floor(n + 0.5)) then
            Print(("%s needs a number from %d to %d (now %d)."):format(cmd, LIMITS[cmd][1], LIMITS[cmd][2], db[cmd]))
        end
    else
        Help()
    end
end
ns.Command = Command

SLASH_KEEPALIVE1 = "/keepalive"
SLASH_KEEPALIVE2 = "/hotwatch" -- the old name: results shared before 0.7.0 contain it
SlashCmdList.KEEPALIVE = Command

---------------------------------------------------------------------------------------------------
-- Startup and events
---------------------------------------------------------------------------------------------------

local function LoadSettings()
    if type(KeepAliveDB) ~= "table" then KeepAliveDB = {} end
    db = KeepAliveDB
    ns.db = db
    for key in pairs(DEFAULTS) do
        if not Valid(key, db[key]) then db[key] = Default(key) end
    end
end

-- One overlay per unit token and everything that keeps it up to date. Out of combat, or at login.
function AddHost(unit)
    local raid = unit:find("^raid") ~= nil
    local host = CreateHost(unit, UIParent, nil, raid)
    hosts[unit] = host
    LayoutHost(host)
    PaintLook(host)
    -- One listener per unit: RegisterUnitEvent takes only a few units per frame.
    local listener = CreateFrame("Frame")
    listener:RegisterUnitEvent("UNIT_HEALTH", unit)
    listener:RegisterUnitEvent("UNIT_MAXHEALTH", unit)
    listener:RegisterUnitEvent("UNIT_HEAL_PREDICTION", unit)
    listener:RegisterUnitEvent("UNIT_NAME_UPDATE", unit)
    listener:SetScript("OnEvent", function(_, event)
        if event == "UNIT_NAME_UPDATE" then
            Try("player panels", ns.PaintParty)
            ns.Priority.Dirty()
            return
        end
        if db.incoming and host:IsShown() then Try("incoming healing", ns.Tools.Predict, host) end
        Try("priority panel", ns.Priority.Paint, unit, event == "UNIT_MAXHEALTH")
        if event == "UNIT_HEAL_PREDICTION" then return end
        Try("player panels", ns.PaintPartyHealth, unit)
        if host:IsShown() then
            Try("health display", PaintHealth, host)
            if event == "UNIT_MAXHEALTH" then
                Try("healing lines", SizeLines, host)
                Try("healing on the health bar", ns.UpdateGlow, host, true)
            end
        end
        if raid then Try("raid panels", ns.PaintRaidLight, unit) else Try("group bar lights", ns.PaintBar) end
    end)
end

local events = CreateFrame("Frame")

local function Start()
    if not Complete() then
        Print(NEEDS_RESTART)
        return
    end
    started = true
    if C_AddOns and not C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer") then
        C_AddOns.LoadAddOn("Blizzard_AuraContainer")
    end
    BuildCurves()
    ns.UpdatePlans()
    textMode = db.number
    ns.Tools.Spells()
    ns.Priority.Load()
    ns.Count.Start()
    Try("recording the fight", ns.Record.Start)
    Try("receiving a fight", ns.Share.Start)
    for _, unit in ipairs(PARTY) do AddHost(unit) end
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("GROUP_ROSTER_UPDATE")
    events:RegisterEvent("PLAYER_ROLES_ASSIGNED")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("SPELLS_CHANGED")
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:RegisterEvent("SPELL_UPDATE_COOLDOWN")
    -- Anything that changes how much your HoTs heal.
    events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    events:RegisterEvent("TRAIT_CONFIG_UPDATED")
    events:RegisterEvent("ACTIVE_COMBAT_CONFIG_CHANGED") -- another talent build
    events:RegisterUnitEvent("UNIT_STATS", "player")
    events:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
    Try("settings entry", ns.RegisterOptions)
    Try("minimap icon", ns.SyncMinimap)
    -- A blocked protected call is no Lua error; without this it would go unnoticed.
    events:RegisterEvent("ADDON_ACTION_BLOCKED")
    events:RegisterEvent("ADDON_ACTION_FORBIDDEN")
    -- Party frames can move, appear or change unit without an event we can rely on.
    C_Timer.NewTicker(SCAN_INTERVAL, Place)
end

events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(_, event, addon, what)
    if event == "PLAYER_LOGIN" then
        local _, class = UnitClass("player")
        if issecret(class) or class ~= "DRUID" then return end
        LoadSettings()
        Start()
    elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        if addon == ADDON then Try("blocked by the game: " .. tostring(what), error, "blocked", 0) end
    elseif event == "SPELL_UPDATE_COOLDOWN" then
        Try("group bar cooldown", ns.UpdateCooldowns)
        Try("raid panels", ns.UpdateRaidCooldown)
    elseif event == "UNIT_POWER_UPDATE" then
        Try("mana display", ns.PaintMana)
    elseif event == "PLAYER_REGEN_DISABLED" then
        ns.StopMoving()
        -- Protected frames may still be touched here, so the real group bar can take over.
        if ns.TestFrame() and not InCombatLockdown() then
            ns.ShowEdit(false)
            Print("edit mode closed: a real fight started.")
        else
            Place() -- the last chance to bring icons and click buttons in step
        end
        ns.StopTrial()
    elseif event == "PLAYER_EQUIPMENT_CHANGED" or event == "TRAIT_CONFIG_UPDATED" or event == "ACTIVE_COMBAT_CONFIG_CHANGED"
        or event == "UNIT_STATS" then
        plansDirty = true -- the next tick out of combat does the work, once
    elseif event == "SPELLS_CHANGED" then
        plansDirty = true
        LayoutAll()
    else
        if layoutDirty then LayoutAll() end
        plansDirty = true
        if event == "GROUP_ROSTER_UPDATE" then
            Try("raid panels", ns.CheckRaidRoster)
            Try("priority panel", ns.Priority.CheckRoster)
            ns.Tools.ClearHits()
        end
        -- A party token may now be a different player.
        RefreshAll(true)
        Try("player panels", ns.PaintParty)
    end
end)
