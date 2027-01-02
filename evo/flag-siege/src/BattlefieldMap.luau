-- EVO FlagSiege v4 — 「쌍둥이 계곡 · 3레인 협곡 전장」 battlefield dressing (visual overlay only, built into
-- Workspace.BattlefieldMap). Concept reference: downloads/evo-map-concept-2-classic-3lane.png — a
-- League of Legends Summoner's Rift inspired, left/right symmetric 3-lane MOBA battlefield that
-- replaces the v3 oval sky stadium (GardenArena.luau, removed).
--
-- Every part is decoration: Anchored, CanCollide/CanTouch/CanQuery false, Smooth-surfaced. The
-- playable court (|x| <= 69, |z| <= 37), the 347 SiegeStage parts, the 218 ArenaPolish floor parts,
-- SolarisRim / SolarisStreams / SolarisFoam, UniteVfx and the Siege 0.5 rules are never touched.
--
-- Layout (Roblox X = Blue(-) -> Amber(+), Z = North(-) -> South(+ foreground)):
--   Ground    three cobblestone lanes: Mid straight along z = 0, Top/Bot curved along |z| = 30.6 with
--             13.6-stud corner arcs; every lane sits on a dirt shoulder.
--   River     a central vertical turquoise river (x in [-6.6, 6.6]) split by the Flag Altar island;
--             mossy rock banks, boulders, ripples and stone bridges where the Top/Bot lanes cross.
--   Altar     the central golden Flag Altar at (0,0): three concentric stepped rings (outer step r16.85,
--             inner step r15.0, gold rim r14.62) with 8 gold braziers. Inside r < 14.3 nothing is built
--             here: the ArenaPolish medallion + rune ring (r <= 15.05) and the UniteVfx FlagPillar stay on top.
--   BossPits  two circular carved stone river pits, 180-degree point symmetric: North pit (3.2,-24.0)
--             for LUMION (cyan #2CD7E8), South pit (-3.2,24.0) for TERRAGON (orange #FF8A3D).
--   Citadels  twin elevated fortresses around the Blue (-61,0) and Amber (+61,0) cores: courtyard
--             floor, team inlay ring, raised dais, 4 corner towers with gold crowns and team gems,
--             3 banner-wall blocks + 2 banners on the outer edge, and 2 gate piers at the Mid exit.
--   Turrets   12 lane defense landmarks (2 per lane per team at |x| = 22 and 38): stone base + shaft,
--             gold collar + crown, glowing team orb + (v5) white-hot TurretCrystal core. The client
--             SkillVfx draws their team range auras and rotating scan beams.
--   Jungle    four forested quadrants between the lanes (quadrant-local u = |x|, v = |z|): 2x2 grass
--             patches, 3 mossy rock cliff clusters (C-shaped corridors / chokepoints), a dirt camp
--             clearing with two stones, 5 dark-green ambush bush clusters, 2 trees and 3 flower clumps.
--   Walls     outer fortress canyon wall on the north (top 3.1), the low south wall (top 2.4), four
--             curved corner wall arcs ending in corner bastions with team orbs, 8 backdrop pines
--             behind the north wall, and (v5) canyon corner dressing: CanyonTerrace ledges (8),
--             CanyonCliff rock stacks (12), extra CanyonRock (20) + CanyonGrass (12) + CanyonShrub
--             (12) and pine clusters (22 PineTrunk / 66 PineCanopy) wrapping all four slab corners.
--   TerrainBase pedestals under every visible outer BlenderTerrain (Mesh48/49 tree island & reeds,
--             Mesh52 sky city) placement so no distant Blender mesh floats in the air.
--
-- Constraints kept by construction (asserted in build.luau, test_graphics_polish and test_battlefield):
--  * every part's AABB stays inside the foundation slab |x| <= 74, |z| <= 41.5;
--  * the Flag Altar centre r < 15.0 is clear so ArenaPolish / UniteVfx / SiegeStage stay on top;
--  * +Z quarter-view sightline: nothing whose AABB starts at z > 10 rises above MAX_TOP_SOUTH (4.6)
--    and nothing starting at z > 33 rises above MAX_TOP_EDGE (3.2);
--  * only cliffs, trees, towers, turret shafts, pines and corner bastions cast shadows
--    (MAX_SHADOW_CASTERS mobile GPU budget).
local BattlefieldMap = {}

BattlefieldMap.FOLDER = "BattlefieldMap"
BattlefieldMap.GROUPS = { "Ground", "River", "Altar", "BossPits", "Citadels", "Turrets", "Jungle", "Walls", "TerrainBase" }
BattlefieldMap.COURT = { x = 69, z = 37 }
BattlefieldMap.BOUNDS = { x = 74, z = 41.5 }

-- Palette — warm Unite-style cream stone, emerald jungle, turquoise river, royal gold, team colours.
BattlefieldMap.STONE_LIGHT = "EFE0BE"
BattlefieldMap.STONE = "E7D2A8"
BattlefieldMap.STONE_MID = "D8BF96"
BattlefieldMap.STONE_DARK = "B08C63"
BattlefieldMap.COBBLE_A = "D8BE9A"
BattlefieldMap.COBBLE_B = "C6AC86"
BattlefieldMap.SHOULDER = "B39065"
BattlefieldMap.DIRT = "8A6A4B"
BattlefieldMap.GRASS = "4FA84A"
BattlefieldMap.GRASS_DARK = "3E9838"
BattlefieldMap.GRASS_LIGHT = "5FBB55"
BattlefieldMap.MOSS = "6FAF4A"
BattlefieldMap.HEDGE = "2A7C3C"
BattlefieldMap.BUSH = "1F6B33"
BattlefieldMap.BUSH_LIGHT = "2E8A40"
BattlefieldMap.BUSH_DEEP = "185A2C"
BattlefieldMap.ROCK = "B3A697"
BattlefieldMap.ROCK_DARK = "968A7C"
BattlefieldMap.ROCK_MOSS = "95A87D"
BattlefieldMap.ROCK_BLUE = "8FA3C8"
BattlefieldMap.ROCK_BLUE_DARK = "7B8FB5"
BattlefieldMap.TRUNK = "8A5A36"
BattlefieldMap.CANOPY = "3A9342"
BattlefieldMap.CANOPY_LIGHT = "5CBB52"
BattlefieldMap.CANOPY_DEEP = "2B783A"
BattlefieldMap.PINE = "2F7F45"
BattlefieldMap.PINE_DEEP = "236339"
BattlefieldMap.PINE_LIGHT = "3E9956"
BattlefieldMap.WATER = "4FD3F2"
BattlefieldMap.WATER_DEEP = "178AB0"
BattlefieldMap.WATER_POOL = "3EC6E8"
BattlefieldMap.RIPPLE = "D8FAFF"
BattlefieldMap.BUSH_TIP = "7ED957"
BattlefieldMap.GOLD = "F0C14B"
BattlefieldMap.GOLD_BRIGHT = "FFD45E"
BattlefieldMap.GOLD_DEEP = "D9A23C"
BattlefieldMap.BLUE = "4EE6FF"
BattlefieldMap.AMBER = "FF9B63"
BattlefieldMap.BLUE_STONE = "D6E2EC"
BattlefieldMap.AMBER_STONE = "F1E2C4"
BattlefieldMap.BLUE_BANNER = "2F7BFF"
BattlefieldMap.AMBER_BANNER = "FF8A3D"
BattlefieldMap.PIT_STONE = "A3AEB5"
BattlefieldMap.PIT_DEEP = "87949D"
BattlefieldMap.LUMION = "2CD7E8"
BattlefieldMap.TERRAGON = "FF8A3D"
BattlefieldMap.FLOWER_HEX = { "FF8FB1", "FFE066", "FFFFFF", "C084FC" }

-- Lane geometry (studs). Mid lane runs along z = 0 between the Flag Altar (r17.2) and the citadel court.
BattlefieldMap.LANE = {
	z = 30.6, -- Top (-30.6) / Bot (+30.6) straight lane centre
	straightHalf = 40, -- straight part spans x in [-40, 40]
	cornerR = 13.6, -- corner arc radius around (+-40, +-17)
	cornerCZ = 17,
	arcSteps = 7,
	sideWidth = 7.2,
	midWidth = 8.0,
	midStart = 17.0,
	midEnd = 52.0,
	shoulderWidth = 9.6,
	shoulderMidWidth = 10.4,
	shoulderArcWidth = 9.4,
}
BattlefieldMap.RIVER = { half = 7.2, outerZ = 36.8, innerZ = 15.2, bankX = 7.9 }
BattlefieldMap.ALTAR = {
	segments = 16,
	outerR = 16.85, outerW = 1.4, outerTop = 0.19,
	midR = 16.0, midW = 0.9, midTop = 0.24,
	rimR = 15.35, rimW = 0.5, rimTop = 0.30,
	brazierR = 16.85, brazierAngles = { 30, 60, 120, 150, 210, 240, 300, 330 },
	clearR = 15.0,
}
BattlefieldMap.PITS = {
	{ boss = "LUMION", x = 6.5, z = -21.5, r = 4.2, hex = "2CD7E8", rimTop = 1.02, rimH = 0.92 },
	{ boss = "TERRAGON", x = -6.5, z = 21.5, r = 4.2, hex = "FF8A3D", rimTop = 0.66, rimH = 0.56 },
}
BattlefieldMap.PIT = { segments = 16, rimW = 0.95, lipR = 0.52, lipW = 0.28, floorR = 4.05, poolR = 2.3, runeR = 3.1, runeSize = 0.44, floorTop = 0.15, poolTop = 0.17, runeTop = 0.195, runeCount = 8, crystalY = 0.9, crystalR = 0.75, crystalH = 1.3 }
BattlefieldMap.CITADEL = {
	coreX = 61, r = 12.5, floorTop = 0.14, ringR = 11.0, ringTop = 0.185, daisR = 7.0, daisTop = 0.17,
	towerR = 10.4, towerAngles = { 45, 135, 225, 315 }, towerTop = 3.1, crownTop = 3.45, gemY = 3.85,
	bannerRadius = 12.0, bannerAngles = { -32, 0, 32 }, bannerW = 1.3, bannerTop = 2.65,
	bannerHangR = 11.25, bannerHangAngles = { -16, 16 }, bannerHangTop = 2.4,
	gateX = 13.8, gateZ = 5.6,
}
BattlefieldMap.TURRET = {
	innerX = 22, outerX = 38, laneZ = { -30.6, 0, 30.6 },
	baseR = 1.65, baseTop = 0.62, shaftR = 0.95, shaftTop = 2.86, collarR = 1.14, collarTop = 3.1,
	crownTop = 3.46, orbY = 3.56,
}
-- Quadrant-local cliff clusters: centre (u,v), ring radius, rock angles, base height (north; south * 0.62).
BattlefieldMap.CLIFF = {
	{ u = 25.0, v = 17.0, r = 7.0, angles = { 20, 76, 132, 188, 244, 300 }, h = 1.9 },
	{ u = 39.0, v = 17.5, r = 5.0, angles = { 100, 160, 220, 280, 340 }, h = 1.7 },
	{ u = 15.0, v = 13.0, r = 3.6, angles = { 320, 20, 80, 140 }, h = 1.5 },
}
BattlefieldMap.CLIFF_ROCK_W = 1.5
BattlefieldMap.CAMP = { u = 25.0, v = 17.0, r = 3.4, top = 0.14 }
BattlefieldMap.BUSH_SPOTS = { { 18.4, 7.4 }, { 31.0, 7.4 }, { 15.0, 24.4 }, { 33.0, 24.2 }, { 10.2, 16.4 } }
BattlefieldMap.TREE_SPOTS = { { 35.0, 11.0 }, { 21.5, 8.8 } }
BattlefieldMap.FLOWER_SPOTS = { { 16.0, 22.8 }, { 29.6, 13.2 }, { 42.5, 12.6 } }
BattlefieldMap.JUNGLE = { uMin = 8.2, uMax = 48.6, vMin = 6.0, vMax = 26.9, northTree = 1.0, southTree = 0.62 }
BattlefieldMap.WALL = {
	straight = { half = 46, n = 12, z = 36.0, thick = 2.4, northTop = 3.1, northH = 3.0, southTop = 2.4, southH = 2.3 },
	arcR = 19.2, arcThick = 2.2, arcAngles = { -90, -70, -50, -30, -10, 10 }, arcTop = 3.0, southArcTop = 2.35,
	bastionR = 20.8, bastionTop = 3.6, bastionCapTop = 4.0, bastionOrbY = 4.28,
	pineX = { -60, -38, -24, -10, 10, 24, 38, 60 }, pineZ = -37.5,
}
BattlefieldMap.TERRAIN = { pedestals = { [48] = true, [49] = true, [52] = true }, slabX = 76, slabZ = 44 }
BattlefieldMap.PEDESTAL = {
	[49] = { collar = 3.9, collarH = 0.55, collarHex = "58B947", soil = 3.2, soilH = 0.75, rock = { { 2.1, 0.8 }, { 1.1, 0.75 }, { 0.45, 0.7 } }, lift = 0.10 },
	[48] = { collar = 4.2, collarH = 0.55, collarHex = "8A6A4B", soil = 3.1, soilH = 0.8, rock = { { 1.9, 0.8 }, { 0.9, 0.7 }, { 0.35, 0.6 } }, lift = -0.05 },
	[52] = { sky = true, rock = { { 7.5, 1.6 }, { 4.5, 1.4 }, { 2.2, 1.2 } }, bottom = -4.7, lift = 1.2 },
}

-- Sightline + height limits (asserted by the tests).
BattlefieldMap.MAX_TOP = 8.0 -- tallest battlefield part (backdrop pine top ~7.6)
BattlefieldMap.SOUTH_Z = 10 -- +Z foreground half: anything whose AABB starts beyond z = 10 ...
BattlefieldMap.MAX_TOP_SOUTH = 4.6 -- ... must stay at or below this
BattlefieldMap.EDGE_Z = 33 -- outer south wall zone ...
BattlefieldMap.MAX_TOP_EDGE = 3.2 -- ... must stay at or below this
BattlefieldMap.MAX_SHADOW_CASTERS = 128

-- Lane centreline segments {x1, z1, x2, z2, kind} — shared by build() and the tests (clearance audit).
function BattlefieldMap.laneSegments()
	local L = BattlefieldMap.LANE
	local segs = {}
	local function add(x1, z1, x2, z2, kind)
		segs[#segs + 1] = { x1, z1, x2, z2, kind }
	end
	for _, sx in ipairs({ -1, 1 }) do
		for i = 0, 4 do
			local xa = L.midStart + (L.midEnd - L.midStart) * i / 5
			local xb = L.midStart + (L.midEnd - L.midStart) * (i + 1) / 5
			add(sx * xa, 0, sx * xb, 0, "mid")
		end
	end
	for _, sz in ipairs({ -1, 1 }) do
		for i = 0, 9 do
			local xa = -L.straightHalf + i * (2 * L.straightHalf / 10)
			add(xa, sz * L.z, xa + 2 * L.straightHalf / 10, sz * L.z, "side")
		end
		local pts = {}
		for i = 0, L.arcSteps do
			local a = math.rad(sz * (90 - 118 * i / L.arcSteps))
			pts[i + 1] = { 40 + L.cornerR * math.cos(a), sz * L.cornerCZ + L.cornerR * math.sin(a) }
		end
		for i = 1, L.arcSteps do
			add(pts[i][1], pts[i][2], pts[i + 1][1], pts[i + 1][2], "arc")
			add(-pts[i][1], pts[i][2], -pts[i + 1][1], pts[i + 1][2], "arc")
		end
	end
	return segs
end

-- Expected part counts per name (sum = TOTAL) — filled from an actual build run; build.luau and
-- test_graphics_polish.luau assert these exact numbers.
BattlefieldMap.COUNTS = {
	AltarBrazier = 8, AltarFlame = 8, AltarRim = 16, AltarStep = 32,
	BankBoulder = 8, BankRock = 26, Banner = 4, BannerWall = 6,
	BannerCap = 6, BastionCap = 4, BastionOrb = 4, CanyonCliff = 12, CanyonGrass = 12, CanyonRock = 20, CanyonShrub = 12, CanyonTerrace = 8, CornerBastion = 4,
	Bush = 20, BushLeaf = 40, BushTip = 20,
	CampDisc = 4, CampStone = 8,
	CitadelDais = 2, CitadelFloor = 2, CitadelRing = 32,
	CitadelTower = 8, TowerCrown = 8, TowerGem = 8,
	CliffMoss = 24, CliffRock = 60,
	FlowerLeaf = 12, FlowerPetal = 12,
	GatePier = 4, GatePierCap = 4, GatePierOrb = 4,
	Grass = 16,
	IslandCollar = 16, IslandRock = 32, IslandRockTip = 16, IslandSoil = 16,
	LaneBridge = 6, BridgePost = 8, BridgeRail = 4,
	LaneCobble = 58, LaneShoulder = 32,
	LaneInlay = 2, PineCanopy = 66, PineTrunk = 22,
	PitCrystal = 2, PitFloor = 2, PitPool = 2, PitRim = 64, PitRune = 16, PitTorch = 4, PitTorchFlame = 4,
	RiverBed = 2, RiverRipple = 10, RiverWater = 2,
	SkyKeel = 15,
	TreeCanopy = 24, TreeTrunk = 8,
	TurretBase = 12, TurretCollar = 12, TurretCrown = 12, TurretCrystal = 12, TurretOrb = 12, TurretShaft = 12,
	WallBlock = 44, WallCap = 44,
}
BattlefieldMap.TOTAL = 0
do
	local sum = 0
	for _, n in pairs(BattlefieldMap.COUNTS) do
		sum += n
	end
	BattlefieldMap.TOTAL = sum
end

return function(R)
	local V, C, I, E = R.Vector3, R.CFrame, R.Instance, R.Enum
	local v, c = V.new, C.new
	local GLASS, MARBLE, METAL, SLATE = E.Material.Glass, E.Material.Marble, E.Material.Metal, E.Material.Slate
	local P = table.clone(BattlefieldMap)
	P.COUNTS = BattlefieldMap.COUNTS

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

		-- Box with its top face at `top`, centred (cx, cz), optional yaw (radians).
		local function block(group, name, hex, cx, top, cz, sx, sy, sz, yaw, mat, glow, trans, refl, cast)
			return piece(group, name, hex, v(sx, sy, sz), c(cx, top - sy / 2, cz) * C.Angles(0, yaw or 0, 0), nil, mat, glow, trans, refl, cast)
		end
		-- Horizontal cylinder disc (axis Y) with its top face at `top`.
		local function disc(group, name, hex, cx, top, cz, r, h, mat, glow, trans, refl, cast)
			return piece(group, name, hex, v(h, r * 2, r * 2), c(cx, top - h / 2, cz) * C.Angles(0, 0, math.pi / 2), "Cylinder", mat, glow, trans, refl, cast)
		end
		-- Ellipsoid / sphere centred at (cx, cy, cz).
		local function ball(group, name, hex, cx, cy, cz, rx, ry, rz, mat, glow, trans, refl, cast, yaw)
			local cf = c(cx, cy, cz)
			if yaw then cf = cf * C.Angles(0, yaw, 0) end
			return piece(group, name, hex, v(rx, ry, rz), cf, "Ball", mat, glow, trans, refl, cast)
		end
		-- Ring of n boxes around (cx, cz) at `radius`; local X = tangent (chord), local Z = radial width.
		local function ring(group, name, hex, cx, cz, radius, n, width, top, height, mat, glow, trans, refl, castFn)
			local chord = 2 * radius * math.tan(math.pi / n) + 0.10
			for i = 0, n - 1 do
				local a = i * 2 * math.pi / n
				local cf = c(cx, top - height / 2, cz) * C.Angles(0, a, 0) * c(0, 0, radius)
				piece(group, name, hex, v(chord, height, width), cf, nil, mat, glow, trans, refl, castFn and castFn(i) or nil)
			end
		end
		-- Slab centred between two points (top face at `top`), local X along the segment.
		local function slabBetween(group, name, hex, x1, z1, x2, z2, top, height, width, mat, glow, trans, refl, cast, overlap)
			local dx, dz = x2 - x1, z2 - z1
			local len = math.sqrt(dx * dx + dz * dz) + (overlap or 0.22)
			local yaw = math.atan2(-dz, dx)
			return piece(group, name, hex, v(len, height, width), c((x1 + x2) / 2, top - height / 2, (z1 + z2) / 2) * C.Angles(0, yaw, 0), nil, mat, glow, trans, refl, cast)
		end

		--============================================================ 1) Ground — three cobblestone lanes
		local L = P.LANE
		local segs = P.laneSegments()
		for i, s in ipairs(segs) do
			local wide = s[5] == "mid"
			local col = (i % 2 == 0) and P.COBBLE_A or P.COBBLE_B
			slabBetween("Ground", "LaneCobble", col, s[1], s[2], s[3], s[4], 0.17, 0.10, wide and L.midWidth or L.sideWidth, nil, false, nil, nil, false, 0.30)
		end
		for _, sz in ipairs({ -1, 1 }) do
			slabBetween("Ground", "LaneShoulder", P.SHOULDER, -L.straightHalf - 0.4, sz * L.z, L.straightHalf + 0.4, sz * L.z, 0.125, 0.15, L.shoulderWidth, SLATE)
		end
		for _, sx in ipairs({ -1, 1 }) do
			slabBetween("Ground", "LaneShoulder", P.SHOULDER, sx * (L.midStart - 0.2), 0, sx * (L.midEnd + 0.2), 0, 0.125, 0.15, L.shoulderMidWidth, SLATE)
		end
		for _, s in ipairs(segs) do
			if s[5] == "arc" then
				slabBetween("Ground", "LaneShoulder", P.SHOULDER, s[1], s[2], s[3], s[4], 0.125, 0.15, L.shoulderArcWidth, SLATE, false, nil, nil, false, 0.30)
			end
		end
		-- gold centre inlay on the straight Mid lane (from the Flag Altar rim toward both citadel gates)
		for _, sx in ipairs({ -1, 1 }) do
			block("Ground", "LaneInlay", P.GOLD, sx * (L.midStart + L.midEnd) / 2, 0.186, 0, L.midEnd - L.midStart - 0.4, 0.032, 0.34, 0, METAL, false, nil, 0.15)
		end

		--============================================================ 2) River — vertical turquoise river, banks, bridges
		local RV = P.RIVER
		for _, sz in ipairs({ -1, 1 }) do
			local z0, z1 = sz * RV.innerZ, sz * RV.outerZ
			local zc, len = (z0 + z1) / 2, math.abs(z1 - z0)
			block("River", "RiverBed", P.WATER_DEEP, 0, 0.035, zc, RV.half * 2, 0.07, len, 0)
			piece("River", "RiverWater", P.WATER, v(RV.half * 2 + 0.3, 0.05, len + 0.3), c(0, 0.04, zc), nil, GLASS, false, 0.18, 0.05)
		end
		-- Water ripples: 5 in the north river + their 180-degree point mirror in the south river.
		local ripplesN = { { -3.4, -18.8 }, { -1.2, -24.6 }, { 2.4, -28.3 }, { -4.2, -32.6 }, { 1.0, -34.2 } }
		for _, m in ipairs({ 1, -1 }) do
			for i, rp in ipairs(ripplesN) do
				local w = (i % 2 == 1) and 4.6 or 3.4
				block("River", "RiverRipple", P.RIPPLE, rp[1] * m, 0.072, rp[2] * m, w, 0.02, 0.26, 0, nil, true)
			end
		end
		-- Mossy rock banks: the north-west bank (x=-7.9) and south-east bank (x=+7.9) carry 9 rocks; the
		-- opposite banks carry 4 (|z| 28.2..34.5) because the north-east bank holds the LUMION pit and the
		-- south-west bank the TERRAGON pit (180-degree point symmetric, like a MOBA river).
		local bankLongZ = { 16.4, 18.7, 21.0, 23.3, 25.6, 27.9, 30.1, 32.3, 34.5 }
		local bankShortZ = { 28.2, 30.3, 32.4, 34.5 }
		for i, zv in ipairs(bankLongZ) do
			local hex, top = (i % 2 == 0) and P.ROCK or P.ROCK_DARK, 0.46 + (i % 3) * 0.07
			block("River", "BankRock", hex, -RV.bankX, top, -zv, 1.7, 0.62, 2.0, 0, SLATE)
			block("River", "BankRock", hex, RV.bankX, top, zv, 1.7, 0.62, 2.0, 0, SLATE)
		end
		for _, zv in ipairs(bankShortZ) do
			block("River", "BankRock", P.ROCK_MOSS, RV.bankX, 0.56, -zv, 1.7, 0.72, 2.0, 0, SLATE)
			block("River", "BankRock", P.ROCK_MOSS, -RV.bankX, 0.56, zv, 1.7, 0.72, 2.0, 0, SLATE)
		end
		-- Boulders at the river mouths (both ends, both banks)
		for _, sz in ipairs({ -1, 1 }) do
			for _, sx in ipairs({ -1, 1 }) do
				ball("River", "BankBoulder", P.ROCK, sx * (RV.half + 1.8), 0.42, sz * (RV.innerZ + 1.0), 1.0, 0.8, 1.0, SLATE)
				ball("River", "BankBoulder", P.ROCK_MOSS, sx * (RV.half + 1.1), 0.5, sz * (RV.outerZ - 0.4), 1.25, 1.0, 1.25, SLATE)
			end
		end
		-- Stone bridges where the Top and Bot lanes cross the river (z = +-30.6).
		for _, sz in ipairs({ -1, 1 }) do
			local bz = sz * L.z
			block("River", "LaneBridge", P.STONE_LIGHT, 0, 0.34, bz, 5.4, 0.16, L.sideWidth + 2.0, 0, MARBLE)
			for _, sx in ipairs({ -1, 1 }) do
				block("River", "LaneBridge", P.STONE, sx * 4.3, 0.30, bz, 3.4, 0.14, L.sideWidth + 2.0, 0, MARBLE)
				for _, dz in ipairs({ -(L.sideWidth / 2 + 0.75), L.sideWidth / 2 + 0.75 }) do
					block("River", "BridgePost", P.STONE_LIGHT, sx * 5.4, 0.98, bz + dz, 0.55, 0.72, 0.55, 0, MARBLE)
				end
			end
			for _, dz in ipairs({ -(L.sideWidth / 2 + 0.75), L.sideWidth / 2 + 0.75 }) do
				piece("River", "BridgeRail", P.GOLD, v(11.4, 0.16, 0.20), c(0, 0.90, bz + dz), nil, METAL, false, nil, 0.14)
			end
		end

		--============================================================ 3) Altar — central golden Flag Altar (0,0)
		local AL = P.ALTAR
		ring("Altar", "AltarStep", P.STONE_LIGHT, 0, 0, AL.outerR, AL.segments, AL.outerW, AL.outerTop, 0.16, MARBLE)
		ring("Altar", "AltarStep", P.STONE, 0, 0, AL.midR, AL.segments, AL.midW, AL.midTop, 0.14, MARBLE)
		ring("Altar", "AltarRim", P.GOLD, 0, 0, AL.rimR, AL.segments, AL.rimW, AL.rimTop, 0.18, METAL, false, nil, 0.15)
		for _, deg in ipairs(AL.brazierAngles) do
			local a = math.rad(deg)
			local bx, bz = AL.brazierR * math.cos(a), AL.brazierR * math.sin(a)
			block("Altar", "AltarBrazier", P.GOLD_DEEP, bx, AL.outerTop + 0.92, bz, 0.62, 0.92, 0.62, 0, METAL, false, nil, 0.15)
			ball("Altar", "AltarFlame", P.GOLD_BRIGHT, bx, AL.outerTop + 1.16, bz, 0.70, 0.70, 0.70, nil, true)
		end

		--============================================================ 4) BossPits — LUMION (north) & TERRAGON (south)
		local PT = P.PIT
		for _, pit in ipairs(P.PITS) do
			disc("BossPits", "PitFloor", P.PIT_STONE, pit.x, PT.floorTop, pit.z, PT.floorR, 0.12, SLATE)
			disc("BossPits", "PitPool", P.WATER_POOL, pit.x, PT.poolTop, pit.z, PT.poolR, 0.03, GLASS, false, 0.28, 0.05)
			ring("BossPits", "PitRim", P.PIT_DEEP, pit.x, pit.z, pit.r, PT.segments, PT.rimW, pit.rimTop, pit.rimH, SLATE)
			-- inner rim lip in lighter carved stone
			ring("BossPits", "PitRim", P.PIT_STONE, pit.x, pit.z, pit.r - PT.lipR, PT.segments, PT.lipW, pit.rimTop + 0.12, 0.18, SLATE)
			for i = 0, PT.runeCount - 1 do
				local a = math.rad(i * 360 / PT.runeCount + 22.5)
				block("BossPits", "PitRune", pit.hex, pit.x + PT.runeR * math.cos(a), PT.runeTop, pit.z + PT.runeR * math.sin(a), PT.runeSize, 0.04, PT.runeSize, -a, nil, true)
			end
			ball("BossPits", "PitCrystal", pit.hex, pit.x, PT.crystalY, pit.z, PT.crystalR, PT.crystalH, PT.crystalR, nil, true)
			for _, dz in ipairs({ -1, 1 }) do
				local tz = pit.z + dz * pit.r
				block("BossPits", "PitTorch", P.STONE_DARK, pit.x, pit.rimTop + 0.9, tz, 0.42, 0.9, 0.42, 0, MARBLE)
				ball("BossPits", "PitTorchFlame", pit.hex, pit.x, pit.rimTop + 1.05, tz, 0.46, 0.46, 0.46, nil, true)
			end
		end

		--============================================================ 5) Citadels — twin fortresses at x = +-61
		local CT = P.CITADEL
		for _, sx in ipairs({ -1, 1 }) do
			local cx = sx * CT.coreX
			local teamHex = sx < 0 and P.BLUE or P.AMBER
			local stoneHex = sx < 0 and P.BLUE_STONE or P.AMBER_STONE
			local bannerA = sx < 0 and P.BLUE_BANNER or P.AMBER_BANNER
			disc("Citadels", "CitadelFloor", stoneHex, cx, CT.floorTop, 0, CT.r, 0.30, MARBLE)
			ring("Citadels", "CitadelRing", teamHex, cx, 0, CT.ringR, 16, 0.42, CT.ringTop, 0.08, nil, true)
			disc("Citadels", "CitadelDais", P.STONE_LIGHT, cx, CT.daisTop, 0, CT.daisR, 0.30, MARBLE)
			for _, deg in ipairs(CT.towerAngles) do
				local a = math.rad(deg)
				local tx, tz = cx + CT.towerR * math.cos(a), CT.towerR * math.sin(a)
				disc("Citadels", "CitadelTower", P.STONE_LIGHT, tx, CT.towerTop, tz, 1.3, CT.towerTop - CT.floorTop, MARBLE, false, nil, nil, true)
				block("Citadels", "TowerCrown", P.GOLD, tx, CT.crownTop, tz, 2.9, 0.35, 2.9, 0, METAL, false, nil, 0.15)
				ball("Citadels", "TowerGem", teamHex, tx, CT.gemY, tz, 0.96, 0.96, 0.96, nil, true)
			end
			for _, deg in ipairs(CT.bannerAngles) do
				local a = math.rad(sx < 0 and (180 - deg) or deg)
				local bx, bz = cx + CT.bannerRadius * math.cos(a), CT.bannerRadius * math.sin(a)
				local cf = c(bx, CT.bannerTop - 1.25, bz) * C.Angles(0, a + math.pi / 2, 0)
				piece("Citadels", "BannerWall", P.STONE, v(6.7, 2.5, CT.bannerW), cf, nil, MARBLE)
				piece("Citadels", "BannerCap", P.GOLD, v(6.9, 0.3, CT.bannerW + 0.4), c(bx, CT.bannerTop + 0.15, bz) * C.Angles(0, a + math.pi / 2, 0), nil, METAL, false, nil, 0.14)
			end
			for i, deg in ipairs(CT.bannerHangAngles) do
				local a = math.rad(sx < 0 and (180 - deg) or deg)
				local bx, bz = cx + CT.bannerHangR * math.cos(a), CT.bannerHangR * math.sin(a)
				piece("Citadels", "Banner", i == 1 and bannerA or P.GOLD, v(1.7, 1.5, 0.16), c(bx, CT.bannerHangTop - 0.75, bz) * C.Angles(0, a + math.pi / 2, 0))
			end
			for _, dz in ipairs({ -CT.gateZ, CT.gateZ }) do
				local gx = cx - sx * CT.gateX
				block("Citadels", "GatePier", P.STONE_LIGHT, gx, 2.2, dz, 1.1, 2.2, 1.1, 0, MARBLE)
				block("Citadels", "GatePierCap", P.GOLD, gx, 2.5, dz, 1.5, 0.3, 1.5, 0, METAL, false, nil, 0.15)
				ball("Citadels", "GatePierOrb", teamHex, gx, 2.78, dz, 0.6, 0.6, 0.6, nil, true)
			end
		end

		--============================================================ 6) Turrets — 12 lane defense landmarks
		local TU = P.TURRET
		for _, sx in ipairs({ -1, 1 }) do
			local teamHex = sx < 0 and P.BLUE or P.AMBER
			for _, lz in ipairs(TU.laneZ) do
				for _, lx in ipairs({ TU.innerX, TU.outerX }) do
					local tx = sx * lx
					disc("Turrets", "TurretBase", P.STONE_MID, tx, TU.baseTop, lz, TU.baseR, TU.baseTop - 0.17, MARBLE)
					disc("Turrets", "TurretShaft", P.STONE_LIGHT, tx, TU.shaftTop, lz, TU.shaftR, TU.shaftTop - TU.baseTop, MARBLE, false, nil, nil, true)
					disc("Turrets", "TurretCollar", P.GOLD, tx, TU.collarTop, lz, TU.collarR, 0.24, METAL, false, nil, 0.15)
					block("Turrets", "TurretCrown", P.GOLD_DEEP, tx, TU.crownTop, lz, 2.3, 0.34, 2.3, 0, METAL, false, nil, 0.15)
					ball("Turrets", "TurretOrb", teamHex, tx, TU.orbY, lz, 1.0, 1.0, 1.0, nil, true)
					-- v5 readability: a white-hot Neon crystal core inside the team orb lifts the turret
					-- beacon contrast against the bright cream court (top 4.11 <= 4.6 sightline).
					ball("Turrets", "TurretCrystal", "FFF6E8", tx, TU.orbY, lz, 0.94, 0.94, 0.94, nil, true)
				end
			end
		end

		--============================================================ 7) Jungle — 4 quadrants
		local JG = P.JUNGLE
		local quads = { { sx = 1, sz = -1 }, { sx = -1, sz = -1 }, { sx = 1, sz = 1 }, { sx = -1, sz = 1 } }
		for _, q in ipairs(quads) do
			local function wx(u)
				return q.sx * u
			end
			local function wz(vv)
				return q.sz * vv
			end
			local south = q.sz > 0
			-- 2x2 grass patches (u 8.2..48.6, v 6.0..26.9)
			local uMid, vMid = (JG.uMin + JG.uMax) / 2, (JG.vMin + JG.vMax) / 2
			local uEdges, vEdges = { JG.uMin, uMid, JG.uMax }, { JG.vMin, vMid, JG.vMax }
			for iu = 1, 2 do
				for iv = 1, 2 do
					local uc, vc = (uEdges[iu] + uEdges[iu + 1]) / 2, (vEdges[iv] + vEdges[iv + 1]) / 2
					local su, sv = (uEdges[iu + 1] - uEdges[iu]) + 0.3, (vEdges[iv + 1] - vEdges[iv]) + 0.3
					local hex = P.GRASS
					if (iu + iv) % 2 == 0 then hex = P.GRASS_DARK elseif iv == 2 then hex = P.GRASS_LIGHT end
					block("Jungle", "Grass", hex, wx(uc), 0.10, wz(vc), su, 0.14, sv, 0)
				end
			end
			-- cliff rock clusters (C-shaped corridors / chokepoints)
			local hScale = south and 0.62 or 1.0
			for ci, cl in ipairs(P.CLIFF) do
				local n = #cl.angles
				local chord = 2 * cl.r * math.sin(math.pi / (n + 0.6)) + 1.5
				for i, deg in ipairs(cl.angles) do
					local a = math.rad(deg)
					local a2 = math.rad(deg + 6)
					local x1, z1 = wx(cl.u + cl.r * math.cos(a)), wz(cl.v + cl.r * math.sin(a))
					local x2, z2 = wx(cl.u + cl.r * math.cos(a2)), wz(cl.v + cl.r * math.sin(a2))
					local yaw = math.atan2(-(z2 - z1), x2 - x1)
					local h = (cl.h * (0.86 + 0.14 * ((i * 7 + ci * 3) % 3))) * hScale
					local hex = (i % 3 == 0) and P.ROCK_MOSS or ((i % 3 == 1) and P.ROCK or P.ROCK_DARK)
					block("Jungle", "CliffRock", hex, x1, 0.10 + h, z1, chord, h, P.CLIFF_ROCK_W, yaw, SLATE, false, nil, nil, (i % 2 == 1))
					if i == 1 or i == 4 then
						ball("Jungle", "CliffMoss", (i == 1) and P.MOSS or P.GRASS_LIGHT, x1, 0.10 + h + 0.12, z1, chord * 0.62, 0.52, P.CLIFF_ROCK_W * 0.86, nil, false, nil, nil, false, yaw)
					end
				end
			end
			-- camp clearing + two camp stones
			disc("Jungle", "CampDisc", P.DIRT, wx(P.CAMP.u), P.CAMP.top, wz(P.CAMP.v), P.CAMP.r, 0.08, SLATE)
			ball("Jungle", "CampStone", P.ROCK_DARK, wx(P.CAMP.u + 1.9), 0.42, wz(P.CAMP.v + 0.8), 0.9, 0.72, 0.9, SLATE)
			ball("Jungle", "CampStone", P.ROCK_DARK, wx(P.CAMP.u - 1.6), 0.36, wz(P.CAMP.v - 1.1), 0.75, 0.6, 0.75, SLATE)
			-- 5 dark-green ambush bush clusters (3 puffs each)
			for _, bs in ipairs(P.BUSH_SPOTS) do
				local bx, bz = wx(bs[1]), wz(bs[2])
				if south then
					ball("Jungle", "Bush", P.BUSH, bx, 0.52, bz, 1.75, 1.15, 1.75)
					ball("Jungle", "BushLeaf", P.BUSH_LIGHT, wx(bs[1] + 0.85), 0.44, wz(bs[2] + 0.45), 1.25, 0.82, 1.25)
					ball("Jungle", "BushLeaf", P.BUSH_DEEP, wx(bs[1] - 0.8), 0.42, wz(bs[2] - 0.35), 1.2, 0.8, 1.2)
					-- v5 ambush readability: bright leaf-highlight tip on every bush cluster (top 1.55 <= 3.0)
					ball("Jungle", "BushTip", P.BUSH_TIP, bx, 0.92, bz, 1.9, 1.1, 1.9, nil, true)
				else
					ball("Jungle", "Bush", P.BUSH, bx, 0.68, bz, 2.0, 1.45, 2.0)
					ball("Jungle", "BushLeaf", P.BUSH_LIGHT, wx(bs[1] + 0.95), 0.56, wz(bs[2] + 0.5), 1.45, 1.0, 1.45)
					ball("Jungle", "BushLeaf", P.BUSH_DEEP, wx(bs[1] - 0.9), 0.52, wz(bs[2] - 0.4), 1.4, 0.95, 1.4)
					ball("Jungle", "BushTip", P.BUSH_TIP, bx, 1.32, bz, 2.1, 1.3, 2.1, nil, true)
				end
			end
			-- 2 trees per quadrant
			local sc = south and JG.southTree or JG.northTree
			for _, ts in ipairs(P.TREE_SPOTS) do
				local tx, tz = wx(ts[1]), wz(ts[2])
				disc("Jungle", "TreeTrunk", P.TRUNK, tx, 0.10 + 2.1 * sc, tz, 0.52 * sc, 2.1 * sc, nil, false, nil, nil, true)
				ball("Jungle", "TreeCanopy", P.CANOPY, tx, 0.10 + 2.9 * sc, tz, 4.0 * sc, 3.2 * sc, 3.8 * sc, nil, false, nil, nil, true)
				ball("Jungle", "TreeCanopy", P.CANOPY_LIGHT, wx(ts[1] - 1.4 * sc), 0.10 + 2.55 * sc, wz(ts[2] + 0.55 * sc), 2.7 * sc, 2.1 * sc, 2.5 * sc)
				ball("Jungle", "TreeCanopy", P.CANOPY_DEEP, wx(ts[1] + 1.45 * sc), 0.10 + 3.2 * sc, wz(ts[2] - 0.45 * sc), 2.5 * sc, 2.0 * sc, 2.4 * sc)
			end
			-- 3 pastel flower clumps
			for fi, fs in ipairs(P.FLOWER_SPOTS) do
				local fx, fz = wx(fs[1]), wz(fs[2])
				ball("Jungle", "FlowerLeaf", P.HEDGE, fx, 0.28, fz, 1.05, 0.55, 1.0)
				ball("Jungle", "FlowerPetal", P.FLOWER_HEX[((fi + (south and 2 or 0)) % #P.FLOWER_HEX) + 1], wx(fs[1] + 0.12), 0.62, wz(fs[2] - 0.08), 0.86, 0.58, 0.82, nil, true)
			end
		end

		--============================================================ 8) Walls — outer canyon wall, bastions, backdrop pines
		local WL = P.WALL
		for _, sz in ipairs({ -1, 1 }) do
			local north = sz < 0
			local top = north and WL.straight.northTop or WL.straight.southTop
			local h = north and WL.straight.northH or WL.straight.southH
			local n = WL.straight.n
			local step = 2 * WL.straight.half / n
			for i = 0, n - 1 do
				local cx = -WL.straight.half + step * (i + 0.5)
				block("Walls", "WallBlock", (i % 2 == 0) and P.STONE or P.STONE_MID, cx, top, sz * WL.straight.z, step + 0.3, h, WL.straight.thick, 0, MARBLE)
				block("Walls", "WallCap", north and P.GOLD or P.STONE_LIGHT, cx, top + 0.36, sz * WL.straight.z, step + 0.5, 0.36, WL.straight.thick + 0.5, 0, north and METAL or MARBLE, false, nil, north and 0.14 or nil)
			end
		end
		for _, sx in ipairs({ -1, 1 }) do
			local teamHex = sx < 0 and P.BLUE or P.AMBER
			for _, sz in ipairs({ -1, 1 }) do
				local north = sz < 0
				local top = north and WL.arcTop or WL.southArcTop
				local h = top - 0.10
				local cx0, cz0 = sx * 40, sz * 17
				for i = 1, #WL.arcAngles - 1 do
					-- north arc sweeps -90..+10 deg around (40,-17); west corners are its x-mirror, south its z-mirror
					local a1 = math.rad(-sz * WL.arcAngles[i])
					local a2 = math.rad(-sz * WL.arcAngles[i + 1])
					local p1x, p1z = sx * (40 + WL.arcR * math.cos(a1)), cz0 + WL.arcR * math.sin(a1)
					local p2x, p2z = sx * (40 + WL.arcR * math.cos(a2)), cz0 + WL.arcR * math.sin(a2)
					slabBetween("Walls", "WallBlock", (i % 2 == 1) and P.STONE_MID or P.STONE, p1x, p1z, p2x, p2z, top, h, WL.arcThick, MARBLE, false, nil, nil, false, 0.5)
					slabBetween("Walls", "WallCap", north and P.GOLD or P.STONE_LIGHT, p1x, p1z, p2x, p2z, top + 0.36, 0.36, WL.arcThick + 0.5, north and METAL or MARBLE, false, nil, north and 0.14 or nil, false, 0.5)
				end
				-- corner bastion closing the arc end beside the citadel court (arc angle +12 deg)
				local ba = math.rad(12)
				local bx = sx * (40 + WL.bastionR * math.cos(ba))
				local bz = sz * (17 - WL.bastionR * math.sin(ba))
				local bTop = north and WL.bastionTop or 2.55
				local bCap = north and WL.bastionCapTop or 2.9
				block("Walls", "CornerBastion", P.STONE_MID, bx, bTop, bz, 3.8, bTop - 0.10, 3.8, 0, MARBLE, false, nil, nil, north)
				block("Walls", "BastionCap", P.GOLD, bx, bCap, bz, 4.4, 0.36, 4.4, 0, METAL, false, nil, 0.14)
				ball("Walls", "BastionOrb", teamHex, bx, bCap + 0.28, bz, 1.1, 1.1, 1.1, nil, true)
			end
		end
		-- backdrop pines behind the north wall (kept clear of the SolarisRim waterfall clusters at x=-46/0/46)
		local function pine(px, pz, s)
			disc("Walls", "PineTrunk", P.TRUNK, px, 2.15 * s, pz, 0.46 * s, 2.3 * s, nil, false, nil, nil, true)
			ball("Walls", "PineCanopy", P.PINE, px, 3.05 * s, pz, 3.3 * s, 3.0 * s, 3.3 * s, nil, false, nil, nil, true)
			ball("Walls", "PineCanopy", P.PINE_DEEP, px, 4.45 * s, pz, 2.5 * s, 2.4 * s, 2.5 * s)
			ball("Walls", "PineCanopy", P.PINE_LIGHT, px, 5.65 * s, pz, 1.7 * s, 1.9 * s, 1.7 * s)
		end
		for _, px in ipairs(WL.pineX) do
			pine(px, WL.pineZ, 1.0 + 0.08 * (math.abs(px) % 3))
		end
		-- canyon corner fill outside the curved wall arcs (v5: terraced cliffs, pine clusters and
		-- shrubs wrap all four slab corners; the south corners stay low for the +Z quarter-view sightline)
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				local north = sz < 0
				local hScale = north and 1.0 or 0.55
				-- ledge terraces hugging the outer slab rim (x 64..74 / |z| 28..41)
				block("Walls", "CanyonTerrace", P.ROCK, sx * 68.2, north and 0.95 or 0.62, sz * 38.9, 8.4, north and 0.90 or 0.58, 3.6, 0, SLATE, false, nil, nil, north)
				block("Walls", "CanyonTerrace", P.ROCK_DARK, sx * 72.0, north and 2.20 or 1.10, sz * 32.4, 3.4, north and 2.15 or 1.05, 9.6, 0, SLATE, false, nil, nil, north)
				-- grass verge along the outer edge
				block("Walls", "CanyonGrass", (north and P.GRASS_DARK or P.GRASS), sx * 60.0, 0.10, sz * 33.5, 6.0, 0.14, 4.0, 0)
				block("Walls", "CanyonGrass", P.GRASS_LIGHT, sx * 66.5, 0.10, sz * 29.0, 4.0, 0.14, 9.0, 0)
				block("Walls", "CanyonGrass", P.GRASS, sx * 68.0, 0.16, sz * 35.4, 5.4, 0.12, 2.2, 0)
				-- layered canyon cliffs stacked into the corner (north tall, south low)
				local cliffs = north and {
					{ 67.6, 39.3, 6.0, 4.6, 3.6, 2.2, P.ROCK, true },
					{ 71.2, 36.8, 4.6, 3.6, 5.2, 1.7, P.ROCK_DARK, false },
					{ 64.4, 38.6, 4.0, 2.6, 2.8, 2.6, P.ROCK_MOSS, false },
				} or {
					{ 67.6, 39.3, 5.2, 2.5, 3.2, 1.15, P.ROCK, false },
					{ 71.2, 36.8, 4.2, 2.2, 4.6, 0.95, P.ROCK_DARK, false },
					{ 64.4, 38.6, 3.8, 2.0, 2.6, 1.3, P.ROCK_MOSS, false },
				}
				for _, c in ipairs(cliffs) do
					ball("Walls", "CanyonCliff", c[7], sx * c[1], c[6], sz * c[2], c[3], c[4], c[5], SLATE, false, nil, nil, c[8])
				end
				-- scattered canyon rocks + low shrubs
				local rocks = { { 57.8, 33.2 }, { 62.4, 34.2 }, { 66.6, 28.6 }, { 61.0, 37.6 }, { 70.6, 31.2 } }
				for i, rk in ipairs(rocks) do
					local h = (1.35 + 0.2 * (i % 2)) * hScale
					local big = i <= 3
					ball("Walls", "CanyonRock", (i % 2 == 0) and P.ROCK or P.ROCK_DARK, sx * rk[1], big and (0.10 + h * 0.36) or (0.10 + h * 0.45), sz * rk[2], big and 2.1 or (3.0 * hScale), big and h or (1.9 * hScale), big and 1.8 or (2.6 * hScale), SLATE, false, nil, nil, big and north and i == 1 or nil)
				end
				local shrubs = north and { { 59.4, -35.6, 2.8, 1.5, 2.6 }, { 64.8, -33.6, 2.5, 1.35, 2.3 }, { 69.2, -28.8, 2.3, 1.25, 2.1 } } or { { 59.4, 33.8, 2.6, 1.3, 2.4 }, { 64.8, 31.6, 2.4, 1.2, 2.2 }, { 69.2, 27.8, 2.2, 1.1, 2.0 } }
				for i, sh in ipairs(shrubs) do
					ball("Walls", "CanyonShrub", (i % 2 == 1) and P.BUSH_LIGHT or P.HEDGE, sx * sh[1], 0.10 + sh[4] * 0.5, sz * sh[2], sh[3], sh[4], sh[5])
				end
				-- pine clusters: tall behind the north corners, small in the low south corners
				if north then
					pine(sx * 62.0, -30.6, 1.05)
					pine(sx * 60.2, -35.6, 0.98)
					pine(sx * 65.8, -36.6, 1.03)
					pine(sx * 70.6, -33.4, 0.90)
				else
					pine(sx * 60.2, 33.5, 0.48)
					pine(sx * 64.8, 32.6, 0.54)
					pine(sx * 70.2, 30.8, 0.46)
				end
			end
		end

		--============================================================ 9) TerrainBase pedestals (visible outer placements)
		do
			for _, row in ipairs(terrainPlan or {}) do
				local mid, x, y, z, s = row[1], row[2], row[3], row[4], row[6]
				if P.TERRAIN.pedestals[mid] then
					local spec = P.PEDESTAL[mid]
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

		P.count = total
		P.COUNTS_RUNTIME = counts
		return folder, total
	end

	return P
end
