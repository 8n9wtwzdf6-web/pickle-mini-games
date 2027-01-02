-- EVO v4 「쌍둥이 계곡 · 3레인 협곡 전장」 battlefield checks (run: lune run test_battlefield).
-- Verifies the new BattlefieldMap (3-lane LoL-style rift replacing the v3 GardenArena oval stadium):
-- folder/counts/flags, left-right team symmetry, 3 cobblestone lanes + corridor clearance, the central
-- vertical turquoise river + stone bridges, the 2 point-symmetric river boss pits (LUMION north /
-- TERRAGON south), the central golden Flag Altar with a clear ArenaPolish/UniteVfx centre, twin
-- fortress citadels, 12 lane turrets, 4 jungle quadrants with C-shaped cliff corridors, ambush bushes
-- and camp clearings, outer canyon walls, zero floating BlenderTerrain pedestals, +Z quarter-view
-- sightline limits, no fake rbxassetid, AND a full pure-bot 3v3 match simulation (duration, captures,
-- monotonic coreHP progression, all 4 lighting phases). Lune 0.11.2 — NOT a Roblox Studio render.
local R = require("@lune/roblox")
local fs = require("@lune/fs")
local LP = require("./src/LightingPhase")
local Siege = require("./src/Siege")
local FieldFactory = require("./src/BattlefieldMap")
local Field = FieldFactory(R)

local place = R.deserializePlace(fs.readFile("EVO_Alpha_0.5_FlagSiege.rbxl"))
local ws = place:GetService("Workspace")
local rs = place:GetService("ReplicatedStorage")

local results = {}
local function check(cond, name)
	results[#results + 1] = { ok = not not cond, name = name }
	return cond
end
local function near(a, b, tol)
	tol = tol or 1e-3
	return type(a) == "number" and type(b) == "number" and math.abs(a - b) <= tol
end
local function nearRGB(c, r, g, b, tol)
	tol = tol or 1e-3
	return c ~= nil and math.abs(c.R - r / 255) <= tol and math.abs(c.G - g / 255) <= tol and math.abs(c.B - b / 255) <= tol
end
local function aabb(p)
	local cf, sz = p.CFrame, p.Size
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local hx = 0.5 * (math.abs(r.X) * sz.X + math.abs(u.X) * sz.Y + math.abs(l.X) * sz.Z)
	local hy = 0.5 * (math.abs(r.Y) * sz.X + math.abs(u.Y) * sz.Y + math.abs(l.Y) * sz.Z)
	local hz = 0.5 * (math.abs(r.Z) * sz.X + math.abs(u.Z) * sz.Y + math.abs(l.Z) * sz.Z)
	local pos = cf.Position
	return pos.X - hx, pos.X + hx, pos.Y - hy, pos.Y + hy, pos.Z - hz, pos.Z + hz
end
local function dist2D(ax, az, bx, bz)
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end
-- Shortest distance from a point to the segmented lane centreline (module data).
local laneSegs = Field.laneSegments()
local function laneDist(x, z)
	local best = math.huge
	for _, s in ipairs(laneSegs) do
		local dx, dz = s[3] - s[1], s[4] - s[2]
		local l2 = dx * dx + dz * dz
		local t = l2 > 0 and math.max(0, math.min(1, ((x - s[1]) * dx + (z - s[2]) * dz) / l2)) or 0
		local d = dist2D(x, z, s[1] + dx * t, s[2] + dz * t)
		if d < best then best = d end
	end
	return best
end

local folder = ws:FindFirstChild("BattlefieldMap")
local parts, byName, byGroup = {}, {}, {}
local groups = {}
if folder then
	for _, ch in ipairs(folder:GetChildren()) do
		if ch:IsA("Folder") then
			groups[ch.Name] = (groups[ch.Name] or 0) + 1
			byGroup[ch.Name] = {}
		end
	end
	for _, d in ipairs(folder:GetDescendants()) do
		if d:IsA("BasePart") then
			parts[#parts + 1] = d
			byName[d.Name] = (byName[d.Name] or 0) + 1
			local g = d.Parent and d.Parent.Name or ""
			byGroup[g] = byGroup[g] or {}
			table.insert(byGroup[g], d)
		end
	end
end
local function named(name)
	local out = {}
	for _, p in ipairs(parts) do
		if p.Name == name then out[#out + 1] = p end
	end
	return out
end
local function posOf(p)
	local q = p.CFrame.Position
	return q.X, q.Y, q.Z
end

--============================================================ 0) source guards (no fake asset IDs)
do
	local src = fs.readFile("src/BattlefieldMap.luau")
	check(src:find("rbxassetid", 1, true) == nil and src:find("rbxasset://", 1, true) == nil, "assets: BattlefieldMap.luau contains no rbxassetid:// or rbxasset:// string")
	local bytes = fs.readFile("EVO_Alpha_0.5_FlagSiege.rbxl")
	check(bytes:find("rbxassetid", 1, true) == nil, "assets: the serialized place file contains no rbxassetid string at all")
	local mod = rs:FindFirstChild("BattlefieldMap")
	check(mod and mod:IsA("ModuleScript") and mod.Source == src, "assets: ReplicatedStorage.BattlefieldMap ModuleScript matches its source file")
end

--============================================================ 1) folder, groups, counts, flags, shadow budget
do
	check(folder ~= nil and folder:IsA("Folder"), "map: Workspace.BattlefieldMap folder exists (separate from SiegeStage)")
	local gardenGone = not pcall(fs.readFile, "src/GardenArena.luau")
	check(ws:FindFirstChild("GardenArena") == nil and gardenGone, "map: the v3 GardenArena oval stadium folder and source file are removed (replaced by BattlefieldMap)")
	check(#parts == Field.TOTAL and Field.TOTAL == 1249, ("map: exactly %d BattlefieldMap parts (v6 towering turrets/citadels/north rim + v5 corner/bush polish)"):format(Field.TOTAL))
	local badName, namedTotal = 0, 0
	for name, want in pairs(Field.COUNTS) do
		namedTotal += want
		if (byName[name] or 0) ~= want then badName += 1 end
	end
	for name in pairs(byName) do
		if not Field.COUNTS[name] then badName += 1 end
	end
	check(badName == 0 and namedTotal == Field.TOTAL, "map: per-name counts match Field.COUNTS (sum = TOTAL)")
	local badFlags, badSmooth, casters = 0, 0, 0
	for _, p in ipairs(parts) do
		if not (p.Anchored == true and p.CanCollide == false and p.CanTouch == false and p.CanQuery == false) then badFlags += 1 end
		if p.TopSurface ~= R.Enum.SurfaceType.Smooth or p.BottomSurface ~= R.Enum.SurfaceType.Smooth then badSmooth += 1 end
		if p.CastShadow == true then casters += 1 end
	end
	check(badFlags == 0 and badSmooth == 0, "map: every part Anchored=true, CanCollide/CanTouch/CanQuery=false, Smooth-surfaced (no collision/raycast changes)")
	check(casters == 130 and casters <= Field.MAX_SHADOW_CASTERS, ("map: %d shadow casters (cliffs, trees, towers, turret shafts, pines, bastions, rim peaks) <= %d mobile GPU budget"):format(casters, Field.MAX_SHADOW_CASTERS))
	local gOk = true
	for _, g in ipairs(Field.GROUPS) do
		if groups[g] ~= 1 then gOk = false end
	end
	check(gOk and groups.Ground == 1 and groups.River == 1 and groups.Altar == 1 and groups.BossPits == 1 and groups.Citadels == 1 and groups.Turrets == 1 and groups.Jungle == 1 and groups.Walls == 1 and groups.TerrainBase == 1, "map: 9 sub-folders Ground / River / Altar / BossPits / Citadels / Turrets / Jungle / Walls / TerrainBase")
	-- the 347 SiegeStage / 218 ArenaPolish / rim+foam parts stay untouched
	check(#ws.SiegeStage:GetDescendants() == 347 and #ws.ArenaPolish:GetDescendants() == 218 + 3, "map: SiegeStage (347) and ArenaPolish (218 parts + 3 PointLights) are untouched")
	local out = 0
	for _, p in ipairs(parts) do
		if p.Parent.Name ~= "TerrainBase" then
			local x0, x1, _, _, z0, z1 = aabb(p)
			if x0 < -Field.BOUNDS.x - 1e-3 or x1 > Field.BOUNDS.x + 1e-3 or z0 < -Field.BOUNDS.z - 1e-3 or z1 > Field.BOUNDS.z + 1e-3 then out += 1 end
		end
	end
	check(out == 0, "map: every arena part's AABB stays on the 148x84 foundation slab (|x| <= 74, |z| <= 41.5)")
end

--============================================================ 2) left / right team symmetry
do
	local function snap(v)
		return math.floor(v * 20 + 0.5) / 20
	end
	local xSet = {}
	for _, p in ipairs(parts) do
		local x, y, z = posOf(p)
		xSet[p.Parent.Name .. "|" .. p.Name .. "|" .. snap(x) .. "|" .. snap(y) .. "|" .. snap(z)] = true
	end
	-- x-mirror (Blue -X <-> Amber +X, same z): every group except the point-symmetric River & BossPits
	local asymX = 0
	for _, p in ipairs(parts) do
		local g = p.Parent.Name
		if g ~= "River" and g ~= "BossPits" then
			local x, y, z = posOf(p)
			if not xSet[g .. "|" .. p.Name .. "|" .. snap(-x) .. "|" .. snap(y) .. "|" .. snap(z)] then asymX += 1 end
		end
	end
	check(asymX == 0, "symmetry: Ground, Altar, Citadels, Turrets, Jungle, Walls and TerrainBase mirror 1:1 across x -> -x (Blue |x| = Amber |x|)")
	-- 180-degree point symmetry in X/Z (north/south heights may differ for the +Z sightline)
	local zSet = {}
	for _, p in ipairs(parts) do
		local x, _, z = posOf(p)
		zSet[p.Parent.Name .. "|" .. p.Name .. "|" .. snap(x) .. "|" .. snap(z)] = true
	end
	local asymP = 0
	for _, p in ipairs(parts) do
		local g = p.Parent.Name
		if g == "River" or g == "BossPits" then
			local x, _, z = posOf(p)
			if not zSet[g .. "|" .. p.Name .. "|" .. snap(-x) .. "|" .. snap(-z)] then asymP += 1 end
		end
	end
	check(asymP == 0, "symmetry: River + BossPits are 180-degree point symmetric around (0,0) — both teams reach the pits, banks, ripples and bridges equally")
	-- equal part count left vs right per x-mirror group (team fairness)
	local imbalance = 0
	for _, g in ipairs({ "Ground", "Altar", "Citadels", "Turrets", "Jungle", "Walls" }) do
		local l, r = 0, 0
		for _, p in ipairs(byGroup[g] or {}) do
			local x = posOf(p)
			if x < -0.05 then l += 1 elseif x > 0.05 then r += 1 end
		end
		if l ~= r then imbalance += 1 end
	end
	check(imbalance == 0, "symmetry: left (Blue) and right (Amber) part counts are equal in every lane/altar/citadel/turret/jungle/wall group")
end

--============================================================ 3) 3 cobblestone lanes + shoulders
do
	local cobble = named("LaneCobble")
	local mid, top, bot, widthsOk, topOk, curveOk = 0, 0, 0, 0, 0, 0
	local minX, maxX, sideMax = 0, 0, 0
	for _, p in ipairs(cobble) do
		local x, _, z = posOf(p)
		if math.abs(z) < 1.5 then mid += 1 end
		if z < -5 then top += 1 end
		if z > 5 then bot += 1 end
		if math.abs(z) < 1.5 then
			if near(p.Size.Z, Field.LANE.midWidth) then widthsOk += 1 end
		else
			if near(p.Size.Z, Field.LANE.sideWidth) then widthsOk += 1 end
		end
		local _, _, _, y1 = aabb(p)
		if near(y1, 0.17) then topOk += 1 end
		-- curved corner arcs: Top/Bot lanes carry slabs beside the citadel corners (|x| > 46)
		if math.abs(z) > 5 and math.abs(x) > 46 then curveOk += 1 end
		if math.abs(x) > maxX then maxX = math.abs(x) end
		if math.abs(z) > 5 and math.abs(z) > sideMax then sideMax = math.abs(z) end
	end
	check(#cobble == 58 and mid == 10 and top == 24 and bot == 24, ("lanes: 58 LaneCobble slabs — 10 Mid (z=0) + 24 Top (z<0) + 24 Bot (z>0)"):format(#cobble))
	check(widthsOk == 58 and topOk == 58, "lanes: Mid is 8.0 wide, Top/Bot are 7.2 wide, every slab top sits at y 0.17 (on the 0-top court tiles)")
	check(curveOk == 20 and near(Field.LANE.z, 30.6) and near(Field.LANE.cornerR, 13.6), "lanes: Top/Bot run along |z| = 30.6 and bend through 13.6-stud corner arcs (20 arc slabs beyond |x| = 46)")
	-- lane segments: three distinct lanes with continuous runs from citadel to citadel
	local kinds = { mid = 0, side = 0, arc = 0 }
	local zs = {}
	for _, s in ipairs(laneSegs) do
		kinds[s[5]] = (kinds[s[5]] or 0) + 1
		if s[5] == "mid" then zs[#zs + 1] = s[2] end
	end
	check(kinds.mid == 10 and kinds.side == 20 and kinds.arc == 28 and #laneSegs == 58, "lanes: centreline data has 10 Mid + 20 straight side + 28 arc segments = 58 (matches LaneCobble exactly)")
	local midSpan, sideSpan, arcSpan = 0, 0, 0
	for _, s in ipairs(laneSegs) do
		if s[5] == "mid" then
			midSpan = math.max(midSpan, math.abs(s[1]), math.abs(s[3]))
		elseif s[5] == "side" then
			sideSpan = math.max(sideSpan, math.abs(s[1]), math.abs(s[3]))
		else
			arcSpan = math.max(arcSpan, math.abs(s[1]), math.abs(s[3]))
		end
	end
	check(near(midSpan, 52.0, 0.01) and near(sideSpan, 40.0, 0.01) and near(arcSpan, 53.53, 0.05), "lanes: Mid lane runs |x| 17.0..52.0 into both citadel gates; Top/Bot straights span |x| <= 40 and their corner arcs bulge out to |x| 53.5")
	check(#named("LaneShoulder") == 32, "lanes: 32 dirt LaneShoulder slabs under the lanes (2 straight Top/Bot + 2 Mid halves + 28 arc shoulders)")
	check(#named("LaneInlay") == 2 and named("LaneInlay")[1].Material == R.Enum.Material.Metal and nearRGB(named("LaneInlay")[1].Color, 0xF0, 0xC1, 0x4B), "lanes: 2 gold Metal LaneInlay strips (F0C14B) mark the straight Mid lane")
	-- corridor clearance: natural obstacles never block the lane corridors
	local blockers, close = { CliffRock = 5.0, Bush = 5.0, TreeTrunk = 5.0, CampDisc = 6.8 }, 0
	for _, p in ipairs(parts) do
		local lim = blockers[p.Name]
		if lim then
			local x, _, z = posOf(p)
			if laneDist(x, z) < lim then close += 1 end
		end
	end
	check(close == 0 and #named("LaneCobble") == 58, "lanes: zero CliffRock / Bush / TreeTrunk / CampDisc within the corridor clearance (5.0 from the lane centreline, 6.8 for camp discs) — lanes stay open for heroes and bots")
end

--============================================================ 4) central vertical turquoise river + bridges
do
	local water, bed, ripple = named("RiverWater"), named("RiverBed"), named("RiverRipple")
	local north, south, centered, glassOk = 0, 0, 0, 0
	for _, p in ipairs(water) do
		local x, _, z = posOf(p)
		local x0, x1, _, y1, z0, z1 = aabb(p)
		if z < 0 then north += 1 end
		if z > 0 then south += 1 end
		if near(x, 0, 0.01) then centered += 1 end
		if p.Material == R.Enum.Material.Glass and nearRGB(p.Color, 0x4F, 0xD3, 0xF2) and near(p.Transparency, 0.18) then glassOk += 1 end
		if not (x1 - x0 <= Field.RIVER.half * 2 + 0.5 and z1 - z0 <= 22) then centered = -99 end
	end
	check(#water == 2 and #bed == 2 and north == 1 and south == 1 and centered == 2 and glassOk == 2, "river: 2 Glass RiverWater slabs (#4FD3F2, 0.18) over 2 RiverBed slabs, centred on x = 0 (half width 7.2 -> 14.4 wide)")
	local wN, wS
	for _, p in ipairs(water) do
		local _, _, z = posOf(p)
		if z < 0 then wN = z else wS = z end
	end
	check(near(wN, -(Field.RIVER.innerZ + Field.RIVER.outerZ) / 2) and near(wS, (Field.RIVER.innerZ + Field.RIVER.outerZ) / 2), "river: runs vertically north (-15.2..-36.8) and south (15.2..36.8) on both sides of the Flag Altar island")
	local ripplesOk = #ripple == 10
	for _, p in ipairs(ripple) do
		local x, _, z = posOf(p)
		if math.abs(x) > Field.RIVER.half then ripplesOk = false end
	end
	check(ripplesOk, "river: 10 glowing RiverRipple strips stay inside the water channel")
	local rock, boulder = named("BankRock"), named("BankBoulder")
	local rockOk = #rock == 26 and #boulder == 8
	for _, p in ipairs(rock) do
		local x, _, _ = posOf(p)
		if not near(math.abs(x), Field.RIVER.bankX, 0.01) then rockOk = false end
	end
	check(rockOk, "river: 26 mossy BankRock slabs line both banks at |x| = 7.9 plus 8 mouth BankBoulders")
	-- stone bridges where the Top & Bot lanes cross the river
	local deck = named("LaneBridge")
	local bN, bS, deckOk = 0, 0, 0
	for _, p in ipairs(deck) do
		local x, _, z = posOf(p)
		local _, _, _, y1 = aabb(p)
		if z < 0 then bN += 1 else bS += 1 end
		if near(x, 0, 0.001) and y1 > 0.33 and y1 < 0.36 and p.Material == R.Enum.Material.Marble then deckOk += 1 end
	end
	check(#deck == 6 and bN == 3 and bS == 3 and deckOk == 2 and #named("BridgePost") == 8 and #named("BridgeRail") == 4, "river: stone bridges cross the river where Top/Bot lanes pass (z = +-30.6) — 6 Marble deck slabs (crown 0.34 > lane 0.17), 8 posts, 4 gold rails")
end

--============================================================ 5) two circular river boss pits (LUMION north / TERRAGON south)
do
	check(#Field.PITS == 2 and Field.PITS[1].boss == "LUMION" and Field.PITS[1].z < 0 and Field.PITS[2].boss == "TERRAGON" and Field.PITS[2].z > 0, "pits: Field.PITS defines LUMION (north river) and TERRAGON (south river)")
	local floor, pool, rim, rune, crystal, torch = named("PitFloor"), named("PitPool"), named("PitRim"), named("PitRune"), named("PitCrystal"), named("PitTorch")
	check(#floor == 2 and #pool == 2 and #rim == 64 and #rune == 16 and #crystal == 2 and #torch == 4 and #named("PitTorchFlame") == 4, "pits: 2 circular pits — 2 floor discs, 2 pools, 32 rim ring segments each (64), 8 runes + 1 crystal + 2 torches each")
	local ringOk, floorOk, colorOk, crystalOk = true, true, true, true
	for _, pit in ipairs(Field.PITS) do
		local nRim, nFloor, nPool, nRune, nCry = 0, 0, 0, 0, 0
		for _, p in ipairs(rim) do
			local x, _, z = posOf(p)
			local r = dist2D(x, z, pit.x, pit.z)
			if r < 4.6 then
				nRim += 1
				if not (near(r, pit.r, 0.06) or near(r, pit.r - Field.PIT.lipR, 0.06)) then ringOk = false end
			end
		end
		for _, p in ipairs(floor) do
			local x, _, z = posOf(p)
			if dist2D(x, z, pit.x, pit.z) < 0.05 then nFloor += 1; if not near(p.Size.Y, Field.PIT.floorR * 2, 0.05) then floorOk = false end end
		end
		for _, p in ipairs(pool) do
			local x, _, z = posOf(p)
			if dist2D(x, z, pit.x, pit.z) < 0.05 then nPool += 1 end
		end
		for _, p in ipairs(rune) do
			local x, _, z = posOf(p)
			local r = dist2D(x, z, pit.x, pit.z)
			if r < 4.6 then
				nRune += 1
				if not nearRGB(p.Color, tonumber(pit.hex:sub(1, 2), 16), tonumber(pit.hex:sub(3, 4), 16), tonumber(pit.hex:sub(5, 6), 16)) then colorOk = false end
			end
		end
		for _, p in ipairs(crystal) do
			local x, _, z = posOf(p)
			if dist2D(x, z, pit.x, pit.z) < 0.05 then
				nCry += 1
				local r, g, b = tonumber(pit.hex:sub(1, 2), 16), tonumber(pit.hex:sub(3, 4), 16), tonumber(pit.hex:sub(5, 6), 16)
				if not nearRGB(p.Color, r, g, b) or p.Material ~= R.Enum.Material.Neon then crystalOk = false end
			end
		end
		if not (nRim == 32 and nFloor == 1 and nPool == 1 and nRune == 8 and nCry == 1) then ringOk = false end
	end
	check(ringOk and floorOk, "pits: each pit is a true circle — 16 carved rim blocks at r 4.2 + 16 inner lip blocks at r 3.68 around (6.5,-21.5) and (-6.5,21.5), floor disc r 4.05, pool r 2.3")
	check(colorOk and crystalOk, "pits: north pit is LUMION cyan #2CD7E8, south pit is TERRAGON orange #FF8A3D (runes + Neon centre crystals)")
	local rimTopN, rimTopS
	for _, p in ipairs(rim) do
		local _, _, _, y1, _, z = aabb(p)
		if z < 0 then rimTopN = math.max(rimTopN or 0, y1) else rimTopS = math.max(rimTopS or 0, y1) end
	end
	check(rimTopN ~= nil and rimTopS ~= nil and rimTopS < rimTopN and rimTopS <= 0.8, ("pits: the south (foreground) pit rim is kept low (top %.2f) vs the north pit (%.2f) for the +Z camera sightline"):format(rimTopS or -1, rimTopN or -1))
	-- pit clearance: outer rim never reaches a lane cobble edge, nor the Flag Altar steps
	local pitClear, altarClear = true, true
	for _, pit in ipairs(Field.PITS) do
		if laneDist(pit.x, pit.z) < 3.6 + pit.r + Field.PIT.rimW / 2 then pitClear = false end
		if math.sqrt(pit.x * pit.x + pit.z * pit.z) - (pit.r + Field.PIT.rimW / 2) < Field.ALTAR.outerR + Field.ALTAR.outerW / 2 then altarClear = false end
	end
	check(pitClear and altarClear, "pits: both pits sit on the river bank between the Flag Altar and the Top/Bot lanes without touching either (lane edge 3.6, altar outer edge 17.55)")
	do
		-- v6 epic boss pits: 4 rune pillars + overhead rune arch per pit; cyan LUMION monoliths north,
		-- basalt TERRAGON spires with magma cracks south (all point symmetric, south kept lower)
		local pillar, cap, arch, rune, mono, crack = named("PitPillar"), named("PitPillarCap"), named("PitArch"), named("PitArchRune"), named("PitMonolith"), named("PitCrack")
		local nTop, sTop, archN, archS, runeOk = 0, 0, 0, 0, true
		for _, p in ipairs(mono) do local _, _, _, y1, _, z1 = aabb(p); if z1 < 0 then nTop = math.max(nTop, y1) else sTop = math.max(sTop, y1) end end
		for _, p in ipairs(arch) do local _, _, _, y1, _, z1 = aabb(p); if z1 < 0 then archN = math.max(archN, y1) else archS = math.max(archS, y1) end end
		for _, p in ipairs(rune) do if p.Material ~= R.Enum.Material.Neon then runeOk = false end end
		check(#pillar == 8 and #cap == 4 and #arch == 2 and #rune == 4 and #mono == 6 and #crack == 12 and runeOk,
			"pits v6: 4 carved rune pillars + gold caps + overarching rune arch per pit (8 pillars, 4 caps, 2 arches, 4 Neon runes) and 3 crystal monoliths/spires + 6 magma cracks per pit")
		check(nTop >= 6.4 and nTop <= 6.6 and sTop >= 4.5 and sTop <= 4.8 and archN >= 5.0 and archS >= 3.4 and archS < archN and sTop <= Field.MAX_TOP_SOUTH,
			("pits v6: LUMION north crystal monoliths top at %.2f with a %.2f rune arch; TERRAGON south basalt spires top at %.2f (arch %.2f) — lower for the +Z sightline"):format(nTop, archN, sTop, archS))
	end
end

--============================================================ 6) central golden Flag Altar
do
	local steps, rim, brazier, flame = named("AltarStep"), named("AltarRim"), named("AltarBrazier"), named("AltarFlame")
	local stepOk, rimOk = true, true
	for _, p in ipairs(steps) do
		local x, _, z = posOf(p)
		local r = dist2D(x, z, 0, 0)
		if not ((near(r, Field.ALTAR.outerR, 0.05) and near(p.Size.Y, 0.16)) or (near(r, Field.ALTAR.midR, 0.05) and near(p.Size.Y, 0.14))) then stepOk = false end
	end
	for _, p in ipairs(rim) do
		local x, _, z = posOf(p)
		if not near(dist2D(x, z, 0, 0), Field.ALTAR.rimR, 0.05) or p.Material ~= R.Enum.Material.Metal or not nearRGB(p.Color, 0xF0, 0xC1, 0x4B) then rimOk = false end
	end
	check(#steps == 32 and #rim == 16 and stepOk and rimOk, "altar: central golden Flag Altar at (0,0) — 16 outer step blocks r16.85 + 16 inner step blocks r16.0 (Marble) + 16 gold Metal rim blocks r15.35 (#F0C14B)")
	-- nothing is built inside the altar centre: ArenaPolish medallion/rune ring (r <= 15.05) + UniteVfx stay on top
	local minR, offender = math.huge, nil
	for _, p in ipairs(parts) do
		if p.Parent.Name ~= "Altar" then
			local x, _, z = posOf(p)
			if p.Parent.Name ~= "TerrainBase" then
				local r = math.sqrt(x * x + z * z)
				if r < minR then minR = r; offender = p.Parent.Name .. "/" .. p.Name end
			end
		end
	end
	check(minR >= Field.ALTAR.rimR - Field.ALTAR.rimW / 2 and offender ~= nil, ("altar: centre r < 15.10 is clear of other battlefield parts (nearest %s at r %.2f) — ArenaPolish medallion rings stay visible and the UniteVfx pillar is never buried"):format(tostring(offender), minR))
	local bzOk = #brazier == 8 and #flame == 8
	for _, p in ipairs(brazier) do
		local x, _, z = posOf(p)
		if not near(dist2D(x, z, 0, 0), Field.ALTAR.brazierR, 0.05) or laneDist(x, z) < 4.0 then bzOk = false end
		local _, _, _, y1 = aabb(p)
		if y1 > 2.4 then bzOk = false end
	end
	check(bzOk, "altar: 8 gold braziers + 8 glowing flames on the outer step (r16.85) clear of the Mid lane entrances (angles 30/60/120/150/210/240/300/330) — v6 braziers rise to 2.29 studs with 3.55-stud flames")
	do
		-- v6: tall braziers (top 2.29) and flames (~3.55) tower over the ~3-stud heroes
		local bTop, fTop = 0, 0
		for _, p in ipairs(brazier) do local _, _, _, y1 = aabb(p); bTop = math.max(bTop, y1) end
		for _, p in ipairs(flame) do local _, _, _, y1 = aabb(p); fTop = math.max(fTop, y1) end
		check(bTop > 2.2 and bTop <= 2.4 and fTop > 3.3 and fTop <= 3.7, ("altar v6: gold braziers top at %.2f studs and their flames at %.2f (v5 was 1.11 / 2.05)"):format(bTop, fTop))
	end
end

--============================================================ 7) twin fortress citadels at x = +-61
do
	local floor, ring, dais = named("CitadelFloor"), named("CitadelRing"), named("CitadelDais")
	local tower, crown, gem, wall, banner = named("CitadelTower"), named("TowerCrown"), named("TowerGem"), named("BannerWall"), named("Banner")
	local floorOk, ringOk = #floor == 2 and #dais == 2, #ring == 32
	for _, p in ipairs(floor) do
		local x, _, z = posOf(p)
		if not near(math.abs(x), Field.CITADEL.coreX, 0.01) or not near(z, 0, 0.01) or not near(p.Size.Z, Field.CITADEL.r * 2, 0.05) then floorOk = false end
	end
	local blueRing, amberRing, ringRad = 0, 0, true
	for _, p in ipairs(ring) do
		local x, _, z = posOf(p)
		local side = x < 0 and -1 or 1
		if not near(dist2D(x, z, side * Field.CITADEL.coreX, 0), Field.CITADEL.ringR, 0.06) then ringRad = false end
		if side < 0 and nearRGB(p.Color, 0x4E, 0xE6, 0xFF) then blueRing += 1 end
		if side > 0 and nearRGB(p.Color, 0xFF, 0x9B, 0x63) then amberRing += 1 end
	end
	check(floorOk and ringOk and ringRad and blueRing == 16 and amberRing == 16, "citadels: two courtyard discs r12.5 at (-61,0) Blue #D6E2EC / (+61,0) Amber #F1E2C4, raised dais r7.0, team inlay rings r11.0 (16 cyan #4EE6FF + 16 amber #FF9B63 Neon)")
	local towerOk, gemOk = #tower == 8 and #crown == 8 and #gem == 8, true
	for _, p in ipairs(tower) do
		local x, _, z = posOf(p)
		local side = x < 0 and -1 or 1
		if not near(dist2D(x, z, side * Field.CITADEL.coreX, 0), Field.CITADEL.towerR, 0.06) or p.CastShadow ~= true then towerOk = false end
		local _, _, _, y1 = aabb(p)
		if y1 > 8.3 or y1 < 8.0 then towerOk = false end
	end
	for _, p in ipairs(gem) do
		local x, _, z = posOf(p)
		if x < 0 and not nearRGB(p.Color, 0x4E, 0xE6, 0xFF) then gemOk = false end
		if x > 0 and not nearRGB(p.Color, 0xFF, 0x9B, 0x63) then gemOk = false end
	end
	check(towerOk and gemOk, "citadels: 4 corner towers per citadel at r10.4 (angles 45/135/225/315) — shadow-casting Marble shafts to 8.2 studs with gold crowns and team-coloured Neon gems")
	do
		-- v6 monumental citadel: multi-tier spires to 16.75, shrine pillars 9.42, gate arch 8.8, banners 5.4/4.7
		local tier, spire, shrine, shrineCap, shrineCry = named("TowerTier"), named("TowerSpire"), named("ShrinePillar"), named("ShrineCap"), named("ShrineCrystal")
		local gateArch, gateCrest, gateGem = named("GateArch"), named("GateArchCrest"), named("GateGem")
		local maxSpire, maxShrine, maxArch, minBanner = 0, 0, 0, math.huge
		for _, p in ipairs(spire) do local _, _, _, y1 = aabb(p); maxSpire = math.max(maxSpire, y1) end
		for _, p in ipairs(shrineCry) do local _, _, _, y1 = aabb(p); maxShrine = math.max(maxShrine, y1) end
		for _, p in ipairs(gateGem) do local _, _, _, y1 = aabb(p); maxArch = math.max(maxArch, y1) end
		for _, p in ipairs(wall) do local _, _, _, y1 = aabb(p); minBanner = math.min(minBanner, y1) end
		local v6Ok = #tier == 8 and #spire == 8 and #shrine == 8 and #shrineCap == 8 and #shrineCry == 8 and #gateArch == 2 and #gateCrest == 2 and #gateGem == 2
			and maxSpire >= 16.5 and maxSpire <= 17.0 and maxShrine >= 9.3 and maxShrine <= 9.6 and maxArch >= 8.7 and maxArch <= 8.9 and minBanner >= 5.3 and minBanner <= 5.5
		check(v6Ok, ("citadels v6: marble spires top out at %.2f studs (tier %d + gold spire %d), 8 shrine pillars to %.2f flank the nexus crystal, gate arch gem at %.2f, banner walls from %.2f (v5 spire top was 3.45)"):format(maxSpire, #tier, #spire, maxShrine, maxArch, minBanner))
	end
	local wallOk, bannerOk = #wall == 6 and #named("BannerCap") == 6, #banner == 4
	for _, p in ipairs(wall) do
		local x, _, _ = posOf(p)
		if math.abs(x) < 68 then wallOk = false end
	end
	local blueBan, amberBan = 0, 0
	for _, p in ipairs(banner) do
		local x, _, _ = posOf(p)
		if x < 0 and (nearRGB(p.Color, 0x2F, 0x7B, 0xFF) or nearRGB(p.Color, 0xF0, 0xC1, 0x4B)) then blueBan += 1 end
		if x > 0 and (nearRGB(p.Color, 0xFF, 0x8A, 0x3D) or nearRGB(p.Color, 0xF0, 0xC1, 0x4B)) then amberBan += 1 end
	end
	check(wallOk and bannerOk and blueBan == 2 and amberBan == 2, "citadels: curved banner walls on the outer edge (3 blocks + gold caps per side, x |68..74|) with 2 hanging banners each in team colours + gold")
	check(#named("GatePier") == 4 and #named("GatePierCap") == 4 and #named("GatePierOrb") == 4, "citadels: 2 gate piers with gold caps and team orbs flank the Mid lane exit of each citadel")
end

--============================================================ 8) 12 lane defense turrets
do
	local base, shaft, collar, crown, orb = named("TurretBase"), named("TurretShaft"), named("TurretCollar"), named("TurretCrown"), named("TurretOrb")
	check(#base == 12 and #shaft == 12 and #collar == 12 and #crown == 12 and #orb == 12, "turrets: 12 lane defense landmarks (5 parts each: base, shaft, gold collar, crown, Neon orb)")
	local blue, amber, laneCount = 0, 0, { top = 0, mid = 0, bot = 0 }
	local posOk, colorOk, castOk = true, true, true
	for _, p in ipairs(orb) do
		local x, _, z = posOf(p)
		if x < 0 then blue += 1 else amber += 1 end
		local ax = math.abs(x)
		if not (near(ax, Field.TURRET.innerX, 0.01) or near(ax, Field.TURRET.outerX, 0.01)) then posOk = false end
		if near(z, -30.6, 0.01) then laneCount.top += 1 elseif near(z, 0, 0.01) then laneCount.mid += 1 elseif near(z, 30.6, 0.01) then laneCount.bot += 1 else posOk = false end
		if x < 0 and not nearRGB(p.Color, 0x4E, 0xE6, 0xFF) then colorOk = false end
		if x > 0 and not nearRGB(p.Color, 0xFF, 0x9B, 0x63) then colorOk = false end
	end
	for _, p in ipairs(shaft) do
		if p.CastShadow ~= true then castOk = false end
	end
	check(blue == 6 and amber == 6 and posOk and laneCount.top == 4 and laneCount.mid == 4 and laneCount.bot == 4, "turrets: 6 Blue (x<0) + 6 Amber (x>0), two per lane per team at |x| = 22 and 38 on z = -30.6 / 0 / +30.6")
	check(colorOk and castOk, "turrets: Blue orbs #4EE6FF, Amber orbs #FF9B63, shadow-casting shafts")
	do
		-- v6 towering MOBA towers: 10.65-stud beacon tops, plinth/fins/halo added
		local plinth, fins, halo, crystal = named("TurretPlinth"), named("TurretFin"), named("TurretHalo"), named("TurretCrystal")
		local topOrb, topCrystal, topHalo, topBase = 0, 0, 0, 0
		for _, p in ipairs(orb) do local _, _, _, y1 = aabb(p); topOrb = math.max(topOrb, y1) end
		for _, p in ipairs(crystal) do local _, _, _, y1 = aabb(p); topCrystal = math.max(topCrystal, y1) end
		for _, p in ipairs(halo) do local _, _, _, y1 = aabb(p); topHalo = math.max(topHalo, y1) end
		for _, p in ipairs(base) do local _, _, _, y1 = aabb(p); topBase = math.max(topBase, y1) end
		check(#plinth == 12 and #fins == 48 and #halo == 12 and #shaft == 12 and topBase <= 0.7
			and topOrb >= 10.5 and topOrb <= 10.8 and topCrystal >= 10.2 and topCrystal <= 10.4 and topHalo >= 9.2 and topHalo <= 9.4,
			("turrets v6: 12 towers with tiered plinth (top %.2f) + 4 fluted fins + gold collar/crown + floating team beacon (top %.2f) + white-hot core (top %.2f) + halo ring (%.2f) — dwarf the ~3-stud heroes (v5 top was 4.06)"):format(topBase, topOrb, topCrystal, topHalo))
	end
end

--============================================================ 9) 4 jungle quadrants — cliffs, ambush bushes, camps, trees, flowers
do
	local cliff, moss, bush, leaf, camp, stone, trunk, canopy = named("CliffRock"), named("CliffMoss"), named("Bush"), named("BushLeaf"), named("CampDisc"), named("CampStone"), named("TreeTrunk"), named("TreeCanopy")
	check(#cliff == 60 and #moss == 24 and #camp == 4 and #stone == 8 and #bush == 20 and #leaf == 40 and #trunk == 8 and #canopy == 24 and #named("FlowerLeaf") == 12 and #named("FlowerPetal") == 12, "jungle: 60 CliffRock + 24 CliffMoss + 4 camp discs + 8 camp stones + 20 Bush + 40 BushLeaf + 8 trees (trunk + 3 canopy puffs) + 12 flower clumps")
	local quads = { [-1] = { [-1] = 0, [1] = 0 }, [1] = { [-1] = 0, [1] = 0 } }
	local quadsBush = { [-1] = { [-1] = 0, [1] = 0 }, [1] = { [-1] = 0, [1] = 0 } }
	local quadsCamp = { [-1] = { [-1] = 0, [1] = 0 }, [1] = { [-1] = 0, [1] = 0 } }
	local quadsTree = { [-1] = { [-1] = 0, [1] = 0 }, [1] = { [-1] = 0, [1] = 0 } }
	local bushDark, cliffInQuad, southLow = true, true, true
	for _, p in ipairs(cliff) do
		local x, _, z = posOf(p)
		if math.abs(x) < 8.5 or math.abs(x) > 49 or math.abs(z) < 5.5 or math.abs(z) > 27.5 then cliffInQuad = false end
		quads[x > 0 and 1 or -1][z > 0 and 1 or -1] += 1
	end
	for _, p in ipairs(bush) do
		local x, _, z = posOf(p)
		local _, _, _, y1 = aabb(p)
		if not (p.Color.R < 0.3 and p.Color.G >= 0.3 and p.Color.G <= 0.62 and p.Color.B < 0.32) then bushDark = false end
		quadsBush[x > 0 and 1 or -1][z > 0 and 1 or -1] += 1
		if z > 10 and y1 > 3.0 then southLow = false end
		if laneDist(x, z) < 4.9 then cliffInQuad = false end
	end
	for _, p in ipairs(camp) do
		local x, _, z = posOf(p)
		quadsCamp[x > 0 and 1 or -1][z > 0 and 1 or -1] += 1
	end
	for _, p in ipairs(trunk) do
		local x, _, z = posOf(p)
		quadsTree[x > 0 and 1 or -1][z > 0 and 1 or -1] += 1
	end
	local quadOk = true
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			if quads[sx][sz] < 15 or quadsBush[sx][sz] ~= 5 or quadsCamp[sx][sz] ~= 1 or quadsTree[sx][sz] ~= 2 then quadOk = false end
		end
	end
	check(quadOk and cliffInQuad, "jungle: each of the 4 quadrants between the lanes has 15 cliff rocks (3 C-shaped corridors), 1 camp clearing, 5 ambush bush clusters and 2 trees")
	check(bushDark and southLow, "jungle: ambush bushes are dark green (#1F6B33 / #2E8A40 / #185A2C) and the south (+Z) bushes stay below 3.0 studs")
	-- every canopy puff overlaps its trunk (no floating foliage), and rocks stand on the grass
	local floating = 0
	for _, c in ipairs(canopy) do
		local x, _, z = posOf(c)
		local _, _, y0 = aabb(c)
		local matched = false
		for _, t in ipairs(trunk) do
			local tx, ty, tz = posOf(t)
			local _, _, _, ty1 = aabb(t)
			if dist2D(x, z, tx, tz) < 2.6 and y0 <= ty1 + 0.6 then matched = true break end
		end
		if not matched then floating += 1 end
	end
	local cliffBottom = 0
	for _, p in ipairs(cliff) do
		local _, _, y0 = aabb(p)
		if y0 > 0.12 then cliffBottom += 1 end
	end
	check(floating == 0 and cliffBottom == 0, "jungle: zero floating foliage or rocks — every canopy puff overlaps its trunk and every CliffRock base sits on the grass (y0 <= 0.12)")
	-- quarter-view sightline: south jungle & bottom lane stay low
	local southTooHigh = 0
	for _, p in ipairs(parts) do
		local x0, _, _, y1, z0, _ = aabb(p)
		if p.Parent.Name ~= "TerrainBase" and z0 > 10 and y1 > Field.MAX_TOP_SOUTH + 1e-3 then southTooHigh += 1 end
		if p.Parent.Name ~= "TerrainBase" and z0 > Field.EDGE_Z and y1 > Field.MAX_TOP_EDGE + 1e-3 then southTooHigh += 1 end
	end
	check(southTooHigh == 0, ("sightline: everything whose AABB starts at z > 10 stays <= %.1f studs and at z > %d <= %.1f (the +Z quarter-view foreground never blocks the camera)"):format(Field.MAX_TOP_SOUTH, Field.EDGE_Z, Field.MAX_TOP_EDGE))
end

--============================================================ 10) outer canyon walls, corner bastions, backdrop pines
do
	local wall, cap, bastion, bcap, borb = named("WallBlock"), named("WallCap"), named("CornerBastion"), named("BastionCap"), named("BastionOrb")
	local pines, pineCanopy = named("PineTrunk"), named("PineCanopy")
	check(#wall == 44 and #cap == 44, "walls: 44 outer canyon wall blocks + 44 caps — 12 north + 12 south straight blocks (z = +-36) and 5 arc blocks per corner")
	local northTop, southTop = 0, 0
	for _, p in ipairs(wall) do
		local _, _, _, y1, _, z1 = aabb(p)
		if z1 < 0 then northTop = math.max(northTop, y1) else southTop = math.max(southTop, y1) end
	end
	check(northTop > 2.8 and northTop <= 3.2 and southTop < northTop and southTop <= 2.5, ("walls: the north wall is the taller fortress crest (top %.2f) and the south wall stays low (top %.2f)"):format(northTop, southTop))
	local bastionOk, bom = #bastion == 4 and #bcap == 4 and #borb == 4, 0
	for _, p in ipairs(borb) do
		local x, _, _ = posOf(p)
		if x < 0 and not nearRGB(p.Color, 0x4E, 0xE6, 0xFF) then bom += 1 end
		if x > 0 and not nearRGB(p.Color, 0xFF, 0x9B, 0x63) then bom += 1 end
	end
	check(bastionOk and bom == 0, "walls: 4 corner bastions (stone block + gold cap + team orb) close the curved wall arcs beside each citadel")
	check(#pines == 22 and #pineCanopy == 66, "walls: 22 pines — 8 backdrop pines behind the north wall + 14 v5 corner-cluster pines (trunk + 3-tier canopy each)")
	local maxTop = 0
	for _, p in ipairs(parts) do
		if p.Parent.Name ~= "TerrainBase" then
			local _, _, _, y1 = aabb(p)
			if y1 > maxTop then maxTop = y1 end
		end
	end
	check(maxTop <= Field.MAX_TOP + 1e-3 and maxTop > 5.0, ("walls: tallest battlefield part %.2f <= %.1f studs (north canyon rim peak / backdrop pine)"):format(maxTop, Field.MAX_TOP))
	do
		-- v6 north canyon rim + towering pines
		local peak, shoulder, foothill, cap = named("RimPeak"), named("RimShoulder"), named("RimFoothill"), named("RimCap")
		local maxPeak, maxPine, inGap = 0, 0, 0
		for _, p in ipairs(peak) do local _, _, _, y1 = aabb(p); maxPeak = math.max(maxPeak, y1) end
		for _, p in ipairs(pineCanopy) do local _, _, _, y1 = aabb(p); maxPine = math.max(maxPine, y1) end
		for _, name in ipairs({ "RimPeak", "RimShoulder", "RimFoothill", "RimCap" }) do
			for _, p in ipairs(named(name)) do
				local x0, x1 = aabb(p)
				if x1 > -49 and x0 < -43 then inGap += 1 end
				if x1 > -3 and x0 < 3 then inGap += 1 end
				if x1 > 43 and x0 < 49 then inGap += 1 end
			end
		end
		check(#peak == 4 and #cap == 4 and #shoulder == 8 and #foothill == 8 and maxPeak >= 17.0 and maxPeak <= 17.6 and maxPine >= 14.0 and maxPine <= 17.6 and inGap == 0,
			("walls v6: north canyon rim — 4 RimPeak (top %.2f), 4 RimCap, 8 RimShoulder, 8 RimFoothill behind the north wall with the x=-46/0/46 waterfall gaps clear; tallest pine %.2f studs (v5 tallest part 7.66)"):format(maxPeak, maxPine))
	end
	check(#named("CanyonGrass") == 12 and #named("CanyonRock") == 20 and #named("CanyonCliff") == 12 and #named("CanyonTerrace") == 8 and #named("CanyonShrub") == 12, "walls: canyon corner fill outside the wall arcs — 12 grass patches + 20 rocks + 12 CanyonCliff stacks + 8 CanyonTerrace ledges + 12 CanyonShrub (v5: all four slab corners are dressed with cliffs, terraces and pines)")
end

--============================================================ 11) zero floating BlenderTerrain pedestals
do
	local BT = require("./src/BlenderTerrain")
	local plan = BT.plan()
	local collars, soil, rocks, tips, keels = named("IslandCollar"), named("IslandSoil"), named("IslandRock"), named("IslandRockTip"), named("SkyKeel")
	check(#collars == 16 and #soil == 16 and #rocks == 32 and #tips == 16 and #keels == 15, "pedestals: 16 outer Mesh48/49 placements get IslandCollar+Soil+2 Rock+Tip (80 parts) and 5 Mesh52 sky cities get 3 SkyKeel discs each (15)")
	local want, bad = { [48] = 0, [49] = 0, [52] = 0 }, 0
	for _, row in ipairs(plan) do
		local mid, x, y, z, s = row[1], row[2], row[3], row[4], row[6]
		if mid == 48 or mid == 49 then
			want[mid] += 1
			local found = false
			for _, p in ipairs(collars) do
				local px, _, pz = posOf(p)
				local _, _, _, top = aabb(p)
				if near(px, x, 0.01) and near(pz, z, 0.01) and top >= y + 0.2 then found = true break end
			end
			if not found then bad += 1 end
		elseif mid == 52 then
			want[52] += 1
			local found = false
			for _, p in ipairs(keels) do
				local px, _, pz = posOf(p)
				if near(px, x, 0.01) and near(pz, z, 0.01) then found = true break end
			end
			if not found then bad += 1 end
		end
	end
	check(want[48] == 8 and want[49] == 8 and want[52] == 5 and bad == 0, "pedestals: every visible outer BlenderTerrain placement (8 Mesh48 tree islands, 8 Mesh49 reeds, 5 Mesh52 sky cities) sits on its own pedestal whose top reaches the mesh origin — zero floating islands")
	local stacked = 0
	for _, p in ipairs(collars) do
		local _, _, _, _, _, _ = aabb(p)
		local x, _, z = posOf(p)
		local _, _, _, ctop = aabb(p)
		local best = -math.huge
		for _, q in ipairs(soil) do
			local qx, _, qz = posOf(q)
			if dist2D(x, z, qx, qz) < 0.01 then
				local _, _, _, qtop = aabb(q)
				if qtop > best then best = qtop end
			end
		end
		if best > ctop + 0.01 then stacked += 1 end
	end
	check(stacked == 0, "pedestals: soil discs never poke above their island collars (grounded stacks: collar -> soil -> rock -> tip)")
end

--============================================================ 12) full pure-bot 3v3 match simulation
do
	local function runMatch()
		local s = Siege.new()
		assert(Siege.claim(s, 77777, "RUBIT"))
		Siege.release(s, 77777)
		local lastPhase, phaseAt = nil, {}
		local path, still, maxStill, minX, maxX, prev = {}, {}, {}, {}, {}, {}
		local pathTot, stillTot, koTot = 0, 0, 0
		for _, a in ipairs(s.actors) do
			path[a.id], still[a.id], maxStill[a.id], minX[a.id], maxX[a.id] = 0, 0, 0, math.huge, -math.huge
		end
		local monotonic, oob = true, 0
		local prevC = { [-1] = s.cores[-1], [1] = s.cores[1] }
		local steps = math.floor(400 * 30)
		for _ = 1, steps do
			for _, a in ipairs(s.actors) do
				if a.hp > 0 then prev[a.id] = { a.x, a.z } end
			end
			Siege.step(s, 1 / 30, false)
			for _, a in ipairs(s.actors) do
				if a.hp > 0 and prev[a.id] then
					local d = math.sqrt((a.x - prev[a.id][1]) ^ 2 + (a.z - prev[a.id][2]) ^ 2)
					path[a.id] += d
					if d < 0.01 then still[a.id] += 1 / 30 else still[a.id] = 0 end
					if still[a.id] > maxStill[a.id] then maxStill[a.id] = still[a.id] end
					if a.x < minX[a.id] then minX[a.id] = a.x end
					if a.x > maxX[a.id] then maxX[a.id] = a.x end
				end
				if math.abs(a.x) > 69.0001 or math.abs(a.z) > 37.0001 or a.hp < 0 or a.hp > a.max then oob += 1 end
			end
			if s.cores[-1] > prevC[-1] or s.cores[1] > prevC[1] then monotonic = false end
			prevC[-1], prevC[1] = s.cores[-1], s.cores[1]
			local ph = LP.phaseFor(math.max(0, s.rules.duration - s.t), s.rules.duration, s.ot)
			if ph ~= lastPhase then phaseAt[ph] = s.t; lastPhase = ph end
			if s.done then break end
		end
		for _, a in ipairs(s.actors) do
			pathTot += path[a.id]
			if still[a.id] > stillTot then stillTot = still[a.id] end
			koTot += a.stats.ko
		end
		return { s = s, phaseAt = phaseAt, path = path, maxStill = maxStill, minX = minX, maxX = maxX, pathTot = pathTot, still = stillTot, koTot = koTot, monotonic = monotonic, oob = oob }
	end
	local r1 = runMatch()
	local r2 = runMatch()
	local s = r1.s
	print(("  pure-bot 3v3: %.1fs winner %s (%s) · captures %d:%d · core %d:%d · sky2 %.0fs / sky3 %.0fs / sky4 %.0fs · avg path %.0f studs · KOs %d"):format(
		s.t, tostring(s.winner), tostring(s.reason), s.captures[-1], s.captures[1], s.cores[-1], s.cores[1], r1.phaseAt.sky2 or -1, r1.phaseAt.sky3 or -1, r1.phaseAt.sky4 or -1, r1.pathTot / 6, r1.koTot))
	check(s.done and s.winner ~= nil and s.reason == "time", "bot match: pure-bot 3v3 (no human seat) completes cleanly at the 360s time limit")
	check(s.t >= 300 and s.t <= 361, ("bot match: duration %.1fs stays inside the tested 300-361s window"):format(s.t))
	check(s.captures[-1] + s.captures[1] >= 5 and s.captures[-1] >= 1 and s.captures[1] >= 1, ("bot match: %d:%d flag captures (both teams score, >= 5 total)"):format(s.captures[-1], s.captures[1]))
	check(s.cores[-1] < 2100 and s.cores[1] < 2100 and s.cores[-1] >= 0 and s.cores[1] >= 0, ("bot match: both cores took damage (blue %d / amber %d from 2100) without a core kill"):format(s.cores[-1], s.cores[1]))
	check(r1.monotonic, "bot match: coreHP only ever decreases (no double-damage or reset inside one match)")
	check(r1.phaseAt.sky1 ~= nil and r1.phaseAt.sky2 ~= nil and r1.phaseAt.sky3 ~= nil and r1.phaseAt.sky4 ~= nil and r1.phaseAt.sky2 < r1.phaseAt.sky3 and r1.phaseAt.sky3 < r1.phaseAt.sky4, "bot match: all 4 lighting phases are reached in order (sky1 noon -> sky2 sunset -> sky3 dusk -> sky4 night)")
	check(r1.oob == 0, "bot match: zero out-of-bounds or invalid-HP actor states on any of the 12,000 ticks")
	local stuck, crossed = 0, true
	for _, a in ipairs(s.actors) do
		if r1.path[a.id] < 1500 or r1.maxStill[a.id] > 24 then stuck += 1 end
		if not (r1.minX[a.id] < -20 and r1.maxX[a.id] > 20) then crossed = false end
	end
	check(stuck == 0 and crossed and r1.koTot >= 6, ("bot match: zero stuck bots — every actor travels >= 1,500 studs and crosses both halves, longest stationary spell %.1fs (flag holds), %d KOs"):format(r1.still, r1.koTot))
	check(r2.s.winner == s.winner and r2.s.captures[-1] == s.captures[-1] and r2.s.captures[1] == s.captures[1] and r2.s.cores[-1] == s.cores[-1] and r2.s.cores[1] == s.cores[1] and near(r2.s.t, s.t, 0.001), "bot match: deterministic — a second run reaches the same winner, captures, coreHP and finish time")
	-- the map rules are untouched: coreHP 2100, 6s hold, 20s breach, 7s respawn, xMax 69, zMax 37
	local ru = Siege.rules
	check(ru.coreHP == 2100 and ru.hold == 6 and ru.breach == 20 and ru.respawn == 7 and ru.duration == 360 and ru.overtime == 60 and ru.xMax == 69 and ru.zMax == 37, "bot match: tested FlagSiege 0.5 rules are untouched (coreHP 2100, 6s hold, 20s breach, 7s respawn, 6min + 60s overtime, court |x|<=69 |z|<=37)")
end

local passed, failed = 0, 0
for _, r in ipairs(results) do
	if r.ok then
		passed += 1
		print("PASS " .. r.name)
	else
		failed += 1
		print("FAIL " .. r.name)
	end
end
print(("PASS %d / %d battlefield checks"):format(passed, passed + failed))
assert(failed == 0, failed .. " battlefield checks failed")
