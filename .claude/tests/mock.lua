-- strict mock: unknown globals and unknown widget methods raise; secrets raise on use
local realtype=type
SECRET={}
local boom=function() error("operated on a secret value",2) end
local smt={__lt=boom,__le=boom,__add=boom,__sub=boom,__mul=boom,__div=boom,__concat=boom,__unm=boom,__index=boom,__call=boom,__tostring=boom}
function secret(v) local s=setmetatable({},smt) SECRET[s]=v==nil and "nil" or {v} return s end
function reveal(s) local b=SECRET[s] if b then return b[1] end return s end
function issecretvalue(v) return realtype(v)=="table" and SECRET[v]~=nil end
function type(v) if issecretvalue(v) then return realtype(reveal(v)) end return realtype(v) end
frames={} chat={} ticker=false known={} units={} inraid=false restricted=true incombat=false now=0
local M={}
local function obj(kind,parent,tmpl)
  local o={kind=kind,parent=parent,tmpl=tmpl,shown=true,alpha=1,level=parent and parent.level and parent.level+1 or 0,points={},scripts={},events={},children={}}
  if parent and parent.children then parent.children[#parent.children+1]=o end
  frames[#frames+1]=o
  return setmetatable(o,{__index=function(_,k) if M[k] then return M[k] end
     if k=="HealthBarContainer" then return nil end
     if k:match("^[A-Z]") then error("unknown method "..k,2) end end})
end
newobj=obj
function GetRealZoneText() return zone end zone="Molten Core" instance={"Molten Core","raid"} function GetInstanceInfo() return instance[1],instance[2] end
for _,n in ipairs{"EnableMouseWheel","SetTexCoord","SetReverse","SetDrawEdge","SetDrawBling","SetHideCountdownNumbers","RegisterForClicks","SetClampedToScreen","SetClipsChildren","RegisterForDrag","SetToplevel","SetJustifyH","SetTextScale","SetSpacing","SetTextColor","SetAutoFocus","SetMaxLetters","ClearFocus","SetFocus","HighlightText","SetCursorPosition","SetValueStep","SetObeyStepOnDrag","SetStatusBarTexture","EnableKeyboard","SetWordWrap"} do M[n]=function() end end
function M:SetAttribute(k,v) self.attr=self.attr or {} self.attr[k]=v end
function M:SetPassThroughButtons(...) self.pass=table.concat({...},",") end
function M:SetFormattedText(f,...) local a={...} for i,v in ipairs(a) do assert(type(v)=="number") a[i]=reveal(v) end self.text=f:format(unpack(a)) end
function M:SetStatusBarTexture(t) if desc_aura(self) and incombat then error("aura bar touched in combat") end self.styles=(self.styles or 0)+1 self.style=t end
function M:SetTextScale(x) self.textscale=x end
function M:GetStringWidth() assert(not issecretvalue(self.text)) return #self.text*6 end
function M:SetAtlas(a) assert(realtype(a)=="string") self.atlas=a end
function M:HookScript(n,f) local old=self.scripts[n] self.scripts[n]=function(...) if old then old(...) end f(...) end end
function M:SetFrameRef(l,f) self.refs=self.refs or {} self.refs[l]=f end
function M:SetParent(p) self.parent=p p.children[#p.children+1]=self self.level=p.level+1 end
function M:SetScale(x) self.scale=x end
function M:GetEffectiveScale() return (self.scale or 1)*(self.parent and self.parent:GetEffectiveScale() or 1) end
function M:GetWidth() local w=self.w if not w and self.all then w=self.all.w end return w or 100 end
function M:SetHeight(h) assert(realtype(h)=="number" and h>0) self.h=h end
function M:GetHeight() return self.h or 40 end
function M:SetOrientation(o) self.orientation=o end
function M:GetOrientation() return self.orientation or "HORIZONTAL" end
function M:SetReverseFill(b) self.reverse=b end
function M:GetReverseFill() return self.reverse or false end
function M:GetStatusBarTexture() assert(self.kind=="StatusBar") if not self.fill then self.fill=obj("Texture",self) end return self.fill end
function M:SetStatusBarColor(r,g,b,a) if incombat and desc_aura(self) then error("aura bar touched in combat") end self.barcolor={r,g,b,a or 1} end
function desc_aura(o) while o do if o.kind=="AuraButton" then return not o.open end o=o.parent end end
function M:GetChildren() return unpack(self.children) end
function M:GetObjectType() return self.kind end
function M:SetFrameStrata(strata) self.strata=strata end
function M:GetFrameStrata() return self.strata or "LOW" end
lockglow=false
function M:IsForbidden() return self.forbidden or false end
function M:IsProtected() return lockglow or isprotected(self) end
function M:GetTop() return self.top or 500 end
function M:GetLeft() return self.left or 10 end
function M:GetBottom() return self.bottom or 20 end
function M:SetMinMaxValues(a,b) self.min,self.max=a,b end
function M:SetValue(v) if self.kind=="Slider" then v=math.max(self.min,math.min(self.max,v)) local old=self.value self.value=v if old~=v and self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,v) end else self.value=v end end
function M:SetEnabled(b) self.enabled=b end
function M:SetDesaturated(b) self.grey=b end
function M:SetChecked(b) self.checked=b end
function M:GetChecked() return self.checked end
function M:SetupMenu(f) self.menu=f end
function M:GenerateMenu() self.radios={} local me=self self.menu(self,{CreateRadio=function(_,l,is,set) me.radios[#me.radios+1]={l=l,is=is,set=set} end}) end
function M:SetCooldownFromDurationObject(d) assert(d.duration) self.cdobj=d end
function M:SetTexture(t) self.image=t end
function M:SetColorTexture(r,g,b,a) self.tex={r,g,b,a} end
function M:SetCooldown(a,b) assert(realtype(a)=="number" and realtype(b)=="number") self.cd=a+b end
-- Like the client: aura buttons, everything inside them and frames made with the opt-in template carry an aspect;
-- other frames may not be anchored to them.
local function nolayout(o) while o do if o.kind=="AuraButton" or o.tmpl=="DisableUntrustedLayoutScriptsTemplate" then return true end o=o.parent end return false end
local function anchor(o,to) if realtype(to)=="table" and nolayout(to) and not nolayout(o) then error("Anchoring disallowed as dependent object would inherit forbidden aspects: UntrustedLayoutScriptExecution",3) end end
function M:SetAllPoints(o) anchor(self,o) self.all=o or self.parent end
function M:ClearAllPoints() self.all=nil self.points={} end
function M:SetPoint(...) anchor(self,(select(2,...))) self.points[#self.points+1]={...} end
function M:SetSize(w,h) self.w,self.h=w,h end
function M:SetWidth(w) assert(realtype(w)=="number" and w>0) self.w=w end
function M:SetFrameLevel(l) assert(realtype(l)=="number") self.level=l end
function M:GetFrameLevel() return self.level end
function M:EnableMouse(b) self.mouse=b end
function M:SetPropagateKeyboardInput(b) assert(not incombat) self.propagate=b end
function M:SetThumbTexture(t) assert(self.kind=="Slider") self.thumb=obj("Texture",self) end
function M:GetThumbTexture() return self.thumb end
function M:SetFontString(f) self.fs=f end
function M:SetGradient(o,a,b) assert(o=="HORIZONTAL" or o=="VERTICAL") self.gradient={a,b} end
function M:GetCenter() return 900,700 end
function M:SetHighlightTexture(t) end
function M:SetText(t) assert(t~=nil and (issecretvalue(t) or realtype(t)~="table") and realtype(t)~="boolean","text "..realtype(t)) self.text=t if rawget(self,"fs") then self.fs.text=t end end
function M:GetText() return self.text or "" end
function M:SetMovable(b) self.movable=b end
function M:StartMoving() assert(self.movable) assert(not (incombat and isprotected(self)),"moved in combat") self.moving=true end
function M:StopMovingOrSizing() self.moving=false end
function M:Show() self.shown=true end
function M:Hide() local was=self.shown self.shown=false if was and self.scripts.OnHide then self.scripts.OnHide(self) end end
function M:SetShown(b) self.shown=b end
function M:IsShown() return self.shown end
function M:IsVisible() local o=self while o do if not o.shown then return false end o=o.parent end return true end
function M:GetName() return self.name end
function M:GetAttribute(k) return self.attr and self.attr[k] end
function M:SetAlpha(a) assert(type(a)=="number","alpha "..realtype(a)) self.alpha=a end
function M:SetAlphaFromBoolean(b,t,f) assert(type(b)=="boolean") self.alpha=reveal(b) and t or f end
function M:SetVertexColor(r,g,b,a) self.color={reveal(r),reveal(g),reveal(b),a==nil and 1 or reveal(a)} end
function M:CreateTexture() return obj("Texture",self) end
function M:GetScale() return self.scale or 1 end
function M:CreateFontString() return obj("FontString",self) end
function M:SetScript(n,f) assert(self.kind~="AuraButton","script on aura button") self.scripts[n]=f end
function M:RegisterEvent(e) self.events[e]=true end
function M:RegisterUnitEvent(e,u) self.events[e]=u end
local function desc(o,p) while o do if o==p then return true end o=o.parent end end
for _,n in ipairs{"SetIcon","SetDurationCooldown","SetDurationText","SetDurationBar"} do M[n]=function(self,o,opt) assert(self.kind=="AuraButton" and (self.open or not incombat),"button touched outside creation") assert(desc(o,self)) self[n:sub(4)]=o self[n:sub(4).."Opt"]=opt
  if n=="SetDurationBar" then
    o.clock={left=0}
    function o.clock:EvaluateRemainingDuration(curve) return secret(curve:Evaluate(self.left)) end
  end
end end
function M:GetTimerDuration() assert(self.kind=="StatusBar") return self.clock end
function M:AddAuraSlot(key,filter,opt) assert(self.kind=="AuraContainer") assert(realtype(opt.candidateFilters.includeSpellIDs or opt.candidateFilters.includeDispelTypes)=="table")
  self.types=opt.candidateFilters.includeDispelTypes
  self.filter=filter self.ids=opt.candidateFilters.includeSpellIDs
  self.slots=self.slots or {} self.slots[key]={filter=filter,ids=self.ids}
  local b=obj("AuraButton",self) b.open=true opt.initializeFrame(b) b.open=false b.shown=false self.button=b return b end
function M:SetAuraSlotFilterString(k,f) assert(self.slots[k]) self.slots[k].filter=f self.filter=f end
function M:SetUnit(u) assert(realtype(u)=="string") self.unit=u end
function M:UpdateAllAuras() self.refreshes=(self.refreshes or 0)+1 end
-- protection: a secure button, everything above it and everything it is anchored to
function isprotected(o) if o.tmpl and o.tmpl:find("^Secure") then return true end
  for _,f in ipairs(frames) do if f.tmpl and f.tmpl:find("^Secure") then
    if desc(f,o) then return true end for _,p in ipairs(f.points) do if p[2]==o then return true end end end end return false end
for _,n in ipairs{"Show","Hide","SetShown","SetPoint","SetAllPoints","ClearAllPoints","SetSize","SetWidth","SetScale","SetParent","SetAttribute","SetFrameLevel","SetFrameStrata","RegisterForClicks","SetPassThroughButtons"} do
  local f=M[n] M[n]=function(self,...) if incombat and self.kind~="Texture" and isprotected(self) then error("blocked in combat: "..n,2) end return f(self,...) end end
function InCombatLockdown() return incombat end
C_StringUtil={CreateNumericRuleFormatter=function() return {SetBreakpoints=function(self,r) local last=-1 for _,x in ipairs(r) do assert(realtype(x.format)=="string" and x.threshold>last) last=x.threshold end self.rules=r end,
  show=function(self,v) local t for _,x in ipairs(self.rules) do if v>=x.threshold then t=x.format end end return t end} end}
talents={} bonus=0 spirit=0 maxhp={}
C_ClassTalents={GetActiveConfigID=function() return 7 end}
C_Traits={GetNodeInfo=function(c,n) assert(c==7) return {currentRank=talents[n] or 0} end}
function GetSpellBonusHealing() return incombat and secret(bonus) or bonus end
function UnitStat(u,i) assert(u=="player" and i==5) if incombat then return secret(1),secret(spirit) end return 1,spirit end
function UnitHealthMax(u) return maxhp[u] or 4000 end
UISpecialFrames={} tip={} GameTooltip={SetOwner=function() tip={} end,SetText=function(_,t) tip[1]=t end,AddLine=function(_,t) tip[#tip+1]=t end,Show=function() end,Hide=function() tip={} end} Settings={RegisterCanvasLayoutCategory=function(p,n) return {n} end,RegisterAddOnCategory=function(c) assert(c[1]=="KeepAlive") registered=true end}
registered=false shiftdown=false said={} shots=0 grouped=true
function IsShiftKeyDown() return shiftdown end
prefix=false function IsInGroup(category) if category then return false end return grouped or inraid end
function IsInGuild() return false end
function Screenshot() shots=shots+1 end
names={player="Leafy"} surnames={} function UnitName(u) return names[u] or u,surnames[u] end
sentmsgs={} sendresult=0 LE_PARTY_CATEGORY_INSTANCE=2 C_ChatInfo={RegisterAddonMessagePrefix=function(p) assert(#p<=16) prefix=p return true end,SendAddonMessage=function(p,m,c,t) assert(p==prefix and #m<=255 and not m:find("[|%c]")) assert((c=="WHISPER")==(t~=nil)) if type(sendresult)=="function" then local r=sendresult() if r~=0 then return r end elseif sendresult~=0 then return sendresult end sentmsgs[#sentmsgs+1]={m,c,t} return 0 end,InChatMessagingLockdown=function() return false end,SendChatMessage=function(m,c) assert(#m<=255 and not m:find("|")) said[#said+1]=c..":"..m end}
function ButtonFrameTemplate_HidePortrait() end
ColorPickerFrame={SetupColorPickerAndShow=function(self,i) self.info=i end,GetColorRGB=function() return .1,.2,.3 end}
function GetTime() return now end
function CreateFrame(kind,name,parent,tmpl) assert(not (incombat and tmpl and tmpl:find("^Secure")),"secure frame created in combat") local o=obj(kind,parent,tmpl) if tmpl=="ButtonFrameTemplate" then rawset(o,"TitleContainer",{TitleText=obj("FontString",o)}) rawset(o,"Inset",obj("Frame",o)) end o.name=name if name then rawset(_G,name,o) end if tmpl and tmpl:find("MouseUpDown") then o.scripts.OnMouseDown=function(s,b) snippet(s,"_onmousedown",b) end o.scripts.OnMouseUp=function(s,b) snippet(s,"_onmouseup",b) end end return o end
-- Blizzard's secure handlers: run a frame's snippet with the few things it may use, also in combat
local function handleof(f) local h={} for _,n in ipairs{"Show","Hide","ClearAllPoints","GetWidth","GetHeight"} do h[n]=function(_,...) return f[n](f,...) end end
  function h:GetFrameRef(l) local r=f.refs[l] assert(r and r.tmpl and r.tmpl:find("^Secure"),"frame ref must be explicitly protected") return handleof(r) end
  function h:GetMousePosition() local o=f.all==true and f or f.parent return (cursor[1]-(o.left or 10))/f:GetWidth(),(cursor[2]-(o.bottom or 20))/f:GetHeight() end
  function h:SetPoint(p,rel,x,y) assert(rel=="$cursor" and p=="BOTTOMLEFT") f.left,f.bottom=cursor[1]+x,cursor[2]+y f:SetPoint(p,UIParent,"BOTTOMLEFT",f.left,f.bottom) end
  return h end
function snippet(f,name,...) local code=f.attr and f.attr[name] if not code then return end assert(not code:find("function"))
  f.env=f.env or setmetatable({},{__index=function(_,k) if k~="held" and k~="dx" and k~="dy" then error("not in the secure environment: "..k) end end})
  local was=incombat incombat=false local run=assert(loadstring("local self,button,newstate=... "..code)) setfenv(run,f.env) run(handleof(f),...) incombat=was end
drivers={} function RegisterStateDriver(f,s,v) assert(not incombat and s=="shift" and v=="[mod:shift] down; up") drivers[f]=true rundrivers() end
function UnregisterStateDriver(f,s) assert(not incombat and s=="shift") drivers[f]=nil end
function rundrivers() for f in pairs(drivers) do local v=shiftdown and "down" or "up" if f.attr["state-shift"]~=v then f.attr["state-shift"]=v snippet(f,"_onstate-shift",nil,v) end end end
function RegisterUnitWatch(f) assert(not incombat and f.tmpl and f.attr.unit) f.watched=true end
UIParent=obj("Frame") UIParent:SetSize(1920,1080)
Minimap=obj("Frame",UIParent) Minimap.w,Minimap.h=140,140 cursor={0,0} function GetCursorPosition() return cursor[1],cursor[2] end
MenuUtil={CreateContextMenu=function(owner,f) menu={} local root={} for _,k in ipairs{"CreateTitle","CreateDivider"} do root[k]=function() end end function root:CreateButton(l,g) menu[l]=g end function root:CreateCheckbox(l,is,set) menu[l]=set menu[l.."?"]=is end f(owner,root) end} menu={}
DEFAULT_CHAT_FRAME={AddMessage=function(_,m) chat[#chat+1]=m end}
SlashCmdList={}
mana=1 manamax=6000 CurveConstants={ScaleTo100={to100=true}}
function UnitPowerPercent(u,kind,_,c) assert(u=="player" and kind==0 and c.to100) local v=mana*100 return incombat and secret(v) or v end
function UnitPower(u,kind) assert(u=="player" and kind==0) local v=mana*manamax return incombat and secret(v) or v end
function UnitPowerMax(u,kind) assert(u=="player" and kind==0) return incombat and secret(manamax) or manamax end
local lua=os function time(t) if t then return lua.time(t) end return (daytime or lua.time()) end function date(f,t) return lua.date(f,t) end
Enum={DamageMeterType={HealingDone=2,DamageTaken=7},PowerType={Mana=0},StatusBarInterpolation={Immediate=0,ExponentialEaseOut=1},LuaCurveType={Linear=0,Step=1},StatusBarTimerDirection={ElapsedTime=0,RemainingTime=1}}
local function col(r,g,b,a,sec) local w=sec and secret or function(x) return x end
  return {r=r,g=g,b=b,a=a,GetRGBA=function() return w(r),w(g),w(b),w(a) end} end
function CreateColor(r,g,b,a) return col(r,g,b,a) end
local function curve() local c={p={}}
  function c:ClearPoints() self.p={} end function c:SetType(t) assert(t==1) end
  function c:AddPoint(x,y) assert(realtype(x)=="number") local last=self.p[#self.p] assert(not last or last[1]<x,"points out of order") self.p[#self.p+1]={x,y} end
  function c:Evaluate(x) local y=self.p[1][2] for _,q in ipairs(self.p) do if x>=q[1] then y=q[2] end end return y end
  return c end
C_CurveUtil={CreateCurve=curve,CreateColorCurve=curve}
function CreateUnitHealPredictionCalculator()
  return {GetIncomingHeals=function(self) return secret(900), secret(400), secret(500) end,
    GetMaximumHealth=function() return secret(2000) end}
end
function UnitGetDetailedHealPrediction(unit,source,calc) assert(source=="player") calc.unit=unit end
C_Spell={GetSpellName=function(id) return ({[2782]="Remove Curse",[2893]="Abolish Poison",[8946]="Cure Poison",[774]="Rejuvenation",[8936]="Regrowth",[408120]="Wild Growth",[740]="Tranquility",[5185]="Healing Touch",[18562]="Swiftmend",[29166]="Innervate",[99001]="Bloom",[99002]="Swiftmend"})[id] end,GetSpellCooldownDuration=function(id,g) assert(g==true) return {duration=id} end,GetSpellTexture=function() return 136081 end}
C_SpellBook={IsSpellKnown=function(id) return known[id]==true end}
C_AddOns={IsAddOnLoaded=function() return true end,LoadAddOn=function() end,GetAddOnMetadata=function() return "t" end}
later={} function runlater() local l=later later={} for _,f in ipairs(l) do f() end end
C_Timer={After=function(_,f) later[#later+1]=f end,NewTicker=function(_,f) ticker=f return {} end}
taken={} function UnitIsPlayer() return true end daytime=false meter={} meterinfo={} guid=0 function UnitGUID(u) return "G-"..u end
C_DamageMeter={GetCombatSessionFromID=function(id,kind) if kind==7 then local l={} for _,s in ipairs(taken[id] or {}) do l[#l+1]={name=s[1],totalAmount=s[2],sourceGUID=s[3],classFilename=s[4],isLocalPlayer=s[5]} end return {combatSources=l} end assert(kind==2) local i=meterinfo[id] or {} return {totalAmount=i.all or 0,combatSources={}} end,
 GetAvailableCombatSessions=function() local r={} for id in pairs(meter) do local i=meterinfo[id] or {} r[#r+1]={sessionID=id,name=i.name or "x",durationSeconds=i.seconds} end table.sort(r,function(a,b) return a.sessionID<b.sessionID end) return r end,
 GetCombatSessionSourceFromID=function(id,kind,g) assert(kind==2 and g=="G-player") local l={} for sid,n in pairs(meter[id]) do l[#l+1]={spellID=sid,totalAmount=incombat and secret(n) or n} end return {combatSpells=l} end}
C_Secrets={ShouldAurasBeSecret=function() return restricted end}
playerclass="DRUID"
classes={} roles={} function UnitClass(u) local c=classes[u] or playerclass if issecretvalue(c) then return c,c end return c:sub(1,1)..c:sub(2):lower(),c end
function UnitGroupRolesAssigned(u) return roles[u] or "NONE" end function GetMicroIconForRole(r) assert(r~="NONE") return "role-"..r end function GetClassAtlas(c) return "classicon-"..c:lower() end
C_ClassColor={GetClassColor=function(c) if c=="MAGE" then return {r=.25,g=.78,b=.92} end return {r=1,g=.49,b=.04} end}
function UnitExists(u) return units[u]~=nil end
function UnitIsFeignDeath(u) return units[u].feign==true end
function UnitIsConnected(u) return units[u].online~=false end
function UnitIsDeadOrGhost(u) return units[u].dead==true end
function UnitInRange(u) return secret(units[u].range~=false),secret(true) end
function UnitHealthPercent(u,_,c) if c.to100 then return secret(units[u].hp*100) end local y=c:Evaluate(units[u].hp)
  if realtype(y)=="table" then return col(y.r,y.g,y.b,y.a,true) end return secret(y) end
function IsInRaid() return inraid end
subgroups={} raidme=1 function GetNumGroupMembers() local n=0 for u in pairs(units) do if u:find("^raid") then n=n+1 end end if n==0 then for u in pairs(units) do if u:find("^party") then n=n+1 end end n=n+1 end return n end
function GetRaidRosterInfo(i) return "n"..i,0,subgroups[i] or math.ceil(i/5) end function UnitInRaid(u) assert(u=="player") if not inraid or not raidme then return nil end return incombat and secret(raidme) or raidme end
function strtrim(s) return (s:gsub("^%s+",""):gsub("%s+$","")) end
local allow={KeepAliveDB=1,KeepAliveOptions=1,KeepAliveTrial=1,KeepAliveMinimapButton=1,GetMinimapShape=1,KeepAlive_OnAddonCompartmentClick=1,SRC=1,NS=1,ERFPartySelfButton=1,PartyFrame=1,SLASH_KEEPALIVE1=1,SLASH_KEEPALIVE2=1}
for i=1,40 do allow["KeepAliveRaidPanel"..i]=1 allow["CompactRaidFrame"..i]=1 for k=1,5 do allow["CompactRaidGroup"..i.."Member"..k]=1 end end for i=1,5 do allow["KeepAlivePanel"..i]=1 allow["ERFPartyHeaderUnitButton"..i]=1 allow["CompactPartyFrameMember"..i]=1 end
setmetatable(_G,{__index=function(_,k) if not allow[k] then error("unknown global "..tostring(k),2) end end,
 __newindex=function(t,k,v) if not allow[k] then error("leaked global "..tostring(k),2) end rawset(t,k,v) end})
