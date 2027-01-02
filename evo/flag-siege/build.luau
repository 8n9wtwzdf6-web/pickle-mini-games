local R=require("@lune/roblox")
local fs=require("@lune/fs")
local compiler=require("@lune/luau")
local A=require("./src/Arena")(R)
local S=require("./src/Siege")
local d=R.Instance.new("DataModel")
local function make(parent,class,name)
	local o=R.Instance.new(class);o.Name=name;o.Parent=parent;return o
end
local function script(parent,class,name)
	local src=fs.readFile("src/"..name..".luau")
	compiler.compile(src)
	local o=make(parent,class,name);o.Source=src;return o
end
local V,C=R.Vector3.new,R.CFrame.new
local w=d:GetService("Workspace");w.StreamingEnabled=false
local camera=make(w,"Camera","Camera");w.CurrentCamera=camera
camera.CFrame=R.CFrame.lookAt(V(0,112,74),V(0,0,0))
local LP=require("./src/LightingPhase")
local light=d:GetService("Lighting")
local sky1=LP.presets.sky1
light.Brightness=sky1.brightness;light.ClockTime=sky1.clockTime
light.Ambient=R.Color3.fromRGB(sky1.ambient[1],sky1.ambient[2],sky1.ambient[3])
light.OutdoorAmbient=R.Color3.fromRGB(sky1.outdoorAmbient[1],sky1.outdoorAmbient[2],sky1.outdoorAmbient[3])
light.GlobalShadows=true
-- Solaris 0.7 post-processing: exactly one Bloom and one ColorCorrection (clear any stale copies first).
for _,o in ipairs(light:GetChildren()) do
	if o:IsA("BloomEffect") or o:IsA("ColorCorrectionEffect") then o:Destroy() end
end
local bloom=make(light,"BloomEffect","SolarHalo")
bloom.Intensity=.28;bloom.Size=23;bloom.Threshold=1.12
local grade=make(light,"ColorCorrectionEffect","SolarisGrade")
grade.Saturation=.17;grade.Contrast=.075
-- Graphics polish (2026-01-01): built-in Sky / Atmosphere / Clouds / SunRaysEffect (no uploaded asset IDs;
-- the Sky keeps Roblox's default built-in skybox textures) + environment lighting scales.
-- Exactly one of each: clear stale copies first.
for _,o in ipairs(light:GetChildren()) do
	if o:IsA("Atmosphere") or o:IsA("Clouds") or o:IsA("Sky") or o:IsA("SunRaysEffect") then o:Destroy() end
end
local sky1p=LP.presets.sky1
local atm=make(light,"Atmosphere","SolarisAtmosphere")
atm.Density=sky1p.atmosphere.density;atm.Offset=sky1p.atmosphere.offset;atm.Haze=sky1p.atmosphere.haze;atm.Glare=sky1p.atmosphere.glare
atm.Color=R.Color3.fromRGB(sky1p.atmosphere.color[1],sky1p.atmosphere.color[2],sky1p.atmosphere.color[3])
atm.Decay=R.Color3.fromRGB(sky1p.atmosphere.decay[1],sky1p.atmosphere.decay[2],sky1p.atmosphere.decay[3])
local clouds=make(light,"Clouds","SolarisClouds")
clouds.Cover=sky1p.clouds.cover;clouds.Density=sky1p.clouds.density
clouds.Color=R.Color3.fromRGB(sky1p.clouds.color[1],sky1p.clouds.color[2],sky1p.clouds.color[3]);clouds.Enabled=true
local sky=make(light,"Sky","SolarisSky")
sky.CelestialBodiesShown=true;sky.StarCount=3000;sky.SunAngularSize=14;sky.MoonAngularSize=9
local rays=make(light,"SunRaysEffect","SolarRays")
rays.Intensity=sky1p.sunRays.intensity;rays.Spread=sky1p.sunRays.spread;rays.Enabled=sky1p.sunRays.intensity>0
light.EnvironmentDiffuseScale=sky1p.envDiffuse
light.EnvironmentSpecularScale=sky1p.envSpecular
pcall(function() light.Technology=R.Enum.Technology.Future end)
local stage=make(w,"Folder","SiegeStage")
local function slab(n,hex,x,z,length,width,top,depth,fx)
	return A.part(stage,n,hex,V(length,depth,width),C(x,top-depth/2,z),nil,fx)
end
slab("Floating foundation","7A5C43",0,0,148,84,-.56,3.4)
slab("Outer stone","C2A47B",0,0,146,82,-.31,.45)
slab("Walkable court edge","B08A5F",0,0,141.3,77.6,-.08,.25)
for x=-6,6 do
	for z=-3,3 do
		slab("Tessera",(x+z)%2==0 and "D8BE9A" or "C9AC84",x*10.6,z*10.5,10.42,10.33,0,.19)
	end
end
for _,sign in ipairs({-1,1}) do
	local color=sign==-1 and "41DDF5" or "FF9B63"
	slab("Side rim","C7A160",0,sign*39.2,144,3.4,.65,.8)
	slab("Rim conductor","2CD7E8",0,sign*37.9,140,.28,.24,.21,true)
	slab("End rim","C7A160",sign*71.4,0,3.5,78,.65,.8)
	slab("Rim conductor","2CD7E8",sign*69.7,0,.29,72,.24,.21,true)
	for i=-5,5 do
		local x=i*12
		slab("Side inlay",i==0 and "F0C14B" or "E3C27E",x,sign*24,5.8,.42,.07,.08,true)
	end
	for i=-3,3 do
		local n=i*10
		if i~=0 then
			A.part(stage,"Edge lantern","B98B4A",V(1.4,1.42,1.4),C(sign*70.6,1.42,n),"Ball")
			A.part(stage,"Edge ember",color,V(.68,.68,.68),C(sign*70.6,2.04,n),"Ball",true)
		end
	end
	local x=S.rules.coreX*sign
	A.disc(stage,"Base pad","CDB18A",x,.017,0,10.8,.055)
	A.ring(stage,color,x,.07,0,9.2,28,.32)
	A.disc(stage,"Core plinth","E2CFB0",x,.58,0,3.8,1.11)
	A.ring(stage,color,x,1.14,0,3.0,16,.42)
	for i=0,5 do
		local a=i*math.pi/3
		A.part(stage,"Core cradle",sign==-1 and "4FA9BC" or "C08455",V(.85,2.5,.91),
			C(x+math.cos(a)*2.7,1.62,math.sin(a)*2.7)*R.CFrame.Angles(0,a,0))
	end
	A.part(stage,"Core heart",color,V(2.9,3.2,2.9),C(x,2.56,0)*R.CFrame.Angles(.74,.6,.74),nil,true)
	local shield=A.part(stage,sign==-1 and "ShieldBlue" or "ShieldAmber",color,V(11.9,8.6,11.9),C(x,3.1,0),"Ball")
	shield.Material=R.Enum.Material.Glass;shield.Transparency=.74;shield.CastShadow=false
end
A.disc(stage,"Flag inlay","D6BC95",0,.025,0,9.6,.09)
A.ring(stage,"F0C14B",0,.084,0,S.rules.flagR,36,.28)
A.ring(stage,"2CD7E8",0,.067,0,10.4,36,.24)
local beacon=make(stage,"Folder","Beacon")
A.part(beacon,"Mast","E0B45C",V(.39,4.7,.39),C(0,2.45,0))
A.part(beacon,"Stand cap","FFD45E",V(.89,.89,.89),C(0,4.74,0),"Ball",true)
A.part(beacon,"Standard","F2B83F",V(2.7,1.59,.32),C(1.31,3.71,0)*R.CFrame.Angles(0,0,-.12),nil,true)
local Rim=require("./src/SolarisRim")(R)
Rim.build(w,A)
local rimParts=#w.SolarisRim:GetChildren()+#w.SolarisStreams:GetChildren()
-- Graphics polish: Unite-style floor overlay in its own Workspace.ArenaPolish folder (SiegeStage untouched).
local Polish=require("./src/ArenaPolish")(R)
local polishFolder,polishCount=Polish.build(w,A,S.rules)
-- v4 「쌍둥이 계곡 · 3레인 협곡 전장」 battlefield dressing (2027-01-02): three cobblestone lanes, the
-- central vertical river with the golden Flag Altar and two river boss pits, twin citadels, lane
-- turrets, four jungle quadrants and the outer canyon wall (replaces the v3 oval GardenArena).
local BT=require("./src/BlenderTerrain")
local Battlefield=require("./src/BattlefieldMap")(R)
local battlefieldFolder,battlefieldCount=Battlefield.build(w,A,S.rules,BT.plan())
local rs=d:GetService("ReplicatedStorage")
for _,n in ipairs({"Arena","RubitVisual","RubitMeshData","Siege","LightingPhase","UniteVfx","BlenderAssets","BlenderCast","BlenderTerrain","ArenaPolish","BattlefieldMap","CombatVfx","HeroAnim","SkillVfx","Minimap","HeroLayers","RubitLayers","BastionLayers","LumiLayers"}) do script(rs,"ModuleScript",n) end
-- Blender data modules (Solaris 0.7 Mesh41/42 heroes TERRAGON/LUMION + Mesh48..53 terrain), one-line JSON returns.
local blender=make(rs,"Folder","BlenderMeshes")
local meshNames={"Mesh41","Mesh42","Mesh48","Mesh49","Mesh50","Mesh51","Mesh52","Mesh53"}
for _,n in ipairs(meshNames) do
	local src=fs.readFile("src/blender/"..n..".luau")
	compiler.compile(src)
	local m=make(blender,"ModuleScript",n);m.Source=src
end
local pipe=make(rs,"Folder","SiegeWire")
make(pipe,"RemoteEvent","Input");make(pipe,"RemoteEvent","State")
local sp=make(d:GetService("StarterPlayer"),"StarterPlayerScripts","StarterPlayerScripts")
script(sp,"LocalScript","SiegeClient")
script(d:GetService("ServerScriptService"),"Script","SiegeServer")
local filename="EVO_Alpha_0.5_FlagSiege.rbxl"
local bytes=R.serializePlace(d);fs.writeFile(filename,bytes)
local reopened=R.deserializePlace(bytes)
local a=reopened:GetService("ReplicatedStorage")
local ws=reopened:GetService("Workspace")
assert(a.SiegeWire.Input:IsA("RemoteEvent") and a.SiegeWire.State:IsA("RemoteEvent"))
assert(ws.SiegeStage.Beacon.Standard.Anchored and ws.SiegeStage.ShieldBlue.Transparency>.7)
assert(a.Siege.Source==fs.readFile("src/Siege.luau") and a.RubitMeshData.Source==fs.readFile("src/RubitMeshData.luau"))
assert(reopened:GetService("ServerScriptService").SiegeServer.Source==fs.readFile("src/SiegeServer.luau"))
assert(reopened:GetService("StarterPlayer").StarterPlayerScripts.SiegeClient.Source==fs.readFile("src/SiegeClient.luau"))
assert(a.LightingPhase.Source==fs.readFile("src/LightingPhase.luau"))
assert(a.UniteVfx and a.UniteVfx:IsA("ModuleScript") and a.UniteVfx.Source==fs.readFile("src/UniteVfx.luau"))
for _,n in ipairs({"BlenderAssets","BlenderCast","BlenderTerrain"}) do assert(a[n] and a[n].Source==fs.readFile("src/"..n..".luau"),n) end
local blenderCount=0
for _,n in ipairs(meshNames) do
	assert(a.BlenderMeshes[n] and a.BlenderMeshes[n].Source==fs.readFile("src/blender/"..n..".luau"),n)
	blenderCount+=#a.BlenderMeshes[n].Source
end
local rl=reopened:GetService("Lighting")
local bloomCount,gradeCount=0,0
for _,o in ipairs(rl:GetChildren()) do
	if o:IsA("BloomEffect") then bloomCount+=1 elseif o:IsA("ColorCorrectionEffect") then gradeCount+=1 end
end
assert(bloomCount==1 and gradeCount==1 and rl.SolarHalo and rl.SolarisGrade and rl.GlobalShadows==true)
assert(ws.SolarisRim and ws.SolarisStreams and rimParts<=140)
-- Graphics polish asserts: sky stack, arena polish overlay, waterfall foam and mist emitters.
local function countChildren(parent,class) local n=0 for _,o in ipairs(parent:GetChildren()) do if o:IsA(class) then n+=1 end end return n end
assert(countChildren(rl,"Atmosphere")==1 and countChildren(rl,"Clouds")==1 and countChildren(rl,"Sky")==1 and countChildren(rl,"SunRaysEffect")==1,"sky stack unique")
assert(rl.SolarisAtmosphere and rl.SolarisClouds and rl.SolarisSky and rl.SolarRays,"sky stack names")
assert(rl.SolarisSky.SkyboxBk=="rbxasset://textures/sky/sky512_bk.tex" and rl.SolarisSky.CelestialBodiesShown==true,"sky defaults")
assert(math.abs(rl.SolarisAtmosphere.Density-sky1p.atmosphere.density)<1e-4 and rl.SolarisClouds.Enabled==true and math.abs(rl.SolarRays.Intensity-sky1p.sunRays.intensity)<1e-4,"sky1 initial")
assert(math.abs(rl.EnvironmentDiffuseScale-sky1p.envDiffuse)<1e-4 and math.abs(rl.EnvironmentSpecularScale-sky1p.envSpecular)<1e-4,"env scales")
assert(a.ArenaPolish and a.ArenaPolish.Source==fs.readFile("src/ArenaPolish.luau"),"ArenaPolish module")
assert(a.CombatVfx and a.CombatVfx.Source==fs.readFile("src/CombatVfx.luau"),"CombatVfx module")
-- v5 competitive upgrade modules: kinetic hero animation, per-hero skill VFX, corner minimap.
for _,n in ipairs({"HeroAnim","SkillVfx","Minimap","HeroLayers","RubitLayers","BastionLayers","LumiLayers"}) do assert(a[n] and a[n]:IsA("ModuleScript") and a[n].Source==fs.readFile("src/"..n..".luau"),"v5/v7/v8 module "..n) end
-- v7 modular layered hero blueprint: 6 fixed slots, classic/moonlight skins, Lv.1/5/9/ULT stages.
local hl=require("./src/HeroLayers")
local rlFactory=require("./src/RubitLayers")
local rl=rlFactory(R,hl)
local hlOk,hlErrs=hl.validate(rl.schema)
assert(hlOk,"HeroLayers contract invalid: "..tostring(hlErrs and hlErrs[1]))
assert(#hl.SLOTS==6 and #hl.STAGES==4 and #hl.ANCHORS==11,"HeroLayers slot/stage/anchor contract")
local lv1=rl.resolve({skin="classic",stage=1})
local ult=rl.resolve({skin="classic",stage="ult"})
local moon=rl.resolve({skin="moonlight",stage=1})
assert(#lv1.parts>0 and #ult.parts>#lv1.parts and #moon.parts>#lv1.parts,"v7 layer resolution grows with stage / skin")
local slotSeen={}
for _,p in ipairs(ult.parts) do slotSeen[p.slot]=true end
for _,slot in ipairs({"headgear","cape","shoes","weapon","aura"}) do assert(slotSeen[slot],"v7 ULT slot "..slot) end
-- v8: BASTION (Mesh42 TERRAGON) and LUMI (Mesh41 LUMION) join the HeroLayers blueprint; LUMI ULT nova contrast.
local bf=require("./src/BastionLayers")
local lf=require("./src/LumiLayers")
local bl,ll=bf(R,hl),lf(R,hl)
local blOk,blErrs=hl.validate(bl.schema)
assert(blOk,"BASTION HeroLayers contract invalid: "..tostring(blErrs and blErrs[1]))
local llOk,llErrs=hl.validate(ll.schema)
assert(llOk,"LUMI HeroLayers contract invalid: "..tostring(llErrs and llErrs[1]))
local v8counts={}
for _,m in ipairs({bl,ll}) do
	for _,skin in ipairs(m.SKINS) do
		local c1,c5,c9,cu=m.resolve({skin=skin,stage=1}),m.resolve({skin=skin,stage=5}),m.resolve({skin=skin,stage=9}),m.resolve({skin=skin,stage="ult"})
		assert(#c1.parts<#c5.parts and #c5.parts<#c9.parts and #c9.parts<#cu.parts,"v8 evolution growth "..m.NAME.."/"..skin)
		local seen={}
		for _,pt in ipairs(cu.parts) do seen[pt.slot]=true end
		for _,slot in ipairs({"headgear","cape","shoes","weapon","aura"}) do assert(seen[slot],"v8 ULT slot "..m.NAME.." "..slot) end
		v8counts[#v8counts+1]=m.NAME.."/"..skin.." "..#c1.parts.."->"..#c5.parts.."->"..#c9.parts.."->"..#cu.parts
	end
end
assert(bl.SKINS[2]=="magma_king" and ll.SKINS[2]=="aurora","v8 skins")
assert(bl.schema.body.groups[1]=="Blender_BASTION" and ll.schema.body.groups[1]=="Blender_LUMI","v8 body groups are the baked MeshPart names")
local sv=require("./src/SkillVfx")(R)
local ne=sv.descriptor("nova","LUMI",0,0,1,0)
local np=sv.geometry(ne,ne.dur*0.45)
local hasSap,hasTeal,hasGold,hasCyan=false,false,false,false
for _,pt in ipairs(np) do
	if pt.c=="1B2BA8" or pt.c=="2E1C8C" then hasSap=true end
	if pt.c=="0B6B66" then hasTeal=true end
	if pt.c=="FFE9A8" then hasGold=true end
	if pt.c=="7DE8FF" then hasCyan=true end
end
assert(#np<=sv.POOL_CELLS and hasSap and hasTeal and hasGold and hasCyan,"v8 LUMI nova contrast palette")
local polish=ws.ArenaPolish
assert(polish and polish:IsA("Folder"),"ArenaPolish folder")
local polishParts=0
for _,p in ipairs(polish:GetDescendants()) do
	if p:IsA("BasePart") then
		polishParts+=1
		assert(p.Anchored==true and p.CanCollide==false and p.CanTouch==false and p.CanQuery==false and p.CastShadow==false,"polish flags "..p.Name)
	end
end
assert(polishParts==polishCount and polishCount==Polish.TOTAL,"polish count "..polishParts)
assert(#ws.SiegeStage:GetDescendants()==347,"SiegeStage untouched")
-- BattlefieldMap v4 asserts: module shipped, every part anchored/collision-free/smooth, exact counts.
assert(a.BattlefieldMap and a.BattlefieldMap.Source==fs.readFile("src/BattlefieldMap.luau"),"BattlefieldMap module")
local bm=ws.BattlefieldMap
assert(bm and bm:IsA("Folder"),"BattlefieldMap folder")
local bmParts,bmByName,bmCast=0,{},0
for _,p in ipairs(bm:GetDescendants()) do
	if p:IsA("BasePart") then
		bmParts+=1
		bmByName[p.Name]=(bmByName[p.Name] or 0)+1
		if p.CastShadow then bmCast+=1 end
		assert(p.Anchored==true and p.CanCollide==false and p.CanTouch==false and p.CanQuery==false,"battlefield flags "..p.Name)
		assert(p.TopSurface==R.Enum.SurfaceType.Smooth and p.BottomSurface==R.Enum.SurfaceType.Smooth,"battlefield smooth "..p.Name)
	end
end
for _,g in ipairs(Battlefield.GROUPS) do local gf=bm:FindFirstChild(g) assert(gf and gf:IsA("Folder"),"battlefield group "..g) end
assert(bmParts==battlefieldCount and battlefieldCount==Battlefield.TOTAL,"battlefield count "..bmParts)
assert(bmCast==130 and bmCast<=Battlefield.MAX_SHADOW_CASTERS,"battlefield shadow casters "..bmCast)
for name,want in pairs(Battlefield.COUNTS) do assert((bmByName[name] or 0)==want,"battlefield count "..name.." "..tostring(bmByName[name])) end
for name in pairs(bmByName) do assert(Battlefield.COUNTS[name],"battlefield unknown name "..name) end
assert(#ws.SiegeStage:GetDescendants()==347 and #ws.ArenaPolish:GetDescendants()>0,"SiegeStage 347 untouched")
-- Court colourway: warm sunlit cream/sand floor tiles (no cold blue checkerboard left in SiegeStage).
local tesseraOk,rimOk=0,0
for _,p in ipairs(ws.SiegeStage:GetChildren()) do
	if p.Name=="Tessera" then
		local hex=string.format("%02X%02X%02X",math.floor(p.Color.R*255+.5),math.floor(p.Color.G*255+.5),math.floor(p.Color.B*255+.5))
		if hex=="D8BE9A" or hex=="C9AC84" then tesseraOk+=1 end
	elseif p.Name=="Side rim" or p.Name=="End rim" then
		if p.Color.R>0.6 and p.Color.G>0.5 then rimOk+=1 end
	end
end
assert(tesseraOk==91 and rimOk==4,"warm cream court "..tesseraOk.." rim "..rimOk)
local foamFolder=ws.SolarisFoam
assert(foamFolder and foamFolder:IsA("Folder"),"SolarisFoam folder")
local foamParts=0
for _,p in ipairs(foamFolder:GetChildren()) do
	if p:IsA("BasePart") then
		foamParts+=1
		assert(p.Anchored==true and p.CanCollide==false and p.CanTouch==false and p.CanQuery==false and p.CastShadow==false,"foam flags")
	end
end
assert(foamParts==9,"foam parts "..foamParts)
local mistCount,mistRate=0,0
for _,p in ipairs(ws.SolarisRim:GetDescendants()) do
	if p:IsA("ParticleEmitter") and p.Name=="MistEmitter" then mistCount+=1;mistRate+=p.Rate end
end
assert(mistCount==9 and mistRate<=80,"mist emitters "..mistCount.." rate "..mistRate)
print("PASS all scripts compiled and place reopened; Arena parts",#stage:GetDescendants(),"rim parts",rimParts,"foam parts",foamParts,"polish parts",polishParts,"battlefield parts",bmParts,"battlefield shadow casters",bmCast,"mist emitters",mistCount,"blender meshes",#meshNames,"mesh source bytes",blenderCount,"bytes",#bytes,"| v8 layers",table.concat(v8counts,", "))
