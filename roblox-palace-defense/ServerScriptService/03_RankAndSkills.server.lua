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
		Core.hooks.burst(pos.X, pos.Y + 2, pos.Z, GOLD, 40, 12)
		Core.hooks.pulse(Vector3.new(pos.X, pos.Y + 0.4, pos.Z), 26, GOLD, 0.6)
	end
	-- V3: 화면 중앙 대형 금빛 배너 + 팡파르
	Core.hooks.banner(player.Name .. " · " .. nextRank.name .. " 승급!",
		nextRank.skill.name .. " 해금", "rank")
	Core.notify(player, nextRank.name .. " 승급! 전용 스킬 [" .. nextRank.skill.name .. "] 사용 가능", "gold")
	if pd.rank >= Shared.MAX_RANK - 1 then
		-- 왕 등극: 서버 전체 공지 + 금빛 배너
		Core.broadcast("👑 " .. player.Name .. " 님이 왕좌에 올랐습니다! 궁궐이 새 주인을 맞이합니다", "gold")
		Core.hooks.banner("👑 왕 등극!", player.Name .. " 님이 정전 어좌의 주인이 되었습니다", "jackpot")
		if pos then Core.hooks.royalDragon(pos, 0, GOLD) end
	end
	Core.syncPlayer(player)
	return true
end
Core.hooks.rankUp = rankUp

-- ---------------------------------------------------------------- 스킬
local function castArrowRain(pos, heading, sk, player)
	local candidates = {}
	local side = Vector3.new(heading.Z, 0, -heading.X)
	for _, e in ipairs(Core.enemies) do
		if not e.dead then
			local delta = Vector3.new(e.x - pos.X, 0, e.z - pos.Z)
			if delta.Magnitude <= sk.range and delta:Dot(heading) >= -4 then
				table.insert(candidates, { enemy = e, distance = delta.Magnitude })
			end
		end
	end
	table.sort(candidates, function(a, b) return a.distance < b.distance end)
	local color = Color3.fromRGB(255, 145, 52)
	local ground = pos.Y - 2.7
	for i = 1, sk.shots do
		local entry = candidates[i]
		local target = entry and entry.enemy or nil
		local aim = target and Vector3.new(target.x, target.y + 3.5, target.z)
			or (Vector3.new(pos.X, ground, pos.Z) + heading * (14 + ((i - 1) % 5) * 6) + side * ((math.floor((i - 1) / 5) - 1) * 9))
		local origin = aim + Vector3.new(0, 35 + i % 4 * 3, 0) - heading * 12
		Core.hooks.fireProjectile(origin.X, origin.Y, origin.Z, target, sk.dmg, sk.aoe, color, player,
			"rain", not target and aim or nil, (i - 1) * 0.048)
	end
end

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
	if not pos and sk.id ~= "gather" then return false end
	local char = player.Character
	local root = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso"))
	local view = root and root.CFrame.LookVector or Vector3.new(0, 0, -1)
	local flat = Vector3.new(view.X, 0, view.Z)
	local heading = flat.Magnitude > 0.01 and flat.Unit or Vector3.new(0, 0, -1)
	local yaw = math.atan2(heading.X, heading.Z)
	local x = pos and pos.X or 0
	local y = pos and pos.Y or 0
	local z = pos and pos.Z or 0

	if sk.id == "gather" then
		pd.gatherBuff = sk.dur
		Core.notify(player, "억척 채집! " .. sk.dur .. "초간 획득 2배", "gold")
		Core.hooks.burst(x, y + 1.5, z, Color3.fromRGB(158, 240, 138), 22, 8)
	elseif sk.id == "jackpot" then
		local got = Core.addMoney(pd, 120 + pd.built * 45)
		local healed = Core.hooks.healAllies(x, z, sk.radius, sk.heal)
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + sk.heal) end
		Core.hooks.pulse(pos - Vector3.new(0, 2.35, 0), sk.radius, Color3.fromRGB(109, 255, 161), 0.72)
		Core.notify(player, "시전 대박! +" .. math.floor(got) .. "냥 · 아군 " .. healed .. "기 회복", "gold")
	elseif sk.id == "slash" then
		local blue = Color3.fromRGB(75, 171, 255)
		for i = 0, 2 do
			Core.hooks.crescent(pos + Vector3.new(0, i * 0.7 - 0.8, 0), yaw + i * 2 * math.pi / 3,
				sk.radius * (0.58 + i * 0.16), blue, i * 0.12, "BlueCrescent")
		end
		local n = Core.hooks.damageEnemiesInRadius(x, z, sk.radius, sk.dmg, player)
		Core.notify(player, "일섬 검기! " .. n .. "기 베기", "gold")
		Core.hooks.burst(x, y + 1.2, z, blue, 22, 13)
	elseif sk.id == "volley" then
		castArrowRain(pos, heading, sk, player)
		Core.notify(player, "화차 일제사격! " .. sk.shots .. "발", "gold")
		Core.hooks.burst(x, y + 3, z, Color3.fromRGB(255, 138, 42), 22, 9)
	elseif sk.id == "royal" then
		local summoned = 0
		for i = 1, sk.count do
			local a = (i - 1) * math.pi * 2 / sk.count
			if Core.hooks.spawnUnit("geumwi", x + math.cos(a) * 6, z + math.sin(a) * 6, { x = x, z = z }, player) then
				summoned += 1
			end
		end
		pd.atkBuff = sk.buff
		local displaced = Core.hooks.knockEnemies(x, z, sk.radius, sk.knock, yaw)
		Core.hooks.royalDragon(pos, yaw, GOLD)
		Core.hooks.pulse(pos - Vector3.new(0, 2.35, 0), sk.radius, GOLD, 0.8, 0.65)
		Core.notify(player, "어명! 적 " .. displaced .. "기 밀치기 · 금위군 " .. summoned .. "기 · 공격력 +60%", "gold")
	end

	pd.skillCd = sk.cd * Core.boonMul(pd, "skill")   -- V11.1 천둥 부적(재사용 대기 -8%/중첩)
	Core.syncPlayer(player)
	return true
end
Core.hooks.useSkill = useSkill

print("[PalaceDefense] 03_RankAndSkills 시작 — 신분 5단계 · 스킬 5종")
