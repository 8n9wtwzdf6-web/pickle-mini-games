--!strict
-- STAR ALTAR · AuraSpec — turns a relic's fx table into a renderer-agnostic aura spec.
-- The Roblox client (roblox/AltarClient.luau) instantiates parts/emitters from buildPartList();
-- the web slice (downloads/overnight-mvp-playable.html) draws the same fx keys in WebGL.

local RelicData = require("./RelicData")

local AuraSpec = {}

AuraSpec.CENTER = { x = 0, y = 1.95, z = 0 }   -- studs above the altar bowl
AuraSpec.BASE_SCALE = 1.12
AuraSpec.STAR_SCALE_STEP = 0.10
AuraSpec.WHITE = { r = 1, g = 1, b = 1 }

local function rgb(hex: string)
	return RelicData.hexToRgb(hex)
end

local function colorAt(colors: { { r: number, g: number, b: number } }, i: number)
	return colors[((i - 1) % #colors) + 1]
end

-- Build the logical aura spec (layers + particle emitters + light + complexity score).
function AuraSpec.build(relicId: string, star: number?): any?
	local r = RelicData.BY_ID[relicId]
	if not r then return nil end
	local st = math.clamp(math.floor(star or 1), 1, RelicData.STAR_MAX)
	local fx = r.fx
	local c1, c2, c3 = rgb(r.colors[1]), rgb(r.colors[2]), rgb(r.colors[3])
	local colors = { c1, c2, c3 }
	local s = (1 + AuraSpec.STAR_SCALE_STEP * (st - 1)) * AuraSpec.BASE_SCALE
	local layers = {}
	local function add(layer)
		layer.scale = s
		table.insert(layers, layer)
	end

	-- core (every relic)
	add({ kind = "Glow", tag = "CoreHalo", color = c1, size = 2.05 * s, transparency = 0.66, pulse = 0.05 })
	add({ kind = "Glow", tag = "CoreWhite", color = AuraSpec.WHITE, size = 0.90 * s, transparency = 0.30 })
	add({ kind = "Flare", tag = "CoreFlare", color = c3, size = 2.40 * s, spinDegPerSec = 14 })

	local rings = fx.rings or 0
	for i = 1, rings do
		add({
			kind = "Ring",
			tag = "OrbitRing" .. i,
			radius = s * (1.30 + (i - 1) * 0.27),
			width = 0.075 * s,
			tiltDeg = 60 + (i - 1) * 30,
			spinDegPerSec = (if i % 2 == 0 then -1 else 1) * (32 + (i - 1) * 11),
			color = if i % 2 == 0 then c2 else c1,
			brightness = 2.0,
			beads = 3,
		})
	end
	if fx.halo then
		add({ kind = "Ring", tag = "Halo", radius = 1.02 * s, width = 0.065 * s, tiltDeg = 4, spinDegPerSec = 28, color = c3, brightness = 1.8, beads = 0 })
		add({ kind = "Ring", tag = "HaloOuter", radius = 1.22 * s, width = 0.040 * s, tiltDeg = -3, spinDegPerSec = -20, color = c1, brightness = 1.5, beads = 0 })
	end
	if fx.pillar then
		add({ kind = "Beam", tag = "LightPillar", height = 5.6 * s, width = 1.50 * s, color = c1, transparency = 0.80, brightness = 1.6 })
		add({ kind = "Beam", tag = "LightPillarCore", height = 5.6 * s, width = 0.48 * s, color = AuraSpec.WHITE, transparency = 0.78, brightness = 2.2 })
	end
	if fx.blackhole then
		add({ kind = "Sphere", tag = "DarkCore", radius = 0.34 * s, color = { r = 0.04, g = 0.02, b = 0.07 }, transparency = 0, material = "SmoothPlastic" })
		add({ kind = "Ring", tag = "AccretionRing", radius = 0.44 * s, width = 0.085 * s, tiltDeg = 4, spinDegPerSec = 40, color = c1, brightness = 2.6, beads = 2 })
		add({ kind = "Ring", tag = "PhotonRing", radius = 0.50 * s, width = 0.035 * s, tiltDeg = 4, spinDegPerSec = 40, color = AuraSpec.WHITE, brightness = 3.0, beads = 0 })
		add({ kind = "Flare", tag = "LensStreak", color = c3, size = 1.90 * s, spinDegPerSec = 0 })
	end
	local aurora = fx.aurora or 0
	for i = 1, aurora do
		add({ kind = "Ribbon", tag = "Aurora" .. i, color = colorAt(colors, i), height = (2.5 + (i - 1) * 0.25) * s, width = 0.60 * s, orbitRadius = 1.25 * s, phaseDeg = (i - 1) * (360 / aurora), transparency = 0.78 })
	end
	if fx.wings then
		add({ kind = "Wings", tag = "LightWings", feathersPerSide = 7, length = 1.80 * s, color = c1, tipColor = AuraSpec.WHITE, flapDegPerSec = 1.6 })
	end
	local prism = fx.prism or 0
	for i = 1, prism do
		add({ kind = "PrismBeam", tag = "PrismBeam" .. i, length = 2.0 * s, width = 0.22 * s, phaseDeg = (i - 1) * (360 / prism), color = if i % 2 == 0 then c1 else c2, spinDegPerSec = 46 })
	end
	if fx.gear then
		add({ kind = "Ring", tag = "GearRing", radius = 1.42 * s, width = 0.16 * s, tiltDeg = 29, spinDegPerSec = 20, color = c1, brightness = 2.0, beads = 0 })
		add({ kind = "Gear", tag = "GearTeeth", radius = 1.58 * s, teeth = 12, color = c3, spinDegPerSec = 20 })
	end
	if fx.constellation then
		add({ kind = "Constellation", tag = "StarLines", stars = 9, radius = 1.75 * s, color = c2, starColor = c3, spinDegPerSec = 9 })
	end
	local galaxy = fx.galaxy or 0
	if galaxy > 0 then
		add({ kind = "Galaxy", tag = "SpiralArms", particles = galaxy, arms = 2, radius = 1.75 * s, color = c1, color2 = c2, spinDegPerSec = 31 })
	end
	local crystals = fx.crystals or 0
	for i = 1, crystals do
		add({ kind = "Crystal", tag = "Crystal" .. i, orbitRadius = s * (1.15 + 0.05 * (i % 3)), size = 0.20 * s, color = colorAt(colors, i), phaseDeg = (i - 1) * (360 / crystals), spinDegPerSec = 43, bobAmplitude = 0.55 * s })
	end

	-- particle emitters
	local emitters = {}
	local function emitter(e)
		e.scale = s
		table.insert(emitters, e)
	end
	if fx.petals then emitter({ kind = "Petal", name = "Petals", count = fx.petals, color = c2, color2 = c3, size = 0.30 * s, orbitRadius = 1.25 * s, fallHeight = 2.3 * s, rate = fx.petals / 3.4 }) end
	if fx.embers then emitter({ kind = "Ember", name = "Embers", count = fx.embers, color = c1, color2 = c3, size = 0.20 * s, riseHeight = 2.7 * s, rate = fx.embers / 3.6 }) end
	if fx.snow then emitter({ kind = "Snow", name = "Snowflakes", count = fx.snow, color = c3, color2 = c1, size = 0.24 * s, fallHeight = 3.0 * s, rate = fx.snow / 3.8 }) end
	if fx.lightning then emitter({ kind = "Lightning", name = "Arcs", arksPerBurst = fx.lightning, length = 1.85 * s, color = AuraSpec.WHITE, color2 = c1, intervalSec = 1 / 11, segments = 7 }) end

	local light = {
		color = c1,
		brightness = math.min(6, 1.2 + r.tier * 0.5),
		range = math.min(32, 10 + r.tier * 2),
	}

	return {
		relicId = r.id,
		name = r.name,
		tier = r.tier,
		star = st,
		scale = s,
		center = { x = AuraSpec.CENTER.x, y = AuraSpec.CENTER.y, z = AuraSpec.CENTER.z },
		colors = { c1, c2, c3 },
		layers = layers,
		emitters = emitters,
		light = light,
		complexity = #layers * 10 + #emitters * 5 + galaxy + crystals * 3 + rings * 4,
	}
end

-- Flatten a spec into Roblox part descriptors: one row per created BasePart (approximate mapping).
-- shape: "Ball" | "Cylinder" | "Torus" | "Block" | "Beam"
function AuraSpec.buildPartList(spec: any): { { [string]: any } }
	local parts = {}
	local c = spec.center
	local function push(p)
		p.color = p.color or spec.colors[1]
		table.insert(parts, p)
	end
	for _, layer in ipairs(spec.layers) do
		if layer.kind == "Glow" then
			push({ name = layer.tag, shape = "Ball", size = { layer.size, layer.size, layer.size }, offset = { 0, 0, 0 }, color = layer.color, transparency = layer.transparency, material = "Neon", additive = true })
		elseif layer.kind == "Flare" then
			push({ name = layer.tag, shape = "Block", size = { layer.size, 0.16 * layer.scale, 0.16 * layer.scale }, offset = { 0, 0, 0 }, color = layer.color, transparency = 0.55, material = "Neon", additive = true })
		elseif layer.kind == "Ring" then
			push({ name = layer.tag, shape = "Torus", radius = layer.radius, tube = layer.width, mainScale = 1.6, tiltDeg = layer.tiltDeg, spinDegPerSec = layer.spinDegPerSec, color = layer.color, transparency = 0.35, material = "Neon", beads = layer.beads })
		elseif layer.kind == "Beam" then
			push({ name = layer.tag, shape = "Beam", size = { layer.width, layer.height, layer.width }, offset = { 0, layer.height * 0.5 - 0.15, 0 }, color = layer.color, transparency = layer.transparency, material = "Neon", additive = true })
		elseif layer.kind == "Sphere" then
			push({ name = layer.tag, shape = "Ball", size = { layer.radius * 2, layer.radius * 2, layer.radius * 2 }, offset = { 0, 0, 0 }, color = layer.color, transparency = layer.transparency, material = layer.material or "SmoothPlastic" })
		elseif layer.kind == "Ribbon" then
			push({ name = layer.tag, shape = "Beam", size = { layer.width, layer.height, layer.width }, offset = { math.cos(math.rad(layer.phaseDeg)) * layer.orbitRadius, layer.height * 0.5 - 0.4, math.sin(math.rad(layer.phaseDeg)) * layer.orbitRadius }, color = layer.color, transparency = layer.transparency, material = "Neon", additive = true })
		elseif layer.kind == "Wings" then
			push({ name = layer.tag, shape = "Block", size = { layer.length, 0.30 * layer.scale, 0.06 }, offset = { 0, 0, 0 }, color = layer.color, transparency = 0.42, material = "Neon", additive = true, feathersPerSide = layer.feathersPerSide })
		elseif layer.kind == "PrismBeam" then
			push({ name = layer.tag, shape = "Block", size = { layer.length, layer.width, 0.05 }, offset = { 0, 0, 0 }, color = layer.color, transparency = 0.5, material = "Neon", additive = true, spinDegPerSec = layer.spinDegPerSec, phaseDeg = layer.phaseDeg })
		elseif layer.kind == "Gear" then
			push({ name = layer.tag, shape = "Torus", radius = layer.radius, tube = 0.10 * layer.scale, mainScale = 1.4, tiltDeg = 29, spinDegPerSec = layer.spinDegPerSec, color = layer.color, transparency = 0.3, material = "Neon", teeth = layer.teeth })
		elseif layer.kind == "Constellation" then
			push({ name = layer.tag, shape = "Ball", size = { 0.16 * layer.scale, 0.16 * layer.scale, 0.16 * layer.scale }, offset = { 0, 0, 0 }, color = layer.starColor, transparency = 0.1, material = "Neon", additive = true, stars = layer.stars, orbitRadius = layer.radius, lines = layer.stars - 1 })
		elseif layer.kind == "Galaxy" then
			push({ name = layer.tag, shape = "Ball", size = { 0.12 * layer.scale, 0.12 * layer.scale, 0.12 * layer.scale }, offset = { 0, 0, 0 }, color = layer.color, transparency = 0.2, material = "Neon", additive = true, particles = layer.particles, arms = layer.arms, orbitRadius = layer.radius })
		elseif layer.kind == "Crystal" then
			push({ name = layer.tag, shape = "Block", size = { layer.size * 0.7, layer.size * 1.8, layer.size * 0.7 }, offset = { math.cos(math.rad(layer.phaseDeg)) * layer.orbitRadius, 0, math.sin(math.rad(layer.phaseDeg)) * layer.orbitRadius }, rotation = { 0, layer.phaseDeg, 45 }, color = layer.color, transparency = 0.05, material = "Neon", spinDegPerSec = layer.spinDegPerSec, bobAmplitude = layer.bobAmplitude })
		end
	end
	for _, em in ipairs(spec.emitters) do
		push({ name = em.name, shape = "Emitter", offset = { 0, 0, 0 }, color = em.color, emitterKind = em.kind, rate = em.rate, count = em.count, size = em.size })
	end
	-- placeholders keep every part referenced to the aura center (caller offsets by spec.center)
	for _, p in ipairs(parts) do
		p.offset = p.offset or { 0, 0, 0 }
		p.position = { x = c.x + p.offset[1], y = c.y + p.offset[2], z = c.z + p.offset[3] }
	end
	table.sort(parts, function(a, b) return a.name < b.name end)
	return parts
end

return AuraSpec
