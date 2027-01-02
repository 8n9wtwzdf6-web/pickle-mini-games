--!strict
-- STAR ALTAR · AltarLayout — procedural altar geometry as plain descriptors.
-- The Roblox client turns these into BaseParts (roblox/AltarClient.luau); the web slice builds the
-- same shapes in WebGL (buildScene() in downloads/overnight-mvp-playable.html).
-- Units are studs (1 stud = 1 web-world unit). Coordinates: +Y up, camera on +Z.

local AltarLayout = {}

AltarLayout.PALETTE = {
	cream = "#FFEDCC",
	cream2 = "#FFF5E0",
	creamDim = "#E6CCA3",
	stone = "#CCA880",
	rock = "#8F7361",
	gold = "#FAC252",
	goldHi = "#FFE394",
	teal = "#33CCDB",
	tealGlass = "#29BDD1",
	lamp = "#FFE08C",
}

AltarLayout.META = {
	deckRadius = 3.45,
	railRadius = 3.10,
	lanternRadius = 2.05,
	gateX = 1.18,
	gateZ = -2.05,
	auraCenter = { x = 0, y = 1.95, z = 0 },
	lanternAngles = { 0, 180, 215, 250, 290, 325 },   -- rear arc + sides: nothing in front of the relic
	posts = 14,
	islands = {
		{ x = -8.5, y = 1.0, z = -13, s = 1.5 },
		{ x = 9.0, y = 2.8, z = -16, s = 1.8 },
		{ x = -13, y = -1.2, z = -20, s = 2.3 },
		{ x = 14, y = -0.6, z = -24, s = 2.0 },
	},
}

local function part(desc: any): any
	desc.rotY = desc.rotY or 0
	desc.transparency = desc.transparency or 0
	desc.material = desc.material or "SmoothPlastic"
	desc.anchored = true
	desc.canCollide = desc.category == "deck" or desc.category == "gate" or desc.category == "lantern" or desc.category == "pedestal"
	return desc
end

local function block(name: string, category: string, x: number, y: number, z: number, sx: number, sy: number, sz: number, color: string, opts: any?): any
	local d = { name = name, category = category, shape = "Block", pos = { x = x, y = y, z = z }, size = { x = sx, y = sy, z = sz }, color = color }
	if opts then for k, v in pairs(opts) do d[k] = v end end
	return part(d)
end

local function cyl(name: string, category: string, x: number, yBottom: number, z: number, rBottom: number, rTop: number, h: number, color: string, opts: any?): any
	local d = {
		name = name, category = category, shape = "Cylinder",
		pos = { x = x, y = yBottom + h / 2, z = z },
		size = { x = math.max(rBottom, rTop) * 2, y = h, z = math.max(rBottom, rTop) * 2 },
		rBottom = rBottom, rTop = rTop, height = h, color = color,
	}
	if opts then for k, v in pairs(opts) do d[k] = v end end
	return part(d)
end

local function torus(name: string, category: string, x: number, y: number, z: number, R: number, tube: number, color: string, axis: string?, arcDeg: number?, opts: any?): any
	local d = { name = name, category = category, shape = "Torus", pos = { x = x, y = y, z = z }, radius = R, tube = tube, axis = axis or "y", arcDeg = arcDeg or 360, color = color }
	if opts then for k, v in pairs(opts) do d[k] = v end end
	return part(d)
end

local function ball(name: string, category: string, x: number, y: number, z: number, d: number, color: string, opts: any?): any
	local desc = { name = name, category = category, shape = "Ball", pos = { x = x, y = y, z = z }, size = { x = d, y = d, z = d }, color = color }
	if opts then for k, v in pairs(opts) do desc[k] = v end end
	return part(desc)
end

function AltarLayout.build(): any
	local P = AltarLayout.PALETTE
	local M = AltarLayout.META
	local parts = {}
	local function add(p) table.insert(parts, p) end

	-- floating island body
	add(cyl("IslandCore", "island", 0, -2.30, 0, 0.85, 3.45, 1.94, P.rock))
	add(cyl("IslandTip", "island", 0, -3.40, 0, 0.12, 0.85, 1.10, P.stone))

	-- three steps
	add(cyl("StepOuter", "deck", 0, -0.36, 0, 3.45, 3.45, 0.18, P.creamDim))
	add(cyl("StepMid", "deck", 0, -0.18, 0, 2.95, 2.95, 0.18, P.cream))
	add(cyl("StepInner", "deck", 0, 0.0, 0, 2.45, 2.45, 0.18, P.cream2))
	add(torus("TrimInner", "trim", 0, 0.175, 0, 2.45, 0.032, P.goldHi))
	add(torus("TrimMid", "trim", 0, -0.005, 0, 2.95, 0.028, P.gold))

	-- balustrade: 14 slim posts + teal glass panels + two gold rails
	local BR = M.railRadius
	local posts = M.posts
	for i = 1, posts do
		local a = (i - 0.5) / posts * math.pi * 2
		local x, z = math.cos(a) * BR, math.sin(a) * BR
		add(block("RailPost" .. i, "rail", x, 0.44, z, 0.10, 0.52, 0.10, P.cream2, { rotY = -math.deg(a) }))
		add(block("RailPostCap" .. i, "rail", x, 0.725, z, 0.15, 0.055, 0.15, P.goldHi, { rotY = -math.deg(a) }))
		local a2 = (i + 0.5) / posts * math.pi * 2
		local am = (a + a2) / 2
		local segLen = 2 * BR * math.sin(math.pi / posts) * 0.90
		add(block("RailGlass" .. i, "rail", math.cos(am) * BR, 0.45, math.sin(am) * BR, segLen, 0.34, 0.04, P.tealGlass, {
			rotY = -math.deg(am) + 90, transparency = 0.58, material = "Glass",
		}))
	end
	add(torus("RailTop", "rail", 0, 0.72, 0, BR, 0.030, P.goldHi))
	add(torus("RailBottom", "rail", 0, 0.20, 0, BR, 0.025, P.gold))

	-- inner dais, pedestal, bowl
	add(cyl("Dais", "pedestal", 0, 0.18, 0, 1.16, 1.16, 0.22, P.cream2))
	add(torus("DaisTrim", "trim", 0, 0.40, 0, 1.14, 0.034, P.goldHi))
	add(cyl("DaisCap", "pedestal", 0, 0.40, 0, 0.95, 0.95, 0.07, P.cream))
	add(cyl("PedestalShaft", "pedestal", 0, 0.47, 0, 0.47, 0.40, 0.40, P.cream2))
	add(torus("PedestalBand", "trim", 0, 0.64, 0, 0.445, 0.038, P.gold))
	add(cyl("AltarBowl", "pedestal", 0, 0.87, 0, 0.48, 0.80, 0.16, P.cream2))
	add(torus("AltarLip", "trim", 0, 1.03, 0, 0.80, 0.046, P.goldHi))
	add(cyl("AltarGlowPlate", "pedestal", 0, 0.86, 0, 0.46, 0.46, 0.03, P.teal, { material = "Neon" }))

	-- six lantern pillars (rear arc + sides)
	for i, deg in ipairs(M.lanternAngles) do
		local a = math.rad(deg)
		local x, z = math.cos(a) * M.lanternRadius, math.sin(a) * M.lanternRadius
		add(block("LanternBase" .. i, "lantern", x, 0.26, z, 0.26, 0.16, 0.26, P.cream, { rotY = -deg }))
		add(block("LanternBaseCap" .. i, "lantern", x, 0.355, z, 0.18, 0.05, 0.18, P.goldHi, { rotY = -deg }))
		add(cyl("LanternShaft" .. i, "lantern", x, 0.37, z, 0.065, 0.055, 1.15, P.cream2))
		add(block("LanternTopCap" .. i, "lantern", x, 1.55, z, 0.15, 0.055, 0.15, P.goldHi, { rotY = -deg }))
		add(ball("LanternLamp" .. i, "lantern", x, 1.70, z, 0.19, P.lamp, { material = "Neon", lightRange = 14, lightBrightness = 2.2 }))
	end

	-- shrine gate arch behind the relic (-Z)
	local GX, GZ = M.gateX, M.gateZ
	for _, sx in ipairs({ -1, 1 }) do
		local side = if sx < 0 then "L" else "R"
		add(block("GateBase" .. side, "gate", sx * GX, 0.27, GZ, 0.34, 0.16, 0.34, P.cream))
		add(block("GatePillar" .. side, "gate", sx * GX, 1.39, GZ, 0.22, 2.42, 0.22, P.cream2))
		add(block("GateBand" .. side, "gate", sx * GX, 0.46, GZ, 0.28, 0.055, 0.28, P.goldHi))
		add(block("GateCapital" .. side, "gate", sx * GX, 2.56, GZ, 0.28, 0.08, 0.28, P.goldHi))
		add(block("GateGlass" .. side, "gate", sx * GX, 1.45, GZ + 0.125, 0.08, 1.65, 0.03, P.tealGlass, { transparency = 0.5, material = "Glass" }))
	end
	add(torus("GateArch", "gate", 0, 2.70, GZ, GX, 0.085, P.goldHi, "z", 180))
	add(torus("GateArchInner", "gate", 0, 2.70, GZ, GX - 0.22, 0.038, P.teal, "z", 180, { material = "Neon" }))
	add(ball("GateKeystone", "gate", 0, 2.70 + GX + 0.15, GZ, 0.27, P.lamp, { material = "Neon", lightRange = 12, lightBrightness = 2.0 }))

	-- backdrop floating islands (non-colliding, far)
	for i, isl in ipairs(M.islands) do
		add(cyl("SkyIslandBody" .. i, "backdrop", isl.x, isl.y - 1.1 * isl.s, isl.z, 0.12 * isl.s, 1.9 * isl.s, 1.1 * isl.s, P.rock))
		add(cyl("SkyIslandDeck" .. i, "backdrop", isl.x, isl.y, isl.z, 1.9 * isl.s, 1.9 * isl.s, 0.20 * isl.s, P.cream))
		add(ball("SkyIslandSpire" .. i, "backdrop", isl.x, isl.y + 0.5 * isl.s, isl.z, 0.9 * isl.s, P.cream2))
	end

	local counts = {}
	for _, p in ipairs(parts) do
		counts[p.category] = (counts[p.category] or 0) + 1
		counts["shape:" .. p.shape] = (counts["shape:" .. p.shape] or 0) + 1
	end

	return {
		parts = parts,
		counts = counts,
		meta = M,
		palette = P,
		partCount = #parts,
	}
end

-- Sum of light sources (lanterns + keystone) for the client's PointLights.
function AltarLayout.lights(layout: any): { { [string]: any } }
	local out = {}
	for _, p in ipairs(layout.parts) do
		if p.lightRange then
			table.insert(out, { name = p.name, pos = p.pos, range = p.lightRange, brightness = p.lightBrightness, color = p.color })
		end
	end
	return out
end

return AltarLayout
