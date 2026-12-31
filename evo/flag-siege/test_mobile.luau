-- Local regression checks for the Alpha 0.5 mobile/security audit (run: lune run test_mobile).
-- Uses mocked Roblox services and the serialized scripts inside EVO_Alpha_0.5_FlagSiege.rbxl.
local R=require("@lune/roblox")
local luau=require("@lune/luau")
local fs=require("@lune/fs")
local task=require("@lune/task")
local Actual=require("./src/Siege")
local file=R.deserializePlace(fs.readFile("EVO_Alpha_0.5_FlagSiege.rbxl"))
local serverSource=file:GetService("ServerScriptService").SiegeServer.Source
local clientSource=file:GetService("StarterPlayer").StarterPlayerScripts.SiegeClient.Source
local results={}
local function check(cond,name) results[#results+1]={ok=not not cond,name=name};return cond end
local function signal()
	local q={}
	function q:Connect(f) table.insert(q,f) end
	function q:fire(...) for _,f in ipairs(q) do f(...) end end
	return q
end

--============================================================ server harness
local function newServer()
	local now=0
	local players={}
	local list={}
	local hb=signal()
	local input={OnServerEvent=signal()}
	local lastBy={}
	local state={FireClient=function(_,plr,p) lastBy[plr]=p end}
	local pipe={Input=input,State=state,WaitForChild=function(self,k) return self[k] end}
	local rs={WaitForChild=function(_,n) if n=="SiegeWire" then return pipe end;return n end}
	local Players={CharacterAutoLoads=true,PlayerRemoving=signal(),GetPlayers=function() return list end}
	local services={Players=Players,ReplicatedStorage=rs,RunService={Heartbeat=hb}}
	local env={workspace={},game={GetService=function(_,k) return assert(services[k],k) end},os={clock=function() return now end},
		require=function(k) assert(k=="Siege");return Actual end}
	luau.load(serverSource,{environment=env,injectGlobals=true})()
	local h={now=now,input=input,state=state,hb=hb,players=Players,lastBy=lastBy,list=list,
		getNow=function() return now end}
	function h:addPlayer(id)
		local p={UserId=id};list[#list+1]=p;players[id]=p;return p
	end
	function h:fire(...) input.OnServerEvent:fire(...) end
	function h:advance(dt) now+=dt;hb:fire(dt) end
	function h:skip(dt) now+=dt end
	return h
end

do
	local ok,err=pcall(function()
		-- NaN / Inf / type junk and unknown actions never corrupt state
		local h=newServer()
		local P1=h:addPlayer(101)
		h:fire(P1,"hello")
		check(h.lastBy[P1] and h.lastBy[P1].mode=="lobby" and h.lastBy[P1].epoch==1,"server: hello returns lobby snapshot epoch 1")
		h:fire(P1,"join","RUBIT")
		local s1=h.lastBy[P1]
		check(s1.mode=="play" and s1.me>0,"server: join claims a seat")
		local before=h.lastBy[P1]
		for _,bad in ipairs({{0/0,0,true},{1,math.huge,true},{math.huge,0,true},{"x",0,true},{0,"z",true},{0,0,"yes"},{0,0,true,"BADKEY"}}) do
			h:fire(P1,"move",bad[1],bad[2],bad[3],bad[4])
		end
		h:fire(P1,"dropTable",{1,2})       -- unknown action
		h:fire(P1,42)                      -- non-string action
		h:fire(P1,"join","GODMODE")        -- unknown role
		h:fire(P1,"join",("X"):rep(500))   -- oversized role
		h:fire(P1,"join",{})               -- non-string role
		h:advance(.1)
		local p=h.lastBy[P1]
		check(p.mode=="play" and p.me==s1.me,"server: invalid move/join/action payloads rejected")
		local row=p.actors[p.me]
		check(row.x==row.x and math.abs(row.x)<1e6 and row.z==row.z,"server: state finite after NaN/Inf spam")
		-- no movement happened from any of the rejected inputs
		local ok2=true
		for _,b in ipairs(p.actors) do if b.id==p.me and (math.abs(b.x-row.x)>1 or math.abs(b.z-row.z)>1) then ok2=false end end
		check(ok2,"server: rejected inputs did not move actor")

		-- rate limit: max 32 events per second per player, then window reopens
		for i=1,20 do h:fire(P1,"move",1,0,false) end      -- 20 accepted (x=1)
		for i=1,60 do h:fire(P1,"move",-1,0,false) end     -- beyond RATE -> dropped
		h:fire(P1,"move",-1,0,false)
		h:advance(.001)
		-- read internal input via a fresh snapshot after one tick
		local modelLeft=h.lastBy[P1].left
		check(modelLeft~=nil,"server: snapshot still healthy under spam")
		-- use a fresh server to observe the direction precisely
		local h2=newServer()
		local Q1=h2:addPlayer(201)
		h2:fire(Q1,"join","RUBIT")
		local startX=h2.lastBy[Q1].actors[h2.lastBy[Q1].me].x
		for i=1,31 do h2:fire(Q1,"move",1,0,false) end -- join already used 1 slot: 31 moves fill the 32/s budget
		h2:fire(Q1,"move",-1,0,false) -- over budget: dropped
		h2:advance(.05);h2:advance(.05);h2:advance(.05)
		check(h2.lastBy[Q1].actors[h2.lastBy[Q1].me].x>startX+1,"server: rate limit caps a second at 32 events and keeps the accepted +x input")
		h2:skip(1.05)
		h2:fire(Q1,"move",-1,0,false) -- new window accepted
		local before=h2.lastBy[Q1].actors[h2.lastBy[Q1].me].x
		for _=1,6 do h2:advance(.05) end
		check(h2.lastBy[Q1].actors[h2.lastBy[Q1].me].x<before-1,"server: rate-limit window reopens next second and accepts new input")

		-- disconnect: seat is released back to bot control, last human leaving resets the match
		local h3=newServer()
		local A=h3:addPlayer(301);local B=h3:addPlayer(302)
		h3:fire(A,"join","RUBIT");h3:skip(.7);h3:fire(B,"join","LUMI")
		local meA=h3.lastBy[A].me
		h3.players.PlayerRemoving:fire(A)
		h3:advance(.05);h3:advance(.05)
		local pB=h3.lastBy[B]
		local seat
		for _,row in ipairs(pB.actors) do if row.id==meA then seat=row end end
		check(seat~=nil and seat.bot==true,"server: leaving player's seat becomes bot-controlled")
		check(pB.mode=="play" and h3.lastBy[B].epoch==1,"server: match continues for remaining players")
		h3.players.PlayerRemoving:fire(B)
		local C=h3:addPlayer(303)
		h3:fire(C,"hello")
		local pC=h3.lastBy[C]
		check(pC.epoch==2 and pC.mode=="lobby" and pC.t==0,"server: last human leaving resets state and bumps epoch")
		-- sim accumulator was reset: a new match does not inherit catch-up time
		h3:skip(.7);h3:fire(C,"join","RUBIT")
		for _=1,10 do h3:advance(.05) end
		local left=h3.lastBy[C].left
		check(left and 360-left<=.6,"server: fresh match after reset starts without sim catch-up burst (left "..tostring(left)..")")
	end)
	if not ok then check(false,"server regression block errored: "..tostring(err)) end
end

do
	-- rematch: requester keeps requested role, epoch bumps, and a finished match restarts cleanly
	local ok,err=pcall(function()
		local h=newServer()
		local P1=h:addPlayer(401)
		h:fire(P1,"join","BASTION")
		local guard=0
		while h.lastBy[P1].mode~="finish" and guard<40000 do h:advance(.05);guard+=1 end
		check(h.lastBy[P1].mode=="finish","server: bot-filled match reaches finish for rematch test")
		local oldEpoch=h.lastBy[P1].epoch
		h:skip(.7)
		h:fire(P1,"join","LUMI")
		local p=h.lastBy[P1]
		check(p.mode=="play" and p.epoch==oldEpoch+1,"server: rematch starts new epoch")
		check(p.actors[p.me].role=="LUMI","server: rematch grants requested role")
		check(p.t<.01 and p.left==360,"server: rematch starts at t=0 with full 6 minutes")
	end)
	if not ok then check(false,"rematch block errored: "..tostring(err)) end
end

--============================================================ client harness
local function newClient(opts)
	opts=opts or {}
	local all={}
	local sent={}
	local function create(class)
		local q={Name=class,ClassName=class,InputBegan=signal(),InputEnded=signal(),Abs=true,
			Activated=signal(),AbsolutePosition=R.Vector2.new(8,410),AbsoluteSize=R.Vector2.new(120,120)}
		function q:Destroy() self.dead=true;self.Parent=nil end
		function q:GetChildren()
			local out={}
			for _,v in ipairs(all) do if not v.dead and v.Parent==self then out[#out+1]=v end end
			return out
		end
		function q:IsA(k) return self.ClassName==k or k=="BasePart" and self.ClassName=="Part" end
		function q:FindFirstChildOfClass(k)
			for _,v in ipairs(self:GetChildren()) do if v:IsA(k) then return v end end
		end
		function q:PivotTo(c) self.cf=c end
		function q:ScaleTo(s) self.scale=s end
		table.insert(all,q);return q
	end
	local function byName(name)
		for _,o in ipairs(all) do if not o.dead and o.Name==name then return o end end
	end
	local input={OnServerEvent=signal()}
	local state={OnClientEvent=signal()}
	local peer={UserId=0}
	function peer:WaitForChild(n) assert(n=="PlayerGui");return {} end
	local players={LocalPlayer=peer,GetPlayers=function() return {peer} end}
	local proxy=table.clone(Actual)
	local model
	proxy.new=function() model=Actual.new({flagDelay=0});return model end
	function input:FireServer(...) sent[#sent+1]={...};input.OnServerEvent:fire(peer,...) end
	local wire={Input=input,State=state,WaitForChild=function(self,k) return self[k] end}
	local rs={WaitForChild=function(_,n) if n=="SiegeWire" then return wire end;return n end}
	local run={Heartbeat=signal(),RenderStepped=signal()}
	local uis={TouchEnabled=opts.touch~=false,KeyboardEnabled=opts.keyboard==true,InputBegan=signal(),InputEnded=signal(),
		InputChanged=signal(),WindowFocusReleased=signal(),LastInputTypeChanged=signal()}
	function uis:IsKeyDown(k) return false end
	local stage={ShieldBlue=create("Part"),ShieldAmber=create("Part"),Beacon={Standard=create("Part")}}
	function stage:WaitForChild(n) return self[n] end
	function stage.Beacon:WaitForChild(n) return self[n] end
	local camera={}
	local workspace={CurrentCamera=camera,SiegeStage=stage,WaitForChild=function(self,n) return self[n] end}
	local services={Players=players,ReplicatedStorage=rs,RunService=run,UserInputService=uis,
		TweenService={Create=function() return {Play=function() end} end},Debris={AddItem=function() end}}
	local env={
		workspace=workspace,
		game={GetService=function(_,k) return assert(services[k],k) end},
		os={clock=function() return 0 end},
		Instance={new=create},
		TweenInfo={new=function() return {} end},
		require=function(k)
			if k=="Siege" then return Actual end
			if k=="Arena" then return require("./src/Arena") end
			if k=="RubitVisual" then return {start=function() return {status="fallback"} end,install=function() return nil end} end
			if k=="RubitMeshData" then return {} end
			error(k)
		end,
	}
	for _,k in ipairs({"CFrame","Vector3","Vector2","Color3","Enum","UDim","UDim2"}) do env[k]=R[k] end
	luau.load(clientSource,{environment=env,injectGlobals=true})()
	local h={all=all,sent=sent,input=input,state=state,uis=uis,camera=camera,byName=byName,create=create}
	function h:fire(p) state.OnClientEvent:fire(p) end
	function h:tick(n)
		for _=1,n do run.RenderStepped:fire(.05) end
	end
	function h:lastSent()
		for i=#sent,1,-1 do
			if sent[i][1]=="move" then return sent[i] end
		end
	end
	return h
end
local function row(over)
	local a={id=1,team=-1,role="RUBIT",bot=false,x=0,z=0,fx=1,fz=0,hp=1000,max=1000,respawn=0,ult=false,safe=false,swing=0,stats={hero=0,core=0,hold=0,heal=0,ko=0,dead=0}}
	for k,v in pairs(over or {}) do a[k]=v end
	return a
end
local function snap(over)
	local p={epoch=1,mode="play",t=10,left=350,ot=false,open=0,breach=0,blue=2100,amber=2100,blueTakes=0,amberTakes=0,
		flag={team=0,p=0,ready=0,contested=false},actors={},decoys={},events={},me=1,team=-1,charge=0,q=0,e=0}
	for k,v in pairs(over or {}) do p[k]=v end
	return p
end
local function touch(x,y) return {UserInputType=R.Enum.UserInputType.Touch,Position=R.Vector3.new(x,y,0)} end

-- touch detection & hybrid device switching
do
	local ok,err=pcall(function()
		local phone=newClient({touch=true,keyboard=false})
		local rules
		for _,o in ipairs(phone.all) do if type(o.Text)=="string" and o.Text:find("WASD") then rules=o end end
		local pad=phone.byName("Frame")
		pad=nil
		for _,o in ipairs(phone.all) do if o.ClassName=="Frame" and o.Position and o.Position.X.Scale>.015 and o.Position.X.Scale<.017 then pad=o end end
		check(pad~=nil and pad.Visible==true,"phone: touch pad visible on touch-only device")
		check(rules~=nil and rules.Visible==false,"phone: keyboard help text hidden on touch device")
		local hybrid=newClient({touch=true,keyboard=true})
		local hpad
		for _,o in ipairs(hybrid.all) do if o.ClassName=="Frame" and o.Position and o.Position.X.Scale>.015 and o.Position.X.Scale<.017 then hpad=o end end
		local hrules
		for _,o in ipairs(hybrid.all) do if type(o.Text)=="string" and o.Text:find("WASD") then hrules=o end end
		check(hpad.Visible==false and hrules.Visible==true,"hybrid: keyboard-capable touch laptop starts in PC layout")
		hybrid.uis.LastInputTypeChanged:fire(R.Enum.UserInputType.Touch)
		check(hpad.Visible==true and hrules.Visible==false and hybrid.byName("ActionA").Visible==true,"hybrid: last input Touch switches to touch controls")
		hybrid.uis.LastInputTypeChanged:fire(R.Enum.UserInputType.Keyboard)
		check(hpad.Visible==false and hrules.Visible==true,"hybrid: keyboard input switches back to PC layout")
	end)
	if not ok then check(false,"touch-mode block errored: "..tostring(err)) end
end

-- multi-touch isolation, deadzone, button pressed feedback
do
	local ok,err=pcall(function()
		local c=newClient({touch=true,keyboard=false})
		c:fire(snap({actors={row()}}))
		c:tick(1)
		local pad
		for _,o in ipairs(c.all) do if o.ClassName=="Frame" and o.Position and o.Position.X.Scale>.015 and o.Position.X.Scale<.017 then pad=o end end
		check(pad.Active==true,"touch: pad has Active=true so InputBegan receives the first touch")
		local actionA=c.byName("ActionA");local actionQ=c.byName("ActionQ")
		-- deadzone: tiny offset inside the pad centre does not move
		local f0=touch(69,471)
		pad.InputBegan:fire(f0);c:tick(4)
		local m=c:lastSent()
		check(m and math.abs(m[2])<1e-6 and math.abs(m[3])<1e-6,"touch: stick deadzone suppresses centre jitter")
		c.uis.InputEnded:fire(f0)
		-- left thumb moves, right thumb attacks; fingers must not interfere
		local f1=touch(126,470) -- 58px right of centre -> full speed +x
		pad.InputBegan:fire(f1)
		local f2=touch(780,340)
		actionA.InputBegan:fire(f2)
		check(actionA.BackgroundColor3==R.Color3.fromHex("8E55D6"),"touch: attack button shows pressed colour while held")
		c:tick(3)
		m=c:lastSent()
		check(m and m[2]>.9 and m[4]==true,"touch: stick + attack both reported while two fingers held")
		-- second finger drag must not steer the stick
		f2.Position=R.Vector3.new(20,100,0)
		c.uis.InputChanged:fire(f2);c:tick(3)
		m=c:lastSent()
		check(m and m[2]>.9 and m[4]==true,"touch: dragging the attack thumb does not steal or reset the stick")
		-- release attack finger: attack stops, stick keeps steering
		actionA.InputEnded:fire(f2);c.uis.InputEnded:fire(f2);c:tick(3)
		m=c:lastSent()
		check(m and m[2]>.9 and m[4]==false,"touch: releasing attack finger stops attack but keeps stick input")
		check(actionA.BackgroundColor3==R.Color3.fromHex("5B2F86"),"touch: attack button releases pressed colour (purple base)")
		-- left thumb drags left: direction flips
		f1.Position=R.Vector3.new(10,470,0)
		c.uis.InputChanged:fire(f1);c:tick(3)
		m=c:lastSent()
		check(m and m[2]<-.9,"touch: left thumb continues to steer after right-thumb interaction")
		c.uis.InputEnded:fire(f1);c:tick(1)
		m=c:lastSent()
		check(m and math.abs(m[2])<1e-6 and math.abs(m[3])<1e-6 and m[4]==false,"touch: lifting stick finger sends stop")
		-- skill button cooldown/disabled visuals
		actionQ.InputBegan:fire(touch(700,290))
		check(actionQ.BackgroundColor3==R.Color3.fromHex("1FA3B8"),"touch: skill button shows pressed colour")
		actionQ.InputEnded:fire(touch(700,290))
		c:fire(snap({actors={row()},q=3.2,charge=40}))
		check(actionQ.Text=="대시\n4" and actionQ.BackgroundColor3==R.Color3.fromHex("16303F"),"touch: cooldown button shows remaining seconds and disabled colour")
		c:fire(snap({actors={row()},charge=100}))
		local actionR=c.byName("ActionR")
		check(actionR.Text=="각성 가능" and actionR.BackgroundColor3==R.Color3.fromHex("8A5A16"),"touch: awakened gauge button uses ready colour")
	end)
	if not ok then check(false,"multi-touch block errored: "..tostring(err)) end
end

-- stuck input cleanup on match end / death / focus loss
do
	local ok,err=pcall(function()
		local c=newClient({touch=true,keyboard=false})
		c:fire(snap({actors={row()}}));c:tick(1)
		local pad
		for _,o in ipairs(c.all) do if o.ClassName=="Frame" and o.Position and o.Position.X.Scale>.015 and o.Position.X.Scale<.017 then pad=o end end
		local actionA=c.byName("ActionA")
		local f1=touch(126,470)
		pad.InputBegan:fire(f1)
		local f2=touch(780,340);actionA.InputBegan:fire(f2)
		c:tick(2)
		local m=c:lastSent()
		check(m and m[4]==true,"reset: attack is held before match end")
		-- match finishes while both fingers are still down
		c:fire(snap({mode="finish",winner=-1,reason="core",actors={row()},left=0}))
		local countAfterFinish=#c.sent
		c:tick(4)
		check(#c.sent==countAfterFinish,"reset: no packets sent while result screen is shown")
		-- new match same physical fingers never resent: must not auto attack or drift
		c:fire(snap({epoch=2,actors={row()}}));c:tick(6)
		local held=false;local moved=false
		for i=countAfterFinish+1,#c.sent do local s=c.sent[i];if s[1]=="move" then if s[4] then held=true end;if math.abs(s[2])>.01 or math.abs(s[3])>.01 then moved=true end end end
		check(not held and not moved,"reset: match end clears held attack and stick for the rematch (epoch 2)")
		-- focus loss clears too
		pad.InputBegan:fire(f1);actionA.InputBegan:fire(f2);c:tick(2)
		c.uis.WindowFocusReleased:fire();c:tick(1)
		m=c:lastSent()
		check(m and math.abs(m[2])<1e-6 and m[3]==0 and m[4]==false,"reset: WindowFocusReleased clears stick and attack")
		c.uis.InputEnded:fire(f1);c.uis.InputEnded:fire(f2)
		-- death clears held attack
		pad.InputBegan:fire(f1);actionA.InputBegan:fire(f2);c:tick(2)
		c:fire(snap({epoch=2,actors={row({hp=0,respawn=5})}}))
		m=c:lastSent()
		check(m and m[4]==false and math.abs(m[2])<1e-6,"reset: death clears held attack and stops movement")
		c.uis.InputEnded:fire(f1);c.uis.InputEnded:fire(f2)
		-- stale epoch snapshot that is still 'play' also resets actors/input
		pad.InputBegan:fire(f1);c:tick(2)
		c:fire(snap({epoch=3,actors={row()}}))
		c:tick(2)
		m=c:lastSent()
		check(m and math.abs(m[2])<1e-6,"reset: epoch change drops held stick from previous match")
		c.uis.InputEnded:fire(f1)
	end)
	if not ok then check(false,"reset block errored: "..tostring(err)) end
end

-- safe-area layout & touch target geometry at iPhone landscape sizes
do
	local ok,err=pcall(function()
		local c=newClient({touch=true,keyboard=false})
		c:fire(snap({actors={row()}}));c:tick(1)
		local gui
		for _,o in ipairs(c.all) do if o.ClassName=="ScreenGui" then gui=o end end
		check(gui and tostring(gui.ScreenInsets)==tostring(R.Enum.ScreenInsets.CoreUISafeInsets) and gui.IgnoreGuiInset==false,"layout: ScreenGui uses CoreUISafeInsets (notch + home indicator + top bar)")
		local hud
		for _,o in ipairs(c.all) do if o.ClassName=="Frame" and o.Parent==gui and o.Size and o.Size.X.Scale==1 and o.Size.Y.Scale==1 then hud=o end end
		check(hud~=nil,"layout: found HUD frame")
		local function rect(o,W,H)
			local a=o.AnchorPoint or R.Vector2.new(0,0)
			local w=o.Size.X.Scale*W;local h=o.Size.Y.Scale*H
			for _,ch in ipairs(o:GetChildren()) do
				if ch.ClassName=="UISizeConstraint" then w=math.max(w,ch.MinSize.X);h=math.max(h,ch.MinSize.Y) end
			end
			return {x=o.Position.X.Scale*W-a.X*w,y=o.Position.Y.Scale*H-a.Y*h,w=w,h=h}
		end
		local function overlap(a,b)
			local dx=math.min(a.x+a.w,b.x+b.w)-math.max(a.x,b.x)
			local dy=math.min(a.y+a.h,b.y+b.h)-math.max(a.y,b.y)
			return dx>0.5 and dy>0.5
		end
		local keys={"A","Q","E","R","F"}
		local diam={A=112,Q=80,E=80,R=80,F=76}
		for _,vp in ipairs({{844,390,"iPhone 14 landscape"},{667,375,"iPhone SE landscape"},{932,430,"iPhone 15 Pro Max landscape"}}) do
			local W,H,label=vp[1],vp[2],vp[3]
			local rects={}
			local okSize=true;local okBounds=true;local okSide=true;local okRound=true
			for _,k in ipairs(keys) do
				local o=c.byName("Action"..k)
				rects[k]=rect(o,W,H)
				local r=rects[k]
				if r.w<diam[k]-.01 or r.h<diam[k]-.01 then okSize=false;print("  small target",label,k,r.w,r.h) end
				if math.abs(r.w-r.h)>.01 then okRound=false;print("  not a circle",label,k,r.w,r.h) end
				if r.x<W*.45 or r.x+r.w>W-4 or r.y<0 or r.y+r.h>H-4 then okBounds=false;print("  out of bounds",label,k,r.x,r.y,r.w,r.h) end
				if r.x<W*.5 then okSide=false end
			end
			check(okSize,"layout "..label.." ("..W.."x"..H.."): circular targets — attack 112px, dash/skill/ult 80px, siege 76px")
			check(okRound,"layout "..label..": every touch button is a true circle (width == height)")
			check(okBounds,"layout "..label..": every button inside the screen with 4px margin")
			check(okSide,"layout "..label..": button cluster stays on the right half")
			local clash=nil
			for i=1,#keys do for j=i+1,#keys do
				if overlap(rects[keys[i]],rects[keys[j]]) then clash=keys[i].."/"..keys[j] end
			end end
			check(clash==nil,"layout "..label..": touch buttons do not overlap"..(clash and (" ("..clash..")") or ""))
			-- visible HUD texts (own/life/death/objective/hint) must not sit under the buttons
			local textClash=nil
			for _,o in ipairs(c.all) do
				if not o.dead and o.Parent==hud and (o.ClassName=="TextLabel" or o.ClassName=="TextButton") and o.Visible~=false and o.Size and not (o.Name:sub(1,6)=="Action") then
					local r=rect(o,W,H)
					for _,k in ipairs(keys) do if overlap(r,rects[k]) then textClash=(o.Name or o.ClassName).." vs "..k end end
				end
			end
			check(textClash==nil,"layout "..label..": HUD text does not overlap the touch buttons"..(textClash and (" ("..textClash..")") or ""))
			-- move pad stays bottom-left and on screen
			local pad
			for _,o in ipairs(c.all) do if o.ClassName=="Frame" and o.Position and o.Position.X.Scale>.015 and o.Position.X.Scale<.017 then pad=o end end
			local pr=rect(pad,W,H)
			local side=math.min(pr.w,pr.h) -- UIAspectRatioConstraint=1 makes it square, height-bound at these sizes
			check(pr.x>=0 and pr.y>=0 and pr.x+side<=W*.35 and pr.y+side<=H,"layout "..label..": movement pad fills bottom-left without clipping")
		end
	end)
	if not ok then check(false,"layout block errored: "..tostring(err)) end
end

-- circular glass HUD style (Unite official art reference, 2026-12-31)
do
	local ok,err=pcall(function()
		local c=newClient({touch=true,keyboard=false})
		c:fire(snap({actors={row()},charge=40}));c:tick(1)
		local function corner(o) return o and o:FindFirstChildOfClass("UICorner") end
		local function rim(o) return o and o:FindFirstChildOfClass("UIStroke") end
		local function isCircle(o)
			local k=corner(o)
			return k~=nil and k.CornerRadius.Scale==1 and k.CornerRadius.Offset==0
		end
		local aBtn,cBtn,eBtn,rBtn,fBtn=c.byName("ActionA"),c.byName("ActionQ"),c.byName("ActionE"),c.byName("ActionR"),c.byName("ActionF")
		local allCircle=true
		for _,o in ipairs({aBtn,cBtn,eBtn,rBtn,fBtn}) do if not isCircle(o) then allCircle=false end end
		local function rimIs(o,hex,w)
			local st=rim(o)
			return st~=nil and st.Color==R.Color3.fromHex(hex) and st.Thickness==w and tostring(st.ApplyStrokeMode)==tostring(R.Enum.ApplyStrokeMode.Border)
		end
		check(allCircle and rimIs(aBtn,"E8C15A",4) and rimIs(cBtn,"2CD7E8",3) and rimIs(rBtn,"C837D8",3) and rimIs(fBtn,"FFB067",3)
			and aBtn.BackgroundColor3==R.Color3.fromHex("5B2F86") and cBtn.BackgroundColor3==R.Color3.fromHex("14636F")
			and rBtn.BackgroundColor3==R.Color3.fromHex("3E1650") and fBtn.BackgroundColor3==R.Color3.fromHex("6E4420"),
			"style: five circular glass buttons (CornerRadius Scale=1) with rim colours — attack purple #5B2F86 + gold #E8C15A 4px, dash teal #2CD7E8, ult magenta #C837D8, siege amber #FFB067")
		check(rimIs(eBtn,"B07CFF",3),"style: E skill rim starts with RUBIT violet #B07CFF")
		c:fire(snap({actors={row({role="BASTION"})},charge=40}));c:tick(1)
		local bastion=rimIs(eBtn,"FF9B63",3)
		c:fire(snap({actors={row({role="LUMI"})},charge=40}));c:tick(1)
		local lumi=rimIs(eBtn,"5BE5A3",3)
		check(bastion and lumi,"style: E skill rim follows the role colour (BASTION #FF9B63 → LUMI #5BE5A3)")
		c:fire(snap({actors={row()},charge=100}));c:tick(1)
		local ready=rimIs(rBtn,"FFD35C",5) and rBtn.Text=="각성 가능" and rBtn.BackgroundColor3==R.Color3.fromHex("8A5A16")
		c:fire(snap({actors={row()},charge=40}));c:tick(1)
		check(ready and rimIs(rBtn,"C837D8",3),"style: ult rims gold #FFD35C 5px when awakened and returns to magenta 3px afterwards")
		c:fire(snap({actors={row()},q=3.2,charge=40}));c:tick(1)
		local dim=rimIs(cBtn,"2A4C5A",2)
		c:fire(snap({actors={row()},charge=40}));c:tick(1)
		check(dim and rimIs(cBtn,"2CD7E8",3),"style: dash rim dims to #2A4C5A 2px on cooldown and restores #2CD7E8 3px when ready")
		local pad
		for _,o in ipairs(c.all) do if o.ClassName=="Frame" and o.Position and o.Position.X.Scale>.015 and o.Position.X.Scale<.017 then pad=o end end
		local padRim=c.byName("PadRim")
		local knob
		for _,o in ipairs(pad:GetChildren()) do if o.ClassName=="TextLabel" then knob=o end end
		check(pad~=nil and isCircle(pad) and rimIs(pad,"E8C15A",3) and pad.BackgroundTransparency<.6
			and padRim~=nil and isCircle(padRim) and rimIs(padRim,"2CD7E8",2)
			and knob~=nil and isCircle(knob) and rimIs(knob,"52E8FF",2.5) and knob.Text=="",
			"style: joystick is a circular translucent glass pad — gold outer rim #E8C15A, cyan glass inner ring + round knob (#52E8FF)")
		local capsules=true
		for _,o in ipairs(c.all) do
			if o.Parent and o.Parent.ClassName=="Frame" then
				local t=type(o.Text)=="string" and o.Text or ""
				if t:find("청록 기지") or t:find("주황 기지") then
					if not (isCircle(o) and rimIs(o,"E8C15A",2.5)) then capsules=false end
				end
			end
		end
		check(capsules,"style: top score capsules (blue/amber/clock) are rounded pills with a gold #E8C15A 2.5px rim")
	end)
	if not ok then check(false,"style block errored: "..tostring(err)) end
end

-- camera FOV adaptation for narrow/portrait aspect
do
	local ok,err=pcall(function()
		local c=newClient({touch=true,keyboard=false})
		c:fire(snap({actors={row()}}))
		c.camera.ViewportSize=R.Vector2.new(844,390);c:tick(2)
		check(c.camera.FieldOfView==53,"camera: landscape phone keeps desktop 53° FOV")
		c.camera.ViewportSize=R.Vector2.new(390,844);c:tick(2)
		check(c.camera.FieldOfView>60 and c.camera.FieldOfView<=78,"camera: portrait aspect widens FOV to keep the flag in frame ("..tostring(c.camera.FieldOfView)..")")
		c.camera.ViewportSize=R.Vector2.new(1920,1080);c:tick(2)
		check(c.camera.FieldOfView==53,"camera: desktop aspect returns to 53° FOV")
	end)
	if not ok then check(false,"camera block errored: "..tostring(err)) end
end

--============================================================ EditableMesh fallback (RubitVisual)
do
	local ok,err=pcall(function()
		local data=require("./src/RubitMeshData")
		local warns={}
		local function run(asset)
			local env={task=task,warn=function(m) warns[#warns+1]=tostring(m) end,print=function() end,
				game={GetService=function(_,k) assert(k=="AssetService");return asset end},
				Vector3=R.Vector3,Vector2=R.Vector2,CFrame=R.CFrame,Color3=R.Color3,Enum=R.Enum,Content={fromObject=function(o) return o end}}
			return luau.load(fs.readFile("src/RubitVisual.luau"),{environment=env,injectGlobals=true})()
		end
		-- 1) memory budget exhausted: CreateEditableMesh returns nil
		local V1=run({CreateEditableMesh=function() return nil end})
		local s1=V1.start(data,"RUBIT")
		task.wait(.05)
		check(s1.status=="fallback","mesh: nil EditableMesh (phone memory budget) falls back to basic model")
		check(s1.reason and tostring(s1.reason):find("memory budget")~=nil,"mesh: fallback reason explains memory budget ("..tostring(s1.reason)..")")
		check(warns[1] and warns[1]:find("EVO | MESH")~=nil,"mesh: fallback logs [EVO | MESH] warning ("..tostring(warns[1])..")")
		check(V1.install and V1.install(s1,{GetPivot=function() return R.CFrame.new() end,GetChildren=function() return {} end})==nil,"mesh: install is a no-op after fallback")
		-- 2) API throws (older client): still falls back
		warns={}
		local V2=run({CreateEditableMesh=function() error("API removed on this client") end})
		local s2=V2.start(data,"RUBIT")
		task.wait(.05)
		check(s2.status=="fallback" and warns[1] and warns[1]:find("EVO | MESH")~=nil and tostring(s2.reason):find("API removed")~=nil,"mesh: EditableMesh API error falls back with [EVO | MESH] warning")
		-- 3) missing API / missing data
		warns={}
		local V3=run({})
		local s3=V3.start(data,"RUBIT")
		task.wait(.05)
		check(s3.status=="fallback" and warns[1] and warns[1]:find("EVO | MESH")~=nil,"mesh: absent CreateEditableMesh API falls back cleanly")
		warns={}
		local s3b=V3.start(nil,"RUBIT")
		task.wait(.05)
		check(s3b.status=="fallback","mesh: missing mesh data falls back cleanly")
		-- 4) success path builds all groups and install/pose works
		warns={}
		local made=0
		local function fakePart()
			local p={}
			function p:Clone() local q={} for k,v in pairs(p) do q[k]=v end;function q.Destroy() end;return q end
			function p:Destroy() end
			return p
		end
		local meshCalls=0
		local asset={
			CreateEditableMesh=function()
				meshCalls+=1
				local n=0
				local m={}
				function m:AddVertex() n+=1;return n end
				function m:AddColor() return 1 end
				function m:AddTriangle() return 1 end
				function m:SetFaceColors() end
				function m:Destroy() end
				return m
			end,
			CreateMeshPartAsync=function(_,content)
				made+=1
				assert(content~=nil)
				return fakePart()
			end,
		}
		local V4=run(asset)
		local s4=V4.start(data,"RUBIT")
		task.wait(.5)
		check(s4.status=="ready" and #s4.pieces==#data.groups,"mesh: success path builds "..tostring(#s4.pieces).."/"..#data.groups.." groups (EditableMesh calls "..meshCalls..")")
		check(#warns==0,"mesh: no warning on success path")
		-- install clones and removes basic parts, pose writes CFrames without error
		local children={}
		local model={PrimaryPart={},}
		function model:GetPivot() return R.CFrame.new() end
		function model:GetChildren() return children end
		local base={IsA=function(_,k) return k=="BasePart" end,Name="Piece",Destroy=function() children.destroyed=true end}
		local shadow={IsA=function(_,k) return k=="BasePart" end,Name="ShadowAura",Destroy=function() error("aura must stay") end}
		children={base,shadow}
		local parts=V4.install(s4,model)
		check(parts~=nil and #parts==#data.groups and children.destroyed==true,"mesh: install clones parts and strips basic pieces (keeps ShadowAura)")
		V4.pose(parts,R.CFrame.new(0,0,0),.95,1.25,true,.4)
		check(true,"mesh: pose runs on installed mesh parts")
	end)
	if not ok then check(false,"mesh block errored: "..tostring(err)) end
end

local passed,failed=0,0
for _,r in ipairs(results) do
	if r.ok then passed+=1;print("PASS "..r.name) else failed+=1;print("FAIL "..r.name) end
end
print(("PASS %d / %d mobile & security regression checks"):format(passed,passed+failed))
assert(failed==0,failed.." mobile checks failed")
