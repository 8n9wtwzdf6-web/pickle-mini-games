--[[ ============================================================
  10_PvPArena  (Script)
  붙여넣는 곳 : ServerScriptService → Script, 이름 "10_PvPArena"  (09 뒤)

  V7 — 1대1 PvP 결투장
    · 전투력 = 장착 덱 4~5칸(황금 변이 포함) + 장비 4칸 + 신분 (PalaceShared.arenaPower)
    · 점수 · 승/패 · 등급(훈련병 → 수문장 → 금위군 → 대장군 → 어사대장)은 pd.arena 에 남고
      05_Persistence 가 DataStore 에 저장한다
    · 상대 3명: 같은 서버 접속자 → 저장된 다른 플레이어 스냅샷(OrderedDataStore 순위표)
      → 조선 라이벌 프리셋 순으로 채우고, 내 전투력과 가장 가까운 3명을 보여 준다
    · 도전하면 Shared.arenaDuel 이 서버에서 대결을 계산한다 (클라이언트는 연출만)
    · 승리: 점수 +25~35 · 옥패 +30~80 · 금전 +300~800 / 패배: 점수 -10(0 아래로 없음) · 금전 +60~120
  저장 실패(DataStore 꺼짐)여도 이번 판 진행과 대결은 그대로 돌아간다.
  ============================================================ ]]

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("PalaceShared"))
local Core = require(script.Parent:WaitForChild("PalaceCore"))

local ARENA = Core.getRemote(Shared.REMOTES.ARENA)

-- ---------------------------------------------------------------- 저장소 (없어도 동작)
local SnapStore, PointStore
do
	local ok1, s1 = pcall(function() return DataStoreService:GetDataStore("PalaceArenaSnap") end)
	if ok1 then SnapStore = s1 end
	local ok2, s2 = pcall(function() return DataStoreService:GetOrderedDataStore("PalaceArenaPoints") end)
	if ok2 then PointStore = s2 end
end

local snapshotCache = {}   -- ["u_123"] = { name, power, points, wins, losses, rank, deck, gear }
local boardOrder = {}      -- 점수 높은 순 키 목록

-- ---------------------------------------------------------------- 기록 · 전투력
local function recordOf(pd)
	pd.arena = pd.arena or { points = 0, wins = 0, losses = 0 }
	pd.arena.points = math.max(0, tonumber(pd.arena.points) or 0)
	pd.arena.wins = tonumber(pd.arena.wins) or 0
	pd.arena.losses = tonumber(pd.arena.losses) or 0
	return pd.arena
end
Core.arenaRecord = recordOf

local function powerOf(pd)
	if not pd then return 0 end
	local gear = Core.gearOf(pd)
	return Shared.arenaPower(pd.deck, pd.cards, gear.equipped, pd.rank)
end

local function deckIcons(deck, cards)
	local out = {}
	for i = 1, math.min(#(deck or {}), Shared.DECK_SLOT_MAX or 5) do
		local entry = deck[i]
		local id = type(entry) == "table" and entry.id or entry
		local hero = Shared.HERO_BY_ID[id]
		if hero then out[#out + 1] = hero.icon end
	end
	return out
end

-- ---------------------------------------------------------------- 상대 만들기
local function liveOpponent(player)
	local pd = Core.getData(player)
	if not pd then return nil end
	local rec = recordOf(pd)
	local gear = Core.gearOf(pd)
	return {
		kind = "live", key = "u_" .. player.UserId, userId = player.UserId,
		name = player.Name, power = powerOf(pd), points = rec.points,
		wins = rec.wins, losses = rec.losses, rank = pd.rank or 0,
		deck = pd.deck or {}, cards = pd.cards or {}, gear = gear.equipped,
		icons = deckIcons(pd.deck, pd.cards),
	}
end

local function snapshotOpponent(key, snap)
	return {
		kind = "snapshot", key = key, name = snap.name or "?",
		power = tonumber(snap.power) or 0, points = tonumber(snap.points) or 0,
		wins = tonumber(snap.wins) or 0, losses = tonumber(snap.losses) or 0,
		rank = tonumber(snap.rank) or 0,
		deck = snap.deck or {}, gear = snap.gear or {},
		icons = deckIcons(snap.deck, nil),
	}
end

local function rivalOpponent(rival)
	local power = Shared.arenaRivalPower(rival)
	return {
		kind = "rival", key = "rival:" .. rival.id, name = rival.ko, nameEn = rival.en,
		power = power, points = rival.points or 0, wins = 0, losses = 0, rank = rival.rank,
		deck = rival.deck, gear = rival.gear,
		titleKo = rival.titleKo, titleEn = rival.titleEn, icon = rival.icon,
		tauntKo = rival.tauntKo, tauntEn = rival.tauntEn,
		icons = deckIcons(rival.deck, nil),
	}
end

-- 접속자 · 스냅샷 · 프리셋을 합쳐 내 전투력과 가장 가까운 3명
local function pickOpponents(player, pd, live, snaps)
	local me = powerOf(pd)
	local pool = {}
		for _, other in ipairs(live or {}) do
		if other.UserId ~= player.UserId then
			local op = liveOpponent(other)
			if op then pool[#pool + 1] = op end
		end
	end
	for _, snap in ipairs(snaps or {}) do
		if snap.key ~= ("u_" .. player.UserId) then pool[#pool + 1] = snap end
	end
	table.sort(pool, function(a, b)
		local da, db = math.abs(a.power - me), math.abs(b.power - me)
		if da == db then return a.power < b.power end
		return da < db
	end)
	local out = {}
	for i = 1, math.min(Shared.ARENA.OPPONENTS, #pool) do out[#out + 1] = pool[i] end
	if #out < Shared.ARENA.OPPONENTS then
		local used = {}
		for _, op in ipairs(out) do used[op.key] = true end
		-- 남은 칸은 내 전투력과 가장 가까운 라이벌부터 채운다
		while #out < Shared.ARENA.OPPONENTS do
			local best, bestDist = nil, nil
			for _, rival in ipairs(Shared.ARENA_RIVALS) do
				local key = "rival:" .. rival.id
				if not used[key] then
					local d = math.abs(Shared.arenaRivalPower(rival) - me)
					if not bestDist or d < bestDist then best, bestDist = rival, d end
				end
			end
			if not best then break end
			out[#out + 1] = rivalOpponent(best)
			used["rival:" .. best.id] = true
		end
	end
	table.sort(out, function(a, b) return a.power < b.power end)
	return out
end

local function cachedSnapshots()
	local list = {}
	for _, key in ipairs(boardOrder) do
		local snap = snapshotCache[key]
		if snap then list[#list + 1] = snapshotOpponent(key, snap) end
	end
	return list
end

-- 순위표를 읽어 스냅샷 캐시를 갱신한다 (실패하면 프리셋만으로 동작)
local function refreshBoard()
	if not PointStore or not SnapStore then return end
	local ok, pages = pcall(function() return PointStore:GetSortedAsync(false, 20) end)
	if not ok or not pages then return end
	local ok2, page = pcall(function() return pages:GetCurrentPage() end)
	if not ok2 or type(page) ~= "table" then return end
	local order = {}
	for _, entry in ipairs(page) do
		local key = "u_" .. tostring(entry.key)
		local snap = snapshotCache[key]
		if not snap then
			local ok3, value = pcall(function() return SnapStore:GetAsync(key) end)
			if ok3 and type(value) == "table" then
				snap = value
				snapshotCache[key] = value
			end
		end
		if snap then order[#order + 1] = key end
	end
	boardOrder = order
end

-- 내 전적 · 편성 · 전투력을 순위표에 올린다 (다른 사람의 상대 목록에 뜨게)
local function publish(player, pd)
	if not SnapStore then return end
	local rec = recordOf(pd)
	local gear = Core.gearOf(pd)
	local deckOut = {}
	for i = 1, math.min(#(pd.deck or {}), Shared.deckSlotCount(pd)) do
		local id = pd.deck[i]
		deckOut[i] = { id = id, g = (pd.cards and pd.cards[id] and pd.cards[id].g) or false }
	end
	local snap = {
		name = player.Name, power = powerOf(pd), points = rec.points,
		wins = rec.wins, losses = rec.losses, rank = pd.rank or 0,
		deck = deckOut, gear = gear.equipped, at = os.time(),
	}
	local key = "u_" .. player.UserId
	snapshotCache[key] = snap
	pcall(function() SnapStore:SetAsync(key, snap) end)
	if PointStore then
		pcall(function() PointStore:SetAsync(player.UserId, rec.points) end)
	end
	local found = false
	for _, k in ipairs(boardOrder) do if k == key then found = true end end
	if not found then boardOrder[#boardOrder + 1] = key end
end

-- ---------------------------------------------------------------- 대결
local function opponentSide(op)
	return Shared.arenaSide(op.deck, op.cards, op.gear, op.rank or 0, op.name or "?")
end

local function playDuel(player, pd, op, seed)
	local rec = recordOf(pd)
	local gear = Core.gearOf(pd)
	local mySide = Shared.arenaSide(pd.deck, pd.cards, gear.equipped, pd.rank, player.Name)
	local theirSide = opponentSide(op)
	local usedSeed = seed or ((os.time() + player.UserId) % 2000000) + 7
	local duel = Shared.arenaDuel(mySide, theirSide, usedSeed)
	local reward = Shared.arenaRewards(duel.win, (usedSeed % 97) / 97)
	local change = Shared.arenaApplyRecord(rec, duel.win, reward)
	pd.jade = math.floor((pd.jade or 0) + reward.jade)
	pd.money = (pd.money or 0) + reward.gold

	local pts = rec.points
	if duel.win then
		Core.notify(player, ("결투 승리! 점수 +%d · 옥패 +%d · 금전 +%d"):format(reward.points, reward.jade, reward.gold), "gold")
		Core.hooks.banner("결투 승리!", ("%s · +%d점"):format(op.name or "?", reward.points), "jackpot")
	else
		Core.notify(player, ("결투 패배 · 점수 -%d · 금전 +%d"):format(Shared.ARENA.LOSS, reward.gold), "warn")
	end
	if change.up then
		Core.notify(player, "결투장 등급 상승! " .. Shared.arenaTierName(pts, "ko"), "gold")
		Core.hooks.banner("결투장 등급 상승!", Shared.arenaTierName(pts, "ko"), "rank")
	end
	task.spawn(function() publish(player, pd) end)
	return { duel = duel, reward = reward, change = change, points = pts }
end

-- ---------------------------------------------------------------- payload
local function opponentPayload(op)
	local tierIndex
	if op.titleKo then
		tierIndex = Shared.arenaTierIndex(op.points or 0)
	else
		tierIndex = Shared.arenaTierIndex(op.points or 0)
	end
	return {
		key = op.key, kind = op.kind, name = op.name, nameEn = op.nameEn,
		power = op.power, points = op.points, wins = op.wins, losses = op.losses,
		tierIndex = tierIndex,
		titleKo = op.titleKo or Shared.arenaTierName(op.points or 0, "ko"),
		titleEn = op.titleEn or Shared.arenaTierName(op.points or 0, "en"),
		icon = op.icon, icons = op.icons,
		tauntKo = op.tauntKo, tauntEn = op.tauntEn,
	}
end

local function payload(player, pd, opponents)
	local rec = recordOf(pd)
	local tierIndex = Shared.arenaTierIndex(rec.points)
	local nextTier, left = Shared.arenaNextTier(rec.points)
	local list = {}
	for _, op in ipairs(opponents or {}) do list[#list + 1] = opponentPayload(op) end
	return {
		kind = "arena",
		power = powerOf(pd),
		points = rec.points, wins = rec.wins, losses = rec.losses,
		tierIndex = tierIndex, tierKo = Shared.arenaTierName(rec.points, "ko"), tierEn = Shared.arenaTierName(rec.points, "en"),
		nextTierKo = nextTier and nextTier.ko or nil, nextTierEn = nextTier and nextTier.en or nil,
		nextPoints = left or 0, maxTier = (tierIndex >= Shared.ARENA_TIER_MAX - 1),
		opponents = list,
		winMin = Shared.ARENA.WIN_MIN, winMax = Shared.ARENA.WIN_MAX,
		jadeMin = Shared.ARENA.JADE_MIN, jadeMax = Shared.ARENA.JADE_MAX,
	}
end

local function findOpponent(player, pd, key)
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player and ("u_" .. other.UserId) == key then
			return liveOpponent(other)
		end
	end
	if snapshotCache[key] then return snapshotOpponent(key, snapshotCache[key]) end
	refreshBoard()
	if snapshotCache[key] then return snapshotOpponent(key, snapshotCache[key]) end
	local id = tostring(key or ""):match("^rival:(.+)$")
	if id then
		for _, rival in ipairs(Shared.ARENA_RIVALS) do
			if rival.id == id then return rivalOpponent(rival) end
		end
	end
	-- 알 수 없는 키 → 내 전투력 근처의 라이벌로 대신한다
	local nearest = Shared.arenaNearestRivals(powerOf(pd), 1)
	return nearest[1] and rivalOpponent(nearest[1]) or nil
end

local function push(player, opponents)
	local pd = Core.getData(player)
	if not pd then return end
	local list = opponents
	if not list then
		refreshBoard()
		list = pickOpponents(player, pd, Players:GetPlayers(), cachedSnapshots())
	end
	ARENA:FireClient(player, payload(player, pd, list))
end

-- ---------------------------------------------------------------- 원격
ARENA.OnServerEvent:Connect(function(player, action, arg, arg2)
	if type(action) ~= "string" then return end
	local pd = Core.getData(player)
	if not pd then return end
	recordOf(pd)

	if action == "Info" then
		push(player)
	elseif action == "Challenge" then
		local key = tostring(arg or "")
		local op = findOpponent(player, pd, key)
		if not op then
			Core.notify(player, "상대를 찾지 못했습니다", "warn")
			push(player)
			return
		end
		local seed = tonumber(arg2)
		local res = playDuel(player, pd, op, seed)
		local rec = recordOf(pd)
		local gear = Core.gearOf(pd)
		local mySide = Shared.arenaSide(pd.deck, pd.cards, gear.equipped, pd.rank, player.Name)
		ARENA:FireClient(player, {
			kind = "arenaDuel",
			opponent = opponentPayload(op),
			win = res.duel.win,
			events = res.duel.events,
			actions = res.duel.actions,
			reward = res.reward,
			change = res.change,
			points = rec.points, wins = rec.wins, losses = rec.losses,
			tierKo = Shared.arenaTierName(rec.points, "ko"), tierEn = Shared.arenaTierName(rec.points, "en"),
			tierIndex = Shared.arenaTierIndex(rec.points),
			power = powerOf(pd),
			mine = {
				name = player.Name, power = mySide.power,
				heroes = (function()
					local out = {}
					for _, h in ipairs(mySide.heroes) do out[#out + 1] = { id = h.id, icon = h.icon, maxHp = math.floor(h.maxHp), skill = h.skill } end
					return out
				end)(),
			},
			theirs = {
				name = op.name, power = opponentSide(op).power,
				heroes = (function()
					local out = {}
					for _, h in ipairs(opponentSide(op).heroes) do out[#out + 1] = { id = h.id, icon = h.icon, maxHp = math.floor(h.maxHp), skill = h.skill } end
					return out
				end)(),
			},
		})
		push(player)
	elseif action == "Refresh" then
		refreshBoard()
		push(player)
	end
end)

-- ---------------------------------------------------------------- 접속 · 주기 갱신
local function onPlayer(player)
	task.spawn(function()
		for _ = 1, 100 do
			if Core.playerData[player] then break end
			task.wait(0.1)
		end
		if not player.Parent then return end
		refreshBoard()
		push(player)
		task.delay(4, function()
			local pd = Core.getData(player)
			if pd and player.Parent then publish(player, pd) end
		end)
	end)
end

Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do onPlayer(p) end

task.spawn(function()
	while true do
		task.wait(120)
		refreshBoard()
	end
end)

-- 테스트용 노출
Core.arena = {
	recordOf = recordOf,
	powerOf = powerOf,
	pickOpponents = pickOpponents,
	opponentSide = opponentSide,
	playDuel = playDuel,
	payload = payload,
	rivalOpponent = rivalOpponent,
	snapshotOpponent = snapshotOpponent,
	liveOpponent = liveOpponent,
	findOpponent = findOpponent,
	publish = publish,
}

print("[PalaceDefense] 10_PvPArena 시작 — 1v1 결투장 (전투력·등급·상대 3명·대결 연출)")
