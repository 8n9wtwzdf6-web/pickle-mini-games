--[[ ============================================================
  03_RankAndSkills  (Script)
  붙여넣는 곳 : ServerScriptService → Script, 이름 "03_RankAndSkills"

  신분상승 5단계와 신분별 액티브 스킬
    노비 → 양민 → 무관 → 대신 → 왕   (금전+경험치 충족 시 승급)
    · 승급하면 캐릭터 모자·옷 색·신분 표찰이 즉시 바뀐다
    · 스킬: 억척 채집 / 시전 대박 / 일섬 검기 / 화차 일제사격 / 어명·금위군
  02_EconomyAndDefense 가 Core.hooks.rankUp · useSkill 로 부른다.
  ============================================================ ]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Shared = require(ReplicatedStorage:WaitForChild("PalaceShared"))
local Core = require(script.Parent:WaitForChild("PalaceCore"))

local GOLD = Color3.fromRGB(255, 224, 138)

-- ---------------------------------------------------------------- 모자 만들기
local function weldTo(part, host)
	local w = Instance.new("WeldConstraint")
	w.Name = "RankWeld"
	w.Part0 = host
	w.Part1 = part
	w.Parent = part
end

local function makeHat(decor, head, rank)
	local baseY = head.Size.Y * 0.5
	local function hatPart(name, sx, sy, sz, dy, dz, color, shape, trans)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = Vector3.new(sx, sy, sz)
		p.CFrame = head.CFrame * CFrame.new(0, baseY + dy, dz or 0)
		p.Color = color
		p.Material = (shape == Enum.PartType.Ball) and Enum.Material.Neon or Enum.Material.SmoothPlastic
		p.CanCollide = false
		p.Massless = true
		p.Transparency = trans or 0
		if shape then p.Shape = shape end
		p.Parent = decor
		weldTo(p, head)
		return p
	end

	local hat = rank.hat
	if hat == "sangtu" then
		hatPart("RankHat", 3.4, 0.5, 3.4, 0.2, 0, Color3.fromRGB(120, 98, 66))
		hatPart("RankHat", 1.6, 0.9, 1.6, 0.7, 0, Color3.fromRGB(92, 74, 50))
	elseif hat == "gat" then
		hatPart("RankHat", 4.0, 0.25, 4.0, 0.15, 0, Color3.fromRGB(34, 30, 26))
		hatPart("RankHat", 2.0, 1.0, 2.0, 0.7, 0, Color3.fromRGB(44, 40, 34))
	elseif hat == "jeonrip" then
		hatPart("RankHat", 3.4, 0.35, 3.4, 0.15, 0, Color3.fromRGB(78, 84, 92))
		hatPart("RankHat", 2.2, 1.1, 2.2, 0.8, 0, Color3.fromRGB(96, 102, 108))
		hatPart("RankHat", 0.5, 1.2, 0.5, 1.8, 0, Color3.fromRGB(190, 54, 44))
	elseif hat == "samo" then
		hatPart("RankHat", 2.2, 1.2, 2.0, 0.8, 0, Color3.fromRGB(28, 26, 30))
		hatPart("RankHat", 4.2, 0.35, 0.6, 0.55, -0.8, Color3.fromRGB(28, 26, 30))
	elseif hat == "wang" then
		hatPart("RankHat", 2.6, 1.0, 2.4, 0.7, 0, Color3.fromRGB(24, 22, 26))
		hatPart("RankHat", 3.4, 0.35, 1.0, 1.15, -0.6, GOLD)
		hatPart("RankHat", 0.4, 0.9, 1.2, 0.9, -1.3, Color3.fromRGB(24, 22, 26))
		hatPart("RankHat", 0.4, 0.9, 1.2, 0.9, 1.3, Color3.fromRGB(24, 22, 26))
	end
end

-- ---------------------------------------------------------------- 외형 갱신
local function bodyPart(char, names)
	for _, n in ipairs(names) do
		local p = char:FindFirstChild(n)
		if p then return p end
	end
	return nil
end

local function refreshLook(player)
	if not player then return end
	local pd = Core.getData(player)
	if not pd then return end
	local char = player.Character
	if not char then return end
	local rank = Shared.RANKS[pd.rank + 1]
	if not rank then return end

	local old = char:FindFirstChild("RankDecor")
	if old then old:Destroy() end

	local decor = Instance.new("Folder")
	decor.Name = "RankDecor"
	decor.Parent = char

	local head = bodyPart(char, { "Head" })
	local torso = bodyPart(char, { "Torso", "UpperTorso" })
	local arms = {
		bodyPart(char, { "Left Arm", "LeftUpperArm" }),
		bodyPart(char, { "Right Arm", "RightUpperArm" }),
	}
	local legs = {
		bodyPart(char, { "Left Leg", "LeftUpperLeg" }),
		bodyPart(char, { "Right Leg", "RightUpperLeg" }),
	}

	-- 옷 색 (클래식 아바타에서 바로 보인다)
	if torso then
		torso.Color = rank.robe
	end
	for _, a in ipairs(arms) do
		if a then a.Color = rank.robe end
	end
	for _, l in ipairs(legs) do
		if l then l.Color = rank.robe end
	end

	if head then
		makeHat(decor, head, rank)

		-- 신분 표찰
		local bg = Instance.new("BillboardGui")
		bg.Name = "RankTag"
		bg.Size = UDim2.new(0, 110, 0, 26)
		bg.StudsOffset = Vector3.new(0, 4.2, 0)
		bg.AlwaysOnTop = true
		local tl = Instance.new("TextLabel")
		tl.Size = UDim2.new(1, 0, 1, 0)
		tl.BackgroundTransparency = 1
		tl.Text = rank.name
		tl.TextScaled = true
		tl.Font = Enum.Font.GothamBold
		tl.TextColor3 = GOLD
		tl.TextStrokeTransparency = 0.3
		tl.Parent = bg
		bg.Adornee = head
		bg.Parent = decor
	end

	-- 허리 띠 (옷 위에 항상 보이는 신분 색)
	if torso then
		local sash = Instance.new("Part")
		sash.Name = "RankSash"
		sash.Size = Vector3.new(torso.Size.X * 1.04, 0.55, torso.Size.Z * 1.04)
		sash.CFrame = torso.CFrame
		sash.Color = rank.trim
		sash.Material = Enum.Material.Fabric
		sash.CanCollide = false
		sash.Massless = true
		sash.Parent = decor
		weldTo(sash, torso)
	end
end
Core.hooks.refreshLook = refreshLook

for _, player in ipairs(Players:GetPlayers()) do
	player.CharacterAdded:Connect(function()
		task.delay(0.5, function() refreshLook(player) end)
	end)
	if player.Character then refreshLook(player) end
end
Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function()
		task.delay(0.5, function() refreshLook(player) end)
	end)
	if player.Character then refreshLook(player) end
end)

-- ---------------------------------------------------------------- 승급
local function rankUp(player)
	local pd = Core.getData(player)
	if not pd then return false end
	if pd.rank >= Shared.MAX_RANK - 1 then
		Core.notify(player, "이미 왕입니다 — 더 오를 신분이 없습니다", "warn")
		return false
	end
	local nextRank = Shared.RANKS[pd.rank + 2]
	if pd.money < nextRank.money or pd.exp < nextRank.exp then
		Core.notify(player, "승급 조건 부족 — 금전 " .. nextRank.money .. "냥 · 경험치 " .. nextRank.exp .. " 필요", "warn")
		return false
	end
	pd.money = pd.money - nextRank.money
	pd.rank = pd.rank + 1
	pd.skillCd = 0
	refreshLook(player)
	local pos = Core.charPosition(player)
	if pos then
		Core.hooks.burst(pos.X, pos.Y + 2, pos.Z, GOLD, 26, 10)
	end
	Core.notify(player, nextRank.name .. " 승급! 전용 스킬 [" .. nextRank.skill.name .. "] 사용 가능", "gold")
	Core.syncPlayer(player)
	return true
end
Core.hooks.rankUp = rankUp

-- ---------------------------------------------------------------- 스킬
local function useSkill(player)
	local pd = Core.getData(player)
	if not pd then return false end
	local rank = Shared.RANKS[pd.rank + 1]
	if not rank then return false end
	local sk = rank.skill
	if pd.skillCd > 0 then
		Core.notify(player, sk.name .. " 재사용 대기 " .. math.ceil(pd.skillCd) .. "초", "warn")
		return false
	end
	local pos = Core.charPosition(player)
	local x = pos and pos.X or 0
	local y = pos and pos.Y or 0
	local z = pos and pos.Z or 0

	if sk.id == "gather" then
		pd.gatherBuff = sk.dur
		Core.notify(player, "억척 채집! " .. sk.dur .. "초간 획득 2배", "gold")
		Core.hooks.burst(x, y + 1.5, z, Color3.fromRGB(158, 240, 138), 22, 8)
	elseif sk.id == "jackpot" then
		local bonus = 120 + pd.built * 45
		local got = Core.addMoney(pd, bonus)
		Core.notify(player, "시전 대박! +" .. math.floor(got) .. "냥", "gold")
		Core.hooks.burst(x, y + 2, z, Color3.fromRGB(255, 210, 74), 30, 10)
	elseif sk.id == "slash" then
		local n = Core.hooks.damageEnemiesInRadius(x, z, sk.radius, sk.dmg, player)
		Core.notify(player, "일섬 검기! " .. n .. "기 베기", "gold")
		Core.hooks.burst(x, y + 1.2, z, Color3.fromRGB(255, 233, 176), 26, 14)
	elseif sk.id == "volley" then
		local fired = 0
		for _, e in ipairs(Core.enemies) do
			if not e.dead and fired < sk.shots then
				Core.hooks.fireProjectile(x, y + 4, z, e, sk.dmg, sk.aoe, Color3.fromRGB(255, 138, 42), player)
				fired = fired + 1
			end
		end
		if fired == 0 then
			Core.hooks.fireProjectile(x, y + 4, z, nil, sk.dmg, sk.aoe, Color3.fromRGB(255, 138, 42), player)
		end
		Core.notify(player, "화차 일제사격! " .. math.max(fired, 1) .. "발", "gold")
		Core.hooks.burst(x, y + 3, z, Color3.fromRGB(255, 138, 42), 22, 9)
	elseif sk.id == "royal" then
		for i = 1, sk.count do
			local a = (i - 1) * math.pi * 2 / sk.count
			Core.hooks.spawnUnit("geumwi", x + math.cos(a) * 6, z + math.sin(a) * 6, { x = x, z = z }, player)
		end
		pd.atkBuff = sk.buff
		Core.notify(player, "어명! 금위군 " .. sk.count .. "기 출동 · " .. sk.buff .. "초 공격력 +60%", "gold")
		Core.hooks.burst(x, y + 2, z, GOLD, 30, 11)
	end

	pd.skillCd = sk.cd
	Core.syncPlayer(player)
	return true
end
Core.hooks.useSkill = useSkill

print("[PalaceDefense] 03_RankAndSkills 시작 — 신분 5단계 · 스킬 5종")
