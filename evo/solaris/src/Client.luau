local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local Run = game:GetService("RunService")
local Light = game:GetService("Lighting")
local Tween = game:GetService("TweenService")
local M = require(RS:WaitForChild("Match"))
local A = require(RS:WaitForChild("Arena"))({
	Vector3 = Vector3,
	CFrame = CFrame,
	Instance = Instance,
	Enum = Enum,
	Color3 = Color3,
})
local Rubbit=require(RS:WaitForChild("Rubbit"))
Rubbit.preload()
local me = Players.LocalPlayer
local v, c, hex = Vector3.new, CFrame.new, Color3.fromHex
local navy, cyan, gold, white, red, pink = "102341", "32DEFA", "FFD057", "F6FBFF", "FF7147", "ED50EE"
local gui = Instance.new("ScreenGui")
gui.Name = "EVO_Solo"
gui.ResetOnSpawn = false
gui.DisplayOrder = 10
gui.Parent = me:WaitForChild("PlayerGui")
local function panel(parent, cl, x, y, w, h, col, round)
	local o = Instance.new(cl)
	o.Position = UDim2.fromScale(x, y)
	o.Size = UDim2.fromScale(w, h)
	o.BackgroundColor3 = hex(col)
	o.BorderSizePixel = 0
	o.Parent = parent
	if round then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(round, 0)
		corner.Parent = o
	end
	return o
end
local function label(parent, str, x, y, w, h, bg, fg, button)
	local a = panel(parent, button and "TextButton" or "TextLabel", x, y, w, h, bg or navy, 0.19)
	a.Text = str
	a.TextColor3 = hex(fg or white)
	a.TextScaled = true
	a.Font = Enum.Font.GothamBold
	a.BackgroundTransparency = bg and 0.06 or 1
	local size = Instance.new("UITextSizeConstraint")
	size.MaxTextSize = button and 25 or 32
	size.MinTextSize = 6
	size.Parent = a
	return a
end
local function square(ui)
	local q = Instance.new("UIAspectRatioConstraint")
	q.AspectRatio = 1
	q.Parent = ui
end
local hud = panel(gui, "Frame", 0, 0, 1, 1, navy)
hud.BackgroundTransparency = 1
hud.Visible = false
local meshStatus=label(hud,"",.768,.02,.126,.048,navy,cyan)
local board = label(hud, "", 0.33, 0.008, 0.34, 0.073, navy)
local hint = label(hud, "", 0.26, 0.094, 0.48, 0.053, navy, gold)
local boss = label(hud, "", 0.34, 0.151, 0.32, 0.048, navy, red)
local lionHUD = label(hud, "", 0.346, 0.207, 0.308, 0.047, navy, gold)
lionHUD.Name = "SolarionHealth"
local lionHP = panel(lionHUD, "Frame", 0, 1, 1, 0.19, "FF6844", 0.2)
local stat = label(hud, "", 0.254, 0.823, 0.358, 0.058, navy)
local hp = panel(hud, "Frame", 0.254, 0.885, 0.358, 0.022, navy, 0.4)
local health = panel(hp, "Frame", 0, 0, 1, 1, "45EA9D", 0.4)
local bar = panel(hud, "Frame", 0.254, 0.911, 0.358, 0.012, navy, 0.4)
local xp = panel(bar, "Frame", 0, 0, 1, 1, cyan, 0.4)
local message = label(hud, "", 0.24, 0.933, 0.39, 0.052, navy, cyan)
local mini = panel(hud, "Frame", 0.012, 0.01, 0.196, 0.213, navy, 0.09)
local aspect = Instance.new("UIAspectRatioConstraint")
aspect.AspectRatio = 1.95
aspect.Parent = mini
for _, z in { -0.333, 0, 0.333 } do
	panel(mini, "Frame", 0.06, 0.49 + z, 0.88, 0.021, "47647E")
end
local function mark(col, size)
	local a = panel(mini, "Frame", 0, 0, size, size * 1.95, col, 0.5)
	a.AnchorPoint = Vector2.new(0.5, 0.5)
	return a
end
local function locate(a, m)
	a.Position = UDim2.fromScale(0.5 + m.x / 236, 0.5 + m.z / 125)
end
local dot = mark(white, 0.066)
dot.ZIndex = 6
local joy = panel(hud, "Frame", 0.028, 0.62, 0.17, 0.33, navy, 0.5)
square(joy)
joy.BackgroundTransparency = 0.36
joy.Active = true
local knob = panel(joy, "Frame", 0.5, 0.5, 0.4, 0.4, cyan, 0.5)
knob.AnchorPoint = Vector2.new(0.5, 0.5)
local touch = UIS.TouchEnabled and not UIS.KeyboardEnabled
local zoom = 1
local function layout(o, x, y, w, h)
	o.Position = UDim2.fromScale(x, y)
	o.Size = UDim2.fromScale(w, h)
end
joy.Name = "MovementPad"
joy.Visible = touch
if not touch then
	layout(stat, 0.022, 0.855, 0.263, 0.053)
	layout(hp, 0.022, 0.914, 0.263, 0.016)
	layout(bar, 0.022, 0.936, 0.263, 0.01)
	layout(message, 0.022, 0.95, 0.263, 0.041)
	layout(board, 0.39, 0.01, 0.22, 0.059)
	layout(hint, 0.328, 0.077, 0.344, 0.044)
	layout(boss, 0.395, 0.128, 0.21, 0.043)
	layout(mini, 0.015, 0.065, 0.152, 0.175)
	label(hud, "WASD  이동    ·    Z  시야", 0.022, 0.8, 0.211, 0.046, navy, cyan)
end
local buttons = {}
for _, spec in
	{
		{ "A", 0.851, 0.687, 0.14, 0.28, "6433B0" },
		{ "Q", 0.728, 0.74, 0.106, 0.21, "116C9B" },
		{ "E", 0.774, 0.497, 0.099, 0.185, "7930AA" },
		{ "R", 0.879, 0.41, 0.103, 0.205, "A36225" },
		{ "F", 0.625, 0.863, 0.098, 0.11, "9F601D" },
		{ "B", 0.627, 0.734, 0.096, 0.105, navy },
	}
do
	local k, x, y, w, h, col = table.unpack(spec)
	local btn = label(hud, k, x, y, w, h, col, white, true)
	btn.Name = "Action" .. k
	if not touch then
		local pos = ({ A = 0, Q = 1, E = 2, R = 3, F = 4, B = 5 })[k]
		layout(btn, 0.304 + pos * 0.102, 0.892, 0.095, 0.09)
		btn.UITextSizeConstraint.MaxTextSize = 17
	elseif k ~= "F" and k ~= "B" then
		square(btn)
		btn.UICorner.CornerRadius = UDim.new(0.5, 0)
	end
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = hex(k == "R" and gold or cyan)
	stroke.Thickness = 2
	stroke.Parent = btn
	buttons[k] = btn
end
local exit = label(hud, "메뉴", 0.905, 0.014, 0.085, 0.068, navy, white, true)
local menu = panel(gui, "Frame", 0.13, 0.095, 0.74, 0.81, navy, 0.065)
local title = label(menu, "E V O", 0.21, 0.035, 0.58, 0.17, nil, white)
title.UITextSizeConstraint.MaxTextSize = 88
local subtitle =
	label(menu, "SOLARIS   /   ALPHA 0.7", 0.03, 0.22, 0.94, 0.083, nil, cyan)
local info = label(menu, "", 0.04, 0.346, 0.92, 0.32, nil, white)
info.TextWrapped = true
local defaultInfo =
	"①  좌측 미니맵의 초록 점 근처에서 공격 유지   →   에너지 수집\n②  오른쪽 위·아래 주황 링으로 이동   →   멈춰서 F 득점\n③  Lv.9 각성   •   마지막 구간 득점 2배"
info.Text = defaultInfo
local quick = label(menu, "3분  ·  빠른 연습", 0.06, 0.72, 0.42, 0.175, gold, navy, true)
local full = label(menu, "10분  ·  정규 연습", 0.52, 0.72, 0.42, 0.175, "15669E", white, true)
label(menu, "PC  WASD / Space / Q E R / F / B     ·     모바일  가로 터치", 0.03, 0.92, 0.94, 0.053, nil, cyan)
local world = Instance.new("Folder")
world.Name = "SoloRound"
world.Parent = workspace
local s, playerModel, form, trap, solar, paused, orbit, lastSky
local stick, attack, stickX, stickZ = nil, nil, 0, 0
local function resetInput()
	stick = nil
	attack = nil
	stickX = 0
	stickZ = 0
	knob.Position = UDim2.fromScale(0.5, 0.5)
end
local function dir()
	if stick then
		return stickX, stickZ
	end
	if UIS:GetFocusedTextBox() then
		return 0, 0
	end
	local function k(name)
		return UIS:IsKeyDown(Enum.KeyCode[name]) and 1 or 0
	end
	return k("D") - k("A"), k("S") - k("W")
end
local function action(k)
	if not s or s.done or paused then
		return
	end
	M.act(s, k, dir())
end
local function point(input)
	return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
end
for k, b in buttons do
	b.InputBegan:Connect(function(i)
		if point(i) then
			if k == "A" then
				attack = i
			end
			action(k)
		end
	end)
end
local function updateJoy(i)
	local p = Vector2.new(i.Position.X, i.Position.Y) - joy.AbsolutePosition - joy.AbsoluteSize * 0.5
	local r = math.max(joy.AbsoluteSize.X / 2, 1)
	p /= math.max(r, p.Magnitude)
	stickX, stickZ = p.X, p.Y
	knob.Position = UDim2.fromScale(0.5 + p.X * 0.32, 0.5 + p.Y * 0.32)
end
joy.InputBegan:Connect(function(i)
	if point(i) then
		stick = i
		updateJoy(i)
	end
end)
UIS.InputChanged:Connect(function(i)
	if
		stick
		and (
			stick == i
			or (
				stick.UserInputType == Enum.UserInputType.MouseButton1
				and i.UserInputType == Enum.UserInputType.MouseMovement
			)
		)
	then
		updateJoy(i)
	end
end)
UIS.InputBegan:Connect(function(i, used)
	if used then
		return
	end
	if i.KeyCode == Enum.KeyCode.Z then
		zoom = zoom % 3 + 1
		return
	end
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.KeyCode == Enum.KeyCode.Space then
		attack = i
		action("A")
	elseif
		i.UserInputType == Enum.UserInputType.Keyboard
		and ({ Q = true, E = true, R = true, F = true, B = true })[i.KeyCode.Name]
	then
		action(i.KeyCode.Name)
	end
end)
UIS.InputEnded:Connect(function(i)
	if
		attack == i
		or (attack and i.UserInputType == Enum.UserInputType.MouseButton1 and attack.UserInputType == i.UserInputType)
	then
		attack = nil
	end
	if
		stick == i
		or (stick and i.UserInputType == Enum.UserInputType.MouseButton1 and stick.UserInputType == i.UserInputType)
	then
		stick = nil
		stickX = 0
		stickZ = 0
		knob.Position = UDim2.fromScale(0.5, 0.5)
	end
end)
UIS.WindowFocusReleased:Connect(resetInput)
local function tag(obj, y)
	local b = Instance.new("BillboardGui")
	b.Size = UDim2.fromOffset(85, 19)
	b.StudsOffsetWorldSpace = v(0, y, 0)
	b.AlwaysOnTop = true
	b.MaxDistance = 116
	b.Adornee = obj
	b.Parent = obj
	local t = label(b, "", 0, 0, 1, 0.78, navy, white)
	t.UITextSizeConstraint.MaxTextSize = 14
	local f = panel(b, "Frame", 0, 0.8, 1, 0.14, red)
	return t, f
end
local function place(model, a, y)
	local pos = v(a.x, y, a.z)
	model:PivotTo(CFrame.lookAt(pos, pos + v(a.fx, 0, a.fz)))
end
local beacon, focus, pointer
local prompt = label(hud, "", 0.344, 0.704, 0.312, 0.063, navy, gold)
prompt.Name = "ScoreGuide"
local meter = panel(prompt, "Frame", 0, 1, 1, 0.12, gold, 0.2)
local goalDot = mark(gold, 0.074)
goalDot.ZIndex = 5
local function guide(p, g, d, t)
	local carrying = s.energy > 0 and p.hp > 0
	local ready = carrying and d <= 8
	local busy = s.channel == "F"
	local full = s.energy == s.cap
	goalDot.Visible = carrying
	locate(goalDot, g)
	goalDot.BackgroundTransparency = 0.18 + 0.16 * math.sin(t * 6)
	prompt.Visible = carrying and (ready or full)
	meter.Visible = busy
	meter.Size = UDim2.fromScale(math.clamp(s.progress, 0, 1), 0.12)
	if busy then
		prompt.Text = "득점 중   " .. math.floor(s.progress * 100) .. "%"
	elseif ready then
		prompt.Text = touch and "멈춰서 득점 누르기" or "멈춰서 F 한 번 · 득점"
	elseif full then
		local dx, dz = g.x - p.x, g.z - p.z
		local keys = (math.abs(dz) > 3 and (dz > 0 and "S" or "W") or "")
			.. (math.abs(dx) > 3 and (dx > 0 and "D" or "A") or "")
		prompt.Text = "충전 완료  ·  "
			.. (touch and "화살표 따라 이동" or keys .. "  이동")
			.. "   "
			.. math.ceil(d)
	end
	buttons.F.BackgroundColor3 = hex(ready and gold or "945613")
	buttons.F.TextColor3 = hex(ready and navy or white)
	if carrying and not ready then
		local pos = v(p.x, 1.02, p.z)
		local aim = CFrame.lookAt(pos, v(g.x, 1.02, g.z))
		pointer:PivotTo(aim * c(0, 0, -(5.6 + 0.4 * math.sin(5 * t))))
	else
		pointer:PivotTo(c(0, -35, 0))
	end
end
local heroes={"루빗","버블콩","터보","코스모","볼케","지퍼","잉키","모플","피아크","비트"}
local selected,activeHero=1,1
local prev=label(menu,"◀ 이전",.04,.065,.16,.115,"15669E",white,true)
local nxt=label(menu,"다음 ▶",.8,.065,.16,.115,"15669E",white,true)
local function choose(step)
 selected=(selected-1+step)%#heroes+1
 title.Text=heroes[selected]
 subtitle.Text=string.format("EVO   /   ALPHA 0.7      •      %02d / 10     •     공통 스킬 연습",selected)
 prev.Visible=true
 nxt.Visible=true
end
prev.Activated:Connect(function() if not paused then choose(-1) end end)
nxt.Activated:Connect(function() if not paused then choose(1) end end)
choose(0)
local function setup(seconds)
 activeHero=selected
	resetInput()
	if s then
		for _, m in s.mobs do
			m.model:Destroy()
		end
		for _, g in s.goals do
			g.model:Destroy()
		end
	end
	if s then
		for _, list in { s.mobs, s.goals } do
			for _, a in list do
				a.icon:Destroy()
			end
		end
	end
	world:ClearAllChildren()
	beacon = Instance.new("Model")
	beacon.Parent = world
	pointer = Instance.new("Model")
	pointer.Name = "Route"
	pointer.Parent = world
	pointer.PrimaryPart = A.part(pointer, "Shaft", gold, v(0.63, 0.18, 3), c(), nil, true)
	for _, i in { -1, 1 } do
		A.part(
			pointer,
			"Arrowhead",
			gold,
			v(0.72, 0.21, 2.35),
			c(0.73 * i, 0, -1.25) * CFrame.Angles(0, i * 0.77, 0),
			nil,
			true
		)
	end
	A.ring(beacon, cyan, 0, 0, 0, 3.55, 24, 0.29)
	local anchor = A.part(beacon, "Anchor", navy, v(0.1, 0.1, 0.1), c())
	anchor.Transparency = 1
	beacon.PrimaryPart = anchor
	focus = A.disc(world, "Target", gold, 0, -30, 0, 3.55, 0.08, true)
	focus.Transparency = 0.58
	form = nil
	playerModel = nil
	paused = false
	s = M.new(seconds)
	menu.Visible = false
	hud.Visible = true
	for _, g in s.goals do
		local col = g.side < 0 and cyan or red
		g.icon = mark(col, 0.049)
		locate(g.icon, g)
		g.model = Instance.new("Model")
		g.model.Parent = world
		g.pad = A.disc(g.model, "Score", col, g.x, 0.55, g.z, 8, 0.12, true)
		g.pad.Transparency = 0.67
		A.ring(g.model, col, g.x, .74, g.z, 7.95, 28, 0.18)
		g.tag, g.line = tag(g.pad, 5)
		if g.id ~= 3 then
			A.ring(g.model, col, g.x, 4.1, g.z, 4.48, 28, 0.54)
			for _, a in { -1, 1 } do
				A.part(g.model, "Goal", gold, v(0.64, 4.1, 0.64), c(g.x + a * 4.48, 2.05, g.z))
			end
		end
	end
	for _, m in s.mobs do
		m.icon = mark(m == s.bot and red or (m.boss and gold or "66F999"), m.boss and 0.061 or 0.036)
		m.model = A.actor(m.name, 1, false)
		m.scale = m.name == "SOLARION" and 1.96 or (m.boss and 2 or (m == s.bot and 1.58 or 1.25))
		m.model:ScaleTo(m.scale)
		m.tag, m.line = tag(m.model.PrimaryPart, 6.2 * m.scale)
		m.model.Parent = world
	end
	for _, h in s.heal do
		h.part = A.disc(world, "Heal", "40FF90", h.x, 0.4, h.z, 3, 0.25, true)
		h.tag, h.line = tag(h.part, 2.4)
		h.tag.Text = "+ 20%"
		h.line.BackgroundColor3 = hex("40FF90")
	end
	trap = A.disc(world, "Trap", pink, 0, -30, 0, 7, 0.2, true)
	trap.Transparency = 0.5
	orbit=Instance.new("Model")
 orbit.Parent=world
 solar=A.core(orbit)
 orbit.PrimaryPart=solar
 lastSky=nil
end
quick.Activated:Connect(function()
	if paused then
		paused = false
		menu.Visible = false
		hud.Visible = true
		resetInput()
	else
		setup(180)
	end
end)
full.Activated:Connect(function()
	if paused then
		paused = false
		s.done = true
		hud.Visible = false
		title.Text = "E V O"
		info.Text = defaultInfo
		choose(0)
		quick.Text = "3분  ·  빠른 연습"
		full.Text = "10분  ·  정규 연습"
	else
		setup(600)
	end
end)
exit.Activated:Connect(function()
	paused = true
	resetInput()
	menu.Visible = true
	hud.Visible = false
	prev.Visible=false nxt.Visible=false
 title.Text = "일시 정지"
	subtitle.Text = "EVO   /   SOLO"
	info.Text = defaultInfo
	quick.Text = "계속하기"
	full.Text = "경기 포기"
end)
local function finish()
	resetInput()
	hud.Visible = false
	menu.Visible = true
	title.Text = s.blue == s.orange and "무승부" or (s.blue > s.orange and "승리!" or "패배")
	subtitle.Text = string.format("BLUE   %d     :     %d   ORANGE", s.blue, s.orange)
	info.Text = string.format(
		heroes[activeHero].."   Lv.%d     ·     처치 %d회     ·     득점 %d점\n다시 시작할 경기 시간을 선택하세요.",
		s.lv,
		s.kills,
		s.blue
	)
	quick.Text = "3분  ·  다시 도전"
	full.Text = "10분  ·  다시 도전"
end
local names = { A = "공격", Q = "대시", E = "그림자 덫", R = "각성", F = "득점", B = "귀환" }
local colors = { hit = pink, dash = cyan, red = red, gold = gold, heal = "36FF94" }
local crystals={}
local stadium=workspace:WaitForChild("Solaris")
local falls={}
local function enrich()
 local loaded={}
 for id=48,53 do
  Rubbit.request(id)
  while Rubbit.state(id)=="LOADING" do task.wait(.06) end
  if Rubbit.state(id)=="BLENDER" then
   for _,row in A.details() do
    if row[1]==id then
     local obj=Rubbit.copy(id)
     obj:ScaleTo(row[6])
     obj:PivotTo(c(row[2],row[3],row[4])*CFrame.Angles(0,math.rad(row[5]),0))
     obj.Parent=stadium
     if id==50 or id==51 or id==48 then table.insert(crystals,obj.RubbitMesh) end
    end
   end
   loaded[id]=true
   for _,piece in stadium:GetChildren() do
    if piece:IsA("BasePart") and A.detailId(piece.Name,piece.Position.X)==id then
     piece.Transparency=1
     piece.CastShadow=false
    end
   end
  end
 end
end
if stadium then
 for _,piece in stadium:GetChildren() do
  if piece.Name=="Prism" or piece.Name=="Shard" then table.insert(crystals,piece) end
 end
end
if stadium then
 for _,part in stadium:GetChildren() do
  if part.Name=="Cascade" and part.Material==Enum.Material.Neon then
   local streak=A.part(stadium,"Stream","C3FBFF",v(.32,5.6,.28),part.CFrame,nil,true)
   table.insert(falls,{streak,part.Position,part.Size.Y})
  end
 end
 task.spawn(enrich)
end
local mobIds={LUMION=41,TERRAGON=42,SOLARION=43,PIP=44,ZIPP=45,ROLLY=46,PRIZ=47}
local function draw()
	local p, t = s.p, s.t
	local awake = t < s.ult
	local stage = s.lv >= 9 and 3 or (s.lv >= 5 and 2 or 1)
	local id = awake and 4 or stage
	local meshIndex=(activeHero-1)*4+id
 Rubbit.request(meshIndex)
 local quality=Rubbit.state(meshIndex)
 meshStatus.Text="EVO  /  "..quality
 local variant=tostring(meshIndex)..quality
 if variant ~= form then
		if playerModel then
			playerModel:Destroy()
		end
		form = variant
  playerModel=Rubbit.copy(meshIndex)
  if not playerModel then
   playerModel=A.actor("RUBBIT", s.lv, awake)
   playerModel:ScaleTo(({ 1.32, 1.42, 1.53, 1.73 })[id])
  end
		playerModel.Parent = world
	end
	local ux, uz = dir()
	local running = ux * ux + uz * uz > 0.01
	local hop = running and math.abs(math.sin(t * 10)) * 0.94 or 0.12 * math.sin(t * 4)
	local punch = math.sin(math.pi * math.clamp(((p.swing or 0) - t) / 0.16, 0, 1))
	local pos = v(p.x, p.hp <= 0 and -60 or 0.46 + hop, p.z)
	playerModel:PivotTo(
		CFrame.lookAt(pos, pos + v(p.fx, 0, p.fz))
			* c(0, 0.38 * punch, -1.35 * punch)
			* CFrame.Angles(-0.26 * punch, 0, running and 0.09 * math.sin(t * 10) or 0)
	)
	beacon:PivotTo(c(p.x, p.hp > 0 and 0.89 or -40, p.z))
	local target = M.target(s, awake and 16 or 12)
	focus.Position = target and v(target.x, 0.78, target.z) or v(0, -40, 0)
	locate(dot, p)
	local phase = s.left * s.rate
	lionHUD.Visible = false
	for _, m in s.mobs do
		if m.name == "SOLARION" and M.alive(s, m) and M.distance(p, m) < 39 then
			lionHUD.Visible = true
			lionHUD.Text = "SOLARION    " .. math.ceil(m.hp) .. " / " .. m.max
			lionHP.Size = UDim2.fromScale(m.hp / m.max, 0.19)
		end
	end
 local sky=phase>300 and 1 or phase>120 and 2 or phase>60 and 3 or 4
 if lastSky~=sky then
  lastSky=sky
  Light.ClockTime=({14,17.55,18.56,19.4})[sky]
  Light.Ambient=hex(({"8791AA","A87992","554E85","53427D"})[sky])
  Light.OutdoorAmbient=hex(({"A8B9D6","DD9F92","7986BD","8B76BC"})[sky])
  Light.Brightness=({2,2.32,1.6,1.93})[sky]
  if sky>=3 and orbit then orbit:Destroy() orbit=nil end
 end
 for j,row in falls do
  local pos=row[2]
  row[1].Position=v(pos.X,1-((t*23+j*7)%(row[3]-4)),pos.Z+math.sign(pos.Z)*.69)
 end
 for _,part in crystals do
  local d=math.sqrt((p.x-part.Position.X)^2+(p.z-part.Position.Z)^2)
  part.LocalTransparencyModifier=math.clamp((10-d)/5,0,.82)
 end
 if sky<3 then
  solar.LocalTransparencyModifier=math.clamp((13-math.sqrt(p.x*p.x+p.z*p.z))/6,0,.82)
  orbit:PivotTo(c(0,7+math.sin(t*2)*.65,0)*CFrame.Angles(0,t*.51,0))
 end
	for _, g in s.goals do
		local active = M.open(s, g)
		g.icon.Visible = g.need > 0
		g.icon.BackgroundTransparency = active and 0 or 0.65
		if g.need <= 0 then
			g.model.Parent = nil
		else
			g.pad.Transparency = active and 0.76 or 0.88
			g.tag.Parent.Enabled = active and M.distance(g, p) > 10 and M.distance(g, p) < 43
			g.tag.Text = not active and ""
				or ((g.side > 0 and "득점  " or "방어  ") .. (g.id == 3 and "BASE" or g.need))
			g.line.BackgroundColor3 = active and g.pad.Color or hex(navy)
		end
	end
	for _, m in s.mobs do
		local live = M.alive(s, m)
		m.icon.Visible = live
		locate(m.icon, m)
		if live then
			local mi=mobIds[m.name]
   if mi and not m.hd then
    Rubbit.request(mi)
    local hd=Rubbit.copy(mi)
    if hd then
     m.model:Destroy()
     m.model=hd
     m.hd=true
     m.tag,m.line=tag(hd.PrimaryPart,m.boss and 12 or 6.6)
    end
   end
   if not m.model.Parent then
				m.model.Parent = world
			end
			if m ~= s.bot then
				m.fx = p.x - m.x
				m.fz = p.z - m.z
				if math.abs(m.fx) + math.abs(m.fz) < 0.01 then
					m.fz = 1
				end
			end
			place(m.model, m, 0.55 + math.sin(t * 3 + m.hx) * 0.15)
			m.line.Size = UDim2.fromScale(m.hp / m.max, 0.16)
			m.tag.Parent.Enabled = m.name ~= "SOLARION" and M.distance(p, m) < 39 and M.distance(p, m) > 3
			m.tag.Text = m.name .. "  " .. math.ceil(m.hp)
			m.tag.TextColor3 = hex(m.root > t and pink or ((m.flash or 0) > t and red or white))
		elseif m.model.Parent then
			m.model.Parent = nil
		end
	end
	for _, h in s.heal do
		h.part.Transparency = h.ready <= t and 0.25 or 1
		h.tag.Parent.Enabled = h.ready <= t and M.distance(p, h) < 25 and M.distance(p, h) > 6
	end
	trap.Position = s.trap and v(s.trap.x, 0.74, s.trap.z) or v(0, -30, 0)
	for _, f in s.effects do
		if f.k == "hit" then
			for j = -1, 1 do
				local slash = A.part(
					world,
					"Scratch",
					j == 0 and white or pink,
					v(0.21, 0.31, 3.5),
					c(f.x + j * 0.78, 2.3, f.z) * CFrame.Angles(0.36, 0.52, 0),
					nil,
					true
				)
				Tween:Create(
					slash,
					TweenInfo.new(0.22),
					{ Transparency = 1, Position = slash.CFrame.Position + v(1.1, 1.6, 0.6) }
				):Play()
				game:GetService("Debris"):AddItem(slash, 0.26)
			end
		end
		local piece = A.disc(world, "Pulse", colors[f.k], f.x, 0.81, f.z, 0.65, 0.18, true)
		piece.Transparency = 0.23
		Tween:Create(piece, TweenInfo.new(0.28), { Size = v(0.18, f.r * 2, f.r * 2), Transparency = 1 }):Play()
		game:GetService("Debris"):AddItem(piece, 0.32)
	end
	table.clear(s.effects)
	local left = math.ceil(s.left)
	board.Text = string.format("%d     %02d:%02d     %d", s.blue, math.floor(left / 60), left % 60, s.orange)
	local g, d = M.goal(s, p, 1)
	guide(p, g, d, t)
	local objective = phase <= 60 and "오버드라이브 · 2배 득점"
		or (
			phase <= 120 and "중앙 보스 출현"
			or (phase <= 420 and "상·하단 보스 구역" or "몬스터 처치 → 주황 링 득점")
		)
	hint.Text = t < s.dead and ("부활  " .. math.ceil(s.dead - t))
		or (
			s.channel and (names[s.channel] .. "  " .. math.floor(s.progress * 100) .. "%")
			or (s.untilMsg > t and s.msg or (s.energy == s.cap and "금색 화살표 → 주황 링" or objective))
		)
	boss.Visible = awake or (s.shield or 0) > 0
	boss.Text = awake and ("각성  " .. math.ceil(s.ult - t) .. "초") or ("보호막  " .. math.ceil(s.shield or 0))
	stat.Text = string.format("Lv.%d   HP %d/%d    ◆ %d/%d", s.lv, math.ceil(p.hp), p.max, s.energy, s.cap)
	health.Size = UDim2.fromScale(p.hp / p.max, 1)
	health.BackgroundColor3 = hex(p.hp < p.max * 0.2 and red or "45EA9D")
	xp.Size = UDim2.fromScale(s.xp / 100, 1)
	local dest, dist, word = g, d, "득점 링"
	if s.energy == 0 then
		dist = math.huge
		for _, m in s.mobs do
			if M.alive(s, m) and not m.boss and m ~= s.bot and M.distance(p, m) < dist then
				dest = m
				dist = M.distance(p, m)
				word = m.name
			end
		end
	end
	local ax, az = dest.x - p.x, dest.z - p.z
	local arrow = (math.abs(ax) < 3 and "" or (ax > 0 and "→" or "←"))
		.. (math.abs(az) < 3 and "" or (az > 0 and "↓" or "↑"))
	if s.energy == 0 and target then
		message.Text = touch and "공격 길게 누르기" or "Space 유지 · 자동 공격"
	elseif s.energy == 0 and dist == math.huge then
		message.Text = "몬스터 재등장 대기"
	elseif s.energy > 0 and d <= 8 then
		message.Text = touch and "멈춘 뒤 득점 버튼" or "멈춘 뒤 F · 득점"
	else
		message.Text = word .. "   " .. arrow .. "   " .. math.floor(dist)
	end
	for k, b in buttons do
		local locked = (k == "E" and s.lv < 3) or (k == "R" and s.lv < 9)
		local cd = math.ceil((s.cd[k] or 0) - t)
		local blocked = locked or cd > 0 or (k == "F" and (d > 8 or s.energy == 0))
		b.BackgroundTransparency = blocked and 0.5 or 0.04
		local prefix = touch and "" or ((k == "A" and "Space" or k) .. " ")
		b.Text = prefix
			.. names[k]
			.. (locked and (k == "E" and "\nLv.3" or "\nLv.9") or (cd > 0 and k ~= "A" and ("\n" .. cd) or ""))
	end
end
Run:BindToRenderStep("EVO_Solo", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 49
	local center = v(0, 0, 0)
	if s and not s.done then
		if not paused then
			local dx, dz = dir()
			local remain = math.min(dt, 0.5)
			while remain > 0 do
				local step = math.min(0.04, remain)
				M.step(s, step, dx, dz, attack ~= nil)
				remain -= step
			end
			if s.done then
				finish()
			else
				draw()
			end
		end
		center = v(math.clamp(s.p.x, -95, 95), 0, math.clamp(s.p.z, -48, 48))
	end
	local off = (s and not s.done) and (v(0, 39, 32) * ({ 1, 1.29, 0.85 })[zoom]) or v(0, 158, 139)
	camera.CFrame = CFrame.lookAt(center + off, center)
	camera.Focus = c(center)
end)
