-- The look all KeepAlive windows share: dark boxes with thin green edges.

local _, ns = ...

local UI = {}
ns.UI = UI

local EDGE = { 0.28, 0.38, 0.28 }

function UI.Text(parent, font, width, justify)
    local text = parent:CreateFontString(nil, "OVERLAY", font)
    if width then text:SetWidth(width) end
    if justify then text:SetJustifyH(justify) end
    return text
end
local Text = UI.Text

local BUTTON_LOOKS = {
    plain = { edge = { 0.28, 0.38, 0.28 }, back = { 0.11, 0.15, 0.11 }, text = { 0.9, 0.9, 0.85 } },
    main = { edge = { 0.45, 0.8, 0.45 }, back = { 0.16, 0.36, 0.18 }, text = { 1, 1, 1 } },
}

-- look: "main" for what most people click next, otherwise plain.
function UI.Button(parent, label, width, onClick, look)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, 24)
    local edge = button:CreateTexture(nil, "BACKGROUND")
    edge:SetAllPoints()
    local back = button:CreateTexture(nil, "BORDER")
    back:SetPoint("TOPLEFT", 1, -1)
    back:SetPoint("BOTTOMRIGHT", -1, 1)
    local light = button:CreateTexture(nil, "HIGHLIGHT")
    light:SetAllPoints()
    light:SetColorTexture(0.6, 1, 0.6, 0.15)
    local text = Text(button, "GameFontHighlightSmall")
    text:SetPoint("CENTER")
    button:SetFontString(text)
    button:SetText(label)
    button:SetScript("OnClick", onClick)
    function button.Look(name)
        local l = BUTTON_LOOKS[name]
        edge:SetColorTexture(l.edge[1], l.edge[2], l.edge[3], 1)
        back:SetColorTexture(l.back[1], l.back[2], l.back[3], 1)
        text:SetTextColor(l.text[1], l.text[2], l.text[3])
    end
    button.Look(look or "plain")
    return button
end

-- Leafs through a long list with "size" rows, newest first: mouse wheel over the area, or two buttons at its
-- bottom. refresh() has to call Skip(count), which returns how many entries to leave out.
local WHEEL_ROWS = 3

function UI.Pager(area, size, x, y, refresh)
    local pager, count = { skipped = 0 }, 0
    local function Clamp(skipped) return math.max(0, math.min(skipped, count - size)) end
    local function Go(rows)
        local skipped = Clamp(pager.skipped + rows)
        if skipped == pager.skipped then return end
        pager.skipped = skipped
        refresh()
    end
    area:EnableMouseWheel(true)
    area:SetScript("OnMouseWheel", function(_, delta) Go(-delta * WHEEL_ROWS) end)
    pager.newer = UI.Button(area, "Newer", 60, function() Go(-size) end)
    pager.newer:SetPoint("BOTTOMLEFT", x, y)
    pager.older = UI.Button(area, "Older", 60, function() Go(size) end)
    pager.older:SetPoint("BOTTOMRIGHT", -x, y)
    pager.text = Text(area, "GameFontDisableSmall")
    pager.text:SetPoint("BOTTOM", 0, y + 5)
    local function Allow(button, on)
        button:SetHeight(19)
        button:SetShown(count > size)
        button:SetEnabled(on)
        button:SetAlpha(on and 1 or 0.4)
    end
    function pager.Skip(entries)
        count = entries
        pager.skipped = Clamp(pager.skipped)
        pager.text:SetText(count > size and ("%d to %d of %d"):format(pager.skipped + 1, math.min(count, pager.skipped + size), count) or "")
        Allow(pager.newer, pager.skipped > 0)
        Allow(pager.older, pager.skipped < count - size)
        return pager.skipped
    end
    return pager
end

function UI.Meter(parent, width, height, r, g, b)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetSize(width, height)
    bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    bar:SetStatusBarColor(r, g, b)
    bar:SetMinMaxValues(0, 1)
    local back = bar:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0, 0, 0, 0.6)
    bar.text = Text(bar, "GameFontHighlightSmall")
    bar.text:SetPoint("CENTER")
    return bar
end

-- A dark box with a thin edge. kind "Button" makes the whole box clickable.
function UI.Panel(parent, width, height, kind)
    local panel = CreateFrame(kind or "Frame", nil, parent)
    panel:SetSize(width, height)
    local edge = panel:CreateTexture(nil, "BACKGROUND")
    edge:SetAllPoints()
    edge:SetColorTexture(0.28, 0.38, 0.28, 0.9)
    local back = panel:CreateTexture(nil, "BORDER")
    back:SetPoint("TOPLEFT", 1, -1)
    back:SetPoint("BOTTOMRIGHT", -1, 1)
    back:SetColorTexture(0.08, 0.11, 0.08, 1)
    if kind == "Button" then
        local light = panel:CreateTexture(nil, "HIGHLIGHT")
        light:SetAllPoints()
        light:SetColorTexture(0.6, 1, 0.6, 0.12)
    end
    return panel
end

function UI.Icon(parent, size, texture)
    local icon = parent:CreateTexture(nil, "ARTWORK")
    icon:SetSize(size, size)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetTexture(texture)
    return icon
end

-- A window with title and close button; Escape closes it too. Not placed yet.
function UI.Window(name, title, width, height)
    local frame = CreateFrame("Frame", name, UIParent)
    frame:Hide()
    frame:SetSize(width, height)
    frame:EnableMouse(true)
    local edge = frame:CreateTexture(nil, "BACKGROUND")
    edge:SetAllPoints()
    edge:SetColorTexture(EDGE[1], EDGE[2], EDGE[3], 1)
    local back = frame:CreateTexture(nil, "BORDER")
    back:SetPoint("TOPLEFT", 1, -1)
    back:SetPoint("BOTTOMRIGHT", -1, 1)
    back:SetColorTexture(0.045, 0.065, 0.045, 1)
    local head = Text(frame, "GameFontNormalLarge")
    head:SetPoint("TOP", 0, -12)
    head:SetText(title)
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    close:SetScript("OnClick", function() frame:Hide() end)
    UISpecialFrames[#UISpecialFrames + 1] = name
    return frame
end

-- A small box over the window with one line of text: to copy it (Copy) or to paste something into it (Ask).
function UI.TextBox(parent, width)
    local box = UI.Panel(parent, width, 62)
    box:SetFrameLevel(parent:GetFrameLevel() + 30)
    box:EnableMouse(true)
    box:Hide()
    box.hint = Text(box, "GameFontNormalSmall")
    box.hint:SetPoint("TOP", 0, -10)
    local edit, answer = CreateFrame("EditBox", nil, box, "InputBoxTemplate"), nil
    edit:SetSize(width - 34, 22)
    edit:SetPoint("BOTTOMLEFT", 20, 8)
    edit:SetAutoFocus(false)
    edit:SetMaxLetters(0)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    edit:SetScript("OnEditFocusLost", function() box:Hide() end)
    edit:SetScript("OnEnterPressed", function(self)
        local call, text = answer, self:GetText()
        self:ClearFocus()
        if call then call(text) end
    end)
    box.edit = edit
    local function Open(hint, text, call)
        answer = call
        box.hint:SetText(hint)
        edit:SetText(text)
        box:Show()
        edit:SetFocus()
        edit:SetCursorPosition(0)
        edit:HighlightText()
    end
    function box.Copy(text) Open("Press Ctrl+C to copy, then Escape", text) end
    function box.Ask(hint, call) Open(hint, "", call) end
    return box
end

-- An on/off switch. It only shows a state: the row it sits on takes the click.
function UI.Switch(parent)
    local switch = CreateFrame("Frame", nil, parent)
    switch:SetSize(36, 18)
    local edge = switch:CreateTexture(nil, "BACKGROUND")
    edge:SetAllPoints()
    local back = switch:CreateTexture(nil, "BORDER")
    back:SetPoint("TOPLEFT", 1, -1)
    back:SetPoint("BOTTOMRIGHT", -1, 1)
    local knob = switch:CreateTexture(nil, "ARTWORK")
    knob:SetSize(14, 14)
    function switch.Turn(on)
        switch.on = on
        knob:ClearAllPoints()
        knob:SetPoint(on and "RIGHT" or "LEFT", on and -2 or 2, 0)
        if on then
            edge:SetColorTexture(0.45, 0.8, 0.45, 1)
            back:SetColorTexture(0.2, 0.5, 0.23, 1)
            knob:SetColorTexture(1, 1, 1, 1)
        else
            edge:SetColorTexture(0.35, 0.38, 0.35, 1)
            back:SetColorTexture(0.06, 0.07, 0.06, 1)
            knob:SetColorTexture(0.5, 0.52, 0.5, 1)
        end
    end
    return switch
end

-- Whole numbers only. onChange(number) runs on every change, also when the addon sets the value.
function UI.Slider(parent, width, low, high, onChange)
    local slider = CreateFrame("Slider", nil, parent)
    slider:SetOrientation("HORIZONTAL")
    slider:SetSize(width, 20)
    slider:EnableMouse(true)
    local track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT")
    track:SetPoint("RIGHT")
    track:SetHeight(4)
    track:SetColorTexture(0.22, 0.27, 0.22, 1)
    slider:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
    local thumb = slider:GetThumbTexture()
    thumb:SetSize(8, 16)
    thumb:SetVertexColor(0.85, 1, 0.85)
    local fill = slider:CreateTexture(nil, "BORDER")
    fill:SetPoint("LEFT")
    fill:SetPoint("RIGHT", thumb, "LEFT")
    fill:SetHeight(4)
    fill:SetColorTexture(0.35, 0.75, 0.38, 1)
    slider:SetMinMaxValues(low, high)
    slider:SetValueStep(1)
    slider:SetObeyStepOnDrag(true)
    slider:SetScript("OnValueChanged", function(_, value) onChange(math.floor(value + 0.5)) end)
    return slider
end
