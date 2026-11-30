--[[ ============================================================
  08_Monetization  (Script)
  붙여넣는 곳 : ServerScriptService → Script, 이름 "08_Monetization"  (01~07 뒤)

  수익화 · 옥패(제2화폐) · 옥패 소환
    · PalaceShared.GAMEPASSES / DEV_PRODUCTS 를 그대로 쓴다 (id = 0 이면 아직 미발행)
    · MarketplaceService.ProcessReceipt — DataStore 구매 이력으로 중복 지급을 막는다
    · UserOwnsGamePassAsync — 게임패스 보유 확인 후 효과 적용
    · Studio(미발행 id=0) 에서는 로벅스 없이 바로 지급되는 테스트 모드
    · 옥패 소환: 1회 / 5회, 일반·희귀·영웅·전설 + 황금 변이 + 천장(40회, 행운의 옥패 30회)
  실제 판매를 켜려면 Creator Hub 에서 상품을 만든 뒤 PalaceShared 의 id 만 바꾼다.
  ============================================================ ]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local RunService = game:GetService("RunService")

local Shared = require(ReplicatedStorage:WaitForChild("PalaceShared"))
local Core = require(script.Parent:WaitForChild("PalaceCore"))

local IS_STUDIO = RunService:IsStudio()
local GACHA = Shared.GACHA
local MON = Core.getRemote(Shared.REMOTES.MONETIZE)

-- ---------------------------------------------------------------- 저장소 (실패해도 게임은 돈다)
local function openStore(name)
	local ok, store = pcall(function() return DataStoreService:GetDataStore(name) end)
	if ok and store then return store end
	return nil
end

local STORE = openStore("PalaceDefenseV3_Purchases")
local memory = {}      -- STORE 를 못 쓸 때의 이번 세션 기억

local function storeGet(key)
	if STORE then
		local ok, value = pcall(function() return STORE:GetAsync(key) end)
		if ok then return value end
	end
	return memory[key]
end

local function storeSet(key, value)
	memory[key] = value
	if not STORE then return false end
	local ok = pcall(function() STORE:SetAsync(key, value) end)
	return ok
end

-- ---------------------------------------------------------------- 상품 · 게임패스 찾기
local function productKeyById(productId)
	productId = tonumber(productId)
	if not productId or productId <= 0 then return nil end
	for key, item in pairs(Shared.DEV_PRODUCTS) do
		if item.id == productId then return key end
	end
	return nil
end

local function passKeyById(passId)
	passId = tonumber(passId)
	if not passId or passId <= 0 then return nil end
	for key, item in pairs(Shared.GAMEPASSES) do
		if item.id == passId then return key end
	end
	return nil
end

-- id 가 0 이면 아직 발행하지 않은 상품 → Studio 에서만 무료 테스트 지급
local function isSandbox(entry)
	return entry ~= nil and (tonumber(entry.id) or 0) <= 0
end

-- ---------------------------------------------------------------- 게임패스 보유 확인
local passCache = {}   -- [userId] = { DoubleSpeed = true, ... }

local function refreshPasses(player)
	local owned = {}
	local found = false
	for key, item in pairs(Shared.GAMEPASSES) do
		if (tonumber(item.id) or 0) > 0 then
			local ok, has = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, item.id)
			end)
			if ok and has then owned[key] = true; found = true end
		end
	end
	local cached = passCache[player.UserId]
	if cached then
		for key in pairs(cached) do owned[key] = true end
	end
	passCache[player.UserId] = owned
	local pd = Core.getData(player)
	if pd then
		pd.passes = owned
		pd.royalBonus = owned.VIPRoyal and 0.25 or 0
	end
	return owned
end

local function passOwned(player, key)
	local pd = Core.getData(player)
	if pd and pd.passes and pd.passes[key] then return true end
	local cached = passCache[player.UserId]
	return cached ~= nil and cached[key] == true
end

local function applyWalkSpeed(player)
	if not passOwned(player, "DoubleSpeed") then return end
	local char = player.Character
	if not char or not char.FindFirstChildOfClass then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = 32
	end
end

-- ---------------------------------------------------------------- 옥패 지급
local function addJade(pd, n)
	if not pd then return 0 end
	pd.jade = math.max(0, math.floor((pd.jade or 0) + n))
	return pd.jade
end

local function noticeJade(player, pd, gained)
	Core.notify(player, ("옥패 +%d · 보유 %d"):format(gained, math.floor(pd.jade or 0)), "gold")
end

-- ---------------------------------------------------------------- 상품 지급 (구매 · 테스트 공용)
local function grantProduct(player, key)
	local pd = Core.getData(player)
	local item = Shared.DEV_PRODUCTS[key]
	if not pd or not item then return false, "알 수 없는 상품입니다" end
	-- V9 기간제 이용권 (1일 / 7일) — 만료되면 다시 구매해 연장한다
	if item.passId then
		local r = Core.passGrant(pd, item.passId, item.passHours)
		Core.syncPassFlags(pd)
		local def = Shared.PASS_BY_ID[item.passId]
		local left = Core.passLabel(r.left, "ko")
		Core.notify(player, string.format("%s 시작 · 남은 시간 %s", def and def.ko or item.passId, left), "gold")
		Core.hooks.banner("이용권 시작!", string.format("%s · %s", def and def.ko or "", tostring(item.passHours) .. "시간"), "rank")
		pcall(function() applyWalkSpeed(player) end)
		pd.purchases = (pd.purchases or 0) + 1
		Core.syncPlayer(player)
		return true
	end
	if key == "Jade100" or key == "Jade500" then
		local n = item.jade or 100
		addJade(pd, n)
		noticeJade(player, pd, n)
		Core.hooks.banner("옥패 충전!", ("옥패 +%d"):format(n), "rank")
	elseif item.gearBox then
		local rarity = math.random() < 0.3 and "legendary" or "epic"
		local pool = Shared.gearPoolOf(rarity)
		local pick = pool[math.random(1, math.max(1, #pool))]
		if pick then
			local res = Core.grantGear(pd, pick.id, true)
			Core.notify(player, (res and res.dup) and ("중복 장비 · 옥패 +%d"):format(res.jade or 0)
				or ("장비 획득! " .. Shared.gearName(pick.id, "ko")), "gold")
			Core.hooks.banner("장비 획득!", Shared.gearName(pick.id, "ko"), "jackpot")
		end
	elseif key == "ThroneRevive" then
		Core.world.throneMax = Core.world.throneMax + 150
		Core.world.throneHp = math.min(Core.world.throneMax,
			Core.world.throneHp + math.max(Core.world.throneMax * 0.5, 120))
		Core.hooks.banner("어좌 복원!", "HP 50% 회복 · 최대 HP +150", "rank")
	end
	pd.purchases = (pd.purchases or 0) + 1
	Core.syncPlayer(player)
	return true
end

local function unlockPass(player, key)
	local item = Shared.GAMEPASSES[key]
	if not item then return false end
	local pd = Core.getData(player)
	-- V9: 영구 게임패스를 더 이상 팔지 않는다. 남은 구매는 7일 이용권으로 지급.
	local passId = Shared.GAMEPASS_LEGACY_MAP and Shared.GAMEPASS_LEGACY_MAP[key] or nil
	if pd and passId then
		local r = Core.passGrant(pd, passId, 168)
		Core.syncPassFlags(pd)
		Core.notify(player, string.format("%s · 7일 이용권으로 지급 (남은 %s)",
			Shared.PASS_BY_ID[passId] and Shared.PASS_BY_ID[passId].ko or passId, Core.passLabel(r.left, "ko")), "gold")
		Core.hooks.banner("이용권 시작!", (Shared.PASS_BY_ID[passId] and Shared.PASS_BY_ID[passId].ko or passId) .. " · 7일", "rank")
	else
		Core.notify(player, "이 게임패스는 종료되었습니다 — 상점의 1일/7일 이용권을 이용하세요", "warn")
	end
	if key == "DoubleSpeed" or (passId == "speed") then if applyWalkSpeed then applyWalkSpeed(player) end end
	Core.syncPlayer(player)
	return true
end

-- ---------------------------------------------------------------- ProcessReceipt (중복 지급 방지)
local function receiptKey(receiptInfo)
	return "r_" .. tostring(receiptInfo.PurchaseId or (receiptInfo.PlayerId .. "_" .. receiptInfo.ProductId))
end

local function processReceipt(receiptInfo)
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then return Enum.ProductPurchaseDecision.NotProcessedYet end
	local key = productKeyById(receiptInfo.ProductId)
	if not key then
		warn("[PalaceDefense] 알 수 없는 DevProduct " .. tostring(receiptInfo.ProductId))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local rk = receiptKey(receiptInfo)
	if storeGet(rk) then
		return Enum.ProductPurchaseDecision.PurchaseGranted   -- 이미 지급한 영수증
	end
	local ok = grantProduct(player, key)
	if not ok then return Enum.ProductPurchaseDecision.NotProcessedYet end
	storeSet(rk, { key = key, userId = receiptInfo.PlayerId, at = os.time() })
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

pcall(function()
	MarketplaceService.ProcessReceipt = processReceipt
end)

pcall(function()
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, wasPurchased)
		if not wasPurchased then return end
		local key = passKeyById(passId)
		if key then unlockPass(player, key) end
	end)
end)

-- ---------------------------------------------------------------- 옥패 소환
local function summonOrigin(player)
	local pos = Core.charPosition(player)
	if pos then return pos.X + 4, pos.Z + 4 end
	return 4, -60
end

local function spawnAllies(player, kind, count)
	local x, z = summonOrigin(player)
	for i = 1, count do
		Core.hooks.spawnUnit(kind, x + (i - 1) * 6, z, { x = x + (i - 1) * 6, z = z }, player)
	end
end

local function applyReward(player, pd, reward, golden)
	local mul = golden and 2 or 1
	local kind = reward.kind
	if kind == "money" then
		pd.money = pd.money + (reward.amount or 0) * mul
	elseif kind == "wood" then
		pd.wood = pd.wood + (reward.amount or 0) * mul
	elseif kind == "stone" then
		pd.stone = pd.stone + (reward.amount or 0) * mul
	elseif kind == "jade" then
		addJade(pd, (reward.amount or 0) * mul)
	elseif kind == "unit" then
		spawnAllies(player, reward.unitKind, (reward.count or 1) * mul)
	elseif kind == "buff" then
		local dur = (reward.dur or 60) * mul
		if reward.buff == "atk" then
			pd.atkBuff = math.max(pd.atkBuff or 0, dur)
		elseif reward.buff == "gather" then
			pd.gatherBuff = math.max(pd.gatherBuff or 0, dur)
		end
	elseif kind == "judgment" then
		Core.hooks.damageAllEnemies((reward.amount or 300) * mul, player)
	elseif kind == "royal" then
		spawnAllies(player, "geumwi", (reward.count or 2) * mul)
		pd.atkBuff = math.max(pd.atkBuff or 0, (reward.dur or 90))
	end
end

-- count 회 소환: 결과 목록을 돌려준다 (클라이언트가 언어에 맞춰 그린다)
local function rollSummons(player, pd, count)
	local lucky = passOwned(player, "LuckySummon")
	local limit = Shared.gachaPityLimit(lucky)
	local results = {}
	for i = 1, count do
		local tier = Shared.gachaTier(math.random(), pd.gachaPity or 0, limit, lucky)
		local pool = Shared.gachaPoolOf(tier)
		local reward = pool[math.random(1, math.max(1, #pool))]
		local golden = (tier ~= "common") and (math.random() < GACHA.GOLDEN_CHANCE)
		local card = nil
		if reward then
			applyReward(player, pd, reward, golden)
			-- V5: 같은 등급의 영웅 카드를 영구 도감에 지급하고 빈 덱 칸에 자동 장착한다
			local heroPool = Shared.heroPoolOf(tier)
			local hero = (#heroPool > 0) and heroPool[math.random(1, #heroPool)] or nil
			if hero then
				card = hero.id
				pd.cards = pd.cards or {}
				local owned = pd.cards[hero.id] or { n = 0, g = false }
				owned.n = (owned.n or 0) + 1
				if golden then owned.g = true end
				pd.cards[hero.id] = owned
				pd.deck = pd.deck or {}
				if #pd.deck < (Shared.DECK_SLOTS or 4) then
					local inDeck = false
					for _, id in ipairs(pd.deck) do if id == hero.id then inDeck = true end end
					if not inDeck then pd.deck[#pd.deck + 1] = hero.id end
				end
			end
			-- V6: 소환에서 장비도 나온다 (55% · 등급에 맞는 장비)
			local gearId = nil
			if math.random() < 0.55 then
				local gr = tier == "legendary" and (math.random() < 0.25 and "mythic" or "legendary")
					or (tier == "epic" and "epic" or (tier == "rare" and "rare" or "common"))
				local gpool = Shared.gearPoolOf(gr)
				local gpick = gpool[math.random(1, math.max(1, #gpool))]
				if gpick then
					Core.grantGear(pd, gpick.id, true)
					gearId = gpick.id
				end
			end
			results[#results + 1] = { id = reward.id, tier = tier, golden = golden and true or false, card = card, gear = gearId }
		end
		if tier == "legendary" then
			pd.gachaPity = 0
			pd.gachaPower = (pd.gachaPower or 0) + 1
		else
			pd.gachaPity = (pd.gachaPity or 0) + 1
		end
	end
	return results
end

local gachaBusy = {}   -- [player] = true (연타 방지)

local function doGacha(player, count)
	count = tonumber(count) or 1
	if count ~= 1 and count ~= 5 then count = 1 end
	local pd = Core.getData(player)
	if not pd then return end
	if gachaBusy[player] then return end
	local cost = Shared.gachaCost(count)
	if (pd.jade or 0) < cost then
		Core.notify(player, ("옥패가 부족합니다 (필요 %d · 보유 %d)"):format(cost, math.floor(pd.jade or 0)), "warn")
		MON:FireClient(player, {
			kind = "gacha", results = {}, jade = math.floor(pd.jade or 0),
			pity = pd.gachaPity or 0, pityLimit = Shared.gachaPityLimit(passOwned(player, "LuckySummon")),
		})
		return
	end
	gachaBusy[player] = true
	addJade(pd, -cost)
	local results = rollSummons(player, pd, count)

	local best = "common"
	local order = { common = 0, rare = 1, epic = 2, legendary = 3 }
	local goldenAny = false
	for _, r in ipairs(results) do
		if order[r.tier] > order[best] then best = r.tier end
		if r.golden then goldenAny = true end
	end
	if best == "legendary" then
		Core.hooks.banner("전설 강림!", goldenAny and "황금 변이!" or "옥패 소환 · 전설", "jackpot")
	elseif best == "epic" then
		Core.hooks.banner("영웅 소환!", goldenAny and "황금 변이!" or "옥패 소환", "rank")
	end

	MON:FireClient(player, {
		kind = "gacha",
		results = results,
		jade = math.floor(pd.jade or 0),
		pity = pd.gachaPity or 0,
		pityLimit = Shared.gachaPityLimit(passOwned(player, "LuckySummon")),
	})
	Core.syncPlayer(player)
	gachaBusy[player] = nil
end

-- ---------------------------------------------------------------- 상점 정보
local function shopPayload(player)
	local pd = Core.getData(player)
	local lucky = Core.passActive(pd, "lucky")
	local products, passes = {}, {}
	for _, key in ipairs(Shared.DEV_PRODUCT_ORDER) do
		local item = Shared.DEV_PRODUCTS[key]
		-- V9: 이용권 상품(Pass_*)은 아래 passes 목록에서 1일/7일로 보여 준다
		if not item.passId then
			products[#products + 1] = {
				key = key, icon = item.icon, name = item.name, nameEn = item.nameEn,
				desc = item.desc, descEn = item.descEn, sandbox = isSandbox(item),
			}
		end
	end
	-- V9: 기간제 이용권 5종 — 남은 시간과 1일/7일 상품 키
	for _, def in ipairs(Shared.PASS_CATALOG) do
		local left = Core.passLeft(pd, def.id)
		local tiers = {}
		for _, hours in ipairs(Shared.PASS_HOURS) do
			tiers[#tiers + 1] = { hours = hours, key = "Pass_" .. def.id .. "_" .. tostring(hours),
				jade = (hours == 24) and def.price[1] or def.price[2] }
		end
		passes[#passes + 1] = {
			key = def.id, icon = def.icon, name = def.ko, nameEn = def.en,
			desc = def.dko, descEn = def.den,
			owned = Core.passActive(pd, def.id), left = left,
			leftText = left > 0 and Core.passLabel(left, "ko") or nil,
			leftTextEn = left > 0 and Core.passLabel(left, "en") or nil,
			tiers = tiers,
		}
	end
	return {
		kind = "shop",
		studio = IS_STUDIO,
		products = products,
		passes = passes,
		jade = math.floor((pd and pd.jade) or 0),
		pity = (pd and pd.gachaPity) or 0,
		pityLimit = Shared.gachaPityLimit(lucky),
		cost1 = Shared.CFG.GACHA_COST1,
		cost5 = Shared.CFG.GACHA_COST5,
	}
end

-- ---------------------------------------------------------------- 원격 액션
MON.OnServerEvent:Connect(function(player, action, arg1)
	if type(action) ~= "string" then return end
	local pd = Core.getData(player)
	if not pd then return end

	if action == "Info" then
		refreshPasses(player)
		MON:FireClient(player, shopPayload(player))
	elseif action == "Gacha" then
		doGacha(player, arg1)
	elseif action == "BuyProduct" then
		local key = tostring(arg1 or "")
		local item = Shared.DEV_PRODUCTS[key]
		if not item then return end
		if isSandbox(item) then
			if not IS_STUDIO then
				Core.notify(player, "상품 ID가 아직 연결되지 않았습니다", "warn")
				return
			end
			grantProduct(player, key)
			MON:FireClient(player, shopPayload(player))
		else
			local ok = pcall(function()
				MarketplaceService:PromptProductPurchase(player, item.id)
			end)
			if not ok then Core.notify(player, "상품 ID가 아직 연결되지 않았습니다", "warn") end
		end
	elseif action == "BuyPass" then
		local key = tostring(arg1 or "")
		local item = Shared.GAMEPASSES[key]
		if not item then return end
		if isSandbox(item) then
			if not IS_STUDIO then
				Core.notify(player, "상품 ID가 아직 연결되지 않았습니다", "warn")
				return
			end
			unlockPass(player, key)
			MON:FireClient(player, shopPayload(player))
		else
			local ok = pcall(function()
				MarketplaceService:PromptGamePassPurchase(player, item.id)
			end)
			if not ok then Core.notify(player, "상품 ID가 아직 연결되지 않았습니다", "warn") end
		end
	end
end)

-- ---------------------------------------------------------------- 접속
local function onPlayerAdded(player)
	task.spawn(function()
		for _ = 1, 60 do
			if Core.playerData[player] then break end
			task.wait(0.1)
		end
		if not player.Parent then return end
		refreshPasses(player)
		applyWalkSpeed(player)
		Core.syncPlayer(player)
	end)
	player.CharacterAdded:Connect(function()
		task.wait(0.6)
		applyWalkSpeed(player)
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	onPlayerAdded(player)
end

Players.PlayerRemoving:Connect(function(player)
	passCache[player.UserId] = nil
	gachaBusy[player] = nil
end)

-- 테스트용: 서버가 스스로 한 번 검증할 수 있게 함수를 노출한다
Core.monetize = {
	grantProduct = grantProduct,
	unlockPass = unlockPass,
	processReceipt = processReceipt,
	doGacha = doGacha,
	rollSummons = rollSummons,
	shopPayload = shopPayload,
	addJade = addJade,
}

print("[PalaceDefense] 08_Monetization 시작 — 옥패 · 상점 · 소환 (Studio 테스트 모드: " .. tostring(IS_STUDIO) .. ")")
