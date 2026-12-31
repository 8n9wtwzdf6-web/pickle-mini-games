local RS=game:GetService("ReplicatedStorage")
local Players=game:GetService("Players")
local UIS=game:GetService("UserInputService")
local Run=game:GetService("RunService")
local Tween=game:GetService("TweenService")
local Debris=game:GetService("Debris")
local S=require(RS:WaitForChild("Siege"))
local A=require(RS:WaitForChild("Arena"))({Vector3=Vector3,CFrame=CFrame,Instance=Instance,Enum=Enum,Color3=Color3})
local Visual=require(RS:WaitForChild("RubitVisual"))
local visual=Visual.start(require(RS:WaitForChild("RubitMeshData")),"RUBIT")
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
gui.Parent=localPlayer:WaitForChild("PlayerGui")
local function place(o,x,y,w,h,anchor)
	o.Position=UDim2.fromScale(x,y);o.Size=UDim2.fromScale(w,h)
	if anchor then o.AnchorPoint=anchor end
	return o
end
local function rounded(o,n)
	local a=Instance.new("UICorner");a.CornerRadius=UDim.new(0,n or 11);a.Parent=o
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
	return o
end
local touch=UIS.TouchEnabled and not UIS.KeyboardEnabled
local landing=panel(gui,.5,.5,.89,.80,navy,.02);landing.AnchorPoint=Vector2.new(.5,.5)
local cap=Instance.new("UISizeConstraint");cap.MaxSize=Vector2.new(960,560);cap.Parent=landing
local kicker=text(landing,"E V O   /   A L P H A   0 . 5",.07,.05,.86,.065,{fg="5DE8EF",size=22})
local title=text(landing,"깃발 공성전",.07,.12,.86,.19,{size=53})
text(landing,"깃발 6초 점령    ›    보호막 20초 해제    ›    기지 파괴",.07,.33,.86,.085,{fg="FFD68A",size=23})
text(landing,"3대3 · 6분   /   같은 서버에서 최대 6명, 빈 자리는 봇이 채웁니다.",.075,.44,.85,.09,{fg=muted,size=16,regular=true})
local picker={}
local roleLabels={RUBIT="루빗\n그림자 유인",BASTION="돌가온\n밀어내기",LUMI="빛모아\n팀 회복"}
for i,name in ipairs({"RUBIT","BASTION","LUMI"}) do
	picker[name]=text(landing,roleLabels[name],.053+(i-1)*.302,.58,.288,.225,{button=true,bg=({"543661","214E63","255844"})[i],size=23})
	picker[name].Name="Join"..name
end
local entryStatus=text(landing,"영웅을 선택하면 시작  ·  비공개 테스트 빌드",.07,.856,.86,.08,{fg=muted,size=16})
local hud=panel(gui,0,0,1,1,navy,1);hud.Visible=false
local blue=text(hud,"",.16,.015,.25,.081,{bg="154960",fg="BDF6FF",size=23})
local amber=text(hud,"",.59,.015,.25,.081,{bg="583A2E",fg="FFD0A5",size=23})
local clock=text(hud,"",.417,.015,.166,.081,{bg=navy,size=23})
local objective=text(hud,"",.2,.111,.6,.076,{bg="193847",fg="FFE1A6",size=24});objective.Name="Objective"
local objectiveBar=panel(hud,.27,.192,.46,.014,"285262")
local progressBar=panel(objectiveBar,0,0,0,1,"FECB78")
local hint=text(hud,"",.23,.221,.54,.057,{bg="142D3D",fg=muted,alpha=.19,size=16})
local own=text(hud,"",.30,.884,.39,.055,{bg=navy,size=18})
local life=panel(hud,.31,.943,.37,.020,"29495A")
local lifeFill=panel(life,0,0,1,1,"5BE5A3")
local death=text(hud,"",.31,.735,.38,.075,{bg=navy,fg="FFE5B4",size=20});death.Visible=false
local rules=text(hud,"WASD 이동 · Space 공격 · Q 대시 · E 역할 기술 · R 각성 · F 기지 집중",.13,.958,.74,.036,{size=13,fg=muted});rules.Visible=not touch
local result=panel(gui,.5,.50,.90,.78,navy,.01);result.AnchorPoint=Vector2.new(.5,.5);result.Visible=false
local resultLimit=Instance.new("UISizeConstraint");resultLimit.MaxSize=Vector2.new(980,540);resultLimit.Parent=result
local resultTitle=text(result,"",.07,.055,.86,.16,{size=40})
local resultMeta=text(result,"",.075,.20,.85,.11,{size=19,fg="C3DAEB"})
local statTitle=text(result,"",.07,.335,.86,.08,{size=19,fg="F7D4AD"})
local cardKeys={"영웅 피해","기지 피해","깃발 유지","지원 회복"}
local cards={}
for i,n in ipairs(cardKeys) do
	cards[i]=text(result,n,.044+(i-1)*.23,.445,.22,.23,{size=21,bg="234356"})
end
local again=text(result,"다시 경기",.30,.725,.40,.13,{button=true,bg="17616A",size=23})
local rank=text(result,"테스트 경기 · 랭크 점수는 반영되지 않습니다.",.07,.875,.86,.07,{size=14,fg=muted})
local pad=panel(hud,.016,.668,.18,.273,"1B3949",.25)
local padAspect=Instance.new("UIAspectRatioConstraint");padAspect.AspectRatio=1;padAspect.Parent=pad
local stickVisual=text(pad,"이동",.5,.5,.62,.62,{bg="264F64",anchor=Vector2.new(.5,.5),size=16})
local touchButtons={}
local function touchButton(k,label,x,y,w,h)
	local b=text(hud,label,x,y,w,h,{button=true,bg=k=="F" and "744321" or "234B65",alpha=.10,size=16})
	b.Name="Action"..k;b.Visible=touch;touchButtons[k]=b
end
touchButton("A","공격",.823,.718,.157,.145)
touchButton("Q","대시",.743,.610,.111,.092)
touchButton("E","기술",.853,.575,.120,.098)
touchButton("R","각성",.874,.453,.107,.098)
touchButton("F","기지",.720,.772,.105,.090)
pad.Visible=touch

local net,oldEpoch,meRole,heldTouch,stick,attack=false,nil,"RUBIT",nil,nil,false
local stickX,stickZ=0,0
local actors,seenEvent={},0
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
end
local function join(name)
	meRole=name;entryStatus.Text="참가 요청 중…";remote:FireServer("join",name)
end
for name,b in pairs(picker) do
	b.Activated:Connect(function() join(name) end)
end
again.Activated:Connect(function() join(meRole) end)
local function stickMove(pos)
	local middle=pad.AbsolutePosition+pad.AbsoluteSize/2
	local delta=Vector2.new(pos.X,pos.Y)-middle
	local max=math.max(15,math.min(pad.AbsoluteSize.X,pad.AbsoluteSize.Y)*.38)
	local vec=delta/math.max(max,delta.Magnitude)
	stickX,stickZ=vec.X,vec.Y
	stickVisual.Position=UDim2.fromScale(.5+vec.X*.29,.5+vec.Y*.29)
end
pad.InputBegan:Connect(function(i)
	if i.UserInputType~=Enum.UserInputType.Touch or not play() or stick then return end
	stick=i;stickMove(i.Position)
end)
UIS.InputChanged:Connect(function(i) if i==stick then stickMove(i.Position) end end)
for _,k in ipairs({"Q","E","R","F"}) do
	touchButtons[k].Activated:Connect(function() send(k) end)
end
touchButtons.A.InputBegan:Connect(function(i)
	if i.UserInputType~=Enum.UserInputType.Touch or not play() then return end
	heldTouch=i;attack=true;send()
end)
local pcActions={[Enum.KeyCode.Q]="Q",[Enum.KeyCode.E]="E",[Enum.KeyCode.R]="R",[Enum.KeyCode.F]="F"}
UIS.InputBegan:Connect(function(i,used)
	if used or not play() then return end
	if pcActions[i.KeyCode] then send(pcActions[i.KeyCode])
	elseif i.KeyCode==Enum.KeyCode.Space or i.UserInputType==Enum.UserInputType.MouseButton1 and not touch then attack=true;send() end
end)
UIS.InputEnded:Connect(function(i)
	if i==heldTouch or i.KeyCode==Enum.KeyCode.Space or i.UserInputType==Enum.UserInputType.MouseButton1 and not touch then
		heldTouch=nil;attack=false;send()
	end
	if i==stick then
		stick=nil;stickX,stickZ=0,0;stickVisual.Position=UDim2.fromScale(.5,.5);send()
	end
end)
UIS.WindowFocusReleased:Connect(function()
	stick=nil;heldTouch=nil;attack=false;stickX,stickZ=0,0
	stickVisual.Position=UDim2.fromScale(.5,.5)
	if play() then remote:FireServer("move",0,0,false) end
end)

local function bill(parent,str,w,h,alt)
	local b=Instance.new("BillboardGui");b.Size=UDim2.fromOffset(w,h);b.StudsOffsetWorldSpace=V(0,alt,0)
	b.AlwaysOnTop=true;b.LightInfluence=0;b.MaxDistance=172;b.Parent=parent
	local label=text(b,str,0,0,1,1,{size=16});label.TextStrokeTransparency=.38
	return b,label
end
local flagBill,flagLabel=bill(standard,"깃발",158,37,3.2)
local function visualActor(a,x,z)
	local dark=a.role=="RUBIT" and (a.ult or a.decoy)
	local m=A.actor(skins[a.role],dark and 15 or 1,dark)
	local meshes=nil
	if a.role=="RUBIT" and not dark then meshes=Visual.install(visual,m) end
	local scale=S.roles[a.role].scale*(a.ult and 1.12 or .95)
	m:ScaleTo(scale)
	local root=m.PrimaryPart
	local assist=A.disc(m,"TeamHalo",palette[a.team],0,-.18,0,2.0,.12,true)
	assist.Transparency=.47
	local overhead,tag=bill(root,"",113,33,a.role=="RUBIT" and 7.1 or 6.5)
	local hpBg=panel(overhead,.11,.73,.78,.18,"1C2A38")
	local fill=panel(hpBg,0,0,1,1,palette[a.team])
	tag.Position=UDim2.fromScale(0,0);tag.Size=UDim2.fromScale(1,.69)
	m:PivotTo(C(x,.35,z));m.Parent=clientWorld
	return {m=m,root=root,tag=tag,fill=fill,x=x,z=z,scale=scale,meshes=meshes,dark=dark,meshStatus=visual.status,halo=assist}
end
local function float(e)
	local p=A.part(clientWorld,"DamageAnchor",white,V(.1,.1,.1),C(e.x,4.4,e.z))
	p.Transparency=1
	local b,t=bill(p,e.k=="heal" and "+"..e.n or tostring(e.n),96,42,0)
	t.TextColor3=col(e.k=="heal" and "77FFAD" or e.k=="core" and "FFD472" or "FFF6E8")
	local set=Instance.new("UITextSizeConstraint");set.MinTextSize=16;set.MaxTextSize=30
	local pre=t:FindFirstChildOfClass("UITextSizeConstraint");if pre then pre:Destroy() end
	set.Parent=t
	Tween:Create(b,TweenInfo.new(.56,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{StudsOffsetWorldSpace=V(0,3.7,0)}):Play()
	Tween:Create(t,TweenInfo.new(.3,Enum.EasingStyle.Linear,Enum.EasingDirection.Out,0,false,.22),{TextTransparency=1,TextStrokeTransparency=1}):Play()
	Debris:AddItem(p,.58)
end
local function meRow(p) return p and p.actors and p.actors[p.me] end
local function show(p)
	local a=meRow(p)
	landing.Visible=p.mode=="lobby" or p.mode=="play" and not a
	hud.Visible=p.mode=="play" and a~=nil
	result.Visible=p.mode=="finish"
	if p.mode=="play" and not a then
		local full=true
		for _,q in ipairs(p.actors) do if q.bot then full=false;break end end
		entryStatus.Text=full and "현재 참가석이 꽉 찼어요." or "영웅을 골라 진행 중인 경기에 참가"
	end
	blue.Text=("청록 기지  %d"):format(p.blue)
	amber.Text=("주황 기지  %d"):format(p.amber)
	local second=math.max(0,math.ceil(p.left))
	clock.Text=(p.ot and "연장  " or "")..("%d:%02d"):format(math.floor(second/60),second%60)
	if p.open~=0 then
		local side=p.open==-1 and "청록" or "주황"
		objective.Text=side.." 기지 보호막 해제  ·  "..math.ceil(p.breach).."초"
		hint.Text=p.team==p.open and "기지를 지켜라" or "적 기지를 공격하라"
		progressBar.Size=UDim2.fromScale(math.clamp(p.breach/S.rules.breach,0,1),1)
		progressBar.BackgroundColor3=col(palette[-p.open])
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
	standard.Color=col(p.open~=0 and palette[-p.open] or palette[p.flag.team])
	flagBill.Enabled=p.mode=="play"
	blueShield.Transparency=p.open==-1 and 1 or .74
	amberShield.Transparency=p.open==1 and 1 or .74
	if a then
		meRole=a.role
		own.Text=("%s  %d/%d   ·   각성 %d%%"):format(roles[a.role],a.hp,a.max,math.floor(p.charge))
		lifeFill.Size=UDim2.fromScale(math.clamp(a.hp/a.max,0,1),1)
		death.Visible=a.hp<=0
		death.Text="부활까지 "..math.ceil(a.respawn).."초"
		touchButtons.Q.Text=p.q>0 and ("대시\n"..math.ceil(p.q)) or "대시"
		touchButtons.E.Text=p.e>0 and ("기술\n"..math.ceil(p.e)) or "기술"
		touchButtons.R.Text=p.charge>=100 and "각성 가능" or "각성\n"..math.floor(p.charge).."%"
		touchButtons.F.Visible=touch and p.open==-p.team and p.team~=0
	end
	if p.mode=="finish" then
		local side=p.winner==-1 and "청록 팀 승리" or p.winner==1 and "주황 팀 승리" or "무승부"
		resultTitle.Text=a and p.winner~=0 and (p.winner==p.team and "승리" or "패배") or side
		local won=a~=nil and p.winner~=0 and p.winner==p.team
		resultTitle.TextColor3=col(won and "8EFFE0" or p.winner==0 and "E8D8A8" or "FFD3B0")
		local reasons={core="기지 파괴",time="제한시간 · 남은 기지 체력",overtime="연장 · 깃발 점령",draw="연장 시간 종료"}
		resultMeta.Text=("%s  /  청록 %d : %d 주황"):format(reasons[p.reason] or "",p.blue,p.amber)
		statTitle.Text=a and ("%s  ·  처치 %d / 쓰러짐 %d"):format(roles[a.role],a.stats.ko,a.stats.dead) or "관전 결과"
		local ns=a and {tostring(a.stats.hero),tostring(a.stats.core),("%.1f초"):format(a.stats.hold),tostring(a.stats.heal)} or {"—","—","—","—"}
		for i,b in ipairs(cards) do b.Text=cardKeys[i].."\n"..ns[i] end
	end
end
stream.OnClientEvent:Connect(function(p)
	if p.epoch~=oldEpoch then
		oldEpoch=p.epoch;seenEvent=0
		for _,a in pairs(actors) do a.m:Destroy() end
		table.clear(actors)
	end
	net=p;show(p)
	for _,e in ipairs(p.events) do
		if e.i>seenEvent then
			seenEvent=e.i
			if e.k=="hero" or e.k=="core" or e.k=="heal" then float(e) end
		end
	end
end)
remote:FireServer("hello")
local sendIn=0
local eye=nil
Run.RenderStepped:Connect(function(dt)
	sendIn+=dt
	if sendIn>=.065 and play() then sendIn%=.065;send() end
	local p=net
	local center=V(0,0,0)
	if type(p)=="table" then
		local aliveIds={}
		if p.mode~="lobby" then
			for _,list in ipairs({p.actors,p.decoys}) do
				for _,a in ipairs(list) do
					if a.hp>0 then
						local r=actors[a.id]
						local dark=a.role=="RUBIT" and (a.ult or a.decoy)
						if r and (r.dark~=dark or a.role=="RUBIT" and not dark and visual.status=="ready" and r.meshStatus~="ready") then r.m:Destroy();r=nil end
						if not r then r=visualActor(a,a.x,a.z);actors[a.id]=r end
						aliveIds[a.id]=true
						local mix=1-math.exp(-dt*19)
						local moving=math.abs(a.x-r.x)+math.abs(a.z-r.z)>.16
						r.x+=(a.x-r.x)*mix;r.z+=(a.z-r.z)*mix
						local punch=(a.swing or 0)>0 and math.sin(math.pi*math.clamp(a.swing/.20,0,1)) or 0
						local hop=moving and math.abs(math.sin(p.t*9.5))*.24 or 0
						local pos=V(r.x,.36+hop,r.z)
						local basis=CFrame.lookAt(pos,pos+V(a.fx,0,a.fz))*C(0,.12*punch,-.29*punch)*CFrame.Angles(-.14*punch,0,0)
						r.m:PivotTo(basis)
						if r.meshes then Visual.pose(r.meshes,basis,r.scale,p.t,moving,punch) end
						r.tag.Text=a.decoy and (a.team==p.team and "아군 잔상" or roles[a.role]) or roles[a.role]..(a.bot and "  BOT" or a.id==p.me and "  나" or "")
						r.tag.TextColor3=col(palette[a.team])
						r.fill.Size=UDim2.fromScale(math.clamp(a.hp/a.max,0,1),1)
					end
				end
			end
		end
		for id,r in pairs(actors) do if not aliveIds[id] then r.m:Destroy();actors[id]=nil end end
		local a=meRow(p)
		if a and p.mode=="play" then
			local r=actors[p.me]
			center=V(math.clamp(r and r.x or a.x,-58,58),0,math.clamp(r and r.z or a.z,-26,26))
		end
	end
	local camera=workspace.CurrentCamera
	if camera then
		camera.CameraType=Enum.CameraType.Scriptable;camera.FieldOfView=53
		eye=eye and eye:Lerp(center,1-math.exp(-dt*15)) or center
		local off=play() and (touch and V(0,49,34) or V(0,42,30)) or V(0,112,74)
		camera.CFrame=CFrame.lookAt(eye+off,eye);camera.Focus=C(eye)
	end
end)
