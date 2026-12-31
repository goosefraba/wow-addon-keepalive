-- The star is local. Never assign a raid icon or change a role.
local _, ns = ...
local Priority = {}
ns.Priority = Priority
local home, dirty = nil, true
local cache, active, selected = {}, {}, {}
local WIDTH, HEIGHT, GAP = 176, 46, 6

local function Valid(value)
    return not ns.issecret(value) and type(value) == "string" and #value > 0 and #value <= 96 and not value:find("[|%c]")
end

function Priority.Load()
    local saved, pins = ns.db.pins, {}
    if type(saved) == "table" then
        for i = 1, 4 do
            local pin = saved[i]
            if type(pin) == "table" and Valid(pin.guid) and Valid(pin.name) then pins[#pins + 1] = pin end
        end
    end
    ns.db.pins = pins
    dirty = true
end

local function Units()
    return ns.RaidMode() and ns.Count.Units() or ns.PARTY
end

function Priority.PinTarget()
    if InCombatLockdown() then return ns.Print("Pin players after combat.") end
    local pins, guid = ns.db.pins, UnitGUID("target")
    if #pins >= 4 then return ns.Print("Remove a pin to make room.") end
    if Valid(guid) then
        for _, pin in ipairs(pins) do
            if pin.guid == guid then return ns.Print("Already pinned.") end
        end
        for _, unit in ipairs(Units()) do
            if UnitExists(unit) then
                local id, name = UnitGUID(unit), ns.Count.ReadableName(unit)
                if Valid(id) and id == guid and Valid(name) then
                    pins[#pins + 1] = { guid = guid, name = name }
                    ns.ApplySettings()
                    ns.RefreshOptions()
                    return
                end
            end
        end
    end
    ns.Print("Target a player in the group you are displaying.")
end

function Priority.Remove(index)
    if InCombatLockdown() then return ns.Print("Remove pins after combat.") end
    if not ns.db.pins[index] then return end
    table.remove(ns.db.pins, index)
    ns.ApplySettings()
    ns.RefreshOptions()
end

function Priority.Dirty() dirty = true end
function Priority.Panels() return active end
function Priority.Marked(unit) return selected[unit] ~= nil end

-- Keep every secure unit button bound to the same token for its whole lifetime.
-- UnitWatch may show a button again. Its wrapper keeps unused rows hidden.
local function Create(unit)
    local wrap = CreateFrame("Frame", nil, home, "SecureFrameTemplate")
    wrap:SetHeight(HEIGHT)
    local panel = ns.CreatePanel(nil, unit, wrap, false, true)
    panel.unit, panel.face.priority = unit, true
    panel:SetSize(WIDTH, HEIGHT)
    panel:SetPoint("TOPLEFT")
    local guard = CreateFrame("Frame", nil, wrap)
    guard:SetAllPoints()
    guard:SetFrameStrata("MEDIUM")
    guard:SetFrameLevel(180)
    guard:EnableMouse(true)
    local bg = guard:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.08, 0.06, 0.05, 0.97)
    local label = ns.UI.Text(guard, "GameFontNormalSmall")
    label:SetPoint("CENTER")
    label:SetText("Roster changed   •   Paused until combat ends")
    guard:Hide()
    panel.guard = guard
    cache[unit] = panel
    return panel
end

function Priority.CheckRoster()
    dirty = true
    if not InCombatLockdown() then return end
    for unit, id in pairs(selected) do
        local now = UnitGUID(unit)
        if not Valid(now) or now ~= id then
            selected[unit] = nil
            if cache[unit] then cache[unit].guard:Show() end
        end
    end
end

function Priority.Paint(unit, refresh)
    local panel = selected[unit] and cache[unit]
    if not panel or not panel.home:IsShown() or not UnitExists(unit) then return end
    local state = not UnitIsConnected(unit) and "offline" or UnitIsDeadOrGhost(unit) and "dead" or nil
    local percent = UnitHealthPercent(unit, true, CurveConstants.ScaleTo100)
    if state then percent = 0 end
    panel.healthBar:SetValue(percent)
    ns.PaintFaceHealth(panel.face, percent, state)
    ns.Tools.Predict(panel.overlay)
    ns.PaintPriorityHost(panel.overlay, refresh)
end

local function Add(unit, id)
    if selected[unit] then return end
    selected[unit] = id
    if not ns.db.priority then return end
    if not home then
        home = CreateFrame("Frame", nil, UIParent, "SecureFrameTemplate")
        ns.MakeMovable(home, { key = "priorityPos", point = "TOP", x = 0, y = -150, secure = true })
    end
    local panel = cache[unit] or Create(unit)
    panel.home:ClearAllPoints()
    panel.home:SetPoint("TOPLEFT", 0, -#active * (HEIGHT + GAP))
    panel.home:SetWidth(WIDTH + (4 + #ns.Tools.Cleanses()) * (34 + ns.GAP))
    panel.guard:Hide()
    local class, file = UnitClass(unit)
    ns.PaintFace(panel.face, { name = (UnitName(unit)), class = class, file = file, role = UnitGroupRolesAssigned(unit) })
    ns.StyleBar(panel.healthBar)
    panel.healthBar:SetStatusBarColor(ns.PanelColor(file))
    panel.back:SetColorTexture(unpack(ns.db.colorBack))
    ns.PriorityHost(panel, unit)
    active[#active + 1] = panel
    panel.home:Show()
    Priority.Paint(unit)
end

local function Rebuild()
    for _, panel in ipairs(active) do panel.home:Hide() end
    if home then home:Hide() end
    active, selected = {}, {}
    local db = ns.db
    if not db.enabled or ns.Hidden() or ns.TestFrame() or not (db.priority or db.priorityMark) then return end
    local members, tanks = {}, {}
    for _, unit in ipairs(Units()) do
        if UnitExists(unit) then
            local id, role = UnitGUID(unit), UnitGroupRolesAssigned(unit)
            if Valid(id) then
                members[id] = unit
                if db.autoTanks and not ns.issecret(role) and role == "TANK" and #tanks < 2 then
                    tanks[#tanks + 1] = id
                end
            end
        end
    end
    for _, pin in ipairs(db.pins) do if members[pin.guid] then Add(members[pin.guid], pin.guid) end end
    for _, id in ipairs(tanks) do Add(members[id], id) end
    if #active > 0 then
        home:SetSize(active[1].home:GetWidth(), #active * (HEIGHT + GAP) - GAP)
        home:Show()
    end
end

function Priority.Sync()
    if dirty and not InCombatLockdown() then
        dirty = false
        Rebuild()
    end
    for _, panel in ipairs(active) do
        local unit = panel.unit
        if selected[unit] and UnitExists(unit) then
            if ns.IsMe(unit) then panel.art:SetAlpha(1)
            else panel.art:SetAlphaFromBoolean((UnitInRange(unit)), 1, ns.db.partyFar / 100) end
            ns.Tools.Tick(panel.overlay)
            ns.Try("healing on the health bar", ns.UpdateGlow, panel.overlay)
            local state = not UnitIsConnected(unit) and "offline" or UnitIsDeadOrGhost(unit) and "dead" or nil
            if state ~= panel.lastState then
                panel.lastState = state
                Priority.Paint(unit)
            end
        end
    end
end
