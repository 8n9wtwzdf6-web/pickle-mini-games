--[[ ============================================================
  04_PalaceClientHUD  (LocalScript)
  붙여넣는 곳 : StarterPlayer → StarterPlayerScripts → LocalScript, 이름 "04_PalaceClientHUD"

  모바일(아이폰)과 PC 공용 HUD · 한국어/영어
    상단  : 어좌 HP · 웨이브 · 처치/클리어 · 신분 · 금전 · 옥패 · 목재 · 석재 · 경험치 · [승급]
    좌측  : 5개 구역 워프 + 조명(낮·노을·밤) + [EN/한글] 언어 전환
    우측  : [채집] [건설] [스킬] [상점] — 상점 안에 '옥패 소환' 탭
    상점  : PalaceShared.DEV_PRODUCTS (옥패·어좌 복원) + GAMEPASSES (게임패스)
    소환  : 1회/5회 · 일반/희귀/영웅/전설 · 황금 변이 · 천장(40회)
  언어: LocalizationService.RobloxLocaleId 가 ko* 면 한국어, 아니면 영어.
        왼쪽 [EN]/[한글] 버튼, PC 단축키 L 로 언제든 바꿀 수 있다.
  서버와 주고받는 이름은 PalaceShared.REMOTES 의 것만 쓴다.
  ============================================================ ]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local LocalizationService = game:GetService("LocalizationService")

local Shared = require(ReplicatedStorage:WaitForChild("PalaceShared"))
local ACTION = ReplicatedStorage:WaitForChild(Shared.REMOTES.ACTION)
local SYNC = ReplicatedStorage:WaitForChild(Shared.REMOTES.SYNC)
local NOTICE = ReplicatedStorage:WaitForChild(Shared.REMOTES.NOTICE)
local IMPACT = ReplicatedStorage:WaitForChild(Shared.REMOTES.IMPACT)
local BANNER = ReplicatedStorage:WaitForChild(Shared.REMOTES.BANNER)
local MON = ReplicatedStorage:WaitForChild(Shared.REMOTES.MONETIZE)
local PROG = ReplicatedStorage:WaitForChild(Shared.REMOTES.PROGRESS)
local ARENA = ReplicatedStorage:WaitForChild(Shared.REMOTES.ARENA)   -- V7 결투장

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- ---------------------------------------------------------------- 언어
local lang = Shared.langFromLocale(LocalizationService.RobloxLocaleId)
local function T(key, ...) return Shared.T(lang, key, ...) end
local function tr(text) return Shared.tr(lang, text) end

-- V5 진행도 (09_Progression 이 보낸다): 도감 · 덱 · 코드 · 임무 · 스테이지 · 배속
local prog = {
	loaded = false, cards = {}, deck = {}, usedCodes = {},
	missions = { date = "", prog = {}, claimed = {} },
	stage = "normal", bestStage = {}, speed = 1, autoSkip = false,
}

-- Restore our last additive offset before the Roblox camera takes its next step.
local shakeEnergy, shakeClock = 0, 0
local shakenCamera, shakenCFrame, unshakenCFrame
IMPACT.OnClientEvent:Connect(function(position, strength)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local distance = (camera.CFrame.Position - position).Magnitude
	shakeEnergy = math.min(0.85, shakeEnergy + strength * math.clamp(1 - distance / 145, 0, 1))
end)
RunService:BindToRenderStep("PalaceShakeRestore", Enum.RenderPriority.Camera.Value - 1, function()
	if shakenCamera and shakenCamera.CFrame == shakenCFrame then shakenCamera.CFrame = unshakenCFrame end
	shakenCamera = nil
end)
RunService:BindToRenderStep("PalaceShakeApply", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local camera = Workspace.CurrentCamera
	shakeEnergy *= math.exp(-9 * dt)
	if not camera or shakeEnergy < 0.015 then return end
	shakeClock += dt
	unshakenCFrame = camera.CFrame
	local dx, dy = math.noise(shakeClock * 35, 3.4) * shakeEnergy, math.noise(shakeClock * 37, 9.8) * shakeEnergy
	camera.CFrame = unshakenCFrame * CFrame.new(dx * 1.2, dy * 1.2, 0) * CFrame.Angles(dy * 0.034, dx * 0.026, 0)
	shakenCamera, shakenCFrame = camera, camera.CFrame
end)

-- ---------------------------------------------------------------- 색
-- V6 2026 로블록스 TD 팔레트 — 네이비 유리 + 네온 시안·금색·크림슨
local UI = {
	bg = Color3.fromRGB(10, 16, 38),        -- rgba(10,16,38) 유리 바탕
	bg2 = Color3.fromRGB(17, 26, 56),
	line = Color3.fromRGB(86, 150, 220),
	gold = Color3.fromRGB(255, 214, 106),
	goldDark = Color3.fromRGB(122, 178, 255),
	text = Color3.fromRGB(234, 242, 255),
	dim = Color3.fromRGB(159, 176, 204),
	red = Color3.fromRGB(255, 61, 99),
	green = Color3.fromRGB(110, 242, 200),
	blue = Color3.fromRGB(56, 230, 255),
	jade = Color3.fromRGB(157, 247, 255),
	purple = Color3.fromRGB(180, 107, 255),
	gray = Color3.fromRGB(144, 158, 184),
	neon = Color3.fromRGB(56, 230, 255),
	crimson = Color3.fromRGB(255, 61, 99),
}

local TIER_COLOR = {
	common = Color3.fromRGB(178, 172, 160),
	rare = Color3.fromRGB(96, 170, 246),
	epic = Color3.fromRGB(186, 128, 246),
	legendary = Color3.fromRGB(255, 196, 74),
}

-- ---------------------------------------------------------------- 위젯 도우미
local function corner(inst, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 8)
	c.Parent = inst
	return c
end

-- V6: 네온 테두리 (UIStroke) — 모든 패널·버튼에 네온 라인을 두른다
local function stroke(inst, color, thickness, transparency)
	local s = Instance.new("UIStroke")
	s.Color = color or UI.neon
	s.Thickness = thickness or 1.5
	s.Transparency = transparency or 0.15
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

-- V6: 그라디언트 배경 (다크 네이비 → 딥 블루, 또는 네온 시안 → 금색)
local function gradient(inst, topColor, bottomColor, rotation)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, topColor or Color3.fromRGB(24, 36, 74)),
		ColorSequenceKeypoint.new(1, bottomColor or Color3.fromRGB(7, 11, 26)),
	})
	g.Rotation = rotation or 90
	g.Parent = inst
	return g
end

-- V6: 유리 패널 (네이비 반투명 + 네온 테두리 + 둥근 모서리)
local function glass(inst, radius, strokeColor, thickness)
	corner(inst, radius or 12)
	gradient(inst, Color3.fromRGB(22, 34, 70), Color3.fromRGB(7, 11, 26), 90)
	stroke(inst, strokeColor or UI.neon, thickness or 1.4, 0.25)
	return inst
end

local function frame(parent, name, pos, size, color, trans)
	local f = Instance.new("Frame")
	f.Name = name
	f.Position = pos
	f.Size = size
	f.BackgroundColor3 = color or UI.bg
	f.BackgroundTransparency = trans or 0
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function label(parent, name, pos, size, text, textColor, maxSize)
	local l = Instance.new("TextLabel")
	l.Name = name
	l.Position = pos
	l.Size = size
	l.BackgroundTransparency = 1
	l.Text = text or ""
	l.TextColor3 = textColor or UI.text
	l.Font = Enum.Font.GothamBold
	l.TextScaled = true
	l.TextWrapped = false
	l.Parent = parent
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = maxSize or 20
	c.MinTextSize = 8
	c.Parent = l
	return l
end

local function button(parent, name, pos, size, text, color, callback)
	local b = Instance.new("TextButton")
	b.Name = name
	b.Position = pos
	b.Size = size
	b.BackgroundColor3 = color or UI.bg2
	b.BorderSizePixel = 0
	b.AutoButtonColor = true
	b.Text = text or ""
	b.TextColor3 = UI.text
	b.Font = Enum.Font.GothamBold
	b.TextScaled = true
	b.Parent = parent
	corner(b, 9)
	gradient(b, Color3.new(math.min(1, (color or UI.bg2).R + 0.10), math.min(1, (color or UI.bg2).G + 0.12), math.min(1, (color or UI.bg2).B + 0.18)),
		Color3.fromRGB(7, 11, 26), 90)
	local st = stroke(b, UI.neon, 1.2, 0.42)
	b:SetAttribute("strokeColor", "neon")
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = 22
	c.MinTextSize = 8
	c.Parent = b
	if callback then
		b.MouseButton1Click:Connect(function()
			local ok, err = pcall(callback)
			if not ok then warn("[PalaceHUD] 버튼 오류: " .. tostring(err)) end
		end)
	end
	return b
end

-- ---------------------------------------------------------------- HUD 루트
local gui = Instance.new("ScreenGui")
gui.Name = "PalaceHUD"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 20
gui.Parent = playerGui

local root = frame(gui, "Root", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), UI.bg, 1)
root.ClipsDescendants = false

-- ---------------------------------------------------------------- 상단 바
local top = frame(root, "TopBar", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0, 82), UI.bg, 0.1)
glass(top, 0, UI.neon, 1.2)
frame(top, "TopLine", UDim2.new(0, 0, 1, -2), UDim2.new(1, 0, 0, 2), UI.neon, 0.15)

-- 1행: 어좌 HP · 웨이브
local throneLabel = label(top, "ThroneLabel", UDim2.new(0, 10, 0, 5), UDim2.new(0, 44, 0, 26), "🐉", UI.gold, 18)
local hpBack = frame(top, "HpBack", UDim2.new(0.045, 0, 0, 7), UDim2.new(0.30, 0, 0, 22), UI.bg2, 0.08)
corner(hpBack, 11)
local hpFill = frame(hpBack, "Fill", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), UI.red, 0.05)
corner(hpFill, 11)
label(hpBack, "HpText", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), "1000 / 1000", UI.text, 18)

local waveLabel = label(top, "WaveLabel", UDim2.new(0.35, 0, 0, 7), UDim2.new(0.20, 0, 0, 22), "", UI.text, 15)
local waveBtn = button(top, "WaveBtn", UDim2.new(0.555, 0, 0, 6), UDim2.new(0.15, 0, 0, 24), T("hud.start"), UI.red, function()
	ACTION:FireServer("WaveStart")
end)
local rightInfo = label(top, "RightInfo", UDim2.new(0.71, 0, 0, 7), UDim2.new(0.28, -12, 0, 22), "", UI.dim, 13)

-- 2행: 신분 · 금전 · 옥패 · 목재 · 석재 · 경험치 · 승급
local rankChip = frame(top, "RankChip", UDim2.new(0, 10, 0, 36), UDim2.new(0.105, 0, 0, 26), UI.goldDark, 0.15)
corner(rankChip, 18)
local rankText = label(rankChip, "RankText", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), "", UI.text, 20)

local moneyText = label(top, "Money", UDim2.new(0.118, 0, 0, 36), UDim2.new(0.115, 0, 0, 26), "", UI.gold, 15)
local jadeText = label(top, "Jade", UDim2.new(0.235, 0, 0, 36), UDim2.new(0.075, 0, 0, 26), "", UI.jade, 15)
local woodText = label(top, "Wood", UDim2.new(0.312, 0, 0, 36), UDim2.new(0.08, 0, 0, 26), "", Color3.fromRGB(214, 178, 116), 14)
local stoneText = label(top, "Stone", UDim2.new(0.394, 0, 0, 36), UDim2.new(0.08, 0, 0, 26), "", Color3.fromRGB(190, 196, 204), 14)

local expBack = frame(top, "ExpBack", UDim2.new(0.478, 0, 0, 40), UDim2.new(0.215, 0, 0, 8), UI.bg2, 0.1)
corner(expBack, 5)
local expFill = frame(expBack, "Fill", UDim2.new(0, 0, 0, 0), UDim2.new(0, 0, 1, 0), UI.blue, 0.1)
corner(expFill, 6)
local expText = label(expBack, "ExpText", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), "", UI.text, 16)

local rankBtn = button(top, "RankBtn", UDim2.new(0.70, 0, 0, 36), UDim2.new(0.115, 0, 0, 26), T("hud.promote"), UI.goldDark, function()
	ACTION:FireServer("RankUp")
end)

local nearText = label(top, "NearPad", UDim2.new(0.82, 0, 0, 36), UDim2.new(0.17, -12, 0, 26), "", UI.dim, 12)

-- ---------------------------------------------------------------- 좌측: 구역 워프 · 조명 · 언어
local left = frame(root, "LeftBar", UDim2.new(0, 10, 0.30, 0), UDim2.new(0, 86, 0, 392), UI.bg, 1)
glass(left, 14, UI.neon, 1.2)
local leftLayout = Instance.new("UIListLayout")
leftLayout.Padding = UDim.new(0, 5)
leftLayout.SortOrder = Enum.SortOrder.LayoutOrder
leftLayout.Parent = left

local function warpTo(zoneId)
	local zone = nil
	for _, z in ipairs(Shared.ZONES) do
		if z.id == zoneId then zone = z end
	end
	if not zone then return end
	local char = player.Character
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if hrp then
		hrp.CFrame = CFrame.new(zone.warp.x, zone.warp.y, zone.warp.z)
	end
end

local orderIndex = 0
local function addLeftButton(text, color, cb)
	orderIndex = orderIndex + 1
	local b = button(left, "Left" .. orderIndex, UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0, 30), text, color, cb)
	if b:FindFirstChildOfClass("TextLabel") then b:FindFirstChildOfClass("TextLabel").TextSize = 14 end
	b.LayoutOrder = orderIndex
	return b
end

local zoneButtons = {}
for _, zone in ipairs(Shared.ZONES) do
	zoneButtons[zone.id] = addLeftButton(Shared.zoneName(zone.id, lang), UI.bg2, function() warpTo(zone.id) end)
end

local spacer = frame(left, "Spacer", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0, 8), UI.bg, 1)
orderIndex = orderIndex + 1
spacer.LayoutOrder = orderIndex

-- V12: 첫 버튼이 확정 시안의 황혼(dusk)이다. 실제 값은 07_PbrLighting 이 Atmosphere 까지 함께 적용한다.
local lightDefs = { { id = "dusk", key = "hud.sunset" }, { id = "day", key = "hud.day" }, { id = "night", key = "hud.night" } }
local lightButtons = {}
for _, l in ipairs(lightDefs) do
	lightButtons[l.id] = addLeftButton(T(l.key), UI.bg2, function()
		local preset = l.id
		local pbr = _G.PALACE_PBR
		if pbr and pbr.setPreset then
			pcall(function() pbr.setPreset(preset) end)
		elseif Shared.PBR then
			local p = Shared.PBR.preset(preset)
			Lighting.ClockTime = p.clockTime
			Lighting.Brightness = p.brightness
			Lighting.ExposureCompensation = p.exposure or 0
			Lighting.Ambient = Color3.fromRGB(p.ambient[1], p.ambient[2], p.ambient[3])
			Lighting.OutdoorAmbient = Color3.fromRGB(p.outdoor[1], p.outdoor[2], p.outdoor[3])
		end
		for id, b in pairs(lightButtons) do
			b.BackgroundColor3 = (id == preset) and UI.goldDark or UI.bg2
		end
	end)
end

local langBtn = addLeftButton(T("hud.langTo"), Color3.fromRGB(44, 62, 58), function() setLang(lang == "en" and "ko" or "en") end)

-- ---------------------------------------------------------------- 우측: 채집 · 건설 · 스킬 · 상점
local right = frame(root, "RightBar", UDim2.new(1, -96, 0.24, 0), UDim2.new(0, 86, 0, 420), UI.bg, 1)
glass(right, 14, UI.neon, 1.2)
local rightLayout = Instance.new("UIListLayout")
rightLayout.Padding = UDim.new(0, 6)
rightLayout.SortOrder = Enum.SortOrder.LayoutOrder
rightLayout.Parent = right

local rOrder = 0
local function addRightButton(text, color, cb, h)
	rOrder = rOrder + 1
	local b = button(right, "Right" .. rOrder, UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0, h or 54), text, color, cb)
	b.LayoutOrder = rOrder
	return b
end

local gatherBtn = addRightButton(T("hud.gather"), Color3.fromRGB(52, 84, 52), function()
	ACTION:FireServer("GatherNearest")
end)
local buildBtn = addRightButton(T("hud.build"), Color3.fromRGB(96, 72, 40), function()
	openModal("build")
end)
local skillBtn = addRightButton(T("hud.skill"), Color3.fromRGB(70, 50, 86), function()
	ACTION:FireServer("Skill")
end, 64)
local shopBtn = addRightButton(T("hud.shop"), Color3.fromRGB(84, 56, 46), function()
	openShopModal("shop")
end)
-- V5: 로비(스테이지·덱·임무·코드) · 전투 2배속 · 자동 웨이브
local lobbyBtn = addRightButton(T("lobby.title"), Color3.fromRGB(74, 62, 96), function()
	openLobbyModal("stage")
end, 46)
local speedBtn = addRightButton(T("hud.speed"), Color3.fromRGB(70, 58, 44), function()
	PROG:FireServer("Speed", ((prog.speed or 1) < 2))
end, 42)
local autoBtn = addRightButton(T("hud.auto"), Color3.fromRGB(58, 64, 60), function()
	PROG:FireServer("Auto", (not prog.autoSkip))
end, 42)
-- V6: 위인 스킬 일제 발동
local heroBtn = addRightButton("🏛️ " .. T("hero.burst"), Color3.fromRGB(20, 110, 96), function()
	PROG:FireServer("HeroBurst")
end, 46)

local function updateSpeedButtons()
	local on = (prog.speed or 1) > 1
	if speedBtn then
		speedBtn.Text = T("hud.speed") .. (on and " ON" or " OFF")
		speedBtn.BackgroundColor3 = on and Color3.fromRGB(150, 104, 36) or Color3.fromRGB(70, 58, 44)
	end
	if autoBtn then
		autoBtn.Text = T("hud.auto") .. (prog.autoSkip and " ON" or " OFF")
		autoBtn.BackgroundColor3 = prog.autoSkip and Color3.fromRGB(60, 96, 84) or Color3.fromRGB(58, 64, 60)
	end
	if heroBtn then
		local cd = math.max(0, tonumber(prog.heroBurstCd) or 0)
		if cd > 0 then
			heroBtn.Text = "🏛️ " .. cd .. "s"
			heroBtn.BackgroundColor3 = Color3.fromRGB(52, 62, 78)
		else
			heroBtn.Text = "🏛️ " .. T("hero.burst")
			heroBtn.BackgroundColor3 = Color3.fromRGB(20, 110, 96)
		end
	end
end
updateSpeedButtons()

-- ---------------------------------------------------------------- 토스트
local toast = frame(root, "Toast", UDim2.new(0.5, -180, 0.80, 0), UDim2.new(0, 360, 0, 44), UI.bg, 0.06)
glass(toast, 12, UI.neon, 1.3)
toast.Visible = false
local toastText = label(toast, "Text", UDim2.new(0, 10, 0, 0), UDim2.new(1, -20, 1, 0), "", UI.text, 20)
toastText.TextWrapped = true

local toastUntil = 0
local softClock = 0

local function showToast(text, kind)
	local color = UI.text
	if kind == "gold" then color = UI.gold
	elseif kind == "red" or kind == "warn" then color = Color3.fromRGB(240, 150, 120)
	elseif kind == "info" then color = UI.dim end
	toastText.TextColor3 = color
	toastText.Text = tostring(text or "")
	toast.Visible = true
	toastUntil = softClock + 3.2
end

-- ---------------------------------------------------------------- V8 모던 크레스트 리본 배너
-- 사선 메탈 리본 + 측면 날개 + 크레스트 엠블럼 + 키커/제목/부제. 웨이브·보스·승급·잭팟이 색만 바꾼다.
local banner = frame(root, "Banner", UDim2.new(0.5, -240, 0.30, 0), UDim2.new(0, 480, 0, 104), UI.bg, 1)
banner.Visible = false
banner.ClipsDescendants = false

local function wing(name, x, rot)
	local w = frame(banner, name, UDim2.new(0, x, 0.5, -24), UDim2.new(0, 68, 0, 48), UI.gold, 0)
	w.Rotation = rot
	w.ZIndex = 1
	local g = gradient(w, Color3.fromRGB(255, 242, 200), Color3.fromRGB(150, 96, 26), 90)
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(1, 0.75),
	})
	w.Visible = true
	return w
end
local wingL = wing("WingL", -34, -12)
local wingR = wing("WingR", 446, 12)

local ribbon = frame(banner, "Ribbon", UDim2.new(0, 18, 0, 8), UDim2.new(1, -36, 1, -16), UI.bg, 0)
ribbon.ZIndex = 2
glass(ribbon, 14, UI.gold, 2.6)
local ribbonGrad = gradient(ribbon, Color3.fromRGB(16, 26, 56), Color3.fromRGB(5, 8, 20), 90)

-- 크레스트(마름모 엠블럼)
local crest = frame(banner, "Crest", UDim2.new(0.5, -16, 0, -12), UDim2.new(0, 32, 0, 32), UI.gold, 0)
crest.Rotation = 45
crest.ZIndex = 5
gradient(crest, Color3.fromRGB(255, 244, 201), Color3.fromRGB(182, 112, 12), 90)
local crestIcon = label(crest, "Icon", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), "🏯", UI.goldDark, 15)
crestIcon.Rotation = -45
crestIcon.ZIndex = 6
crestIcon.TextScaled = false

local kicker = label(banner, "Kicker", UDim2.new(0, 44, 0, 22), UDim2.new(1, -88, 0, 16), "WAVE", UI.gold, 13)
kicker.Font = Enum.Font.GothamBlack
kicker.ZIndex = 4
local bannerTitle = label(banner, "Title", UDim2.new(0, 44, 0, 38), UDim2.new(1, -88, 0, 38), "", UI.neon, 30)
bannerTitle.Font = Enum.Font.GothamBlack
bannerTitle.ZIndex = 4
local titleGrad = Instance.new("UIGradient")
titleGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
	ColorSequenceKeypoint.new(0.55, Color3.fromRGB(168, 240, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(47, 168, 255)),
})
titleGrad.Rotation = 90
titleGrad.Parent = bannerTitle
local bannerSub = label(banner, "Sub", UDim2.new(0, 44, 0, 76), UDim2.new(1, -88, 0, 20), "", UI.text, 15)
bannerSub.TextWrapped = true
bannerSub.ZIndex = 4
local bannerStroke = ribbon:FindFirstChildOfClass("UIStroke")

-- 은은한 빛 줄기 (장식)
local function boltDeco(inx, rot, col)
	local b = frame(banner, "Bolt", UDim2.new(inx, 0, 0.06, 0), UDim2.new(0, 3, 0.88, 0), Color3.new(1, 1, 1), 0.45)
	b.Rotation = rot
	b.ZIndex = 3
	gradient(b, Color3.new(1, 1, 1), col or UI.neon, 90)
	return b
end
boltDeco(0.10, 14, UI.neon)
boltDeco(0.90, -14, UI.gold)

local bannerUntil = 0

local function showBanner(title, sub, style)
	local accent = UI.neon
	local kick = "WAVE"
	local icon = "🏯"
	local top = Color3.fromRGB(16, 28, 62)
	if style == "rift" then
		accent, kick, icon = UI.crimson, "PLAGUE RIFT", "☠️"
		top = Color3.fromRGB(54, 10, 30)
	elseif style == "jackpot" then
		accent, kick, icon = UI.gold, "JACKPOT", "🏆"
		top = Color3.fromRGB(60, 42, 8)
	elseif style == "hook" then
		accent, kick, icon = Color3.fromRGB(168, 240, 255), "ALERT", "⚠️"
	elseif style == "rank" then
		accent, kick, icon = Color3.fromRGB(186, 150, 255), "RANK UP", "👑"
	elseif style == "boss" then
		accent, kick, icon = Color3.fromRGB(208, 120, 255), "BOSS", "👹"
	elseif style == "wave" then
		accent, kick, icon = Color3.fromRGB(255, 214, 106), "WAVE", "🏯"
		top = Color3.fromRGB(20, 52, 96)
	end
	if bannerStroke then bannerStroke.Color = accent end
	ribbonGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, top),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(5, 8, 20)),
	})
	titleGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.5, accent:Lerp(Color3.fromRGB(255, 255, 255), 0.55)),
		ColorSequenceKeypoint.new(1, accent),
	})
	kicker.Text = kick
	kicker.TextColor3 = accent
	crestIcon.Text = icon
	bannerTitle.Text = tostring(title or "")
	bannerSub.Text = tostring(sub or "")
	bannerSub.TextColor3 = Color3.fromRGB(255, 238, 203)
	banner.Visible = true
	banner.Size = UDim2.new(0, 420, 0, 90)
	banner.Position = UDim2.new(0.5, -210, 0.31, 0)
	wingL.BackgroundTransparency = 0.15
	wingR.BackgroundTransparency = 0.15
	bannerUntil = softClock + 2.8
	TweenService:Create(banner, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = UDim2.new(0, 480, 0, 104),
		Position = UDim2.new(0.5, -240, 0.30, 0),
	}):Play()
	ribbon.BackgroundTransparency = 0.02
end
BANNER.OnClientEvent:Connect(function(title, sub, style)
	showBanner(tr(tostring(title or "")), tr(tostring(sub or "")), tostring(style or "rank"))
end)

-- ---------------------------------------------------------------- V8 위인 소환 컷신
local cut = frame(root, "Cutscene", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), Color3.fromRGB(2, 4, 12), 0.12)
cut.Visible = false
cut.Active = true
local cutPillar = frame(cut, "Pillar", UDim2.new(0.5, -24, 0, 0), UDim2.new(0, 48, 1, 0), Color3.new(1, 1, 1), 0)
local pg = gradient(cutPillar, Color3.fromRGB(255, 244, 200), Color3.fromRGB(160, 240, 255), 90)
pg.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.45, 0.45),
	NumberSequenceKeypoint.new(0.8, 0.05),
	NumberSequenceKeypoint.new(1, 0.7),
})
local cutIcon = label(cut, "Icon", UDim2.new(0.5, -70, 0.42, -70), UDim2.new(0, 140, 0, 140), "⚓", UI.gold, 64)
cutIcon.Font = Enum.Font.GothamBlack
local cutKick = label(cut, "Kicker", UDim2.new(0, 0, 0.55, 0), UDim2.new(1, 0, 0, 24), T("cut.kicker"), UI.gold, 16)
cutKick.Font = Enum.Font.GothamBlack
local cutName = label(cut, "Name", UDim2.new(0, 0, 0.58, 0), UDim2.new(1, 0, 0, 48), "", UI.text, 40)
cutName.Font = Enum.Font.GothamBlack
local cutQuote = label(cut, "Quote", UDim2.new(0, 40, 0.66, 0), UDim2.new(1, -80, 0, 52), "", UI.gold, 18)
cutQuote.TextWrapped = true
local cutUntil = 0

local function showCutscene(heroId)
	local hero = Shared.HERO_BY_ID[heroId]
	if not hero then return end
	local col = UI.gold
	if hero.tier == "mythic" then col = Color3.fromRGB(255, 134, 214)
	elseif hero.tier == "legendary" then col = UI.gold
	else col = Color3.fromRGB(186, 128, 246) end
	cutIcon.Text = hero.icon
	cutIcon.TextColor3 = col
	cutKick.Text = T("cut.kicker") .. " · " .. Shared.heroTierName(hero.tier, lang)
	cutKick.TextColor3 = col
	cutName.Text = (lang == "en" and hero.en) or hero.ko
	cutQuote.Text = Shared.heroQuote(heroId, lang)
	cut.Visible = true
	cut.BackgroundTransparency = 0.9
	cutUntil = softClock + 3.0
	TweenService:Create(cut, TweenInfo.new(0.25), { BackgroundTransparency = 0.12 }):Play()
end
cut.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		cutUntil = 0
	end
end)

-- ---------------------------------------------------------------- 모달 틀
local modal = frame(root, "Modal", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), Color3.fromRGB(0, 0, 0), 0.45)
modal.Visible = false
modal.Active = true
local panel = frame(modal, "Panel", UDim2.new(0.5, 0, 0.5, 0), UDim2.new(0.9, 0, 0.78, 0), UI.bg, 0.02)
glass(panel, 18, UI.neon, 1.8)
local sizeLimit = Instance.new("UISizeConstraint")
sizeLimit.MaxSize = Vector2.new(560, 660)
sizeLimit.MinSize = Vector2.new(280, 320)
sizeLimit.Parent = panel

local modalTitle = label(panel, "Title", UDim2.new(0, 16, 0, 12), UDim2.new(1, -90, 0, 34), T("build.title"), UI.gold, 24)
local modalSub = label(panel, "Sub", UDim2.new(0, 16, 0, 48), UDim2.new(1, -32, 0, 26), "", UI.dim, 16)
local closeBtn = button(panel, "Close", UDim2.new(1, -76, 0, 12), UDim2.new(0, 60, 0, 32), T("hud.close"), UI.bg2, function()
	closeModal()
end)

local scroll = Instance.new("ScrollingFrame")
scroll.Name = "Scroll"
scroll.Position = UDim2.new(0, 12, 0, 82)
scroll.Size = UDim2.new(1, -24, 1, -96)
scroll.BackgroundTransparency = 1
scroll.BorderSizePixel = 0
scroll.ScrollBarThickness = 6
scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
scroll.Parent = panel
local rows = frame(scroll, "Rows", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0, 0), UI.bg, 1)
local rowsLayout = Instance.new("UIListLayout")
rowsLayout.Padding = UDim.new(0, 8)
rowsLayout.SortOrder = Enum.SortOrder.LayoutOrder
rowsLayout.Parent = rows

local menuData = { build = {}, nearPad = 0, nearPadZone = "" }
local modalMode = "build"
local padInfo = nil

-- 상점 · 소환 상태 (서버 08_Monetization 이 보낸다)
local shopData = {
	jade = 0, pity = 0, pityLimit = Shared.GACHA.PITY,
	cost1 = Shared.CFG.GACHA_COST1, cost5 = Shared.CFG.GACHA_COST5,
	products = {}, passes = {}, studio = false, loaded = false,
}
local gachaResults = {}
local shopTab = "shop"

local rowTotal = 0

local function clearRows()
	for _, c in ipairs(rows:GetChildren()) do
		if c.Name == "Row" then c:Destroy() end
	end
	rowTotal = 0
end

local function finishRows()
	rows.Size = UDim2.new(1, 0, 0, rowTotal + 8)
	scroll.CanvasSize = UDim2.new(0, 0, 0, rowTotal + 16)
end

local function buildRow(index, height)
	local row = frame(rows, "Row", UDim2.new(0, 0, 0, 0), UDim2.new(1, -6, 0, height), UI.bg2, 0.15)
	row.LayoutOrder = index
	corner(row, 10)
	rowTotal = rowTotal + height + 8
	return row
end

local function sendBuild(padId, btype)
	ACTION:FireServer("Build", padId, btype)
end

-- 건설 목록 (이름·설명·가격 모두 언어에 맞춰)
local function buildItemTexts(item)
	local cost = { money = item.costMoney or 0, wood = item.costWood or 0, stone = item.costStone or 0 }
	return Shared.buildingName(item.key, lang), Shared.buildingDesc(item.key, lang), Shared.costText(cost, lang)
end

local function openBuildRows()
	clearRows()
	local target = menuData.nearPad or 0
	if padInfo and padInfo.padId then target = padInfo.padId end
	local zoneName = tr((padInfo and padInfo.zoneName) or menuData.nearPadZone or "")
	modalTitle.Text = T("build.title")
	if target ~= 0 then
		modalSub.Text = T("build.where", zoneName, target)
	else
		modalSub.Text = T("build.none")
	end
	local i = 0
	for _, item in ipairs(menuData.build) do
		i = i + 1
		local row = buildRow(i, 76)
		local name, desc, costText = buildItemTexts(item)
		label(row, "Name", UDim2.new(0, 12, 0, 6), UDim2.new(0, 132, 0, 26), name, UI.gold, 22)
		label(row, "Cost", UDim2.new(0, 12, 0, 32), UDim2.new(1, -120, 0, 24), costText, UI.dim, 16)
		label(row, "Desc", UDim2.new(0, 12, 0, 54), UDim2.new(1, -120, 0, 18), desc, UI.dim, 13)
		button(row, "Do", UDim2.new(1, -102, 0, 21), UDim2.new(0, 90, 0, 34), T("build.do"), UI.goldDark, function()
			if target == 0 then
				showToast(T("build.moveFirst"), "warn")
				return
			end
			sendBuild(target, item.key)
		end)
	end
	finishRows()
end

local function openPadRows()
	clearRows()
	if not padInfo then return end
	modalTitle.Text = T("build.padTitle", padInfo.padId)
	local zoneName = tr(padInfo.zoneName or "")
	local buildingName = tr(padInfo.buildingName or "")
	if padInfo.empty then
		modalSub.Text = T("build.empty", zoneName)
		local i = 0
		for _, item in ipairs(menuData.build) do
			i = i + 1
			local row = buildRow(i, 76)
			local name, desc, costText = buildItemTexts(item)
			label(row, "Name", UDim2.new(0, 12, 0, 6), UDim2.new(0, 132, 0, 26), name, UI.gold, 22)
			label(row, "Cost", UDim2.new(0, 12, 0, 32), UDim2.new(1, -120, 0, 24), costText, UI.dim, 16)
			label(row, "Desc", UDim2.new(0, 12, 0, 54), UDim2.new(1, -120, 0, 18), desc, UI.dim, 13)
			button(row, "Do", UDim2.new(1, -102, 0, 21), UDim2.new(0, 90, 0, 34), T("build.do"), UI.goldDark, function()
				sendBuild(padInfo.padId, item.key)
			end)
		end
		finishRows()
	else
		modalSub.Text = buildingName .. " Lv." .. tostring(padInfo.lv) .. " · " .. zoneName
		local row = buildRow(1, 96)
		label(row, "Name", UDim2.new(0, 12, 0, 8), UDim2.new(1, -120, 0, 26), buildingName .. " Lv." .. tostring(padInfo.lv), UI.gold, 22)
		label(row, "Cost", UDim2.new(0, 12, 0, 38), UDim2.new(1, -120, 0, 22), T("build.upgradeCost", tr(padInfo.upgradeText or "")), UI.dim, 15)
		label(row, "Refund", UDim2.new(0, 12, 0, 62), UDim2.new(1, -120, 0, 22), T("build.refund", tr(padInfo.refundText or "")), UI.dim, 15)
		if padInfo.lv < 3 then
			button(row, "Up", UDim2.new(1, -102, 0, 12), UDim2.new(0, 90, 0, 34), T("build.up"), UI.goldDark, function()
				ACTION:FireServer("Upgrade", padInfo.padId)
			end)
		end
		button(row, "Demolish", UDim2.new(1, -102, 0, 54), UDim2.new(0, 90, 0, 32), T("build.demolish"), Color3.fromRGB(110, 52, 46), function()
			ACTION:FireServer("Demolish", padInfo.padId)
		end)
		finishRows()
	end
end

-- ---------------------------------------------------------------- 상점 · 옥패 소환
local function nameOf(entry)
	return (lang == "en" and entry.nameEn) or entry.name
end

local function descOf(entry)
	return (lang == "en" and entry.descEn) or entry.desc
end

local function renderShopModal()
	clearRows()
	modalTitle.Text = T("shop.title")
	if shopData.loaded then
		modalSub.Text = shopData.studio and T("shop.sub", math.floor(shopData.jade or 0)) or T("shop.subLive", math.floor(shopData.jade or 0))
	else
		modalSub.Text = T("hud.loading")
	end

	-- 탭 줄
	local tabsRow = buildRow(1, 34)
	tabsRow.BackgroundTransparency = 1
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 8)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabsRow
	for _, tab in ipairs({ { id = "shop", key = "shop.tabShop" }, { id = "gacha", key = "shop.tabGacha" } }) do
		local cell = Instance.new("Frame")
		cell.BackgroundTransparency = 1
		cell.Size = UDim2.new(0.5, -4, 1, 0)
		cell.LayoutOrder = (tab.id == "shop") and 1 or 2
		cell.Parent = tabsRow
		local active = (shopTab == tab.id)
		local b = button(cell, "TabBtn", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), T(tab.key),
			active and UI.goldDark or UI.bg2, function()
				shopTab = tab.id
				renderShopModal()
			end)
		b.TextColor3 = active and Color3.fromRGB(255, 240, 210) or UI.dim
	end

	local index = 1
	if shopTab == "shop" then
		-- 옥패 · 어좌 상품
		index = index + 1
		local head = buildRow(index, 24)
		head.BackgroundTransparency = 1
		label(head, "Head", UDim2.new(0, 4, 0, 0), UDim2.new(1, -8, 1, 0), T("shop.products"), UI.gold, 16)
		for _, item in ipairs(shopData.products or {}) do
			index = index + 1
			local row = buildRow(index, 74)
			label(row, "Icon", UDim2.new(0, 8, 0, 22), UDim2.new(0, 44, 0, 32), item.icon or "💠", UI.text, 26)
			label(row, "Name", UDim2.new(0, 58, 0, 6), UDim2.new(1, -170, 0, 26), nameOf(item), UI.gold, 20)
			label(row, "Desc", UDim2.new(0, 58, 0, 34), UDim2.new(1, -170, 0, 34), descOf(item), UI.dim, 14)
			local btnText = item.sandbox and T("shop.test") or T("shop.buy")
			button(row, "Buy", UDim2.new(1, -110, 0, 20), UDim2.new(0, 100, 0, 34), btnText, UI.goldDark, function()
				MON:FireServer("BuyProduct", item.key)
			end)
		end

		-- V9: 기간제 이용권 (1일 / 7일 · 남은 시간 표시)
		index = index + 1
		local head2 = buildRow(index, 24)
		head2.BackgroundTransparency = 1
		label(head2, "Head", UDim2.new(0, 4, 0, 0), UDim2.new(1, -8, 1, 0), "⏳ " .. T("v9.pass"), UI.gold, 16)
		for _, item in ipairs(shopData.passes or {}) do
			index = index + 1
			local row = buildRow(index, 96)
			label(row, "Icon", UDim2.new(0, 8, 0, 30), UDim2.new(0, 44, 0, 32), item.icon or "👑", UI.text, 26)
			label(row, "Name", UDim2.new(0, 58, 0, 4), UDim2.new(1, -20, 0, 24), nameOf(item), UI.gold, 19)
			label(row, "Desc", UDim2.new(0, 58, 0, 28), UDim2.new(1, -20, 0, 20), descOf(item), UI.dim, 14)
			local leftText = item.leftText
			if lang == "en" then leftText = item.leftTextEn end
			label(row, "Left", UDim2.new(0, 58, 0, 48), UDim2.new(1, -20, 0, 18),
				item.owned and T("v9.passLeft", tostring(leftText or "")) or T("v9.passNone"),
				item.owned and UI.jade or UI.dim, 13)
			index = index + 1
			local row2 = buildRow(index, 36)
			for tIndex, tier in ipairs(item.tiers or {}) do
				local hours = tier.hours
				local label2 = (hours == 24) and ("🌙 " .. T("v9.pass") .. " 1일 · 💠" .. tostring(tier.jade))
					or ("🌞 " .. T("v9.pass") .. " 7일 · 💠" .. tostring(tier.jade))
				local x = (tIndex == 1) and UDim2.new(0, 6, 0, 2) or UDim2.new(0.52, 0, 0, 2)
				button(row2, "Buy" .. tostring(tIndex), x, UDim2.new(0.48, -6, 0, 30), label2, UI.goldDark, function()
					MON:FireServer("BuyProduct", tier.key)
				end)
			end
		end

		index = index + 1
		local note = buildRow(index, 30)
		note.BackgroundTransparency = 1
		label(note, "Note", UDim2.new(0, 4, 0, 0), UDim2.new(1, -8, 1, 0),
			shopData.studio and T("shop.testNote") or "", UI.dim, 13)
	else
		-- 천장 게이지
		index = index + 1
		local pityRow = buildRow(index, 46)
		local limit = math.max(tonumber(shopData.pityLimit) or Shared.GACHA.PITY, 1)
		local pity = math.clamp(tonumber(shopData.pity) or 0, 0, limit)
		local barBack = frame(pityRow, "BarBack", UDim2.new(0, 10, 0, 30), UDim2.new(1, -20, 0, 10), UI.bg, 0.1)
		corner(barBack, 5)
		local barFill = frame(barBack, "Fill", UDim2.new(0, 0, 0, 0), UDim2.new(pity / limit, 0, 1, 0), UI.gold, 0)
		corner(barFill, 5)
		label(pityRow, "Pity", UDim2.new(0, 10, 0, 2), UDim2.new(1, -20, 0, 22), T("gacha.pity", pity, limit, math.max(limit - pity, 0)), UI.dim, 14)

		-- 1회 / 5회
		index = index + 1
		local btnRow = buildRow(index, 58)
		btnRow.BackgroundTransparency = 1
		button(btnRow, "Pull1", UDim2.new(0, 4, 0, 4), UDim2.new(0.5, -8, 1, -8), T("gacha.pull1", shopData.cost1 or 50), UI.goldDark, function()
			MON:FireServer("Gacha", 1)
		end)
		button(btnRow, "Pull5", UDim2.new(0.5, 4, 0, 4), UDim2.new(0.5, -8, 1, -8), T("gacha.pull5", shopData.cost5 or 225), Color3.fromRGB(126, 62, 132), function()
			MON:FireServer("Gacha", 5)
		end)

		-- 위인 소환 (거상식): 전용 스킬을 가진 조선 위인 5인
		index = index + 1
		local heroHead = buildRow(index, 24)
		heroHead.BackgroundTransparency = 1
		label(heroHead, "Head", UDim2.new(0, 4, 0, 0), UDim2.new(1, -8, 1, 0),
			"🏛️ " .. T("hero.tabTitle"), UI.gold, 15)
		for _, h in ipairs(Shared.GREAT_FIGURES or {}) do
			index = index + 1
			local heroRow = buildRow(index, 48)
			label(heroRow, "Icon", UDim2.new(0, 6, 0, 8), UDim2.new(0, 32, 0, 30), h.icon, UI.text, 20)
			label(heroRow, "Name", UDim2.new(0, 42, 0, 4), UDim2.new(1, -50, 0, 20),
				(lang == "en" and h.en) or h.ko, UI.gold, 15)
			label(heroRow, "Skill", UDim2.new(0, 42, 0, 24), UDim2.new(1, -50, 0, 18),
				Shared.heroSkillName(h.id, lang) .. " · " .. T("hero.cd", Shared.heroSkillOf(h.id).cd),
				UI.blue, 11)
		end

		-- 확률표
		index = index + 1
		local rateRow = buildRow(index, 30)
		local lucky = (tonumber(shopData.pityLimit) or Shared.GACHA.PITY) <= Shared.GACHA.PITY_LUCKY
		label(rateRow, "Rates", UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, 0), lucky and T("gacha.ratesLucky") or T("gacha.rates"), UI.dim, 13)

		-- 결과
		index = index + 1
		local head = buildRow(index, 24)
		head.BackgroundTransparency = 1
		label(head, "Head", UDim2.new(0, 4, 0, 0), UDim2.new(1, -8, 1, 0), T("gacha.results"), UI.gold, 16)
		if #gachaResults == 0 then
			index = index + 1
			local empty = buildRow(index, 34)
			empty.BackgroundTransparency = 1
			label(empty, "Empty", UDim2.new(0, 4, 0, 0), UDim2.new(1, -8, 1, 0), T("gacha.empty"), UI.dim, 13)
		else
			for _, r in ipairs(gachaResults) do
				index = index + 1
				local reward = Shared.gachaReward(r.id)
				local tier = Shared.GACHA.TIERS[r.tier] or Shared.GACHA.TIERS.common
				local color = TIER_COLOR[r.tier] or UI.gray
				if r.golden then color = Color3.fromRGB(255, 214, 96) end
				local row = buildRow(index, 42)
				label(row, "Icon", UDim2.new(0, 6, 0, 4), UDim2.new(0, 34, 0, 34), reward and reward.icon or "✨", color, 22)
				local text = reward and ((lang == "en" and reward.en) or reward.ko) or r.id
				label(row, "Name", UDim2.new(0, 44, 0, 2), UDim2.new(0.68, 0, 0, 24), text, UI.text, 17)
				label(row, "Tier", UDim2.new(0, 44, 0, 22), UDim2.new(0.68, 0, 0, 18),
					((lang == "en" and tier.en) or tier.ko) .. (r.golden and (" · " .. T("gacha.golden")) or ""), color, 13)
			end
		end
	end

	finishRows()
end

function openShopModal(tab)
	modalMode = "shop"
	padInfo = nil
	shopTab = tab or "shop"
	modal.Visible = true
	renderShopModal()
	MON:FireServer("Info")
end

function openModal(mode)
	modalMode = mode
	padInfo = nil
	modal.Visible = true
	if mode == "shop" then
		openShopModal("shop")
		return
	end
	if mode == "lobby" then
		openLobbyModal("stage")
		return
	end
	modalTitle.Text = T("build.title")
	ACTION:FireServer("Menu")
	openBuildRows()
end

function closeModal()
	modal.Visible = false
	padInfo = nil
	local duel = root:FindFirstChild("ArenaDuel")
	if duel then duel.Visible = false end
end

function openPadModal(info)
	padInfo = info
	modalMode = "pad"
	modal.Visible = true
	modalTitle.Text = T("build.padTitle", info.padId)
	ACTION:FireServer("Menu")
	if #menuData.build == 0 then
		modalSub.Text = T("hud.loading")
	else
		openPadRows()
	end
end

-- ---------------------------------------------------------------- V5 로비 (스테이지 · 덱 · 임무 · 코드)
local lobbyTab = "stage"

local function cardById(id)
	for _, c in ipairs(prog.cards or {}) do
		if c.id == id then return c end
	end
	return nil
end

local function deckHas(id)
	for _, v in ipairs(prog.deck or {}) do
		if v == id then return true end
	end
	return false
end

local function cardName(c)
	return (lang == "en" and c.en) or c.ko
end

local function tabRow(index, items)
	local row = buildRow(index, 34)
	row.BackgroundTransparency = 1
	local lay = Instance.new("UIListLayout")
	lay.FillDirection = Enum.FillDirection.Horizontal
	lay.Padding = UDim.new(0, 6)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Parent = row
	for i, it in ipairs(items) do
		local cell = Instance.new("Frame")
		cell.BackgroundTransparency = 1
		cell.Size = UDim2.new(1 / #items, -5, 1, 0)
		cell.LayoutOrder = i
		cell.Parent = row
		local active = (lobbyTab == it.id)
		local b = button(cell, "Tab", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), it.text,
			active and UI.goldDark or UI.bg2, function()
				lobbyTab = it.id
				if it.id == "arena" then ARENA:FireServer("Info") end
				renderLobbyModal()
			end)
		b.TextSize = (#items >= 8) and 13 or 15
		b.TextColor3 = active and Color3.fromRGB(255, 240, 210) or UI.dim
	end
	return row
end

local function renderStageTab(index)
	for _, id in ipairs(Shared.STAGE_ORDER) do
		index = index + 1
		local st = Shared.STAGES[id]
		local row = buildRow(index, 72)
		label(row, "Icon", UDim2.new(0, 8, 0, 18), UDim2.new(0, 40, 0, 34), st.icon, UI.text, 24)
		label(row, "Name", UDim2.new(0, 52, 0, 6), UDim2.new(1, -190, 0, 24), (lang == "en" and st.en) or st.ko, UI.gold, 19)
		label(row, "Desc", UDim2.new(0, 52, 0, 30), UDim2.new(1, -190, 0, 18), (lang == "en" and st.descEn) or st.descKo, UI.dim, 13)
		label(row, "Best", UDim2.new(0, 52, 0, 50), UDim2.new(1, -190, 0, 18),
			T("lobby.best", (prog.bestStage and prog.bestStage[id]) or 0), UI.dim, 12)
		local active = (prog.stage == id)
		button(row, "Pick", UDim2.new(1, -118, 0, 19), UDim2.new(0, 108, 0, 32),
			active and T("lobby.selected") or T("lobby.pick"), active and UI.bg2 or UI.goldDark, function()
				if not active then PROG:FireServer("Stage", id) end
			end)
	end
	index = index + 1
	local row = buildRow(index, 46)
	label(row, "AutoLbl", UDim2.new(0, 12, 0, 12), UDim2.new(0.5, 0, 0, 24), T("hud.auto"), UI.text, 16)
	button(row, "AutoBtn", UDim2.new(0.52, 0, 0, 7), UDim2.new(0.46, -12, 0, 32),
		prog.autoSkip and T("auto.on") or T("auto.off"), prog.autoSkip and UI.goldDark or UI.bg2, function()
			PROG:FireServer("Auto", (not prog.autoSkip))
		end)
	return index
end

local function renderDeckTab(index)
	index = index + 1
	local slots = tonumber(prog.slots) or Shared.deckSlotCount(prog)
	local head = buildRow(index, 26)
	head.BackgroundTransparency = 1
	label(head, "DeckHead", UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, 0),
		T("lobby.deckSlots", #(prog.deck or {}), slots), UI.gold, 16)
	-- V8 황금 5번째 칸: 잠겨 있으면 해금 줄을 먼저 보여 준다
	if not prog.slot5 then
		index = index + 1
		local gold = buildRow(index, 44)
		gold.BackgroundColor3 = Color3.fromRGB(46, 34, 10)
		label(gold, "Gold", UDim2.new(0, 8, 0, 6), UDim2.new(1, -150, 0, 18), "🌟 " .. T("slot5.locked"), UI.gold, 15)
		label(gold, "GoldDs", UDim2.new(0, 8, 0, 24), UDim2.new(1, -150, 0, 16), T("slot5.desc"), UI.dim, 11)
		button(gold, "Unlock", UDim2.new(1, -136, 0, 6), UDim2.new(0, 128, 0, 32), T("slot5.unlock"), UI.goldDark, function()
			PROG:FireServer("UnlockSlot")
		end)
	end
	for slot = 1, math.max(Shared.DECK_SLOT_MAX, slots) do
		if slot > slots then
			index = index + 1
			local locked = buildRow(index, 34)
			locked.BackgroundColor3 = Color3.fromRGB(30, 24, 10)
			label(locked, "Lock", UDim2.new(0, 8, 0, 6), UDim2.new(1, -16, 0, 22), "🔒 " .. T("slot5.locked"), UI.dim, 13)
		else
		index = index + 1
		local id = (prog.deck or {})[slot]
		local c = id and cardById(id) or nil
		local row = buildRow(index, 54)
		label(row, "Icon", UDim2.new(0, 8, 0, 9), UDim2.new(0, 38, 0, 34), c and c.icon or "＋", c and UI.text or UI.dim, 22)
		label(row, "Name", UDim2.new(0, 50, 0, 7), UDim2.new(1, -160, 0, 22), c and cardName(c) or "-", c and UI.text or UI.dim, 16)
		if c then
			-- V9: 위인 레벨 · 1~5차 전직 배지
			local hj = (prog.heroJobs or {})[c.id]
			local jobText = ""
			if hj then
				jobText = string.format(" · Lv.%d %s", hj.lv or 1, (lang == "en") and (hj.en or "") or (hj.ko or ""))
			end
			label(row, "Mul", UDim2.new(0, 50, 0, 29), UDim2.new(1, -160, 0, 18),
				T("deck.stat", c.mul) .. jobText, UI.jade, 12)
			button(row, "Off", UDim2.new(1, -110, 0, 11), UDim2.new(0, 100, 0, 30), T("deck.unequip"), UI.bg2, function()
				PROG:FireServer("Unequip", c.id)
			end)
		end
		end
	end
	-- V8 인연 시너지 배지
	index = index + 1
	local synRow = buildRow(index, 52)
	synRow.BackgroundTransparency = 1
	label(synRow, "SynHead", UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 0, 16), T("syn.title"), UI.gold, 13)
	local synText = {}
	local synList = (lang == "en" and prog.synergyListEn) or prog.synergies or {}
	for _, syn in ipairs(synList) do
		synText[#synText + 1] = (syn.on and "● " or "○ ") .. syn.icon .. " " .. syn.name
	end
	label(synRow, "SynList", UDim2.new(0, 6, 0, 17), UDim2.new(1, -12, 0, 34), table.concat(synText, "   "), UI.dim, 11)
	-- V8 병사 각성
	local aw = prog.awakenable or {}
	if #aw > 0 then
		index = index + 1
		local awHead = buildRow(index, 22)
		awHead.BackgroundTransparency = 1
		label(awHead, "AwHead", UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, 0), T("awaken.title"), UI.gold, 13)
		for _, a in ipairs(aw) do
			index = index + 1
			local row = buildRow(index, 46)
			label(row, "Icon", UDim2.new(0, 8, 0, 8), UDim2.new(0, 32, 0, 28), a.icon, UI.text, 18)
			label(row, "Name", UDim2.new(0, 44, 0, 4), UDim2.new(1, -160, 0, 18), (lang == "en" and a.en) or a.ko, UI.text, 14)
			label(row, "Ds", UDim2.new(0, 44, 0, 22), UDim2.new(1, -160, 0, 18),
				T("awaken.desc", Shared.AWAKEN.cards, Shared.AWAKEN.jade) .. " · " .. tostring(a.n) .. "/" .. tostring(Shared.AWAKEN.cards), UI.dim, 10)
			button(row, "Aw", UDim2.new(1, -110, 0, 8), UDim2.new(0, 100, 0, 30), T("awaken.title"),
				a.ok and UI.goldDark or UI.bg2, function()
					PROG:FireServer("Awaken", a.id)
				end)
		end
	end
	index = index + 1
	local srow = buildRow(index, 42)
	button(srow, "Summon", UDim2.new(0, 8, 0, 5), UDim2.new(1, -16, 0, 32), T("lobby.summonDeck"), Color3.fromRGB(56, 92, 80), function()
		PROG:FireServer("SummonDeck")
	end)
	if #(prog.cards or {}) == 0 then
		index = index + 1
		local row = buildRow(index, 50)
		label(row, "Empty", UDim2.new(0, 12, 0, 6), UDim2.new(1, -24, 0, 38), T("deck.empty"), UI.dim, 14)
	else
		for _, c in ipairs(prog.cards) do
			index = index + 1
			local row = buildRow(index, 60)
			local on = deckHas(c.id)
			label(row, "Icon", UDim2.new(0, 8, 0, 12), UDim2.new(0, 38, 0, 34), c.icon, UI.text, 22)
			label(row, "Name", UDim2.new(0, 50, 0, 6), UDim2.new(1, -160, 0, 22), cardName(c) .. (c.g and " ★" or ""), UI.text, 16)
			label(row, "Info", UDim2.new(0, 50, 0, 26), UDim2.new(1, -160, 0, 16),
				T("deck.stat", c.mul) .. " · " .. T("deck.owned", c.n), UI.dim, 12)
			if c.skill then
				label(row, "Skill", UDim2.new(0, 50, 0, 42), UDim2.new(1, -160, 0, 16),
					(c.skillIcon or "✦") .. " " .. ((lang == "en" and c.skillEn) or c.skillKo) .. " · " .. T("hero.cd", c.skillCd or 10),
					UI.blue, 11)
			end
			button(row, "Eq", UDim2.new(1, -110, 0, 14), UDim2.new(0, 100, 0, 30),
				on and T("deck.unequip") or T("deck.equip"), on and UI.bg2 or UI.goldDark, function()
					PROG:FireServer(on and "Unequip" or "Equip", c.id)
				end)
		end
	end
	return index
end

local function renderMissionTab(index)
	for _, m in ipairs(Shared.MISSIONS) do
		index = index + 1
		local p = math.min(((prog.missions.prog or {})[m.id]) or 0, m.goal)
		local claimed = (prog.missions.claimed or {})[m.id]
		local row = buildRow(index, 66)
		label(row, "Icon", UDim2.new(0, 8, 0, 14), UDim2.new(0, 38, 0, 34), m.icon or "✨", UI.text, 22)
		label(row, "Name", UDim2.new(0, 50, 0, 6), UDim2.new(1, -150, 0, 22), (lang == "en" and m.en) or m.ko, UI.gold, 16)
		label(row, "Prog", UDim2.new(0, 50, 0, 30), UDim2.new(1, -150, 0, 18), T("mission.progress", p, m.goal, m.jade), UI.dim, 13)
		if claimed then
			button(row, "Done", UDim2.new(1, -106, 0, 17), UDim2.new(0, 96, 0, 30), T("mission.claimed"), UI.bg2, function() end)
		else
			button(row, "Claim", UDim2.new(1, -106, 0, 17), UDim2.new(0, 96, 0, 30),
				(p >= m.goal) and T("mission.claim") or T("mission.unmet"),
				(p >= m.goal) and UI.goldDark or UI.bg2, function()
					if p >= m.goal then PROG:FireServer("Claim", m.id) end
				end)
		end
	end
	return index
end

local function renderCodeTab(index)
	index = index + 1
	local row = buildRow(index, 46)
	local box = Instance.new("TextBox")
	box.Name = "CodeInput"
	box.PlaceholderText = T("code.placeholder")
	box.Text = ""
	box.Font = Enum.Font.GothamBold
	box.TextSize = 16
	box.TextColor3 = UI.text
	box.BackgroundColor3 = Color3.fromRGB(24, 20, 16)
	box.BorderSizePixel = 0
	box.Position = UDim2.new(0, 8, 0, 7)
	box.Size = UDim2.new(1, -132, 0, 32)
	box.ClearTextOnFocus = false
	box.Parent = row
	corner(box, 8)
	button(row, "Redeem", UDim2.new(1, -118, 0, 7), UDim2.new(0, 108, 0, 32), T("code.redeem"), UI.goldDark, function()
		PROG:FireServer("Redeem", box.Text)
		box.Text = ""
	end)
	index = index + 1
	local list = buildRow(index, 26)
	list.BackgroundTransparency = 1
	label(list, "List", UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, 0), T("code.list"), UI.dim, 13)
	for _, code in ipairs(Shared.CODE_ORDER) do
		index = index + 1
		local entry = Shared.CODES[code]
		local used = prog.usedCodes and prog.usedCodes[code]
		local row2 = buildRow(index, 44)
		label(row2, "Code", UDim2.new(0, 10, 0, 5), UDim2.new(0.42, 0, 0, 32), code, used and UI.dim or UI.gold, 16)
		label(row2, "Gain", UDim2.new(0.44, 0, 0, 5), UDim2.new(0.56, -12, 0, 32),
			T("code.gain", entry.jade, entry.gold), UI.dim, 13)
	end
	return index
end

-- ---------------------------------------------------------------- V6 장비 탭 (4칸 · 최적 장착 · 능력치)
local function rarityColor(rarity)
	local r = Shared.GEAR_RARITY[rarity] or Shared.GEAR_RARITY.common
	return Color3.fromRGB(r.r, r.g, r.b)
end

local function gearByIdLocal(id)
	return id and Shared.GEAR_BY_ID[id] or nil
end

local function gearStatText(item)
	if not item then return "" end
	local out = {}
	if (item.atk or 0) ~= 0 then out[#out + 1] = "+" .. item.atk .. "% ATK" end
	if (item.rng or 0) ~= 0 then out[#out + 1] = "+" .. item.rng .. "% RNG" end
	if (item.spd or 0) ~= 0 then out[#out + 1] = "+" .. item.spd .. "% SPD" end
	if (item.crit or 0) ~= 0 then out[#out + 1] = "+" .. item.crit .. "% CRIT" end
	return table.concat(out, " · ")
end

local function renderGearTab(index)
	local g = prog.gear or { owned = {}, equipped = {}, totals = {}, count = 0, total = 0 }
	local equipped = g.equipped or {}
	local totals = g.totals or {}

	-- 능력치 보너스 요약
	index = index + 1
	local sum = buildRow(index, 58)
	sum.BackgroundTransparency = 1
	label(sum, "StatTitle", UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 0, 22),
		T("gear.stats") .. " · " .. T("gear.ownedCount", g.count or 0, g.total or #Shared.GEAR), UI.gold, 15)
	local statColors = { atk = UI.gold, rng = UI.blue, spd = UI.jade, crit = UI.green }
	for i, key in ipairs({ "atk", "rng", "spd", "crit" }) do
		local v = totals[key] or 0
		local l = label(sum, "S_" .. key, UDim2.new((i - 1) / 4, 6, 0, 26), UDim2.new(0.25, -8, 0, 24),
			string.upper(key) .. " " .. (v > 0 and ("+" .. v .. "%") or "—"), v > 0 and statColors[key] or UI.dim, 15)
		l.TextXAlignment = Enum.TextXAlignment.Left
	end

	-- 4칸: 무기 · 모자 · 망토 · 오라
	for _, slot in ipairs(Shared.GEAR_SLOTS) do
		index = index + 1
		local id = equipped[slot]
		local item = gearByIdLocal(id)
		local meta = Shared.GEAR_SLOT_NAMES[slot] or { ko = slot, en = slot, icon = "◆" }
		local row = buildRow(index, 62)
		local col = item and rarityColor(item.rarity) or UI.dim
		local accent = frame(row, "Accent", UDim2.new(0, 0, 0, 0), UDim2.new(0, 5, 1, 0), col, 0.1)
		corner(accent, 3)
		label(row, "Slot", UDim2.new(0, 12, 0, 4), UDim2.new(0.28, -12, 0, 20),
			((lang == "en" and meta.en) or meta.ko), UI.dim, 13)
		local exItem = nil
		if item then
			for _, it in ipairs(g.owned or {}) do
				if it.id == item.id and it.exclusive then exItem = it end
			end
		end
		label(row, "Name", UDim2.new(0, 12, 0, 22), UDim2.new(0.62, -12, 0, 24),
			(item and ((lang == "en" and item.en) or item.ko) or T("gear.empty")) .. (exItem and (" ✨" .. T("ex.badge")) or ""), col, 18)
		if item then
			label(row, "Rarity", UDim2.new(0.30, 0, 0, 4), UDim2.new(0.34, 0, 0, 20),
				Shared.gearRarityName(item.rarity, lang), col, 12)
			label(row, "Stat", UDim2.new(0, 34, 0, 44), UDim2.new(0.72, -34, 0, 16), gearStatText(item), UI.jade, 12)
			button(row, "Off", UDim2.new(1, -104, 0, 16), UDim2.new(0, 94, 0, 30), T("gear.unequip"), UI.bg2, function()
				PROG:FireServer("UnequipGear", slot)
			end)
		else
			label(row, "Hint", UDim2.new(0, 12, 0, 44), UDim2.new(1, -120, 0, 16), T("gear.empty"), UI.dim, 11)
		end
	end

	-- 최적 장착 · 전체 해제
	index = index + 1
	local btnRow = buildRow(index, 52)
	btnRow.BackgroundTransparency = 1
	button(btnRow, "Best", UDim2.new(0, 4, 0, 6), UDim2.new(0.5, -8, 1, -12), "⚔️ " .. T("gear.equipBest"),
		Color3.fromRGB(20, 120, 92), function() PROG:FireServer("EquipBestGear") end)
	button(btnRow, "OffAll", UDim2.new(0.5, 4, 0, 6), UDim2.new(0.5, -8, 1, -12), "🗑 " .. T("gear.unequipAll"),
		Color3.fromRGB(84, 52, 110), function() PROG:FireServer("GearUnequipAll") end)

	-- 보유 장비 (칸별)
	for _, slot in ipairs(Shared.GEAR_SLOTS) do
		local meta = Shared.GEAR_SLOT_NAMES[slot] or { ko = slot, en = slot, icon = "◆" }
		local owned = {}
		for _, it in ipairs(g.owned or {}) do
			if it.slot == slot then owned[#owned + 1] = it end
		end
		index = index + 1
		local head = buildRow(index, 26)
		head.BackgroundTransparency = 1
		label(head, "Head", UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, 0),
			meta.icon .. " " .. ((lang == "en" and meta.en) or meta.ko) .. " (" .. #owned .. "/" .. #Shared.gearSlotPool(slot) .. ")",
			UI.gold, 14)
		for _, it in ipairs(owned) do
			index = index + 1
			local row = buildRow(index, 50)
			local col = rarityColor(it.rarity)
			local on = equipped[slot] == it.id
			label(row, "Name", UDim2.new(0, 10, 0, 5), UDim2.new(0.56, -10, 0, 22),
				(lang == "en" and it.en) or it.ko, col, 16)
			label(row, "Info", UDim2.new(0, 10, 0, 27), UDim2.new(0.72, -10, 0, 18),
				gearStatText(it) .. (on and (" · " .. T("gear.equipped")) or "")
					.. (it.exclusive and (" · ✨ " .. T("ex.badge")) or ""), it.exclusive and UI.gold or UI.dim, 11)
			button(row, "Eq", UDim2.new(1, -104, 0, 10), UDim2.new(0, 94, 0, 30),
				on and T("gear.unequip") or T("gear.equip"), on and UI.bg2 or Color3.fromRGB(20, 96, 120), function()
					if on then
						PROG:FireServer("UnequipGear", slot)
					else
						PROG:FireServer("EquipGear", it.id)
					end
				end)
		end
	end
	return index
end

-- ---------------------------------------------------------------- V7 1v1 결투장
-- 서버 10_PvPArena 가 전투력·전적·상대 3명·대결 이벤트를 보낸다. 클라이언트는 연출만 한다.
local arenaData = {
	loaded = false, power = 0, points = 0, wins = 0, losses = 0, tierIndex = 0,
	opponents = {}, winMin = 25, winMax = 35, jadeMin = 30, jadeMax = 80, nextPoints = 0,
}

local function tierColor(idx)
	local t = Shared.ARENA_TIERS[(idx or 0) + 1] or Shared.ARENA_TIERS[1]
	return Color3.fromRGB(t.r, t.g, t.b)
end

local function tierNameOf(idx)
	local t = Shared.ARENA_TIERS[(idx or 0) + 1] or Shared.ARENA_TIERS[1]
	return (lang == "en" and t.en) or t.ko
end

local function opponentName(op)
	if op.kind == "rival" then
		return (lang == "en" and (op.nameEn or op.name)) or op.name
	end
	return op.name or "?"
end

local function opponentTier(op)
	if op.titleKo then return (lang == "en" and (op.titleEn or op.titleKo)) or op.titleKo end
	return tierNameOf(op.tierIndex or 0)
end

local function renderArenaTab(index)
	local A = arenaData
	-- 내 전투력 · 등급 · 전적
	index = index + 1
	local head = buildRow(index, 92)
	label(head, "PowerIcon", UDim2.new(0, 8, 0, 18), UDim2.new(0, 42, 0, 40), "⚔️", UI.text, 26)
	label(head, "Power", UDim2.new(0, 52, 0, 6), UDim2.new(0.52, -52, 0, 28),
		T("arena.power", A.power or 0), UI.gold, 22)
	label(head, "Tier", UDim2.new(0, 52, 0, 34), UDim2.new(0.52, -52, 0, 20),
		T("arena.tier", tierNameOf(A.tierIndex or 0), A.points or 0), tierColor(A.tierIndex), 15)
	label(head, "Record", UDim2.new(0, 52, 0, 56), UDim2.new(0.52, -52, 0, 18),
		T("arena.record", A.wins or 0, A.losses or 0), UI.dim, 12)
	local nextText = A.maxTier and T("arena.maxTier")
		or T("arena.next", (lang == "en" and (A.nextTierEn or A.nextTierKo)) or (A.nextTierKo or ""), A.nextPoints or 0)
	label(head, "Next", UDim2.new(0.52, 0, 0, 18), UDim2.new(0.47, -8, 0, 48), nextText, UI.dim, 12)

	-- 상대 3명
	index = index + 1
	local oh = buildRow(index, 24)
	oh.BackgroundTransparency = 1
	label(oh, "Head", UDim2.new(0, 4, 0, 0), UDim2.new(1, -8, 1, 0), T("arena.opponents"), UI.gold, 15)
	if not A.loaded then
		index = index + 1
		local waiting = buildRow(index, 44)
		label(waiting, "Wait", UDim2.new(0, 10, 0, 0), UDim2.new(1, -20, 1, 0), T("arena.loading"), UI.dim, 15)
	end
	for _, op in ipairs(A.opponents or {}) do
		index = index + 1
		local row = buildRow(index, 84)
		local col = tierColor(op.tierIndex or 0)
		label(row, "Icon", UDim2.new(0, 8, 0, 22), UDim2.new(0, 40, 0, 34), op.icon or "⚔️", UI.text, 24)
		label(row, "Name", UDim2.new(0, 52, 0, 6), UDim2.new(0.62, -52, 0, 24), opponentName(op), col, 18)
		label(row, "Tier", UDim2.new(0, 52, 0, 28), UDim2.new(0.62, -52, 0, 18),
			opponentTier(op) .. " · " .. T("arena.power", op.power or 0), UI.dim, 12)
		label(row, "Rew", UDim2.new(0, 52, 0, 46), UDim2.new(0.62, -52, 0, 16),
			T("arena.reward", A.winMin or 25, A.winMax or 35, A.jadeMin or 30, A.jadeMax or 80), UI.jade, 11)
		local kindText = op.kind == "live" and T("arena.live") or (op.kind == "snapshot" and T("arena.snapshot") or T("arena.rival"))
		label(row, "Kind", UDim2.new(0, 52, 0, 64), UDim2.new(0.62, -52, 0, 14), kindText, UI.dim, 10)
		button(row, "Fight", UDim2.new(1, -108, 0, 24), UDim2.new(0, 98, 0, 36), T("arena.challenge"),
			Color3.fromRGB(140, 46, 62), function()
				ARENA:FireServer("Challenge", op.key)
			end)
	end
	return index
end

-- ---------------------------------------------------------------- 결투 연출 오버레이
local duelUi = frame(root, "ArenaDuel", UDim2.new(0.5, 0, 0.5, 0), UDim2.new(1, -20, 0, 340), UI.bg, 0.02)
duelUi.AnchorPoint = Vector2.new(0.5, 0.5)
glass(duelUi, 18, UI.red, 2.4)
duelUi.ZIndex = 60
duelUi.Visible = false
local duelTitle = label(duelUi, "Title", UDim2.new(0, 12, 0, 8), UDim2.new(1, -24, 0, 30), "", UI.gold, 22)
duelTitle.ZIndex = 61
local barA = frame(duelUi, "BarA", UDim2.new(0, 14, 0, 44), UDim2.new(0.47, -14, 0, 16), UI.bg2, 0.1)
barA.ZIndex = 61
local fillA = frame(barA, "Fill", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), Color3.fromRGB(70, 196, 255), 0.05)
fillA.ZIndex = 62
local barB = frame(duelUi, "BarB", UDim2.new(0.53, 0, 0, 44), UDim2.new(0.47, -14, 0, 16), UI.bg2, 0.1)
barB.ZIndex = 61
local fillB = frame(barB, "Fill", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), Color3.fromRGB(255, 96, 120), 0.05)
fillB.ZIndex = 62
local nameA = label(duelUi, "NameA", UDim2.new(0, 14, 0, 62), UDim2.new(0.47, -14, 0, 16), "", UI.text, 13)
nameA.ZIndex = 61
local nameB = label(duelUi, "NameB", UDim2.new(0.53, 0, 0, 62), UDim2.new(0.47, -14, 0, 16), "", UI.text, 13)
nameB.ZIndex = 61
local duelLog = label(duelUi, "Log", UDim2.new(0, 14, 0, 84), UDim2.new(1, -28, 1, -150), "", UI.text, 15)
duelLog.TextWrapped = true
duelLog.TextYAlignment = Enum.TextYAlignment.Top
duelLog.ZIndex = 61
local duelResult = label(duelUi, "Result", UDim2.new(0, 14, 1, -62), UDim2.new(1, -120, 0, 24), "", UI.gold, 18)
duelResult.ZIndex = 61
local duelClose = button(duelUi, "Close", UDim2.new(1, -104, 1, -58), UDim2.new(0, 90, 0, 34), T("arena.close"), UI.bg2, function()
	duelUi.Visible = false
	renderLobbyModal()
end)
duelClose.ZIndex = 62

local duelPlaying = false
local function setBars(aHp, bHp, aMax, bMax)
	aMax = math.max(1, tonumber(aMax) or 1)
	bMax = math.max(1, tonumber(bMax) or 1)
	fillA.Size = UDim2.new(math.clamp((tonumber(aHp) or 0) / aMax, 0, 1), 0, 1, 0)
	fillB.Size = UDim2.new(math.clamp((tonumber(bHp) or 0) / bMax, 0, 1), 0, 1, 0)
end

local function showResult(payload)
	local r = payload.reward or { points = 0, jade = 0, gold = 0 }
	local rewardText
	if payload.win then
		rewardText = T("arena.win") .. "  " .. T("arena.gainWin", r.points or 0, r.jade or 0, r.gold or 0)
	else
		rewardText = T("arena.lose") .. "  " .. T("arena.gainLose", Shared.ARENA.LOSS, r.gold or 0)
	end
	local ch = payload.change or {}
	if ch.up then rewardText = rewardText .. "  ·  " .. T("arena.tierUp", tierNameOf(ch.tierAfter or 0)) end
	duelResult.Text = rewardText
	duelResult.TextColor3 = payload.win and UI.gold or Color3.fromRGB(240, 150, 120)
	-- 전적 갱신
	arenaData.points = payload.points or arenaData.points
	arenaData.wins = payload.wins or arenaData.wins
	arenaData.losses = payload.losses or arenaData.losses
	arenaData.tierIndex = payload.tierIndex or arenaData.tierIndex
	arenaData.power = payload.power or arenaData.power
end

local function playDuel(payload)
	if type(payload) ~= "table" then return end
	local mine = payload.mine or { name = "?" }
	local theirs = payload.theirs or { name = "?" }
	duelUi.Visible = true
	duelPlaying = true
	duelTitle.Text = T("arena.duelTitle", mine.name or "?", theirs.name or "?")
	nameA.Text = T("arena.you") .. " · " .. (mine.name or "?")
	nameB.Text = opponentName(payload.opponent or {}) .. " · " .. T("arena.power", theirs.power or 0)
	local aMax = payload.events and payload.events[1] and payload.events[1].aMax or 1
	local bMax = payload.events and payload.events[1] and payload.events[1].bMax or 1
	setBars(aMax, bMax, aMax, bMax)
	duelResult.Text = T("arena.log") .. " · " .. T("arena.round", payload.actions or 0)
	duelLog.Text = ""
	local lines = {}
	task.spawn(function()
		for _, e in ipairs(payload.events or {}) do
			if e.aHp then setBars(e.aHp, e.bHp, e.aMax or aMax, e.bMax or bMax) end
			local text = Shared.arenaEventText(e, lang)
			if text ~= "" then
				lines[#lines + 1] = text
				while #lines > 7 do table.remove(lines, 1) end
				duelLog.Text = table.concat(lines, "\n")
			end
			task.wait(0.28)
		end
		setBars(payload.events and (#payload.events > 0 and payload.events[#payload.events].aHp or aMax) or 0,
			payload.events and (#payload.events > 0 and payload.events[#payload.events].bHp or bMax) or 0, aMax, bMax)
		showResult(payload)
		duelPlaying = false
	end)
end

ARENA.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then return end
	if payload.kind == "arena" then
		arenaData = payload
		arenaData.loaded = true
		if modal.Visible and modalMode == "lobby" and lobbyTab == "arena" and not duelPlaying then
			renderLobbyModal()
		end
	elseif payload.kind == "arenaDuel" then
		playDuel(payload)
	end
end)

function renderLobbyModal()
	clearRows()
	modalTitle.Text = T("lobby.title")
	modalSub.Text = T("lobby.sub")
	local index = tabRow(1, {
		{ id = "stage", text = T("lobby.tabStage") },
		{ id = "deck", text = T("lobby.tabDeck") },
		{ id = "gear", text = T("lobby.tabGear") },
		{ id = "arena", text = T("lobby.tabArena") },
		{ id = "mission", text = T("lobby.tabMission") },
		{ id = "code", text = T("lobby.tabCode") },
		{ id = "shop", text = T("shop.tabShop") },
		{ id = "gacha", text = T("shop.tabGacha") },
	})
	-- V9 탭 줄 (광장 · 월드 보스 · 시련의 탑 · 거래소 · 한정)
	index = index + 1
	index = tabRow(index, {
		{ id = "plaza", text = "🏛 " .. T("v9.plaza") },
		{ id = "boss", text = "👹 " .. T("v9.boss") },
		{ id = "tower", text = "🗼 " .. T("v9.tower") },
		{ id = "trade", text = "🤝 " .. T("v9.trade") },
		{ id = "weekly", text = "🎴 " .. T("v9.weekly") },
	})
	if lobbyTab == "plaza" then
		renderV9PlazaTab(index)
	elseif lobbyTab == "boss" then
		v9fire("Info")
		renderV9BossTab(index)
	elseif lobbyTab == "tower" then
		renderV9TowerTab(index)
	elseif lobbyTab == "trade" then
		v9fire("TradeList")
		renderV9TradeTab(index)
	elseif lobbyTab == "weekly" then
		renderV9WeeklyTab(index)
	elseif lobbyTab == "deck" then
		renderDeckTab(index)
	elseif lobbyTab == "gear" then
		renderGearTab(index)
	elseif lobbyTab == "arena" then
		renderArenaTab(index)
	elseif lobbyTab == "mission" then
		renderMissionTab(index)
	elseif lobbyTab == "code" then
		renderCodeTab(index)
	elseif lobbyTab == "shop" or lobbyTab == "gacha" then
		-- 상점·소환 탭은 기존 상점 모달로 이어진다
		closeModal()
		openShopModal(lobbyTab)
		return
	else
		renderStageTab(index)
	end
	finishRows()
end

function openLobbyModal(tab)
	modalMode = "lobby"
	padInfo = nil
	lobbyTab = tab or "stage"
	modal.Visible = true
	local duel = root:FindFirstChild("ArenaDuel")
	if duel and tab ~= "arena" then duel.Visible = false end
	renderLobbyModal()
	PROG:FireServer("Info")
	if lobbyTab == "arena" then ARENA:FireServer("Info") end
end

local applyCharacterGear   -- 아래 V6 캐릭터 장비 절에서 채운다

local cardSeen = nil
PROG.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" or payload.kind ~= "progress" then return end
	-- V8: 새 위인 카드가 들어오면 소환 컷신 (첫 동기화 때는 기준값만 잡는다)
	if type(payload.cards) == "table" then
		if cardSeen == nil then
			cardSeen = {}
			for _, c in ipairs(payload.cards) do cardSeen[c.id] = c.n or 1 end
		else
			local bestHero = nil
			for _, c in ipairs(payload.cards) do
				local before = cardSeen[c.id] or 0
				if (c.n or 1) > before then
					local hero = Shared.HERO_BY_ID[c.id]
					if hero and hero.skill then
						if not bestHero or (hero.tier == "mythic") then bestHero = c.id end
					end
				end
				cardSeen[c.id] = c.n or 1
			end
			if bestHero then showCutscene(bestHero) end
		end
	end
	prog = payload
	prog.loaded = true
	updateSpeedButtons()
	if applyCharacterGear then applyCharacterGear() end
	if modal.Visible and modalMode == "lobby" then renderLobbyModal() end
end)

-- ---------------------------------------------------------------- HUD 갱신
local state = {}
local skillCdShown = 0

local function fmt(n)
	n = tonumber(n) or 0
	return tostring(math.floor(n))
end

local function applyState(s)
	state = s
	local hp = tonumber(s.throneHp) or 0
	local maxHp = math.max(tonumber(s.throneMax) or 1, 1)
	local ratio = math.clamp(hp / maxHp, 0, 1)
	hpFill.Size = UDim2.new(ratio, 0, 1, 0)
	hpFill.BackgroundColor3 = (ratio > 0.5) and Color3.fromRGB(196, 78, 62)
		or ((ratio > 0.25) and Color3.fromRGB(214, 146, 54) or Color3.fromRGB(214, 60, 48))
	local hpText = hpBack:FindFirstChild("HpText")
	if hpText then hpText.Text = fmt(hp) .. " / " .. fmt(maxHp) end

	local waveText = T("hud.wave", fmt(s.wave), fmt(s.enemies))
	if s.waveOn then
		waveText = waveText .. " " .. T("hud.live")
	elseif not s.maxRank and (tonumber(s.wave) or 0) > 0 then
		waveText = waveText .. " · " .. T("hud.sec", fmt(s.countdown))
	end
	waveLabel.Text = waveText
	waveBtn.Text = s.waveOn and T("hud.running") or T("hud.start")
	waveBtn.BackgroundColor3 = s.waveOn and Color3.fromRGB(70, 60, 56) or UI.red
	rightInfo.Text = T("hud.stats", fmt(s.kills), fmt(s.cleared), fmt(s.buildings))

	local rankIndex = tonumber(s.rank) or 0
	rankText.Text = Shared.rankName(rankIndex, lang)
	moneyText.Text = T("hud.money", fmt(s.money))
	woodText.Text = T("hud.wood", fmt(s.wood))
	stoneText.Text = T("hud.stone", fmt(s.stone))
	shopData.jade = math.floor(tonumber(s.jade) or shopData.jade or 0)
	jadeText.Text = T("hud.jade", shopData.jade)
	if s.gachaPity ~= nil then shopData.pity = tonumber(s.gachaPity) or shopData.pity end

	local needExp = tonumber(s.nextExp) or 0
	local curExp = tonumber(s.exp) or 0
	local prevNeed = 0
	local prevRank = Shared.RANKS[rankIndex + 1]
	if prevRank then prevNeed = prevRank.exp end
	local span = math.max(needExp - prevNeed, 1)
	local got = math.clamp((curExp - prevNeed) / span, 0, 1)
	expFill.Size = UDim2.new(got, 0, 1, 0)
	local expLabel = expBack:FindFirstChild("ExpText")
	if expLabel then
		if s.maxRank then
			expLabel.Text = T("hud.expMax", fmt(curExp))
		else
			expLabel.Text = T("hud.exp", fmt(curExp), fmt(needExp))
		end
	end

	rankBtn.Text = s.canRank and T("hud.promoteReady") or T("hud.promote")
	rankBtn.BackgroundColor3 = s.canRank and Color3.fromRGB(168, 128, 44) or UI.goldDark

	skillCdShown = tonumber(s.skillCd) or 0
	local skillName = Shared.skillName(rankIndex, lang)
	if skillCdShown > 0 then
		skillBtn.Text = skillName .. "\n" .. T("hud.sec", fmt(skillCdShown))
	else
		skillBtn.Text = skillName .. "\n" .. T("hud.ready")
	end
	skillBtn.BackgroundColor3 = (skillCdShown > 0) and Color3.fromRGB(58, 48, 66) or Color3.fromRGB(104, 74, 132)

	if (tonumber(s.nearPad) or 0) > 0 then
		nearText.Text = T("hud.nearPad", tr(tostring(s.nearPadZone or "")), fmt(s.nearPad))
	else
		nearText.Text = ""
	end
end

-- ---------------------------------------------------------------- V6 캐릭터 3D 장비
-- 장착하면 실제 캐릭터에 무기(오른손)·모자(머리)·망토(등)·오라(발밑)가 붙는다.
local gearParts = {}
local auraPart = nil
local lastGearSig = ""

local function clearCharGear()
	for _, p in ipairs(gearParts) do
		if p and p.Parent then p:Destroy() end
	end
	gearParts = {}
	auraPart = nil
end

local function gearColor(rarity)
	local r = Shared.GEAR_RARITY[rarity] or Shared.GEAR_RARITY.common
	return Color3.fromRGB(r.r, r.g, r.b)
end

local function attachGear(limb, name, size, offset, color, material, transparency)
	if not limb then return nil end
	local part = Instance.new("Part")
	part.Name = "PalaceGear_" .. name
	part.Size = size
	part.Anchored = false
	part.CanCollide = false
	part.Massless = true
	part.CastShadow = false
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Transparency = transparency or 0
	part.CFrame = limb.CFrame * offset
	part.Parent = player.Character
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = limb
	weld.Part1 = part
	weld.Parent = part
	table.insert(gearParts, part)
	return part
end

applyCharacterGear = function()
	local char = player.Character
	if not char then return end
	local g = prog.gear
	local eq = (g and g.equipped) or {}
	local sig = table.concat({ eq.weapon or "-", eq.hat or "-", eq.cape or "-", eq.aura or "-" }, "|")
	if sig == lastGearSig then return end
	lastGearSig = sig
	clearCharGear()

	local head = char:FindFirstChild("Head")
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	local hrp = char:FindFirstChild("HumanoidRootPart")

	-- 무기: 오른손
	local weapon = Shared.GEAR_BY_ID[eq.weapon or ""]
	if weapon and hand then
		local col = gearColor(weapon.rarity)
		if weapon.model == "bow" then
			attachGear(hand, "Bow", Vector3.new(0.16, 2.2, 0.16), CFrame.new(0, -1.1, 0), Color3.fromRGB(95, 216, 168), Enum.Material.Neon, 0)
		elseif weapon.model == "spear" then
			attachGear(hand, "Spear", Vector3.new(0.16, 3.2, 0.16), CFrame.new(0, -0.6, 0), Color3.fromRGB(220, 235, 255), Enum.Material.Metal, 0)
			attachGear(hand, "SpearTip", Vector3.new(0.34, 0.7, 0.34), CFrame.new(0, 1.0, 0), col, Enum.Material.Neon, 0.1)
		else
			local wide = weapon.model == "blade" and 0.34 or 0.22
			local tall = weapon.model == "blade" and 2.6 or 2.2
			attachGear(hand, "Blade", Vector3.new(wide, tall, 0.12), CFrame.new(0, -tall / 2 + 0.2, 0), col, Enum.Material.Neon, 0.08)
			attachGear(hand, "Hilt", Vector3.new(0.5, 0.16, 0.22), CFrame.new(0, 0.1, 0), Color3.fromRGB(217, 166, 60), Enum.Material.Metal, 0)
		end
	end

	-- 모자: 머리
	local hat = Shared.GEAR_BY_ID[eq.hat or ""]
	if hat and head then
		local col = gearColor(hat.rarity)
		if hat.model == "bamboo" then
			attachGear(head, "BambooHat", Vector3.new(2.6, 0.18, 2.6), CFrame.new(0, 0.9, 0), Color3.fromRGB(201, 176, 121), Enum.Material.SmoothPlastic, 0)
			attachGear(head, "BambooTop", Vector3.new(1.4, 0.5, 1.4), CFrame.new(0, 1.15, 0), Color3.fromRGB(184, 160, 107), Enum.Material.SmoothPlastic, 0)
		elseif hat.model == "helm" then
			attachGear(head, "Helm", Vector3.new(1.3, 0.9, 1.3), CFrame.new(0, 0.7, 0), col, Enum.Material.Metal, 0)
			attachGear(head, "Plume", Vector3.new(0.12, 0.9, 0.12), CFrame.new(0, 1.5, 0), Color3.fromRGB(217, 74, 74), Enum.Material.Neon, 0.1)
		elseif hat.model == "wingcap" then
			attachGear(head, "Cap", Vector3.new(1.4, 0.5, 1.4), CFrame.new(0, 0.72, -0.05), Color3.fromRGB(20, 26, 42), Enum.Material.SmoothPlastic, 0)
			attachGear(head, "CapBand", Vector3.new(1.5, 0.16, 1.5), CFrame.new(0, 0.95, -0.1), Color3.fromRGB(243, 198, 90), Enum.Material.Metal, 0)
		else
			attachGear(head, "Crown", Vector3.new(1.4, 0.55, 1.4), CFrame.new(0, 0.78, 0), col, Enum.Material.Neon, 0.05)
			attachGear(head, "CrownTop", Vector3.new(1.5, 0.16, 1.0), CFrame.new(0, 1.02, 0), Color3.fromRGB(243, 198, 90), Enum.Material.Metal, 0)
		end
	end

	-- 망토: 등
	local cape = Shared.GEAR_BY_ID[eq.cape or ""]
	if cape and torso then
		local col = gearColor(cape.rarity)
		local clothColor = cape.model == "dragoncape" and Color3.fromRGB(27, 107, 255)
			or (cape.model == "robe" and Color3.fromRGB(79, 214, 192) or Color3.fromRGB(179, 21, 46))
		attachGear(torso, "Cape", Vector3.new(2.3, 2.6, 0.16), CFrame.new(0, -0.5, 0.85) * CFrame.Angles(math.rad(8), 0, 0),
			clothColor, Enum.Material.SmoothPlastic, 0.05)
		attachGear(torso, "CapeTrim", Vector3.new(2.4, 0.18, 0.2), CFrame.new(0, 0.72, 0.82), col, Enum.Material.Neon, 0.1)
	end

	-- 오라: 발밑 회전 링
	local aura = Shared.GEAR_BY_ID[eq.aura or ""]
	if aura and hrp then
		local col = gearColor(aura.rarity)
		local ring = attachGear(hrp, "Aura", Vector3.new(5.2, 0.12, 5.2), CFrame.new(0, -2.5, 0), col, Enum.Material.Neon, 0.35)
		if ring then
			ring.Shape = Enum.PartType.Cylinder
			ring.CFrame = hrp.CFrame * CFrame.new(0, -2.5, 0) * CFrame.Angles(0, 0, math.rad(90))
			auraPart = ring
		end
	end
end

player.CharacterAdded:Connect(function()
	lastGearSig = ""
	task.delay(0.6, applyCharacterGear)
end)

-- ---------------------------------------------------------------- 언어 전환
function setLang(nextLang)
	if nextLang ~= "ko" and nextLang ~= "en" then return end
	lang = nextLang
	langBtn.Text = T("hud.langTo")
	throneLabel.Text = T("hud.throne")
	closeBtn.Text = T("hud.close")
	rankBtn.Text = state.canRank and T("hud.promoteReady") or T("hud.promote")
	gatherBtn.Text = T("hud.gather")
	buildBtn.Text = T("hud.build")
	shopBtn.Text = T("hud.shop")
	if lobbyBtn then lobbyBtn.Text = T("lobby.title") end
	updateSpeedButtons()
	for _, zone in ipairs(Shared.ZONES) do
		local b = zoneButtons[zone.id]
		if b then b.Text = Shared.zoneName(zone.id, lang) end
	end
	for _, l in ipairs(lightDefs) do
		local b = lightButtons[l.id]
		if b then b.Text = T(l.key) end
	end
	waveBtn.Text = state.waveOn and T("hud.running") or T("hud.start")
	if state and next(state) ~= nil then applyState(state) end
	if modal.Visible then
		if modalMode == "shop" then
			renderShopModal()
		elseif modalMode == "pad" then
			openPadRows()
		else
			openBuildRows()
		end
	end
end

SYNC.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then return end
	if payload.kind == "menu" then
		menuData.build = payload.build or {}
		menuData.nearPad = payload.nearPad or 0
		menuData.nearPadZone = payload.nearPadZone or ""
		if modal.Visible then
			if modalMode == "shop" then
				renderShopModal()
			elseif modalMode == "pad" then
				openPadRows()
			else
				openBuildRows()
			end
		end
		return
	elseif payload.kind == "pad" then
		menuData.nearPad = payload.padId or 0
		menuData.nearPadZone = payload.zoneName or ""
		openPadModal(payload)
		return
	elseif payload.kind == "shop" then
		shopData.jade = tonumber(payload.jade) or shopData.jade
		shopData.pity = tonumber(payload.pity) or shopData.pity
		shopData.pityLimit = tonumber(payload.pityLimit) or shopData.pityLimit
		shopData.cost1 = tonumber(payload.cost1) or shopData.cost1
		shopData.cost5 = tonumber(payload.cost5) or shopData.cost5
		shopData.products = payload.products or shopData.products
		shopData.passes = payload.passes or shopData.passes
		shopData.studio = payload.studio and true or false
		shopData.loaded = true
		jadeText.Text = T("hud.jade", shopData.jade)
		if modal.Visible and modalMode == "shop" then renderShopModal() end
		return
	elseif payload.kind == "gacha" then
		gachaResults = payload.results or {}
		shopData.jade = tonumber(payload.jade) or shopData.jade
		shopData.pity = tonumber(payload.pity) or shopData.pity
		shopData.pityLimit = tonumber(payload.pityLimit) or shopData.pityLimit
		jadeText.Text = T("hud.jade", shopData.jade)
		if #gachaResults > 0 and not (modal.Visible and modalMode == "shop") then
			local best, bestRank = nil, -1
			local order = { common = 0, rare = 1, epic = 2, legendary = 3 }
			for _, r in ipairs(gachaResults) do
				local rankValue = order[r.tier] or 0
				if rankValue > bestRank then best, bestRank = r, rankValue end
			end
			local reward = best and Shared.gachaReward(best.id)
			local tier = best and Shared.GACHA.TIERS[best.tier]
			if reward and tier then
				showToast(((lang == "en" and tier.en) or tier.ko) .. " · " .. ((lang == "en" and reward.en) or reward.ko), bestRank >= 2 and "gold" or "info")
			end
		end
		if modal.Visible and modalMode == "shop" then renderShopModal() end
		return
	end
	applyState(payload)
end)

NOTICE.OnClientEvent:Connect(function(text, kind)
	if type(text) == "string" then
		showToast(tr(text), kind)
	end
end)

-- ---------------------------------------------------------------- 입력 보조 (PC 단축키)
local UserInputService = game:GetService("UserInputService")
if UserInputService then
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then return end
		local key = input.KeyCode
		if key == Enum.KeyCode.E then
			openModal("build")
		elseif key == Enum.KeyCode.Q then
			ACTION:FireServer("Skill")
		elseif key == Enum.KeyCode.F then
			ACTION:FireServer("GatherNearest")
		elseif key == Enum.KeyCode.R then
			ACTION:FireServer("WaveStart")
		elseif key == Enum.KeyCode.G then
			openShopModal("gacha")
		elseif key == Enum.KeyCode.L then
			setLang(lang == "en" and "ko" or "en")
		end
	end)
end

-- ---------------------------------------------------------------- 루프
RunService.Heartbeat:Connect(function(dt)
	if dt <= 0 then return end
	softClock = softClock + dt
	if toast.Visible and softClock > toastUntil then
		toast.Visible = false
	end
	if banner.Visible and softClock > bannerUntil then
		banner.Visible = false
	end
	if cut.Visible and softClock > cutUntil then
		cut.Visible = false
	end
	if auraPart and auraPart.Parent then
		auraPart.CFrame = auraPart.CFrame * CFrame.Angles(0, dt * 1.2, 0)
	end
	if skillCdShown > 0 then
		skillCdShown = math.max(0, skillCdShown - dt)
		local skillName = Shared.skillName(tonumber(state.rank) or 0, lang)
		if skillCdShown <= 0 then
			skillBtn.Text = skillName .. "\n" .. T("hud.ready")
			skillBtn.BackgroundColor3 = Color3.fromRGB(104, 74, 132)
		else
			skillBtn.Text = skillName .. "\n" .. T("hud.sec", tostring(math.ceil(skillCdShown)))
		end
	end
end)

-- ================================================================ V9 클라이언트
-- 확정 HUD(상단 슬림 필 · 좌하단 미니맵 · 중앙 HP/MP · 우하단 원형 스킬) + 서랍
-- 광장/전투 모드 · 월드 보스 · 시련의 탑 · 거래소 · 한정 소환 · 위인 전직
local V9REMOTE = nil
local V9 = {}
do
	local ok, remote = pcall(function() return ReplicatedStorage:WaitForChild("PalaceV9") end)
	if ok then V9REMOTE = remote end
end
V9.state = { mode = "battle", statue = nil, raid = nil, tower = nil, weekly = nil, invite = nil, rebirth = nil }

if V9REMOTE then
	V9REMOTE.OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then return end
		if payload.kind == "v9" then
			V9.state.mode = payload.mode or V9.state.mode
			V9.state.statue = payload.statue or V9.state.statue
			V9.state.raid = payload.raid or V9.state.raid
			V9.state.tower = payload.tower or V9.state.tower
			V9.state.weekly = payload.weekly or V9.state.weekly
			V9.state.invite = payload.invite or V9.state.invite
			V9.state.rebirth = payload.rebirth or V9.state.rebirth
			if modal.Visible and modalMode == "lobby" then renderLobbyModal() end
		elseif payload.kind == "raid" then
			V9.state.raid = payload.state or V9.state.raid
			if modal.Visible and modalMode == "lobby" and lobbyTab == "boss" then renderLobbyModal() end
		elseif payload.kind == "statue" then
			V9.state.statue = payload.statue
		elseif payload.kind == "market" then
			V9.state.market = payload.list
			if modal.Visible and modalMode == "lobby" and lobbyTab == "trade" then renderLobbyModal() end
		end
	end)
end

local function v9fire(action, arg, arg2)
	if not V9REMOTE then return end
	V9REMOTE:FireServer(action, arg, arg2)
end

-- ---------------------------------------------------------------- 확정 HUD
local clean = Instance.new("ScreenGui")
clean.Name = "PalaceCleanHUD"
clean.ResetOnSpawn = false
clean.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
clean.DisplayOrder = 18
clean.Parent = playerGui

-- 기존 상단 바·좌우 열은 숨기고 새 레이아웃만 쓴다
top.Visible = false
left.Visible = false
right.Visible = false

local function pill(parent, name, pos, size, text, color, size2)
	local b = Instance.new("TextButton")
	b.Name = name
	b.BackgroundColor3 = color or Color3.fromRGB(12, 16, 30)
	b.BackgroundTransparency = 0.12
	b.BorderSizePixel = 0
	b.AutoButtonColor = true
	b.Position = pos
	b.Size = size
	b.Font = Enum.Font.GothamBold
	b.Text = text or ""
	b.TextColor3 = UI.text
	b.TextSize = size2 or 15
	b.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = b
	local s = Instance.new("UIStroke")
	s.Color = UI.gold
	s.Transparency = 0.55
	s.Thickness = 1.2
	s.Parent = b
	return b
end

-- ① 상단 슬림 필: WAVE · Gold · Jade · ☰
local topPill = pill(clean, "TopPill", UDim2.new(0.5, -180, 0, 10), UDim2.new(0, 360, 0, 42), "", Color3.fromRGB(10, 12, 22))
topPill.Text = ""
local pillWave = label(topPill, "Wave", UDim2.new(0, 14, 0, 0), UDim2.new(0, 96, 1, 0), "WAVE 1", UI.text, 20)
local pillMoney = label(topPill, "Money", UDim2.new(0, 112, 0, 0), UDim2.new(0, 96, 1, 0), "🪙 0", UI.gold, 18)
local pillJade = label(topPill, "Jade", UDim2.new(0, 206, 0, 0), UDim2.new(0, 78, 1, 0), "💠 0", UI.jade, 18)
local menuBtn = pill(topPill, "Menu", UDim2.new(1, -44, 0, 6), UDim2.new(0, 32, 0, 30), "☰", Color3.fromRGB(48, 38, 22), 18)
menuBtn.UIStroke.Color = UI.gold

-- ② 좌하단 미니맵 (성문 4곳 · 적/아군 수)
local minimap = frame(clean, "MiniMap", UDim2.new(0, 16, 1, -300), UDim2.new(0, 150, 0, 150), Color3.fromRGB(8, 12, 10), 0.12)
glass(minimap, 12, UI.gold, 1.2)
label(minimap, "N", UDim2.new(1, -22, 0, 4), UDim2.new(0, 18, 0, 18), "N", UI.gold, 14)
local gateDots = {}
local gatePos = {
	{ x = 0.5, y = 0.88, id = "gate" },
	{ x = 0.86, y = 0.62, id = "east" },
	{ x = 0.14, y = 0.62, id = "west" },
	{ x = 0.5, y = 0.12, id = "north" },
}
for i, g in ipairs(gatePos) do
	local dot = frame(minimap, "Gate" .. i, UDim2.new(g.x, -9, g.y, -9), UDim2.new(0, 18, 0, 18), Color3.fromRGB(255, 70, 50), 0.15)
	corner(dot, 9)
	gateDots[g.id] = dot
end
local mapInfo = label(minimap, "Info", UDim2.new(0, 6, 0.5, -10), UDim2.new(1, -12, 0, 20), "", UI.dim, 13)

-- ③ 하단 중앙: HP · MP · 포션 · 자동 전투
local bottom = frame(clean, "BottomBar", UDim2.new(0.5, -150, 1, -96), UDim2.new(0, 300, 0, 86), UI.bg, 1)
bottom.BackgroundTransparency = 1
local hpTrack = frame(bottom, "HpTrack", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0, 18), Color3.fromRGB(14, 10, 12), 0.1)
corner(hpTrack, 9)
local hpFill2 = frame(hpTrack, "Fill", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), Color3.fromRGB(226, 60, 66), 0.05)
corner(hpFill2, 9)
local hpLabel = label(hpTrack, "Text", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), "1000 / 1000", UI.text, 14)
local mpTrack = frame(bottom, "MpTrack", UDim2.new(0, 0, 0, 22), UDim2.new(1, 0, 0, 18), Color3.fromRGB(8, 12, 20), 0.1)
corner(mpTrack, 9)
local mpFill = frame(mpTrack, "Fill", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), Color3.fromRGB(56, 150, 246), 0.05)
corner(mpFill, 9)
local mpLabel = label(mpTrack, "Text", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), "120 / 120", UI.text, 14)

local autoBtn2 = pill(bottom, "Auto", UDim2.new(0, 96, 0, 46), UDim2.new(0, 106, 0, 30), "⟳ " .. T("hud.auto"), Color3.fromRGB(16, 24, 40), 14)
autoBtn2.MouseButton1Click:Connect(function()
	PROG:FireServer("Auto", (not prog.autoSkip))
end)
local menuBtn2 = pill(bottom, "Menu2", UDim2.new(0, 208, 0, 46), UDim2.new(0, 86, 0, 30), "☰ " .. "메뉴", Color3.fromRGB(34, 26, 16), 14)
menuBtn2.UIStroke.Color = UI.gold

-- ④ 우하단 원형 스킬 버튼
local cluster = frame(clean, "Cluster", UDim2.new(1, -196, 1, -186), UDim2.new(0, 186, 0, 176), UI.bg, 1)
cluster.BackgroundTransparency = 1
local function circle(name, pos, size, text, color, cb, size2)
	local b = pill(cluster, name, pos, size, text, color, size2 or 18)
	b.UIStroke.Thickness = 2
	b.MouseButton1Click:Connect(function()
		local ok2, err = pcall(cb)
		if not ok2 then warn("[PalaceHUD] " .. tostring(err)) end
	end)
	return b
end
local heroCircle = circle("Hero", UDim2.new(1, -72, 0, 0), UDim2.new(0, 68, 0, 68), "🏛️", Color3.fromRGB(90, 62, 18), function()
	PROG:FireServer("HeroBurst")
end, 26)
local rankCircle = circle("Rank", UDim2.new(1, -142, 0, 14), UDim2.new(0, 52, 0, 52), "⚡", Color3.fromRGB(16, 62, 90), function()
	ACTION:FireServer("Skill")
end, 22)
rankCircle.UIStroke.Color = UI.neon
local buildCircle = circle("Build", UDim2.new(1, -56, 0, 110), UDim2.new(0, 50, 0, 50), "🏗️", Color3.fromRGB(70, 50, 26), function()
	openModal("build")
end, 20)
local shopCircle = circle("Shop", UDim2.new(1, -146, 0, 96), UDim2.new(0, 50, 0, 50), "💎", Color3.fromRGB(30, 52, 92), function()
	openShopModal("shop")
end, 20)
local waveCircle = circle("Wave", UDim2.new(1, -110, 0, 54), UDim2.new(0, 52, 0, 52), "▶", Color3.fromRGB(110, 34, 30), function()
	ACTION:FireServer("WaveStart")
end, 20)

-- ⑤ 서랍 (☰) — 구역 워프 · 조명 · 언어 · 모드 · V9 바로가기
local drawer = frame(clean, "Drawer", UDim2.new(1, 0, 0, 0), UDim2.new(0, 250, 1, 0), Color3.fromRGB(10, 12, 20), 0.04)
drawer.Visible = false
local drawerList = Instance.new("UIListLayout")
drawerList.Padding = UDim.new(0, 5)
drawerList.SortOrder = Enum.SortOrder.LayoutOrder
drawerList.Parent = drawer
local dOrder = 0
local function drawerBtn(text, color, cb)
	dOrder = dOrder + 1
	local b = button(drawer, "Dr" .. dOrder, UDim2.new(0, 0, 0, 0), UDim2.new(1, -12, 0, 34), text, color, cb)
	b.LayoutOrder = dOrder
	local t = b:FindFirstChildOfClass("TextLabel")
	return b
end
local function toggleDrawer()
	drawer.Visible = not drawer.Visible
end
menuBtn.MouseButton1Click:Connect(toggleDrawer)
menuBtn2.MouseButton1Click:Connect(toggleDrawer)

local modePill = drawerBtn("🏛 " .. T("v9.plaza") .. " / ⚔ " .. T("v9.battle"), Color3.fromRGB(30, 46, 66), function()
	v9fire("Mode", (V9.state.mode == "plaza") and "battle" or "plaza")
end)
for _, zone in ipairs(Shared.ZONES) do
	drawerBtn(Shared.zoneName(zone.id, lang), UI.bg2, function() warpTo(zone.id) end)
end
local speedDrawer = drawerBtn(T("hud.speed"), Color3.fromRGB(70, 58, 44), function()
	PROG:FireServer("Speed", ((prog.speed or 1) < 2))
end)
local langDrawer = drawerBtn(T("hud.langTo"), Color3.fromRGB(44, 62, 58), function() setLang(lang == "en" and "ko" or "en") end)
drawerBtn("👹 " .. T("v9.boss"), Color3.fromRGB(50, 24, 60), function() openLobbyModal("boss") end)
drawerBtn("🗼 " .. T("v9.tower"), Color3.fromRGB(44, 34, 20), function() openLobbyModal("tower") end)
drawerBtn("🤝 " .. T("v9.trade"), Color3.fromRGB(34, 40, 26), function() openLobbyModal("trade") end)
drawerBtn("🎴 " .. T("v9.weekly"), Color3.fromRGB(52, 20, 46), function() openLobbyModal("weekly") end)

-- ---------------------------------------------------------------- HUD 갱신
local hudClock = 0
RunService.Heartbeat:Connect(function(dt)
	hudClock = hudClock + dt
	if hudClock < 0.2 then return end
	hudClock = 0
	local hpPct = 0
	if (state.throneMax or 0) > 0 then
		hpPct = math.clamp((state.throne or 0) / state.throneMax, 0, 1)
	end
	hpFill2.Size = UDim2.new(hpPct, 0, 1, 0)
	hpLabel.Text = string.format("%d / %d", math.floor(state.throne or 0), math.floor(state.throneMax or 0))
	mpFill.Size = UDim2.new(0, 0, 1, 0)   -- Roblox 판은 신분 스킬 쿨다운으로 대신 표시
	local cd = math.max(0, tonumber(state.skillCd) or 0)
	mpLabel.Text = (cd > 0) and string.format("%s %ds", Shared.skillName(tonumber(state.rank) or 0, lang), math.ceil(cd))
		or Shared.skillName(tonumber(state.rank) or 0, lang)
	pillWave.Text = string.format("WAVE %d", tonumber(state.wave) or 0)
	pillMoney.Text = "🪙 " .. tostring(math.floor(state.money or 0))
	pillJade.Text = "💠 " .. tostring(math.floor(state.jade or 0))
	autoBtn2.Text = (prog.autoSkip and "⟳ " or "⟳ ") .. T("hud.auto") .. (prog.autoSkip and " ON" or " OFF")
	autoBtn2.BackgroundColor3 = prog.autoSkip and Color3.fromRGB(40, 88, 96) or Color3.fromRGB(16, 24, 40)
	local best = nil
	local foes = tonumber(state.foes or state.enemies or 0) or 0
	local allies = tonumber(state.units or 0) or 0
	mapInfo.Text = string.format("☠ %d   🛡 %d", foes, allies)
	for id, dot in pairs(gateDots) do
		dot.BackgroundColor3 = (foes > 0) and Color3.fromRGB(255, 70, 50) or Color3.fromRGB(120, 70, 60)
		dot.BackgroundTransparency = (foes > 0) and 0.1 or 0.5
	end
	local heroCd = tonumber(prog.heroBurstCd) or 0
	heroCircle.Text = (heroCd > 0) and ("🏛️ " .. math.ceil(heroCd) .. "s") or "🏛️"
	heroCircle.BackgroundColor3 = (heroCd > 0) and Color3.fromRGB(52, 44, 30) or Color3.fromRGB(90, 62, 18)
	speedDrawer.Text = T("hud.speed") .. ((prog.speed or 1) > 1 and " ON" or " OFF")
	modePill.Text = (V9.state.mode == "plaza")
		and ("🏛 " .. T("v9.plaza") .. " · ▶ " .. T("v9.battle"))
		or ("⚔ " .. T("v9.battle") .. " · ▶ " .. T("v9.plaza"))
end)

-- ---------------------------------------------------------------- V9 로비 탭
function renderV9PlazaTab(index)
	index = index + 1
	local row = buildRow(index, 150)
	local st = V9.state.statue or { name = "-", power = 0, deck = {} }
	label(row, "Title", UDim2.new(0, 10, 0, 6), UDim2.new(1, -20, 0, 24), "👑 " .. T("v9.statue"), UI.gold, 18)
	label(row, "Name", UDim2.new(0, 10, 0, 30), UDim2.new(1, -20, 0, 22),
		tostring(st.name or "-") .. " · ⚔️ " .. tostring(st.power or 0), UI.text, 16)
	local icons = {}
	for _, entry in ipairs(st.deck or {}) do
		local id = type(entry) == "table" and entry.id or entry
		local hero = Shared.HERO_BY_ID[id]
		if hero then icons[#icons + 1] = hero.icon end
	end
	label(row, "Deck", UDim2.new(0, 10, 0, 54), UDim2.new(1, -20, 0, 22), table.concat(icons, "  "), UI.dim, 16)
	index = index + 1
	local row2 = buildRow(index, 44)
	button(row2, "Battle", UDim2.new(0, 6, 0, 6), UDim2.new(0.48, -8, 0, 32), "▶ " .. T("v9.battle"), UI.goldDark, function()
		v9fire("Mode", "battle")
	end)
	button(row2, "Plaza", UDim2.new(0.52, 0, 0, 6), UDim2.new(0.48, -6, 0, 32), "🏛 " .. T("v9.plaza"), UI.bg2, function()
		v9fire("Mode", "plaza")
	end)
	return index
end

function renderV9BossTab(index)
	index = index + 1
	local raid = V9.state.raid or { phase = "idle", hp = 0, maxHp = 1, rows = {} }
	local row = buildRow(index, 96)
	local name = (lang == "en" and raid.bossEn) or raid.bossKo or "역병 대왕"
	label(row, "Boss", UDim2.new(0, 10, 0, 4), UDim2.new(1, -20, 0, 24), "👹 " .. name, UI.gold, 18)
	label(row, "State", UDim2.new(0, 10, 0, 28), UDim2.new(1, -20, 0, 20),
		string.format("%s · %d/%d", tostring(raid.phase), math.floor(raid.hp or 0), math.floor(raid.maxHp or 1)), UI.dim, 14)
	local pct = 0
	if (raid.maxHp or 0) > 0 then pct = math.clamp((raid.hp or 0) / raid.maxHp, 0, 1) end
	local bar = frame(row, "Bar", UDim2.new(0, 10, 0, 54), UDim2.new(1, -20, 0, 16), UI.bg2, 0.1)
	corner(bar, 8)
	local fill = frame(bar, "Fill", UDim2.new(0, 0, 0, 0), UDim2.new(pct, 0, 1, 0), Color3.fromRGB(190, 90, 255), 0.05)
	corner(fill, 8)
	index = index + 1
	local row2 = buildRow(index, 40)
	button(row2, "Join", UDim2.new(0, 6, 0, 4), UDim2.new(1, -12, 0, 32), "👹 " .. T("v9.boss") .. " 참가", UI.goldDark, function()
		v9fire("BossJoin")
	end)
	for i = 1, math.min(#(raid.rows or {}), 5) do
		index = index + 1
		local entry = raid.rows[i]
		local line = buildRow(index, 30)
		label(line, "Rank", UDim2.new(0, 10, 0, 4), UDim2.new(1, -20, 0, 22),
			string.format("%d. %s  %d", entry.place or i, tostring(entry.name or ""), math.floor(entry.dmg or 0)), UI.text, 14)
	end
	return index
end

function renderV9TowerTab(index)
	index = index + 1
	local t = V9.state.tower or { cleared = 0, best = 0, next = 1, req = 0, power = 0, max = 100 }
	local row = buildRow(index, 96)
	label(row, "Tower", UDim2.new(0, 10, 0, 4), UDim2.new(1, -20, 0, 24), "🗼 " .. T("v9.tower"), UI.gold, 18)
	label(row, "Info", UDim2.new(0, 10, 0, 30), UDim2.new(1, -20, 0, 20),
		string.format("%d/%d층 · 요구 ⚔️%d · 현재 ⚔️%d", t.cleared or 0, t.max or 100, t.req or 0, t.power or 0), UI.dim, 14)
	label(row, "Best", UDim2.new(0, 10, 0, 52), UDim2.new(1, -20, 0, 20),
		string.format("최고 %d층 · 보상 💠%d", t.best or 0, t.jade or 0), UI.dim, 13)
	index = index + 1
	local row2 = buildRow(index, 40)
	button(row2, "Fight", UDim2.new(0, 6, 0, 4), UDim2.new(1, -12, 0, 32), "▶ " .. T("v9.tower") .. " 도전", UI.goldDark, function()
		v9fire("TowerFight")
	end)
	return index
end

function renderV9TradeTab(index)
	index = index + 1
	local row = buildRow(index, 30)
	label(row, "Head", UDim2.new(0, 10, 0, 4), UDim2.new(1, -20, 0, 22), "🤝 " .. T("v9.trade"), UI.gold, 17)
	local market = V9.state.market or {}
	if #market == 0 then
		index = index + 1
		local r0 = buildRow(index, 30)
		label(r0, "Empty", UDim2.new(0, 10, 0, 4), UDim2.new(1, -20, 0, 22), "-", UI.dim, 14)
	end
	for i = 1, math.min(#market, 6) do
		index = index + 1
		local item = market[i]
		local row2 = buildRow(index, 40)
		label(row2, "Name", UDim2.new(0, 10, 0, 4), UDim2.new(0.6, -14, 0, 20),
			tostring(item.name or item.id or ""), UI.text, 14)
		label(row2, "Price", UDim2.new(0.6, 0, 0, 4), UDim2.new(0.2, 0, 0, 20), "💠" .. tostring(item.price or 0), UI.jade, 14)
		local id = item.id
		local itemId = item.itemId
		button(row2, "Buy", UDim2.new(0.8, 0, 0, 4), UDim2.new(0.2, -6, 0, 30), "구매", UI.goldDark, function()
			v9fire("TradeBuy", id, itemId)
		end)
	end
	return index
end

function renderV9WeeklyTab(index)
	index = index + 1
	local w = V9.state.weekly or { pity = 0, limit = 40 }
	local hero = w.hero or Shared.WEEKLY_HEROES[1]
	local row = buildRow(index, 96)
	label(row, "Hero", UDim2.new(0, 10, 0, 4), UDim2.new(1, -20, 0, 26),
		hero.icon .. " " .. ((lang == "en") and hero.en or hero.ko), UI.gold, 18)
	label(row, "Pity", UDim2.new(0, 10, 0, 32), UDim2.new(1, -20, 0, 20),
		string.format("%s %d/%d · %s", T("v9.weekly"), w.pity or 0, w.limit or 40,
			(w.owned and "✅") or ("조각 " .. tostring(w.shards or 0))), UI.dim, 14)
	label(row, "Desc", UDim2.new(0, 10, 0, 56), UDim2.new(1, -20, 0, 34),
		(lang == "en") and hero.den or hero.dko, UI.dim, 13)
	index = index + 1
	local row2 = buildRow(index, 40)
	button(row2, "One", UDim2.new(0, 6, 0, 4), UDim2.new(0.48, -8, 0, 32), "1회 · 💠80", UI.goldDark, function()
		v9fire("Weekly", 1)
	end)
	button(row2, "Ten", UDim2.new(0.52, 0, 0, 4), UDim2.new(0.48, -6, 0, 32), "10회 · 💠720", UI.bg2, function()
		v9fire("Weekly", 10)
	end)
	return index
end

-- 요청 받은 거래 목록을 서버에서 받아 온다 (없으면 빈 목록으로 그린다)
task.spawn(function()
	while true do
		task.wait(120)
		if not V9.state.market and V9REMOTE then
			V9REMOTE:FireServer("TradeList")
		end
	end
end)


-- ================================================================ V10 클라이언트
-- 직업 · Lv.200 · 사냥터 · 50성 강화 · 보석 · 사방신 · 출석 · 버프 · AI · 오프라인
local V10REMOTE = nil
do
	local ok, r = pcall(function() return ReplicatedStorage:WaitForChild(Shared.REMOTES.V10, 10) end)
	if ok and r then V10REMOTE = r end
end
local V10 = Shared.V10
local v10 = { data = nil, tab = "jobs" }

local function v10fire(action, a, b, c)
	if V10REMOTE then V10REMOTE:FireServer(action, a, b, c) end
end
local function v10txt(ko, en) return (lang == "en") and en or ko end
local function hexColor(hex)
	hex = tostring(hex or "#ffffff"):gsub("#", "")
	local n = tonumber(hex, 16) or 0xffffff
	return Color3.fromRGB(bit32.band(bit32.rshift(n, 16), 255), bit32.band(bit32.rshift(n, 8), 255), bit32.band(n, 255))
end
local function v10fmt(n)
	n = math.floor(tonumber(n) or 0)
	local s = tostring(n)
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	out = out:gsub("^,", "")
	return out
end

-- 테마 사냥터 조명 (서버가 보낸 light/tint 를 그대로 쓴다)
local function applyV10Zone(zoneId)
	if not V10 then return end
	local z = V10.ZONE_BY_ID[zoneId]
	if not z then return end
	if z.light == "night" then
		Lighting.ClockTime = 22.0
		Lighting.Brightness = 1.0
	elseif z.light == "golden" then
		Lighting.ClockTime = 17.8
		Lighting.Brightness = 2.0
	else
		Lighting.ClockTime = 14.2
		Lighting.Brightness = 2.6
	end
	local tint = hexColor(z.tint)
	Lighting.OutdoorAmbient = tint
end

if V10REMOTE then
	V10REMOTE.OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then return end
		if payload.kind == "v10Result" then
			local r = payload.result
			if r and r.ok then
				if r.action == "Enhance" or r.action == "EnhanceSafe" then
					showBanner((r.success and ("+" .. tostring(r.stars) .. "★") or "강화 실패"), (r.success and "강화 성공" or "별은 그대로"), r.success and "jackpot" or "wave")
				end
				if r.action == "BuyPackage" then showToast("💠 패키지 결제창", "gold") end
			elseif r and not r.ok then
				local reason = r.reason
				if reason == "gold" then showToast(v10txt("금전이 부족합니다", "Not enough gold"), "warn")
				elseif reason == "jade" then showToast(v10txt("옥패가 부족합니다", "Not enough jade"), "warn")
				elseif reason == "level" then showToast(v10txt("레벨이 부족합니다", "Level too low"), "warn")
				elseif reason == "max" then showToast(v10txt("이미 최대입니다", "Already at max"), "warn")
				elseif reason == "mats" then showToast(v10txt("보석 3개가 필요합니다", "Need 3 gems"), "warn") end
			end
			if payload.state then
				v10.data = payload.state
				if modal.Visible and modalMode == "v10" then renderV10Modal() end
			end
			return
		end
		if payload.kind == "v10" then
			v10.data = payload
			applyV10Zone(payload.zone)
			if modal.Visible and modalMode == "v10" then renderV10Modal() end
		end
	end)
end

local function v10TabRow(index, items)
	local row = buildRow(index, 34)
	row.BackgroundTransparency = 1
	local lay = Instance.new("UIListLayout")
	lay.FillDirection = Enum.FillDirection.Horizontal
	lay.Padding = UDim.new(0, 5)
	lay.Parent = row
	for i, it in ipairs(items) do
		local cell = Instance.new("Frame")
		cell.BackgroundTransparency = 1
		cell.Size = UDim2.new(1 / #items, -4, 1, 0)
		cell.LayoutOrder = i
		cell.Parent = row
		local active = (v10.tab == it.id)
		local b = button(cell, "Tab", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), it.text,
			active and UI.goldDark or UI.bg2, function()
			        v10.tab = it.id
			        renderV10Modal()
			end)
		b.TextSize = 13
		b.TextColor3 = active and Color3.fromRGB(255, 240, 210) or UI.dim
	end
	return row
end

local function v10StatRow(index, text, color)
	local row = buildRow(index, 26)
	row.BackgroundTransparency = 1
	label(row, "T", UDim2.new(0, 8, 0, 0), UDim2.new(1, -16, 1, 0), text, color or UI.dim, 14)
	return row
end

local function renderV10Jobs(index)
	local d = v10.data
	for _, j in ipairs(d.jobs or {}) do
		index = index + 1
		local row = buildRow(index, 78)
		local active = d.job == j.id
		label(row, "Icon", UDim2.new(0, 8, 0, 18), UDim2.new(0, 40, 0, 34), j.icon, UI.text, 26)
		label(row, "Name", UDim2.new(0, 52, 0, 4), UDim2.new(1, -190, 0, 24),
			(lang == "en") and j.en or j.ko, active and UI.gold or UI.text, 19)
		label(row, "Tag", UDim2.new(0, 52, 0, 26), UDim2.new(1, -190, 0, 18),
			(lang == "en") and j.tagEn or j.tagKo, UI.dim, 13)
		label(row, "Stats", UDim2.new(0, 52, 0, 46), UDim2.new(1, -190, 0, 16),
			string.format("ATK %.2f · HP %.2f · SPD %.2f · CRIT %d%% · RNG %dm", j.atk, j.hp, j.spd, math.floor(j.crit * 100), j.rng),
			UI.dim, 12)
		button(row, "Pick", UDim2.new(1, -118, 0, 21), UDim2.new(0, 108, 0, 32),
			active and T("lobby.selected") or v10txt("선택", "Select"), active and UI.bg2 or UI.goldDark, function()
				if not active then v10fire("Job", j.id) end
			end)
	end
	-- 스킬 트리 (현재 직업)
	index = index + 1
	v10StatRow(index, "🌳 " .. v10txt("스킬 트리 · 보유 SP " .. tostring(d.sp or 0), "Skill tree · SP " .. tostring(d.sp or 0)), UI.gold)
	for _, sk in ipairs(d.skills or {}) do
		index = index + 1
		local row = buildRow(index, 62)
		local kind = (sk.kind == "active") and "⚡" or "🛡"
		label(row, "K", UDim2.new(0, 6, 0, 16), UDim2.new(0, 30, 0, 26), kind, UI.text, 20)
		label(row, "Name", UDim2.new(0, 40, 0, 4), UDim2.new(1, -170, 0, 22),
			(lang == "en") and sk.en or sk.ko, sk.unlocked and UI.text or UI.dim, 16)
		label(row, "Lv", UDim2.new(0, 40, 0, 24), UDim2.new(1, -170, 0, 16),
			string.format("Lv.%d/%d · %s %d", sk.lv, sk.max, v10txt("요구 Lv", "req Lv"), sk.reqLv), UI.dim, 12)
		label(row, "Desc", UDim2.new(0, 40, 0, 40), UDim2.new(1, -170, 0, 16),
			(lang == "en") and sk.descEn or sk.descKo, UI.dim, 11)
		local can = sk.canLearn
		button(row, "Learn", UDim2.new(1, -108, 0, 14), UDim2.new(0, 98, 0, 32),
			sk.maxed and "MAX" or (can and (v10txt("배우기 · 1SP", "Learn · 1SP")) or "🔒"), can and UI.goldDark or UI.bg2,
			function()
				if can then v10fire("Learn", sk.id) end
			end)
	end
	return index
end

local function renderV10Zones(index)
	local d = v10.data
	for _, z in ipairs(d.zones or {}) do
		index = index + 1
		local row = buildRow(index, 74)
		label(row, "Icon", UDim2.new(0, 8, 0, 16), UDim2.new(0, 40, 0, 30), z.icon, UI.text, 24)
		label(row, "Name", UDim2.new(0, 52, 0, 4), UDim2.new(1, -190, 0, 22),
			(lang == "en") and z.en or z.ko, z.current and UI.gold or UI.text, 18)
		label(row, "Range", UDim2.new(0, 52, 0, 26), UDim2.new(1, -190, 0, 16),
			string.format("Lv.%d~%d · EXP x%.1f · 🪙 x%.1f · 💎 x%.1f", z.lvMin, z.lvMax, z.xpMul, z.goldMul, z.dropMul), UI.dim, 12)
		label(row, "Desc", UDim2.new(0, 52, 0, 44), UDim2.new(1, -190, 0, 16),
			(lang == "en") and z.descEn or z.descKo, UI.dim, 11)
		button(row, "Go", UDim2.new(1, -118, 0, 19), UDim2.new(0, 108, 0, 32),
			z.current and v10txt("사냥 중", "Hunting") or (z.unlocked and v10txt("이동", "Travel") or ("🔒 Lv." .. tostring(z.need))),
			z.current and UI.bg2 or UI.goldDark, function()
				if not z.current and z.unlocked then v10fire("Zone", z.id) end
			end)
	end
	return index
end

local function renderV10Gear(index)
	local d = v10.data
	index = index + 1
	v10StatRow(index, v10txt("별을 올릴수록 장비가 강해집니다 · 실패해도 별은 떨어지지 않습니다",
		"Stars never drop on failure · 50 stars max"), UI.dim)
	for _, g in ipairs((d.gear and d.gear.owned) or {}) do
		index = index + 1
		local row = buildRow(index, 74)
		label(row, "Icon", UDim2.new(0, 8, 0, 14), UDim2.new(0, 36, 0, 30), g.icon or "⚔️", UI.text, 22)
		label(row, "Name", UDim2.new(0, 48, 0, 4), UDim2.new(1, -196, 0, 22),
			((lang == "en") and g.en or g.ko) .. "  " .. ((lang == "en") and (g.rarityEn or "") or (g.rarityKo or "")),
			UI.text, 16)
		label(row, "Stars", UDim2.new(0, 48, 0, 26), UDim2.new(1, -196, 0, 18),
			string.format("+%d★ · %s %d%% · 🪙 %s", g.stars or 0, v10txt("성공", "odds"), math.floor((g.chance or 0) * 100), v10fmt(g.cost or 0)),
			UI.gold, 13)
		local socks = g.sockets or {}
		local sockText = ""
		for i = 1, (d.socketMax or 2) do
			local gm = socks[i]
			if gm then
				local t = V10.GEM_BY_ID[gm.t]
				sockText = sockText .. (t and t.icon or "♦") .. tostring(gm.g) .. " "
			else
				sockText = sockText .. "＋ "
			end
		end
		label(row, "Sock", UDim2.new(0, 48, 0, 50), UDim2.new(1, -196, 0, 16), sockText, UI.dim, 12)
		button(row, "Enh", UDim2.new(1, -196, 0, 20), UDim2.new(0, 88, 0, 30), v10txt("강화", "Enhance"), UI.goldDark, function()
			v10fire("Enhance", g.id)
		end)
		button(row, "Safe", UDim2.new(1, -102, 0, 20), UDim2.new(0, 94, 0, 30), v10txt("보호 💠20", "Safe 💠20"), UI.bg2, function()
			v10fire("EnhanceSafe", g.id)
		end)
	end
	return index
end

local function renderV10Gems(index)
	local d = v10.data
	index = index + 1
	local weapon = nil
	for _, g in ipairs((d.gear and d.gear.owned) or {}) do
		if g.equipped and g.slot == "weapon" then weapon = g end
	end
	v10StatRow(index, v10txt("보석 3개를 합성하면 상위 등급이 됩니다 · 장착 무기에 홈 2칸",
		"Fuse 3 gems into the next grade · 2 sockets on the weapon"), UI.dim)
	for _, t in ipairs(d.gems or {}) do
		index = index + 1
		local row = buildRow(index, 62)
		label(row, "Name", UDim2.new(0, 10, 0, 4), UDim2.new(1, -20, 0, 22),
			t.icon .. " " .. ((lang == "en") and t.en or t.ko) .. "  " .. ((lang == "en") and t.statEn or t.statKo), UI.text, 16)
		for gi, grade in ipairs(t.grades or {}) do
			local canSynth = grade.n >= 3 and gi < 5
			button(row, "G" .. gi, UDim2.new(0, 10 + (gi - 1) * 0.19, 0, 30), UDim2.new(0.18, -4, 0, 28),
				"G" .. gi .. "·" .. tostring(grade.n), canSynth and UI.goldDark or UI.bg2, function()
					if canSynth then v10fire("Synth", t.id, gi) end
				end)
		end
		if weapon then
			local n = #(weapon.sockets or {})
			if n < (d.socketMax or 2) then
				button(row, "Soc", UDim2.new(1, -92, 0, 30), UDim2.new(0, 86, 0, 28), v10txt("장착", "Socket"), UI.bg2, function()
					v10fire("Socket", weapon.id, t.id, 1)
				end)
			end
		end
	end
	if weapon and #(weapon.sockets or {}) > 0 then
		index = index + 1
		local row = buildRow(index, 34)
		for i, gm in ipairs(weapon.sockets) do
			button(row, "Un" .. i, UDim2.new(0, 6 + (i - 1) * 0.34, 0, 4), UDim2.new(0.32, -6, 0, 26),
				(v10txt("빼기 ", "Remove ")) .. tostring(gm.t) .. tostring(gm.g), UI.bg2, function()
					v10fire("Unsocket", weapon.id, i)
				end)
		end
	end
	return index
end

local function renderV10Pets(index)
	local d = v10.data
	for _, p in ipairs(d.pets or {}) do
		index = index + 1
		local row = buildRow(index, 70)
		label(row, "Icon", UDim2.new(0, 8, 0, 14), UDim2.new(0, 40, 0, 32), p.icon, UI.text, 26)
		label(row, "Name", UDim2.new(0, 50, 0, 4), UDim2.new(1, -190, 0, 22),
			((lang == "en") and p.en or p.ko) .. "  Lv." .. tostring(p.lv), p.active and UI.gold or UI.text, 17)
		label(row, "Aura", UDim2.new(0, 50, 0, 26), UDim2.new(1, -190, 0, 16),
			(lang == "en") and p.auraEn or p.auraKo, UI.dim, 12)
		label(row, "Need", UDim2.new(0, 50, 0, 44), UDim2.new(1, -190, 0, 16),
			p.unlocked and (v10txt("해금됨", "Unlocked")) or ("🔒 Lv." .. tostring(p.lvReq)), UI.dim, 12)
		button(row, "Pick", UDim2.new(1, -196, 0, 20), UDim2.new(0, 88, 0, 30),
			p.active and v10txt("동행 중", "Active") or v10txt("선택", "Select"), p.active and UI.bg2 or UI.goldDark, function()
				if p.unlocked and not p.active then v10fire("Pet", p.id) end
			end)
		button(row, "Up", UDim2.new(1, -102, 0, 20), UDim2.new(0, 94, 0, 30),
			v10txt("강화 💠", "Up 💠") .. tostring(p.upJade), UI.bg2, function()
				if p.unlocked then v10fire("PetUp", p.id) end
			end)
	end
	-- 망토
	index = index + 1
	local row = buildRow(index, 60)
	local cape = d.cape or { lv = 1, tier = V10.CAPE_TIERS[1] }
	local tier = cape.tier or V10.CAPE_TIERS[1]
	label(row, "Name", UDim2.new(0, 10, 0, 4), UDim2.new(1, -20, 0, 22),
		"🧣 " .. ((lang == "en") and tier.en or tier.ko) .. "  Lv." .. tostring(cape.lv), UI.text, 16)
	label(row, "Stat", UDim2.new(0, 10, 0, 28), UDim2.new(1, -20, 0, 18),
		string.format("%s +%d%% · %s +%d%%", v10txt("공격", "ATK"), cape.atkPct or 0, v10txt("체력", "HP"), cape.hpPct or 0), UI.dim, 12)
	button(row, "Up", UDim2.new(1, -112, 0, 14), UDim2.new(0, 104, 0, 32),
		v10txt("망토 강화", "Upgrade"), UI.goldDark, function() v10fire("CapeUp") end)
	return index
end

local function renderV10Buffs(index)
	local d = v10.data
	index = index + 1
	v10StatRow(index, string.format("%s +%d%% / %d%%", v10txt("경험치 버프", "EXP buff"), (d.buffs and d.buffs.pct) or 0,
		(d.buffs and d.buffs.cap) or 50), UI.gold)
	for _, b in ipairs((d.buffs and d.buffs.list) or {}) do
		index = index + 1
		local row = buildRow(index, 44)
		label(row, "Name", UDim2.new(0, 10, 0, 6), UDim2.new(1, -120, 0, 22),
			b.icon .. " " .. ((lang == "en") and b.en or b.ko) .. (b.active and (string.format(" · %d%s", math.floor((b.left or 0) / 60), v10txt("분", "m"))) or ""),
			b.active and UI.gold or UI.text, 15)
		button(row, "Buy", UDim2.new(1, -96, 0, 6), UDim2.new(0, 86, 0, 30), "💠" .. tostring(b.jade), UI.goldDark, function()
			v10fire("BuyBuff", b.id)
		end)
	end
	index = index + 1
	v10StatRow(index, "🤖 " .. v10txt("AI 자동사냥 · 무한패스", "AI auto-hunt & infinite pass"), UI.gold)
	local ai = d.ai or {}
	for _, item in ipairs(ai.items or {}) do
		index = index + 1
		local owned = (item.id == "aihunt" and ai.owned) or (item.id == "aipass" and ai.pass)
		local row = buildRow(index, 46)
		label(row, "Name", UDim2.new(0, 10, 0, 4), UDim2.new(1, -120, 0, 22),
			item.icon .. " " .. ((lang == "en") and item.en or item.ko), owned and UI.gold or UI.text, 15)
		label(row, "Desc", UDim2.new(0, 10, 0, 24), UDim2.new(1, -120, 0, 16),
			(lang == "en") and item.descEn or item.descKo, UI.dim, 11)
		button(row, "Buy", UDim2.new(1, -96, 0, 8), UDim2.new(0, 86, 0, 30),
			owned and (item.id == "aihunt" and (ai.autoHunt and v10txt("켜짐", "ON") or v10txt("꺼짐", "OFF")) or "✅") or ("💠" .. tostring(item.jade)),
			owned and UI.bg2 or UI.goldDark, function()
				if item.id == "aihunt" and ai.owned then
					v10fire("AutoHunt", not ai.autoHunt)
				elseif not owned then
					v10fire("BuyAi", item.id)
				end
			end)
	end
	index = index + 1
	local off = ai.offline or {}
	local row = buildRow(index, 60)
	label(row, "Name", UDim2.new(0, 10, 0, 4), UDim2.new(1, -120, 0, 22), "🌙 " .. v10txt("오프라인 사냥", "Offline hunting"), UI.text, 15)
	label(row, "Desc", UDim2.new(0, 10, 0, 24), UDim2.new(1, -120, 0, 30),
		off.ok and string.format("%s %.1f%s · EXP %s · 🪙 %s", v10txt("쌓임", "banked"), off.hours or 0, v10txt("시간", "h"), v10fmt(off.xp), v10fmt(off.gold))
			or (ai.pass and v10txt("아직 쌓인 보상이 없습니다", "Nothing banked yet") or v10txt("무한패스권이 필요합니다", "Infinite pass required")),
		UI.dim, 11)
	button(row, "Get", UDim2.new(1, -96, 0, 16), UDim2.new(0, 86, 0, 30), v10txt("받기", "Claim"), off.ok and UI.goldDark or UI.bg2, function()
		if off.ok then v10fire("Offline") end
	end)
	return index
end

local function renderV10Daily(index)
	local d = v10.data
	local att = d.attend or { grid = {} }
	index = index + 1
	local row = buildRow(index, 40)
	label(row, "T", UDim2.new(0, 10, 0, 8), UDim2.new(1, -120, 0, 24),
		string.format("📅 %s %d · %s %d", v10txt("연속", "Streak"), att.streak or 0, v10txt("다음", "Next"), att.day or 1), UI.gold, 15)
	button(row, "Claim", UDim2.new(1, -110, 0, 4), UDim2.new(0, 100, 0, 32),
		att.claimedToday and v10txt("완료", "Done") or v10txt("출석 받기", "Claim"), att.claimedToday and UI.bg2 or UI.goldDark, function()
			if not att.claimedToday then v10fire("Attend") end
		end)
	index = index + 1
	local gridRow = buildRow(index, 64)
	for gi = 1, math.min(10, #(att.grid or {})) do
		local cell = att.grid[gi]
		if cell then
			local col = cell.claimed and Color3.fromRGB(40, 70, 50) or (cell.today and UI.goldDark or UI.bg2)
			local b = pill(gridRow, "D" .. gi, UDim2.new((gi - 1) * 0.1, 1, 0, 4), UDim2.new(0.1, -2, 0, 54),
				"D" .. tostring(cell.d) .. "\n" .. tostring(cell.n), col, 12)
			b.UIStroke.Color = cell.milestone and Color3.fromRGB(255, 160, 220) or UI.gold
		end
	end
	index = index + 1
	v10StatRow(index, "📜 " .. v10txt("자동 일일 퀘스트", "Auto daily quests"), UI.gold)
	for _, q in ipairs((d.quests and d.quests.list) or {}) do
		index = index + 1
		local row2 = buildRow(index, 42)
		label(row2, "Name", UDim2.new(0, 10, 0, 4), UDim2.new(1, -130, 0, 20),
			(lang == "en") and q.en or q.ko, UI.text, 14)
		label(row2, "Prog", UDim2.new(0, 10, 0, 22), UDim2.new(1, -130, 0, 16),
			string.format("%d / %d · 🪙%s 💠%d", q.cur, q.goal, v10fmt(q.gold), q.jade), UI.dim, 11)
		button(row2, "Get", UDim2.new(1, -104, 0, 5), UDim2.new(0, 94, 0, 30),
			q.claimed and "✅" or v10txt("받기", "Claim"), (q.done and not q.claimed) and UI.goldDark or UI.bg2, function()
				if q.done and not q.claimed then v10fire("QuestClaim", q.id) end
			end)
	end
	index = index + 1
	v10StatRow(index, "🎖️ " .. v10txt("Lv.50 신규 패스", "Level 50 pass"), UI.gold)
	for _, r in ipairs((d.pass50 and d.pass50.rows) or {}) do
		index = index + 1
		local row3 = buildRow(index, 40)
		label(row3, "Name", UDim2.new(0, 10, 0, 4), UDim2.new(1, -130, 0, 24),
			string.format("Lv.%d · 💠%d · 🪙%s", r.lv, r.jade, v10fmt(r.gold)), r.unlocked and UI.text or UI.dim, 14)
		button(row3, "Get", UDim2.new(1, -104, 0, 4), UDim2.new(0, 94, 0, 30),
			r.claimed and "✅" or (r.unlocked and v10txt("받기", "Claim") or ("🔒 Lv." .. tostring(r.lv))),
			(r.unlocked and not r.claimed) and UI.goldDark or UI.bg2, function()
				if r.unlocked and not r.claimed then v10fire("PassClaim", r.lv) end
			end)
	end
	index = index + 1
	v10StatRow(index, "💠 " .. v10txt("옥패 5종 패키지 (Developer Product)", "Jade packages (Developer Product)"), UI.gold)
	for _, p in ipairs(d.packs or {}) do
		index = index + 1
		local row4 = buildRow(index, 40)
		label(row4, "Name", UDim2.new(0, 10, 0, 6), UDim2.new(1, -130, 0, 22),
			p.icon .. " " .. ((lang == "en") and p.en or p.ko) .. (p.bonus > 0 and (" (+" .. p.bonus .. ")") or ""), UI.text, 14)
		button(row4, "Buy", UDim2.new(1, -104, 0, 4), UDim2.new(0, 94, 0, 30), "R$" .. tostring(p.robux), UI.goldDark, function()
			v10fire("BuyPackage", p.id)
		end)
	end
	return index
end

function renderV10Modal()
	clearRows()
	local d = v10.data
	if not d then
		modalTitle.Text = "V10"
		modalSub.Text = v10txt("불러오는 중…", "Loading…")
		return
	end
	modalTitle.Text = "V10 · " .. ((lang == "en") and d.jobEn or d.jobKo) .. " Lv." .. tostring(d.lv)
	local pctNum = 0
	if (d.need or 0) > 0 then pctNum = math.floor(math.min(1, (d.xp or 0) / d.need) * 100) end
	modalSub.Text = string.format("EXP %d%% · SP %d · 💠 %s · 🪙 %s", pctNum, d.sp or 0, v10fmt(d.jade), v10fmt(d.money))
	local index = 0
	index = v10TabRow(index + 1, {
		{ id = "jobs", text = "🥋 " .. v10txt("직업", "Jobs") },
		{ id = "zones", text = "🗺️ " .. v10txt("사냥터", "Zones") },
		{ id = "gear", text = "⚒️ " .. v10txt("강화", "Gear") },
		{ id = "gems", text = "💎 " .. v10txt("보석", "Gems") },
		{ id = "pets", text = "🐲 " .. v10txt("사방신", "Pets") },
		{ id = "buffs", text = "🔥 " .. v10txt("버프·AI", "Buffs") },
		{ id = "daily", text = "📅 " .. v10txt("출석·패스", "Daily") },
	})
	if v10.tab == "zones" then
		index = renderV10Zones(index)
	elseif v10.tab == "gear" then
		index = renderV10Gear(index)
		index = renderV10Gems(index)
	elseif v10.tab == "gems" then
		index = renderV10Gems(index)
	elseif v10.tab == "pets" then
		index = renderV10Pets(index)
	elseif v10.tab == "buffs" then
		index = renderV10Buffs(index)
	elseif v10.tab == "daily" then
		index = renderV10Daily(index)
	else
		index = renderV10Jobs(index)
	end
	finishRows()
end

function openV10Modal(tab)
	v10.tab = tab or v10.tab or "jobs"
	modalMode = "v10"
	modal.Visible = true
	modalTitle.Text = "V10"
	modalSub.Text = v10txt("불러오는 중…", "Loading…")
	v10fire("Info")
	if v10.data then renderV10Modal() end
end

-- V10 타격감: 블룸 + 색보정 (스킬·치명타 순간 잠깐 더 밝아진다)
-- V12: 기준값은 Shared.PBR 에서 읽는다 (07_PbrLighting 과 같은 값을 쓰도록)
local pbrCfg = Shared.PBR
local BLOOM_BASE = (pbrCfg and pbrCfg.BLOOM and pbrCfg.BLOOM.intensity) or 0.55
local BLOOM_SIZE = (pbrCfg and pbrCfg.BLOOM and pbrCfg.BLOOM.size) or 30
local BLOOM_THRESH = (pbrCfg and pbrCfg.BLOOM and pbrCfg.BLOOM.threshold) or 0.92
local COLOR_BASE = (pbrCfg and pbrCfg.COLOR and pbrCfg.COLOR.brightness) or -0.012
local v10Bloom = Lighting:FindFirstChild("V10Bloom") or Lighting:FindFirstChild("V12Bloom")
if not v10Bloom then
	v10Bloom = Instance.new("BloomEffect")
	v10Bloom.Name = "V10Bloom"
	v10Bloom.Intensity = BLOOM_BASE
	v10Bloom.Size = BLOOM_SIZE
	v10Bloom.Threshold = BLOOM_THRESH
	v10Bloom.Parent = Lighting
end
local v10Color = Lighting:FindFirstChild("V10Color") or Lighting:FindFirstChild("V12Color")
if not v10Color then
	v10Color = Instance.new("ColorCorrectionEffect")
	v10Color.Name = "V10Color"
	v10Color.Brightness = COLOR_BASE
	v10Color.Contrast = 0.1
	v10Color.Saturation = 0.12
	v10Color.TintColor = Color3.fromRGB(255, 246, 232)
	v10Color.Parent = Lighting
end
local v10FlashT = 0
local function v10Flash(power)
	v10FlashT = math.clamp(power or 0.3, 0.1, 1)
end
IMPACT.OnClientEvent:Connect(function(_, strength)
	v10Flash(math.min(0.8, (tonumber(strength) or 0.2) * 1.6))
end)
RunService.RenderStepped:Connect(function(dt)
	if v10FlashT > 0 then
		v10FlashT = math.max(0, v10FlashT - dt * 1.8)
		v10Bloom.Intensity = BLOOM_BASE + v10FlashT * 1.2
		v10Color.Brightness = COLOR_BASE + v10FlashT * 0.05
	else
		v10Bloom.Intensity = BLOOM_BASE
		v10Color.Brightness = COLOR_BASE
	end
end)

-- 좌측 버튼 · 서랍 바로가기
addLeftButton("🏯 V10 " .. v10txt("성장", "Growth"), Color3.fromRGB(90, 62, 18), function()
	openV10Modal("jobs")
end)

-- ================================================================ V11 클라이언트
-- 이벤트 던전 · 문파 · 개인 상점 · Lv.10 장비 · 차수 강화 (13_V11Endgame)
local V11REMOTE = nil
pcall(function() V11REMOTE = ReplicatedStorage:WaitForChild(Shared.REMOTES.V11, 10) end)
local V11 = Shared.V11
local v11 = { data = nil, tab = "dungeon" }

local function v11fire(action, a, b, c)
	if V11REMOTE then V11REMOTE:FireServer(action, a, b, c) end
end

local function v11t(ko, en) return (lang == "en") and en or ko end

local function v11num(n)
	n = math.floor(tonumber(n) or 0)
	local out = tostring(n)
	while true do
		local next_, k = string.gsub(out, "^(%d+)(%d%d%d)", "%1,%2")
		out = next_
		if k == 0 then break end
	end
	return out
end

if V11REMOTE then
	V11REMOTE.OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then return end
		if payload.state or payload.dungeons then
			v11.data = payload.state or payload
			if modal.Visible and modalMode == "v11" then renderV11Modal() end
		end
		if payload.kind == "v11Result" and payload.result then
			local r = payload.result
			if r.ok == false and r.reason then
				local messages = {
					tickets = v11t("오늘 입장권을 모두 썼습니다", "No entries left today"),
					cooldown = v11t("보스 리젠 대기 중입니다", "Boss is respawning"),
					gold = v11t("금전이 부족합니다", "Not enough gold"),
					jade = v11t("옥패가 부족합니다", "Not enough jade"),
					stars = v11t("먼저 +성 강화가 필요합니다", "Enhance stars first"),
					coins = v11t("문파 코인이 부족합니다", "Not enough sect coins"),
					level = v11t("문파 레벨이 부족합니다", "Sect level too low"),
					sold = v11t("이미 팔렸습니다", "Already sold"),
					busy = v11t("이미 던전에 있습니다", "Already in a dungeon"),
				}
				showToast(messages[r.reason] or v11t("할 수 없습니다", "Cannot do that"), "warn")
			else
				if r.action == "DungeonEnter" then
					showToast(r.type == "boss" and v11t("필드 보스 강림!", "Field boss arrived") or v11t("던전 입장!", "Dungeon entered"), "gold")
				elseif r.action == "DungeonFinish" then
					showToast(string.format("%s · XP +%d · 💠 +%d", v11t("던전 완료", "Dungeon cleared"), r.xp or 0, r.jade or 0), "gold")
				elseif r.action == "GuildWar" then
					showToast(r.win and v11t("문파전 승리! 코인 +" .. tostring(r.coins), "Guild war won! +" .. tostring(r.coins))
						or v11t("문파전 패배 · 코인 +" .. tostring(r.coins), "Guild war lost · +" .. tostring(r.coins)), "gold")
				elseif r.action == "ChasuUp" then
					showToast(string.format("%d차 강화 · %s", r.n or 0, tostring(r.col)), "gold")
				elseif r.action == "StallServe" then
					showToast(v11t("판매 " .. tostring(r.gold or 0) .. "냥", "Sold " .. tostring(r.gold or 0) .. "g"), "gold")
				end
			end
		end
	end)
end

local function v11Tab(index, items)
	local active = v11.tab
	local row = buildRow(index, 34)
	local x = 4
	for _, it in ipairs(items) do
		local on = (active == it.id)
		button(row, it.id, UDim2.new(0, x, 0, 2), UDim2.new(0, 92, 0, 30), it.text,
			on and UI.goldDark or UI.bg2, function()
				v11.tab = it.id
				v11fire("Info")
				renderV11Modal()
			end)
		x = x + 98
	end
	return index
end

function renderV11Modal()
	clearRows()
	local d = v11.data
	modalTitle.Text = "V11 " .. v11t("이벤트 던전 · 문파", "Dungeons · Sect")
	if not d then
		modalSub.Text = v11t("불러오는 중…", "Loading…")
		return
	end
	modalSub.Text = string.format("🏯 %s Lv.%s · 💠 %s", tostring((d.guild and d.guild.name) or v11t("문파 없음", "No sect")),
		tostring((d.guild and d.guild.level) or 0), v11num(d.jade))
	local index = v11Tab(1, {
		{ id = "dungeon", text = "🌀 " .. v11t("던전", "Dungeons") },
		{ id = "guild", text = "🏯 " .. v11t("문파", "Sect") },
		{ id = "stall", text = "🧺 " .. v11t("노점", "Stall") },
		{ id = "chasu", text = "🔥 " .. v11t("차수", "Awaken") },
	})
	if v11.tab == "guild" then
		local g = d.guild or {}
		if not g.joined then
			for _, it in ipairs(d.guilds or {}) do
				index = index + 1
				local row = buildRow(index, 44)
				label(row, "Name", UDim2.new(0, 10, 0, 4), UDim2.new(1, -120, 0, 22),
					string.format("%s Lv.%d · %s", tostring(it.crest or "🏯"), it.lv or 1,
						((lang == "en") and it.en or it.ko) or ""), UI.text, 14)
				label(row, "Info", UDim2.new(0, 10, 0, 24), UDim2.new(1, -120, 0, 16),
					v11t("전력 ", "Power ") .. v11num(it.power or 0), UI.dim, 11)
				button(row, "Join", UDim2.new(1, -104, 0, 6), UDim2.new(0, 94, 0, 32),
					v11t("가입", "Join"), UI.goldDark, function() v11fire("GuildJoin", it.id) end)
			end
			index = index + 1
			local row2 = buildRow(index, 44)
			label(row2, "Found", UDim2.new(0, 10, 0, 6), UDim2.new(1, -120, 0, 30),
				v11t("문파 창설 · 🪙", "Found a sect · 🪙") .. v11num(V11.GUILD_CREATE_COST), UI.text, 13)
			button(row2, "Create", UDim2.new(1, -104, 0, 6), UDim2.new(0, 94, 0, 32),
				v11t("창설", "Found"), UI.goldDark, function() v11fire("GuildCreate", player.Name .. " 문파") end)
		else
			index = index + 1
			local row = buildRow(index, 40)
			label(row, "Lv", UDim2.new(0, 10, 0, 4), UDim2.new(1, -10, 0, 18),
				string.format("Lv.%d · %s %d/%d · 🪙 %s", g.level or 1, v11t("공헌", "Contrib"),
					g.contrib or 0, g.nextNeed or 0, v11num(g.coins or 0)), UI.gold, 13)
			label(row, "War", UDim2.new(0, 10, 0, 21), UDim2.new(1, -10, 0, 16),
				v11t("문파전 ", "Guild war ") .. ((g.warOpen and v11t("가능", "open")) or v11t("20:00~20:30", "20:00-20:30")), UI.dim, 11)
			for _, coins in ipairs({ 1000, 10000, 100000 }) do
				index = index + 1
				local crow = buildRow(index, 32)
				label(crow, "C", UDim2.new(0, 10, 0, 7), UDim2.new(1, -120, 0, 20),
					v11t("공헌 · 🪙", "Contribute · 🪙") .. v11num(coins), UI.text, 12)
				button(crow, "Go", UDim2.new(1, -104, 0, 2), UDim2.new(0, 94, 0, 28),
					v11t("공헌", "Give"), UI.bg2, function() v11fire("GuildContribute", coins) end)
			end
			index = index + 1
			local wrow = buildRow(index, 34)
			button(wrow, "War", UDim2.new(0, 6, 0, 2), UDim2.new(0.5, -9, 0, 30),
				"⚔️ " .. v11t("문파전", "Guild war"), UI.goldDark, function() v11fire("GuildWar", not g.warOpen) end)
			for _, it in ipairs(d.guildShop or {}) do
				index = index + 1
				local srow = buildRow(index, 36)
				label(srow, "Item", UDim2.new(0, 10, 0, 8), UDim2.new(1, -120, 0, 22),
					((lang == "en") and it.en or it.ko) or "", UI.text, 12)
				button(srow, "Buy", UDim2.new(1, -104, 0, 3), UDim2.new(0, 94, 0, 30),
					"🪙" .. v11num(it.coins or 0), UI.goldDark, function() v11fire("GuildBuy", it.id) end)
			end
		end
	elseif v11.tab == "stall" then
		index = index + 1
		local row = buildRow(index, 36)
		label(row, "Mine", UDim2.new(0, 10, 0, 8), UDim2.new(1, -190, 0, 22),
			string.format("🧺 %s %d · 💠 %d", v11t("내 노점", "My stall"), (d.stall and d.stall.count) or 0, (d.stall and d.stall.sold) or 0),
			UI.gold, 12)
		button(row, "Serve", UDim2.new(1, -176, 0, 3), UDim2.new(0, 84, 0, 30),
			v11t("손님", "Sell"), UI.goldDark, function() v11fire("StallServe", true) end)
		button(row, "View", UDim2.new(1, -88, 0, 3), UDim2.new(0, 80, 0, 30),
			v11t("보기", "View"), UI.bg2, function() v11fire("StallView") end)
		index = index + 1
		label(buildRow(index, 28), "Hint", UDim2.new(0, 10, 0, 6), UDim2.new(1, -10, 0, 18),
			v11t("노점 등록·구매는 웹/서버 명령으로 이어집니다", "Listing and buying continue via server commands"), UI.dim, 11)
	elseif v11.tab == "chasu" then
		local chasu = d.chasu or {}
		for _, def in ipairs(d.docChasu or {}) do
			index = index + 1
			local row = buildRow(index, 30)
			label(row, "C", UDim2.new(0, 10, 0, 6), UDim2.new(1, -10, 0, 20),
				string.format("%d차 %s · %s +%d%%", def.n, tostring(def.col),
					v11t("공격", "ATK"), def.atkPct or 0), UI.text, 12)
		end
		for gearId, n in pairs(chasu) do
			index = index + 1
			local row = buildRow(index, 34)
			local item = V11.TIER_BY_ID[gearId]
			label(row, "Gear", UDim2.new(0, 10, 0, 8), UDim2.new(1, -110, 0, 20),
				string.format("%s · %d차", item and ((lang == "en") and item.en or item.ko) or gearId, n), UI.text, 12)
			button(row, "Up", UDim2.new(1, -96, 0, 2), UDim2.new(0, 86, 0, 30),
				v11t("강화", "Up"), UI.goldDark, function() v11fire("ChasuUp", gearId) end)
		end
	else
		for _, it in ipairs(d.dungeons or {}) do
			index = index + 1
			local row = buildRow(index, 44)
			label(row, "Name", UDim2.new(0, 10, 0, 4), UDim2.new(1, -120, 0, 22),
				string.format("%s %s", tostring(it.icon or "🌀"), ((lang == "en") and it.en or it.ko) or ""), UI.text, 14)
			local info = v11t("남은 입장 ", "Entries ") .. tostring(it.left) .. "/" .. tostring(it.tickets)
			if it.id == "boss" then
				info = it.ready and v11t("보스 리젠 완료", "Boss ready") or string.format("%s %ds", v11t("리젠까지", "Respawn"), it.leftSec or 0)
			elseif it.id == "rush" then
				info = info .. " · " .. v11t("최고 ", "Best ") .. v11num(it.best or 0)
			end
			label(row, "Info", UDim2.new(0, 10, 0, 25), UDim2.new(1, -120, 0, 16), info, UI.dim, 11)
			button(row, "Go", UDim2.new(1, -104, 0, 6), UDim2.new(0, 94, 0, 32),
				v11t("입장", "Enter"), UI.goldDark, function() v11fire("DungeonEnter", it.id) end)
		end
		index = index + 1
		local row = buildRow(index, 34)
		button(row, "Finish", UDim2.new(0, 6, 0, 2), UDim2.new(1, -12, 0, 30),
			"✅ " .. v11t("던전 정산 받기", "Claim dungeon rewards"), UI.goldDark, function() v11fire("DungeonFinish") end)
	end
	finishRows()
end

local function openV11Modal(tab)
	v11.tab = tab or v11.tab or "dungeon"
	modalMode = "v11"
	modal.Visible = true
	modalTitle.Text = "V11"
	modalSub.Text = v11t("불러오는 중…", "Loading…")
	v11fire("Info")
	if v11.data then renderV11Modal() end
end

addLeftButton("🌀 V11 " .. v11t("던전·문파", "Dungeons"), Color3.fromRGB(24, 62, 92), function()
	openV11Modal("dungeon")
end)

-- ---------------------------------------------------------------- 시작
task.delay(0.6, function()
	ACTION:FireServer("Info")
	ACTION:FireServer("Menu")
	showToast(T("hud.welcome"), "gold")
end)
