-- STAR ALTAR · test_shop_policy (Roblox monetization catalog + Paid Random Items policy 2026-05-26)
local process = require("@lune/process")
local ShopCatalog = require("../src/ShopCatalog")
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

test("catalog: 5 passes, 4 developer products, 3 planned items; validate() is clean", function()
	assert(#ShopCatalog.PASSES == 5 and #ShopCatalog.PRODUCTS == 4 and #ShopCatalog.PLANNED == 3)
	local ok, errors = ShopCatalog.validate()
	assert(ok == true, table.concat(errors, " | "))
end)

test("passes: ids and Robux prices match the design sheet", function()
	local expected = { auto = 199, lucky = 249, fastforge = 299, slot = 149, vip = 399 }
	for _, p in ipairs(ShopCatalog.PASSES) do
		assert(expected[p.id] == p.robux, p.id .. " price " .. tostring(p.robux))
		assert(p.kind == "gamepass")
	end
	local ids = {}
	for _, p in ipairs(ShopCatalog.PASSES) do table.insert(ids, p.id) end
	assert(table.concat(ids, ",") == "auto,lucky,fastforge,slot,vip")
end)

test("products: prices and deliverables (dust S/M/L, tide 3 min)", function()
	local byId = {}
	for _, p in ipairs(ShopCatalog.PRODUCTS) do byId[p.id] = p end
	assert(byId.dustS.robux == 25 and byId.dustS.dust == 2000)
	assert(byId.dustM.robux == 99 and byId.dustM.dust == 10000)
	assert(byId.dustL.robux == 399 and byId.dustL.dust == 50000)
	assert(byId.tide.robux == 39 and byId.tide.tideSec == 180 and byId.tide.dust == nil)
end)

test("policy: no Robux item sells a random relic — the roll is earned-currency only", function()
	for _, list in ipairs({ ShopCatalog.PASSES, ShopCatalog.PRODUCTS, ShopCatalog.PLANNED }) do
		for _, item in ipairs(list) do
			assert(item.relic == nil and item.relics == nil and item.randomRelic == nil, item.id .. " must not grant a random relic")
			assert(item.paidRandomItem ~= nil, item.id .. " missing classification")
		end
	end
	for _, p in ipairs(ShopCatalog.PRODUCTS) do
		assert(p.dust ~= nil or p.tideSec ~= nil, p.id .. " has no deliverable")
	end
end)

test("policy: five passes classified deterministic except Lucky Sigil (probability adjustment)", function()
	assert(ShopCatalog.classification("auto") == "deterministic")
	assert(ShopCatalog.classification("lucky") == "probability_adjustment")
	assert(ShopCatalog.classification("fastforge") == "deterministic")
	assert(ShopCatalog.classification("slot") == "deterministic")
	assert(ShopCatalog.classification("vip") == "deterministic")
	assert(ShopCatalog.classification("nope") == nil)
end)

test("policy: tide charge is a probability-adjustment (Paid Random) item", function()
	assert(ShopCatalog.classification("tide") == "probability_adjustment")
	assert(ShopCatalog.classification("dustS") == "deterministic")
	assert(ShopCatalog.classification("dustM") == "deterministic")
	assert(ShopCatalog.classification("dustL") == "deterministic")
	assert(ShopCatalog.classification("voucher") == "deterministic")
	assert(ShopCatalog.classification("season") == "deterministic")
end)

test("policy: every paidRandomItem requires odds disclosure AND a PolicyService gate", function()
	for _, list in ipairs({ ShopCatalog.PASSES, ShopCatalog.PRODUCTS, ShopCatalog.PLANNED }) do
		for _, item in ipairs(list) do
			if item.paidRandomItem then
				assert(item.requiresOddsDisclosure == true, item.id .. " needs odds disclosure")
				assert(item.requiresPolicyGate == true, item.id .. " needs PolicyService gate")
			end
		end
	end
end)

test("policy checklist covers all 2026-05-26 requirements", function()
	local text = table.concat(ShopCatalog.policyChecklist(), "\n")
	for _, needle in ipairs({
		"sum to 100%",
		"dynamically",
		"Every possible outcome must provide some benefit",
		"Probability-Adjustment",
		"ArePaidRandomItemsRestricted",
		"IsPaidItemTradingAllowed",
		"pity",
	}) do
		assert(text:find(needle, 1, true) ~= nil, "checklist missing: " .. needle)
	end
	local n = 0
	for _ in ipairs(ShopCatalog.policyChecklist()) do n += 1 end
	assert(n >= 6)
end)

test("passEffects: default is neutral, flags map to the documented multipliers", function()
	local none = ShopCatalog.passEffects(nil)
	assert(none.auto == false and none.luckMult == 1 and none.yieldMult == 1 and none.extraSlots == 0 and none.fastForge == false)
	local all = ShopCatalog.passEffects({ auto = true, lucky = true, fastforge = true, slot = true, vip = true })
	assert(all.auto == true and all.luckMult == 1.25 and all.yieldMult == 1.25 and all.extraSlots == 1 and all.fastForge == true)
end)

test("policy: odds disclosure numbers match the paid probability-adjustment effects", function()
	-- Lucky Sigil: +25% luck applied to Rare+ only (documented), and tide: ×1.5 applied to Rare+ only.
	local s = Progress.new(0)
	local base = Progress.rarityWeight(s, 0)
	assert(base == 1)
	Progress.setPass(s, "lucky", true)
	assert(math.abs(Progress.rarityWeight(s, 0) - 1.25) < 1e-9)
	Progress.applyProduct(s, "tide", 0)
	assert(math.abs(Progress.rarityWeight(s, 1000) - 1.25 * 1.5) < 1e-9)
end)

test("validate() catches a misconfigured paid random item (tamper test)", function()
	local lucky = nil
	for _, p in ipairs(ShopCatalog.PASSES) do if p.id == "lucky" then lucky = p end end
	assert(lucky ~= nil)
	lucky.requiresOddsDisclosure = false
	local ok, errors = ShopCatalog.validate()
	lucky.requiresOddsDisclosure = true
	assert(ok == false and #errors >= 1)
	assert(errors[1]:find("odds disclosure", 1, true) ~= nil)
	local ok2 = ShopCatalog.validate()
	assert(ok2 == true)
end)

test("validate() catches duplicate ids across lists (tamper test)", function()
	local planned = ShopCatalog.PLANNED[1]
	local oldId = planned.id
	planned.id = "auto"
	local ok, errors = ShopCatalog.validate()
	planned.id = oldId
	assert(ok == false and #errors >= 1)
	assert(table.concat(errors, " | "):find("duplicate id auto", 1, true) ~= nil)
	assert(ShopCatalog.validate() == true)
end)

test("deterministic product delivery: dustS adds exactly 2,000 and nothing random", function()
	local s = Progress.new(0)
	assert(Progress.applyProduct(s, "dustS", 0) == true)
	assert(s.dust == 2000)
	assert(next(s.relics) == nil, "dust bundle must not grant relics")
end)

print(string.format("SUMMARY test_shop_policy: %d passed, %d failed", total - failed, failed))
if failed > 0 then process.exit(1) end
