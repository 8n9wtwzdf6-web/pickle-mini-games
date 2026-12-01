--[[ ============================================================
  13_V11Endgame  (Script)
  붙여넣는 곳 : ServerScriptService → Script, 이름 "13_V11Endgame"  (12 뒤)

  궁궐 디펜스 V11 — 이벤트 던전 · 문파 · 개인 상점 · Lv.10 단위 장비 · 1~3차 차수 강화
    · 경험치 던전(일일 3회) · 3분 무한 웨이브(180초·최고 점수) · 시간 리젠 필드 월드 보스
    · 문파 창설/가입 · 공헌도 · 문파 레벨 · 문파 상점 · 문파 PvP(길드전) · 랭킹
    · 개인 상점(노점) 등록/판매 · 이웃 노점 구매
    · Lv.10~200 장비 20단계 × 3종 · 필드 몬스터 드랍
    · 1~3차 차수 강화 (파랑 → 빨강 → 보라, 능력치 + 연출 색)
  문파·노점처럼 여러 사람이 함께 쓰는 값은 DataStore UpdateAsync 로만 고친다 (유실 방지).
  ============================================================ ]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local Shared = require(ReplicatedStorage:WaitForChild("PalaceShared"))
local Core = require(script.Parent:WaitForChild("PalaceCore"))

local V11 = Shared.V11
local V10 = Shared.V10
local REMOTE = Core.getRemote(Shared.REMOTES.V11)

local function clamp(v, lo, hi)
	v = tonumber(v) or lo
	if v < lo then return lo end
	if v > hi then return hi end
	return v
end

local function dayKey(t) return os.date("%Y-%m-%d", t or os.time()) end

-- ------------------------------------------------------------ 공용 저장소
-- 문파와 장터는 서버 여러 대가 동시에 만질 수 있으므로 UpdateAsync 로만 쓴다.
local GUILD_STORE = DataStoreService:GetDataStore("PalaceDefenseV2_Guilds")
local STALL_STORE = DataStoreService:GetDataStore("PalaceDefenseV2_Stalls")
local fallback = { guilds = {}, market = nil }

--[[ fn(old) -> new 로 값을 바꾼다. DataStore 가 막혀 있어도(스튜디오/오프라인)
     메모리 fallback 으로 같은 규칙을 지킨다. ]]
local function updateShared(store, bucket, key, fn)
	local ok, res = false, nil
	if store then
		ok, res = pcall(function()
			return store:UpdateAsync(key, function(old)
				return fn(old)
			end)
		end)
	end
	if not ok or res == nil then
		bucket[key] = fn(bucket[key])
		res = bucket[key]
	end
	return res
end

-- ------------------------------------------------------------ 상태
local function st(pd)
	if type(pd.v11) ~= "table" then pd.v11 = V11.newState() end
	local s = pd.v11
	if type(s.tickets) ~= "table" then s.tickets = { exp = V11.DUNGEONS.exp.tickets, rush = V11.DUNGEONS.rush.tickets } end
	if type(s.runs) ~= "table" then s.runs = { exp = 0, rush = 0 } end
	if type(s.rushBest) ~= "table" then s.rushBest = { score = 0, kills = 0 } end
	if type(s.boss) ~= "table" then s.boss = { nextAt = 0, kills = 0 } end
	if type(s.guild) ~= "table" then s.guild = { id = "", name = "무명 문파", created = false, contrib = 0, coins = 0, members = 1, shop = {}, pvp = { wins = 0, losses = 0, rating = 1000 } } end
	local g = s.guild
	if type(g.shop) ~= "table" then g.shop = {} end
	if type(g.pvp) ~= "table" then g.pvp = { wins = 0, losses = 0, rating = 1000, played = 0 } end
	if type(s.tiers) ~= "table" then s.tiers = {} end
	if type(s.chasu) ~= "table" then s.chasu = {} end
	if type(s.stall) ~= "table" then s.stall = { listings = {}, nextId = 1, sold = {}, bought = {} } end
	if type(s.stall.listings) ~= "table" then s.stall.listings = {} end
	-- 날짜가 바뀌면 입장권 리셋
	if (s.day or "") ~= dayKey() then
		s.day = dayKey()
		s.tickets = { exp = V11.DUNGEONS.exp.tickets, rush = V11.DUNGEONS.rush.tickets }
		s.runs = s.runs or { exp = 0, rush = 0 }
	end
	if not s.run or type(s.run) ~= "table" then s.run = nil end
	if s.run and os.time() - (s.run.startedAt or 0) > (V11.DUNGEONS[s.run.type] or {}).dur + 30 then s.run = nil end
	return s
end

local function gearEquipped(pd)
	local out = {}
	local g = Core.gearOf(pd)
	for slot, id in pairs(g.equipped or {}) do
		if id then out[slot] = id end
	end
	return out
end

local function chasuMods(pd, s)
	return V11.mods(s, gearEquipped(pd))
end

-- ---------------------------------------------------------- 경험치/보상 헬퍼
local function v11State(pd)
	local v10 = pd.v10
	if type(v10) ~= "table" then return nil end
	return v10
end

local function addXp(pd, amount)
	local v10 = v11State(pd)
	if not v10 then return { lv = 1, gained = 0 } end
	local mul = 1 + (V10.buffPct(v10.buffs or {}, os.time()) / 100)
	local gained = math.max(1, math.floor(amount * mul + 0.5))
	v10.xp = (v10.xp or 0) + gained
	v10.lv = V10.levelFromXp(v10.xp)
	return { lv = v10.lv, gained = gained }
end

local function gemGive(s, gemType, grade, n)
	grade = clamp(grade, 1, 5)
	s.gems = s.gems or {}
	s.gems[gemType] = s.gems[gemType] or {}
	s.gems[gemType][grade] = (s.gems[gemType][grade] or 0) + (n or 1)
end

-- ------------------------------------------------------------ 필드 드랍
local function tierGrant(pd, id, silent)
	local item = V11.TIER_BY_ID[id]
	if not item then return nil end
	local s = st(pd)
	s.tiers[id] = (s.tiers[id] or 0) + 1
	s.drops = (s.drops or 0) + 1
	local r = Core.grantGear(pd, id, silent)
	-- 더 높은 단계는 자동 장착 (차수 강화한 장비는 건드리지 않는다)
	if r and not r.dup then
		local g = Core.gearOf(pd)
		local cur = g.equipped[item.slot]
		local curItem = cur and V11.TIER_BY_ID[cur]
		local awakened = cur and (tonumber(s.chasu[cur]) or 0) > 0
		if awakened or (curItem and (curItem.tierLv or 0) >= (item.tierLv or 0)) then
			g.equipped[item.slot] = cur or id
		else
			Core.equipGear(pd, id)
		end
	end
	return r
end

-- 02_EconomyAndDefense 가 적을 처치할 때마다 부른다 (V10 뒤에 붙는다)
local function v11Kill(pd, e)
	if not pd or not e then return nil end
	local s = st(pd)
	-- 던전 진행 카운트
	if s.run and e.v11run == tostring(pd.userId or "") then
		s.run.kills = (s.run.kills or 0) + 1
		if s.run.type == "rush" then s.run.score = s.run.kills * 12 end
	end
	local out = { gems = {}, gear = nil, boss = false }
	if e.v11boss then
		out.boss = true
		s.boss.kills = (s.boss.kills or 0) + 1
		s.boss.nextAt = os.time() + V11.DUNGEONS.boss.respawn
		s.boss.last = { at = os.time(), jade = V11.DUNGEONS.boss.jade }
		pd.jade = (pd.jade or 0) + V11.DUNGEONS.boss.jade
		Core.addMoney(pd, V11.DUNGEONS.boss.gold)
		for i = 1, V11.DUNGEONS.boss.gems do
			local t = ({"ruby", "sapphire", "emerald", "diamond"})[(i % 4) + 1]
			if v11State(pd) then gemGive(v11State(pd), t, 3 + (i % 2), 1) end
			table.insert(out.gems, { t = t, g = 3 + (i % 2) })
		end
		local gid = V11.tierDropId((v11State(pd) and v11State(pd).lv) or 1, 1, Core.rng)
		tierGrant(pd, gid, true)
		out.gear = gid
		if pd.player then Core.notify(pd.player, "🐲 월드 보스 처치! 옥패 +" .. V11.DUNGEONS.boss.jade, "gold") end
	else
		-- 필드 드랍: 보석 12% · 장비 4.5% (보스는 확정)
		local v10 = v11State(pd)
		local dropMul = 1
		if v10 and V10.ZONE_BY_ID[v10.zone] then dropMul = V10.ZONE_BY_ID[v10.zone].dropMul end
		if Core.rng:NextNumber(0, 1) < 0.12 * dropMul then
			local types = { "ruby", "sapphire", "emerald", "diamond" }
			local t = types[Core.rng:NextInteger(1, 4)]
			local roll = Core.rng:NextNumber(0, 1)
			local g = roll < 0.12 and 3 or (roll < 0.4 and 2 or 1)
			if v10 then gemGive(v10, t, g, 1) end
			table.insert(out.gems, { t = t, g = g })
		end
		if Core.rng:NextNumber(0, 1) < 0.045 * dropMul then
			local gid = V11.tierDropId((v10 and v10.lv) or 1, 0, Core.rng)
			tierGrant(pd, gid, true)
			out.gear = gid
		end
	end
	s.lastDrop = { at = os.time(), gear = out.gear, gems = #out.gems }
	return out
end
Core.progress.v11Kill = function(pd, e) return v11Kill(pd, e) end

-- ------------------------------------------------------------ 던전
local function dungeonView(pd)
	local s = st(pd)
	local out = {}
	for _, id in ipairs(V11.DUNGEON_ORDER) do
		local c = V11.DUNGEONS[id]
		local row = { id = id, ko = c.ko, en = c.en, icon = c.icon,
			left = s.tickets[id] or c.tickets, tickets = c.tickets, runs = (s.runs or {})[id] or 0 }
		if id == "rush" then row.best = (s.rushBest or {}).score or 0 end
		if id == "boss" then
			local left = math.max(0, (s.boss.nextAt or 0) - os.time())
			row.leftSec = left
			row.ready = left <= 0
			row.kills = s.boss.kills or 0
		end
		table.insert(out, row)
	end
	return out
end

local function enterDungeon(player, pd, id)
	local s = st(pd)
	local c = V11.DUNGEONS[id]
	if not c then return { ok = false, reason = "unknown" } end
	if s.run then return { ok = false, reason = "busy" } end
	if id == "boss" then
		if (s.boss.nextAt or 0) > os.time() then
			return { ok = false, reason = "cooldown", left = (s.boss.nextAt or 0) - os.time() }
		end
		local e = Core.hooks.spawnEnemy and Core.hooks.spawnEnemy("boss", Core.rng:NextInteger(1, 4))
		if e then
			e.v11boss = true
			e.hp = e.hp * c.hpMul
			e.maxHp = e.hp
			e.atk = e.atk * 2.2
			e.scale = (e.scale or 1) * 1.75
		end
		s.boss.nextAt = os.time() + c.respawn
		Core.broadcast("⚠ 필드 월드 보스 강림! 처치하면 희귀 보상", "gold")
		return { ok = true, type = id, boss = true }
	end
	if (s.tickets[id] or c.tickets) <= 0 then return { ok = false, reason = "tickets" } end
	s.tickets[id] = (s.tickets[id] or c.tickets) - 1
	s.runs[id] = (s.runs[id] or 0) + 1
	s.run = { type = id, startedAt = os.time(), kills = 0, score = 0, uid = tostring(player.UserId) }
	-- 첫 웨이브 몬스터를 실제로 소환한다 (02 의 spawnEnemy)
	local spawn = Core.hooks.spawnEnemy
	if spawn then
		local n = id == "exp" and c.per or c.pack
		for i = 1, n do
			local e = spawn("zombie", Core.rng:NextInteger(1, 4))
			if e then
				e.v11run = tostring(player.UserId)
				e.hp = e.hp * 1.5
				e.maxHp = e.hp
			end
		end
	end
	Core.notify(player, (id == "exp" and "🌀 경험치 던전 입장!" or "⏱️ 3분 무한 웨이브 시작!"), "gold")
	return { ok = true, type = id, left = s.tickets[id], dur = c.dur }
end

local function finishDungeon(player, pd, run)
	local s = st(pd)
	local c = V11.DUNGEONS[run.type]
	if not c then return nil end
	local kills = math.max(0, math.floor(tonumber(run.kills) or 0))
	local out = { ok = true, type = run.type, kills = kills, xp = 0, gold = 0, jade = 0, gems = {}, gear = nil }
	if run.type == "exp" then
		local cleared = kills >= c.waves * c.per
		out.xp = math.floor(c.bonusXp * (cleared and 1 or 0.45))
		out.gold = math.floor(c.bonusGold * (cleared and 1 or 0.4))
		out.jade = cleared and c.bonusJade or math.floor(c.bonusJade * 0.3)
		if cleared then
			gemGive(v11State(pd), c.bonusGem.t, c.bonusGem.g, 1)
			table.insert(out.gems, c.bonusGem)
			if Core.rng:NextNumber(0, 1) < 0.5 then
				local gid = V11.tierDropId((v11State(pd) and v11State(pd).lv) or 1, 1, Core.rng)
				tierGrant(pd, gid, true)
				out.gear = gid
			end
		end
	else
		local score = math.max(0, math.floor(tonumber(run.score) or kills * 12))
		out.score = score
		out.xp = math.floor(score * 6.2)
		out.gold = math.floor(score * 8)
		out.jade = math.min(320, math.floor(score / 40))
		if score >= 900 then
			gemGive(v11State(pd), c.bestGem.t, c.bestGem.g, 1)
			table.insert(out.gems, c.bestGem)
		end
		if score > (s.rushBest.score or 0) then
			s.rushBest = { score = score, kills = kills }
			out.newBest = true
		end
	end
	if out.xp > 0 then addXp(pd, out.xp) end
	Core.addMoney(pd, out.gold)
	pd.jade = (pd.jade or 0) + out.jade
	s.run = nil
	Core.notify(player, (run.type == "exp" and "🌀 던전 완료" or "⏱️ 러시 종료") .. " · XP +" .. out.xp, "gold")
	Core.getRemote(Shared.REMOTES.BANNER):FireClient(player,
		run.type == "exp" and "던전 완주" or "러시 종료",
		"처치 " .. kills .. " · XP +" .. out.xp .. " · 옥패 +" .. out.jade, "gold")
	return out
end

-- ------------------------------------------------------------ 문파
local function guildRecord(id)
	if id == "" or id == "mine" then return nil end
	if V11.GUILD_BY_ID[id] then
		-- 기본 문파는 표 값 + 서버가 쌓은 전적을 함께 본다
		local base = V11.GUILD_BY_ID[id]
		local live = updateShared(GUILD_STORE, fallback.guilds, "guild:" .. id, function(old)
			if type(old) ~= "table" then
				return { id = id, contrib = base.contrib, members = base.members, rating = base.rating,
					wins = 0, losses = 0, founded = false }
			end
			return old
		end)
		return live
	end
	return fallback.guilds["guild:" .. id]
end

local function guildLevelOf(contrib) return V11.guildLevel(contrib) end

local function guildInfo(player, pd)
	local s = st(pd)
	local g = s.guild
	local rec = g.id ~= "" and guildRecord(g.id) or nil
	local contrib = (rec and rec.contrib or g.contrib) or 0
	local lv = guildLevelOf(contrib)
	local need = V11.guildNeedNext(contrib)
	local rank = 1
	if g.id ~= "" then
		local myRating = (rec and rec.rating) or g.pvp.rating
		for _, other in ipairs(V11.GUILDS) do
			local r = guildRecord(other.id)
			if r and other.id ~= g.id and (r.rating or other.rating) > myRating then rank = rank + 1 end
		end
	end
	return {
		joined = g.id ~= "",
		id = g.id, name = g.name, created = g.created and true or false,
		level = lv, contrib = contrib, nextNeed = need, pct = need > 0 and math.min(100, math.floor(contrib / need * 100)) or 100,
		coins = math.floor(g.coins or 0), members = (rec and rec.members or g.members) or 1,
		rating = (rec and rec.rating) or g.pvp.rating or 1000,
		wins = (rec and rec.wins) or g.pvp.wins or 0,
		losses = (rec and rec.losses) or g.pvp.losses or 0,
		rank = rank,
		warOpen = V11.guildWarWindow(os.time()).open,
		createCost = V11.GUILD_CREATE_COST,
		lastWar = g.pvp.last,
	}
end

local function guildJoin(player, pd, id)
	local s = st(pd)
	local def = V11.GUILD_BY_ID[id]
	if not def then return { ok = false, reason = "unknown" } end
	if s.guild.id == id then return { ok = false, reason = "already" } end
	local rec = updateShared(GUILD_STORE, fallback.guilds, "guild:" .. id, function(old)
		if type(old) ~= "table" then old = { id = id, contrib = def.contrib, members = def.members, rating = def.rating, wins = 0, losses = 0 } end
		if (old.members or 0) < def.cap then old.members = (old.members or 0) + 1 end
		return old
	end)
	s.guild.id = id
	s.guild.name = def.ko
	s.guild.created = false
	s.guild.members = rec and rec.members or def.members
	s.guild.coins = (s.guild.coins or 0) + 120
	return { ok = true, guild = id, ko = def.ko, en = def.en, members = s.guild.members }
end

local function guildCreate(player, pd, name)
	local s = st(pd)
	if s.guild.id ~= "" and not s.guild.created then return { ok = false, reason = "joined" } end
	if (pd.money or 0) < V11.GUILD_CREATE_COST then return { ok = false, reason = "gold", need = V11.GUILD_CREATE_COST } end
	pd.money = pd.money - V11.GUILD_CREATE_COST
	name = tostring(name or ""):sub(1, 16)
	if name == "" then name = "무명 문파" end
	local id = "u" .. tostring(player.UserId)
	s.guild.id = id
	s.guild.name = name
	s.guild.created = true
	s.guild.members = 1
	s.guild.contrib = 0
	s.guild.coins = 100
	updateShared(GUILD_STORE, fallback.guilds, "guild:" .. id, function()
		return { id = id, name = name, owner = player.UserId, contrib = 0, members = 1, rating = 1000, wins = 0, losses = 0, founded = true }
	end)
	return { ok = true, id = id, name = name, coins = s.guild.coins }
end

local function guildContribute(player, pd, gold)
	local s = st(pd)
	if s.guild.id == "" then return { ok = false, reason = "none" } end
	gold = math.max(1000, math.floor(tonumber(gold) or 0))
	if (pd.money or 0) < gold then return { ok = false, reason = "gold", need = gold } end
	pd.money = pd.money - gold
	local add = math.floor(gold / 100)
	local rec = updateShared(GUILD_STORE, fallback.guilds, "guild:" .. s.guild.id, function(old)
		if type(old) ~= "table" then old = { id = s.guild.id, contrib = 0, members = 1, rating = 1000, wins = 0, losses = 0 } end
		old.contrib = (old.contrib or 0) + add
		return old
	end)
	local contrib = (rec and rec.contrib) or 0
	s.guild.contrib = contrib
	s.guild.coins = (s.guild.coins or 0) + math.floor(add * 0.25)
	return { ok = true, gold = gold, contrib = add, total = contrib, level = guildLevelOf(contrib) }
end

local function guildBuy(player, pd, itemId)
	local s = st(pd)
	if s.guild.id == "" then return { ok = false, reason = "none" } end
	local item = V11.GUILD_SHOP_BY_ID[itemId]
	if not item then return { ok = false, reason = "unknown" } end
	local rec = guildRecord(s.guild.id)
	local lv = guildLevelOf((rec and rec.contrib) or s.guild.contrib or 0)
	if lv < item.needLv then return { ok = false, reason = "level", need = item.needLv } end
	if (s.guild.coins or 0) < item.coins then return { ok = false, reason = "coins", need = item.coins } end
	s.guild.coins = s.guild.coins - item.coins
	s.guild.shop = s.guild.shop or {}
	s.guild.shop[itemId] = (s.guild.shop[itemId] or 0) + 1
	local got = nil
	if item.kind == "gem" then
		gemGive(v11State(pd), item.gem.t, item.gem.g, 1)
		got = { kind = "gem", t = item.gem.t, g = item.gem.g }
	elseif item.kind == "gear" then
		tierGrant(pd, item.gear, true)
		got = { kind = "gear", id = item.gear }
	elseif item.kind == "jade" then
		pd.jade = (pd.jade or 0) + item.jade
		got = { kind = "jade", n = item.jade }
	elseif item.kind == "buff" then
		local v10 = v11State(pd)
		if v10 then
			v10.buffs = v10.buffs or {}
			v10.buffs.cardUntil = math.max(v10.buffs.cardUntil or 0, os.time() + 2 * 3600)
		end
		got = { kind = "buff", hours = 2 }
	end
	return { ok = true, id = itemId, coins = s.guild.coins, got = got }
end

local function guildWar(player, pd, practice)
	local s = st(pd)
	if s.guild.id == "" then return { ok = false, reason = "none" } end
	local win = V11.guildWarWindow(os.time())
	if not win.open and not practice then return { ok = false, reason = "closed" } end
	local rec = guildRecord(s.guild.id)
	local myRating = (rec and rec.rating) or s.guild.pvp.rating or 1000
	local rivalId = "baiho"
	local rivalRating = 0
	for _, g in ipairs(V11.GUILDS) do
		if g.id ~= s.guild.id then
			local r = guildRecord(g.id)
			local rating = (r and r.rating) or g.rating
			if rating > rivalRating then rivalId = g.id; rivalRating = rating end
		end
	end
	local rival = V11.GUILD_BY_ID[rivalId]
	local chance = clamp(myRating / math.max(1, myRating + rivalRating * 0.62), 0.12, 0.88)
	local roll = practice and 0 or Core.rng:NextNumber(0, 1)
	local won = roll < chance
	local rounds = {}
	for i = 1, V11.GUILD_WAR.rounds do
		local myHit = math.floor((8 + Core.rng:NextNumber(0, 14)) * (won and 1.25 or 0.85))
		local rvHit = math.floor((8 + Core.rng:NextNumber(0, 14)) * (won and 0.8 or 1.2))
		table.insert(rounds, { n = i, myHit = myHit, rvHit = rvHit })
	end
	local coins = won and V11.GUILD_WAR.winCoins or V11.GUILD_WAR.loseCoins
	local jade = won and V11.GUILD_WAR.winJade or V11.GUILD_WAR.loseJade
	s.guild.coins = (s.guild.coins or 0) + coins
	pd.jade = (pd.jade or 0) + jade
	s.guild.pvp.wins = (s.guild.pvp.wins or 0) + (won and 1 or 0)
	s.guild.pvp.losses = (s.guild.pvp.losses or 0) + (won and 0 or 1)
	s.guild.pvp.played = (s.guild.pvp.played or 0) + 1
	s.guild.pvp.last = { win = won, rival = rivalId, at = os.time() }
	updateShared(GUILD_STORE, fallback.guilds, "guild:" .. s.guild.id, function(old)
		if type(old) ~= "table" then old = { id = s.guild.id, contrib = s.guild.contrib or 0, members = 1, rating = 1000 } end
		old.rating = math.max(600, (old.rating or 1000) + (won and 34 or -16))
		old.wins = (old.wins or 0) + (won and 1 or 0)
		old.losses = (old.losses or 0) + (won and 0 or 1)
		return old
	end)
	return { ok = true, win = won, rival = { id = rivalId, ko = rival.ko, en = rival.en }, rounds = rounds,
		coins = coins, jade = jade, rating = (rec and rec.rating or 1000) + (won and 34 or -16) }
end

local function guildRanking()
	local rows = {}
	for _, g in ipairs(V11.GUILDS) do
		local r = guildRecord(g.id)
		table.insert(rows, { id = g.id, ko = g.ko, en = g.en, crest = g.crest,
			rating = (r and r.rating) or g.rating, power = g.power })
	end
	table.sort(rows, function(a, b) return a.rating > b.rating end)
	for i, row in ipairs(rows) do row.rank = i end
	return rows
end

-- ------------------------------------------------------- 차수 강화
local function chasuUp(player, pd, gearId)
	local s = st(pd)
	local g = Core.gearOf(pd)
	if not g.owned[gearId] then return { ok = false, reason = "gear" } end
	local cur = clamp(s.chasu[gearId] or 0, 0, V11.CHASU_MAX)
	local cost = V11.chasuCost(cur)
	if not cost then return { ok = false, reason = "max", n = cur } end
	local v10 = v11State(pd)
	local stars = math.floor((v10 and v10.enhance and v10.enhance[gearId]) or 0)
	if stars < cost.stars then return { ok = false, reason = "stars", need = cost.stars, stars = stars } end
	if (pd.money or 0) < cost.gold then return { ok = false, reason = "gold", need = cost.gold } end
	if (pd.jade or 0) < cost.jade then return { ok = false, reason = "jade", need = cost.jade } end
	pd.money = pd.money - cost.gold
	pd.jade = pd.jade - cost.jade
	s.chasu[gearId] = cur + 1
	Core.getRemote(Shared.REMOTES.BANNER):FireClient(player,
		cost.n .. "차 강화", "공격 +" .. cost.atkPct .. "% · 연출 색 " .. cost.col, "gold")
	return { ok = true, id = gearId, n = cur + 1, col = cost.col, atkPct = cost.atkPct, stars = stars }
end

-- ------------------------------------------------------- 개인 상점 (노점)
local function marketUpdate(fn)
	return updateShared(STALL_STORE, fallback, "market", function(old)
		if type(old) ~= "table" then old = { listings = {}, nextId = 1, sold = {} } end
		old.listings = old.listings or {}
		return fn(old)
	end)
end

local function stallList(player, pd, kind, ref, price)
	local s = st(pd)
	price = math.max(1, math.floor(tonumber(price) or 0))
	if #s.stall.listings >= 8 then return { ok = false, reason = "full" } end
	if kind == "gear" then
		local g = Core.gearOf(pd)
		if not g.owned[ref] or (s.tiers[ref] or 0) < 1 then return { ok = false, reason = "own" } end
		if g.equipped[Shared.GEAR_BY_ID[ref] and Shared.GEAR_BY_ID[ref].slot or ""] == ref then
			return { ok = false, reason = "equipped" }
		end
		s.tiers[ref] = math.max(0, (s.tiers[ref] or 0) - 1)
	elseif kind == "gem" then
		local t, g2 = string.match(tostring(ref), "^(%a+):(%d+)$")
		local v10 = v11State(pd)
		local have = v10 and v10.gems and v10.gems[t or ""] and (v10.gems[t or ""][tonumber(g2) or 1] or 0) or 0
		if have < 1 then return { ok = false, reason = "own" } end
		gemGive(v10, t, tonumber(g2) or 1, -1)
	else
		return { ok = false, reason = "kind" }
	end
	local listing = { id = s.stall.nextId, owner = player.UserId, ownerName = player.Name,
		kind = kind, ref = ref, price = price, cur = "gold", at = os.time() }
	s.stall.nextId = (s.stall.nextId or 1) + 1
	table.insert(s.stall.listings, listing)
	marketUpdate(function(m)
		m.nextId = math.max(m.nextId or 1, listing.id + 1)
		table.insert(m.listings, listing)
		return m
	end)
	return { ok = true, listing = listing, listings = #s.stall.listings }
end

local function stallUnlist(player, pd, listingId)
	local s = st(pd)
	for i, l in ipairs(s.stall.listings) do
		if l.id == listingId then
			table.remove(s.stall.listings, i)
			if l.kind == "gear" then s.tiers[l.ref] = (s.tiers[l.ref] or 0) + 1
			else
				local t, g2 = string.match(tostring(l.ref), "^(%a+):(%d+)$")
				gemGive(v11State(pd), t, tonumber(g2) or 1, 1)
			end
			marketUpdate(function(m)
				for k, ls in ipairs(m.listings) do
					if ls.id == listingId and ls.owner == player.UserId then table.remove(m.listings, k) break end
				end
				return m
			end)
			return { ok = true, id = listingId }
		end
	end
	return { ok = false, reason = "none" }
end

-- 내 노점 손님: 가격이 시세에 가까울수록 잘 팔린다
local function stallServe(player, pd, force)
	local s = st(pd)
	local sold, gold = {}, 0
	local keep = {}
	local customers = force and 3 or Core.rng:NextInteger(1, 3)
	for _, l in ipairs(s.stall.listings) do
		local value = V11.itemValue(l.kind, l.ref)
		local ratio = l.price / math.max(1, value)
		local chance = clamp(0.92 - (ratio - 0.7) * 0.8, 0.03, 0.95)
		local buy = false
		for _ = 1, customers do
			if Core.rng:NextNumber(0, 1) < chance then buy = true end
		end
		if force then buy = true end
		if buy then
			local fee = math.floor(l.price * 0.03)
			Core.addMoney(pd, l.price - fee)
			gold = gold + (l.price - fee)
			table.insert(sold, { id = l.id, ko = l.ref, price = l.price, fee = fee, net = l.price - fee })
			table.insert(s.stall.sold, 1, { id = l.id, net = l.price - fee, at = os.time() })
			marketUpdate(function(m)
				for k, ls in ipairs(m.listings) do
					if ls.id == l.id then table.remove(m.listings, k) break end
				end
				table.insert(m.sold, 1, { id = l.id, net = l.price - fee, at = os.time() })
				return m
			end)
		else
			table.insert(keep, l)
		end
	end
	s.stall.listings = keep
	while #s.stall.sold > 12 do table.remove(s.stall.sold) end
	return { ok = #sold > 0, sold = sold, gold = gold, left = #keep, customers = customers }
end

local function stallBuy(player, pd, listingId)
	local listing = nil
	local m = marketUpdate(function(old) return old end)
	for _, l in ipairs((m and m.listings) or {}) do
		if l.id == tonumber(listingId) and l.owner ~= player.UserId then listing = l end
	end
	if not listing then return { ok = false, reason = "sold" } end
	local v10 = v11State(pd)
	local key = "l" .. tostring(listing.id)
	local s = st(pd)
	s.stall.bought = s.stall.bought or {}
	if s.stall.bought[key] then return { ok = false, reason = "sold" } end
	if (pd.money or 0) < listing.price then return { ok = false, reason = "gold", need = listing.price } end
	pd.money = pd.money - listing.price
	s.stall.bought[key] = true
	if listing.kind == "gear" then tierGrant(pd, listing.ref, true)
	else
		local t, g2 = string.match(tostring(listing.ref), "^(%a+):(%d+)$")
		gemGive(v10, t, tonumber(g2) or 1, 1)
	end
	marketUpdate(function(old)
		for k, l in ipairs(old.listings) do
			if l.id == listing.id then table.remove(old.listings, k) break end
		end
		return old
	end)
	return { ok = true, price = listing.price, ref = listing.ref, kind = listing.kind }
end

local function stallView(player, pd)
	local s = st(pd)
	local m = marketUpdate(function(old) return old end)
	local others = {}
	for _, l in ipairs((m and m.listings) or {}) do
		if l.owner ~= player.UserId then table.insert(others, l) end
	end
	return { listings = s.stall.listings, sold = s.stall.sold, market = others, refreshJade = 50, feePct = 3 }
end

-- ------------------------------------------------------------ payload
local function payload(player, pd)
	local s = st(pd)
	local mods = chasuMods(pd, s)
	return {
		kind = "v11State",
		version = "11.0",
		tickets = s.tickets, runs = s.runs, rushBest = s.rushBest,
		boss = { leftSec = math.max(0, (s.boss.nextAt or 0) - os.time()), kills = s.boss.kills or 0 },
		dungeons = dungeonView(pd),
		run = s.run,
		guild = guildInfo(player, pd),
		guilds = (function()
			local out = {}
			for _, g in ipairs(V11.GUILDS) do
				local r = guildRecord(g.id)
				out[#out + 1] = { id = g.id, ko = g.ko, en = g.en, crest = g.crest,
					lv = guildLevelOf((r and r.contrib) or g.contrib), rating = (r and r.rating) or g.rating,
					power = g.power, members = (r and r.members) or g.members }
			end
			return out
		end)(),
		guildShop = (function()
			local out = {}
			for _, it in ipairs(V11.GUILD_SHOP) do
				out[#out + 1] = { id = it.id, ko = it.ko, en = it.en, coins = it.coins, needLv = it.needLv, kind = it.kind }
			end
			return out
		end)(),
		ranking = guildRanking(),
		chasu = s.chasu, chasuMods = mods,
		docChasu = V11.CHASU,
		tierOwned = s.tiers,
		stall = { count = #s.stall.listings, sold = #s.stall.sold },
		money = math.floor(pd.money or 0), jade = math.floor(pd.jade or 0),
	}
end

local function push(player)
	local pd = Core.getData(player)
	if not pd then return end
	REMOTE:FireClient(payload(player, pd))
end

-- ------------------------------------------------------------ 원격 액션
REMOTE.OnServerEvent:Connect(function(player, action, a, b, c)
	if type(action) ~= "string" then return end
	local pd = Core.getData(player)
	if not pd then return end
	local s = st(pd)
	local out = nil

	if action == "Info" then
		push(player)
		return
	elseif action == "DungeonEnter" then
		out = enterDungeon(player, pd, tostring(a or ""))
	elseif action == "DungeonFinish" then
		if s.run then out = finishDungeon(player, pd, s.run) end
	elseif action == "DungeonAbort" then
		s.run = nil
		out = { ok = true }
	elseif action == "GuildJoin" then
		out = guildJoin(player, pd, tostring(a or ""))
	elseif action == "GuildCreate" then
		out = guildCreate(player, pd, tostring(a or ""))
	elseif action == "GuildLeave" then
		s.guild.id = ""
		s.guild.created = false
		s.guild.members = 1
		out = { ok = true }
	elseif action == "GuildContribute" then
		out = guildContribute(player, pd, tonumber(a) or 0)
	elseif action == "GuildBuy" then
		out = guildBuy(player, pd, tostring(a or ""))
	elseif action == "GuildWar" then
		out = guildWar(player, pd, a == true or a == "practice")
	elseif action == "ChasuUp" then
		out = chasuUp(player, pd, tostring(a or ""))
	elseif action == "StallList" then
		out = stallList(player, pd, tostring(a or ""), tostring(b or ""), tonumber(c) or 0)
	elseif action == "StallUnlist" then
		out = stallUnlist(player, pd, tonumber(a) or 0)
	elseif action == "StallServe" then
		out = stallServe(player, pd, a == true or a == "force")
	elseif action == "StallBuy" then
		out = stallBuy(player, pd, tonumber(a) or 0)
	elseif action == "StallView" then
		out = stallView(player, pd)
	elseif action == "TierGrant" then
		local id = tostring(a or "")
		if V11.TIER_BY_ID[id] then out = { ok = true, gear = tierGrant(pd, id, false) } end
	end

	if out then
		out.action = action
		REMOTE:FireClient(player, { kind = "v11Result", result = out, state = payload(player, pd) })
	end
end)

-- ------------------------------------------------------------ 필드 보스 리젠
-- 서버가 시간을 세고, 시간이 되면 필드에 보스를 내려보낸다 (방 하나 기준).
local function tickBoss()
	for _, player in ipairs(Players:GetPlayers()) do
		local pd = Core.getData(player)
		if pd then
			local s = st(pd)
			if (s.boss.nextAt or 0) == 0 then s.boss.nextAt = os.time() + V11.DUNGEONS.boss.respawn end
		end
	end
end
task.spawn(function()
	while true do
		task.wait(5)
		tickBoss()
	end
end)

-- ------------------------------------------------------------ 접속
local function onJoin(player)
	task.wait(2.5)
	local pd = Core.getData(player)
	if pd then
		local s = st(pd)
		if (s.boss.nextAt or 0) == 0 then s.boss.nextAt = os.time() + V11.DUNGEONS.boss.respawn end
		push(player)
	end
end
Players.PlayerAdded:Connect(onJoin)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(onJoin, p) end
