-- Colors of the bars: ready-made themes, the bar style, and the helpers that put them on a bar.
-- A theme only fills in the color settings; afterwards every color can still be changed on its own.

local _, ns = ...

ns.STYLES = {
    flat = "Interface\\Buttons\\WHITE8X8",
    glossy = "Interface\\TargetingFrame\\UI-StatusBar",
    soft = "Interface\\RaidFrame\\Raid-Bar-Resource-Fill",
}

-- The first one must be the same as the defaults in KeepAlive.lua (the tests check it). White text has to stay
-- readable on the health bar, and the warnings have to stand out from it.
ns.THEMES = {
    { name = "Forest", colors = {
        colorHealth = { 0.2, 0.5, 0.2 }, colorBack = { 0.08, 0.08, 0.08 }, colorMana = { 0.2, 0.4, 0.9 }, colorGlow = { 0.75, 1, 0.75 },
        colorMissing = { 1, 0.15, 0.15 }, colorHurt = { 1, 0.75, 0.1 }, colorDanger = { 1, 0.1, 0.1 },
        colorRejuv = { 0.75, 0.45, 1 }, colorRegrowth = { 0.35, 0.9, 0.35 }, colorWild = { 1, 0.85, 0.3 } } },
    { name = "Ocean", colors = {
        colorHealth = { 0.1, 0.4, 0.58 }, colorBack = { 0.04, 0.07, 0.11 }, colorMana = { 0.35, 0.3, 0.85 }, colorGlow = { 0.65, 0.92, 1 },
        colorMissing = { 1, 0.25, 0.2 }, colorHurt = { 1, 0.8, 0.2 }, colorDanger = { 1, 0.15, 0.15 },
        colorRejuv = { 0.8, 0.55, 1 }, colorRegrowth = { 0.4, 1, 0.75 }, colorWild = { 1, 0.9, 0.45 } } },
    { name = "Ember", colors = {
        colorHealth = { 0.58, 0.3, 0.1 }, colorBack = { 0.1, 0.06, 0.04 }, colorMana = { 0.25, 0.45, 0.85 }, colorGlow = { 1, 0.88, 0.6 },
        colorMissing = { 1, 0.1, 0.4 }, colorHurt = { 1, 0.95, 0.35 }, colorDanger = { 1, 0.05, 0.35 },
        colorRejuv = { 0.85, 0.6, 1 }, colorRegrowth = { 0.6, 1, 0.4 }, colorWild = { 1, 0.95, 0.5 } } },
    { name = "Moonlight", colors = {
        colorHealth = { 0.38, 0.29, 0.6 }, colorBack = { 0.07, 0.06, 0.12 }, colorMana = { 0.2, 0.5, 0.85 }, colorGlow = { 0.9, 0.82, 1 },
        colorMissing = { 1, 0.2, 0.3 }, colorHurt = { 1, 0.8, 0.3 }, colorDanger = { 1, 0.1, 0.2 },
        colorRejuv = { 1, 0.6, 0.95 }, colorRegrowth = { 0.45, 0.95, 0.6 }, colorWild = { 1, 0.9, 0.5 } } },
    { name = "Slate", colors = {
        colorHealth = { 0.34, 0.37, 0.4 }, colorBack = { 0.05, 0.05, 0.06 }, colorMana = { 0.25, 0.4, 0.65 }, colorGlow = { 0.85, 0.9, 0.95 },
        colorMissing = { 1, 0.15, 0.15 }, colorHurt = { 1, 0.75, 0.1 }, colorDanger = { 1, 0.1, 0.1 },
        colorRejuv = { 0.75, 0.5, 1 }, colorRegrowth = { 0.4, 0.9, 0.4 }, colorWild = { 1, 0.85, 0.3 } } },
    -- For red-green color blindness: nothing depends on telling red from green.
    { name = "Color-blind", colors = {
        colorHealth = { 0.05, 0.36, 0.6 }, colorBack = { 0.06, 0.06, 0.06 }, colorMana = { 0.35, 0.55, 0.75 }, colorGlow = { 0.75, 0.9, 1 },
        colorMissing = { 1, 0.5, 0 }, colorHurt = { 0.95, 0.9, 0.25 }, colorDanger = { 1, 0.5, 0 },
        colorRejuv = { 0.9, 0.6, 0.8 }, colorRegrowth = { 0.35, 0.8, 1 }, colorWild = { 0.95, 0.9, 0.25 } } },
}

local CLOSE = 0.004 -- the color picker and the saved file round a little

local function Same(a, b)
    for i = 1, 3 do
        if math.abs(a[i] - b[i]) > CLOSE then return false end
    end
    return true
end

-- The index of the theme in use, nil for your own mix.
function ns.CurrentTheme()
    for i, theme in ipairs(ns.THEMES) do
        local all = true
        for key, color in pairs(theme.colors) do all = all and Same(ns.db[key], color) end
        if all then return i end
    end
end

function ns.Style()
    return ns.STYLES[ns.db.barStyle] or ns.STYLES.flat
end

-- The texture of a bar that is no status bar. Always a file plus a tint: SetColorTexture() on a texture that was
-- tinted before would mix two ways of coloring.
function ns.PaintFill(texture, r, g, b, alpha)
    texture:SetTexture(ns.Style())
    texture:SetVertexColor(r, g, b, alpha or 1)
end

-- Sets the style of a status bar, only when it changed.
function ns.StyleBar(bar)
    local style = ns.Style()
    if bar.styled == style then return end
    bar.styled = style
    bar:SetStatusBarTexture(style)
end
