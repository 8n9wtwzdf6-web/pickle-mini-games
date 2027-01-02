--!strict
-- STAR ALTAR · Rng — weighted roll table, luck/tide scaling, transparent odds, seeded PRNG
-- All probability math lives here so the server (Progress) and the "확률 공개" UI share one source.

local RelicData = require("./RelicData")

local Rng = {}

Rng.TIDE_CYCLE = 168     -- seconds per sky cycle
Rng.TIDE_START = 140     -- 천상의 시간 starts at 140s, lasts 28s
Rng.TIDE_MULT = 1.5      -- Rare+ weight multiplier during 천상의 시간 / 각성 촉진제

-- ---------------------------------------------------------------- PRNG
-- Mulberry32 implemented with explicit 32-bit math (Luau numbers are doubles).
local function mul32(a: number, b: number): number
	local a0 = bit32.band(a, 0xFFFF)
	local a1 = bit32.rshift(a, 16)
	local b0 = bit32.band(b, 0xFFFF)
	local b1 = bit32.rshift(b, 16)
	local p0 = a0 * b0
	local p1 = a0 * b1 + a1 * b0
	local lo = bit32.band(p0, 0xFFFF) + bit32.lshift(bit32.band(p1, 0xFFFF), 16)
	return bit32.band(lo, 0xFFFFFFFF)
end

-- Returns a deterministic function() -> number in [0, 1)
function Rng.new(seed: number?)
	local a = bit32.band(math.floor(seed or 0), 0xFFFFFFFF)
	return function(): number
		a = bit32.band(a + 0x6D2B79F5, 0xFFFFFFFF)
		local t = a
		t = mul32(bit32.bxor(t, bit32.rshift(t, 15)), bit32.bor(t, 1))
		t = bit32.bxor(t + mul32(bit32.bxor(t, bit32.rshift(t, 7)), bit32.bor(t, 61)), t)
		t = bit32.bxor(t, bit32.rshift(t, 14))
		return t / 4294967296
	end
end

-- ---------------------------------------------------------------- tide cycle
-- elapsedSec: seconds since the player's / server's cycle origin (state.born)
-- boostUntilMs: optional active 각성 촉진제 expiry (epoch ms)
-- nowMs: current epoch ms (needed only for boost check)
-- Returns { tide = bool, mult = number, leftSec = number, cyclePos = number, boost = bool }
function Rng.tideAt(elapsedSec: number, nowMs: number?, boostUntilMs: number?): { [string]: any }
	local boost = false
	if boostUntilMs ~= nil and nowMs ~= nil and boostUntilMs > nowMs then
		boost = true
	end
	local cyc = elapsedSec % Rng.TIDE_CYCLE
	if cyc < 0 then cyc += Rng.TIDE_CYCLE end
	if boost then
		return { tide = true, mult = Rng.TIDE_MULT, leftSec = ((nowMs :: number) and ((boostUntilMs :: number) - (nowMs :: number)) / 1000) or 0, cyclePos = cyc, boost = true }
	end
	if cyc >= Rng.TIDE_START then
		return { tide = true, mult = Rng.TIDE_MULT, leftSec = Rng.TIDE_CYCLE - cyc, cyclePos = cyc, boost = false }
	end
	return { tide = false, mult = 1, leftSec = Rng.TIDE_START - cyc, cyclePos = cyc, boost = false }
end

-- ---------------------------------------------------------------- weights & odds
-- luckMult: total luck multiplier (from Economy.luckMult: level + Lucky Sigil pass)
-- tideMult: Rng.TIDE_MULT while 천상의 시간 / 촉진제, else 1
-- Only Rare (tier >= RARE_TIER) and above are scaled: documented in the odds panel.
function Rng.rareScale(luckMult: number, tideMult: number): number
	return luckMult * tideMult
end

function Rng.effectiveWeights(luckMult: number, tideMult: number): { number }
	local rs = Rng.rareScale(luckMult, tideMult)
	local out = table.create(#RelicData.RELICS)
	for i, r in ipairs(RelicData.RELICS) do
		out[i] = if r.tier >= RelicData.RARE_TIER then r.w * rs else r.w
	end
	return out
end

function Rng.totalWeight(luckMult: number, tideMult: number): number
	local rs = Rng.rareScale(luckMult, tideMult)
	local total = 0
	for _, r in ipairs(RelicData.RELICS) do
		total += if r.tier >= RelicData.RARE_TIER then r.w * rs else r.w
	end
	return total
end

-- roll01 in [0, 1) → relic table (deterministic; Math.random stays on the caller side)
function Rng.pick(roll01: number, luckMult: number, tideMult: number)
	local ws = Rng.effectiveWeights(luckMult, tideMult)
	local total = 0
	for _, w in ipairs(ws) do total += w end
	local x = math.clamp(roll01, 0, 0.999999999) * total
	for i, w in ipairs(ws) do
		x -= w
		if x < 0 then
			return RelicData.RELICS[i]
		end
	end
	return RelicData.RELICS[#RelicData.RELICS]
end

-- Full odds table for the "확률 공개" panel. p sums to exactly 1 (floating error < 1e-12).
-- Returns array of { relic, p, oneIn } in RelicData.RELICS order.
function Rng.odds(luckMult: number, tideMult: number): { { [string]: any } }
	local ws = Rng.effectiveWeights(luckMult, tideMult)
	local total = 0
	for _, w in ipairs(ws) do total += w end
	local out = table.create(#ws)
	for i, w in ipairs(ws) do
		out[i] = { relic = RelicData.RELICS[i], p = w / total, oneIn = total / w }
	end
	return out
end

function Rng.probabilitySum(luckMult: number, tideMult: number): number
	local sum = 0
	for _, o in ipairs(Rng.odds(luckMult, tideMult)) do sum += o.p end
	return sum
end

function Rng.tierProbability(luckMult: number, tideMult: number, tierIndex: number): number
	local sum = 0
	for _, o in ipairs(Rng.odds(luckMult, tideMult)) do
		if o.relic.tier == tierIndex then sum += o.p end
	end
	return sum
end

return Rng
