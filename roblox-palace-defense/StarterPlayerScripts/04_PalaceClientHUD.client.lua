--[[ ============================================================
  04_PalaceClientHUD  (LocalScript)
  붙여넣는 곳 : StarterPlayer → StarterPlayerScripts → LocalScript, 이름 "04_PalaceClientHUD"

  모바일(아이폰)과 PC 공용 HUD
    상단  : 어좌 HP 바 · 웨이브 번호/잔여 적 · [웨이브 시작] · 신분/금전/목재/석재/경험치 · [승급]
    좌측  : 5개 구역 워프(정문·대광장·연못 누각·정전 어좌·뒷산 성곽) + 조명(낮·노을·밤)
    우측  : [채집] [건설] [스킬] [상점]
    건설 터의 ProximityPrompt 를 눌러도 같은 건설 창이 열린다.
  서버와 주고받는 이름은 PalaceShared.REMOTES 의 것만 쓴다.
  ============================================================ ]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = require(ReplicatedStorage:WaitForChild("PalaceShared"))
local ACTION = ReplicatedStorage:WaitForChild(Shared.REMOTES.ACTION)
local SYNC = ReplicatedStorage:WaitForChild(Shared.REMOTES.SYNC)
local NOTICE = ReplicatedStorage:WaitForChild(Shared.REMOTES.NOTICE)
local IMPACT = ReplicatedStorage:WaitForChild(Shared.REMOTES.IMPACT)
local BANNER = ReplicatedStorage:WaitForChild(Shared.REMOTES.BANNER)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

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
local topLine = frame(top, "TopLine", UDim2.new(0, 0, 1, -2), UDim2.new(1, 0, 0, 2), UI.gold, 0.55)

-- 1행: 어좌 HP · 웨이브
label(top, "ThroneLabel", UDim2.new(0, 12, 0, 8), UDim2.new(0, 52, 0, 30), "어좌", UI.gold, 20)
local hpBack = frame(top, "HpBack", UDim2.new(0.055, 0, 0, 8), UDim2.new(0, 0, 0, 0), UI.bg2, 0.1)
hpBack.Size = UDim2.new(0.29, 0, 0, 30)
corner(hpBack, 6)
local hpFill = frame(hpBack, "Fill", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), UI.red, 0.05)
corner(hpFill, 6)
local hpText = label(hpBack, "HpText", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), "1000 / 1000", UI.text, 18)

local waveLabel = label(top, "WaveLabel", UDim2.new(0.355, 0, 0, 8), UDim2.new(0, 0, 0, 30), "웨이브 0 · 적 0", UI.text, 18)
waveLabel.Size = UDim2.new(0.19, 0, 0, 30)
local waveBtn = button(top, "WaveBtn", UDim2.new(0.555, 0, 0, 7), UDim2.new(0.17, 0, 0, 32), "웨이브 시작", UI.red, function()
	ACTION:FireServer("WaveStart")
end)
local rightInfo = label(top, "RightInfo", UDim2.new(0.735, 0, 0, 8), UDim2.new(0.255, -12, 0, 30), "처치 0 · 클리어 0", UI.dim, 16)

-- 2행: 신분 · 재화 · 경험치 · 승급
local rankChip = frame(top, "RankChip", UDim2.new(0, 12, 0, 50), UDim2.new(0, 0, 0, 36), UI.goldDark, 0.15)
rankChip.Size = UDim2.new(0.12, 0, 0, 36)
corner(rankChip, 18)
local rankText = label(rankChip, "RankText", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), "노비", UI.text, 20)

local moneyText = label(top, "Money", UDim2.new(0.128, 0, 0, 50), UDim2.new(0, 0, 0, 36), "150냥", UI.gold, 18)
moneyText.Size = UDim2.new(0.14, 0, 0, 36)
local woodText = label(top, "Wood", UDim2.new(0.272, 0, 0, 50), UDim2.new(0, 0, 0, 36), "목재 16", Color3.fromRGB(214, 178, 116), 18)
woodText.Size = UDim2.new(0.11, 0, 0, 36)
local stoneText = label(top, "Stone", UDim2.new(0.386, 0, 0, 50), UDim2.new(0, 0, 0, 36), "석재 10", Color3.fromRGB(190, 196, 204), 18)
stoneText.Size = UDim2.new(0.11, 0, 0, 36)

local expBack = frame(top, "ExpBack", UDim2.new(0.5, 0, 0, 50), UDim2.new(0, 0, 0, 36), UI.bg2, 0.1)
expBack.Size = UDim2.new(0.2, 0, 0, 36)
corner(expBack, 6)
local expFill = frame(expBack, "Fill", UDim2.new(0, 0, 0, 0), UDim2.new(0, 0, 1, 0), UI.blue, 0.1)
corner(expFill, 6)
local expText = label(expBack, "ExpText", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), "경험치 0 / 120", UI.text, 16)

local rankBtn = button(top, "RankBtn", UDim2.new(0.708, 0, 0, 50), UDim2.new(0.13, 0, 0, 36), "승급", UI.goldDark, function()
	ACTION:FireServer("RankUp")
end)

local nearText = label(top, "NearPad", UDim2.new(0.845, 0, 0, 50), UDim2.new(0.155, -12, 0, 36), "", UI.dim, 14)

-- ---------------------------------------------------------------- 좌측: 구역 워프 · 조명
local left = frame(root, "LeftBar", UDim2.new(0, 10, 0.30, 0), UDim2.new(0, 104, 0, 400), UI.bg, 1)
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

for _, zone in ipairs(Shared.ZONES) do
	addLeftButton(zone.name, UI.bg2, function() warpTo(zone.id) end)
end

local spacer = frame(left, "Spacer", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0, 8), UI.bg, 1)
orderIndex = orderIndex + 1
spacer.LayoutOrder = orderIndex

local lightNames = { { id = "day", name = "낮" }, { id = "sunset", name = "노을" }, { id = "night", name = "밤" } }
local lightButtons = {}
for _, l in ipairs(lightNames) do
	lightButtons[l.id] = addLeftButton(l.name, UI.bg2, function()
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

-- ---------------------------------------------------------------- 우측: 채집 · 건설 · 스킬 · 상점
local right = frame(root, "RightBar", UDim2.new(1, -96, 0.30, 0), UDim2.new(0, 86, 0, 300), UI.bg, 1)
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

local gatherBtn = addRightButton("채집", Color3.fromRGB(52, 84, 52), function()
	ACTION:FireServer("GatherNearest")
end)
local buildBtn = addRightButton("건설", Color3.fromRGB(96, 72, 40), function()
	openModal("build")
end)
local skillBtn = addRightButton("스킬", Color3.fromRGB(70, 50, 86), function()
	ACTION:FireServer("Skill")
end, 64)
local shopBtn = addRightButton("상점", Color3.fromRGB(84, 56, 46), function()
	openModal("shop")
end)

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
	toastText.Text = text
	toast.Visible = true
	toastUntil = softClock + 3.2
end

-- ---------------------------------------------------------------- 대형 금빛 배너 (승급 · 잭팟 · 균열 · 어명)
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
	bannerTitle.Text = title
	bannerSub.Text = sub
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
	showBanner(tostring(title or ""), tostring(sub or ""), tostring(style or "rank"))
end)

-- ---------------------------------------------------------------- 모달
local modal = frame(root, "Modal", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0), Color3.fromRGB(0, 0, 0), 0.45)
modal.Visible = false
modal.Active = true
local panel = frame(modal, "Panel", UDim2.new(0.5, 0, 0.5, 0), UDim2.new(0.9, 0, 0.78, 0), UI.bg, 0.03)
corner(panel, 14)
local sizeLimit = Instance.new("UISizeConstraint")
sizeLimit.MaxSize = Vector2.new(560, 660)
sizeLimit.MinSize = Vector2.new(280, 320)
sizeLimit.Parent = panel

local modalTitle = label(panel, "Title", UDim2.new(0, 16, 0, 12), UDim2.new(1, -90, 0, 34), "건설", UI.gold, 24)
local modalSub = label(panel, "Sub", UDim2.new(0, 16, 0, 48), UDim2.new(1, -32, 0, 26), "", UI.dim, 16)
local closeBtn = button(panel, "Close", UDim2.new(1, -76, 0, 12), UDim2.new(0, 60, 0, 32), "닫기", UI.bg2, function()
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

local menuData = { build = {}, shop = {}, nearPad = 0, nearPadZone = "" }
local modalMode = "build"
local padInfo = nil

local function clearRows()
	for _, c in ipairs(rows:GetChildren()) do
		if c.Name == "Row" then c:Destroy() end
	end
end

local function finishRows(rowCount, rowHeight)
	rows.Size = UDim2.new(1, 0, 0, rowCount * (rowHeight + 8) + 8)
	scroll.CanvasSize = UDim2.new(0, 0, 0, rowCount * (rowHeight + 8) + 16)
end

local function buildRow(index, height)
	local row = frame(rows, "Row", UDim2.new(0, 0, 0, 0), UDim2.new(1, -6, 0, height), UI.bg2, 0.15)
	row.LayoutOrder = index
	corner(row, 10)
	return row
end

local function sendBuild(padId, btype)
	ACTION:FireServer("Build", padId, btype)
end

local function openBuildRows()
	clearRows()
	local target = menuData.nearPad or 0
	if padInfo and padInfo.padId then target = padInfo.padId end
	local zoneName = (padInfo and padInfo.zoneName) or menuData.nearPadZone or ""
	modalSub.Text = (target ~= 0) and ("건설 위치 · " .. tostring(zoneName) .. " " .. tostring(target) .. "번 터") or "가까운 빈 건설 터가 없습니다 — 터 가까이로 이동하세요"
	local i = 0
	for _, item in ipairs(menuData.build) do
		i = i + 1
		local row = buildRow(i, 76)
		label(row, "Name", UDim2.new(0, 12, 0, 6), UDim2.new(0, 132, 0, 26), item.name, UI.gold, 22)
		label(row, "Cost", UDim2.new(0, 12, 0, 32), UDim2.new(1, -120, 0, 24), item.costText, UI.dim, 16)
		label(row, "Desc", UDim2.new(0, 12, 0, 54), UDim2.new(1, -120, 0, 18), item.desc, UI.dim, 13)
		button(row, "Do", UDim2.new(1, -102, 0, 21), UDim2.new(0, 90, 0, 34), "건설", UI.goldDark, function()
			if target == 0 then
				showToast("가까운 빈 건설 터로 먼저 이동하세요", "warn")
				return
			end
			sendBuild(target, item.key)
		end)
	end
	finishRows(#menuData.build, 76)
end

local function openPadRows()
	clearRows()
	if not padInfo then return end
	modalTitle.Text = "건설 터 " .. tostring(padInfo.padId)
	if padInfo.empty then
		modalSub.Text = padInfo.zoneName .. " · 빈 터 — 지을 건물을 고르세요"
		local i = 0
		for _, item in ipairs(menuData.build) do
			i = i + 1
			local row = buildRow(i, 76)
			label(row, "Name", UDim2.new(0, 12, 0, 6), UDim2.new(0, 132, 0, 26), item.name, UI.gold, 22)
			label(row, "Cost", UDim2.new(0, 12, 0, 32), UDim2.new(1, -120, 0, 24), item.costText, UI.dim, 16)
			label(row, "Desc", UDim2.new(0, 12, 0, 54), UDim2.new(1, -120, 0, 18), item.desc, UI.dim, 13)
			button(row, "Do", UDim2.new(1, -102, 0, 21), UDim2.new(0, 90, 0, 34), "건설", UI.goldDark, function()
				sendBuild(padInfo.padId, item.key)
			end)
		end
		finishRows(#menuData.build, 76)
	else
		modalSub.Text = padInfo.buildingName .. " Lv." .. tostring(padInfo.lv) .. " · " .. padInfo.zoneName
		local row = buildRow(1, 96)
		label(row, "Name", UDim2.new(0, 12, 0, 8), UDim2.new(1, -120, 0, 26), padInfo.buildingName .. " Lv." .. tostring(padInfo.lv), UI.gold, 22)
		label(row, "Cost", UDim2.new(0, 12, 0, 38), UDim2.new(1, -120, 0, 22), "업그레이드 " .. (padInfo.upgradeText or "최고 레벨"), UI.dim, 15)
		label(row, "Refund", UDim2.new(0, 12, 0, 62), UDim2.new(1, -120, 0, 22), "철거 환급 " .. (padInfo.refundText or ""), UI.dim, 15)
		if padInfo.lv < 3 then
			button(row, "Up", UDim2.new(1, -102, 0, 12), UDim2.new(0, 90, 0, 34), "업그레이드", UI.goldDark, function()
				ACTION:FireServer("Upgrade", padInfo.padId)
			end)
		end
		button(row, "Demolish", UDim2.new(1, -102, 0, 54), UDim2.new(0, 90, 0, 32), "철거", Color3.fromRGB(110, 52, 46), function()
			ACTION:FireServer("Demolish", padInfo.padId)
		end)
		finishRows(1, 96)
	end
end

local function openShopRows()
	clearRows()
	modalTitle.Text = "상점 (모의 결제)"
	modalSub.Text = "지금은 테스트용입니다 · DevProduct ID 자리 0"
	local i = 0
	for _, item in ipairs(menuData.shop) do
		i = i + 1
		local row = buildRow(i, 72)
		label(row, "Name", UDim2.new(0, 12, 0, 6), UDim2.new(1, -120, 0, 26), item.name, UI.gold, 20)
		label(row, "Desc", UDim2.new(0, 12, 0, 36), UDim2.new(1, -120, 0, 22), item.desc, UI.dim, 14)
		button(row, "Buy", UDim2.new(1, -102, 0, 19), UDim2.new(0, 90, 0, 34), "구매", UI.goldDark, function()
			ACTION:FireServer("Shop", item.id)
		end)
	end
	finishRows(#menuData.shop, 72)
end

function openModal(mode)
	modalMode = mode
	padInfo = nil
	modal.Visible = true
	modalTitle.Text = (mode == "shop") and "상점" or "건설"
	ACTION:FireServer("Menu")
	if mode == "shop" then
		openShopRows()
	else
		openBuildRows()
	end
end

function closeModal()
	modal.Visible = false
	padInfo = nil
end

function openPadModal(info)
	padInfo = info
	modalMode = "pad"
	modal.Visible = true
	modalTitle.Text = "건설 터 " .. tostring(info.padId)
	ACTION:FireServer("Menu")
	if #menuData.build == 0 then
		modalSub.Text = "불러오는 중…"
	else
		openPadRows()
	end
end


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
	hpText.Text = fmt(hp) .. " / " .. fmt(maxHp)

	local waveText = "웨이브 " .. fmt(s.wave) .. " · 적 " .. fmt(s.enemies)
	if s.waveOn then
		waveText = waveText .. " (진행 중)"
	elseif not s.maxRank and (tonumber(s.wave) or 0) > 0 then
		waveText = waveText .. " · " .. fmt(s.countdown) .. "초"
	end
	waveLabel.Text = waveText
	waveBtn.Text = s.waveOn and "진행 중" or "웨이브 시작"
	waveBtn.BackgroundColor3 = s.waveOn and Color3.fromRGB(70, 60, 56) or UI.red
	rightInfo.Text = "처치 " .. fmt(s.kills) .. " · 클리어 " .. fmt(s.cleared) .. " · 건물 " .. fmt(s.buildings)

	rankText.Text = tostring(s.rankName or "노비")
	moneyText.Text = fmt(s.money) .. "냥"
	woodText.Text = "목재 " .. fmt(s.wood)
	stoneText.Text = "석재 " .. fmt(s.stone)

	local needExp = tonumber(s.nextExp) or 0
	local curExp = tonumber(s.exp) or 0
	local prevNeed = 0
	local nextRankIndex = (tonumber(s.rank) or 0) + 2
	local prevRank = Shared.RANKS[(tonumber(s.rank) or 0) + 1]
	if prevRank then prevNeed = prevRank.exp end
	local span = math.max(needExp - prevNeed, 1)
	local got = math.clamp((curExp - prevNeed) / span, 0, 1)
	expFill.Size = UDim2.new(got, 0, 1, 0)
	if s.maxRank then
		expText.Text = "경험치 " .. fmt(curExp) .. " · 최고 신분"
	else
		expText.Text = "경험치 " .. fmt(curExp) .. " / " .. fmt(needExp)
	end

	rankBtn.Text = s.canRank and "승급 가능" or "승급"
	rankBtn.BackgroundColor3 = s.canRank and Color3.fromRGB(168, 128, 44) or UI.goldDark

	skillCdShown = tonumber(s.skillCd) or 0
	if skillCdShown > 0 then
		skillBtn.Text = tostring(s.skillName or "스킬") .. "\n" .. fmt(skillCdShown) .. "초"
	else
		skillBtn.Text = tostring(s.skillName or "스킬") .. "\n사용 가능"
	end
	skillBtn.BackgroundColor3 = (skillCdShown > 0) and Color3.fromRGB(58, 48, 66) or Color3.fromRGB(104, 74, 132)

	if (tonumber(s.nearPad) or 0) > 0 then
		nearText.Text = "빈 터 · " .. tostring(s.nearPadZone or "") .. " " .. fmt(s.nearPad)
	else
		nearText.Text = ""
	end
end

SYNC.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then return end
	if payload.kind == "menu" then
		menuData.build = payload.build or {}
		menuData.shop = payload.shop or {}
		menuData.nearPad = payload.nearPad or 0
		menuData.nearPadZone = payload.nearPadZone or ""
		if modal.Visible then
			if modalMode == "shop" then
				openShopRows()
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
	end
	applyState(payload)
end)

NOTICE.OnClientEvent:Connect(function(text, kind)
	if type(text) == "string" then
		showToast(text, kind)
	end
end)

-- 서버가 보낸 판 정보로 건설/철거 창을 갱신한 뒤 결과를 알린다
local function refreshPadIfOpen()
	if modal.Visible and modalMode == "pad" then
		ACTION:FireServer("Menu")
	end
end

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
		if skillCdShown <= 0 then
			skillBtn.Text = tostring(state.skillName or "스킬") .. "\n사용 가능"
			skillBtn.BackgroundColor3 = Color3.fromRGB(104, 74, 132)
		else
			skillBtn.Text = tostring(state.skillName or "스킬") .. "\n" .. math.ceil(skillCdShown) .. "초"
		end
	end
end)

-- ---------------------------------------------------------------- 시작
task.delay(0.6, function()
	ACTION:FireServer("Info")
	ACTION:FireServer("Menu")
	showToast("노비에서 왕까지 — 궁궐을 지키세요. 왼쪽 버튼으로 구역 이동, 오른쪽 [건설]로 시작!", "gold")
end)
