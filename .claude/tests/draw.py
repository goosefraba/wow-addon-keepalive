"""Draws the trials, the settings window and edit mode from the addon's real layout data, to spot overlaps without the game.

python .claude/tests/draw.py <output folder>     (needs lupa and Pillow)
Fonts and icons are stand-ins; positions, sizes, colors and texts are the addon's own.
"""
import pathlib, re, sys
from lupa.lua51 import LuaRuntime
from PIL import Image, ImageDraw, ImageFont

here = pathlib.Path(__file__).parent
addon, out = here.parent.parent, pathlib.Path(sys.argv[1])
run = (here / 'run.py').read_text(encoding='utf-8')
helpers = run.split("HELP='''")[1].split("'''")[0]
mock = (here / 'mock.lua').read_text(encoding='utf-8')
# The mock ignores these because the tests don't need them.
mock = mock.replace('newobj=obj\n', 'newobj=obj\nfunction M:SetJustifyH(j) self.justify=j end function M:SetTextColor(r,g,b) self.textcolor={r,g,b} end function M:SetTextScale(s) self.textscale=s end\n')
mock = mock.replace('"SetJustifyH","SetTextScale","SetSpacing","SetTextColor",', '"SetSpacing",')
mock = mock.replace('function M:CreateTexture() return obj("Texture",self) end', 'function M:CreateTexture(_,l) local o=obj("Texture",self) o.layer=l return o end')
mock = mock.replace('function M:CreateFontString() return obj("FontString",self) end', 'function M:CreateFontString(_,l,f) local o=obj("FontString",self) o.layer=l o.font=f return o end')
L = LuaRuntime(unpack_returned_tuples=True)
L.execute(mock.replace('setmetatable(_G,{__index', helpers + '\nsetmetatable(_G,{__index'))
L.execute('rawset(_G,"NS",{})')
toc = (addon / 'KeepAlive.toc').read_text(encoding='utf-8').splitlines()
L.globals().C_AddOns.version = next(line.split(':', 1)[1].strip() for line in toc if line.startswith('## Version:'))
L.execute('function C_AddOns.GetAddOnMetadata(_, key) if key == "Version" then return C_AddOns.version end end')
for line in toc:
    if line.strip().endswith('.lua'):
        L.globals().SRC = (addon / line.strip()).read_text(encoding='utf-8')
        L.execute('assert(loadstring(SRC,"@%s"))("KeepAlive",NS)' % line.strip())

SIZES = {'GameFontNormalHuge': 20, 'GameFontNormalLarge': 16, 'GameFontHighlightSmall': 10, 'GameFontDisableSmall': 10,
         'GameFontNormalSmall': 10, 'NumberFontNormalSmall': 12}
COLORS = {'GameFontNormal': (255, 209, 0), 'GameFontDisable': (128, 128, 128)}
ORDER = {'BACKGROUND': 0, 'BORDER': 1, 'ARTWORK': 2, 'OVERLAY': 3, 'HIGHLIGHT': 9}

out.mkdir(parents=True, exist_ok=True)
fonts = [
    ('C:/Windows/Fonts/arial.ttf', 'C:/Windows/Fonts/arialbd.ttf'),
    ('/System/Library/Fonts/Supplemental/Arial.ttf', '/System/Library/Fonts/Supplemental/Arial Bold.ttf'),
    ('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'),
]
regular, bold = next(pair for pair in fonts if all(pathlib.Path(f).exists() for f in pair))

def font(o):
    size = SIZES.get(o.font, 12) * (o.textscale or 1)
    return ImageFont.truetype(bold if 'Huge' in (o.font or '') else regular, round(size * 1.15))

def lines(o):
    text, f, result = re.sub(r'\|c\w{8}|\|r', '', str(o.text if o.text is not None else '')), font(o), []
    for part in text.split('\n'):
        row = ''
        for word in part.split(' '):
            if o.w and row and f.getlength(row + ' ' + word) > o.w: result.append(row); row = word
            else: row = (row + ' ' + word) if row else word
        result.append(row)
    return result

def size(o):
    if o.kind == 'FontString':
        rows, f = lines(o), font(o)
        return o.w or max(f.getlength(r) for r in rows), (f.size + 2) * len(rows)
    return o.w, o.h

def spot(rect, point):
    x0, y0, x1, y1 = rect
    x = x0 if 'LEFT' in point else x1 if 'RIGHT' in point else (x0 + x1) / 2
    y = y0 if 'TOP' in point else y1 if 'BOTTOM' in point else (y0 + y1) / 2
    return x, y

cache, roots = {}, {}
def rect(o):
    key = id_of(o)
    if key in cache: return cache[key]
    if key in roots: r = roots[key]
    elif o.all is not None: r = rect(o.all)
    else:
        w, h = size(o)
        xs, ys = {}, {}
        for p in o.points.values():
            a = [p[i] for i in range(1, 6)]
            rel, relpoint, dx, dy = o.parent, a[0], 0, 0
            rest = a[1:]
            if rest[0] is not None and not isinstance(rest[0], (int, float)): rel, rest = rest[0], rest[1:]
            if isinstance(rest[0], str): relpoint, rest = rest[0], rest[1:]
            if isinstance(rest[0], (int, float)): dx, dy = rest[0], rest[1] or 0
            x, y = spot(rect(rel), relpoint)
            x, y = x + dx, y - dy
            xs['l' if 'LEFT' in a[0] else 'r' if 'RIGHT' in a[0] else 'c'] = x
            ys['t' if 'TOP' in a[0] else 'b' if 'BOTTOM' in a[0] else 'c'] = y
        def span(d, lo, hi, n):
            if lo in d and hi in d: return d[lo], d[hi]
            n = n or 0
            if lo in d: return d[lo], d[lo] + n
            if hi in d: return d[hi] - n, d[hi]
            return d.get('c', 0) - n / 2, d.get('c', 0) + n / 2
        (x0, x1), (y0, y1) = span(xs, 'l', 'r', w), span(ys, 't', 'b', h)
        r = (x0, y0, x1, y1)
    cache[key] = r
    return r

L.execute('rawset(_G,"IDS",setmetatable({},{__mode="k"})) rawset(_G,"LASTID",0) rawset(_G,"IDOF",function(o) if not IDS[o] then LASTID=LASTID+1 IDS[o]=LASTID end return IDS[o] end)'.replace('LASTID=LASTID+1', 'rawset(_G,"LASTID",LASTID+1)'))
id_of = L.eval('IDOF')

def rgba(c, default=1):
    return tuple(int(255 * max(0, min(1, v))) for v in (c[1], c[2], c[3], c[4] if c[4] is not None else default))

def paint(img, o, alpha=1):
    if not o.shown: return
    alpha *= o.alpha if isinstance(o.alpha, (int, float)) else 1
    if o.kind not in ('FontString', 'Texture'):
        if o.kind == 'StatusBar' and o.barcolor:
            x0, y0, x1, y1 = rect(o)
            kids(img, o, alpha, only=('BACKGROUND', 'BORDER'))
            # Only the mock renderer can unwrap a status bar's secret value.
            reveal = L.globals().reveal
            lo, hi, value = reveal(o.min or 0), reveal(o.max or 1), reveal(o.value or 0)
            share = max(0, min(1, (value - lo) / (hi - lo))) if hi > lo else 0
            box(img, (x0, y0, x0 + (x1 - x0) * share, y1), rgba(o.barcolor), alpha)
            kids(img, o, alpha, skip=('BACKGROUND', 'BORDER'))
            return
        if o.tmpl == 'UIPanelButtonTemplate':
            box(img, rect(o), (110, 20, 15, 255) if o.enabled is not False else (60, 60, 60, 255), alpha)
            caption(img, o, str(o.text))
        if o.tmpl == 'InputBoxTemplate': box(img, rect(o), (25, 25, 25, 255), 1); caption(img, o, str(o.text or ''), True)
        if o.tmpl == 'UICheckButtonTemplate': box(img, rect(o), (70, 70, 40, 255), 1)
        if o.tmpl == 'UIPanelCloseButton': o.w, o.h = 24, 24; box(img, rect(o), (110, 20, 15, 255), 1); return
        if o.kind == 'Slider':
            o.thumb.tex = L.table_from([1, 1, 1, 1])
            o.thumb.points = L.table_from([L.table_from(['LEFT', (o.w - 8) * (o.value - o.min) / (o.max - o.min), 0])])
        kids(img, o, alpha)
    elif o.kind == 'Texture' and o.gradient:
        x0, y0, x1, y1 = rect(o)
        a, b = o.gradient[1], o.gradient[2]
        for i in range(60):
            s, w = i / 60, (x1 - x0) / 60
            c = tuple(int(255 * (a[k] + (b[k] - a[k]) * s)) for k in 'rgba')
            box(img, (round(x0 + i * w), y0, round(x0 + (i + 1) * w), y1), c, alpha)
    elif o.kind == 'Texture' and o.layer != 'HIGHLIGHT':
        if o.tex: box(img, rect(o), rgba(o.color if o.color else o.tex), alpha)
        elif o.color and isinstance(o.image, str) and 'Icons' not in o.image: box(img, rect(o), rgba(o.color), alpha)
        elif o.image or o.atlas: box(img, rect(o), (70, 110, 80, 255) if o.image else (200, 170, 60, 255), alpha)
    elif o.kind == 'FontString':
        x0, y0, x1, y1 = rect(o)
        f, d = font(o), ImageDraw.Draw(img)
        c = rgba(o.textcolor)[:3] if o.textcolor else next((v for k, v in COLORS.items() if (o.font or '').startswith(k)), (255, 255, 255))
        for i, row in enumerate(lines(o)):
            w = f.getlength(row)
            x = x0 if o.justify == 'LEFT' else x1 - w if o.justify == 'RIGHT' else (x0 + x1 - w) / 2
            d.text((x, y0 + i * (f.size + 2)), row, font=f, fill=c)

def caption(img, o, text, left=False):
    x0, y0, x1, y1 = rect(o)
    f = ImageFont.truetype(regular, 13)
    x = x0 + 4 if left else (x0 + x1 - f.getlength(text)) / 2
    if f.getlength(text) > x1 - x0 and not left: print('  too wide for its button:', text)
    ImageDraw.Draw(img).text((x, (y0 + y1) / 2 - 8), text if not left else text[:50], font=f, fill=(255, 209, 0))

def box(img, r, color, alpha):
    if r[2] - r[0] < 1 or r[3] - r[1] < 1: return
    layer = Image.new('RGBA', img.size)
    ImageDraw.Draw(layer).rectangle((r[0], r[1], r[2] - 1, r[3] - 1), fill=color[:3] + (int(color[3] * alpha),))
    img.alpha_composite(layer)

def kids(img, o, alpha, only=None, skip=()):
    regions, children = [], []
    for c in o.children.values(): (regions if c.kind in ('Texture', 'FontString') else children).append(c)
    for c in sorted(regions, key=lambda c: ORDER.get(c.layer, 2)):
        if (only is None or c.layer in only) and c.layer not in skip: paint(img, c, alpha)
    if only is None:
        for c in sorted(children, key=lambda c: c.level): paint(img, c, alpha)

def shot(name, *windows, screen=None):
    cache.clear(); roots.clear()
    windows = windows or (L.globals().KeepAliveTrial,)
    w, h = screen or (windows[0].w, windows[0].h)
    roots[id_of(L.globals().UIParent if screen else windows[0])] = (0, 0, w, h)
    img = Image.new('RGBA', (w, h), (40, 50, 60, 255))
    for window in windows: paint(img, window)
    if '--native' not in sys.argv:
        img = img.resize((w * 2, h * 2), Image.LANCZOS)
    img.convert('RGB').save(out / (name + '.png'))
    print('drawn', name)

L.execute('''OWN=true units={player={hp=1}} boot() cmd("trial") local Tr=NS.Trial math.randomseed(4)
local h={} for i=1,34 do local l=math.random(3) local s=math.min(99,math.floor(35+i*1.6+math.random(18)))
 Tr.Record(h,{level=l,code=l.."-"..math.random(99999),total=s,wipe=s<45,deaths=s<60 and 2 or s<80 and 1 or 0,parts={alive=s,choice=math.min(100,s+12),speed=math.max(0,s-15),mana=math.min(100,s+20),ready=s}},1765990000+i*5400) end
KeepAliveDB.trialHistory=h KeepAliveDB.trialBest={96,84} NS.OpenTrial("") NS.OpenTrial("")''')
shot('fights')
L.execute('press(KeepAliveTrial.menu.tabs[2])'); shot('stats')
L.execute('press(KeepAliveTrial.menu.tabs[4])'); shot('guide')
L.execute('local S=KeepAliveDB.stats S.casts={rejuv=412,regrowth=133,wild=96,swift=71,touch=24,small=58,tranq=3,innervate=9} S.heal={rejuv=41e4,regrowth=17e4,wild=12e4,swift=8e4,touch=6e4,tranq=1e4,bloom=3e4} S.blooms,S.renewed=388,121 press(KeepAliveTrial.menu.tabs[3])'); shot('casts')
L.execute('press(KeepAliveTrial.menu.pages.casts.sources[2])'); shot('casts_trial')
L.execute('''press(KeepAliveTrial.menu.tabs[1]) local F=KeepAliveTrial.menu.pages.fights F.hints.checked=true F.hints.scripts.OnClick(F.hints) F.code.text="2-4242N" press(button(F,"Play"))
play(3) play(30,function() local W=KeepAliveTrial local t=W.pointer.shown and W.pointer.target if t then if t.demoButton then t.demoButton.scripts.OnClick(t.demoButton,W.pointer.right.shown and "RightButton" or "LeftButton") else t.scripts.OnClick(t) end end end)
for i=1,200 do play(.1) if KeepAliveTrial.pointer.shown and KeepAliveTrial.pointer.right.shown then break end end''')
shot('fight')
L.execute('for i=2,3 do local h=trialhosts()[i] h.demo.away=true h.demo.deadUntil=nil NS.PaintSimRow(h) end'); shot('fight_far')
L.execute('''press(button(KeepAliveTrial.fight,"Give up")) local F=KeepAliveTrial.menu.pages.fights F.hints.checked=false F.hints.scripts.OnClick(F.hints) press(F.cards[2])
play(45,function() local W=KeepAliveTrial local t=trialhosts() click(t[math.random(5)],math.random(2)) end) play(60)''')
L.execute('KeepAliveTrial.card.scripts.OnUpdate(KeepAliveTrial.card,9)')
shot('card')
L.execute('press(button(KeepAliveTrial.card.main,"Share..."))'); shot('card_share')
L.execute('press(button(KeepAliveTrial.card.sharing,"Copy text"))'); shot('card_copy')
L.execute('press(button(KeepAliveTrial.card.sharing,"Screenshot"))'); shot('card_photo')
L.execute('''local Tr=NS.Trial local r={level=1,rules=Tr.LEVELS[1],code="1-239",total=92,grade="S",title="Guardian of the Grove",deaths=0,wipe=false,reaction=.9,overheal=.1,tip=Tr.PARTS[2].tip,count={blooms=14,renewed=3},parts={alive=100,choice=92,speed=100,mana=100,ready=40},moments={
{t=14,icon="bleed",text="The Hunter was bleeding without a HoT."},{t=25,icon="blast",text="AoE damage was announced, but no group heal was started for it."},{t=34,icon="rejuv",text="Rejuvenation on yourself was still running: renewing early throws away its healing and Bloom."}}}
local C=KeepAliveTrial.card C.Fill(r,{name="Shroombab",best=81}) C.scripts.OnUpdate(C,9)''')
shot('card_s')

L.execute('''KeepAliveTrial:Hide() daytime=time({year=2026,month=12,day=18,hour=21}) local S=KeepAliveDB.stats S.since=daytime-40*86400 local spells={rejuv=41,regrowth=17,wild=12,swift=8,touch=6,tranq=2,bloom=11,other=3} S.heal={}
local bosses={"Onyxia","Ragnaros","Lava Surger","Baron Geddon","Firelord","Ancient Core Hound","Magmadar"}
for i=29,0,-1 do if i%4~=2 then local key=date("%Y-%m-%d",daytime-i*86400) local size=math.random(40,260)*1000 local d={heal={},fights=math.random(6,22),deaths=math.random(0,4),seconds=size/105,mine=size*.95,all=size*1.7,casts=500,blooms=math.random(20,80)} d.clean=d.fights-math.min(d.deaths,3) for k,v in pairs(spells) do d.heal[k]=size*v/100 S.heal[k]=(S.heal[k] or 0)+d.heal[k] end S.days[key]=d S.blooms=S.blooms+d.blooms end end
for i=1,9 do local s=math.random(25,240) S.fights[i]={time=daytime-(10-i)*900,name=bosses[i%7+1],heal=s*math.random(80,170),seconds=s,all=s*260,deaths=i%4==0 and 1 or 0} end S.best={heal={name="Ragnaros",heal=61240,seconds=410,all=1,time=daytime-3*86400,deaths=0},hps={name="Baron Geddon",heal=30100,seconds=170,all=1,time=daytime-900,deaths=0}} S.streak,S.bestStreak=5,23 cmd("healing")''')
shot('healing', L.globals().KeepAliveHealing)
L.execute('''NS.saved=KeepAliveDB.stats.fights local F={} local P={{"Barrow Deeps","raid"},{"Deadmines","dungeon"},{"Duskwood","world"},{"Hyjal Summit","raid"}} for i=1,70 do local p=P[math.floor(i/9)%4+1] local s=math.random(25,240) local b=i%4==0 F[i]={time=daytime-(70-i)*3000,name=b and "Warden of the Deep "..i%7 or "Cave Bat",place=p[1],kind=p[2],boss=b,won=b and i%3>0 or nil,heal=s*130,seconds=s,all=s*260,deaths=i%4==0 and 1 or 0} end KeepAliveDB.stats.fights=F press(KeepAliveHealing.allFights)''')
shot('fights_all', L.globals().KeepAliveHealing)
L.execute('press(KeepAliveHealing.fights.kinds[2]) press(KeepAliveHealing.fights.places.rows[2])'); shot('fights_place', L.globals().KeepAliveHealing)
L.execute('press(KeepAliveHealing.fights.back) KeepAliveDB.stats.fights=NS.saved')
L.execute('press(KeepAliveHealing.periods[4])'); shot('healing_all', L.globals().KeepAliveHealing)
L.execute('NS.Count.Reset() press(KeepAliveHealing.periods[2])'); shot('healing_empty', L.globals().KeepAliveHealing)
L.execute('KeepAliveHealing:Hide() daytime=false')
# Render a recorded local pull using the same events as the review tests.
fixture = run.split("REAL='''")[1].split("'''")[0].replace('boot() cmd("trial") cmd("trial")', 'fire("GROUP_ROSTER_UPDATE")')
scenario = run.split("REVIEW_FIXTURE='''")[1].split("'''")[0]
L.execute(fixture + scenario)
shot('fight_review', L.globals().KeepAliveHealing)
L.execute('press(KeepAliveHealing.fight.deaths)'); shot('death_review', L.globals().KeepAliveHealing)
L.execute('press(KeepAliveHealing.fight.review.back) press(KeepAliveHealing.fight.mana)'); shot('mana_review', L.globals().KeepAliveHealing)
L.execute('KeepAliveHealing:Hide() daytime=false units={player={hp=1}} grouped=false fire("GROUP_ROSTER_UPDATE")')

L.execute('KeepAliveTrial:Hide() for _,id in ipairs{774,8936,408120,740,18562,29166,5185} do known[id]=true end grouped=false cmd("")')
W = L.globals().KeepAliveOptions
for i in range(1, len(W.pages) + 1):
    L.execute('press(KeepAliveOptions.menu[%d])' % i); shot('settings%d' % i, W)
L.execute('press(KeepAliveOptions.menu[2]) cmd("edit") run(12)')
boxes = [f for f in L.globals().frames.values() if f.state]
shot('edit', L.eval('NS.TestFrame()'), W, *boxes, screen=(1366, 768))
L.execute('NS.ShowEdit(true,10) for i=1,120 do now=now+.1 local f=NS.TestFrame() f.scripts.OnUpdate(f,.1) end')
shot('edit10', L.eval('NS.TestFrame()'), *boxes, screen=(1366, 768))
L.execute('NS.ShowEdit(true,20) for i=1,200 do now=now+.1 local f=NS.TestFrame() f.scripts.OnUpdate(f,.1) end')
shot('edit20', L.eval('NS.TestFrame()'), *boxes, screen=(1366, 768))
L.execute('NS.ShowEdit(true,5)')
L.execute('''cmd("edit") KeepAliveOptions:Hide() grouped=true units={player={hp=.95},party1={hp=.62},party2={hp=.35},party3={hp=1},party4={hp=.8,dead=true}}
names={player="Shroombab",party1="Thornwall",party2="Lumi",party3="Krazzik",party4="Ashe"} classes={party1="WARRIOR",party2="MAGE",party3="ROGUE",party4="PRIEST"} roles={player="HEALER",party1="TANK",party2="DAMAGER",party3="DAMAGER",party4="DAMAGER"} fire("GROUP_ROSTER_UPDATE")''')
def panels(name, settings):
    L.execute(settings)
    # The mock's secret values cannot be drawn: take what is inside.
    shown = L.eval('''(function() local r={KeepAlivePanel1.parent} for _,f in ipairs(frames) do for _,k in ipairs{"alpha","value","text"} do local v=rawget(f,k) if issecretvalue(v) then rawset(f,k,reveal(v)) end end
      if f.parent==UIParent and (rawget(f,"slots") or rawget(f,"buttons")) and f.shown then r[#r+1]=f end end return r end)()''').values()
    shot(name, *shown, screen=(1000, 560))
panels('panels', 'units.party3.range=false ticker()')
panels('panels_look', 'set("partyClass","icon") set("partyColor","class") set("partyGap",14) set("partyWidth",180)')
panels('panels_text', 'set("partyClass","text") set("partyRole","text") set("partyColor","green") set("partyGap",2) set("partyAlpha",50)')

L.execute('set("partyClass","off") set("partyRole","icon") set("partyGap",6) set("partyAlpha",90) set("partyWidth",150)')
for i in range(1, len(L.eval('NS.THEMES')) + 1):
    L.execute('NS.UseTheme(%d)' % i); panels('theme%d' % i, '')

L.execute('''cmd("trial 3-2573N") if not KeepAliveTrial.fight.shown then cmd("trial 3-2573N") end play(20) press(KeepAliveTrial.group.buttons[4]) play(2)'''); shot('innervate')
L.execute('while not KeepAliveTrial.alert.text:find("^Wipe") do play(.1) end'); shot('wipe')
L.execute('cmd("trial 4-5") if not KeepAliveTrial.fight.shown then cmd("trial 4-5") end while not KeepAliveTrial.card.shown do play(.5) end play(2) KeepAliveTrial.card.scripts.OnUpdate(KeepAliveTrial.card,9)'); shot('meltdown')
L.execute('press(button(KeepAliveTrial.card.main,"Choose a fight"))'); shot('fights4')

L.execute('''for i=1,9 do local g=NS.Trial.New(4,i*71,true) while not g.over do if not g.casting and g.ready<=g.t and (i+g.steps)%(14-i)==0 then local k,w=NS.Trial.Advise(g) if k then NS.Trial.Cast(g,k,w) end end NS.Trial.Step(g) end local r=NS.Trial.Score(g) NS.Trial.Record(KeepAliveDB.trialHistory,r,time()-90000+i*700) KeepAliveDB.trialBest[4]=math.max(KeepAliveDB.trialBest[4] or 0,r.total) end press(KeepAliveTrial.menu.tabs[2]) press(KeepAliveTrial.menu.pages.stats.filters[5])'''); shot('stats4')

# Follow the live navigation path, including the dashboard's hide/restore.
L.execute('''
KeepAliveTrial:Hide()
daytime=os_time(2026,12,19,20)
local rec={seconds=60,units={},hits={},name="Giant",place="Hyjal Summit",boss=true,won=true,deaths=2,scale=1,mana=13000,others=300}
local classes={"WARRIOR","MAGE","ROGUE","PRIEST","HUNTER","DRUID","SHAMAN","PALADIN"}
local totals={}
for i=1,20 do
 rec.units[i]={file=classes[i%8+1],max=4000,group=math.ceil(i/5),tank=i==1,me=i==8}
 totals[i]=i==1 and 9000 or 1200+i*110
end
for i=1,59 do rec.hits[i]={t=i,who=i%20+1} end
local fight={time=daytime,name=rec.name,place=rec.place,boss=true,won=true,seconds=60,heal=6000,all=24000,deaths=2,replay=assert(NS.Replay.Build(rec,totals))}
NS.ShowFight(fight)
''')
W, T = L.globals().KeepAliveHealing, L.globals().KeepAliveTrial
shot('fight-detail', W)
L.execute('press(KeepAliveHealing.fight.damage.pager.older)')
shot('fight-damage', W)
L.execute('press(KeepAliveHealing.fight.play) assert(not KeepAliveHealing.shown) play(5.5)')
shot('raid-replay', T)
L.execute('play(65) KeepAliveTrial.card.scripts.OnUpdate(KeepAliveTrial.card,9)')
shot('real-card', T)
L.execute('''press(button(KeepAliveTrial.card.main,"Back to the fight"))
local f=KeepAliveHealing.fight.fight
f.from,f.replyTo="Frostleaf Starfall","Frostleaf Starfall-Realm"
KeepAliveDB.inbox={f} NS.ShowFight(f)''')
shot('received', W)
L.execute('press(KeepAliveHealing.fight.back) press(KeepAliveHealing.fights.kinds[5])')
shot('friends', W)
L.execute('''cmd("healing") cmd("trial 1-7") play(65)
press(button(KeepAliveTrial.card.main,"My stats"))
press(KeepAliveTrial.menu.pages.stats.filters[1])
press(KeepAliveTrial.menu.pages.stats.rows[1])
KeepAliveTrial.card.scripts.OnUpdate(KeepAliveTrial.card,9)''')
shot('earlier-card', T)
