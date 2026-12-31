-- The settings window. Every control comes from the PAGES list below; nothing is written twice.

local _, ns = ...

local UI = ns.UI
local Text = UI.Text

local WIDTH, HEIGHT = 640, 600
local TOP = -48
local MENU_LEFT, MENU_WIDTH = 14, 130
local LEFT = MENU_LEFT + MENU_WIDTH + 14
local INNER = WIDTH - LEFT - 14
local PAD = 12
local ROW, TALL_ROW = 28, 42 -- without and with a line of explanation

local REJUV, REGROWTH, WILD, TOUCH = unpack(ns.SPELLS)
local BAR_WILD, BAR_TRANQ, BAR_SWIFT, BAR_INNERVATE = unpack(ns.GROUP)

-- calm: may be changed during combat, because it moves or hides nothing.
-- needs: has no effect while this other setting is off, and is dimmed then.
-- action: a button instead of a setting. themes: the pictures of the themes.
local PAGES = {
    { name = "General", cards = {
        { title = "KeepAlive",
            { key = "enabled", label = "Show KeepAlive", tip = "You can also right-click the minimap icon." },
            { key = "click", label = "Cast by clicking", tip = "A click on a spell icon casts it on that player." },
            { key = "anyCaster", label = "Count other druids' HoTs", tip = "Off: only your own HoTs count as running." },
            { key = "minimap", label = "Minimap icon", calm = true },
        },
        { title = "Place and practice",
            { key = "receive", label = "Receive fights and results", calm = true, tip = "Group chat and all whispers. Switching off clears pending messages." },
            { label = "Edit mode", tip = "Move everything and try it alone, with a sample party.",
                action = function() ns.Command("edit") end, button = function() return ns.TestFrame() and "Leave" or "Open" end },
            { key = "locked", label = "Lock panels", tip = "Off: hold SHIFT and drag a panel to move it, also in a fight.", calm = true },
            { label = "Panels back in place", tip = "Undoes every move you made.",
                action = function() ns.Command("move reset") end, button = function() return "Put back" end },
            { label = "Trials", tip = "Practice fights with a score, your stats and a spell guide.",
                action = function() ns.OpenTrial("", "fights") end, button = function() return "Open" end },
        },
    } },
    { name = "Player panels", cards = {
        { title = "KeepAlive's own player panels",
            { key = "party", label = "Use them", tip = "Off: the icons sit on your EllesmereUI or Blizzard party frames." },
            { key = "partyAlone", label = "Show them when you are alone", needs = "party" },
        },
        { title = "Size and spacing",
            { key = "partyWidth", label = "Width" },
            { key = "partyHeight", label = "Height" },
            { key = "partyGap", label = "Space between players" },
            { key = "partyPad", label = "Space inside, at the edges", calm = true },
        },
        { title = "Look",
            { key = "partyName", label = "Name", calm = true },
            { key = "partyRole", label = "Role", calm = true, choices = { { "off", "Off" }, { "icon", "Icon" }, { "text", "Text" } } },
            { key = "partyClass", label = "Class", calm = true, choices = { { "off", "Off" }, { "icon", "Icon" }, { "text", "Text" } } },
            { key = "partyHealth", label = "Health in percent", calm = true },
            { key = "partyAlpha", label = "Opacity", percent = true, calm = true },
        },
    } },
    { name = "Player icons", cards = {
        { title = "Spells next to each player",
            { key = "show_rejuv", label = "Rejuvenation", spell = REJUV },
            { key = "show_regrowth", label = "Regrowth", spell = REGROWTH },
            { key = "show_wild", label = "Wild Growth", spell = WILD },
            { key = "show_touch", label = "Healing Touch", spell = TOUCH, needs = "click" },
        },
        { title = "Right click",
            { key = "swift", label = "Swiftmend on Rejuvenation and Regrowth", needs = "click",
                tip = "Instant. Needs one of your two HoTs on that player." },
            { key = "touchRank", label = "Small Healing Touch: rank", needs = "show_touch",
                tip = "A left click casts your highest rank." },
        },
        { title = "Look",
            { key = "side", label = "Position", choices = {
                { "right", "Right" }, { "left", "Left" }, { "top", "Top" }, { "bottom", "Bottom" }, { "inside", "Inside" } } },
            { key = "size", label = "Size" },
            { key = "ghost", label = "Strength of unused icons", percent = true, calm = true, needs = "click" },
        },
    } },
    { name = "Raids", cards = {
        { title = "In a raid",
            { key = "raidShow", label = "Show", tip = "Over 20 players: your group.", choices = {
                { "all", "Everybody" }, { "group", "My group" }, { "off", "Nothing" } } },
            { label = "Sample raid", tip = "Edit mode with 10 or 20 stand-ins, to move and size the panels.",
                action = function() ns.Command("edit raid") end, button = function() return "Open" end },
        },
        { title = "Panels, one block for each raid group",
            { key = "raidColumns", label = "Groups side by side", needs = "party" },
            { key = "raidWidth", label = "Width", needs = "party" },
            { key = "raidHeight", label = "Height", needs = "party" },
            { key = "raidGap", label = "Space between players", needs = "party" },
            { key = "raidHealth", label = "Health in percent", calm = true, needs = "party" },
        },
        { title = "Icons",
            { key = "raidHeads", label = "Wild Growth button above each group", spell = WILD, needs = "party" },
            { key = "raidTouch", label = "Healing Touch next to each player", spell = TOUCH, needs = "click" },
            { key = "raidWild", label = "Wild Growth next to each player", spell = WILD },
            { key = "raidSide", label = "Position", choices = {
                { "right", "Right" }, { "left", "Left" }, { "top", "Top" }, { "bottom", "Bottom" }, { "inside", "Inside" } } },
            { key = "raidSize", label = "Size" },
        },
    } },
    { name = "Warnings", cards = {
        { title = "A HoT is missing",
            { key = "rejuv", label = "Rejuvenation: warn below", percent = true, calm = true, needs = "show_rejuv" },
            { key = "regrowth", label = "Regrowth: warn below", percent = true, calm = true, needs = "show_regrowth" },
            { key = "colorMissing", label = "Color", color = true, calm = true },
        },
        { title = "Border: a player is hurt",
            { key = "hurt", label = "Show below", percent = true, calm = true },
            { key = "colorHurt", label = "Color", color = true, calm = true },
        },
        { title = "Border: a player is in danger",
            { key = "danger", label = "Show below", percent = true, calm = true },
            { key = "colorDanger", label = "Color", color = true, calm = true },
        },
        { title = "A player is out of range",
            { key = "farSign", label = "Symbol next to the player", calm = true, tip = "The Sprint icon: you have to get closer." },
            { key = "partyFar", label = "Strength of the player panel", percent = true, calm = true, needs = "party" },
            { key = "far", label = "Strength of the warnings and lights", percent = true, calm = true },
        },
    } },
    { name = "Healing to come", cards = {
        { title = "On the HoT icon",
            { key = "number", label = "Number", choices = {
                { "healing", "Healing left" }, { "seconds", "Seconds left" }, { "off", "Nothing" } } },
        },
        { title = "On the health bar",
            { key = "glow", label = "Lighter stretch", calm = true, tip = "Shows how far your HoTs will still fill the bar." },
            { key = "splitBloom", label = "Show Bloom separately", needs = "glow",
                tip = "Gold marks the final heal. Turning this off keeps it in the total." },
            { key = "glowAlpha", label = "Strength", percent = true, calm = true, needs = "glow" },
            { key = "colorGlow", label = "Color", color = true, needs = "glow" },
        },
        { title = "At the bottom of the frame",
            { key = "strips", label = "Thin lines", tip = "One line per HoT. The longer it is, the more healing is still to come." },
        },
    } },
    { name = "Group bar", cards = {
        { title = "Buttons",
            { key = "barAlone", label = "Show them when you are alone", tip = "Off: the group bar only appears in a group." },
            { key = "barSize", label = "Size" },
            { key = "barWild", label = "Wild Growth", spell = BAR_WILD },
            { key = "wildOn", label = "This button casts on", tip = "Icons next to players: always that player.", needs = "barWild", choices = { { "player", "Me" }, { "target", "My target" } } },
            { key = "barTranq", label = "Tranquility", spell = BAR_TRANQ },
            { key = "barSwift", label = "Swiftmend", spell = BAR_SWIFT },
            { key = "barInnervate", label = "Innervate on yourself", spell = BAR_INNERVATE },
        },
        { title = "Your mana",
            { key = "barMana", label = "Show it as a bar" },
            { key = "barManaText", label = "Text", calm = true, needs = "barMana", choices = {
                { "off", "Off" }, { "percent", "Percent" }, { "value", "Value" }, { "both", "Both" } } },
            { key = "barManaWord", label = "The word \"Mana\" in front", calm = true, needs = "barMana",
                tip = "Left out when the group bar is too narrow for it." },
        },
        { title = "Lights above the buttons, one per player",
            { key = "wildAt", label = "Wild Growth: lit below", percent = true, calm = true, needs = "barWild" },
            { key = "tranqAt", label = "Tranquility: lit below", percent = true, calm = true, needs = "barTranq" },
        },
    } },
    { name = "Colors", cards = {
        { title = "Themes: one click sets all colors, also those of the warnings",
            { label = "Themes", themes = true },
        },
        { title = "Bars",
            { key = "barStyle", label = "Style", choices = { { "flat", "Flat" }, { "glossy", "Glossy" }, { "soft", "Soft" } } },
            { key = "partyColor", label = "Health bars", calm = true, needs = "party", choices = { { "green", "One color" }, { "class", "Class color" } } },
            { key = "colorHealth", label = "Color of the health bars", color = true, calm = true },
            { key = "colorBack", label = "Color behind them", color = true, calm = true },
            { key = "colorMana", label = "Your mana", color = true, calm = true, needs = "barMana" },
        },
        { title = "Thin lines for the HoTs",
            { key = "colorRejuv", label = "Rejuvenation", color = true, spell = REJUV, needs = "strips" },
            { key = "colorRegrowth", label = "Regrowth", color = true, spell = REGROWTH, needs = "strips" },
            { key = "colorWild", label = "Wild Growth", color = true, spell = WILD, needs = "strips" },
        },
    } },
    { name = "Healing tools", cards = {
        { title = "During a fight",
            { key = "cleanse", label = "Curse and poison icons",
                tip = "Purple for curses, green for poison. Click to cast uses known cures." },
            { key = "recentHits", label = "Recent damage",
                tip = "An orange line fades over two seconds after a hit." },
            { key = "incoming", label = "Incoming heals from others",
                tip = "A cyan strip shows what other healers are casting on this player." },
        },
        { title = "Your spells",
            { key = "ownHots", label = "Mark my HoTs",
                tip = "A teal dot identifies your own spells, even with all casters shown." },
            { key = "bloomCue", label = "Bloom countdown",
                tip = "A gold ring marks the final three seconds of a HoT with Bloom." },
            { key = "swiftCue", label = "Swiftmend prerequisite",
                tip = "A small icon marks your eligible HoTs. Check cooldown separately." },
        },
    } },
    { name = "Priority", cards = {
        { title = "Tanks and pinned players",
            { key = "priority", label = "Show a separate priority panel",
                tip = "Large icons with timers. Shift-drag to move when unlocked." },
            { key = "priorityMark", label = "Mark priority players on normal frames",
                tip = "Only you see these stars. This also works without the panel." },
            { key = "autoTanks", label = "Include up to two tanks",
                tip = "Use the tank role in your displayed group, alongside your pins." },
        },
        { title = "Saved pins   •   Only shown while the player is in your group",
            { label = "Pin current target", button = function() return "Pin" end,
                action = function() ns.Priority.PinTarget() end },
        },
    } },
    { name = "Fight review", cards = {
        { title = "My healing   •   Open a group fight to review it",
            { key = "deathReview", label = "Death timelines and practice",
                tip = "Review the last 15 seconds of hits and your casts before a death." },
            { key = "manaReview", label = "Mana and spell efficiency",
                tip = "Estimate spell costs, early refreshes and time left at this pace." },
        },
        { title = "Storage and sharing",
            { label = "Local history", info = true, tip = "Keep notes for 60 fights on this PC. Shared codes omit them." },
            { label = "Turning a review off", info = true, tip = "Hides saved notes and stops that review for new fights." },
        },
    } },
}

local pinCard = PAGES[#PAGES - 1].cards[2]
for i = 1, 4 do
    pinCard[#pinCard + 1] = {
        label = "Pin " .. i,
        describe = function()
            local pin = ns.db.pins[i]
            return i .. "    " .. (pin and pin.name or "Empty")
        end,
        button = function() return ns.db.pins[i] and "Remove" or "—" end,
        action = function() ns.Priority.Remove(i) end,
    }
end

local window
local controls = {}
local refreshing = false

ns.CALM = {}
for _, page in ipairs(PAGES) do
    for _, card in ipairs(page.cards) do
        for _, option in ipairs(card) do
            if option.calm and option.key then ns.CALM[option.key] = true end
        end
    end
end

-- Changes a setting and shows the result; a refused change puts the control back.
local function Set(key, value)
    if refreshing then return end
    ns.SetOption(key, value)
    ns.RefreshOptions()
end

---------------------------------------------------------------------------------------------------
-- Controls: each builder fills the right side of a row and returns the function that shows the value
---------------------------------------------------------------------------------------------------

local function BuildToggle(row, option)
    local switch = UI.Switch(row)
    switch:SetPoint("RIGHT", -PAD, 0)
    row:SetScript("OnClick", function() Set(option.key, not ns.db[option.key]) end)
    row.control = row
    return function() switch.Turn(ns.db[option.key]) end
end

local function BuildSlider(row, option)
    local value = Text(row, "GameFontNormal")
    value:SetPoint("RIGHT", -PAD, 0)
    local function Write(n) value:SetText(option.percent and n .. "%" or n) end
    local limits = ns.LIMITS[option.key]
    local slider = UI.Slider(row, 160, limits[1], limits[2], function(n)
        Write(n)
        if n ~= ns.db[option.key] then Set(option.key, n) end
    end)
    slider:SetPoint("RIGHT", -PAD - 48, 0)
    row.control = slider
    return function()
        slider:SetValue(ns.db[option.key])
        Write(ns.db[option.key])
    end
end

local function BuildChoice(row, option)
    local width = #option.choices > 3 and 54 or 88
    local buttons = {}
    for i, choice in ipairs(option.choices) do
        local button = UI.Button(row, choice[2], width, function() Set(option.key, choice[1]) end)
        button:SetSize(width, 20)
        button:SetPoint("RIGHT", -PAD - (#option.choices - i) * (width + 3), 0)
        buttons[i] = button
    end
    row.control = buttons
    return function()
        for i, choice in ipairs(option.choices) do
            buttons[i].Look(ns.db[option.key] == choice[1] and "main" or "plain")
        end
    end
end

local function BuildColor(row, option)
    local swatch = CreateFrame("Button", nil, row)
    swatch:SetSize(44, 18)
    swatch:SetPoint("RIGHT", -PAD, 0)
    local edge = swatch:CreateTexture(nil, "BACKGROUND")
    edge:SetAllPoints()
    edge:SetColorTexture(0.6, 0.6, 0.6, 1)
    local fill = swatch:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMRIGHT", -1, 1)
    swatch:SetScript("OnClick", function()
        local old = ns.db[option.key]
        ColorPickerFrame:SetupColorPickerAndShow({
            r = old[1], g = old[2], b = old[3], hasOpacity = false,
            swatchFunc = function() Set(option.key, { ColorPickerFrame:GetColorRGB() }) end,
            cancelFunc = function() Set(option.key, old) end,
        })
    end)
    row.control = swatch
    return function()
        local c = ns.db[option.key]
        fill:SetColorTexture(c[1], c[2], c[3], 1)
    end
end

local function BuildAction(row, option)
    local button = UI.Button(row, option.button(), 80, option.action)
    button:SetPoint("RIGHT", -PAD, 0)
    row.control = button
    return function() button:SetText(option.button()) end
end

-- A small picture of the bars in the theme's own colors.
local THEME_COLUMNS, THEME_HEIGHT, THEME_GAP = 3, 44, 6

local function CreateThemeTile(row, index, theme)
    local c = theme.colors
    local width = (INNER - 2 * PAD - (THEME_COLUMNS - 1) * THEME_GAP) / THEME_COLUMNS
    local tile = UI.Panel(row, width, THEME_HEIGHT, "Button")
    local column, line = (index - 1) % THEME_COLUMNS, math.floor((index - 1) / THEME_COLUMNS)
    tile:SetPoint("TOPLEFT", PAD + column * (width + THEME_GAP), -2 - line * (THEME_HEIGHT + THEME_GAP))
    tile:SetScript("OnClick", function()
        ns.UseTheme(index)
        ns.RefreshOptions()
    end)
    local bar = width - 12
    local function Piece(layer, x, y, w, h, color, alpha)
        local piece = tile:CreateTexture(nil, layer)
        piece:SetPoint("TOPLEFT", 6 + x, -y)
        piece:SetSize(w, h)
        piece:SetColorTexture(color[1], color[2], color[3], alpha or 1)
        return piece
    end
    Piece("ARTWORK", 0, 22, bar, 12, c.colorBack)
    Piece("OVERLAY", 0, 22, bar * 0.55, 12, c.colorHealth)
    Piece("OVERLAY", bar * 0.55, 22, bar * 0.2, 12, c.colorGlow, 0.45)
    Piece("OVERLAY", bar - 12, 22, 12, 12, c.colorDanger)
    Piece("OVERLAY", bar - 25, 22, 12, 12, c.colorHurt)
    Piece("OVERLAY", 0, 36, bar, 3, c.colorMana)
    tile.name = Text(tile, "GameFontHighlightSmall")
    tile.name:SetPoint("TOPLEFT", 6, -6)
    tile.name:SetText(theme.name)
    tile.mark = Text(tile, "GameFontNormalSmall")
    tile.mark:SetPoint("TOPRIGHT", -6, -6)
    tile.mark:SetText("in use")
    return tile
end

local function BuildThemes(row)
    row.control = {}
    for i, theme in ipairs(ns.THEMES) do row.control[i] = CreateThemeTile(row, i, theme) end
    return function()
        local current = ns.CurrentTheme()
        for i, tile in ipairs(row.control) do tile.mark:SetShown(i == current) end
    end
end

---------------------------------------------------------------------------------------------------
-- Pages
---------------------------------------------------------------------------------------------------

local function CreateRow(card, option, y)
    local height = option.themes and math.ceil(#ns.THEMES / THEME_COLUMNS) * (THEME_HEIGHT + THEME_GAP) or option.tip and TALL_ROW or ROW
    local build = option.themes and BuildThemes or option.action and BuildAction or option.choices and BuildChoice or option.color and BuildColor
        or ns.LIMITS[option.key] and BuildSlider or BuildToggle
    if option.info then build = nil end
    local row = CreateFrame(build == BuildToggle and "Button" or "Frame", nil, card)
    row:SetSize(INNER - 2, height)
    row:SetPoint("TOPLEFT", 1, y)
    if build == BuildToggle then
        local light = row:CreateTexture(nil, "HIGHLIGHT") -- the whole row can be clicked
        light:SetAllPoints()
        light:SetColorTexture(0.6, 1, 0.6, 0.07)
    end
    local x = PAD
    if option.spell then
        local icon = UI.Icon(row, 18, C_Spell.GetSpellTexture(option.spell.ids[1]) or option.spell.icon)
        icon:SetPoint("LEFT", PAD, 0)
        x = PAD + 26
    end
    local label = Text(row, "GameFontHighlight")
    label:SetText(option.themes and "" or option.label)
    if option.tip then
        label:SetPoint("TOPLEFT", x, -6)
        local tip = Text(row, "GameFontDisableSmall")
        tip:SetPoint("TOPLEFT", x, -23)
        tip:SetText(option.tip)
    else
        label:SetPoint("LEFT", x, 0)
    end
    if not build then return row, height end
    local show = build(row, option)
    controls[#controls + 1] = function()
        show()
        if option.describe then label:SetText(option.describe()) end
        row:SetAlpha((not option.needs or ns.db[option.needs]) and 1 or 0.4)
    end
    return row, height
end

local function CreatePage(frame, page)
    local box = CreateFrame("Frame", nil, frame)
    box:SetAllPoints()
    local top = TOP
    for _, entry in ipairs(page.cards) do
        local card = UI.Panel(box, INNER, 10)
        card:SetPoint("TOPLEFT", LEFT, top)
        local title = Text(card, "GameFontNormal")
        title:SetPoint("TOPLEFT", PAD, -9)
        title:SetText(entry.title)
        local y = -28
        for _, option in ipairs(entry) do
            local row, height = CreateRow(card, option, y)
            frame.rows[option.key or option.label] = row
            y = y - height
        end
        card:SetHeight(6 - y)
        top = top - (6 - y) - 10
    end
    box.bottom = top + 10 -- the tests check that every page ends above the buttons at the bottom
    return box
end

local function CreateWindow()
    local frame = UI.Window("KeepAliveOptions", "KeepAlive Settings", WIDTH, HEIGHT)
    frame:SetPoint("CENTER", 190, -56) -- leaves room for the sample party on the left and the edit box above
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)

    frame.version = Text(frame, "GameFontHighlightSmall")
    frame.version:SetPoint("TOPLEFT", MENU_LEFT, -16)
    frame.version:SetText(ns.VersionLabel())

    frame.rows, frame.pages, frame.menu = {}, {}, {}
    local function Open(index)
        for i, box in ipairs(frame.pages) do
            box:SetShown(i == index)
            frame.menu[i].Look(i == index and "main" or "plain")
        end
    end
    for i, page in ipairs(PAGES) do
        frame.pages[i] = CreatePage(frame, page)
        local button = UI.Button(frame, page.name, MENU_WIDTH, function() Open(i) end)
        button:SetSize(MENU_WIDTH, 28)
        button:SetPoint("TOPLEFT", MENU_LEFT, TOP - (i - 1) * 33)
        frame.menu[i] = button
    end
    Open(1)

    local edit = UI.Button(frame, "Edit mode", MENU_WIDTH, function() ns.Command("edit") end, "main")
    edit:SetPoint("BOTTOMLEFT", MENU_LEFT, 14)
    frame.edit = edit
    controls[#controls + 1] = function() edit:SetText(ns.TestFrame() and "Leave edit mode" or "Edit mode") end
    local hint = Text(frame, "GameFontDisableSmall")
    hint:SetPoint("BOTTOMLEFT", LEFT, 20)
    hint:SetText("Changes apply at once. Most of them have to wait during combat.")

    -- Two clicks, so nobody loses their settings by accident.
    local armed = 0
    local reset
    local function Disarm()
        armed = 0
        reset:SetText("Reset all")
    end
    reset = UI.Button(frame, "Reset all", 88, function()
        if GetTime() < armed then
            Disarm()
            ns.Command("reset")
        else
            armed = GetTime() + 3
            reset:SetText("Click again")
            C_Timer.After(3, Disarm)
        end
    end)
    reset:SetPoint("BOTTOMRIGHT", -14, 14)
    return frame
end

function ns.RefreshOptions()
    if not window or refreshing then return end
    refreshing = true
    for _, show in ipairs(controls) do ns.Try("settings window", show) end
    refreshing = false
end

function ns.HideOptions()
    if window and window:IsShown() then window:Hide() return true end
end

function ns.ToggleOptions()
    if not window then
        local ok, frame = ns.Try("settings window", CreateWindow)
        if not ok then return end
        window = frame
    end
    if window:IsShown() then
        window:Hide()
        return
    end
    window:Show()
    ns.RefreshOptions()
end

-- An entry in the game's own options list, with a button that opens the window.
function ns.RegisterOptions()
    if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
    local panel = CreateFrame("Frame")
    panel:Hide()
    local text = Text(panel, "GameFontHighlight")
    text:SetPoint("TOPLEFT", 16, -16)
    text:SetText("KeepAlive has its own window. You can also open it with /keepalive.")
    UI.Button(panel, "Open KeepAlive settings", 180, function() ns.ToggleOptions() end):SetPoint("TOPLEFT", 16, -42)
    Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(panel, "KeepAlive"))
end

-- Named in the TOC: the entry in the addon list at the minimap.
function KeepAlive_OnAddonCompartmentClick()
    ns.Command("")
end
