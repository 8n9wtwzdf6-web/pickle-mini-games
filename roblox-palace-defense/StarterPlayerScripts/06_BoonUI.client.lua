--[[ ============================================================
  06_BoonUI  (LocalScript)
  붙여넣는 곳 : StarterPlayer → StarterPlayerScripts → LocalScript, 이름 "06_BoonUI"

  궁궐 디펜스 V11.1 — 웨이브 클리어 3택 부적(Boon) 카드 UI
    · 화면 아래 하단 HUD(스킬 버튼·체력 바)를 가리지 않는 바텀 시트
    · 카드 3장: 희귀도 색 테두리 · 아이콘 · 이름 · 효과 · 중첩 핍 · 선택 버튼
    · 남은 시간 바와 초 표시 (15초 · AI 자동사냥 1.2초)
    · 한국어/영어 — 카드 문구는 PalaceShared.BOON 의 ko/en 를 그대로 쓴다
  서버(06_BoonSystem)가 보내는 kind: boonOffer / boonState / boonClose
  클라이언트 → 서버: Pick(id) · State
  ============================================================ ]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local LocalizationService = game:GetService("LocalizationService")
local RunService = game:GetService("RunService")

local Shared = require(ReplicatedStorage:WaitForChild("PalaceShared"))
local Boon = Shared.BOON
local REMOTE = ReplicatedStorage:WaitForChild(Shared.REMOTES.BOON)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local lang = Shared.langFromLocale(LocalizationService.RobloxLocaleId)
local function L(ko, en) return (lang == "en") and en or ko end

local RARITY_COLOR = {
	common = Color3.fromRGB(159, 180, 214),
	rare = Color3.fromRGB(90, 176, 255),
	epic = Color3.fromRGB(180, 131, 255),
	legendary = Color3.fromRGB(255, 208, 94),
}

-- ---------------------------------------------------------------- 위젯
local function corner(inst, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 10)
	c.Parent = inst
	return c
end

local function stroke(inst, color, thickness, transparency)
	local s = Instance.new("UIStroke")
	s.Color = color or Color3.fromRGB(120, 200, 255)
	s.Thickness = thickness or 1.4
	s.Transparency = transparency or 0.2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

local function gradient(inst, top, bottom)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, top or Color3.fromRGB(38, 34, 58)),
		ColorSequenceKeypoint.new(1, bottom or Color3.fromRGB(11, 11, 19)),
	})
	g.Parent = inst
	return g
end

local function text(parent, name, pos, size, txt, color, maxSize)
	local l = Instance.new("TextLabel")
	l.Name = name
	l.Position = pos
	l.Size = size
	l.BackgroundTransparency = 1
	l.Text = txt or ""
	l.TextColor3 = color or Color3.fromRGB(242, 246, 255)
	l.Font = Enum.Font.GothamBold
	l.TextScaled = true
	l.TextWrapped = true
	l.Parent = parent
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = maxSize or 18
	c.MinTextSize = 8
	c.Parent = l
	return l
end

-- ---------------------------------------------------------------- 화면
local gui = Instance.new("ScreenGui")
gui.Name = "PalaceBoon"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 40
gui.Parent = playerGui

local function newSheet()
	if gui:FindFirstChild("Sheet") then gui.Sheet:Destroy() end
	local sheet = Instance.new("Frame")
	sheet.Name = "Sheet"
	sheet.AnchorPoint = Vector2.new(0.5, 1)
	sheet.Position = UDim2.new(0.5, 0, 1, -160)      -- 하단 HUD(스킬 146px) 위
	sheet.Size = UDim2.new(1, -24, 0, 208)
	sheet.BackgroundColor3 = Color3.fromRGB(8, 11, 20)
	sheet.BackgroundTransparency = 0.08
	sheet.BorderSizePixel = 0
	sheet.Visible = false
	sheet.ZIndex = 5
	sheet.Parent = gui
	corner(sheet, 18)
	stroke(sheet, Color3.fromRGB(120, 200, 255), 1.2, 0.55)
	gradient(sheet, Color3.fromRGB(22, 20, 38), Color3.fromRGB(8, 9, 16))

	local head = Instance.new("Frame")
	head.Name = "Head"
	head.Position = UDim2.new(0, 10, 0, 6)
	head.Size = UDim2.new(1, -20, 0, 22)
	head.BackgroundTransparency = 1
	head.Parent = sheet

	local kick = text(head, "Kick", UDim2.new(0, 0, 0, 2), UDim2.new(0, 132, 0, 18), "", Color3.fromRGB(159, 230, 255), 13)
	kick.TextXAlignment = Enum.TextXAlignment.Left

	local title = text(head, "Title", UDim2.new(0, 136, 0, 2), UDim2.new(0, 190, 0, 18), "", Color3.fromRGB(255, 243, 214), 15)
	title.TextXAlignment = Enum.TextXAlignment.Left

	local timer = text(head, "Timer", UDim2.new(1, -150, 0, 1), UDim2.new(0, 150, 0, 20), "", Color3.fromRGB(255, 224, 160), 14)
	timer.TextXAlignment = Enum.TextXAlignment.Right

	local barBg = Instance.new("Frame")
	barBg.Name = "BarBg"
	barBg.AnchorPoint = Vector2.new(1, 0)
	barBg.Position = UDim2.new(1, -2, 1, 4)
	barBg.Size = UDim2.new(0, 150, 0, 4)
	barBg.BackgroundColor3 = Color3.fromRGB(8, 10, 18)
	barBg.BorderSizePixel = 0
	barBg.Parent = head
	corner(barBg, 99)

	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.Size = UDim2.fromScale(1, 1)
	bar.BackgroundColor3 = Color3.fromRGB(255, 190, 90)
	bar.BorderSizePixel = 0
	bar.Parent = barBg
	corner(bar, 99)

	local row = Instance.new("Frame")
	row.Name = "Row"
	row.Position = UDim2.new(0, 10, 0, 32)
	row.Size = UDim2.new(1, -20, 1, -40)
	row.BackgroundTransparency = 1
	row.Parent = sheet
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 8)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row

	return sheet
end

local sheet = newSheet()

local function makeCard(card, stack, index)
	local rar = RARITY_COLOR[card.rarity] or RARITY_COLOR.common
	local b = Instance.new("TextButton")
	b.Name = card.id
	b.LayoutOrder = index
	b.Size = UDim2.new(0.315, 0, 1, 0)
	b.BackgroundColor3 = Color3.fromRGB(16, 15, 26)
	b.BorderSizePixel = 0
	b.Text = ""
	b.AutoButtonColor = false
	b.Parent = sheet.Row
	corner(b, 14)
	stroke(b, rar, 2, 0.05)
	gradient(b, Color3.fromRGB(40, 34, 56), Color3.fromRGB(10, 10, 18))

	local badge = text(b, "Rarity", UDim2.new(0.5, -34, 0, 8), UDim2.new(0, 68, 0, 16),
		string.upper(Boon.rarityName(card.rarity, lang)), rar, 12)
	badge.TextXAlignment = Enum.TextXAlignment.Center

	text(b, "Icon", UDim2.new(0, 0, 0, 26), UDim2.new(1, 0, 0, 34), card.icon, Color3.fromRGB(255, 255, 255), 30)
	text(b, "Name", UDim2.new(0, 4, 0, 62), UDim2.new(1, -8, 0, 22), Boon.name(card.id, lang),
		Color3.fromRGB(255, 246, 226), 16)
	text(b, "Desc", UDim2.new(0, 6, 0, 86), UDim2.new(1, -12, 0, 44), Boon.desc(card.id, lang),
		Color3.fromRGB(185, 200, 226), 12)

	local pips = {}
	for i = 1, card.max do
		table.insert(pips, (i <= stack) and "●" or "○")
	end
	text(b, "Pips", UDim2.new(0, 0, 1, -46), UDim2.new(1, 0, 0, 14), table.concat(pips), rar, 12)

	local key = text(b, "Key", UDim2.new(0, 8, 1, -28), UDim2.new(1, -16, 0, 22),
		(stack > 0) and L("중첩 강화", "STACK UP") or L("선택", "SELECT"), Color3.fromRGB(27, 18, 6), 14)
	key.ZIndex = 2
	local keyBg = Instance.new("Frame")
	keyBg.Name = "KeyBg"
	keyBg.Position = UDim2.new(0, 8, 1, -28)
	keyBg.Size = UDim2.new(1, -16, 0, 22)
	keyBg.BackgroundColor3 = Color3.fromRGB(255, 214, 120)
	keyBg.BorderSizePixel = 0
	keyBg.ZIndex = 1
	keyBg.Parent = b
	corner(keyBg, 7)

	b.MouseButton1Click:Connect(function()
		if not sheet.Visible then return end
		REMOTE:FireServer("Pick", card.id)
	end)
	return b
end

-- ---------------------------------------------------------------- 그리기
local current = { ids = {}, wave = 0, left = 0, maxSecs = Boon.AUTO_SECONDS, auto = false }

local function renderOffer(payload)
	for _, child in ipairs(sheet.Row:GetChildren()) do
		if child:IsA("TextButton") then child:Destroy() end
	end
	local stacks = payload.stacks or {}
	local ids = payload.ids or {}
	for i, id in ipairs(ids) do
		local card = Boon.BY_ID[id]
		if card then makeCard(card, Boon.stack(stacks, id), i) end
	end
	current.ids = ids
	current.wave = payload.wave or 0
	current.left = payload.secs or Boon.AUTO_SECONDS
	current.maxSecs = payload.maxSecs or Boon.AUTO_SECONDS
	current.auto = payload.auto and true or false

	sheet.Head.Kick.Text = L("웨이브 " .. current.wave .. " 클리어", "WAVE " .. current.wave .. " CLEAR")
	sheet.Head.Title.Text = L("전령의 부적", "Herald's Boon")
	sheet.Head.Timer.Text = string.format("%d %s", math.ceil(current.left), L("초", "s"))
	sheet.Head.BarBg.Bar.Size = UDim2.fromScale(1, 1)
	sheet.Visible = true
	sheet.Position = UDim2.new(0.5, 0, 1, -100)
	TweenService:Create(sheet, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.5, 0, 1, -160) }):Play()
end

local function closeSheet()
	if not sheet.Visible then return end
	sheet.Visible = false
	current.ids = {}
end

REMOTE.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then return end
	if payload.kind == "boonOffer" then
		renderOffer(payload)
	elseif payload.kind == "boonClose" then
		closeSheet()
	elseif payload.kind == "boonState" then
		closeSheet()
	end
end)

-- 남은 시간 바 (서버가 15초를 세고, 화면은 부드럽게만 따라간다)
RunService.RenderStepped:Connect(function(dt)
	if not sheet.Visible then return end
	current.left = math.max(0, current.left - dt)
	local pct = (current.maxSecs > 0) and math.clamp(current.left / current.maxSecs, 0, 1) or 0
	sheet.Head.BarBg.Bar.Size = UDim2.fromScale(pct, 1)
	sheet.Head.Timer.Text = string.format("%d %s", math.ceil(current.left), L("초", "s"))
end)

REMOTE:FireServer("State")
print("[PalaceDefense] 06_BoonUI 시작 — 웨이브 클리어 3택 부적 카드 UI")
