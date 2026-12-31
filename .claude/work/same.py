import sys,pathlib,hashlib
from lupa.lua51 import LuaRuntime
for folder in sys.argv[1:]:
    L=LuaRuntime(); L.globals().SRC=(pathlib.Path(folder)/'Trial.lua').read_text(encoding='utf-8')
    L.execute('''NS={} assert(loadstring(SRC))("K",NS) T=NS.Trial
function go(level,seed,long,mode) local g=T.New(level,seed,long) local think=0 math.randomseed(seed)
 while not g.over do think=think+1 if think%4==0 then local k,w if mode==1 then k,w=T.Advise(g) else k=({"rejuv","regrowth","wild","swift","touch","small","tranq","innervate"})[math.random(8)] w=math.random(5) end if k then T.Cast(g,k,w) end if mode==2 and math.random(40)==1 then T.Cancel(g) end end T.Step(g) end
 local r=T.Score(g) local s={r.total,r.deaths,g.mana,g.healed,g.wasted,g.t,r.reaction,r.tip} for _,p in ipairs(T.PARTS) do s[#s+1]=r.parts[p.key] end for _,m in ipairs(r.moments) do s[#s+1]=m.text end for i=1,#s do s[i]=tostring(s[i]) end return table.concat(s,"|") end''')
    out=[L.globals().go(l,s,s%2==0,m) for l in range(1,5) for s in range(1,41) for m in (1,2)]
    print(len(out),hashlib.md5('\n'.join(out).encode()).hexdigest())
