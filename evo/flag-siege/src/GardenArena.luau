-- EVO FlagSiege v3 — grand curved oval "Sky Stadium" dressing (visual overlay only, built into
-- Workspace.GardenArena). Reference: the Unite-style sky-stadium concept art (oval cream travertine
-- promenade, curved turquoise-glass parapet with gold crest caps and marble pillars, monumental
-- arched sanctuary gates at the Blue (-X) and Amber (+X) ends, a sweeping curved marble amphitheater
-- on the north arc fed by carved aqueduct waterfall outlets, tiered emerald sky-garden terraces with
-- fluffy multi-cluster trees, and a floating rock hull under the whole bowl).
--
-- Geometry model: one superellipse oval around the rectangular playable court (|x| <= 69, |z| <= 37):
--   |x/a|^n + |z/b|^n = 1  with a = 110, b = 66, n = 2.35
-- Everything is placed on a 36-sector (10 degree) polar grid as ring segments (boxes aligned to the
-- chord, inset from the oval boundary along the inward normal). This module NEVER touches
-- Workspace.SiegeStage (347 parts) or the gameplay rules.
--
-- Hard constraints kept by construction:
--  * every garden part is Anchored, CanCollide/CanTouch/CanQuery false and Smooth-surfaced;
--  * every part's AABB lies strictly outside the playable court box |x|<=69, |z|<=37 (legalBox()
--    rejects a segment before it is created, so an illegal sliver can never be emitted);
--  * every part whose AABB starts on the +Z camera side (z0 > 37) stays at or below
--    MAX_TOP_CAMERA_SIDE (3.2) studs so the chase / lobby camera is never blocked;
--  * only trees, hedges and boulders cast a shadow (mobile GPU budget MAX_SHADOW_CASTERS).
--
-- Groups:
--   OvalWall    curved travertine parapet base + translucent teal glass band + gold crest rail,
--               gold posts with glowing ball caps, marble pillars with gold finials on the stand.
--   Concourse   travertine promenade ring with concentric gold + cyan inlay bands, the inner deck
--               slabs that close every gap between the court and the oval, and the floating hull
--               (stone face + stepped rock bands under the bowl).
--   SkyGardens  tiered emerald terraces (TerraceA/B rings with moss-stone curbs), wing garden beds
--               with the reeds, south + corner beds, fluffy multi-cluster trees, hedge banks, stone
--               lantern posts, pastel flower clusters and boulders.
--   Gates       monumental segmental arches at x = +-96: stepped plinths, twin fluted pillars, gold
--               capitals, 9-voussoir arch, gold keystone + finial gem, 10-segment glowing core ring,
--               plus gold-capped gate piers closing the parapet gap beside the crystal sanctuary.
--   Grandstand  sweeping curved 4-tier marble amphitheater on the north arc (sectors 220..320): solid
--               tiers, gold nosing rails, colourful spectators, podium terrace + lawn, the carved
--               aqueduct front wall with three arched waterfall outlets and teal glass alcoves, and
--               blue / amber / gold awning banners on the back wall.
--   TerrainBase pedestals under every visible outer BlenderTerrain placement (8 tree islands, 2 outer
--               reed islands via BlenderTerrain.plan(), sky-city keels); the two crystal peaks and the
--               six inner reed clumps now stand inside the stadium on the sanctuary deck / wing beds.
local GardenArena = {}

GardenArena.FOLDER = "GardenArena"
GardenArena.GROUPS = { "OvalWall", "Concourse", "SkyGardens", "Gates", "Grandstand", "TerrainBase" }
GardenArena.COURT = { x = 69, z = 37 }
GardenArena.OVAL = { a = 110, b = 66, n = 2.35 }
GardenArena.SEG = 36 -- 10 degree sectors, sector k spans [10k, 10k + 10] degrees
GardenArena.MAX_TOP = 12.4 -- tallest garden part top (gate finial gem / stand pillar finial)
GardenArena.MAX_TOP_CAMERA_SIDE = 3.2 -- nothing on the +Z camera side rises above this
GardenArena.MAX_SHADOW_CASTERS = 110 -- mobile GPU budget for CastShadow=true garden parts

-- Sector maps (k = 0..35).
GardenArena.STAND_FIRST = 22 -- north amphitheater arc: sectors 22..31 = 220..320 degrees
GardenArena.STAND_LAST = 31
GardenArena.WALL_GAP = { [35] = true, [0] = true, [17] = true, [18] = true } -- gate openings at x = +-96..110
GardenArena.GATE_ZONE = { [34] = true, [35] = true, [0] = true, [1] = true, [16] = true, [17] = true, [18] = true, [19] = true }
GardenArena.TERRACE_A = { 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 20, 21, 32, 33 }
GardenArena.TERRACE_B = { 2, 5, 6, 7, 8, 9, 10, 11, 12, 15, 20, 32, 33 }
GardenArena.POST_BOUNDARIES = { 20, 40, 60, 80, 100, 120, 140, 160, 200, 340 } -- gold post + cap
GardenArena.PILLAR_BOUNDARIES = { 220, 240, 260, 280, 300, 320 } -- marble pillar on the stand
GardenArena.SKIRT_SECTORS = { 33, 34, 35, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20 }

-- Palette — warm ivory travertine, royal gold, turquoise glass, emerald gardens.
GardenArena.STONE_LIGHT = "F3E4C4"
GardenArena.STONE = "E7D2A8"
GardenArena.STONE_MID = "D8BF96"
GardenArena.STONE_DARK = "B08C63"
GardenArena.SKIRT = "C9A87C"
GardenArena.MARBLE = "F6EBD2"
GardenArena.GOLD = "F0C14B"
GardenArena.GOLD_BRIGHT = "FFD45E"
GardenArena.GOLD_DEEP = "D9A23C"
GardenArena.TEAL = "2CD7E8"
GardenArena.TEAL_DEEP = "1B9FC0"
GardenArena.WATER = "6FD8FF"
GardenArena.BLUE = "4EE6FF"
GardenArena.AMBER = "FF9B63"
GardenArena.GRASS = "3E9838"
GardenArena.GRASS_LIGHT = "55B14A"
GardenArena.GRASS_DARK = "37883A"
GardenArena.HEDGE = "2A7C3C"
GardenArena.HEDGE_LIGHT = "3F9A4C"
GardenArena.TRUNK = "8A5A36"
GardenArena.TRUNK_LIGHT = "A36F45"
GardenArena.TRUNK_DARK = "6B452A"
GardenArena.CANOPY = "3A9342"
GardenArena.CANOPY_LIGHT = "5CBB52"
GardenArena.CANOPY_DEEP = "2B783A"
GardenArena.CANOPY_SUN = "82C446"
GardenArena.CANOPY_ALT = "4FA84A"
GardenArena.ROCK = "7D726B"
GardenArena.ROCK_DARK = "5B5250"
GardenArena.ROCK_BLUE = "8FA3C8"
GardenArena.ROCK_BLUE_DARK = "7B8FB5"
GardenArena.DIRT = "8A6A4B"
GardenArena.FLOWER_HEX = { "FF8FB1", "FFE066", "FFFFFF", "C084FC", "FF9B63", "7BD8FF", "FFB3D1" }
GardenArena.SPECTATORS = { "FF6B6B", "FFD45E", "4EE6FF", "7BE495", "C084FC", "FF9B63", "F472B6", "FFFFFF" }
GardenArena.BANNERS = { "2F7BFF", "FFC93C", "FF8A3D", "FFC93C", "2F7BFF" }

-- Key dimensions (studs).
GardenArena.WALL = { baseBottom = 0.42, baseH = 0.60, glassH = 1.25, crestH = 0.24, standBottom = 8.70 }
GardenArena.PROMENADE = { inner = 0.40, outer = 5.40, top = 0.50 }
GardenArena.INLAY_GOLD = { inner = 1.55, outer = 1.85, top = 0.535 }
GardenArena.INLAY_CYAN = { inner = 3.95, outer = 4.25, top = 0.535 }
GardenArena.TERRACE_A_BAND = { inner = 5.60, outer = 13.00, top = 0.95, curbTop = 1.06 }
GardenArena.TERRACE_B_BAND = { inner = 13.35, outer = 21.00, top = 1.35, curbTop = 1.46 }
GardenArena.GATE = { x = 96, plinth = { 0.62, 1.04, 1.44 }, legZ = 14.2, span = 13.0, spring = 5.60, rise = 4.5, ringY = 8.15, ringR = 2.7, pierX = 104, pierZ = 15.5 }
GardenArena.STAND = {
	podiumTop = 4.98, podiumEdgeZ = -45.0, wallZ = -43.9, wallDepth = 2.6, wallX = 62, wallTop = 5.02,
	tiers = { { 8.60, 10.90, 5.78 }, { 6.30, 8.60, 6.76 }, { 4.00, 6.30, 7.74 }, { 0.55, 4.00, 8.72 } },
	outlets = { -46, 0, 46 }, alcoves = { -54, -23, 23, 54 }, banners = { 235, 250, 265, 280, 295 },
	lawnInset = 11.30, lawnGap = 0.40, spectators = { 2, 3, 4 },
}
GardenArena.WING_BED = { x = { 79.2, 93.0 }, z = { -27.0, 27.0 }, top = 0.80, innerX = { 82.0, 90.0 }, innerZ = { -10.0, 10.0 }, innerTop = 1.10 }
GardenArena.TREES = {
	-- wing beds (far, north half of each wing so the +Z chase camera stays clear)
	{ x = 83.6, z = -19.0, s = 1.05, gy = 0.80, v = 1 },
	{ x = 89.2, z = -7.6, s = 0.90, gy = 1.10, v = 2 },
	-- NW / NE shoulder terraces (ring placed, gy = TerraceA top)
	{ phi = 215, inset = 9.2, s = 1.00, gy = 0.95, v = 2 },
	{ phi = 206, inset = 9.4, s = 0.86, gy = 0.95, v = 1 },
}
GardenArena.HEDGES = {
	-- south bed (camera side, kept low)
	{ x = -30, z = 43.9, s = 1.00, gy = 0.95 },
	{ x = 0, z = 44.1, s = 1.05, gy = 0.95 },
	{ x = 30, z = 43.9, s = 1.00, gy = 0.95 },
	-- wing beds near half (camera side of the wing, low)
	{ x = 84.0, z = 20.5, s = 0.95, gy = 0.80 },
	{ x = 90.5, z = 14.0, s = 0.85, gy = 0.80 },
	-- corner beds NW / NE
	{ x = 68.5, z = -45.6, s = 0.95, gy = 0.95 },
	{ x = 55.0, z = -44.0, s = 0.90, gy = 0.95 },
	-- south terrace ring A (phi, inset 9.3, gy 0.95) + south forecourt edge
	{ phi = 58, inset = 9.3, s = 0.90, gy = 0.95 },
	{ phi = 78, inset = 9.3, s = 0.95, gy = 0.95 },
	{ phi = 102, inset = 9.3, s = 0.95, gy = 0.95 },
	{ phi = 122, inset = 9.3, s = 0.90, gy = 0.95 },
	-- south terrace ring B (inset 17, gy 1.35): low hedge bank
	{ phi = 62, inset = 17.2, s = 0.85, gy = 1.35 },
	{ phi = 74, inset = 17.2, s = 0.85, gy = 1.35 },
	{ phi = 86, inset = 17.2, s = 0.85, gy = 1.35 },
	{ phi = 94, inset = 17.2, s = 0.85, gy = 1.35 },
	{ phi = 106, inset = 17.2, s = 0.85, gy = 1.35 },
	{ phi = 118, inset = 17.2, s = 0.85, gy = 1.35 },
	-- NW / NE shoulder terraces (ring A inset 9.3)
	{ phi = 206, inset = 9.3, s = 0.90, gy = 0.95 },
	{ phi = 214, inset = 9.3, s = 0.90, gy = 0.95 },
	{ phi = 326, inset = 9.3, s = 0.90, gy = 0.95 },
	{ phi = 334, inset = 9.3, s = 0.90, gy = 0.95 },
}
GardenArena.FLOWERS = {
	{ x = -44, z = 43.4, f = 1 }, { x = -15, z = 43.7, f = 2 }, { x = 15, z = 43.7, f = 5 }, { x = 44, z = 43.4, f = 3 },
	{ x = 81.0, z = 15.5, f = 4 }, { x = 88.0, z = 23.0, f = 2 }, { x = 91.5, z = 4.0, f = 6 }, { x = 80.5, z = -6.0, f = 1 },
	{ x = 66.0, z = -43.5, f = 3 }, { x = 72.0, z = -47.5, f = 5 },
	-- south terrace ring A (gy 0.95)
	{ phi = 48, inset = 9.4, f = 6, gy = 0.95 }, { phi = 68, inset = 9.4, f = 2, gy = 0.95 }, { phi = 88, inset = 9.4, f = 4, gy = 0.95 },
	{ phi = 112, inset = 9.4, f = 1, gy = 0.95 }, { phi = 132, inset = 9.4, f = 5, gy = 0.95 },
	-- south terrace ring B (gy 1.35)
	{ phi = 56, inset = 17.4, f = 3, gy = 1.35 }, { phi = 80, inset = 17.4, f = 6, gy = 1.35 }, { phi = 100, inset = 17.4, f = 2, gy = 1.35 }, { phi = 124, inset = 17.4, f = 4, gy = 1.35 },
	-- shoulders
	{ phi = 202, inset = 9.4, f = 2, gy = 0.95 }, { phi = 218, inset = 9.4, f = 5, gy = 0.95 },
	{ phi = 322, inset = 9.4, f = 1, gy = 0.95 }, { phi = 338, inset = 9.4, f = 3, gy = 0.95 },
}
-- Low grass tufts: single soft ellipsoid mounds scattered along the terrace rings.
GardenArena.TUFTS = {
	{ phi = 46, inset = 7.2, s = 1.0, gy = 0.95 }, { phi = 64, inset = 11.2, s = 0.9, gy = 0.95 }, { phi = 84, inset = 7.4, s = 1.0, gy = 0.95 },
	{ phi = 98, inset = 11.0, s = 0.95, gy = 0.95 }, { phi = 116, inset = 7.4, s = 1.0, gy = 0.95 }, { phi = 134, inset = 11.2, s = 0.9, gy = 0.95 },
	{ phi = 70, inset = 21.6, s = 0.9, gy = 0.42 }, { phi = 90, inset = 21.8, s = 0.95, gy = 0.42 }, { phi = 110, inset = 21.6, s = 0.9, gy = 0.42 },
	{ phi = 52, inset = 15.0, s = 0.85, gy = 1.35 }, { phi = 128, inset = 15.0, s = 0.85, gy = 1.35 },
}
GardenArena.LANTERNS = {
	{ x = 96, z = 23.5 }, { x = 96, z = -23.5 },
}
GardenArena.BOULDERS = {
	{ x = 91.2, z = -21.5, s = 0.9, gy = 0.80, yaw = 20 },
	{ x = 80.6, z = -10.5, s = 0.8, gy = 0.80, yaw = -30 },
	{ x = -8.0, z = 45.0, s = 0.9, gy = 0.95, yaw = 15 },
	{ x = 60.0, z = -47.5, s = 0.85, gy = 0.95, yaw = -20 },
}

-- Terrain pedestal footprints per mesh index (radii/heights in studs at mesh scale 1).
GardenArena.PEDESTAL = {
	[49] = { collar = 3.9, collarH = 0.55, collarHex = "58B947", soil = 3.2, soilH = 0.75, rock = { { 2.1, 0.8 }, { 1.1, 0.75 }, { 0.45, 0.7 } }, lift = 0.10 },
	[48] = { collar = 4.2, collarH = 0.55, collarHex = "8A6A4B", soil = 3.1, soilH = 0.8, rock = { { 1.9, 0.8 }, { 0.9, 0.7 }, { 0.35, 0.6 } }, lift = -0.05 },
	[52] = { sky = true, rock = { { 7.5, 1.6 }, { 4.5, 1.4 }, { 2.2, 1.2 } }, bottom = -4.7, lift = 1.2 },
}

-- Expected part counts per name (sum = TOTAL) — filled from an actual build run; build.luau and
-- test_graphics_polish.luau assert these exact numbers.
GardenArena.COUNTS = {
	AqAlcove = 4, AqAlcoveTrim = 8, AqArch = 12, AqBasin = 3, AqEmblem = 3, AqJamb = 6, AqLip = 3, AqWater = 3, AqueductCoping = 1, AqueductWall = 1,
	Banner = 5, BannerPole = 5, Boulder = 16, CornerBed = 4, Deck = 8, FlowerLeaf = 46, FlowerPetal = 46, GateArch = 18, GateCapital = 4, GateCore = 2,
	GateDeck = 2, GateGem = 2, GateKey = 2, GatePier = 4, GatePierCap = 4, GatePierOrb = 4, GatePillar = 8, GatePlinth = 6, GateRing = 20, GateTrim = 18,
	GrassTuft = 22, Hedge = 94, InlayCyan = 36, InlayGold = 36, IslandCollar = 8, IslandRock = 16, IslandRockTip = 8, IslandSoil = 8, LanternCap = 4,
	LanternLight = 4, LanternPost = 4, PodiumLawn = 10, PodiumTile = 10, Promenade = 36, SkirtFace = 36, SkirtKeel = 8, SkirtRock = 44, SkyKeel = 15,
	SouthBed = 1, Spectator = 30, StandCapital = 6, StandFinial = 6, StandPillar = 6, StandRail = 40, StandTier = 40, TerraceA = 18, TerraceB = 12,
	TerraceCurb = 30, TreeCanopy = 56, TreeTrunk = 24, WallBase = 32, WallCap = 10, WallCrest = 32, WallGlass = 32, WallPost = 10, WingBed = 2,
	WingBedTop = 2, WingCurb = 2,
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
	local NEON, METAL, GLASS, PLASTIC, MARBLE, SLATE = E.Material.Neon, E.Material.Metal, E.Material.Glass, E.Material.SmoothPlastic, E.Material.Marble, E.Material.Slate

	local A_, B_, N_ = P.OVAL.a, P.OVAL.b, P.OVAL.n
	local EPS = 0.08

	-- Superellipse radius at polar angle phi (degrees).
	local function ovalR(phi)
		local r = math.rad(phi)
		local cc, ss = math.abs(math.cos(r)), math.abs(math.sin(r))
		local e = 1 / N_
		return ((cc / A_) ^ N_ + (ss / B_) ^ N_ + 1e-12) ^ (-e)
	end

	-- Point on the oval pushed `inset` studs inward along the normal; also returns the inward unit normal.
	local function ovalPt(phi, inset)
		local r = math.rad(phi)
		local rr = ovalR(phi)
		local x, z = rr * math.cos(r), rr * math.sin(r)
		local gx = (x >= 0 and 1 or -1) * (math.abs(x) / A_) ^ (N_ - 1) / A_
		local gz = (z >= 0 and 1 or -1) * (math.abs(z) / B_) ^ (N_ - 1) / B_
		local l = math.sqrt(gx * gx + gz * gz) + 1e-12
		local nx, nz = -gx / l, -gz / l
		inset = inset or 0
		return x + nx * inset, z + nz * inset, nx, nz
	end

	-- AABB test: a box centred (xc, zc) with yaw (radians, robux CFrame.Angles(0, yaw, 0)) and size
	-- (len along local X, dep along local Z) must lie strictly outside the playable court box.
	local function legalBox(xc, zc, yaw, len, dep)
		local cs, sn = math.cos(yaw), math.sin(yaw)
		local hx, hz = len / 2, dep / 2
		local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				local lx, lz = sx * hx, sz * hz
				local wx = xc + lx * cs + lz * sn
				local wz = zc - lx * sn + lz * cs
				if wx < x0 then x0 = wx end
				if wx > x1 then x1 = wx end
				if wz < z0 then z0 = wz end
				if wz > z1 then z1 = wz end
			end
		end
		return x0 > 69 + EPS or x1 < -69 - EPS or z0 > 37 + EPS or z1 < -37 - EPS
	end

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

		-- Axis-aligned box whose top face sits at `top`.
		local function block(group, name, hex, cx, top, cz, sx, sy, sz, yawDeg, mat, glow, trans, refl, cast)
			return piece(group, name, hex, v(sx, sy, sz), c(cx, top - sy / 2, cz) * rot(0, yawDeg or 0, 0), nil, mat or PLASTIC, glow, trans, refl, cast)
		end

		-- Horizontal cylinder disc (axis Y): top surface at `top`.
		local function disc(group, name, hex, cx, top, cz, r, h, mat, glow, trans, refl, cast)
			return piece(group, name, hex, v(h, r * 2, r * 2), c(cx, top - h / 2, cz) * rot(0, 0, 90), "Cylinder", mat or PLASTIC, glow, trans, refl, cast)
		end

		-- Ring segment between polar angles phi1..phi2 at inset range [ia, ib]; top face at `top`.
		-- Returns nil when the segment's AABB would touch the playable court box.
		local function seg(group, name, hex, phi1, phi2, ia, ib, top, height, o)
			o = o or {}
			local im = (ia + ib) / 2
			local x1, z1 = ovalPt(phi1, im)
			local x2, z2 = ovalPt(phi2, im)
			local xc, zc = ovalPt((phi1 + phi2) / 2, im)
			local dx, dz = x2 - x1, z2 - z1
			local len = math.sqrt(dx * dx + dz * dz) + (o.overlap or 0.34)
			local yaw = math.atan2(-dz, dx)
			local dep = ib - ia
			if not legalBox(xc, zc, yaw, len, dep) then
				return nil
			end
			return piece(group, name, hex, v(len, height, dep), c(xc, top - height / 2, zc) * C.Angles(0, yaw, 0), nil, o.mat or PLASTIC, o.glow, o.trans, o.refl, o.cast)
		end

		local STAND = P.STAND
		local function isStand(k)
			return k >= P.STAND_FIRST and k <= P.STAND_LAST
		end
		local function sector(k)
			return k * 10, k * 10 + 10, k * 10 + 5
		end

		--============================================================ 1) OvalWall
		for k = 0, (P.SEG - 1) do
			if not P.WALL_GAP[k] then
				local p1, p2 = sector(k)
				local y0 = (isStand(k) and P.WALL.standBottom or P.WALL.baseBottom) + ((k % 2) * 0.014)
				local baseTop = y0 + P.WALL.baseH
				seg("OvalWall", "WallBase", P.STONE_LIGHT, p1, p2, -0.50, 0.50, baseTop, P.WALL.baseH, { mat = MARBLE })
				seg("OvalWall", "WallGlass", P.TEAL, p1, p2, -0.16, 0.16, baseTop + P.WALL.glassH, P.WALL.glassH, { mat = GLASS, glow = true, trans = 0.22, refl = 0.10, overlap = 0.20 })
				seg("OvalWall", "WallCrest", P.GOLD, p1, p2, -0.60, 0.60, baseTop + P.WALL.glassH + P.WALL.crestH, P.WALL.crestH, { mat = METAL, refl = 0.14, overlap = 0.30 })
			end
		end
		for _, phi in ipairs(P.POST_BOUNDARIES) do
			local x, z = ovalPt(phi, 0.0)
			piece("OvalWall", "WallPost", P.GOLD, v(0.52, 1.56, 0.58), c(x, 1.80, z), nil, METAL, false, nil, 0.14)
			piece("OvalWall", "WallCap", P.GOLD_BRIGHT, v(0.56, 0.56, 0.56), c(x, 2.82, z), "Ball", nil, true)
		end
		for _, phi in ipairs(P.PILLAR_BOUNDARIES) do
			local x, z = ovalPt(phi, 0.0)
			piece("OvalWall", "StandPillar", P.MARBLE, v(0.74, 2.46, 0.74), c(x, 9.86, z), nil, MARBLE, false, nil, 0.05)
			piece("OvalWall", "StandCapital", P.GOLD, v(1.00, 0.32, 1.00), c(x, 11.26, z), nil, METAL, false, nil, 0.14)
			piece("OvalWall", "StandFinial", P.GOLD_BRIGHT, v(0.62, 0.62, 0.62), c(x, 11.72, z), "Ball", nil, true)
		end

		--============================================================ 2) Concourse — promenade, inlays, decks
		for k = 0, (P.SEG - 1) do
			local p1, p2 = sector(k)
			local alt = (k % 2) * 0.016
			seg("Concourse", "Promenade", P.STONE_MID, p1, p2, P.PROMENADE.inner, P.PROMENADE.outer, P.PROMENADE.top + alt, 1.0, { mat = MARBLE, overlap = 0.30 })
			seg("Concourse", "InlayGold", P.GOLD_DEEP, p1, p2, P.INLAY_GOLD.inner, P.INLAY_GOLD.outer, P.INLAY_GOLD.top + alt, 0.06, { mat = METAL, refl = 0.14, overlap = 0.22, force = true })
			seg("Concourse", "InlayCyan", P.TEAL, p1, p2, P.INLAY_CYAN.inner, P.INLAY_CYAN.outer, P.INLAY_CYAN.top + alt, 0.06, { mat = NEON, glow = true, overlap = 0.22, force = true })
		end
		-- Inner deck slabs (close every gap between the court slab and the oval rings; tops below the rings).
		block("Concourse", "Deck", P.STONE, 0, 0.42, 48.5, 124, 1.2, 15) -- south (z 41..56)
		block("Concourse", "Deck", P.STONE_DARK, 0, 0.40, -48.5, 124, 1.2, 15) -- north (z -56..-41)
		block("Concourse", "Deck", P.STONE, 83.1, 0.42, 0, 19.8, 1.2, 81) -- east wing (x 73.2..93.0)
		block("Concourse", "Deck", P.STONE, -83.1, 0.42, 0, 19.8, 1.2, 81) -- west wing
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				block("Concourse", "Deck", P.STONE, sx * 69, 0.42, sz * 45.5, 14, 1.2, 9) -- corner decks
			end
			block("Concourse", "GateDeck", P.STONE_MID, sx * 88.6, 0.44, 0, 30.8, 1.2, 52) -- sanctuary plaza x 73.2..104, z +-26
		end

		--============================================================ 3) Gates (x = +-96)
		for _, sign in ipairs({ -1, 1 }) do
			local G = P.GATE
			local gx = sign * G.x
			local teamHex = sign < 0 and P.BLUE or P.AMBER
			-- stepped travertine plinth
			block("Gates", "GatePlinth", P.STONE_DARK, gx, 0.62, 0, 9.0, 0.62, 42, 0, MARBLE)
			block("Gates", "GatePlinth", P.STONE, gx, 1.04, 0, 7.6, 0.42, 38, 0, MARBLE)
			block("Gates", "GatePlinth", P.STONE_LIGHT, gx, 1.44, 0, 6.2, 0.40, 34, 0, MARBLE)
			-- twin fluted pillars per leg (vertical cylinders, axis Y) + gold capital
			for _, sz in ipairs({ -1, 1 }) do
				for _, ox in ipairs({ -1.05, 1.05 }) do
					piece("Gates", "GatePillar", P.MARBLE, v(3.96, 1.10, 1.10), c(gx + ox, 3.42, sz * G.legZ) * rot(0, 0, 90), "Cylinder", MARBLE, false, nil, 0.05)
				end
				piece("Gates", "GateCapital", P.GOLD, v(3.40, 0.46, 2.90), c(gx, 5.39, sz * G.legZ), nil, METAL, false, nil, 0.14)
			end
			-- segmental arch: 9 voussoirs in the Y-Z plane (rotation about X)
			local R_ = (G.span * G.span + G.rise * G.rise) / (2 * G.rise)
			local yc = G.spring + G.rise - R_
			local thS = math.deg(math.asin(G.span / R_))
			local step = 2 * thS / 9
			for j = 0, 8 do
				local th = -thS + (j + 0.5) * step
				local tr = math.rad(th)
				local py = yc + R_ * math.cos(tr)
				local pz = R_ * math.sin(tr)
				local len = R_ * math.rad(step) + 0.30
				piece("Gates", "GateArch", j % 2 == 0 and P.STONE_LIGHT or P.STONE, v(2.20, 1.12, len), c(gx, py, pz) * C.Angles(tr, 0, 0), nil, MARBLE, false, nil, 0.04)
			end
			for j = 0, 8 do
				local th = -thS + (j + 0.5) * step
				local tr = math.rad(th)
				local R2 = R_ + 0.78
				local py = yc + R2 * math.cos(tr)
				local pz = R2 * math.sin(tr)
				local len = R_ * math.rad(step) + 0.30
				piece("Gates", "GateTrim", P.GOLD, v(2.44, 0.34, len), c(gx, py, pz) * C.Angles(tr, 0, 0), nil, METAL, false, nil, 0.14)
			end
			piece("Gates", "GateKey", P.GOLD, v(2.62, 1.30, 1.62), c(gx, 10.62, 0), nil, METAL, false, nil, 0.14)
			piece("Gates", "GateGem", teamHex, v(0.90, 0.90, 0.90), c(gx, 11.32, 0), "Ball", nil, true)
			-- glowing core crystal ring (10 segments in the Y-Z plane) + gem
			local n = 10
			local chord = 2 * G.ringR * math.tan(math.pi / n) + 0.06
			for i = 0, n - 1 do
				local a = i * 360 / n
				local ar = math.rad(a)
				local py = G.ringY + G.ringR * math.cos(ar)
				local pz = G.ringR * math.sin(ar)
				piece("Gates", "GateRing", teamHex, v(0.24, 0.34, chord), c(gx, py, pz) * C.Angles(ar, 0, 0), nil, nil, true)
			end
			piece("Gates", "GateCore", teamHex, v(1.25, 1.25, 1.25), c(gx, G.ringY, 0), "Ball", nil, true)
			-- gate piers closing the parapet gap beside the crystal sanctuary
			for _, sz in ipairs({ -1, 1 }) do
				block("Gates", "GatePier", P.STONE_LIGHT, sign * G.pierX, 3.40, sz * G.pierZ, 6.0, 3.40, 6.0, 0, MARBLE)
				block("Gates", "GatePierCap", P.GOLD, sign * G.pierX, 3.82, sz * G.pierZ, 6.6, 0.42, 6.6, 0, METAL, false, nil, 0.14)
				piece("Gates", "GatePierOrb", teamHex, v(0.88, 0.88, 0.88), c(sign * (G.pierX - 0.4), 4.24, sz * (G.pierZ - 0.4)), "Ball", nil, true)
			end
		end

		--============================================================ 4) SkyGardens — terraces
		for _, k in ipairs(P.TERRACE_A) do
			local p1, p2 = sector(k)
			local alt = (k % 2) * 0.016
			seg("SkyGardens", "TerraceA", (k % 2 == 0) and P.GRASS or P.GRASS_LIGHT, p1, p2, P.TERRACE_A_BAND.inner, P.TERRACE_A_BAND.outer, P.TERRACE_A_BAND.top + alt, 0.62, { overlap = 0.30 })
			seg("SkyGardens", "TerraceCurb", P.STONE_LIGHT, p1, p2, P.TERRACE_A_BAND.inner, P.TERRACE_A_BAND.inner + 0.66, P.TERRACE_A_BAND.curbTop - 0.02 + alt, 0.28, { mat = MARBLE, overlap = 0.24 })
		end
		for _, k in ipairs(P.TERRACE_B) do
			local p1, p2 = sector(k)
			local alt = (k % 2) * 0.016
			seg("SkyGardens", "TerraceB", (k % 2 == 0) and P.GRASS_LIGHT or P.GRASS, p1, p2, P.TERRACE_B_BAND.inner, P.TERRACE_B_BAND.outer, P.TERRACE_B_BAND.top + alt, 0.55, { overlap = 0.30 })
			seg("SkyGardens", "TerraceCurb", P.STONE_LIGHT, p1, p2, P.TERRACE_B_BAND.inner, P.TERRACE_B_BAND.inner + 0.62, P.TERRACE_B_BAND.curbTop - 0.02 + alt, 0.26, { mat = MARBLE, overlap = 0.24 })
		end

		--============================================================ 5) SkyGardens — beds
		for _, sx in ipairs({ -1, 1 }) do
			local B = P.WING_BED
			local x0, x1 = sx * B.x[1], sx * B.x[2]
			if x0 > x1 then x0, x1 = x1, x0 end
			block("SkyGardens", "WingBed", P.GRASS, (x0 + x1) / 2, B.top, 0, x1 - x0, 0.60, B.z[2] - B.z[1])
			block("SkyGardens", "WingCurb", P.STONE_LIGHT, (sx > 0 and x0 + 0.3 or x1 - 0.3), B.top + 0.08, 0, 0.6, 0.26, B.z[2] - B.z[1], 0, MARBLE)
			local ix0, ix1 = sx * B.innerX[1], sx * B.innerX[2]
			if ix0 > ix1 then ix0, ix1 = ix1, ix0 end
			block("SkyGardens", "WingBedTop", P.GRASS_LIGHT, (ix0 + ix1) / 2, B.innerTop, 0, ix1 - ix0, 0.60, B.innerZ[2] - B.innerZ[1])
		end
		block("SkyGardens", "SouthBed", P.GRASS, 0, 0.95, 43.7, 100, 0.52, 3.4)
		for _, sx in ipairs({ -1, 1 }) do
			block("SkyGardens", "CornerBed", P.GRASS_LIGHT, sx * 68.5, 0.95, -45.4, 12, 0.52, 7.2)
			block("SkyGardens", "CornerBed", P.GRASS, sx * 68.6, 0.92, 43.2, 15.0, 0.50, 3.8)
		end

		--============================================================ 6) SkyGardens — props
		local function tree(x, gy, z, s, variant)
			local t = P.TRUNK
			piece("SkyGardens", "TreeTrunk", t, v(0.95 * s, 1.60 * s, 0.95 * s), c(x, gy + 0.80 * s, z), nil, PLASTIC, false, nil, nil, true)
			piece("SkyGardens", "TreeTrunk", P.TRUNK_LIGHT, v(0.76 * s, 1.50 * s, 0.76 * s), c(x + 0.08 * s, gy + 2.20 * s, z - 0.06 * s) * rot(0, 18, 0), nil, PLASTIC, false, nil, nil, false)
			piece("SkyGardens", "TreeTrunk", P.TRUNK_DARK, v(0.56 * s, 1.30 * s, 0.56 * s), c(x - 0.10 * s, gy + 3.35 * s, z + 0.05 * s) * rot(0, -14, 0), nil, PLASTIC, false, nil, nil, false)
			local main = variant == 2 and P.CANOPY_ALT or P.CANOPY
			local cy = gy + 5.3 * s
			local puffs = {
				{ 0.0 * s, 0.0 * s, 0.0 * s, 4.5 * s, 3.7 * s, 4.3 * s, main, true },
				{ -1.65 * s, -0.45 * s, 0.55 * s, 3.2 * s, 2.6 * s, 3.0 * s, P.CANOPY_LIGHT, false },
				{ 1.55 * s, 0.60 * s, -0.40 * s, 3.3 * s, 2.8 * s, 3.1 * s, P.CANOPY_LIGHT, false },
				{ 0.55 * s, 0.10 * s, 1.70 * s, 2.9 * s, 2.4 * s, 2.7 * s, P.CANOPY_DEEP, true },
				{ -1.25 * s, 0.95 * s, -1.20 * s, 2.8 * s, 2.4 * s, 2.6 * s, P.CANOPY_DEEP, false },
				{ 0.25 * s, 1.75 * s, 0.15 * s, 2.7 * s, 2.2 * s, 2.6 * s, P.CANOPY_SUN, false },
				{ -0.35 * s, -1.10 * s, -1.35 * s, 2.4 * s, 2.0 * s, 2.3 * s, P.CANOPY_DEEP, false },
			}
			for _, q in ipairs(puffs) do
				piece("SkyGardens", "TreeCanopy", q[7], v(q[4], q[5], q[6]), c(x + q[1], cy + q[2], z + q[3]), "Ball", nil, false, nil, nil, q[8])
			end
		end
		local function hedge(x, gy, z, s, yawDeg)
			piece("SkyGardens", "Hedge", P.HEDGE, v(3.3 * s, 2.25 * s, 3.0 * s), c(x, gy + 0.95 * s, z) * rot(0, yawDeg or 0, 0), "Ball", nil, false, nil, nil, true)
			piece("SkyGardens", "Hedge", P.HEDGE_LIGHT, v(2.1 * s, 1.55 * s, 1.9 * s), c(x + 1.05 * s, gy + 1.35 * s, z + 0.45 * s), "Ball", nil, false, nil, nil, false)
		end
		local function flower(x, gy, z, hue)
			piece("SkyGardens", "FlowerLeaf", P.HEDGE, v(1.05, 0.5, 1.0), c(x, gy + 0.22, z), "Ball", nil, false, nil, nil, false)
			piece("SkyGardens", "FlowerPetal", hue, v(0.86, 0.58, 0.82), c(x + 0.12, gy + 0.52, z - 0.08), "Ball", nil, true)
		end
		local function boulder(x, gy, z, s, yawDeg)
			piece("SkyGardens", "Boulder", P.ROCK, v(2.8 * s, 2.0 * s, 2.2 * s), c(x, gy + 0.8 * s, z) * rot(0, yawDeg or 0, 0) * rot(0, 0, 8), "Ball", SLATE, false, nil, nil, true)
			piece("SkyGardens", "Boulder", P.STONE_MID, v(1.5 * s, 1.1 * s, 1.3 * s), c(x + 1.5 * s, gy + 0.45 * s, z + 0.85 * s) * rot(0, (yawDeg or 0) + 30, 0), "Ball", SLATE, false, nil, nil, false)
		end

		for _, sx in ipairs({ -1, 1 }) do
			for _, t in ipairs(P.TREES) do
				if t.x then
					tree(sx * t.x, t.gy, t.z, t.s, sx < 0 and (3 - t.v) or t.v)
				else
					local tx, tz = ovalPt(t.phi, t.inset)
					tree(sx * tx, t.gy, tz, t.s, sx < 0 and (3 - t.v) or t.v)
				end
			end
		end
		local function spot(e)
			if e.phi then
				local ex, ez = ovalPt(e.phi, e.inset)
				return ex, ez
			end
			return e.x, e.z
		end
		for _, sx in ipairs({ -1, 1 }) do
			for _, h in ipairs(P.HEDGES) do
				local hx, hz = spot(h)
				hedge(sx * hx, h.gy, hz, h.s, sx * 15)
			end
		end
		for _, sx in ipairs({ -1, 1 }) do
			for _, fl in ipairs(P.FLOWERS) do
				local fx, fz = spot(fl)
				flower(sx * fx, fl.gy or 0.95, fz, P.FLOWER_HEX[fl.f])
			end
		end
		for _, sx in ipairs({ -1, 1 }) do
			for _, tf in ipairs(P.TUFTS) do
				local tx, tz = spot(tf)
				piece("SkyGardens", "GrassTuft", P.GRASS_LIGHT, v(1.9 * tf.s, 1.15 * tf.s, 1.7 * tf.s), c(sx * tx, tf.gy + 0.35 * tf.s, tz), "Ball", nil, false)
			end
		end
		for _, sx in ipairs({ -1, 1 }) do
			for _, b in ipairs(P.BOULDERS) do
				boulder(sx * b.x, b.gy, b.z, b.s, sx * b.yaw)
			end
		end
		for _, l in ipairs(P.LANTERNS) do
			for _, sx in ipairs({ -1, 1 }) do
				local lx = sx * l.x
				block("SkyGardens", "LanternPost", P.STONE_LIGHT, lx, 1.96, l.z, 0.56, 1.52, 0.56, 0, MARBLE)
				piece("SkyGardens", "LanternLight", P.GOLD_BRIGHT, v(0.78, 0.52, 0.78), c(lx, 2.22, l.z), nil, nil, true)
				piece("SkyGardens", "LanternCap", P.GOLD, v(0.46, 0.46, 0.46), c(lx, 2.72, l.z), "Ball", nil, false, nil, 0.14)
			end
		end

		--============================================================ 7) Grandstand (north arc, sectors 22..31)
		local function podiumUOut(phiC)
			local _, z0, _, nz = ovalPt(phiC, 0)
			if nz < 0.2 then
				return nil
			end
			local u = (STAND.podiumEdgeZ - z0) / nz
			if u < 12.4 then
				return nil
			end
			return u
		end
		-- aqueduct front wall + gold coping
		block("Grandstand", "AqueductWall", P.STONE, 0, STAND.wallTop, STAND.wallZ, STAND.wallX * 2, 4.82, STAND.wallDepth, 0, MARBLE)
		block("Grandstand", "AqueductCoping", P.GOLD, 0, STAND.wallTop + 0.30, STAND.wallZ, STAND.wallX * 2 + 0.6, 0.30, STAND.wallDepth + 0.4, 0, METAL, false, nil, 0.14)
		for k = P.STAND_FIRST, P.STAND_LAST do
			local p1, p2, pc = sector(k)
			local alt = (k % 2) * 0.014
			-- podium terrace tile + lawn
			local uo = podiumUOut(pc)
			if uo then
				seg("Grandstand", "PodiumTile", P.STONE, p1, p2, 10.9, uo, STAND.podiumTop + alt, STAND.podiumTop - 0.20, { mat = MARBLE, overlap = 0.40, force = true })
				local li, lo = STAND.lawnInset, uo - STAND.lawnGap
				if lo - li >= 1.2 then
					seg("Grandstand", "PodiumLawn", (k % 2 == 0) and P.GRASS or P.GRASS_LIGHT, p1, p2, li, lo, STAND.podiumTop + 0.10 + alt, 0.30, { overlap = 0.30, force = true })
				end
			end
			-- 4 solid tiers (front-first order in STAND.tiers)
			for ti, tr in ipairs(STAND.tiers) do
				local top = tr[3]
				seg("Grandstand", "StandTier", (ti % 2 == 1) and P.STONE_LIGHT or P.STONE_MID, p1, p2, tr[1] - 0.06, tr[2] + 0.06, top + alt, top - 0.30, { mat = MARBLE, overlap = 0.34 })
				-- crisp gold nosing rail on the front top edge of every tier
				seg("Grandstand", "StandRail", P.GOLD, p1, p2, tr[2] - 0.02, tr[2] + 0.30, top + 0.07 + alt, 0.12, { mat = METAL, refl = 0.14, overlap = 0.30 })
			end
			-- colourful spectators
			for _, ti in ipairs(STAND.spectators) do
				local tr = STAND.tiers[ti]
				local sx, sz = ovalPt(pc, (tr[1] + tr[2]) / 2)
				local hue = P.SPECTATORS[((k * 3 + ti * 5) % #P.SPECTATORS) + 1]
				piece("Grandstand", "Spectator", hue, v(1.40, 1.80, 1.20), c(sx, tr[3] + 0.55, sz), "Ball", nil, false)
			end
		end
		-- podium garden bushes
		for _, k in ipairs({ 23, 25, 27, 29, 31 }) do
			local pc = k * 10 + 5
			local uo = podiumUOut(pc)
			if uo then
				local bx, bz = ovalPt(pc, 11.3 + 0.55 * (uo - 11.7))
				hedge(bx, STAND.podiumTop + 0.10, bz, 0.72, k * 11)
			end
		end
		-- three arched aqueduct waterfall outlets (frame the SolarisRim cascade clusters at x = -46, 0, 46)
		for _, X in ipairs(STAND.outlets) do
			for _, s in ipairs({ -1, 1 }) do
				block("Grandstand", "AqJamb", P.STONE_LIGHT, X + s * 3.6, 4.90, -42.1, 1.0, 4.50, 3.0, 0, MARBLE)
			end
			block("Grandstand", "AqLip", P.STONE_LIGHT, X, 5.15, -41.9, 8.8, 0.55, 3.4, 0, MARBLE)
			do -- rounded arch head over the waterfall outlet (4 voussoirs, X-Y plane)
				local R_, cy_, n_ = 3.30, 1.30, 4
				local thMax = 50
				local step = 2 * thMax / n_
				for j = 0, n_ - 1 do
					local th = -thMax + (j + 0.5) * step
					local tr_ = math.rad(th)
					local len_ = R_ * math.rad(step) + 0.22
					piece("Grandstand", "AqArch", P.STONE_LIGHT, v(len_, 0.56, 0.60), c(X + R_ * math.sin(tr_), cy_ + R_ * math.cos(tr_), -41.62) * C.Angles(0, 0, -tr_), nil, MARBLE, false, nil, 0.04)
				end
			end
			piece("Grandstand", "AqEmblem", P.GOLD_BRIGHT, v(0.62, 0.62, 0.62), c(X, 4.86, -40.08), "Ball", nil, true)
			block("Grandstand", "AqBasin", P.STONE_DARK, X, 1.02, -42.2, 7.8, 0.62, 3.2, 0, MARBLE)
			disc("Grandstand", "AqWater", P.WATER, X, 1.06, -41.4, 1.95, 0.05, GLASS, true, 0.32, 0.10)
		end
		-- recessed teal glass alcoves between the outlets
		for _, X in ipairs(STAND.alcoves) do
			block("Grandstand", "AqAlcove", P.TEAL, X, 3.90, -42.52, 4.4, 2.70, 0.22, 0, GLASS, true, 0.30, 0.10)
			block("Grandstand", "AqAlcoveTrim", P.GOLD, X, 4.10, -42.50, 5.0, 0.30, 0.42, 0, METAL, false, nil, 0.14)
			block("Grandstand", "AqAlcoveTrim", P.GOLD, X, 1.20, -42.50, 5.0, 0.26, 0.42, 0, METAL, false, nil, 0.14)
		end
		-- awning banners on the back wall
		for bi, phi in ipairs(STAND.banners) do
			seg("Grandstand", "BannerPole", P.GOLD_DEEP, phi - 1.6, phi + 1.6, 0.44, 0.76, 10.52, 0.14, { mat = METAL, refl = 0.14 })
			seg("Grandstand", "Banner", P.BANNERS[bi], phi - 1.3, phi + 1.3, 0.52, 0.68, 10.44, 1.46, {})
		end

		--============================================================ 8) Hull skirt (floating bowl underside)
		for k = 0, (P.SEG - 1) do
			local p1, p2 = sector(k)
			local alt = (k % 2) * 0.014
			seg("Concourse", "SkirtFace", P.SKIRT, p1, p2, -1.3, 1.8, 0.46, 3.56, { overlap = 0.34 })
		end
		local skirtSet = {}
		for _, k in ipairs(P.SKIRT_SECTORS) do
			skirtSet[k] = true
		end
		for k = 0, (P.SEG - 1) do
			if skirtSet[k] then
				local p1, p2 = sector(k)
				seg("Concourse", "SkirtRock", P.ROCK_DARK, p1, p2, 1.5, 10.5, -3.02, 3.0, { mat = SLATE, overlap = 0.34 })
				seg("Concourse", "SkirtRock", P.ROCK, p1, p2, 10.0, 21.0, -6.05, 3.1, { mat = SLATE, overlap = 0.34 })
				seg("Concourse", "SkirtKeel", P.ROCK_DARK, p1, p2, 20.5, 30.0, -9.20, 3.2, { mat = SLATE, overlap = 0.34 })
			end
		end

		--============================================================ 9) TerrainBase pedestals (visible outer placements only)
		do
			local plan = terrainPlan or {}
			for _, row in ipairs(plan) do
				local mid, x, y, z, s = row[1], row[2], row[3], row[4], row[6]
				-- inside the oval bowl footprint (below the decks) or hidden behind the stadium: skip
				local inside = (math.abs(x) / (A_ + 4)) ^ N_ + (math.abs(z) / (B_ + 4)) ^ N_ < 1.0
				if not inside then
					local spec = P.PEDESTAL[mid]
					if spec then
						if spec.sky then
							local top = y + spec.bottom * s + spec.lift * s
							for i, rk in ipairs(spec.rock) do
								disc("TerrainBase", "SkyKeel", i == 1 and P.ROCK_BLUE or P.ROCK_BLUE_DARK, x, top, z, rk[1] * s, rk[2] * s, SLATE)
								top -= rk[2] * s - 0.08
							end
						else
							local top = y + spec.lift * s + spec.collarH * s
							disc("TerrainBase", "IslandCollar", spec.collarHex, x, top, z, spec.collar * s, spec.collarH * s)
							top -= spec.collarH * s - 0.03
							disc("TerrainBase", "IslandSoil", P.DIRT, x, top, z, spec.soil * s, spec.soilH * s)
							top -= spec.soilH * s - 0.05
							for i, rk in ipairs(spec.rock) do
								disc("TerrainBase", i == #spec.rock and "IslandRockTip" or "IslandRock", i % 2 == 0 and P.ROCK_DARK or P.ROCK, x, top, z, rk[1] * s, rk[2] * s, SLATE)
								top -= rk[2] * s - 0.05
							end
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
