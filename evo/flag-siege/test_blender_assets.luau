-- Blender hero & terrain asset checks (run: lune run test_blender_assets).
-- Covers: the copied Solaris Mesh modules (JSON, vertex/triangle/colour integrity, no index out
-- of range), the hero mapping evidence (BASTION=Mesh42 TERRAGON, LUMI=Mesh41 LUMION, RUBIT kept on
-- RubitVisual), the EditableMesh safety of BlenderAssets/BlenderCast/BlenderTerrain under mocked
-- services (static bake / fixed bake / plain fallback / nil budget / API missing / clone failure),
-- the 36 terrain placements (court intrusion 0, +Z camera side 0, CastShadow false) and a mocked
-- SiegeClient run that installs the Blender hero meshes and skips safely on failure.
-- Everything here is mocked: not a Roblox Studio or device test.
local R=require("@lune/roblox")
local fs=require("@lune/fs")
local luau=require("@lune/luau")
local serde=require("@lune/serde")
local task=require("@lune/task")

local results={}
local function check(cond,name) results[#results+1]={ok=not not cond,name=name};return cond end
local function readIf(path) local ok,data=pcall(fs.readFile,path); if ok then return data end end
local function jsonLoad(text) return serde.decode("json",luau.load(text)()) end
local function loadModule(path,env) return luau.load(fs.readFile(path),{environment=env,injectGlobals=true})() end
local function signal()
	local q={}
	function q:Connect(f) table.insert(q,f) end
	function q:fire(...) for _,f in ipairs(q) do f(...) end end
	return q
end

local MESHES={41,42,48,49,50,51,52,53}
local TERRAIN={48,49,50,51,52,53}
local EXPECTED={
	[41]={v=1125,t=2106,p=6},[42]={v=2658,t=5100,p=4},
	[48]={v=1388,t=2124,p=21},[49]={v=1248,t=1872,p=5},
	[50]={v=472,t=876,p=12},[51]={v=472,t=876,p=12},
	[52]={v=594,t=1092,p=7},[53]={v=441,t=606,p=7},
}
local meshData,rawText={},{}
local AssetsPure=loadModule("src/BlenderAssets.luau",{print=function() end,warn=function() end})
local CastPure=loadModule("src/BlenderCast.luau",{print=function() end,warn=function() end})
local TerrainPure=loadModule("src/BlenderTerrain.luau",{print=function() end,warn=function() end})

--============================================================ 1) Mesh data + mapping evidence
do
	local ok,err=pcall(function()
		for _,i in ipairs(MESHES) do
			local copied=fs.readFile("src/blender/Mesh"..i..".luau")
			local original=readIf("../solaris/src/Mesh"..i..".luau")
			if original then assert(copied==original,"Mesh"..i.." differs from evo/solaris source") end
			rawText[i]=luau.load(copied)()
			meshData[i]=serde.decode("json",rawText[i])
		end
	end)
	check(ok,"data: all 8 copied Mesh*.luau (41,42,48..53) parse and equal evo/solaris sources"..(ok and "" or (" ("..tostring(err)..")")))
	if ok then
		local totalV,totalT,bad,statsOk=0,0,0,true
		for _,i in ipairs(MESHES) do
			local stats,why=AssetsPure.validate(meshData[i])
			if not stats then
				statsOk=false;print("  invalid Mesh"..i,why)
			else
				if stats.vertices~=EXPECTED[i].v or stats.triangles~=EXPECTED[i].t or stats.palette~=EXPECTED[i].p then
					statsOk=false;print("  count mismatch Mesh"..i,stats.vertices,stats.triangles,stats.palette)
				end
				totalV+=stats.vertices;totalT+=stats.triangles
				bad+=stats.outOfRange+stats.badVertex+stats.badMaterial+stats.degenerate
			end
		end
		check(statsOk,"data: vertex/triangle/palette counts match (8 meshes, "..totalV.." vertices, "..totalT.." triangles)")
		check(bad==0,"data: 0 out-of-range indices, 0 bad vertices/materials, 0 degenerate triangles")
		-- corrupt copies must be detected
		local broken=jsonLoad(fs.readFile("src/blender/Mesh50.luau"))
		broken[3][1]=99999
		local sb=AssetsPure.validate(broken)
		local broken2=jsonLoad(fs.readFile("src/blender/Mesh50.luau"))
		broken2[2][1]="oops"
		broken2[3][4]=99
		local sb2=AssetsPure.validate(broken2)
		check(sb and sb.outOfRange>=1 and sb2 and sb2.badVertex>=1 and sb2.badMaterial>=1,"data: validate() flags an out-of-range index, a non-numeric vertex and a bad material index")
		local part,why=AssetsPure.build(broken,{})
		check(part==nil and tostring(why):find("invalid mesh data")~=nil,"data: build() rejects a mesh with out-of-range indices before creating any EditableMesh")
	end

	check(CastPure.roles.BASTION.mesh==42 and CastPure.roles.BASTION.name=="TERRAGON"
		and CastPure.roles.LUMI.mesh==41 and CastPure.roles.LUMI.name=="LUMION"
		and CastPure.roles.BASTION.height==10 and CastPure.roles.LUMI.height==10
		and CastPure.order[1]=="BASTION" and CastPure.order[2]=="LUMI",
		"mapping: BASTION=Mesh42 TERRAGON (돌가온), LUMI=Mesh41 LUMION (빛모아), both normalised to 10 studs")

	local client=readIf("../solaris/src/Client.luau")
	local studio=readIf("../solaris/Studio.py")
	local castPy=readIf("../solaris/Cast.py")
	if client and studio and castPy then
		check(client:find("mobIds={LUMION=41,TERRAGON=42,",1,true)~=nil,"evidence: evo/solaris Client.luau mobIds maps LUMION=41 and TERRAGON=42")
		check(studio:find("names=['Bubblekong','Turbo','Cosmo','Volke','Jipper','Inky','Moffle','Piac','Batz','Lumion','Terragon'",1,true)~=nil
			and studio:find("41+j-9",1,true)~=nil,
			"evidence: evo/solaris Studio.py exports names[9]=Lumion -> Mesh41 and names[10]=Terragon -> Mesh42 (41+j-9)")
		check(castPy:find("def lumion(i):",1,true)~=nil and castPy:find("def terragon(i):",1,true)~=nil
			and castPy:find("volcano(0,0,1.97,1.19)",1,true)~=nil,
			"evidence: evo/solaris Cast.py builds terragon as a volcano rock golem and lumion as the light bird")
		check(client:find("돌가온")==nil and client:find("빛모아")==nil and client:find("heroes={\"루빗\",\"버블콩\",\"터보\",\"코스모\",\"볼케\",\"지퍼\",\"잉키\",\"모플\",\"피아크\",\"비트\"}",1,true)~=nil,
			"evidence: evo/solaris Mesh5..40 are ten other heroes; no '돌가온'/'빛모아' in the hero roster")
	else
		print("  (evo/solaris sources not checked out; evidence checks skipped)")
	end
	local arenaText=readIf("../solaris/src/Arena.luau")
	if arenaText then
		local SolarisArena=require("../solaris/src/Arena")(R)
		local native=SolarisArena.details()
		local copied=TerrainPure.source()
		local same=#native==52 and #copied==52
		for i=1,math.min(#native,#copied) do
			for k=1,6 do if math.abs(native[i][k]-copied[i][k])>1e-9 then same=false end end
		end
		check(same,"evidence: BlenderTerrain.source() equals evo/solaris Arena.details() (52 rows, same values)")
	end
end

--============================================================ 2) terrain planning (pure)
do
	local ok,err=pcall(function()
		local src=TerrainPure.source()
		check(#src==52,"terrain: embedded Solaris Arena.details() copy has 52 rows")
		-- radius constants must cover every real vertex (rotation-invariant guard)
		local radOk=true
		for _,i in ipairs(TERRAIN) do
			local verts=meshData[i][2]
			local r=0
			for k=1,#verts,3 do
				local rr=math.sqrt((verts[k]/10000)^2+(verts[k+2]/10000)^2)
				if rr>r then r=rr end
			end
			if r>TerrainPure.radius[i]+0.005 or TerrainPure.radius[i]-r>0.05 then radOk=false;print("  radius",i,r,TerrainPure.radius[i]) end
		end
		check(radOk,"terrain: radius constants bound every Mesh48..53 vertex within 0.05 stud")

		local plan=TerrainPure.plan(src)
		local counts={}
		for _,p in ipairs(plan) do counts[p[1]]=(counts[p[1]] or 0)+1 end
		check(#plan==36 and TerrainPure.lastSkipped.court==16 and TerrainPure.lastSkipped.camera==15 and #TerrainPure.extra==15,
			("terrain: 52 rows -> drop 16 court + 15 camera-side, keep 21, add 15 re-coordinated backdrop rows = %d"):format(#plan))
		check(counts[48]==8 and counts[49]==8 and counts[50]==1 and counts[51]==1 and counts[52]==5 and counts[53]==13,
			"terrain: all six Mesh48..53 types placed (48x8, 49x8, 50x1, 51x1, 52x5, 53x13)")
		local courtHits,frontHits,vertsChecked=0,0,0
		for _,p in ipairs(plan) do
			local id,x,z,angle,scale=p[1],p[2],p[4],p[5],p[6]
			local verts=meshData[id][2]
			local cf=R.CFrame.Angles(0,math.rad(angle),0)
			for k=1,#verts,3 do
				local v=cf*R.Vector3.new(verts[k]/10000*scale,verts[k+1]/10000*scale,verts[k+2]/10000*scale)
				local wx,wz=v.X+x,v.Z+z
				vertsChecked+=1
				if math.abs(wx)<=69 and math.abs(wz)<=37 then courtHits+=1 end
				if wz>37 then frontHits+=1 end
			end
		end
		check(courtHits==0 and frontHits==0,("terrain: %d transformed vertices — 0 inside court |x|<=69,|z|<=37 and 0 on +Z camera side z>37"):format(vertsChecked))
		local bad,why=TerrainPure.plan({{48,32,.14,-12,18,.86}})
		check(#bad==15 and TerrainPure.lastSkipped.court==1,"terrain: a Solaris court-inside row (48 at 32,-12) is rejected by the planner")
	end)
	if not ok then check(false,"terrain planning block errored: "..tostring(err)) end
end

--============================================================ mocked Roblox objects
local function newFactory()
	local factory={registry={},failClone=false}
	function factory.newMeshPart()
		local p={ClassName="MeshPart",Name="MeshPart",Anchored=false,CanCollide=true,CanTouch=true,CanQuery=true,CastShadow=true,
			Material=nil,Color=nil,Size=R.Vector3.new(0,0,0),CFrame=R.CFrame.new(),Parent=nil,destroyed=false}
		function p:IsA(k) return k=="MeshPart" or k=="BasePart" or k=="Instance" end
		function p:Destroy()
			if self.destroyed then error("double destroy") end
			self.destroyed=true;self.Parent=nil
		end
		function p:Clone()
			if factory.failClone then return nil end
			local q=table.clone(p)
			q.destroyed=false;q.Parent=nil
			factory.registry[#factory.registry+1]=q
			return q
		end
		factory.registry[#factory.registry+1]=p
		return p
	end
	function factory.makeAsset(opts)
		opts=opts or {}
		local log={editableCreated=0,destroyed=0,fixedCreated=0,fixedDestroyed=0,parts=0,staticBaked=0,verts=0,tris=0,colors=0,setColors=0}
		local asset={}
		if not opts.noCreate then
			asset.CreateEditableMesh=function()
				log.editableCreated+=1
				if opts.throwCreate then error("API removed on this client") end
				if opts.budgetNil then return nil end
				local m={verts=0,tris=0,colors=0,setColors=0,destroyed=false}
				function m:AddColor(c,a) assert(c~=nil and a==1); self.colors+=1;log.colors+=1;return self.colors end
				function m:AddVertex(v) assert(v~=nil); self.verts+=1;log.verts+=1;return self.verts end
				function m:AddTriangle(a,b,c)
					assert(type(a)=="number" and type(b)=="number" and type(c)=="number","triangle index not number")
					assert(a~=b and b~=c and a~=c,"degenerate triangle")
					assert(a>=1 and b>=1 and c>=1 and a<=self.verts and b<=self.verts and c<=self.verts,"vertex index out of range")
					self.tris+=1;log.tris+=1;return self.tris
				end
				function m:SetFaceColors(f,cols)
					assert(f>=1 and f<=self.tris and type(cols)=="table" and cols[1] and cols[1]==cols[2] and cols[2]==cols[3],"face colours")
					self.setColors+=1;log.setColors+=1
				end
				function m:Destroy()
					if self.destroyed then error("double destroy") end
					self.destroyed=true;log.destroyed+=1
				end
				return m
			end
		end
		if not opts.noStatic then
			asset.CreateDataModelContentAsync=function(_,content)
				assert(content~=nil)
				if opts.staticFail then error("static bake unsupported") end
				if opts.staticDenied then return R.Enum.CreateContentResult.StorageLimitExceeded,nil end
				log.staticBaked+=1
				return R.Enum.CreateContentResult.Success,{kind="baked",source=content}
			end
		end
		if not opts.noFixed then
			asset.CreateEditableMeshAsync=function(_,content,params)
				log.fixedCreated+=1
				assert(content~=nil and type(params)=="table" and params.FixedSize==true)
				if opts.fixedNil then return nil end
				local f={destroyed=false,content=content}
				function f:Destroy()
					if self.destroyed then error("double destroy fixed") end
					self.destroyed=true;log.fixedDestroyed+=1
				end
				return f
			end
		end
		asset.CreateMeshPartAsync=function(_,content,fidelity)
			if opts.partFail then error("CreateMeshPartAsync exploded") end
			log.parts+=1
			local part=factory.newMeshPart()
			part.content=content;part.fidelity=fidelity
			return part
		end
		return asset,log
	end
	return factory
end

local function assetEnv(asset,warns)
	return {
		game={GetService=function(_,k) if k=="AssetService" then return asset end error(k) end},
		Vector3=R.Vector3,CFrame=R.CFrame,Color3=R.Color3,Enum=R.Enum,
		Content={fromObject=function(o) return {kind="Content",object=o} end},
		task={wait=function() end,spawn=function(f) f() end},
		warn=function(m) warns[#warns+1]=tostring(m) end,print=function() end,
	}
end

--============================================================ 3) BlenderAssets build paths
do
	local ok,err=pcall(function()
		local factory=newFactory()
		-- static bake
		local asset,log=factory.makeAsset({})
		local warns={}
		local A=loadModule("src/BlenderAssets.luau",assetEnv(asset,warns))
		local info,why=A.build(meshData[50],{name="TestStatic"})
		check(info~=nil and info.mode=="static","assets: static bake path (CreateDataModelContentAsync) returns an info table")
		check(info and info.stats.vertices==472 and info.stats.triangles==876 and log.colors==12 and log.verts==472 and log.tris==876 and log.setColors==876,
			"assets: Mesh50 fills 12 colours, 472 vertices, 876 triangles with face colours")
		check(log.editableCreated==1 and log.destroyed==1 and log.staticBaked==1 and log.parts==1 and #A.keepAlive==0,
			"assets: static bake destroys the source EditableMesh right away (0 editable meshes kept, 0 fixed copies)")
		local p=info and info.part
		check(p and p.Anchored==true and p.CanCollide==false and p.CanTouch==false and p.CanQuery==false and p.CastShadow==false,
			"assets: baked MeshPart is Anchored with CanCollide/CanTouch/CanQuery/CastShadow false")
		check(p and p.Name=="TestStatic" and math.abs(p.CFrame.Position.Y-7.4)<1e-3 and math.abs(p.Size.Y-14.8)<1e-3 and math.abs(p.Size.X-12)<1e-3,
			"assets: scale 1 keeps Solaris Mesh50 bounds (12x14.8x12, centre y 7.4, bottom y 0)")
		-- fixed bake (static missing)
		local asset2,log2=factory.makeAsset({noStatic=true})
		local A2=loadModule("src/BlenderAssets.luau",assetEnv(asset2,{}))
		local info2,why2=A2.build(meshData[49],{name="TestFixed",height=5})
		check(info2~=nil and info2.mode=="fixed" and log2.fixedCreated==1 and log2.fixedDestroyed==1 and log2.destroyed==1 and #A2.keepAlive==0,
			"assets: fixed-size bake (CreateEditableMeshAsync FixedSize=true) used when static bake is missing; both meshes destroyed")
		check(info2 and math.abs(info2.size.Y-5)<1e-3 and math.abs(info2.size.X-5*11.54/4.24)<0.02,
			"assets: opts.height normalises Mesh49 to 5 studs tall (width scales with it)")
		-- static throws -> fixed
		local asset3,log3=factory.makeAsset({staticFail=true})
		local A3=loadModule("src/BlenderAssets.luau",assetEnv(asset3,{}))
		local info3=A3.build(meshData[50],{})
		check(info3~=nil and info3.mode=="fixed" and log3.fixedCreated==1,"assets: a throwing static bake falls back to the fixed-size bake")
		-- static denied (storage limit) -> fixed
		local asset4,log4=factory.makeAsset({staticDenied=true})
		local A4=loadModule("src/BlenderAssets.luau",assetEnv(asset4,{}))
		local info4=A4.build(meshData[50],{})
		check(info4~=nil and info4.mode=="fixed","assets: a non-Success CreateDataModelContentAsync result falls back to the fixed-size bake")
		-- plain Solaris path
		local asset5,log5=factory.makeAsset({noStatic=true,noFixed=true})
		local A5=loadModule("src/BlenderAssets.luau",assetEnv(asset5,{}))
		local info5=A5.build(meshData[50],{})
		check(info5~=nil and info5.mode=="plain" and #A5.keepAlive==1 and log5.destroyed==0,
			"assets: with no bake API the Solaris plain path works and keeps its EditableMesh alive")
		-- budget exhausted (nil EditableMesh)
		local asset6,log6=factory.makeAsset({budgetNil=true})
		local A6=loadModule("src/BlenderAssets.luau",assetEnv(asset6,{}))
		local info6,why6=A6.build(meshData[50],{})
		check(info6==nil and tostring(why6):find("memory budget")~=nil and log6.parts==0 and #A6.keepAlive==0,
			"assets: nil EditableMesh (memory budget) returns nil + reason, no MeshPart")
		-- CreateEditableMesh throws
		local asset7,log7=factory.makeAsset({throwCreate=true})
		local A7=loadModule("src/BlenderAssets.luau",assetEnv(asset7,{}))
		local info7,why7=A7.build(meshData[50],{})
		check(info7==nil and tostring(why7):find("API removed")~=nil,"assets: throwing CreateEditableMesh returns nil + reason")
		-- API missing
		local A8=loadModule("src/BlenderAssets.luau",assetEnv({},{}))
		local info8,why8=A8.build(meshData[50],{})
		check(info8==nil and tostring(why8):find("API unavailable")~=nil,"assets: missing EditableMesh API returns nil + reason")
		-- CreateMeshPartAsync fails (all paths)
		local asset9,log9=factory.makeAsset({partFail=true})
		local A9=loadModule("src/BlenderAssets.luau",assetEnv(asset9,{}))
		local info9,why9=A9.build(meshData[50],{})
		check(info9==nil and tostring(why9):find("CreateMeshPartAsync failed")~=nil and log9.destroyed==1 and #A9.keepAlive==0,
			"assets: CreateMeshPartAsync failure destroys the EditableMesh and returns nil + reason")
	end)
	if not ok then check(false,"BlenderAssets block errored: "..tostring(err)) end
end

--============================================================ cast/terrain module environments
local function meshRequire(capture,index) return luau.load(fs.readFile("src/blender/Mesh"..index..".luau"))() end

local function castEnv(asset,Assets,warns)
	local capture={requested={}}
	local folder={}
	function folder:WaitForChild(n) return {index=tonumber(n:match("Mesh(%d+)"))} end
	local rs={}
	function rs:WaitForChild(n)
		if n=="BlenderAssets" then return "BlenderAssets" end
		if n=="BlenderMeshes" then return folder end
		error("unexpected RS child "..tostring(n))
	end
	local env={
		game={GetService=function(_,k)
			if k=="ReplicatedStorage" then return rs end
			if k=="AssetService" then return asset end
			if k=="HttpService" then return {JSONDecode=function(_,s) return serde.decode("json",s) end} end
			error(k)
		end},
		require=function(m)
			if m=="BlenderAssets" then return Assets end
			if type(m)=="table" and m.index then table.insert(capture.requested,m.index);return meshRequire(capture,m.index) end
			error("require "..tostring(m))
		end,
		Vector3=R.Vector3,CFrame=R.CFrame,Color3=R.Color3,Enum=R.Enum,
		Content={fromObject=function(o) return {kind="Content",object=o} end},
		task={wait=function() end,spawn=function(f) f() end},
		warn=function(m) warns[#warns+1]=tostring(m) end,print=function() end,
	}
	return env,capture
end

local function fakeActorModel()
	local pivot={Name="Pivot",ClassName="Part"}
	function pivot:IsA(k) return k=="BasePart" or k=="Part" end
	local piece={Name="Piece",ClassName="Part"}
	function piece:IsA(k) return k=="BasePart" or k=="Part" end
	function piece:Destroy() self.dead=true end
	local aura={Name="ShadowAura",ClassName="Part"}
	function aura:IsA(k) return k=="BasePart" or k=="Part" end
	function aura:Destroy() error("ShadowAura must stay") end
	local model={Name="ROLLY",ClassName="Model",PrimaryPart=pivot,children={pivot,piece,aura}}
	function model:GetPivot() return R.CFrame.new(3,1,2) end
	function model:GetChildren() return self.children end
	return model,piece,aura,pivot
end

--============================================================ 4) BlenderCast (BASTION / LUMI)
do
	local ok,err=pcall(function()
		local factory=newFactory()
		-- success path
		local asset,log=factory.makeAsset({})
		local warns={}
		local Assets=loadModule("src/BlenderAssets.luau",assetEnv(asset,warns))
		local env,capture=castEnv(asset,Assets,warns)
		local Cast=loadModule("src/BlenderCast.luau",env)
		local state=Cast.start()
		check(Cast.state(state,"BASTION")=="ready" and Cast.state(state,"LUMI")=="ready","cast: BASTION and LUMI hero meshes load (static bake)")
		check(capture.requested[1]==42 and capture.requested[2]==41,"cast: builds Mesh42 TERRAGON (BASTION) then Mesh41 LUMION (LUMI)")
		check(log.parts==2 and log.staticBaked==2 and log.editableCreated==2 and log.destroyed==2 and log.fixedCreated==0 and #warns==0,
			"cast: two static-baked MeshParts, both source EditableMeshes destroyed, no warnings")
		check(math.abs(state.BASTION.size.Y-10)<1e-3 and math.abs(state.LUMI.size.Y-10)<1e-3,
			"cast: both hero meshes are normalised to 10 studs tall at model scale 1")
		local m,piece,aura,pivot=fakeActorModel()
		local part=Cast.install(state,"BASTION",m)
		check(part~=nil and part.Parent==m and part.Name=="Blender_BASTION" and piece.dead==true and aura.dead==nil and pivot.dead==nil,
			"cast: install clones the Blender mesh into the actor model and strips basic pieces (keeps PrimaryPart and ShadowAura)")
		check(part and part.Anchored==true and part.CastShadow==true and part.CanCollide==false and part.CanTouch==false and part.CanQuery==false,
			"cast: installed hero MeshPart is Anchored with CanCollide/CanTouch/CanQuery false and CastShadow=true (hero shadow fix)")
		local expected=(R.CFrame.new(3,1,2)*state.BASTION.offset).Position
		check(part and (part.CFrame.Position-expected).Magnitude<1e-3 and math.abs(part.CFrame.Position.Y-(1+5))<1e-3,
			"cast: hero mesh stands on the pivot (centre +5 studs above the model origin)")
		-- clone failure -> fallback status + warning
		factory.failClone=true
		local m2,piece2=fakeActorModel()
		for i=#warns,1,-1 do warns[i]=nil end
		local part2=Cast.install(state,"LUMI",m2)
		check(part2==nil and Cast.state(state,"LUMI")=="fallback" and #warns>=1 and warns[1]:find("EVO | MESH")~=nil and piece2.dead==nil,
			"cast: clone failure returns nil, logs [EVO | MESH] and keeps the basic model")
		factory.failClone=false

		-- nil EditableMesh budget
		local warnsB={}
		local assetB=factory.makeAsset({budgetNil=true})
		local AssetsB=loadModule("src/BlenderAssets.luau",assetEnv(assetB,warnsB))
		local envB=castEnv(assetB,AssetsB,warnsB)
		local CastB=loadModule("src/BlenderCast.luau",envB)
		local stateB=CastB.start()
		check(CastB.state(stateB,"BASTION")=="fallback" and CastB.state(stateB,"LUMI")=="fallback"
			and #warnsB==2 and warnsB[1]:find("EVO | MESH")~=nil and warnsB[1]:find("BASTION")~=nil and warnsB[2]:find("LUMI")~=nil,
			"cast: nil EditableMesh (phone memory budget) falls back for both roles with [EVO | MESH] warnings")
		local mB,pieceB=fakeActorModel()
		check(CastB.install(stateB,"BASTION",mB)==nil and pieceB.dead==nil,"cast: install is a no-op after a fallback (basic model kept)")
		-- API missing
		local warnsC={}
		local envC=castEnv({},AssetsB,warnsC)
		local CastC=loadModule("src/BlenderCast.luau",envC)
		local stateC=CastC.start()
		check(CastC.state(stateC,"BASTION")=="fallback" and CastC.state(stateC,"LUMI")=="fallback" and #warnsC==2,"cast: missing EditableMesh API falls back for both roles with warnings")
		-- CreateMeshPartAsync failure
		local warnsD={}
		local assetD,logD=factory.makeAsset({partFail=true})
		local AssetsD=loadModule("src/BlenderAssets.luau",assetEnv(assetD,warnsD))
		local CastD=loadModule("src/BlenderCast.luau",castEnv(assetD,AssetsD,warnsD))
		local stateD=CastD.start()
		check(CastD.state(stateD,"BASTION")=="fallback" and CastD.state(stateD,"LUMI")=="fallback" and #warnsD==2 and logD.destroyed==2,
			"cast: CreateMeshPartAsync failure falls back for both roles and still destroys the source EditableMeshes")
	end)
	if not ok then check(false,"BlenderCast block errored: "..tostring(err)) end
end

--============================================================ 5) RUBIT kept on RubitVisual (rig + pose)
do
	local ok,err=pcall(function()
		local dataRaw=fs.readFile("src/RubitMeshData.luau")
		local warns={}
		local made=0
		local asset={
			CreateEditableMesh=function()
				local n=0
				local m={}
				function m:AddVertex() n+=1;return n end
				function m:AddColor() return 1 end
				function m:AddTriangle() return 1 end
				function m:SetFaceColors() end
				function m:Destroy() end
				return m
			end,
			CreateMeshPartAsync=function()
				made+=1
				local p={}
				function p:Clone() local q=table.clone(p);function q.Destroy() end;return q end
				function p:Destroy() end
				return p
			end,
		}
		local env={task=task,warn=function(m) warns[#warns+1]=tostring(m) end,print=function() end,
			game={GetService=function(_,k) assert(k=="AssetService");return asset end},
			Vector3=R.Vector3,Vector2=R.Vector2,CFrame=R.CFrame,Color3=R.Color3,Enum=R.Enum,Content={fromObject=function(o) return o end}}
		local Visual=luau.load(fs.readFile("src/RubitVisual.luau"),{environment=env,injectGlobals=true})()
		local data=luau.load(dataRaw)()
		local s=Visual.start(data,"RUBIT")
		task.wait(.5)
		check(s.status=="ready" and #s.pieces==#data.groups and #data.groups==9 and made==9 and #warns==0,
			"RUBIT: RubitVisual still rigs all 9 Blender groups (pose animation kept)")
		local envNil={task=task,warn=function(m) warns[#warns+1]=tostring(m) end,print=function() end,
			game={GetService=function(_,k) assert(k=="AssetService");return {CreateEditableMesh=function() return nil end} end},
			Vector3=R.Vector3,Vector2=R.Vector2,CFrame=R.CFrame,Color3=R.Color3,Enum=R.Enum,Content={fromObject=function(o) return o end}}
		local VisualNil=luau.load(fs.readFile("src/RubitVisual.luau"),{environment=envNil,injectGlobals=true})()
		warns={}
		local sNil=VisualNil.start(data,"RUBIT")
		task.wait(.05)
		check(sNil.status=="fallback" and warns[1] and warns[1]:find("EVO | MESH")~=nil,"RUBIT: nil EditableMesh falls back to the basic model with [EVO | MESH]")
	end)
	if not ok then check(false,"RUBIT block errored: "..tostring(err)) end
end

--============================================================ 6) BlenderTerrain runtime (36 clones)
local function terrainEnv(asset,Assets,warns,target)
	local capture={}
	local folder={}
	function folder:WaitForChild(n) return {index=tonumber(n:match("Mesh(%d+)"))} end
	local rs={}
	function rs:WaitForChild(n)
		if n=="BlenderAssets" then return "BlenderAssets" end
		if n=="BlenderMeshes" then return folder end
		error("unexpected RS child "..tostring(n))
	end
	local objects={}
	local env={
		game={GetService=function(_,k)
			if k=="ReplicatedStorage" then return rs end
			if k=="AssetService" then return asset end
			if k=="HttpService" then return {JSONDecode=function(_,s) return serde.decode("json",s) end} end
			error(k)
		end},
		require=function(m)
			if m=="BlenderAssets" then return Assets end
			if type(m)=="table" and m.index then return meshRequire(capture,m.index) end
			error("require "..tostring(m))
		end,
		Instance={new=function(class)
			local o={ClassName=class,Name="",Parent=nil}
			objects[#objects+1]=o
			return o
		end},
		workspace=target,
		Vector3=R.Vector3,CFrame=R.CFrame,Color3=R.Color3,Enum=R.Enum,
		Content={fromObject=function(o) return {kind="Content",object=o} end},
		task={wait=function() end,spawn=function(f) f() end},
		warn=function(m) warns[#warns+1]=tostring(m) end,print=function() end,
	}
	return env,objects
end

do
	local ok,err=pcall(function()
		local factory=newFactory()
		local asset,log=factory.makeAsset({})
		local warns={}
		local Assets=loadModule("src/BlenderAssets.luau",assetEnv(asset,warns))
		local target={Name="Workspace"}
		local env,objects=terrainEnv(asset,Assets,warns,target)
		local Terrain=loadModule("src/BlenderTerrain.luau",env)
		local state=Terrain.start(nil,target)
		check(state.status=="ready" and state.placed==36 and #warns==0,"terrain runtime: 36 Blender terrain MeshParts placed with no warnings")
		check(state.built[48]==8 and state.built[49]==8 and state.built[50]==1 and state.built[51]==1 and state.built[52]==5 and state.built[53]==13,
			"terrain runtime: built counts per mesh (48x8, 49x8, 50x1, 51x1, 52x5, 53x13)")
		check(log.staticBaked==6 and log.editableCreated==6 and log.destroyed==6,"terrain runtime: 6 mesh types built once each, every source EditableMesh destroyed (static bake)")
		local folders,placed,badFlag,badName,clonesByIndex=0,0,0,0,{}
		local templatesDestroyed=0
		for _,o in ipairs(objects) do if o.ClassName=="Folder" and o.Name=="BlenderTerrain" then folders+=1;state.folder=o end end
		for _,p in ipairs(factory.registry) do
			if p.Parent==state.folder then
				placed+=1
				if not (p.Anchored==true and p.CastShadow==false and p.CanCollide==false and p.CanTouch==false and p.CanQuery==false) then badFlag+=1 end
				local idx=tonumber(tostring(p.Name):match("Terrain(%d+)"))
				if not idx then badName+=1 else clonesByIndex[idx]=(clonesByIndex[idx] or 0)+1 end
			elseif p.destroyed and tostring(p.Name):find("BlenderTerrain") then
				templatesDestroyed+=1
			end
		end
		check(folders==1 and state.folder.Parent==target and placed==36,"terrain runtime: clones live under one Workspace.BlenderTerrain folder (36 parts)")
		check(badFlag==0 and badName==0,"terrain runtime: every terrain MeshPart is Anchored, CanCollide/CanTouch/CanQuery/CastShadow false and named Terrain<index>")
		check(clonesByIndex[48]==8 and clonesByIndex[49]==8 and clonesByIndex[50]==1 and clonesByIndex[51]==1 and clonesByIndex[52]==5 and clonesByIndex[53]==13
			and templatesDestroyed==6,"terrain runtime: per-index clone counts match the plan and 6 templates are destroyed after cloning")
		-- spot-check transforms: Mesh50 at (-104,.37,-2.6) angle 0 scale .91 ; Mesh53 extra at (0,-5.9,-68) angle 30 scale 1.07
		local p50,p53
		for _,p in ipairs(factory.registry) do
			if p.Parent==state.folder and p.Name=="Terrain50" then p50=p end
			if p.Parent==state.folder and p.Name=="Terrain53" and p.CFrame.Position.Y<-5 then
				-- the extra crag at (0,-5.9,-68)
				local want=R.CFrame.new(0,-5.9,-68)*R.CFrame.Angles(0,math.rad(30),0)
				local c=R.Vector3.new(-0.15125,-9.47055,0.5502)*1.07
				local pos=(want*R.CFrame.new(c)).Position
				if (p.CFrame.Position-pos).Magnitude<1e-3 then p53=p end
			end
		end
		check(p50 and (p50.CFrame.Position-R.Vector3.new(-104,0.37+7.4*0.91,-2.6)).Magnitude<1e-3
			and math.abs(p50.Size.Y-14.8*0.91)<1e-3,
			"terrain runtime: Mesh50 clone sits at (-104, 0.37, -2.6) scaled 0.91 with its 14.8-stud height")
		check(p53~=nil,"terrain runtime: the re-coordinated Mesh53 crag clone is rotated 30deg at (0, -5.9, -68)")

		-- budget exhausted -> skips with warnings, no parts
		local warnsN={}
		local assetN=factory.makeAsset({budgetNil=true})
		local AssetsN=loadModule("src/BlenderAssets.luau",assetEnv(assetN,warnsN))
		local envN=terrainEnv(assetN,AssetsN,warnsN,{Name="Workspace"})
		local TerrainN=loadModule("src/BlenderTerrain.luau",envN)
		local stateN=TerrainN.start(nil,{Name="Workspace"})
		local warned=0
		for _,w in ipairs(warnsN) do if w:find("EVO | MESH") and w:find("terrain Mesh") then warned+=1 end end
		check(stateN.placed==0 and warned==6 and next(stateN.failed)~=nil,
			"terrain runtime: nil EditableMesh (memory budget) skips all 6 meshes with [EVO | MESH] warnings and places 0 parts")
	end)
	if not ok then check(false,"BlenderTerrain block errored: "..tostring(err)) end
end

--============================================================ 7) mocked SiegeClient integration
local function newBlenderClient(asset,Assets,Cast,Terrain)
	local all={}
	local function create(class)
		local q={Name=class,ClassName=class,InputBegan=signal(),InputEnded=signal(),Abs=true,
			Activated=signal(),AbsolutePosition=R.Vector2.new(8,410),AbsoluteSize=R.Vector2.new(120,120),attrs={}}
		function q:Destroy() self.dead=true;self.Parent=nil end
		function q:GetChildren() local out={} for _,v in ipairs(all) do if not v.dead and v.Parent==self then out[#out+1]=v end end return out end
		function q:IsA(k) return self.ClassName==k or k=="BasePart" and self.ClassName=="Part" end
		function q:FindFirstChildOfClass(k) for _,v in ipairs(self:GetChildren()) do if v:IsA(k) then return v end end end
		function q:PivotTo(c) self.cf=c end
		function q:GetPivot() return self.cf or R.CFrame.new() end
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
	local rs={}
	function rs:WaitForChild(n)
		if n=="SiegeWire" then return wire end
		return n
	end
	local run={Heartbeat=signal(),RenderStepped=signal()}
	local uis={TouchEnabled=false,KeyboardEnabled=true,InputBegan=signal(),InputEnded=signal(),InputChanged=signal(),
		WindowFocusReleased=signal(),LastInputTypeChanged=signal()}
	function uis:IsKeyDown(k) return false end
	local stage={ShieldBlue=create("Part"),ShieldAmber=create("Part"),Beacon={Standard=create("Part")}}
	function stage:WaitForChild(n) return self[n] end
	function stage.Beacon:WaitForChild(n) return self[n] end
	local workspace={CurrentCamera={},SiegeStage=stage,WaitForChild=function(self,n) return self[n] end,
		FindFirstChild=function(self,n) return self[n] end}
	local store,writes={},{}
	local lighting=setmetatable({},{__index=function(_,k) return store[k] end,
		__newindex=function(_,k,v) writes[k]=(writes[k] or 0)+1;store[k]=v end})
	local services={Players=players,ReplicatedStorage=rs,RunService=run,UserInputService=uis,
		TweenService={Create=function() return {Play=function() end} end},Debris={AddItem=function() end},Lighting=lighting}
	local LP=require("./src/LightingPhase")
	local env={
		workspace=workspace,
		game={GetService=function(_,k) return assert(services[k],k) end},
		os={clock=function() return 0 end},
		Instance={new=create},
		TweenInfo={new=function() return {} end},
		require=function(k)
			if k=="Siege" then return require("./src/Siege") end
			if k=="LightingPhase" then return LP end
			if k=="Arena" then return require("./src/Arena") end
			if k=="RubitVisual" then return {start=function() return {status="fallback"} end,install=function() return nil end} end
			if k=="RubitMeshData" then return {} end
			if k=="BlenderCast" then return Cast end
			if k=="BlenderTerrain" then return Terrain end
			error(tostring(k))
		end,
	}
	for _,k in ipairs({"CFrame","Vector3","Vector2","Color3","Enum","UDim","UDim2"}) do env[k]=R[k] end
	luau.load(fs.readFile("src/SiegeClient.luau"),{environment=env,injectGlobals=true})()
	local c={all=all,state=state,writes=writes,store=store,workspace=workspace}
	function c:tick(n) for _=1,n do run.RenderStepped:fire(.05) end end
	return c
end

local function actorRow(over)
	local a={id=1,team=-1,role="RUBIT",bot=false,x=0,z=0,fx=1,fz=0,hp=1000,max=1000,respawn=0,ult=false,safe=false,swing=0,
		stats={hero=0,core=0,hold=0,heal=0,ko=0,dead=0}}
	for k,v in pairs(over or {}) do a[k]=v end
	return a
end
local function snapshot(actors)
	return {epoch=1,mode="play",t=10,left=350,ot=false,open=0,breach=0,blue=2100,amber=2100,blueTakes=0,amberTakes=0,
		flag={team=0,p=0,ready=0,contested=false},actors=actors,decoys={},events={},me=1,team=-1,charge=0,q=0,e=0}
end

do
	local ok,err=pcall(function()
		-- working asset service: Blender hero meshes are installed and terrain is placed client-side
		local factory=newFactory()
		local asset,log=factory.makeAsset({})
		local warns={}
		local Assets=loadModule("src/BlenderAssets.luau",assetEnv(asset,warns))
		local Cast=loadModule("src/BlenderCast.luau",castEnv(asset,Assets,warns))
		local TEnv=terrainEnv(asset,Assets,warns,{})
		local Terrain=loadModule("src/BlenderTerrain.luau",TEnv)
		local Client=newBlenderClient(asset,Assets,Cast,Terrain)
		local placed=0
		for _,p in ipairs(factory.registry) do
			if p.Parent~=nil and p.Parent.Name=="BlenderTerrain" and p.Parent.Parent==Client.workspace and not p.destroyed then placed+=1 end
		end
		check(placed==36,"client: SiegeClient starts BlenderTerrain and clones 36 terrain MeshParts under Workspace.BlenderTerrain")
		Client.state.OnClientEvent:fire(snapshot({
			actorRow({id=1,team=-1,role="RUBIT",me=true,hp=1000,max=1000}),
			actorRow({id=2,team=-1,role="BASTION",hp=1300,max=1300}),
			actorRow({id=3,team=1,role="LUMI",hp=950,max=950,x=10}),
		}))
		Client:tick(2)
		local models=0
		for _,o in ipairs(Client.all) do if o.ClassName=="Model" then models+=1 end end
		local bPart,lPart
		for _,p in ipairs(factory.registry) do
			if not p.destroyed and p.Parent~=nil then
				if p.Name=="Blender_BASTION" then bPart=p end
				if p.Name=="Blender_LUMI" then lPart=p end
			end
		end
		local function piecesOf(model)
			local n=0
			if model then for _,ch in ipairs(model:GetChildren()) do if ch.Name=="Piece" then n+=1 end end end
			return n
		end
		check(models==3 and bPart~=nil and lPart~=nil,
			"client: BASTION and LUMI actors receive their Blender MeshParts (Blender_BASTION / Blender_LUMI)")
		check(piecesOf(bPart and bPart.Parent)==0 and piecesOf(lPart and lPart.Parent)==0 and bPart and lPart and bPart.CastShadow==true and lPart.CastShadow==true,
			"client: the basic A.actor pieces of BASTION/LUMI are stripped and the Blender hero parts have CastShadow=true (terrain stays false)")
		-- fallback client: nil EditableMesh budget keeps basic models
		local warnsF={}
		local assetF=factory.makeAsset({budgetNil=true})
		local AssetsF=loadModule("src/BlenderAssets.luau",assetEnv(assetF,warnsF))
		local CastF=loadModule("src/BlenderCast.luau",castEnv(assetF,AssetsF,warnsF))
		local TEnvF=terrainEnv(assetF,AssetsF,warnsF,{})
		local TerrainF=loadModule("src/BlenderTerrain.luau",TEnvF)
		local ClientF=newBlenderClient(assetF,AssetsF,CastF,TerrainF)
		ClientF.state.OnClientEvent:fire(snapshot({
			actorRow({id=1,team=-1,role="RUBIT"}),
			actorRow({id=2,team=-1,role="BASTION",hp=1300,max=1300}),
			actorRow({id=3,team=1,role="LUMI",hp=950,max=950,x=10}),
		}))
		ClientF:tick(2)
		local blenderParts,basicPieces=0,0
		for _,o in ipairs(ClientF.all) do
			if o.ClassName=="Model" and not o.dead then
				for _,ch in ipairs(o:GetChildren()) do
					if tostring(ch.Name):find("Blender_") then blenderParts+=1 end
					if ch.Name=="Piece" then basicPieces+=1 end
				end
			end
		end
		local meshWarns=0
		for _,w in ipairs(warnsF) do if w:find("EVO | MESH") and (w:find("BASTION") or w:find("LUMI")) then meshWarns+=1 end end
		check(blenderParts==0 and basicPieces>0 and meshWarns==2,
			"client: with nil EditableMesh the game still runs on basic actor models and logs two [EVO | MESH] hero warnings")
	end)
	if not ok then check(false,"SiegeClient integration block errored: "..tostring(err)) end
end

local passed,failed=0,0
for _,r in ipairs(results) do
	if r.ok then passed+=1;print("PASS "..r.name) else failed+=1;print("FAIL "..r.name) end
end
print(("PASS %d / %d Blender asset checks"):format(passed,passed+failed))
assert(failed==0,failed.." Blender asset checks failed")
