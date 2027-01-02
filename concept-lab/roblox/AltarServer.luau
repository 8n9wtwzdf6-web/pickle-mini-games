--!strict
-- STAR ALTAR · AltarServer (Roblox Script — ServerScriptService)
-- Authoritative roll / craft / upgrade / purchase flow. Logic lives in the Lune-verified modules
-- (RelicData, Rng, Economy, Progress, ShopCatalog) placed in ReplicatedStorage.ConceptLab.
-- This file is the Roblox glue only; it is syntax-checked by tests/run_all.sh and is NOT run in Lune.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local PolicyService = game:GetService("PolicyService")

local ConceptLab = ReplicatedStorage:WaitForChild("ConceptLab")
local Progress = require(ConceptLab:WaitForChild("Progress"))
local ShopCatalog = require(ConceptLab:WaitForChild("ShopCatalog"))
local Rng = require(ConceptLab:WaitForChild("Rng"))

local STORE = DataStoreService:GetDataStore("StarAltarProfiles_v1")
local AUTOSAVE_SEC = 30
local ACTION_COOLDOWN_SEC = 0.12

local actionRemote = Instance.new("RemoteEvent")
actionRemote.Name = "AltarAction"
actionRemote.Parent = ReplicatedStorage

local stateRemote = Instance.new("RemoteEvent")
stateRemote.Name = "AltarState"      -- server → client: { state = Progress.toTable(state), nowMs = n }
stateRemote.Parent = ReplicatedStorage

local rollRemote = Instance.new("RemoteEvent")
rollRemote.Name = "AltarRoll"        -- server → client: { outcomes = {...}, best = {...}, craft = {...} }
rollRemote.Parent = ReplicatedStorage

type Session = {
	state: any,
	policy: { ArePaidRandomItemsRestricted: boolean, IsPaidItemTradingAllowed: boolean },
	lastAction: number,
	dirty: boolean,
}

local sessions: { [Player]: Session } = {}

local function nowMs(): number
	return math.floor(workspace:GetServerTimeNow() * 1000)
end

local function pushState(player: Player)
	local s = sessions[player]
	if not s then return end
	stateRemote:FireClient(player, {
		state = Progress.toTable(s.state),
		nowMs = nowMs(),
		summary = Progress.summary(s.state, nowMs()),
		policy = s.policy,
	})
end

local function loadProfile(player: Player): any
	local ok, data = pcall(function()
		return STORE:GetAsync("p_" .. tostring(player.UserId))
	end)
	if ok and type(data) == "string" then
		local decoded = nil
		pcall(function() decoded = game:GetService("HttpService"):JSONDecode(data) end)
		return Progress.fromTable(decoded, nowMs())
	end
	return Progress.new(nowMs())
end

local function saveProfile(player: Player)
	local s = sessions[player]
	if not s then return end
	local encoded = game:GetService("HttpService"):JSONEncode(Progress.toTable(s.state))
	pcall(function()
		STORE:SetAsync("p_" .. tostring(player.UserId), encoded)
	end)
	s.dirty = false
end

local function fetchPolicy(player: Player)
	local ok, info = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end)
	if ok and type(info) == "table" then
		return {
			ArePaidRandomItemsRestricted = info.ArePaidRandomItemsRestricted == true,
			IsPaidItemTradingAllowed = info.IsPaidItemTradingAllowed == true,
		}
	end
	-- Fail closed: if policy cannot be read, treat probability-adjustment purchases as restricted.
	return { ArePaidRandomItemsRestricted = true, IsPaidItemTradingAllowed = false }
end

-- ---------------------------------------------------------------- actions
local handlers: { [string]: (Player, Session, any) -> () } = {}

handlers.roll = function(player, s, _payload)
	local outcome, reason = Progress.roll(s.state, math.random(), nowMs())
	if reason then
		rollRemote:FireClient(player, { error = reason })
		return
	end
	s.dirty = true
	rollRemote:FireClient(player, { outcomes = { outcome }, best = outcome })
	pushState(player)
end

handlers.multi = function(player, s, _payload)
	local rolls = table.create(10)
	for i = 1, 10 do rolls[i] = math.random() end
	local outcomes, best, reason = Progress.rollMany(s.state, rolls, nowMs())
	if reason then
		rollRemote:FireClient(player, { error = reason })
		return
	end
	s.dirty = true
	rollRemote:FireClient(player, { outcomes = outcomes, best = best })
	pushState(player)
end

handlers.craft = function(player, s, payload)
	local relicId = type(payload) == "table" and payload.relicId or nil
	if type(relicId) ~= "string" then return end
	local ok, result = Progress.craft(s.state, relicId)
	s.dirty = true
	rollRemote:FireClient(player, { craft = { ok = ok, result = result, relicId = relicId } })
	pushState(player)
end

handlers.upgrade = function(player, s, payload)
	local id = type(payload) == "table" and payload.id or nil
	if type(id) ~= "string" then return end
	local ok, result = Progress.buyUpgrade(s.state, id)
	s.dirty = true
	rollRemote:FireClient(player, { upgrade = { ok = ok, result = result, id = id } })
	pushState(player)
end

handlers.equip = function(player, s, payload)
	local relicId = type(payload) == "table" and payload.relicId or nil
	if type(relicId) ~= "string" then return end
	local ok, msg = Progress.toggleEquip(s.state, relicId)
	s.dirty = true
	rollRemote:FireClient(player, { equip = { ok = ok, msg = msg, relicId = relicId } })
	pushState(player)
end

handlers.idle = function(player, s, _payload)
	Progress.collectIdle(s.state, nowMs())
	s.dirty = true
	pushState(player)
end

-- Purchases that adjust odds (행운 각인 패스, 각성 촉진제) are Probability-Adjustment Items under
-- Roblox's Paid Random Items policy → allowed only when ArePaidRandomItemsRestricted is false.
local function paidRandomAllowed(s: Session, itemId: string): boolean
	if ShopCatalog.classification(itemId) == "deterministic" then
		return true
	end
	return not s.policy.ArePaidRandomItemsRestricted
end

actionRemote.OnServerEvent:Connect(function(player: Player, action: string, payload: any)
	local s = sessions[player]
	if not s or type(action) ~= "string" then return end
	local t = os.clock()
	if t - s.lastAction < ACTION_COOLDOWN_SEC then return end
	s.lastAction = t

	if action == "purchase_check" then
		local itemId = type(payload) == "table" and payload.itemId or nil
		if type(itemId) ~= "string" then return end
		rollRemote:FireClient(player, { purchaseCheck = { itemId = itemId, allowed = paidRandomAllowed(s, itemId) } })
		return
	end

	local h = handlers[action]
	if h then
		h(player, s, payload)
	end
end)

-- ---------------------------------------------------------------- passes & products (Roblox)
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, wasPurchased: boolean)
	if not wasPurchased then return end
	local s = sessions[player]
	if not s then return end
	for _, p in ipairs(ShopCatalog.PASSES) do
		if p.robloxPassId == passId or p.id == tostring(passId) then
			if not paidRandomAllowed(s, p.id) then return end
			Progress.setPass(s.state, p.id, true)
			s.dirty = true
			pushState(player)
			return
		end
	end
end)

MarketplaceService.ProcessReceipt = function(receiptInfo)
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	local s = player and sessions[player]
	if not player or not s then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	for _, p in ipairs(ShopCatalog.PRODUCTS) do
		if p.robloxProductId == receiptInfo.ProductId then
			if not paidRandomAllowed(s, p.id) then
				return Enum.ProductPurchaseDecision.PurchaseGranted -- nothing granted; production code should refund-safe-log
			end
			local ok = Progress.applyProduct(s.state, p.id, nowMs())
			if ok then
				s.dirty = true
				pushState(player)
				saveProfile(player)
				return Enum.ProductPurchaseDecision.PurchaseGranted
			end
		end
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

-- ---------------------------------------------------------------- lifecycle
Players.PlayerAdded:Connect(function(player: Player)
	sessions[player] = {
		state = loadProfile(player),
		policy = fetchPolicy(player),
		lastAction = 0,
		dirty = false,
	}
	Progress.collectIdle(sessions[player].state, nowMs())
	pushState(player)
end)

Players.PlayerRemoving:Connect(function(player: Player)
	saveProfile(player)
	sessions[player] = nil
end)

game:BindToClose(function()
	for player in pairs(sessions) do
		saveProfile(player)
	end
end)

task.spawn(function()
	while true do
		task.wait(AUTOSAVE_SEC)
		for player, s in pairs(sessions) do
			if s.dirty then saveProfile(player) end
		end
	end
end)

local valid, errors = ShopCatalog.validate()
if not valid then
	warn("[STAR ALTAR] ShopCatalog invalid: " .. table.concat(errors, " | "))
end
local _ = Rng.TIDE_CYCLE
