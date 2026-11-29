--[[ ============================================================
  01_PalaceWorld  (Script)
  붙여넣는 곳 : ServerScriptService → Script, 이름 "01_PalaceWorld"

  초대형 궁궐 5개 구역을 파트로 짓는다.
    ① 정문   : 광화문 3문 · 해자 · 다리 · 성벽 · 동문/서문 누각
    ② 대광장 : 좌우 행각 · 소나무 · 석등 · 깃발 · 건설 터
    ③ 연못 누각 : 경회루 · 연못 · 다리
    ④ 정전   : 근정전 · 답도 · 어좌(HP 1000 목표지점)
    ⑤ 뒷산 성곽 : 5겹 능선 · 성벽(위에 건설 터 2곳)
  + 5개 구역 건설 터 45곳(빛나는 기단 + ProximityPrompt)
  + 자원 노드 24곳(목재/석재, ProximityPrompt 채집)
  + Lighting: Future 기술 · Sky · Atmosphere · Bloom
  ============================================================ ]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local Shared = require(ReplicatedStorage:WaitForChild("PalaceShared"))

-- ---------------------------------------------------------------- 색
local COL = {
	grass      = Color3.fromRGB(96, 132, 72),
	grassDark  = Color3.fromRGB(78, 110, 60),
	stone      = Color3.fromRGB(198, 190, 172),
	stoneLight = Color3.fromRGB(222, 214, 196),
	stoneDark  = Color3.fromRGB(146, 140, 126),
	stoneDeep  = Color3.fromRGB(112, 108, 98),
	wood       = Color3.fromRGB(126, 88, 58),
	woodDark   = Color3.fromRGB(82, 56, 38),
	pillar     = Color3.fromRGB(150, 45, 38),
	pillarDark = Color3.fromRGB(104, 30, 26),
	tile       = Color3.fromRGB(54, 60, 70),
	tileLight  = Color3.fromRGB(74, 82, 94),
	trim       = Color3.fromRGB(176, 138, 74),
	gold       = Color3.fromRGB(224, 176, 80),
	water      = Color3.fromRGB(58, 110, 132),
	rock       = Color3.fromRGB(96, 100, 88),
	rockDark   = Color3.fromRGB(70, 76, 68),
	leaf       = Color3.fromRGB(58, 96, 58),
	leafDark   = Color3.fromRGB(42, 72, 44),
	ridge      = Color3.fromRGB(66, 84, 62),
	ridgeFar   = Color3.fromRGB(74, 92, 74),
	red        = Color3.fromRGB(158, 52, 44),
	flag       = Color3.fromRGB(198, 74, 52),
}

-- ---------------------------------------------------------------- 기본 파트
local function P(parent, name, sx, sy, sz, x, y, z, color, opts)
	opts = opts or {}
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = Vector3.new(sx, sy, sz)
	p.CFrame = CFrame.new(x, y, z)
	if opts.ry then p.CFrame = p.CFrame * CFrame.Angles(0, opts.ry, 0) end
	if opts.rx then p.CFrame = p.CFrame * CFrame.Angles(opts.rx, 0, 0) end
	if opts.rz then p.CFrame = p.CFrame * CFrame.Angles(0, 0, opts.rz) end
	p.Color = color or COL.stone
	p.Material = opts.mat or Enum.Material.SmoothPlastic
	if opts.trans then p.Transparency = opts.trans end
	if opts.collide ~= nil then p.CanCollide = opts.collide else p.CanCollide = true end
	if opts.shape then p.Shape = opts.shape end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function cyl(parent, name, h, dia, x, y, z, color, opts)
	opts = opts or {}
	opts.shape = Enum.PartType.Cylinder
	opts.rz = (opts.rz or 0) + math.pi * 0.5
	return P(parent, name, h, dia, dia, x, y, z, color, opts)
end

-- 지붕 (용마루가 X축 방향 → 앞뒤(±Z)로 흘러내림)
local function roofZ(parent, x, y, z, w, d, h, color, ov)
	ov = ov or 2.5
	local half = math.max(d * 0.5, 1)
	local len = math.sqrt(half * half + h * h)
	local a = math.atan(h / half)
	P(parent, "roofFront", w + ov * 2, 0.9, len, x, y + h * 0.5, z + d * 0.25, color, { rx = a, mat = Enum.Material.Slate })
	P(parent, "roofBack", w + ov * 2, 0.9, len, x, y + h * 0.5, z - d * 0.25, color, { rx = -a, mat = Enum.Material.Slate })
	P(parent, "ridgeBeam", w + ov * 2 + 1.5, 1.8, 2.6, x, y + h, z, COL.trim, { mat = Enum.Material.Slate })
	P(parent, "eaveF", w + ov * 2, 1.0, 1.6, x, y - 0.5, z + d * 0.5 + ov * 0.5, COL.woodDark)
	P(parent, "eaveB", w + ov * 2, 1.0, 1.6, x, y - 0.5, z - d * 0.5 - ov * 0.5, COL.woodDark)
end

-- 지붕 (용마루가 Z축 방향 → 좌우(±X)로 흘러내림)
local function roofX(parent, x, y, z, w, d, h, color, ov)
	ov = ov or 2.5
	local half = math.max(w * 0.5, 1)
	local len = math.sqrt(half * half + h * h)
	local a = math.atan(h / half)
	P(parent, "roofEast", len, 0.9, d + ov * 2, x + w * 0.25, y + h * 0.5, z, color, { rz = -a, mat = Enum.Material.Slate })
	P(parent, "roofWest", len, 0.9, d + ov * 2, x - w * 0.25, y + h * 0.5, z, color, { rz = a, mat = Enum.Material.Slate })
	P(parent, "ridgeBeam", 2.6, 1.8, d + ov * 2 + 1.5, x, y + h, z, COL.trim, { mat = Enum.Material.Slate })
	P(parent, "eaveE", 1.6, 1.0, d + ov * 2, x + w * 0.5 + ov * 0.5, y - 0.5, z, COL.woodDark)
	P(parent, "eaveW", 1.6, 1.0, d + ov * 2, x - w * 0.5 - ov * 0.5, y - 0.5, z, COL.woodDark)
end

-- 기둥 줄
local function pillars(parent, x, y, z, dxs, dzs, h, dia)
	for _, px in ipairs(dxs) do
		for _, pz in ipairs(dzs) do
			cyl(parent, "pillar", h, dia, x + px, y + h * 0.5, z + pz, COL.pillar, { mat = Enum.Material.Wood })
			cyl(parent, "pillarBase", 1.4, dia + 1.4, x + px, y + 0.7, z + pz, COL.stoneLight, { mat = Enum.Material.Slate })
		end
	end
end

-- 소나무
local function pine(parent, x, z, scale, seed)
	local s = scale or 1
	local t = seed or 1
	cyl(parent, "pineTrunk", 7 * s, 1.5 * s, x, 3.5 * s, z, COL.woodDark, { trans = 0 })
	for i = 1, 3 do
		local r = (9 - i * 1.9) * s
		local yy = (6 + i * 3.1) * s
		P(parent, "pineLeaf", r, 2.4 * s, r, x + math.sin(t + i) * 0.6, yy, z + math.cos(t + i) * 0.6,
			(i % 2 == 0) and COL.leafDark or COL.leaf, { shape = Enum.PartType.Block, mat = Enum.Material.Grass })
	end
end

-- 활엽수
local function broadTree(parent, x, z, scale, seed)
	local s = scale or 1
	cyl(parent, "treeTrunk", 8 * s, 1.8 * s, x, 4 * s, z, COL.woodDark, {})
	P(parent, "treeCrown", 11 * s, 8 * s, 11 * s, x, 11 * s, z, COL.leaf, { shape = Enum.PartType.Ball, mat = Enum.Material.Grass })
	P(parent, "treeCrown2", 7 * s, 6 * s, 7 * s, x + 3 * s, 13 * s, z - 2 * s, COL.leafDark, { shape = Enum.PartType.Ball, mat = Enum.Material.Grass })
end

-- 석등
local function lantern(parent, x, z, y, scale)
	local s = scale or 1
	cyl(parent, "lanternBase", 1.2 * s, 3.4 * s, x, (y or 0) + 0.6 * s, z, COL.stoneDark, {})
	cyl(parent, "lanternPole", 5 * s, 1.2 * s, x, (y or 0) + 3.4 * s, z, COL.stone, {})
	P(parent, "lanternHead", 3.4 * s, 2.6 * s, 3.4 * s, x, (y or 0) + 6.6 * s, z, COL.stoneLight, { mat = Enum.Material.Neon, trans = 0.15 })
	P(parent, "lanternCap", 4.4 * s, 0.9 * s, 4.4 * s, x, (y or 0) + 8.2 * s, z, COL.tile, {})
end

-- 깃발
local function flag(parent, x, z, y, color)
	cyl(parent, "flagPole", 16, 0.7, x, (y or 0) + 8, z, COL.woodDark, {})
	P(parent, "flagCloth", 7, 4.2, 0.4, x + 3.6, (y or 0) + 13.6, z, color or COL.flag, { trans = 0.05 })
end

-- ---------------------------------------------------------------- 월드 초기화
local old = Workspace:FindFirstChild("PalaceWorld")
if old then old:Destroy() end

local world = Instance.new("Folder")
world.Name = "PalaceWorld"
world.Parent = Workspace

local function folder(name)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = world
	return f
end

local fGround = folder("Ground")
local fGate = folder("Zone_Gate")
local fPlaza = folder("Zone_Plaza")
local fPond = folder("Zone_Pond")
local fHall = folder("Zone_Hall")
local fRidge = folder("Zone_Ridge")
local fPads = folder("BuildPads")
local fNodes = folder("ResourceNodes")

-- ---------------------------------------------------------------- 0. 바닥
P(fGround, "Grass", 900, 2, 1400, 0, -1, 20, COL.grass, { mat = Enum.Material.Grass })
P(fGround, "PlazaPaving", 500, 0.4, 270, 0, 0.2, 318, COL.stone, { mat = Enum.Material.Cobblestone })
P(fGround, "GateRoad", 90, 0.4, 150, 0, 0.2, 470, COL.stoneLight, { mat = Enum.Material.Cobblestone })
P(fGround, "PondBank", 480, 0.4, 180, 0, 0.2, 92, COL.stoneDark, { mat = Enum.Material.Cobblestone })
P(fGround, "HallCourt", 480, 0.4, 210, 0, 0.2, -105, COL.stoneDark, { mat = Enum.Material.Cobblestone })
P(fGround, "RidgeYard", 420, 0.4, 120, 0, 0.2, -268, COL.grassDark, { mat = Enum.Material.Grass })

-- Keep the original roof unless a usable imported replacement is available.
local function placeGateRoof(parent, gateZ)
	local template = ReplicatedStorage:FindFirstChild("GateRoof")
	if not template or not template:IsA("Model") or not template.Archivable then
		warn("[PalaceDefense] ReplicatedStorage.GateRoof 없음 또는 모델 형식 오류 — 기본 정문 지붕 유지")
		return false
	end
	local roof = template:Clone()
	if not roof then return false end
	local hasMesh = false
	for _, child in ipairs(roof:GetDescendants()) do
		if child:IsA("MeshPart") then hasMesh = true end
		if child:IsA("BasePart") then
			child.Anchored = true
			child.CanCollide = false
			child.CanTouch = false
			child.CanQuery = false
		end
	end
	local placed = hasMesh and pcall(function()
		roof:PivotTo(CFrame.new(0, 55, gateZ))
	end)
	if not placed then
		roof:Destroy()
		warn("[PalaceDefense] GateRoof 메시 또는 배치 오류 — 기본 정문 지붕 유지")
		return false
	end
	roof.Parent = parent
	return true
end

-- ---------------------------------------------------------------- 1. 정문 (광화문 · 해자 · 성벽 · 동문/서문)
do
	local zWall = 470
	-- 해자
	P(fGate, "Moat", 660, 2, 62, 0, 0.6, 528, COL.water, { trans = 0.32, mat = Enum.Material.Water, collide = false })
	P(fGate, "MoatBed", 660, 0.6, 62, 0, -0.4, 528, COL.stoneDeep, { mat = Enum.Material.Sand })
	-- 다리
	P(fGate, "Bridge", 44, 1.4, 70, 0, 1.9, 528, COL.stoneLight, { mat = Enum.Material.Cobblestone })
	for i = -1, 1 do
		P(fGate, "BridgeRail", 3, 3.4, 70, i * 20, 3.4, 528, COL.stoneDark, {})
	end
	for i = 0, 5 do
		P(fGate, "BridgePost", 3.2, 4.4, 3.2, 21, 4.0, 500 + i * 12, COL.stone, {})
		P(fGate, "BridgePost", 3.2, 4.4, 3.2, -21, 4.0, 500 + i * 12, COL.stone, {})
	end
	-- 성벽 (가운데 광화문 · 좌우 협문을 남기고 4개 구간)
	local segs = {
		{ -300, -170 }, { -130, -40 }, { 40, 130 }, { 170, 300 },
	}
	for i, s in ipairs(segs) do
		local w = s[2] - s[1]
		P(fGate, "Wall" .. i, w, 40, 14, (s[1] + s[2]) * 0.5, 20, zWall, COL.stoneDark, { mat = Enum.Material.Slate })
		P(fGate, "WallCap" .. i, w, 2, 18, (s[1] + s[2]) * 0.5, 41, zWall, COL.stoneDeep, { mat = Enum.Material.Slate })
		-- 성벽 위 여장
		for t = 1, math.max(2, math.floor(w / 26)) do
			local bx = s[1] + (t - 0.5) * (w / math.max(2, math.floor(w / 26)))
			P(fGate, "Parapet" .. i, 12, 4, 3, bx, 44, zWall + 6, COL.stoneDeep, {})
		end
	end
	-- 광화문 (가운데 3문)
	local gz = zWall
	P(fGate, "GatePillarL", 14, 34, 22, -34, 17, gz, COL.stone, { mat = Enum.Material.Slate })
	P(fGate, "GatePillarR", 14, 34, 22, 34, 17, gz, COL.stone, { mat = Enum.Material.Slate })
	P(fGate, "GateLintel", 96, 8, 22, 0, 36, gz, COL.pillarDark, { mat = Enum.Material.Wood })
	P(fGate, "GateFloor", 110, 2, 34, 0, 40, gz, COL.wood, { mat = Enum.Material.WoodPlanks })
	pillars(fGate, 0, 41, gz, { -40, -14, 14, 40 }, { -12, 12 }, 14, 2.6)
	P(fGate, "GateHallWall", 96, 12, 26, 0, 48, gz, COL.pillar, { mat = Enum.Material.Wood, trans = 0.35 })
	if not placeGateRoof(fGate, gz) then
		roofZ(fGate, 0, 55, gz, 104, 40, 9, COL.tile, 5)
		roofZ(fGate, 0, 64, gz, 74, 28, 7, COL.tileLight, 3)
	end
	-- 문짝
	P(fGate, "DoorL", 24, 18, 2, -14, 9, gz - 12, COL.red, { mat = Enum.Material.Wood, trans = 0.2 })
	P(fGate, "DoorR", 24, 18, 2, 14, 9, gz - 12, COL.red, { mat = Enum.Material.Wood, trans = 0.2 })
	-- 협문 누각
	for _, sx in ipairs({ -150, 150 }) do
		P(fGate, "SideGateBase", 40, 30, 18, sx, 15, gz, COL.stoneDark, { mat = Enum.Material.Slate })
		P(fGate, "SideGateFloor", 44, 2, 24, sx, 31, gz, COL.wood, { mat = Enum.Material.WoodPlanks })
		pillars(fGate, sx, 32, gz, { -14, 14 }, { -8, 8 }, 10, 2.2)
		roofZ(fGate, sx, 43, gz, 48, 28, 7, COL.tile, 5)
	end
	-- 동문 · 서문 성벽 (좌우 성벽을 따라)
	for _, sx in ipairs({ -260, 260 }) do
		P(fGate, "SideWallA", 14, 40, 200, sx, 20, 462, COL.stoneDark, { mat = Enum.Material.Slate })
		P(fGate, "SideWallB", 14, 40, 520, sx, 20, 70, COL.stoneDark, { mat = Enum.Material.Slate })
		P(fGate, "SideWallCapA", 18, 2, 200, sx, 41, 462, COL.stoneDeep, {})
		P(fGate, "SideWallCapB", 18, 2, 520, sx, 41, 70, COL.stoneDeep, {})
		-- 동문·서문 누각 (기둥 위 누각)
		P(fGate, "GateTowerBase", 26, 40, 30, sx, 20, 330, COL.stoneDark, { mat = Enum.Material.Slate })
		P(fGate, "GateTowerFloor", 34, 2, 38, sx, 41, 330, COL.wood, { mat = Enum.Material.WoodPlanks })
		pillars(fGate, sx, 42, 330, { -10, 10 }, { -12, 0, 12 }, 12, 2.2)
		roofZ(fGate, sx, 55, 330, 38, 42, 9, COL.tile, 5)
		flag(fGate, sx + (sx > 0 and -22 or 22), 300, 0, COL.flag)
	end
	-- 길 안내 석등
	for _, sx in ipairs({ -60, 60 }) do
		lantern(fGate, sx, 440, 0, 1.0)
		lantern(fGate, sx, 500, 0, 1.0)
	end
end

-- ---------------------------------------------------------------- 2. 대광장
do
	-- 좌우 행각 (긴 회랑)
	for _, sx in ipairs({ -238, 238 }) do
		P(fPlaza, "CorridorBase", 30, 3, 220, sx, 1.5, 320, COL.stoneLight, { mat = Enum.Material.Slate })
		for z = 220, 420, 26 do
			cyl(fPlaza, "CorridorPillar", 13, 2.4, sx - 11, 7.5, z, COL.pillar, { mat = Enum.Material.Wood })
			cyl(fPlaza, "CorridorPillar", 13, 2.4, sx + 11, 7.5, z, COL.pillar, { mat = Enum.Material.Wood })
		end
		roofX(fPlaza, sx, 14, 320, 40, 218, 7, COL.tile, 4)
		P(fPlaza, "CorridorWall", 6, 9, 210, sx, 7, 320, COL.pillarDark, { mat = Enum.Material.Wood, trans = 0.25 })
	end
	-- 가로수 · 소나무 · 석등
	for i = 0, 8 do
		pine(fPlaza, -196, 232 + i * 24, 0.85 + (i % 3) * 0.12, i * 1.7)
		pine(fPlaza, 196, 240 + i * 24, 0.85 + (i % 2) * 0.16, i * 2.3)
	end
	for i = 0, 5 do
		lantern(fPlaza, -34, 214 + i * 36, 0, 1.0)
		lantern(fPlaza, 34, 226 + i * 36, 0, 1.0)
	end
	-- 깃발 · 바위
	flag(fPlaza, -286, 420, 0, COL.flag)
	flag(fPlaza, 286, 420, 0, COL.flag)
	flag(fPlaza, -286, 214, 0, COL.red)
	flag(fPlaza, 286, 214, 0, COL.red)
	for i = 0, 5 do
		P(fPlaza, "Rock", 10 + (i % 3) * 4, 6 + (i % 2) * 3, 9, -150 + i * 60, 3, 196, (i % 2 == 0) and COL.rock or COL.rockDark, { shape = Enum.PartType.Ball, mat = Enum.Material.Rock })
	end
	-- 광장 안쪽 넓은 계단 (대광장 → 연못 구역)
	P(fPlaza, "PlazaStep", 220, 1.2, 10, 0, 0.6, 186, COL.stoneLight, { mat = Enum.Material.Cobblestone })
end

-- ---------------------------------------------------------------- 3. 연못 누각 (경회루)
do
	-- 연못
	P(fPond, "Pond", 210, 2, 128, 0, 0.7, 95, COL.water, { trans = 0.28, mat = Enum.Material.Water, collide = false })
	P(fPond, "PondBed", 210, 0.6, 128, 0, -0.6, 95, COL.stoneDeep, { mat = Enum.Material.Sand })
	-- 연못 테두리
	P(fPond, "PondRimA", 214, 1.6, 6, 0, 0.8, 31, COL.stone, {})
	P(fPond, "PondRimB", 214, 1.6, 6, 0, 0.8, 159, COL.stone, {})
	P(fPond, "PondRimC", 6, 1.6, 128, -105, 0.8, 95, COL.stone, {})
	P(fPond, "PondRimD", 6, 1.6, 128, 105, 0.8, 95, COL.stone, {})
	-- 다리 (연못을 가로지르는 나무 다리, 진격로 x=45)
	P(fPond, "PondBridge", 18, 1.2, 150, 45, 1.6, 95, COL.wood, { mat = Enum.Material.WoodPlanks })
	P(fPond, "PondBridgeRailL", 1.6, 3, 150, 35, 3.4, 95, COL.woodDark, {})
	P(fPond, "PondBridgeRailR", 1.6, 3, 150, 55, 3.4, 95, COL.woodDark, {})
	for i = 0, 5 do
		P(fPond, "BridgePile", 3, 6, 3, 35, 1.4, 30 + i * 26, COL.woodDark, {})
		P(fPond, "BridgePile", 3, 6, 3, 55, 1.4, 30 + i * 26, COL.woodDark, {})
	end
	-- 경회루 (연못 위 누각)
	P(fPond, "GyeonghoeBase", 44, 4, 44, -45, 2, 95, COL.stoneLight, { mat = Enum.Material.Slate })
	P(fPond, "GyeonghoeBase2", 36, 2, 36, -45, 5, 95, COL.stone, { mat = Enum.Material.Slate })
	pillars(fPond, -45, 6, 95, { -13, 0, 13 }, { -13, 0, 13 }, 15, 2.4)
	P(fPond, "GyeonghoeFloor", 32, 1.2, 32, -45, 21.6, 95, COL.wood, { mat = Enum.Material.WoodPlanks })
	P(fPond, "GyeonghoeWall", 24, 8, 24, -45, 26, 95, COL.pillar, { mat = Enum.Material.Wood, trans = 0.45 })
	roofZ(fPond, -45, 30, 95, 40, 40, 8, COL.tile, 6)
	roofZ(fPond, -45, 39, 95, 26, 26, 8, COL.tileLight, 4)
	-- 연못가 소나무 · 석등
	pine(fPond, -150, 175, 1.0, 2.1)
	pine(fPond, 150, 175, 1.0, 3.3)
	pine(fPond, -155, 25, 0.95, 4.4)
	pine(fPond, 155, 25, 0.95, 5.5)
	lantern(fPond, -110, 178, 0, 1.0)
	lantern(fPond, 110, 178, 0, 1.0)
	-- 연꽃 자리 (작은 조명)
	for i = 0, 6 do
		P(fPond, "Lotus", 3.2, 0.4, 3.2, -80 + i * 27, 1.8, 60 + (i % 3) * 26, Color3.fromRGB(236, 158, 176), { shape = Enum.PartType.Ball, mat = Enum.Material.Neon, trans = 0.2 })
	end
end

-- ---------------------------------------------------------------- 4. 정전 (근정전 · 답도 · 어좌)
do
	-- 월대 (기단)
	P(fHall, "Woldae", 250, 6, 120, 0, 3, -95, COL.stoneLight, { mat = Enum.Material.Slate })
	P(fHall, "WoldaeTrim", 254, 1, 124, 0, 6.2, -95, COL.stone, {})
	-- 답도 (계단 4단)
	local steps = {
		{ z = -18, h = 1.5 }, { z = -24, h = 3.0 }, { z = -30, h = 4.5 }, { z = -36, h = 6.0 },
	}
	for i, s in ipairs(steps) do
		P(fHall, "Step" .. i, 92, s.h, 6.4, 0, s.h * 0.5, s.z, COL.stoneLight, { mat = Enum.Material.Cobblestone })
		P(fHall, "StepRailL" .. i, 6, s.h + 2, 6.4, -49, (s.h + 2) * 0.5, s.z, COL.stone, {})
		P(fHall, "StepRailR" .. i, 6, s.h + 2, 6.4, 49, (s.h + 2) * 0.5, s.z, COL.stone, {})
	end
	-- 근정전 (정면 90 · 측면 55 · 2층 지붕)
	P(fHall, "HallFloor", 96, 1.6, 60, 0, 6.8, -95, COL.wood, { mat = Enum.Material.WoodPlanks })
	pillars(fHall, 0, 7.5, -95, { -42, -14, 14, 42 }, { -25, 0, 25 }, 19, 3.2)
	P(fHall, "HallBeamF", 96, 3, 3, 0, 26, -70, COL.pillarDark, { mat = Enum.Material.Wood })
	P(fHall, "HallBeamB", 96, 3, 3, 0, 26, -120, COL.pillarDark, { mat = Enum.Material.Wood })
	P(fHall, "HallBracketF", 104, 3.4, 6, 0, 23.2, -70, COL.trim, { mat = Enum.Material.Wood })
	P(fHall, "HallBracketB", 104, 3.4, 6, 0, 23.2, -120, COL.trim, { mat = Enum.Material.Wood })
	-- 벽 (뒤쪽만 막고 앞은 열린 전각)
	P(fHall, "HallBackWall", 92, 15, 3, 0, 15, -122, COL.pillar, { mat = Enum.Material.Wood })
	P(fHall, "HallSideWallL", 3, 14, 48, -44, 14.5, -96, COL.pillar, { mat = Enum.Material.Wood })
	P(fHall, "HallSideWallR", 3, 14, 48, 44, 14.5, -96, COL.pillar, { mat = Enum.Material.Wood })
	roofZ(fHall, 0, 28, -95, 112, 76, 13, COL.tile, 7)
	roofZ(fHall, 0, 42, -95, 84, 52, 11, COL.tileLight, 5)
	-- 어좌 (목표지점)
	P(fHall, "ThroneStep", 34, 2.4, 26, 0, 7.4, -116, COL.stoneLight, { mat = Enum.Material.Slate })
	P(fHall, "ThroneSeat", 12, 4, 10, 0, 10.6, -116, COL.gold, { mat = Enum.Material.Metal })
	P(fHall, "ThroneBack", 12, 14, 2.4, 0, 17, -121, COL.gold, { mat = Enum.Material.Metal })
	P(fHall, "ThroneBackTop", 13, 2, 3.2, 0, 24.6, -121, COL.red, {})
	P(fHall, "ThroneCushion", 11, 1.4, 9, 0, 13, -116, COL.red, {})
	-- 어좌 일산(닫집)
	P(fHall, "CanopyRoof", 26, 1.4, 22, 0, 26, -116, COL.red, { mat = Enum.Material.Fabric })
	P(fHall, "CanopyRoof2", 20, 1.2, 17, 0, 27.6, -116, COL.trim, {})
	for _, cx in ipairs({ -11, 11 }) do
		for _, cz in ipairs({ -125, -107 }) do
			cyl(fHall, "CanopyPost", 13, 1.2, cx, 19.5, cz, COL.trim, { mat = Enum.Material.Metal })
		end
	end
	-- 정전 앞 석등 · 깃발
	lantern(fHall, -70, -20, 0, 1.2)
	lantern(fHall, 70, -20, 0, 1.2)
	flag(fHall, -100, -30, 0, COL.red)
	flag(fHall, 100, -30, 0, COL.red)
	pine(fHall, -215, -20, 0.9, 6.1)
	pine(fHall, 215, -20, 0.9, 7.2)
	pine(fHall, -215, -160, 0.9, 8.3)
	pine(fHall, 215, -160, 0.9, 9.4)
end

-- ---------------------------------------------------------------- 5. 뒷산 성곽 (5겹 능선 · 성벽)
do
	local zWall = -230
	-- 성벽 (가운데는 북문을 위해 비워 둔다)
	P(fRidge, "BackWallL", 250, 48, 16, -180, 24, zWall, COL.stoneDark, { mat = Enum.Material.Slate })
	P(fRidge, "BackWallR", 250, 48, 16, 180, 24, zWall, COL.stoneDark, { mat = Enum.Material.Slate })
	P(fRidge, "BackWallCapL", 254, 2, 20, -180, 49, zWall, COL.stoneDeep, {})
	P(fRidge, "BackWallCapR", 254, 2, 20, 180, 49, zWall, COL.stoneDeep, {})
	for i = 0, 14 do
		local px = -280 + i * 40
		if math.abs(px) >= 60 then
			P(fRidge, "Parapet", 26, 5, 4, px, 52, zWall + 8, COL.stoneDeep, {})
		end
	end
	-- 북문 (뒷산 성곽 너머 → 내전 → 어좌) — 4번째 침공 루트가 지나는 문
	P(fRidge, "NorthGatePillarL", 18, 44, 22, -56, 22, zWall, COL.stone, { mat = Enum.Material.Slate })
	P(fRidge, "NorthGatePillarR", 18, 44, 22, 56, 22, zWall, COL.stone, { mat = Enum.Material.Slate })
	P(fRidge, "NorthGateLintel", 130, 9, 22, 0, 45, zWall, COL.pillarDark, { mat = Enum.Material.Wood })
	P(fRidge, "NorthGateFloor", 96, 1.6, 30, 0, 42, zWall, COL.wood, { mat = Enum.Material.WoodPlanks })
	pillars(fRidge, 0, 43, zWall, { -40, -14, 14, 40 }, { -10, 10 }, 10, 2.2)
	roofZ(fRidge, 0, 52, zWall, 138, 42, 10, COL.tile, 6)
	roofZ(fRidge, 0, 62, zWall, 92, 26, 7, COL.tileLight, 4)
	P(fRidge, "NorthGateDoorL", 36, 20, 2, -20, 10, zWall + 9, COL.red, { mat = Enum.Material.Wood, trans = 0.25 })
	P(fRidge, "NorthGateDoorR", 36, 20, 2, 20, 10, zWall + 9, COL.red, { mat = Enum.Material.Wood, trans = 0.25 })
	P(fRidge, "NorthGateSign", 30, 6, 1.4, 0, 34, zWall + 10, COL.gold, { mat = Enum.Material.Neon, trans = 0.15 })
	-- 내전 마당과 정전 뒤로 내려가는 길 (북문 루트 시각화)
	P(fRidge, "InnerCourt", 320, 0.4, 200, 0, 0.25, -340, COL.stone, { mat = Enum.Material.Cobblestone })
	P(fRidge, "InnerPathA", 40, 0.4, 120, 0, 0.3, -175, COL.stoneLight, { mat = Enum.Material.Cobblestone })
	P(fRidge, "InnerPathB", 40, 0.4, 120, -130, 0.3, -195, COL.stoneLight, { mat = Enum.Material.Cobblestone })
	P(fRidge, "InnerPathC", 40, 0.4, 120, -150, 0.3, -85, COL.stoneLight, { mat = Enum.Material.Cobblestone })
	P(fRidge, "InnerPathD", 140, 0.4, 34, -95, 0.3, -32, COL.stoneLight, { mat = Enum.Material.Cobblestone })
	for _, lx in ipairs({ -96, 96, -180, 180 }) do
		lantern(fRidge, lx, -290, 0, 1.1)
	end
	-- 성벽 위 누각 (동·서)
	for _, sx in ipairs({ -190, 190 }) do
		P(fRidge, "WallTowerFloor", 30, 2, 26, sx, 50, zWall, COL.wood, { mat = Enum.Material.WoodPlanks })
		pillars(fRidge, sx, 51, zWall, { -9, 9 }, { -8, 8 }, 9, 2.0)
		roofZ(fRidge, sx, 61, zWall, 34, 30, 7, COL.tile, 4)
	end
	-- 성벽 오르는 계단
	for i = 0, 9 do
		P(fRidge, "WallStair", 26, 5.2, 8, -110, 2.6 + i * 5.2, zWall + 30 - i * 8, COL.stone, { mat = Enum.Material.Slate })
		P(fRidge, "WallStair", 26, 5.2, 8, 110, 2.6 + i * 5.2, zWall + 30 - i * 8, COL.stone, { mat = Enum.Material.Slate })
	end
	-- 5겹 능선
	local ridges = {
		{ z = -330, w = 460, h = 90, x = -40, c = COL.ridge },
		{ z = -390, w = 600, h = 120, x = 100, c = COL.ridgeFar },
		{ z = -460, w = 760, h = 160, x = -120, c = COL.ridge },
		{ z = -540, w = 940, h = 210, x = 80, c = COL.ridgeFar },
		{ z = -640, w = 1180, h = 270, x = -60, c = COL.ridge },
	}
	for i, r in ipairs(ridges) do
		-- 삼각 프리즘: 앞 경사 + 뒤 몸통
		P(fRidge, "Ridge" .. i, r.w, r.h, r.w * 0.34, r.x, r.h * 0.5, r.z, r.c, { mat = Enum.Material.Rock })
		P(fRidge, "RidgeCap" .. i, r.w * 0.52, r.h * 0.42, r.w * 0.22, r.x + 30, r.h * 0.78, r.z + 10, (i % 2 == 0) and COL.rock or COL.rockDark, { mat = Enum.Material.Rock })
		for k = 0, 5 do
			local px = r.x - r.w * 0.34 + k * (r.w * 0.68 / 5)
			pine(fRidge, px, r.z + 26, 1.4 + (k % 3) * 0.3, i * 2 + k)
		end
	end
	-- 성벽 밖 소나무
	for i = 0, 9 do
		pine(fRidge, -240 + i * 54, -206, 1.0 + (i % 3) * 0.14, i * 1.31)
	end
	P(fRidge, "RockA", 22, 12, 18, -140, 6, -250, COL.rock, { shape = Enum.PartType.Ball, mat = Enum.Material.Rock })
	P(fRidge, "RockB", 18, 9, 16, 150, 4.5, -255, COL.rockDark, { shape = Enum.PartType.Ball, mat = Enum.Material.Rock })
end

-- ---------------------------------------------------------------- 6. 건설 터 45곳
do
	local promptCount = 0
	for _, pad in ipairs(Shared.PADS) do
		local y = pad.y
		local base = P(fPads, "Pad" .. pad.id, 15, 1.2, 15, pad.x, y + 0.6, pad.z, COL.stoneLight, { mat = Enum.Material.Slate })
		base:SetAttribute("PadId", pad.id)
		base:SetAttribute("PadZone", pad.zone)
		local glow = P(fPads, "PadGlow" .. pad.id, 12.8, 0.26, 12.8, pad.x, y + 1.28, pad.z, COL.gold,
			{ mat = Enum.Material.Neon, collide = false, trans = 0.15 })
		local beam = P(fPads, "PadBeam" .. pad.id, 2.6, 11, 2.6, pad.x, y + 6.5, pad.z, COL.gold,
			{ mat = Enum.Material.Neon, collide = false, trans = 0.9 })
		P(fPads, "PadCornerA", 2.4, 2.6, 2.4, pad.x - 6.4, y + 1.6, pad.z - 6.4, COL.trim, {})
		P(fPads, "PadCornerB", 2.4, 2.6, 2.4, pad.x + 6.4, y + 1.6, pad.z - 6.4, COL.trim, {})
		P(fPads, "PadCornerC", 2.4, 2.6, 2.4, pad.x - 6.4, y + 1.6, pad.z + 6.4, COL.trim, {})
		P(fPads, "PadCornerD", 2.4, 2.6, 2.4, pad.x + 6.4, y + 1.6, pad.z + 6.4, COL.trim, {})

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "BuildPrompt"
		prompt.ActionText = "건설"
		prompt.ObjectText = Shared.ZONE_NAME[pad.zone] .. " " .. pad.id .. "번 터"
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 18
		prompt.RequiresLineOfSight = false
		prompt.Parent = base
		promptCount = promptCount + 1
	end
	world:SetAttribute("PadBeams", #Shared.PADS)
	world:SetAttribute("PadPrompts", promptCount)
	world:SetAttribute("GlowRefs", #Shared.PADS)
end

-- ---------------------------------------------------------------- 7. 자원 노드 24곳
do
	local count = 0
	for _, node in ipairs(Shared.NODES) do
		local holder = Instance.new("Part")
		holder.Name = "Node" .. node.id
		holder.Anchored = true
		holder.CanCollide = false
		holder.Transparency = 1
		holder.Size = Vector3.new(8, 4, 8)
		holder.CFrame = CFrame.new(node.x, 1.6, node.z)
		holder.Parent = fNodes
		holder:SetAttribute("NodeId", node.id)
		holder:SetAttribute("NodeKind", node.kind)

		if node.kind == "wood" then
			cyl(holder, "Log", 9, 2.2, node.x, 2.0, node.z - 1.6, COL.wood, { ry = 0 })
			cyl(holder, "Log", 9, 2.0, node.x, 3.8, node.z + 1.4, Color3.fromRGB(148, 108, 66), { ry = 0 })
			cyl(holder, "Log", 7.4, 1.8, node.x, 5.4, node.z, COL.woodDark, { ry = 0 })
			P(holder, "Stump", 7, 0.8, 6, node.x, 0.5, node.z, COL.woodDark, {})
		else
			P(holder, "OreA", 6.4, 5, 6, node.x, 2.2, node.z, Color3.fromRGB(140, 138, 130), { shape = Enum.PartType.Ball, mat = Enum.Material.Rock })
			P(holder, "OreB", 4.2, 3.4, 4.2, node.x + 3, 1.6, node.z + 2.4, Color3.fromRGB(120, 118, 112), { shape = Enum.PartType.Ball, mat = Enum.Material.Rock })
			P(holder, "OreC", 2.6, 2.2, 2.6, node.x - 2.4, 3.6, node.z - 1.8, COL.gold, { shape = Enum.PartType.Ball, mat = Enum.Material.Neon, trans = 0.25 })
		end

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "GatherPrompt"
		prompt.ActionText = (node.kind == "wood") and "목재 채집" or "석재 채집"
		prompt.ObjectText = (node.kind == "wood") and "장작더미" or "광석더미"
		prompt.KeyboardKeyCode = Enum.KeyCode.F
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 16
		prompt.RequiresLineOfSight = false
		prompt.Parent = holder

		local bg = Instance.new("BillboardGui")
		bg.Name = "NodeLabel"
		bg.Size = UDim2.new(0, 96, 0, 26)
		bg.StudsOffset = Vector3.new(0, 6.4, 0)
		bg.AlwaysOnTop = true
		local tl = Instance.new("TextLabel")
		tl.Size = UDim2.new(1, 0, 1, 0)
		tl.BackgroundTransparency = 1
		tl.Text = (node.kind == "wood") and "목재" or "석재"
		tl.TextScaled = true
		tl.Font = Enum.Font.GothamBold
		tl.TextColor3 = (node.kind == "wood") and Color3.fromRGB(230, 205, 150) or Color3.fromRGB(198, 214, 226)
		tl.TextStrokeTransparency = 0.35
		tl.Parent = bg
		bg.Adornee = holder
		bg.Parent = holder
		count = count + 1
	end
	world:SetAttribute("NodeCount", count)
end

-- ---------------------------------------------------------------- 8. 스폰 지점
do
	local sp = Instance.new("SpawnLocation")
	sp.Name = "PalaceSpawn"
	sp.Anchored = true
	sp.Size = Vector3.new(14, 1, 14)
	sp.CFrame = CFrame.new(-34, 0.8, 302)
	sp.Transparency = 1
	sp.CanCollide = false
	sp.Neutral = true
	sp.Duration = 0
	sp.Parent = world
end

-- ---------------------------------------------------------------- 9. 조명 (Future + Sky + Atmosphere + Bloom)
do
	-- 플레이스 파일에서 이미 Technology = Future 이다. 스크립트로도 한 번 더 시도한다.
	pcall(function() Lighting.Technology = Enum.Technology.Future end)
	Lighting.ClockTime = 14.4
	Lighting.Brightness = 2.6
	Lighting.Ambient = Color3.fromRGB(72, 74, 84)
	Lighting.OutdoorAmbient = Color3.fromRGB(132, 138, 148)
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.4
	Lighting.GlobalShadows = true
	Lighting.ExposureCompensation = 0.1
	Lighting.ShadowSoftness = 0.4

	local oldSky = Lighting:FindFirstChildOfClass("Sky")
	if oldSky then oldSky:Destroy() end
	local sky = Instance.new("Sky")
	sky.Name = "PalaceSky"
	sky.SkyboxBk = "rbxasset://textures/sky/sky512_bk.tex"
	sky.SkyboxDn = "rbxasset://textures/sky/sky512_dn.tex"
	sky.SkyboxFt = "rbxasset://textures/sky/sky512_ft.tex"
	sky.SkyboxLf = "rbxasset://textures/sky/sky512_lf.tex"
	sky.SkyboxRt = "rbxasset://textures/sky/sky512_rt.tex"
	sky.SkyboxUp = "rbxasset://textures/sky/sky512_up.tex"
	sky.StarCount = 3000
	sky.SunAngularSize = 14
	sky.MoonAngularSize = 12
	sky.Parent = Lighting

	local oldAtm = Lighting:FindFirstChildOfClass("Atmosphere")
	if oldAtm then oldAtm:Destroy() end
	local atm = Instance.new("Atmosphere")
	atm.Name = "PalaceAtmosphere"
	atm.Density = 0.32
	atm.Offset = 0.12
	atm.Color = Color3.fromRGB(199, 208, 222)
	atm.Decay = Color3.fromRGB(106, 112, 126)
	atm.Glare = 0.15
	atm.Haze = 1.7
	atm.Parent = Lighting

	local oldBloom = Lighting:FindFirstChild("PalaceBloom")
	if oldBloom then oldBloom:Destroy() end
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "PalaceBloom"
	bloom.Intensity = 0.55
	bloom.Size = 26
	bloom.Threshold = 1.05
	bloom.Parent = Lighting

	local oldCC = Lighting:FindFirstChild("PalaceColor")
	if oldCC then oldCC:Destroy() end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "PalaceColor"
	cc.Saturation = 0.1
	cc.Contrast = 0.06
	cc.TintColor = Color3.fromRGB(255, 246, 228)
	cc.Parent = Lighting
end

world:SetAttribute("ZoneCount", 5)
print("[PalaceDefense] 01_PalaceWorld 완료 — 구역 5, 건설 터 " .. #Shared.PADS .. ", 자원 노드 " .. #Shared.NODES)
