--[[ ============================================================
  02_EconomyAndDefense  (Script)
  붙여넣는 곳 : ServerScriptService → Script, 이름 "02_EconomyAndDefense"

  자급자족 경제 루프 + 건설 + 유닛 소환 + 웨이브 방어
    · 시작 자원: 금전 150냥 · 목재 16 · 석재 10 · 경험치 0 (신분 노비)
    · 건설 터(ProximityPrompt/HUD)에서 건물 6종 건설 · Lv.1~3 업그레이드
    · 병영·사격장이 의병·창병·궁수·포수·화차를 자동 소환, 망루가 자동 사격
    · 정문·동문·서문에서 역병 좀비 → 갑옷 좀비 → 요괴 → 창귀 대장(보스)이
      정전 어좌(HP 1000)를 향해 진격. 어좌가 0이 되면 재정비.
    · 자원 노드 채집(목재/석재)
  신분 승급과 스킬은 03_RankAndSkills 가 Core.hooks 로 붙는다.
  ============================================================ ]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local Shared = require(ReplicatedStorage:WaitForChild("PalaceShared"))
local Core = require(script.Parent:WaitForChild("PalaceCore"))

local CFG = Shared.CFG

-- ---------------------------------------------------------------- 색
local COL = {
	stone      = Color3.fromRGB(198, 190, 172),
	stoneLight = Color3.fromRGB(222, 214, 196),
	stoneDark  = Color3.fromRGB(146, 140, 126),
	wood       = Color3.fromRGB(126, 88, 58),
	woodDark   = Color3.fromRGB(82, 56, 38),
	pillar     = Color3.fromRGB(150, 45, 38),
	tile       = Color3.fromRGB(54, 60, 70),
	tileLight  = Color3.fromRGB(74, 82, 94),
	trim       = Color3.fromRGB(176, 138, 74),
	gold       = Color3.fromRGB(224, 176, 80),
	skin       = Color3.fromRGB(232, 196, 155),
	red        = Color3.fromRGB(158, 52, 44),
	green      = Color3.fromRGB(64, 92, 56),
}

local unitsFolder = Instance.new("Folder")
unitsFolder.Name = "PalaceUnits"
unitsFolder.Parent = Workspace
local enemiesFolder = Instance.new("Folder")
enemiesFolder.Name = "PalaceEnemies"
enemiesFolder.Parent = Workspace
local fxFolder = Instance.new("Folder")
fxFolder.Name = "PalaceFx"
fxFolder.Parent = Workspace

-- ---------------------------------------------------------------- 파트 도우미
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
	p.Transparency = opts.trans or 0
	p.CanCollide = (opts.collide == nil) and true or opts.collide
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

local function roofZ(parent, x, y, z, w, d, h, color, ov)
	ov = ov or 2
	local half = math.max(d * 0.5, 1)
	local len = math.sqrt(half * half + h * h)
	local a = math.atan(h / half)
	P(parent, "roofFront", w + ov * 2, 0.7, len, x, y + h * 0.5, z + d * 0.25, color, { rx = a, mat = Enum.Material.Slate })
	P(parent, "roofBack", w + ov * 2, 0.7, len, x, y + h * 0.5, z - d * 0.25, color, { rx = -a, mat = Enum.Material.Slate })
	P(parent, "ridge", w + ov * 2 + 1, 1.4, 2, x, y + h, z, COL.trim, { mat = Enum.Material.Slate })
end

local function newModel(name, parent)
	local m = Instance.new("Model")
	m.Name = name
	local root = P(m, "Root", 1, 1, 1, 0, 0, 0, COL.stone, { trans = 1, collide = false })
	m.PrimaryPart = root
	m.Parent = parent
	return m
end

-- ---------------------------------------------------------------- 건물 모델
local function buildStructure(btype, lv)
	local b = Shared.BUILDINGS[btype]
	local model = newModel("Build_" .. btype .. "_L" .. lv, Workspace:FindFirstChild("PalaceBuilds") or unitsFolder)
	local col = b.color

	P(model, "Base", 14, 0.9, 14, 0, 0.45, 0, COL.stoneLight, { mat = Enum.Material.Slate })
	P(model, "Base2", 12.4, 0.5, 12.4, 0, 1.0, 0, COL.stoneDark, { mat = Enum.Material.Cobblestone })

	if btype == "jumak" then
		P(model, "Hall", 11.6, 5.2, 11.6, 0, 3.9, 0, col, { mat = Enum.Material.WoodPlanks })
		for _, px in ipairs({ -5.4, 5.4 }) do
			for _, pz in ipairs({ -5.4, 5.4 }) do
				cyl(model, "Post", 6.6, 0.9, px, 3.3, pz, COL.woodDark, { mat = Enum.Material.Wood })
			end
		end
		roofZ(model, 0, 6.5, 0, 13, 13, 3.4, COL.tile, 2.4)
		P(model, "Sign", 6.4, 2.4, 0.4, 0, 6.0, 6.0, COL.woodDark, {})
		P(model, "SignGlow", 5.4, 1.2, 0.2, 0, 6.0, 6.25, COL.gold, { mat = Enum.Material.Neon, trans = 0.2 })
		cyl(model, "Barrel", 2.8, 1.6, 4.6, 1.4, 5.4, COL.wood, {})
		P(model, "Lantern", 1.4, 1.4, 1.4, -4.8, 5.4, 5.4, COL.gold, { mat = Enum.Material.Neon, trans = 0.1 })
	elseif btype == "sangjeom" then
		P(model, "Hall", 12, 5.4, 11.4, 0, 3.8, 0, col, { mat = Enum.Material.WoodPlanks })
		P(model, "Awning", 13, 0.4, 4.6, 0, 6.4, 6.4, COL.red, { rx = -0.34, mat = Enum.Material.Fabric })
		for i = -1, 1 do
			P(model, "Crate" .. i, 2.4, 2.4, 2.4, i * 3.4, 1.9, 6.2, COL.wood, {})
			P(model, "CrateTop" .. i, 2.0, 0.6, 2.0, i * 3.4, 3.4, 6.2, COL.trim, {})
		end
		roofZ(model, 0, 6.6, 0, 13.4, 12.6, 3.4, COL.tileLight, 2.2)
		P(model, "CoinPile", 3.6, 1.0, 3.6, -4.4, 1.6, 4.4, COL.gold, { mat = Enum.Material.Neon, trans = 0.15 })
	elseif btype == "smith" then
		P(model, "Hall", 11, 4.6, 11, 0, 3.5, 0, col, { mat = Enum.Material.Slate })
		P(model, "Furnace", 4, 4, 4, -3.2, 2.4, -2.4, COL.stoneDark, { mat = Enum.Material.Slate })
		P(model, "Fire", 2.2, 1.6, 2.2, -3.2, 2.6, -0.4, Color3.fromRGB(255, 140, 60), { mat = Enum.Material.Neon })
		cyl(model, "Chimney", 7, 1.8, -3.2, 6.6, -3, COL.stoneDark, {})
		P(model, "Anvil", 1.8, 1.6, 3, 3.4, 2.0, 2.4, COL.stoneDark, { mat = Enum.Material.Metal })
		P(model, "AnvilTop", 2.6, 0.6, 3.4, 3.4, 3.0, 2.4, COL.stoneDark, { mat = Enum.Material.Metal })
		roofZ(model, 0, 5.4, 0, 12.6, 12.6, 3.2, COL.tile, 2.2)
	elseif btype == "barrack" then
		P(model, "Hall", 13, 6.2, 12, 0, 4.2, 0, col, { mat = Enum.Material.WoodPlanks })
		for _, px in ipairs({ -6, 6 }) do
			for _, pz in ipairs({ -5.4, 5.4 }) do
				cyl(model, "Post", 7.6, 1.0, px, 3.8, pz, COL.woodDark, { mat = Enum.Material.Wood })
			end
		end
		P(model, "Door", 3.4, 4.6, 0.5, 0, 3.4, 6.1, COL.woodDark, {})
		roofZ(model, 0, 7.6, 0, 15, 14, 3.8, COL.tile, 2.6)
		cyl(model, "FlagPole", 13, 0.7, 7.4, 6.5, 6.4, COL.woodDark, {})
		P(model, "Flag", 6, 3.4, 0.4, 10.4, 11.6, 6.4, COL.red, {})
		P(model, "Rack", 5, 0.5, 0.6, -4, 3.0, 6.2, COL.wood, {})
		for i = -1, 1 do
			P(model, "Spear" .. i, 0.3, 5, 0.3, -4 + i * 1.6, 3.4, 6.4, COL.trim, {})
		end
	elseif btype == "range" then
		P(model, "Floor", 13, 0.8, 12, 0, 1.0, 0, COL.wood, { mat = Enum.Material.WoodPlanks })
		for _, px in ipairs({ -5.6, 5.6 }) do
			for _, pz in ipairs({ -4.6, 4.6 }) do
				cyl(model, "Post", 6.4, 0.9, px, 3.2, pz, COL.woodDark, {})
			end
		end
		roofZ(model, 0, 6.4, 0, 14, 13, 3.2, COL.tileLight, 2.4)
		for i = -1, 1 do
			cyl(model, "Target" .. i, 0.4, 3.4, i * 3.6, 3.2, 5.4, Color3.fromRGB(238, 232, 210), { rz = math.pi * 0.5 })
			P(model, "TargetBull" .. i, 1.0, 1.0, 0.5, i * 3.6, 3.2, 5.9, COL.red, {})
		end
		P(model, "BowRack", 0.5, 4, 4.4, -5.4, 3.2, 1.0, COL.wood, {})
		P(model, "Arrow", 0.2, 2.6, 0.2, 4.6, 3.4, 2.4, COL.trim, { rz = 0.4 })
	elseif btype == "tower" then
		P(model, "TowerBase", 8, 3, 8, 0, 1.5, 0, COL.stoneDark, { mat = Enum.Material.Slate })
		P(model, "TowerBody", 6.4, 17, 6.4, 0, 10.5, 0, COL.wood, { mat = Enum.Material.WoodPlanks })
		for _, px in ipairs({ -3.2, 3.2 }) do
			for _, pz in ipairs({ -3.2, 3.2 }) do
				cyl(model, "Leg", 18, 0.7, px, 10, pz, COL.woodDark, {})
			end
		end
		P(model, "Platform", 11.4, 0.8, 11.4, 0, 19.4, 0, COL.wood, { mat = Enum.Material.WoodPlanks })
		for i = 0, 3 do
			local a = i * math.pi * 0.5
			P(model, "Rail", 11.4, 2.4, 0.5, math.sin(a) * 5.4, 21.0, math.cos(a) * 5.4, COL.red, { ry = a })
		end
		roofZ(model, 0, 22, 0, 12.4, 12.4, 3.6, COL.tile, 2.2)
		P(model, "Brazier", 1.6, 1.4, 1.6, 3.4, 20.6, 3.4, COL.gold, { mat = Enum.Material.Neon })
	end

	-- 레벨 장식
	if lv >= 2 then
		P(model, "BannerL", 0.4, 5, 2.4, -6.2, 7, 0, COL.red, { trans = 0.05 })
		P(model, "BannerR", 0.4, 5, 2.4, 6.2, 7, 0, COL.red, { trans = 0.05 })
		P(model, "LevelRing", 11, 0.3, 11, 0, 1.35, 0, COL.gold, { mat = Enum.Material.Neon, trans = 0.45, collide = false })
	end
	if lv >= 3 then
		P(model, "GoldTrim", 12.6, 0.4, 12.6, 0, 1.6, 0, COL.gold, { mat = Enum.Material.Neon, trans = 0.2, collide = false })
		P(model, "Crest", 2.2, 2.2, 2.2, 0, 9.6, 0, COL.gold, { mat = Enum.Material.Neon, shape = Enum.PartType.Ball })
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				P(model, "RoofOrb", 1.4, 1.4, 1.4, sx * 6.2, 7.2, sz * 6.2, COL.gold, { mat = Enum.Material.Neon, shape = Enum.PartType.Ball })
			end
		end
	end
	return model
end

-- ---------------------------------------------------------------- 유닛 모델
local function buildUnitModel(kind)
	local t = Shared.UNITS[kind]
	local model = newModel("Unit_" .. kind, unitsFolder)
	local s = t.big and 1.35 or 1
	local robe, dark, trim = t.robe, t.dark, t.trim

	if kind == "hwacha" then
		P(model, "CartBase", 5 * s, 1.4 * s, 8 * s, 0, 1.6 * s, 0, COL.woodDark, { mat = Enum.Material.WoodPlanks })
		cyl(model, "WheelL", 4.2 * s, 3.0 * s, -2.6 * s, 1.9 * s, 0, COL.wood, { ry = math.pi * 0.5 })
		cyl(model, "WheelR", 4.2 * s, 3.0 * s, 2.6 * s, 1.9 * s, 0, COL.wood, { ry = math.pi * 0.5 })
		P(model, "Launcher", 4.4 * s, 3.6 * s, 4.4 * s, 0, 4.4 * s, -0.8 * s, trim, { mat = Enum.Material.Metal })
		for i = -1, 1 do
			for j = -1, 1 do
				cyl(model, "Tube", 3.4 * s, 0.5 * s, i * 1.2 * s, 4.6 * s, -0.8 * s + j * 1.2 * s, COL.red, { rx = math.rad(-12) })
			end
		end
		P(model, "Shield", 0.4 * s, 3.4 * s, 5 * s, 0, 3.0 * s, 3.6 * s, robe, {})
		P(model, "Gunner", 1.6 * s, 2.4 * s, 1.6 * s, 0, 5.4 * s, 3.4 * s, COL.skin, {})
		return model
	end

	-- 다리
	P(model, "LegL", 1.2, 2.2, 1.4, -0.75, 1.1, 0, dark, {})
	P(model, "LegR", 1.2, 2.2, 1.4, 0.75, 1.1, 0, dark, {})
	-- 몸통 (도포)
	P(model, "Body", 2.9, 3.0, 1.7, 0, 3.6, 0, robe, {})
	P(model, "Belt", 3.0, 0.5, 1.8, 0, 2.2, 0, trim, {})
	P(model, "Collar", 2.4, 0.4, 1.4, 0, 5.2, 0, trim, {})
	-- 팔
	P(model, "ArmL", 0.9, 2.2, 1.0, -1.9, 3.7, 0, dark, {})
	P(model, "ArmR", 0.9, 2.2, 1.0, 1.9, 3.7, 0, dark, {})
	P(model, "HandL", 0.9, 0.9, 0.9, -1.9, 2.4, 0, COL.skin, {})
	P(model, "HandR", 0.9, 0.9, 0.9, 1.9, 2.4, 0, COL.skin, {})
	-- 머리
	P(model, "Head", 1.7, 1.6, 1.6, 0, 6.0, 0, COL.skin, {})
	P(model, "EyeL", 0.3, 0.2, 0.2, -0.35, 6.1, 0.85, Color3.fromRGB(40, 30, 24), {})
	P(model, "EyeR", 0.3, 0.2, 0.2, 0.35, 6.1, 0.85, Color3.fromRGB(40, 30, 24), {})
	-- 모자
	if kind == "gungsu" then
		cyl(model, "Gat", 0.3, 3.6, 0, 6.9, 0, Color3.fromRGB(30, 26, 22), {})
		cyl(model, "GatTop", 0.9, 1.6, 0, 7.3, 0, Color3.fromRGB(30, 26, 22), {})
	elseif kind == "posu" or kind == "changbyeong" or kind == "geumwi" then
		cyl(model, "Helmet", 1.0, 2.2, 0, 7.0, 0, COL.stoneDark, {})
		P(model, "Plume", 0.5, 1.4, 0.5, 0, 7.9, 0, COL.red, {})
	else
		P(model, "Headband", 1.9, 0.4, 1.8, 0, 6.6, 0, trim, {})
	end
	-- 무기
	if kind == "uibyeong" or kind == "geumwi" then
		P(model, "Sword", 0.24, 3.6, 0.5, 2.3, 3.4, 0.4, COL.stoneLight, { mat = Enum.Material.Metal })
		P(model, "Hilt", 0.5, 0.8, 0.7, 2.3, 5.2, 0.4, trim, {})
	elseif kind == "changbyeong" then
		P(model, "Spear", 0.22, 6.4, 0.22, 2.3, 4.2, 0.6, COL.woodDark, {})
		P(model, "SpearTip", 0.5, 1.2, 0.5, 2.3, 7.9, 0.6, COL.stoneLight, { mat = Enum.Material.Metal })
	elseif kind == "gungsu" then
		P(model, "Bow", 0.24, 3.2, 0.6, 2.3, 3.8, 0.6, COL.woodDark, { rz = 0.2 })
		P(model, "BowString", 0.1, 3.0, 0.1, 2.3, 3.8, 0.95, COL.stoneLight, {})
	elseif kind == "posu" then
		P(model, "Gun", 0.5, 0.6, 3.6, 2.1, 3.9, 1.4, COL.woodDark, { mat = Enum.Material.Metal })
		P(model, "GunBarrel", 0.3, 0.3, 2.6, 2.1, 4.1, 3.2, COL.stoneDark, { mat = Enum.Material.Metal })
	end
	return model
end

-- ---------------------------------------------------------------- 적 모델
local function buildEnemyModel(kind, scale)
	local t = Shared.ENEMIES[kind]
	local s = scale or 1
	local model = newModel("Enemy_" .. kind, enemiesFolder)
	local skin, robe = t.skin, t.robe
	P(model, "LegL", 1.3 * s, 2.4 * s, 1.5 * s, -0.8 * s, 1.2 * s, 0, robe, {})
	P(model, "LegR", 1.3 * s, 2.4 * s, 1.5 * s, 0.8 * s, 1.2 * s, 0, robe, {})
	P(model, "Body", 3.1 * s, 3.2 * s, 1.9 * s, 0, 3.8 * s, 0, robe, {})
	P(model, "Belly", 2.4 * s, 2.0 * s, 0.4 * s, 0, 3.4 * s, 1.0 * s, skin, {})
	P(model, "ArmL", 1.0 * s, 3.0 * s, 1.0 * s, -2.1 * s, 3.9 * s, 0.3 * s, skin, {})
	P(model, "ArmR", 1.0 * s, 3.0 * s, 1.0 * s, 2.1 * s, 3.9 * s, 0.3 * s, skin, {})
	P(model, "Head", 1.9 * s, 1.8 * s, 1.8 * s, 0, 6.4 * s, 0.1 * s, skin, {})
	P(model, "EyeL", 0.4 * s, 0.3 * s, 0.2 * s, -0.4 * s, 6.6 * s, 1.0 * s, Color3.fromRGB(220, 60, 40), { mat = Enum.Material.Neon })
	P(model, "EyeR", 0.4 * s, 0.3 * s, 0.2 * s, 0.4 * s, 6.6 * s, 1.0 * s, Color3.fromRGB(220, 60, 40), { mat = Enum.Material.Neon })
	P(model, "Jaw", 1.2 * s, 0.4 * s, 0.4 * s, 0, 5.7 * s, 1.0 * s, Color3.fromRGB(60, 30, 30), {})
	if kind == "boss" then
		P(model, "HornL", 0.6 * s, 2.2 * s, 0.6 * s, -1.0 * s, 8.2 * s, 0, COL.stoneDark, { rz = 0.4 })
		P(model, "HornR", 0.6 * s, 2.2 * s, 0.6 * s, 1.0 * s, 8.2 * s, 0, COL.stoneDark, { rz = -0.4 })
		P(model, "Cape", 3.4 * s, 4.4 * s, 0.4 * s, 0, 3.8 * s, -1.2 * s, Color3.fromRGB(80, 20, 30), {})
		P(model, "Aura", 5.0 * s, 0.4 * s, 5.0 * s, 0, 0.3 * s, 0, Color3.fromRGB(200, 70, 60), { mat = Enum.Material.Neon, trans = 0.5, collide = false })
	elseif kind == "armor" then
		P(model, "Plate", 3.4 * s, 2.2 * s, 2.1 * s, 0, 4.0 * s, 0, COL.stoneDark, { mat = Enum.Material.Metal })
		P(model, "Helm", 2.2 * s, 1.0 * s, 2.0 * s, 0, 7.4 * s, 0.1 * s, COL.stoneDark, { mat = Enum.Material.Metal })
	elseif kind == "yokai" then
		P(model, "HornL", 0.5 * s, 1.6 * s, 0.5 * s, -0.6 * s, 7.6 * s, 0, Color3.fromRGB(230, 210, 190), { rz = 0.3 })
		P(model, "HornR", 0.5 * s, 1.6 * s, 0.5 * s, 0.6 * s, 7.6 * s, 0, Color3.fromRGB(230, 210, 190), { rz = -0.3 })
		P(model, "Tail", 0.8 * s, 0.8 * s, 3.0 * s, 0, 2.6 * s, -1.6 * s, robe, {})
	end
	return model
end

-- ---------------------------------------------------------------- 체력바
local function makeBar(model, width, height, yOffset, color)
	local bg = Instance.new("BillboardGui")
	bg.Name = "HealthBar"
	bg.Size = UDim2.new(0, width, 0, height)
	bg.StudsOffset = Vector3.new(0, yOffset, 0)
	bg.AlwaysOnTop = true
	bg.MaxDistance = 220
	local back = Instance.new("Frame")
	back.Size = UDim2.new(1, 0, 1, 0)
	back.BackgroundColor3 = Color3.fromRGB(24, 20, 18)
	back.BorderSizePixel = 0
	back.Parent = bg
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.new(1, 0, 1, 0)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Parent = back
	bg.Parent = model
	return bg, fill
end

-- ---------------------------------------------------------------- 이펙트
local function burst(x, y, z, color, count, speed)
	if #Core.effects > 70 then return end
	count = count or 6
	for i = 1, count do
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.Size = Vector3.new(0.6, 0.6, 0.6)
		p.Color = color
		p.Material = Enum.Material.Neon
		p.CFrame = CFrame.new(x, y, z)
		p.Parent = fxFolder
		local a = math.random() * math.pi * 2
		local sp = (speed or 6) * (0.5 + math.random() * 0.7)
		table.insert(Core.effects, {
			part = p,
			x = x, y = y, z = z,
			vx = math.cos(a) * sp,
			vy = 3 + math.random() * (speed or 6),
			vz = math.sin(a) * sp,
			life = 0.55,
		})
	end
end
Core.hooks.burst = burst

local function updateEffects(dt)
	for i = #Core.effects, 1, -1 do
		local e = Core.effects[i]
		e.life = e.life - dt
		if e.life <= 0 then
			e.part:Destroy()
			table.remove(Core.effects, i)
		else
			e.x = e.x + e.vx * dt
			e.y = e.y + e.vy * dt
			e.z = e.z + e.vz * dt
			e.vy = e.vy - 26 * dt
			e.part.CFrame = CFrame.new(e.x, e.y, e.z)
			e.part.Transparency = math.clamp(1 - e.life / 0.55, 0, 1)
		end
	end
end

-- ---------------------------------------------------------------- 등록부 채우기
-- 01_PalaceWorld 가 먼저 끝났는지 확인 (스크립트 실행 순서는 보장되지 않는다)
local worldFolder = Workspace:FindFirstChild("PalaceWorld")
if not worldFolder then
	worldFolder = Workspace:WaitForChild("PalaceWorld", 10)
end
if worldFolder then
	local tries = 0
	while worldFolder:GetAttribute("ZoneCount") ~= 5 and tries < 60 do
		tries = tries + 1
		task.wait(0.1)
	end
else
	warn("[PalaceDefense] PalaceWorld 가 없습니다 — 01_PalaceWorld 를 먼저 실행하세요.")
end

local padsFolder = worldFolder and worldFolder:FindFirstChild("BuildPads")
local nodesFolder = worldFolder and worldFolder:FindFirstChild("ResourceNodes")

if padsFolder then
	for _, padDef in ipairs(Shared.PADS) do
		local base = padsFolder:FindFirstChild("Pad" .. padDef.id)
		if base then
			local prompt = base:FindFirstChild("BuildPrompt")
			Core.pads[padDef.id] = {
				id = padDef.id,
				zone = padDef.zone,
				pos = Vector3.new(padDef.x, padDef.y, padDef.z),
				part = base,
				glow = padsFolder:FindFirstChild("PadGlow" .. padDef.id),
				beam = padsFolder:FindFirstChild("PadBeam" .. padDef.id),
				prompt = prompt,
				building = nil,
			}
		end
	end
else
	warn("[PalaceDefense] BuildPads 폴더를 찾지 못했습니다.")
end

if nodesFolder then
	for _, nodeDef in ipairs(Shared.NODES) do
		local holder = nodesFolder:FindFirstChild("Node" .. nodeDef.id)
		if holder then
			Core.nodes[nodeDef.id] = {
				id = nodeDef.id,
				kind = nodeDef.kind,
				x = nodeDef.x,
				z = nodeDef.z,
				part = holder,
				prompt = holder:FindFirstChild("GatherPrompt"),
				charges = CFG.NODE_CHARGES,
				alive = true,
				respawn = 0,
			}
		end
	end
end

-- 건물 폴더
local buildsFolder = Workspace:FindFirstChild("PalaceBuilds")
if not buildsFolder then
	buildsFolder = Instance.new("Folder")
	buildsFolder.Name = "PalaceBuilds"
	buildsFolder.Parent = Workspace
end

-- ---------------------------------------------------------------- 건설
local function padTaken(padId)
	for _, b in ipairs(Core.buildings) do
		if b.padId == padId then return b end
	end
	return nil
end
Core.buildingAt = padTaken

local function setPadVisual(pad, built)
	if not pad then return end
	if pad.glow then pad.glow.Transparency = built and 1 or 0.15 end
	if pad.beam then pad.beam.Transparency = built and 1 or 0.9 end
end

local function sendPadInfo(player, padId)
	local pad = Core.pads[padId]
	if not pad or not player then return end
	local b = padTaken(padId)
	local payload = {
		kind = "pad",
		padId = padId,
		zoneName = Shared.ZONE_NAME[pad.zone] or "",
		empty = (b == nil),
	}
	if b then
		local info = Shared.BUILDINGS[b.type]
		payload.buildingName = info.name
		payload.lv = b.lv
		if b.lv < 3 then
			payload.upgradeText = Shared.costText(Shared.upgradeCost(b.type, b.lv))
		else
			payload.upgradeText = "최고 레벨"
		end
		local base = info.cost
		payload.refundText = math.floor(base.money * 0.5 * b.lv) .. "냥 · 목재 " .. math.floor(base.wood * 0.5) .. " · 석재 " .. math.floor(base.stone * 0.5)
	end
	Core.getRemote(Shared.REMOTES.SYNC):FireClient(player, payload)
end

local function placeBuilding(player, padId, btype)
	local pd = Core.getData(player)
	local pad = Core.pads[padId]
	if not pd or not pad then return false, "터를 찾지 못했습니다" end
	if pad.building or padTaken(padId) then return false, "이미 건물이 있는 터입니다" end
	local info = Shared.BUILDINGS[btype]
	if not info then return false, "알 수 없는 건물입니다" end
	if not Core.canPay(pd, info.cost) then return false, "재화가 부족합니다 (" .. Shared.costText(info.cost) .. ")" end
	Core.spend(pd, info.cost)

	local col = info.color
	local model = buildStructure(btype, 1)
	model.Parent = buildsFolder
	model:PivotTo(CFrame.new(pad.pos.X, pad.pos.Y, pad.pos.Z) * CFrame.Angles(0, math.atan2(-pad.pos.X, -pad.pos.Z) + (padId % 3) * 0.12, 0))

	local b = {
		type = btype,
		lv = 1,
		padId = padId,
		owner = player,
		model = model,
		x = pad.pos.X,
		y = pad.pos.Y,
		z = pad.pos.Z,
		prodT = 0,
		spawnT = 3,
		towerT = 0,
		zone = pad.zone,
	}
	table.insert(Core.buildings, b)
	pad.building = b
	setPadVisual(pad, true)
	pd.built = pd.built + 1
	Core.addExp(pd, 15)
	burst(pad.pos.X, pad.pos.Y + 3, pad.pos.Z, COL.gold, 18, 9)
	Core.notify(player, info.name .. " 건설 완료 (" .. Shared.ZONE_NAME[pad.zone] .. " " .. padId .. "번 터)", "gold")
	sendPadInfo(player, padId)
	Core.syncPlayer(player)
	return true, b
end

local function upgradeBuilding(player, padId)
	local pd = Core.getData(player)
	local b = padTaken(padId)
	if not pd or not b then return false, "이 터에 건물이 없습니다" end
	if b.lv >= 3 then return false, "이미 최고 레벨입니다" end
	local cost = Shared.upgradeCost(b.type, b.lv)
	if not Core.canPay(pd, cost) then return false, "재화가 부족합니다 (" .. Shared.costText(cost) .. ")" end
	Core.spend(pd, cost)
	if b.model then b.model:Destroy() end
	b.lv = b.lv + 1
	local model = buildStructure(b.type, b.lv)
	model.Parent = buildsFolder
	model:PivotTo(CFrame.new(b.x, b.y, b.z) * CFrame.Angles(0, math.atan2(-b.x, -b.z) + (padId % 3) * 0.12, 0))
	b.model = model
	burst(b.x, b.y + 4, b.z, Color3.fromRGB(150, 240, 160), 16, 8)
	Core.notify(player, Shared.BUILDINGS[b.type].name .. " Lv." .. b.lv .. " 업그레이드!", "gold")
	sendPadInfo(player, padId)
	Core.syncPlayer(player)
	return true
end

local function demolishBuilding(player, padId)
	local pd = Core.getData(player)
	local b = padTaken(padId)
	if not pd or not b then return false, "이 터에 건물이 없습니다" end
	local base = Shared.BUILDINGS[b.type].cost
	local refund = {
		money = math.floor(base.money * 0.5 * b.lv),
		wood = math.floor(base.wood * 0.5),
		stone = math.floor(base.stone * 0.5),
	}
	Core.refund(pd, refund)
	if b.model then b.model:Destroy() end
	for i = #Core.buildings, 1, -1 do
		if Core.buildings[i] == b then table.remove(Core.buildings, i) end
	end
	local pad = Core.pads[padId]
	if pad then
		pad.building = nil
		setPadVisual(pad, false)
	end
	Core.notify(player, "철거 완료 · " .. refund.money .. "냥 환급", "info")
	sendPadInfo(player, padId)
	Core.syncPlayer(player)
	return true
end

-- ---------------------------------------------------------------- 채집
local function gatherNode(player, nodeId)
	local pd = Core.getData(player)
	if not pd then return false end
	if pd.gatherCd > 0 then return false, "조금 뒤에 다시 채집하세요" end
	local node = Core.nodes[nodeId]
	if not node or not node.alive then return false, "이미 캐낸 자원입니다" end

	local pos = Core.charPosition(player)
	if pos then
		local dx = node.x - pos.X
		local dz = node.z - pos.Z
		if math.sqrt(dx * dx + dz * dz) > 22 then
			return false, "자원 노드 가까이로 이동하세요"
		end
	end

	pd.gatherCd = CFG.GATHER_CD
	local amount = math.floor(CFG.GATHER_AMOUNT * Core.gainMul(pd) + 0.5)
	if node.kind == "wood" then
		pd.wood = pd.wood + amount
		Core.notify(player, "목재 +" .. amount, "info")
	else
		pd.stone = pd.stone + amount
		Core.notify(player, "석재 +" .. amount, "info")
	end
	node.charges = node.charges - 1
	Core.addExp(pd, 3)
	burst(node.x, 2, node.z, (node.kind == "wood") and Color3.fromRGB(200, 160, 90) or Color3.fromRGB(190, 190, 180), 8, 5)
	if node.charges <= 0 then
		node.alive = false
		node.respawn = CFG.NODE_RESPAWN
		setNodeVisible(node, false)
	end
	Core.syncPlayer(player)
	return true
end

local function setNodeVisible(node, visible)
	if not node or not node.part then return end
	for _, c in ipairs(node.part:GetChildren()) do
		if c:IsA("BasePart") then
			if c ~= node.part then c.Transparency = visible and 0 or 1 end
		elseif c:IsA("BillboardGui") then
			c.Enabled = visible
		end
	end
end

local function reviveNodes(dt)
	for _, node in pairs(Core.nodes) do
		if not node.alive then
			node.respawn = node.respawn - dt
			if node.respawn <= 0 then
				node.alive = true
				node.charges = CFG.NODE_CHARGES
				setNodeVisible(node, true)
			end
		end
	end
end

-- ---------------------------------------------------------------- 프롬프트 연결
for padId, pad in pairs(Core.pads) do
	if pad.prompt then
		pad.prompt.Triggered:Connect(function(player)
			sendPadInfo(player, padId)
		end)
	end
end

for nodeId, node in pairs(Core.nodes) do
	if node.prompt then
		node.prompt.Triggered:Connect(function(player)
			local ok, msg = gatherNode(player, nodeId)
			if not ok and msg then Core.notify(player, msg, "warn") end
		end)
	end
end

-- ---------------------------------------------------------------- 유닛
local function spawnUnit(kind, x, z, home, owner)
	local t = Shared.UNITS[kind]
	if not t then return nil end
	if #Core.units >= CFG.UNIT_CAP then return nil end
	local model = buildUnitModel(kind)
	local u = {
		kind = kind,
		t = t,
		model = model,
		x = x or 0,
		y = 0,
		z = z or 0,
		hp = t.hp,
		maxHp = t.hp,
		cd = math.random() * 0.6,
		home = home or { x = x or 0, z = z or 0 },
		owner = owner,
		dead = false,
		yaw = 0,
		bob = math.random() * 6,
		ranged = t.ranged,
	}
	model:PivotTo(CFrame.new(u.x, 0, u.z))
	table.insert(Core.units, u)
	burst(u.x, 2.4, u.z, Color3.fromRGB(150, 210, 255), 8, 4)
	return u
end
Core.hooks.spawnUnit = spawnUnit

local function unitNearestEnemy(u, range)
	local best, bestD = nil, range * range
	for _, e in ipairs(Core.enemies) do
		if not e.dead then
			local dx = e.x - u.x
			local dz = e.z - u.z
			local d = dx * dx + dz * dz
			if d < bestD then bestD = d; best = e end
		end
	end
	return best
end

local function damageUnit(u, dmg)
	if u.dead then return end
	u.hp = u.hp - dmg
	if u.hp <= 0 then
		u.dead = true
		burst(u.x, 2, u.z, Color3.fromRGB(255, 140, 100), 10, 5)
		if u.model then u.model:Destroy() end
	end
end

-- ---------------------------------------------------------------- 적
local function enemyNearestUnit(e, range)
	local best, bestD = nil, range * range
	for _, u in ipairs(Core.units) do
		if not u.dead then
			local dx = u.x - e.x
			local dz = u.z - e.z
			local d = dx * dx + dz * dz
			if d < bestD then bestD = d; best = u end
		end
	end
	return best
end

local function damageEnemy(e, dmg, owner)
	if e.dead then return end
	e.hp = e.hp - dmg
	if e.hp <= 0 then
		e.dead = true
		local gold = math.floor(e.t.gold * (1 + (Core.world.wave - 1) * 0.05))
		local pd = owner and Core.playerData[owner]
		if pd then
			Core.addMoney(pd, gold)
			Core.addExp(pd, e.t.exp)
			pd.kills = pd.kills + 1
		end
		Core.world.kills = Core.world.kills + 1
		burst(e.x, 2.4 * (e.scale or 1), e.z, COL.gold, e.kind == "boss" and 26 or 10, e.kind == "boss" and 10 or 5)
		if e.model then
			if e.bar then e.bar:Destroy() end
			e.model:Destroy()
		end
		if e.kind == "boss" then
			if owner then Core.notify(owner, "창귀 대장 처치! +" .. gold .. "냥", "gold") end
			Core.broadcast("창귀 대장이 쓰러졌습니다!", "gold")
		end
		if e.barFill then e.barFill = nil end
	end
end
Core.hooks.damageEnemy = damageEnemy

local function damageEnemiesInRadius(x, z, radius, dmg, owner)
	local n = 0
	local r2 = radius * radius
	for _, e in ipairs(Core.enemies) do
		if not e.dead then
			local dx = e.x - x
			local dz = e.z - z
			if dx * dx + dz * dz <= r2 then
				damageEnemy(e, dmg, owner)
				n = n + 1
			end
		end
	end
	return n
end
Core.hooks.damageEnemiesInRadius = damageEnemiesInRadius

local function damageAllEnemies(dmg, owner)
	local n = 0
	for _, e in ipairs(Core.enemies) do
		if not e.dead then
			damageEnemy(e, dmg, owner)
			n = n + 1
		end
	end
	return n
end
Core.hooks.damageAllEnemies = damageAllEnemies

local function spawnEnemy(kind, routeIdx)
	if #Core.enemies >= CFG.ENEMY_CAP then return nil end
	local t = Shared.ENEMIES[kind]
	local route = Shared.ROUTES[routeIdx] or Shared.ROUTES[1]
	local spawnPt = Shared.SPAWNS[routeIdx] or Shared.SPAWNS[1]
	local waveFactor = 1 + (Core.world.wave - 1) * 0.16
	local atkFactor = 1 + (Core.world.wave - 1) * 0.10
	local scale = t.scale or 1
	local model = buildEnemyModel(kind, scale)
	local e = {
		kind = kind,
		t = t,
		model = model,
		x = spawnPt.x,
		y = 0,
		z = spawnPt.z,
		hp = t.hp * waveFactor,
		maxHp = t.hp * waveFactor,
		atk = t.atk * atkFactor,
		cd = 0,
		route = route,
		rp = 1,
		atThrone = false,
		dead = false,
		yaw = 0,
		bob = math.random() * 6,
		scale = scale,
		flash = 0,
	}
	local bar, fill = makeBar(model, math.floor(52 * scale), 8, 7.4 * scale + 2.2, Color3.fromRGB(214, 68, 54))
	e.bar = bar
	e.barFill = fill
	model:PivotTo(CFrame.new(e.x, 0, e.z))
	table.insert(Core.enemies, e)
	burst(e.x, 2, e.z, Color3.fromRGB(160, 230, 140), 8, 5)
	return e
end

-- ---------------------------------------------------------------- 투사체
local function fireProjectile(x, y, z, target, dmg, aoe, color, owner)
	local part = Instance.new("Part")
	part.Name = "Arrow"
	part.Anchored = true
	part.CanCollide = false
	part.Size = aoe and Vector3.new(1.6, 1.6, 2.4) or Vector3.new(0.7, 0.7, 2.0)
	part.Color = color or Color3.fromRGB(255, 217, 160)
	part.Material = Enum.Material.Neon
	part.Transparency = 0.05
	part.CFrame = CFrame.new(x, y, z)
	part.Parent = fxFolder
	table.insert(Core.projectiles, {
		part = part,
		x = x, y = y, z = z,
		target = target,
		dmg = dmg,
		aoe = aoe or 0,
		owner = owner,
		speed = 95,
		life = 1.8,
		color = color or Color3.fromRGB(255, 217, 160),
	})
	return true
end
Core.hooks.fireProjectile = fireProjectile

local function updateProjectiles(dt)
	for i = #Core.projectiles, 1, -1 do
		local pr = Core.projectiles[i]
		pr.life = pr.life - dt
		local tx, ty, tz = pr.x, pr.y, pr.z
		if pr.target and not pr.target.dead then
			tx, ty, tz = pr.target.x, (pr.target.y or 0) + 3, pr.target.z
		elseif pr.targetPos then
			tx, ty, tz = pr.targetPos.x, pr.targetPos.y, pr.targetPos.z
		end
		local dx, dy, dz = tx - pr.x, ty - pr.y, tz - pr.z
		local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
		local step = pr.speed * dt
		if dist <= math.max(step, 3.0) or pr.life <= 0 then
			-- 명중
			if pr.target and not pr.target.dead then
				damageEnemy(pr.target, pr.dmg, pr.owner)
			end
			if pr.aoe and pr.aoe > 0 then
				damageEnemiesInRadius(tx, tz, pr.aoe, pr.dmg * 0.45, pr.owner)
			end
			burst(tx, ty, tz, pr.color, 6, 6)
			pr.part:Destroy()
			table.remove(Core.projectiles, i)
		else
			local k = step / dist
			pr.x = pr.x + dx * k
			pr.y = pr.y + dy * k
			pr.z = pr.z + dz * k
			pr.part.CFrame = CFrame.lookAt(Vector3.new(pr.x, pr.y, pr.z), Vector3.new(tx, ty, tz))
		end
	end
end

-- ---------------------------------------------------------------- 웨이브
local function startWave(player)
	if Core.world.waveOn then return false, "이미 웨이브가 진행 중입니다" end
	Core.world.wave = Core.world.wave + 1
	Core.world.waveOn = true
	Core.world.spawnQueue = Shared.waveQueue(Core.world.wave, Core.rng)
	Core.world.spawnT = 0.5
	Core.world.countdown = 0
	Core.broadcast("웨이브 " .. Core.world.wave .. " 시작! 적이 세 성문으로 진격합니다", "red")
	Core.syncAll()
	return true
end

local function waveFailed()
	Core.world.throneHp = math.floor(Core.world.throneMax * CFG.FAIL_REPAIR_RATIO)
	Core.world.waveOn = false
	Core.world.spawnQueue = {}
	Core.world.countdown = 14
	Core.world.wave = math.max(1, Core.world.wave - 1)
	for _, e in ipairs(Core.enemies) do
		if e.model then e.model:Destroy() end
		if e.bar then e.bar:Destroy() end
	end
	Core.enemies = {}
	Core.broadcast("어좌가 함락되었습니다… 진지를 재정비하세요", "red")
	Core.syncAll()
end

local function damageThrone(dmg)
	Core.world.throneHp = Core.world.throneHp - dmg
	if Core.world.throneHp <= 0 then
		Core.world.throneHp = 0
		waveFailed()
	end
end

local function updateWave(dt)
	local w = Core.world
	if w.waveOn then
		w.spawnT = w.spawnT - dt
		if w.spawnT <= 0 then
			if #w.spawnQueue > 0 then
				if #Core.enemies < CFG.ENEMY_CAP then
					local item = table.remove(w.spawnQueue, 1)
					spawnEnemy(item.kind, item.route)
					w.spawnT = math.max(0.28, 0.85 - w.wave * 0.03)
				else
					w.spawnT = 0.6
				end
			elseif #Core.enemies == 0 then
				-- 웨이브 클리어
				w.waveOn = false
				w.cleared = w.cleared + 1
				local rm, re = Shared.waveReward(w.wave)
				for _, player in ipairs(Players:GetPlayers()) do
					local pd = Core.getData(player)
					if pd then
						Core.addMoney(pd, rm)
						Core.addExp(pd, re)
						Core.notify(player, "웨이브 " .. w.wave .. " 클리어! +" .. rm .. "냥 · +" .. re .. "EXP", "gold")
					end
				end
				w.countdown = 22
				w.throneHp = math.min(w.throneMax, w.throneHp + CFG.THRONE_REPAIR)
				Core.syncAll()
			end
		end
	else
		if w.wave > 0 then
			w.countdown = w.countdown - dt
			if w.countdown <= 0 then
				w.countdown = 0
				startWave(nil)
			end
		end
	end
end

-- ---------------------------------------------------------------- 건물 생산
local function updateBuildings(dt)
	for _, b in ipairs(Core.buildings) do
		local info = Shared.BUILDINGS[b.type]
		local m = 1 + (b.lv - 1) * 0.8
		local pd = b.owner and Core.playerData[b.owner]
		if pd then
			b.prodT = b.prodT + dt
			if b.prodT >= 0.5 then
				Core.addMoney(pd, info.money * m * b.prodT)
				Core.addExp(pd, info.exp * m * b.prodT)
				b.prodT = 0
			end
		end

		if b.type == "barrack" or b.type == "range" then
			b.spawnT = b.spawnT - dt
			if b.spawnT <= 0 then
				local cap = 3 + b.lv * 2
				local mine = 0
				for _, u in ipairs(Core.units) do
					if not u.dead and u.owner == b.owner and u.home and math.abs(u.home.x - (b.x + 7)) < 1 then
						mine = mine + 1
					end
				end
				if mine < cap and #Core.units < CFG.UNIT_CAP then
					local kind
					if b.type == "barrack" then
						kind = (b.lv >= 2 and math.random() < 0.4) and "changbyeong" or "uibyeong"
					else
						local r = math.random()
						if r < 0.25 then kind = "hwacha" elseif r < 0.6 then kind = "posu" else kind = "gungsu" end
					end
					spawnUnit(kind, b.x + (math.random() - 0.5) * 8, b.z + 8, { x = b.x + 7, z = b.z + 8 }, b.owner)
				end
				b.spawnT = (b.type == "barrack") and math.max(4, 9 - b.lv * 1.5) or math.max(5, 11 - b.lv * 1.5)
			end
		end

		if b.type == "tower" then
			b.towerT = b.towerT - dt
			if b.towerT <= 0 then
				local tgt, bestD = nil, 60 * 60
				for _, e in ipairs(Core.enemies) do
					if not e.dead then
						local dx = e.x - b.x
						local dz = e.z - b.z
						local d = dx * dx + dz * dz
						if d < bestD then bestD = d; tgt = e end
					end
				end
				if tgt then
					fireProjectile(b.x, b.y + 19, b.z, tgt, 26 * b.lv * Core.atkBuffMul(b.owner), 0, Color3.fromRGB(255, 230, 176), b.owner)
				end
				b.towerT = 1.4
			end
		end
	end
end

-- ---------------------------------------------------------------- 유닛 갱신
local function updateUnits(dt)
	local throneHit = false
	for _, e in ipairs(Core.enemies) do
		if not e.dead and e.atThrone then throneHit = true; break end
	end

	for i = #Core.units, 1, -1 do
		local u = Core.units[i]
		if u.dead then
			table.remove(Core.units, i)
		else
			local t = u.t
			u.cd = u.cd - dt
			u.bob = u.bob + dt * 6
			local range = throneHit and 4000 or 240
			local tg = unitNearestEnemy(u, range)
			if tg and not throneHit and not Core.world.waveOn then
				local hdx = u.x - u.home.x
				local hdz = u.z - u.home.z
				if hdx * hdx + hdz * hdz > 300 * 300 then tg = nil end
			end

			local yaw = u.yaw
			if tg then
				local dx = tg.x - u.x
				local dz = tg.z - u.z
				local dist = math.sqrt(dx * dx + dz * dz)
				local want = t.rng * 0.72
				if dist > want then
					local sp = t.spd * ((dist > 60) and 1.9 or 1)
					u.x = u.x + dx / dist * sp * dt
					u.z = u.z + dz / dist * sp * dt
					yaw = math.atan2(dx, dz)
				elseif u.cd <= 0 then
					u.cd = t.cd
					local mul = Core.atkBuffMul(u.owner)
					if t.ranged then
						fireProjectile(u.x, 4.4, u.z, tg, t.atk * mul, t.aoe or 0,
							(u.kind == "hwacha") and Color3.fromRGB(255, 138, 42) or Color3.fromRGB(255, 217, 160), u.owner)
					else
						damageEnemy(tg, t.atk * mul, u.owner)
						burst(tg.x, 3, tg.z, Color3.fromRGB(255, 224, 160), 4, 3)
					end
				end
			else
				local hx, hz = u.home.x, u.home.z
				local hd = math.sqrt((hx - u.x) * (hx - u.x) + (hz - u.z) * (hz - u.z))
				if hd > 4 then
					u.x = u.x + (hx - u.x) / hd * t.spd * 0.55 * dt
					u.z = u.z + (hz - u.z) / hd * t.spd * 0.55 * dt
					yaw = math.atan2(hx - u.x, hz - u.z)
				end
			end
			u.yaw = yaw
			local bob = math.abs(math.sin(u.bob)) * 0.12
			u.model:PivotTo(CFrame.new(u.x, bob, u.z) * CFrame.Angles(0, yaw, 0))
			if u.model then
				local bar = u.model:FindFirstChild("HealthBar")
				if not bar and u.hp < u.maxHp then
					makeBar(u.model, 40, 6, 9.4, Color3.fromRGB(110, 200, 255))
				elseif bar then
					local back = bar:FindFirstChild("Frame")
					local fill = back and back:FindFirstChild("Fill")
					if fill then fill.Size = UDim2.new(math.clamp(u.hp / u.maxHp, 0, 1), 0, 1, 0) end
				end
			end
		end
	end
end

-- ---------------------------------------------------------------- 적 갱신
local function updateEnemies(dt)
	local w = Core.world
	for i = #Core.enemies, 1, -1 do
		local e = Core.enemies[i]
		if e.dead then
			table.remove(Core.enemies, i)
		else
			e.cd = e.cd - dt
			e.bob = e.bob + dt * 5.5
			if e.flash > 0 then e.flash = e.flash - dt end

			local tu = enemyNearestUnit(e, 42)
			local targetY = 0
			if tu then
				local dx = tu.x - e.x
				local dz = tu.z - e.z
				local d = math.sqrt(dx * dx + dz * dz)
				if d > 6.2 then
					e.x = e.x + dx / d * e.t.spd * dt
					e.z = e.z + dz / d * e.t.spd * dt
				elseif e.cd <= 0 then
					e.cd = e.t.cd
					damageUnit(tu, e.atk)
					burst(tu.x, 3, tu.z, Color3.fromRGB(255, 122, 90), 4, 3)
				end
				e.yaw = math.atan2(dx, dz)
			elseif not e.atThrone then
				local wp = e.route[e.rp]
				if not wp then
					e.atThrone = true
					targetY = Shared.THRONE.y
				else
					local dx = wp[1] - e.x
					local dz = wp[2] - e.z
					local dist = math.sqrt(dx * dx + dz * dz)
					targetY = wp[3] or 0
					if dist < 6 then
						e.rp = e.rp + 1
						if e.rp > #e.route then e.atThrone = true end
					else
						e.x = e.x + dx / dist * e.t.spd * dt
						e.z = e.z + dz / dist * e.t.spd * dt
						e.yaw = math.atan2(dx, dz)
					end
				end
			else
				targetY = Shared.THRONE.y
				if e.cd <= 0 then
					e.cd = e.t.cd
					damageThrone(e.atk)
					burst(Shared.THRONE.x, Shared.THRONE.y + 4, Shared.THRONE.z, Color3.fromRGB(255, 90, 60), 6, 4)
					if w.throneHp <= 0 then return end
				end
			end

			e.y = e.y + (targetY - e.y) * math.min(1, dt * 5)
			local bob = math.abs(math.sin(e.bob)) * 0.1
			e.model:PivotTo(CFrame.new(e.x, e.y + bob, e.z) * CFrame.Angles(0, e.yaw, 0))
			if e.barFill then
				e.barFill.Size = UDim2.new(math.clamp(e.hp / e.maxHp, 0, 1), 0, 1, 0)
			end
			if e.model then
				local scale = math.clamp(e.hp / e.maxHp, 0, 1)
				if scale < 1 then
					local col = Color3.fromRGB(math.floor(150 + 105 * (1 - scale)), math.floor(60 + 90 * scale), 60)
					if e.barFill then e.barFill.BackgroundColor3 = col end
				end
			end
		end
	end
end

-- ---------------------------------------------------------------- 상점 (모의 결제)
-- 실제 판매를 붙일 때는 productId 에 로블록스 DevProduct ID를 넣고
-- MarketplaceService:PromptProductPurchase 로 바꾸면 된다. 지금은 0 = 모의.
local SHOP_ITEMS = {
	{ id = "vip", name = "금전·경험치 2배 (5분)", desc = "VIP 300초", productId = 0 },
	{ id = "rank", name = "즉시 신분 승급", desc = "다음 신분으로 바로", productId = 0 },
	{ id = "hwacha", name = "황금 화차 소환", desc = "화차 1대 즉시 소환", productId = 0 },
	{ id = "judgment", name = "천벌 부적", desc = "현재 적 전체 400 피해", productId = 0 },
}

local function shopList()
	local out = {}
	for _, item in ipairs(SHOP_ITEMS) do
		out[#out + 1] = { id = item.id, name = item.name, desc = item.desc, productId = item.productId }
	end
	return out
end

local function applyShop(player, itemId)
	local pd = Core.getData(player)
	if not pd then return false end
	if itemId == "vip" then
		pd.vip = 300
		Core.notify(player, "VIP 모의 구매 — 5분간 금전·경험치 2배", "gold")
	elseif itemId == "rank" then
		if pd.rank >= Shared.MAX_RANK - 1 then
			Core.notify(player, "이미 왕입니다", "warn")
			return false
		end
		pd.rank = pd.rank + 1
		if Core.hooks.refreshLook then Core.hooks.refreshLook(player) end
		Core.notify(player, "즉시 승급 → " .. Shared.rankName(pd.rank), "gold")
	elseif itemId == "hwacha" then
		local pos = Core.charPosition(player)
		if pos then
			spawnUnit("hwacha", pos.X + 5, pos.Z + 5, { x = pos.X + 5, z = pos.Z + 5 }, player)
		end
		Core.notify(player, "황금 화차 소환!", "gold")
	elseif itemId == "judgment" then
		local n = damageAllEnemies(400, player)
		Core.notify(player, "천벌 부적 — 적 " .. n .. "기 타격", "gold")
	else
		return false
	end
	Core.syncPlayer(player)
	return true
end

-- ---------------------------------------------------------------- 원격 액션
local ACTION = Core.getRemote(Shared.REMOTES.ACTION)

ACTION.OnServerEvent:Connect(function(player, action, arg1, arg2)
	local pd = Core.getData(player)
	if not pd then return end
	if type(action) ~= "string" then return end

	if action == "Info" then
		Core.syncPlayer(player)
	elseif action == "WaveStart" then
		local ok, msg = startWave(player)
		if not ok and msg then Core.notify(player, msg, "warn") end
	elseif action == "Build" then
		local padId = tonumber(arg1)
		local btype = tostring(arg2)
		if not padId or not Shared.BUILDINGS[btype] then return end
		local pos = Core.charPosition(player)
		local pad = Core.pads[padId]
		if pad and pos then
			local d = Core.padDistance(pad, pos)
			if d > CFG.BUILD_RADIUS then
				Core.notify(player, "건설 터 가까이로 이동하세요", "warn")
				return
			end
		end
		local ok, msg = placeBuilding(player, padId, btype)
		if not ok and msg then Core.notify(player, msg, "warn") end
	elseif action == "Upgrade" then
		local padId = tonumber(arg1)
		if not padId then return end
		local ok, msg = upgradeBuilding(player, padId)
		if not ok and msg then Core.notify(player, msg, "warn") end
	elseif action == "Demolish" then
		local padId = tonumber(arg1)
		if not padId then return end
		local ok, msg = demolishBuilding(player, padId)
		if not ok and msg then Core.notify(player, msg, "warn") end
	elseif action == "Gather" then
		local nodeId = tonumber(arg1)
		if not nodeId then return end
		local ok, msg = gatherNode(player, nodeId)
		if not ok and msg then Core.notify(player, msg, "warn") end
	elseif action == "GatherNearest" then
		local pos = Core.charPosition(player)
		local best, bestD = nil, 24
		for _, node in pairs(Core.nodes) do
			if node.alive and pos then
				local dx = node.x - pos.X
				local dz = node.z - pos.Z
				local d = math.sqrt(dx * dx + dz * dz)
				if d < bestD then bestD = d; best = node end
			end
		end
		if best then
			local ok, msg = gatherNode(player, best.id)
			if not ok and msg then Core.notify(player, msg, "warn") end
		else
			Core.notify(player, "가까이에 자원 노드가 없습니다", "warn")
		end
	elseif action == "RankUp" then
		Core.hooks.rankUp(player)
	elseif action == "Skill" then
		Core.hooks.useSkill(player)
	elseif action == "Shop" then
		applyShop(player, tostring(arg1))
	elseif action == "Menu" then
		local nearPad = Core.nearestEmptyPad(player)
		Core.getRemote(Shared.REMOTES.SYNC):FireClient(player, {
			kind = "menu",
			build = Core.buildMenu(player),
			shop = shopList(),
			nearPad = nearPad and nearPad.id or 0,
			nearPadZone = nearPad and Shared.ZONE_NAME[nearPad.zone] or "",
		})
	end
end)

-- ---------------------------------------------------------------- 접속 처리
local function onPlayerAdded(player)
	local pd = Core.getData(player)
	Core.notify(player, "노비 " .. player.Name .. " 님, 궁궐을 지키세요! 금전 150냥·목재 16·석재 10으로 시작합니다", "gold")
	task.delay(1.5, function()
		Core.syncPlayer(player)
		if Core.hooks.refreshLook then Core.hooks.refreshLook(player) end
	end)
	Core.syncPlayer(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in ipairs(Players:GetPlayers()) do
	onPlayerAdded(p)
end

Players.PlayerRemoving:Connect(function(player)
	-- 이 플레이어가 세운 건물은 주인을 잃는다 (건물은 남아 계속 서 있음)
	for _, b in ipairs(Core.buildings) do
		if b.owner == player then b.owner = nil end
	end
	for _, u in ipairs(Core.units) do
		if u.owner == player then u.owner = nil end
	end
	Core.playerData[player] = nil
end)

-- ---------------------------------------------------------------- 메인 루프
local syncAcc = 0

RunService.Heartbeat:Connect(function(dt)
	if not dt or dt <= 0 then return end
	if dt > 0.35 then dt = 0.35 end
	Core.world.elapsed = Core.world.elapsed + dt

	for _, pd in pairs(Core.playerData) do
		if pd.skillCd > 0 then pd.skillCd = math.max(0, pd.skillCd - dt) end
		if pd.gatherCd > 0 then pd.gatherCd = math.max(0, pd.gatherCd - dt) end
		if pd.gatherBuff > 0 then pd.gatherBuff = math.max(0, pd.gatherBuff - dt) end
		if pd.atkBuff > 0 then pd.atkBuff = math.max(0, pd.atkBuff - dt) end
		if pd.vip > 0 then pd.vip = math.max(0, pd.vip - dt) end
	end

	updateBuildings(dt)
	updateWave(dt)
	updateUnits(dt)
	updateEnemies(dt)
	updateProjectiles(dt)
	updateEffects(dt)
	reviveNodes(dt)

	syncAcc = syncAcc + dt
	if syncAcc >= CFG.SYNC_INTERVAL then
		syncAcc = 0
		Core.syncAll()
	end
end)

print("[PalaceDefense] 02_EconomyAndDefense 시작 — 건설 터 " .. #Shared.PADS .. "곳, 자원 노드 " .. #Shared.NODES .. "곳")
