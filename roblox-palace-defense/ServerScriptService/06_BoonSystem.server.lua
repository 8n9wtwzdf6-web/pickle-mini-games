--[[ ============================================================
  06_BoonSystem  (Script)
  붙여넣는 곳 : ServerScriptService → Script, 이름 "06_BoonSystem"  (05 뒤 · 07 앞)

  궁궐 디펜스 V11.1 — 웨이브 클리어 3택 부적(Boon) 카드
    · 웨이브를 깰 때마다 카드 3장을 뽑아 플레이어마다 따로 보여 준다 (로그라이크 중첩)
    · 어명이 내리는 4의 배수 웨이브에서는 열지 않는다 — 선택창이 겹치지 않게
    · 15초 안에 고르지 않으면 서버가 가장 좋은 카드로 자동 선택 (AI 자동사냥은 1.2초)
    · 즉시 효과: 성벽 보강(어좌 최대 HP +150) · 긴급 증원(창병·포수 소환)
    · 지속 효과: 중첩만 쌓고, 전투(02)와 스킬(03)이 PalaceCore.boonMul 로 읽는다
    · 1웨이브 시작(새 판) · 환생 · 재접속에서 초기화, 05_Persistence 가 저장본에 담는다
  카드 표와 수치는 PalaceShared.BOON 한 곳에만 있다 (06_BoonUI 도 같은 표를 본다).
  ============================================================ ]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = require(ReplicatedStorage:WaitForChild("PalaceShared"))
local Core = require(script.Parent:WaitForChild("PalaceCore"))

local Boon = Shared.BOON
local REMOTE = Core.getRemote(Shared.REMOTES.BOON)

-- ---------------------------------------------------------------- 오퍼 상태
-- offers[player] = { ids = {카드3}, wave = n, left = 초, auto = bool }
local offers = {}

local function boonsOf(player)
	local pd = Core.getData(player)
	if not pd then return nil, nil end
	return pd, Core.boonsOf(pd)
end

local function isAuto(pd)
	-- V10 AI 자동사냥 중이면 카드도 빨리 넘긴다
	if pd and type(pd.v10) == "table" and pd.v10.autoHunt then return true end
	if Core.world and Core.world.autoSkip then return true end
	return false
end

local function sendOffer(player, offer)
	if not player or not player.Parent or not offer then return end
	local pd, st = boonsOf(player)
	if not st then return end
	REMOTE:FireClient(player, {
		kind = "boonOffer",
		ids = offer.ids,
		wave = offer.wave,
		secs = offer.left,
		maxSecs = offer.auto and Boon.AUTO_FAST or Boon.AUTO_SECONDS,
		auto = offer.auto and true or false,
		stacks = st,
	})
end

local function sendState(player, extra)
	if not player or not player.Parent then return end
	local pd, st = boonsOf(player)
	if not st then return end
	local payload = {
		kind = "boonState",
		stacks = st,
		count = Boon.count(st),
		total = Boon.totalStacks(st),
		atk = Boon.mul(st, "atk"),
		gold = Boon.mul(st, "gold"),
		xp = Boon.mul(st, "xp"),
		jade = Boon.jadeBonus(st),
		summary = Boon.summary(st, "ko"),
	}
	if type(extra) == "table" then
		for k, v in pairs(extra) do payload[k] = v end
	end
	REMOTE:FireClient(player, payload)
end

-- ---------------------------------------------------------------- 즉시 효과
local function healThrone(amount)
	local w = Core.world
	w.throneHp = math.min(w.throneMax, w.throneHp + amount)
end

local function applyImmediate(player, pd, id)
	if id == "wall" then
		local w = Core.world
		w.throneMax = w.throneMax + 150
		healThrone(150)
		Core.hooks.banner("성벽 보강", "어좌 최대 HP +150 · 즉시 회복", "gold")
	elseif id == "reinforce" then
		-- 정전(어좌) 앞에 창병·포수 한 기씩
		local th = Shared.THRONE
		local kinds = { "changbyeong", "posu" }
		for i, kind in ipairs(kinds) do
			local x = th.x + (i == 1 and -8 or 8)
			local z = th.z + 34
			Core.hooks.spawnUnit(kind, x, z, { x = x, z = z }, player)
			Core.hooks.burst(x, 3, z, Color3.fromRGB(255, 224, 160), 10, 5)
		end
	end
end

-- ---------------------------------------------------------------- 선택
local function pickFor(player, id, auto)
	local offer = offers[player]
	if not offer then return false, "noff" end
	if not id or not table.find(offer.ids, id) then return false, "notoffered" end
	local pd, st = boonsOf(player)
	if not pd or not st then return false, "noplayer" end
	if not Boon.addStack(st, id) then return false, "maxed" end

	applyImmediate(player, pd, id)
	offers[player] = nil

	local card = Boon.BY_ID[id]
	local n = Boon.stack(st, id)
	Core.notify(player, string.format("부적 · %s %d/%d%s", Boon.name(id, "ko"), n, card.max,
		auto and " (자동)" or ""), "gold")
	if card.rarity == "legendary" then
		Core.hooks.banner("전설 부적!", Boon.name(id, "ko") .. " " .. n .. "중첩", "jackpot")
	end
	Core.syncPlayer(player)
	sendState(player, { picked = id, stack = n, max = card.max, rarity = card.rarity, auto = auto and true or false })
	REMOTE:FireClient(player, { kind = "boonClose" })
	return true
end

-- ---------------------------------------------------------------- 오퍼 열기
local function openOffer(player, wave)
	if not player or not player.Parent then return nil end
	if offers[player] then return nil end                    -- 이미 떠 있으면 그대로 둔다
	if wave <= 0 then return nil end
	if wave % Boon.EDICT_EVERY == 0 then return nil end      -- 어명 웨이브는 비켜 준다
	local pd, st = boonsOf(player)
	if not st then return nil end
	local ids = Boon.roll(st, wave, Core.rng, Boon.MAX_CARDS)
	if #ids == 0 then return nil end                          -- 모든 카드가 최대 중첩
	local auto = isAuto(pd)
	local offer = { ids = ids, wave = wave, auto = auto, left = auto and Boon.AUTO_FAST or Boon.AUTO_SECONDS }
	offers[player] = offer
	sendOffer(player, offer)
	return offer
end

local -- 02 가 웨이브 클리어 직후 부른다
Core.hooks.boonWave = function(wave)
	for _, player in ipairs(Players:GetPlayers()) do
		openOffer(player, tonumber(wave) or Core.world.wave)
	end
end

-- 새 판(1웨이브) · 환생 · 재접속
Core.hooks.boonReset = function(player)
	if player then
		local pd = boonsOf(player)
		if pd then pd.boons = {} end
		offers[player] = nil
		sendState(player)
		sendClose(player)
		return true
	end
	for _, p in ipairs(Players:GetPlayers()) do
		Core.hooks.boonReset(p)
	end
	return true
end

function sendClose(player)
	if player and player.Parent then REMOTE:FireClient(player, { kind = "boonClose" }) end
end

-- ---------------------------------------------------------------- 원격
REMOTE.OnServerEvent:Connect(function(player, action, arg)
	if type(action) ~= "string" then return end
	if action == "Pick" then
		local ok, reason = pickFor(player, arg, false)
		if not ok then
			if reason == "maxed" then Core.notify(player, "이미 최대 중첩입니다", "warn") end
			sendState(player)
		end
	elseif action == "State" then
		local offer = offers[player]
		if offer then sendOffer(player, offer) end
		sendState(player)
	end
end)

-- ---------------------------------------------------------------- 자동 선택 타이머
RunService.Heartbeat:Connect(function(dt)
	if not next(offers) then return end
	local w = Core.world
	for player, offer in pairs(offers) do
		if not player.Parent then
			offers[player] = nil
		elseif not w.waveOn and w.countdown <= 0 and not w.retry then
			offers[player] = nil                    -- 판이 끝났으면 카드를 거둔다
		else
			offer.left -= dt
			if offer.left <= 0 then
				local pd, st = boonsOf(player)
				local id = st and Boon.best(offer.ids, st) or nil
				offer.left = 0
				if id then
					pickFor(player, id, true)
				else
					offers[player] = nil
					REMOTE:FireClient(player, { kind = "boonClose" })
				end
			end
		end
	end
end)

-- ---------------------------------------------------------------- 접속/이탈
Players.PlayerRemoving:Connect(function(player)
	offers[player] = nil
end)

Players.PlayerAdded:Connect(function(player)
	task.delay(3, function()
		if player.Parent then sendState(player) end
	end)
end)

for _, player in ipairs(Players:GetPlayers()) do
	task.delay(3, function()
		if player.Parent then sendState(player) end
	end)
end

print("[PalaceDefense] 06_BoonSystem 시작 — 웨이브 클리어 3택 부적 " .. tostring(#Boon.CARDS) .. "종")
