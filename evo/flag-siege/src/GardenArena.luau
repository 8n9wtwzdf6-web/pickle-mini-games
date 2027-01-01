-- Warm cream / lush green garden arena dressing for FlagSiege (visual overlay only, built into
-- Workspace.GardenArena). Reference: the Unite-style warm cream court with a gold-trimmed + glowing teal
-- glass rim wall, rounded bushes, tall grass, flowers, round leafy trees, warm boulders, a stadium
-- grandstand with colourful spectators, and floating garden islands grounding every outer terrain piece.
--
-- Nothing here collides, touches, blocks queries/raycasts or is placed inside the playable court
-- (|x| <= 69, |z| <= 37). Workspace.SiegeStage (347 parts) is untouched by this module; the court floor
-- colourway itself is recoloured in build.luau. Every garden part is Anchored with
-- CanCollide/CanTouch/CanQuery false; only leafy trees, bushes and boulders cast a shadow, and every
-- part on the +Z camera side (z > 37) stays below 3 studs so the chase / lobby camera is never blocked.
--
-- 1) RimWall (122 parts): gold cap rails on the side/end rims, 42 gold posts + 42 glowing gold ball caps
--    and 34 translucent teal glass panels between them — the chamfered gold + teal glass arena wall.
-- 2) Garden: east/west garden lawns (2 terraces each) with grassy top, soil layer and a tapered rock
--    underside (floating-island keel); a south foreground verge + two corner beds; grass ledge strips
--    behind the north rim and in front of the south rim; 6 waterfall pond pads under the side cascades;
--    leafy trees, bushes, tall grass clumps, flower tufts and warm boulders.
-- 3) Grandstand: a stylised stadium island at the far north-east (80, -69) facing the court with a
--    gold-trimmed teal glass front, 4 rising stone tiers, 48 colourful spectator dots, a neon score
--    screen, gold corner towers and two flanking trees.
-- 4) TerrainBase: tapered soil + rock island pedestals directly under every outer Blender terrain
--    placement (reeds Mesh49, crystals Mesh50/51, tree islands Mesh48), root keels + bushes on the
--    floating crags Mesh53 and bluish rock keels under the distant sky cities Mesh52, so nothing
--    floats in empty air. The 36 terrain placements themselves are unchanged (BlenderTerrain.plan()).
local GardenArena = {}

GardenArena.FOLDER = "GardenArena"
GardenArena.GROUPS = { "RimWall", "Garden", "Grandstand", "TerrainBase" }
GardenArena.COURT = { x = 69, z = 37 }
GardenArena.MAX_TOP = 9.5 -- tallest garden part top (largest tree canopy ~9.3 above the lawn)
GardenArena.MAX_TOP_CAMERA_SIDE = 3.2 -- nothing on the +Z camera side rises above this
GardenArena.MAX_SHADOW_CASTERS = 90 -- mobile GPU budget for garden CastShadow=true parts

-- Palette (warm Unite garden colours).
GardenArena.GOLD = "F0C14B"
GardenArena.GOLD_BRIGHT = "FFD45E"
GardenArena.TEAL = "2CD7E8"
GardenArena.GRASS = "4FAF43"
GardenArena.GRASS_LIGHT = "61BE4F"
GardenArena.GRASS_DARK = "3A8F3C"
GardenArena.DIRT = "8A6A4B"
GardenArena.ROCK = "7D726B"
GardenArena.ROCK_DARK = "5E5552"
GardenArena.TRUNK = "8A5A36"
GardenArena.CANOPY = "3F9B46"
GardenArena.CANOPY_LIGHT = "5BBE52"
GardenArena.CANOPY_GOLD = "6DBF45"
GardenArena.BUSH = "47A64F"
GardenArena.BUSH_LIGHT = "62BE58"
GardenArena.BUSH_DARK = "2F8440"
GardenArena.BLADE = "389A46"
GardenArena.BLADE_LIGHT = "57B852"
GardenArena.BLADE_DARK = "287738"
GardenArena.BOULDER = "8B7F95"
GardenArena.BOULDER_LIGHT = "A79CAB"
GardenArena.STAND_STONE = "C9A87C"
GardenArena.STAND_STONE_LIGHT = "DCC09A"
GardenArena.STAND_STONE_DARK = "B08C62"
GardenArena.POND_TEAL = "2CD7E8"
GardenArena.SKY_ROCK = "8FA3C8"
GardenArena.SKY_ROCK_DARK = "7B8FB5"
GardenArena.FLOWERS = { "FF8FB1", "FFE066", "FFFFFF", "C084FC", "FF9B63", "7BD8FF" }
GardenArena.SPECTATORS = { "FF6B6B", "FFD45E", "4EE6FF", "7BE495", "C084FC", "FF9B63", "F472B6", "FFFFFF" }

-- Rim wall geometry.
GardenArena.RIM = {
	sideZ = 39.2, endX = 71.6, top = 0.65, railLift = 0.11, railY = 0.22,
	postY = 1.27, postW = 0.62, postH = 1.3, capY = 2.10, capSize = 0.92,
	endPostW = 0.56, endPostZ = { -33, -22, -11, 0, 11, 22, 33 },
	cornerW = 0.82, cornerH = 1.75, cornerY = 1.47, cornerCapY = 2.60, cornerCap = 1.06,
	panelW = 9.6, panelH = 1.0, panelY = 1.37, panelT = 0.26,
	sidePosts = { -66, -54, -42, -30, -18, -6, 6, 18, 30, 42, 54, 66 },
	sidePanels = { -60, -48, -36, -24, -12, 0, 12, 24, 36, 48, 60 },
	endPanels = { -27.5, -16.5, -5.5, 5.5, 16.5, 27.5 },
}

-- Garden lawns.
GardenArena.LAWN = {
	east = { { x = 104, z = 2, r = 34, top = -0.28 }, { x = 124, z = 8, r = 24, top = -0.34 } },
	west = { { x = -104, z = 2, r = 34, top = -0.28 }, { x = -124, z = 8, r = 24, top = -0.34 } },
	south = { z = 46.2, len = 100, depth = 9.6, top = -0.28, endR = 4.5 },
	corner = { x = 58, z = 47.4, r = 7, top = -0.34 },
	vergeZ = 41.5,
	vergeLen = 140,
	vergeTop = -0.28,
	vergeThick = 0.34,
}
GardenArena.POND = { x = 77.0, z = { -30, -18, -6 }, r = 3.0, top = 0.80 }
GardenArena.GRANDSTAND = { x = 80, z = -69, yaw = -49, islandR = 13.4, top = 0.30, tiers = 4, seatsPerTier = 12 }

-- Trees: { x (east/west sign applied), z, scale, canopy variant }.
GardenArena.TREES = {
	{ x = 96, z = -14, s = 1.2, v = 1 }, { x = 132, z = -8, s = 1.3, v = 2 }, { x = 142, z = 16, s = 1.15, v = 1 },
	{ x = 114, z = 32, s = 1.3, v = 2 }, { x = 90, z = 28, s = 1.15, v = 1 }, { x = 128, z = 20, s = 1.25, v = 1 },
	{ x = 118, z = -16, s = 1.15, v = 2 },
}
-- Bushes: { x, z, s, yaw, flower index }.
GardenArena.BUSHES = {
	side = {
		{ x = 90, z = -4, s = 1.0, yaw = 20, f = 1 }, { x = 86, z = 10, s = 0.9, yaw = -15, f = 2 },
		{ x = 112, z = 20, s = 1.1, yaw = 35, f = 5 }, { x = 126, z = -12, s = 0.95, yaw = -30, f = 4 },
		{ x = 98, z = 18, s = 1.0, yaw = 12, f = 3 }, { x = 134, z = 4, s = 0.95, yaw = -24, f = 6 },
	},
	south = { { x = -34, z = 44.8, s = 1.0, yaw = 10, f = 2 }, { x = 2, z = 49.2, s = 1.05, yaw = -20, f = 1 }, { x = 36, z = 45.2, s = 0.95, yaw = 25, f = 6 } },
	corner = { { x = -58, z = 47.4, s = 1.0, yaw = 15, f = 3 }, { x = 58, z = 47.4, s = 1.0, yaw = -15, f = 5 } },
}
GardenArena.GRASS_CLUMPS = {
	side = { { x = 84, z = 10, s = 1.0 }, { x = 92, z = -26, s = 1.1 }, { x = 100, z = 24, s = 1.0 }, { x = 124, z = -14, s = 0.95 }, { x = 134, z = 24, s = 1.05 }, { x = 144, z = -4, s = 1.0 } },
	south = { { x = -30, z = 44.5, s = 0.95 }, { x = 28, z = 49.5, s = 0.95 } },
	corner = { { x = -59, z = 43.6, s = 0.9 }, { x = 59, z = 43.6, s = 0.9 } },
}
GardenArena.FLOWER_TUFTS = {
	side = { { x = 88, z = -12, f = 1 }, { x = 108, z = 10, f = 2 }, { x = 120, z = 28, f = 5 }, { x = 136, z = 14, f = 4 }, { x = 98, z = 30, f = 3 }, { x = 116, z = 4, f = 2 }, { x = 140, z = 22, f = 3 } },
	south = { { x = -12, z = 44.6, f = 1 }, { x = 44, z = 50.0, f = 2 } },
	corner = { { x = -54, z = 50.2, f = 5 }, { x = 54, z = 50.2, f = 1 } },
}
GardenArena.BOULDERS = {
	{ x = 86, z = 14, s = 1.0, yaw = 10 }, { x = 116, z = -20, s = 1.1, yaw = -25 }, { x = 142, z = 2, s = 0.9, yaw = 40 }, { x = 106, z = 34, s = 1.0, yaw = -10 },
}
GardenArena.VERGE_TUFTS = { -60, -30, -14, 14, 30, 60 }

-- Terrain pedestal footprints per mesh index (radii/heights in studs at mesh scale 1).
-- collar (grass / soil disc) -> soil -> rock -> rock -> rock tip.
GardenArena.PEDESTAL = {
	[49] = { collar = 3.9, collarH = 0.55, collarHex = "58B947", soil = 3.2, soilH = 0.75, rock = { { 2.1, 0.8 }, { 1.1, 0.75 }, { 0.45, 0.7 } }, lift = 0.10 },
	[48] = { collar = 4.2, collarH = 0.55, collarHex = "8A6A4B", soil = 3.1, soilH = 0.8, rock = { { 1.9, 0.8 }, { 0.9, 0.7 }, { 0.35, 0.6 } }, lift = -0.05 },
	[50] = { collar = 6.2, collarH = 0.6, collarHex = "58B947", soil = 5.3, soilH = 0.8, rock = { { 3.8, 0.9 }, { 2.3, 0.85 }, { 1.0, 0.8 } }, lift = 0.10 },
	[52] = { sky = true, rock = { { 7.5, 1.6 }, { 4.5, 1.4 }, { 2.2, 1.2 } }, bottom = -4.7, lift = 1.2 },
	[53] = { crag = true, rock = { { 2.6, 1.0 }, { 1.3, 0.9 }, { 0.5, 0.8 } }, bottom = -18.94, lift = 1.8 },
}
GardenArena.PEDESTAL[51] = GardenArena.PEDESTAL[50]

-- Expected part counts per name (sum = TOTAL) — filled after the builder was run once; tests and
-- build.luau assert these exact numbers.
GardenArena.COUNTS = {
	RimRail = 4, RimPost = 42, RimCap = 42, RimGlass = 34,
	Lawn = 4, LawnSoil = 4, LawnRock = 14, VergeBed = 18, Verge = 2, GrassTuft = 6,
	PondPad = 6, Pond = 6, PondRock = 18,
	TreeTrunk = 16, TreeCanopy = 48,
	Bush = 57, BushFlower = 19,
	GrassBlade = 64,
	FlowerLeaf = 18, FlowerPetal = 36,
	Boulder = 16,
	StandIsland = 6, StandDeck = 2, StandTrim = 3, StandTier = 5, StandGlass = 7, StandPost = 8, StandCap = 8,
	StandScreen = 1, Spectator = 48,
	IslandCollar = 18, IslandSoil = 18, IslandRock = 36, IslandRockTip = 18,
	CragKeel = 39, CragBush = 26, SkyKeel = 15,
}
GardenArena.TOTAL = 0
do
	local sum = 0
	for _, n in pairs(GardenArena.COUNTS) do
		sum += n
	end
	GardenArena.TOTAL = sum
end

return function(R)
	local V, C, I, E = R.Vector3, R.CFrame, R.Instance, R.Enum
	local v, c = V.new, C.new
	local function rot(x, y, z)
		return C.Angles(math.rad(x), math.rad(y), math.rad(z))
	end
	local P = table.clone(GardenArena)
	local NEON, METAL, GLASS, PLASTIC, SLATE = E.Material.Neon, E.Material.Metal, E.Material.Glass, E.Material.SmoothPlastic, E.Material.Slate

	function P.build(workspace, A, rules, terrainPlan)
		local folder = I.new("Folder")
		folder.Name = P.FOLDER
		folder.Parent = workspace
		local groups = {}
		for _, g in ipairs(P.GROUPS) do
			local f = I.new("Folder")
			f.Name = g
			f.Parent = folder
			groups[g] = f
		end
		local counts = {}
		local total = 0
		local function piece(group, name, hex, size, cf, shape, mat, glow, trans, refl, cast)
			local p = A.part(groups[group], name, hex, size, cf, shape, glow == true)
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.CastShadow = cast == true
			p.TopSurface = E.SurfaceType.Smooth
			p.BottomSurface = E.SurfaceType.Smooth
			if mat then p.Material = mat end
			if trans then p.Transparency = trans end
			if refl then p.Reflectance = refl end
			counts[name] = (counts[name] or 0) + 1
			total += 1
			return p
		end
		-- Horizontal cylinder disc (axis Y): top surface at `top`.
		local function disc(group, name, hex, cx, top, cz, r, h, mat, glow, trans, refl, cast)
			return piece(group, name, hex, v(h, r * 2, r * 2), c(cx, top - h / 2, cz) * rot(0, 0, 90), "Cylinder", mat or PLASTIC, glow, trans, refl, cast)
		end
		-- Axis-aligned box whose top face sits at `top`.
		local function block(group, name, hex, cx, top, cz, sx, sy, sz, yaw, mat, glow, trans, refl, cast)
			return piece(group, name, hex, v(sx, sy, sz), c(cx, top - sy / 2, cz) * rot(0, yaw or 0, 0), nil, mat or PLASTIC, glow, trans, refl, cast)
		end

		--======================================================== 1) RimWall
		local RIM = P.RIM
		for _, sign in ipairs({ -1, 1 }) do
			piece("RimWall", "RimRail", P.GOLD, v(142.4, 0.22, 0.62), c(0, RIM.top + RIM.railLift, RIM.sideZ * sign), nil, METAL, false, nil, 0.12)
			piece("RimWall", "RimRail", P.GOLD, v(0.62, 0.22, 76.4), c(RIM.endX * sign, RIM.top + RIM.railLift, 0), nil, METAL, false, nil, 0.12)
		end
		local function post(x, y, z, w, h, capSize, capY)
			piece("RimWall", "RimPost", P.GOLD, v(w, h, w), c(x, y, z), nil, METAL, false, nil, 0.14)
			piece("RimWall", "RimCap", P.GOLD_BRIGHT, v(capSize, capSize, capSize), c(x, capY, z), "Ball", nil, true, nil, nil, false)
		end
		for _, sign in ipairs({ -1, 1 }) do
			for _, x in ipairs(RIM.sidePosts) do
				post(x, RIM.postY, RIM.sideZ * sign, RIM.postW, RIM.postH, RIM.capSize, RIM.capY)
			end
			for _, z in ipairs(RIM.endPostZ) do
				post(RIM.endX * sign, RIM.postY, z, RIM.endPostW, RIM.postH, RIM.capSize, RIM.capY)
			end
			for _, x in ipairs(RIM.sidePanels) do
				piece("RimWall", "RimGlass", P.TEAL, v(RIM.panelW, RIM.panelH, RIM.panelT), c(x, RIM.panelY, RIM.sideZ * sign), nil, GLASS, true, 0.30, 0.10)
			end
			for _, z in ipairs(RIM.endPanels) do
				piece("RimWall", "RimGlass", P.TEAL, v(RIM.panelT, RIM.panelH, RIM.panelW), c(RIM.endX * sign, RIM.panelY, z), nil, GLASS, true, 0.30, 0.10)
			end
		end
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				post(RIM.endX * sx, RIM.cornerY, RIM.sideZ * sz, RIM.cornerW, RIM.cornerH, RIM.cornerCap, RIM.cornerCapY)
			end
		end

		--======================================================== 2) Lawns / verges / ponds
		for _, side in ipairs({ P.LAWN.east, P.LAWN.west }) do
			local a, b = side[1], side[2]
			disc("Garden", "Lawn", P.GRASS, a.x, a.top, a.z, a.r, 1.2)
			disc("Garden", "Lawn", P.GRASS_LIGHT, b.x, b.top, b.z, b.r, 1.2)
			disc("Garden", "LawnSoil", P.DIRT, a.x, a.top - 1.19, a.z, a.r - 3.0, 1.3)
			disc("Garden", "LawnSoil", P.DIRT, b.x, b.top - 1.19, b.z, b.r - 2.5, 1.3)
			disc("Garden", "LawnRock", P.ROCK, a.x, a.top - 2.49, a.z, 24, 1.1)
			disc("Garden", "LawnRock", P.ROCK, a.x, a.top - 3.59, a.z, 16, 1.1)
			disc("Garden", "LawnRock", P.ROCK_DARK, a.x, a.top - 4.69, a.z, 9, 0.9)
			disc("Garden", "LawnRock", P.ROCK_DARK, a.x, a.top - 5.59, a.z, 3.6, 0.8)
			disc("Garden", "LawnRock", P.ROCK, b.x, b.top - 2.49, b.z, 16.5, 1.0)
			disc("Garden", "LawnRock", P.ROCK_DARK, b.x, b.top - 3.49, b.z, 10, 1.0)
			disc("Garden", "LawnRock", P.ROCK_DARK, b.x, b.top - 4.49, b.z, 3.6, 0.8)
		end
		do
			local S = P.LAWN.south
			block("Garden", "VergeBed", P.GRASS, 0, S.top, S.z, S.len, 1.2, S.depth)
			for _, sx in ipairs({ -1, 1 }) do
				disc("Garden", "VergeBed", P.GRASS_LIGHT, sx * (S.len / 2), S.top, S.z, S.endR, 1.2)
			end
			block("Garden", "VergeBed", P.DIRT, 0, S.top - 1.19, S.z + 0.1, S.len - 10, 1.3, S.depth - 2)
			for _, sx in ipairs({ -1, 1 }) do
				disc("Garden", "VergeBed", P.DIRT, sx * (S.len / 2 - 0.5), S.top - 1.19, S.z, S.endR - 1.1, 1.3)
			end
			block("Garden", "VergeBed", P.ROCK, 0, S.top - 2.49, S.z + 0.2, 74, 1.1, 4.6)
			block("Garden", "VergeBed", P.ROCK_DARK, 0, S.top - 3.59, S.z + 0.3, 52, 1.0, 3.2)
			block("Garden", "VergeBed", P.ROCK_DARK, 0, S.top - 4.59, S.z + 0.4, 28, 0.9, 2.2)
			block("Garden", "VergeBed", P.ROCK_DARK, 0, S.top - 5.49, S.z + 0.45, 10, 0.8, 1.4)
			local Cn = P.LAWN.corner
			for _, sx in ipairs({ -1, 1 }) do
				disc("Garden", "VergeBed", P.GRASS_DARK, sx * Cn.x, Cn.top, Cn.z, Cn.r, 1.0)
				disc("Garden", "VergeBed", P.DIRT, sx * Cn.x, Cn.top - 0.99, Cn.z, Cn.r - 1.4, 1.2)
				disc("Garden", "VergeBed", P.ROCK, sx * Cn.x, Cn.top - 2.19, Cn.z, 3.8, 1.0)
				disc("Garden", "VergeBed", P.ROCK_DARK, sx * Cn.x, Cn.top - 3.19, Cn.z, 1.6, 0.8)
			end
		end
		for _, sign in ipairs({ -1, 1 }) do
			block("Garden", "Verge", P.GRASS_DARK, 0, P.LAWN.vergeTop, P.LAWN.vergeZ * sign, P.LAWN.vergeLen, P.LAWN.vergeThick, 1.0)
		end
		for _, x in ipairs(P.VERGE_TUFTS) do
			piece("Garden", "GrassTuft", P.GRASS_LIGHT, v(1.6, 0.75, 1.0), c(x, P.LAWN.vergeTop + 0.34, -P.LAWN.vergeZ), "Ball", nil, false, nil, nil, false)
		end
		for _, sx in ipairs({ -1, 1 }) do
			for _, z in ipairs(P.POND.z) do
				disc("Garden", "PondPad", P.GRASS, sx * P.POND.x, P.POND.top, z, P.POND.r, 0.55)
				disc("Garden", "Pond", P.POND_TEAL, sx * P.POND.x, P.POND.top + 0.05, z, P.POND.r - 0.8, 0.10, GLASS, true, 0.28, 0.15)
				disc("Garden", "PondRock", P.ROCK, sx * P.POND.x, P.POND.top - 0.54, z, 2.4, 0.75)
				disc("Garden", "PondRock", P.ROCK_DARK, sx * P.POND.x, P.POND.top - 1.29, z, 1.4, 0.75)
				disc("Garden", "PondRock", P.ROCK_DARK, sx * P.POND.x, P.POND.top - 2.04, z, 0.6, 0.7)
			end
		end

		--======================================================== 3) Garden props
		local function tree(x, gy, z, s, variant)
			piece("Garden", "TreeTrunk", P.TRUNK, v(0.66 * s, 3.6 * s, 0.66 * s), c(x, gy + 1.8 * s, z), nil, PLASTIC, false, nil, nil, true)
			local main = variant == 2 and P.CANOPY_GOLD or P.CANOPY
			piece("Garden", "TreeCanopy", main, v(4.6 * s, 4.0 * s, 4.6 * s), c(x, gy + 5.2 * s, z), "Ball", nil, false, nil, nil, true)
			piece("Garden", "TreeCanopy", P.CANOPY_LIGHT, v(3.1 * s, 2.7 * s, 3.1 * s), c(x - 1.35 * s, gy + 4.75 * s, z + 0.35 * s), "Ball", nil, false, nil, nil, false)
			piece("Garden", "TreeCanopy", P.CANOPY_LIGHT, v(3.3 * s, 2.9 * s, 3.3 * s), c(x + 1.15 * s, gy + 5.95 * s, z - 0.35 * s), "Ball", nil, false, nil, nil, false)
		end
		local function bush(x, gy, z, s, yaw, flowerHex)
			piece("Garden", "Bush", P.BUSH, v(3.2 * s, 2.3 * s, 3.0 * s), c(x, gy + 1.0 * s, z) * rot(0, yaw or 0, 0), "Ball", nil, false, nil, nil, true)
			piece("Garden", "Bush", P.BUSH_LIGHT, v(2.0 * s, 1.5 * s, 1.9 * s), c(x + 1.25 * s, gy + 0.72 * s, z + 0.35 * s), "Ball", nil, false, nil, nil, false)
			piece("Garden", "Bush", P.BUSH_DARK, v(1.6 * s, 1.2 * s, 1.5 * s), c(x - 0.95 * s, gy + 1.6 * s, z - 0.25 * s), "Ball", nil, false, nil, nil, false)
			piece("Garden", "BushFlower", flowerHex or P.FLOWERS[1], v(0.62 * s, 0.62 * s, 0.62 * s), c(x + 0.2 * s, gy + 2.0 * s, z + 0.95 * s), "Ball", nil, true, nil, nil, false)
		end
		local function grassClump(x, gy, z, s, yaw)
			local blades = {
				{ 0.0, 2.0, 0.0, -8, P.BLADE },
				{ 0.35, 2.5, 0.1, 10, P.BLADE_LIGHT },
				{ -0.35, 1.7, -0.15, -14, P.BLADE_DARK },
				{ 0.1, 2.8, -0.3, 12, P.BLADE_LIGHT },
			}
			for i, b in ipairs(blades) do
				local cf = c(x + b[1] * s, gy + b[2] * s / 2, z + b[3] * s) * rot(0, (yaw or 0) + i * 23, 0) * rot(0, 0, b[4])
				piece("Garden", "GrassBlade", b[5], v(0.42 * s, b[2] * s, 0.16 * s), cf, nil, PLASTIC, false, nil, nil, false)
			end
		end
		local function flowerTuft(x, gy, z, hue1, hue2)
			piece("Garden", "FlowerLeaf", P.BUSH_DARK, v(1.0, 0.5, 1.0), c(x, gy + 0.25, z), "Ball", nil, false, nil, nil, false)
			piece("Garden", "FlowerPetal", hue1, v(0.46, 0.46, 0.46), c(x + 0.28, gy + 0.55, z + 0.12), "Ball", nil, true, nil, nil, false)
			piece("Garden", "FlowerPetal", hue2, v(0.42, 0.42, 0.42), c(x - 0.22, gy + 0.52, z - 0.2), "Ball", nil, true, nil, nil, false)
		end
		local function boulder(x, gy, z, s, yaw)
			piece("Garden", "Boulder", P.BOULDER, v(2.9 * s, 2.1 * s, 2.3 * s), c(x, gy + 0.85 * s, z) * rot(0, yaw or 0, 0) * rot(0, 0, 8), "Ball", SLATE, false, nil, nil, true)
			piece("Garden", "Boulder", P.BOULDER_LIGHT, v(1.6 * s, 1.2 * s, 1.4 * s), c(x + 1.6 * s, gy + 0.5 * s, z + 0.9 * s) * rot(0, (yaw or 0) + 30, 0), "Ball", SLATE, false, nil, nil, true)
		end

		local LAWN_TOP = P.LAWN.east[1].top
		for _, sx in ipairs({ -1, 1 }) do
			for _, t in ipairs(P.TREES) do
				tree(sx * t.x, LAWN_TOP, t.z, t.s, t.v)
			end
			for _, b in ipairs(P.BUSHES.side) do
				bush(sx * b.x, LAWN_TOP, b.z, b.s * 1.1, sx * b.yaw, P.FLOWERS[b.f])
			end
			for _, g in ipairs(P.GRASS_CLUMPS.side) do
				grassClump(sx * g.x, LAWN_TOP, g.z, g.s, sx * 15)
			end
			for _, f in ipairs(P.FLOWER_TUFTS.side) do
				flowerTuft(sx * f.x, LAWN_TOP, f.z, P.FLOWERS[f.f], P.FLOWERS[(f.f % #P.FLOWERS) + 1])
			end
			for _, b in ipairs(P.BOULDERS) do
				boulder(sx * b.x, LAWN_TOP, b.z, b.s, sx * b.yaw)
			end
		end
		for _, b in ipairs(P.BUSHES.south) do
			bush(b.x, P.LAWN.south.top, b.z, b.s * 1.1, b.yaw, P.FLOWERS[b.f])
		end
		for _, g in ipairs(P.GRASS_CLUMPS.south) do
			grassClump(g.x, P.LAWN.south.top, g.z, g.s, 20)
		end
		for _, f in ipairs(P.FLOWER_TUFTS.south) do
			flowerTuft(f.x, P.LAWN.south.top, f.z, P.FLOWERS[f.f], P.FLOWERS[(f.f % #P.FLOWERS) + 1])
		end
		for _, b in ipairs(P.BUSHES.corner) do
			bush(b.x, P.LAWN.corner.top, b.z, b.s * 1.1, b.yaw, P.FLOWERS[b.f])
		end
		for _, g in ipairs(P.GRASS_CLUMPS.corner) do
			grassClump(g.x, P.LAWN.corner.top, g.z, g.s, -10)
		end
		for _, f in ipairs(P.FLOWER_TUFTS.corner) do
			flowerTuft(f.x, P.LAWN.corner.top, f.z, P.FLOWERS[f.f], P.FLOWERS[(f.f % #P.FLOWERS) + 1])
		end

		--======================================================== 4) Grandstand (far north-east island)
		do
			local G = P.GRANDSTAND
			disc("Grandstand", "StandIsland", P.GRASS, G.x, G.top, G.z, G.islandR, 1.0)
			disc("Grandstand", "StandIsland", P.DIRT, G.x, G.top - 0.99, G.z, G.islandR - 1.5, 1.2)
			disc("Grandstand", "StandIsland", P.ROCK, G.x, G.top - 2.19, G.z, 8.6, 1.1)
			disc("Grandstand", "StandIsland", P.ROCK, G.x, G.top - 3.29, G.z, 5.4, 1.0)
			disc("Grandstand", "StandIsland", P.ROCK_DARK, G.x, G.top - 4.29, G.z, 2.5, 0.9)
			disc("Grandstand", "StandIsland", P.ROCK_DARK, G.x, G.top - 5.19, G.z, 0.9, 0.8)
			local origin = c(G.x, G.top, G.z) * rot(0, G.yaw, 0)
			local function scf(lx, ly, lz, rx, ry, rz)
				return origin * c(lx, ly, lz) * rot(rx or 0, ry or 0, rz or 0)
			end
			local function spart(name, hex, size, lx, ly, lz, shape, mat, glow, trans, refl, cast)
				return piece("Grandstand", name, hex, size, scf(lx, ly, lz), shape, mat or PLASTIC, glow, trans, refl, cast)
			end
			spart("StandDeck", P.STAND_STONE, v(21, 1.0, 10.4), 0, 0.5, 0, nil, PLASTIC)
			spart("StandTrim", P.GOLD, v(21.4, 0.34, 0.4), 0, 0.86, 5.3, nil, METAL, false, nil, 0.14)
			for k = 0, G.tiers - 1 do
				spart("StandTier", k % 2 == 0 and P.STAND_STONE_LIGHT or P.STAND_STONE, v(20.2, 0.62, 1.7), 0, 1.0 + 0.31 + 0.62 * k, 3.3 - 1.6 * k, nil, PLASTIC)
			end
			spart("StandTier", P.STAND_STONE_DARK, v(20.8, 2.9, 1.7), 0, 2.45, -3.6, nil, PLASTIC)
			spart("StandDeck", P.STAND_STONE, v(21, 2.2, 0.7), 0, 3.1, -4.9, nil, PLASTIC)
			spart("StandTrim", P.GOLD, v(21.4, 0.3, 0.95), 0, 4.35, -4.9, nil, METAL, false, nil, 0.14)
			for _, lx in ipairs({ -8.2, -4.1, 0, 4.1, 8.2 }) do
				spart("StandGlass", P.TEAL, v(3.1, 1.0, 0.22), lx, 1.5, 5.28, nil, GLASS, true, 0.30, 0.10)
			end
			for _, lx in ipairs({ -10.2, -6.15, -2.03, 2.03, 6.15, 10.2 }) do
				spart("StandPost", P.GOLD, v(0.5, 1.5, 0.5), lx, 1.75, 5.3, nil, METAL, false, nil, 0.14)
				spart("StandCap", P.GOLD_BRIGHT, v(0.62, 0.62, 0.62), lx, 2.72, 5.3, "Ball", nil, true)
			end
			for _, lx in ipairs({ -10.4, 10.4 }) do
				spart("StandPost", P.GOLD, v(0.95, 3.2, 0.95), lx, 2.6, -4.9, nil, METAL, false, nil, 0.14)
				spart("StandCap", P.GOLD_BRIGHT, v(1.06, 1.06, 1.06), lx, 4.55, -4.9, "Ball", nil, true)
				spart("StandGlass", P.TEAL, v(0.8, 2.0, 0.3), lx, 2.9, -4.3, nil, GLASS, true, 0.30, 0.10)
			end
			spart("StandScreen", P.TEAL, v(5.4, 1.3, 0.16), 0, 2.9, -4.6, nil, NEON, true, 0.18)
			spart("StandTrim", P.GOLD, v(5.9, 0.2, 0.24), 0, 3.68, -4.6, nil, METAL)
			for k = 0, G.tiers - 1 do
				for i = 0, G.seatsPerTier - 1 do
					local lx = -7.7 + 1.4 * i
					local tone = P.SPECTATORS[((k * 5 + i) % #P.SPECTATORS) + 1]
					spart("Spectator", tone, v(0.62, 0.86, 0.58), lx, 1.0 + 0.62 * (k + 1) + 0.42, 3.3 - 1.6 * k - 0.2, "Ball", nil, false)
				end
			end
			local function standWorld(lx, ly, lz)
				local p = origin * c(lx, ly, lz)
				return p.Position.X, p.Position.Y, p.Position.Z
			end
			for _, lx in ipairs({ -12.9, 12.9 }) do
				local wx, wy, wz = standWorld(lx, 0.02, -0.6)
				tree(wx, wy, wz, 0.95, lx < 0 and 1 or 2)
			end
			for _, lx in ipairs({ -9.6, 9.6 }) do
				local wx, wy, wz = standWorld(lx, 0.02, 7.4)
				bush(wx, wy, wz, 0.95, lx < 0 and 25 or -25, P.FLOWERS[lx < 0 and 1 or 5])
			end
		end

		--======================================================== 5) TerrainBase pedestals
		do
			local plan = terrainPlan or {}
			for _, row in ipairs(plan) do
				local mid, x, y, z, s = row[1], row[2], row[3], row[4], row[6]
				local spec = P.PEDESTAL[mid]
				if spec then
					if spec.crag then
						-- Mesh53 FloatingCrag already carries its own tapered rocky underside (y-19..y);
						-- add a root keel under the lowest tip and garden bushes on its grassy top.
						local top = y + spec.bottom * s + spec.lift * s
						for _, rk in ipairs(spec.rock) do
							disc("TerrainBase", "CragKeel", P.ROCK_DARK, x, top, z, rk[1] * s, rk[2] * s)
							top -= rk[2] * s - 0.05
						end
						piece("TerrainBase", "CragBush", P.BUSH, v(2.4 * s, 1.7 * s, 2.4 * s), c(x, y + 0.8 * s, z), "Ball", nil, false, nil, nil, false)
						piece("TerrainBase", "CragBush", P.BUSH_LIGHT, v(1.5 * s, 1.1 * s, 1.5 * s), c(x + 1.3 * s, y + 0.55 * s, z + 0.8 * s), "Ball", nil, false, nil, nil, false)
					elseif spec.sky then
						-- Mesh52 SkyCity: distant floating city — bluish rock keel under its underside.
						local top = y + spec.bottom * s + spec.lift * s
						for i, rk in ipairs(spec.rock) do
							disc("TerrainBase", "SkyKeel", i == 1 and P.SKY_ROCK or P.SKY_ROCK_DARK, x, top, z, rk[1] * s, rk[2] * s)
							top -= rk[2] * s - 0.08
						end
					else
						-- Reeds / crystal / tree island: grass-or-soil collar, dirt layer and tapered rock keel.
						local top = y + spec.lift * s + spec.collarH * s
						disc("TerrainBase", "IslandCollar", spec.collarHex, x, top, z, spec.collar * s, spec.collarH * s)
						top -= spec.collarH * s - 0.03
						disc("TerrainBase", "IslandSoil", P.DIRT, x, top, z, spec.soil * s, spec.soilH * s)
						top -= spec.soilH * s - 0.05
						for i, rk in ipairs(spec.rock) do
							disc("TerrainBase", i == #spec.rock and "IslandRockTip" or "IslandRock", i % 2 == 0 and P.ROCK_DARK or P.ROCK, x, top, z, rk[1] * s, rk[2] * s)
							top -= rk[2] * s - 0.05
						end
					end
				end
			end
		end

		P.count = total
		P.COUNTS_RUNTIME = counts
		return folder, total
	end

	return P
end
