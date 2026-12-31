import sys,pathlib
from lupa.lua51 import LuaRuntime
here=pathlib.Path(__file__).parent
mock=(here/'mock.lua').read_text(encoding='utf-8')
addon=pathlib.Path(sys.argv[1]) if len(sys.argv)>1 else here.parent.parent
files=[l.strip() for l in (addon/'KeepAlive.toc').read_text(encoding='utf-8').splitlines() if l.strip().endswith('.lua') and not l.startswith('#')]
src=[(f,(addon/f).read_text(encoding='utf-8')) for f in files]
HELP='''
function fire(e,...) for _,f in ipairs(frames) do if f.events[e] and (f.events[e]==true or f.events[e]==(...)) then f.scripts.OnEvent(f,e,...) end end end
function btn(name,unit) local b=CreateFrame("Button",nil,UIParent) b.name=name b.attr={unit=unit} rawset(_G,name,b) return b end
function host(b) for _,f in ipairs(frames) do if f.all==b and f.kind=="Frame" and f.parent==UIParent then return f end end end
function sl(h,i) local n=0 for _,c in ipairs(h.children) do if c.spell then n=n+1 if n==i then return c end end end end
function miss(h,i) local s=sl(h,i) return reveal(s.missing.alpha) end
function border(h) return h.border.parts[1].color[4],h.border.parts[1].color[2] end
function noerr() for _,m in ipairs(chat) do assert(not m:find("failed"),m) end end
function cmd(s) SlashCmdList.KEEPALIVE(s) end
function clicks(p) local r={} for _,c in ipairs(p.children) do if c.tmpl=="SecureActionButtonTemplate" then r[#r+1]=c end end return r end
function cast(c) local u=c.attr.unit if not u then assert(c.attr["useparent-unit"]) u=c.parent.attr.unit end return c.attr.type..":"..tostring(c.attr.spell)..":"..tostring(u) end
function demos() local r={} for _,f in ipairs(frames) do if f.demo and not f.demo.everything then r[#r+1]=f end end return r end
function run(sec) local tf=demos()[1].parent for i=1,math.floor(sec*10+.5) do now=now+.1 tf.scripts.OnUpdate(tf,.1) end end
function click(h,i) local b=sl(h,i).demoButton b.scripts.OnClick(b,"LeftButton") end
function rclick(h,i) local b=sl(h,i).demoButton b.scripts.OnClick(b,"RightButton") end
function rcast(c) if c.attr.type2=="" then return nil end return c.attr.type2..":"..tostring(c.attr.spell2) end
function learn() known[774]=true known[8936]=true end
function os_time(y,m,d,h) return time({year=y,month=m,day=d,hour=h}) end
function learnall() learn() known[408120]=true known[740]=true end
function set_refuse() rawset(_G,"UnitHealthPercent",function() error("refused") end) end
function set(k,v) return NS.SetOption(k,v) end
function bar() for _,f in ipairs(frames) do if f.buttons and f.parent==UIParent then return f end end end
function demobar() for _,f in ipairs(frames) do if f.buttons and f.parent~=UIParent then return f end end end
function handle(panel) for _,f in ipairs(frames) do if f.panel==panel then return f end end end
function shift(b) shiftdown=b rundrivers() fire("MODIFIER_STATE_CHANGED","LSHIFT",b and 1 or 0) end
function drag(h,x,y) h.scripts.OnMouseDown(h,"LeftButton") assert(h.panel.moving) h.panel.left,h.panel.bottom=x,y h.scripts.OnMouseUp(h) assert(not h.panel.moving) end
function button(parent,label) for _,f in ipairs(frames) do if f.kind=="Button" and f.text==label and (not parent or f.parent==parent) then return f end end error("no button "..label) end
function press(b) b.scripts.OnClick(b) end
function play(sec,think) local W=KeepAliveTrial for i=1,math.floor(sec*10+.5) do now=now+.1 W.scripts.OnUpdate(W,.1) if think then think() end end end
function trialhosts() local r={} for _,f in ipairs(frames) do if f.demo and f.demo.everything then r[#r+1]=f end end return r end
function hbar(b) local x=CreateFrame("StatusBar",nil,b) x.w=200 x.h=40 return x end
-- Only the test stands in for the native StatusBar renderer. Production Lua
-- cannot read the maximum or the resulting dimensions of a secret fill.
function span(part)
 local ruler=part.ruler assert(ruler.all==part.sizer and part.bar.all==ruler.fill)
 local length=ruler.orientation=="VERTICAL" and ruler.all.h or ruler.all.w
 return length*math.min(1,reveal(ruler.value)/reveal(ruler.max))
end
function at(f,o,p,q) for _,x in ipairs(f.points) do if x[1]==p and x[2]==o and x[3]==q then return true end end end
function lit(b,i) return b.lights[i].shown and reveal(b.lights[i].lit.alpha) end
function label(s,v) return s.button.DurationTextOpt.textFormatter:show(v) end
-- The older tests are about icons on other party frames; OWN=true keeps our own panels on.
OWN=false function boot() if rawget(_G,"KeepAliveDB")==nil then KeepAliveDB={} end if not OWN and type(KeepAliveDB)=="table" and KeepAliveDB.party==nil then KeepAliveDB.party=false end fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") end
'''
T={}
T['hurt thresholds, border, dead']='''
learn() units={player={hp=1},party1={hp=.7}} local a,b=btn("ERFPartySelfButton","player"),btn("ERFPartyHeaderUnitButton1","party1") boot()
local p,h=host(a),host(b)
assert(miss(p,1)==0 and miss(p,2)==0 and border(p)==0)
assert(miss(h,1)==1 and miss(h,2)==0) local al=border(h) assert(al==.45)
units.party1.hp=.5 fire("UNIT_HEALTH","party1") assert(miss(h,1)==1 and miss(h,2)==1)
units.party1.hp=.3 fire("UNIT_HEALTH","party1") local al,g=border(h) assert(al==1 and g==.1)
units.party1.hp=0 fire("UNIT_HEALTH","party1") assert(miss(h,1)==0 and border(h)==0)
units.party1.dead=true ticker() assert(not h.shown)
units.party1={hp=.8} ticker() assert(h.shown and miss(h,1)==0) noerr()'''
T['cover icon above marker, right ids and filter, click-through']='''
learn() units={player={hp=1}} local a=btn("ERFPartySelfButton","player") boot() local s=sl(host(a),1) local c=s.container
assert(c.level>s.missing.level and c.button.level>c.level and c.button.all==c and c.all==s)
assert(c.ids[25299] and not c.ids[8936] and c.filter=="HELPFUL|PLAYER" and c.unit=="player" and c.mouse==false and c.button.mouse==false)
assert(c.button.Icon and c.button.DurationCooldown and c.button.DurationText)
set("anyCaster",true) assert(c.filter=="HELPFUL") noerr()'''
T['range fades marker only, not HoT']='''
learn() units={player={hp=1},party1={hp=.5,range=false}} btn("ERFPartySelfButton","player") local b=btn("ERFPartyHeaderUnitButton1","party1") boot()
local s=sl(host(b),1) assert(s.range.alpha==.25 and s.container.parent==s and s.alpha==1)
units.party1.range=true ticker() assert(s.range.alpha==1) noerr()'''
T['header reassigns units mid-fight, roster change refreshes auras']='''
learn() units={player={hp=1},party1={hp=.5},party2={hp=.6}} local b1,b2=btn("ERFPartyHeaderUnitButton1","party1"),btn("ERFPartyHeaderUnitButton2","party2") boot()
local h=host(b1) local n=sl(h,1).container.refreshes
b1.attr.unit,b2.attr.unit="party2","party1" fire("GROUP_ROSTER_UPDATE")
assert(h.unit=="party1" and h.all==b2) assert(sl(h,1).container.refreshes>n)
units.party1=nil ticker() assert(not h.shown) noerr()'''
T['raid, hidden frames, blizzard fallback']='''
learn() units={player={hp=.5}} local e,c=btn("ERFPartySelfButton","player"),btn("CompactPartyFrameMember1","player") boot()
local h=host(e) assert(h) e.shown=false ticker() assert(h.all==c and h.shown)
inraid=true ticker() assert(not h.shown) inraid=false ticker() assert(h.shown)
cmd("off") assert(not h.shown) cmd("on") assert(h.shown) noerr()'''
T['unknown spell hides its slot, learning it shows it']='''
known[774]=true units={player={hp=.5}} local a=btn("ERFPartySelfButton","player") boot() local h=host(a)
assert(sl(h,1).shown and not sl(h,2).shown) known[8936]=true fire("SPELLS_CHANGED") assert(sl(h,2).shown) noerr()'''
T['not a druid: inert']='''
playerclass="MAGE" boot() assert(ticker==false) cmd("test") assert(chat[1]:find("druid"))'''
T['bad saved settings fall back']='''
KeepAliveDB={rejuv="x",regrowth=900,side="moon",size=30,danger=90,hurt=50,colorHurt={1,"a",2},barPos={x=1},number=5} learn() units={player={hp=.4}} btn("ERFPartySelfButton","player") boot()
assert(KeepAliveDB.rejuv==80 and KeepAliveDB.regrowth==60 and KeepAliveDB.side=="right" and KeepAliveDB.size==30 and KeepAliveDB.colorHurt[2]==.75 and KeepAliveDB.barPos==false and KeepAliveDB.number=="healing") noerr()'''
T['commands validate and re-evaluate']='''
learn() units={player={hp=.7}} local a=btn("ERFPartySelfButton","player") boot() local h=host(a)
assert(miss(h,1)==1) cmd("rejuv 60") assert(miss(h,1)==0) cmd("rejuv 100") assert(miss(h,1)==1) cmd("rejuv 900") assert(KeepAliveDB.rejuv==100)
for _,s in ipairs{"left","top","bottom","inside","right"} do assert(set("side",s)) end assert(not set("side","up") and KeepAliveDB.side=="right")
assert(not set("nonsense",1) and not set("rejuv",nil)) cmd("size 30") assert(sl(h,1).w==30) cmd("status") cmd("help") cmd("reset") KeepAliveDB.colorHurt[1]=0 cmd("reset") assert(KeepAliveDB.colorHurt[1]==1) assert(KeepAliveDB.rejuv==80) noerr()'''
T['test fight runs by itself: health moves, HoTs come and go']='''
math.randomseed(7) learn() units={player={hp=1}} boot() cmd("test") local d=demos() assert(#d==5)
local low,high,up,down,far,red={},{},0,0,0,0 for i=1,5 do low[i],high[i]=1,0 end
for s=1,1200 do run(.1) for i,h in ipairs(d) do local x=h.demo.health assert(x>=0 and x<=1) low[i]=math.min(low[i],x) high[i]=math.max(high[i],x)
  for k=1,2 do local S=sl(h,k) if i<5 then if S.hot.shown then up=up+1 assert(h.demo.hots[S.spell.key]) else down=down+1 if miss(h,k)==1 then red=red+1 end end end end
  if h.demo.away then far=far+1 assert(sl(h,1).range.alpha==.25) end assert(h.demo.bar.w>=1) end end
for i=1,5 do assert(high[i]-low[i]>.2,"row "..i.." barely moves") end assert(up>0 and down>0 and far>0 and red>0)
local r=d[5] assert(r.unit=="player" and sl(r,1).container.unit=="player" and not sl(r,1).hot and high[5]<.6)
cmd("test") assert(not d[1].parent.shown) cmd("test") assert(d[1].parent.shown) noerr()'''
T['test fight: clicking heals, demo healer pauses, expiry, dead and far ignore clicks']='''
math.randomseed(3) learn() units={player={hp=1}} boot() set("number","seconds") cmd("test") local h=demos()[1]
for _,x in ipairs(demos()) do if x.demo.hots then x.demo.nextHit=1e9 x.demo.health=.5 end end
click(h,2) assert(math.abs(h.demo.health-.68)<1e-6 and sl(h,2).hot.shown and not sl(h,1).hot.shown) run(5)
for i=2,4 do assert(not next(demos()[i].demo.hots),"demo healer did not pause") end click(h,1) run(3) assert(sl(h,1).hot.shown) local t=sl(h,1).hot.text.text assert(t==9 or t==10,t)
run(9.5) assert(sl(h,1).hot.shown==(h.demo.hots.rejuv~=nil)) local m=demos()[2] m.demo.health=.01 m.demo.nextHit=0 run(.1) assert(m.demo.deadUntil and miss(m,1)==0 and m.demo.face.health.text=="dead")
click(m,1) assert(not m.demo.hots.rejuv and not sl(m,1).hot.shown) run(5.2) assert(not m.demo.deadUntil) m.demo.away=true click(m,1) assert(not m.demo.hots.rejuv) noerr()'''
T['test row casts for real; test refuses to open or close in combat but keeps running']='''
learn() units={player={hp=1}} boot() cmd("test") local row=demos()[5].all local c=clicks(row)
assert(#c==4 and not c[3].shown and not c[4].shown and cast(c[1])=="spell:Rejuvenation:player" and cast(c[2])=="spell:Regrowth:player" and c[1].shown and c[2].shown)
incombat=true run(30) fire("SPELLS_CHANGED") ticker() cmd("test") assert(row.parent.shown) cmd("rejuv 50") noerr() incombat=false cmd("test") assert(not row.parent.shown and not c[1].shown) noerr()'''
T['click buttons follow the frame unit, line up, survive combat']='''
learn() UIParent.scale=.8 units={player={hp=1},party1={hp=.5}} local p,b1,b2=btn("ERFPartySelfButton","player"),btn("ERFPartyHeaderUnitButton1","party1"),btn("ERFPartyHeaderUnitButton2",nil)
b1.scale=1.25 b2.shown=false boot() local c=clicks(b1) assert(#c==4 and not c[3].shown and not c[4].shown and cast(c[1])=="spell:Rejuvenation:party1" and c[1].attr.useOnKeyDown==false)
assert(math.abs(c[1]:GetEffectiveScale()-.8)<1e-9) local h=host(b1)
for _,side in ipairs{"left","top","bottom","inside","right"} do set("side",side) for i=1,2 do local a,b=c[i].points[1],sl(h,i).points[1] assert(a[1]==b[1] and a[2]==b1 and b[2]==h and a[3]==b[3] and a[4]==b[4] and a[5]==b[5]) end end
assert(c[1].level>sl(h,1).container.button.level+5)
incombat=true b1.attr.unit="party2" b2.attr.unit="party1" b2.shown=true units.party2={hp=.4} fire("GROUP_ROSTER_UPDATE") ticker() fire("SPELLS_CHANGED")
assert(cast(c[1])=="spell:Rejuvenation:party2" and cast(clicks(b2)[2])=="spell:Regrowth:party1" and clicks(b2)[2].shown) assert(host(b1).unit=="party2")
for _,s in ipairs{"size 30","off","reset","test","move"} do cmd(s) end assert(not set("side","left") and not set("click",false) and set("rejuv",70) and set("colorDanger",{0,0,1})) assert(KeepAliveDB.side=="right" and KeepAliveDB.size==24 and KeepAliveDB.click and KeepAliveDB.enabled) noerr()'''
T['click off, overlay off, raid, unknown spell, learned in combat']='''
known[8936]=true units={player={hp=.5}} local p=btn("ERFPartySelfButton","player") boot() local c=clicks(p) local h=host(p)
assert(not c[1].shown and c[2].shown and c[2].points[1][4]==2 and sl(h,2).ghost.shown)
incombat=true known[774]=true fire("SPELLS_CHANGED") ticker() assert(not c[1].shown and not sl(h,1).shown) incombat=false fire("PLAYER_REGEN_ENABLED") assert(c[1].shown and sl(h,1).shown and c[2].points[1][4]==sl(h,2).points[1][4])
set("click",false) assert(not c[1].shown and not sl(h,1).ghost.shown) set("click",true) assert(c[1].shown) cmd("off") assert(not c[1].shown) cmd("on") assert(c[1].shown)
set("raidShow","off") inraid=true ticker() assert(not c[1].shown) inraid=false ticker() assert(c[1].shown) assert(#clicks(p)==4) noerr()'''
T['only the party frame style in use gets click buttons']='''
learn() units={player={hp=.5}} local e,c=btn("ERFPartySelfButton","player"),btn("CompactPartyFrameMember1","player") boot()
assert(#clicks(e)==4 and #clicks(c)==0) e.shown=false ticker() assert(#clicks(c)==4 and clicks(c)[1].shown and not clicks(e)[1].shown) noerr()'''
T['reload in combat: no protected work until it ends']='''
learn() incombat=true units={player={hp=.5}} local e=btn("ERFPartySelfButton","player") boot() ticker() assert(host(e).shown and #clicks(e)==0) noerr()
incombat=false fire("PLAYER_REGEN_ENABLED") assert(#clicks(e)==4 and clicks(e)[1].shown) cmd("status") noerr()'''
T['blocked protected call is reported, other addons ignored']='''
learn() units={player={hp=.5}} boot() fire("ADDON_ACTION_BLOCKED","Other","x()") noerr() fire("ADDON_ACTION_BLOCKED","KeepAlive","Frame:Show()") assert(chat[#chat]:find("Frame:Show"))'''
T['a refused client call is reported once']='''
learn() units={player={hp=.5}} btn("ERFPartySelfButton","player") set_refuse() boot()
for i=1,20 do fire("UNIT_HEALTH","player") ticker() end local n=0 for _,m in ipairs(chat) do if m:find("failed") then n=n+1 end end assert(n==1)'''
T['healing left: ranks, talents, spirit, ticks, bloom']='''
learnall() known[25299]=true bonus=100 spirit=200 talents={[104924]=5,[104916]=5,[104914]=3,[104928]=1,[104918]=1} units={player={hp=.5}} local e=btn("ERFPartySelfButton","player") boot() local s=sl(host(e),1)
local tick=(776/4+20)*1.1*1.1*1.15 local p=NS.Plan("rejuv") assert(#p==5 and p.duration==15 and p.bloom==200 and p[1]==math.floor(tick+200.5) and p.full==math.floor(5*tick+200.5))
assert(NS.HealingLeft("rejuv",15)==p[5] and NS.HealingLeft("rejuv",12)==p[4] and NS.HealingLeft("rejuv",.5)==p[1] and NS.HealingLeft("rejuv",0)==0)
assert(label(s,14)==NS.ShortAmount(p[5]) and label(s,.5)==NS.ShortAmount(p[1])) local r=NS.Plan("regrowth") assert(#r==9 and r.duration==27) local w=NS.Plan("wild") assert(#w==7 and w.bloom==0 and w[7]-w[6]>w[1])
local plain=336+7*6.6 assert(math.abs(w.full-plain*1.21)<2) noerr()'''
T['numbers follow gear and settings, never touched in combat']='''
learnall() units={player={hp=.5}} local e=btn("ERFPartySelfButton","player") boot() local s=sl(host(e),1) assert(label(s,11)=="32") incombat=true bonus=500 spirit=300 talents[104918]=1 fire("UNIT_STATS","player") fire("SPELLS_CHANGED") ticker() known[1058]=true assert(set("rejuv",70)) noerr() assert(label(s,11)=="32") known[1058]=nil
incombat=false fire("PLAYER_REGEN_ENABLED") assert(label(s,11)==tostring(32+400+300)) bonus=600 fire("UNIT_STATS","player") ticker() assert(label(s,11)==tostring(32+480+300))
set("number","seconds") assert(rawget(s.button,"DurationTextOpt")==nil) set("number","off") assert(label(s,5)=="") set("number","healing") assert(label(s,1)~="") noerr()'''
T['healing lines: native fill handles public and hidden maximum health']='''
learnall() talents[104918]=1 spirit=968 maxhp.player=2000 units={player={hp=.5}} local e=btn("ERFPartySelfButton","player") e.w=104 boot() local h=host(e) local s=sl(h,1)
s.clock.left=12 ticker()
assert(reveal(s.line.value)==1000 and s.line.max==2000 and s.line.all==s.ruler and s.button.DurationBar.all==s.ruler.fill and s.button.DurationBarOpt.direction==1)
incombat=true maxhp.player=1000 fire("UNIT_MAXHEALTH","player") assert(reveal(s.line.value)==s.line.max)
maxhp.player=secret(5000) fire("UNIT_MAXHEALTH","player") assert(reveal(s.line.max)==5000 and reveal(s.line.value)==1000)
incombat=false maxhp.player=1000 set("strips",false) assert(s.line.value==0) set("strips",true) ticker() assert(reveal(s.line.value)==1000) noerr()'''
T['wild growth slot: icon to click, never a red marker']='''
learnall() units={player={hp=.5}} local e=btn("ERFPartySelfButton","player") boot() local h=host(e) local w=sl(h,3) assert(w.container.ids[1238215] and w.ghost.shown and w.missing.alpha==0 and w.shown and #clicks(e)==4 and clicks(e)[3].shown and cast(clicks(e)[3])=="spell:Wild Growth:player")
units.player.hp=.1 fire("UNIT_HEALTH","player") assert(w.missing.alpha==0 and miss(h,1)==1)
assert(w.points[1][4]==2+2*26) set("show_regrowth",false) local c=clicks(e) assert(w.points[1][4]==2+26 and c[1].shown and not c[2].shown and c[3].shown and c[3].points[1][4]==2+26 and not sl(h,2).shown) noerr()'''
T['group bar: casts, lights, cooldowns, combat, raid']='''
learnall() units={player={hp=.7},party1={hp=.4,range=false},party2={hp=0,dead=true}} local a,b=btn("ERFPartySelfButton","player"),btn("ERFPartyHeaderUnitButton1","party1") a.top=300 b.top=400 boot() local B=bar()
assert(B.shown and B.points[1][2]==b and B.points[1][3]=="TOPLEFT") local w,t=B.buttons[1],B.buttons[2] assert(w.attr.type=="spell" and w.attr.spell=="Wild Growth" and w.attr.unit=="player" and t.attr.spell=="Tranquility" and t.attr.unit==nil)
assert(lit(w,1)==1 and lit(w,2)==1 and lit(w,3)==false and lit(t,1)==0 and lit(t,2)==1 and w.lights[2].range.alpha==.25) assert(w.cooldown.cdobj.duration==408120)
incombat=true units.player.hp=.9 fire("UNIT_HEALTH","player") assert(lit(w,1)==0) units.party2={hp=.3} ticker() assert(lit(w,3)==1) b.top=100 ticker() fire("SPELL_UPDATE_COOLDOWN") noerr()
incombat=false ticker() assert(B.points[1][2]==a) set("wildOn","target") assert(w.attr.unit=="target") set("barWild",false) assert(not w.shown and t.shown and t.points[1][4]==0) set("barTranq",false) assert(not B.shown) set("barWild",true)
set("raidShow","off") inraid=true ticker() assert(not B.shown) inraid=false ticker() assert(B.shown) cmd("off") assert(not B.shown) noerr()'''
T['group bar: not learned, moving and resetting']='''
learn() units={player={hp=.7}} local a=btn("ERFPartySelfButton","player") boot() assert(not NS.BarShown()) known[740]=true fire("SPELLS_CHANGED") ticker() assert(NS.BarShown()) local B=bar()
assert(not B.buttons[1].shown and B.buttons[2].shown) local h=handle(B) assert(not h.shown) shift(true) assert(h.shown) drag(h,111.4,222) assert(KeepAliveDB.barPos.x==111 and B.points[1][2]==UIParent and B.points[1][4]==111)
shift(false) assert(not h.shown) incombat=true shift(true) assert(not h.shown) incombat=false shift(false) shift(true) h.scripts.OnMouseDown(h,"LeftButton") shift(false) assert(h.shown and B.moving) fire("PLAYER_REGEN_DISABLED") assert(not h.shown and not B.moving)
a.shown=false ticker() assert(B.shown) cmd("move reset") assert(B.shown and KeepAliveDB.barPos==false and B.points[1][1]=="CENTER") set("barAlone",false) assert(B.shown) grouped=false ticker() assert(not B.shown) set("barAlone",true) assert(B.shown) noerr()'''
T['test fight can be dragged and comes back']='''
learnall() units={player={hp=1}} boot() cmd("test") local f=demos()[1].parent shift(true) drag(handle(f),300,150) assert(KeepAliveDB.partyPos.y==150 and f.points[1][1]=="BOTTOMLEFT" and f.points[1][4]==300) cmd("test") shift(false) shift(true) assert(not handle(f).shown) cmd("test") cmd("reset") assert(KeepAliveDB.partyPos==false and f.points[1][1]=="CENTER") noerr()'''
T['edit mode: group spells, bloom, a stand-in takes the place of the bar']='''
math.randomseed(5) learnall() units={player={hp=1}} grouped=false boot() assert(NS.BarShown()) cmd("test") local d,D=demos(),demobar() assert(not NS.BarShown() and D.shown and D.points[1][1]=="CENTER" and D.points[1][4]==bar().points[1][4])
for i=1,4 do d[i].demo.nextHit=1e9 d[i].demo.drain=0 d[i].demo.health=.4 end local w,t=D.buttons[1],D.buttons[2] w.scripts.OnClick(w) run(1) for i=1,4 do assert(d[i].demo.hots.wild and sl(d[i],3).hot.shown) assert(math.abs(d[i].demo.health-.425)<1e-6) end
assert(lit(w,4)==1 and lit(t,4)==1 and lit(w,5)==false) local ends=d[1].demo.hots.wild w.scripts.OnClick(w) assert(d[1].demo.hots.wild==ends,"cooldown ignored") t.scripts.OnClick(t) run(1) assert(d[1].demo.health>.49) local s=sl(d[1],3) assert(s.hot.line.value>.6 and s.hot.line.value<.8 and s.sizer.w>5)
d[1].demo.health=.3 d[1].demo.hots={rejuv=d[1].demo.hots.wild} run(.1) cmd("test") assert(NS.BarShown()) noerr()'''
T['demo healer uses both group spells by itself']='''
math.randomseed(9) learnall() units={player={hp=1}} boot() cmd("test") for _,h in ipairs(demos()) do if h.demo.hots then h.demo.health=.35 end end local saw={} local D=demobar() for i=1,600 do run(.1) for k=1,2 do if D.buttons[k].cooldown.cd then saw[k]=true end end end assert(saw[1]) noerr()'''
T['settings window: version stays visible and agrees with status']='''
C_AddOns.GetAddOnMetadata=function(addon,key)
    assert(addon=="KeepAlive" and key=="Version")
    return "9.8.7"
end
units={player={hp=1}} boot() cmd("")
local W=KeepAliveOptions
assert(W.version.parent==W and W.version.text=="v9.8.7")
for _,tab in ipairs(W.menu) do press(tab) assert(W.version.shown) end
local first=#chat+1 cmd("status")
assert(chat[first]:find(W.version.text,1,true))
noerr()'''
T['settings window: missing or unreadable version is safe']='''
units={player={hp=1}} boot()
C_AddOns.GetAddOnMetadata=function() return secret("hidden") end
cmd("") assert(KeepAliveOptions.version.text=="Version unknown")
C_AddOns.GetAddOnMetadata=function() return "" end
assert(NS.VersionLabel()=="Version unknown")
C_AddOns.GetAddOnMetadata=nil
local first=#chat+1 cmd("status")
assert(chat[first]:find("Version unknown",1,true)) noerr()'''
T['settings window: every control shows and changes its setting']='''
OWN=true learnall() units={player={hp=.5}} btn("ERFPartySelfButton","player") boot() assert(registered) cmd("") local W=KeepAliveOptions assert(W and W.shown) noerr()
local D=KeepAliveDB local before,n={},{toggle=0,slider=0,choice=0} for k,v in pairs(D) do before[k]=v end
for key,row in pairs(W.rows) do local old,c=D[key],row.control if type(old)=="boolean" then n.toggle=n.toggle+1 press(row) assert(D[key]==not old,key) elseif type(old)=="number" then n.slider=n.slider+1 assert(c.value==old,key) c:SetValue(old+1) assert(D[key]==old+1,key)
 elseif type(old)=="string" then n.choice=n.choice+1 press(c[#c]) assert(D[key]~=old,key) press(c[1]) press(c[#c]) end end
assert(n.toggle==41 and n.slider==23 and n.choice==10,n.toggle.." "..n.slider.." "..n.choice)
-- nothing may be missing from the window except places and the angle of the icon
local free={barPos=1,priorityPos=1,pins=1,partyPos=1,raidPos=1,inbox=1,trialPos=1,minimapAngle=1,stats=1} for k in pairs(before) do assert(free[k] or W.rows[k] or k:find("^trial"),"no control for "..k) end
cmd("reset") for k,v in pairs(before) do if type(v)~="table" then assert(D[k]==v,k) end end cmd("") assert(not W.shown) noerr()'''
T['settings window in combat: refused change springs back, health limits work']='''
learnall() units={player={hp=.5}} btn("ERFPartySelfButton","player") boot() cmd("") local R=KeepAliveOptions.rows incombat=true R.size.control:SetValue(40) assert(KeepAliveDB.size==24 and R.size.control.value==24) R.rejuv.control:SetValue(70) assert(KeepAliveDB.rejuv==70)
press(R.enabled) assert(KeepAliveDB.enabled) press(R.glow) assert(not KeepAliveDB.glow and R.glowAlpha.alpha==.4 and R.number.alpha==1) press(R.glow) assert(R.glowAlpha.alpha==1) press(KeepAliveOptions.edit) assert(not NS.TestFrame()) noerr()'''
T['colors reach marker, border and lights']='''
learnall() units={player={hp=.3}} local e=btn("ERFPartySelfButton","player") boot() cmd("") set("colorMissing",{0,0,1}) set("colorDanger",{0,1,0}) local h=host(e) assert(sl(h,1).edge.tex[3]==1 and sl(h,1).edge.tex[1]==0) local al,g=border(h) assert(al==1 and g==1) assert(bar().buttons[1].lights[1].color.tex[3]==1)
local sw=KeepAliveOptions.rows.colorGlow.control sw.scripts.OnClick(sw) ColorPickerFrame.info.swatchFunc() assert(KeepAliveDB.colorGlow[2]==.2) ColorPickerFrame.info.cancelFunc() assert(KeepAliveDB.colorGlow[2]==1 and KeepAliveDB.colorGlow[3]==.75) noerr()'''
T['health bar stretch: chained from the health edge, sized by healing']='''
learnall() talents[104918]=1 spirit=968 maxhp.player=2000 units={player={hp=.5}} local e=btn("ERFPartySelfButton","player") local b=hbar(e) hbar(e) boot() local h=host(e) local g=h.glow local r,o,w=unpack(g.parts)
assert(g.clip.shown and g.clip.all==b and g.clip.level==b.level+1 and g.clip.alpha==.45) assert(at(w.sizer,b.fill,"TOPLEFT","TOPRIGHT") and at(o.sizer,r.bar.fill,"BOTTOMLEFT","BOTTOMRIGHT") and at(r.sizer,w.bar.fill,"TOPLEFT","TOPRIGHT"))
assert(math.abs(span(r)-100)<1e-6 and r.bar.all==r.ruler.fill and r.timer.parent.DurationBar==r.timer and r.timer.parent.DurationBarOpt.direction==1) assert(o.source.slots.regrowth.ids[9858] and w.source.slots.wild.ids[408120] and r.source.slots.rejuv.filter=="HELPFUL|PLAYER")
incombat=true maxhp.player=1000 fire("UNIT_MAXHEALTH","player") assert(math.abs(span(r)-200)<1e-6) maxhp.player=100 fire("UNIT_MAXHEALTH","player") assert(span(r)>=200 and g.clip.all==b)
maxhp.player=secret(4000) ticker() assert(span(r)==50 and g.clip.shown) b.w=100 maxhp.player=2000 ticker() assert(math.abs(span(r)-50)<1e-6)
assert(set("glowAlpha",80) and g.clip.alpha==.8 and set("glow",false) and not g.clip.shown and set("glow",true) and g.clip.shown) assert(not set("colorGlow",{0,0,1})) incombat=false assert(set("colorGlow",{0,0,1}) and o.bar.barcolor[3]==1) set("anyCaster",true) assert(w.source.slots.wild.filter=="HELPFUL") noerr()'''
T['health bar stretch: other fill directions, other frames, locked or missing bar']='''
learnall() units={player={hp=.5},party1={hp=.5}} local e,c=btn("ERFPartySelfButton","player"),btn("CompactPartyFrameMember1","party1") local b=hbar(e) b.orientation="VERTICAL" local cb=hbar(c) cb.reverse=true c.healthBar=cb
boot() assert(not at(host(e).glow.parts[3].sizer,b.fill,"TOPLEFT","TOPRIGHT")) local r,o,w=unpack(host(e).glow.parts) assert(at(w.sizer,b.fill,"BOTTOMLEFT","TOPLEFT") and at(o.sizer,r.bar.fill,"BOTTOMRIGHT","TOPRIGHT") and r.bar.orientation=="VERTICAL" and r.ruler.orientation=="VERTICAL" and math.abs(span(r)-40*NS.Plan("rejuv").full/4000)<1e-6) noerr()'''
T['health bar stretch: blizzard frame filling from the right']='''
learnall() units={player={hp=.5}} local c=btn("CompactPartyFrameMember1","player") local cb=hbar(c) cb.reverse=true c.healthBar=cb boot() local r=host(c).glow.parts[3] assert(at(r.sizer,cb.fill,"TOPRIGHT","TOPLEFT") and r.bar.reverse==true) noerr()'''
T['health bar stretch: stays away from a locked or missing health bar']='''
learnall() units={player={hp=.5},party1={hp=.5}} local e=btn("ERFPartySelfButton","player") btn("ERFPartyHeaderUnitButton1","party1") hbar(e) lockglow=true boot() local g=host(e).glow assert(not g.clip.shown and g.clip.all==nil) lockglow=false cmd("status") noerr()
local said for _,m in ipairs(chat) do if m:find("party1: healing on the health bar found no health bar") then said=true end end assert(said)'''
T['test fight: stretch grows with a HoT and drains, unlearned spells are shown']='''
math.randomseed(5) units={player={hp=1}} boot() cmd("test") local d,D=demos(),demobar() assert(D.buttons[1].shown and D.buttons[2].shown and sl(d[1],3).shown and not NS.BarShown()) for i=1,4 do d[i].demo.nextHit=1e9 d[i].demo.drain=0 d[i].demo.health=.4 end
local g=d[1].glow assert(g.clip.shown and at(g.parts[3].sizer,d[1].demo.bar,"TOPLEFT","TOPRIGHT") and g.parts[1].sizer.w>5) assert(g.parts[1].bar.value==0) click(d[1],1) run(3) local total=g.parts[1].bar.value+g.parts[1].bloom.bar.value assert(total>.7 and total<.85 and total==sl(d[1],1).hot.line.value) click(d[2],3) run(1) assert(d[3].demo.hots.wild and g.parts[3].bar.value>.8) for i=1,4 do d[i].demo.health=1 end run(7) assert(g.parts[3].bar.value==0)
click(d[1],2) run(.1) assert(g.parts[2].bar.value+g.parts[2].bloom.bar.value>.9) d[1].demo.health=.01 d[1].demo.nextHit=0 run(.1) assert(d[1].demo.deadUntil and g.parts[2].bar.value==0) noerr()'''
T['files missing after an update: says so instead of failing']='''
NS.SyncBar=nil boot() assert(ticker==false and chat[1]:find("start it again")) cmd("") assert(chat[2]:find("start it again"))'''
T['wild growth not in talents: status says why']='''
learn() known[740]=true units={player={hp=.5}} btn("ERFPartySelfButton","player") boot() cmd("status") local said for _,m in ipairs(chat) do if m:find("group bar, Wild Growth: not learned, or not in your current talents") then said=true end end assert(said and not bar().buttons[1].shown) noerr()'''
T['trial: start page, fight, clicks, result, best, sharing']='''
units={player={hp=1}} boot() set("show_wild",false) set("click",false) cmd("trial") local W=KeepAliveTrial local F=W.menu.pages.fights assert(W.shown and F.shown and not W.fight.shown) press(F.cards[1]) assert(W.fight.shown and not F.shown)
local H=trialhosts() assert(#H==5) for i=1,3 do assert(sl(H[1],i).shown and sl(H[1],i).demoButton.shown) end click(H[1],1) play(2) assert(not sl(H[1],1).hot.shown,"cast during countdown") play(1.5) click(H[1],1) play(.1) local s=sl(H[1],1) assert(s.hot.shown and s.hot.text.text=="1.4k" or s.hot.text.text=="1.5k",s.hot.text.text)
assert(H[1].glow.parts[1].bar.value+H[1].glow.parts[1].bloom.bar.value>.9) click(H[2],1) play(.1) assert(not sl(H[2],1).hot.shown) play(1.4) assert(sl(H[2],1).hot.shown,"click during the global cooldown was lost") play(1.5) press(W.group.buttons[1]) play(.5) assert(W.cast.shown and W.cast.text.text=="Wild Growth") play(3) assert(sl(H[4],3).hot.shown and W.group.buttons[1].cooldown.cd)
play(70) assert(W.card.shown and not W.fight.shown and not H[1].shown) local total=KeepAliveDB.trialBest[1] assert(total>=0) assert(W.card.copy.text:find("/keepalive trial 1%-%d+")) local B=W.card.buttons assert(W.card.main.shown and not W.card.sharing.shown) press(button(W.card.main,"Share...")) assert(W.card.sharing.shown and not W.card.main.shown) press(button(W.card.sharing,"To party")) assert(#said==1 and said[1]:find("^PARTY:")) press(button(W.card.sharing,"To guild")) assert(#said==1) press(button(W.card.sharing,"Screenshot")) assert(shots==0 and not B.shown and W.card.photo.shown and W.card.photo.text:find("/keepalive trial 1%-")) runlater() assert(shots==1) fire("SCREENSHOT_SUCCEEDED") assert(B.shown and not W.card.photo.shown) press(button(W.card.sharing,"Copy text")) assert(W.card.copyBox.shown) W.card.copy.scripts.OnEditFocusLost() assert(not W.card.copyBox.shown)
press(button(W.card.main,"Try again")) assert(W.fight.shown) press(button(W.fight,"Give up")) assert(F.shown and F.cards[1].best.text=="best "..total) cmd("reset") assert(KeepAliveDB.trialBest[1]==total) cmd("trial") assert(not W.shown) noerr()'''
T['trial: following the hints wins, practice is not counted']='''
units={player={hp=1}} boot() cmd("trial") local W=KeepAliveTrial local F=W.menu.pages.fights F.hints.checked=true F.hints.scripts.OnClick(F.hints) F.code.text="2-4242" press(button(F,"Play")) local H=trialhosts()
play(96,function() if not W.fight.shown then return end local t=W.pointer.shown and W.pointer.target if not t then return end if t.demoButton then t.demoButton.scripts.OnClick(t.demoButton,W.pointer.right.shown and "RightButton" or "LeftButton") else t.scripts.OnClick(t) end end)
assert(W.card.shown and W.card.grade.text=="S",W.card.total.text) assert(KeepAliveDB.trialBest==nil and #KeepAliveDB.trialHistory==0 and not W.card.copyBox.shown and W.card.note.text:find("Practice")) assert(not W.card.share.shown) noerr()'''
T['trial: codes, real combat closes it, moves with shift']='''
units={player={hp=1}} boot() cmd("trial 9-1") assert(not rawget(_G,"KeepAliveTrial")) cmd("trial 3-99") local W=KeepAliveTrial assert(W.fight.shown and W.name.text:find("Chaos")) shift(true) drag(handle(W),40,50) assert(KeepAliveDB.trialPos.x==40) shift(false)
play(5) fire("PLAYER_REGEN_DISABLED") incombat=true assert(not W.shown) cmd("trial") assert(not W.shown) incombat=false cmd("trial") assert(W.shown and W.menu.pages.fights.shown) cmd("trial 2-5") assert(W.fight.shown) play(8) assert(not W:IsProtected()) noerr()'''
T['trial: same code and same clicks give the same fight and score']='''
units={player={hp=1}} boot() local function one(code) local l,s=NS.Trial.ParseCode(code) local g=NS.Trial.New(l,s) while not g.over do if not g.casting and g.ready<=g.t then local k,w=NS.Trial.Advise(g) if k then NS.Trial.Cast(g,k,w) end end NS.Trial.Step(g) end return NS.Trial.ShareText(NS.Trial.Score(g)) end
assert(one("2-77")==one("2-77") and one("2-77")~=one("2-78")) for _,c in ipairs{"","2","5-1","2-0","2-100000","x"} do assert(NS.Trial.ParseCode(c)==nil,c) end for l=1,3 do for s=1,40 do assert(#one(l.."-"..s*2499)<=255) end end'''
T['trial: overlapping rules: range, death, mana, tranquility, early renewal']='''
units={player={hp=1}} boot() local Tr=NS.Trial local g=Tr.New(1,5) g.script={events={},hits={}} local p=g.players p[3].away=true p[3].awayUntil=1 assert(not Tr.Cast(g,"rejuv",3)) p[4].dead=true assert(not Tr.Cast(g,"rejuv",4)) p[1].hp=3000 p[5].hp=1000 p[2].hp=1000
assert(Tr.Cast(g,"rejuv",1) and g.casts[1].value<.7) assert(Tr.Cast(g,"rejuv",1) and not g.queue,"double click") for i=1,15 do Tr.Step(g) end assert(Tr.Cast(g,"rejuv",1) and g.casts[2].value==.2) for i=1,150 do Tr.Step(g) end assert(p[1].hp==3000+1450) local m=g.mana g.mana=100 assert(not Tr.Cast(g,"rejuv",1)) g.mana=m
for _,x in ipairs(p) do x.hp=500 end p[3].away=false assert(Tr.Cast(g,"tranq")) assert(g.casts[3].value==1) for i=1,40 do Tr.Step(g) end assert(p[2].hp==500+1300 and p[4].hp==500) assert(Tr.Cast(g,"regrowth",2)) for i=1,20 do Tr.Step(g) end assert(p[2].hp==500+1300+1100 and g.cooldown.tranq>900)'''
T['healing touch icon: left highest rank, right cheap rank, no marker, no aura']='''
learnall() for _,id in ipairs{5185,5186,5187,5188,5189,6778} do known[id]=true end units={player={hp=.1},party1={hp=.5}} local e,b=btn("ERFPartySelfButton","player"),btn("ERFPartyHeaderUnitButton1","party1") boot() local h=host(b) local s,c=sl(h,4),clicks(b)[4]
assert(s.shown and not s.container and s.ghost.shown and s.missing.alpha==0 and c.shown and cast(c)=="spell:Healing Touch:party1" and rcast(c)=="spell:5188") assert(c.points[1][4]==2+3*26 and s.points[1][4]==c.points[1][4])
assert(#h.glow.parts==3 and c.pass=="MiddleButton") cmd("touchRank 10") assert(KeepAliveDB.touchRank==10) assert(rcast(c)=="spell:5189") set("touchRank",2) assert(rcast(c)=="spell:5186")
for _,id in ipairs{5186,5187,5188,5189,6778} do known[id]=nil end fire("SPELLS_CHANGED") ticker() assert(rcast(c)==nil and c.pass=="RightButton,MiddleButton" and c.shown) set("click",false) assert(not s.shown and not c.shown) set("click",true) set("show_touch",false) assert(not s.shown and not c.shown) noerr()'''
T['swiftmend: right click on the HoTs, passes the click on when not learned']='''
learnall() units={player={hp=.5}} local e=btn("ERFPartySelfButton","player") boot() local c=clicks(e) for i=1,3 do assert(rcast(c[i])==nil and c[i].pass=="RightButton,MiddleButton") end assert(not bar().buttons[3].shown)
incombat=true known[18562]=true fire("SPELLS_CHANGED") ticker() noerr() incombat=false fire("PLAYER_REGEN_ENABLED") assert(rcast(c[1])=="spell:18562" and rcast(c[2])=="spell:18562" and rcast(c[3])==nil and c[1].pass=="MiddleButton" and cast(c[1])=="spell:Rejuvenation:player")
local s=bar().buttons[3] assert(s.shown and s.attr.unit=="target" and s.attr.spell=="Swiftmend" and lit(s,1)==0 and s.cooldown.cdobj.duration==18562) units.player.hp=.4 fire("UNIT_HEALTH","player") assert(lit(s,1)==1)
c[1].scripts.OnEnter(c[1]) assert(tip[1]=="Rejuvenation" and tip[2]:find("Swiftmend")) c[1].scripts.OnLeave() incombat=true c[1].scripts.OnEnter(c[1]) assert(not tip[1]) incombat=false set("swift",false) assert(rcast(c[1])==nil) set("barSwift",false) assert(not s.shown) cmd("status") noerr()'''
T['your mana on the group bar, also when it is secret']='''
learnall() mana=.72 units={player={hp=.5}} btn("ERFPartySelfButton","player") boot() local m=bar().mana assert(m.shown and m.value==72 and m.text.text=="Mana 72%") local up=bar().buttons[1].points[1][5] assert(up>0)
incombat=true mana=.31 fire("UNIT_POWER_UPDATE","player") assert(m.text.text=="Mana 31%" and reveal(m.value)==31) noerr() incombat=false set("barMana",false) assert(not m.shown and bar().buttons[1].points[1][5]==0) noerr()'''
T['test fight: swiftmend and healing touch']='''
math.randomseed(5) units={player={hp=1}} boot() cmd("test") local d,D=demos(),demobar() for i=1,4 do d[i].demo.nextHit=1e9 d[i].demo.drain=0 d[i].demo.health=.2 d[i].demo.roams=nil end local x=d[1].demo
rclick(d[1],1) assert(x.health==.2) click(d[1],1) rclick(d[1],1) assert(math.abs(x.health-.5)<1e-6 and x.hots.rejuv and D.buttons[3].cooldown.cd) rclick(d[1],2) assert(math.abs(x.health-.5)<1e-6,"cooldown") rclick(d[2],4) assert(math.abs(d[2].demo.health-.35)<1e-6) click(d[2],4) assert(math.abs(d[2].demo.health-.8)<1e-6)
press(D.buttons[3]) assert(chat[#chat]:find("right%-click")) assert(D.mana.shown) noerr()'''
T['bars glide between the steps']='''
math.randomseed(5) units={player={hp=1}} boot() set("partyWidth",130) cmd("test") local h=demos()[1] for i=1,4 do demos()[i].demo.nextHit=1e9 demos()[i].demo.drain=0 end local f=h.all.parent local x=h.demo x.health=1 run(1) click(h,1) run(.2) local w=x.bar.w assert(w==130) x.health=.5
local last,line=w,sl(h,1).hot.line.value for i=1,40 do f.scripts.OnUpdate(f,.016) assert(x.bar.w<=last+1.5 and last-x.bar.w<15,"jump") assert(x.bar.w<last or x.bar.w<75) last=x.bar.w end assert(last<72 and last>64) f.scripts.OnUpdate(f,.016) assert(sl(h,1).hot.line.value<line) run(.1) line=sl(h,1).hot.line.value for i=1,4 do f.scripts.OnUpdate(f,.02) assert(sl(h,1).hot.line.value<line,"line stands still") line=sl(h,1).hot.line.value end
cmd("test") cmd("trial 1-5") local W=KeepAliveTrial play(3.2) local t=trialhosts()[1] click(t,1) play(.1) local a=sl(t,1).hot.line.value for i=1,4 do W.scripts.OnUpdate(W,.02) local b=sl(t,1).hot.line.value assert(b==a) end play(3.1) assert(sl(t,1).hot.line.value<a) noerr()'''
T['trial: history and stats page']='''
units={player={hp=1}} boot() cmd("trial") local W=KeepAliveTrial local P=W.menu.pages press(W.menu.tabs[2]) assert(P.stats.shown and not P.fights.shown and P.stats.tiles[1].value.text==0 and P.stats.recent.text:find("Nothing here")) noerr()
for s=1,3 do cmd("trial 1-"..s) if not W.fight.shown then cmd("trial 1-"..s) end play(70) assert(W.card.shown) end assert(#KeepAliveDB.trialHistory==3) press(button(W.card.main,"My stats")) assert(P.stats.shown and not W.card.shown and P.stats.tiles[1].value.text==3) assert(P.stats.rows[1].code=="1-3" and P.stats.rows[3].shown and not P.stats.rows[4].shown and P.stats.chart.bars[3].shown and not P.stats.chart.bars[4].shown)
press(P.stats.filters[3]) assert(P.stats.tiles[1].value.text==0 and not P.stats.rows[1].shown and P.stats.filters[3].enabled==false and P.stats.filters[1].enabled) press(P.stats.filters[2]) assert(P.stats.tiles[1].value.text==3) press(P.stats.rows[2]) assert(W.card.shown and not W.menu.bar.shown and W.card.code.text:find("1%-2") and W.card.main==W.card.rows.past) press(button(W.card.main,"Play it again")) assert(W.fight.shown) press(button(W.fight,"Give up")) assert(#KeepAliveDB.trialHistory==3 and P.fights.shown)
assert(P.fights.coachTitle.text:find("Work on") and P.fights.cards[1].best.text:find("best") and P.fights.cards[2].best.text=="not played") press(W.menu.tabs[4]) assert(P.guide.shown) cmd("reset") assert(#KeepAliveDB.trialHistory==3) noerr()'''
T['trial: damaged history, long history, summary numbers']='''
local Tr=NS.Trial local function R(level,total,wipe) return {level=level,code=level.."-7",total=total,wipe=wipe,deaths=0,parts={alive=total,choice=100,speed=100,mana=100,ready=100}} end local h={} for i=1,320 do Tr.Record(h,R(1+i%3,i%100,i%2==0),i) end assert(#h==300 and h[1].time==21)
local s=Tr.Summary(h) assert(s.count==300 and s.best==99 and #s.scores==20 and s.scores[20]==20 and s.latest[1].time==320 and s.wipes==150 and s.weakest.key=="alive" and s.parts.alive==16) assert(Tr.Summary(h,2).count==100 and Tr.Summary({}).weakest==nil and Tr.Summary({R(1,100)}).weakest==nil)
local good=R(1,50) good.time=1 local bad=Tr.CleanHistory({good,5,{},{level=9,code="9-1",time=1,total=1,deaths=0,parts={}},{level=1,code="2-1",time=1,total=1,deaths=0,parts=good.parts}}) assert(#bad==1 and #Tr.CleanHistory("x")==0)
units={player={hp=1}} KeepAliveDB={trialHistory={good,"x"},trialBest=7} boot() cmd("trial") press(KeepAliveTrial.menu.tabs[2]) assert(KeepAliveTrial.menu.pages.stats.rows[1].shown) noerr()'''
T['trial: swiftmend, both healing touches, right clicks']='''
units={player={hp=1}} boot() cmd("trial 1-5") local W,H=KeepAliveTrial,trialhosts() play(3) local Tr=NS.Trial rclick(H[2],1) play(.1) assert(W.hint.text:find("Swiftmend needs")) press(W.group.buttons[3]) play(.1) assert(W.hint.text:find("Right%-click")) click(H[2],1) play(1.6) rclick(H[2],1) play(.1) assert(W.group.buttons[3].cooldown.cd and sl(H[2],1).hot.shown) assert(W.group.mana.shown and W.group.mana.text.text:find("%%$"))
play(1.5) rclick(H[2],4) play(.1) assert(W.cast.text.text=="Small Healing Touch") play(2) click(H[2],4) play(.1) assert(W.cast.text.text=="Healing Touch") noerr()
local g=Tr.New(1,5) g.script={events={},hits={}} local p=g.players p[1].hp=1000 assert(not Tr.Cast(g,"swift",1)) Tr.Cast(g,"rejuv",1) for i=1,15 do Tr.Step(g) end assert(Tr.Cast(g,"swift",1) and g.casts[2].value==1 and p[1].hots.rejuv and p[1].hp==2200) for i=1,15 do Tr.Step(g) end local ok,why=Tr.Cast(g,"swift",1) assert(not ok and why:find("not ready"))
local hp=p[1].hp assert(Tr.Cast(g,"touch",1)) for i=1,30 do Tr.Step(g) end assert(p[1].hp>=hp+2500) assert(Tr.Cast(g,"touch",2) and g.casts[4].value==.2)'''
T['result card: counts up, colors, notes, moments, photo without an answer']='''
units={player={hp=1}} boot() cmd("trial") local C=KeepAliveTrial.card local function R(o) local r={level=2,rules=NS.Trial.LEVELS[2],code="2-7",total=80,grade="A",title="Steady Hand",deaths=0,wipe=false,reaction=1,overheal=.1,tip="T",moments={},count={blooms=7,renewed=2},parts={alive=100,choice=70,speed=45,mana=20,ready=90}} for k,v in pairs(o or {}) do r[k]=v end return r end
C.Fill(R(),{name="Leafy"}) assert(C.total.text==0 and C.note.text:find("first")) for i=1,9 do C.scripts.OnUpdate(C,.1) end assert(C.total.text==80 and C.meters[2].text.text==70 and math.abs(C.meters[2].value-.7)<1e-9 and C.scripts.OnUpdate==nil) assert(C.meters[1].barcolor[2]>C.meters[1].barcolor[1] and C.meters[4].barcolor[1]>.9 and C.lesson.text:find("No costly moments") and not C.moments[1].shown and C.facts[1].value.text=="None" and C.facts[4].value.text=="7/9")
C.Fill(R({count={casts={},blooms=0,renewed=0}}),{name="Leafy"}) assert(C.lesson.text=="No spells cast")
C.Fill(R({total=91}),{name="L",best=80}) assert(C.note.text:find("+11",1,true)) C.Fill(R(),{name="L",best=80}) assert(C.note.text:find("Equals")) C.Fill(R({wipe=true,deaths=1}),{name="L",best=95}) assert(C.note.text:find("95") and C.facts[1].value.text=="Wipe")
for _,k in ipairs{"rejuv","regrowth","wild","touch","small","swift","tranq","innervate","blast","focus","crush","bleed","death","danger"} do C.Fill(R({moments={{t=65,text="x",icon=k}}}),{name="L"}) end assert(C.moments[1].time.text=="1:05" and C.moments[1].shown and not C.moments[2].shown)
later={} press(button(C.sharing,"Screenshot")) press(button(C.sharing,"Screenshot")) assert(#later==2) runlater() assert(shots==1 and C.buttons.shown) fire("SCREENSHOT_SUCCEEDED") noerr()
local g=NS.Trial.New(3,5) while not g.over do NS.Trial.Step(g) end for _,m in ipairs(NS.Trial.Score(g).moments) do assert(type(m.icon)=="string" and #m.text>10) end'''
T['minimap icon: menu, on and off, dragging, hiding, combat']='''
learn() units={player={hp=.5}} local e=btn("ERFPartySelfButton","player") boot() local B=KeepAliveMinimapButton assert(B.shown and B.parent==Minimap and not B.icon.grey) local function click(m) B.scripts.OnClick(B,m) end
click("RightButton") assert(not KeepAliveDB.enabled and B.icon.grey and not host(e).shown) click("RightButton") assert(KeepAliveDB.enabled and not B.icon.grey) B.scripts.OnEnter(B) assert(tip[1]=="KeepAlive" and tip[2]=="On")
click("LeftButton") local n=0 for _ in pairs(menu) do n=n+1 end assert(n==7) menu["My healing"]() menu["My healing"]() assert(KeepAliveHealing.shown) menu["Turn off"]() assert(not KeepAliveDB.enabled) click("LeftButton") menu["Turn on"]() assert(KeepAliveDB.enabled) menu["Settings"]() assert(KeepAliveOptions.shown) menu["Trials"]() assert(KeepAliveTrial.shown and KeepAliveTrial.menu.pages.fights.shown) menu["Edit mode"]() assert(NS.TestFrame()) click("LeftButton") menu["Leave edit mode"]() assert(not NS.TestFrame())
cursor={900,900} B.scripts.OnDragStart(B) B.scripts.OnUpdate(B) B.scripts.OnDragStop(B) assert(KeepAliveDB.minimapAngle==90 and not B.scripts.OnUpdate and math.abs(B.points[1][5]-75)<1e-6 and math.abs(B.points[1][4])<1e-6) cursor={1000,800} B.scripts.OnDragStart(B) rawset(_G,"GetMinimapShape",function() return "SQUARE" end) B.scripts.OnUpdate(B) B.scripts.OnDragStop(B) assert(KeepAliveDB.minimapAngle==45 and math.abs(B.points[1][4]-75)<1e-6 and math.abs(B.points[1][5]-75)<1e-6)
incombat=true KeepAliveTrial.shown=false click("LeftButton") click("RightButton") assert(KeepAliveDB.enabled) menu["Trials"]() menu["Edit mode"]() assert(not KeepAliveTrial.shown and not NS.TestFrame()) B.scripts.OnDragStart(B) B.scripts.OnUpdate(B) B.scripts.OnDragStop(B) incombat=false set("minimap",false) assert(not B.shown and not KeepAliveDB.minimap) set("minimap",true) assert(B.shown) noerr()'''
T['minimap icon: stays hidden after login']='''
KeepAliveDB={minimap=false,minimapAngle=999} learn() units={player={hp=.5}} boot() assert(rawget(_G,"KeepAliveMinimapButton")==nil and KeepAliveDB.minimapAngle==205) cmd("") set("minimap",true) assert(KeepAliveMinimapButton.shown) noerr()'''
T['edit mode: alone everything is on screen, tabs move it, leaving and combat bring the real bar back']='''
learnall() known[29166]=true known[18562]=true units={player={hp=1}} grouped=false boot() local C=bar() assert(C.shown and C.points[1][1]=="CENTER") local i=C.buttons[4] assert(i.shown and i.attr.unit=="player" and i.attr.spell=="Innervate" and #i.lights==0)
cmd("edit") local f,D=demos()[1].parent,demobar() assert(NS.TestFrame()==f and D.shown and not C.shown) local box for _,x in ipairs(frames) do if x.state then box=x end end assert(box.shown and box.state.text:find("real spells"))
local h=handle(D) local tab=h.tab assert(tab.parent==D and handle(f).tab.parent==f and not h.shown) tab.scripts.OnMouseDown(tab,"RightButton") assert(not D.moving) tab.scripts.OnMouseDown(tab,"LeftButton") assert(D.moving) ticker() D.left,D.bottom=444,333 tab.scripts.OnMouseUp(tab) assert(KeepAliveDB.barPos.x==444 and D.points[1][4]==444)
set("enabled",false) assert(box.state.text:find("switched off") and D.shown) set("enabled",true) set("barWild",false) assert(not D.buttons[1].shown) press(button(box,"Done")) assert(not box.shown and not f.shown and C.shown and C.points[1][4]==444 and not C.buttons[1].shown)
cmd("edit") assert(box.shown) press(button(box,"Panels back in place")) assert(D.points[1][1]=="CENTER" and KeepAliveDB.barPos==false) run(1) press(D.buttons[4]) assert(D.buttons[4].cooldown.cd) local m=D.mana.value run(.1) assert(D.mana.value>m+20)
fire("PLAYER_REGEN_DISABLED") incombat=true assert(not f.shown and not box.shown and C.shown) ticker() cmd("edit") assert(not f.shown) noerr()'''
T['edit mode: over party frames, above the sample party, in a raid']='''
learnall() units={player={hp=1}} local e=btn("ERFPartySelfButton","player") boot() cmd("edit") local D,f=demobar(),demos()[1].parent assert(D.points[1][2]==e) e.shown=false ticker() assert(D.points[1][1]=="CENTER") set("barAlone",false) assert(D.points[1][2]==f and D.points[1][3]=="TOPLEFT") set("raidShow","off") inraid=true ticker() assert(D.shown) cmd("edit") assert(not NS.BarShown()) noerr()'''
T['switching on says why nothing is visible']='''
learnall() units={player={hp=1}} grouped=false local e=btn("ERFPartySelfButton","player") e.shown=false boot() cmd("on") assert(chat[#chat]:find("You are alone")) grouped=true cmd("on") assert(chat[#chat]:find("find your party frames")) set("raidShow","off") inraid=true cmd("on") assert(chat[#chat]:find("hidden in raids")) inraid=false e.shown=true cmd("on") assert(chat[#chat]:find("on%.$")) grouped=false cmd("off") assert(chat[#chat]:find("off%.$")) noerr()'''
T['trial: a click while busy is never lost, a running HoT can be renewed']='''
units={player={hp=1}} boot() local Tr=NS.Trial local g=Tr.New(1,5) g.script={events={},hits={}} local p=g.players local function go(n) for i=1,n do Tr.Step(g) end end
assert(Tr.Cast(g,"rejuv",1)) go(6) assert(Tr.Cast(g,"rejuv",1) and g.queue) go(9) assert(#g.casts==2 and p[1].hots.rejuv.start==g.t) go(15) assert(Tr.Cast(g,"wild")) go(1) assert(Tr.Cast(g,"rejuv",3) and Tr.Cast(g,"rejuv",4)) go(30) assert(p[4].hots.rejuv and not p[3].hots.rejuv and #g.casts==4)
go(15) Tr.Cast(g,"regrowth",5) go(1) assert(Tr.Cast(g,"swift",5)) go(20) assert(g.cooldown.swift>g.t) local ok,why=Tr.Cast(g,"swift",5) assert(not ok and why:find("not ready")) go(15) Tr.Cast(g,"regrowth",1) go(1) p[3].dead=true ok,why=Tr.Cast(g,"rejuv",3) assert(not ok and why:find("dead")) g.mana=650 Tr.Cast(g,"regrowth",2) go(20) assert(g.message=="Not enough mana")'''
T['trial: cancelling costs nothing, is no mistake and no help']='''
units={player={hp=1}} boot() local Tr=NS.Trial local g=Tr.New(1,5) local nova={t=0,kind="blast",text="x",impact=3.5} g.script={events={nova},hits={}} local p=g.players local function go(n) for i=1,n do Tr.Step(g) end end
assert(not Tr.Cancel(g)) p[1].hp=1500 go(1) assert(p[1].episode and not p[1].episode.delay) local m=g.mana assert(Tr.Cast(g,"touch",1)) go(5) assert(p[1].episode.delay and #g.casts==1) Tr.Cast(g,"rejuv",1) assert(Tr.Cancel(g) and not g.casting and not g.queue and #g.casts==0 and #g.started==0 and not p[1].episode.delay) go(1) assert(g.mana>=m and p[1].hp==1500 and not p[1].episode.delay)
assert(Tr.Cast(g,"wild")) go(1) assert(nova.ready) Tr.Cancel(g) assert(nova.ready==nil) go(60) assert(nova.ready==false) local n=#g.moments assert(Tr.Cast(g,"touch",2) and #g.moments==n+1) Tr.Cancel(g) assert(#g.moments==n) assert(Tr.Cast(g,"regrowth",2),"blocked after cancelling") go(21) assert(p[2].hots.regrowth)
local mana=g.mana Tr.Cast(g,"tranq") go(1) Tr.Cancel(g) assert(g.mana<mana-800 and #g.casts==2 and not g.casting)'''
T['trial: innervate refills mana once']='''
units={player={hp=1}} boot() local Tr=NS.Trial local g=Tr.New(1,5) g.script={events={},hits={}} local function go(n) for i=1,n do Tr.Step(g) end end
assert(Tr.Cast(g,"innervate") and g.casts[1].value==.3 and g.moments[1].text:find("100%%")) g=Tr.New(1,5) g.script={events={},hits={}} g.mana=3000 assert((Tr.Advise(g))=="innervate") assert(Tr.Cast(g,"innervate",3) and g.casts[1].value==1 and #g.started==0) go(100) assert(math.abs(g.mana-(2900+2700))<1) go(150) assert(math.abs(g.mana-(2900+4500+1125))<60) assert(not Tr.Cast(g,"innervate"))
g=Tr.New(1,5) g.script={events={},hits={}} g.mana=4000 g.players[4].hp=900 Tr.Cast(g,"innervate") assert(g.casts[1].value==.4)'''
T['trial window: escape, moving and the cast bar cancel']='''
units={player={hp=1}} boot() cmd("trial 1-5") local W,H=KeepAliveTrial,trialhosts() local function key(k) W.scripts.OnKeyDown(W,k) return W.propagate end assert(W.propagate and key("ESCAPE")) play(3.1) assert(key("ESCAPE") and key("W"))
click(H[1],2) play(.3) assert(W.cast.shown) click(H[1],1) play(.1) assert(W.cast.text.text=="Regrowth, next: Rejuvenation") assert(key("W")) assert(W.cast.shown) assert(not key("ESCAPE")) assert(not W.cast.shown and W.hint.text:find("Cancelled")) assert(key("ESCAPE"),"escape must close the window again")
play(.1) click(H[1],2) play(.2) fire("PLAYER_STARTED_MOVING") assert(not W.cast.shown) click(H[1],2) play(.2) assert(W.cast.mouse) W.cast.scripts.OnMouseDown(W.cast) assert(not W.cast.shown) press(W.group.buttons[4]) play(.1) assert(W.group.buttons[4].cooldown.cd)
press(button(W.fight,"Give up")) fire("PLAYER_STARTED_MOVING") incombat=true W.scripts.OnKeyDown(W,"ESCAPE") noerr()'''
T['statistics: casts and blooms in real play']='''
learnall() known[1058]=true known[5185]=true known[5186]=true known[18562]=true talents[104918]=1 spirit=100 names.party1="Bob" units={player={hp=1},party1={hp=1}} local e=btn("ERFPartyHeaderUnitButton1","party1") boot() local n=0
local function go(id,target,g) n=n+1 fire("UNIT_SPELLCAST_SENT","player",target,g or "c"..n,id) fire("UNIT_SPELLCAST_SUCCEEDED","player",g or "c"..n,id) end local function wait(s) now=now+s ticker() end local S=function() return KeepAliveDB.stats end
incombat=true go(1058,"Bob") wait(5) assert(S().blooms==0) go(774,"Bob") assert(S().renewed==1 and S().casts.rejuv==2) wait(12) assert(S().blooms==1) wait(30) assert(S().blooms==1) go(774,"Bob") wait(11.8) go(774,"Bob") assert(S().blooms==2 and S().renewed==1,"renewed in the last moment") wait(12) assert(S().blooms==3)
go(774,"Bob") go(774,"Leafy") go(8936,"Bob") wait(12) assert(S().blooms==5) wait(9) assert(S().blooms==6) go(774,"Bob") units.party1.dead=true wait(1) units.party1.dead=nil wait(12) assert(S().blooms==6,"dead players do not bloom")
go(774,"Bob") names.party1="Eve" fire("GROUP_ROSTER_UPDATE") wait(12) assert(S().blooms==6) go(774,secret("Eve")) wait(12) assert(S().blooms==6 and S().casts.rejuv==9) local c=clicks(e)[1] c.scripts.PreClick(c,"LeftButton") go(774,secret("Eve")) wait(12) assert(S().blooms==7)
go(5186,"Eve") go(5185,"Eve") go(18562,"Eve") go(99999,"Eve") assert(S().casts.touch==1 and S().casts.small==1 and S().casts.swift==1) fire("UNIT_SPELLCAST_SUCCEEDED","party1","z",774) fire("UNIT_SPELLCAST_SUCCEEDED","player","z",secret(774)) assert(S().casts.rejuv==10)
fire("UNIT_SPELLCAST_SENT","player","Eve","q",774) wait(20) assert(S().casts.rejuv==10 and S().blooms==7,"a failed cast counted") noerr() cmd("reset") assert(S().blooms==7) NS.Count.Reset() assert(S().blooms==0 and not next(S().casts)) noerr()'''
T['statistics: no Bloom without the talent, damaged data']='''
KeepAliveDB={stats={since="x",casts={rejuv=5,[3]=1,regrowth="a"},heal=7,blooms=-3,renewed=4}} learnall() units={player={hp=1}} boot() local S=KeepAliveDB.stats assert(type(S.since)=="number" and S.casts.rejuv==5 and S.casts.regrowth==nil and S.casts[3]==nil and S.blooms==0 and S.renewed==4)
fire("UNIT_SPELLCAST_SENT","player","Leafy","a",774) fire("UNIT_SPELLCAST_SUCCEEDED","player","a",774) now=now+60 ticker() assert(S.casts.rejuv==6 and S.blooms==0) noerr()'''
T['statistics: healing from the damage meter, once per fight']='''
learnall() units={player={hp=1}} meter={[3]={[774]=1000}} boot() local H=KeepAliveDB.stats.heal local function over() incombat=false fire("PLAYER_REGEN_ENABLED") runlater() end later={}
meter[4]={[774]=300,[99001]=50} over() assert(H.rejuv==300 and H.bloom==50) meter[4][774]=450 over() assert(H.rejuv==450,"a fight that goes on") meter[5]={[99002]=70,[12345]=5} over() assert(H.rejuv==450 and H.swift==70 and H.other==5) meter[4][774]=9999 over() assert(H.rejuv==450)
incombat=true fire("PLAYER_REGEN_ENABLED") meter[6]={[774]=1} runlater() assert(H.rejuv==450) meter[7]={[774]=2} fire("PLAYER_REGEN_ENABLED") runlater() over() assert(H.rejuv==453,"a fight read too early is lost") noerr()'''
T['statistics: page for real play and trials']='''
learnall() units={player={hp=1}} boot() cmd("trial") local P=KeepAliveTrial.menu.pages.casts press(KeepAliveTrial.menu.tabs[3]) assert(P.shown and P.total.text:find("Nothing") and not P.reset.shown and P.tiles[3].value.text=="-") local D=KeepAliveDB.stats D.casts={rejuv=30,small=10} D.heal={rejuv=600,bloom=200,touch=200} D.blooms,D.renewed=9,3
P.Refresh() assert(P.total.text=="40 spells" and P.rows.rejuv.bar.value==1 and P.rows.small.casts.text==10 and P.rows.rejuv.heal.text=="60%" and P.rows.small.heal.text=="see above" and P.tiles[3].value.text=="75%" and P.tiles[4].value.text=="20%" and P.reset.shown)
press(P.sources[2]) assert(P.total.text:find("Nothing") and not P.reset.shown) press(P.sources[1]) press(P.reset) assert(KeepAliveDB.stats.blooms==9,"one click is not enough") press(P.reset) assert(KeepAliveDB.stats.blooms==0 and P.total.text:find("Nothing")) noerr()'''
T['statistics: the trial counts casts, blooms, early renewals and healing']='''
units={player={hp=1}} boot() local Tr=NS.Trial local g=Tr.New(1,5) g.script={events={},hits={}} local p,C=g.players,g.count local function go(n) for i=1,n do Tr.Step(g) end end p[1].hp=1000
Tr.Cast(g,"rejuv",1) go(20) Tr.Cast(g,"rejuv",1) assert(C.renewed==1 and C.casts.rejuv==2) go(121) assert(C.blooms==1 and C.heal.bloom==250 and C.heal.rejuv==1200) Tr.Cast(g,"regrowth",1) go(5) Tr.Cancel(g) assert(C.cancelled==1 and not C.casts.regrowth) Tr.Cast(g,"wild") go(31) Tr.Cast(g,"tranq") go(40) assert(C.casts.wild==1 and C.casts.tranq==1 and C.heal.tranq>0 and C.blooms==1)
local all=0 for _,v in pairs(C.heal) do all=all+v end assert(all==g.healed) while not g.over do Tr.Step(g) end local h={} local r=Tr.Score(g) Tr.Record(h,r,1) Tr.Record(h,r,2) h[3]={count={casts={rejuv="x"},heal=5}} h[4]={count=3} h[5]={} local T=Tr.Totals(h) assert(T.fights==3 and T.casts.rejuv==4 and T.blooms==2*C.blooms and T.renewed==2)'''
T['statistics: names with surnames']='''
learnall() talents[104918]=1 spirit=100 names.party1="Bob" surnames.party1="Oak" names.party2="Bob" surnames.party2="Elm" surnames.player="Fern" units={player={hp=1},party1={hp=1},party2={hp=1}} boot() local n=0 local S=KeepAliveDB.stats
local function go(target) n=n+1 fire("UNIT_SPELLCAST_SENT","player",target,"c"..n,774) fire("UNIT_SPELLCAST_SUCCEEDED","player","c"..n,774) end
go("Bob Oak") go("Bob Elm") assert(S.renewed==0) go("Bob Elm-Realm") assert(S.renewed==1) go("Leafy") go("Leafy Fern") assert(S.renewed==2) units.party2.dead=true now=now+1 ticker() units.party2.dead=nil now=now+20 ticker() assert(S.blooms==2) noerr()'''
T['statistics: damage meter reset and unreadable numbers']='''
learnall() units={player={hp=1}} boot() local H=KeepAliveDB.stats.heal local function over() fire("PLAYER_REGEN_ENABLED") runlater() end later={} meter[1]={[774]=100} over() meter[1]={[774]=secret(150)} over() meter[1]={[774]=150} over() assert(H.rejuv==150,H.rejuv)
meter={[1]={[774]=40}} fire("DAMAGE_METER_RESET") over() assert(H.rejuv==190) noerr()'''
T['own panels: icons and clicks sit on them, not on other frames']='''
OWN=true learnall() units={player={hp=1},party1={hp=.5}} roles.party1="TANK" classes.party1="MAGE" names.party1="Bob" local e=btn("ERFPartySelfButton","player") boot() local P,Q=KeepAlivePanel1,KeepAlivePanel2
assert(P.attr.unit=="player" and Q.attr.type1=="target" and Q.attr.type2=="togglemenu" and Q.watched and P.parent.shown) local h=host(Q) assert(h and h.shown and miss(h,1)==1 and not host(e) and #clicks(P)==4 and #clicks(e)==0 and cast(clicks(Q)[1])=="spell:Rejuvenation:party1")
assert(h.glow.health==Q.healthBar and reveal(Q.healthBar.value)==50 and Q.face.health.text=="50%" and Q.face.name.text=="Bob" and Q.face.icons[1].atlas=="role-TANK" and Q.face.icons[1].shown and not Q.face.icons[2].shown and not P.face.icons[1].shown)
incombat=true units.party1.hp=.2 fire("UNIT_HEALTH","party1") assert(Q.face.health.text=="20%") units.party1.dead=true ticker() assert(Q.face.health.text=="dead" and Q.healthBar.value==0) units.party1.dead=nil units.party1.online=false ticker() assert(Q.face.health.text=="offline") units.party1.online=nil units.party1.range=false ticker() assert(Q.face.health.text=="20%" and Q.art.alpha==.5)
units.party2={hp=.9} names.party2=secret("Eve") classes.party2=secret("MAGE") roles.party2=secret("TANK") fire("GROUP_ROSTER_UPDATE") local R=KeepAlivePanel3 assert(reveal(R.face.name.text)=="Eve" and not R.face.icons[1].shown and R.face.health.text=="90%" and host(R).shown) set("partyClass","text") set("partyRole","text") assert(R.face.detail.text=="" and Q.face.detail.text=="Tank, Mage") noerr()'''
T['own panels: size, spacing, look']='''
OWN=true learn() units={player={hp=1},party1={hp=1}} roles.party1="HEALER" classes.party1="MAGE" names.party1="Bob" boot() local Q=KeepAlivePanel2 local F=Q.face local function at(i) return Q.parent.w,Q.parent.h,Q.points[1][3] end local w,h,y=at() assert(w==150 and h==5*38+4*6 and y==-44)
set("partyWidth",200) set("partyHeight",50) set("partyGap",10) w,h,y=at() assert(w==200 and h==290 and y==-60 and Q.w==200 and Q.h==50 and #Q.points==1) assert(sl(host(Q),1).w==24)
set("partyClass","icon") assert(F.icons[2].atlas=="classicon-mage" and F.icons[2].points[1][2]==6+20+3) set("partyPad",0) assert(F.icons[1].points[1][2]==0) set("partyRole","off") assert(not F.icons[1].shown and F.icons[2].points[1][2]==0)
set("partyClass","text") set("partyRole","text") assert(F.detail.text=="Healer, Mage" and F.name.points[1][3]==7 and F.detail.points[1][3]==-7 and not F.icons[2].shown) set("partyHeight",24) assert(F.detail.points[1][2]==F.name) set("partyName",false) assert(not F.name.shown and F.detail.points[1][3]==0)
incombat=true set("partyHealth",false) assert(F.health.text=="") set("partyColor","class") assert(Q.healthBar.barcolor[3]>.6) set("partyAlpha",40) assert(Q.healthBar.alpha==.4 and Q.back.alpha==.4) local old=KeepAliveDB.partyWidth set("partyWidth",90) assert(KeepAliveDB.partyWidth==old) noerr()'''
T['own panels: when they show']='''
OWN=true learnall() grouped=false units={player={hp=1}} local e=btn("ERFPartySelfButton","player") boot() local P=KeepAlivePanel1.parent assert(P.shown) set("partyAlone",false) assert(not P.shown and not host(e) and not host(KeepAlivePanel1).shown) grouped=true ticker() assert(P.shown) inraid=true ticker() assert(not P.shown) inraid=false ticker() assert(P.shown)
cmd("off") assert(not P.shown) cmd("on") assert(P.shown) cmd("edit") assert(not P.shown and NS.TestFrame()) fire("PLAYER_REGEN_DISABLED") assert(P.shown and not NS.TestFrame()) set("party",false) assert(not P.shown and host(e).shown and clicks(e)[1].shown and not clicks(KeepAlivePanel1)[1].shown) set("party",true) assert(P.shown and not clicks(e)[1].shown and clicks(KeepAlivePanel1)[1].shown)
local B=bar() assert(B.shown and B.points[1][2]==KeepAlivePanel1) cmd("edit") local S=NS.TestFrame() assert(S.group.points[1][2]==S and S.w==P.w and S.h==P.h and S.points[1][4]==P.points[1][4]) noerr()'''
T['moving in a fight with SHIFT']='''
OWN=true learnall() units={player={hp=1},party1={hp=1}} boot() local P,B=KeepAlivePanel1.parent,bar() local function grip(p) for _,c in ipairs(p.children) do if c.refs then return c end end end local G,H=grip(P),grip(B) assert(not G.shown)
P.left,P.bottom=100,200 incombat=true shift(true) assert(G.shown and H.shown and not handle(P).shown) cursor={130,260} G.scripts.OnMouseDown(G,"RightButton") G.scripts.OnMouseUp(G,"RightButton") assert(not KeepAliveDB.partyPos)
G.scripts.OnMouseDown(G,"LeftButton") shift(false) assert(G.shown and not H.shown) cursor={330,460} G.scripts.OnMouseUp(G,"LeftButton") assert(not G.shown and P.points[1][4]==300 and P.points[1][5]==400 and #P.points==1 and KeepAliveDB.partyPos.x==300 and KeepAliveDB.partyPos.y==400) ticker()
G.scripts.OnMouseUp(G,"LeftButton") assert(P.points[1][4]==300) incombat=false ticker() assert(P.points[1][4]==300 and #P.points==1)
NS.ToggleLock() assert(KeepAliveDB.locked) shift(true) assert(not G.shown and not handle(P).shown) incombat=true shift(false) shift(true) assert(not G.shown and not H.shown) NS.ToggleLock() assert(not KeepAliveDB.locked) ticker() assert(not G.shown) incombat=false ticker() assert(G.shown and H.shown) shift(false) assert(not G.shown) noerr()'''
T['edit mode: plain drag, also while locked']='''
OWN=true learnall() units={player={hp=1}} boot() KeepAliveDB.locked=true cmd("edit") local S=NS.TestFrame() local function d(f,p,x,y) f.scripts.OnDragStart(f) assert(p.moving) p.left,p.bottom=x,y f.scripts.OnDragStop(f) assert(not p.moving) end
d(S,S,50,60) assert(KeepAliveDB.partyPos.x==50 and S.points[1][4]==50 and KeepAlivePanel1.parent.points[1][4]==50) d(sl(demos()[1],1).demoButton,S,70,80) assert(KeepAliveDB.partyPos.x==70) d(S.group.buttons[1],S.group,90,91) assert(KeepAliveDB.barPos.x==90 and S.group.points[1][4]==90) shift(true) assert(handle(S).shown) shift(false)
cmd("edit") assert(bar().points[1][4]==90) shift(true) assert(not handle(S).shown and not handle(bar()).shown) cmd("move reset") assert(KeepAliveDB.partyPos==false and KeepAlivePanel1.parent.points[1][1]=="CENTER") noerr()'''
T['edit mode: the sample party shows the settings']='''
OWN=true learnall() units={player={hp=1}} boot() cmd("edit") run(1) local S,h=NS.TestFrame(),demos() set("partyWidth",180) set("partyHeight",44) assert(S.w==180 and h[1].row.w==180 and h[2].row.points[1][3]==-50 and h[1].demo.width==180 and h[1].glow.health.width==180) assert(h[1].demo.face.name.text=="Tank" and h[1].demo.face.icons[1].atlas=="role-TANK" and h[5].demo.face.name.text=="You, real") set("partyClass","text") assert(h[2].demo.face.detail.text=="Mage") run(1) assert(h[1].demo.face.health.text:find("%%") or h[1].demo.face.health.text=="dead") noerr()'''
T['review: queue during Tranquility, hidden interface, commands, blocked calls']='''
learnall() units={player={hp=1}} boot() local Tr=NS.Trial local g=Tr.New(1,5) g.script={events={},hits={}} local function go(n) for i=1,n do Tr.Step(g) end end g.players[1].hp=1000 go(2) Tr.Cast(g,"tranq") go(2) Tr.Cast(g,"rejuv",1) go(15) assert(not g.casting and g.players[1].hots.rejuv,"the click waited for the whole channel")
cmd("trial 1-5") local W=KeepAliveTrial assert(W.fight.shown) W.scripts.OnHide(W) assert(not W.fight.shown and W.menu.pages.fights.shown) cmd("wildAt 60") cmd("barsize 50") assert(KeepAliveDB.wildAt==60 and KeepAliveDB.barSize==50) noerr()
fire("ADDON_ACTION_BLOCKED","KeepAlive","One()") fire("ADDON_ACTION_BLOCKED","KeepAlive","Two()") local n=0 for _,m in ipairs(chat) do if m:find("One()",1,true) or m:find("Two()",1,true) then n=n+1 end end assert(n==2)'''
T['review: combat start brings clicks in step, one refusal, no needless aura scans']='''
learn() units={player={hp=1}} local e=btn("ERFPartySelfButton","player") boot() known[408120]=true fire("SPELLS_CHANGED") assert(not clicks(e)[3].shown) fire("PLAYER_REGEN_DISABLED") assert(clicks(e)[3].shown)
local c=sl(host(e),1).container local n=c.refreshes set("size",30) set("rejuv",70) set("colorHurt",{1,1,1}) assert(c.refreshes==n) set("show_wild",false) assert(c.refreshes==n+1) fire("GROUP_ROSTER_UPDATE") assert(c.refreshes==n+2)
incombat=true now=100 local k=#chat for i=20,29 do set("size",i) end assert(#chat==k+1) now=110 set("size",40) assert(#chat==k+2) noerr()'''
T['review: a click that did not cast is not used for the next one']='''
learnall() talents[104918]=1 spirit=100 names.party1="Ann" names.party2="Bob" units={player={hp=1},party1={hp=1},party2={hp=1}} local e=btn("ERFPartyHeaderUnitButton1","party1") boot() local S=KeepAliveDB.stats local c=clicks(e)[1] local function go(g,t) fire("UNIT_SPELLCAST_SENT","player",t,g,774) fire("UNIT_SPELLCAST_SUCCEEDED","player",g,774) end
go("a","Bob") c.scripts.PreClick(c,"LeftButton") now=now+.1 go("b","Bob") assert(S.renewed==1) c.scripts.PreClick(c,"LeftButton") now=now+.5 go("c",secret("Bob")) now=now+12 ticker() assert(S.blooms==1)
fire("UNIT_SPELLCAST_SENT","player","Bob","d",8936) fire("PLAYER_REGEN_ENABLED") fire("UNIT_SPELLCAST_SUCCEEDED","player","d",8936) now=now+22 ticker() assert(S.blooms==2,"a cast over the end of the fight") fire("UNIT_SPELLCAST_SENT","player","Bob","e",774) fire("UNIT_SPELLCAST_FAILED","player","e",774) fire("UNIT_SPELLCAST_SUCCEEDED","player","e",774) now=now+12 ticker() assert(S.blooms==2) noerr()'''
T['moving in a fight: wrong button, shift held on, tidied up afterwards, lock while held']='''
OWN=true learnall() units={player={hp=1}} boot() local P,B=KeepAlivePanel1.parent,bar() local function grip(p) for _,c in ipairs(p.children) do if c.refs then return c end end end local G,H=grip(P),grip(B) P.left,P.bottom=100,200 B.left,B.bottom=100,400
incombat=true shift(true) cursor={110,210} G.scripts.OnMouseDown(G,"LeftButton") G.scripts.OnMouseUp(G,"RightButton") assert(not KeepAliveDB.partyPos) cursor={210.4,310.4} G.scripts.OnMouseUp(G,"LeftButton") assert(G.shown and math.abs(P.points[1][4]-200.4)<.01 and KeepAliveDB.partyPos.x==200)
cursor={120,410} H.scripts.OnMouseDown(H,"LeftButton") cursor={320,610} H.scripts.OnMouseUp(H,"LeftButton") assert(B.points[1][4]==300 and KeepAliveDB.barPos.y==600) shift(false) assert(not G.shown and not H.shown) incombat=false ticker() assert(P.points[1][4]==200 and B.points[1][4]==300)
shift(true) assert(G.shown and handle(P).shown) NS.ToggleLock() assert(not G.shown and not H.shown and not handle(P).shown) noerr()'''
T['mana text: percent, value, both, off, the word, narrow bars, in combat, trial']='''
learnall() mana=.72 units={player={hp=1}} boot() local m=bar().mana local t=m.text assert(t.text=="Mana 72%" and t.shown and t.textscale==1)
set("barManaText","value") assert(t.text=="Mana 4320") set("barManaText","both") assert(t.text=="Mana 4320 (72%)") set("barManaWord",false) assert(t.text=="4320 (72%)") set("barManaText","off") assert(not t.shown and m.shown)
incombat=true set("barManaText","both") assert(t.shown and t.text=="4320 (72%)") mana=.5 fire("UNIT_POWER_UPDATE","player") assert(t.text=="3000 (50%)") set("barManaWord",true) assert(t.text=="Mana 3000 (50%)") incombat=false
local function count() local n=0 for _,b in ipairs(bar().buttons) do if b.shown then n=n+1 end end return n end for _,k in ipairs{"barInnervate","barTranq","barWild"} do if count()>2 then set(k,false) ticker() end end set("barSize",25) ticker() local w=bar().w assert(count()==2 and w==54,count().." "..w) assert(t.text=="3000 (50%)" and #"6000 (100%)"*6*t.textscale<=w)
set("barManaText","percent") assert(t.text=="Mana 50%" and t.textscale<1 and #"Mana 100%"*6*t.textscale<=w,t.text.." "..t.textscale.." "..w.." "..m.room) for _,k in ipairs{"barSwift","barTranq","barWild","barInnervate"} do if count()>1 then set(k,false) ticker() end end assert(count()==1 and t.text=="50%") set("barManaText","both") assert(t.text=="50%") 
set("barManaText","value") manamax=12000 fire("UNIT_POWER_UPDATE","player") assert(t.text=="6000" and m.fullMana==12000)
cmd("edit") run(.2) local d=demobar().mana assert(d.text.text:match("%d+$") and not d.text.text:find("%%",1,true) and d.text.shown,d.text.text) set("barManaText","off") run(.2) assert(not d.text.shown) cmd("edit") cmd("trial 1-5") play(3.2) assert(KeepAliveTrial.group.mana.text.shown and KeepAliveTrial.group.mana.text.text:match("^Mana %d+%%$")) noerr()'''
T['the stretch on the health bar is built for real players, on our panels and on other frames']='''
OWN=true learnall() units={player={hp=.5},party1={hp=.5}} boot() noerr() chat={} cmd("status") local s=table.concat(chat," ") assert(s:find("player: healing on the health bar works") and s:find("party1: healing on the health bar works") and not s:find("found no"),s)
local e=btn("ERFPartySelfButton","player") set("party",false) ticker() chat={} cmd("status") s=table.concat(chat," ") assert(s:find("player: healing on the health bar"),s) noerr()'''
T['settings window: every page ends above the buttons at the bottom']='''
learnall() units={player={hp=1}} boot() cmd("") local W=KeepAliveOptions for i,p in ipairs(W.pages) do assert(-p.bottom<=W.h-44,"page "..i.." ends at "..-p.bottom.." of "..W.h) end noerr()'''
T['my healing: fights, days, records, streak and deaths']='''
learnall() daytime=os_time(2026,12,18,20) names.party1="Bob" units={player={hp=1},party1={hp=1}} grouped=true boot() local S=KeepAliveDB.stats local function over() incombat=false fire("PLAYER_REGEN_ENABLED") runlater() end local function start() fire("PLAYER_REGEN_DISABLED") incombat=true end later={}
start() meter[1]={[774]=9000,[99001]=1000} meterinfo[1]={name="Onyxia",seconds=100,all=20000} over() local f=S.fights[1] local d=S.days["2026-12-18"] assert(#S.fights==1 and f.name=="Onyxia" and f.heal==10000 and f.seconds==100 and f.all==20000 and f.deaths==0) assert(d.fights==1 and d.clean==1 and d.mine==10000 and d.all==20000 and d.seconds==100 and d.heal.bloom==1000) assert(S.streak==1 and S.bestStreak==1 and S.best.heal.heal==10000 and S.best.hps.name=="Onyxia")
-- the same fight goes on, somebody dies
start() units.party1.dead=true ticker() ticker() meter[1][774]=19000 meterinfo[1]={name="Onyxia",seconds=250,all=50000} over() assert(#S.fights==1 and f.heal==20000 and f.seconds==250 and f.deaths==1 and d.fights==1 and d.clean==0 and d.deaths==1 and d.mine==20000 and d.all==50000 and d.seconds==250) assert(S.streak==0 and S.bestStreak==0 and S.best.heal.heal==20000 and S.best.hps.seconds==100)
-- still dead: not counted again; short fight: no record per second
start() ticker() meter[2]={[774]=3000} meterinfo[2]={name=secret("Boss"),seconds=5,all=3000} over() assert(#S.fights==2 and S.fights[2].name=="Fight" and S.fights[2].deaths==0 and S.streak==1 and S.best.hps.name=="Onyxia") units.party1.dead=nil ticker()
-- you die, the fight is written, then the other one dies too
start() units.player.dead=true ticker() meter[3]={[774]=500} over() assert(S.fights[3].deaths==1) units.party1.dead=true ticker() assert(S.fights[3].deaths==2 and d.deaths==3) units.player.dead=nil units.party1.dead=nil ticker()
start() units.party1.feign=true units.party1.dead=true ticker() meter[4]={[774]=10} over() assert(S.fights[4].deaths==0) units.party1.dead=nil units.party1.feign=nil
-- a death between two fights belongs to neither
ticker() units.party1.dead=true ticker() start() meter[5]={[774]=10} over() assert(S.fights[5].deaths==0 and S.fights[4].deaths==0) units.party1.dead=nil ticker()
-- alone: healing counts, fights do not
grouped=false start() meter[6]={[774]=700} over() assert(#S.fights==5 and d.heal.rejuv==S.heal.rejuv and d.mine==20000+3000+500+20) grouped=true
daytime=daytime+86400 start() meter[7]={[774]=77} over() assert(S.days["2026-12-19"].heal.rejuv==77 and S.days["2026-12-19"].fights==1)
local C=NS.Count assert(C.Summary(1).total==77 and C.Summary(7).total==C.Summary().total and C.Summary(2).fights==6 and #C.Days(30)==30 and C.Days(2)[1].heal==d.heal.rejuv+1000 and C.BestDay().heal==d.heal.rejuv+1000) noerr()
fire("DAMAGE_METER_RESET") meter={[7]={[774]=5}} over() assert(#S.fights==7) for i=1,1020 do start() meter[10+i]={[774]=1} over() end assert(#S.fights==1000)
start() meter[9000]={[774]=50} over() C.Reset() S=KeepAliveDB.stats assert(#S.fights==0) start() meter[9000][774]=80 over() assert(#S.fights==1 and S.fights[1].heal==30 and S.streak==1 and S.heal.rejuv==30) noerr()'''
T['my healing: damaged data, ranks, reset']='''
KeepAliveDB={stats={heal={rejuv=2e5},days={["2026-12-01"]={heal={rejuv=5,x="y"},fights="a"},bad={heal={rejuv=9}},["2026-12-02"]=4},fights={{heal=5},7,{name="A",time=1}},best={heal=3,hps={heal=1}},streak="x",bestStreak=4}} learnall() units={player={hp=1}} boot() local S=KeepAliveDB.stats
assert(S.days["2026-12-01"].heal.rejuv==5 and S.days["2026-12-01"].fights==0 and S.days.bad==nil and S.days["2026-12-02"]==nil and #S.fights==2 and S.fights[1].name=="Fight" and S.best.heal==nil and S.best.hps.heal==1 and S.streak==0 and S.bestStreak==4)
cmd("healing") assert(KeepAliveHealing.shown) noerr() local C=NS.Count assert(C.Rank(0)=="Seed") local n,way,miss,nxt=C.Rank(15e4) assert(n=="Sprout" and way==.5 and miss==1e5 and nxt=="Sapling") n,way,miss,nxt=C.Rank(9e9) assert(n=="World Tree" and way==1 and nxt==nil)
C.Reset() NS.RefreshHealing() assert(KeepAliveHealing.recent.empty.shown and KeepAliveHealing.rank.name.text=="Seed") cmd("stats") assert(not KeepAliveHealing.shown) noerr()'''
T['my healing: the window']='''
learnall() daytime=os_time(2026,12,18,20) units={player={hp=1},party1={hp=1}} grouped=true boot() cmd("healing") local W=KeepAliveHealing assert(W.shown and W.tiles[1].value.text=="0" and W.tiles[2].value.text=="-" and W.tiles[5].value.text=="-" and W.spells.empty.shown and W.recent.empty.shown and W.records.rows[1].value.text=="-" and W.records.rows[4].value.text=="-") noerr()
later={} meter[1]={[774]=9000,[99001]=1000,[12345]=200} meterinfo[1]={name="Onyxia",seconds=100,all=20400} incombat=false fire("PLAYER_REGEN_ENABLED") runlater() assert(W.tiles[1].value.text=="10.2k" and W.tiles[2].value.text=="102" and W.tiles[3].value.text=="50%" and W.tiles[5].value.text=="100%","refreshes while open")
local R=W.spells.rows assert(R[1].name.text=="Rejuvenation" and R[1].bar.value==1 and R[2].name.text=="Bloom" and R[3].name.text=="Everything else" and not R[4].shown and R[1].share.text=="88%") assert(W.recent.rows[1].name.text=="Onyxia" and W.recent.rows[1].deaths.text==0 and not W.recent.rows[2].shown) assert(W.records.rows[1].note.text:find("today") and W.records.rows[1].note.text:find("Onyxia") and W.records.rows[4].value.text==1)
assert(W.chart.bars[14].shown and not W.chart.bars[15].shown) daytime=daytime+86400 press(W.periods[1]) assert(W.tiles[1].value.text=="0") press(W.periods[4]) assert(W.tiles[1].value.text=="10.2k" and W.chart.bars[30].shown and W.chart.bars[29].day.heal==10200) W.chart.bars[29].scripts.OnEnter(W.chart.bars[29]) press(W.periods[3]) assert(W.tiles[1].value.text=="10.2k")
C_DamageMeter.IsDamageMeterAvailable=function() return false,"off" end W.Refresh() assert(W.note.text:find("not available")) press(W.casts) assert(KeepAliveTrial.menu.pages.casts.shown) assert(NS.ShortNumber(999)=="999" and NS.ShortNumber(99960)=="100k" and NS.ShortNumber(999600)=="1.00M" and NS.ShortNumber(1234)=="1.2k") noerr()'''
T['themes: the first is the default, a click sets every color, own mixes, combat']='''
OWN=true learnall() units={player={hp=.5},party1={hp=.5}} classes.party1="MAGE" boot() cmd("") local D,W=KeepAliveDB,KeepAliveOptions local tiles=W.rows.Themes.control assert(#tiles==6 and NS.CurrentTheme()==1 and tiles[1].mark.shown and not tiles[2].mark.shown)
local n=0 for k in pairs(D) do if k:find("^color") then n=n+1 for i,th in ipairs(NS.THEMES) do assert(th.colors[k],th.name.." lacks "..k) end end end assert(n==10)
for i,th in ipairs(NS.THEMES) do local c=0 for k,v in pairs(th.colors) do c=c+1 for j=1,3 do assert(v[j]>=0 and v[j]<=1) end end assert(c==10) local h=th.colors.colorHealth assert(.3*h[1]+.59*h[2]+.11*h[3]<.5,"white text on "..th.name) end
set("partyColor","class") press(tiles[2]) assert(NS.CurrentTheme()==2 and tiles[2].mark.shown and not tiles[1].mark.shown and D.partyColor=="green") local o=NS.THEMES[2].colors local P=KeepAlivePanel2 assert(P.healthBar.barcolor[3]==o.colorHealth[3] and P.back.tex[3]==o.colorBack[3] and bar().mana.barcolor[1]==o.colorMana[1])
local h=host(P) assert(sl(h,1).line.barcolor[1]==o.colorRejuv[1] and sl(h,1).edge.tex[2]==o.colorMissing[2] and h.glow.parts[1].bar.barcolor[1]==o.colorGlow[1])
set("colorHealth",{0,0,.5}) NS.RefreshOptions() assert(NS.CurrentTheme()==nil and not tiles[2].mark.shown and P.healthBar.barcolor[3]==.5 and NS.THEMES[2].colors.colorHealth[3]==.58,"a theme must not change") press(tiles[2]) assert(NS.CurrentTheme()==2) D.colorHealth[1]=D.colorHealth[1]+.002 assert(NS.CurrentTheme()==2 and NS.THEMES[2].colors.colorHealth[1]==.1)
incombat=true press(tiles[3]) assert(NS.CurrentTheme()==2 and D.partyColor=="green") assert(not set("colorRejuv",{0,0,0}) and set("colorMana",{1,0,0}) and bar().mana.barcolor[1]==1 and not set("barStyle","soft")) incombat=false
cmd("reset") assert(NS.CurrentTheme()==1) assert(not NS.UseTheme(99)) noerr()'''
T['bar style: panels, mana, sample party and trial']='''
OWN=true learnall() units={player={hp=.5}} boot() local P=KeepAlivePanel1 local n=P.healthBar.styles set("colorBack",{0,0,1}) assert(P.healthBar.styles==n,"only when it changes") set("barStyle","glossy") assert(P.healthBar.style:find("UI%-StatusBar") and bar().mana.style==P.healthBar.style) assert(not set("barStyle","wood"))
cmd("edit") local d=demos()[1].demo assert(d.bar.color[2]==.5) NS.UseTheme(3) assert(d.bar.color[1]==.58 and d.back.tex[1]==.1 and demobar().mana.style:find("UI%-StatusBar")) set("barStyle","flat") assert(d.bar.color[1]==.58 and d.bar.image:find("WHITE8X8"),"flat") run(.2) assert(demobar().mana.barcolor[3]==.85) cmd("edit")
cmd("trial 1-5") local x=trialhosts()[2].demo assert(x.bar.color[1]==.58 and x.bar.image:find("WHITE8X8"),"trial") KeepAliveTrial:Hide() NS.UseTheme(4) assert(x.bar.color[1]==.38 and KeepAliveTrial.group.mana.barcolor[2]==.5) noerr()'''
T['out of range: symbol and strength, on our panels and others, in combat, edit mode']='''
OWN=true learnall() units={player={hp=1,range=false},party1={hp=.5,range=false}} local e=btn("ERFPartyHeaderUnitButton1","party1") boot() local Q=KeepAlivePanel2 local h,me=host(Q),host(KeepAlivePanel1) ticker() assert(h.sign.shown and h.sign.alpha==1 and me.sign.alpha==0 and Q.art.alpha==.5 and h.alpha==1) assert(h.sign.points[1][1]=="RIGHT" and h.sign.points[1][3]=="LEFT" and h.sign.points[1][4]<0)
incombat=true units.party1.range=true ticker() assert(h.sign.alpha==0 and Q.art.alpha==1) units.party1.range=false set("partyFar",20) ticker() assert(Q.art.alpha==.2 and h.sign.alpha==1) set("farSign",false) ticker() assert(not h.sign.shown) set("farSign",true) ticker() assert(h.sign.shown) incombat=false
units.party1.dead=true ticker() assert(not h.shown) units.party1.dead=nil ticker() assert(h.shown) set("side","left") assert(h.sign.points[1][1]=="LEFT" and h.sign.points[1][4]>0 and #h.sign.points==1) assert(not set("partyFar",5))
set("party",false) ticker() assert(host(e)==h and h.sign.alpha==1) set("party",true) cmd("edit") local seen,dim=0,0 for i=1,400 do run(.1) for _,d in ipairs(demos()) do if d.demo.away then seen=seen+1 assert(d.demo.art.alpha==.2) assert(d.sign.alpha==(d.demo.deadUntil and 0 or 1)) else assert(d.sign.alpha==0) end end end assert(seen>0) local d=demos()[2] d.demo.away,d.demo.deadUntil=true,nil NS.PaintSimRow(d) assert(d.sign.alpha==1) d.demo.deadUntil=1e9 NS.PaintSimRow(d) assert(d.sign.alpha==0) cmd("edit") units.party1.online=false ticker() assert(not host(Q).shown) noerr()'''
T["nature's splendor: edit mode timers, learned and unlearned"]='''
learnall() units={player={hp=.5}} boot() cmd("edit") local d=demos()[1] local function cast(i) d.demo.deadUntil=nil d.demo.away=nil d.demo.health=.3 click(d,i) return math.floor(sl(d,i).hot.cooldown.cd-now+.5) end
assert(cast(1)==12 and cast(2)==21 and cast(3)==7) local short=d.demo.share.rejuv local long=sl(d,1).sizer.w
talents[104928]=1 fire("ACTIVE_COMBAT_CONFIG_CHANGED") ticker() assert(d.demo.share.rejuv>short and sl(d,1).sizer.w>long) assert(cast(1)==15 and cast(2)==27 and cast(3)==7) run(.1) local v=sl(d,1).hot.line.value assert(v<=1 and v>.97)
set("number","seconds") run(.2) assert(sl(d,1).hot.text.text==15) talents[104928]=0 fire("TRAIT_CONFIG_UPDATED") ticker() assert(cast(1)==12 and d.demo.share.rejuv==short) noerr()'''
T["nature's splendor: Bloom is counted later, status says it"]='''
learnall() talents[104918]=1 talents[104928]=1 spirit=100 names.party1="Bob" units={player={hp=1},party1={hp=1}} local e=btn("ERFPartyHeaderUnitButton1","party1") boot() local S=KeepAliveDB.stats
fire("UNIT_SPELLCAST_SENT","player","Bob","g1",774) fire("UNIT_SPELLCAST_SUCCEEDED","player","g1",774) now=now+13 ticker() assert(S.blooms==0) now=now+2.1 ticker() assert(S.blooms==1)
cmd("status") local a,b for _,m in ipairs(chat) do if m:find("over 15 seconds, 3 of them from Nature's Splendor") then a=true end if m:find("over 27 seconds, 6 of them") then b=true end end assert(a and b) noerr()'''
T["nature's splendor: trial fights and their codes"]='''
learnall() units={player={hp=1}} boot() local T=NS.Trial local l,s,n=T.ParseCode("2-4242n") assert(l==2 and s==4242 and n==true) l,s,n=T.ParseCode("2-4242") assert(n==false) assert(T.ParseCode("2-4242NN")==nil and T.ParseCode("N2-42")==nil)
assert(#T.SPELLS.rejuv.per==4 and T.SPELLS.rejuv.duration==12) local g=T.New(2,4242,true) assert(g.code=="2-4242N" and g.spells.rejuv.duration==15 and #g.spells.rejuv.per==5 and g.spells.regrowth.duration==27 and #g.spells.regrowth.per==9 and g.spells.wild==T.SPELLS.wild)
local function blooms(long) local g=T.New(1,5,long) T.Cast(g,"rejuv",1) for i=1,130 do T.Step(g) end return g.count.blooms,g.players[1].hots.rejuv end local b,h=blooms(false) assert(b==1 and h==nil) b,h=blooms(true) assert(b==0 and h and math.abs(h.ends-h.start-15)<1e-9)
cmd("trial 1-5") local W=KeepAliveTrial local x=trialhosts()[1] local short,line=x.demo.share.rejuv,sl(x,1).sizer.w assert(x.demo.times.rejuv==12 and not W.name.text:find("Splendor"))
cmd("trial 1-5N") if not W.fight.shown then cmd("trial 1-5N") end assert(x.demo.times.rejuv==15 and x.demo.times.regrowth==27 and x.demo.share.rejuv>short and sl(x,1).sizer.w>line and W.name.text:find("Nature's Splendor")) play(3.2) click(x,1) play(.2) assert(math.abs(sl(x,1).hot.cooldown.cd-now-15)<.3) play(70) assert(W.card.shown and W.card.code.text:find("1%-5N"))
assert(KeepAliveDB.trialHistory[1].code=="1-5N" and #T.CleanHistory(KeepAliveDB.trialHistory)==1) press(button(W.card.main,"Try again")) assert(x.demo.times.rejuv==15)
press(button(W.fight,"Give up")) local F=W.menu.pages.fights press(F.cards[1]) assert(x.demo.times.rejuv==12) press(button(W.fight,"Give up")) talents[104928]=1 press(F.cards[1]) assert(x.demo.times.rejuv==15) press(button(W.fight,"Give up")) F.code.text="1-7" press(button(F,"Play")) assert(x.demo.times.rejuv==12,"the code decides") noerr()'''
T['trial: a click on innervate is not lost, the heal after it follows']='''
units={player={hp=1}} boot() local Tr=NS.Trial local g=Tr.New(1,5) g.script={events={},hits={}} g.mana=3000 local function go(n) for i=1,n do Tr.Step(g) end end
assert(Tr.Cast(g,"rejuv",1)) go(3) assert(Tr.Cast(g,"innervate")) go(3) assert(Tr.Cast(g,"rejuv",2) and Tr.Cast(g,"rejuv",3)) assert(g.queue.key=="innervate") go(12) assert(g.innervated and not g.players[3].hots.rejuv) go(15) assert(g.players[3].hots.rejuv and not g.players[2].hots.rejuv and not g.queue)
g=Tr.New(1,5) g.script={events={},hits={}} Tr.Cast(g,"rejuv",1) go(3) Tr.Cast(g,"rejuv",2) Tr.Cast(g,"rejuv",3) go(14) assert(g.players[3].hots.rejuv and not g.players[2].hots.rejuv)
cmd("trial 3-5") local W=KeepAliveTrial play(3.2) local full=W.group.mana.value press(W.group.buttons[4]) play(.3) assert(W.group.mana.text.text:find("^Innervate 20 s: %d+%%$"),W.group.mana.text.text) assert(W.group.mana.barcolor[1]==.35) play(21) assert(not W.group.mana.text.text:find("Innervate")) noerr()'''
T['trial: a wipe stays on screen, says who died and counts once']='''
units={player={hp=1}} boot() cmd("trial 3-2573N") local W=KeepAliveTrial local n=0 while not W.alert.text:find("^Wipe") do play(.1) n=n+1 assert(n<1300,"no wipe") end assert(W.fight.shown and not W.card.shown) local who=W.alert.text:match("^Wipe: (.+)%.$") assert(who and W.hint.text:find("Tank or you die")) assert(#KeepAliveDB.trialHistory==1 and KeepAliveDB.trialHistory[1].wipe) local best=KeepAliveDB.trialBest[3]
click(trialhosts()[3],1) play(2.8) assert(not W.card.shown) play(.4) assert(W.card.shown and W.card.facts[1].value.text=="Wipe" and W.card.facts[1].label.text==who and #KeepAliveDB.trialHistory==1 and W.card.note.text:find("first score")) assert(W.card.moments[1].text.text:find("a wipe") or W.card.moments[2].text.text:find("a wipe") or W.card.moments[3].text.text:find("a wipe"))
press(button(W.card.main,"Try again")) play(.1) assert(W.hint.text:find("Get ready: 3") and W.hint.text:find("Tank or you die")) while not W.alert.text:find("^Wipe") do play(.1) end press(button(W.fight,"Give up")) play(4) assert(not W.card.shown and W.menu.pages.fights.shown and #KeepAliveDB.trialHistory==2)
local Tr=NS.Trial local g=Tr.New(1,5) g.script={events={},hits={{t=.1,who=1,damage=9999,event={kind="crush"}}}} Tr.Step(g) assert(g.wipe) local r=Tr.Score(g) assert(r.fallen=="The Tank died" and r.moments[1].text=="The Tank died from the crushing blow, a wipe. You started no spell in the 4 seconds before.",r.moments[1].text)
g=Tr.New(1,5) g.script={events={},hits={{t=.1,who=3,damage=9999},{t=.2,who=4,damage=9999},{t=.3,who=5,damage=9999}}} for i=1,2 do Tr.Step(g) end assert(not g.over and not g.fallen) Tr.Step(g) assert(Tr.Score(g).fallen=="3 players died")
W.card.Fill(Tr.Score(g),{name="L"}) assert(W.card.facts[1].label.text=="3 players died") g=Tr.New(1,5) Tr.Step(g) W.card.Fill(Tr.Score(g),{name="L"}) assert(W.card.facts[1].label.text=="deaths") noerr()'''
T['trial: meltdown cannot be won and is not counted']='''
units={player={hp=1}} boot() local Tr=NS.Trial assert(Tr.LEVELS[4].hopeless) for s=1,40 do local g=Tr.New(4,s*37,true) while not g.over do if not g.casting and g.ready<=g.t then local k,w=Tr.Advise(g) if k then Tr.Cast(g,k,w) end end Tr.Step(g) end assert(g.wipe and g.t<200 and g.t>20,g.t) local r=Tr.Score(g) assert(r.hopeless and r.total==math.floor(g.t) and r.tip~=Tr.PARTS[1].tip) end
cmd("trial 4-5") local W=KeepAliveTrial play(1) assert(W.hint.text:find("Nobody can win")) play(2.1) play(10) assert(W.time.text=="0:10" or W.time.text=="0:09",W.time.text) local n=0 while not W.card.shown do play(.5) n=n+1 assert(n<500) end play(2) local secs=KeepAliveDB.trialBest[4] assert(secs>10 and #KeepAliveDB.trialHistory==1 and Tr.Summary(KeepAliveDB.trialHistory).count==0 and Tr.Totals(KeepAliveDB.trialHistory).fights==0)
W.card.scripts.OnUpdate(W.card,9) assert(W.card.total.text==Tr.Minutes(secs) and W.card.of.text=="survived" and W.card.skull.shown and not W.card.meters[1].shown and not W.card.meters[1].label.shown and W.card.meters[2].shown and W.card.grade.text=="" and W.card.note.text=="Your first try" and W.card.copy.text:find("held out for "..Tr.Minutes(secs)) and #W.card.copy.text<=255)
press(button(W.card.main,"Try again")) while not W.card.shown do play(.5) end assert(W.card.note.text=="Your longest: "..Tr.Minutes(secs),W.card.note.text) press(button(W.card.main,"Choose a fight")) local P=W.menu.pages assert(P.fights.cards[4].best.text=="longest "..Tr.Minutes(secs) and P.fights.cards[4].grade.text=="") press(W.menu.tabs[2]) local Q=P.stats assert(#Q.filters==5 and Q.tiles[1].value.text==0 and Q.tiles[1].label.text=="fights" and Q.meters[5].shown and Q.tiles[2].value.text=="-")
local same=KeepAliveDB.trialHistory[2].total press(Q.filters[5]) assert(Q.tiles[1].value.text==2 and Q.tiles[2].label.text=="longest" and Q.tiles[2].value.text==Tr.Minutes(secs) and Q.tiles[4].label.text=="last try" and Q.tiles[4].value.text==Tr.Minutes(same)) assert(not Q.meters[5].shown and not Q.meters[5].label.shown and Q.meters[1].label.text==Tr.PARTS[2].label and Q.meters[1].text.text==KeepAliveDB.trialHistory[2].parts.choice)
assert(Tr.Summary(KeepAliveDB.trialHistory,4).weakest~=Tr.PARTS[1]) assert(Q.rows[1].code=="4-5" and Q.rows[1].total.text==Tr.Minutes(same) and Q.rows[1].grade.text=="" and Q.rows[1].note.text:find("died") and not Q.rows[3].shown and math.abs(Q.chart.bars[1].h-64*.9)<.01 and Q.chartTitle.text:find("longest"))
KeepAliveDB.trialBest[4]=secs*2 Q.Refresh() assert(Q.tiles[2].value.text==Tr.Minutes(secs*2) and math.abs(Q.chart.bars[1].h-64*.45)<.01) KeepAliveDB.trialBest[4]=secs press(Q.filters[1]) assert(Q.meters[1].label.text==Tr.PARTS[1].label and Q.tiles[4].label.text=="wipes" and Q.tiles[4].value.text==0 and not Q.rows[1].shown)
cmd("trial 4-6") if not W.fight.shown then cmd("trial 4-6") end while not W.card.shown do play(.5) end press(button(W.card.main,"My stats")) assert(Q.shown and Q.filters[5].enabled==false and Q.tiles[1].value.text==3)
local r={level=4,rules=Tr.LEVELS[4],code="4-5",total=secs+5,hopeless=true,wipe=true,fallen="You died",deaths=1,grade="D",title="x",reaction=1,overheal=.1,tip="t",count={blooms=0,renewed=0},parts={alive=1,choice=1,speed=1,mana=1,ready=1},moments={}} W.card.Fill(r,{name="L",best=secs}) assert(W.card.note.text=="Your longest!  +0:05") W.card.Fill(r,{name="L",best=secs+9}) assert(W.card.note.text=="Your longest: "..Tr.Minutes(secs+9))
r.hopeless=nil r.level=1 W.card.Fill(r,{name="L"}) assert(not W.card.skull.shown and W.card.meters[1].shown and W.card.grade.text=="D" and W.card.of.text=="of 100") noerr()'''
T['result card: one next step, sharing behind its own button']='''
units={player={hp=1}} boot() cmd("trial 1-5") local W=KeepAliveTrial local C=W.card play(70) assert(C.shown and C.main.shown and not C.sharing.shown) press(button(C.main,"Share...")) assert(C.toParty.enabled==false and C.toParty.alpha==.4 or IsInGroup()) assert(C.toGuild.enabled==false and C.toGuild.alpha==.4)
press(button(C.sharing,"Copy text")) assert(C.copyBox.shown) press(button(C.sharing,"Back")) assert(C.main.shown and not C.sharing.shown and not C.copyBox.shown)
press(button(C.main,"Share...")) press(button(C.sharing,"Screenshot")) assert(not C.buttons.shown) runlater() fire("SCREENSHOT_SUCCEEDED") assert(C.buttons.shown and C.sharing.shown) C.Fill(C.result,{name="L"}) assert(C.main.shown and not C.sharing.shown)
local code=C.result.code press(button(C.main,"New fight")) assert(W.fight.shown) play(80) assert(C.shown and C.result.code~=code) press(button(C.main,"Choose a fight")) assert(W.menu.pages.fights.shown and not C.shown) noerr()'''
T['earlier trials: leaf through all of them, with codes']='''
units={player={hp=1}} KeepAliveDB={trialHistory={}} local parts={alive=90,choice=90,speed=90,mana=90,ready=90} for i=1,30 do KeepAliveDB.trialHistory[i]={time=1e9+i,level=i%3+1,code=(i%3+1).."-"..i,total=50+i,deaths=0,parts=parts} end boot() cmd("trial") press(KeepAliveTrial.menu.tabs[2])
local Q=KeepAliveTrial.menu.pages.stats local P=Q.pager local function wheel(d) Q.scripts.OnMouseWheel(Q,d) end assert(Q.rows[1].code=="1-30" and Q.rows[1].codeText.text=="1-30" and P.text.text=="1 to 8 of 30" and P.newer.enabled==false and P.older.enabled and P.older.shown)
press(P.older) assert(P.text.text=="9 to 16 of 30" and Q.rows[1].codeText.text=="2-22" and P.newer.enabled) wheel(-1) assert(Q.rows[1].code=="2-19") wheel(1) assert(Q.rows[1].code=="2-22") for i=1,20 do wheel(-1) end assert(P.text.text=="23 to 30 of 30" and Q.rows[8].code=="2-1" and Q.rows[8].shown and P.older.enabled==false) press(P.older) assert(Q.rows[8].code=="2-1")
press(Q.filters[2]) assert(P.text.text=="1 to 8 of 10" and Q.rows[1].code=="1-30") press(P.older) assert(P.text.text=="3 to 10 of 10") press(Q.filters[5]) assert(P.text.text=="" and not P.older.shown and not Q.rows[1].shown) wheel(-1) wheel(1) press(Q.filters[2]) press(P.older) press(Q.rows[8]) assert(KeepAliveTrial.card.shown and not Q.shown)
local C=KeepAliveTrial.card assert(C.total.text==0 and C.result.past and C.facts[2].value.text=="-" and C.facts[3].value.text=="-" and C.lesson.text:find("not saved") and not C.tip.shown and C.copy.text:find("trial 1%-3") and not C.copy.text:find("overheal")) press(C.copyCode) assert(C.copyBox.shown and C.copy.text=="1-3") noerr()'''
T['earlier real fights: leaf through, place and tooltip, raid']='''
learnall() daytime=os_time(2026,12,18,20) units={player={hp=1},party1={hp=1}} grouped=true instance={"","none"} boot() local S=KeepAliveDB.stats local function fight(i,name) later={} meter[i]={[774]=1000+i} meterinfo[i]={name=name,seconds=100,all=4000} incombat=false fire("PLAYER_REGEN_ENABLED") runlater() end
for i=1,15 do fight(i,"Boss "..i) end zone="Blackrock Depths" fight(16,"Emperor") zone=secret("x") fight(17,"Hidden") zone="" fight(18,"Nowhere") zone="Molten Core" assert(#S.fights==18 and S.fights[1].place=="Molten Core" and S.fights[16].place=="Blackrock Depths" and S.fights[17].place==nil and S.fights[18].place==nil)
cmd("healing") local W=KeepAliveHealing local R,P=W.recent.rows,W.recent.pager assert(#R==6 and R[1].name.text=="Nowhere" and P.text.text=="1 to 6 of 18") R[3].scripts.OnEnter(R[3]) assert(tip[1]=="Emperor" and tip[2]=="Blackrock Depths" and tip[4]:find("1.0k healing in 1:40") and tip[5]=="25% of all healing") R[3].scripts.OnLeave(R[3]) R[1].scripts.OnEnter(R[1]) assert(#tip==5)
press(P.older) press(P.older) press(P.older) assert(P.text.text=="13 to 18 of 18" and R[6].name.text=="Boss 1") W.recent.scripts.OnMouseWheel(W.recent,1) assert(R[6].name.text=="Boss 4") noerr()'''
T['earlier real fights: places survive a reload, damaged ones do not']='''
learnall() units={player={hp=1}} KeepAliveDB={stats={fights={{name="A",time=1,place="Onyxia's Lair"},{name="B",time=2,place=7},{name="C",time=3}}}} boot() local F=KeepAliveDB.stats.fights assert(F[1].place=="Onyxia's Lair" and F[2].place==nil and F[3].place==nil) noerr()'''
RAID='''
OWN=true learnall() known[18562]=true known[5185]=true known[5186]=true
local function raid(n) for i=1,40 do units["raid"..i]=nil end for i=1,n do units["raid"..i]={hp=1} end units.player={hp=1} for i=1,4 do units["party"..i]={hp=1} end grouped,inraid=true,true fire("GROUP_ROSTER_UPDATE") ticker() end
local function P(i) return rawget(_G,"KeepAliveRaidPanel"..i) end
local function strip(k) local r={} for _,c in ipairs(P(1).parent.children) do if c.lights then r[#r+1]=c end end return r[k] end
local function pos(f) return f.points[1][4],f.points[1][5] end
local function real(h) local r={} for i=1,4 do if sl(h,i).shown then r[#r+1]=sl(h,i).spell.key end end return table.concat(r,",") end
units={player={hp=1}} boot()
'''
T['raid of 10: panels in blocks by group, icons, clicks']=RAID+'''
subgroups={1,2,1,2,1,2,1,2,1,2} raid(10) local F=P(1).parent assert(F.shown and not KeepAlivePanel1.parent.shown and P(1).attr.unit=="raid1" and P(20) and P(10).watched)
local x1,y1=pos(P(1)) local x3,y3=pos(P(3)) local x2,y2=pos(P(2)) assert(x1==x3 and y3==y1-34 and x2>x1 and y2==y1) assert(x2==90+3*22+14 and F.w==2*(90+66)+14 and F.h==22+5*34-4)
local h=host(P(7)) assert(h and h.unit=="raid7" and h.shown and h.raid and real(h)=="rejuv,regrowth,touch" and sl(h,1).w==20) assert(not host(KeepAlivePanel1).shown)
local c=clicks(P(7)) assert(cast(c[1])=="spell:Rejuvenation:raid7" and rcast(c[1])=="spell:18562" and not c[3].shown and c[4].shown and c[1].w==20) local sx,cx=sl(h,4).points[1][4],c[4].points[1][4] assert(sx==cx)
units.raid7.hp=.5 fire("UNIT_HEALTH","raid7") assert(miss(h,1)==1 and reveal(P(7).healthBar.value)==50)
-- sizes
set("raidWild",true) ticker() assert(real(h)=="rejuv,regrowth,wild,touch" and c[3].shown) x2=pos(P(2)) assert(x2==90+4*22+14) set("raidSide","left") x1=pos(P(1)) assert(x1==88) set("raidSide","inside") x1=pos(P(1)) x2=pos(P(2)) assert(x1==0 and x2==104) set("raidSide","top") local _,y=pos(P(1)) assert(y==-44) set("raidColumns",1) x2,y2=pos(P(2)) assert(x2==0 and y2<y) noerr()'''
T['raid strips: Wild Growth per group, lights, cooldown']=RAID+'''
raidme=7 raid(10) local a,b=strip(1),strip(2) assert(a.shown and b.shown and not (strip(3) and strip(3).shown)) assert(a.attr.type=="macro" and a.attr.macrotext=="/cast [@raid1,help,nodead][@raid2,help,nodead][@raid3,help,nodead][@raid4,help,nodead][@raid5,help,nodead] Wild Growth",a.attr.macrotext)
assert(b.attr.macrotext:find("^/cast %[@raid7,help,nodead%]%[@raid6,") and b.attr.macrotext2:find("^/cast %[@raid10,") and #b.attr.macrotext<=255) assert(a.label.text=="Group 1" and b.label.text=="Group 2 (you)")
units.raid3.hp=.5 fire("UNIT_HEALTH","raid3") assert(lit(a,3)==1 and lit(a,1)==0 and lit(b,3)==0) units.raid3.dead=true units.raid2.range=false units.raid7.range=false ticker() assert(lit(a,3)==false and a.lights[2].range.alpha==.25 and b.lights[2].range.alpha==1)
fire("SPELL_UPDATE_COOLDOWN") assert(a.cooldown.cdobj.duration==408120) local B=bar() assert(B.shown and not B.buttons[1].shown and B.buttons[2].shown and B.points[1][2]==P(1).parent and B.buttons[3].shown and not B.buttons[3].lights[1].shown and B.buttons[2].lights[5].shown)
raid(7) assert(b.attr.macrotext=="/cast [@raid7,help,nodead][@raid6,help,nodead] Wild Growth") raid(10) set("raidHeads",false) ticker() assert(a.attr.type==nil and a.attr.macrotext==nil and not a.icon.shown and a.label.text=="Group 1" and not a.lights[1].shown and B.buttons[1].shown) set("raidHeads",true) a.scripts.OnEnter(a) assert(tip[1]:find("this group")) incombat=true tip={} a.scripts.OnEnter(a) assert(#tip==0) noerr()'''
T['raid: joining, leaving and moving during a fight waits, nothing is blocked']=RAID+'''
raid(9) local x9=pos(P(9)) assert(UnitExists("raid10")==false) incombat=true units.raid10={hp=.3} subgroups[2]=2 fire("GROUP_ROSTER_UPDATE") ticker() assert(host(P(10)).shown and clicks(P(10))[1].shown and cast(clicks(P(10))[1])=="spell:Rejuvenation:raid10") fire("UNIT_HEALTH","raid10") assert(miss(host(P(10)),1)==1)
local x,y=pos(P(2)) units.raid10=nil ticker() assert(not host(P(10)).shown) local X,Y=pos(P(2)) assert(x==X and y==Y) inraid=false ticker() assert(P(1).parent.shown and host(P(2)).shown and NS.RaidMode()) inraid=true
incombat=false fire("PLAYER_REGEN_ENABLED") ticker() X=pos(P(2)) assert(X~=x) inraid=false fire("GROUP_ROSTER_UPDATE") ticker() assert(not P(1).parent.shown and KeepAlivePanel1.parent.shown and host(KeepAlivePanel1).shown and not clicks(P(1))[1].shown and clicks(KeepAlivePanel1)[1].shown) noerr()'''
T['raid of 20, more than 20, own group only, nothing, login in a raid']=RAID+'''
raid(20) assert(strip(4).shown and not strip(5) and P(20).parent.shown and host(P(20)).shown) local w,h=P(1).parent.w,P(1).parent.h set("raidColumns",4) assert(P(1).parent.w>w and P(1).parent.h<h)
local function said() local n=0 for _,m in ipairs(chat) do if m:find("more than 20") then n=n+1 end end return n end
raid(25) ticker() assert(said()==1 and not P(1).parent.shown and KeepAlivePanel1.parent.shown and host(KeepAlivePanel2).shown and NS.RaidMode()==false) raid(20) assert(P(1).parent.shown) raid(25) assert(said()==2)
raid(10) set("raidShow","group") assert(not P(1).parent.shown and KeepAlivePanel1.parent.shown) local B=bar() assert(B.buttons[1].shown) set("raidShow","off") assert(not KeepAlivePanel1.parent.shown and not B.shown and not host(KeepAlivePanel1).shown) set("raidShow","all") assert(P(1).parent.shown) cmd("off") assert(not P(1).parent.shown and not host(P(1)).shown) cmd("on") assert(P(1).parent.shown) cmd("status") noerr()'''
T['raid: range and your own panel, names may be secret, blizzard frames']=RAID+'''
raidme=3 names.raid4=secret("Anna") raid(10) units.raid3.range=false units.raid4.range=false ticker() assert(P(3).art.alpha==1 and P(4).art.alpha==.5 and reveal(host(P(3)).sign.alpha)==0 and reveal(host(P(4)).sign.alpha)==1 and P(4).face.name.text==names.raid4)
incombat=true ticker() assert(P(3).art.alpha==1) incombat=false set("party",false) assert(not P(1).parent.shown) local f=btn("CompactRaidGroup1Member2","raid2") ticker() assert(host(f).unit=="raid2" and host(f).shown and cast(clicks(f)[1])=="spell:Rejuvenation:raid2" and clicks(f)[1].w==20) assert(bar().buttons[1].shown,"no strips on other frames") noerr()'''
T['raid: deaths count for everybody']=RAID+'''
raidme=2 raid(10) local S=KeepAliveDB.stats daytime=os_time(2026,12,18,20) local function over(i) later={} meter[i]={[774]=500} incombat=false fire("PLAYER_REGEN_ENABLED") runlater() end
fire("PLAYER_REGEN_DISABLED") incombat=true units.raid9.dead=true ticker() ticker() over(1) assert(S.fights[1].deaths==1) units.raid9.dead=nil ticker()
fire("PLAYER_REGEN_DISABLED") incombat=true units.player.dead=true units.raid2.dead=true ticker() over(2) assert(S.fights[2].deaths==1) units.raid5.dead=true ticker() assert(S.fights[2].deaths==2) noerr()'''
T['edit mode with a raid of 10 and 20']='''
OWN=true learnall() units={player={hp=1}} grouped=false boot() cmd("edit raid") local F=NS.TestFrame() assert(F and F.raid and #F.groups==2 and F.strips[2].shown and not F.strips[3].shown and not F.hosts[11].shown and F.hosts[10].shown and not KeepAlivePanel1.parent.shown)
local function step(s) for i=1,s*10 do now=now+.1 F.scripts.OnUpdate(F,.1) end end step(60) noerr() local D=F.group assert(D.points[1][2]==F and not D.buttons[1].shown and D.buttons[2].shown and F.hosts[1].demo.face.name.text=="Tank" and F.hosts[1].demo.face.raid)
for _,h in ipairs(F.hosts) do h.demo.hots={} end step(1) F.strips[2].scripts.OnClick(F.strips[2]) step(7) F.strips[2].scripts.OnClick(F.strips[2]) local a,b=0,0 for i=1,10 do if F.hosts[i].demo.hots.wild then if i<=5 then a=a+1 else b=b+1 end end end assert(b>=3 and a==0,a.." "..b)
NS.ShowEdit(true,20) assert(F==NS.TestFrame() and #F.groups==4 and F.hosts[20].shown and F.strips[4].shown) step(20) set("raidWidth",120) assert(F.hosts[1].row.w==120 and F.hosts[1].demo.width==120) local h=handle(F) drag(h,300,200) assert(KeepAliveDB.raidPos.x==300 and not KeepAliveDB.partyPos)
NS.ShowEdit(true,5) assert(not F.shown and NS.TestFrame()~=F and clicks(NS.TestFrame().hosts[5].row)[1].shown) cmd("edit") assert(not NS.TestFrame()) cmd("edit 20") assert(NS.TestFrame()==F) fire("PLAYER_REGEN_DISABLED") assert(not NS.TestFrame() and not F.shown) cmd("move reset") assert(KeepAliveDB.raidPos==false) noerr()'''
T['edit mode in a raid opens as a raid']=RAID+'''
raid(17) cmd("edit") local F=NS.TestFrame() assert(F.raid and NS.EditSize()==20 and not P(1).parent.shown and #clicks(P(1))==4) cmd("edit") assert(P(1).parent.shown) noerr()'''
FIGHTS='''
learnall() daytime=os_time(2026,12,17,20) units={player={hp=1},party1={hp=1}} grouped=true boot() local S,n=KeepAliveDB.stats,0
local function fight(name,boss,won) n=n+1 daytime=daytime+300 later={} fire("PLAYER_REGEN_DISABLED") if boss then fire("ENCOUNTER_START",1,name,1,10) end meter[n]={[774]=1000*n} meterinfo[n]={name=name,seconds=100,all=4000*n} if boss and won~=nil then fire("ENCOUNTER_END",1,name,1,10,won,{}) end fire("PLAYER_REGEN_ENABLED") runlater() return S.fights[#S.fights] end
instance={"Barrow Deeps","raid"} zone="Barrow Deeps" local a=fight("Rat") local b=fight("Warden",true,0) local c=fight("Warden",true,1) instance={"Deadmines","party"} zone="Deadmines" local d=fight("Miner") local e=fight("Van Cleef",true,1) daytime=daytime+86400 instance={"Eastern Kingdoms","none"} zone="Duskwood" local f=fight("Wolf") instance={"Barrow Deeps","raid"} zone="Barrow Deeps" local g=fight("Bat")
'''
T['group fights: place, kind, boss and result are written']=FIGHTS+'''
assert(a.kind=="raid" and a.place=="Barrow Deeps" and not a.boss and b.boss and not b.won and c.boss and c.won and d.kind=="dungeon" and e.boss and e.won and f.kind=="world" and f.place=="Duskwood" and not g.boss)
-- You die, the others win: the end comes after your own.
local h=fight("Long",true) assert(h.boss and not h.won) fire("ENCOUNTER_END",1,"Long",1,10,1,{}) assert(h.won) local i=fight("Rat") assert(not i.boss and i~=h)
fire("ENCOUNTER_START",1,"x",1,10) fire("ENCOUNTER_END",1,"x",1,10,1,{}) local j=fight("Rat") assert(not j.boss,"a boss without healing is not the next fight")
instance={secret("x"),secret("raid")} zone=secret("z") local k=fight("Who") assert(k.place==nil and k.kind==nil) zone="" instance={"","pvp"} assert(fight("Warsong").kind=="pvp") noerr()'''
T['group fights: filters, places, days']=FIGHTS+'''
cmd("healing") local W=KeepAliveHealing press(W.allFights) local P=W.fights assert(P.shown and not W.overview.shown) local L,R=P.list,P.places
local function names() local r={} for _,x in ipairs(L.rows) do if x.shown then r[#r+1]=x.fight and x.name.text or "#"..x.heading.text end end return table.concat(r,",") end
local function places() local r={} for _,x in ipairs(R.rows) do if x.shown then r[#r+1]=x.name.text..":"..x.count.text end end return table.concat(r,",") end
assert(names()=="#18.12.2026, Barrow Deeps,Bat,#18.12.2026, Duskwood,Wolf,#17.12.2026, Deadmines,Van Cleef,Miner,#17.12.2026, Barrow Deeps,Warden,Warden,Rat",names()) assert(places()=="All places:7,Barrow Deeps:4,Duskwood:1,Deadmines:2",places())
assert(L.title.text=="7 fights" and L.rows[6].result.text=="won" and L.rows[7].result.text=="" and L.rows[10].result.text=="lost" and L.rows[2].length.text=="1:40")
press(R.rows[2]) assert(names()=="#18.12.2026, Barrow Deeps,Bat,#17.12.2026, Barrow Deeps,Warden,Warden,Rat") press(P.foes[2]) assert(names()=="#17.12.2026, Barrow Deeps,Warden,Warden" and L.title.text=="2 fights") press(P.foes[3]) assert(names():find("Bat") and names():find("Rat") and not names():find("Warden"))
press(P.kinds[3]) assert(names()=="#17.12.2026, Deadmines,Miner" and places()=="All places:1,Deadmines:1","a place without fights is given up") press(P.foes[1]) assert(L.title.text=="2 fights") press(P.kinds[4]) assert(names()=="#18.12.2026, Duskwood,Wolf") press(P.foes[2]) assert(L.title.text=="0 fights" and L.empty.shown and not L.rows[1].shown)
press(P.foes[1]) press(P.kinds[2]) press(R.rows[2]) press(R.rows[1]) assert(L.title.text=="4 fights") L.rows[1].scripts.OnEnter(L.rows[1]) assert(#tip==0) L.rows[4].scripts.OnEnter(L.rows[4]) assert(tip[1]=="Warden" and tip[6]=="Boss fight, won") press(P.back) assert(W.overview.shown and not P.shown) noerr()'''
T['group fights: old ones without a kind, damaged ones, long lists, refresh while open']='''
learnall() daytime=os_time(2026,12,18,20) units={player={hp=1}} local F={{name="A",time=1,place="Deadmines"},{name="B",time=2,place="Duskwood"},{name="C",time=3,place="Deadmines",kind="dungeon"},{name="D",time=4,kind="x",boss=1,won="y"}} for i=5,60 do F[i]={name="N"..i,time=i*86400,place="P"..i,kind="raid"} end KeepAliveDB={stats={fights=F}} boot()
local C=NS.Count assert(#C.Fights("dungeon")==2 and #C.Fights("world")==0 and #C.Fights()==60 and KeepAliveDB.stats.fights[4].kind==nil and KeepAliveDB.stats.fights[4].boss==nil and KeepAliveDB.stats.fights[4].won==nil)
cmd("healing") local W=KeepAliveHealing press(W.allFights) local L,R=W.fights.list,W.fights.places local size=#L.rows assert(size>=18 and #R.rows==size) assert(L.rows[2].name.text=="N60") press(L.pager.older) assert(L.pager.skipped==size) press(R.pager.older) press(R.rows[1]) local chosen=R.rows[1].place assert(L.title.text=="1 fight" and L.rows[1].heading.text:find(chosen)) press(W.fights.kinds[1]) assert(R.pager.skipped==0)
grouped=true meter[1]={[774]=5} meterinfo[1]={name="New",seconds=9,all=9} fire("PLAYER_REGEN_DISABLED") fire("PLAYER_REGEN_ENABLED") runlater() press(R.rows[1]) assert(L.rows[2].name.text=="New") noerr()'''
T['earlier trials: the card of a past try, best of several, copying the code']='''
units={player={hp=1}} boot() for n=1,2 do cmd("trial 1-7") if not KeepAliveTrial.fight.shown then cmd("trial 1-7") end play(5,n==2 and function() click(trialhosts()[1],1) end or nil) play(70) end local W=KeepAliveTrial local H=KeepAliveDB.trialHistory assert(#H==2 and H[1].moments and H[1].tip and H[1].reaction and H[1].overheal)
local best=math.max(H[1].total,H[2].total) press(button(W.card.main,"My stats")) local Q=W.menu.pages.stats press(Q.rows[2].copy) assert(Q.copyBox.shown and Q.copyBox.edit.text=="1-7" and Q.shown) Q.copyBox.edit.scripts.OnEditFocusLost() press(Q.rows[2]) local C=W.card
assert(C.shown and C.rows.past.shown and not C.rows.new.shown and C.note.text:find("best of your 2 tries: "..best,1,true) and C.facts[2].value.text:find(" s") and C.facts[3].value.text:find("%%") and C.moments[1].shown==(#H[1].moments>0)) assert(#H==2)
for i=1,9 do C.scripts.OnUpdate(C,.1) end assert(C.total.text==H[1].total) press(button(C.rows.past,"Share...")) assert(C.sharing.shown and not C.rows.past.shown) press(button(C.sharing,"Back")) assert(C.rows.past.shown and not C.sharing.shown)
press(button(C.rows.past,"Back to My stats")) assert(Q.shown and not C.shown) press(Q.rows[1]) press(button(C.rows.past,"Play it again")) assert(W.fight.shown and W.name.text:find("Warm")) noerr()'''
T['replay: damaged and strange codes are refused']='''
local R=NS.Replay local rec={seconds=40,units={{file="WARRIOR",max=3000,group=1,tank=true},{file="DRUID",max=2000,group=1,me=true},{file="MAGE",max=1800,group=1,died=30}},hits={},name="Boss |cffx\\n\\195\\164",place=("\\195\\164"):rep(40),boss=true,deaths=1,scale=2,mana=13000,others=0}
for i=1,39 do rec.hits[i]={t=i,who=i%3+1,flag=i%5==0 and "CRITICAL" or ""} end local code=R.Build(rec,{4000,1000,2500}) assert(code:find("^KA1[%w%-_]+$"))
local f=assert(R.Decode(code)) assert(f.name=="Boss cffx\\195\\164" and #f.place==40 and f.boss and not f.won and f.deaths==1 and f.seconds==40 and #f.hits==39 and f.players[1].name=="Tank" and f.players[2].name=="You" and f.players[3].name=="Mage" and f.players[3].died==30 and f.players[1].max==6000)
local sum={0,0,0} for _,h in ipairs(f.hits) do sum[h.who]=sum[h.who]+h.damage end assert(math.abs(sum[1]-8000)<800 and math.abs(sum[2]-2000)<250 and math.abs(sum[3]-5000)<500,sum[1].." "..sum[2].." "..sum[3])
assert(R.Decode(" "..code:sub(1,50).."\\n"..code:sub(51)).id==f.id) for i=1,#code,7 do local c=code:sub(i,i)=="A" and "B" or "A" local x,why=R.Decode(code:sub(1,i-1)..c..code:sub(i+1)) assert(x==nil and why:find("code")) end
for _,x in ipairs{"","KA1","KA1abc",code:sub(1,-2),code.."a",("KA1"):rep(9000),5,false,"KR1"..code:sub(4)} do assert(R.Decode(x)==nil) assert(R.DecodeRun(x)==nil) end
-- right checksum, nonsense inside
math.randomseed(3) local L="0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-_" local function sign(x) local s=7 for i=1,#x do s=(s*31+x:byte(i))%16777213 end local o="" for _=1,4 do local d=s%64 o=L:sub(d+1,d+1)..o s=(s-d)/64 end return x..o end assert(sign(code:sub(1,-5))==code)
for n=1,600 do local b=code:sub(1,-5) for _=1,math.random(3) do local i=math.random(4,#b) local d=math.random(64) b=b:sub(1,i-1)..L:sub(d,d)..b:sub(i+1) end local x=R.Decode(sign(b)) if x then local g=R.Start(x) while not g.over do NS.Trial.Step(g) end NS.Trial.Score(g) end end
assert(R.Build({seconds=9,units=rec.units,hits={}},{1})==nil and R.Build({seconds=40,units={rec.units[2]},hits={}},{1})==nil and R.Build({seconds=40,units=rec.units,hits={}},{})==nil)
rec.hits={} local r=R.Decode(R.Build(rec,{4000,0,900})) assert(r.rough and #r.hits>20) for _,h in ipairs(r.hits) do assert(h.who~=2 and (h.who~=3 or h.t<=30)) end'''
T['replay: wild growth reaches one raid group, tranquility yours, others heal']='''
local R,Tr=NS.Replay,NS.Trial local rec={seconds=60,units={},hits={{t=59,who=1}},name="X",place="",deaths=0,scale=1,mana=13000,others=0} for i=1,12 do rec.units[i]={file="MAGE",max=4000,group=({1,1,1,1,1,3,3,3,3,3,7,7})[i],tank=i==1,me=i==7} end
local f=assert(R.Decode(R.Build(rec,{100}))) assert(f.players[1].group==1 and f.players[2].group==2 and f.players[12].group==3 and f.players[12].name=="Mage 10",f.players[12].name) local g=R.Start(f) assert(g.rules.wipe==4)
for _,p in ipairs(g.players) do p.hp=1000 end assert(Tr.Cast(g,"wild",12)) for i=1,31 do Tr.Step(g) end for _,p in ipairs(g.players) do assert((p.hots.wild~=nil)==(p.group==3)) end
for i=1,20 do Tr.Step(g) end assert(Tr.Cast(g,"tranq")) local before={} for i,p in ipairs(g.players) do before[i]=p.hp end for i=1,21 do Tr.Step(g) end for i,p in ipairs(g.players) do assert((p.hp-before[i]>=650)==(p.group==2),i) end
local k,w=Tr.Advise(g) assert(k) rec.others=500 local h=R.Start(R.Decode(R.Build(rec,{100}))) h.players[5].hp=1000 for i=1,60 do Tr.Step(h) end assert(h.players[5].hp>3000 and h.healed==0)
local o=R.Start(f) for _,i in ipairs{3,4,5} do o.players[i].hp=0 o.players[i].dead=true o.deaths=o.deaths+1 end Tr.Step(o) assert(not o.over) o.deaths=4 Tr.Step(o) assert(o.wipe)'''
REAL='''
OWN=true learnall() known[740]=true known[25299]=true bonus,spirit=0,0 daytime=os_time(2026,12,18,20) instance={"Barrow Deeps","raid"} names={player="Leafy",party1="Tanky",party2="Magey"} surnames={party2="Frost"} classes={party1="WARRIOR",party2="MAGE"} roles={party1="TANK"} maxhp={player=2000,party1=3500,party2=1800}
units={player={hp=1},party1={hp=1},party2={hp=1}} grouped=true boot() cmd("trial") cmd("trial") local id=0
local function hit(u,flag) fire("UNIT_COMBAT",u,"WOUND",flag or "",secret(5),1) end
local function real(o) o=o or {} later={} if o.boss then fire("ENCOUNTER_START",1,"Warden",1,10) end fire("PLAYER_REGEN_DISABLED") incombat=true local s=o.seconds or 40
 for i=1,s do now=now+1 if not o.blind then hit("party1",i%9==0 and "CRITICAL" or "") if i%10==0 then hit("player") hit("party2") hit("nameplate3") fire("UNIT_COMBAT","party2","HEAL","",secret(5),1) end end if o.during then o.during(i) end if i%3==0 then ticker() end end
 if o.boss then fire("ENCOUNTER_END",1,"Warden",1,10,1,{}) end id=id+1 meter[id]={[774]=6000} meterinfo[id]={name=o.name or "Warden",seconds=s,all=9000} taken[id]=o.taken or {{"Tanky",9000,nil,"WARRIOR"},{"Leafy",900,"G-player","DRUID",true},{"Magey Frost-Realm",1200,nil,"MAGE"}}
 incombat=false fire("PLAYER_REGEN_ENABLED") runlater() local F=KeepAliveDB.stats.fights return F[#F] end
'''
T['recording: hits and damage make a fight, strength and mana are yours']=REAL+'''
local f=real({boss=true}) assert(f.replay and f.boss and f.won,f.why) local r=assert(NS.Replay.Decode(f.replay)) assert(r.name=="Warden" and r.place=="Barrow Deeps" and r.boss and r.won and #r.players==3 and r.seconds==40 and r.deaths==0 and not r.rough)
assert(r.players[1].file=="WARRIOR" and r.players[2].file=="DRUID" and r.players[3].file=="MAGE") local plan=NS.Plan("rejuv") local scale=300/((plan[#plan]-plan.bloom)/#plan) assert(math.abs(r.players[1].max-3500*scale)<=10 and math.abs(r.players[3].max-1800*scale)<=10,scale)
local sum,n={0,0,0},{0,0,0} for _,h in ipairs(r.hits) do sum[h.who]=sum[h.who]+h.damage n[h.who]=n[h.who]+1 end assert(n[1]==40 and n[2]==4 and n[3]==4 and math.abs(sum[1]/scale-9000)<700 and math.abs(sum[3]/scale-1200)<100) assert(math.abs(r.others-3000/40*scale)<=1)
local big,small=0,1e9 for _,h in ipairs(r.hits) do if h.who==1 then big=math.max(big,h.damage) small=math.min(small,h.damage) end end assert(big/small>1.7 and big/small<2.3) noerr()'''
T['recording: deaths, short fights, no hits, strangers, changed groups']=REAL+'''
local f=real({seconds=10}) assert(not f.replay and f.why:find("15")) f=real({during=function(i) if i==20 then units.party2.dead=true end end}) local r=NS.Replay.Decode(f.replay) assert(f.deaths==1 and r.deaths==1 and math.abs(r.players[3].died-20)<=2) units.party2.dead=nil
f=real({blind=true}) r=NS.Replay.Decode(f.replay) assert(r.rough and #r.hits>15) f=real({taken={}}) assert(not f.replay and f.why) f=real({taken={{secret("a"),secret(5)},{"Tanky",5000}}}) r=NS.Replay.Decode(f.replay) for _,h in ipairs(r.hits) do assert(h.who==1) end
f=real({during=function(i) if i==5 then names.party1="Other" fire("GROUP_ROSTER_UPDATE") end end}) assert(not f.replay) names.party1="Tanky" fire("GROUP_ROSTER_UPDATE") f=real({during=function(i) if i==5 then fire("GROUP_ROSTER_UPDATE") end end}) assert(f.replay)
f=real({during=function(i) if i==9 then fire("UNIT_COMBAT",secret("party1"),secret("WOUND"),"",secret(1),1) end end}) assert(f.replay) noerr()'''
T['recording: a raid, you are hit once, bosses stay longer than trash']=REAL+'''
names.raid1,names.raid2,names.raid3="Leafy","Tanky","Magey" classes.raid2="WARRIOR" classes.raid3="MAGE" roles.raid2="TANK" for i=1,12 do units["raid"..i]={hp=1} end inraid=true raidme=1 fire("GROUP_ROSTER_UPDATE") ticker()
local f=real({boss=true,blind=true,during=function(i) fire("UNIT_COMBAT","raid2","WOUND","",secret(1),1) fire("UNIT_COMBAT","raid1","WOUND","",secret(1),1) fire("UNIT_COMBAT","player","WOUND","",secret(1),1) end,taken={{"Tanky",9000},{"Leafy",4000,nil,nil,true}}}) local r=NS.Replay.Decode(f.replay) assert(#r.players==12 and r.players[3].group==1 and r.players[12].group==3) local n=0 for _,h in ipairs(r.hits) do if h.who==2 then n=n+1 end end assert(n==40,n)
for i=13,21 do units["raid"..i]={hp=1} end fire("GROUP_ROSTER_UPDATE") assert(not real().replay) for i=1,40 do units["raid"..i]=nil end inraid=false fire("GROUP_ROSTER_UPDATE")
for i=1,130 do real({name="Rat",seconds=16}) end local kept,boss=0,0 for _,x in ipairs(KeepAliveDB.stats.fights) do if x.replay then kept=kept+1 if x.boss then boss=boss+1 end end end assert(boss==1 and kept<=100 and kept>=25,kept) noerr()'''
T['replay: play it, your best stays, results are worked out again']=REAL+'''
local f=real({boss=true}) cmd("healing") local W=KeepAliveHealing W.recent.rows[1].scripts.OnClick(W.recent.rows[1]) local P=W.fight assert(P.shown and not W.overview.shown and P.title.text=="Warden" and P.play.shown and P.runs.empty.shown and P.damage.rows[1].name.text=="Tank" and not P.sendBack.shown) press(P.play)
local T=KeepAliveTrial assert(T.fight.shown and T.name.text=="Warden, Barrow Deeps" and not T.toEnd.shown) local H=trialhosts() assert(H[1].demo.name=="Tank" and H[3].demo.name=="Mage" and H[3].shown and not H[4].shown and not H[5].row.shown)
play(45,function() if T.fight.shown then click(H[1],1) end end) assert(T.card.shown and T.card.main==T.card.rows.real and T.card.tip.text.text:find("In the real fight") and not T.card.copyCode.shown and not T.card.sendBack.shown and #KeepAliveDB.trialHistory==0 and KeepAliveDB.trialBest==nil) assert(#f.runs==1 and f.runs[1].me and f.runs[1].name=="You") local total=f.runs[1].total
for i=1,9 do T.card.scripts.OnUpdate(T.card,.1) end assert(T.card.total.text==total) press(button(T.card.rows.real,"Share...")) press(button(T.card.sharing,"To party")) assert(said[1]:find("I healed a real fight again, Warden"))
press(button(T.card.sharing,"Back")) press(button(T.card.rows.real,"Try again")) play(60) assert(T.card.shown and f.runs[1].total==total and #f.runs==1 and T.card.note.text:find(tostring(total))) press(button(T.card.rows.real,"Back to the fight")) assert(not T.shown and P.shown and P.runs.rows[1].run.me and P.runs.rows[1].total.text==total)
-- watching: the same score, no clicks of yours, and nothing is counted
press(P.runs.rows[1].watch) assert(T.fight.shown and T.toEnd.shown and T.name.text:find("You heals") or T.name.text:find("Warden")) play(5) local g=T.hint click(H[2],1) play(.1) assert(T.hint.text:find("watching")) press(T.toEnd) runlater() play(4) assert(T.card.shown and T.card.main==T.card.rows.seen and T.card.result.total==total and #f.runs==1)
press(button(T.card.rows.seen,"Back to the fight")) press(P.practice) assert(T.name.text:find("hints")) press(button(T.fight,"Give up")) assert(P.shown and not T.shown) press(P.back) assert(W.fights.shown) cmd("healing") cmd("trial") cmd("trial 1-5") assert(T.fight.shown and H[4].shown and T.w==NS.UI.WIDTH) noerr()'''
T['replay: a raid in the raid grid, with one wild growth per group']=REAL+'''
local R=NS.Replay local rec={seconds=60,units={},hits={},name="Giant",place="Hyjal",boss=true,won=true,deaths=2,scale=1,mana=13000,others=300} for i=1,20 do rec.units[i]={file="MAGE",max=4000,group=math.ceil(i/5),tank=i==1,me=i==8} end for i=1,59 do rec.hits[i]={t=i,who=i%20+1} end local all={} for i=1,20 do all[i]=2000 end
local fight={time=1,name="Giant",seconds=60,heal=0,all=0,deaths=2,replay=R.Build(rec,all)} cmd("healing") NS.ShowFight(fight) NS.PlayReal(fight) local T=KeepAliveTrial local D=T.holder
assert(D and D.shown,"raid holder")
assert(#D.groups==4,"raid group count")
assert(D.groups[1].players[1].name=="Tank","first tank")
assert(T.h>NS.UI.HEIGHT,"raid expands the trial at 1920x1080")
assert(not KeepAliveHealing.shown,"dashboard covers the trial")
local H=D.groups[2] assert(#H==5 and H[1].demo.name=="You" and D.strips[2].label.text=="Group 2 (you)" and D.strips[4].casts)
assert(sl(H[1],1).shown and not sl(H[1],3).shown and sl(H[1],4).shown) play(3.5) D.strips[4].scripts.OnClick(D.strips[4]) play(3.3) assert(D.groups[4][1].demo.hots.wild and not H[1].demo.hots.wild and D.strips[1].cooldown.cd) click(D.groups[3][2],1) play(1.6) assert(D.groups[3][2].demo.hots.rejuv)
press(button(T.fight,"Give up")) cmd("trial") assert(T.w==NS.UI.WIDTH and T.h==NS.UI.HEIGHT and not D.shown) cmd("trial 2-5") assert(not D.shown and trialhosts()[1].shown) noerr()'''
T['sharing: send, receive, send the result back, watch it']=REAL+'''
local f=real({boss=true}) local S=NS.Share S.Send(f.replay,nil,"the fight") for i=1,20 do runlater() end local n=#sentmsgs assert(n==math.ceil(#f.replay/230) and sentmsgs[1][2]=="PARTY" and chat[#chat]:find("your group")) local msgs=sentmsgs
-- your own message comes back: nothing happens
for _,m in ipairs(msgs) do fire("CHAT_MSG_ADDON","KeepAlive",m[1],"PARTY","Leafy") end assert(#KeepAliveDB.inbox==0)
-- the friend: the same addon without that fight
local replay=f.replay f.replay=nil local said=#chat for i=#msgs,1,-1 do fire("CHAT_MSG_ADDON","KeepAlive",msgs[i][1],"PARTY","Anna Leaf-Realm") fire("CHAT_MSG_ADDON","KeepAlive",msgs[i][1],"PARTY","Anna Leaf-Realm") end local I=KeepAliveDB.inbox assert(#I==1 and I[1].from=="Anna Leaf" and I[1].replay==replay and #chat==said+1 and chat[#chat]:find("Anna Leaf sent you a fight: Warden"))
cmd("healing") local W=KeepAliveHealing press(W.allFights) press(W.fights.kinds[5]) assert(W.fights.list.rows[2].name.text=="Warden" and W.fights.list.rows[2].heal.text=="-" and W.fights.list.rows[2].play.shown) press(W.fights.list.rows[2]) local P=W.fight assert(P.shown and P.about.text:find("Anna Leaf sent") and not P.sendBack.shown) press(P.play)
local T=KeepAliveTrial play(45,function() if T.fight.shown then click(trialhosts()[1],1) end end) assert(T.card.sendBack.shown and T.card.sendBack.text=="Send to Anna Leaf") sentmsgs={} press(T.card.sendBack) for i=1,9 do runlater() end assert(#sentmsgs>=1 and sentmsgs[1][2]=="WHISPER" and sentmsgs[1][3]=="Anna Leaf-Realm") local total=I[1].runs[1].total
-- back at home
f.replay=replay KeepAliveDB.inbox={} for _,m in ipairs(sentmsgs) do fire("CHAT_MSG_ADDON","KeepAlive",m[1],"WHISPER","Bert") end assert(#f.runs==1 and f.runs[1].name=="Bert" and not f.runs[1].me and f.runs[1].total==total and chat[#chat]:find("Bert healed Warden: "..total))
NS.ShowFight(f) press(P.runs.rows[1].watch) assert(T.name.text=="Bert heals Warden") press(T.toEnd) play(4) assert(T.card.name.text=="Bert" and T.card.result.total==total and T.card.note.text:find("Bert")) noerr()'''
T['sharing: refusals, throttling, combat, switched off, floods']=REAL+'''
local f=real({boss=true}) local S=NS.Share local function pump(n) for i=1,n or 30 do runlater() end end S.Send(f.replay,"  ","the fight") assert(chat[#chat]:find("write the name") and #later==0)
sendresult=11 S.Send(f.replay,"Anna","the fight") assert(chat[#chat]:find("does not let addons talk")) sendresult=12 S.Send(f.replay,"Anna","the fight") assert(chat[#chat]:find("Anna is not online")) sendresult=5 S.Send(f.replay,"Anna","the fight") assert(chat[#chat]:find("could not be sent"))
local n=0 sendresult=function() n=n+1 return n%2==1 and 3 or 0 end S.Send(f.replay," Anna ","the fight") S.Send(f.replay,"Bert","x") assert(chat[#chat]:find("still sending")) pump() assert(#sentmsgs==math.ceil(#f.replay/230) and sentmsgs[1][3]=="Anna") sendresult=3 S.Send(f.replay,"Anna","the fight") pump(40) assert(chat[#chat]:find("no more messages")) sendresult=0
local msgs=sentmsgs sentmsgs={} incombat=true S.Send(f.replay,"Anna","x") pump(3) assert(#sentmsgs==0) incombat=false pump() assert(#sentmsgs==#msgs) grouped=false S.Send(f.replay,nil,"x") assert(chat[#chat]:find("not in a group")) grouped=true
local code=f.replay f.replay=nil local I=KeepAliveDB.inbox local function get(from,list) for _,m in ipairs(list or msgs) do fire("CHAT_MSG_ADDON","KeepAlive",m[1],"WHISPER",from) end end set("receive",false) get("A") assert(#I==0) set("receive",true) incombat=true get("A") assert(#I==0) incombat=false fire("PLAYER_REGEN_ENABLED") assert(#I==1) get("B") assert(#I==1,"the same fight twice")
for _,m in ipairs{"","x","abcd","abcd12","abcd21x","abcd1zxx","abcd0_xx","ab|d11xxx"} do fire("CHAT_MSG_ADDON","KeepAlive",m,"WHISPER","C") end fire("CHAT_MSG_ADDON","Other",msgs[1][1],"WHISPER","C") fire("CHAT_MSG_ADDON",secret("KeepAlive"),secret("x"),"WHISPER",secret("C")) assert(#I==1) noerr()
local R=NS.Replay local rec={seconds=40,units={{file="WARRIOR",max=3000,group=1,tank=true},{file="DRUID",max=2000,group=1,me=true}},hits={{t=5,who=1}},name="",place="",deaths=0,scale=1,mana=13000,others=0} local function text(k) rec.name="F"..k return R.Build(rec,{900}) end
for k=1,25 do sentmsgs={} S.Send(text(k),"Z","x") pump(4) get("Spam",sentmsgs) end assert(#I==11 and I[#I].name=="F25") for k=26,80 do sentmsgs={} S.Send(text(k),"Z","x") pump(4) get("S"..k,sentmsgs) end assert(#I==30)
assert(S.Import("nonsense")==nil and chat[#chat]:find("not a KeepAlive code")) local p=S.Import(text(99)) assert(p and p.name=="F99" and p.from=="a friend" and chat[#chat]:find("new fight: F99")) assert(S.Import(text(99))==p and chat[#chat]:find("already have")) assert(S.Import(R.EncodeRun({id="zzzz"},{}))==nil and chat[#chat]:find("do not have")) noerr()'''
T['fights: damaged replays and runs in the saved file, reload keeps good ones, code field']=REAL+'''
local f=real({boss=true}) NS.Share.AddRun(f,NS.Share.MakeRun("You",true,NS.Replay.EncodeRun(NS.Replay.Decode(f.replay),{}),{total=5,deaths=1,wipe=true})) for i=1,12 do NS.Share.AddRun(f,NS.Share.MakeRun("F"..i,false,f.runs[1].code,{total=50+i,deaths=0})) end assert(#f.runs==8 and f.runs[1].total==62 and f.runs[8].me)
NS.Share.AddRun(f,NS.Share.MakeRun("F12",false,f.runs[1].code,{total=10,deaths=0})) assert(#f.runs==8 and f.runs[7].name=="F12") local C=NS.Count.CleanFight local c=C(f) assert(c.replay==f.replay and #c.runs==8 and c.runs[8].me and c.runs[8].wipe and c.boss) f.runs[2]={name=5} f.runs[3]="x" f.runs[4].code="||" assert(#C(f).runs==5) f.replay="|x" assert(C(f).replay==nil and C(f).runs==nil) f.replay=c.replay
assert(not KeepAliveDB.stats.best.heal.replay) cmd("healing") local W=KeepAliveHealing press(W.allFights) press(W.fights.enter) local B=W.fights.box assert(B.shown and B.edit.focus~=false) local code=f.replay f.replay=nil f.runs=nil B.edit.text=code B.edit.scripts.OnEnterPressed(B.edit) assert(W.fight.shown and W.fight.title.text=="Warden" and #KeepAliveDB.inbox==1)
press(W.fight.copyCode) assert(W.fight.copyBox.shown and W.fight.copyBox.edit.text==code) NS.ShowFight(f) assert(not W.fight.play.shown and W.fight.damage.empty.shown and W.fight.damage.empty.text:find("cannot be played")) noerr()'''
T['guard stale raid strips']=RAID+'''
raid(15)
local a,b,c=strip(1),strip(2),strip(3)
local left,right=a.attr.macrotext,b.attr.macrotext2
assert(not a.guard.shown and not b.guard.shown)
incombat=true subgroups[1],subgroups[6]=2,1
fire("GROUP_ROSTER_UPDATE") ticker()
assert(a.guard.shown and b.guard.shown and not c.guard.shown,"guard only stale strips")
assert(a.attr.macrotext==left and b.attr.macrotext2==right,"changed locked macros")
subgroups[12]=secret(3) fire("GROUP_ROSTER_UPDATE")
assert(c.guard.shown,"unreadable group is unsafe")
incombat=false subgroups[12]=3 fire("PLAYER_REGEN_ENABLED") ticker()
assert(not a.guard.shown and not b.guard.shown and not c.guard.shown)
assert(not a.attr.macrotext:find("@raid1,") and b.attr.macrotext2:find("@raid1,"))
noerr()'''
T['self stops fading']=RAID+'''
raid(10) units.raid6.range=false ticker()
assert(P(6).art.alpha<1)
raidme=6 fire("GROUP_ROSTER_UPDATE") ticker()
assert(P(6).art.alpha==1,"new self panel still faded")
noerr()'''
T['unknown history stays unclassified']=FIGHTS+'''
local C=NS.Count
S.fights={C.CleanFight({name="Old"}), C.CleanFight(a)}
assert(S.fights[2].boss==false)
assert(#C.Fights(nil,false)==1 and C.Fights(nil,false)[1].name=="Rat","unknown listed as trash")
assert(C.Places().total==2)
cmd("healing") press(KeepAliveHealing.allFights)
assert(KeepAliveHealing.fights.places.rows[1].count.text==2,"all places missing unplaced")
noerr()'''
T['rapid boss and trash pulls']=REAL+'''
later={}
local function finish(n,name)
 for i=1,20 do now=now+1 hit("party1") end
 meter[n]={[774]=1000*n} meterinfo[n]={name=name,seconds=20,all=5000}
 taken[n]={{"Tanky",600*n,"G-party1","WARRIOR"}}
 incombat=false fire("PLAYER_REGEN_ENABLED")
end
fire("ENCOUNTER_START",1,"Warden",1,10) fire("PLAYER_REGEN_DISABLED") incombat=true
units.party2.dead=true ticker() fire("ENCOUNTER_END",1,"Warden",1,10,1)
finish(1,"Warden") now=now+.2 instance={"Deadmines","party"}
fire("PLAYER_REGEN_DISABLED") incombat=true runlater()
assert(#KeepAliveDB.stats.fights==0)
finish(2,"Rat") runlater()
local f=KeepAliveDB.stats.fights local a,b=f[1],f[2]
assert(#f==2 and a.boss and a.won and a.deaths==1 and a.place=="Barrow Deeps","lost boss metadata")
assert(b.boss==false and not b.won and b.deaths==0 and b.place=="Deadmines","boss leaked to trash")
local ra,rb=NS.Replay.Decode(a.replay),NS.Replay.Decode(b.replay)
assert(ra.name=="Warden" and ra.won and ra.deaths==1)
assert(rb.name=="Rat" and not rb.boss and rb.deaths==0 and rb.hits[1].damage>ra.hits[1].damage)
noerr()'''
T['ambiguous meter sessions']=REAL+'''
fire("PLAYER_REGEN_DISABLED") fire("ENCOUNTER_START",1,"A",1,10)
meter[1]={[774]=30} meter[2]={[774]=50}
fire("ENCOUNTER_END",1,"A",1,10,1) fire("PLAYER_REGEN_ENABLED") runlater()
local f=KeepAliveDB.stats.fights
assert(#f==2 and f[1].boss==nil and f[2].boss==nil and not f[2].won,"guessed an ambiguous session")
noerr()'''
T['late boss outcome']=REAL+'''
fire("ENCOUNTER_START",1,"Warden",1,10)
local f=real({during=function(i) if i==35 then units.player.dead=true end end})
assert(f.boss and not f.replay and f.deaths==1,"released before encounter ended")
units.party2.dead=true ticker()
fire("ENCOUNTER_END",1,"Warden",1,10,1)
local r=assert(NS.Replay.Decode(f.replay))
assert(f.won and f.deaths==2 and r.won and r.deaths==2 and r.partial,"stale encoded outcome")
noerr()'''
T['exact damage identity']=REAL+'''
local f=real({taken={{"Stranger",30000,"G-other","WARRIOR"},{"Tanky",600,"G-party1","WARRIOR"},{"Magey Frost",900,nil,"MAGE"}}})
local r=assert(NS.Replay.Decode(f.replay))
local amount=0
for _,h in ipairs(r.hits) do if h.who==1 then amount=amount+h.damage end end
local plan=NS.Plan("rejuv")
local scale=300/((plan[#plan]-plan.bloom)/#plan)
assert(math.abs(amount/scale-600)<150 and r.incomplete,"unrelated warrior displaced the tank")
local g=real({taken={{nil,30000,nil,"WARRIOR"},{"Tanky",600,"G-party1","WARRIOR"}}})
local s=assert(NS.Replay.Decode(g.replay))
assert(s.hits[1].damage==r.hits[1].damage,"weak match won")
local m=real({taken={{"Stranger",40000,"G-other","WARRIOR"}}})
assert(not m.replay,"class alone overrides a conflicting name")
local old=UnitGUID
UnitGUID=function(unit) if unit~="party1" then return old(unit) end end
names.party1="Different"
local absent=real({taken={{nil,40000,"G-other","WARRIOR"}}})
assert(not absent.replay,"class matched a stranger when the roster GUID was hidden")
noerr()'''
T['group readiness']=REAL+'''
local rec={units={},hits={},name="Blast",seconds=20,scale=1,mana=13000,others=0}
local totals={}
for i=1,10 do
 rec.units[i]={file="MAGE",max=4000,group=math.ceil(i/5),tank=i==1,me=i==2}
 if i>5 then totals[i]=1100 rec.hits[#rec.hits+1]={t=8,who=i} end
end
local R,Tr=NS.Replay,NS.Trial
local fight=assert(R.Decode(R.Build(rec,totals)))
local function heal(who)
 local g=R.Start(fight)
 while not g.over do
  if g.steps==60 then assert(Tr.Cast(g,"wild",who)) end
  Tr.Step(g)
 end
 return Tr.Score(g).parts.ready,g.healed
end
local a,x=heal(1) local b,y=heal(6)
assert(a==0 and b==100 and x==0 and y>0,"readiness credited the wrong group")
noerr()'''
T['coach conserves mana in shared healing']=REAL+'''
local f=NS.Replay.Decode(real().replay)
f.others=600 f.hits={} -- isolate this gap from future tank hits
local g=NS.Replay.Start(f)
g.players[3].hp=g.players[3].max*.78
local key=NS.Trial.Advise(g)
assert(not key,"spent mana on a small gap the other healers can cover")
g.players[3].hp=g.players[3].max*.33
assert(NS.Trial.Advise(g),"waited in an emergency")
g.players[3].hp=g.players[3].max*.78 g.rules.others=0
assert(NS.Trial.Advise(g),"relied on absent healers")
noerr()'''
T['recording and click limits']=REAL+'''
local R=NS.Replay
local rec={units={{me=true},{tank=true}},hits={},seconds=615}
local code,why=R.Build(rec,{})
assert(not code and why:find("10%-minute"),"long recording truncated")
rec.seconds=30 rec.overflow=true
assert(not R.Build(rec,{}))
local fight=R.Decode(real().replay)
local clicks={}
for i=1,2201 do
 clicks[i]={step=math.floor(i/10),key="wild",who=1}
 if i==1576 or i==2200 then
  local id,copy=R.DecodeRun(assert(R.EncodeRun(fight,clicks)))
  assert(id==fight.id and #copy==i,"clicks lost")
 end
end
assert(not R.EncodeRun(fight,clicks),"oversize run silently truncated")
local busy=R.Start(fight)
for i=1,1576 do assert(NS.Trial.Cast(busy,"rejuv",i%2+1)) end
while not busy.over do NS.Trial.Step(busy) end
local verified=assert(R.Verify(fight,busy,NS.Trial.Score(busy)))
local _,actual=R.DecodeRun(verified)
assert(#actual==1576,"a verified run lost clicks")
local score,g=R.Result(fight,{})
assert(R.Verify(fight,g,score))
score.total=score.total+1
assert(not R.Verify(fight,g,score),"wrong score passed verification")
noerr()'''
T['unverified score cannot be saved']=REAL+'''
local f=real()
NS.Replay.Verify=function() return nil,"Not saved. Replay mismatch." end
NS.ShowFight(f) press(KeepAliveHealing.fight.play) play(50)
local c=KeepAliveTrial.card
assert(c.shown and c.note.text:find("Not saved") and not f.runs and not c.shareReal.shown,"unverified result saved")
noerr()'''
T['pasted result copies']=REAL+'''
local f=real({boss=true,blind=true}) local code=f.replay f.replay=nil
local p=assert(NS.Share.Import(code))
assert(not p.replyTo and not NS.Count.CleanFight(p).replyTo)
NS.ShowFight(p)
local W,T=KeepAliveHealing,KeepAliveTrial
assert(W.fight.quality.text:find("simulated timing"))
press(W.fight.play) play(50)
local c=T.card
assert(c.sendBack.shown and c.sendBack.text=="Copy result","pasted fight offers a whisper")
press(c.sendBack)
assert(c.copyBox.shown and c.copyBox.edit.text==p.runs[1].code and #sentmsgs==0)
press(button(c.main,"Back to the fight")) press(W.fight.sendBack)
assert(W.fight.copyBox.edit.text==p.runs[1].code and #sentmsgs==0,"pasted label used as target")
press(W.fight.back) press(W.fights.kinds[5])
assert(W.fights.list.rows[2].from.text=="Pasted code")
noerr()'''
T['cancel group delivery']=REAL+'''
local f=real() incombat=true
NS.Share.Send(f.replay,nil,"the fight")
names.party1="Replacement" fire("GROUP_ROSTER_UPDATE")
incombat=false runlater() runlater()
assert(#sentmsgs==0,"sent to a different party")
NS.Share.Send(f.replay,nil,"the fight")
fire("GROUP_LEFT") runlater()
assert(#sentmsgs==1,"resumed delivery after leaving")
noerr()'''
T['receive policy and queue']=REAL+'''
local f=real() NS.Share.Send(f.replay,"A","the fight")
for i=1,30 do runlater() end f.replay=nil
local function receive(channel)
 for _,m in ipairs(sentmsgs) do fire("CHAT_MSG_ADDON","KeepAlive",m[1],channel,"Anna Leaf-Realm") end
end
receive("GUILD") receive("RAID") receive(secret("WHISPER"))
assert(#KeepAliveDB.inbox==0,"accepted an unrelated channel")
incombat=true receive("WHISPER")
assert(set("receive",false)) assert(set("receive",true))
incombat=false fire("PLAYER_REGEN_ENABLED")
assert(#KeepAliveDB.inbox==0,"delivered a queued message after opt-out")
receive("WHISPER")
local f=KeepAliveDB.inbox[1]
assert(f.from=="Anna Leaf" and NS.Count.CleanFight(f).replyTo=="Anna Leaf-Realm","lost reply address")
noerr()'''
T['play practice watch and restore']=REAL+'''
local f=real() NS.ShowFight(f)
local W,T=KeepAliveHealing,KeepAliveTrial
local P=W.fight
NS.PlayReal(f,false,{code=NS.Replay.EncodeRun({id="zzzz"},{})})
assert(W.shown and not T.shown,"invalid watch hid the dashboard")
press(P.practice) assert(not W.shown and T.shown)
T:Hide() assert(W.shown and P.shown,"escape failed to return")
press(P.play) assert(not W.shown and T.shown) play(50)
press(button(T.card.main,"Back to the fight"))
assert(W.shown and P.shown)
press(P.runs.rows[1].watch) assert(not W.shown and T.shown)
press(button(T.fight,"Give up")) assert(W.shown and not T.shown)
press(P.play) fire("PLAYER_REGEN_DISABLED")
assert(not W.shown and not T.shown,"dashboard reopened on combat")
noerr()'''
T['raid viewport and damage pages']=REAL+'''
local rec={seconds=60,units={},hits={},name="Giant",place="Hyjal",boss=true,scale=1,mana=13000,others=300}
local totals={}
for i=1,20 do
 rec.units[i]={file="MAGE",max=4000,group=math.ceil(i/5),tank=i==1,me=i==8}
 totals[i]=i*100 rec.hits[i]={t=i,who=i}
end
local f={time=1,name="Giant",seconds=60,heal=0,all=0,deaths=2,replay=NS.Replay.Build(rec,totals)}
NS.ShowFight(f)
local D=KeepAliveHealing.fight.damage
assert(D.pager.text.text=="1 to 10 of 20")
local first=D.rows[1].name.text
press(D.pager.older)
assert(D.pager.text.text=="11 to 20 of 20" and first~=D.rows[1].name.text,"missing second page")
for _,size in ipairs{{1280,720},{1366,768},{1920,1080}} do
 UIParent:SetSize(size[1],size[2])
 NS.PlayReal(f)
 local T=KeepAliveTrial
 assert(T.shown and T.holder.shown and #T.holder.groups==4)
 assert(T.w<=size[1] and T.h<=size[2]*.96+1,"offscreen trial")
 if size[2]<780 then assert(T.holder:GetScale()<1,"compact case not scaled") end
 press(button(T.fight,"Give up"))
end
noerr()'''
T['healing tools: forbidden resize during a roster change keeps other HoTs visible']='''
learnall() units={player={hp=.6}} local b=btn("ERFPartySelfButton","player") local health=hbar(b) boot()
local g=host(b).glow local s=g.parts[2].sizer local other=g.parts[2].ruler local old=other.SetMinMaxValues
local calls=0 local function reject() calls=calls+1 error("Attempt to access forbidden object from code tainted by an AddOn") end
for _,p in ipairs(g.parts) do p.sizer.SetWidth=reject p.sizer.SetHeight=reject p.sizer.SetSize=reject p.sizer.forbidden=true end
incombat=true health.w=176 maxhp.player=secret(9000) fire("GROUP_ROSTER_UPDATE")
assert(calls==0 and g.clip.shown and g.ready and not g.issue)
for _,p in ipairs(g.parts) do assert(reveal(p.ruler.max)==9000 and math.abs(span(p)-176*NS.Plan(p.spell.key).full/9000)<.00001) end
other.SetMinMaxValues=function() error("restricted for a moment") end
maxhp.player=secret(4000) fire("UNIT_MAXHEALTH","player")
assert(g.clip.shown and g.issue and g.parts[2].retry and reveal(g.parts[1].ruler.max)==4000 and reveal(g.parts[3].ruler.max)==4000)
other.SetMinMaxValues=old now=now+2 ticker() assert(g.clip.shown and not g.issue and reveal(other.max)==4000 and calls==0) noerr()'''

T['health bar stretch: wounded party member has a secret maximum from login']='''
OWN=true learnall() talents[104918]=1 spirit=678 maxhp.player=3500 maxhp.party1=secret(4000)
units={player={hp=1},party1={hp=.64}} roles.party1="TANK" grouped=true
boot() set("priority",true)
local p=KeepAlivePanel2 local h=host(p) local g=h.glow local r,o,w=unpack(g.parts)
assert(reveal(p.healthBar.value)==64 and g.ready and g.clip.shown and g.clip.all==p.healthBar)
assert(at(w.sizer,p.healthBar.fill,"TOPLEFT","TOPRIGHT") and at(o.sizer,r.fill,"TOPLEFT","TOPRIGHT") and at(r.sizer,w.fill,"TOPLEFT","TOPRIGHT"))
for i,part in ipairs(g.parts) do
 local slot=sl(h,i) assert(issecretvalue(slot.ruler.max) and issecretvalue(part.ruler.max))
 assert(part.timer.parent.DurationBar==part.timer and slot.line.all==slot.ruler and part.ruler.barcolor[4]==0)
 assert(reveal(slot.line.max)==4000 and reveal(part.ruler.max)==4000)
end
-- The invisible Regrowth has zero width. The combined projection includes the entire Bloom.
sl(h,1).clock.left=12 sl(h,3).clock.left=2.6 ticker()
local width=p.healthBar:GetWidth() local extra=0
for _,part in ipairs(g.chain) do extra=extra+span(part)*reveal(part.bar.value) end
assert(math.abs(extra/width-(710+NS.HealingLeft("wild",2.6))/4000)<.00001)
local focus=NS.Priority.Panels()[1].overlay
assert(focus.glow.clip.shown and reveal(focus.glow.parts[1].ruler.max)==4000)
incombat=true maxhp.party1=secret(5200) fire("UNIT_MAXHEALTH","party1")
assert(reveal(r.ruler.max)==5200 and reveal(sl(h,1).ruler.max)==5200 and reveal(focus.glow.parts[1].ruler.max)==5200)
assert(math.abs(span(r)-width*710/5200)<.00001)
set("glow",false) ticker() assert(not g.clip.shown and not focus.glow.clip.shown)
maxhp.party1=secret(5700) fire("UNIT_MAXHEALTH","party1")
set("glow",true) ticker() assert(g.clip.shown and focus.glow.clip.shown and reveal(r.ruler.max)==5700) noerr()'''

T['forecast: Wild Growth alone follows each tick at the health edge'] = '''
OWN=true learnall() maxhp.party1=secret(4000) units={player={hp=1},party1={hp=.64}} grouped=true
boot() local p=KeepAlivePanel2 local h=host(p) local g=h.glow local r,o,w=unpack(g.parts) local s=sl(h,3)
assert(at(w.sizer,p.healthBar.fill,"TOPLEFT","TOPRIGHT") and w.bar.parent==g.clip)
assert(s.clock==s.timer.clock and w.source.slots.wild.filter=="HELPFUL|PLAYER")
incombat=true
local last=0
for _,sec in ipairs({7,6.1,6,5.6,4.2,3.8,2.1,1.1,1,.1,0,6.99,0}) do
 s.clock.left=sec ticker()
 local amount=NS.HealingLeft("wild",sec)
 local measured=span(w)*reveal(w.bar.value)/p.healthBar:GetWidth()*4000
 assert(issecretvalue(w.bar.value) and not g.fallback and g.clip.shown and math.abs(measured-amount)<.00001)
 assert(reveal(r.bar.value)==0 and reveal(o.bar.value)==0 and reveal(s.line.value)==amount)
 if sec>0 then assert(measured>0 and label(s,sec)==NS.ShortAmount(amount)) end
 if sec==6.1 then assert(math.abs(last-measured)<.00001) end
 last=measured
end
s.clock.left=.2 set("glow",false) ticker() assert(not g.clip.shown and reveal(s.line.value)>0)
set("glow",true) ticker() assert(g.clip.shown and reveal(w.bar.value)>0) noerr()'''

T['forecast: both Blooms stay whole until expiry and tint is optional'] = '''
OWN=true learnall() talents[104918]=1 spirit=240 maxhp.player=secret(4000) units={player={hp=.38}} boot()
local p=KeepAlivePanel1 local h=host(p) local g=h.glow local r,o,w=unpack(g.parts)
assert(KeepAliveDB.splitBloom and r.bloom.bar.barcolor[2]==.73 and o.bloom.bar.barcolor[3]==.16)
assert(at(r.bloom.sizer,o.fill,"TOPLEFT","TOPRIGHT") and at(o.bloom.sizer,r.bloom.fill,"TOPLEFT","TOPRIGHT"))
local function check(a,b,c)
 local expected, measured=0,0
 for i,t in ipairs({a,b,c}) do sl(h,i).clock.left=t end
 ticker()
 for i,part in ipairs(g.parts) do
  local s,plan=sl(h,i),NS.Plan(part.spell.key)
  local left=NS.HealingLeft(part.spell.key,s.clock.left)
  assert(math.abs(reveal(s.line.value)-left)<.0001)
  if s.clock.left>0 then assert(label(s,s.clock.left)==NS.ShortAmount(left)) end
  if part.bloom then
   local bloom=reveal(part.bloom.bar.value)*plan.full
   assert(math.abs(bloom-(s.clock.left>0 and 240 or 0))<.00001)
  end
  expected=expected+left
 end
 for _,part in ipairs(g.chain) do measured=measured+span(part)*reveal(part.bar.value) end
 assert(not g.fallback and math.abs(measured/p.healthBar:GetWidth()*4000-expected)<.00001)
end
check(12,21,7) check(3,3.1,3.2) check(.05,.5,0)
assert(set("splitBloom",false)) check(.05,.5,0) assert(r.bloom.bar.barcolor[2]==r.bar.barcolor[2])
check(0,.1,0) check(0,0,0) check(12,0,1.2)
talents[104918]=nil fire("ACTIVE_COMBAT_CONFIG_CHANGED") ticker()
assert(reveal(r.bloom.bar.value)==0 and reveal(o.bloom.bar.value)==0) noerr()'''

T['forecast: one unavailable duration leaves the other spells intact'] = '''
OWN=true learnall() units={player={hp=.5}} boot()
local h=host(KeepAlivePanel1) local g=h.glow local r,o,w=unpack(g.parts)
local s=sl(h,2) local saved=s.clock s.clock=nil s.timer.clock=nil o.clock=nil o.timer.clock=nil
sl(h,3).clock.left=4 ticker()
assert(g.fallback and o.source.alpha==1 and s.ruler.value==NS.Plan("regrowth").full)
assert(r.bloom.anchor==o.timerFill and w.source.alpha==0 and reveal(w.bar.value)>0 and reveal(o.bar.value)==0)
s.timer.clock=saved saved.left=5 ticker()
assert(r.bloom.anchor==o.fill and not g.fallback and o.source.alpha==0 and reveal(o.bar.value)>0 and s.ruler.value==0)
set("show_wild",false) w.clock.left=2 sl(h,3).clock.left=0 ticker()
assert(not sl(h,3).shown and reveal(w.bar.value)>0) noerr()'''

T['health bar stretch: scaled, reversed raid frames with hidden health']=RAID+'''
for i=1,20 do maxhp["raid"..i]=secret(2000+100*i) end raid(20)
for i=1,20 do local g=host(P(i)).glow assert(g.ready and g.clip.shown and reveal(g.parts[1].ruler.max)==2000+100*i) end
local b=P(4).healthBar local g=host(P(4)).glow b.w=180 b:SetScale(.75) b:SetReverseFill(true) ticker()
local r=g.parts[3] assert(r.bar.reverse and r.ruler.reverse and at(r.sizer,b.fill,"TOPRIGHT","TOPLEFT"))
assert(math.abs(span(r)-135*NS.Plan("wild").full/2400)<.00001)
maxhp.raid4=secret(6000) fire("GROUP_ROSTER_UPDATE") assert(reveal(r.ruler.max)==6000 and g.ready)
incombat=true b.w=240 ticker() assert(math.abs(span(r)-180*NS.Plan("wild").full/6000)<.00001) noerr()'''

T['healing tools: opt-in cures, two separate fixed bindings and spell changes']='''
learnall() known[2782]=true known[8946]=true units={player={hp=.6}} local b=btn("ERFPartySelfButton","player") boot()
local h=host(b) assert(not h.cures and not h.hit and not h.prediction and not h.star and not sl(h,1).bloom and #clicks(b)==4)
set("cleanse",true) local c=clicks(b)
assert(#c==6 and cast(c[5])=="spell:2782:player" and cast(c[6])=="spell:8946:player" and not rcast(c[6]))
local a=h.cures[2782].container assert(a.types.Curse and a.filter=="HARMFUL|RAID" and a.unit=="player" and h.cures[8946].container.types.Poison)
incombat=true known[2893]=true fire("SPELLS_CHANGED") assert(not set("cleanse",false) and cast(c[6])=="spell:8946:player")
incombat=false fire("PLAYER_REGEN_ENABLED") assert(cast(c[6])=="spell:2893:player" and not h.cures[8946].shown and h.cures[2893].shown)
set("click",false) assert(not c[5].shown and h.cures[2782].shown) set("cleanse",false) assert(not h.cures[2782].shown) noerr()'''

T['healing tools: hits fade and only other incoming healing fills the strip']='''
learnall() units={player={hp=.5}} local b=btn("ERFPartySelfButton","player") local bar=hbar(b) boot()
set("incoming",true) set("recentHits",true) local h=host(b) local p=h.prediction
assert(p.shown and reveal(p.value)==500 and reveal(p.max)==2000 and p.calc.unit=="player" and at(p,bar.fill,"TOPLEFT","TOPRIGHT"))
incombat=true fire("UNIT_COMBAT","player","WOUND","",secret(99)) now=now+1 ticker() assert(h.hit.alpha==.5)
fire("UNIT_COMBAT","player","HEAL","",secret(99)) now=now+2 ticker() assert(h.hit.alpha==0)
bar.reverse=true bar.orientation="VERTICAL" fire("UNIT_HEAL_PREDICTION","player") assert(p.reverse and p.orientation=="VERTICAL" and at(p,bar.fill,"TOPRIGHT","BOTTOMRIGHT"))
local saved=UnitGetDetailedHealPrediction UnitGetDetailedHealPrediction=function() error("restricted") end fire("UNIT_HEAL_PREDICTION","player") assert(not p.shown)
UnitGetDetailedHealPrediction=saved fire("UNIT_HEALTH","player") assert(p.shown)
incombat=false set("incoming",false) assert(not p.shown and KeepAliveDB.recentHits) noerr()'''

T['healing tools: personal aura cues are independent of all-caster filters']='''
learnall() known[18562]=true talents[104918]=1 spirit=700 units={player={hp=.6}} local b=btn("ERFPartySelfButton","player") boot()
set("anyCaster",true) set("ownHots",true) set("swiftCue",true) set("bloomCue",true) local h=host(b) local r=sl(h,1)
assert(r.container.filter=="HELPFUL" and r.mine.filter=="HELPFUL|PLAYER" and r.swift.ids[774] and sl(h,2).swift.ids[8936] and not sl(h,3).swift)
assert(r.bloom.button.DurationTextOpt.textFormatter:show(3):find("Border") and r.bloom.formatter:show(4)=="" and r.bloom.filter=="HELPFUL|PLAYER")
set("bloomCue",false) set("ownHots",false) assert(not r.mine.shown and not r.bloom.shown and r.swift.shown) noerr()'''

T['healing tools: independent priority marks, manual pins and guarded secure rows']=REAL+'''
local P=NS.Priority local id=UnitGUID
UnitGUID=function(u) return u=="target" and id("party2") or id(u) end
assert(#P.Panels()==0 and not P.Marked("party1"))
set("priorityMark",true) assert(P.Marked("party1") and #P.Panels()==0)
cmd("") local W=KeepAliveOptions press(W.rows["Pin current target"].control) P.PinTarget()
assert(#KeepAliveDB.pins==1 and P.Marked("party2") and KeepAliveDB.pins[1].name=="Magey Frost")
set("priority",true) local rows=P.Panels() local pin=rows[1]
assert(#rows==2 and pin.attr.unit=="party2" and rows[2].attr.unit=="party1" and pin.overlay.slots[1].w==34 and not rawget(pin.overlay.slots[1].button,"DurationTextOpt"))
assert(cast(clicks(pin)[1])=="spell:Rejuvenation:party2" and not pin.guard.shown)
set("priorityMark",false) set("autoTanks",false) assert(#P.Panels()==1 and not P.Marked("party1"))
incombat=true UnitGUID=function(u) return u=="party2" and "replaced" or id(u) end
fire("GROUP_ROSTER_UPDATE") assert(pin.guard.shown and not P.Marked("party2") and #P.Panels()==1)
P.Remove(1) assert(#KeepAliveDB.pins==1) incombat=false fire("PLAYER_REGEN_ENABLED")
assert(#P.Panels()==0 and not pin.home.shown) UnitGUID=id fire("GROUP_ROSTER_UPDATE") assert(#P.Panels()==1)
press(W.rows["Pin 1"].control) assert(#P.Panels()==0 and #KeepAliveDB.pins==0)
cmd("reset") assert(#KeepAliveDB.pins==0) noerr()'''

REVIEW_FIXTURE='''known[29166]=true
C_Spell.GetSpellPowerCost=function(id) return {{type=0,cost=id==774 and 200 or 450}} end
C_Spell.GetSpellCooldown=function() return {isEnabled=true,isActive=false} end
local function send(n,target,id,fail)
 fire("UNIT_SPELLCAST_SENT","player",target,n,id)
 fire(fail and "UNIT_SPELLCAST_FAILED" or "UNIT_SPELLCAST_SUCCEEDED","player",n,id)
end
mana=1
local f1=real({boss=true,during=function(i) if i==4 then send("before","Tanky",774) end end})
local f=real({boss=true,during=function(i)
 if i==23 or i==29 then send("R"..i,"Magey Frost",774) end
 if i==31 then send("G","Tanky",8936) end
 if i==34 then send("T","Magey Frost",5185,true) end
 if i==36 then units.party2.dead=true end
 if i==37 then mana=.2 end
end})
NS.ShowFight(f)
local page=KeepAliveHealing.fight
'''
T['fight review: costs, timing, death, practice, same boss, local save']=REAL+REVIEW_FIXTURE+'''
local R=page.review assert(page.mana.shown and page.deaths.shown)
press(page.mana) assert(R.mana.title.text:find("7.06") and R.mana.comparison.text:find("30.00"))
assert(R.mana.timing.text:find("10 s") and R.mana.early.text:find("100 mana") and R.mana.uses.text:find("Possible missed use"))
assert(R.mana.efficiency.text:find("Rejuvenation") and R.mana.efficiency.text:find("Regrowth"))
press(R.back) press(page.deaths) local d=R.deaths.death
assert(d.name=="Magey Frost" and d.who==3 and d.time==36 and R.deaths.play.shown)
local seen={} for _,r in ipairs(d.rows) do assert(r.age<=15) seen[r.kind]=r.target or true if r.key=="regrowth" then assert(r.target=="other") end end
assert(seen.hit and seen.attempt and seen.cast and seen.failed=="victim" and seen.refresh)
local rr=NS.Replay.Decode(f.replay) local window=NS.Replay.Window(rr,d)
assert(window.seconds==15 and rr.seconds==40 and window.players[3].died==15 and rr.players[3].died==36)
for _,h in ipairs(window.hits) do assert(h.t>=0 and h.t<=15) end
local code=f.replay press(R.deaths.play) assert(KeepAliveTrial.source.text:find("Full health"))
play(24) assert(KeepAliveTrial.card.shown and not KeepAliveTrial.card.shareReal.shown and not f.runs and code==f.replay)
assert(not rr.players[3].name:find("Magey")) local saved=NS.Count.CleanFight(f) assert(saved.review.deaths[1].who==3 and saved.review.mana.early==1)
assert(not NS.Count.CleanFight(f,true).review) noerr()'''

T['fight review: visibility, hidden costs, hidden targets and Innervate']=REAL+'''
C_Spell.GetSpellPowerCost=function(id) return {{type=0,cost=secret(400)}} end
local f=real({during=function(i)
 if i==10 then fire("UNIT_SPELLCAST_SENT","player",secret("Tanky"),"x",774) fire("UNIT_SPELLCAST_SUCCEEDED","player","x",774) end
 if i==14 then fire("UNIT_SPELLCAST_SUCCEEDED","player","y",29166) end
 if i==18 then units.party1.dead=true end
end})
local m=f.review.mana assert(m.uses==1 and m.missing.rejuv and NS.Review.Rates(m).partial and not NS.Review.Rates(m).average)
local d=f.review.deaths[1] local found
for _,e in ipairs(d.rows) do if e.key=="rejuv" then assert(not e.target) found=true end end assert(found)
NS.ShowFight(f) local p=KeepAliveHealing.fight press(p.mana) set("manaReview",false) assert(not p.review.shown and not p.mana.shown and p.deaths.shown)
set("deathReview",false) assert(not p.deaths.shown) units.party1.dead=nil fire("GROUP_ROSTER_UPDATE")
local other=real({during=function(i) if i==15 then units.party1.dead=true end end}) assert(not other.review and other.deaths==1 and other.replay)
assert(not NS.Review.Clean({mana="x",deaths={{name="|Hhack",time=0,rows={}}}})) noerr()'''

T['fight review: predicted expiry, busy timeline, multiple deaths and fallback']=REAL+'''
local f=real({during=function(i)
 if i==3 then fire("UNIT_SPELLCAST_SENT","player","Tanky","hot",774) fire("UNIT_SPELLCAST_SUCCEEDED","player","hot",774) end
 if i==21 then units.party1.dead=true end
 if i==27 then units.party2.dead=true end
end})
local seen for _,e in ipairs(f.review.deaths[1].rows) do if e.kind=="expired" and e.target=="victim" then seen=true end end assert(seen)
NS.ShowFight(f) local p=KeepAliveHealing.fight press(p.deaths)
local D=p.review.deaths assert(D.newer.shown and not D.older.shown) press(D.newer) assert(D.older.shown)
press(D.next) assert(D.index==2 and D.prev.shown and D.page==0) press(D.prev) assert(D.index==1)
f.replay=nil NS.ShowFight(f) press(p.deaths) assert(not D.play.shown) noerr()'''

T['healing tools: all switches in a 20 player raid, narrow cells, returning from edit mode']=RAID+'''
known[2893]=true known[2782]=true talents[104918]=1 spirit=700
for _,k in ipairs{"incoming","priority","priorityMark","cleanse","recentHits","ownHots","swiftCue","bloomCue"} do set(k,true) end
raid(20) roles.raid2="TANK" roles.raid4="TANK" roles.raid6="TANK" fire("GROUP_ROSTER_UPDATE") ticker()
local R=NS.Priority.Panels() local H=host(P(2)) assert(#R==2 and H.star.shown and not host(P(6)).star.shown)
set("raidSide","inside") local c=clicks(P(2)) assert(#c==6 and c[6].w==H.cures[2893].w and math.abs(c[6].points[1][4])+c[6].w<=KeepAliveDB.raidWidth)
incombat=true fire("UNIT_COMBAT","raid2","WOUND","",secret(700)) fire("UNIT_HEALTH","raid2") fire("UNIT_HEAL_PREDICTION","raid2") ticker()
assert(H.hit.alpha==1 and H.prediction.shown and R[1].overlay.hit.alpha==1) fire("GROUP_ROSTER_UPDATE") ticker()
incombat=false fire("PLAYER_REGEN_ENABLED") ticker() cmd("edit") assert(#NS.Priority.Panels()==0) cmd("edit") assert(#NS.Priority.Panels()==2)
set("raidShow","off") assert(#NS.Priority.Panels()==0 and not H.shown) noerr()'''

T['fight review: death after last tick, repeat roster event and note retention']=REAL+'''
local f=real({during=function(i)
 if i==37 then fire("UNIT_SPELLCAST_SENT","player","Tanky","hot",774) fire("UNIT_SPELLCAST_SUCCEEDED","player","hot",774) end
 if i==38 then fire("GROUP_ROSTER_UPDATE") end
 if i==40 then units.party1.dead=true end
end})
local d=f.review.deaths[1] assert(d.name=="Tanky" and d.time==40 and f.deaths==1)
local saw for _,row in ipairs(d.rows) do if row.kind=="cast" and row.target=="victim" then saw=true end end assert(saw)
local fights={} for i=1,61 do fights[i]={review={}} NS.Review.Trim(fights) end
assert(not fights[1].review and fights[2].review and fights[61].review) noerr()'''

if len(sys.argv)>2:
    T={name:body for name,body in T.items() if name in sys.argv[2:]}
    if len(T)!=len(sys.argv)-2: raise SystemExit("unknown or duplicate test name")
bad=0
for name,body in T.items():
    L=LuaRuntime(unpack_returned_tuples=True,register_eval=False)
    L.execute('python=nil'); 
    try:
        L.execute(mock.replace('setmetatable(_G,{__index',HELP+'\nsetmetatable(_G,{__index'))
        L.execute('rawset(_G,"NS",{})')
        for f,text in src:
            L.globals().SRC=text
            L.execute('assert(loadstring(SRC,"@%s"))("KeepAlive",NS)'%f)
        L.execute(body); print('ok  ',name)
    except Exception as e: bad+=1; print('FAIL',name,e)
print(len(T)-bad,'of',len(T),'passed'); sys.exit(bad>0)
