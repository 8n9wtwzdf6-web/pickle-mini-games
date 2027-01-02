-- Server-side deterministic 3v3. Coordinates are Roblox X/Z.
local S = {}
S.rules = {
	duration = 360, hold = 6, breach = 20, flagDelay = 4, resetDelay = 5,
	overtime = 60, respawn = 7, coreHP = 2100, coreX = 61,
	flagR = 8.4, xMax = 69, zMax = 37, tick = 1/30,
}
-- v6 true-MOBA visual scale ("캐릭터 작게"): the 8.0-wide lanes, ~10.7-stud lane turrets, ~16.8-stud
-- citadel spires and the 17.5-stud north rim must dwarf the heroes. RUBIT's rigged mesh is 6.35 studs
-- tall at model scale 1 (so it gets 0.49), BASTION/LUMI are normalised to 10 studs (0.39 / 0.33).
-- Idle height = mesh height * scale * 0.95 -> RUBIT 2.96, BASTION 3.71, LUMI 3.14 studs.
-- scale is visual only: hp/speed/reach/cooldowns and every server rule below are unchanged.
S.roles = {
	RUBIT = {hp=1000, speed=20, attack=80, cooldown=.55, reach=11.5, scale=0.49},
	BASTION = {hp=1300, speed=16.5, attack=68, cooldown=.62, reach=10.5, scale=0.39},
	LUMI = {hp=950, speed=18, attack=76, cooldown=.57, reach=14, scale=0.33},
}
local roleOrder = {"RUBIT","BASTION","LUMI"}
local validCast = {Q=true,E=true,R=true,F=true}
local validAction = {A=true,Q=true,E=true,R=true,F=true}
local function finite(x)
	return type(x)=="number" and x==x and math.abs(x)<1e6
end
local function dxz(dx,dz)
	local length=math.sqrt(dx*dx+dz*dz)
	if length>1 then return dx/length,dz/length end
	return dx,dz
end
local function mag2(ax,az,bx,bz) return (ax-bx)^2+(az-bz)^2 end
local function alive(a) return a.hp>0 end
local function resetStats() return {hero=0,core=0,hold=0,heal=0,ko=0,dead=0} end
local function finish(s,winner,reason)
	s.done=true;s.winner=winner;s.reason=reason
	s.mode="finish";s.open=0;s.openUntil=0
end
local function event(s,kind,victim,x,z,n,team,src)
	s.eventId+=1
	table.insert(s.events,{i=s.eventId,k=kind,target=victim,x=x,z=z,n=n,team=team,t=s.t,src=src})
	if #s.events>40 then table.remove(s.events,1) end
end
local function spawn(s,a)
	a.x=s.rules.coreX*a.team*.86;a.z=14*(a.roleIndex-2)
	a.fx=-a.team;a.fz=0;a.hp=a.max;a.deadUntil=0;a.safe=s.t+1
	a.ultUntil=0;a.guardUntil=0;a.swingUntil=0;a.ix=0;a.iz=0;a.held=false;a.cast=nil
	a.inputAt=s.t;a.charge=0
	a.cd={A=s.t+.45+a.roleIndex*.06,Q=s.t+.4,E=s.t+.4,F=s.t+.4}
end
function S.new(overrides)
	local r=table.clone(S.rules)
	for k,v in pairs(overrides or {}) do if r[k]~=nil then r[k]=v end end
	local s={
		rules=r,t=0,left=r.duration,mode="lobby",actors={},users={},decoys={},
		flag={team=0,p=0,contested=false,ready=r.flagDelay},
		cores={[-1]=r.coreHP,[1]=r.coreHP},captures={[-1]=0,[1]=0},
		open=0,openUntil=0,ot=false,otUntil=0,done=false,eventId=0,events={},
	}
	for _,team in ipairs({-1,1}) do
		for i,role in ipairs(roleOrder) do
			local a={id=#s.actors+1,team=team,role=role,roleIndex=i,user=0,max=S.roles[role].hp,stats=resetStats()}
			spawn(s,a);table.insert(s.actors,a)
		end
	end
	return s
end
function S.claim(s,user,desired)
	if type(user)~="number" or user~=user or user<=0 or user>=9e15 or user%1~=0 or s.done then return nil end
	if s.users[user] then return s.users[user] end
	local count={[-1]=0,[1]=0}
	for _,a in ipairs(s.actors) do if a.user~=0 then count[a.team]+=1 end end
	local first=count[-1]<=count[1] and -1 or 1
	local picked=nil
	for _,team in ipairs({first,-first}) do
		for _,a in ipairs(s.actors) do
			if a.team==team and a.user==0 then
				picked=picked or a
				if a.role==desired then picked=a; break end
			end
		end
		if picked then break end
	end
	if picked then
		picked.user=user;picked.stats=resetStats();s.users[user]=picked
		s.mode="play"
		return picked
	end
	return nil
end
function S.release(s,user)
	local a=s.users[user]
	if not a then return end
	s.users[user]=nil;a.user=0;a.ix=0;a.iz=0;a.held=false;a.cast=nil
end
function S.input(s,user,x,z,held,key)
	local a=s.users[user]
	if not a or s.done or not finite(x) or not finite(z) or type(held)~="boolean" then return false end
	if key~=nil and (type(key)~="string" or not validCast[key]) then return false end
	a.ix,a.iz=dxz(math.clamp(x,-1,1),math.clamp(z,-1,1))
	a.held=held;a.inputAt=s.t
	if key then a.cast=key end
	return true
end
local function limit(s,a)
	a.x=math.clamp(a.x,-s.rules.xMax,s.rules.xMax)
	a.z=math.clamp(a.z,-s.rules.zMax,s.rules.zMax)
end
local function damage(s,a,b,n)
	if b.hp<=0 or a.team==b.team or (b.safe or 0)>s.t then return false end
	n=math.min(b.hp, (b.guardUntil or 0)>s.t and math.floor(n*.7) or n)
	b.hp-=n
	event(s,b.decoy and "pop" or "hero",b.id,b.x,b.z,n,a.team,a.id)
	if not b.decoy then
		a.stats.hero+=n;a.charge=math.min(100,a.charge+n*.15)
		b.charge=math.min(100,b.charge+n*.052)
		if b.hp<=0 then
			a.stats.ko+=1;b.stats.dead+=1;b.deadUntil=s.t+s.rules.respawn;b.cast=nil
		end
	end
	return true
end
local function enemy(s,a,range)
	local best=nil;local least=range^2
	for _,group in ipairs({s.actors,s.decoys}) do
		for _,b in ipairs(group) do
			if alive(b) and b.team~=a.team and (b.safe or 0)<=s.t then
				local d=mag2(a.x,a.z,b.x,b.z)
				if d<least then least=d;best=b end
			end
		end
	end
	return best
end
local function turn(a,x,z)
	local d=math.sqrt(x*x+z*z)
	if d>.005 then a.fx=x/d;a.fz=z/d end
end
local function coreDamage(s,a,n)
	local target=-a.team
	if s.ot or s.open~=target or s.t>=s.openUntil or s.cores[target]<=0 then return false end
	local x=target*s.rules.coreX
	if mag2(a.x,a.z,x,0)>14^2 then return false end
	turn(a,x-a.x,-a.z)
	n=math.min(n,s.cores[target])
	s.cores[target]-=n;a.stats.core+=n
	event(s,"core",0,x,0,n,a.team,a.id)
	if s.cores[target]<=0 then finish(s,a.team,"core") end
	return true
end
local function dashDamage(s,a,x,z)
	local vx,vz=a.x-x,a.z-z
	local len=vx*vx+vz*vz
	for _,b in ipairs(s.actors) do
		if b.team~=a.team and alive(b) then
			local q=len>0 and math.clamp(((b.x-x)*vx+(b.z-z)*vz)/len,0,1) or 0
			if mag2(x+vx*q,z+vz*q,b.x,b.z)<=35 then damage(s,a,b,a.role=="RUBIT" and 160 or 115) end
		end
	end
end
local function push(s,a,range,d,n)
	for _,b in ipairs(s.actors) do
		if alive(b) and b.team~=a.team and (b.safe or 0)<=s.t and mag2(a.x,a.z,b.x,b.z)<=range^2 then
			local dx,dz=b.x-a.x,b.z-a.z
			local len=math.sqrt(dx*dx+dz*dz)
			if len<.005 then dx,dz,len=a.fx,a.fz,1 end
			b.x+=dx*d/len;b.z+=dz*d/len;limit(s,b);damage(s,a,b,n)
		end
	end
end
local function heal(s,a,amount,r,guard)
	for _,b in ipairs(s.actors) do
		if alive(b) and b.team==a.team and mag2(a.x,a.z,b.x,b.z)<=r^2 then
			local n=math.min(amount,b.max-b.hp)
			b.hp+=n;a.stats.heal+=n
			if guard then b.guardUntil=s.t+3 end
			if n>0 then event(s,"heal",b.id,b.x,b.z,n,a.team,a.id) end
		end
	end
end
local function phantom(s,a)
	for i=#s.decoys,1,-1 do if s.decoys[i].owner==a.id then table.remove(s.decoys,i) end end
	s.eventId+=1
	table.insert(s.decoys,{id=10000+s.eventId,owner=a.id,team=a.team,role="RUBIT",x=a.x,z=a.z,
		fx=a.fx,fz=a.fz,hp=1,max=1,moveUntil=s.t+.85,untilTime=s.t+3.2,decoy=true})
end
function S.act(s,a,key)
	if not a or not alive(a) or s.done or s.mode~="play" or not validAction[key] then return false end
	local t=s.t
	local role=S.roles[a.role]
	if key=="R" then
		if a.charge<100 or a.ultUntil>t then return false end
		a.charge=0;a.ultUntil=t+6
		event(s,"ult",a.id,a.x,a.z,0,a.team,a.id)
		if a.role=="BASTION" then
			a.guardUntil=t+4;push(s,a,11,8.5,165)
		elseif a.role=="LUMI" then heal(s,a,270,18,true)
		else phantom(s,a) end
		return true
	end
	-- F and A share the same basic-attack cooldown; F won't redirect to a hero.
	local slot=key=="F" and "A" or key
	if t<a.cd[slot] then return false end
	if key=="A" or key=="F" then
		local b=key=="A" and enemy(s,a,role.reach) or nil
		if b then
			turn(a,b.x-a.x,b.z-a.z);damage(s,a,b,role.attack)
		elseif not coreDamage(s,a,role.attack) then
			return false
		end
		a.cd.A=t+role.cooldown;a.swingUntil=t+.17
	elseif key=="Q" then
		local x,z=a.x,a.z
		local d=a.role=="RUBIT" and 13 or 9.5
		a.x+=d*a.fx;a.z+=d*a.fz;limit(s,a);dashDamage(s,a,x,z)
		a.swingUntil=t+.20
		a.cd.Q=t+(a.ultUntil>t and a.role=="RUBIT" and 2.5 or 5.5)
		event(s,"dash",a.id,a.x,a.z,0,a.team,a.id)
	elseif key=="E" then
		if a.role=="RUBIT" then phantom(s,a);a.cd.E=t+8
		elseif a.role=="BASTION" then push(s,a,8.5,6.5,95);a.cd.E=t+7.5
		else heal(s,a,155,13,false);a.cd.E=t+8 end
		event(s,"skill",a.id,a.x,a.z,0,a.team,a.id)
	end
	return true
end
local function bot(s,a)
	local t=s.t
	local x,z=0,(a.roleIndex-2)*3.7
	if s.open~=0 then x=s.rules.coreX*s.open*(s.open==a.team and .85 or .90);z*=.87 end
	local prey=enemy(s,a,13)
	-- One bot pressures the central flag while partners choose nearby angles.
	if prey and a.roleIndex~=2 and not (s.open== -a.team and math.abs(a.x)>42) then
		x,z=prey.x,prey.z+(a.roleIndex==1 and -3 or 3)
	end
	local dx,dz=x-a.x,z-a.z
	if dx*dx+dz*dz>3.1^2 then a.ix,a.iz=dxz(dx,dz) else a.ix,a.iz=0,0 end
	a.held=prey~=nil or s.open==-a.team
	if t>=a.cd.E and (a.role=="LUMI" and a.hp<a.max*.72 or prey and mag2(a.x,a.z,prey.x,prey.z)<44) then a.cast="E"
	elseif a.charge>=100 and prey then a.cast="R"
	elseif a.roleIndex==1 and prey and t>=a.cd.Q and mag2(a.x,a.z,prey.x,prey.z)>50 and s.open==0 then a.cast="Q" end
end
local function flags(s,dt)
	local f=s.flag
	if s.open~=0 then
		if s.t<s.openUntil then return end
		s.open=0;s.openUntil=0
		f.ready=s.t+s.rules.resetDelay
	end
	if s.t<f.ready then return end
	local seen={[-1]=false,[1]=false}
	local area={}
	for _,a in ipairs(s.actors) do
		if alive(a) and (a.safe or 0)<=s.t and mag2(a.x,a.z,0,0)<=s.rules.flagR^2 then
			seen[a.team]=true;table.insert(area,a)
		end
	end
	f.contested=seen[-1] and seen[1]
	if f.contested then return end
	local team=seen[-1] and -1 or seen[1] and 1 or 0
	if team~=f.team then f.p=0;f.team=team end
	if team==0 then return end
	f.p+=dt
	for _,a in ipairs(area) do
		a.stats.hold+=dt;a.charge=math.min(100,a.charge+dt*3)
	end
	if f.p+1e-6<s.rules.hold then return end
	s.captures[team]+=1;event(s,"flag",0,0,0,0,team)
	if s.ot then finish(s,team,"overtime");return end
	s.open=-team;s.openUntil=s.t+s.rules.breach
	f.p=0;f.team=0;f.contested=false
end
function S.step(s,dt,disableBots)
	if s.mode~="play" or s.done or not finite(dt) or dt<=0 then return end
	dt=math.min(dt,.1)
	s.t+=dt
	s.left=math.max(0,s.rules.duration-s.t)
	if s.left<=1e-6 and not s.ot then
		local c=s.cores
		if c[-1]~=c[1] then finish(s,c[-1]>c[1] and -1 or 1,"time");return end
		s.ot=true;s.otUntil=s.t+s.rules.overtime;s.open=0;s.openUntil=0
		s.flag={team=0,p=0,contested=false,ready=s.t}
		event(s,"overtime",0,0,0,0,0)
	elseif s.ot and s.t>=s.otUntil then finish(s,0,"draw");return end
	for i=#s.decoys,1,-1 do
		local b=s.decoys[i]
		if not alive(b) or b.untilTime<=s.t then table.remove(s.decoys,i)
		elseif s.t<b.moveUntil then b.x+=b.fx*dt*22;b.z+=b.fz*dt*22;limit(s,b) end
	end
	for _,a in ipairs(s.actors) do
		if not alive(a) and s.t>=a.deadUntil then spawn(s,a) end
		if alive(a) then
			if a.user==0 and not disableBots then bot(s,a)
			elseif s.t-a.inputAt>.39 then a.ix=0;a.iz=0;a.held=false;a.cast=nil end
			if a.ix*a.ix+a.iz*a.iz>.0025 then
				turn(a,a.ix,a.iz)
				local d=dt*S.roles[a.role].speed*(a.ultUntil>s.t and a.role=="RUBIT" and 1.14 or 1)
				a.x+=a.ix*d;a.z+=a.iz*d;limit(s,a)
			end
			if a.cast then local k=a.cast;a.cast=nil;S.act(s,a,k) end
			if a.held then S.act(s,a,"A") end
			if s.done then return end
		end
	end
	flags(s,dt)
end
function S.snapshot(s,who)
	local actors,decoys={},{}
	for _,a in ipairs(s.actors) do
		actors[#actors+1]={id=a.id,team=a.team,role=a.role,bot=a.user==0,x=a.x,z=a.z,fx=a.fx,fz=a.fz,
			hp=a.hp,max=a.max,respawn=math.max(0,a.deadUntil-s.t),ult=a.ultUntil>s.t,
			safe=a.safe>s.t or a.guardUntil>s.t,swing=math.max(0,a.swingUntil-s.t),stats=table.clone(a.stats)}
	end
	for _,a in ipairs(s.decoys) do
		decoys[#decoys+1]={id=a.id,team=a.team,role=a.role,owner=a.owner,x=a.x,z=a.z,fx=a.fx,fz=a.fz,hp=a.hp,max=1,decoy=true}
	end
	local a=s.users[who]
	local events={}
	for _,e in ipairs(s.events) do if s.t-e.t<=1.25 then events[#events+1]=e end end
	return {mode=s.mode,t=s.t,left=s.ot and math.max(0,s.otUntil-s.t) or s.left,ot=s.ot,
		open=s.open,breach=math.max(0,s.openUntil-s.t),blue=s.cores[-1],amber=s.cores[1],
		blueTakes=s.captures[-1],amberTakes=s.captures[1],
		flag={team=s.flag.team,p=s.flag.p,ready=math.max(0,s.flag.ready-s.t),contested=s.flag.contested},
		actors=actors,decoys=decoys,events=events,me=a and a.id or 0,team=a and a.team or 0,
		charge=a and a.charge or 0,q=a and math.max(0,a.cd.Q-s.t) or 0,e=a and math.max(0,a.cd.E-s.t) or 0,
		winner=s.winner,reason=s.reason}
end
return S
