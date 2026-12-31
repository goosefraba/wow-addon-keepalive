-- Moving panels: hold SHIFT and drag, until the panels are locked. In edit mode a plain drag works too.
--
-- While SHIFT is down an invisible handle lies over each panel and takes the mouse, so a drag may start
-- anywhere, also on an icon.
--
-- In a fight the game does not let an addon move a panel with protected buttons. Blizzard's own secure
-- code may: it runs the few lines in GRIP when the mouse goes down and up on a second, protected handle, the grip. It can
-- only act at these two moments, so the panel jumps to its new place when you let go; until then an outline follows the mouse.

local _, ns = ...

local handles = {}
local moved = false -- a panel was moved during combat, its place is tidied up afterwards

-- dx, dy: where on the panel it was grabbed; set while the mouse is down.
local GRIP = {
    ["_onstate-shift"] = [[
        held = newstate == "down"
        if held then
            dx = nil
            self:Show()
        elseif not dx then
            self:Hide()
        end
    ]],
    _onmousedown = [[
        if button ~= "LeftButton" then return end
        local x, y = self:GetMousePosition()
        dx, dy = (x or 0.5) * self:GetWidth(), (y or 0.5) * self:GetHeight()
    ]],
    _onmouseup = [[
        if button ~= "LeftButton" or not dx then return end
        local panel = self:GetFrameRef("panel")
        panel:ClearAllPoints()
        panel:SetPoint("BOTTOMLEFT", "$cursor", -dx, -dy)
        dx = nil
        if not held then self:Hide() end
    ]],
}

local function Place(handle)
    local pos, panel = ns.db[handle.key], handle.panel
    if not handle.point then return end -- SyncBar places the group bar
    panel:ClearAllPoints()
    if pos then
        panel:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", pos.x, pos.y)
    else
        panel:SetPoint(handle.point, handle.x, handle.y)
    end
end

-- The real panels and their stand-ins in edit mode share their places.
local function PlaceAll()
    for _, handle in ipairs(handles) do Place(handle) end
    ns.SyncBar(true)
end

local function Remember(handle)
    local x, y = handle.panel:GetLeft(), handle.panel:GetBottom()
    if not x or not y or ns.issecret(x) or ns.issecret(y) then return end
    ns.db[handle.key] = { x = math.floor(x + 0.5), y = math.floor(y + 0.5) }
end

---------------------------------------------------------------------------------------------------
-- Out of combat: the panel follows the mouse
---------------------------------------------------------------------------------------------------

local function Drop(handle)
    if not handle.moving then return end
    handle.moving = false
    handle.panel:StopMovingOrSizing()
    if InCombatLockdown() then return end
    Remember(handle)
    PlaceAll()
end

local function UpdateHandles()
    local ready = IsShiftKeyDown() and not InCombatLockdown() and (not ns.db.locked or ns.TestFrame())
    for _, handle in ipairs(handles) do
        -- Letting go of SHIFT during a drag does not drop the panel.
        handle:SetShown(handle.moving or (ready and handle.panel:IsVisible()) or false)
    end
end

local function Grab(handle, button)
    if button ~= "LeftButton" or InCombatLockdown() then return end
    handle.moving = true
    handle.panel:StartMoving()
end

local function Release(handle)
    Drop(handle)
    UpdateHandles()
end

-- A plain drag on this part moves the panel; clicks on it still work.
local function DragBy(handle, part)
    part:RegisterForDrag("LeftButton")
    part:SetScript("OnDragStart", function() Grab(handle, "LeftButton") end)
    part:SetScript("OnDragStop", function() Release(handle) end)
end

-- A tab that is there whenever its panel is.
local function CreateTab(handle, label, below)
    local tab = ns.UI.Panel(handle.panel, 100, 18)
    if below then
        tab:SetPoint("TOPLEFT", handle.panel, "BOTTOMLEFT", 0, -2)
    else
        tab:SetPoint("BOTTOMLEFT", handle.panel, "TOPLEFT", 0, 4)
    end
    local tint = tab:CreateTexture(nil, "ARTWORK")
    tint:SetAllPoints()
    tint:SetColorTexture(0.3, 0.8, 0.35, 0.35)
    local text = ns.UI.Text(tab, "GameFontHighlightSmall")
    text:SetPoint("CENTER")
    text:SetText(label)
    tab:EnableMouse(true)
    tab:SetScript("OnEnter", function() tint:SetColorTexture(0.3, 0.8, 0.35, 0.7) end)
    tab:SetScript("OnLeave", function() tint:SetColorTexture(0.3, 0.8, 0.35, 0.35) end)
    tab:SetScript("OnMouseDown", function(_, button) Grab(handle, button) end)
    tab:SetScript("OnMouseUp", function() Release(handle) end)
    handle.tab = tab
end

---------------------------------------------------------------------------------------------------
-- In combat: an outline follows the mouse, the secure code moves the panel at the end
---------------------------------------------------------------------------------------------------

local outline

local function CreateOutline()
    outline = CreateFrame("Frame", nil, UIParent)
    outline:Hide()
    outline:SetFrameStrata("TOOLTIP")
    outline:SetClampedToScreen(true)
    local tint = outline:CreateTexture(nil, "OVERLAY")
    tint:SetAllPoints()
    tint:SetColorTexture(0.5, 1, 0.5, 0.35)
    outline:SetScript("OnUpdate", function(self)
        local x, y = GetCursorPosition()
        local scale = UIParent:GetEffectiveScale()
        self:ClearAllPoints()
        self:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / scale - self.dx, y / scale - self.dy)
    end)
end

local function ShowOutline(panel)
    if not outline then CreateOutline() end
    local width, height, left, bottom = panel:GetWidth(), panel:GetHeight(), panel:GetLeft(), panel:GetBottom()
    if ns.issecret(width) or ns.issecret(height) or ns.issecret(left) or ns.issecret(bottom) or not left or not bottom then return end
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    outline.dx, outline.dy = x / scale - left, y / scale - bottom
    outline:SetSize(width, height)
    outline:Show()
end

local function CreateGrip(handle)
    local grip = CreateFrame("Frame", nil, handle.panel, "SecureHandlerMouseUpDownTemplate,SecureHandlerStateTemplate")
    grip:Hide()
    grip:SetAllPoints()
    grip:SetFrameStrata("HIGH") -- above the spell buttons, below the handle
    grip:EnableMouse(true)
    grip:SetFrameRef("panel", handle.panel)
    for name, code in pairs(GRIP) do grip:SetAttribute(name, code) end
    grip:HookScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then ns.Try("moving panels", ShowOutline, handle.panel) end
    end)
    grip:HookScript("OnMouseUp", function(_, button)
        if button ~= "LeftButton" then return end
        if outline then outline:Hide() end
        ns.Try("moving panels", Remember, handle)
        moved = true
    end)
    handle.grip = grip
end

-- Called by the ticker and after every change of a setting.
function ns.SyncMoves()
    if InCombatLockdown() then return end
    if moved then
        moved = false
        PlaceAll()
    end
    for _, handle in ipairs(handles) do
        if handle.grip and handle.locked ~= ns.db.locked then
            handle.locked = ns.db.locked
            if handle.locked then
                UnregisterStateDriver(handle.grip, "shift")
                handle.grip:Hide()
            else
                RegisterStateDriver(handle.grip, "shift", "[mod:shift] down; up")
            end
        end
    end
end

---------------------------------------------------------------------------------------------------

-- place: key (the setting that remembers it), point, x, y (default place), secure (holds protected buttons and
-- can be moved in a fight; must be a SecureFrameTemplate), label (adds a tab, for edit mode), below (the tab goes
-- below), drag (parts that move it with a plain drag).
function ns.MakeMovable(panel, place)
    panel:SetMovable(true)
    panel:SetClampedToScreen(true)
    local handle = CreateFrame("Frame", nil, UIParent)
    handle:Hide()
    handle.panel, handle.key, handle.point, handle.x, handle.y = panel, place.key, place.point, place.x, place.y
    handle:SetFrameStrata("DIALOG")
    handle:SetAllPoints(panel)
    handle:EnableMouse(true)
    local tint = handle:CreateTexture(nil, "OVERLAY")
    tint:SetAllPoints()
    tint:SetColorTexture(0.5, 1, 0.5, 0.2)
    tint:Hide()
    handle:SetScript("OnEnter", function() tint:Show() end)
    handle:SetScript("OnLeave", function() tint:Hide() end)
    handle:SetScript("OnMouseDown", function(_, button) Grab(handle, button) end)
    handle:SetScript("OnMouseUp", function() Release(handle) end)
    handles[#handles + 1] = handle
    if place.label then CreateTab(handle, place.label, place.below) end
    for _, part in ipairs(place.drag or {}) do DragBy(handle, part) end
    if place.secure then CreateGrip(handle) end
    Place(handle)
end

-- Also runs at the very start of a fight, while protected frames may still be touched.
function ns.StopMoving()
    for _, handle in ipairs(handles) do
        Drop(handle)
        handle:Hide()
    end
end

function ns.ResetPositions()
    ns.StopMoving()
    ns.db.priorityPos = false
    ns.db.barPos, ns.db.partyPos, ns.db.raidPos, ns.db.trialPos = false, false, false, false
    PlaceAll()
end

function ns.ToggleLock()
    ns.SetOption("locked", not ns.db.locked)
    ns.RefreshOptions()
    UpdateHandles()
    ns.Print((ns.db.locked and "panels locked." or "panels unlocked: hold SHIFT and drag them.")
        .. (InCombatLockdown() and " Counts from the end of this fight." or ""))
end

local shift = CreateFrame("Frame")
shift:RegisterEvent("MODIFIER_STATE_CHANGED")
shift:SetScript("OnEvent", function()
    if ns.db then ns.Try("moving panels", UpdateHandles) end
end)
