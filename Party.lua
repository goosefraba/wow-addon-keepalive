-- KeepAlive's own player panels: one per party member, with health bar, name, role and class. The icons
-- of the overlay sit on them like on any other party frame (FindButtons in KeepAlive.lua lists them first).
--
-- The panels are protected unit buttons: a left click targets, a right click opens the player menu. They are
-- moved, sized, shown and hidden out of combat only; the game itself shows a panel when its player exists.
-- Everything that changes in a fight sits on panel.art, an ordinary frame.

local _, ns = ...

local UI = ns.UI
local issecret = ns.issecret
local ROLE_NAMES = { TANK = "Tank", HEALER = "Healer", DAMAGER = "Damage" }
local ICON_MOST, RAID_ICON_MOST = 20, 14
local TWO_LINES = 30     -- from this height on, role and class get a line of their own

local frame
local panels = {}        -- unit -> panel, also those of a raid (Raid.lua)
local signature

---------------------------------------------------------------------------------------------------
-- The face: what is written on a panel. Edit mode uses it for the sample party too.
---------------------------------------------------------------------------------------------------

-- raid: the panel is one of a raid, which has sizes of its own and less to read.
function ns.CreateFace(parent, raid)
    local face = CreateFrame("Frame", nil, parent)
    face.raid = raid
    face:SetAllPoints()
    face:SetFrameLevel(parent:GetFrameLevel() + 10)
    face.icons = { face:CreateTexture(nil, "OVERLAY"), face:CreateTexture(nil, "OVERLAY") }
    face.name = UI.Text(face, "GameFontHighlight", nil, "LEFT")
    face.name:SetWordWrap(false)
    face.detail = UI.Text(face, "GameFontHighlightSmall", nil, "LEFT")
    face.detail:SetTextColor(0.8, 0.8, 0.8)
    face.health = UI.Text(face, "GameFontHighlightSmall", nil, "RIGHT")
    return face
end

local function Look(raid)
    local db = ns.db
    if raid then
        return { pad = 4, height = db.raidHeight, name = true, role = db.partyRole == "icon" and "icon" or "off", class = "off" }
    end
    return { pad = db.partyPad, height = db.partyHeight, name = db.partyName, role = db.partyRole, class = db.partyClass }
end

-- who: name, class (localized), file ("DRUID"), role ("TANK", ...). Anything may be secret or missing: a
-- secret name can still be shown, the rest is left out.
function ns.PaintFace(face, who)
    local look, words = Look(face.raid), {}
    if face.priority then look.name, look.height = true, 46 end
    local x = look.pad
    local function Readable(value)
        if issecret(value) or type(value) ~= "string" then return nil end
        return value
    end
    local file, role = Readable(who.file), Readable(who.role)
    role = ROLE_NAMES[role] and role -- "NONE" without a role

    local size = math.max(8, math.min(face.raid and RAID_ICON_MOST or ICON_MOST, look.height - 2 * look.pad))
    local atlases = { look.role == "icon" and role and GetMicroIconForRole(role) or false,
        look.class == "icon" and file and GetClassAtlas(file) or false }
    for i, icon in ipairs(face.icons) do
        icon:SetShown(atlases[i] and true or false)
        if atlases[i] then
            icon:SetAtlas(atlases[i])
            icon:SetSize(size, size)
            icon:ClearAllPoints()
            icon:SetPoint("LEFT", x, 0)
            x = x + size + 3
        end
    end
    if look.role == "text" and role then words[#words + 1] = ROLE_NAMES[role] end
    if look.class == "text" then words[#words + 1] = Readable(who.class) end

    face.health:ClearAllPoints()
    face.health:SetPoint("RIGHT", -look.pad, 0)
    face.name:ClearAllPoints()
    face.detail:ClearAllPoints()
    local both = look.name and #words > 0
    local rise = both and look.height >= TWO_LINES and 7 or 0
    face.name:SetPoint("LEFT", x, rise)
    if both and rise == 0 then
        face.detail:SetPoint("LEFT", face.name, "RIGHT", 5, 0)
    else
        face.name:SetPoint("RIGHT", face.health, "LEFT", -4, rise)
        face.detail:SetPoint("LEFT", x, both and -7 or 0)
    end
    face.name:SetShown(look.name)
    if who.name ~= nil then face.name:SetText(who.name) else face.name:SetText("") end
    face.detail:SetText(table.concat(words, ", "))
end

-- percent may be secret. state: "dead" or "offline" replaces the number.
function ns.PaintFaceHealth(face, percent, state)
    if state then
        face.health:SetText(state)
    elseif face.priority or ns.db[face.raid and "raidHealth" or "partyHealth"] then
        face.health:SetFormattedText("%.0f%%", percent)
    else
        face.health:SetText("")
    end
end

-- Darker than the game's class colors, so white text stays readable.
function ns.PanelColor(file)
    if ns.db.partyColor == "class" and type(file) == "string" and not issecret(file) then
        local color = C_ClassColor.GetClassColor(file)
        if color then return color.r * 0.7, color.g * 0.7, color.b * 0.7 end
    end
    return unpack(ns.db.colorHealth)
end

function ns.PartyHeight()
    return #ns.PARTY * (ns.db.partyHeight + ns.db.partyGap) - ns.db.partyGap
end

---------------------------------------------------------------------------------------------------
-- The real panels
---------------------------------------------------------------------------------------------------

-- home: the frame that shows or hides all of them.
function ns.CreatePanel(name, unit, home, raid, priority)
    -- Created without a parent first, like the click buttons: the gamepad UI hooks CreateFrame.
    local panel = CreateFrame("Button", name, nil, "SecureUnitButtonTemplate")
    panel:SetParent(home)
    panel.home = home
    panel:SetFrameStrata("MEDIUM")
    panel:SetFrameLevel(10)
    panel:RegisterForClicks("AnyUp")
    panel:SetAttribute("unit", unit)
    panel:SetAttribute("type1", "target")
    panel:SetAttribute("type2", "togglemenu")

    local art = CreateFrame("Frame", nil, panel)
    art:SetAllPoints()
    panel.back = art:CreateTexture(nil, "BACKGROUND")
    panel.back:SetAllPoints()
    panel.healthBar = CreateFrame("StatusBar", nil, art) -- the overlay looks for this name
    panel.healthBar:SetAllPoints()
    ns.StyleBar(panel.healthBar)
    panel.healthBar:SetMinMaxValues(0, 100)
    panel.art, panel.face = art, ns.CreateFace(art, raid)
    RegisterUnitWatch(panel)
    if not priority then panels[unit] = panel end
    return panel
end

local function Create()
    frame = CreateFrame("Frame", nil, UIParent, "SecureFrameTemplate")
    frame:Hide()
    for i, unit in ipairs(ns.PARTY) do ns.CreatePanel("KeepAlivePanel" .. i, unit, frame) end
    ns.MakeMovable(frame, { key = "partyPos", point = "CENTER", x = ns.PARTY_X, y = ns.PARTY_Y, secure = true })
end
ns.PARTY_X, ns.PARTY_Y = -340, 40

-- The panels for the overlay to sit on, or nil when the party frames of the game or another addon are used.
function ns.PartyPanels()
    if not ns.db.party then return nil end
    if ns.RaidMode() then return ns.RaidPanels() end
    if not frame then return nil end
    local list = {}
    for i, unit in ipairs(ns.PARTY) do list[i] = panels[unit] end
    return list
end

-- Out of combat only. Cheap enough for the ticker: nothing happens while the signature is the same.
function ns.SyncParty()
    if InCombatLockdown() then return end
    local db = ns.db
    local want = db.enabled and db.party and not ns.TestFrame() and not ns.RaidMode() and not ns.Hidden() and (db.partyAlone or IsInGroup())
    local now = want and table.concat({ db.partyWidth, db.partyHeight, db.partyGap }, ";") or "off"
    if now == signature then return end
    signature = now
    if not want then
        if frame then frame:Hide() end
        return
    end
    if not frame then Create() end
    frame:SetSize(db.partyWidth, ns.PartyHeight())
    for i, unit in ipairs(ns.PARTY) do
        local panel = panels[unit]
        panel:SetSize(db.partyWidth, db.partyHeight)
        panel:ClearAllPoints()
        panel:SetPoint("TOPLEFT", 0, -(i - 1) * (db.partyHeight + db.partyGap))
    end
    frame:Show()
    ns.PaintParty()
end

local function Shown(unit)
    local panel = panels[unit]
    return panel and panel.home:IsShown() and UnitExists(unit) and panel or nil
end

function ns.PaintPartyHealth(unit)
    local panel = Shown(unit)
    if not panel then return end
    if panel.state then
        panel.healthBar:SetValue(0)
        ns.PaintFaceHealth(panel.face, nil, panel.state)
        return
    end
    local percent = UnitHealthPercent(unit, true, CurveConstants.ScaleTo100)
    panel.healthBar:SetValue(percent, Enum.StatusBarInterpolation.ExponentialEaseOut)
    ns.PaintFaceHealth(panel.face, percent)
end

-- Names, roles, classes and the look: after a change of the group or a setting. Works in combat.
function ns.PaintParty()
    for unit in pairs(panels) do
        local panel = Shown(unit)
        if panel then
            local class, file = UnitClass(unit)
            ns.PaintFace(panel.face, { name = (UnitName(unit)), class = class, file = file, role = UnitGroupRolesAssigned(unit) })
            local back = ns.db.colorBack
            ns.StyleBar(panel.healthBar)
            panel.healthBar:SetStatusBarColor(ns.PanelColor(file))
            panel.back:SetColorTexture(back[1], back[2], back[3], 0.9)
            panel.healthBar:SetAlpha(ns.db.partyAlpha / 100)
            panel.back:SetAlpha(ns.db.partyAlpha / 100)
            ns.PaintPartyHealth(unit)
        end
    end
end

-- Called by the ticker: there is no reliable event for range, death and lost connections.
function ns.TickParty()
    for unit in pairs(panels) do
        local panel = Shown(unit)
        if panel then
            local state = not UnitIsConnected(unit) and "offline" or UnitIsDeadOrGhost(unit) and "dead" or nil
            if state ~= panel.state then
                panel.state = state
                ns.PaintPartyHealth(unit)
            end
            if ns.IsMe(unit) then
                panel.art:SetAlpha(1)
            else
                panel.art:SetAlphaFromBoolean((UnitInRange(unit)), 1, ns.db.partyFar / 100)
            end
        end
    end
end
