--!strict
-- STAR ALTAR · Progress — authoritative player state + roll/craft/upgrade/equip flow
-- Pure Luau (no Roblox globals) so Lune can verify the exact logic the Roblox server runs.

local RelicData = require("./RelicData")
local Rng = require("./Rng")
local Economy = require("./Economy")
local ShopCatalog = require("./ShopCatalog")

local Progress = {}

local UPGRADE_IDS = { "luck", "speed", "slots", "yield", "multi", "autosell" }

function Progress.new(nowMs: number?): any
	local now = nowMs or 0
	return {
		v = 1,
		dust = 0,
		relics = {},        -- [relicId] = { count = n, dups = n }
		equipped = {},      -- ordered list of relicIds (displayed on the altar)
		up = { luck = 0, speed = 0, slots = 0, yield = 0, multi = 0, autosell = 0 },
		stats = { rolls = 0, crafts = 0, starups = 0 },
		passes = {},        -- [passId] = true
		flags = { auto = false, sound = true },
		born = now,
		lastSeen = now,
		boostUntil = 0,     -- epoch ms: 각성 촉진제 expiry
		cooldownUntil = 0,  -- epoch ms: next allowed roll
	}
end

local function isFiniteNumber(v: any): boolean
	return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

-- Defensive load: whitelists relic ids, clamps every number, drops unknown fields.
function Progress.fromTable(data: any, nowMs: number?): any
	local now = nowMs or 0
	local s = Progress.new(now)
	if type(data) ~= "table" then return s end

	if isFiniteNumber(data.dust) then s.dust = math.max(0, data.dust) end
	if isFiniteNumber(data.born) then s.born = data.born end
	if isFiniteNumber(data.lastSeen) then s.lastSeen = data.lastSeen end
	if isFiniteNumber(data.boostUntil) then s.boostUntil = math.max(0, data.boostUntil) end

	if type(data.up) == "table" then
		for _, id in ipairs(UPGRADE_IDS) do
			local u = Economy.UPGRADE_BY_ID[id]
			local lv = data.up[id]
			if isFiniteNumber(lv) then
				s.up[id] = math.clamp(math.floor(lv), 0, u.max)
			end
		end
	end

	if type(data.relics) == "table" then
		for id, e in pairs(data.relics) do
			if RelicData.BY_ID[id] ~= nil and type(e) == "table" and isFiniteNumber(e.count) and e.count >= 1 then
				local count = math.floor(e.count)
				local dups = if isFiniteNumber(e.dups) then math.max(0, math.floor(e.dups)) else 0
				s.relics[id] = { count = count, dups = dups }
			end
		end
	end

	if type(data.equipped) == "table" then
		local seen = {}
		for _, id in ipairs(data.equipped) do
			if type(id) == "string" and s.relics[id] ~= nil and not seen[id] then
				seen[id] = true
				table.insert(s.equipped, id)
			end
		end
	end
	local slots = Progress.slots(s)
	while #s.equipped > slots do
		table.remove(s.equipped)
	end

	if type(data.stats) == "table" then
		for _, k in ipairs({ "rolls", "crafts", "starups" }) do
			if isFiniteNumber(data.stats[k]) then s.stats[k] = math.max(0, math.floor(data.stats[k])) end
		end
	end

	if type(data.passes) == "table" then
		for _, p in ipairs(ShopCatalog.PASSES) do
			if data.passes[p.id] == true then s.passes[p.id] = true end
		end
	end

	if type(data.flags) == "table" then
		s.flags.sound = data.flags.sound ~= false
		s.flags.auto = data.flags.auto == true
	end
	-- auto-roll without the pass is not honoured
	if s.passes.auto ~= true then s.flags.auto = false end

	return s
end

function Progress.toTable(state: any): any
	local relics = {}
	for id, e in pairs(state.relics) do
		relics[id] = { count = e.count, dups = e.dups }
	end
	local equipped = table.clone(state.equipped)
	local up = {}
	for _, id in ipairs(UPGRADE_IDS) do up[id] = state.up[id] end
	local passes = {}
	for k, v in pairs(state.passes) do
		if v == true then passes[k] = true end
	end
	return {
		v = 1,
		dust = state.dust,
		relics = relics,
		equipped = equipped,
		up = up,
		stats = { rolls = state.stats.rolls, crafts = state.stats.crafts, starups = state.stats.starups },
		passes = passes,
		flags = { auto = state.flags.auto, sound = state.flags.sound },
		born = state.born,
		lastSeen = state.lastSeen,
		boostUntil = state.boostUntil,
	}
end

-- ---------------------------------------------------------------- derived values
function Progress.slots(state: any): number
	return Economy.slotCount(state.up.slots, state.passes.slot)
end

function Progress.luckMult(state: any): number
	return Economy.luckMult(state.up.luck, state.passes.lucky)
end

function Progress.cooldownMax(state: any): number
	return Economy.cooldownMax(state.up.speed, state.up.multi, state.passes.fastforge)
end

function Progress.yieldMult(state: any): number
	return Economy.yieldMult(state.up.yield, state.passes.vip)
end

function Progress.tide(state: any, nowMs: number): { [string]: any }
	return Rng.tideAt((nowMs - state.born) / 1000, nowMs, state.boostUntil)
end

function Progress.odds(state: any, nowMs: number): { { [string]: any } }
	local ti = Progress.tide(state, nowMs)
	return Rng.odds(Progress.luckMult(state), ti.mult)
end

function Progress.rarityWeight(state: any, nowMs: number): number
	local ti = Progress.tide(state, nowMs)
	return Rng.rareScale(Progress.luckMult(state), ti.mult)
end

function Progress.foundCount(state: any): number
	local n = 0
	for _ in pairs(state.relics) do n += 1 end
	return n
end

function Progress.idleRate(state: any): number
	return Economy.totalIdleRate(state)
end

-- ---------------------------------------------------------------- rolling
local function autoEquip(state: any, id: string)
	local slots = Progress.slots(state)
	if #state.equipped >= slots then return end
	for _, eq in ipairs(state.equipped) do
		if eq == id then return end
	end
	table.insert(state.equipped, id)
end

-- Fill free display slots with the rarest owned relics (used after widening slots).
function Progress.autoFillEquipped(state: any)
	local slots = Progress.slots(state)
	local owned = {}
	for id in pairs(state.relics) do table.insert(owned, id) end
	table.sort(owned, function(a, b)
		local ra, rb = RelicData.BY_ID[a], RelicData.BY_ID[b]
		if ra.tier ~= rb.tier then return ra.tier > rb.tier end
		if ra.w ~= rb.w then return ra.w > rb.w end
		return a < b
	end)
	for _, id in ipairs(owned) do
		if #state.equipped >= slots then break end
		local has = false
		for _, eq in ipairs(state.equipped) do if eq == id then has = true break end end
		if not has then table.insert(state.equipped, id) end
	end
	while #state.equipped > slots do table.remove(state.equipped) end
end

-- Apply one obtained relic copy. Mirrors the web slice's applyRelic().
function Progress.applyRelic(state: any, relic: any): any
	local tier = relic.tier
	local dustValue = RelicData.DUST[tier]
	local e = state.relics[relic.id]
	local isNew = e == nil
	local dustGain = 0
	local starUp = false
	local sold = false
	local newStar = 1

	if isNew then
		e = { count = 1, dups = 0 }
		state.relics[relic.id] = e
		autoEquip(state, relic.id)
		newStar = 1
	else
		local autosell = Economy.autoSellTier(state.up.autosell)
		if tier <= autosell then
			-- Auto-sell: duplicate below threshold is dissolved for 100% dust immediately (no star progress)
			dustGain = dustValue
			sold = true
			e.count += 1
		else
			local before = Economy.starOf(e.dups)
			e.count += 1
			e.dups += 1
			local after = Economy.starOf(e.dups)
			starUp = after > before
			newStar = after
			if starUp then state.stats.starups += 1 end
			dustGain = math.floor(dustValue * RelicData.DUP_DUST_RATE)
		end
	end

	state.dust += dustGain
	state.stats.rolls += 1

	return {
		relicId = relic.id,
		tier = tier,
		isNew = isNew,
		starUp = starUp,
		newStar = newStar,
		dustGain = dustGain,
		sold = sold,
	}
end

-- One roll. roll01 in [0, 1) is supplied by the caller so tests are deterministic.
-- Returns outcome table, or (nil, reason) where reason = "cooldown".
function Progress.roll(state: any, roll01: number, nowMs: number, opts: any?): (any?, string?)
	local force = opts ~= nil and opts.force == true
	if not force and nowMs < state.cooldownUntil then
		return nil, "cooldown"
	end
	local cd = Progress.cooldownMax(state)
	if not force then
		state.cooldownUntil = nowMs + cd * 1000
	end
	local ti = Progress.tide(state, nowMs)
	local luck = Progress.luckMult(state)
	local relic = Rng.pick(roll01, luck, ti.mult)
	local outcome = Progress.applyRelic(state, relic)
	outcome.cooldownMs = cd * 1000
	outcome.tide = ti.tide
	outcome.rareScale = Rng.rareScale(luck, ti.mult)
	outcome.roll01 = roll01
	return outcome, nil
end

-- 10-roll batch (일괄 각성). Requires multi upgrade Lv1+.
-- Returns outcomes (array), best outcome, or (nil, reason) where reason = "locked"|"cooldown".
function Progress.rollMany(state: any, rolls: { number }, nowMs: number): (any?, any?, string?)
	if state.up.multi < 1 then return nil, nil, "locked" end
	if nowMs < state.cooldownUntil then return nil, nil, "cooldown" end
	local cd = math.max(Progress.cooldownMax(state) * 1.5, 1.2)
	state.cooldownUntil = nowMs + cd * 1000
	local ti = Progress.tide(state, nowMs)
	local luck = Progress.luckMult(state)
	local outcomes = table.create(#rolls)
	local best = nil
	for i, roll01 in ipairs(rolls) do
		local relic = Rng.pick(roll01, luck, ti.mult)
		local outcome = Progress.applyRelic(state, relic)
		outcome.cooldownMs = cd * 1000
		outcomes[i] = outcome
		if best == nil or outcome.tier > best.tier then best = outcome end
	end
	return outcomes, best, nil
end

-- ---------------------------------------------------------------- idle collection
function Progress.collectIdle(state: any, nowMs: number): number
	local elapsed = (nowMs - state.lastSeen) / 1000
	local gain = Economy.idleGain(state, elapsed)
	if gain > 0 then state.dust += gain end
	state.lastSeen = nowMs
	return gain
end

-- ---------------------------------------------------------------- upgrades / craft / equip / shop
function Progress.buyUpgrade(state: any, id: string): (boolean, any)
	local u = Economy.UPGRADE_BY_ID[id]
	if not u then return false, "unknown" end
	local lv = state.up[id]
	local cost = Economy.upgradeCost(id, lv)
	if cost == nil then return false, "max" end
	if state.dust < cost then return false, "insufficient" end
	state.dust -= cost
	state.up[id] = lv + 1
	if id == "slots" then Progress.autoFillEquipped(state) end
	return true, { id = id, level = lv + 1, cost = cost }
end

function Progress.craft(state: any, relicId: string): (boolean, any)
	local r = RelicData.BY_ID[relicId]
	if not r then return false, "unknown" end
	local cost = RelicData.CRAFT[r.tier]
	if state.dust < cost then return false, "insufficient" end
	state.dust -= cost
	state.stats.crafts += 1
	local e = state.relics[relicId]
	local isNew = e == nil
	local starUp = false
	local newStar = 1
	if isNew then
		state.relics[relicId] = { count = 1, dups = 0 }
		autoEquip(state, relicId)
	else
		local before = Economy.starOf(e.dups)
		e.count += 1
		e.dups += 1
		local after = Economy.starOf(e.dups)
		starUp = after > before
		newStar = after
		if starUp then state.stats.starups += 1 end
	end
	return true, { relicId = relicId, cost = cost, isNew = isNew, starUp = starUp, newStar = newStar }
end

function Progress.equip(state: any, relicId: string): (boolean, string?)
	if state.relics[relicId] == nil then return false, "not_owned" end
	for _, id in ipairs(state.equipped) do
		if id == relicId then return false, "already_equipped" end
	end
	if #state.equipped >= Progress.slots(state) then return false, "slots_full" end
	table.insert(state.equipped, relicId)
	return true, nil
end

function Progress.unequip(state: any, relicId: string): boolean
	for i, id in ipairs(state.equipped) do
		if id == relicId then
			table.remove(state.equipped, i)
			return true
		end
	end
	return false
end

function Progress.toggleEquip(state: any, relicId: string): (boolean, string?)
	if table.find(state.equipped, relicId) then
		Progress.unequip(state, relicId)
		return true, "unequipped"
	end
	return Progress.equip(state, relicId)
end

-- Toggle a gamepass in demo/testing (on the real server this is called after MarketplaceService receipt).
function Progress.setPass(state: any, passId: string, on: boolean): (boolean, string?)
	local known = false
	for _, p in ipairs(ShopCatalog.PASSES) do
		if p.id == passId then known = true break end
	end
	if not known then return false, "unknown_pass" end
	state.passes[passId] = if on then true else nil
	if passId == "slot" then
		if on then
			Progress.autoFillEquipped(state)
		else
			while #state.equipped > Progress.slots(state) do table.remove(state.equipped) end
		end
	elseif passId == "auto" and not on then
		state.flags.auto = false
	end
	return true, nil
end

-- Developer product delivery (dust bundles / tide charge). On the real server this runs after ProcessReceipt.
function Progress.applyProduct(state: any, productId: string, nowMs: number): (boolean, string?)
	local prod = nil
	for _, p in ipairs(ShopCatalog.PRODUCTS) do
		if p.id == productId then prod = p break end
	end
	if not prod then return false, "unknown_product" end
	if prod.dust ~= nil then
		state.dust += prod.dust
		return true, nil
	end
	if prod.tideSec ~= nil then
		state.boostUntil = math.max(state.boostUntil, nowMs) + prod.tideSec * 1000
		return true, nil
	end
	return false, "no_deliverable"
end

-- Compact summary for the client HUD.
function Progress.summary(state: any, nowMs: number): { [string]: any }
	local ti = Progress.tide(state, nowMs)
	local found = Progress.foundCount(state)
	return {
		dust = state.dust,
		rolls = state.stats.rolls,
		found = found,
		total = #RelicData.RELICS,
		collectionPct = math.floor(found / #RelicData.RELICS * 100),
		luckMult = Progress.luckMult(state),
		cooldownMax = Progress.cooldownMax(state),
		slots = Progress.slots(state),
		equippedCount = #state.equipped,
		yieldMult = Progress.yieldMult(state),
		idleRate = Progress.idleRate(state),
		tide = ti.tide,
		tideMult = ti.mult,
		tideLeftSec = ti.leftSec,
		autoSell = Economy.autoSellLabel(state.up.autosell),
	}
end

return Progress
