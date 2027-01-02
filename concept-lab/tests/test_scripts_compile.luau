-- STAR ALTAR · test_scripts_compile — every Luau source compiles; pure modules avoid Roblox globals;
-- Roblox glue carries the expected server/client markers; web slice stays in parity with RelicData.
local process = require("@lune/process")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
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

-- Paths are resolved from the concept-lab folder (run via tests/run_all.sh, which cd's there).
local SRC = {
	"src/RelicData.luau",
	"src/Rng.luau",
	"src/Economy.luau",
	"src/ShopCatalog.luau",
	"src/Progress.luau",
	"src/AuraSpec.luau",
	"src/AltarLayout.luau",
}
local ROBLOX = {
	"roblox/AltarServer.luau",
	"roblox/AltarClient.luau",
}
local TESTS = {
	"tests/test_relic_data.luau",
	"tests/test_rng.luau",
	"tests/test_economy.luau",
	"tests/test_progress.luau",
	"tests/test_shop_policy.luau",
	"tests/test_aura_layout.luau",
	"tests/test_scripts_compile.luau",
}

local function compiles(path: string): (boolean, string)
	local src = fs.readFile(path)
	local ok, res = pcall(luau.compile, src)
	if not ok then return false, tostring(res) end
	if type(res) ~= "string" or #res == 0 then return false, "compile returned " .. type(res) .. " (" .. tostring(res) .. ")" end
	return true, ""
end

test("compile: all 7 pure modules produce bytecode", function()
	for _, p in ipairs(SRC) do
		local ok, err = compiles(p)
		assert(ok, p .. " :: " .. err)
	end
end)

test("compile: both Roblox glue scripts produce bytecode", function()
	for _, p in ipairs(ROBLOX) do
		local ok, err = compiles(p)
		assert(ok, p .. " :: " .. err)
	end
end)

test("compile: all 7 test files produce bytecode", function()
	for _, p in ipairs(TESTS) do
		local ok, err = compiles(p)
		assert(ok, p .. " :: " .. err)
	end
end)

test("compile: a broken source is rejected (negative control)", function()
	local ok, res = pcall(luau.compile, "local x = = 1")
	local rejected = (not ok) or type(res) ~= "string"
	assert(rejected, "syntax error was accepted")
end)

test("purity: src modules never touch Roblox globals (Lune-runnable)", function()
	local banned = { "game:", "Instance.new", "workspace", "GetService", "task.wait", "Enum.", "script.Parent" }
	for _, p in ipairs(SRC) do
		local src = fs.readFile(p)
		for _, token in ipairs(banned) do
			assert(src:find(token, 1, true) == nil, p .. " contains Roblox-only token: " .. token)
		end
	end
end)

test("purity: src modules require only sibling modules", function()
	for _, p in ipairs(SRC) do
		local src = fs.readFile(p)
		for req in src:gmatch('require%("([^"]+)"%)') do
			assert(req:match("^%./"), p .. " requires non-sibling: " .. req)
			local file = "src/" .. req:gsub("^%./", "") .. ".luau"
			local ok = pcall(fs.readFile, file)
			assert(ok, p .. " requires missing module " .. file)
		end
	end
end)

test("server glue: remotes, persistence, policy gate and receipts are wired", function()
	local src = fs.readFile("roblox/AltarServer.luau")
	for _, needle in ipairs({
		"AltarAction", "AltarState", "AltarRoll",
		"DataStoreService", "MarketplaceService", "ProcessReceipt",
		"PolicyService", "ArePaidRandomItemsRestricted", "IsPaidItemTradingAllowed",
		"paidRandomAllowed", "Progress.fromTable", "Progress.toTable", "ShopCatalog.validate",
		"BindToClose", "PlayerRemoving",
	}) do
		assert(src:find(needle, 1, true) ~= nil, "server glue missing: " .. needle)
	end
end)

test("client glue: builds altar & aura from specs and phones the server", function()
	local src = fs.readFile("roblox/AltarClient.luau")
	for _, needle in ipairs({
		"AltarLayout.build", "AuraSpec.build", "AuraSpec.buildPartList",
		"AltarAction", "AltarState", "AltarRoll", "Rng.odds", "Economy.pctText",
		"ParticleEmitter", "ScreenGui", "RollButton", "OddsFrame", "purchase_check",
	}) do
		assert(src:find(needle, 1, true) ~= nil, "client glue missing: " .. needle)
	end
end)

-- ------------------------------------------------ parity with the web slice
local htmlPath = process.args[1] or "../../../downloads/overnight-mvp-playable.html"
local htmlOK, html = pcall(fs.readFile, htmlPath)

test("parity: web slice exists and carries all 31 relic ids", function()
	if not htmlOK then
		print("  (SKIP parity: web slice not found at " .. htmlPath .. ")")
		return
	end
	for _, r in ipairs(RelicData.RELICS) do
		assert(html:find("id:'" .. r.id .. "'", 1, true) ~= nil, "web slice missing relic id " .. r.id)
	end
end)

test("parity: web slice constants match RelicData / Economy / ShopCatalog", function()
	if not htmlOK then return end
	local needles = {
		"const DUST  = [12, 35, 110, 400, 1500, 8000, 45000, 220000, 1500000];",
		"const CRAFT = [80, 240, 800, 3000, 12000, 70000, 400000, 2000000, 12000000];",
		"const TIDE_CYCLE = 168, TIDE_START = 140, TIDE_MULT = 1.5;",
		"const IDLE_RATE_FACTOR = 0.04, IDLE_CAP_SEC = 8*3600;",
		"const STAR_DUPS = 3, STAR_MAX = 5;",
		"base:120, growth:1.28, max:30",
		"base:180, growth:1.32, max:16",
		"base:600, growth:4.0, max:3",
		"base:400, growth:1.45, max:20",
		"base:900, growth:2.2, max:5",
		"base:500, growth:9.0, max:3",
		"{id:'auto', name:'자동 각성', robux:199",
		"{id:'lucky', name:'행운 각인 패스', robux:249",
		"{id:'fastforge', name:'연성 가속', robux:299",
		"{id:'slot', name:'진열 슬롯 +1', robux:149",
		"{id:'vip', name:'VIP 제단', robux:399",
		"{id:'dustS', name:'별가루 꾸러미 S', robux:25,  dust:2000",
		"{id:'dustM', name:'별가루 꾸러미 M', robux:99,  dust:10000",
		"{id:'dustL', name:'별가루 꾸러미 L', robux:399, dust:50000",
		"{id:'tide',  name:'각성 촉진제', robux:39,  tide:180",
	}
	for _, n in ipairs(needles) do
		assert(html:find(n, 1, true) ~= nil, "web slice parity mismatch: " .. n)
	end
end)

test("docs: README.md and DESIGN.md exist with the module map", function()
	local readme = fs.readFile("README.md")
	for _, mod in ipairs({ "RelicData", "Rng", "Economy", "Progress", "ShopCatalog", "AuraSpec", "AltarLayout", "AltarServer", "AltarClient" }) do
		assert(readme:find(mod, 1, true) ~= nil, "README missing " .. mod)
	end
	local design = fs.readFile("DESIGN.md")
	for _, needle in ipairs({ "1,000,000", "Paid Random", "PolicyService", "31", "천상의 시간" }) do
		assert(design:find(needle, 1, true) ~= nil, "DESIGN missing " .. needle)
	end
end)

print(string.format("SUMMARY test_scripts_compile: %d passed, %d failed", total - failed, failed))
if failed > 0 then process.exit(1) end
