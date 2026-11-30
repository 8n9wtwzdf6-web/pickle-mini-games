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
local UI = {
	bg = Color3.fromRGB(26, 22, 20),
	bg2 = Color3.fromRGB(40, 34, 30),
	line = Color3.fromRGB(96, 78, 52),
	gold = Color3.fromRGB(232, 186, 92),
	goldDark = Color3.fromRGB(140, 104, 46),
	text = Color3.fromRGB(242, 236, 224),
	dim = Color3.fromRGB(176, 166, 150),
	red = Color3.fromRGB(198, 70, 58),
	green = Color3.fromRGB(104, 176, 96),
	blue = Color3.fromRGB(86, 142, 198),
	jade = Color3.fromRGB(122, 214, 184),
	purple = Color3.fromRGB(168, 120, 226),
	gray = Color3.fromRGB(154, 148, 138),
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
	corner(b, 8)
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
local top = frame(root, "TopBar", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0, 96), UI.bg, 0.18)
corner(top, 0)
frame(top, "TopLine", UDim2.new(0, 0, 1, -2), UDim2.new(1, 0, 0, 2), UI.gold, 0.55)

-- 1행: 어좌 HP · 웨이브
local throneLabel = label(top, "ThroneLabel", UDim2.new(0, 12, 0, 8), UDim2.new(0, 52, 0, 30), T("hud.throne"), UI.gold, 20)
local hpBack = frame(top, "HpBack", UDim2.new(0.055, 0, 0, 8), UDim2.new(0.29, 0, 0, 30), UI.bg2, 0.1)
corner(hpBack, 6)
local hpFill = frame(hpBack, "Fill", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), UI.red, 0.05)
corner(hpFill, 6)
label(hpBack, "HpText", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), "1000 / 1000", UI.text, 18)

local waveLabel = label(top, "WaveLabel", UDim2.new(0.355, 0, 0, 8), UDim2.new(0.19, 0, 0, 30), "", UI.text, 18)
local waveBtn = button(top, "WaveBtn", UDim2.new(0.555, 0, 0, 7), UDim2.new(0.17, 0, 0, 32), T("hud.start"), UI.red, function()
	ACTION:FireServer("WaveStart")
end)
local rightInfo = label(top, "RightInfo", UDim2.new(0.735, 0, 0, 8), UDim2.new(0.255, -12, 0, 30), "", UI.dim, 16)

-- 2행: 신분 · 금전 · 옥패 · 목재 · 석재 · 경험치 · 승급
local rankChip = frame(top, "RankChip", UDim2.new(0, 12, 0, 50), UDim2.new(0.12, 0, 0, 36), UI.goldDark, 0.15)
corner(rankChip, 18)
local rankText = label(rankChip, "RankText", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), "", UI.text, 20)

local moneyText = label(top, "Money", UDim2.new(0.128, 0, 0, 50), UDim2.new(0.115, 0, 0, 36), "", UI.gold, 18)
local jadeText = label(top, "Jade", UDim2.new(0.245, 0, 0, 50), UDim2.new(0.078, 0, 0, 36), "", UI.jade, 17)
local woodText = label(top, "Wood", UDim2.new(0.325, 0, 0, 50), UDim2.new(0.082, 0, 0, 36), "", Color3.fromRGB(214, 178, 116), 17)
local stoneText = label(top, "Stone", UDim2.new(0.409, 0, 0, 50), UDim2.new(0.082, 0, 0, 36), "", Color3.fromRGB(190, 196, 204), 17)

local expBack = frame(top, "ExpBack", UDim2.new(0.495, 0, 0, 50), UDim2.new(0.205, 0, 0, 36), UI.bg2, 0.1)
corner(expBack, 6)
local expFill = frame(expBack, "Fill", UDim2.new(0, 0, 0, 0), UDim2.new(0, 0, 1, 0), UI.blue, 0.1)
corner(expFill, 6)
local expText = label(expBack, "ExpText", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), "", UI.text, 16)

local rankBtn = button(top, "RankBtn", UDim2.new(0.705, 0, 0, 50), UDim2.new(0.13, 0, 0, 36), T("hud.promote"), UI.goldDark, function()
	ACTION:FireServer("RankUp")
end)

local nearText = label(top, "NearPad", UDim2.new(0.84, 0, 0, 50), UDim2.new(0.16, -12, 0, 36), "", UI.dim, 14)

-- ---------------------------------------------------------------- 좌측: 구역 워프 · 조명 · 언어
local left = frame(root, "LeftBar", UDim2.new(0, 10, 0.28, 0), UDim2.new(0, 104, 0, 452), UI.bg, 1)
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
	local b = button(left, "Left" .. orderIndex, UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0, 40), text, color, cb)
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

local lightDefs = { { id = "day", key = "hud.day" }, { id = "sunset", key = "hud.sunset" }, { id = "night", key = "hud.night" } }
local lightButtons = {}
for _, l in ipairs(lightDefs) do
	lightButtons[l.id] = addLeftButton(T(l.key), UI.bg2, function()
		local preset = l.id
		if preset == "day" then
			Lighting.ClockTime = 14.4
			Lighting.Brightness = 2.6
			Lighting.Ambient = Color3.fromRGB(72, 74, 84)
			Lighting.OutdoorAmbient = Color3.fromRGB(132, 138, 148)
		elseif preset == "sunset" then
			Lighting.ClockTime = 18.2
			Lighting.Brightness = 1.9
			Lighting.Ambient = Color3.fromRGB(88, 66, 58)
			Lighting.OutdoorAmbient = Color3.fromRGB(188, 132, 96)
		else
			Lighting.ClockTime = 22.0
			Lighting.Brightness = 1.0
			Lighting.Ambient = Color3.fromRGB(34, 38, 52)
			Lighting.OutdoorAmbient = Color3.fromRGB(62, 70, 92)
		end
		for id, b in pairs(lightButtons) do
			b.BackgroundColor3 = (id == preset) and UI.goldDark or UI.bg2
		end
	end)
end

local langBtn = addLeftButton(T("hud.langTo"), Color3.fromRGB(44, 62, 58), function() setLang(lang == "en" and "ko" or "en") end)

-- ---------------------------------------------------------------- 우측: 채집 · 건설 · 스킬 · 상점
local right = frame(root, "RightBar", UDim2.new(1, -96, 0.24, 0), UDim2.new(0, 86, 0, 420), UI.bg, 1)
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
end
updateSpeedButtons()

-- ---------------------------------------------------------------- 토스트
local toast = frame(root, "Toast", UDim2.new(0.5, -180, 0.80, 0), UDim2.new(0, 360, 0, 44), UI.bg, 0.1)
corner(toast, 10)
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

-- ---------------------------------------------------------------- 대형 금빛 배너
local banner = frame(root, "Banner", UDim2.new(0.5, -230, 0.34, 0), UDim2.new(0, 460, 0, 104), UI.bg2, 0.06)
corner(banner, 16)
banner.Visible = false
local bannerStroke = Instance.new("UIStroke")
bannerStroke.Color = UI.gold
bannerStroke.Thickness = 2
bannerStroke.Transparency = 0.1
bannerStroke.Parent = banner
local bannerTitle = label(banner, "Title", UDim2.new(0, 12, 0, 12), UDim2.new(1, -24, 0, 46), "", UI.gold, 34)
bannerTitle.Font = Enum.Font.GothamBlack
local bannerSub = label(banner, "Sub", UDim2.new(0, 12, 0, 58), UDim2.new(1, -24, 0, 34), "", UI.text, 18)
bannerSub.TextWrapped = true
local bannerUntil = 0

local function showBanner(title, sub, style)
	local accent = UI.gold
	if style == "rift" then accent = Color3.fromRGB(255, 120, 140)
	elseif style == "hook" then accent = Color3.fromRGB(255, 224, 160) end
	bannerStroke.Color = accent
	bannerTitle.TextColor3 = accent
	bannerTitle.Text = tostring(title or "")
	bannerSub.Text = tostring(sub or "")
	banner.Visible = true
	banner.Size = UDim2.new(0, 380, 0, 96)
	banner.Position = UDim2.new(0.5, -190, 0.34, 0)
	bannerUntil = softClock + 2.6
	TweenService:Create(banner, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = UDim2.new(0, 460, 0, 104),
		Position = UDim2.new(0.5, -230, 0.33, 0),
	}):Play()
end
BANNER.OnClientEvent:Connect(function(title, sub, style)
	showBanner(tr(tostring(title or "")), tr(tostring(sub or "")), tostring(style or "rank"))
end)

-- ---------------------------------------------------------------- 모달 틀
local modal = frame(root, "Modal", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), Color3.fromRGB(0, 0, 0), 0.45)
modal.Visible = false
modal.Active = true
local panel = frame(modal, "Panel", UDim2.new(0.5, 0, 0.5, 0), UDim2.new(0.9, 0, 0.78, 0), UI.bg, 0.03)
corner(panel, 14)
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

		-- 게임패스
		index = index + 1
		local head2 = buildRow(index, 24)
		head2.BackgroundTransparency = 1
		label(head2, "Head", UDim2.new(0, 4, 0, 0), UDim2.new(1, -8, 1, 0), T("shop.passes"), UI.gold, 16)
		for _, item in ipairs(shopData.passes or {}) do
			index = index + 1
			local row = buildRow(index, 74)
			label(row, "Icon", UDim2.new(0, 8, 0, 22), UDim2.new(0, 44, 0, 32), item.icon or "👑", UI.text, 26)
			label(row, "Name", UDim2.new(0, 58, 0, 6), UDim2.new(1, -170, 0, 26), nameOf(item), UI.gold, 20)
			label(row, "Desc", UDim2.new(0, 58, 0, 34), UDim2.new(1, -170, 0, 34), descOf(item), UI.dim, 14)
			if item.owned then
				local tag = button(row, "Owned", UDim2.new(1, -110, 0, 20), UDim2.new(0, 100, 0, 34), T("shop.owned"), Color3.fromRGB(46, 78, 60), nil)
				tag.TextColor3 = UI.jade
			else
				local btnText = item.sandbox and T("shop.test") or T("shop.buy")
				button(row, "Buy", UDim2.new(1, -110, 0, 20), UDim2.new(0, 100, 0, 34), btnText, UI.goldDark, function()
					MON:FireServer("BuyPass", item.key)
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
				renderLobbyModal()
			end)
		b.TextSize = 15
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
	local head = buildRow(index, 26)
	head.BackgroundTransparency = 1
	label(head, "DeckHead", UDim2.new(0, 6, 0, 0), UDim2.new(1, -12, 1, 0),
		T("lobby.deckSlots", #(prog.deck or {}), Shared.DECK_SLOTS), UI.gold, 16)
	for slot = 1, Shared.DECK_SLOTS do
		index = index + 1
		local id = (prog.deck or {})[slot]
		local c = id and cardById(id) or nil
		local row = buildRow(index, 54)
		label(row, "Icon", UDim2.new(0, 8, 0, 9), UDim2.new(0, 38, 0, 34), c and c.icon or "＋", c and UI.text or UI.dim, 22)
		label(row, "Name", UDim2.new(0, 50, 0, 7), UDim2.new(1, -160, 0, 22), c and cardName(c) or "-", c and UI.text or UI.dim, 16)
		if c then
			label(row, "Mul", UDim2.new(0, 50, 0, 29), UDim2.new(1, -160, 0, 18), T("deck.stat", c.mul), UI.jade, 12)
			button(row, "Off", UDim2.new(1, -110, 0, 11), UDim2.new(0, 100, 0, 30), T("deck.unequip"), UI.bg2, function()
				PROG:FireServer("Unequip", c.id)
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
			label(row, "Info", UDim2.new(0, 50, 0, 28), UDim2.new(1, -160, 0, 20),
				T("deck.stat", c.mul) .. " · " .. T("deck.owned", c.n), UI.dim, 12)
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

function renderLobbyModal()
	clearRows()
	modalTitle.Text = T("lobby.title")
	modalSub.Text = T("lobby.sub")
	local index = tabRow(1, {
		{ id = "stage", text = T("lobby.tabStage") },
		{ id = "deck", text = T("lobby.tabDeck") },
		{ id = "mission", text = T("lobby.tabMission") },
		{ id = "code", text = T("lobby.tabCode") },
	})
	if lobbyTab == "deck" then
		renderDeckTab(index)
	elseif lobbyTab == "mission" then
		renderMissionTab(index)
	elseif lobbyTab == "code" then
		renderCodeTab(index)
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
	renderLobbyModal()
	PROG:FireServer("Info")
end

PROG.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" or payload.kind ~= "progress" then return end
	prog = payload
	prog.loaded = true
	updateSpeedButtons()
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

-- ---------------------------------------------------------------- 시작
task.delay(0.6, function()
	ACTION:FireServer("Info")
	ACTION:FireServer("Menu")
	showToast(T("hud.welcome"), "gold")
end)
