-- Raids of up to 20 players: the player panels stand in blocks, one per raid group, because Wild Growth heals
-- the raid group of the player you cast it on. Above each block is a strip: one click casts Wild Growth on that
-- group, and its lights show how many there are hurt.
--
-- The same grid is used three times: for the real panels, the sample raid of edit mode and raid fights in the trial.

local _, ns = ...

local UI = ns.UI
local issecret = ns.issecret
local MOST, GROUP_SIZE = 20, 5
local HEAD = 22                  -- height of the strip, with the space below it
local COLUMN_GAP, LINE_GAP = 14, 8
local WILD = ns.SPELLS[3]

local frame
local heads = {}                 -- the strips of the real raid
local panels = {}                -- unit -> panel
local lightOf = {}               -- unit -> its light on a strip
local signature, boundGroups

---------------------------------------------------------------------------------------------------
-- The grid
---------------------------------------------------------------------------------------------------

-- The space one player needs: the panel and the icons next to it.
local function Cell(simulated, everything)
    local db = ns.db
    local count, size = ns.RaidIcons(simulated, everything), db.raidSize + 2
    local cell = { width = db.raidWidth, height = db.raidHeight, x = 0, y = 0 }
    if count == 0 or db.raidSide == "inside" then return cell end
    if db.raidSide == "right" or db.raidSide == "left" then
        cell.width = cell.width + count * size
        if db.raidSide == "left" then cell.x = count * size end
    else
        cell.width, cell.height = math.max(cell.width, count * size), cell.height + size
        if db.raidSide == "top" then cell.y = size end
    end
    return cell
end

-- groups: a list of raid groups, each a list of members, with used = how many of the groups have players.
-- panelOf(member) returns the frame to place. The holder gets the size of the groups in use.
function ns.PlaceRaid(holder, groups, panelOf, strips, simulated, everything)
    local db, cell, used = ns.db, Cell(simulated, everything), math.max(1, groups.used)
    local columns, block = math.min(db.raidColumns, used), HEAD + GROUP_SIZE * (cell.height + db.raidGap) - db.raidGap
    for k, group in ipairs(groups) do
        local x = (k - 1) % columns * (cell.width + COLUMN_GAP)
        local y = -math.floor((k - 1) / columns) * (block + LINE_GAP)
        local strip = strips[k]
        strip:ClearAllPoints()
        strip:SetPoint("TOPLEFT", holder, "TOPLEFT", x, y)
        strip:SetSize(cell.width, HEAD - 2)
        for i, member in ipairs(group) do
            local panel = panelOf(member)
            panel:SetSize(db.raidWidth, db.raidHeight)
            panel:ClearAllPoints()
            panel:SetPoint("TOPLEFT", holder, "TOPLEFT", x + cell.x, y - HEAD - cell.y - (i - 1) * (cell.height + db.raidGap))
        end
    end
    holder:SetSize(columns * (cell.width + COLUMN_GAP) - COLUMN_GAP, math.ceil(used / columns) * (block + LINE_GAP) - LINE_GAP)
end

-- Everything that changes in combat goes on an ordinary child frame, so no protected frame is touched.
local function DressStrip(strip)
    local art = CreateFrame("Frame", nil, strip)
    art:SetAllPoints()
    local back = art:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0, 0, 0, 0.55)
    strip.icon = art:CreateTexture(nil, "ARTWORK")
    strip.icon:SetSize(HEAD - 4, HEAD - 4)
    strip.icon:SetPoint("LEFT", 1, 0)
    strip.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    strip.icon:SetTexture(C_Spell.GetSpellTexture(WILD.ids[1]) or WILD.icon)
    strip.cooldown = CreateFrame("Cooldown", nil, art, "CooldownFrameTemplate")
    strip.cooldown:SetAllPoints(strip.icon)
    strip.cooldown:EnableMouse(false)
    strip.cooldown:SetDrawEdge(false)
    strip.cooldown:SetDrawBling(false)
    strip.label = UI.Text(art, "GameFontNormalSmall", nil, "LEFT")
    strip.label:SetWordWrap(false)
    strip.lights = {}
    for i = 1, GROUP_SIZE do
        strip.lights[i] = ns.CreateLight(art)
        strip.lights[i]:SetSize(7, HEAD - 8)
        strip.lights[i]:SetPoint("RIGHT", -2 - (GROUP_SIZE - i) * 8, 0)
    end
    ns.AddHighlight(strip)
end

-- casts: whether a click on the strip casts Wild Growth; otherwise it is only a headline.
local function NameStrip(strip, text, casts)
    strip.icon:SetShown(casts)
    strip.cooldown:SetShown(casts)
    strip.label:ClearAllPoints()
    strip.label:SetPoint("LEFT", casts and HEAD or 4, 0)
    strip.label:SetText(text)
    strip.casts = casts
    for _, light in ipairs(strip.lights) do light:SetShown(casts) end
end
ns.NameStrip = NameStrip

-- Strips without a unit, for edit mode and the trial. onClick(k): the number of the group.
function ns.CreateSampleStrips(holder, count, onClick)
    local strips = {}
    for k = 1, count do
        local strip = CreateFrame("Button", nil, holder)
        DressStrip(strip)
        strip:SetScript("OnClick", function() if strip.casts then onClick(k) end end)
        strips[k] = strip
    end
    return strips
end

-- players: the stand-ins of this group, with health from 0 to 1.
function ns.PaintSampleStrip(strip, players)
    local color = ns.db.colorMissing
    for i, light in ipairs(strip.lights) do
        local demo = players[i]
        light:SetShown(strip.casts and demo ~= nil and not demo.deadUntil)
        if demo then
            light.color:SetColorTexture(color[1], color[2], color[3], 1)
            light.lit:SetAlpha(ns.curves.wildAt:Evaluate(demo.health))
            light.range:SetAlpha(demo.away and ns.db.far / 100 or 1)
        end
    end
end

---------------------------------------------------------------------------------------------------
-- The real raid
---------------------------------------------------------------------------------------------------

-- Who is in which raid group, as lists of unit tokens. The tokens nobody has yet fill the empty places, so
-- somebody who joins during a fight has a panel at once and moves to the right group when it is over.
local function ReadGroups()
    local count, byNumber, spare, groups = GetNumGroupMembers(), {}, {}, { known = true }
    for i = 1, MOST do
        local unit, number = "raid" .. i, nil
        if i <= count then
            number = select(3, GetRaidRosterInfo(i))
            if issecret(number) or type(number) ~= "number" then
                groups.known = false
                number = math.ceil(i / GROUP_SIZE)
            end
            byNumber[number] = byNumber[number] or { number = number }
        end
        if number and #byNumber[number] < GROUP_SIZE then
            table.insert(byNumber[number], unit)
        else
            spare[#spare + 1] = unit
        end
    end
    for number = 1, 8 do groups[#groups + 1] = byNumber[number] end
    groups.used = #groups
    local names = {}
    for k, group in ipairs(groups) do
        group.count = #group
        names[k] = group.number .. ":" .. table.concat(group, ",")
    end
    groups.key = (groups.known and "" or "?") .. table.concat(names, ";")
    for _, unit in ipairs(spare) do
        local free
        for _, group in ipairs(groups) do free = free or #group < GROUP_SIZE and group end
        if not free then
            free = {}
            groups[#groups + 1] = free
        end
        free[#free + 1] = unit
    end
    return groups
end

-- Wild Growth on the first of them who is alive. The right click tries them the other way round: a macro
-- cannot ask who is in range.
local function Macro(spell, units, backwards)
    local parts = {}
    for i = 1, #units do parts[i] = "[@" .. units[backwards and #units + 1 - i or i] .. ",help,nodead]" end
    return "/cast " .. table.concat(parts) .. " " .. spell
end

local function ShowStripTip(strip)
    if InCombatLockdown() or not strip.casts then return end
    GameTooltip:SetOwner(strip, "ANCHOR_TOP")
    GameTooltip:SetText("Wild Growth on this group", 1, 1, 1)
    GameTooltip:AddLine("Each light is a player below " .. ns.db.wildAt .. "% health.")
    GameTooltip:AddLine("Casts on the first player alive. Too far away? A right click tries the last one.")
    GameTooltip:Show()
end

local function CreateStrip()
    local strip = CreateFrame("Button", nil, nil, "SecureActionButtonTemplate")
    strip:SetParent(frame)
    strip:SetFrameStrata("MEDIUM")
    strip:SetFrameLevel(20)
    strip:RegisterForClicks("LeftButtonDown", "LeftButtonUp", "RightButtonDown", "RightButtonUp")
    strip:SetAttribute("useOnKeyDown", false)
    DressStrip(strip)
    -- Ordinary child, pre-positioned out of combat. It intercepts mouse clicks while the
    -- protected macro still names the previous roster. Never edit secure attributes in combat.
    local guard = CreateFrame("Frame", nil, strip)
    guard:SetAllPoints()
    guard:SetFrameLevel(strip:GetFrameLevel() + 8)
    guard:EnableMouse(true)
    local bg = guard:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.30, 0.12, 0.04, 1)
    local warning = UI.Text(guard, "GameFontNormalSmall")
    warning:SetPoint("CENTER")
    warning:SetText("Roster changed")
    guard:Hide()
    strip.guard = guard
    strip:SetScript("OnEnter", ShowStripTip)
    strip:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return strip
end

ns.RAID_X, ns.RAID_Y = -400, 40

local function Create()
    frame = CreateFrame("Frame", nil, UIParent, "SecureFrameTemplate")
    frame:Hide()
    for i = 1, MOST do
        local unit = "raid" .. i
        panels[unit] = ns.CreatePanel("KeepAliveRaidPanel" .. i, unit, frame, true)
    end
    ns.MakeMovable(frame, { key = "raidPos", point = "CENTER", x = ns.RAID_X, y = ns.RAID_Y, secure = true })
end

local function SetStrips(groups)
    local spell = ns.CastsOnGroups() and ns.SpellName(WILD) or nil
    boundGroups, lightOf = groups, {}
    for k = 1, #groups do heads[k] = heads[k] or CreateStrip() end
    for k, strip in ipairs(heads) do
        local group = groups[k]
        local real = group and group.number -- the others only hold places for players who may still join
        strip:SetShown(real ~= nil)
        strip.guard:SetShown(real ~= nil and not groups.known)
        if real then
            local units, mine = {}, false
            for i, unit in ipairs(group) do
                if i <= group.count then
                    if ns.IsMe(unit) then
                        mine = true
                        table.insert(units, 1, unit)
                    else
                        units[#units + 1] = unit
                    end
                end
                lightOf[unit] = spell and strip.lights[i] or nil
            end
            NameStrip(strip, "Group " .. group.number .. (mine and " (you)" or ""), spell ~= nil)
            strip:SetAttribute("type", spell and "macro" or nil)
            strip:SetAttribute("macrotext", spell and Macro(spell, units) or nil)
            strip:SetAttribute("macrotext2", spell and Macro(spell, units, true) or nil)
        end
    end
end

-- Whether the strips take the place of the Wild Growth button on the group bar.
function ns.CastsOnGroups()
    return ns.db.party and ns.db.raidHeads and ns.db.click and ns.Knows(WILD) or false
end

function ns.RaidFrame()
    return frame and frame:IsShown() and frame or nil
end

function ns.RaidPanels()
    if not frame then return {} end
    local list = {}
    for i = 1, MOST do list[i] = panels["raid" .. i] end
    return list
end

-- A strip has secure buttons with a fixed token list until combat ends. Cover
-- only affected strips with an ordinary mouse frame. Never retarget in combat.
function ns.CheckRaidRoster()
    if not (InCombatLockdown() and boundGroups and ns.RaidFrame()) then return end
    local current = IsInRaid() and GetNumGroupMembers() <= MOST and ReadGroups()
    for k, strip in ipairs(heads) do
        local old, new = boundGroups[k], current and current[k]
        if old and old.number then
            local stale = not new or not current.known or not boundGroups.known or old.number ~= new.number
                or old.count ~= new.count or table.concat(old, ",") ~= table.concat(new, ",")
            strip.guard:SetShown(stale)
        end
    end
    signature = nil
end

-- Out of combat only. Cheap enough for the ticker: nothing happens while the signature is the same.
function ns.SyncRaid()
    if InCombatLockdown() then return end
    local db = ns.db
    if not (db.enabled and db.party and ns.RaidMode() and not ns.TestFrame()) then
        if frame and frame:IsShown() then frame:Hide() end
        signature = "off"
        return
    end
    local groups = ReadGroups()
    local now = table.concat({ groups.key, ns.MyRaidUnit() or "", db.raidColumns, db.raidWidth, db.raidHeight, db.raidGap,
        db.raidSize, db.raidSide, ns.RaidIcons(), ns.CastsOnGroups() and ns.SpellName(WILD) or "-" }, ";")
    if now == signature then return end
    signature = now
    if not frame then Create() end
    SetStrips(groups)
    ns.PlaceRaid(frame, groups, function(unit) return panels[unit] end, heads)
    frame:Show()
    ns.PaintParty()
    ns.UpdateRaidCooldown()
end

-- The alpha may be secret and is handed on untouched.
function ns.PaintRaidLight(unit)
    local light = lightOf[unit]
    if light and ns.RaidFrame() and ns.Eligible(unit) then light.lit:SetAlpha(UnitHealthPercent(unit, true, ns.curves.wildAt)) end
end

-- Called by the ticker.
function ns.TickRaid()
    if not ns.RaidFrame() then return end
    local color, far = ns.db.colorMissing, ns.db.far / 100
    for unit, light in pairs(lightOf) do
        local there = ns.Eligible(unit)
        light:SetShown(there)
        if there then
            light.color:SetColorTexture(color[1], color[2], color[3], 1)
            if ns.IsMe(unit) then light.range:SetAlpha(1) else light.range:SetAlphaFromBoolean((UnitInRange(unit)), 1, far) end
            ns.PaintRaidLight(unit)
        end
    end
end

function ns.UpdateRaidCooldown()
    if not ns.RaidFrame() then return end
    local rank = ns.HighestRank(WILD)
    local duration = rank and C_Spell.GetSpellCooldownDuration(WILD.ids[rank], true)
    if not duration then return end
    for _, strip in ipairs(heads) do strip.cooldown:SetCooldownFromDurationObject(duration) end
end
