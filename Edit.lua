-- Edit mode: the sample party (KeepAlive.lua) and a stand-in for the group bar (Bar.lua) are on screen
-- with tabs to drag them. This file only has the box at the top that explains it and ends it.

local _, ns = ...

local UI = ns.UI
local WIDTH = 440

local banner

local function Create()
    banner = UI.Panel(UIParent, WIDTH, 150)
    banner:Hide()
    banner:SetPoint("TOP", 0, -16)
    banner:SetFrameStrata("DIALOG")
    banner:EnableMouse(true)
    local title = UI.Text(banner, "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -10)
    title:SetText("KeepAlive edit mode")
    local text = UI.Text(banner, "GameFontHighlightSmall", WIDTH - 24, "CENTER")
    text:SetPoint("TOP", 0, -32)
    banner.text = text
    banner.state = UI.Text(banner, "GameFontNormalSmall", WIDTH - 24, "CENTER")
    banner.state:SetPoint("TOP", 0, -60)
    banner.sizes = {}
    for i, size in ipairs({ 5, 10, 20 }) do
        local button = UI.Button(banner, size == 5 and "Party" or "Raid of " .. size, 100, function() ns.ShowEdit(true, size) end)
        button:SetPoint("TOPLEFT", 64 + (i - 1) * 106, -80)
        banner.sizes[size] = button
    end
    local function Button(label, width, x, onClick, look)
        UI.Button(banner, label, width, onClick, look):SetPoint("BOTTOMLEFT", x, 10)
    end
    Button("Settings", 110, 34, function() ns.ToggleOptions() end)
    Button("Panels back in place", 140, 152, function() ns.Command("move reset") end)
    Button("Done", 106, 300, function() ns.ShowEdit(false) end, "main")
end

-- Runs when edit mode starts or ends and whenever a setting changes.
function ns.PaintEdit()
    local on = ns.TestFrame() ~= nil
    if on and not banner then Create() end
    if not banner then return end
    banner:SetShown(on)
    banner.text:SetText("Drag a panel to move it, click the icons to try them.\n" .. (ns.db.party
        and (ns.db.locked and "Outside edit mode your panels are locked in place." or "Outside edit mode: hold SHIFT and drag, also in a fight.")
        or "In real play the icons sit on your other party frames."))
    local size = ns.EditSize()
    for n, button in pairs(banner.sizes) do button.Look(n == size and "main" or "plain") end
    banner.state:SetText(not ns.db.enabled and "KeepAlive is switched off: you will see nothing after edit mode."
        or size > 5 and (ns.db.raidShow == "all" and "All of them are stand-ins. Sizes: settings page Raids."
            or "Switched off for real raids: settings page Raids.")
        or "Bottom row: your real spells, cast on yourself.")
end
