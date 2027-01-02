-- STAR ALTAR · test_economy
local process = require("@lune/process")
local RelicData = require("../src/RelicData")
local Economy = require("../src/Economy")

local total, failed = 0, 0
local function test(name, fn)
	total += 1
	local ok, err = pcall(fn)
	if ok then
		print("PASS " .. name)
	else
		failed += 1
		print("FAIL " .. name .. " :: " .. tostring(err))
	end
end
local function approx(a, b, eps) return math.abs(a - b) <= (eps or 1e-9) end

test("catalog: six upgrades with the designed growth curves", function()
	assert(#Economy.UPGRADES == 6)
	local ids = {}
	for _, u in ipairs(Economy.UPGRADES) do table.insert(ids, u.id) end
	assert(table.concat(ids, ",") == "luck,speed,slots,yield,multi,autosell")
	assert(Economy.upgrade("luck").max == 30 and Economy.upgrade("speed").max == 16 and Economy.upgrade("slots").max == 3)
	assert(Economy.upgrade("yield").max == 20 and Economy.upgrade("multi").max == 5 and Economy.upgrade("autosell").max == 3)
	assert(Economy.upgrade("nope") == nil)
end)

test("upgradeCost: floor(base * growth^level) and nil at max", function()
	assert(Economy.upgradeCost("luck", 0) == 120)
	assert(Economy.upgradeCost("luck", 1) == math.floor(120 * 1.28))
	assert(Economy.upgradeCost("luck", 2) == math.floor(120 * 1.28 * 1.28))
	assert(Economy.upgradeCost("slots", 0) == 600 and Economy.upgradeCost("slots", 1) == 2400 and Economy.upgradeCost("slots", 2) == 9600)
	assert(Economy.upgradeCost("slots", 3) == nil)
	assert(Economy.upgradeCost("luck", 30) == nil)
	assert(Economy.upgradeCost("nope", 0) == nil)
end)

test("upgradeCost: strictly increasing until max for every upgrade", function()
	for _, u in ipairs(Economy.UPGRADES) do
		local prev = 0
		for lv = 0, u.max - 1 do
			local c = Economy.upgradeCost(u.id, lv)
			assert(c ~= nil and c > prev, u.id .. " cost not increasing at " .. lv)
			prev = c
		end
	end
end)

test("luckMult: +0.10 per level, ×1.25 with Lucky Sigil pass, capped at Lv30", function()
	assert(approx(Economy.luckMult(0, false), 1.0))
	assert(approx(Economy.luckMult(5, false), 1.5))
	assert(approx(Economy.luckMult(30, false), 4.0))
	assert(approx(Economy.luckMult(0, true), 1.25))
	assert(approx(Economy.luckMult(30, true), 5.0))
end)

test("cooldownMax: 1.5s base, −0.06/Lv speed, −0.15/Lv multi, floors and Fast Forge halving", function()
	assert(approx(Economy.cooldownMax(0, 0, false), 1.5))
	assert(approx(Economy.cooldownMax(5, 0, false), 1.2))
	assert(approx(Economy.cooldownMax(16, 0, false), 0.55), "floor at 0.55")
	assert(approx(Economy.cooldownMax(16, 5, false), 0.55))
	assert(approx(Economy.cooldownMax(0, 0, true), 0.75))
	assert(approx(Economy.cooldownMax(16, 5, true), 0.35), "fast-forge floor at 0.35")
	assert(approx(Economy.cooldownMax(1, 1, false), 1.5 - 0.06 - 0.15))
end)

test("slotCount: 1 + slots level + pass, clamped to 5", function()
	assert(Economy.slotCount(0, false) == 1)
	assert(Economy.slotCount(1, false) == 2)
	assert(Economy.slotCount(3, false) == 4)
	assert(Economy.slotCount(3, true) == 5)
	assert(Economy.slotCount(99, true) == 5)
end)

test("yieldMult: +25% per level and ×1.25 with VIP", function()
	assert(approx(Economy.yieldMult(0, false), 1.0))
	assert(approx(Economy.yieldMult(4, false), 2.0))
	assert(approx(Economy.yieldMult(4, true), 2.5))
end)

test("autoSellTier clamps 0..3 and has Korean labels", function()
	assert(Economy.autoSellTier(-1) == 0 and Economy.autoSellTier(2) == 2 and Economy.autoSellTier(9) == 3)
	assert(Economy.autoSellLabel(0) == "없음" and Economy.autoSellLabel(1) == "일반 이하" and Economy.autoSellLabel(2) == "고급 이하" and Economy.autoSellLabel(3) == "희귀 이하" and Economy.autoSellLabel(99) == "희귀 이하")
end)

test("star fusion: +1 star every 3 duplicates, max ★5", function()
	assert(Economy.starOf(0) == 1)
	assert(Economy.starOf(2) == 1)
	assert(Economy.starOf(3) == 2)
	assert(Economy.starOf(8) == 3)
	assert(Economy.starOf(12) == 5)
	assert(Economy.starOf(999) == 5)
	assert(Economy.starOf(-4) == 1)
	assert(Economy.starMult(1) == 1 and Economy.starMult(2) == 1.5 and Economy.starMult(5) == 3)
	assert(Economy.dupsToNextStar(0) == 3 and Economy.dupsToNextStar(2) == 1 and Economy.dupsToNextStar(3) == 3)
	assert(Economy.dupsToNextStar(12) == nil)
end)

test("duplicate dust is 25% of value (floored)", function()
	assert(Economy.duplicateDust("dawn-shard") == 3)
	assert(Economy.duplicateDust("thunder-shard") == 8)
	assert(Economy.duplicateDust("constellation-mirror") == 27)
	assert(Economy.duplicateDust("solar-crown") == 375)
	assert(Economy.duplicateDust("nope") == 0)
end)

test("idle rate per relic: value × 0.04 × star × yield", function()
	assert(approx(Economy.idleRateFor("dawn-shard", 0, 0, false), 0.48))
	assert(approx(Economy.idleRateFor("constellation-mirror", 0, 0, false), 4.4))
	assert(approx(Economy.idleRateFor("constellation-mirror", 3, 0, false), 6.6), "star 2 → ×1.5")
	assert(approx(Economy.idleRateFor("solar-crown", 0, 4, true), 1500 * 0.04 * 2.0 * 1.25), "★1 yield2.0 vip1.25")
	assert(Economy.idleRateFor("nope", 0, 0, false) == 0)
end)

test("totalIdleRate sums only equipped relics", function()
	local s = {
		relics = {
			["dawn-shard"] = { count = 1, dups = 0 },
			["monthlit"] = { count = 1, dups = 0 },
			["solar-crown"] = { count = 1, dups = 0 },
		},
		equipped = { "dawn-shard", "solar-crown" },
		up = { yield = 0 },
		passes = {},
	}
	assert(approx(Economy.totalIdleRate(s), 0.48 + 60), "rate=" .. Economy.totalIdleRate(s))
	s.equipped = { "dawn-shard" }
	assert(approx(Economy.totalIdleRate(s), 0.48))
end)

test("idleGain caps at 8 hours", function()
	local s = { relics = { ["solar-crown"] = { count = 1, dups = 0 } }, equipped = { "solar-crown" }, up = { yield = 0 }, passes = {} }
	assert(approx(Economy.idleGain(s, 3600), 60 * 3600))
	assert(approx(Economy.idleGain(s, 100000000), 60 * 28800))
	assert(Economy.idleGain(s, -50) == 0)
end)

test("craftCost matches RelicData.CRAFT and nil for unknown", function()
	assert(Economy.craftCost("dawn-shard") == 80)
	assert(Economy.craftCost("solar-crown") == 12000)
	assert(Economy.craftCost("genesis-star") == 12000000)
	assert(Economy.craftCost("nope") == nil)
end)

test("text formatting for odds disclosure", function()
	assert(Economy.pctText(0.097416) == "9.74%")
	assert(Economy.pctText(0.000001) == "0.000100%")
	assert(Economy.pctText(0.000000375) == "0.000038%")
	assert(Economy.pctText(0.0000005) == "0.000050%")
	assert(Economy.oneInText(200) == "1 in 200")
	assert(Economy.oneInText(10.3333) == "1 in 10.3")
	assert(Economy.oneInText(1000000) == "1 in 1000000")
	assert(#RelicData.RELICS == 31)
end)

print(string.format("SUMMARY test_economy: %d passed, %d failed", total - failed, failed))
if failed > 0 then process.exit(1) end
