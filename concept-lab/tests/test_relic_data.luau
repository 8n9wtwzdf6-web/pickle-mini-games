-- STAR ALTAR · test_relic_data
local process = require("@lune/process")
local RelicData = require("../src/RelicData")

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

test("roster: 31 relics across 9 tiers", function()
	assert(#RelicData.RELICS == 31, "expected 31 relics, got " .. #RelicData.RELICS)
	assert(#RelicData.TIERS == 9)
	local counts = {}
	for _, r in ipairs(RelicData.RELICS) do counts[r.tier] = (counts[r.tier] or 0) + 1 end
	local expected = { 6, 5, 5, 4, 3, 3, 2, 2, 1 }
	for i = 1, 9 do assert(counts[i] == expected[i], "tier " .. i .. " count " .. tostring(counts[i])) end
end)

test("ids: unique and indexable via RelicData.get", function()
	local seen = {}
	for _, r in ipairs(RelicData.RELICS) do
		assert(type(r.id) == "string" and #r.id > 2)
		assert(not seen[r.id], "duplicate id " .. r.id)
		seen[r.id] = true
		assert(RelicData.get(r.id) == r)
	end
	assert(RelicData.get("nope") == nil)
end)

test("weights: total is exactly 1,000,000", function()
	assert(RelicData.TOTAL_WEIGHT == 1000000)
	local sum = 0
	for _, r in ipairs(RelicData.RELICS) do sum += r.w end
	assert(sum == 1000000, "sum=" .. tostring(sum))
end)

test("weights: per-tier totals match the published odds table", function()
	local tierSum = {}
	for _, r in ipairs(RelicData.RELICS) do tierSum[r.tier] = (tierSum[r.tier] or 0) + r.w end
	local expected = { 584499, 240000, 110000, 40000, 15000, 7500, 2400, 600, 1 }
	for i = 1, 9 do assert(tierSum[i] == expected[i], "tier " .. i .. " weight " .. tostring(tierSum[i])) end
end)

test("weights: common relics are 97,416 each (last 97,419) and other tiers are uniform", function()
	local commons = {}
	for _, r in ipairs(RelicData.RELICS) do
		if r.tier == 1 then table.insert(commons, r.w)
		elseif r.tier >= 2 then
			local firstW = nil
			for _, q in ipairs(RelicData.RELICS) do
				if q.tier == r.tier then
					if firstW == nil then firstW = q.w end
					assert(q.w == firstW, "non-uniform weight in tier " .. r.tier)
				end
			end
		end
	end
	assert(#commons == 6 and commons[1] == 97416 and commons[6] == 97419)
end)

test("names, families, flavors and color triples are populated", function()
	for _, r in ipairs(RelicData.RELICS) do
		assert(#r.name > 0 and #r.family > 0 and #r.flavor > 3, "missing text on " .. r.id)
		assert(#r.colors == 3)
		for _, c in ipairs(r.colors) do
			assert(c:match("^#[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]$"), "bad hex " .. tostring(c))
		end
	end
end)

test("tier names are in the expected order", function()
	local names = {}
	for _, t in ipairs(RelicData.TIERS) do table.insert(names, t.name) end
	assert(table.concat(names, ",") == "일반,고급,희귀,영웅,전설,신화,천상,초월,창세")
end)

test("dust values increase strictly with tier", function()
	for i = 2, #RelicData.DUST do assert(RelicData.DUST[i] > RelicData.DUST[i - 1]) end
	assert(RelicData.DUST[1] == 12 and RelicData.DUST[9] == 1500000)
end)

test("craft costs increase strictly with tier and exceed a single roll's dust", function()
	for i = 2, #RelicData.CRAFT do assert(RelicData.CRAFT[i] > RelicData.CRAFT[i - 1]) end
	assert(RelicData.CRAFT[1] == 80 and RelicData.CRAFT[9] == 12000000)
	for i = 1, 9 do assert(RelicData.CRAFT[i] >= RelicData.DUST[i]) end
end)

test("oneInBase matches headline 1/N values", function()
	assert(RelicData.oneInBase(RelicData.get("genesis-star")) == 1000000)
	assert(RelicData.oneInBase(RelicData.get("solar-crown")) == 200)
	assert(math.abs(RelicData.oneInBase(RelicData.get("aurora-crown")) - 833.3333) < 0.001)
	assert(math.abs(RelicData.oneInBase(RelicData.get("dawn-shard")) - 10.2652) < 0.001)
end)

test("fx keys stay inside the renderer whitelist", function()
	local allowed = { rings = true, halo = true, pillar = true, petals = true, embers = true, snow = true, lightning = true, constellation = true, crystals = true, galaxy = true, wings = true, blackhole = true, prism = true, aurora = true, gear = true }
	for _, r in ipairs(RelicData.RELICS) do
		local keys = 0
		for k, v in pairs(r.fx) do
			assert(allowed[k], "unknown fx key " .. k .. " on " .. r.id)
			assert(type(v) == "number" and v >= 1, "bad fx value on " .. r.id)
			keys += 1
		end
		assert(keys >= 1, "relic " .. r.id .. " has no fx")
	end
end)

test("higher tiers carry richer fx (epic+ have at least 2 effect kinds, mythic+ at least 3)", function()
	for _, r in ipairs(RelicData.RELICS) do
		local kinds = 0
		for _ in pairs(r.fx) do kinds += 1 end
		if r.tier >= 4 then assert(kinds >= 2, r.id .. " epic+ fx kinds=" .. kinds) end
		if r.tier >= 6 then assert(kinds >= 3, r.id .. " mythic+ fx kinds=" .. kinds) end
	end
end)

test("genesis-star is the single rarest and the only weight-1 relic", function()
	local ones = 0
	for _, r in ipairs(RelicData.RELICS) do if r.w == 1 then ones += 1 end end
	assert(ones == 1 and RelicData.get("genesis-star").w == 1)
	local kinds = 0
	for _ in pairs(RelicData.get("genesis-star").fx) do kinds += 1 end
	assert(kinds >= 7, "genesis fx kinds=" .. kinds)
end)

test("hexToRgb converts extremes and midpoints", function()
	local w = RelicData.hexToRgb("#FFFFFF")
	assert(w.r == 1 and w.g == 1 and w.b == 1)
	local k = RelicData.hexToRgb("#000000")
	assert(k.r == 0 and k.g == 0 and k.b == 0)
	local m = RelicData.hexToRgb("#FF8000")
	assert(m.r == 1 and math.abs(m.g - 128 / 255) < 1e-9 and m.b == 0)
	assert(RelicData.hexToRgb("#FF8000").r == RelicData.hexToRgb("FF8000").r)
end)

test("helper lookups: dustValue, craftCost, tier", function()
	assert(RelicData.dustValue(5) == 1500 and RelicData.craftCost(5) == 12000)
	assert(RelicData.tier(9).id == "genesis" and RelicData.tier(3).id == "rare")
end)

print(string.format("SUMMARY test_relic_data: %d passed, %d failed", total - failed, failed))
if failed > 0 then process.exit(1) end
