local RS=game:GetService("ReplicatedStorage")
local Players=game:GetService("Players")
local UIS=game:GetService("UserInputService")
local Run=game:GetService("RunService")
local Tween=game:GetService("TweenService")
local Debris=game:GetService("Debris")
local S=require(RS:WaitForChild("Siege"))
local A=require(RS:WaitForChild("Arena"))({Vector3=Vector3,CFrame=CFrame,Instance=Instance,Enum=Enum,Color3=Color3})
local Visual=require(RS:WaitForChild("RubitVisual"))
-- Optional Solaris lighting module: older builds or mock harnesses without it simply skip the sky cycle.
local LightingPhase=nil
do
	local ok,mod=pcall(function() return require(RS:WaitForChild("LightingPhase")) end)
	if ok and type(mod)=="table" and type(mod.phaseFor)=="function" and type(mod.apply)=="function" then LightingPhase=mod end
end
-- Optional Blender hero/terrain modules: older builds or mocked harnesses without them keep the basic models.
local BlenderCast=nil
do
	local ok,mod=pcall(function() return require(RS:WaitForChild("BlenderCast")) end)
	if ok and type(mod)=="table" and type(mod.start)=="function" and type(mod.install)=="function" then BlenderCast=mod end
end
local BlenderTerrain=nil
do
	local ok,mod=pcall(function() return require(RS:WaitForChild("BlenderTerrain")) end)
	if ok and type(mod)=="table" and type(mod.start)=="function" and type(mod.plan)=="function" then BlenderTerrain=mod end
end
-- Optional Unite-style VFX module (gold flag pillar, cyan hero range ring and aim arrow).
local UniteVfx=nil
do
	local ok,mod=pcall(function() return require(RS:WaitForChild("UniteVfx")) end)
	if ok and type(mod)=="function" then
		local ok2,vfx=pcall(mod,{Vector3=Vector3,CFrame=CFrame,Instance=Instance,Enum=Enum,Color3=Color3})
		if ok2 and type(vfx)=="table" and type(vfx.start)=="function" and type(vfx.update)=="function" then UniteVfx=vfx end
	end
end
-- Optional combat juice (hero contact shadows/dust, pooled hit flashes from snapshot events/core HP deltas).
local CombatVfx=nil
do
	local ok,mod=pcall(function() return require(RS:WaitForChild("CombatVfx")) end)
	if ok and type(mod)=="function" then
		local ok2,cv=pcall(mod,{Vector3=Vector3,CFrame=CFrame,Instance=Instance,Enum=Enum,Color3=Color3})
		if ok2 and type(cv)=="table" and type(cv.start)=="function" and type(cv.update)=="function" then CombatVfx=cv end
	end
end
-- Optional v5 competitive modules: shared kinetic hero animation, per-hero skill VFX + telegraphs, corner minimap.
local HeroAnim=nil
do
	local ok,mod=pcall(function() return require(RS:WaitForChild("HeroAnim")) end)
	if ok and type(mod)=="table" and type(mod.pose)=="function" then HeroAnim=mod end
end
-- Optional v7/v8 modular layered hero blueprint (HeroLayers contract + per-hero layered outfits:
-- RUBIT v7 skin/evolution, BASTION v8 volcanic golem, LUMI v8 celestial light bird). Each module is
-- an optional pcall load: older builds or mock harnesses without them keep the v6 visuals.
local HeroLayers=nil
do
	local okH,HL=pcall(function() return require(RS:WaitForChild("HeroLayers")) end)
	if okH and type(HL)=="table" then HeroLayers=HL end
end
local function layerModule(load)
	if not HeroLayers then return nil end
	local ok,mod=pcall(load)
	if not (ok and type(mod)=="function") then return nil end
	local ok2,inst=pcall(mod,{Vector3=Vector3,CFrame=CFrame,Instance=Instance,Enum=Enum,Color3=Color3},HeroLayers)
	if ok2 and type(inst)=="table" and type(inst.install)=="function" and type(inst.apply)=="function" and type(inst.pose)=="function" and type(inst.stageForCharge)=="function" then return inst end
	return nil
end
local RubitLayers=layerModule(function() return require(RS:WaitForChild("RubitLayers")) end)
local BastionLayers=layerModule(function() return require(RS:WaitForChild("BastionLayers")) end)
local LumiLayers=layerModule(function() return require(RS:WaitForChild("LumiLayers")) end)
local SkillVfx=nil
do
	local ok,mod=pcall(function() return require(RS:WaitForChild("SkillVfx")) end)
	if ok and type(mod)=="function" then
		local ok2,sv=pcall(mod,{Vector3=Vector3,CFrame=CFrame,Instance=Instance,Enum=Enum,Color3=Color3})
		if ok2 and type(sv)=="table" and type(sv.start)=="function" and type(sv.update)=="function" then SkillVfx=sv end
	end
end
local Minimap=nil
do
	local ok,mod=pcall(function() return require(RS:WaitForChild("Minimap")) end)
	if ok and type(mod)=="table" and type(mod.build)=="function" and type(mod.update)=="function" then Minimap=mod end
end
local lighting=nil
pcall(function() lighting=game:GetService("Lighting") end)
-- Bake the Blender hero meshes (BASTION=Mesh42 TERRAGON, LUMI=Mesh41 LUMION) and the 36 terrain
-- placements first: each temporary EditableMesh is destroyed right after its MeshPart is baked,
-- before RubitVisual's nine non-fixed EditableMeshes claim the editable memory budget.
local cast=BlenderCast and BlenderCast.start() or nil
local terrain=nil
if BlenderTerrain then
	local ok,built=pcall(function() return BlenderTerrain.start(nil,workspace) end)
	if ok then terrain=built end
end
local visual=Visual.start(require(RS:WaitForChild("RubitMeshData")),"RUBIT")
local vfx=nil
if UniteVfx then
	local ok,h=pcall(UniteVfx.start,workspace)
	if ok then vfx=h end
end
local combat=nil
if CombatVfx then
	local ok,h=pcall(CombatVfx.start,workspace)
	if ok then combat=h end
end
local skillFx=nil
if SkillVfx then
	local ok,h=pcall(SkillVfx.start,workspace)
	if ok then skillFx=h end
end
local wire=RS:WaitForChild("SiegeWire")
local remote,stream=wire:WaitForChild("Input"),wire:WaitForChild("State")
local localPlayer=Players.LocalPlayer
local C,V=CFrame.new,Vector3.new
local col=Color3.fromHex
local palette={[-1]="4EE6FF",[0]="FFC971",[1]="FF8A62"}
local roles={RUBIT="루빗",BASTION="돌가온",LUMI="빛모아"}
local skins={RUBIT="RUBBIT",BASTION="ROLLY",LUMI="PIP"}
local navy,white,muted="102637","EFF8FC","A6C3D2"
local clientWorld=Instance.new("Folder");clientWorld.Name="LocalSiegeActors";clientWorld.Parent=workspace
local flagParts=workspace:WaitForChild("SiegeStage"):WaitForChild("Beacon")
local standard=flagParts:WaitForChild("Standard")
local blueShield=workspace.SiegeStage:WaitForChild("ShieldBlue")
local amberShield=workspace.SiegeStage:WaitForChild("ShieldAmber")

local gui=Instance.new("ScreenGui")
gui.Name="EVO_FlagSiege";gui.ResetOnSpawn=false;gui.DisplayOrder=10
-- Keep the HUD inside the notch/home-indicator safe area on landscape phones and below the Roblox top bar.
gui.ScreenInsets=Enum.ScreenInsets.CoreUISafeInsets
gui.IgnoreGuiInset=false
gui.Parent=localPlayer:WaitForChild("PlayerGui")
local function place(o,x,y,w,h,anchor)
	o.Position=UDim2.fromScale(x,y);o.Size=UDim2.fromScale(w,h)
	if anchor then o.AnchorPoint=anchor end
	return o
end
local function rounded(o,n)
	local a=Instance.new("UICorner");a.CornerRadius=UDim.new(0,n or 11);a.Parent=o
end
-- Unite-style circular glass controls: full-radius UICorner (CornerRadius Scale=1) with a coloured UIStroke rim.
local function circle(o)
	local old=o:FindFirstChildOfClass("UICorner")
	if old then old:Destroy() end
	local a=Instance.new("UICorner");a.CornerRadius=UDim.new(1,0);a.Parent=o
	return a
end
local function stroke(o,hex,thick,trans)
	local s=Instance.new("UIStroke");s.Color=col(hex);s.Thickness=thick or 2;s.Transparency=trans or 0
	s.ApplyStrokeMode=Enum.ApplyStrokeMode.Border;s.Parent=o
	return s
end
local function panel(p,x,y,w,h,hex,a)
	local o=Instance.new("Frame");place(o,x,y,w,h);o.BorderSizePixel=0
	o.BackgroundColor3=col(hex or navy);o.BackgroundTransparency=a or 0;o.Parent=p;rounded(o)
	return o
end
local function text(p,str,x,y,w,h,options)
	options=options or {}
	local o=Instance.new(options.button and "TextButton" or "TextLabel")
	place(o,x,y,w,h,options.anchor);o.Text=str;o.TextColor3=col(options.fg or white)
	o.TextScaled=true;o.Font=options.regular and Enum.Font.Gotham or Enum.Font.GothamBold
	o.TextWrapped=true;o.BackgroundColor3=col(options.bg or navy)
	o.BackgroundTransparency=options.bg and (options.alpha or 0) or 1
	o.BorderSizePixel=0;o.Parent=p
	local lim=Instance.new("UITextSizeConstraint");lim.MinTextSize=7;lim.MaxTextSize=options.size or 22;lim.Parent=o
	if options.bg then rounded(o,options.radius) end
	if options.button then o.AutoButtonColor=false end
	return o
end
local function minSize(o,w,h)
	local c=Instance.new("UISizeConstraint");c.Name="MinSize";c.MinSize=Vector2.new(w,h);c.Parent=o
	return o
end
local function fmt(n)
	n=math.floor(tonumber(n) or 0)
	local s=tostring(math.abs(n))
	local out=(s:reverse():gsub("(%d%d%d)","%1,")):reverse()
	if out:sub(1,1)=="," then out=out:sub(2) end
	return (n<0 and "-" or "")..out
end
local touch=UIS.TouchEnabled and not UIS.KeyboardEnabled
local roleInfo={
	RUBIT={ko="루빗",tag="근거리 · 기동",desc="스피드 대시 · 잔상 유인",hue="B07CFF",base="543661",lit="6F4789"},
	BASTION={ko="돌가온",tag="탱커 · 방어",desc="밀어내기 · TERRAGON",hue="FF9B63",base="214E63",lit="2E6E8C"},
	LUMI={ko="빛모아",tag="원거리 · 지원",desc="범위 회복 · LUMION",hue="5BE5A3",base="255844",lit="33795E"},
}
local roleOrder={"RUBIT","BASTION","LUMI"}
local selectedRole="RUBIT"
local selectOpen,lobbyMode=false,false
local lobbyStatus="영웅을 고르고 플레이를 누르세요  ·  비공개 테스트 빌드"
-- Lobby / Title screen (shown on join and when returning via "로비로").
local landing=panel(gui,.5,.5,.89,.80,navy,.02);landing.AnchorPoint=Vector2.new(.5,.5);landing.Name="Lobby"
local cap=Instance.new("UISizeConstraint");cap.MaxSize=Vector2.new(960,560);cap.Parent=landing
stroke(landing,"E8C15A",2,.35)
local logo=text(landing,"EVO",.055,.045,.40,.235,{fg="E8C15A",size=54});logo.Name="LobbyLogo"
local kicker=text(landing,"A L P H A   0 . 5   /   F L A G   S I E G E",.055,.29,.60,.072,{fg="5DE8EF",size=13,regular=true});kicker.Name="LobbyKicker"
local subtitle=text(landing,"3v3 깃발 공성전 · Solaris Arena",.055,.372,.60,.11,{size=23});subtitle.Name="LobbySubtitle"
local heroBadge=panel(landing,.055,.505,.60,.205,"14344A",1);heroBadge.Name="HeroBadge";stroke(heroBadge,"E8C15A",2)
local badgeName=text(heroBadge,"",.025,.08,.36,.84,{fg="E8C15A",size=20});badgeName.Name="HeroBadgeName"
local badgeRole=text(heroBadge,"",.395,.06,.585,.88,{fg="FFE1A6",size=14,regular=true});badgeRole.Name="HeroBadgeRole"
local entryStatus=text(landing,lobbyStatus,.055,.73,.60,.10,{fg=muted,size=15,regular=true});entryStatus.Name="LobbyStatus"
local hint=text(landing,"3대3 · 6분 · 같은 서버 최대 6명, 빈 자리는 봇",.055,.855,.60,.08,{fg="7FA3B5",size=12,regular=true});hint.Name="LobbyHint"
local playButton=text(landing,"플레이",.675,.235,.28,.285,{button=true,bg="E8C15A",fg=navy,size=34,radius=14});playButton.Name="PlayButton";stroke(playButton,"FFE9A8",2);minSize(playButton,140,52)
local selectButton=text(landing,"캐릭터 선택",.675,.585,.28,.19,{button=true,bg="17616A",fg=white,size=20,radius=12});selectButton.Name="SelectButton";stroke(selectButton,"2CD7E8",2);minSize(selectButton,140,42)
-- Character Select overlay: 3 playable Blender 3D heroes (RUBIT, BASTION=Mesh42 TERRAGON, LUMI=Mesh41 LUMION).
local select=panel(gui,.5,.5,1,1,"061420",.25);select.AnchorPoint=Vector2.new(.5,.5);select.Visible=false;select.Name="CharacterSelect"
local selectCard=panel(select,.5,.5,.93,.90,navy,.02);selectCard.AnchorPoint=Vector2.new(.5,.5);selectCard.Name="SelectCard"
local selCap=Instance.new("UISizeConstraint");selCap.MaxSize=Vector2.new(960,560);selCap.Parent=selectCard
stroke(selectCard,"E8C15A",2,.35)
local selectTitle=text(selectCard,"캐릭터 선택",.035,.035,.52,.135,{fg="E8C15A",size=28});selectTitle.Name="SelectTitle"
local selectHint=text(selectCard,"영웅을 누르면 선택 후 바로 경기에 참가합니다",.035,.18,.70,.085,{fg=muted,size=13,regular=true});selectHint.Name="SelectHint"
local closeSelect=text(selectCard,"닫기",.85,.05,.115,.125,{button=true,bg="1C3B4E",fg=white,size=14,radius=10});closeSelect.Name="CloseSelect";minSize(closeSelect,60,32)
local picker={}
for i,name in ipairs(roleOrder) do
	local info=roleInfo[name]
	local card=text(selectCard,("%s  %s\n%s\n%s"):format(info.ko,name,info.tag,info.desc),.035+(i-1)*.318,.30,.295,.655,{button=true,bg=info.base,size=20,radius=14})
	card.Name="Join"..name;card.AutoButtonColor=false;stroke(card,info.hue,2)
	picker[name]=card
end
local hud=panel(gui,0,0,1,1,navy,1);hud.Visible=false
local blue=text(hud,"",.16,.015,.25,.081,{bg="154960",fg="BDF6FF",size=23})
local amber=text(hud,"",.59,.015,.25,.081,{bg="583A2E",fg="FFD0A5",size=23})
local clock=text(hud,"",.417,.015,.166,.081,{bg=navy,size=23})
-- Gold-rimmed navy capsules for the top score bar.
for _,o in ipairs({blue,amber,clock}) do circle(o);stroke(o,"E8C15A",2.5) end
local objective=text(hud,"",.2,.111,.6,.076,{bg="193847",fg="FFE1A6",size=24});objective.Name="Objective"
local objectiveBar=panel(hud,.27,.192,.46,.014,"285262")
local progressBar=panel(objectiveBar,0,0,0,1,"FECB78")
local hint=text(hud,"",.23,.221,.54,.057,{bg="142D3D",fg=muted,alpha=.19,size=16})
-- Bottom-centre status is kept clear of the right-hand touch cluster even at 667x375.
local own=text(hud,"",.275,.884,.36,.055,{bg=navy,size=18})
local life=panel(hud,.285,.943,.34,.020,"29495A")
local lifeFill=panel(life,0,0,1,1,"5BE5A3")
local death=text(hud,"",.27,.735,.38,.075,{bg=navy,fg="FFE5B4",size=20});death.Visible=false
local rules=text(hud,"WASD 이동 · Space 공격 · Q 대시 · E 역할 기술 · R 각성 · F 기지 집중",.13,.958,.74,.036,{size=13,fg=muted});rules.Visible=not touch
local result=panel(gui,.5,.50,.90,.78,navy,.01);result.AnchorPoint=Vector2.new(.5,.5);result.Visible=false;result.Name="Result"
local resultLimit=Instance.new("UISizeConstraint");resultLimit.MaxSize=Vector2.new(980,540);resultLimit.Parent=result
stroke(result,"E8C15A",2,.35)
local resultTitle=text(result,"",.055,.035,.40,.155,{size=34});resultTitle.Name="ResultTitle"
local resultMeta=text(result,"",.46,.045,.49,.135,{size=14,fg="C3DAEB"});resultMeta.Name="ResultMeta"
local summary=text(result,"",.055,.20,.89,.068,{size=13,fg="9FC3D6",regular=true});summary.Name="MatchSummary"
local mvpCard=panel(result,.055,.278,.89,.195,"132B40",1);mvpCard.Name="MvpCard";rounded(mvpCard,10);stroke(mvpCard,"E8C15A",2)
local mvpBadge=text(mvpCard,"MVP",.014,.16,.10,.68,{bg="E8C15A",fg=navy,size=17,radius=8});mvpBadge.Name="MvpBadge"
local mvpName=text(mvpCard,"",.125,.10,.40,.80,{size=19});mvpName.Name="MvpName"
local mvpStats=text(mvpCard,"",.535,.10,.45,.80,{size=12,fg="FFE1A6",regular=true});mvpStats.Name="MvpStats"
local statTitle=text(result,"",.055,.487,.89,.062,{size=13,fg="F7D4AD"});statTitle.Name="MyStatsTitle"
local cardKeys={"영웅 피해","기지 피해","깃발 유지","지원 회복"}
local cards={}
for i,n in ipairs(cardKeys) do
	cards[i]=text(result,n,.055+(i-1)*.226,.556,.212,.155,{size=15,bg="234356"})
	cards[i].Name="StatCard"..i
end
local again=text(result,"다시 경기",.16,.737,.36,.155,{button=true,bg="E8C15A",fg=navy,size=21,radius=12});again.Name="AgainButton";stroke(again,"FFE9A8",2);minSize(again,180,44)
local toLobby=text(result,"로비로",.56,.737,.28,.155,{button=true,bg="1C3B4E",fg=white,size=19,radius=12});toLobby.Name="LobbyButton";stroke(toLobby,"2CD7E8",2);minSize(toLobby,140,44)
local rank=text(result,"테스트 경기 · 랭크 점수는 반영되지 않습니다.",.16,.912,.68,.06,{size=11,fg=muted});rank.Name="RankNote"
local pad=panel(hud,.016,.640,.19,.296,"0E2C3D",.45)
local padAspect=Instance.new("UIAspectRatioConstraint");padAspect.AspectRatio=1;padAspect.Parent=pad
circle(pad);stroke(pad,"E8C15A",3)
local padRim=panel(pad,.055,.055,.89,.89,"2CD7E8",1)
padRim.Name="PadRim";circle(padRim);stroke(padRim,"2CD7E8",2,.35);padRim.Active=false
pad.Active=true -- TextLabel/Frame children otherwise pass the first touch to the 3D world and InputBegan never fires
local stickVisual=text(pad,"",.5,.5,.42,.42,{bg="8FE9F7",alpha=.35,anchor=Vector2.new(.5,.5),size=17})
circle(stickVisual);stroke(stickVisual,"52E8FF",2.5,.1)
stickVisual.Active=false
local touchButtons,touchPressed,buttonState={},{},{}
-- Unite-style circular glass buttons: fixed pixel diameters (true circles at every aspect ratio) with a
-- coloured rim. Anchored bottom-right: A big purple/gold attack, R magenta ult (gold ring when ready),
-- Q teal dash, E role-ringed skill, F amber siege button (visible only while a core is open).
local buttonStyle={
	A={base="5B2F86",lit="8E55D6",fg="FFFFFF",ring="E8C15A",ringW=4},
	Q={base="14636F",lit="1FA3B8",fg="FFFFFF",ring="2CD7E8",ringW=3},
	E={base="24406B",lit="3F6FA8",fg="FFFFFF",ring="B07CFF",ringW=3},
	R={base="3E1650",lit="7B2E9E",fg="FFFFFF",ring="C837D8",ringW=3},
	F={base="6E4420",lit="B87434",fg="FFE9C4",ring="FFB067",ringW=3},
}
local roleRing={RUBIT="B07CFF",BASTION="FF9B63",LUMI="5BE5A3"}
local function touchButton(k,label,x,y,d,size)
	local st=buttonStyle[k]
	local b=text(hud,label,x,y,1,1,{button=true,bg=st.base,alpha=.10,size=size or 17,anchor=Vector2.new(1,1)})
	b.Name="Action"..k;b.Visible=touch;b.Size=UDim2.fromOffset(d,d);minSize(b,d,d)
	circle(b);local rim=stroke(b,st.ring,st.ringW)
	touchButtons[k]=b;buttonState[k]={base=st.base,fg=st.fg,lit=st.lit,stroke=rim,ring=st.ring,ringW=st.ringW}
	return b
end
touchButton("A","공격",.985,.975,112,22)
touchButton("R","각성",.985,.655,80,18)
touchButton("F","기지",.985,.420,76,17)
touchButton("Q","대시",.800,.985,80,18)
touchButton("E","기술",.800,.700,80,18)
local function paint(k)
	local b=touchButtons[k];local s=buttonState[k]
	if not b or not s then return end
	local bg=touchPressed[k] and s.lit or s.base
	local fg=touchPressed[k] and "FFFFFF" or s.fg
	local bgc,fgc=col(bg),col(fg)
	if b.BackgroundColor3~=bgc then b.BackgroundColor3=bgc end
	if b.TextColor3~=fgc then b.TextColor3=fgc end
end
local function setButton(k,base,fg,label)
	local s=buttonState[k]
	if s.base~=base or s.fg~=fg then s.base=base;s.fg=fg end
	local b=touchButtons[k]
	if label and b.Text~=label then b.Text=label end
	paint(k)
end
local function setRing(k,hex,width)
	local s=buttonState[k]
	if not s or not s.stroke then return end
	if s.ring~=hex then s.ring=hex;s.stroke.Color=col(hex) end
	if s.ringW~=width then s.ringW=width;s.stroke.Thickness=width end
end
pad.Visible=touch
-- v5 corner minimap (top-left, child of HUD so it hides with the HUD; Frames only, no assets).
local minimap=nil
local minimapR={Instance=Instance,Color3=Color3,UDim2=UDim2,UDim=UDim,Vector2=Vector2,Enum=Enum}
if Minimap then
	local ok,h=pcall(Minimap.build,hud,minimapR)
	if ok then minimap=h end
end

local net,oldEpoch,meRole,heldTouch,stick,attack=false,nil,"RUBIT",nil,nil,false
local stickX,stickZ,sendTimer,lastX,lastZ,lastAttack=0,0,0,0,0,false
local actors,seenEvent={},0
local fxPulse={}
-- Solaris 0.7 sky phase state: written to Lighting only when the phase actually changes.
local lastPhase=nil
-- Solaris light streams (Workspace.SolarisStreams): collected once, then animated from snapshot time.
local streams=nil
local function collectStreams()
	if streams then return streams end
	local ok,folder=pcall(function() return workspace:FindFirstChild("SolarisStreams") end)
	if not ok or not folder then return nil end
	local list={}
	for _,s in ipairs(folder:GetChildren()) do
		if s:IsA("BasePart") then
			local baseY=s:GetAttribute("BaseY");local dropH=s:GetAttribute("DropH")
			if type(baseY)=="number" and type(dropH)=="number" and dropH>0 then
				local pos=s.Position
				list[#list+1]={part=s,x=pos.X,z=pos.Z+(s:GetAttribute("DirZ") or 0),baseY=baseY,dropH=dropH,
					phase=s:GetAttribute("Phase") or 0,speed=s:GetAttribute("Speed") or 6}
			end
		end
	end
	streams=list
	return list
end
local function direction()
	if not touch then
		local x=(UIS:IsKeyDown(Enum.KeyCode.D) and 1 or 0)-(UIS:IsKeyDown(Enum.KeyCode.A) and 1 or 0)
		local z=(UIS:IsKeyDown(Enum.KeyCode.S) and 1 or 0)-(UIS:IsKeyDown(Enum.KeyCode.W) and 1 or 0)
		return x,z
	end
	return stickX,stickZ
end
local function play() return type(net)=="table" and net.mode=="play" and net.me>0 end
local function send(key)
	if not play() then return end
	local x,z=direction()
	remote:FireServer("move",x,z,attack,key)
	lastX,lastZ,lastAttack,sendTimer=x,z,attack,0
end
local function resetInputs(notify)
	-- Single cleanup for death, match end, epoch change, focus loss and device switch so a held finger can never stick.
	local was=stick~=nil or heldTouch~=nil or attack or stickX~=0 or stickZ~=0
	stick=nil;heldTouch=nil;attack=false;stickX,stickZ=0,0
	for k in pairs(touchPressed) do touchPressed[k]=false;paint(k) end
	stickVisual.Position=UDim2.fromScale(.5,.5)
	if notify and was and play() then
		remote:FireServer("move",0,0,false);lastX,lastZ,lastAttack,sendTimer=0,0,false,0
	end
end
local function refreshSelection()
	local info=roleInfo[selectedRole]
	badgeName.Text=("%s  %s"):format(info.ko,selectedRole)
	badgeRole.Text=("%s\n%s"):format(info.tag,info.desc)
	badgeRole.TextColor3=col(info.hue)
	for name,card in pairs(picker) do
		local on=name==selectedRole
		local st=card:FindFirstChildOfClass("UIStroke")
		if st then st.Color=col(on and "E8C15A" or roleInfo[name].hue);st.Thickness=on and 4 or 2 end
		card.BackgroundColor3=col(on and roleInfo[name].lit or roleInfo[name].base)
	end
end
local function join(name)
	-- Existing server role claim flow: whitelist check here, then server S.claim / rematch sim reset.
	if type(name)~="string" or not S.roles[name] then return end
	meRole=name;selectedRole=name
	selectOpen=false;select.Visible=false
	refreshSelection()
	entryStatus.Text="참가 요청 중…"
	remote:FireServer("join",name)
end
for name,b in pairs(picker) do
	b.Activated:Connect(function() join(name) end)
end
playButton.Activated:Connect(function() join(selectedRole) end)
selectButton.Activated:Connect(function()
	if type(net)=="table" and landing.Visible then selectOpen=true;select.Visible=true;refreshSelection() end
end)
closeSelect.Activated:Connect(function() selectOpen=false;select.Visible=false end)
again.Activated:Connect(function() join(selectedRole) end)
toLobby.Activated:Connect(function()
	lobbyMode=true;selectOpen=false;select.Visible=false
	result.Visible=false;hud.Visible=false;landing.Visible=true
	entryStatus.Text=lobbyStatus
	refreshSelection()
end)
refreshSelection()
local function stickMove(pos)
	local middle=pad.AbsolutePosition+pad.AbsoluteSize/2
	local delta=Vector2.new(pos.X,pos.Y)-middle
	local radius=math.max(15,math.min(pad.AbsoluteSize.X,pad.AbsoluteSize.Y)*.38)
	local dead=radius*.16
	local mag=delta.Magnitude
	if mag<=dead then
		stickX,stickZ=0,0;stickVisual.Position=UDim2.fromScale(.5,.5);return
	end
	local scaled=math.clamp((mag-dead)/math.max(radius-dead,1),0,1)
	local ux,uz=delta.X/mag,delta.Y/mag
	stickX,stickZ=ux*scaled,uz*scaled
	stickVisual.Position=UDim2.fromScale(.5+stickX*.29,.5+stickZ*.29)
end
pad.InputBegan:Connect(function(i)
	if i.UserInputType~=Enum.UserInputType.Touch or not play() or stick then return end
	stick=i;stickMove(i.Position)
end)
-- Finger-id tracking: only the input object that started on the pad drives the stick, so a thumb on the
-- attack/skill buttons never steals, resets or fights the movement stick.
UIS.InputChanged:Connect(function(i) if i==stick then stickMove(i.Position) end end)
for _,k in ipairs({"Q","E","R","F"}) do
	touchButtons[k].Activated:Connect(function() send(k) end)
end
for _,k in ipairs({"A","Q","E","R","F"}) do
	local b=touchButtons[k]
	b.InputBegan:Connect(function(i)
		if i.UserInputType~=Enum.UserInputType.Touch and i.UserInputType~=Enum.UserInputType.MouseButton1 then return end
		touchPressed[k]=true;paint(k)
	end)
	b.InputEnded:Connect(function(i)
		if touchPressed[k] then touchPressed[k]=false;paint(k) end
	end)
end
touchButtons.A.InputBegan:Connect(function(i)
	if i.UserInputType~=Enum.UserInputType.Touch or not play() then return end
	heldTouch=i;attack=true;touchPressed.A=true;paint("A");send()
end)
local pcActions={[Enum.KeyCode.Q]="Q",[Enum.KeyCode.E]="E",[Enum.KeyCode.R]="R",[Enum.KeyCode.F]="F"}
UIS.InputBegan:Connect(function(i,used)
	if used or not play() then return end
	if pcActions[i.KeyCode] then send(pcActions[i.KeyCode])
	elseif i.KeyCode==Enum.KeyCode.Space or i.UserInputType==Enum.UserInputType.MouseButton1 and not touch then attack=true;send() end
end)
UIS.InputEnded:Connect(function(i)
	if i==heldTouch then
		heldTouch=nil;attack=false;touchPressed.A=false;paint("A");send()
	end
	if (i.KeyCode==Enum.KeyCode.Space or i.UserInputType==Enum.UserInputType.MouseButton1 and not touch) and heldTouch==nil then
		attack=false;send()
	end
	if i==stick then
		stick=nil;stickX,stickZ=0,0;stickVisual.Position=UDim2.fromScale(.5,.5);send()
	end
end)
UIS.WindowFocusReleased:Connect(function() resetInputs(true) end)

local function bill(parent,str,w,h,alt)
	local b=Instance.new("BillboardGui");b.Size=UDim2.fromOffset(w,h);b.StudsOffsetWorldSpace=V(0,alt,0)
	b.AlwaysOnTop=true;b.LightInfluence=0;b.MaxDistance=172;b.Parent=parent
	local label=text(b,str,0,0,1,1,{size=16});label.TextStrokeTransparency=.38
	return b,label
end
local flagBill,flagLabel=bill(standard,"깃발",158,37,3.2)
-- v6: hero feet rest exactly on the 0.17 lane cobble top (v5 floated at 0.36 for the 9-10 stud giants).
local HERO_GROUND=0.17
-- v7: with the layered blueprint loaded, RUBIT keeps its Blender rig at ULT (the ULT outfit adds the
-- shadow rabbit stand, horned crown, violet awakening tint and double ring aura instead of swapping
-- to the dark placeholder model); decoys still use that placeholder. Without the module every
-- actor falls back to the exact v6 path.
local function rubitDark(a)
	if a.role~="RUBIT" then return false end
	if a.decoy==true then return true end
	if a.ult==true then return RubitLayers==nil end
	return nil -- v6 parity: a.ult or a.decoy returned nil for falsy snapshot rows
end
-- v7/v8 layer stage sync + pose helpers shared by the render loop for all three heroes.
local function layerStage(r,a)
	local wantStage=r.layerMod.stageForCharge(a.charge or 0,a.ult==true)
	if r.layers.stage~=wantStage or r.layers.skin==nil then
		if r.layerMod==RubitLayers then pcall(RubitLayers.apply,r.layers,r.layers.skin or "classic",wantStage)
		else pcall(r.layerMod.apply,r.layers,r.layers.skin or "classic",wantStage) end
	end
end
local function layerPose(r,basis,animT,moving,punch,pose)
	if r.layerMod==RubitLayers then RubitLayers.pose(r.layers,basis,r.scale,animT,moving,punch,pose)
	elseif r.layerMod==BastionLayers then BastionLayers.pose(r.layers,basis,r.scale,animT,moving,punch,pose)
	elseif r.layerMod==LumiLayers then LumiLayers.pose(r.layers,basis,r.scale,animT,moving,punch,pose)
	else r.layerMod.pose(r.layers,basis,r.scale,animT,moving,punch,pose) end
end
local function visualActor(a,x,z)
	local dark=rubitDark(a)
	local m=A.actor(skins[a.role],dark and 15 or 1,dark)
	local meshes,castReady,bodyPart=nil,false,nil
	if a.role=="RUBIT" then
		if not dark then meshes=Visual.install(visual,m) end
	elseif cast then
		bodyPart=BlenderCast.install(cast,a.role,m)
		castReady=BlenderCast.state(cast,a.role)=="ready"
	end
	local scale=S.roles[a.role].scale*(a.ult and 1.12 or .95)
	m:ScaleTo(scale)
	local root=m.PrimaryPart
	-- v6 true-MOBA proportions: hero meshes are 6.35 (RUBIT) / 10 (Blender Mesh41/Mesh42) studs tall at
	-- scale 1, so the team halo radius and the overhead nameplate height follow that scaled mesh height
	-- instead of the raw scale number (which is now ~0.33-0.49).
	local meshH=a.role=="RUBIT" and 6.35 or 10
	local assist=A.disc(m,"TeamHalo",palette[a.team],0,-.18,0,math.clamp(meshH*scale*.30,.8,1.5),.12,true)
	assist.Transparency=.47
	local alt=meshH*scale+0.85
	local overhead,tag=bill(root,"",113,33,alt)
	local hpBg=panel(overhead,.11,.73,.78,.18,"1C2A38")
	local fill=panel(hpBg,0,0,1,1,palette[a.team])
	tag.Position=UDim2.fromScale(0,0);tag.Size=UDim2.fromScale(1,.69)
	m:PivotTo(C(x,HERO_GROUND,z));m.Parent=clientWorld
	-- v7/v8 layered outfits: RUBIT rides its nine-group rig (meshes), BASTION/LUMI ride the single
	-- baked Blender MeshPart (bodyPart = Blender_BASTION / Blender_LUMI, matching body.groups[1]).
	local layers,layerMod=nil,nil
	if meshes and RubitLayers and not dark then
		layerMod=RubitLayers
		local stage=RubitLayers.stageForCharge(a.charge or 0,a.ult==true)
		local builtOk,built=pcall(RubitLayers.install,m,meshes,scale,C(x,HERO_GROUND,z),{skin=RubitLayers.DEFAULT_SKIN,stage=stage})
		if builtOk and type(built)=="table" then layers=built else warn("[EVO | LAYERS] RUBIT layers skipped: "..tostring(built)) end
	elseif bodyPart and a.role=="BASTION" and BastionLayers then
		layerMod=BastionLayers
		local stage=BastionLayers.stageForCharge(a.charge or 0,a.ult==true)
		local builtOk,built=pcall(BastionLayers.install,m,{bodyPart},scale,C(x,HERO_GROUND,z),{skin=BastionLayers.DEFAULT_SKIN,stage=stage})
		if builtOk and type(built)=="table" then layers=built else warn("[EVO | LAYERS] BASTION layers skipped: "..tostring(built)) end
	elseif bodyPart and a.role=="LUMI" and LumiLayers then
		layerMod=LumiLayers
		local stage=LumiLayers.stageForCharge(a.charge or 0,a.ult==true)
		local builtOk,built=pcall(LumiLayers.install,m,{bodyPart},scale,C(x,HERO_GROUND,z),{skin=LumiLayers.DEFAULT_SKIN,stage=stage})
		if builtOk and type(built)=="table" then layers=built else warn("[EVO | LAYERS] LUMI layers skipped: "..tostring(built)) end
	end
	local tintParts={}
	if meshes then for _,row in ipairs(meshes) do if row.part then tintParts[#tintParts+1]=row.part end end
	elseif bodyPart then tintParts[1]=bodyPart end
	return {m=m,root=root,tag=tag,fill=fill,x=x,z=z,scale=scale,meshes=meshes,dark=dark,layers=layers,layerMod=layerMod,ultState=a.role=="RUBIT" and a.ult==true,meshStatus=visual.status,castReady=castReady,halo=assist,team=nil,fillFrac=1,tintParts=tintParts,swingSide=1,turn=0,fx=a.fx,fz=a.fz}
end
local function float(e)
	local p=A.part(clientWorld,"DamageAnchor",white,V(.1,.1,.1),C(e.x,3.4,e.z))
	p.Transparency=1
	local b,t=bill(p,e.k=="heal" and "+"..e.n or tostring(e.n),96,42,0)
	t.TextColor3=col(e.k=="heal" and "77FFAD" or e.k=="core" and "FFD472" or "FFF6E8")
	local set=Instance.new("UITextSizeConstraint");set.MinTextSize=16;set.MaxTextSize=32
	local pre=t:FindFirstChildOfClass("UITextSizeConstraint");if pre then pre:Destroy() end
	set.Parent=t
	Tween:Create(b,TweenInfo.new(.56,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{StudsOffsetWorldSpace=V(0,3.7,0)}):Play()
	Tween:Create(t,TweenInfo.new(.3,Enum.EasingStyle.Linear,Enum.EasingDirection.Out,0,false,.22),{TextTransparency=1,TextStrokeTransparency=1}):Play()
	Debris:AddItem(p,.58)
end
local function meRow(p) return p and p.actors and p.actors[p.me] end
local function show(p)
	local a=meRow(p)
	if p.mode~="play" and (stick or attack or heldTouch) then resetInputs(false) end
	local inLobby=p.mode=="lobby" or p.mode=="play" and not a or p.mode=="finish" and lobbyMode
	if not inLobby then selectOpen=false end
	landing.Visible=inLobby
	select.Visible=selectOpen
	hud.Visible=p.mode=="play" and a~=nil
	result.Visible=p.mode=="finish" and not lobbyMode
	if landing.Visible then
		local status
		if p.mode=="play" then
			local full=true
			for _,q in ipairs(p.actors) do if q.bot then full=false;break end end
			status=full and "현재 참가석이 꽉 찼어요." or "영웅을 골라 진행 중인 경기에 참가"
		else
			status=lobbyStatus
		end
		if entryStatus.Text~=status then entryStatus.Text=status end
	end
	blue.Text=("청록 기지  %d"):format(p.blue)
	amber.Text=("주황 기지  %d"):format(p.amber)
	local second=math.max(0,math.ceil(p.left))
	clock.Text=(p.ot and "연장  " or "")..("%d:%02d"):format(math.floor(second/60),second%60)
	local urgent=p.open~=0 and p.breach<=5
	if p.open~=0 then
		local side=p.open==-1 and "청록" or "주황"
		objective.Text=side.." 기지 보호막 해제  ·  "..math.ceil(p.breach).."초"..(urgent and "  !" or "")
		hint.Text=p.team==p.open and "기지를 지켜라" or "적 기지를 공격하라"
		progressBar.Size=UDim2.fromScale(math.clamp(p.breach/S.rules.breach,0,1),1)
		progressBar.BackgroundColor3=col(urgent and "FF6A4D" or palette[-p.open])
		flagLabel.Text="공성 진행"
	elseif p.flag.ready>0 then
		objective.Text="깃발 등장  ·  "..math.ceil(p.flag.ready).."초"
		hint.Text="중앙 광장으로 이동";flagLabel.Text="대기"
		progressBar.Size=UDim2.fromScale(0,1)
	else
		local rem=math.max(1,math.ceil(S.rules.hold-p.flag.p))
		objective.Text=p.flag.contested and "깃발 경합  ·  카운트 정지" or p.flag.p>0 and ("깃발 점령까지 "..rem.."초") or "중앙 깃발을 확보하라"
		hint.Text=p.ot and "연장전: 다음 깃발을 점령하면 승리" or "상대를 원 밖으로 밀어내면 점령이 이어집니다."
		flagLabel.Text=p.flag.contested and "경합" or p.flag.p>0 and tostring(rem) or "깃발"
		progressBar.Size=UDim2.fromScale(math.clamp(p.flag.p/S.rules.hold,0,1),1)
		progressBar.BackgroundColor3=col(p.flag.contested and "E3A857" or palette[p.flag.team])
	end
	local objectiveColor=col(urgent and "FFA66B" or "FFE1A6")
	if objective.TextColor3~=objectiveColor then objective.TextColor3=objectiveColor end
	standard.Color=col(p.open~=0 and palette[-p.open] or palette[p.flag.team])
	flagBill.Enabled=p.mode=="play"
	blueShield.Transparency=p.open==-1 and 1 or .74
	amberShield.Transparency=p.open==1 and 1 or .74
	if a then
		meRole=a.role
		local ownText=("%s  %d/%d   ·   각성 %d%%"):format(roles[a.role],a.hp,a.max,math.floor(p.charge))
		if own.Text~=ownText then own.Text=ownText end
		lifeFill.Size=UDim2.fromScale(math.clamp(a.hp/a.max,0,1),1)
		death.Visible=a.hp<=0
		local deathText="부활까지 "..math.ceil(a.respawn).."초"
		if death.Text~=deathText then death.Text=deathText end
		if a.hp<=0 and (stick or attack or heldTouch) then resetInputs(true) end
		setButton("Q",p.q>0 and "16303F" or "14636F",p.q>0 and muted or white,p.q>0 and ("대시\n"..math.ceil(p.q)) or "대시")
		setRing("Q",p.q>0 and "2A4C5A" or "2CD7E8",p.q>0 and 2 or 3)
		setButton("E",p.e>0 and "16303F" or "24406B",p.e>0 and muted or white,p.e>0 and ("기술\n"..math.ceil(p.e)) or "기술")
		setRing("E",roleRing[a.role] or "B07CFF",3)
		if p.charge>=100 then setButton("R","8A5A16","FFE9A8","각성 가능");setRing("R","FFD35C",5)
		else setButton("R","3E1650",white,"각성\n"..math.floor(p.charge).."%");setRing("R","C837D8",3) end
	end
	touchButtons.F.Visible=touch and a~=nil and p.open==-p.team and p.team~=0
	if p.mode=="finish" then
		local side=p.winner==-1 and "청록 팀 승리" or p.winner==1 and "주황 팀 승리" or "무승부"
		resultTitle.Text=a and p.winner~=0 and (p.winner==p.team and "승리" or "패배") or side
		local won=a~=nil and p.winner~=0 and p.winner==p.team
		resultTitle.TextColor3=col(won and "8EFFE0" or p.winner==0 and "E8D8A8" or "FFD3B0")
		local reasons={core="기지 파괴",time="제한시간 · 남은 기지 체력",overtime="연장 · 깃발 점령",draw="연장 시간 종료"}
		resultMeta.Text=("%s  /  청록 %s : %s 주황"):format(reasons[p.reason] or "",tostring(p.blue or "—"),tostring(p.amber or "—"))
		resultMeta.TextColor3=col(p.winner==0 and "E8D8A8" or "C3DAEB")
		-- Match summary uses only real snapshot fields (team cores, flag captures, elapsed time).
		local secs=type(p.t)=="number" and p.t or 0
		summary.Text=("경기 요약  ·  기지 %s : %s  ·  깃발 점령 %d : %d  ·  경기 시간 %s"):format(tostring(p.blue or "—"),tostring(p.amber or "—"),p.blueTakes or 0,p.amberTakes or 0,("%02d:%02d"):format(math.floor(secs/60),math.floor(secs%60)))
		-- MVP: derived from snapshot actor stats on the winning side (both sides for a draw).
		-- contribution = hero damage + core damage + KO*100 + heal*0.5 + flag hold*20
		local mvp,best=nil,nil
		for _,q in ipairs(p.actors or {}) do
			local st=q.stats
			if type(st)=="table" and (p.winner==0 or q.team==p.winner) then
				local score=(st.hero or 0)+(st.core or 0)+(st.ko or 0)*100+(st.heal or 0)*.5+(st.hold or 0)*20
				if not best or score>best then mvp=q;best=score end
			end
		end
		if mvp then
			local st=mvp.stats
			local tagline=mvp.id==p.me and "  ·  나" or mvp.bot and "  ·  BOT" or ""
			mvpBadge.Visible=true
			mvpName.Text=("%s %s  ·  %s%s"):format(roles[mvp.role] or mvp.role,mvp.role,mvp.team==-1 and "청록" or "주황",tagline)
			mvpName.TextColor3=col(palette[mvp.team] or white)
			mvpStats.Text=("종합 기여 %s\n영웅 %s · 기지 %s · 처치 %d · 유지 %.1f초 · 회복 %s"):format(fmt(best),fmt(st.hero or 0),fmt(st.core or 0),math.floor(st.ko or 0),st.hold or 0,fmt(st.heal or 0))
		else
			mvpBadge.Visible=false
			mvpName.Text="MVP 집계 없음";mvpName.TextColor3=col(white)
			mvpStats.Text="이 스냅샷에 영웅 통계가 없습니다."
		end
		statTitle.Text=a and ("내 기록  ·  %s  ·  처치 %d / 쓰러짐 %d  ·  각성 %d%%"):format(roles[a.role],math.floor(a.stats.ko or 0),math.floor(a.stats.dead or 0),math.floor(p.charge or 0)) or "관전 결과 — 내 참가 기록 없음"
		local ns=a and {fmt(a.stats.hero or 0),fmt(a.stats.core or 0),("%.1f초"):format(a.stats.hold or 0),fmt(a.stats.heal or 0)} or {"—","—","—","—"}
		for i,b in ipairs(cards) do b.Text=cardKeys[i].."\n"..ns[i] end
	end

end
stream.OnClientEvent:Connect(function(p)
	if p.epoch~=oldEpoch then
		oldEpoch=p.epoch;seenEvent=0;lastPhase=nil
		lobbyMode=false;selectOpen=false;select.Visible=false
		resetInputs(false)
		for _,a in pairs(actors) do a.m:Destroy() end
		table.clear(actors);table.clear(fxPulse)
	end
	net=p;show(p)
	for _,e in ipairs(p.events) do
		if e.i>seenEvent then
			seenEvent=e.i
			if e.k=="hero" or e.k=="core" or e.k=="heal" then float(e) end
			if e.target and (e.k=="hero" or e.k=="dash" or e.k=="skill" or e.k=="ult") then
				local q=fxPulse[e.target] or {}
				if e.k=="hero" then q.hit=true;q.side=(((e.src or e.target or 0)%2)==0) and 1 or -1
				elseif e.k=="dash" then q.dash=true
				else q.cast=true end
				fxPulse[e.target]=q
			end
		end
	end
end)
-- Hybrid laptops/tablets: follow the last real input so touch controls appear on touch and the PC layout on keyboard.
-- Mouse input is deliberately ignored because Studio's Device Emulator converts mouse clicks into touches.
local function setTouchMode(on)
	if touch==on then return end
	touch=on
	resetInputs(false)
	pad.Visible=touch;rules.Visible=not touch
	for k in pairs(touchButtons) do touchButtons[k].Visible=touch end
	if touch then touchButtons.F.Visible=false end
	if type(net)=="table" then show(net) end
end
if UIS.LastInputTypeChanged then
	UIS.LastInputTypeChanged:Connect(function(inputType)
		if not UIS.TouchEnabled then return end
		if inputType==Enum.UserInputType.Touch then setTouchMode(true)
		elseif inputType==Enum.UserInputType.Keyboard and UIS.KeyboardEnabled then setTouchMode(false) end
	end)
end
remote:FireServer("hello")
local eye=nil
Run.RenderStepped:Connect(function(dt)
	sendTimer+=dt
	if play() then
		local x,z=direction()
		-- Send immediately when the stick/keys/attack actually change, otherwise a 0.22s keep-alive (server timeout 0.39s).
		if sendTimer>=.065 and (math.abs(x-lastX)>.02 or math.abs(z-lastZ)>.02 or attack~=lastAttack or sendTimer>=.22) then
			remote:FireServer("move",x,z,attack)
			lastX,lastZ,lastAttack,sendTimer=x,z,attack,0
		end
	elseif sendTimer>.22 then sendTimer=.22 end
	local p=net
	local center=V(0,0,0)
	if type(p)=="table" then
		if LightingPhase and lighting then
			local phase=LightingPhase.phaseFor(p.left,S.rules.duration,p.ot)
			if phase~=lastPhase then lastPhase=phase;LightingPhase.apply(lighting,phase,Color3) end
		end
		local list=streams or collectStreams()
		if list and #list>0 then
			local t=type(p.t)=="number" and p.t or 0
			for _,s in ipairs(list) do
				s.part.Position=V(s.x,s.baseY-((t*s.speed+s.phase)%s.dropH),s.z)
			end
		end
		local aliveIds={}
		local animT=type(p.t)=="number" and p.t or 0
		local deathTime=HeroAnim and HeroAnim.TIMING.death or 0.55
		local hitTime=HeroAnim and HeroAnim.TIMING.hit or 0.16
		local dashTime=HeroAnim and HeroAnim.TIMING.dash or 0.30
		local castTime=HeroAnim and HeroAnim.TIMING.cast or 0.34
		local riseTime=HeroAnim and HeroAnim.TIMING.rise or 0.46
		if p.mode~="lobby" then
			local mix=1-math.exp(-dt*19)
			for _,list in ipairs({p.actors,p.decoys}) do
				for _,a in ipairs(list) do
					local r=actors[a.id]
					local dark=rubitDark(a)
					local castReady=a.role~="RUBIT" and cast~=nil and BlenderCast.state(cast,a.role)=="ready"
					local dead=(a.hp or 0)<=0 and a.decoy~=true
					if r and (r.dark~=dark or r.ultState~=(a.role=="RUBIT" and a.ult==true) or a.role=="RUBIT" and not dark and visual.status=="ready" and r.meshStatus~="ready" or r.castReady~=castReady) then r.m:Destroy();r=nil end
					local keep=false
					if dead then
						fxPulse[a.id]=nil
						if r then
							r.deadAge=(r.deadAge or 0)+dt
							if r.deadAge<deathTime then keep=true end
						end
					else
						if not r then r=visualActor(a,a.x,a.z);r.riseAge=0;actors[a.id]=r end
						keep=true
					end
					if keep and r then
						aliveIds[a.id]=true
						local moving=false
						if not dead then
							moving=math.abs(a.x-r.x)+math.abs(a.z-r.z)>.16
							r.moving=moving
							r.x+=(a.x-r.x)*mix;r.z+=(a.z-r.z)*mix
							local nfx,nfz=a.fx or 1,a.fz or 0
							if r.fx and r.fz then
								local cross=r.fx*nfz-r.fz*nfx
								local rate=-(cross)/math.max(dt,1e-3)
								r.turn=(r.turn or 0)*(1-math.min(1,dt*9))+math.clamp(rate,-2.2,2.2)*math.min(1,dt*9)
							end
							r.fx,r.fz=nfx,nfz
							local swing=a.swing or 0
							if swing>0.001 and not r.swinging then r.swinging=true;r.swingSide=-(r.swingSide or -1) elseif swing<=0.001 then r.swinging=false end
							if r.riseAge then r.riseAge=r.riseAge+dt;if r.riseAge>=riseTime then r.riseAge=nil end end
							if r.hitAge then r.hitAge=r.hitAge+dt;if r.hitAge>=hitTime then r.hitAge=nil end end
							if r.dashAge then r.dashAge=r.dashAge+dt;if r.dashAge>=dashTime then r.dashAge=nil end end
							if r.castAge then r.castAge=r.castAge+dt;if r.castAge>=castTime then r.castAge=nil end end
							local q=fxPulse[a.id]
							if q then fxPulse[a.id]=nil;if q.hit then r.hitAge=0;r.hitSide=q.side or 1 end;if q.dash then r.dashAge=0 end;if q.cast then r.castAge=0 end end
						else
							r.moving=false
						end
						local punch=math.sin(math.pi*math.clamp((a.swing or 0)/.20,0,1))
						local pose=nil
						if HeroAnim then
							pose=HeroAnim.pose(a.role,animT,{moving=moving,speed=1,turn=r.turn or 0,swing=dead and 0 or (a.swing or 0),swingSide=r.swingSide or 1,dashAge=r.dashAge,hitAge=r.hitAge,hitSide=r.hitSide or 1,deadAge=r.deadAge,riseAge=r.riseAge,castAge=r.castAge,ult=a.ult==true and not dead})
						end
						if pose then
							local pos=V(r.x,HERO_GROUND+pose.y,r.z)
							local basis=CFrame.lookAt(pos,pos+V(a.fx or 1,0,a.fz or 0))*C(0,0,pose.z)*CFrame.Angles(pose.pitch,pose.yaw,pose.roll)
							if r.meshes then
								r.m:PivotTo(basis)
								Visual.pose(r.meshes,basis,r.scale,animT,moving,punch,pose)
								if r.layers and r.layerMod then
									-- evolution stage follows charge (Lv.1 -> Lv.5 -> Lv.9 -> ULT); rebuild only when the stage changes
									layerStage(r,a)
									layerPose(r,basis,animT,moving,punch,pose)
								end
							else
								local want=r.scale*pose.sy
								if math.abs((r.lastScale or r.scale)-want)>0.006 then r.lastScale=want;r.m:ScaleTo(want) end
								r.m:PivotTo(basis)
							end
						else
							local hop=moving and math.abs(math.sin(animT*9.5))*.24 or 0
							local pos=V(r.x,HERO_GROUND+hop,r.z)
							local basis=CFrame.lookAt(pos,pos+V(a.fx or 1,0,a.fz or 0))*C(0,.12*punch,-.29*punch)*CFrame.Angles(-.14*punch,0,0)
							r.m:PivotTo(basis)
							if r.meshes then Visual.pose(r.meshes,basis,r.scale,animT,moving,punch) end
							if r.layers and r.layerMod then
								-- BASTION / LUMI (single baked MeshPart): the layered outfit follows the same whole-model basis
								layerStage(r,a)
								layerPose(r,basis,animT,moving,punch,pose)
							end
						end
						local flash=r.hitAge~=nil
						if r.flashOn~=flash then
							r.flashOn=flash
							local tc=flash and Color3.new(1,.76,.66) or Color3.new(1,1,1)
							for _,part in ipairs(r.tintParts or {}) do
								-- layered base groups carry skin/awakening tints (moon ears, ULT violet body): keep those
								if not (r.layers and r.layers.saved and r.layers.saved[part.Name]) then part.Color=tc end
							end
						end
						local want=a.decoy and (a.team==p.team and "아군 잔상" or roles[a.role]) or roles[a.role]..(a.bot and "  BOT" or a.id==p.me and "  나" or "")
						if r.tag.Text~=want then r.tag.Text=want end
						if r.team~=a.team then r.team=a.team;r.tag.TextColor3=col(palette[a.team]) end
						local frac=math.clamp((a.hp or 0)/(a.max or 1),0,1)
						if r.fillFrac~=frac then r.fillFrac=frac;r.fill.Size=UDim2.fromScale(frac,1) end
					end
				end
			end
		end
		for id,r in pairs(actors) do if not aliveIds[id] then r.m:Destroy();actors[id]=nil end end
		if vfx then
			local hr=meRow(p)
			local hv=hr and actors[p.me]
			UniteVfx.update(vfx,{play=play(),t=animT,flag=p.flag,open=p.open,
				hero=hr and {x=hv and hv.x or hr.x,z=hv and hv.z or hr.z,fx=hr.fx,fz=hr.fz,role=hr.role,alive=hr.hp>0} or nil})
		end
		if combat then
			local feet={}
			if p.mode~="lobby" then
				for _,a in ipairs(p.actors or {}) do
					local r=actors[a.id]
					if r and a.hp>0 then feet[#feet+1]={x=r.x,z=r.z,team=r.team or a.team,moving=r.moving==true} end
				end
			end
			CombatVfx.update(combat,{play=play(),t=animT,dt=dt,epoch=p.epoch,
				actors=feet,events=p.events,blue=p.blue,amber=p.amber})
		end
		if skillFx then
			local hr=meRow(p)
			local hv=hr and actors[p.me]
			SkillVfx.update(skillFx,{play=play(),t=animT,dt=dt,epoch=p.epoch,me=p.me,charge=p.charge or 0,
				eReady=(p.e or 0)<=0,ultReady=(p.charge or 0)>=100,open=p.open or 0,
				actors=p.actors,events=p.events,
				hero=hr and {x=hv and hv.x or hr.x,z=hv and hv.z or hr.z,fx=hr.fx,fz=hr.fz,role=hr.role,alive=(hr.hp or 0)>0} or nil})
		end
		if minimap then pcall(Minimap.update,minimap,p,minimapR) end
		local a=meRow(p)
		if a and p.mode=="play" then
			local r=actors[p.me]
			center=V(math.clamp(r and r.x or a.x,-58,58),0,math.clamp(r and r.z or a.z,-26,26))
		end
	end
	local camera=workspace.CurrentCamera
	if camera then
		if camera.CameraType~=Enum.CameraType.Scriptable then camera.CameraType=Enum.CameraType.Scriptable end
		-- Widen the vertical FOV on portrait/narrow aspect ratios so the flag and hero stay in frame like on desktop.
		local fov=53
		local vp=camera.ViewportSize
		if vp and vp.Y>0 then
			local aspect=vp.X/vp.Y
			if aspect<1.25 then fov=math.clamp(math.deg(2*math.atan(math.tan(math.rad(53)/2)*1.25/math.max(aspect,.25))),53,78) end
		end
		if camera.FieldOfView~=fov then camera.FieldOfView=fov end
		eye=eye and eye:Lerp(center,1-math.exp(-dt*15)) or center
		local off=play() and (touch and V(0,49,34) or V(0,42,30)) or V(0,112,74)
		camera.CFrame=CFrame.lookAt(eye+off,eye);camera.Focus=C(eye)
	end
end)
