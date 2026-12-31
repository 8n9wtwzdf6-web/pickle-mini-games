local S=require("./src/Siege")
local function sim(s,n)
	for _=1,math.floor(n*30+.5) do S.step(s,1/30,true) end
end
local function game(opts)
	local s=S.new(opts)
	local a=S.claim(s,913453933,"RUBIT")
	local b=S.claim(s,913453934,"RUBIT")
	assert(a.team==-1 and b.team==1)
	sim(s,1.1)
	return s,a,b
end
local checks={}
local function test(name,func) checks[#checks+1]={name,func} end
test("tuning: coreHP 2100 with 6s hold, 20s breach, 5s reset, 7s respawn, 360s + 60s overtime preserved",function()
	local r=S.rules
	assert(r.coreHP==2100 and r.hold==6 and r.breach==20 and r.resetDelay==5 and r.respawn==7
		and r.duration==360 and r.overtime==60 and r.flagDelay==4 and r.coreX==61 and r.xMax==69 and r.zMax==37)
end)
test("six slots, role preference, alternate teams, reconnect claims",function()
	local s=S.new()
	for i=1,6 do
		local names={"LUMI","RUBIT","BASTION"}
		local a=S.claim(s,990000000+i,names[math.ceil(i/2)])
		assert(a and a.team==(i%2==1 and -1 or 1) and a.role==names[math.ceil(i/2)])
	end
	assert(not S.claim(s,990000007,"RUBIT"))
	S.release(s,990000001)
	assert(S.claim(s,990000007,"LUMI").team==-1)
end)
test("protected core rejects both normal and forced attack",function()
	local s,a=game();a.x,a.z=61,0;for _,q in ipairs(s.actors) do if q~=a then q.x,q.z=0,30 end end
	assert(not S.act(s,a,"A") and not S.act(s,a,"F") and s.cores[1]==S.rules.coreHP)
end)
test("enemy enters circle, contest pauses then resumes without double-count",function()
	local s,a,b=game({flagDelay=0});a.x,a.z=1,0
	sim(s,2);local p=s.flag.p
	b.x,b.z=-1,0;sim(s,1.5)
	assert(s.flag.contested and math.abs(p-s.flag.p)<1e-7)
	b.x=42;sim(s,4)
	assert(s.open==1 and math.abs(s.openUntil-s.t-20)<.04 and s.captures[-1]==1)
	assert(a.stats.hold>5.95 and a.stats.hold<6.05)
end)
test("changing controller resets the capture and decoys cannot score",function()
	local s,a,b=game({flagDelay=0})
	a.x,a.z=-1,0;sim(s,3);assert(s.flag.team==-1 and s.flag.p>=2.95)
	local old=a.x
	a.fx,a.fz=-1,0;assert(S.act(s,a,"E"));a.x=34
	sim(s,.1)
	assert(s.flag.team==0 and s.flag.p==0 and #s.decoys==1 and s.decoys[1].x<old)
	b.x,b.z=0,0;sim(s,1)
	assert(s.flag.team==1 and s.flag.p<1.06)
end)
test("capturing opens only opposing core, damage tracked, exact expiry closes",function()
	local s,a,b=game({flagDelay=0})
	a.x,a.z=0,0;sim(s,6.01)
	assert(s.open==1)
	a.x,b.x=42,-61
	assert(not S.act(s,a,"F") and not S.act(s,b,"F"))
	a.x,a.z=60,0
	assert(S.act(s,a,"F") and s.cores[1]==S.rules.coreHP-80 and a.stats.core==80)
	assert(not S.act(s,a,"A") and a.stats.hero==0)
	sim(s,20.04)
	assert(s.open==0 and not S.act(s,a,"F") and s.flag.ready>s.t)
end)
test("destroy core wins and ends gameplay; no overkill in damage stats",function()
	local s,a=game({flagDelay=0})
	a.x,a.z=0,0;sim(s,6.02);a.x=61;s.cores[1]=32
	assert(S.act(s,a,"F") and a.stats.core==32 and s.done and s.winner==-1 and s.reason=="core")
	assert(not S.input(s,a.user,1,0,true) and not S.act(s,a,"F"))
end)
test("unequal timeout gives win to higher core; tied timeout uses golden flag",function()
	local s=game({duration=2});s.cores[-1]=1200
	sim(s,1.1);assert(s.done and s.winner==1 and s.reason=="time")
	local t,a=game({duration=2,flagDelay=0});a.x,a.z=0,0
	sim(t,1);assert(t.ot and t.open==0 and not t.done)
	sim(t,6.05);assert(t.done and t.winner==-1 and t.reason=="overtime")
end)
test("stalemate overtime ends as draw",function()
	local s=game({duration=2,overtime=3});sim(s,4.1)
	assert(s.done and s.winner==0 and s.reason=="draw")
end)
test("separate hero damage, KO, numerical display event, 7-second respawn",function()
	local s,a,b=game();a.x,a.z=0,20;b.x,b.z=4,20;b.hp=55
	assert(S.act(s,a,"A"));assert(a.stats.hero==55 and b.hp==0 and a.stats.ko==1 and b.stats.dead==1 and a.stats.core==0)
	local p=S.snapshot(s,a.user)
	assert(p.me==a.id and p.events[#p.events].n==55 and p.events[#p.events].k=="hero")
	sim(s,6.95);assert(b.hp==0)
	sim(s,.10);assert(b.hp==b.max and b.x>45)
end)
test("3 roles: dash deals damage, displacement pushes, support heals",function()
	local s,a,b=game()
	a.x,a.z,b.x,b.z,a.fx,a.fz=-6,0,3,0,1,0
	assert(S.act(s,a,"Q") and b.hp==b.max-160)
	local shield=s.actors[2];shield.x,shield.z=-3,0;b.x=1
	assert(S.act(s,shield,"E") and b.x>7)
	local support=s.actors[3];support.x,support.z=a.x,a.z;a.hp=720
	assert(S.act(s,support,"E") and a.hp==875 and support.stats.heal==155)
end)
test("input rejects invalid values and does not trust speed; silence stops movement",function()
	local s,a=game()
	assert(not S.input(s,a.user,0/0,0,true))
	assert(not S.input(s,a.user,1,math.huge,true))
	assert(not S.input(s,a.user,1,0,true,"KO"))
	assert(not S.input(s,2828282,1,0,true))
	a.x,a.z=-40,0
	assert(S.input(s,a.user,999,999,false));sim(s,.2)
	assert((a.x+40)^2+a.z^2<16.0001)
	sim(s,.32);local x=a.x;sim(s,.12);assert(a.x==x)
end)
test("bot-filled full match runs without invalid states",function()
	local s=S.new()
	local a=S.claim(s,12345,"RUBIT")
	for i=1,12610 do
		S.input(s,a.user, i%240<100 and 1 or 0,0,true)
		S.step(s,1/30)
		for _,b in ipairs(s.actors) do
			assert(b.hp>=0 and b.hp<=b.max and math.abs(b.x)<=69 and math.abs(b.z)<=37)
		end
		if s.done then break end
	end
	assert(s.done and s.winner~=nil)
	assert(s.captures[-1]+s.captures[1]>0)
	print(("  full session at %.1fs, %d:%d captures, core %d:%d"):format(s.t,s.captures[-1],s.captures[1],s.cores[-1],s.cores[1]))
end)
test("pure-bot 3v3 (no human seat) lasts into sky4 instead of an 82s snowball",function()
	local s=S.new()
	assert(S.claim(s,77777,"RUBIT"))
	S.release(s,77777)
	assert(s.mode=="play" and s.users[77777]==nil)
	local LP=require("./src/LightingPhase")
	local lastPhase,phaseAt=nil,{}
	for _=1,math.floor(400*30) do
		S.step(s,1/30,false)
		local phase=LP.phaseFor(math.max(0,s.rules.duration-s.t),s.rules.duration,s.ot)
		if phase~=lastPhase then phaseAt[phase]=s.t;lastPhase=phase end
		if s.done then break end
	end
	assert(s.done and s.winner~=nil)
	assert(phaseAt.sky2 and phaseAt.sky3 and phaseAt.sky4,"all four lighting phases must play")
	assert(s.t>=300 and s.captures[-1]+s.captures[1]>=5)
	print(("  pure-bot 3v3 at %.1fs, %d:%d captures, core %d:%d, sky2 %.0fs / sky3 %.0fs / sky4 %.0fs"):format(
		s.t,s.captures[-1],s.captures[1],s.cores[-1],s.cores[1],phaseAt.sky2,phaseAt.sky3,phaseAt.sky4))
end)
local errors=0
for _,c in ipairs(checks) do
	local ok,why=pcall(c[2])
	if ok then print("PASS "..c[1]) else errors+=1;print("FAIL "..c[1]..": "..tostring(why)) end
end
assert(errors==0,errors.." failed out of "..#checks)
print(("PASS %d rules / regression cases"):format(#checks))
