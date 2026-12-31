-- The icon at the minimap. Left click: menu. Right click: KeepAlive on or off. Drag: move it around.

local _, ns = ...

local SIZE = 31
local EDGE = 5 -- how far outside the minimap's edge its middle sits
local ICON = "Interface\\Icons\\Spell_Nature_Rejuvenation"

local button

local function Place()
    local angle = math.rad(ns.db.minimapAngle)
    local x, y = math.cos(angle), math.sin(angle)
    local w, h = Minimap:GetWidth() / 2 + EDGE, Minimap:GetHeight() / 2 + EDGE
    -- Addons that make the minimap square provide this function.
    local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
    if shape ~= "ROUND" then
        local reach = math.max(math.abs(x), math.abs(y))
        x, y = x / reach, y / reach
    end
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x * w, y * h)
end

local function FollowMouse()
    local x, y = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    local middleX, middleY = Minimap:GetCenter()
    ns.db.minimapAngle = math.floor(math.deg(math.atan2(y / scale - middleY, x / scale - middleX)) % 360)
    Place()
end

local function Toggle()
    ns.Command(ns.db.enabled and "off" or "on")
end

local function OpenMenu(owner)
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle("KeepAlive")
        root:CreateButton(ns.db.enabled and "Turn off" or "Turn on", Toggle)
        root:CreateButton(ns.TestFrame() and "Leave edit mode" or "Edit mode", function() ns.Command("edit") end)
        root:CreateCheckbox("Lock panels", function() return ns.db.locked end, ns.ToggleLock)
        root:CreateButton("Settings", function() ns.ToggleOptions() end)
        root:CreateButton("My healing", function() ns.ToggleHealing(true) end)
        root:CreateButton("Trials", function() ns.OpenTrial("", "fights") end)
    end)
end

local function ShowTip(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    GameTooltip:SetText("KeepAlive", 1, 1, 1)
    GameTooltip:AddLine(ns.db.enabled and "On" or "Off")
    GameTooltip:AddLine("Left click: menu")
    GameTooltip:AddLine("Right click: turn " .. (ns.db.enabled and "off" or "on"))
    GameTooltip:AddLine("Drag: move this icon")
    GameTooltip:Show()
end

local function Create()
    button = CreateFrame("Button", "KeepAliveMinimapButton", Minimap)
    button:SetSize(SIZE, SIZE)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    local back = button:CreateTexture(nil, "BACKGROUND")
    back:SetSize(24, 24)
    back:SetPoint("CENTER")
    back:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(18, 18)
    button.icon:SetPoint("CENTER")
    button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button.icon:SetTexture(ICON)
    local ring = button:CreateTexture(nil, "OVERLAY")
    ring:SetSize(53, 53)
    ring:SetPoint("TOPLEFT")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")

    button:SetScript("OnClick", function(self, mouse)
        GameTooltip:Hide()
        if mouse == "RightButton" then Toggle() else ns.Try("minimap menu", OpenMenu, self) end
    end)
    button:SetScript("OnDragStart", function(self)
        GameTooltip:Hide()
        self:SetScript("OnUpdate", FollowMouse)
    end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    button:SetScript("OnEnter", ShowTip)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Runs whenever a setting changes: shows or hides the icon, grey while KeepAlive is off.
function ns.SyncMinimap()
    if not button then
        if not ns.db.minimap then return end
        Create()
    end
    button:SetShown(ns.db.minimap)
    button.icon:SetDesaturated(not ns.db.enabled)
    Place()
end
