"""Plays the healer trial with simulated healers, to check that the score separates good from bad.

python .claude/tests/bots.py [fights per level] [N]     N: with Nature's Splendor
"""
import pathlib, sys
from lupa.lua51 import LuaRuntime

sys.stdout.reconfigure(encoding='utf-8')
fights = int(sys.argv[1]) if len(sys.argv) > 1 else 60
L = LuaRuntime()
L.globals().LONG = 'N' in sys.argv[2:]
L.globals().SRC = (pathlib.Path(__file__).resolve().parents[2] / 'Trial.lua').read_text(encoding='utf-8')
L.execute('''
NS={} assert(loadstring(SRC,"@Trial.lua"))("KeepAlive",NS) T=NS.Trial
local function lowest(g,limit) local b for _,p in ipairs(g.players) do if not p.dead and not p.away and p.hp/p.max<(limit or 1) and (not b or p.hp/p.max<b.hp/b.max) then b=p end end return b end
BOTS={
 {"follows the coach",.3,function(g) return T.Advise(g) end},
 {"coach, slow (1 s)",1,function(g) return T.Advise(g) end},
 {"coach, slow (2 s)",2,function(g) return T.Advise(g) end},
 {"average: lowest first",.6,function(g) local p=lowest(g,.8) if not p then return end if p.hp/p.max<.5 then return "regrowth",p.index end if not p.hots.rejuv then return "rejuv",p.index end return "regrowth",p.index end},
 {"tops everyone up",.5,function(g) local p=lowest(g,.98) if p then if not p.hots.rejuv then return "rejuv",p.index end return "regrowth",p.index end return "rejuv",1 end},
 {"Wild Growth only",.5,function(g) return "wild" end},
 {"only the tank",.5,function(g) if not g.players[1].hots.rejuv then return "rejuv",1 end return "regrowth",1 end},
 {"coach, old spells",.3,function(g) local r=g.cooldown.swift g.cooldown.swift=1e9 local c,d=T.SPELLS.touch.cost,T.SPELLS.small.cost T.SPELLS.touch.cost,T.SPELLS.small.cost=1e9,1e9 local k,w=T.Advise(g) g.cooldown.swift=r T.SPELLS.touch.cost,T.SPELLS.small.cost=c,d return k,w end},
 {"big Healing Touch only",.5,function(g) local p=lowest(g,.8) if p then return "touch",p.index end end},
 {"small Healing Touch only",.5,function(g) local p=lowest(g,.9) if p then return "small",p.index end end},
 {"clicks at random",.5,function(g) local k=({"rejuv","regrowth","wild","rejuv","swift","touch","small"})[math.random(7)] return k,math.random(5) end},
 {"does nothing",1,function() end},
}
function play(bot,level,seed)
 local g=T.New(level,seed,LONG) local think=0
 while not g.over do
  if not g.casting and g.ready<=g.t then think=think+T.STEP if think>=bot[2] then local k,w=bot[3](g) if k then T.Cast(g,k,w) think=0 end end end
  T.Step(g) for _,p in ipairs(g.players) do assert(p.hp<=p.max and p.hp>=0) end assert(g.mana>=0)
 end
 CASTS=CASTS or {} for _,c in ipairs(g.casts) do local n=bot[1] CASTS[n]=CASTS[n] or {} CASTS[n][c.key]=(CASTS[n][c.key] or 0)+1 end
 return T.Score(g),g end
''')
names = [b[1] for b in L.globals().BOTS.values()]
levels = [l.name for l in L.globals().T.LEVELS.values()]
for level in range(1, len(levels) + 1):
    print(f'\n{levels[level-1]:<24}total  (low-high) alive choice speed  mana ready | wipes deaths  over mana left')
    for i, name in enumerate(names, 1):
        rows = []
        for seed in range(1, fights + 1):
            r, g = L.globals().play(L.globals().BOTS[i], level, seed * 37)
            p = r.parts
            rows.append([r.total, p.alive, p.choice, p.speed, p.mana, p.ready, 100 * r.wipe, r.deaths, 100 * r.overheal, g.mana])
        m = [sum(c) / len(c) for c in zip(*rows)]
        tot = sorted(r[0] for r in rows)
        print(f'{name:<24}{m[0]:5.0f}  ({tot[0]:3}-{tot[-1]:3}) {m[1]:6.0f}{m[2]:7.0f}{m[3]:6.0f}{m[4]:6.0f}{m[5]:6.0f} | {m[6]:4.0f}%{m[7]:6.1f}{m[8]:6.0f}%{m[9]:8.0f}')
print('\nspells the coach uses, per fight:', {k: round(v / fights / len(levels), 1) for k, v in L.globals().CASTS['follows the coach'].items()})
