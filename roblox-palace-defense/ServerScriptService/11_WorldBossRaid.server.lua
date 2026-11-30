--[[ ============================================================
  11_WorldBossRaid  (Script)
  붙여넣는 곳 : ServerScriptService → Script, 이름 "11_WorldBossRaid"  (10 뒤)

  V9 규모 확장 · 리텐션
    · 광장 로비 ↔ 전투 스테이지 — 인플레이스 전환 + SUBPLACE_ID 텔레포트 훅(발행 후 사용)
    · 광장 1위 황금 동상 — OrderedDataStore 순위표 + 3D 동상 리그 + 머리 위 BillboardGui
    · 월드 보스 레이드 — 매시 정각 · 서버 공용 보스 HP · 피해 순위 · 1~3위 신화 보물상자
    · 환생 · 100층 시련의 탑 · 주간 한정 소환 · 거래소 · 친구 초대 (Core V9 함수가 계산)
  저장은 05_Persistence 가 buildSave/applySave 로 함께 기록한다.
  Studio(오프라인)에서도 저장 실패만 삼키고 라이드는 그대로 돈다.
  ============================================================ ]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local DataStoreService = game:GetService("DataStoreService")
local TeleportService = game:GetService("TeleportService")

local Shared = require(ReplicatedStorage:WaitForChild("PalaceShared"))
local Core = require(script.Parent:WaitForChild("PalaceCore"))

local V9 = Core.getRemote(Shared.REMOTES.V9)
local IS_STUDIO = RunService:IsStudio()

-- ---------------------------------------------------------------- 저장소 (없어도 동작)
local SnapStore, PointStore, BossStore
do
	local ok1, s1 = pcall(function() return DataStoreService:GetDataStore("PalaceArenaSnap") end)
	if ok1 then SnapStore = s1 end
	local ok2, s2 = pcall(function() return DataStoreService:GetOrderedDataStore("PalaceArenaPoints") end)
	if ok2 then PointStore = s2 end
	local ok3, s3 = pcall(function() return DataStoreService:GetDataStore("PalaceWorldBoss") end)
	if ok3 then BossStore = s3 end
end

-- ---------------------------------------------------------------- 상태
Core.v9 = Core.v9 or {}
Core.v9.mode = Core.v9.mode or "battle"        -- "plaza" | "battle"
Core.v9.raid = Core.v9.raid or {
	phase = "idle", hp = 0, maxHp = 0, cycle = -1, t = 0,
	damage = {},       -- [player] = 숫자
	rankList = {},
	lastResult = nil,
	seed = 0,
}
Core.v9.statue = Core.v9.statue or { name = "-", power = 0, userId = 0, deck = {}, updatedAt = 0 }
Core.v9.statueBoard = Core.v9.statueBoard or {}

local function notify(player, text, kind)
	Core.notify(player, text, kind)
end

-- ---------------------------------------------------------------- 광장 모드 전환
-- 인플레이스 전환이 기본. 발행 후 Shared.PLAZA.SUBPLACE_ID 를 채우면 TeleportService 로 보낸다.
local function placeOf(pos)
	return CFrame.new(pos.x, pos.y + 2.6, pos.z)
end

local function setMode(player, mode)
	if mode ~= "plaza" and mode ~= "battle" then mode = "battle" end
	Core.v9.mode = mode
	local pd = Core.getData(player)
	if pd then pd.mode = mode end
	local char = player.Character
	if char then
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if hrp then
			local pos = (mode == "plaza") and Shared.PLAZA.spawn or Shared.PLAZA.battleSpawn
			hrp.CFrame = placeOf(pos)
		end
	end
	if mode == "plaza" then
		notify(player, "광장 로비로 이동했습니다 · 황금 동상 · 거래소 · 월드 보스", "gold")
	else
		notify(player, "전투 스테이지로 복귀했습니다 · 웨이브 방어 재개", "info")
	end
	return mode
end
Core.setMode = setMode

-- SUBPLACE_ID 가 있으면 하위 플레이스로 텔레포트 (실패해도 인플레이스로 계속)
local function tryTeleportSubplace(player)
	local sub = tonumber(Shared.PLAZA.SUBPLACE_ID) or 0
	if sub <= 0 then return false end
	local ok = pcall(function()
		TeleportService:Teleport(sub, player)
	end)
	return ok
end
Core.tryTeleportSubplace = tryTeleportSubplace

-- ---------------------------------------------------------------- 3D 황금 동상
local statueFolder, statueGui, statueTitle, statueSub, statueDeck
local function buildStatue()
	local old = workspace:FindFirstChild("PalaceGoldenStatue")
	if old then old:Destroy() end
	local folder = Instance.new("Folder")
	folder.Name = "PalaceGoldenStatue"
	folder.Parent = workspace
	local base = Shared.PLAZA.statue

	local function part(name, size, offset, color, material, shape)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size = size
		p.Position = Vector3.new(base.x + offset.X, base.y + offset.Y, base.z + offset.Z)
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		if shape then p.Shape = shape end
		p.Parent = folder
		return p
	end

	part("Pedestal1", Vector3.new(26, 2, 26), Vector3.new(0, 1, 0), Color3.fromRGB(44, 38, 30), Enum.Material.Slate)
	part("Pedestal2", Vector3.new(20, 2, 20), Vector3.new(0, 3, 0), Color3.fromRGB(193, 143, 44), Enum.Material.Metal)
	part("Pedestal3", Vector3.new(15, 2, 15), Vector3.new(0, 5, 0), Color3.fromRGB(240, 192, 82), Enum.Material.Foil)
	local body = part("Body", Vector3.new(9, 16, 9), Vector3.new(0, 14, 0), Color3.fromRGB(240, 192, 82), Enum.Material.Foil)
	part("Shoulder", Vector3.new(15, 4, 6), Vector3.new(0, 21, 0), Color3.fromRGB(240, 192, 82), Enum.Material.Foil)
	local head = part("Head", Vector3.new(5, 5, 5), Vector3.new(0, 25, 0), Color3.fromRGB(245, 205, 96), Enum.Material.Foil, Enum.PartType.Ball)
	part("Crown", Vector3.new(6, 3, 6), Vector3.new(0, 28, 0), Color3.new(1, 0.85, 0.3), Enum.Material.Neon)
	part("Sword", Vector3.new(1, 18, 1), Vector3.new(6, 18, 1), Color3.fromRGB(220, 190, 110), Enum.Material.Metal)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 205, 110)
	light.Range = 40
	light.Brightness = 2.4
	light.Parent = body

	-- 머리 위 명판 (이름 · 순위 · 전투력 · 덱 · 장비)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "StatuePlaque"
	billboard.Size = UDim2.new(0, 300, 0, 110)
	billboard.StudsOffset = Vector3.new(0, 12, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = head

	local plate = Instance.new("Frame")
	plate.Size = UDim2.new(1, 0, 1, 0)
	plate.BackgroundColor3 = Color3.fromRGB(24, 18, 10)
	plate.BackgroundTransparency = 0.12
	plate.BorderSizePixel = 0
	plate.Parent = billboard
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = plate
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 214, 110)
	stroke.Thickness = 2
	stroke.Parent = plate

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, -12, 0, 30)
	title.Position = UDim2.new(0, 6, 0, 4)
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = false
	title.TextSize = 20
	title.TextColor3 = Color3.fromRGB(255, 226, 160)
	title.Text = Shared.STATUE.titleKo
	title.Parent = plate

	local sub = Instance.new("TextLabel")
	sub.BackgroundTransparency = 1
	sub.Size = UDim2.new(1, -12, 0, 26)
	sub.Position = UDim2.new(0, 6, 0, 34)
	sub.Font = Enum.Font.GothamBold
	sub.TextSize = 16
	sub.TextColor3 = Color3.fromRGB(255, 255, 255)
	sub.Text = "-"
	sub.Parent = plate

	local deck = Instance.new("TextLabel")
	deck.BackgroundTransparency = 1
	deck.Size = UDim2.new(1, -12, 0, 40)
	deck.Position = UDim2.new(0, 6, 0, 62)
	deck.Font = Enum.Font.Gotham
	deck.TextSize = 13
	deck.TextWrapped = true
	deck.TextColor3 = Color3.fromRGB(210, 230, 255)
	deck.Text = ""
	deck.Parent = plate

	statueFolder = folder
	statueGui = billboard
	statueTitle = title
	statueSub = sub
	statueDeck = deck
	return folder
end
Core.buildStatue = buildStatue

local function refreshStatueLabels()
	if not statueSub then return end
	local st = Core.v9.statue or {}
	local lang = "ko"
	statueTitle.Text = (st.userId and st.userId > 0) and Shared.STATUE.titleKo or ("👑 " .. Shared.STATUE.titleKo)
	statueSub.Text = string.format("%s · ⚔️ %d", tostring(st.name or "-"), tonumber(st.power) or 0)
	local icons = {}
	for _, entry in ipairs(st.deck or {}) do
		local id = type(entry) == "table" and entry.id or entry
		local hero = Shared.HERO_BY_ID[id]
		if hero then icons[#icons + 1] = hero.icon end
	end
	statueDeck.Text = (#icons > 0 and table.concat(icons, "  ") or "-")
end

-- 순위표에서 1위를 읽어 동상을 갱신한다 (실패하면 접속자 중 최고 전투력)
local function refreshChampion()
	local best = nil
	if PointStore and SnapStore then
		local ok, pages = pcall(function() return PointStore:GetSortedAsync(false, 5) end)
		if ok and pages then
			local ok2, page = pcall(function() return pages:GetCurrentPage() end)
			if ok2 and type(page) == "table" then
				for _, entry in ipairs(page) do
					local key = "u_" .. tostring(entry.key)
					local ok3, snap = pcall(function() return SnapStore:GetAsync(key) end)
					if ok3 and type(snap) == "table" then
						best = { name = snap.name or "?", power = tonumber(snap.power) or 0,
							userId = tonumber(entry.key) or 0, deck = snap.deck or {} }
						break
					end
				end
			end
		end
	end
	if not best then
		-- 접속자 중 최고 전투력으로 대신한다
		for _, player in ipairs(Players:GetPlayers()) do
			local pd = Core.getData(player)
			if pd then
				local gear = Core.gearOf(pd)
				local power = Shared.arenaPower(pd.deck, pd.cards, gear.equipped, pd.rank)
				if not best or power > best.power then
					best = { name = player.Name, power = power, userId = player.UserId, deck = pd.deck or {} }
				end
			end
		end
	end
	if best then
		best.updatedAt = os.time()
		Core.v9.statue = best
		refreshStatueLabels()
		V9:FireAllClients({ kind = "statue", statue = best })
	end
	return best
end
Core.v9RefreshChampion = refreshChampion

-- ---------------------------------------------------------------- 광장 포탈 · 성문 비콘
local function buildPortal()
	local old = workspace:FindFirstChild("PalaceBossPortal")
	if old then old:Destroy() end
	local folder = Instance.new("Folder")
	folder.Name = "PalaceBossPortal"
	folder.Parent = workspace
	local base = Shared.PLAZA.portal
	local ring = Instance.new("Part")
	ring.Name = "PortalRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.Size = Vector3.new(1.2, 16, 16)
	ring.CFrame = CFrame.new(base.x, base.y + 9, base.z) * CFrame.Angles(0, 0, math.rad(90))
	ring.Color = Color3.fromRGB(155, 80, 255)
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.15
	ring.Parent = folder
	local core = Instance.new("Part")
	core.Name = "PortalCore"
	core.Shape = Enum.PartType.Ball
	core.Anchored = true
	core.CanCollide = false
	core.Size = Vector3.new(13, 13, 13)
	core.CFrame = CFrame.new(base.x, base.y + 9, base.z)
	core.Color = Color3.fromRGB(80, 20, 140)
	core.Material = Enum.Material.ForceField
	core.Transparency = 0.35
	core.Parent = folder
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(160, 90, 255)
	light.Range = 34
	light.Brightness = 3
	light.Parent = core
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.new(0, 240, 0, 54)
	gui.StudsOffset = Vector3.new(0, 10, 0)
	gui.AlwaysOnTop = true
	gui.Parent = core
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, 1, 0)
	label.Font = Enum.Font.GothamBlack
	label.TextSize = 20
	label.TextColor3 = Color3.fromRGB(224, 200, 255)
	label.Text = "👹 " .. "월드 보스"
	label.Parent = gui
	return folder
end
Core.buildPortal = buildPortal

local function buildGateBeacons()
	local old = workspace:FindFirstChild("PalaceGateBeacons")
	if old then old:Destroy() end
	local folder = Instance.new("Folder")
	folder.Name = "PalaceGateBeacons"
	folder.Parent = workspace
	for i, route in ipairs(Shared.ROUTES or {}) do
		local start = route[1]
		local arrow = Instance.new("Part")
		arrow.Name = "GateBeacon" .. i
		arrow.Anchored = true
		arrow.CanCollide = false
		arrow.Size = Vector3.new(7, 0.6, 14)
		arrow.Color = Color3.fromRGB(255, 60, 40)
		arrow.Material = Enum.Material.Neon
		arrow.Transparency = 0.25
		arrow.CFrame = CFrame.new(start[1], (start[3] or 0) + 0.8, start[2] + 10)
		arrow.Parent = folder
	end
	return folder
end
Core.buildGateBeacons = buildGateBeacons

-- ---------------------------------------------------------------- 월드 보스 레이드
local function bossName()
	local cyc = Shared.bossCycleAt(os.time())
	local nm = Shared.bossName(cyc)
	return nm, cyc
end

local function dpsOf(pd)
	if not pd then return Shared.WORLD_BOSS.DPS_BASE end
	local gear = Core.gearOf(pd)
	local power = Shared.arenaPower(pd.deck, pd.cards, gear.equipped, pd.rank)
	local dps = power * Shared.WORLD_BOSS.DPS_PER_POWER * Shared.rebirthMul(pd.rebirths or 0)
	return math.max(Shared.WORLD_BOSS.DPS_BASE, math.floor(dps))
end

local function startRaid()
	local raid = Core.v9.raid
	if raid.phase == "live" then return false end
	local nm, cyc = bossName()
	local total = 0
	for _, player in ipairs(Players:GetPlayers()) do total = total + dpsOf(Core.getData(player)) end
	if total <= 0 then total = Shared.WORLD_BOSS.DPS_BASE * 8 end
	raid.phase = "live"
	raid.cycle = cyc
	raid.bossKo = nm.ko
	raid.bossEn = nm.en
	raid.t = 0
	raid.damage = {}
	raid.rankList = {}
	raid.lastResult = nil
	raid.seed = os.time() % 999983
	-- 15~25인 규모의 AI 동맹 피해를 함께 계산한다
	local allies = Shared.WORLD_BOSS.ALLY_MIN + (raid.seed % (Shared.WORLD_BOSS.ALLY_MAX - Shared.WORLD_BOSS.ALLY_MIN + 1))
	raid.allies = allies
	raid.alliedDps = math.floor(total * 1.35)
	raid.maxHp = math.floor((total + raid.alliedDps) * 30)
	raid.hp = raid.maxHp
	for _, player in ipairs(Players:GetPlayers()) do raid.damage[player] = 0 end
	Core.hooks.banner("월드 보스!", string.format("%s · %d인 레이드", nm.ko, allies + #Players:GetPlayers()), "boss")
	Core.broadcast("월드 보스 레이드 시작! " .. nm.ko, "gold")
	V9:FireAllClients({ kind = "raid", state = Core.v9RaidPayload and Core.v9RaidPayload() or { phase = "live" } })
	return true
end
Core.v9StartRaid = startRaid

local function raidPayload()
	local raid = Core.v9.raid
	local rows = {}
	for i = 1, math.min(#(raid.rankList or {}), 5) do
		local row = raid.rankList[i]
		rows[#rows + 1] = { place = row.place, name = row.name, dmg = math.floor(row.dmg), me = row.me }
	end
	return {
		phase = raid.phase, hp = math.floor(raid.hp), maxHp = math.floor(raid.maxHp),
		t = math.floor(raid.t), allies = raid.allies or 0,
		rows = rows, last = raid.lastResult,
		bossKo = raid.bossKo or "역병 대왕", bossEn = raid.bossEn or "Plague King",
		nextSec = Shared.WORLD_BOSS.CYCLE - (os.time() % Shared.WORLD_BOSS.CYCLE),
	}
end
Core.v9RaidPayload = raidPayload

local function finishRaid()
	local raid = Core.v9.raid
	if raid.phase ~= "live" then return end
	local killed = raid.hp <= 0
	raid.hp = math.max(0, raid.hp)
	local damages = {}
	for player, dmg in pairs(raid.damage) do
		damages[#damages + 1] = { name = player.Name, dmg = dmg, me = false, player = player }
	end
	-- AI 동맹 피해(1/n 로 쪼갠 가상 참가자)도 순위에 넣는다
	local nAllies = raid.allies or 18
	for i = 1, nAllies do
		damages[#damages + 1] = { name = "동맹 " .. i, dmg = (raid.alliedDps or 0) * (0.5 + ((i * 37) % 100) / 100), me = false }
	end
	local rankList = Shared.bossRank(damages)
	raid.rankList = rankList

	-- 보상: 접속자 각자 자기 순위 기준
	for _, row in ipairs(rankList) do
		local p = row.player
		if p then
			local pd = Core.getData(p)
			if pd then
				local reward = Shared.bossReward(row.place)
				pd.jade = math.floor((pd.jade or 0) + reward.jade)
				pd.money = (pd.money or 0) + reward.gold
				local rec = Core.arenaRecord and Core.arenaRecord(pd) or pd.arena
				if rec then rec.points = (tonumber(rec.points) or 0) + (reward.arena or 0) end
				Core.deckXpAdd(pd, 60)
				if reward.gear and Core.rollGearDrop then pcall(function() Core.rollGearDrop(pd, "mythic") end) end
				raid.lastResult = { rank = row.place, of = #rankList, jade = reward.jade,
					gold = reward.gold, arena = reward.arena or 0, tier = reward.tier, kill = killed,
					bossKo = raid.bossKo, bossEn = raid.bossEn }
				notify(p, string.format("월드 보스 %d위 · 옥패 +%d · 금전 +%d", row.place, reward.jade, reward.gold), "gold")
			end
		end
	end
	if killed then
		Core.hooks.banner("월드 보스 처치!", (raid.bossKo or "역병 대왕") .. " 격파", "jackpot")
	end
	raid.phase = killed and "cleared" or "timeout"
	raid.t = 0
	pcall(function()
		if BossStore then
			BossStore:SetAsync("cycle_" .. tostring(raid.cycle), {
				boss = raid.bossKo, hp = raid.hp, maxHp = raid.maxHp, kill = killed,
				at = os.time(), players = #Players:GetPlayers(),
			})
		end
	end)
	V9:FireAllClients({ kind = "raid", state = raidPayload() })
end
Core.v9FinishRaid = finishRaid

-- 라이드 진행 루프 (서버 전용)
task.spawn(function()
	while true do
		task.wait(1)
		local raid = Core.v9.raid
		if raid.phase == "live" then
			raid.t = raid.t + 1
			local allied = (raid.alliedDps or 0)
			local myTotal = 0
			for player in pairs(raid.damage) do
				local pd = Core.getData(player)
				local dps = dpsOf(pd)
				raid.damage[player] = (raid.damage[player] or 0) + dps
				myTotal = myTotal + dps
			end
			raid.hp = raid.hp - (myTotal + allied)
			if raid.hp <= 0 or raid.t >= Shared.WORLD_BOSS.TIME then
				finishRaid()
			end
		else
			-- 매시 정각이면 자동으로 열린다
			local cyc = Shared.bossCycleAt(os.time())
			local sec = os.time() % Shared.WORLD_BOSS.CYCLE
			if cyc ~= raid.cycle and sec < 5 then
				startRaid()
			end
		end
	end
end)

-- ---------------------------------------------------------------- 원격
local function pushAll(player)
	local pd = Core.getData(player)
	if not pd then return end
	V9:FireClient(player, { kind = "v9", mode = Core.v9.mode or "battle",
		statue = Core.v9.statue, raid = raidPayload(),
		rebirth = { rebirths = pd.rebirths or 0, mul = Core.rebirthMul(pd), tokens = pd.rebirthTokens or 0,
			need = Shared.REBIRTH.WAVE, wave = Core.world.wave },
		tower = Core.towerInfo(pd),
		weekly = Core.weeklyInfo(pd),
		invite = Core.inviteOf(pd, player.UserId),
	})
end
Core.v9Push = pushAll

V9.OnServerEvent:Connect(function(player, action, arg, arg2)
	if type(action) ~= "string" then return end
	local pd = Core.getData(player)
	if not pd then return end

	if action == "Info" then
		pushAll(player)
	elseif action == "Mode" then
		local mode = tostring(arg or "battle")
		if mode == "plaza" and tryTeleportSubplace(player) then
			notify(player, "광장 로비로 텔레포트합니다", "gold")
		else
			setMode(player, mode)
		end
		pushAll(player)
	elseif action == "BossJoin" then
		if Core.v9.raid.phase ~= "live" then startRaid() end
		Core.v9.raid.damage[player] = Core.v9.raid.damage[player] or 0
		notify(player, "월드 보스 레이드 참가!", "gold")
		pushAll(player)
	elseif action == "Rebirth" then
		local r = Core.doRebirth(pd, Core.world.wave)
		if r.ok then
			Core.hooks.banner("환생!", string.format("환생 %d회 · 영구 공격/금전 x%.2f", r.rebirths, r.mul), "jackpot")
			notify(player, string.format("환생 %d회 · 공격·금전 x%.2f", r.rebirths, r.mul), "gold")
			if r.unlockedSlot5 then notify(player, "황금 5번째 칸 해금!", "gold") end
		elseif r.reason == "wave" then
			notify(player, string.format("%d웨이브부터 환생할 수 있습니다", r.need), "warn")
		else
			notify(player, "지금은 환생할 수 없습니다", "warn")
		end
		pushAll(player)
	elseif action == "TowerFight" then
		local r = Core.towerFight(pd)
		if r.ok and r.win then
			notify(player, string.format("시련의 탑 %d층 돌파! 옥패 +%d", r.floor, r.reward.jade), "gold")
			Core.hooks.banner("시련의 탑", string.format("%d층 돌파", r.floor), "rank")
		elseif r.ok then
			notify(player, string.format("전투력 부족 — 요구 ⚔️%d / 현재 ⚔️%d", r.need, r.power), "warn")
		else
			notify(player, "이미 100층을 정복했습니다", "gold")
		end
		pushAll(player)
	elseif action == "Weekly" then
		local r = Core.weeklySummon(pd, tonumber(arg) or 1)
		if r.ok then
			if r.got then
				local hero = Shared.HERO_BY_ID[r.heroId]
				Core.hooks.banner("한정 신화 강림!", hero and hero.ko or r.heroId, "jackpot")
				notify(player, "한정 신화 위인 획득! " .. (hero and hero.ko or ""), "gold")
			else
				notify(player, string.format("한정 소환 · 조각 %d · 천장 %d/%d", r.shards, r.pity, Shared.WEEKLY.PITY), "info")
			end
		else
			notify(player, string.format("옥패가 부족합니다 (%d)", r.need or 0), "warn")
		end
		pushAll(player)
	elseif action == "TradeBuy" then
		local listing = nil
		local list = Core.tradeMarket(os.time() // 86400)
		for _, row in ipairs(list) do if row.id == tostring(arg or "") then listing = row end end
		if not listing then
			-- 남의 매물 id 도 받아들인다 (클라이언트가 목록을 들고 있다)
			local kind = tostring(arg or ""):sub(1, 1)
			if kind == "g" or kind == "s" then
				local itemId = tostring(arg2 or "")
				listing = { id = tostring(arg), kind = (kind == "g") and "gear" or "shard", itemId = itemId,
					qty = 1, price = (kind == "g") and 340 or 70 }
			end
		end
		local r = Core.tradeBuy(pd, listing, arg)
		if r.ok then notify(player, string.format("거래 성사 · 옥패 -%d", r.price), "gold")
		elseif r.reason == "jade" then notify(player, "옥패가 부족합니다", "warn")
		else notify(player, "이미 팔린 매물입니다", "warn") end
		pushAll(player)
	elseif action == "TradeSell" then
		local r = Core.tradeSell(pd, tostring(arg or "gear"), tostring(arg2 or ""))
		if r.ok then notify(player, string.format("판매 완료 · 옥패 +%d", r.price), "gold")
		else notify(player, "팔 수 없습니다", "warn") end
		pushAll(player)
	elseif action == "InviteRedeem" then
		local own = Core.inviteOf(pd, player.UserId).code
		local r = Core.redeemInvite(pd, tostring(arg or ""), own)
		if r.ok then notify(player, string.format("친구 초대 코드 사용! 옥패 +%d", Shared.INVITE.JADE), "gold")
		elseif r.reason == "used" then notify(player, "이미 사용한 코드입니다", "warn")
		elseif r.reason == "self" then notify(player, "내 코드는 사용할 수 없습니다", "warn")
		else notify(player, "코드 형식이 올바르지 않습니다", "warn") end
		pushAll(player)
	elseif action == "HeroAdvance" then
		local r = Core.heroAdvance(pd, tostring(arg or ""))
		if r.ok then
			local hero = Shared.HERO_BY_ID[r.id]
			Core.hooks.banner(r.tier.n .. "차 전직!", (hero and hero.ko or r.id) .. " · " .. r.tier.ko, "rank")
			notify(player, string.format("%s → %s", hero and hero.ko or r.id, r.tier.ko), "gold")
		elseif r.reason == "level" then
			notify(player, string.format("Lv.%d 부터 전직할 수 있습니다", r.need), "warn")
		else
			notify(player, "최종 전직입니다", "gold")
		end
		pushAll(player)
	elseif action == "TradeList" then
		local rows = {}
		for _, row in ipairs(Core.tradeMarket(os.time() // 86400)) do
			local name = "?"
			if row.kind == "gear" then
				local it = Shared.GEAR_BY_ID and Shared.GEAR_BY_ID[row.itemId]
				name = it and it.ko or row.itemId
			else
				local hero = Shared.HERO_BY_ID and Shared.HERO_BY_ID[row.itemId]
				name = hero and (hero.ko .. " 조각") or row.itemId
			end
			rows[#rows + 1] = { id = row.id, itemId = row.itemId, kind = row.kind, price = row.price,
				name = name, qty = row.qty or 1, sold = pd.marketBought and pd.marketBought[row.id] or false }
		end
		V9:FireClient(player, { kind = "market", list = rows })
	elseif action == "Statue" then
		refreshChampion()
		pushAll(player)
	end
end)

-- ---------------------------------------------------------------- 접속 · 주기 갱신
local function onAdded(player)
	task.spawn(function()
		for _ = 1, 100 do
			if Core.playerData[player] then break end
			task.wait(0.1)
		end
		if not player.Parent then return end
		Core.syncPassFlags(Core.getData(player))
		pushAll(player)
	end)
end
Players.PlayerAdded:Connect(onAdded)
for _, p in ipairs(Players:GetPlayers()) do onAdded(p) end

-- 동상 · 순위표 갱신 루프
task.spawn(function()
	while true do
		task.wait(30)
		pcall(refreshChampion)
	end
end)

buildStatue()
refreshStatueLabels()
buildPortal()
pcall(buildGateBeacons)
task.spawn(function()
	task.wait(3)
	pcall(refreshChampion)
end)

print("[PalaceDefense] 11_WorldBossRaid 시작 — 광장 로비·황금 동상·월드 보스 (Studio: " .. tostring(IS_STUDIO) .. ")")
