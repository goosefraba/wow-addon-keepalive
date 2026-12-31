import pathlib
d=pathlib.Path(r'C:\Users\Berni\AppData\Local\Temp\claude\s\316025263696\scratchpad'); m=(d/'mut10.py').read_text(encoding='utf-8'); i=m.index('M='); j=m.index('def one')
M=[('Raid.lua','number = select(3, GetRaidRosterInfo(i))','number = math.ceil(i / 5)'),
('Raid.lua','if db.raidSide == "left" then cell.x','if false then cell.x'),
('Raid.lua','table.insert(units, 1, unit)','units[#units + 1] = unit'),
('Raid.lua','if i <= group.count then','if true then'),
('Raid.lua','and not ns.TestFrame()) then','and true) then'),
('Raid.lua','if ns.IsMe(unit) then light.range','if false then light.range'),
('Raid.lua','        light:SetShown(there)\n','        light:SetShown(true)\n'),
('Raid.lua','ns.db.party and ns.db.raidHeads','ns.db.raidHeads'),
('KeepAlive.lua','    if InCombatLockdown() then return end\n    local all','    local all'),
('KeepAlive.lua','local button = host.raid == raid and found[unit]','local button = found[unit]'),
('KeepAlive.lua','and not tooMany then','then'),
('KeepAlive.lua','fits = all and GetNumGroupMembers() <= #RAID','fits = all'),
('KeepAlive.lua','if issecret(index) then return end',''),
('KeepAlive.lua','(host.demo.group or 1) == (group or 1)','true'),
('KeepAlive.lua','local raid = not unit and ns.RaidMode()','local raid = false'),
('KeepAlive.lua','if ns.RaidMode() then\n        for group','if false then\n        for group'),
('KeepAlive.lua','if raid then Try("raid panels", ns.PaintRaidLight, unit) else','if not raid then'),
('KeepAlive.lua','ns.RaidMode() and editSize == 5 and','false and'),
('Count.lua','    dead.player = IsDead("player") -- in','    -- in'),
('Count.lua','    if not IsInRaid() then return ns.PARTY end','    do return ns.PARTY end'),
('Party.lua','if not ns.IsMe(unit) then panel.art','if unit ~= "player" then panel.art'),
('Party.lua','    if ns.RaidMode() then return ns.RaidPanels() end\n',''),
('Bar.lua','    if ns.RaidFrame() then return ns.RaidFrame() end\n',''),
('Bar.lua','and not (ns.RaidMode() and button.spell.single)',''),
('Move.lua','ns.db.raidPos, ns.db.trialPos = false, false, false, false','ns.db.trialPos = false, false, false')]
(d/'mut26.py').write_text(m[:i]+'M='+repr(M)+'\n'+m[j:],encoding='utf-8')
p=pathlib.Path('.claude/tests/draw.py'); t=p.read_bytes().decode('utf-8')
print([l[:260] for l in t.splitlines() if 'edit' in l.lower()][:14]); print(t[t.index('def shot'):][:900])
