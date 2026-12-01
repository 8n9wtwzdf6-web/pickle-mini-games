--[[ ============================================================
  12_V10Progression  (Script)
  붙여넣는 곳 : ServerScriptService → Script, 이름 "12_V10Progression"  (11 뒤)

  궁궐 디펜스 V10 — 거상 RPG 확장
    · 5직업 (무사·신궁·도사·암살자·창기병) 선택/전환 · 직업별 스킬 트리
    · Lv.1~200 캐릭터 성장 (처치 경험치 · 경험치 버프 중첩 +50%) · Lv.50 신규 패스
    · 테마 사냥터 5종 (경험치/금전/보석 배율 · 조명 · 몬스터 풀)
    · 장비 1~50성 강화 (실패해도 별 유지 · 옥패 보호 강화 +25%)
    · 4색 보석 홈 2칸 장착 · 3개 합성 → 상위 등급
    · 사방신 펫 4종 (레벨 해금 · 오라 · 망토)
    · 30일 출석부 · 옥패 5종 패키지(Developer Product) · AI 자동사냥/무한패스(오프라인 12시간)
    · 자동 일일 퀘스트
  저장은 Core.v10SaveInto / v10ApplyFrom 이 DataStore 저장본에 담는다 (05_Persistence).
  ============================================================ ]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local RunService = game:GetService("RunService")

local Shared = require(ReplicatedStorage:WaitForChild("PalaceShared"))
local Core = require(script.Parent:WaitForChild("PalaceCore"))

local V10 = Shared.V10
local REMOTE = Core.getRemote(Shared.REMOTES.V10)
local IS_STUDIO = RunService:IsStudio()
local function clamp(v, lo, hi)
	v = tonumber(v) or lo
	if v < lo then return lo end
	if v > hi then return hi end
	return v
end

-- ---------------------------------------------------------------- 상태 접근
local function st(pd)
	if type(pd.v10) ~= "table" then pd.v10 = V10.newState() end
	local s = pd.v10
	if type(s.skillLv) ~= "table" then s.skillLv = {} end
	if type(s.enhance) ~= "table" then s.enhance = {} end
	if type(s.sockets) ~= "table" then s.sockets = {} end
	if type(s.gems) ~= "table" then s.gems = {} end
	if type(s.pets) ~= "table" then s.pets = {} end
	if type(s.own) ~= "table" then s.own = { aihunt = false, aipass = false } end
	if type(s.buffs) ~= "table" then s.buffs = { cardUntil = 0, hotUntil = 0 } end
	if type(s.attend) ~= "table" then s.attend = { total = 0, last = "", streak = 0 } end
	if type(s.passClaimed) ~= "table" then s.passClaimed = {} end
	if type(s.quests) ~= "table" then s.quests = { date = "", kills = 0, enh = 0, waves = 0, claimed = {} } end
	if not V10.JOB_BY_ID[s.job] then s.job = "warrior" end
	if not V10.ZONE_BY_ID[s.zone] then s.zone = "z1" end
	s.lv = V10.levelFromXp(s.xp or 0)
	return s
end

local function dayKey(t)
	local d = t or os.time()
	return os.date("%Y-%m-%d", d)
end

local function zoneDef(s) return V10.ZONE_BY_ID[s.zone] or V10.ZONES[1] end

-- ---------------------------------------------------------------- 경험치
local function addXp(player, pd, amount)
	local s = st(pd)
	amount = math.max(0, tonumber(amount) or 0)
	if amount <= 0 then return { lv = s.lv, up = false, gained = 0 } end
	local mul = 1 + V10.buffPct(s.buffs, os.time()) / 100
	local gained = math.max(1, math.floor(amount * mul + 0.5))
	local before = s.lv
	s.xp = (s.xp or 0) + gained
	local after = V10.levelFromXp(s.xp)
	if after > before then
		s.sp = (s.sp or 0) + (after - before) * 2
		Core.getRemote(Shared.REMOTES.BANNER):FireClient(player,
			"Lv." .. after, "🎉 Lv." .. after .. " · 스킬 포인트 +" .. ((after - before) * 2), "rank")
		if before < 50 and after >= 50 then
			Core.getRemote(Shared.REMOTES.BANNER):FireClient(player, "Lv.50 신규 패스", "Lv.50 패스 보상이 열렸습니다", "rank")
		end
	end
	s.lv = after
	return { lv = after, up = after > before, gained = gained }
end

-- 02_EconomyAndDefense 의 적 처치에서 호출된다
local function v10Kill(pd, e)
	local s = st(pd)
	local z = zoneDef(s)
	local base = (e and e.t and e.t.exp) or 8
	local xp = math.floor(base * 5 * z.xpMul)
	local r = addXp(nil, pd, xp)
	s.totalKills = (s.totalKills or 0) + 1
	s.quests = s.quests or { date = dayKey(), kills = 0, enh = 0, waves = 0, claimed = {} }
	if (s.quests.date or "") ~= dayKey() then s.quests = { date = dayKey(), kills = 0, enh = 0, waves = 0, claimed = {} } end
	s.quests.kills = (s.quests.kills or 0) + 1
	local drop = nil
	if math.random() < 0.05 * z.dropMul then
		local t = V10.GEM_TYPES[math.random(1, #V10.GEM_TYPES)].id
		local roll = math.random()
		local g = (roll < 0.12 * z.dropMul) and 3 or (roll < 0.4 and 2 or 1)
		s.gems[t] = s.gems[t] or {}
		s.gems[t][g] = (s.gems[t][g] or 0) + 1
		drop = { t = t, g = g }
	end
	return { xp = r.gained, lv = r.lv, up = r.up, drop = drop }
end
Core.progress.v10Kill = function(pd, e) return v10Kill(pd, e) end

-- 웨이브 클리어 (02 가 Core.progress.v10Wave 를 부르면 퀘스트 진행)
Core.progress.v10Wave = function(pd, wave)
	local s = st(pd)
	if (s.quests.date or "") ~= dayKey() then s.quests = { date = dayKey(), kills = 0, enh = 0, waves = 0, claimed = {} } end
	s.quests.waves = (s.quests.waves or 0) + 1
	return s.quests.waves
end

-- ---------------------------------------------------------------- 보석 헬퍼
local function gemCount(s, t, g)
	local row = s.gems[t]
	return row and (row[g] or 0) or 0
end
local function gemAdd(s, t, g, n)
	s.gems[t] = s.gems[t] or {}
	s.gems[t][g] = math.max(0, (s.gems[t][g] or 0) + n)
end
local function socketsOf(s, gearId)
	s.sockets[gearId] = s.sockets[gearId] or {}
	return s.sockets[gearId]
end
local function starsOf(s, gearId)
	return clamp((s.enhance or {})[gearId] or 0, 0, V10.ENHANCE_MAX)
end

-- ---------------------------------------------------------------- 강화
local function enhance(pd, gearId, safe)
	local s = st(pd)
	local g = Core.gearOf(pd)
	if not g.owned[gearId] then return { ok = false, reason = "gear" } end
	local item = Shared.GEAR_BY_ID[gearId]
	local stars = starsOf(s, gearId)
	if stars >= V10.ENHANCE_MAX then return { ok = false, reason = "max", stars = stars } end
	local cost = V10.enhanceCost(stars, item and item.rarity or "common")
	if (pd.money or 0) < cost then return { ok = false, reason = "gold", need = cost, gold = math.floor(pd.money or 0) } end
	if safe and (pd.jade or 0) < 20 then return { ok = false, reason = "jade", need = 20, jade = math.floor(pd.jade or 0) } end
	local chance = math.min(0.98, V10.enhanceChance(stars) + (safe and 0.25 or 0))
	Core.spend(pd, { money = cost, wood = 0, stone = 0 })
	if safe then pd.jade = math.floor((pd.jade or 0) - 20) end
	s.enhance[gearId] = stars
	local success = math.random() < chance
	if success then s.enhance[gearId] = stars + 1 end
	s.quests = s.quests or { date = dayKey(), kills = 0, enh = 0, waves = 0, claimed = {} }
	if (s.quests.date or "") ~= dayKey() then s.quests = { date = dayKey(), kills = 0, enh = 0, waves = 0, claimed = {} } end
	s.quests.enh = (s.quests.enh or 0) + 1
	local bonus = V10.starBonus(s.enhance[gearId])
	return { ok = true, id = gearId, success = success, stars = s.enhance[gearId], before = stars,
		chance = chance, gold = cost, jade = safe and 20 or 0, tier = bonus.tier, atkPct = bonus.atkPct }
end

-- ---------------------------------------------------------------- 스킬
local function skillState(s, job)
	local out = {}
	for _, node in ipairs(V10.SKILL_TREES[job] or {}) do
		local lv = s.skillLv[node.id] or 0
		out[#out + 1] = {
			id = node.id, kind = node.kind, lv = lv, max = node.max, reqLv = node.lv,
			ko = node.ko, en = node.en, descKo = node.descKo, descEn = node.descEn,
			unlocked = (s.lv or 1) >= node.lv, maxed = lv >= node.max,
			canLearn = (s.lv or 1) >= node.lv and lv < node.max and (s.sp or 0) > 0,
		}
	end
	return out
end

local function learn(pd, nodeId)
	local s = st(pd)
	local node = nil
	for _, n in ipairs(V10.SKILL_TREES[s.job] or {}) do if n.id == nodeId then node = n end end
	if not node then return { ok = false, reason = "unknown" } end
	local lv = s.skillLv[nodeId] or 0
	if (s.lv or 1) < node.lv then return { ok = false, reason = "level", need = node.lv, lv = s.lv } end
	if lv >= node.max then return { ok = false, reason = "max" } end
	if (s.sp or 0) < 1 then return { ok = false, reason = "sp", sp = s.sp or 0 } end
	s.sp = s.sp - 1
	s.skillLv[nodeId] = lv + 1
	return { ok = true, id = nodeId, lv = lv + 1, max = node.max, sp = s.sp }
end

-- ---------------------------------------------------------------- 액티브 스킬 발동
local function castSkill(player, pd, nodeId)
	local s = st(pd)
	local node = nil
	for _, n in ipairs(V10.SKILL_TREES[s.job] or {}) do
		if n.id == nodeId then node = n end
	end
	if not node or node.kind ~= "active" then return { ok = false, reason = "unknown" } end
	local lv = s.skillLv[nodeId] or 0
	if lv <= 0 then return { ok = false, reason = "locked" } end
	local mods = V10.mods(s)
	local dmg = (node.eff.dmg or 180) * (1 + (lv - 1) * 0.2) * mods.atkMul
	local hits = 0
	if Core.hooks.damageEnemiesInRadius then
		local pos = Core.charPosition(player)
		if pos then
			hits = Core.hooks.damageEnemiesInRadius(pos, 34 * mods.rngMul, dmg, player) or 0
		end
	end
	if Core.hooks.burst then
		local pos = Core.charPosition(player)
		if pos then Core.hooks.burst(pos.X, pos.Y + 3, pos.Z, Color3.fromRGB(255, 214, 112), 22, 9) end
	end
	return { ok = true, id = nodeId, hits = hits, dmg = math.floor(dmg) }
end

-- ---------------------------------------------------------------- 사냥터
local function setZone(player, pd, zoneId)
	local s = st(pd)
	local z = V10.ZONE_BY_ID[zoneId]
	if not z then return { ok = false, reason = "unknown" } end
	if (s.lv or 1) < z.lvMin then return { ok = false, reason = "level", need = z.lvMin, lv = s.lv } end
	s.zone = zoneId
	Core.world.v10zone = zoneId
	Core.notify(player, "사냥터 이동 · " .. z.ko .. " (EXP x" .. z.xpMul .. ")", "gold")
	local detail = { zone = zoneId, light = z.light, tint = z.tint }
	Core.getRemote(Shared.REMOTES.BANNER):FireClient(player, z.ko, "테마 사냥터 · 경험치 x" .. z.xpMul, "zone")
	return { ok = true, zone = zoneId, ko = z.ko, en = z.en, xpMul = z.xpMul, light = z.light, tint = z.tint }
end

-- ---------------------------------------------------------------- 출석
local function attendView(s)
	local total = tonumber((s.attend or {}).total) or 0
	local grid = {}
	for i, r in ipairs(V10.ATTENDANCE) do
		grid[#grid + 1] = { d = r.d, kind = r.kind, n = r.n, gem = r.gem, milestone = r.milestone and true or false,
			claimed = i <= ((total - 1) % 30), today = (i == ((total % 30) + 1)) }
	end
	return { total = total, streak = (s.attend or {}).streak or 0, today = dayKey(), grid = grid,
		claimedToday = ((s.attend or {}).last == dayKey()), day = (total % 30) + 1 }
end

local function claimAttend(player, pd)
	local s = st(pd)
	if s.attend.last == dayKey() then return { ok = false, reason = "done", day = (s.attend.total or 0) % 30 + 1 } end
	local idx = ((s.attend.total or 0) % 30) + 1
	local r = V10.ATTENDANCE[idx]
	if r.kind == "gold" then pd.money = (pd.money or 0) + r.n
	elseif r.kind == "jade" then pd.jade = math.floor((pd.jade or 0) + r.n)
	elseif r.kind == "xp" then addXp(player, pd, r.n)
	elseif r.kind == "gem" then gemAdd(s, r.gem, r.n, 1) end
	s.attend.total = (s.attend.total or 0) + 1
	s.attend.last = dayKey()
	s.attend.streak = (s.attend.streak or 0) + 1
	return { ok = true, day = r.d, kind = r.kind, n = r.n, gem = r.gem, streak = s.attend.streak, milestone = r.milestone and true or false }
end

-- ---------------------------------------------------------------- 버프 · AI
local function buyBuff(pd, buffId)
	local s = st(pd)
	local b = V10.BUFF_BY_ID[buffId]
	if not b then return { ok = false, reason = "unknown" } end
	if (pd.jade or 0) < b.jade then return { ok = false, reason = "jade", need = b.jade, jade = math.floor(pd.jade or 0) } end
	pd.jade = math.floor(pd.jade - b.jade)
	local now = os.time()
	local key = b.kind == "card" and "cardUntil" or "hotUntil"
	local base = math.max(now, s.buffs[key] or 0)
	s.buffs[key] = base + b.hours * 3600
	return { ok = true, id = buffId, kind = b.kind, until_ = s.buffs[key], total = V10.buffPct(s.buffs, now) }
end

local function buyAi(pd, itemId)
	local s = st(pd)
	local item = V10.AI_BY_ID[itemId]
	if not item then return { ok = false, reason = "unknown" } end
	if s.own[itemId] then return { ok = false, reason = "owned" } end
	if (pd.jade or 0) < item.jade then return { ok = false, reason = "jade", need = item.jade } end
	pd.jade = math.floor(pd.jade - item.jade)
	s.own[itemId] = true
	if itemId == "aihunt" then s.autoHunt = true end
	return { ok = true, id = itemId, owned = true, autoHunt = s.autoHunt and true or false }
end

local function collectOffline(player, pd)
	local s = st(pd)
	local r = V10.offlineReward({ lastLogoutAt = s.lastLogoutAt, aipass = s.own.aipass, lv = s.lv, zone = s.zone }, os.time())
	if not r.ok then return r end
	pd.money = (pd.money or 0) + r.gold
	addXp(player, pd, r.xp)
	local got = {}
	for i = 1, r.gems do
		local t = V10.GEM_ORDER[((i - 1) % #V10.GEM_ORDER) + 1]
		gemAdd(s, t, 1 + (i % 2), 1)
		got[#got + 1] = t
	end
	s.lastLogoutAt = os.time()
	return { ok = true, xp = r.xp, gold = r.gold, gems = got, hours = r.hours }
end

-- ---------------------------------------------------------------- 퀘스트 · 패스
local function questView(s)
	if (s.quests.date or "") ~= dayKey() then
		s.quests = { date = dayKey(), kills = 0, enh = 0, waves = 0, claimed = {} }
	end
	local prog = { q_kill = s.quests.kills or 0, q_enh = s.quests.enh or 0, q_wave = s.quests.waves or 0 }
	local out = {}
	for _, q in ipairs(V10.QUESTS) do
		local cur = math.min(q.goal, prog[q.id] or 0)
		out[#out + 1] = { id = q.id, ko = q.ko, en = q.en, goal = q.goal, cur = cur, done = cur >= q.goal,
			claimed = (s.quests.claimed[q.id] == true), gold = q.gold, jade = q.jade }
	end
	return { date = s.quests.date, list = out }
end

local function claimQuest(pd, id)
	local s = st(pd)
	local view = questView(s)
	for _, row in ipairs(view.list) do
		if row.id == id then
			if row.claimed then return { ok = false, reason = "claimed" } end
			if not row.done then return { ok = false, reason = "progress", cur = row.cur, need = row.goal } end
			s.quests.claimed[id] = true
			pd.money = (pd.money or 0) + row.gold
			pd.jade = math.floor((pd.jade or 0) + row.jade)
			return { ok = true, id = id, gold = row.gold, jade = row.jade }
		end
	end
	return { ok = false, reason = "unknown" }
end

local function passView(s)
	local rows = {}
	local nextLv = 0
	for _, r in ipairs(V10.PASS50) do
		rows[#rows + 1] = { lv = r.lv, jade = r.jade, gold = r.gold, gem = r.gem, big = r.big and true or false,
			unlocked = (s.lv or 1) >= r.lv, claimed = s.passClaimed[r.lv] == true }
		if not nextLv and (s.lv or 1) < r.lv then nextLv = r.lv end
	end
	return { lv = s.lv or 1, rows = rows, nextLv = nextLv }
end

local function claimPass(player, pd, lv)
	local s = st(pd)
	local row = nil
	for _, r in ipairs(V10.PASS50) do if r.lv == lv then row = r end end
	if not row then return { ok = false, reason = "unknown" } end
	if (s.lv or 1) < row.lv then return { ok = false, reason = "level", need = row.lv, lv = s.lv } end
	if s.passClaimed[lv] then return { ok = false, reason = "claimed" } end
	s.passClaimed[lv] = true
	pd.jade = math.floor((pd.jade or 0) + row.jade)
	pd.money = (pd.money or 0) + row.gold
	if row.gem then gemAdd(s, row.gem.t, row.gem.g, 1) end
	if row.big then
		Core.getRemote(Shared.REMOTES.BANNER):FireClient(player, "Lv.50 패스 완주!", "옥패 +" .. row.jade .. " · 5등급 보석", "jackpot")
	end
	return { ok = true, lv = lv, jade = row.jade, gold = row.gold, gem = row.gem }
end

-- ---------------------------------------------------------------- 패키지 지급
local function grantPackage(player, pd, packageId, viaReceipt)
	local p = V10.PACKAGE_BY_ID[packageId]
	if not p then return { ok = false, reason = "unknown" } end
	local add = p.jade + (p.bonus or 0)
	pd.jade = math.floor((pd.jade or 0) + add)
	Core.notify(player, "💠 " .. p.ko .. " 지급 · +" .. add .. " 옥패", "gold")
	return { ok = true, id = packageId, added = add, jade = math.floor(pd.jade or 0), test = not viaReceipt }
end

local function promptPackage(player, packageId)
	local p = V10.PACKAGE_BY_ID[packageId]
	if not p then return end
	local pid = tonumber(p.productId) or 0
	if pid <= 0 then
		-- 아직 Developer Product ID 미발행: Studio 테스트에서는 바로 지급, 라이브에서는 안내만
		local pd = Core.getData(player)
		if IS_STUDIO and pd then grantPackage(player, pd, packageId, false) end
		if not IS_STUDIO then
			Core.notify(player, "이 상품은 아직 발행 전입니다 (Creator Hub 에서 Developer Product ID 를 넣어 주세요)", "warn")
		end
		return
	end
	local ok = pcall(function()
		MarketplaceService:PromptProductPurchase(player, pid)
	end)
	if not ok then
		Core.notify(player, "상점을 열 수 없습니다", "warn")
	end
end

-- ---------------------------------------------------------------- payload
local function payload(pd)
	local s = st(pd)
	local mods = V10.mods(s)
	local g = Core.gearOf(pd)
	local owned = {}
	for id, v in pairs(g.owned) do
		if v then
			local item = Shared.GEAR_BY_ID[id]
			if item then
				owned[#owned + 1] = {
					id = id, slot = item.slot, rarity = item.rarity, icon = item.icon,
					ko = item.ko, en = item.en, rarityKo = Shared.GEAR_RARITY[item.rarity] and Shared.GEAR_RARITY[item.rarity].ko or "",
					rarityEn = Shared.GEAR_RARITY[item.rarity] and Shared.GEAR_RARITY[item.rarity].en or "",
					stars = starsOf(s, id), sockets = socketsOf(s, id),
					cost = V10.enhanceCost(starsOf(s, id), item.rarity),
					chance = V10.enhanceChance(starsOf(s, id)),
					equipped = g.equipped[item.slot] == id,
				}
			end
		end
	end
	table.sort(owned, function(a, b) return a.id < b.id end)
	local gemRows = {}
	for _, t in ipairs(V10.GEM_TYPES) do
		local row = { id = t.id, ko = t.ko, en = t.en, icon = t.icon, statKo = t.statKo, statEn = t.statEn, grades = {} }
		for g2 = 1, 5 do
			row.grades[#row.grades + 1] = { g = g2, n = gemCount(s, t.id, g2), value = V10.gemValue(t.id, g2) }
		end
		gemRows[#gemRows + 1] = row
	end
	local pets = {}
	for _, p in ipairs(V10.PETS) do
		pets[#pets + 1] = { id = p.id, ko = p.ko, en = p.en, icon = p.icon, tierKo = p.tierKo, tierEn = p.tierEn,
			lvReq = p.lvReq, lv = clamp(s.pets[p.id] or 1, 1, V10.PET_MAX_LV),
			unlocked = (s.lv or 1) >= p.lvReq, active = (s.pet == p.id),
			auraKo = p.auraKo, auraEn = p.auraEn, color = p.color,
			upGold = math.floor(1200 * (s.pets[p.id] or 1) * (1 + (s.pets[p.id] or 1) * 0.12)),
			upJade = 12 + (s.pets[p.id] or 1) * 2 }
	end
	local packs = {}
	for _, p in ipairs(V10.PACKAGES) do
		packs[#packs + 1] = { id = p.id, ko = p.ko, en = p.en, icon = p.icon, jade = p.jade, bonus = p.bonus,
			robux = p.robux, best = p.best and true or false, productId = p.productId }
	end
	local zoneRows = {}
	for _, z in ipairs(V10.ZONES) do
		zoneRows[#zoneRows + 1] = { id = z.id, ko = z.ko, en = z.en, icon = z.icon, lvMin = z.lvMin, lvMax = z.lvMax,
			xpMul = z.xpMul, goldMul = z.goldMul, dropMul = z.dropMul, light = z.light, tint = z.tint,
			descKo = z.descKo, descEn = z.descEn, current = (s.zone == z.id),
			unlocked = (s.lv or 1) >= z.lvMin, need = math.max(0, z.lvMin - (s.lv or 1)) }
	end
	return {
		kind = "v10",
		job = s.job, jobKo = V10.jobName(s.job, "ko"), jobEn = V10.jobName(s.job, "en"),
		lv = s.lv or 1, cap = V10.LEVEL_CAP, xp = s.xp or 0,
		need = V10.xpNeed((s.lv or 1) + 1), sp = s.sp or 0,
		zone = s.zone, zones = zoneRows,
		jobs = (function()
			local out = {}
			for _, j in ipairs(V10.JOBS) do
				out[#out + 1] = { id = j.id, ko = j.ko, en = j.en, icon = j.icon, atk = j.atk, hp = j.hp,
					spd = j.spd, crit = j.crit, rng = j.rng, weapon = j.weapon, tagKo = j.tagKo, tagEn = j.tagEn,
					descKo = j.descKo, descEn = j.descEn, current = (s.job == j.id) }
			end
			return out
		end)(),
		skills = skillState(s, s.job),
		enhance = s.enhance, gear = { owned = owned, equipped = g.equipped },
		gems = gemRows, sockets = s.sockets, socketMax = V10.SOCKETS_PER_GEAR,
		pets = pets, pet = s.pet, cape = { lv = clamp(s.cape or 1, 1, 10),
			tier = V10.capeTier(s.cape or 1), atkPct = (s.cape or 1) * 2, hpPct = (s.cape or 1) * 1,
			upGold = 2000 * (s.cape or 1), upJade = 10 * (s.cape or 1) },
		attend = attendView(s),
		buffs = { pct = V10.buffPct(s.buffs, os.time()), list = (function()
			local out = {}
			for _, b in ipairs(V10.XP_BUFFS) do
				local until_ = b.kind == "card" and s.buffs.cardUntil or s.buffs.hotUntil
				out[#out + 1] = { id = b.id, ko = b.ko, en = b.en, icon = b.icon, pct = b.pct, jade = b.jade,
					active = (until_ or 0) > os.time(), left = math.max(0, (until_ or 0) - os.time()) }
			end
			return out
		end)(), cap = V10.XP_BUFF_CAP },
		ai = { autoHunt = (s.autoHunt and s.own.aihunt) and true or false, owned = s.own.aihunt and true or false,
			pass = s.own.aipass and true or false,
			offline = V10.offlineReward({ lastLogoutAt = s.lastLogoutAt, aipass = s.own.aipass, lv = s.lv, zone = s.zone }, os.time()),
			items = V10.AI_ITEMS },
		quests = questView(s),
		pass50 = passView(s),
		packs = packs,
		mods = mods,
		money = math.floor(pd.money or 0), jade = math.floor(pd.jade or 0),
	}
end

local function push(player)
	local pd = Core.getData(player)
	if not pd then return end
	REMOTE:FireClient(player, payload(pd))
end

-- ---------------------------------------------------------------- 원격 액션
REMOTE.OnServerEvent:Connect(function(player, action, a, b, c)
	if type(action) ~= "string" then return end
	local pd = Core.getData(player)
	if not pd then return end
	local s = st(pd)
	local out = nil

	if action == "Info" then
		push(player)
		return
	elseif action == "Job" then
		local id = tostring(a or "")
		if V10.JOB_BY_ID[id] then
			s.job = id
			Core.notify(player, "직업 변경 · " .. V10.jobName(id, "ko"), "gold")
			out = { ok = true, job = id }
		end
	elseif action == "Learn" then
		out = learn(pd, tostring(a or ""))
	elseif action == "ResetSkills" then
		if (pd.jade or 0) < 100 then out = { ok = false, reason = "jade", need = 100 }
		else
			pd.jade = math.floor(pd.jade - 100)
			local refund = 0
			for _, lv in pairs(s.skillLv) do refund = refund + lv end
			s.skillLv = {}
			s.sp = (s.sp or 0) + refund
			out = { ok = true, refund = refund, sp = s.sp }
		end
	elseif action == "Zone" then
		out = setZone(player, pd, tostring(a or ""))
	elseif action == "Enhance" then
		out = enhance(pd, tostring(a or ""), false)
	elseif action == "EnhanceSafe" then
		out = enhance(pd, tostring(a or ""), true)
	elseif action == "Socket" then
		local gearId, gemType, grade = tostring(a or ""), tostring(b or ""), clamp(tonumber(c) or 1, 1, 5)
		if not Shared.GEAR_BY_ID[gearId] or not V10.GEM_BY_ID[gemType] then
			out = { ok = false, reason = "unknown" }
		elseif gemCount(s, gemType, grade) <= 0 then
			out = { ok = false, reason = "none" }
		elseif #socketsOf(s, gearId) >= V10.SOCKETS_PER_GEAR then
			out = { ok = false, reason = "full" }
		else
			gemAdd(s, gemType, grade, -1)
			table.insert(socketsOf(s, gearId), { t = gemType, g = grade })
			out = { ok = true, sockets = s.sockets[gearId] }
		end
	elseif action == "Unsocket" then
		local gearId, idx = tostring(a or ""), tonumber(b) or 1
		local socks = socketsOf(s, gearId)
		local gem = socks[idx]
		if not gem then out = { ok = false, reason = "empty" }
		else
			table.remove(socks, idx)
			gemAdd(s, gem.t, gem.g, 1)
			out = { ok = true, sockets = socks, back = gem }
		end
	elseif action == "Synth" then
		local gemType, grade = tostring(a or ""), clamp(tonumber(b) or 1, 1, 5)
		if grade >= 5 then out = { ok = false, reason = "max" }
		elseif not V10.gemSynth(gemCount(s, gemType, grade)) then out = { ok = false, reason = "mats", have = gemCount(s, gemType, grade) }
		else
			gemAdd(s, gemType, grade, -3)
			gemAdd(s, gemType, grade + 1, 1)
			out = { ok = true, to = grade + 1, have = gemCount(s, gemType, grade + 1) }
		end
	elseif action == "Pet" then
		local id = tostring(a or "")
		local p = V10.PET_BY_ID[id]
		if not p then out = { ok = false, reason = "unknown" }
		elseif (s.lv or 1) < p.lvReq then out = { ok = false, reason = "level", need = p.lvReq }
		else
			s.pet = id
			s.pets[id] = s.pets[id] or 1
			out = { ok = true, pet = id, lv = s.pets[id] }
		end
	elseif action == "PetUp" then
		local id = tostring(a or "")
		local p = V10.PET_BY_ID[id]
		local lv = clamp((s.pets or {})[id] or 1, 1, V10.PET_MAX_LV)
		if not p then out = { ok = false, reason = "unknown" }
		elseif (s.lv or 1) < p.lvReq then out = { ok = false, reason = "level", need = p.lvReq }
		elseif lv >= V10.PET_MAX_LV then out = { ok = false, reason = "max" }
		else
			local gold = math.floor(1200 * lv * (1 + lv * 0.12))
			local jade = 12 + lv * 2
			if (pd.money or 0) < gold then out = { ok = false, reason = "gold", need = gold }
			elseif (pd.jade or 0) < jade then out = { ok = false, reason = "jade", need = jade }
			else
				Core.spend(pd, { money = gold, wood = 0, stone = 0 })
				pd.jade = math.floor(pd.jade - jade)
				s.pets[id] = lv + 1
				out = { ok = true, pet = id, lv = lv + 1, aura = V10.petAura(id, lv + 1) }
			end
		end
	elseif action == "CapeUp" then
		local lv = clamp(s.cape or 1, 1, 10)
		if lv >= 10 then out = { ok = false, reason = "max" }
		else
			local gold, jade = 2000 * lv, 10 * lv
			if (pd.money or 0) < gold then out = { ok = false, reason = "gold", need = gold }
			elseif (pd.jade or 0) < jade then out = { ok = false, reason = "jade", need = jade }
			else
				Core.spend(pd, { money = gold, wood = 0, stone = 0 })
				pd.jade = math.floor(pd.jade - jade)
				s.cape = lv + 1
				out = { ok = true, lv = lv + 1, tier = V10.capeTier(lv + 1) }
			end
		end
	elseif action == "Attend" then
		out = claimAttend(player, pd)
	elseif action == "BuyBuff" then
		out = buyBuff(pd, tostring(a or ""))
	elseif action == "BuyAi" then
		out = buyAi(pd, tostring(a or ""))
	elseif action == "AutoHunt" then
		if not s.own.aihunt then out = { ok = false, reason = "owned" }
		else
			s.autoHunt = (a == true or a == "true")
			out = { ok = true, autoHunt = s.autoHunt }
		end
	elseif action == "Offline" then
		out = collectOffline(player, pd)
	elseif action == "MarkLogout" then
		s.lastLogoutAt = os.time()
		out = { ok = true, at = s.lastLogoutAt }
	elseif action == "QuestClaim" then
		out = claimQuest(pd, tostring(a or ""))
	elseif action == "PassClaim" then
		out = claimPass(player, pd, tonumber(a) or 0)
	elseif action == "BuyPackage" then
		promptPackage(player, tostring(a or ""))
		out = { ok = true, prompted = true }
	elseif action == "CastSkill" then
		out = castSkill(player, pd, tostring(a or ""))
	elseif action == "Reset" then
		pd.v10 = V10.newState()
		out = { ok = true, reset = true }
	end

	if out then
		out.action = action
		REMOTE:FireClient(player, { kind = "v10Result", result = out, state = payload(pd) })
	end
end)

-- ---------------------------------------------------------------- AI 자동사냥 (서버 루프)
-- 무한패스/자동사냥권을 가진 플레이어는 서버가 대신 웨이브를 이어 간다.
task.spawn(function()
	while true do
		task.wait(3)
		for _, player in ipairs(Players:GetPlayers()) do
			local pd = Core.playerData[player]
			if pd and type(pd.v10) == "table" then
				local s = pd.v10
				if s.own and s.own.aihunt and s.autoHunt then
					local alive = 0
					for _, e in ipairs(Core.enemies or {}) do
						if not e.dead then alive = alive + 1 break end
					end
					if alive == 0 and not Core.world.waveOn and (Core.world.wave or 0) < 60 then
						if Core.startWave then Core.startWave(nil) end
					end
				end
			end
		end
	end
end)

-- ---------------------------------------------------------------- 접속/종료
local function onJoin(player)
	task.wait(3)
	local pd = Core.getData(player)
	if not pd then return end
	local s = st(pd)
	-- 오프라인 보상이 쌓였으면 접속 시 알린다
	local r = V10.offlineReward({ lastLogoutAt = s.lastLogoutAt, aipass = s.own.aipass, lv = s.lv, zone = s.zone }, os.time())
	if r.ok then
		Core.notify(player, "🌙 오프라인 사냥 보상이 쌓였습니다 · " .. r.hours .. "시간치", "gold")
	end
	push(player)
end

Players.PlayerAdded:Connect(onJoin)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(onJoin, p) end

Players.PlayerRemoving:Connect(function(player)
	local pd = Core.getData(player)
	if pd and type(pd.v10) == "table" then
		pd.v10.lastLogoutAt = os.time()
	end
end)

-- 클라이언트가 준비되면 한 번 보내 준다
task.spawn(function()
	while true do
		task.wait(30)
		for _, player in ipairs(Players:GetPlayers()) do
			local pd = Core.getData(player)
			if pd and type(pd.v10) == "table" and pd.v10.lastLogoutAt == 0 then
				pd.v10.lastLogoutAt = os.time()
			end
		end
	end
end)
