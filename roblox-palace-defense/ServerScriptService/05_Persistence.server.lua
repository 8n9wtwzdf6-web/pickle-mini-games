--[[ ============================================================
  05_Persistence  (Script)
  붙여넣는 곳 : ServerScriptService → Script, 이름 "05_Persistence"  (01~03 뒤에 실행)

  재방문 · 협동 · 첫 30초 보완
    · 진행도 저장 (신분·금전·목재·석재·경험치·처치·최고 웨이브)  — DataStore
    · 일일 출석 보상 (연속 7일 스트릭, 7일차 보너스)
    · 협동 웨이브 클리어 보너스 (2인 이상 접속 시)
    · 첫 접속 스타터 의병 3기 + 안내
    · 순위표(leaderstats): 신분 · 처치 · 최고웨이브
  Studio 에서는 [Game Settings → Security → Enable Studio Access to API Services] 를 켜야 저장이 된다.
  저장 실패(오프라인 등) 시 그 판은 저장하지 않아 기존 데이터를 덮어쓰지 않는다.
  ============================================================ ]]

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("PalaceShared"))
local Core = require(script.Parent:WaitForChild("PalaceCore"))

local STORE = DataStoreService:GetDataStore("PalaceDefenseV2_Save")
local DAY = 86400
local AUTOSAVE = 60
local COOP_BONUS_PER_WAVE = 30   -- 웨이브 번호 × 이 값 × (접속자 수 − 1) 냥

local session = {}   -- [player] = { data = table, canSave = bool }

local function key(p) return "u_" .. p.UserId end

local function retry(fn)
	for i = 1, 4 do
		local ok, res = pcall(fn)
		if ok then return true, res end
		task.wait(1.5 * i)
	end
	return false, nil
end

local function snapshot(player, pd, data)
	return {
		v = 2,
		rank = pd.rank or 0,
		money = pd.money or 0,
		exp = pd.exp or 0,
		wood = pd.wood or 0,
		stone = pd.stone or 0,
		jade = math.floor(pd.jade or 0),          -- V4 옥패(제2화폐)
		pity = pd.gachaPity or 0,                 -- V4 소환 천장 카운터
		power = pd.gachaPower or 0,               -- V4 누적 전설 소환
		kills = pd.kills or 0,
		bestWave = math.max(data.bestWave or 0, pd.bestWave or 0, Core.world.wave or 0),
		lastDay = data.lastDay,
		streak = data.streak or 0,
		-- V5 영구 도감 · 덱 · 코드 · 일일 임무 · 스테이지
		cards = pd.cards or {},
		deck = pd.deck or {},
		usedCodes = pd.usedCodes or {},
		missions = pd.missions or nil,
		stage = pd.stage or "normal",
		bestStage = pd.bestStage or {},
		-- V6 4칸 장비 (보유 · 장착)
		gearOwned = (Core.gearOf(pd).owned),
		gearEquipped = (Core.gearOf(pd).equipped),
		gearVersion = 6,
	}
end

local function save(player)
	local s = session[player]
	local pd = s and s.pd
	if not s or not s.canSave or not pd then return end
	local snap = snapshot(player, pd, s.data)
	s.data.bestWave = snap.bestWave
	retry(function()
		STORE:UpdateAsync(key(player), function() return snap end)
	end)
end

local function waitPlayerData(player)
	for _ = 1, 100 do
		if not player.Parent then return nil end
		local pd = Core.playerData[player]
		if pd then return pd end
		task.wait(0.1)
	end
	return nil
end

local function setupLeaderstats(player)
	local f = Instance.new("Folder")
	f.Name = "leaderstats"
	local function iv(name)
		local v = Instance.new("IntValue"); v.Name = name; v.Parent = f; return v
	end
	local rankV, killV, waveV = iv("신분"), iv("처치"), iv("최고웨이브")
	f.Parent = player
	task.spawn(function()
		while player.Parent do
			local pd, s = Core.playerData[player], session[player]
			if pd then
				rankV.Value = (pd.rank or 0) + 1
				killV.Value = pd.kills or 0
				waveV.Value = math.max(pd.bestWave or 0, s and s.data.bestWave or 0, Core.world.wave or 0)
			end
			task.wait(5)
		end
	end)
end

local function dailyReward(player, pd, data)
	local today = os.time() // DAY
	if data.lastDay == today then return end
	if data.lastDay == today - 1 then
		data.streak = (data.streak % 7) + 1
	else
		data.streak = 1
	end
	data.lastDay = today
	local n = data.streak
	local money, wood, stone = 100 + 40 * n, 4 * n, 2 * n
	if n == 7 then money, wood, stone = money + 400, wood + 20, stone + 15 end
	pd.money += money
	pd.wood += wood
	pd.stone += stone
	Core.notify(player, ("출석 %d일차! +%d냥 · 목재 %d · 석재 %d%s"):format(n, money, wood, stone,
		n == 7 and " (7일 연속 보너스!)" or " — 내일도 오면 보상이 커집니다"), "gold")
end

local function starterUnits(player)
	if not (Core.hooks and Core.hooks.spawnUnit) then return end
	-- 4인 코옵: 접속 순서대로 정문 좌/우·동문·서문 자리에 배치된다
	local post = Core.postFor and Core.postFor(player)
	local px, pz = 0, 440
	if post then px, pz = post.x, post.z end
	local offsets = { -10, 0, 10 }
	for _, ox in ipairs(offsets) do
		Core.hooks.spawnUnit("uibyeong", px + ox, pz + 8, { x = px + ox, z = pz }, player)
	end
	if post then
		Core.notify(player, "의병 3명이 " .. post.name .. " 영지에 함께합니다! 4인이 자리를 나눠 어좌를 지킵니다", "info")
	else
		Core.notify(player, "의병 3명이 함께합니다! 위의 [웨이브 시작]을 눌러 첫 전투를 해보세요", "info")
	end
end

local function onPlayerAdded(player)
	local pd = waitPlayerData(player)
	if not pd then return end

	local data, canSave = nil, false
	local ok, res = retry(function() return STORE:GetAsync(key(player)) end)
	if ok then
		canSave = true
		data = res
	end
	local isNew = ok and data == nil
	data = data or {}
	session[player] = { data = data, canSave = canSave, pd = pd }

	if data.v then
		pd.rank = math.clamp(data.rank or 0, 0, (Shared.MAX_RANK or 5) - 1)
		pd.money = data.money or pd.money
		pd.exp = data.exp or pd.exp
		pd.wood = data.wood or pd.wood
		pd.stone = data.stone or pd.stone
		-- 옥패: 예전 저장본(v1)에는 없으므로 신규와 같은 체험분 50개를 준다
		pd.jade = data.jade or (Shared.CFG.START_JADE or 50)
		pd.gachaPity = data.pity or 0
		pd.gachaPower = data.power or 0
		pd.kills = data.kills or 0
		pd.bestWave = data.bestWave or 0
		-- V5: 도감 · 덱 · 코드 · 임무 · 스테이지 복원
		if type(data.cards) == "table" then pd.cards = data.cards end
		if type(data.deck) == "table" then
			pd.deck = {}
			for i = 1, math.min(#data.deck, Shared.DECK_SLOTS or 4) do
				if Shared.HERO_BY_ID[data.deck[i]] then pd.deck[#pd.deck + 1] = data.deck[i] end
			end
		end
		if type(data.usedCodes) == "table" then pd.usedCodes = data.usedCodes end
		if type(data.missions) == "table" then pd.missions = data.missions end
		if type(data.bestStage) == "table" then pd.bestStage = data.bestStage end
		if type(data.stage) == "string" and Shared.STAGES[data.stage] then pd.stage = data.stage end
		-- V6 장비 복원 (없던 계정은 아래에서 기본 장비를 받는다)
		local g = Core.gearOf(pd)
		if type(data.gearOwned) == "table" then
			for id, v in pairs(data.gearOwned) do
				if Shared.GEAR_BY_ID[id] and v then g.owned[id] = true end
			end
		end
		if type(data.gearEquipped) == "table" then
			for _, slot in ipairs(Shared.GEAR_SLOTS) do
				local id = data.gearEquipped[slot]
				if id and Shared.GEAR_BY_ID[id] and g.owned[id] then g.equipped[slot] = id end
			end
		end
	end
	-- 새 계정에는 첫 영웅 카드 1장 (덱 1/4 자동 장착) + 기본 장비 2종(철검·죽립)
	if isNew then
		pd.cards = { h_militia = { n = 1, g = false } }
		pd.deck = { "h_militia" }
	end
	local gear = Core.gearOf(pd)
	if next(gear.owned) == nil then
		for _, gid in ipairs(Shared.STARTER_GEAR) do Core.grantGear(pd, gid, true) end
	end
	if not ok then
		Core.notify(player, "저장소에 연결하지 못해 이번 판은 저장되지 않습니다", "warn")
	end

	setupLeaderstats(player)
	task.delay(1.6, function()
		if not player.Parent then return end
		if Core.hooks and Core.hooks.refreshLook then Core.hooks.refreshLook(player) end
		Core.syncPlayer(player)
		if canSave then
			if isNew then starterUnits(player) end
			dailyReward(player, pd, data)
			Core.syncPlayer(player)
		end
	end)
end

Players.PlayerAdded:Connect(function(p) task.spawn(onPlayerAdded, p) end)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(onPlayerAdded, p) end

Players.PlayerRemoving:Connect(function(player)
	-- 02 의 PlayerRemoving 이 Core.playerData 를 먼저 지우므로, 로드 때 잡아 둔 session.pd 로 저장한다
	save(player)
	session[player] = nil
end)

game:BindToClose(function()
	for _, p in ipairs(Players:GetPlayers()) do task.spawn(save, p) end
	task.wait(3)
end)

task.spawn(function()
	while true do
		task.wait(AUTOSAVE)
		for _, p in ipairs(Players:GetPlayers()) do task.spawn(save, p) end
	end
end)

-- 협동 웨이브 클리어 보너스: waveOn 이 true → false 로 바뀌고 실패(retry)가 아닐 때
task.spawn(function()
	local was = false
	while true do
		task.wait(0.5)
		local on = Core.world.waveOn and true or false
		if was and not on and not Core.world.retry then
			local list = Players:GetPlayers()
			if #list >= 2 then
				local bonus = (Core.world.wave or 1) * COOP_BONUS_PER_WAVE * (#list - 1)
				for _, p in ipairs(list) do
					local pd = Core.playerData[p]
					if pd then
						pd.money += bonus
						Core.notify(p, ("협동 클리어 보너스 +%d냥 (%d명 참여)"):format(bonus, #list), "gold")
					end
				end
			end
		end
		was = on
	end
end)

print("[PalaceDefense] 05_Persistence 시작 — 저장 · 출석 · 협동 보너스")