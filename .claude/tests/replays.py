"""Heals made-up "real" fights with simulated healers: are rebuilt fights fair? Run it after changing Replay.lua.

python .claude/tests/replays.py [fights per kind]
"""
import pathlib, sys, time
from lupa.lua51 import LuaRuntime

sys.stdout.reconfigure(encoding='utf-8')
fights = int(sys.argv[1]) if len(sys.argv) > 1 else 12
L = LuaRuntime()
here = pathlib.Path(__file__).resolve().parents[2]
L.execute('NS={}')
for name in ('Trial.lua', 'Replay.lua'):
    L.globals().SRC = (here / name).read_text(encoding='utf-8')
    L.execute(f'assert(loadstring(SRC,"@{name}"))("KeepAlive",NS)')
L.execute('''
T,R=NS.Trial,NS.Replay
local function rnd(a,b) return a+math.random()*(b-a) end
-- What somebody with real gear (half the numbers of the trial) sees in a fight nobody died in.
function record(n,seconds,seed,mine)
 math.randomseed(seed) local c={"WARRIOR","DRUID","MAGE","ROGUE","HUNTER","PRIEST","WARLOCK","PALADIN","SHAMAN","WARRIOR"}
 local r={seconds=seconds,units={},hits={},name="Boss of Tests",place="Test Deeps",boss=true,won=true,deaths=0,scale=2,mana=13000,long=false}
 for i=1,n do r.units[i]={file=c[(i-1)%10+1],max=(i==1 and 3500 or 2000)*rnd(.9,1.1),group=math.ceil(i/5),tank=i==1 or i==11,me=i==2} end
 local totals,real={},{} for i=1,n do totals[i]=0 end
 local function hit(t,who,damage,flag) if t<seconds then r.hits[#r.hits+1]={t=t,who=who,flag=flag or ""} totals[who]=totals[who]+damage end end
 local t=1 while t<seconds do hit(t,1,rnd(150,260),math.random(8)==1 and "CRITICAL" or "") t=t+rnd(1.6,2.2) end
 t=6 while t<seconds do local k=math.random(4) local w=math.random(2,n)
  if k==1 then for i=1,n do hit(t+rnd(0,.3),i,rnd(450,650)) end elseif k==2 then for i=0,3 do hit(t+i*1.3,w,rnd(220,320)) end elseif k==3 then hit(t,w,rnd(400,600)) else for i=0,5 do hit(t+i*2,w,rnd(80,120)) end end
  t=t+rnd(7,11) end
 table.sort(r.hits,function(a,b) return a.t<b.t end)
 local all=0 for i=1,n do all=all+math.max(0,totals[i]-r.units[i].max*.3) end r.others=n>5 and all*(1-mine)/seconds or 0
 return r,totals end
BOTS={{"follows the coach",.3,function(g) return T.Advise(g) end},{"coach, slow",1.2,function(g) return T.Advise(g) end},
 {"clicks at random",.6,function(g) return ({"rejuv","regrowth","wild","rejuv","touch"})[math.random(5)],math.random(#g.players) end},{"does nothing",1,function() end}}
function heal(fight,bot) local g,think=R.Start(fight),0
 while not g.over do if not g.casting and g.ready<=g.t then think=think+T.STEP if think>=bot[2] then local k,w=bot[3](g) if k then T.Cast(g,k,w) think=0 end end end T.Step(g) end
 local score=T.Score(g) local id,log=R.DecodeRun(assert(R.Verify(fight,g,score))) assert(id==fight.id,log)
 local again,h=R.Result(fight,log) assert(again.total==score.total and h.mana==g.mana and h.t==g.t and #h.moments==#g.moments,"a run plays out differently")
 return score,g end
''')
G = L.globals()
for players, seconds, mine in ((5, 45, 1), (5, 120, 1), (10, 240, .4), (20, 300, .2), (20, 600, .2)):
    texts = []
    rows = {b[1]: [] for b in G.BOTS.values()}
    start = time.time()
    for seed in range(1, fights + 1):
        record, totals = G.record(players, seconds, seed, mine)
        text, why = G.R.Build(record, totals), None
        if isinstance(text, tuple): text, why = text
        assert text, why
        texts.append(len(text))
        fight = G.R.Decode(text)
        if isinstance(fight, tuple): raise SystemExit(fight[1])
        assert fight.seconds == seconds and len(fight.players) == players
        for bot in G.BOTS.values():
            score, game = G.heal(fight, bot)
            rows[bot[1]].append((score.total, 100 * score.wipe, score.deaths, 100 * score.overheal, score.parts.ready, game.mana, len(game.script.events)))
    print(f'\n{players} players, {seconds} s: text up to {max(texts)} letters, {time.time()-start:.1f} s for all')
    for name, r in rows.items():
        m = [sum(c) / len(c) for c in zip(*r)]
        print(f'  {name:<20}total {m[0]:4.0f}  wipes {m[1]:3.0f}%  deaths {m[2]:4.1f}  over {m[3]:3.0f}%  ready {m[4]:3.0f}  mana left {m[5]:6.0f}  announced {m[6]:.0f}')
