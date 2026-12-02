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
-- V11.1 부적(06_BoonSystem 이 채운다)
Core.hooks.boonWave = function() end
Core.hooks.boonReset = function() end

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
		-- V9 규모 확장 · 리텐션 (아래 Core.v9Fields 와 같은 필드)
		rebirths = 0, rebirthTokens = 0,
		towerFloor = 0, towerBest = 0,
		passes = {}, heroes = {},
		weekPity = 0, weekPulls = 0, weekIndex = 0,
		limited = {}, shards = {},
		inviteCode = nil, inviteFriends = 0, inviteUsed = {},
		marketBought = {},
		-- V11.1 웨이브 클리어 3택 부적 (06_BoonSystem · 판마다 초기화)
		boons = {},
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

-- ---------------------------------------------------------------- V11.1 부적
-- pd.boons = { [cardId] = 중첩 수 }. 06_BoonSystem 이 고르고, 전투는 이 배율만 읽는다.
function Core.boonsOf(pd)
	if type(pd) ~= "table" then return {} end
	if type(pd.boons) ~= "table" then pd.boons = {} end
	return pd.boons
end

function Core.boonMul(owner, key)
	local pd = (type(owner) == "table") and owner or (owner and Core.playerData[owner]) or nil
	if not pd then return 1 end
	local Boon = Shared.BOON
	if not Boon then return 1 end
	return Boon.mul(Core.boonsOf(pd), key)
end

-- 여러 사람이 함께 쓰는 값(어좌 회복·적 이동 속도)은 접속자 중 가장 좋은(느린) 값을 쓴다
function Core.worldBoonMul(key)
	local best = Core.boonMul(nil, key)
	for _, player in ipairs(game:GetService("Players"):GetPlayers()) do
		local pd = Core.playerData[player]
		if pd then
			local v = Core.boonMul(pd, key)
			if key == "slow" then
				if v < best then best = v end
			elseif v > best then
				best = v
			end
		end
	end
	return best
end

function Core.resetBoons(pd)
	if type(pd) ~= "table" then return false end
	pd.boons = {}
	return true
end

function Core.gainMul(pd)
	local m = 1
	if pd.vip > 0 then m = m * 2 end
	if pd.gatherBuff > 0 then m = m * 2 end
	if (pd.royalBonus or 0) > 0 then m = m * (1 + pd.royalBonus) end
	-- V9: 기간제 왕실 후원(+25%) · 환생 금전 배수 · 친구 파티(+15%/명) · 한정 위인 금전 보너스
	if Core.passActive(pd, "royal") then m = m * 1.25 end
	m = m * Shared.rebirthMul(pd.rebirths or 0)
	m = m * Shared.inviteBonus(pd.inviteFriends or 0)
	if Core.limitedGold then m = m * (1 + Core.limitedGold(pd)) end
	-- V11.1 부적: 금전·경험치 배율
	m = m * Core.boonMul(pd, "gold")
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
	local v = amount * Core.gainMul(pd) * Core.boonMul(pd, "xp")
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
	local pdOwner = owner and Core.playerData[owner] or nil
	local rebirth = Shared.rebirthMul(pdOwner and pdOwner.rebirths or 0)
	local limited = Core.limitedAtk and Core.limitedAtk(pdOwner) or 0
	return m * Core.edictMul("atk") * Core.gearMul(owner, "atk") * (Core.synOf(owner).atk or 1) * rebirth * (1 + limited)
		* Core.boonMul(owner, "atk")   -- V11.1 부적(무쇠 검결 · 황룡의 가호)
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
	local out = {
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
		-- V11.1 웨이브 클리어 3택 부적 (이번 판 중첩)
		boons = Core.boonsOf(pd),
		boonVersion = 11.1,
	}
	out = Core.v9SaveInto(out, pd)
	out = Core.v10SaveInto(out, pd)
	out = Core.v11SaveInto(out, pd)
	return out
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
	-- V11.1 부적 복원 (모르는 id·음수는 버린다)
	if type(data.boons) == "table" and Shared.BOON then
		local st = {}
		for id, n in pairs(data.boons) do
			local card = Shared.BOON.BY_ID[id]
			n = math.floor(tonumber(n) or 0)
			if card and n > 0 then st[id] = math.min(card.max, n) end
		end
		pd.boons = st
	end
	-- V7 결투장 전적 복원 (없던 저장본은 0점 훈련병)
	if type(data.arena) == "table" then
		pd.arena = pd.arena or { points = 0, wins = 0, losses = 0 }
		pd.arena.points = math.max(0, tonumber(data.arena.points) or 0)
		pd.arena.wins = math.max(0, tonumber(data.arena.wins) or 0)
		pd.arena.losses = math.max(0, tonumber(data.arena.losses) or 0)
	end
	Core.v9ApplyFrom(pd, data)
	Core.v10ApplyFrom(pd, data)
	Core.v11ApplyFrom(pd, data)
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

-- ================================================================ V9 : 규모 확장 · 리텐션
-- 광장 로비/전투 · 월드 보스 · 황금 동상 · 환생 · 100층 탑 · 주간 한정 · 거래소 · 초대
-- 기간제 이용권 · 위인 레벨/1~5차 전직. 11_WorldBossRaid / 08_Monetization / 09_Progression 이 쓴다.

-- ---------------------------------------------------------------- 신규 플레이어 필드
function Core.v9Fields()
	return {
		rebirths = 0, rebirthTokens = 0,
		towerFloor = 0, towerBest = 0,
		passes = {},            -- [passId] = { until = unix, hours = 24|168 }
		heroes = {},            -- [heroId] = { xp = 0, job = 0 }
		weekPity = 0, weekPulls = 0, weekIndex = 0,
		limited = {},           -- [heroId] = true
		shards = {},            -- [heroId] = n
		inviteCode = nil, inviteFriends = 0, inviteUsed = {},
		marketBought = {},
	}
end

function Core.rebirthMul(pd)
	return Shared.rebirthMul(pd and pd.rebirths or 0)
end
Core.v9RebirthMul = Core.rebirthMul

function Core.canRebirth(pd, wave)
	if not pd then return false, "no-player" end
	local ok, reason = Shared.canRebirth(wave or Core.world.wave, pd.rebirths)
	if not ok then return false, reason end
	if pd.locked then return false, "locked" end
	return true
end

-- 환생: 이번 판 금전/웨이브만 초기화, 영구 배수·토큰·황금 칸은 유지
function Core.doRebirth(pd, wave)
	local ok, reason = Core.canRebirth(pd, wave)
	if not ok then return { ok = false, reason = reason, need = Shared.REBIRTH.WAVE, wave = wave or Core.world.wave } end
	pd.v9 = pd.v9 or Core.v9Fields()
	pd.rebirths = (pd.rebirths or 0) + 1
	pd.rebirthTokens = (pd.rebirthTokens or 0) + Shared.REBIRTH.TOKENS
	pd.jade = math.floor((pd.jade or 0) + Shared.REBIRTH.JADE)
	local unlocked = false
	if not pd.slot5 then
		pd.slot5 = true
		pd.slot5Source = "rebirth"
		unlocked = true
	end
	pd.money = Shared.CFG.START_MONEY
	pd.wood = Shared.CFG.START_WOOD
	pd.stone = Shared.CFG.START_STONE
	Core.world.wave = 0
	Core.world.waveOn = false
	Core.world.spawnQueue = {}
	Core.world.throneHp = Core.world.throneMax
	pd.boons = {}          -- V11.1 환생 = 새 판 → 부적 초기화
	return { ok = true, rebirths = pd.rebirths, mul = Core.rebirthMul(pd), tokens = pd.rebirthTokens,
		unlockedSlot5 = unlocked, jade = Shared.REBIRTH.JADE }
end

-- ---------------------------------------------------------------- 위인 레벨 · 전직
function Core.heroRec(pd, id)
	if not pd then return { xp = 0, job = 0 } end
	pd.heroes = pd.heroes or {}
	local rec = pd.heroes[id]
	if not rec then rec = { xp = 0, job = 0 }; pd.heroes[id] = rec end
	rec.xp = math.max(0, tonumber(rec.xp) or 0)
	rec.job = math.max(0, math.min(Shared.JOB_MAX, tonumber(rec.job) or 0))
	return rec
end
function Core.heroLevel(pd, id)
	return Shared.heroLevelFromXp(Core.heroRec(pd, id).xp)
end
function Core.heroJob(pd, id)
	return Core.heroRec(pd, id).job
end
function Core.heroXpAdd(pd, id, n)
	if not pd or not Shared.HERO_BY_ID[id] then return nil end
	local rec = Core.heroRec(pd, id)
	local before = Shared.heroLevelFromXp(rec.xp)
	rec.xp = rec.xp + math.max(0, math.floor(tonumber(n) or 0))
	local after = Shared.heroLevelFromXp(rec.xp)
	return { lv = after, up = after > before, job = rec.job, xp = rec.xp }
end
-- 덱 위인 전원에게 경험치
function Core.deckXpAdd(pd, n)
	if not pd or type(pd.deck) ~= "table" then return 0 end
	local count = 0
	for _, entry in ipairs(pd.deck) do
		local id = Shared.heroIdOf and Shared.heroIdOf(entry) or entry
		if Shared.HERO_BY_ID[id] then
			Core.heroXpAdd(pd, id, n)
			count = count + 1
		end
	end
	return count
end
function Core.heroCanAdvance(pd, id)
	local rec = Core.heroRec(pd, id)
	local nextTier = Shared.heroNextTier(rec.job)
	if not nextTier then return false end
	return Shared.heroLevelFromXp(rec.xp) >= nextTier.lv
end
function Core.heroAdvance(pd, id)
	if not pd or not Shared.HERO_BY_ID[id] then return { ok = false, reason = "unknown" } end
	local rec = Core.heroRec(pd, id)
	local nextTier = Shared.heroNextTier(rec.job)
	if not nextTier then return { ok = false, reason = "max" } end
	local lv = Shared.heroLevelFromXp(rec.xp)
	if lv < nextTier.lv then return { ok = false, reason = "level", need = nextTier.lv, lv = lv } end
	rec.job = rec.job + 1
	return { ok = true, id = id, job = rec.job, tier = nextTier, lv = lv, mul = nextTier.mul }
end

-- ---------------------------------------------------------------- 기간제 이용권
function Core.passOf(pd, id)
	if not pd or not pd.passes then return nil end
	return pd.passes[id]
end
function Core.passLeft(pd, id, now)
	local p = Core.passOf(pd, id)
	if type(p) ~= "table" or not p.expiresAt then return 0 end
	return math.max(0, (tonumber(p.expiresAt) or 0) - (now or os.time()))
end
function Core.passActive(pd, id, now)
	return Core.passLeft(pd, id, now) > 0
end
function Core.passGrant(pd, id, hours, now)
	if not pd then return { ok = false, reason = "no-player" } end
	if not Shared.PASS_BY_ID[id] then return { ok = false, reason = "unknown" } end
	local h = tonumber(hours) or 24
	if h ~= 24 and h ~= 168 then h = 24 end
	local t = now or os.time()
	pd.passes = pd.passes or {}
	local cur = pd.passes[id]
	local base = (cur and (tonumber(cur.expiresAt) or 0) > t) and cur.expiresAt or t
	pd.passes[id] = { expiresAt = base + h * 3600, hours = h }
	return { ok = true, id = id, expiresAt = pd.passes[id].expiresAt, left = pd.passes[id].expiresAt - t, hours = h }
end
function Core.passLabel(ms, lang)
	local m = math.max(0, math.floor((tonumber(ms) or 0) / 60000))
	local d = math.floor(m / 1440)
	local h = math.floor((m % 1440) / 60)
	local mi = m % 60
	if lang == "en" then
		if d > 0 then return string.format("%dd %02dh", d, h) end
		if h > 0 then return string.format("%dh %02dm", h, mi) end
		return string.format("%dm", mi)
	end
	if d > 0 then return string.format("%d일 %02d시간", d, h) end
	if h > 0 then return string.format("%d시간 %02d분", h, mi) end
	return string.format("%d분", mi)
end
-- G.passes 와 같은 1/0 플래그를 pd 기준으로 다시 만든다 (기존 코드 호환)
function Core.syncPassFlags(pd, now)
	if not pd then return end
	pd.passFlags = pd.passFlags or {}
	for _, def in ipairs(Shared.PASS_CATALOG) do
		pd.passFlags[def.id] = Core.passActive(pd, def.id, now) and 1 or 0
	end
	if pd.passFlags.goldenslot == 1 and not pd.slot5 then
		pd.slot5 = true
		pd.slot5Source = "pass"
	end
end

-- ---------------------------------------------------------------- 시련의 탑
function Core.towerPower(pd)
	if not pd then return 0 end
	local gear = Core.gearOf(pd)
	local base = Shared.arenaPower(pd.deck, pd.cards, gear.equipped, pd.rank)
	local atkBonus = 0
	for _, heroId in ipairs(pd.limited and pd.limited or {}) do end
	for id, owned in pairs(pd.limited or {}) do
		if owned then
			local h = Shared.WEEKLY_HEROES
			for _, hh in ipairs(h) do if hh.id == id then atkBonus = atkBonus + (hh.atk or 0) end end
		end
	end
	return Shared.towerPower(base, pd.rebirths or 0, atkBonus)
end
function Core.towerInfo(pd)
	local cleared = math.max(0, math.min(Shared.TOWER.FLOORS, pd and pd.towerFloor or 0))
	local nextFloor = math.min(Shared.TOWER.FLOORS, cleared + 1)
	local maxed = cleared >= Shared.TOWER.FLOORS
	local req = Shared.towerReq(maxed and Shared.TOWER.FLOORS or nextFloor)
	local power = Core.towerPower(pd)
	return { cleared = cleared, best = math.max(cleared, pd and pd.towerBest or 0), max = Shared.TOWER.FLOORS,
		next = nextFloor, req = req, power = power, can = (not maxed) and power >= req, maxed = maxed,
		jade = maxed and 0 or Shared.towerJade(nextFloor), gold = maxed and 0 or Shared.towerGold(nextFloor) }
end
function Core.towerFight(pd)
	local info = Core.towerInfo(pd)
	if info.maxed then return { ok = false, reason = "max", cleared = info.cleared } end
	if info.power < info.req then
		return { ok = true, win = false, floor = info.next, cleared = info.cleared, power = info.power, need = info.req }
	end
	pd.towerFloor = info.next
	pd.towerBest = math.max(pd.towerBest or 0, pd.towerFloor)
	local jade = Shared.towerJade(info.next)
	pd.jade = math.floor((pd.jade or 0) + jade)
	pd.money = (pd.money or 0) + Shared.towerGold(info.next)
	Core.deckXpAdd(pd, 40 + info.next * 4)
	return { ok = true, win = true, floor = info.next, cleared = pd.towerFloor, best = pd.towerBest,
		power = info.power, need = info.req, reward = { jade = jade, gold = Shared.towerGold(info.next) } }
end

-- ---------------------------------------------------------------- 주간 한정 배너
function Core.weeklyInfo(pd, now)
	local t = now or os.time()
	local idx = Shared.weekIndex(t)
	local hero = Shared.weeklyHero(t)
	if pd then
		if (pd.weekIndex or 0) ~= idx then
			pd.weekIndex = idx
			pd.weekPity = math.min(pd.weekPity or 0, Shared.WEEKLY.PITY - 1)
		end
	end
	return { week = idx, hero = hero, pity = pd and pd.weekPity or 0, limit = Shared.WEEKLY.PITY,
		owned = pd and pd.limited and pd.limited[hero.id] and true or false,
		shards = pd and pd.shards and pd.shards[hero.id] or 0,
		cost = Shared.WEEKLY.COST, cost10 = Shared.WEEKLY.COST10,
		nextSec = Shared.weeklyNextSec(t) }
end
function Core.weeklySummon(pd, count, rand)
	if not pd then return { ok = false, reason = "no-player" } end
	local n = (count == 10) and 10 or ((count == 5) and 5 or 1)
	local info = Core.weeklyInfo(pd)
	local cost = (n == 10) and Shared.WEEKLY.COST10 or Shared.WEEKLY.COST * n
	if (pd.jade or 0) < cost then return { ok = false, reason = "jade", need = cost, jade = math.floor(pd.jade or 0) } end
	pd.jade = math.floor((pd.jade or 0) - cost)
	pd.shards = pd.shards or {}
	pd.limited = pd.limited or {}
	local got = false
	local shards = 0
	for _ = 1, n do
		pd.weekPity = (pd.weekPity or 0) + 1
		pd.weekPulls = (pd.weekPulls or 0) + 1
		shards = shards + 1
		if pd.weekPity >= Shared.WEEKLY.PITY then
			if not pd.limited[info.hero.id] then
				pd.limited[info.hero.id] = true
				got = true
			else
				pd.jade = pd.jade + 150
				shards = shards + 4
			end
			pd.weekPity = 0
		end
	end
	pd.shards[info.hero.id] = (pd.shards[info.hero.id] or 0) + shards
	if not pd.limited[info.hero.id] and pd.shards[info.hero.id] >= 40 then
		pd.limited[info.hero.id] = true
		pd.shards[info.hero.id] = pd.shards[info.hero.id] - 40
		got = true
	end
	return { ok = true, count = n, cost = cost, got = got, heroId = info.hero.id,
		pity = pd.weekPity, shards = pd.shards[info.hero.id] or 0, jade = math.floor(pd.jade) }
end

-- ---------------------------------------------------------------- 거래소
function Core.tradeMarket(day)
	local R = Random.new((day or os.time()) * 7717 + 31)
	local list = {}
	local gearPool = Shared.GEAR or {}
	local used = {}
	local i = 0
	while #list < 3 and #gearPool > 0 and i < 60 do
		i = i + 1
		local it = gearPool[R:NextInteger(1, #gearPool)]
		if it and not used[it.id] then
			used[it.id] = true
			list[#list + 1] = { id = "g" .. #list, kind = "gear", itemId = it.id,
				price = Shared.tradeGearPrice(it.rarity), seller = "광장 상인" }
		end
	end
	local heroPool = {}
	for _, h in ipairs(Shared.HEROES or {}) do
		if h.tier ~= "common" then heroPool[#heroPool + 1] = h end
	end
	local picked = {}
	i = 0
	while #list < Shared.TRADE.LISTINGS and #heroPool > 0 and i < 60 do
		i = i + 1
		local h = heroPool[R:NextInteger(1, #heroPool)]
		if h and not picked[h.id] then
			picked[h.id] = true
			list[#list + 1] = { id = "s" .. #list, kind = "shard", itemId = h.id, qty = 1 + R:NextInteger(0, 2),
				price = Shared.tradeShardPrice(h.tier), seller = "광장 상인" }
		end
	end
	return list
end
function Core.tradeBuy(pd, listing, id)
	if not pd or not listing then return { ok = false, reason = "unknown" } end
	pd.marketBought = pd.marketBought or {}
	local key = tostring(id or listing.id)
	if pd.marketBought[key] then return { ok = false, reason = "sold" } end
	if (pd.jade or 0) < listing.price then return { ok = false, reason = "jade", need = listing.price } end
	pd.jade = math.floor((pd.jade or 0) - listing.price)
	pd.marketBought[key] = true
	if listing.kind == "gear" then
		local r = Core.grantGear(pd, listing.itemId, true)
		return { ok = true, price = listing.price, jade = math.floor(pd.jade), got = { kind = "gear", id = listing.itemId, dup = r and r.dup or false } }
	end
	pd.shards = pd.shards or {}
	pd.shards[listing.itemId] = (pd.shards[listing.itemId] or 0) + (listing.qty or 1)
	return { ok = true, price = listing.price, jade = math.floor(pd.jade),
		got = { kind = "shard", id = listing.itemId, n = listing.qty or 1 } }
end
function Core.tradeSell(pd, kind, itemId)
	if not pd then return { ok = false, reason = "no-player" } end
	if kind == "shard" then
		pd.shards = pd.shards or {}
		local n = pd.shards[itemId] or 0
		local hero = Shared.HERO_BY_ID and Shared.HERO_BY_ID[itemId]
		if not hero then return { ok = false, reason = "unknown" } end
		if n <= 0 then return { ok = false, reason = "none" } end
		local price = math.max(20, math.floor(Shared.tradeShardPrice(hero.tier) * Shared.TRADE.SELL_RATE))
		pd.shards[itemId] = n - 1
		pd.jade = math.floor((pd.jade or 0) + price)
		return { ok = true, price = price, jade = math.floor(pd.jade), left = pd.shards[itemId] }
	end
	if kind == "gear" then
		local it = Shared.GEAR_BY_ID and Shared.GEAR_BY_ID[itemId]
		if not it then return { ok = false, reason = "unknown" } end
		local g = Core.gearOf(pd)
		if not g.owned[itemId] then return { ok = false, reason = "none" } end
		local price = math.floor(Shared.tradeGearPrice(it.rarity) * Shared.TRADE.SELL_RATE)
		if g.equipped[it.slot] == itemId then g.equipped[it.slot] = nil end
		g.owned[itemId] = nil
		pd.jade = math.floor((pd.jade or 0) + price)
		return { ok = true, price = price, jade = math.floor(pd.jade) }
	end
	return { ok = false, reason = "kind" }
end

-- ---------------------------------------------------------------- 친구 초대
function Core.inviteOf(pd, userId)
	if not pd then return { code = "", friends = 0, bonus = 1 } end
	if not pd.inviteCode then pd.inviteCode = Shared.inviteCode(userId or 0) end
	local n = math.max(0, tonumber(pd.inviteFriends) or 0)
	return { code = pd.inviteCode, friends = n, bonus = Shared.inviteBonus(n),
		jade = Shared.INVITE.JADE, max = Shared.INVITE.MAX,
		perAlly = Shared.INVITE.PER_ALLY }
end
function Core.inviteAdd(pd, n)
	if not pd then return nil end
	pd.inviteFriends = math.min(Shared.INVITE.MAX, (pd.inviteFriends or 0) + math.max(0, math.floor(tonumber(n) or 0)))
	return Core.inviteOf(pd)
end
function Core.redeemInvite(pd, code, ownCode)
	if not pd then return { ok = false, reason = "no-player" } end
	local c = tostring(code or ""):upper()
	if not Shared.validInviteCode(c) then return { ok = false, reason = "format" } end
	if ownCode and c == tostring(ownCode):upper() then return { ok = false, reason = "self" } end
	pd.inviteUsed = pd.inviteUsed or {}
	if pd.inviteUsed[c] then return { ok = false, reason = "used" } end
	pd.inviteUsed[c] = true
	pd.inviteFriends = math.min(Shared.INVITE.MAX, (pd.inviteFriends or 0) + 1)
	pd.jade = math.floor((pd.jade or 0) + Shared.INVITE.JADE)
	return { ok = true, jade = math.floor(pd.jade), friends = pd.inviteFriends,
		bonus = Shared.inviteBonus(pd.inviteFriends) }
end

-- ---------------------------------------------------------------- 파티 보너스 · 한정 위인 보정
function Core.limitedAtk(pd)
	local bonus = 0
	if not pd or not pd.limited then return 0 end
	for _, h in ipairs(Shared.WEEKLY_HEROES) do
		if pd.limited[h.id] then bonus = bonus + (h.atk or 0) end
	end
	return bonus
end
function Core.limitedGold(pd)
	local bonus = 0
	if not pd or not pd.limited then return 0 end
	for _, h in ipairs(Shared.WEEKLY_HEROES) do
		if pd.limited[h.id] then bonus = bonus + (h.gold or 0) end
	end
	return bonus
end

-- ---------------------------------------------------------------- 저장본 확장
function Core.v9SaveInto(snap, pd)
	snap.rebirths = pd.rebirths or 0
	snap.rebirthTokens = pd.rebirthTokens or 0
	snap.towerFloor = pd.towerFloor or 0
	snap.towerBest = pd.towerBest or 0
	snap.passes = pd.passes or {}
	snap.heroes = pd.heroes or {}
	snap.weekPity = pd.weekPity or 0
	snap.weekPulls = pd.weekPulls or 0
	snap.weekIndex = pd.weekIndex or 0
	snap.limited = pd.limited or {}
	snap.shards = pd.shards or {}
	snap.inviteCode = pd.inviteCode
	snap.inviteFriends = pd.inviteFriends or 0
	snap.inviteUsed = pd.inviteUsed or {}
	snap.marketBought = pd.marketBought or {}
	snap.saveVersion = 9
	return snap
end
function Core.v9ApplyFrom(pd, data)
	if type(data) ~= "table" then return false end
	pd.rebirths = math.max(0, tonumber(data.rebirths) or 0)
	pd.rebirthTokens = math.max(0, tonumber(data.rebirthTokens) or 0)
	pd.towerFloor = math.max(0, math.min(Shared.TOWER.FLOORS, tonumber(data.towerFloor) or 0))
	pd.towerBest = math.max(pd.towerFloor, math.min(Shared.TOWER.FLOORS, tonumber(data.towerBest) or 0))
	if type(data.passes) == "table" then pd.passes = data.passes end
	if type(data.heroes) == "table" then pd.heroes = data.heroes end
	pd.weekPity = math.max(0, tonumber(data.weekPity) or 0)
	pd.weekPulls = math.max(0, tonumber(data.weekPulls) or 0)
	pd.weekIndex = tonumber(data.weekIndex) or 0
	if type(data.limited) == "table" then pd.limited = data.limited end
	if type(data.shards) == "table" then pd.shards = data.shards end
	pd.inviteCode = data.inviteCode
	pd.inviteFriends = math.max(0, tonumber(data.inviteFriends) or 0)
	if type(data.inviteUsed) == "table" then pd.inviteUsed = data.inviteUsed end
	if type(data.marketBought) == "table" then pd.marketBought = data.marketBought end
	return true
end


local function v10clamp(v, lo, hi)
	v = tonumber(v) or lo
	if v < lo then return lo end
	if v > hi then return hi end
	return v
end

-- ---------------------------------------------------------------- V10 저장
-- 12_V10Progression 이 채우는 pd.v10 을 DataStore 저장본에 담는다.
function Core.v10SaveInto(out, pd)
	local s = pd.v10
	if type(s) ~= "table" then return out end
	out.v10 = {
		job = s.job, xp = s.xp, sp = s.sp, zone = s.zone,
		skillLv = s.skillLv, enhance = s.enhance, sockets = s.sockets, gems = s.gems,
		pets = s.pets, pet = s.pet, cape = s.cape, attend = s.attend,
		buffs = s.buffs, own = s.own, autoHunt = s.autoHunt, passClaimed = s.passClaimed,
		lastLogoutAt = s.lastLogoutAt, quests = s.quests, totalKills = s.totalKills,
	}
	out.v10Version = 10
	return out
end

function Core.v10ApplyFrom(pd, data)
	if type(data) ~= "table" or type(data.v10) ~= "table" then return false end
	local V10 = Shared.V10
	if not V10 then return false end
	local base = V10.newState()
	local d = data.v10
	for k, v in pairs(d) do
		if base[k] ~= nil then base[k] = v end
	end
	if type(base.skillLv) ~= "table" then base.skillLv = {} end
	if type(base.enhance) ~= "table" then base.enhance = {} end
	if type(base.sockets) ~= "table" then base.sockets = {} end
	if type(base.gems) ~= "table" then base.gems = {} end
	if type(base.pets) ~= "table" then base.pets = {} end
	if type(base.own) ~= "table" then base.own = { aihunt = false, aipass = false } end
	if type(base.buffs) ~= "table" then base.buffs = { cardUntil = 0, hotUntil = 0 } end
	if V10.JOB_BY_ID[base.job] == nil then base.job = "warrior" end
	if V10.ZONE_BY_ID[base.zone] == nil then base.zone = "z1" end
	base.xp = math.max(0, tonumber(base.xp) or 0)
	base.sp = math.max(0, tonumber(base.sp) or 0)
	base.cape = v10clamp(tonumber(base.cape) or 1, 1, 10)
	pd.v10 = base
	return true
end

-- ---------------------------------------------------------------- V11 저장
-- 13_V11Endgame 이 채우는 pd.v11 (던전 입장권 · 문파 · 노점 · 차수 · Lv.10 장비 보유)을 저장본에 담는다.
function Core.v11SaveInto(out, pd)
	local s = pd.v11
	if type(s) ~= "table" then return out end
	out.v11 = {
		day = s.day, tickets = s.tickets, runs = s.runs, rushBest = s.rushBest,
		boss = s.boss, guild = s.guild, tiers = s.tiers, chasu = s.chasu,
		stall = s.stall and { listings = s.stall.listings, nextId = s.stall.nextId, sold = s.stall.sold, bought = s.stall.bought } or nil,
		drops = s.drops, lastDrop = s.lastDrop,
	}
	out.v11Version = 11
	return out
end

function Core.v11ApplyFrom(pd, data)
	if type(data) ~= "table" or type(data.v11) ~= "table" then return false end
	local V11 = Shared.V11
	if not V11 then return false end
	local base = V11.newState()
	local d = data.v11
	for k, v in pairs(d) do
		if base[k] ~= nil then base[k] = v end
	end
	if type(base.tickets) ~= "table" then base.tickets = { exp = 3, rush = 5 } end
	if type(base.runs) ~= "table" then base.runs = { exp = 0, rush = 0 } end
	if type(base.boss) ~= "table" then base.boss = { nextAt = 0, kills = 0 } end
	if type(base.guild) ~= "table" then base.guild = V11.newState().guild end
	if type(base.guild.pvp) ~= "table" then base.guild.pvp = { wins = 0, losses = 0, rating = 1000 } end
	if type(base.guild.shop) ~= "table" then base.guild.shop = {} end
	if type(base.tiers) ~= "table" then base.tiers = {} end
	if type(base.chasu) ~= "table" then base.chasu = {} end
	if type(base.stall) ~= "table" then base.stall = { listings = {}, nextId = 1, sold = {}, bought = {} } end
	base.stall.listings = base.stall.listings or {}
	base.stall.sold = base.stall.sold or {}
	base.stall.bought = base.stall.bought or {}
	pd.v11 = base
	return true
end

return Core
