-- Headless client smoke check using simulated events and genuine Lune vector math.
local R = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local all = {}
local function event()
	return {
		Connect = function(self, f)
			self.run = f
		end,
	}
end
local function new(class)
	local props = {
		ClassName = class,
		Name = class,
		InputBegan = event(),
		Activated = event(),
		Destroy = function(self)
			self.Parent = nil
		end,
		ScaleTo = function() end,
		PivotTo = function() end,
		ClearAllChildren = function() end,
	}
	table.insert(all, props)
	return setmetatable({}, {
		__index = props,
		__newindex = function(_, k, val)
			props[k] = val
			if k == "Parent" and val then
				val[props.Name] = props
			end
		end,
	})
end
local draw
local services = {
	Players = { LocalPlayer = {
		WaitForChild = function()
			return {}
		end,
	} },
	ReplicatedStorage = {
		WaitForChild = function(_, n)
			return n
		end,
	},
	UserInputService = {
		InputChanged = event(),
		InputBegan = event(),
		InputEnded = event(),
		WindowFocusReleased = event(),
		IsKeyDown = function()
			return false
		end,
		GetFocusedTextBox = function()
			return nil
		end,
	},
	RunService = {
		BindToRenderStep = function(_, _, _, fn)
			draw = fn
		end,
	},
	Lighting = {},
	Debris = { AddItem = function() end },
	TweenService = {
		Create = function()
			return { Play = function() end }
		end,
	},
}
local observed
local original = require("./src/Match")
local stub = table.clone(original)
stub.new = function(sec)
	observed = original.new(sec)
	return observed
end
local env = {
	game = {
		GetService = function(_, key)
			return services[key]
		end,
	},
	workspace = { CurrentCamera = {}, WaitForChild=function() return nil end },
	Instance = { new = new },
	TweenInfo = { new = function() end },
	require = function(key)
		if key == "Rubbit" then
   return {request=function() end,preload=function() end,state=function()return "BASIC" end,copy=function()return nil end}
  elseif key == "Arena" then
			return require("./src/Arena")
		else
			return stub
		end
	end,
}
for _, k in { "CFrame", "Color3", "UDim", "UDim2", "Vector2", "Vector3", "Enum" } do
	env[k] = R[k]
end
local function click(text)
	for _, p in all do
		if p.Text == text and p.Activated.run then
			p.Activated.run()
			return
		end
	end
	error(text)
end
local file = R.deserializePlace(fs.readFile("EVO_Alpha_0.7.rbxl"))
local script = file:GetService("StarterPlayer").StarterPlayerScripts.EVO.Source
for _, mobile in { false, true } do
	table.clear(all)
	services.UserInputService.TouchEnabled = mobile
	services.UserInputService.KeyboardEnabled = not mobile
	luau.load(script, { environment = env, injectGlobals = true })()
	draw(0.01)
 for _,hero in {"버블콩","터보","코스모","볼케","지퍼","잉키","모플","피아크","비트","루빗","버블콩"} do
  click("다음 ▶")
  local seen=false
  for _,o in all do if o.Text==hero then seen=true end end
  assert(seen,hero)
 end
 click("◀ 이전")
 click("◀ 이전")
 print("PASS hero selector: full cycle and reverse")
 click("3분  ·  빠른 연습")
	draw(0.1)
	local found = 0
	for _, o in all do
		if o.Name == "MovementPad" then
			assert(o.Visible == mobile)
			found += 1
		end
		if o.Name == "ActionA" then
			assert((o.Position.Y.Scale < 0.8) == mobile)
			found += 1
		end
		if o.ClassName == "TextLabel" then
			assert(o.Text ~= "잠김")
		end
	end
	assert(found == 2)
	local guide
	for _, o in all do
		if o.Name == "ScoreGuide" then
			guide = o
		end
	end
	assert(guide and not guide.Visible)
	observed.lv = 8
	observed.energy = 40
	observed.cap = 40
	observed.p.x = 34
	observed.p.z = 14
	observed.p.hp = 1509
	observed.p.max = 1590
	observed.orange = 54
	draw(0.01)
	assert(guide.Visible and (mobile or string.find(guide.Text, "S  ")))
	for _ = 1, 34 do
		original.step(observed, 1 / 30, 0, 1, false)
	end
	draw(0.01)
	assert(guide.Visible and string.find(guide.Text, "득점"))
	original.act(observed, "F", 0, 0)
	for _ = 1, 15 do
		original.step(observed, 1 / 30, 0, 0, true)
	end
	draw(0.01)
	assert(string.find(guide.Text, "득점 중"))
	for _ = 1, 34 do
		original.step(observed, 1 / 30, 0, 0, true)
	end
	draw(0.01)
	assert(observed.blue == 40 and observed.energy == 0 and not guide.Visible)
	print("PASS 40/40, south goal, hold attack while scoring", observed.blue, observed.orange)
	local before = env.workspace.CurrentCamera.CFrame.Position
	services.UserInputService.InputBegan.run(
		{ KeyCode = R.Enum.KeyCode.Z, UserInputType = R.Enum.UserInputType.Keyboard },
		false
	)
	draw(0.01)
	assert((before - env.workspace.CurrentCamera.CFrame.Position).Magnitude > 5)
	click("메뉴")
	click("계속하기")
	for _ = 1, 362 do
		draw(0.5)
	end
	click("10분  ·  다시 도전")
	draw(0.1)
	print("PASS client mock: load, menu, start, render, pause, resume, end, restart")

	for _,k in {{0,14},{301,17.55},{481,18.56},{541,19.4}} do
  observed.t=k[1]
  draw(.016)
  assert(math.abs(services.Lighting.ClockTime-k[2])<.001)
 end
 print("PASS four lighting phases")
 observed.t = 593
	observed.p.x = -14
	observed.p.z = 0
	observed.p.hp = 2021
	observed.p.max = 2080
	observed.lv = 15
	observed.mobs[11].hp = 2832
	draw(0.02)
	local foundBoss = false
	for _, o in all do
		if o.Name == "SolarionHealth" and o.Visible and string.find(o.Text, "2832") then
			foundBoss = true
		end
	end
	assert(foundBoss)
	print("PASS boss HUD at 7s")
	print("PASS controls and camera", mobile and "touch" or "PC")
end
