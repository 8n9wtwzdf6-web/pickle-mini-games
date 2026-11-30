--[[ ============================================================
  09_Progression  (Script)
  붙여넣는 곳 : ServerScriptService → Script, 이름 "09_Progression"  (08 뒤)

  V5 보완 — 영구 유닛 도감 · 덱 4칸 · 프로모션 코드 · 일일 임무 · 스테이지/난이도 · 전투 2배속
    · 소환으로 얻은 영웅 카드는 pd.cards 에 영구 보관되고 덱 4칸(pd.deck)에 장착된다
    · 웨이브가 시작될 때마다 Core.hooks.spawnDeck 이 장착 카드를 실제 유닛으로 소환한다
    · 코드(WELCOME · PALACE2026 · KING)는 pd.usedCodes 로 중복 수령을 막는다
    · 일일 임무 3종은 날짜가 바뀌면 초기화되고, 달성 후 1회만 수령된다
    · 스테이지는 적 체력·공격·보상 배수를 바꾼다 (PalaceShared.STAGES)
    · 전투 2배속은 GameSpeed2x 게임패스(id=0 → Studio 테스트 모드 무료)로 켠다
  저장은 05_Persistence 가 snapshot 에 담아 DataStore 에 쓴다.
  ============================================================ ]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = require(ReplicatedStorage:WaitForChild("PalaceShared"))
local Core = require(script.Parent:WaitForChild("PalaceCore"))

local IS_STUDIO = RunService:IsStudio()
local PROG = Core.getRemote(Shared.REMOTES.PROGRESS)

-- ---------------------------------------------------------------- 일일 임무
local function todayProg(pd)
	local t = Shared.todayKey()
	pd.missions = pd.missions or { date = t, prog = {}, claimed = {} }
	if pd.missions.date ~= t or type(pd.missions.prog) ~= "table" then
		pd.missions = { date = t, prog = {}, claimed = {} }
	end
	return pd.missions
end

-- 서버 전체 진행도 (코옵이므로 같은 서버 접속자 모두에게 적립)
local function bump(id, n)
	if not Shared.MISSION_BY_ID[id] then return end
	for _, player in ipairs(Players:GetPlayers()) do
		local pd = Core.getData(player)
		if pd then
			local m = todayProg(pd)
			m.prog[id] = (m.prog[id] or 0) + (n or 1)
		end
	end
end

local function reach(id, v)
	if not Shared.MISSION_BY_ID[id] then return end
	for _, player in ipairs(Players:GetPlayers()) do
		local pd = Core.getData(player)
		if pd then
			local m = todayProg(pd)
			if (m.prog[id] or 0) < v then m.prog[id] = v end
		end
	end
end

Core.progress.bump = bump
Core.progress.reach = reach

local function claimMission(pd, id)
	local def = Shared.MISSION_BY_ID[id]
	if not def then return { ok = false, reason = "unknown" } end
	local m = todayProg(pd)
	if m.claimed[id] then return { ok = false, reason = "claimed" } end
	if (m.prog[id] or 0) < def.goal then return { ok = false, reason = "unmet" } end
	m.claimed[id] = true
	pd.jade = math.floor((pd.jade or 0) + def.jade)
	return { ok = true, id = id, jade = def.jade }
end

-- ---------------------------------------------------------------- 덱
local function equip(pd, id)
	if not Shared.HERO_BY_ID[id] then return false, "unknown" end
	-- 보유하지 않은 카드는 장착할 수 없다 (테스트용으로는 보유 카드가 없으면 막는다)
	if type(pd.cards) ~= "table" or not pd.cards[id] then return false, "locked" end
	pd.deck = pd.deck or {}
	for _, v in ipairs(pd.deck) do
		if Shared.heroIdOf(v) == id then return false, "already" end
	end
	if #pd.deck >= Shared.deckSlotCount(pd) then table.remove(pd.deck, 1) end
	pd.deck[#pd.deck + 1] = id
	return true
end

local function unequip(pd, id)
	pd.deck = pd.deck or {}
	for i, v in ipairs(pd.deck) do
		if Shared.heroIdOf(v) == id then
			table.remove(pd.deck, i)
			return true
		end
	end
	return false
end

-- 장착 카드를 전장에 소환한다 (02 의 웨이브 시작에서 호출)
local function spawnDeck(player)
	local pd = player and Core.getData(player)
	if not pd or type(pd.deck) ~= "table" or #pd.deck == 0 then return 0 end
	if not Core.hooks.spawnUnit then return 0 end
	local px, pz = 0, 440
	local pos = Core.charPosition(player)
	if pos then px, pz = pos.X, pos.Z end
	local post = Core.postFor and Core.postFor(player)
	if post then px, pz = post.x, post.z end
	local n = #pd.deck
	local spawned = 0
	local syn = Shared.synBonus(pd.deck)
	for i, entry in ipairs(pd.deck) do
		local id = Shared.heroIdOf(entry)
		local hero = Shared.HERO_BY_ID[id]
		if hero then
			local owned = pd.cards and pd.cards[id]
			local ox = (i - (n + 1) / 2) * 9
			local u = Core.hooks.spawnUnit(hero.unitKind, px + ox, pz + 9, { x = px + ox, z = pz + 9 }, player)
			if u then
				local mul = Shared.heroMul(id, owned and owned.g)
				local t2 = {}
				for k, v in pairs(u.t) do t2[k] = v end
				t2.atk = (t2.atk or 10) * mul
				u.t = t2
				u.maxHp = math.floor((u.maxHp or 100) * mul)
				u.hp = u.maxHp
				u.elite = true
				u.card = id
				-- V6 위인: 전용 스킬을 달고 나온다 (cd 마다 자동 발동)
				local sk = Shared.heroSkillOf(id)
				if sk then
					u.skill = sk
					u.heroId = id
					u.skillCd = (4 + math.random() * 3) * (syn.cd or 1)
				end
				spawned = spawned + 1
				if Core.hooks.burst then Core.hooks.burst(u.x, 3, u.z, Color3.fromRGB(154, 216, 255), 10, 4) end
			end
		end
	end
	return spawned
end
Core.hooks.spawnDeck = spawnDeck

-- ---------------------------------------------------------------- 코드 · 스테이지 · 배속
local function redeem(pd, raw)
	pd.usedCodes = pd.usedCodes or {}
	local r = Shared.redeemCode(pd.usedCodes, raw)
	if r.ok then
		pd.jade = math.floor((pd.jade or 0) + r.jade)
		pd.money = (pd.money or 0) + r.gold
		-- V6: 장비 코드(GEAR2026)는 장비도 함께 지급한다
		local entry = Shared.CODES[r.code]
		if entry and entry.gear then
			r.gear = {}
			for _, gid in ipairs(entry.gear) do
				if Core.grantGear(pd, gid, true) then r.gear[#r.gear + 1] = gid end
			end
		end
		-- V8: HERO5 코드는 황금 5번째 칸을 열어 준다
		if entry and entry.slot5 then
			r.slot5 = Shared.unlockSlot5(pd, "code " .. tostring(r.code))
		end
	end
	return r
end

local function setStage(pd, id)
	if not Shared.STAGES[id] then return false end
	pd.stage = id
	Core.world.stage = id
	return true
end

local function canUseSpeed(pd)
	if IS_STUDIO then return true end
	local pass = Shared.GAMEPASSES.GameSpeed2x
	if (tonumber(pass.id) or 0) <= 0 then return true end   -- 아직 미발행이면 테스트 모드
	return pd and pd.passes and pd.passes.GameSpeed2x == true
end

local function setSpeed(pd, on)
	if on and not canUseSpeed(pd) then return false, "pass" end
	Core.world.speed = on and 2 or 1
	return true
end

-- ---------------------------------------------------------------- V6 장비 payload
local function gearPayload(pd)
	local g = Core.gearOf(pd)
	local owned, equipped = {}, {}
	for id, _ in pairs(g.owned) do
		local item = Shared.GEAR_BY_ID[id]
		if item then
			owned[#owned + 1] = {
				id = id, slot = item.slot, rarity = item.rarity, icon = item.icon,
				ko = item.ko, en = item.en,
				atk = item.atk or 0, rng = item.rng or 0, spd = item.spd or 0, crit = item.crit or 0,
				score = Shared.gearScore(item),
				exclusive = Shared.exclusiveBadge(id, pd.deck or {}, g.equipped) ~= nil,
			}
		end
	end
	table.sort(owned, function(a, b) return a.score > b.score end)
	for _, slot in ipairs(Shared.GEAR_SLOTS) do equipped[slot] = g.equipped[slot] end
	local totals = Shared.gearStatTotals(g.equipped)
	return {
		owned = owned, equipped = equipped, totals = totals,
		count = #owned, total = #Shared.GEAR,
		slots = Shared.GEAR_SLOTS,
	}
end

-- V8 병사 각성: 병사 카드 3장 + 옥패 300 → 무작위 위인
local function awaken(pd, id)
	local hero = Shared.HERO_BY_ID[id]
	if not hero or hero.skill then return { ok = false, reason = "not-soldier" } end
	local c = pd.cards and pd.cards[id]
	if not c or (c.n or 0) < Shared.AWAKEN.cards then return { ok = false, reason = "cards" } end
	if (pd.jade or 0) < Shared.AWAKEN.jade then return { ok = false, reason = "jade" } end
	local pool = Shared.awakenPool()
	if #pool == 0 then return { ok = false, reason = "pool" } end
	local pick = pool[math.random(1, #pool)]
	pd.jade = math.floor((pd.jade or 0) - Shared.AWAKEN.jade)
	c.n = (c.n or 0) - Shared.AWAKEN.cards
	if c.n <= 0 then
		pd.cards[id] = nil
		unequip(pd, id)
	end
	pd.cards[pick.id] = pd.cards[pick.id] or { n = 0, g = false }
	pd.cards[pick.id].n = (pd.cards[pick.id].n or 0) + 1
	if #(pd.deck or {}) < Shared.deckSlotCount(pd) then
		pd.deck = pd.deck or {}
		pd.deck[#pd.deck + 1] = pick.id
	end
	return { ok = true, from = id, hero = pick.id, cost = Shared.AWAKEN.jade, cards = Shared.AWAKEN.cards }
end

-- ---------------------------------------------------------------- 클라이언트 payload
local function payload(pd)
	local m = todayProg(pd)
	local cards = {}
	for id, c in pairs(pd.cards or {}) do
		local hero = Shared.HERO_BY_ID[id]
		if hero then
			local sk = Shared.heroSkillOf(id)
			cards[#cards + 1] = {
				id = id, tier = hero.tier, icon = hero.icon, unitKind = hero.unitKind,
				ko = hero.ko, en = hero.en, n = c.n or 1, g = c.g and true or false,
				mul = Shared.heroMul(id, c.g),
				skill = sk and sk.id or nil,
				skillKo = sk and sk.ko or nil, skillEn = sk and sk.en or nil,
				skillDescKo = sk and sk.descKo or nil, skillDescEn = sk and sk.descEn or nil,
				skillCd = sk and sk.cd or nil, skillIcon = sk and sk.icon or nil,
			}
		end
	end
	table.sort(cards, function(a, b) return a.id < b.id end)
	return {
		kind = "progress",
		gold = math.floor(pd.money or 0),
		jade = math.floor(pd.jade or 0),
		cards = cards,
		deck = pd.deck or {},
		usedCodes = pd.usedCodes or {},
		missions = { date = m.date, prog = m.prog, claimed = m.claimed },
		stage = pd.stage or "normal",
		bestStage = pd.bestStage or {},
		speed = Core.world.speed or 1,
		autoSkip = Core.world.autoSkip and true or false,
		wave = Core.world.wave,
		-- V6 4칸 장비
		gear = gearPayload(pd),
		heroBurstCd = math.max(0, math.ceil((Core.world.heroBurstCd or 0) - os.clock())),
		-- V8 황금 5번째 칸 · 인연 시너지 · 전용 장비 매칭 · 각성
		slot5 = pd.slot5 and true or false,
		slots = Shared.deckSlotCount(pd),
		slotMax = Shared.DECK_SLOT_MAX,
		slot5Code = Shared.SLOT5.code,
		synergies = Shared.synergyList(pd.deck or {}, "ko"),
		synergyListEn = Shared.synergyList(pd.deck or {}, "en"),
		synBonus = Shared.synBonus(pd.deck or {}),
		exclusive = Shared.exclusiveList(pd.deck or {}, Core.gearOf(pd).equipped, "ko"),
		exclusiveEn = Shared.exclusiveList(pd.deck or {}, Core.gearOf(pd).equipped, "en"),
		awakenable = Shared.awakenable(pd.cards),
		awaken = { cards = Shared.AWAKEN.cards, jade = Shared.AWAKEN.jade },
		heroes = Shared.HEROES,
		-- V9: 위인 레벨 · 1~5차 전직 · 환생 · 탑 · 모드
		heroJobs = (function()
			local out = {}
			for id, rec in pairs(pd.heroes or {}) do
				local lv = Shared.heroLevelFromXp(rec.xp or 0)
				local job = rec.job or 0
				local nextTier = Shared.heroNextTier(job)
				out[id] = { lv = lv, job = job, xp = rec.xp or 0,
					mul = Shared.heroJobMul(job),
					ko = Shared.heroJobLabel(job, "ko"), en = Shared.heroJobLabel(job, "en"),
					nextLv = nextTier and nextTier.lv or nil,
					canAdvance = nextTier ~= nil and lv >= nextTier.lv }
			end
			return out
		end)(),
		rebirths = pd.rebirths or 0,
		rebirthMul = Shared.rebirthMul(pd.rebirths or 0),
		towerFloor = pd.towerFloor or 0,
		mode = pd.mode or "battle",
	}
end

local function push(player)
	local pd = Core.getData(player)
	if pd then PROG:FireClient(player, payload(pd)) end
end

-- ---------------------------------------------------------------- 원격 액션
PROG.OnServerEvent:Connect(function(player, action, arg)
	if type(action) ~= "string" then return end
	local pd = Core.getData(player)
	if not pd then return end

	if action == "Info" then
		push(player)
	elseif action == "Equip" then
		equip(pd, tostring(arg or ""))
		push(player)
	elseif action == "Unequip" then
		unequip(pd, tostring(arg or ""))
		push(player)
	elseif action == "EquipGear" then
		local gid = tostring(arg or "")
		local ok = Core.equipGear(pd, gid)
		local item = Shared.GEAR_BY_ID[gid]
		if ok and item then Core.notify(player, "장비 장착 · " .. item.ko, "gold") end
		push(player)
	elseif action == "UnequipGear" then
		Core.unequipGear(pd, tostring(arg or ""))
		push(player)
	elseif action == "EquipBestGear" then
		local n = Core.equipBestGear(pd)
		Core.notify(player, n > 0 and ("최적 장착 완료 · " .. n .. "칸 교체") or "이미 최적 장비를 쓰고 있습니다",
			n > 0 and "gold" or "info")
		push(player)
	elseif action == "GearUnequipAll" then
		local n = Core.unequipAllGear(pd)
		Core.notify(player, n > 0 and "장비를 모두 해제했습니다" or "장착한 장비가 없습니다", "info")
		push(player)
	elseif action == "HeroBurst" then		local n, cd = Core.heroBurst(player)
		if n > 0 then
			Core.hooks.banner("위인 스킬!", ("%d명 위인 발동"):format(n), "wave")
			Core.notify(player, ("위인 스킬! %d명 발동"):format(n), "gold")
		elseif cd and cd > 0 then
			Core.notify(player, ("위인 스킬 대기 %d초"):format(cd), "warn")
		else
			Core.notify(player, "위인 유닛이 없습니다 — 덱에 위인을 넣으세요", "warn")
		end
		push(player)
	elseif action == "UnlockSlot" then
		if Shared.unlockSlot5(pd, "manual") then
			Core.notify(player, "황금 5번째 칸 해금! 덱 5명 출전", "gold")
			Core.hooks.banner("황금 칸 해금!", "덱 5번째 칸이 열렸습니다", "jackpot")
		else
			Core.notify(player, "이미 해금했습니다", "warn")
		end
		push(player)
	elseif action == "Awaken" then
		local ar = awaken(pd, tostring(arg or ""))
		if ar.ok then
			local h = Shared.HERO_BY_ID[ar.hero]
			Core.notify(player, ("각성! %s"):format(h and h.ko or ar.hero), "gold")
			Core.hooks.banner("위인 각성!", h and h.ko or ar.hero, "jackpot")
		elseif ar.reason == "jade" then
			Core.notify(player, "옥패가 부족합니다 (각성 300)", "warn")
		elseif ar.reason == "cards" then
			Core.notify(player, "병사 카드가 부족합니다", "warn")
		else
			Core.notify(player, "각성할 수 없습니다", "warn")
		end
		push(player)
	elseif action == "SummonDeck" then
		local n = spawnDeck(player)
		Core.notify(player, n > 0 and ("덱 소환! " .. n .. "기 출전") or "이미 전장에 있습니다", n > 0 and "gold" or "warn")
		push(player)
	elseif action == "Redeem" then
		local r = redeem(pd, tostring(arg or ""))
		if r.ok then
			Core.notify(player, ("코드 사용! 옥패 +%d · 금전 +%d"):format(r.jade, r.gold), "gold")
			Core.hooks.banner("코드 사용!", tostring(r.code) .. " · 옥패 +" .. r.jade, "jackpot")
			if r.slot5 then
				Core.notify(player, "황금 5번째 칸 해금! 덱 5명 출전", "gold")
				Core.hooks.banner("황금 칸 해금!", "덱 5번째 칸이 열렸습니다", "jackpot")
			end
		elseif r.reason == "used" then
			Core.notify(player, "이미 사용한 코드입니다", "warn")
		elseif r.reason == "empty" then
			Core.notify(player, "코드를 입력하세요", "warn")
		else
			Core.notify(player, "알 수 없는 코드입니다", "warn")
		end
		push(player)
	elseif action == "Claim" then
		local r = claimMission(pd, tostring(arg or ""))
		if r.ok then
			Core.notify(player, ("임무 달성! 옥패 +%d"):format(r.jade), "gold")
		elseif r.reason == "claimed" then
			Core.notify(player, "이미 받은 보상입니다", "warn")
		else
			Core.notify(player, "아직 달성하지 못했습니다", "warn")
		end
		push(player)
	elseif action == "Stage" then
		if setStage(pd, tostring(arg or "")) then
			local st = Shared.STAGES[pd.stage]
			Core.notify(player, ("스테이지 선택 · %s (보상 x%.1f)"):format(st.ko, st.gold), "gold")
		end
		push(player)
	elseif action == "Speed" then
		local ok = setSpeed(pd, arg == true or arg == "on")
		if not ok then Core.notify(player, "전투 2배속 게임패스가 필요합니다", "warn") end
		push(player)
	elseif action == "Auto" then
		Core.world.autoSkip = (arg == true or arg == "on")
		push(player)
	end
end)

-- ---------------------------------------------------------------- 접속
local function onPlayerAdded(player)
	task.spawn(function()
		for _ = 1, 80 do
			if Core.playerData[player] then break end
			task.wait(0.1)
		end
		if not player.Parent then return end
		local pd = Core.getData(player)
		if not pd then return end
		todayProg(pd)
		if pd.stage and Shared.STAGES[pd.stage] then Core.world.stage = pd.stage end
		push(player)
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do onPlayerAdded(player) end

-- 테스트용 노출
Core.progression = {
	equip = equip,
	unequip = unequip,
	gearPayload = gearPayload,
	redeem = redeem,
	claimMission = claimMission,
	spawnDeck = spawnDeck,
	setStage = setStage,
	setSpeed = setSpeed,
	payload = payload,
	bump = bump,
	reach = reach,
	todayProg = todayProg,
	awaken = awaken,
}

print("[PalaceDefense] 09_Progression 시작 — 도감·덱·코드·임무·스테이지 (Studio: " .. tostring(IS_STUDIO) .. ")")
