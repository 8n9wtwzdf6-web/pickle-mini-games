-- STAR ALTAR · test_progress (authoritative player flow)
local process = require("@lune/process")
local serde = require("@lune/serde")
local RelicData = require("../src/RelicData")
local Economy = require("../src/Economy")
local Rng = require("../src/Rng")
local Progress = require("../src/Progress")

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

local T0 = 1_800_000_000_000 -- epoch ms

test("new(): fresh defaults", function()
	local s = Progress.new(T0)
	assert(s.dust == 0 and #s.equipped == 0 and next(s.relics) == nil)
	assert(s.up.luck == 0 and s.up.multi == 0 and s.stats.rolls == 0)
	assert(s.born == T0 and s.lastSeen == T0 and s.cooldownUntil == 0)
	assert(Progress.slots(s) == 1 and Progress.luckMult(s) == 1 and Progress.cooldownMax(s) == 1.5)
end)

test("roll: roll01 = 0 gives dawn-shard, registers, auto-equips, sets cooldown", function()
	local s = Progress.new(T0)
	local out, reason = Progress.roll(s, 0, T0)
	assert(reason == nil and out.relicId == "dawn-shard" and out.isNew == true)
	assert(out.dustGain == 0 and out.tier == 1 and out.newStar == 1)
	assert(s.relics["dawn-shard"].count == 1 and s.relics["dawn-shard"].dups == 0)
	assert(#s.equipped == 1 and s.equipped[1] == "dawn-shard")
	assert(s.stats.rolls == 1 and s.dust == 0)
	assert(s.cooldownUntil == T0 + 1500)
end)

test("roll: cooldown blocks until expiry, force bypasses", function()
	local s = Progress.new(T0)
	assert(Progress.roll(s, 0, T0) ~= nil)
	local out, reason = Progress.roll(s, 0, T0 + 1000)
	assert(out == nil and reason == "cooldown")
	local forced = Progress.roll(s, 0, T0 + 1000, { force = true })
	assert(forced ~= nil and s.stats.rolls == 2)
	local ok = Progress.roll(s, 0, T0 + 1500)
	assert(ok ~= nil and s.stats.rolls == 3)
end)

test("roll: duplicate gives 25% dust + one dup, no slot use, no extra equip", function()
	local s = Progress.new(T0)
	Progress.roll(s, 0, T0)
	local out = Progress.roll(s, 0, T0 + 1500)
	assert(out.isNew == false and out.starUp == false and out.dustGain == 3 and out.sold == false)
	assert(s.relics["dawn-shard"].count == 2 and s.relics["dawn-shard"].dups == 1)
	assert(#s.equipped == 1 and s.dust == 3)
end)

test("roll: third kept duplicate raises ★2 and counts a star-up", function()
	local s = Progress.new(T0)
	Progress.roll(s, 0, T0)
	Progress.roll(s, 0, T0 + 1500) -- dups 1
	Progress.roll(s, 0, T0 + 3000) -- dups 2
	local out = Progress.roll(s, 0, T0 + 4500) -- dups 3 → ★2
	assert(out.starUp == true and out.newStar == 2)
	assert(s.stats.starups == 1 and Economy.starOf(s.relics["dawn-shard"].dups) == 2)
end)

test("roll: a second new relic does not equip when slots are full", function()
	local s = Progress.new(T0)
	Progress.roll(s, 0, T0)          -- dawn-shard equipped
	Progress.roll(s, 0.1, T0 + 1500) -- dew-halo new
	assert(s.relics["dew-halo"] ~= nil and #s.equipped == 1)
	Progress.buyUpgrade(s, "slots") -- no dust yet → fails, slots stay 1
	assert(Progress.slots(s) == 1)
	s.dust = 600
	assert(Progress.buyUpgrade(s, "slots") == true)
	assert(Progress.slots(s) == 2 and #s.equipped == 2)
end)

test("auto-sell: dissolves duplicates at or below the threshold for full dust, no star progress", function()
	local s = Progress.new(T0)
	s.up.autosell = 1
	Progress.roll(s, 0, T0)            -- dawn-shard (common) new
	local out = Progress.roll(s, 0, T0 + 1500) -- common duplicate → sold for 12
	assert(out.sold == true and out.dustGain == 12 and out.starUp == false)
	assert(s.relics["dawn-shard"].dups == 0 and s.relics["dawn-shard"].count == 2)
	-- uncommon (thunder-shard, roll 0.6 → 600,000th weight) is above the Lv1 threshold → kept dup with 25% dust (floor(35*0.25)=8)
	local out2 = Progress.roll(s, 0.6, T0 + 3000)
	local out3 = Progress.roll(s, 0.6, T0 + 4500)
	assert(out2.relicId == "thunder-shard" and out2.isNew == true)
	assert(out3.sold == false and out3.dustGain == 8 and s.relics["thunder-shard"].dups == 1)
end)

test("auto-sell Lv3 sells rare duplicates but keeps epic", function()
	local s = Progress.new(T0)
	s.up.autosell = 3
	s.relics["constellation-mirror"] = { count = 1, dups = 0 }
	s.relics["sanctuary-pillar"] = { count = 1, dups = 0 }
	local rareRoll = (584499 + 240000 + 22000 + 11000) / 1000000 -- 2nd relic of the rare tier (constellation-mirror)
	local out = Progress.roll(s, rareRoll, T0)
	assert(out.relicId == "constellation-mirror" and out.sold == true and out.dustGain == 110)
	assert(s.relics["constellation-mirror"].dups == 0)
	local epicRoll = (584499 + 240000 + 110000 + 1000) / 1000000 -- 1st relic of the epic tier
	local out2 = Progress.roll(s, epicRoll, T0 + 2000)
	assert(out2.relicId == "sanctuary-pillar" and out2.sold == false and out2.dustGain == 100)
	assert(s.relics["sanctuary-pillar"].dups == 1)
end)

test("rollMany: locked without multi Lv1", function()
	local s = Progress.new(T0)
	local outs, best, reason = Progress.rollMany(s, { 0, 0.1, 0.2 }, T0)
	assert(outs == nil and best == nil and reason == "locked")
end)

test("rollMany: 10 outcomes, best = highest tier, longer cooldown, respects cooldown", function()
	local s = Progress.new(T0)
	s.up.multi = 1
	local rolls = { 0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9 }
	local outs, best, reason = Progress.rollMany(s, rolls, T0)
	assert(reason == nil and #outs == 10 and s.stats.rolls == 10)
	local maxTier = 0
	for _, o in ipairs(outs) do maxTier = math.max(maxTier, o.tier) end
	assert(best.tier == maxTier)
	-- cooldown = max(cd*1.5, 1.2); cd at multi Lv1 = 1.35 → 2.025s
	assert(approx(Progress.cooldownMax(s), 1.35))
	assert(s.cooldownUntil == T0 + 2025)
	local _, _, r2 = Progress.rollMany(s, rolls, T0 + 500)
	assert(r2 == "cooldown")
end)

test("buyUpgrade: insufficient / success / max / unknown", function()
	local s = Progress.new(T0)
	local ok, res = Progress.buyUpgrade(s, "luck")
	assert(ok == false and res == "insufficient")
	s.dust = 120
	ok, res = Progress.buyUpgrade(s, "luck")
	assert(ok == true and res.level == 1 and res.cost == 120 and s.up.luck == 1 and s.dust == 0)
	assert(approx(Progress.luckMult(s), 1.1))
	s.up.slots = 3
	local ok2, res2 = Progress.buyUpgrade(s, "slots")
	assert(ok2 == false and res2 == "max")
	local ok3, res3 = Progress.buyUpgrade(s, "nope")
	assert(ok3 == false and res3 == "unknown")
end)

test("buyUpgrade slots auto-fills the rarest un-equipped relic", function()
	local s = Progress.new(T0)
	s.relics["dawn-shard"] = { count = 1, dups = 0 }
	s.relics["solar-crown"] = { count = 1, dups = 0 }
	s.relics["constellation-mirror"] = { count = 1, dups = 0 }
	s.equipped = { "dawn-shard" }
	s.dust = 600
	assert(Progress.buyUpgrade(s, "slots") == true)
	assert(#s.equipped == 2 and s.equipped[2] == "solar-crown")
end)

test("craft: deterministic purchase — deducts, registers, equips, increments crafts", function()
	local s = Progress.new(T0)
	local ok, res = Progress.craft(s, "solar-crown")
	assert(ok == false and res == "insufficient")
	s.dust = 12000
	ok, res = Progress.craft(s, "solar-crown")
	assert(ok == true and res.cost == 12000 and res.isNew == true and s.dust == 0)
	assert(s.relics["solar-crown"].count == 1 and s.stats.crafts == 1)
	assert(s.equipped[1] == "solar-crown")
end)

test("craft on an owned relic adds a dup and can raise a star", function()
	local s = Progress.new(T0)
	s.dust = 1000000
	s.relics["solar-crown"] = { count = 1, dups = 2 }
	local ok, res = Progress.craft(s, "solar-crown")
	assert(ok == true and res.isNew == false and res.starUp == true and res.newStar == 2)
	assert(s.relics["solar-crown"].dups == 3 and s.stats.starups == 1)
	local ok2, res2 = Progress.craft(s, "does-not-exist")
	assert(ok2 == false and res2 == "unknown")
end)

test("equip / unequip / toggleEquip enforce ownership and slots", function()
	local s = Progress.new(T0)
	assert(select(2, Progress.equip(s, "dawn-shard")) == "not_owned")
	s.relics["dawn-shard"] = { count = 1, dups = 0 }
	s.relics["dew-halo"] = { count = 1, dups = 0 }
	assert(Progress.equip(s, "dawn-shard") == true)
	assert(select(2, Progress.equip(s, "dawn-shard")) == "already_equipped")
	assert(select(2, Progress.equip(s, "dew-halo")) == "slots_full")
	assert(Progress.unequip(s, "dawn-shard") == true)
	assert(Progress.toggleEquip(s, "dew-halo") == true)
	assert(select(2, Progress.toggleEquip(s, "dew-halo")) == "unequipped")
	assert(#s.equipped == 0)
end)

test("setPass: lucky raises luck ×1.25, slot pass widens/trims, auto off clears auto flag", function()
	local s = Progress.new(T0)
	s.relics["dawn-shard"] = { count = 1, dups = 0 }
	s.relics["dew-halo"] = { count = 1, dups = 0 }
	s.equipped = { "dawn-shard" }
	assert(select(2, Progress.setPass(s, "nope", true)) == "unknown_pass")
	assert(Progress.setPass(s, "lucky", true) == true)
	assert(approx(Progress.luckMult(s), 1.25))
	assert(Progress.setPass(s, "slot", true) == true)
	assert(Progress.slots(s) == 2 and #s.equipped == 2)
	assert(Progress.setPass(s, "slot", false) == true)
	assert(Progress.slots(s) == 1 and #s.equipped == 1)
	assert(Progress.setPass(s, "auto", true) == true)
	s.flags.auto = true
	assert(Progress.setPass(s, "auto", false) == true)
	assert(s.flags.auto == false and s.passes.auto == nil)
end)

test("applyProduct: dust bundles add exact dust; tide charge extends 천상의 시간", function()
	local s = Progress.new(T0)
	assert(Progress.applyProduct(s, "dustS", T0) == true and s.dust == 2000)
	assert(Progress.applyProduct(s, "dustM", T0) == true and s.dust == 12000)
	assert(Progress.applyProduct(s, "dustL", T0) == true and s.dust == 62000)
	assert(Progress.applyProduct(s, "tide", T0) == true and s.boostUntil == T0 + 180000)
	local ti = Progress.tide(s, T0 + 1000)
	assert(ti.tide == true and ti.boost == true and ti.mult == 1.5)
	assert(Progress.applyProduct(s, "tide", T0 + 100000) == true and s.boostUntil == T0 + 180000 + 180000)
	local ok, reason = Progress.applyProduct(s, "nope", T0)
	assert(ok == false and reason == "unknown_product")
end)

test("collectIdle: accrues rate × elapsed, caps at 8h, updates lastSeen", function()
	local s = Progress.new(T0)
	s.relics["solar-crown"] = { count = 1, dups = 0 }
	s.equipped = { "solar-crown" }
	local gain = Progress.collectIdle(s, T0 + 3600 * 1000)
	assert(approx(gain, 60 * 3600) and approx(s.dust, 216000) and s.lastSeen == T0 + 3600 * 1000)
	local gain2 = Progress.collectIdle(s, T0 + 3600 * 1000 + 100000 * 1000)
	assert(approx(gain2, 60 * 28800))
	local gain3 = Progress.collectIdle(s, s.lastSeen)
	assert(gain3 == 0)
end)

test("odds and rarityWeight reflect luck upgrades and tide boost", function()
	local s = Progress.new(T0)
	local baseRare = Progress.rarityWeight(s, T0)
	assert(approx(baseRare, 1))
	s.dust = 100000
	s.up.luck = 5
	assert(approx(Progress.rarityWeight(s, T0), 1.5))
	s.boostUntil = T0 + 60000
	assert(approx(Progress.rarityWeight(s, T0 + 1000), 1.5 * 1.5))
	local table1 = Progress.odds(s, T0 + 1000)
	assert(#table1 == 31 and approx(Rng.probabilitySum(Progress.luckMult(s), 1.5), 1, 1e-12))
end)

test("fromTable: sanitises hostile input and clamps everything", function()
	local s = Progress.fromTable({
		dust = -500,
		relics = { ["dawn-shard"] = { count = 3.7, dups = -9 }, ["fake-relic"] = { count = 5, dups = 1 }, ["solar-crown"] = "junk" },
		equipped = { "solar-crown", "dawn-shard", "dawn-shard", "nope" },
		up = { luck = 999, speed = -3, slots = 2.9, yield = "x" },
		passes = { auto = "yes", lucky = true, bogus = true },
		flags = { auto = true, sound = false },
		stats = { rolls = -1, crafts = 2.8 },
		born = 0,
	}, T0)
	assert(s.dust == 0, "negative dust clamped")
	assert(s.relics["fake-relic"] == nil and s.relics["solar-crown"] == nil)
	assert(s.relics["dawn-shard"].count == 3 and s.relics["dawn-shard"].dups == 0)
	assert(#s.equipped == 1 and s.equipped[1] == "dawn-shard")
	assert(s.up.luck == 30 and s.up.speed == 0 and s.up.slots == 2 and s.up.yield == 0)
	assert(s.passes.lucky == true and s.passes.auto == nil and s.passes.bogus == nil)
	assert(s.flags.sound == false and s.flags.auto == false)
	assert(s.stats.rolls == 0 and s.stats.crafts == 2)
	assert(Progress.fromTable(nil, T0).dust == 0)
end)

test("fromTable: honours auto flag only when the auto pass is owned", function()
	local s = Progress.fromTable({ passes = { auto = true }, flags = { auto = true } }, T0)
	assert(s.flags.auto == true and s.passes.auto == true)
	local s2 = Progress.fromTable({ flags = { auto = true } }, T0)
	assert(s2.flags.auto == false)
end)

test("JSON roundtrip: toTable → serde → fromTable keeps progress intact", function()
	local s = Progress.new(T0)
	s.dust = 12345.5
	Progress.roll(s, 0, T0)
	Progress.roll(s, 0, T0 + 1500)
	Progress.roll(s, 0.1, T0 + 3000)
	s.up.luck = 3
	s.passes.lucky = true
	s.boostUntil = T0 + 50000
	local json = serde.encode("json", Progress.toTable(s))
	local decoded = serde.decode("json", json)
	local s2 = Progress.fromTable(decoded, T0 + 10000)
	assert(s2.dust == s.dust and s2.stats.rolls == s.stats.rolls and s2.stats.crafts == 0)
	assert(s2.relics["dawn-shard"].count == 2 and s2.relics["dawn-shard"].dups == 1)
	assert(s2.relics["dew-halo"] ~= nil)
	assert(s2.up.luck == 3 and s2.passes.lucky == true and s2.boostUntil == s.boostUntil)
	assert(#s2.equipped == #s.equipped)
	assert(s2.born == s.born)
end)

test("summary(): exposes HUD fields including tide and idle rate", function()
	local s = Progress.new(T0)
	s.relics["solar-crown"] = { count = 1, dups = 3 }
	s.equipped = { "solar-crown" }
	local sum = Progress.summary(s, T0 + 140000)
	assert(sum.tide == true and sum.tideMult == 1.5 and math.abs(sum.tideLeftSec - 28) < 0.01)
	assert(sum.found == 1 and sum.total == 31 and sum.collectionPct == 3)
	assert(sum.slots == 1 and sum.equippedCount == 1 and sum.autoSell == "없음")
	assert(approx(sum.idleRate, 1500 * 0.04 * 1.5), "star 2 → ×1.5")
	assert(approx(sum.cooldownMax, 1.5))
end)

test("roll outcome carries disclosure hooks (tide, rareScale, roll01, cooldownMs)", function()
	local s = Progress.new(T0 - 150000) -- cycle at 150s → 천상의 시간
	local out = Progress.roll(s, 0.5, T0)
	assert(out.tide == true and out.rareScale == 1.5 and out.roll01 == 0.5 and approx(out.cooldownMs, 1500))
end)

print(string.format("SUMMARY test_progress: %d passed, %d failed", total - failed, failed))
if failed > 0 then process.exit(1) end
