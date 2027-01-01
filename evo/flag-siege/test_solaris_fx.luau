-- Solaris 0.7 first-priority graphics port checks (run: lune run test_solaris_fx).
-- Covers the pure lighting-phase table, the serialized place (effects, rim parts, court safety)
-- and a mocked client run for phase transitions and stream animation. Not a Studio/hardware test.
local R=require("@lune/roblox")
local luau=require("@lune/luau")
local fs=require("@lune/fs")
local LP=require("./src/LightingPhase")
local results={}
local function check(cond,name) results[#results+1]={ok=not not cond,name=name};return cond end
local function signal()
	local q={}
	function q:Connect(f) table.insert(q,f) end
	function q:fire(...) for _,f in ipairs(q) do f(...) end end
	return q
end
local function near(a,b,tol)
	tol=tol or 1e-3
	return math.abs(a.R-b.R)<=tol and math.abs(a.G-b.G)<=tol and math.abs(a.B-b.B)<=tol
end

--============================================================ 1) LightingPhase pure module
do
	local ok,err=pcall(function()
		local grid={
			{360,360,false,"sky1"},{181,360,false,"sky1"},{180,360,false,"sky2"},{73,360,false,"sky2"},
			{72,360,false,"sky3"},{37,360,false,"sky3"},{36,360,false,"sky4"},{0,360,false,"sky4"},
			{360,360,true,"sky4"},{30,360,true,"sky4"},
		}
		local good=true
		for _,row in ipairs(grid) do
			local got=LP.phaseFor(row[1],row[2],row[3])
			if got~=row[4] then good=false;print("  phaseFor("..row[1]..","..row[2]..","..tostring(row[3])..") = "..tostring(got).." expected "..row[4]) end
		end
		check(good,"LightingPhase.phaseFor boundaries 360/181/180/73/72/37/36/0s and overtime -> sky1..sky4")
		check(LP.phaseFor(100,360,false)=="sky2" and LP.phaseFor(100,nil,false)=="sky2" and LP.phaseFor(0,0,false)=="sky4","LightingPhase.phaseFor defaults duration to 360 and handles empty input")

		local store,writes={},{}
		local light=setmetatable({},{__index=function(_,k) return store[k] end,
			__newindex=function(_,k,v) writes[k]=(writes[k] or 0)+1;store[k]=v end})
		check(LP.apply(light,"sky1",R.Color3)==true and store.ClockTime==13.2 and store.Brightness==2.35
			and near(store.Ambient,R.Color3.fromRGB(165,185,212)) and near(store.OutdoorAmbient,R.Color3.fromRGB(198,220,245)),"LightingPhase.apply sky1 values (bright Unite noon: 13.2h / 2.35 / 165,185,212 / 198,220,245)")
		check(LP.apply(light,"sky2",R.Color3)==true and store.ClockTime==17.0 and store.Brightness==2.42
			and near(store.Ambient,R.Color3.fromRGB(200,148,134)) and near(store.OutdoorAmbient,R.Color3.fromRGB(246,184,142)),"LightingPhase.apply sky2 values (golden-hour peach sunset: 17.0h / 2.42 / 200,148,134 / 246,184,142)")
		check(LP.apply(light,"sky3",R.Color3)==true and store.ClockTime==18.56 and store.Brightness==1.74
			and near(store.Ambient,R.Color3.fromRGB(99,94,148)) and near(store.OutdoorAmbient,R.Color3.fromRGB(137,150,202)),"LightingPhase.apply sky3 values (lifted dusk: 18.56h / 1.74 / 99,94,148 / 137,150,202)")
		check(LP.apply(light,"sky4",R.Color3)==true and store.ClockTime==19.4 and store.Brightness==2.04
			and near(store.Ambient,R.Color3.fromRGB(97,84,141)) and near(store.OutdoorAmbient,R.Color3.fromRGB(153,135,202)),"LightingPhase.apply sky4 values (lifted night: 19.4h / 2.04 / 97,84,141 / 153,135,202)")
		check(LP.apply(light,"sky9",R.Color3)==false and writes.ClockTime==4,"LightingPhase.apply ignores unknown phase names without touching Lighting")
	end)
	if not ok then check(false,"LightingPhase block errored: "..tostring(err)) end
end

--============================================================ 2) serialized place
do
	local ok,err=pcall(function()
		local place=R.deserializePlace(fs.readFile("EVO_Alpha_0.5_FlagSiege.rbxl"))
		local ws=place:GetService("Workspace")
		local light=place:GetService("Lighting")
		local rs=place:GetService("ReplicatedStorage")
		local blooms,grades={},{}
		for _,o in ipairs(light:GetChildren()) do
			if o:IsA("BloomEffect") then blooms[#blooms+1]=o elseif o:IsA("ColorCorrectionEffect") then grades[#grades+1]=o end
		end
		local bl,gr=blooms[1],grades[1]
		check(#blooms==1 and bl and bl.Name=="SolarHalo" and math.abs(bl.Intensity-.28)<1e-4 and bl.Size==23 and math.abs(bl.Threshold-1.12)<1e-4,
			"place: exactly one BloomEffect 'SolarHalo' (Intensity 0.28, Size 23, Threshold 1.12)")
		check(#grades==1 and gr and gr.Name=="SolarisGrade" and math.abs(gr.Saturation-.17)<1e-4 and math.abs(gr.Contrast-.075)<1e-4,
			"place: exactly one ColorCorrectionEffect 'SolarisGrade' (Saturation 0.17, Contrast 0.075)")
		check(light.GlobalShadows==true,"place: Lighting.GlobalShadows=true")
		check(math.abs(light.ClockTime-13.2)<1e-3 and math.abs(light.Brightness-2.35)<1e-4 and near(light.Ambient,R.Color3.fromRGB(165,185,212))
			and near(light.OutdoorAmbient,R.Color3.fromRGB(198,220,245)),"place: initial Lighting is bright Unite sky1 (13.2h / 2.35 / 165,185,212 / 198,220,245)")
		local lp=rs:FindFirstChild("LightingPhase")
		check(lp~=nil and lp:IsA("ModuleScript") and lp.Source==fs.readFile("src/LightingPhase.luau"),
			"place: ReplicatedStorage.LightingPhase ModuleScript present and matches src/LightingPhase.luau")

		local rim=ws:FindFirstChild("SolarisRim");local sf=ws:FindFirstChild("SolarisStreams")
		check(rim~=nil and rim:IsA("Folder") and sf~=nil and sf:IsA("Folder"),"place: Workspace.SolarisRim and Workspace.SolarisStreams folders exist")
		local extra,streams={},{}
		if rim then for _,p in ipairs(rim:GetDescendants()) do if p:IsA("BasePart") then extra[#extra+1]=p end end end
		if sf then for _,p in ipairs(sf:GetDescendants()) do if p:IsA("BasePart") then extra[#extra+1]=p;streams[#streams+1]=p end end end
		check(#extra>0 and #extra<=140,"rim: added perimeter parts "..#extra.." (budget <= 140)")
		check(#streams>0 and #streams==#sf:GetChildren(),"rim: SolarisStreams holds the animated Stream parts ("..#streams..")")

		local badFlag,intrude,front,sight=0,0,0,0
		for _,p in ipairs(extra) do
			if not (p.Anchored==true and p.CanCollide==false and p.CanTouch==false and p.CanQuery==false and p.CastShadow==false) then badFlag+=1 end
			local pos,sz=p.CFrame.Position,p.Size
			local minX,maxX=pos.X-sz.X/2,pos.X+sz.X/2
			local minZ,maxZ=pos.Z-sz.Z/2,pos.Z+sz.Z/2
			if maxX>-69 and minX<69 and maxZ>-37 and minZ<37 then intrude+=1 end
			if maxZ>37 then front+=1 end
			if maxX>-73 and minX<73 and maxZ>-40 then sight+=1 end
		end
		check(badFlag==0,"rim: every added part is Anchored, CanCollide/CanTouch/CanQuery/CastShadow false")
		check(intrude==0,"rim: 0 added parts enter the court box |x|<=69, |z|<=37")
		check(front==0,"rim: 0 added parts on the +Z camera side (z>37)")
		check(sight==0,"rim: 0 added parts between camera and court (north backdrop z<=-40 or side ends |x|>=73)")
		local crest,finial,glass,glassBad=0,0,0,0
		for _,p in ipairs(extra) do
			if p.Name=="GoldCrest" then crest+=1
			elseif p.Name=="GoldFinial" then finial+=1
			elseif p.Name=="TealGlass" then
				glass+=1
				if p.Material~=R.Enum.Material.Glass or not near(p.Color,R.Color3.fromHex("2CD7E8")) then glassBad+=1 end
			end
		end
		check(crest==9 and finial==6 and glass==6 and glassBad==0 and crest+finial+glass==21 and #extra==114,
			"rim: 114 parts = 93 Solaris rim/streams + 21 Unite accents (9 GoldCrest + 6 GoldFinial #E8C15A + 6 TealGlass #2CD7E8 Glass)")
		local attrBad=0
		for _,p in ipairs(streams) do
			local b,d,ph,dz=p:GetAttribute("BaseY"),p:GetAttribute("DropH"),p:GetAttribute("Phase"),p:GetAttribute("DirZ")
			if type(b)~="number" or type(d)~="number" or type(ph)~="number" or type(dz)~="number" or d<=0 then attrBad+=1 end
		end
		check(attrBad==0,"rim: every Stream has numeric BaseY/DropH/Phase/DirZ attributes (DropH>0)")

		local stage=ws:FindFirstChild("SiegeStage")
		local decorated=0
		for _,p in ipairs(stage:GetDescendants()) do
			if p:IsA("BasePart") and (p.Name=="Cascade" or p.Name=="Spray" or p.Name=="Weir" or p.Name=="Stream") then decorated+=1 end
		end
		check(#stage:GetDescendants()==347 and decorated==0,"court: original 347 SiegeStage descendants preserved, no rim parts inside")
	end)
	if not ok then check(false,"place block errored: "..tostring(err)) end
end

--============================================================ 3) mocked client: phase switch + stream animation
local file=R.deserializePlace(fs.readFile("EVO_Alpha_0.5_FlagSiege.rbxl"))
local clientSource=file:GetService("StarterPlayer").StarterPlayerScripts.SiegeClient.Source
local VfxFactory=require("./src/UniteVfx")
local function newClient(opts)
	opts=opts or {}
	local all={}
	local function create(class)
		local q={Name=class,ClassName=class,InputBegan=signal(),InputEnded=signal(),Abs=true,
			Activated=signal(),AbsolutePosition=R.Vector2.new(8,410),AbsoluteSize=R.Vector2.new(120,120),attrs={}}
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
		function q:GetAttribute(k) return self.attrs[k] end
		function q:SetAttribute(k,v) self.attrs[k]=v end
		table.insert(all,q);return q
	end
	local input={OnServerEvent=signal()}
	function input:FireServer() end
	local state={OnClientEvent=signal()}
	local peer={UserId=0}
	function peer:WaitForChild(n) assert(n=="PlayerGui");return {} end
	local players={LocalPlayer=peer,GetPlayers=function() return {peer} end}
	local wire={Input=input,State=state,WaitForChild=function(self,k) return self[k] end}
	local rs={WaitForChild=function(_,n) if n=="SiegeWire" then return wire end;return n end}
	local run={Heartbeat=signal(),RenderStepped=signal()}
	local uis={TouchEnabled=false,KeyboardEnabled=true,InputBegan=signal(),InputEnded=signal(),InputChanged=signal(),
		WindowFocusReleased=signal(),LastInputTypeChanged=signal()}
	function uis:IsKeyDown(k) return false end
	local stage={ShieldBlue=create("Part"),ShieldAmber=create("Part"),Beacon={Standard=create("Part")}}
	function stage:WaitForChild(n) return self[n] end
	function stage.Beacon:WaitForChild(n) return self[n] end
	local streams=nil
	local workspaceFolder=nil
	if not opts.noFx then
		local folder={Name="SolarisStreams",ClassName="Folder"}
		local a=create("Part");a.Name="Stream";a.Position=R.Vector3.new(0,3,-41.5)
		a.attrs={BaseY=3,DropH=2,Phase=0,DirZ=.38,Speed=6}
		local b=create("Part");b.Name="Stream";b.Position=R.Vector3.new(46,4,-41.5)
		b.attrs={BaseY=4,DropH=2.5,Phase=1,DirZ=.38,Speed=6}
		b.Parent=folder;a.Parent=folder
		folder.kids={a,b}
		function folder:GetChildren() return self.kids end
		streams={a,b}
		workspaceFolder=folder
	end
	local workspace={CurrentCamera={},SiegeStage=stage,WaitForChild=function(self,n) return self[n] end,
		FindFirstChild=function(self,n) return self[n] end,SolarisStreams=workspaceFolder}
	local store,writes={},{}
	local lighting=nil
	if not opts.noFx then
		lighting=setmetatable({},{__index=function(_,k) return store[k] end,
			__newindex=function(_,k,v) writes[k]=(writes[k] or 0)+1;store[k]=v end})
	end
	local services={Players=players,ReplicatedStorage=rs,RunService=run,UserInputService=uis,
		TweenService={Create=function() return {Play=function() end} end},Debris={AddItem=function() end}}
	if lighting then services.Lighting=lighting end
	local env={
		workspace=workspace,
		game={GetService=function(_,k) return assert(services[k],k) end},
		os={clock=function() return 0 end},
		Instance={new=create},
		TweenInfo={new=function() return {} end},
		require=function(k)
			if k=="Siege" then return require("./src/Siege") end
			if k=="LightingPhase" then return LP end
			if k=="UniteVfx" then return VfxFactory end
			if k=="Arena" then return require("./src/Arena") end
			if k=="RubitVisual" then return {start=function() return {status="fallback"} end,install=function() return nil end} end
			if k=="RubitMeshData" then return {} end
			error(k)
		end,
	}
	for _,k in ipairs({"CFrame","Vector3","Vector2","Color3","Enum","UDim","UDim2"}) do env[k]=R[k] end
	luau.load(clientSource,{environment=env,injectGlobals=true})()
	local h={all=all,input=input,state=state,writes=writes,store=store,streams=streams}
	function h:fire(p) state.OnClientEvent:fire(p) end
	function h:tick(n) for _=1,n do run.RenderStepped:fire(.05) end end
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

do
	local ok,err=pcall(function()
		local c=newClient()
		c:fire(snap({left=360,t=1}));c:tick(1)
		check(c.store.ClockTime==13.2 and c.store.Brightness==2.35 and near(c.store.Ambient,R.Color3.fromRGB(165,185,212)),
			"client: full-time snapshot applies bright Unite sky1 to Lighting")
		c:fire(snap({left=300,t=2}));c:fire(snap({left=200,t=3}));c:fire(snap({left=181,t=4}));c:tick(3)
		check(c.writes.ClockTime==1 and c.writes.Brightness==1 and c.writes.Ambient==1 and c.writes.OutdoorAmbient==1,
			"client: same-phase snapshots (360..181s) never rewrite Lighting")
		c:fire(snap({left=180,t=5}));c:tick(1)
		check(c.store.ClockTime==17.0 and c.store.Brightness==2.42 and near(c.store.OutdoorAmbient,R.Color3.fromRGB(246,184,142)) and c.writes.ClockTime==2,
			"client: 180s switches once to sky2")
		c:fire(snap({left=72,t=6}));c:tick(1)
		check(c.store.ClockTime==18.56 and c.store.Brightness==1.74 and near(c.store.Ambient,R.Color3.fromRGB(99,94,148)),"client: 72s switches to sky3")
		c:fire(snap({left=36,t=7}));c:tick(1)
		check(c.store.ClockTime==19.4 and c.store.Brightness==2.04 and near(c.store.Ambient,R.Color3.fromRGB(97,84,141)),"client: 36s switches to sky4")
		c:fire(snap({left=20,ot=true,t=8}));c:tick(1)
		check(c.writes.ClockTime==4,"client: overtime stays sky4 without rewriting")
		c:fire(snap({epoch=2,left=350,ot=false,t=0}));c:tick(1)
		check(c.store.ClockTime==13.2 and c.writes.ClockTime==5,"client: rematch epoch resets and re-applies sky1")
	end)
	if not ok then check(false,"client lighting block errored: "..tostring(err)) end
end

do
	local ok,err=pcall(function()
		local c=newClient()
		check(c.streams~=nil and #c.streams==2,"client harness: streams loaded")
		c:fire(snap({left=360,t=.25}));c:tick(1)
		local a,b=c.streams[1],c.streams[2]
		check(math.abs(a.Position.Y-1.5)<1e-4 and math.abs(a.Position.Z-(-41.12))<1e-4 and a.Position.X==0,
			"client: stream falls to BaseY - ((t*speed+Phase) % DropH) with DirZ offset on camera side")
		check(math.abs(b.Position.Y-(4-((.25*6+1)%2.5)))<1e-4 and b.Position.X==46,"client: per-stream BaseY/DropH/Phase attributes drive independent fall")
		c:fire(snap({left=360,t=.5}));c:tick(1)
		check(math.abs(a.Position.Y-2.0)<1e-4 and a.Position.Y~=1.5,"client: stream advances as snapshot time moves")
		for _,t in ipairs({.5,.8,1.1,1.4,1.7,2.0,2.3}) do
			c:fire(snap({left=360,t=t}));c:tick(1)
			if a.Position.Y>3+1e-6 or a.Position.Y<1-1e-4 then check(false,"client: stream stays within its drop band") end
		end
		check(a.Position.Y<=3+1e-6 and a.Position.Y>=1-1e-4,"client: stream wraps inside BaseY-DropH..BaseY over a full cycle")
		c:fire(snap({epoch=3,left=360,t=2.6}));c:tick(2)
		check(true,"client: stream animation survives an epoch change without error")
	end)
	if not ok then check(false,"client stream block errored: "..tostring(err)) end
end

do
	local ok,err=pcall(function()
		local c=newClient({noFx=true})
		c:fire(snap({left=360}));c:tick(3)
		check(true,"client: missing Lighting/SolarisStreams (old build or mock) skips safely")
	end)
	if not ok then check(false,"client no-fx block errored: "..tostring(err)) end
end

--============================================================ 4) UniteVfx: gold flag pillar, cyan ring/arrow
local function findAll(h,name,class)
	local out={}
	for _,o in ipairs(h.all) do if o.Name==name and (class==nil or o.ClassName==class) then out[#out+1]=o end end
	return out
end
local function descendants(o)
	local out={}
	local function walk(p) for _,ch in ipairs(p:GetChildren()) do out[#out+1]=ch;walk(ch) end end
	walk(o)
	return out
end
do
	local ok,err=pcall(function()
		local c=newClient()
		c:fire(snap({left=350,t=0,actors={row({x=4,z=-3,fx=0,fz=1})}}));c:tick(2)
		local root=findAll(c,"UniteVfx","Folder")[1]
		local list={}
		for _,o in ipairs(c.all) do
			if o.ClassName=="Part" and (o.Name:find("^FlagPillar") or o.Name:find("^Range") or o.Name:find("^AimArrow")) then list[#list+1]=o end
		end
		local pillar=findAll(c,"FlagPillar","Part")[1]
		local core=findAll(c,"FlagPillarCore","Part")[1]
		local base=findAll(c,"FlagPillarBase","Part")[1]
		local top,bottom=findAll(c,"FlagPillarTop","Part"),findAll(c,"FlagPillarBottom","Part")
		local pos=pillar and pillar.CFrame.Position
		check(root~=nil and root.Parent~=nil and pillar~=nil and core~=nil and base~=nil and #top==12 and #bottom==12
			and tostring(pillar.Shape)==tostring(R.Enum.PartType.Cylinder) and tostring(pillar.Material)==tostring(R.Enum.Material.Neon)
			and near(pillar.Color,R.Color3.fromHex("FFB830")) and math.abs(pillar.Transparency-0.70)<0.04
			and near(core.Color,R.Color3.fromHex("FFD45E")) and math.abs(core.Transparency-0.80)<0.01
			and near(top[1].Color,R.Color3.fromHex("E8C15A")) and math.abs(top[1].Transparency-0.30)<0.01 and math.abs(bottom[1].Transparency-0.30)<0.01
			and math.abs(base.Transparency-0.58)<0.01
			and math.abs(pillar.Size.X-7.6)<1e-4 and math.abs(pillar.Size.Z-3.5)<1e-4 and math.abs(pillar.Size.Y-3.5)<1e-4 and math.abs(core.Size.Y-1.3)<1e-4 and math.abs(pos.X)<1e-6 and math.abs(pos.Z)<1e-6 and math.abs(pos.Y-4.3)<1e-4,
			"vfx: FlagPillar at centre (0,0) — slim warm amber-gold Neon beam #FFB830 (H 7.6, d 3.5, ~0.70) + #FFD45E core d 1.3 at 0.80 + base 0.58 + 12-segment gold top/bottom rings 0.30 (elegant translucent beam, no white blowout)")
		local bad=0
		for _,p in ipairs(list) do
			if p.ClassName=="Part" and not (p.Anchored==true and p.CanCollide==false and p.CanTouch==false and p.CanQuery==false and p.CastShadow==false) then bad+=1 end
		end
		check(#list==64 and bad==0,"vfx: all 64 UniteVfx parts (27 pillar + 30 range ring incl. pivot + 7 aim arrow) Anchored, CanCollide/CanTouch/CanQuery/CastShadow false (no camera or collision blocking)")
		local ringFill=findAll(c,"RangeFill","Part")[1]
		local arcs=findAll(c,"RangeRing","Part")
		local bars=findAll(c,"AimArrow","Part")
		local ringModel=findAll(c,"HeroRange","Model")[1]
		local arrowModel=findAll(c,"AimArrowPivot","Part")[1].Parent
		check(#arcs==28 and ringFill~=nil and near(ringFill.Color,R.Color3.fromHex("52E8FF")) and near(arcs[1].Color,R.Color3.fromHex("52E8FF"))
			and math.abs(ringFill.Size.Y-23)<1e-6 and ringModel.Parent~=nil,
			"vfx: cyan hero range ring #52E8FF = 28 arcs + fill disc, RUBIT reach radius 11.5 (fill diameter 23)")
		local rp=ringModel.cf and ringModel.cf.Position
		check(rp~=nil and math.abs(rp.X-4)<1e-4 and math.abs(rp.Z-(-3))<1e-4 and math.abs(rp.Y-0.14)<1e-6,
			"vfx: range ring follows my hero's interpolated ground position (4,-3) at y 0.14")
		local lv=arrowModel.cf.LookVector
		check(#bars==6 and math.abs(lv.X-0)<1e-4 and math.abs(lv.Z-1)<1e-4 and arrowModel.Parent~=nil,
			"vfx: AimArrow 6 cyan chevron bars point along hero facing (fx,fz)=(0,1)")
		c:fire(snap({left=350,t=0.3,actors={row({role="LUMI",x=10,z=2,fx=-1,fz=0})}}));c:tick(1)
		local seg=2*14*math.tan(math.pi/28)+0.05
		check(math.abs(ringFill.Size.Y-28)<1e-6 and math.abs(ringFill.Size.Z-28)<1e-6 and math.abs(arcs[1].Size.X-seg)<1e-4
			and math.abs(ringModel.cf.Position.X-10)<1e-4 and math.abs(arrowModel.cf.LookVector.X-(-1))<1e-4,
			"vfx: LUMI role resizes the ring to reach 14 (fill 28, arc chord 5.264) and both follow the new position/facing")
		local function coreLook(over)
			c:fire(snap(over));c:tick(1)
			return pillar.Color,pillar.Transparency
		end
		local col1,a1=coreLook({left=350,t=0,flag={team=-1,p=2,contested=false,ready=0},actors={row()}})
		local col2,a2=coreLook({left=350,t=0,flag={team=-1,p=2,contested=true,ready=0},actors={row()}})
		local col3,a3=coreLook({left=350,t=0,open=1,breach=12,flag={team=1,p=0,contested=false,ready=0},actors={row()}})
		local col4,a4=coreLook({left=350,t=0,flag={team=0,p=0,contested=false,ready=3},actors={row()}})
		check(near(col1,R.Color3.fromHex("4EE6FF")) and math.abs(a1-0.56)<0.01
			and near(col2,R.Color3.fromHex("FFA63D")) and math.abs(a2-0.54)<0.01
			and near(col3,R.Color3.fromHex("FF8A62")) and math.abs(a3-0.50)<0.01
			and near(col4,R.Color3.fromHex("E8C15A")) and math.abs(a4-0.74)<0.01,
			"vfx: pillar shifts lightly by state — capturing team 0.56, contested amber 0.54, breach team 0.50, waiting dim gold 0.74")
		c:fire(snap({left=350,t=0,actors={row({hp=0,respawn=5})}}));c:tick(1)
		check(ringModel.Parent==nil and arrowModel.Parent==nil and pillar.Parent.Parent~=nil,
			"vfx: downed hero hides the range ring and aim arrow, the gold pillar stays")
		c:fire(snap({mode="finish",winner=-1,reason="core",left=0,actors={row()}}));c:tick(1)
		check(pillar.Parent.Parent==nil,"vfx: leaving play (result screen / lobby) hides the flag pillar")
	end)
	if not ok then check(false,"vfx block errored: "..tostring(err)) end
end

local passed,failed=0,0
for _,r in ipairs(results) do
	if r.ok then passed+=1;print("PASS "..r.name) else failed+=1;print("FAIL "..r.name) end
end
print(("PASS %d / %d Solaris FX checks"):format(passed,passed+failed))
assert(failed==0,failed.." Solaris FX checks failed")
