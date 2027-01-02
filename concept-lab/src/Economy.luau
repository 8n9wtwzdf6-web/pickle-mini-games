--!strict
-- STAR ALTAR · Economy — upgrades, star fusion, idle yield, craft costs
-- Pure functions: callers pass levels / pass flags explicitly (no state hidden here).

local RelicData = require("./RelicData")

local Economy = {}

-- Upgrade catalog. `base` and `growth` give cost(level) = floor(base * growth ^ level), level 0-based.
Economy.UPGRADES = {
	{ id = "luck",     name = "행운 각인", base = 120, growth = 1.28, max = 30 },
	{ id = "speed",    name = "연성 속도", base = 180, growth = 1.32, max = 16 },
	{ id = "slots",    name = "진열 슬롯", base = 600, growth = 4.00, max = 3 },
	{ id = "yield",    name = "수거율",    base = 400, growth = 1.45, max = 20 },
	{ id = "multi",    name = "일괄 각성", base = 900, growth = 2.20, max = 5 },
	{ id = "autosell", name = "자동 분해", base = 500, growth = 9.00, max = 3 },
}

Economy.UPGRADE_BY_ID = {}
for _, u in ipairs(Economy.UPGRADES) do
	Economy.UPGRADE_BY_ID[u.id] = u
end

Economy.AUTOSELL_LABEL = { [0] = "없음", "일반 이하", "고급 이하", "희귀 이하" }

function Economy.autoSellLabel(level: number): string
	return Economy.AUTOSELL_LABEL[Economy.autoSellTier(level)]
end

Economy.COOLDOWN_BASE = 1.5
Economy.COOLDOWN_MIN = 0.55
Economy.COOLDOWN_MIN_FAST = 0.35
Economy.SPEED_STEP = 0.06
Economy.MULTI_STEP = 0.15
Economy.LUCK_STEP = 0.10
Economy.YIELD_STEP = 0.25
Economy.LUCKY_PASS_MULT = 1.25
Economy.VIP_YIELD_MULT = 1.25

function Economy.upgrade(id: string)
	return Economy.UPGRADE_BY_ID[id]
end

-- Cost to go from `level` → `level + 1`. Returns nil when already at max.
function Economy.upgradeCost(id: string, level: number): number?
	local u = Economy.UPGRADE_BY_ID[id]
	if not u then return nil end
	if level >= u.max then return nil end
	return math.floor(u.base * (u.growth ^ level))
end

-- ------------------------------------------------ level-derived multipliers
-- 행운 각인: 희귀 이상 가중치 ×(1 + 0.10×Lv). Lucky Sigil pass: ×1.25.
function Economy.luckMult(luckLevel: number, hasLuckyPass: boolean?): number
	return (1 + Economy.LUCK_STEP * luckLevel) * (if hasLuckyPass then Economy.LUCKY_PASS_MULT else 1)
end

-- 연성 속도 / 일괄 각성 / 연성 가속 pass → cooldown seconds.
function Economy.cooldownMax(speedLevel: number, multiLevel: number, hasFastForge: boolean?): number
	local base = Economy.COOLDOWN_BASE - Economy.SPEED_STEP * speedLevel - Economy.MULTI_STEP * multiLevel
	local floor = if hasFastForge then Economy.COOLDOWN_MIN_FAST else Economy.COOLDOWN_MIN
	local v = if hasFastForge then base * 0.5 else base
	return math.max(floor, v)
end

-- 진열 슬롯: 1 base + slots upgrade level + 1 with Extra Display Slot pass, capped 5.
function Economy.slotCount(slotsLevel: number, hasSlotPass: boolean?): number
	return math.clamp(1 + slotsLevel + (if hasSlotPass then 1 else 0), 1, 5)
end

function Economy.yieldMult(yieldLevel: number, hasVip: boolean?): number
	return (1 + Economy.YIELD_STEP * yieldLevel) * (if hasVip then Economy.VIP_YIELD_MULT else 1)
end

function Economy.autoSellTier(autosellLevel: number): number
	return math.clamp(math.floor(autosellLevel), 0, 3)
end

-- ------------------------------------------------ star fusion (각인)
-- Every STAR_DUPS duplicate copies raise the star by 1 (max STAR_MAX).
-- `dups` counts kept duplicates (auto-sold copies are dissolved and not counted).
function Economy.starOf(dups: number): number
	return math.min(RelicData.STAR_MAX, 1 + math.floor(math.max(0, dups) / RelicData.STAR_DUPS))
end

function Economy.starMult(star: number): number
	return 1 + 0.5 * (math.clamp(star, 1, RelicData.STAR_MAX) - 1)
end

function Economy.dupsToNextStar(dups: number): number?
	local star = Economy.starOf(dups)
	if star >= RelicData.STAR_MAX then return nil end
	return star * RelicData.STAR_DUPS - dups
end

-- ------------------------------------------------ dust values & idle yield
function Economy.relicDustValue(relicId: string): number
	local r = RelicData.BY_ID[relicId]
	if not r then return 0 end
	return RelicData.DUST[r.tier]
end

function Economy.duplicateDust(relicId: string): number
	return math.floor(Economy.relicDustValue(relicId) * RelicData.DUP_DUST_RATE)
end

-- 별가루 per second for one displayed relic: dustValue × 0.04 × starMult × yieldMult
function Economy.idleRateFor(relicId: string, dups: number, yieldLevel: number, hasVip: boolean?): number
	local r = RelicData.BY_ID[relicId]
	if not r then return 0 end
	local base = RelicData.DUST[r.tier] * RelicData.IDLE_RATE_FACTOR * Economy.starMult(Economy.starOf(dups))
	return base * Economy.yieldMult(yieldLevel, hasVip)
end

-- Progress-shaped helper: state = { relics = {[id]={count,dups}}, equipped={id,...}, up={...}, passes={...} }
function Economy.totalIdleRate(state: any): number
	local total = 0
	local yieldLevel = state.up.yield or 0
	local hasVip = state.passes and state.passes.vip == true
	for _, id in ipairs(state.equipped) do
		local e = state.relics[id]
		if e then
			total += Economy.idleRateFor(id, e.dups or 0, yieldLevel, hasVip)
		end
	end
	return total
end

-- Offline collection: rate × elapsed seconds, capped at IDLE_CAP_SEC (8h).
function Economy.idleGain(state: any, elapsedSec: number): number
	local sec = math.clamp(elapsedSec, 0, RelicData.IDLE_CAP_SEC)
	return Economy.totalIdleRate(state) * sec
end

-- ------------------------------------------------ craft (deterministic)
function Economy.craftCost(relicId: string): number?
	local r = RelicData.BY_ID[relicId]
	if not r then return nil end
	return RelicData.CRAFT[r.tier]
end

function Economy.oneInText(oneIn: number): string
	if oneIn >= 100 then
		return string.format("1 in %d", math.floor(oneIn + 0.5))
	end
	return string.format("1 in %.1f", math.floor(oneIn * 10 + 0.5) / 10)
end

function Economy.pctText(p: number): string
	if p >= 0.01 then return string.format("%.2f%%", p * 100) end
	if p >= 0.0001 then return string.format("%.4f%%", p * 100) end
	return string.format("%.6f%%", p * 100)
end

return Economy
