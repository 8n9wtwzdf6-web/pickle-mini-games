-- STAR ALTAR · test_rng
local process = require("@lune/process")
local RelicData = require("../src/RelicData")
local Rng = require("../src/Rng")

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
local function approx(a, b, eps)
	return math.abs(a - b) <= (eps or 1e-9)
end

test("PRNG: deterministic per seed and stays inside [0,1)", function()
	local r1, r2 = Rng.new(12345), Rng.new(12345)
	for i = 1, 200 do
		local a, b = r1(), r2()
		assert(a == b, "same seed diverged at " .. i)
		assert(a >= 0 and a < 1, "out of range: " .. tostring(a))
	end
	local r3 = Rng.new(54321)
	local same = true
	local r4, r5 = Rng.new(1), Rng.new(2)
	if r4() == r5() then same = false end
	assert(same, "different seeds produced identical first value")
	assert(r3() ~= Rng.new(12345)(), "different seed matched")
end)

test("PRNG: mean of 30,000 draws is close to 0.5", function()
	local rng = Rng.new(777)
	local sum = 0
	for _ = 1, 30000 do sum += rng() end
	local mean = sum / 30000
	assert(math.abs(mean - 0.5) < 0.015, "mean=" .. mean)
end)

test("odds: sums to exactly 1 (floating error < 1e-9) for base and boosted scales", function()
	for _, case in ipairs({ { 1, 1 }, { 1.25, 1 }, { 1.5, 1.5 }, { 4.0, 1.5 }, { 4.25, 1.5 } }) do
		local s = Rng.probabilitySum(case[1], case[2])
		assert(approx(s, 1, 1e-9), "sum=" .. s .. " for luck=" .. case[1] .. " tide=" .. case[2])
	end
end)

test("odds table: 31 rows, every p in (0,1), oneIn == 1/p", function()
	local odds = Rng.odds(1, 1)
	assert(#odds == 31)
	for _, o in ipairs(odds) do
		assert(o.p > 0 and o.p < 1)
		assert(approx(o.oneIn, 1 / o.p, 1e-6))
	end
end)

test("base odds: genesis is 1 in 1,000,000; headline relics match", function()
	local odds = Rng.odds(1, 1)
	local byId = {}
	for _, o in ipairs(odds) do byId[o.relic.id] = o end
	assert(approx(byId["genesis-star"].p, 1 / 1000000, 1e-12))
	assert(approx(byId["genesis-star"].oneIn, 1000000, 1e-6))
	assert(approx(byId["solar-crown"].p, 5000 / 1000000, 1e-12))
	assert(approx(byId["solar-crown"].oneIn, 200, 1e-6))
	assert(approx(byId["dawn-shard"].p, 97416 / 1000000, 1e-12))
end)

test("base tier probabilities match the table", function()
	local expected = { 0.584499, 0.24, 0.11, 0.04, 0.015, 0.0075, 0.0024, 0.0006, 0.000001 }
	for i = 1, 9 do
		local p = Rng.tierProbability(1, 1, i)
		assert(approx(p, expected[i], 1e-12), "tier " .. i .. " p=" .. p)
	end
end)

test("luck scales only Rare (tier 3) and above", function()
	local ws = Rng.effectiveWeights(2, 1)
	for i, r in ipairs(RelicData.RELICS) do
		if r.tier >= 3 then
			assert(approx(ws[i], r.w * 2, 1e-9), "rare+ not doubled: " .. r.id)
		else
			assert(ws[i] == r.w, "common/uncommon scaled: " .. r.id)
		end
	end
end)

test("luck and tide multiply together on the rare scale", function()
	assert(approx(Rng.rareScale(1.25, 1.5), 1.875))
	local odds = Rng.odds(1.25, 1.5)
	local solar, genesis
	for _, o in ipairs(odds) do
		if o.relic.id == "solar-crown" then solar = o end
		if o.relic.id == "genesis-star" then genesis = o end
	end
	local total = 584499 + 240000 + 175501 * 1.875 -- common+uncommon unscaled, Rare+ scaled
	assert(approx(solar.p, 5000 * 1.875 / total, 1e-12))
	assert(approx(genesis.p, 1 * 1.875 / total, 1e-12))
	-- 1/N for genesis drops below 1,000,000 when boosted
	assert(genesis.oneIn < 1000000)
end)

test("pick: roll01 = 0 → first relic, roll01 near 1 → last relic (genesis)", function()
	assert(Rng.pick(0, 1, 1).id == RelicData.RELICS[1].id)
	assert(Rng.pick(0.9999999, 1, 1).id == "genesis-star")
end)

test("pick: cumulative boundaries land on the right relic", function()
	-- base cumulative: commons occupy [0, 0.584499) in 97,416-weight slices
	assert(Rng.pick(0.0974, 1, 1).id == RelicData.RELICS[1].id)
	assert(Rng.pick(0.0975, 1, 1).id == RelicData.RELICS[2].id)
	assert(Rng.pick(0.1, 1, 1).id == "dew-halo")
	assert(Rng.pick(0.5844, 1, 1).id == "moonlit-moss")
	assert(Rng.pick(0.5846, 1, 1).id == "thunder-shard")
	assert(Rng.pick(0.999998, 1, 1).id == "platinum-constellation")
	assert(Rng.pick(0.9999995, 1, 1).id == "genesis-star")
end)

test("pick: never nil across 5,000 seeded draws at several luck settings", function()
	local rng = Rng.new(4242)
	for i = 1, 5000 do
		local luck = ({ 1, 2.5, 4.25, 5.0 })[(i % 4) + 1]
		local r = Rng.pick(rng(), luck, if i % 3 == 0 then 1.5 else 1)
		assert(r ~= nil and RelicData.BY_ID[r.id] == r, "invalid pick at " .. i)
	end
end)

test("pick: 40,000 seeded base draws approximate the tier table", function()
	local rng = Rng.new(20270103)
	local counts = {}
	for _ = 1, 40000 do
		local r = Rng.pick(rng(), 1, 1)
		counts[r.tier] = (counts[r.tier] or 0) + 1
	end
	local commonShare = (counts[1] or 0) / 40000
	local rareShare = (counts[3] or 0) / 40000
	local epicShare = (counts[4] or 0) / 40000
	assert(commonShare > 0.56 and commonShare < 0.61, "common share " .. commonShare)
	assert(rareShare > 0.095 and rareShare < 0.125, "rare share " .. rareShare)
	assert(epicShare > 0.03 and epicShare < 0.05, "epic share " .. epicShare)
	assert((counts[7] or 0) >= 1, "no celestial in 40k draws")
end)

test("pick: luck 5.0 raises the rare+ share over base", function()
	local rng = Rng.new(99)
	local baseRare, luckRare = 0, 0
	for _ = 1, 8000 do
		if Rng.pick(rng(), 1, 1).tier >= 3 then baseRare += 1 end
		if Rng.pick(rng(), 5.0, 1).tier >= 3 then luckRare += 1 end
	end
	assert(luckRare > baseRare * 2, "luck did not raise rare share: " .. baseRare .. " vs " .. luckRare)
end)

test("tideAt: cycle boundaries 140s / 168s at 1.5x", function()
	local t0 = Rng.tideAt(0)
	assert(t0.tide == false and t0.mult == 1 and approx(t0.leftSec, 140, 1e-6))
	local t1 = Rng.tideAt(139.5)
	assert(t1.tide == false and approx(t1.leftSec, 0.5, 1e-6))
	local t2 = Rng.tideAt(140)
	assert(t2.tide == true and t2.mult == 1.5 and approx(t2.leftSec, 28, 1e-6))
	local t3 = Rng.tideAt(167.5)
	assert(t3.tide == true and approx(t3.leftSec, 0.5, 1e-6))
	local t4 = Rng.tideAt(168)
	assert(t4.tide == false and approx(t4.cyclePos, 0, 1e-6))
	local t5 = Rng.tideAt(-5)
	assert(t5.tide == true and approx(t5.leftSec, 5, 1e-6) and approx(t5.cyclePos, 163, 1e-6))
	local t6 = Rng.tideAt(168 * 3 + 139)
	assert(t6.tide == false and approx(t6.leftSec, 1, 1e-6))
end)

test("tideAt: active 각성 촉진제 boost forces 1.5x with remaining seconds", function()
	local t = Rng.tideAt(10, 1000000, 1000000 + 90000)
	assert(t.tide == true and t.boost == true and t.mult == 1.5 and approx(t.leftSec, 90, 1e-6))
	local expired = Rng.tideAt(10, 2000000, 1000000 + 90000)
	assert(expired.tide == false and expired.mult == 1)
end)

test("probabilitySum stays 1 when only rare weights explode (luck 4.25, tide 1.5)", function()
	local s = Rng.probabilitySum(4.25, 1.5)
	assert(approx(s, 1, 1e-12))
	assert(approx(Rng.rareScale(4.25, 1.5), 6.375, 1e-12))
end)

print(string.format("SUMMARY test_rng: %d passed, %d failed", total - failed, failed))
if failed > 0 then process.exit(1) end
