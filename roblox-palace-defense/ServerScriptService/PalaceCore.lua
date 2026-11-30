--[[ ============================================================
  PalaceCore  (ModuleScript)
  붙여넣는 곳 : ServerScriptService → ModuleScript, 이름을 정확히 "PalaceCore"

  서버 스크립트 02 · 03 이 같은 상태를 보도록 모아 두는 곳.
    · 플레이어별 재화/신분 상태 (금전·목재·석재·경험치·신분·스킬 쿨)
    · 어좌 HP · 웨이브 번호/진행 · 건물·유닛·적·투사체 목록
    · RemoteEvent 생성과 HUD 동기화(PalaceSync) · 알림(PalaceNotice)
    · 02 가 만들어 두는 전투 함수 연결고리(Core.hooks) — 03 이 스킬에서 호출
  ============================================================ ]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage:WaitForChild("PalaceShared"))

local Core = {}

Core.Shared = Shared
Core.VERSION = Shared.VERSION
Core.CFG = Shared.CFG

-- 플레이어별 상태
Core.playerData = {}

-- 세계 상태
Core.world = {
	wave = 0,
	waveOn = false,
	retry = false,
	countdown = Shared.CFG.WAVE_CD,
	spawnQueue = {},
	spawnT = 0,
	throneHp = Shared.CFG.THRONE_HP,
	throneMax = Shared.CFG.THRONE_HP,
	kills = 0,
	cleared = 0,
	elapsed = 0,
	lastEvent = "",
	-- V3
	waveTotal = 0,        -- 이번 웨이브 전체 스폰 수 (균열 트리거 계산용)
	riftDone = 0,         -- 귀열을 연 웨이브 번호
	goblinWave = 0,       -- 황금 도깨비가 나온 웨이브 번호
	edicts = {},          -- 적용 중인 어명 { id = 중첩수 }
	edictRound = 0,       -- 지금까지 내린 어명 수
	hookDone = false,     -- 15초 훅 발동 여부
	hookT = 0,
	-- V5
	speed = 1,            -- 전투 배속 (1 | 2)
	autoSkip = false,     -- 웨이브 자동 시작
	stage = "normal",     -- 선택된 스테이지/난이도
}

-- 등록부
Core.pads = {}          -- [padId] = { id, zone, pos = Vector3, part, glow, beam, prompt, building }
Core.nodes = {}         -- [nodeId] = { id, kind, x, z, part, prompt, charges, alive, respawn }
Core.buildings = {}     -- array of building records
Core.units = {}         -- array of unit records
Core.enemies = {}       -- array of enemy records
Core.projectiles = {}   -- array of projectile records
Core.effects = {}       -- array of effect particles
Core.hooks = {}         -- 02 / 03이 서로의 함수를 꽂는 자리
Core.progress = { bump = function() end, reach = function() end }   -- 09_Progression 이 채운다
Core.remotes = {}

Core.rng = Random.new((os.time() % 100000) + 7)

-- 훅 기본값 (02나 03이 아직 안 떴을 때도 호출이 터지지 않게)
Core.hooks.rankUp = function() return false end
Core.hooks.useSkill = function() return false end
Core.hooks.refreshLook = function() end
Core.hooks.damageEnemiesInRadius = function() return 0 end
Core.hooks.spawnUnit = function() end
Core.hooks.fireProjectile = function() end
Core.hooks.damageAllEnemies = function() return 0 end
Core.hooks.healAllies = function() return 0 end
Core.hooks.knockEnemies = function() return 0 end
Core.hooks.burst = function() end
Core.hooks.crescent = function() end
Core.hooks.pulse = function() end
Core.hooks.royalDragon = function() end
Core.hooks.spawnOrb = function() end
Core.hooks.applyEdict = function() end
Core.hooks.banner = function() end
Core.hooks.chainBolt = function() end

-- ---------------------------------------------------------------- RemoteEvent
local function ensureRemote(name)
	local r = ReplicatedStorage:FindFirstChild(name)
	if not r then
		r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = ReplicatedStorage
	end
	return r
end

for _, name in pairs(Shared.REMOTES) do
	Core.remotes[name] = ensureRemote(name)
end

function Core.getRemote(name)
	local r = Core.remotes[name]
	if not r then
		r = ensureRemote(name)
		Core.remotes[name] = r
	end
	return r
end

function Core.notify(player, text, kind)
	if not player then return end
	Core.getRemote(Shared.REMOTES.NOTICE):FireClient(player, text, kind or "info")
end

function Core.broadcast(text, kind)
	Core.getRemote(Shared.REMOTES.NOTICE):FireAllClients(text, kind or "info")
end

-- ---------------------------------------------------------------- 플레이어 데이터
function Core.newData()
	return {
		money = Shared.CFG.START_MONEY,
		wood = Shared.CFG.START_WOOD,
		stone = Shared.CFG.START_STONE,
		jade = Shared.CFG.START_JADE or 50,   -- V4 옥패: 첫 소환 1회 체험분
		exp = 0,
		rank = 0,
		skillCd = 0,
		gatherBuff = 0,
		atkBuff = 0,
		vip = 0,
		gatherCd = 0,
		lastGatherNode = 0,
		kills = 0,
		built = 0,
		skillsUsed = 0,
		haste = 0,          -- V3 신속(공속) 남은 초
		legends = 0,        -- 전설 영웅 소환 수
		lateGoblins = 0,    -- 놓친 황금 도깨비
		post = nil,         -- 4인 코옵 담당 자리 id
		-- V4 수익화
		gachaPity = 0,      -- 전설이 나오지 않은 소환 수 (천장 계산)
		gachaPower = 0,     -- 전설 소환 누적 (영구 소환 가호)
		passes = {},        -- 보유 게임패스 (08_Monetization 이 채운다)
		royalBonus = 0,     -- 게임패스 VIPRoyal : 획득 +25%
		purchases = 0,      -- 이번 판 처리한 결제 수
		-- V5 영구 도감 · 덱 · 코드 · 일일 임무 · 스테이지
		cards = {},         -- [heroId] = { n = 장수, g = 황금 변이(true) }
		deck = {},          -- 장착한 heroId (최대 Shared.DECK_SLOTS)
		usedCodes = {},     -- 사용한 프로모션 코드
		missions = { date = nil, prog = {}, claimed = {} },
		stage = "normal",
		bestStage = {},     -- [stageId] = 최고 웨이브
		-- V6 4칸 장비
		gear = { owned = {}, equipped = {} },   -- owned[id]=true · equipped[slot]=id
		-- V7 1v1 결투장 (10_PvPArena 가 갱신 · 05_Persistence 가 저장)
		arena = { points = 0, wins = 0, losses = 0 },
		-- V8 황금 5번째 칸 · 각성
		slot5 = false,
		slot5Source = nil,
	}
end

function Core.getData(player)
	if not player then return nil end
	local pd = Core.playerData[player]
	if not pd then
		pd = Core.newData()
		Core.playerData[player] = pd
	end
	return pd
end

function Core.gainMul(pd)
	local m = 1
	if pd.vip > 0 then m = m * 2 end
	if pd.gatherBuff > 0 then m = m * 2 end
	if (pd.royalBonus or 0) > 0 then m = m * (1 + pd.royalBonus) end
	return m
end
function Core.addMoney(pd, amount)
	if not pd or not amount then return 0 end
	local v = amount * Core.gainMul(pd)
	pd.money = pd.money + v
	return v
end

function Core.addExp(pd, amount)
	if not pd or not amount then return 0 end
	local v = amount * Core.gainMul(pd)
	pd.exp = pd.exp + v
	return v
end

function Core.canPay(pd, cost)
	if not pd or not cost then return false end
	return pd.money >= cost.money and pd.wood >= cost.wood and pd.stone >= cost.stone
end

function Core.spend(pd, cost)
	if not Core.canPay(pd, cost) then return false end
	pd.money = pd.money - cost.money
	pd.wood = pd.wood - cost.wood
	pd.stone = pd.stone - cost.stone
	return true
end

function Core.refund(pd, cost)
	if not pd or not cost then return end
	pd.money = pd.money + cost.money
	pd.wood = pd.wood + cost.wood
	pd.stone = pd.stone + cost.stone
end

-- 신분 승급 가능 여부
function Core.canRankUp(pd)
	if not pd then return false end
	if pd.rank >= Shared.MAX_RANK - 1 then return false end
	local nextRank = Shared.RANKS[pd.rank + 2]
	if not nextRank then return false end
	return pd.money >= nextRank.money and pd.exp >= nextRank.exp
end

function Core.nextRank(pd)
	if not pd then return nil end
	return Shared.RANKS[pd.rank + 2]
end

-- 어명 배수 (공격력·금전·이자) — 어명은 서버 전체에 적용된다
function Core.edictMul(kind)
	local e = Core.world.edicts or {}
	if kind == "atk" then
		return 1 + 0.15 * (e.arsenal or 0) + (e.blood and 0.5 or 0)
	elseif kind == "gold" then
		return 1 + 0.20 * (e.bounty or 0)
	elseif kind == "interest" then
		return 0.05 * (e.interest or 0)
	end
	return 1
end

-- 대장간 버프 (+25%/레벨) + 왕 스킬 버프(+60%) + 어명 배수 + V6 장비 공격력
function Core.atkBuffMul(owner)
	local m = 1
	for _, b in ipairs(Core.buildings) do
		if b.type == "smith" then m = m + 0.25 * b.lv end
	end
	if owner and Core.playerData[owner] and Core.playerData[owner].atkBuff > 0 then
		m = m + 0.6
	end
	return m * Core.edictMul("atk") * Core.gearMul(owner, "atk") * (Core.synOf(owner).atk or 1)
end

-- ---------------------------------------------------------------- V6 장비
-- 서버는 장비를 pd.gear = { owned = {}, equipped = {} } 에 보관한다.
function Core.gearOf(pd)
	if not pd then return { owned = {}, equipped = {} } end
	pd.gear = pd.gear or { owned = {}, equipped = {} }
	pd.gear.owned = pd.gear.owned or {}
	pd.gear.equipped = pd.gear.equipped or {}
	return pd.gear
end

function Core.gearTotals(owner)
	local pd = owner and Core.playerData[owner]
	if not pd then return Shared.gearStatTotals(nil) end
	return Shared.gearStatTotals(Core.gearOf(pd).equipped)
end

function Core.gearMul(owner, key)
	local pd = owner and Core.playerData[owner]
	if not pd then return 1 end
	local totals = Shared.gearStatTotals(Core.gearOf(pd).equipped)
	return 1 + (totals[key] or 0) / 100
end

function Core.gearCrit(owner)
	local pd = owner and Core.playerData[owner]
	if not pd then return 0 end
	return (Shared.gearStatTotals(Core.gearOf(pd).equipped).crit or 0) / 100
end

-- V8 인연 시너지 · 전용 장비 매칭 — 덱과 장비에서 매번 계산한다 (순수 함수 위임)
function Core.synOf(owner)
	local pd = owner and Core.playerData[owner]
	return Shared.synBonus(pd and pd.deck or {})
end

function Core.exOf(owner)
	local pd = owner and Core.playerData[owner]
	return Shared.exclusiveBonus(pd and pd.deck or {}, Core.gearOf(pd).equipped)
end

-- 보스 피해 배수 (결사 항전 +35% · 전용 장비 +30%)
function Core.bossDmgMul(owner)
	local syn = Core.synOf(owner)
	local ex = Core.exOf(owner)
	return (syn.boss or 1) * (1 + (ex.boss or 0))
end

-- 상시 적용 시너지: 접속자 중 태평성대(구국) 등을 가진 사람의 값
function Core.worldSyn(key)
	local best = 1
	for _, player in ipairs(game:GetService("Players"):GetPlayers()) do
		local pd = Core.playerData[player]
		if pd then
			local b = Shared.synBonus(pd.deck or {})
			local v = b[key] or 1
			if v > best then best = v end
		end
	end
	return best
end

function Core.worldSynHeal()
	local best = 0
	for _, player in ipairs(game:GetService("Players"):GetPlayers()) do
		local pd = Core.playerData[player]
		if pd then
			local b = Shared.synBonus(pd.deck or {})
			if (b.heal or 0) > best then best = b.heal end
		end
	end
	return best
end

-- 장비 지급 — 중복은 영웅~신화 등급만 옥패로 환급한다
function Core.grantGear(pd, id, silent)
	local item = Shared.GEAR_BY_ID[id]
	if not pd or not item then return nil end
	local g = Core.gearOf(pd)
	if g.owned[id] then
		local p = (Shared.GEAR_RARITY[item.rarity] or Shared.GEAR_RARITY.common).p
		local back = p >= 4 and 60 or (p == 3 and 40 or (p == 2 and 20 or 0))
		if back > 0 then pd.jade = (pd.jade or 0) + back end
		return { item = item, dup = true, jade = back }
	end
	g.owned[id] = true
	if not g.equipped[item.slot] then g.equipped[item.slot] = id end
	return { item = item, dup = false, jade = 0 }
end

function Core.equipGear(pd, id)
	local item = Shared.GEAR_BY_ID[id]
	if not pd or not item then return false, "unknown" end
	local g = Core.gearOf(pd)
	if not g.owned[id] then return false, "locked" end
	g.equipped[item.slot] = id
	return true
end

function Core.unequipGear(pd, slotOrId)
	local g = Core.gearOf(pd)
	local slot = slotOrId
	if Shared.GEAR_BY_ID[slotOrId] then slot = Shared.GEAR_BY_ID[slotOrId].slot end
	if not g.equipped[slot] then return false end
	g.equipped[slot] = nil
	return true
end

function Core.equipBestGear(pd)
	local g = Core.gearOf(pd)
	local changed = 0
	for _, slot in ipairs(Shared.GEAR_SLOTS) do
		local best = Shared.gearBest(g.owned, slot)
		if best and g.equipped[slot] ~= best.id then
			g.equipped[slot] = best.id
			changed = changed + 1
		end
	end
	return changed
end

function Core.unequipAllGear(pd)
	local g = Core.gearOf(pd)
	local n = 0
	for _, slot in ipairs(Shared.GEAR_SLOTS) do
		if g.equipped[slot] then g.equipped[slot] = nil; n = n + 1 end
	end
	return n
end

-- ---------------------------------------------------------------- 위치 · 건설 터
function Core.charPosition(player)
	if not player then return nil end
	local char = player.Character
	if not char then return nil end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		hrp = char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")
	end
	if not hrp then return nil end
	return hrp.Position
end

function Core.padDistance(pad, pos)
	if not pos then return 99999 end
	local dx = pad.pos.X - pos.X
	local dz = pad.pos.Z - pos.Z
	return math.sqrt(dx * dx + dz * dz)
end

function Core.nearestEmptyPad(player)
	local pos = Core.charPosition(player)
	local best, bestD = nil, 1e9
	for _, pad in ipairs(Shared.PADS) do
		local rec = Core.pads[pad.id]
		if rec and not rec.building then
			local d = Core.padDistance(rec, pos)
			if d < bestD then bestD = d; best = rec end
		end
	end
	return best, bestD
end

-- 4인 코옵: 접속 순서대로 정문 좌/우 · 동문 · 서문 자리를 나눠 맡는다
function Core.postFor(player)
	if not player then return nil end
	local pd = Core.playerData[player]
	if pd and pd.post then return pd.post end
	local taken = {}
	for _, other in ipairs(game:GetService("Players"):GetPlayers()) do
		if other ~= player then
			local opd = Core.playerData[other]
			if opd and opd.post then taken[opd.post] = true end
		end
	end
	for _, post in ipairs(Shared.COOP_POSTS) do
		if not taken[post.id] then
			if pd then pd.post = post.id end
			return post
		end
	end
	local first = Shared.COOP_POSTS[1]
	if pd then pd.post = first.id end
	return first
end

function Core.padPos(padId)
	local rec = Core.pads[padId]
	if not rec then return nil end
	return rec.pos
end

-- ---------------------------------------------------------------- HUD 동기화
local function snapshot(player)
	local pd = Core.getData(player)
	if not pd then return nil end
	local nextRank = Shared.RANKS[pd.rank + 2]
	local nearPad = Core.nearestEmptyPad(player)
	local rankInfo = Shared.RANKS[pd.rank + 1]
	local skill = rankInfo and rankInfo.skill or nil
	return {
		kind = "state",
		money = math.floor(pd.money),
		wood = pd.wood,
		stone = pd.stone,
		jade = math.floor(pd.jade or 0),
		gachaPity = pd.gachaPity or 0,
		gachaPower = pd.gachaPower or 0,
		passes = pd.passes or {},
		exp = math.floor(pd.exp),
		rank = pd.rank,
		rankName = Shared.rankName(pd.rank),
		nextMoney = nextRank and nextRank.money or 0,
		nextExp = nextRank and nextRank.exp or 0,
		canRank = Core.canRankUp(pd),
		maxRank = (pd.rank >= Shared.MAX_RANK - 1),
		wave = Core.world.wave,
		waveOn = Core.world.waveOn,
		countdown = math.floor(Core.world.countdown + 0.999),
		enemies = #Core.enemies,
		throneHp = math.floor(Core.world.throneHp),
		throneMax = Core.world.throneMax,
		kills = pd.kills,
		cleared = Core.world.cleared,
		buildings = #Core.buildings,
		units = #Core.units,
		skillName = skill and skill.name or "",
		skillCd = math.floor(pd.skillCd + 0.999),
		skillReady = (pd.skillCd <= 0),
		vip = math.floor(pd.vip + 0.999),
		gatherBuff = math.floor(pd.gatherBuff + 0.999),
		nearPad = nearPad and nearPad.id or 0,
		nearPadZone = nearPad and Shared.ZONE_NAME[nearPad.zone] or "",
		serverTime = math.floor(Core.world.elapsed),
	}
end

function Core.syncPlayer(player)
	local snap = snapshot(player)
	if snap then
		Core.getRemote(Shared.REMOTES.SYNC):FireClient(player, snap)
	end
end

-- ---------------------------------------------------------------- 저장본 (05_Persistence 공용)
-- DataStore 에 쓰는 한 판 스냅샷. 05_Persistence · 10_PvPArena(순위표) · 테스트가 같은 함수를 쓴다.
function Core.buildSave(pd, data)
	data = data or {}
	return {
		v = 2,
		rank = pd.rank or 0,
		money = pd.money or 0,
		exp = pd.exp or 0,
		wood = pd.wood or 0,
		stone = pd.stone or 0,
		jade = math.floor(pd.jade or 0),
		pity = pd.gachaPity or 0,
		power = pd.gachaPower or 0,
		kills = pd.kills or 0,
		bestWave = math.max(data.bestWave or 0, pd.bestWave or 0, Core.world.wave or 0),
		lastDay = data.lastDay,
		streak = data.streak or 0,
		cards = pd.cards or {},
		deck = pd.deck or {},
		usedCodes = pd.usedCodes or {},
		missions = pd.missions or nil,
		stage = pd.stage or "normal",
		bestStage = pd.bestStage or {},
		gearOwned = Core.gearOf(pd).owned,
		gearEquipped = Core.gearOf(pd).equipped,
		gearVersion = 6,
		-- V8 황금 5번째 칸
		slot5 = pd.slot5 and true or false,
		slot5Source = pd.slot5Source,
		saveVersion = 8,
		-- V7 1v1 결투장 (점수 · 승 · 패)
		arena = pd.arena or { points = 0, wins = 0, losses = 0 },
		arenaVersion = 7,
	}
end

-- 저장본 → 플레이어 데이터 복원 (새 저장본이면 아무 것도 하지 않는다)
function Core.applySave(pd, data)
	if type(data) ~= "table" or not data.v then return false end
	pd.rank = math.max(0, math.min(data.rank or 0, (Shared.MAX_RANK or 5) - 1))
	pd.money = data.money or pd.money
	pd.exp = data.exp or pd.exp
	pd.wood = data.wood or pd.wood
	pd.stone = data.stone or pd.stone
	pd.jade = data.jade or (Shared.CFG.START_JADE or 50)
	pd.gachaPity = data.pity or 0
	pd.gachaPower = data.power or 0
	pd.kills = data.kills or 0
	pd.bestWave = data.bestWave or 0
	if type(data.cards) == "table" then pd.cards = data.cards end
	if type(data.deck) == "table" then
		pd.deck = {}
		for i = 1, math.min(#data.deck, Shared.DECK_SLOTS or 4) do
			local id = data.deck[i]
			if Shared.HERO_BY_ID[id] then pd.deck[#pd.deck + 1] = id end
		end
	end
	if type(data.usedCodes) == "table" then pd.usedCodes = data.usedCodes end
	if type(data.missions) == "table" then pd.missions = data.missions end
	if type(data.bestStage) == "table" then pd.bestStage = data.bestStage end
	if type(data.stage) == "string" and Shared.STAGES[data.stage] then pd.stage = data.stage end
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
	-- V8 황금 5번째 칸 복원
	if data.slot5 then
		pd.slot5 = true
		pd.slot5Source = data.slot5Source
	end
	-- V7 결투장 전적 복원 (없던 저장본은 0점 훈련병)
	if type(data.arena) == "table" then
		pd.arena = pd.arena or { points = 0, wins = 0, losses = 0 }
		pd.arena.points = math.max(0, tonumber(data.arena.points) or 0)
		pd.arena.wins = math.max(0, tonumber(data.arena.wins) or 0)
		pd.arena.losses = math.max(0, tonumber(data.arena.losses) or 0)
	end
	return true
end

function Core.syncAll()
	for _, player in ipairs(game:GetService("Players"):GetPlayers()) do
		Core.syncPlayer(player)
	end
end

-- HUD 모달(건설/상점/스킬)이 쓰는 목록
function Core.buildMenu(player)
	local pos = Core.charPosition(player)
	local out = {}
	for _, key in ipairs(Shared.BUILDING_ORDER) do
		local b = Shared.BUILDINGS[key]
		out[#out + 1] = {
			key = key,
			name = b.name,
			desc = b.desc,
			costMoney = b.cost.money,
			costWood = b.cost.wood,
			costStone = b.cost.stone,
			costText = Shared.costText(b.cost),
		}
	end
	return out
end

return Core
