-- STAR ALTAR · test_aura_layout (procedural altar geometry + AuraSpec for 31 relics)
local process = require("@lune/process")
local RelicData = require("../src/RelicData")
local AuraSpec = require("../src/AuraSpec")
local AltarLayout = require("../src/AltarLayout")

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
local function approx(a, b, eps) return math.abs(a - b) <= (eps or 1e-6) end
local function validHex(c) return type(c) == "string" and c:match("^#[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]$") ~= nil end

local layout = AltarLayout.build()
local M = AltarLayout.META

test("layout: 114 parts with the designed category counts", function()
	assert(layout.partCount == 114, "partCount=" .. tostring(layout.partCount))
	local c = layout.counts
	assert(c.island == 2 and c.deck == 3 and c.trim == 5 and c.rail == 44 and c.pedestal == 5)
	assert(c.lantern == 30 and c.gate == 13 and c.backdrop == 12)
end)

test("layout: every part is fully described and uses the palette", function()
	local palette = {}
	for _, hex in pairs(AltarLayout.PALETTE) do palette[hex] = true end
	local names = {}
	for _, p in ipairs(layout.parts) do
		assert(type(p.name) == "string" and #p.name > 0)
		assert(p.shape == "Block" or p.shape == "Cylinder" or p.shape == "Torus" or p.shape == "Ball", "bad shape " .. tostring(p.shape))
		assert(validHex(p.color) and palette[p.color], "off-palette color " .. tostring(p.color) .. " on " .. p.name)
		assert(type(p.pos.x) == "number" and type(p.pos.y) == "number" and type(p.pos.z) == "number")
		assert(p.anchored == true)
		assert(not names[p.name], "duplicate part name " .. p.name)
		names[p.name] = true
	end
end)

test("layout: core silhouette fits the portrait frame (max radius = deck 3.45)", function()
	local maxR = 0
	for _, p in ipairs(layout.parts) do
		if p.category ~= "backdrop" then
			local r
			if p.shape == "Torus" then
				r = math.sqrt(p.pos.x * p.pos.x + p.pos.z * p.pos.z) + p.tube
			elseif p.shape == "Cylinder" then
				r = math.sqrt(p.pos.x * p.pos.x + p.pos.z * p.pos.z) + math.max(p.rBottom, p.rTop)
			elseif p.shape == "Ball" then
				r = math.sqrt(p.pos.x * p.pos.x + p.pos.z * p.pos.z) + p.size.x / 2
			else -- Block: farthest corner in XZ using rotY (local X → (cos, −sin), local Z → (sin, cos))
				local a = math.rad(p.rotY or 0)
				local hx, hz = p.size.x / 2, p.size.z / 2
				r = 0
				for _, sx in ipairs({ -1, 1 }) do
					for _, sz in ipairs({ -1, 1 }) do
						local cx = p.pos.x + math.cos(a) * hx * sx + math.sin(a) * hz * sz
						local cz = p.pos.z - math.sin(a) * hx * sx + math.cos(a) * hz * sz
						r = math.max(r, math.sqrt(cx * cx + cz * cz))
					end
				end
			end
			maxR = math.max(maxR, r)
		end
	end
	assert(maxR <= M.deckRadius + 0.02, "core radius " .. maxR)
	assert(maxR >= M.deckRadius - 0.02, "deck should define the silhouette, got " .. maxR)
	local step = nil
	for _, p in ipairs(layout.parts) do if p.name == "StepOuter" then step = p end end
	assert(step and step.rBottom == 3.45 and step.rTop == 3.45 and step.height == 0.18)
end)

test("layout: deck top is y = 0.18 and aura hovers 1.77 above the bowl lip", function()
	local inner = nil
	for _, p in ipairs(layout.parts) do if p.name == "StepInner" then inner = p end end
	assert(inner and inner.rTop == 2.45)
	assert(approx(inner.pos.y + inner.height / 2, 0.18))
	local lip = nil
	for _, p in ipairs(layout.parts) do if p.name == "AltarLip" then lip = p end end
	assert(lip and approx(lip.pos.y, 1.03) and lip.radius == 0.80)
	assert(M.auraCenter.y == 1.95 and M.auraCenter.y - lip.pos.y > 0.8)
end)

test("layout: balustrade has 14 glass panels (Glass, teal, translucent) + two gold rails", function()
	local glass, rails = 0, {}
	for _, p in ipairs(layout.parts) do
		if p.name:match("^RailGlass") then
			glass += 1
			assert(p.material == "Glass" and p.category == "rail")
			assert(p.transparency > 0.3 and p.transparency < 0.7)
			assert(p.color == AltarLayout.PALETTE.tealGlass)
		end
		if p.name == "RailTop" or p.name == "RailBottom" then rails[p.name] = p end
	end
	assert(glass == 14)
	assert(rails.RailTop.radius == 3.10 and approx(rails.RailTop.pos.y, 0.72))
	assert(rails.RailBottom.radius == 3.10 and approx(rails.RailBottom.pos.y, 0.20))
end)

test("layout: six lanterns sit on the rear arc and sides — none in front of the relic", function()
	assert(#M.lanternAngles == 6)
	local lamps = 0
	for _, deg in ipairs(M.lanternAngles) do
		local a = math.rad(deg)
		local front = math.sin(a) > 0.05 and math.abs(math.cos(a)) < 0.98
		assert(front == false, "lantern at " .. deg .. " deg blocks the relic")
	end
	for deg = 0, 359, 5 do
		local isListed = false
		for _, d in ipairs(M.lanternAngles) do if d == deg then isListed = true end end
		if isListed then
			assert(math.sin(math.rad(deg)) <= 0.0001, "listed lantern in front: " .. deg)
		end
	end
	for _, p in ipairs(layout.parts) do
		if p.name:match("^LanternLamp") then
			lamps += 1
			assert(p.shape == "Ball" and p.material == "Neon" and p.lightRange == 14)
			local r = math.sqrt(p.pos.x * p.pos.x + p.pos.z * p.pos.z)
			assert(approx(r, M.lanternRadius, 1e-3), "lamp radius " .. r)
			assert(approx(p.pos.y, 1.70))
		end
	end
	assert(lamps == 6)
end)

test("layout: lantern arc is mirror-symmetric across the camera axis (x → −x)", function()
	for _, deg in ipairs(M.lanternAngles) do
		local mirror = ((180 - deg) % 360 + 360) % 360
		local found = false
		for _, d in ipairs(M.lanternAngles) do if d == mirror then found = true end end
		assert(found, "no mirror lantern for " .. deg .. " (expected " .. mirror .. ")")
	end
end)

test("layout: gate arch is a 180° torus at z=-2.05 with a teal inner arch and neon keystone", function()
	local arch, inner, key
	for _, p in ipairs(layout.parts) do
		if p.name == "GateArch" then arch = p end
		if p.name == "GateArchInner" then inner = p end
		if p.name == "GateKeystone" then key = p end
	end
	assert(arch.shape == "Torus" and arch.axis == "z" and arch.arcDeg == 180 and arch.radius == 1.18 and arch.tube == 0.085)
	assert(approx(arch.pos.y, 2.70) and approx(arch.pos.z, -2.05) and arch.color == AltarLayout.PALETTE.goldHi)
	assert(inner.shape == "Torus" and inner.arcDeg == 180 and inner.material == "Neon" and inner.color == AltarLayout.PALETTE.teal)
	assert(key.shape == "Ball" and key.material == "Neon" and approx(key.pos.y, 2.70 + 1.18 + 0.15) and key.lightRange == 12)
end)

test("layout: lights = 6 lantern lamps + 1 keystone; collisions only on walkable categories", function()
	local lights = AltarLayout.lights(layout)
	assert(#lights == 7)
	local collidable = { deck = true, gate = true, lantern = true, pedestal = true }
	for _, p in ipairs(layout.parts) do
		if collidable[p.category] then
			assert(p.canCollide == true, p.name .. " should collide")
		else
			assert(p.canCollide == false, p.name .. " (" .. p.category .. ") must not collide")
		end
	end
end)

test("layout: backdrop islands are far (-Z ≤ -13) and never below y = -4", function()
	local backdrop = 0
	for _, p in ipairs(layout.parts) do
		if p.category == "backdrop" then
			backdrop += 1
			assert(p.pos.z <= -13, "backdrop too close: " .. p.name)
			assert(p.lightRange == nil)
		end
		assert(p.pos.y >= -4, p.name .. " below the island tip: " .. p.pos.y)
	end
	assert(backdrop == 12)
	assert(pcall(function() AltarLayout.lights(layout) end))
end)

-- ------------------------------------------------------------------ AuraSpec
test("aura: all 31 relics build a spec with >= 3 layers and a complexity score", function()
	for _, r in ipairs(RelicData.RELICS) do
		local spec = AuraSpec.build(r.id, 1)
		assert(spec ~= nil, "no spec for " .. r.id)
		assert(#spec.layers >= 3, r.id .. " layers=" .. #spec.layers)
		assert(spec.complexity > 0)
		assert(spec.center.x == 0 and spec.center.y == 1.95 and spec.center.z == 0)
		assert(spec.tier == r.tier and spec.name == r.name)
		assert(AuraSpec.build("nope", 1) == nil)
	end
end)

test("aura: star scaling — ★1 = 1.12, ★5 = 1.568", function()
	local s1 = AuraSpec.build("solar-crown", 1)
	local s5 = AuraSpec.build("solar-crown", 5)
	assert(approx(s1.scale, 1.12, 1e-9) and approx(s5.scale, 1.568, 1e-9))
	local ring1, ring5
	for _, l in ipairs(s1.layers) do if l.tag == "OrbitRing1" then ring1 = l end end
	for _, l in ipairs(s5.layers) do if l.tag == "OrbitRing1" then ring5 = l end end
	assert(approx(ring1.radius, 1.30 * 1.12, 1e-6))
	assert(approx(ring5.radius, 1.30 * 1.568, 1e-6))
	assert(AuraSpec.build("solar-crown", 99).star == 5)
	assert(AuraSpec.build("solar-crown", 0).star == 1)
end)

test("aura: genesis-star is the most complex relic; celestial+ beats common/uncommon", function()
	local specs = {}
	for _, r in ipairs(RelicData.RELICS) do specs[r.id] = AuraSpec.build(r.id, 1) end
	local maxCommon, maxLow = 0, 0
	local minHigh = math.huge
	for _, r in ipairs(RelicData.RELICS) do
		local c = specs[r.id].complexity
		if r.tier == 1 then maxCommon = math.max(maxCommon, c) end
		if r.tier <= 2 then maxLow = math.max(maxLow, c) end
		if r.tier >= 7 then minHigh = math.min(minHigh, c) end
	end
	assert(specs["genesis-star"].complexity > 250, "genesis complexity " .. specs["genesis-star"].complexity)
	for id, spec in pairs(specs) do
		if id ~= "genesis-star" then assert(spec.complexity < specs["genesis-star"].complexity, id .. " outranks genesis") end
	end
	assert(minHigh > maxLow, "celestial+ floor " .. minHigh .. " vs low-tier ceiling " .. maxLow)
	assert(specs["galaxy-spiral"].complexity > maxCommon * 2)
end)

test("aura: signature layers exist (pillar, halo, blackhole, aurora, constellation, galaxy, gear, wings)", function()
	local function has(spec, kind, tag)
		for _, l in ipairs(spec.layers) do
			if l.kind == kind and (tag == nil or l.tag == tag) then return l end
		end
		return nil
	end
	assert(has(AuraSpec.build("solar-crown", 1), "Beam", "LightPillar"))
	assert(has(AuraSpec.build("solar-crown", 1), "Ring", "Halo"))
	assert(has(AuraSpec.build("crimson-eclipse", 1), "Sphere", "DarkCore"))
	assert(has(AuraSpec.build("crimson-eclipse", 1), "Ring", "AccretionRing"))
	assert(has(AuraSpec.build("aurora-crown", 1), "Ribbon", "Aurora3"))
	assert(has(AuraSpec.build("constellation-mirror", 1), "Constellation", "StarLines"))
	local galaxy = has(AuraSpec.build("galaxy-spiral", 1), "Galaxy", "SpiralArms")
	assert(galaxy and galaxy.particles == 130 and galaxy.arms == 2)
	local teeth = has(AuraSpec.build("chrono-gear", 1), "Gear", "GearTeeth")
	assert(teeth and teeth.teeth == 12)
	assert(has(AuraSpec.build("teal-phoenix", 1), "Wings", "LightWings").feathersPerSide == 7)
	assert(has(AuraSpec.build("genesis-star", 1), "Sphere", "DarkCore") and has(AuraSpec.build("genesis-star", 1), "Beam", "LightPillar"))
	for _, r in ipairs(RelicData.RELICS) do
		local spec = AuraSpec.build(r.id, 1)
		if r.fx.rings then
			local n = 0
			for _, l in ipairs(spec.layers) do if l.tag:match("^OrbitRing") then n += 1 end end
			assert(n == r.fx.rings, r.id .. " rings " .. n .. " vs " .. r.fx.rings)
			for _, l in ipairs(spec.layers) do
				if l.tag:match("^OrbitRing") then assert(l.beads == 3 and l.brightness == 2.0) end
			end
		end
	end
end)

test("aura emitters: petals / embers / snow / lightning counts follow the fx table", function()
	local function emitter(spec, kind)
		for _, e in ipairs(spec.emitters) do if e.kind == kind then return e end end
		return nil
	end
	local blossom = AuraSpec.build("red-blossom", 1)
	local pet = emitter(blossom, "Petal")
	assert(pet and pet.count == 16 and approx(pet.rate, 16 / 3.4, 1e-9))
	local eclipse = AuraSpec.build("crimson-eclipse", 1)
	assert(emitter(eclipse, "Ember").count == 30)
	local frost = AuraSpec.build("frost-throne", 1)
	assert(emitter(frost, "Snow").count == 16)
	local storm = AuraSpec.build("eye-of-storm", 1)
	local arc = emitter(storm, "Lightning")
	assert(arc and arc.arksPerBurst == 3 and arc.segments == 7 and approx(arc.intervalSec, 1 / 11, 1e-9))
	local dshard = AuraSpec.build("dawn-shard", 1)
	assert(#dshard.emitters == 1 and emitter(dshard, "Ember").count == 8)
end)

test("aura light grows with tier (brightness & range capped)", function()
	local c1 = AuraSpec.build("dawn-shard", 1).light
	local c9 = AuraSpec.build("genesis-star", 1).light
	assert(approx(c1.brightness, 1.2 + 0.5, 1e-9) and approx(c9.brightness, math.min(6, 1.2 + 4.5), 1e-9))
	assert(c9.range > c1.range and c9.range <= 32)
end)

test("part list: flattens layers + emitters into positioned, uniquely named parts", function()
	for _, r in ipairs(RelicData.RELICS) do
		local spec = AuraSpec.build(r.id, 1)
		local parts = AuraSpec.buildPartList(spec)
		assert(#parts == #spec.layers + #spec.emitters, r.id .. " part list size")
		local seen = {}
		for _, p in ipairs(parts) do
			assert(p.name and not seen[p.name], r.id .. " duplicate part name " .. tostring(p.name))
			seen[p.name] = true
			assert(type(p.position.x) == "number" and type(p.position.y) == "number" and type(p.position.z) == "number")
			assert(p.position.y > -1 and p.position.y < 12, r.id .. " " .. p.name .. " y=" .. tostring(p.position.y))
			assert(p.shape == "Ball" or p.shape == "Cylinder" or p.shape == "Torus" or p.shape == "Block" or p.shape == "Beam" or p.shape == "Emitter")
		end
	end
	local genesisParts = AuraSpec.buildPartList(AuraSpec.build("genesis-star", 1))
	assert(#genesisParts >= 16 and #genesisParts <= 40, "genesis parts " .. #genesisParts)
	local commonParts = AuraSpec.buildPartList(AuraSpec.build("dawn-shard", 1))
	assert(#commonParts == 5, "dawn-shard parts " .. #commonParts)
end)

test("part list: dark core is an opaque Ball; beams are additive Neon", function()
	local parts = AuraSpec.buildPartList(AuraSpec.build("crimson-eclipse", 1))
	local dark, pillar = nil, nil
	for _, p in ipairs(parts) do
		if p.name == "DarkCore" then dark = p end
		if p.name == "AccretionRing" then pillar = p end
	end
	assert(dark.shape == "Ball" and dark.transparency == 0 and dark.material == "SmoothPlastic")
	assert(pillar.shape == "Torus" and pillar.material == "Neon" and pillar.beads == 2)
	local solar = AuraSpec.buildPartList(AuraSpec.build("solar-crown", 1))
	local beam = nil
	for _, p in ipairs(solar) do if p.name == "LightPillar" then beam = p end end
	assert(beam.shape == "Beam" and beam.material == "Neon" and beam.additive == true)
end)

print(string.format("SUMMARY test_aura_layout: %d passed, %d failed", total - failed, failed))
if failed > 0 then process.exit(1) end
