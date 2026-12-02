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

-- 앞으로 정의될 함수 (분열 귀신이 처치 시 소형을 낳을 수 있도록 미리 이름을 잡아 둔다)
local spawnEnemy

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

-- ---------------------------------------------------------------- V5 절차적 리그 (걷기 · 공격 스윙)
-- 모델을 만들 때 다리·팔의 기준 CFrame 을 적어 두고, 갱신 루프에서 관절을 돌린다.
-- 모델은 PivotTo 로 이동하므로 "모델 피벗 × 기준 CFrame × 관절 회전" 으로 계산한다.
local rigs = setmetatable({}, { __mode = "k" })

local function registerRig(model)
	local set = { rest = {} }
	for _, name in ipairs({ "LegL", "LegR", "ArmL", "ArmR" }) do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			set.rest[part] = part.CFrame
			set[name:lower()] = part
		end
	end
	rigs[model] = set
end

local function poseRig(model, phase, moving, swing)
	local set = rigs[model]
	if not set then return end
	local pivot = model:GetPivot()
	local amp = moving and 0.55 or 0.06
	local s = math.sin(phase)
	local function joint(part, ang)
		local rest = part and set.rest[part]
		if not rest then return end
		local h = part.Size.Y * 0.5
		part.CFrame = pivot * rest * CFrame.new(0, h, 0) * CFrame.Angles(ang, 0, 0) * CFrame.new(0, -h, 0)
	end
	joint(set.legl, s * amp)
	joint(set.legr, -s * amp)
	joint(set.arml, -s * amp * 0.7)
	local armAng = s * amp * 0.7
	if swing and swing > 0 then
		armAng = -1.45 * math.sin(math.pi * math.clamp(1 - swing / 0.3, 0, 1))
	end
	joint(set.armr, armAng)
end

local rigAcc, rigPhase = 0, 0
local function updateRigs(dt)
	rigAcc = rigAcc + dt
	if rigAcc < 0.1 then return end
	local step = rigAcc
	rigAcc = 0
	rigPhase = rigPhase + step * 9
	for _, u in ipairs(Core.units) do
		if not u.dead and u.model then
			if u.swing and u.swing > 0 then u.swing = math.max(0, u.swing - step) end
			poseRig(u.model, rigPhase + (u.bob or 0) * 0.5, u.moving == true, u.swing or 0)
		end
	end
	for _, e in ipairs(Core.enemies) do
		if not e.dead and e.model then
			if e.swing and e.swing > 0 then e.swing = math.max(0, e.swing - step) end
			poseRig(e.model, rigPhase + (e.bob or 0) * 0.5, e.moving == true, e.swing or 0)
		end
	end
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
	-- V5: 견갑 · 흉갑 · 등깃발로 실루엣 강화
	P(model, "PauldronL", 1.3, 0.5, 1.6, -2.0, 4.9, 0, trim, {})
	P(model, "PauldronR", 1.3, 0.5, 1.6, 2.0, 4.9, 0, trim, {})
	P(model, "ChestPlate", 2.5, 0.7, 0.3, 0, 4.4, 0.85, trim, { mat = Enum.Material.Metal })
	if kind == "geumwi" or kind == "changbyeong" then
		P(model, "BannerPole", 0.16, 8.4, 0.16, -0.9, 4.6, -1.4, COL.woodDark, {})
		P(model, "Banner", 0.08, 2.2, 1.8, -0.9, 8.0, -2.3, trim, {})
	end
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
	registerRig(model)
	return model
end

-- ---------------------------------------------------------------- 적 모델
local function attachTrail(part, color, width, life)
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(-width, 0, 0), Vector3.new(width, 0, 0)
	a0.Parent, a1.Parent = part, part
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Color = ColorSequence.new(color)
	trail.LightEmission = 1
	trail.Lifetime = life
	trail.MinLength = 0.08
	trail.FaceCamera = true
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.Parent = part
end

local function mist(part, color, rate, size)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(color)
	smoke.LightEmission = 0.7
	smoke.Rate = rate
	smoke.Lifetime = NumberRange.new(0.45, 0.95)
	smoke.Speed = NumberRange.new(1.2, 3.4)
	smoke.SpreadAngle = Vector2.new(70, 70)
	smoke.Size = NumberSequence.new(size * 0.25, size)
	smoke.Transparency = NumberSequence.new(0.25, 1)
	smoke.Parent = part
end

local function flame(part, color, secondary, size)
	local fire = Instance.new("Fire")
	fire.Color, fire.SecondaryColor = color, secondary
	fire.Size, fire.Heat = size, 3
	fire.Parent = part
end

local function buildEnemyModel(kind, s)
	local t = Shared.ENEMIES[kind]
	local model = newModel("Enemy_" .. kind, enemiesFolder)
	local function limb(name, w, h, d, x, y, z, color, opts)
		opts = opts or {}
		opts.collide = false
		local part = P(model, name, w*s, h*s, d*s, x*s, y*s, z*s, color, opts)
		part.CanTouch, part.CanQuery = false, false
		return part
	end
	local neon = { mat = Enum.Material.Neon }
	local metal = { mat = Enum.Material.Metal }
	local skin, robe, glow = t.skin, t.robe, t.glow
	if kind == "wisp" then
		limb("BlueFlame", 3.3, 4.1, 2.8, 0, 2.3, 0, glow, { mat = Enum.Material.Neon, shape = Enum.PartType.Ball, trans = 0.3 })
		local core = limb("FlameHeart", 1.55, 2.6, 1.45, 0, 2.8, 0.23, skin, { mat = Enum.Material.Neon, shape = Enum.PartType.Ball })
		for _, side in ipairs({-1, 1}) do
			limb("FlameTongue", 0.85, 2.65, 0.7, side * 1.25, 2.55, 0.25, glow, { rz = side * 0.42, mat = Enum.Material.Neon })
			limb("Eye", 0.3, 0.37, 0.2, side * 0.44, 2.75, 1.37, robe)
		end
		mist(core, glow, 21, 3.2)
		flame(core, skin, glow, 4.5)
		attachTrail(core, glow, 1.05, 0.36)
	else
		local lean = kind == "runner" and 0.4 or 0
		limb("LegL", 1.3, 2.4, 1.5, -0.8, 1.2, 0, robe, { rx = -lean })
		limb("LegR", 1.3, 2.4, 1.5, 0.8, 1.2, 0, robe, { rx = lean })
		limb("Body", kind == "bull" and 3.7 or 3.1, 3.2, 1.9, 0, 3.8, 0, robe, { rx = lean })
		limb("Belly", 2.4, 2, 0.4, 0, 3.4, 1, skin)
		limb("ArmL", 1, 3, 1, -2.1, 3.9, 0.3, skin, { rx = -lean - 0.25 })
		limb("ArmR", 1, 3, 1, 2.1, 3.9, 0.3, skin, { rx = lean - 0.25 })
		local head = limb("Head", 1.9, 1.8, 1.8, 0, 6.4, 0.1 + lean, skin)
		limb("EyeL", 0.4, 0.3, 0.2, -0.4, 6.6, 1.04 + lean, glow, neon)
		limb("EyeR", 0.4, 0.3, 0.2, 0.4, 6.6, 1.04 + lean, glow, neon)
		limb("Jaw", 1.2, 0.4, 0.4, 0, 5.7, 1 + lean, Color3.fromRGB(60, 30, 30))
		if kind == "zombie" then
			local aura = limb("PlagueAura", 4.7, 0.22, 4.7, 0, 0.3, 0, glow, { rz = math.pi / 2, shape = Enum.PartType.Cylinder, mat = Enum.Material.Neon, trans = 0.58 })
			-- Cylinder thickness runs along its local X axis.
			aura.Size = Vector3.new(0.22*s, 4.7*s, 4.7*s)
			mist(aura, glow, 10, 2.9)
		elseif kind == "armor" then
			limb("Plate", 3.4, 2.75, 2.2, 0, 4.0, 0, COL.stoneDark, metal)
			limb("Helm", 2.2, 1, 2, 0, 7.4, 0.1, COL.stoneDark, metal)
			limb("Shield", 1.85, 3.1, 0.42, -2.35, 3.8, 1.22, COL.woodDark, metal)
		elseif kind == "runner" then
			limb("Scarf", 0.55, 0.6, 2.7, 0.8, 5.55, -1.26, glow, neon)
			attachTrail(head, glow, 1.28*s, 0.35)
		elseif kind == "caster" then
			limb("Hood", 2.2, 1.35, 1.9, 0, 7.25, -0.12, robe)
			limb("Staff", 0.32, 7.8, 0.32, 2.4, 3.85, 0.83, COL.woodDark)
			local gem = limb("PoisonOrb", 0.94, 0.94, 0.94, 2.4, 8.03, 0.83, glow, { shape = Enum.PartType.Ball, mat = Enum.Material.Neon })
			mist(gem, glow, 11, 1.9)
		elseif kind == "bull" then
			for _, side in ipairs({-1, 1}) do
				limb("Shoulder", 1.5, 1.4, 2, side * 2.1, 5.1, 0, COL.stoneDark, metal)
				limb(side < 0 and "HornL" or "HornR", 0.74, 2.25, 0.75, side * 1.26, 7.65, 0, COL.stoneLight, { rz = -side * 0.83 })
				limb("HornTip", 0.37, 1.32, 0.41, side * 2.2, 8.49, 0, COL.trim, { rz = -side * 0.24 })
			end
			limb("Muzzle", 1.72, 0.92, 0.9, 0, 6.02, 1.2, robe)
		elseif kind == "boss" then
			limb("Crown", 2.35, 0.45, 2.05, 0, 7.4, 0.03, COL.gold, metal)
			limb("CrownCrest", 0.42, 1.15, 0.34, 0, 8.05, 0.5, glow, neon)
			limb("Cape", 3.55, 4.6, 0.45, 0, 3.8, -1.2, Color3.fromRGB(98, 26, 52))
			limb("Spear", 0.32, 8.3, 0.32, 2.48, 4.5, 0.72, COL.woodDark)
			limb("SpearTip", 0.66, 1.8, 0.48, 2.48, 9.11, 0.72, glow, neon)
			mist(head, glow, 13, 3.5)
		end
	end
	registerRig(model)
	return model
end

-- ---------------------------------------------------------------- 체력바
local function makeBar(model, width, height, yOffset, color)
	local bg = Instance.new("BillboardGui")
	bg.Name = "HealthBar"
	bg.Size = UDim2.new(0, width, 0, height)
	bg.StudsOffset = Vector3.new(0, yOffset, 0)
	bg.Adornee = model.PrimaryPart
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
	count = math.min(count or 6, 72 - #Core.effects)
	for i = 1, count do
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch, p.CanQuery = false, false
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

-- 화면 중앙 대형 금빛 배너 (승급·잭팟·균열·어명) : 서버가 모든 클라이언트에 보낸다
local bannerRemote = Core.getRemote(Shared.REMOTES.BANNER)
Core.hooks.banner = function(title, sub, style)
	bannerRemote:FireAllClients(tostring(title or ""), tostring(sub or ""), tostring(style or "rank"))
end

local visuals = {}
local impactRemote = Core.getRemote(Shared.REMOTES.IMPACT)
local function fxPart(name, pos, size, color, transparency)
	local part = P(fxFolder, name, size.X, size.Y, size.Z, pos.X, pos.Y, pos.Z, color,
		{ mat = Enum.Material.Neon, collide = false, trans = transparency })
	part.CanTouch, part.CanQuery = false, false
	return part
end

local function animate(part, duration, delay, scale, rise, label)
	table.insert(visuals, { part = part, age = -(delay or 0), duration = duration, size = part.Size,
		alpha = part.Transparency, scale = scale or 1, rise = rise or 0, cf = part.CFrame, label = label })
	if delay and delay > 0 then part.Transparency = 1 end
end

local function beam(name, a, b, width, color, delay, life)
	if #visuals >= 210 or (b - a).Magnitude < 0.04 then return end
	local mid = a:Lerp(b, 0.5)
	local piece = fxPart(name, mid, Vector3.new(width, width * 0.7, (a - b).Magnitude + 0.09), color, 0.08)
	piece.CFrame = CFrame.lookAt(mid, b)
	animate(piece, life or 0.34, delay)
end

local function pulse(pos, radius, color, life, shake)
	if #visuals < 210 then
		local disc = fxPart("Shockwave", pos, Vector3.new(0.2, radius * 0.6, radius * 0.6), color, 0.52)
		disc.Shape = Enum.PartType.Cylinder
		disc.CFrame *= CFrame.Angles(0, 0, math.pi / 2)
		animate(disc, life, 0, 3.33)
	end
	if shake then impactRemote:FireAllClients(pos, shake) end
end

local function crescent(pos, yaw, radius, color, delay, name)
	local previous
	for i = 0, 12 do
		local f = i / 12
		local angle = yaw + (f - 0.5) * 2.75
		local point = pos + Vector3.new(math.sin(angle) * radius, math.sin(f * math.pi) * 1.4, math.cos(angle) * radius)
		if previous then
			beam(name or "MeleeTrail", previous, point, 0.25 + math.sin(f * math.pi) * 0.72, color, (delay or 0) + i * 0.013, 0.27)
		end
		previous = point
	end
end

local function damagePopup(x, y, z, dmg, color, big)
	if #visuals >= 150 then return end
	local anchor = fxPart("DamagePopup", Vector3.new(x + (math.random() - 0.5) * 1.3, y, z), Vector3.new(.1, .1, .1), color, 1)
	local gui = Instance.new("BillboardGui")
	gui.Adornee = anchor
	gui.AlwaysOnTop = true
	gui.MaxDistance = big and 190 or 130
	gui.Size = UDim2.fromOffset(big and 150 or 84, big and 40 or 24)
	gui.Parent = anchor
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.GothamBlack
	text.TextSize = big and 34 or 17
	text.BackgroundTransparency = 1
	text.TextColor3 = big and Color3.fromRGB(255, 176, 46) or color
	text.TextStrokeTransparency = 0.15
	text.Text = (big and "★" or "−") .. math.max(1, math.floor(dmg + 0.5))
	text.Parent = gui
	animate(anchor, big and 0.95 or 0.7, 0, big and 1.5 or 1, big and 4.2 or 2.8, text)
end

local function royalDragon(pos, yaw, color)
	local cf = CFrame.new(pos) * CFrame.Angles(0, yaw + math.pi, 0)
	local last
	for i = 0, 17 do
		local a = i / 17 * math.pi * 1.75
		local v = cf:PointToWorldSpace(Vector3.new(math.sin(a) * 10, 1 + i * 0.55, math.cos(a) * 10))
		if last then
			beam("GoldDragon", last, v, 0.52 + i * 0.075, color, i * 0.022, 0.56)
			if i % 3 == 0 then
				local fork = v + Vector3.new((i % 2 == 0 and -1 or 1) * 3, -3, 2.4)
				beam("DragonLightning", v, fork, 0.38, color, i * 0.022, 0.4)
				beam("DragonLightning", fork, fork + Vector3.new(-1.7, -3.4, 2.4), 0.32, color, i * 0.022 + 0.02, 0.4)
			end
		end
		last = v
	end
	local forward, side = cf.LookVector, cf.RightVector
	local snout = last + forward * 3
	for _, sign in ipairs({-1, 1}) do
		beam("DragonJaw", last + side * sign * 1.35, snout + side * sign * 0.75, 0.85, color, 0.37, 0.62)
		beam("DragonAntler", last + side * sign * 1.05, last + side * sign * 2.6 + Vector3.new(0, 2.9, 0), 0.55, color, 0.38, 0.62)
		beam("DragonWhisker", snout + side * sign * 0.5, snout + side * sign * 3.4 + Vector3.new(0, 1.15, 0), 0.22, color, 0.42, 0.58)
	end
end

Core.hooks.crescent = crescent
Core.hooks.pulse = pulse
Core.hooks.royalDragon = royalDragon

local function updateEffects(dt)
	for i = #visuals, 1, -1 do
		local fx = visuals[i]
		fx.age += dt
		if fx.age >= fx.duration then
			fx.part:Destroy()
			table.remove(visuals, i)
		elseif fx.age >= 0 then
			local f = fx.age / fx.duration
			local e = 1 - (1 - f)^2
			fx.part.Transparency = fx.alpha + (1 - fx.alpha) * f
			if fx.scale ~= 1 then
				local k = 1 + (fx.scale - 1) * e
				fx.part.Size = Vector3.new(fx.size.X, fx.size.Y * k, fx.size.Z * k)
			end
			if fx.rise ~= 0 then fx.part.CFrame = fx.cf + Vector3.new(0, e * fx.rise, 0) end
			if fx.label then
				fx.label.TextTransparency = f^2
				fx.label.TextStrokeTransparency = 0.15 + 0.85 * f^2
			end
		end
	end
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

-- 전설 영웅 (V3): 소환 시 3% 확률로 체력·공격력 2배 + 금빛 오라
local function makeLegendary(u)
	if not u or u.legend then return false end
	local base = Shared.UNITS[u.kind]
	if not base then return false end
	u.legend = true
	u.maxHp = base.hp * 2
	u.hp = u.maxHp
	u.t = setmetatable({ atk = base.atk * 2 }, { __index = base })
	if u.model and u.model.PrimaryPart then
		local aura = P(u.model, "LegendAura", 0.28, 7, 7, 0, 0.35, 0, Color3.fromRGB(255, 210, 74),
			{ mat = Enum.Material.Neon, trans = 0.55, collide = false })
		aura.Shape = Enum.PartType.Cylinder
		aura.CFrame = CFrame.new(u.x, 0.35, u.z) * CFrame.Angles(0, 0, math.pi / 2)
		P(u.model, "LegendCrown", 1.8, 0.55, 1.8, 0, 8.1, 0, Color3.fromRGB(255, 224, 138),
			{ mat = Enum.Material.Neon, collide = false })
	end
	if u.owner then
		local pd = Core.playerData[u.owner]
		if pd then pd.legends = (pd.legends or 0) + 1 end
		Core.notify(u.owner, "✨ 전설 영웅 강림! " .. base.name .. " (체력·공격력 2배)", "gold")
	end
	Core.hooks.banner("전설 영웅 강림!", base.name .. " · 체력·공격력 2배", "jackpot")
	burst(u.x, 4, u.z, Color3.fromRGB(255, 224, 138), 24, 9)
	return true
end

local function tryLegendary(u)
	if u and math.random() < CFG.LEGEND_CHANCE then
		return makeLegendary(u)
	end
	return false
end
Core.hooks.legendary = makeLegendary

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

local zones = {}
local function addZone(kind, pos, radius, duration, dps, owner)
	-- Overlapping flame puddles from one volley refresh instead of multiplying DoT.
	for _, zone in ipairs(zones) do
		if zone.kind == kind and zone.owner == owner and (zone.pos - pos).Magnitude < radius * 0.55 then
			zone.life = math.max(zone.life, duration)
			zone.dps = math.max(zone.dps, dps)
			return
		end
	end
	if #zones >= 32 then
		local oldest = table.remove(zones, 1)
		oldest.part:Destroy()
	end
	local color = kind == "poison" and Color3.fromRGB(141, 240, 67) or Color3.fromRGB(255, 109, 38)
	local area = fxPart(kind == "poison" and "PoisonCloud" or "FireZone", pos, Vector3.new(0.17, radius * 2, radius * 2), color, 0.73)
	area.Shape = Enum.PartType.Cylinder
	area.CFrame *= CFrame.Angles(0, 0, math.pi / 2)
	mist(area, color, 32, kind == "poison" and 4.8 or 2.7)
	if kind == "fire" then flame(area, Color3.fromRGB(255, 176, 55), color, radius) end
	table.insert(zones, { kind = kind, pos = pos, radius = radius, life = duration, tick = 0, dps = dps, owner = owner, part = area })
end

-- ---------------------------------------------------------------- 필드 구슬 (V3)
-- 처치 시 12% 확률로 떨어지는 보상 구슬. 20초 뒤 사라지고, 플레이어가 12stud 안에 오면 자동 획득.
local orbFolder = Instance.new("Folder")
orbFolder.Name = "PalaceOrbs"
orbFolder.Parent = Workspace
local orbs = {}

local function spawnOrb(x, z, kind)
	while #orbs >= CFG.ORB_CAP do
		local old = table.remove(orbs, 1)
		if old and old.part then old.part:Destroy() end
	end
	kind = kind or (math.random() < 0.34 and "haste" or "gold")
	local color = kind == "haste" and Color3.fromRGB(127, 240, 255) or Color3.fromRGB(255, 210, 74)
	local part = fxPart("Orb", Vector3.new(x, 2.6, z), Vector3.new(1.7, 1.7, 1.7), color, 0.05)
	part.Shape = Enum.PartType.Ball
	part.Material = Enum.Material.Neon
	part.Parent = orbFolder
	local halo = P(orbFolder, "OrbHalo", 0.25, 4.2, 4.2, x, 0.4, z, color, { mat = Enum.Material.Neon, trans = 0.5, collide = false })
	halo.Shape = Enum.PartType.Cylinder
	halo.CFrame = CFrame.new(x, 0.4, z) * CFrame.Angles(0, 0, math.pi / 2)
	table.insert(orbs, { part = part, halo = halo, x = x, z = z, kind = kind, life = CFG.ORB_LIFE, spin = 0 })
end
Core.hooks.spawnOrb = spawnOrb
Core.hooks.spawnEnemy = spawnEnemy   -- V11 이벤트 던전·필드 보스가 쓴다

local function updateOrbs(dt)
	if #orbs == 0 then return end
	for i = #orbs, 1, -1 do
		local o = orbs[i]
		o.life = o.life - dt
		o.spin = o.spin + dt * 3
		if o.part and o.part.Parent then
			o.part.CFrame = CFrame.new(o.x, 2.6 + math.sin(o.spin) * 0.45, o.z) * CFrame.Angles(0, o.spin, 0)
		end
		local picked = nil
		for _, p in ipairs(Players:GetPlayers()) do
			local pos = Core.charPosition(p)
			if pos and (pos.X - o.x) ^ 2 + (pos.Z - o.z) ^ 2 <= CFG.ORB_PICK ^ 2 then
				picked = p
				break
			end
		end
		if picked then
			local pd = Core.getData(picked)
			if pd then
				if o.kind == "haste" then
					pd.haste = math.max(pd.haste or 0, CFG.ORB_HASTE)
					Core.notify(picked, "⚡ 신속의 구슬 — " .. CFG.ORB_HASTE .. "초 공격 속도 증가", "gold")
				else
					Core.addMoney(pd, CFG.ORB_GOLD)
					Core.notify(picked, "💰 구슬 +" .. CFG.ORB_GOLD .. "냥", "gold")
				end
				Core.syncPlayer(picked)
			end
			burst(o.x, 3, o.z, o.kind == "haste" and Color3.fromRGB(127, 240, 255) or Color3.fromRGB(255, 210, 74), 8, 5)
			o.life = 0
		end
		if o.life <= 0 then
			if o.part then o.part:Destroy() end
			if o.halo then o.halo:Destroy() end
			table.remove(orbs, i)
		end
	end
end

local barricades = {}
local barricadeFolder = Instance.new("Folder")
barricadeFolder.Name = "PalaceBarricades"
barricadeFolder.Parent = Workspace

local function resetBarricades(active)
	for _, b in ipairs(barricades) do b.model:Destroy() end
	table.clear(barricades)
	if not active then return end
	-- 정문 · 동문 · 서문 · 북문 4개 진격로에 하나씩
	local positions = {{0, 430, 0}, {200, 300, math.pi / 2}, {-200, 300, -math.pi / 2}, {0, -208, 0}}
	for routeIdx, point in ipairs(positions) do
		local model = newModel("Barricade_" .. routeIdx, barricadeFolder)
		for i = -2, 2 do
			P(model, "Stake", 0.7, 4.5, 0.75, i * 1.8, 2.1, 0, COL.woodDark, { rx = -0.33, collide = false, mat = Enum.Material.Wood })
		end
		for _, y in ipairs({1.1, 2.75}) do
			P(model, "Crossbar", 8.3, 0.65, 0.65, 0, y, 0, COL.wood, { collide = false, mat = Enum.Material.Wood })
		end
		local cf = CFrame.new(point[1], 0.5, point[2]) * CFrame.Angles(0, point[3], 0)
		model:PivotTo(cf)
		barricades[routeIdx] = { model = model, cf = cf, x = point[1], z = point[2] }
	end
end

local function shoveBarricade(e, b)
	local aim = Vector3.new(b.x - e.x, 0, b.z - e.z)
	if aim.Magnitude < 0.1 then aim = Vector3.new(math.sin(e.yaw), 0, math.cos(e.yaw)) end
	b.shove = aim.Unit * (e.t.shove + 2)
	b.age = 0
	pulse(Vector3.new(b.x, 0.55, b.z), 11, e.t.glow, 0.38, 0.48)
	burst(b.x, 2, b.z, COL.wood, 12, 8)
end

local function updateBarricades(dt)
	for _, b in ipairs(barricades) do
		if b.age and b.age < 0.58 then
			b.age = math.min(b.age + dt, 0.58)
			local f = b.age / 0.58
			b.model:PivotTo((b.cf + b.shove * f + Vector3.new(0, math.sin(f * math.pi) * 3 + 1.3 * f, 0)) * CFrame.Angles(f * 1.45, f * -0.34, 0))
		end
	end
end

local function pushAway(entity, x, z, distance, fallbackYaw)
	local dx, dz = entity.x - x, entity.z - z
	local d = math.sqrt(dx * dx + dz * dz)
	if d < 0.01 then
		dx, dz, d = math.sin(fallbackYaw or 0), math.cos(fallbackYaw or 0), 1
	end
	entity.pushX, entity.pushZ = dx / d * distance, dz / d * distance
	entity.pushT = 0.42
	if entity.atThrone then
		entity.atThrone = false
		entity.rp = #entity.route
	end
end

local function updatePush(entity, dt)
	if not entity.pushT or entity.pushT <= 0 then return false end
	local step = math.min(dt, entity.pushT)
	entity.pushT -= step
	entity.x += entity.pushX * step / 0.42
	entity.z += entity.pushZ * step / 0.42
	return true
end

local function healAllies(x, z, radius, amount)
	local healed = 0
	for _, u in ipairs(Core.units) do
		if not u.dead and u.hp < u.maxHp and (u.x - x)^2 + (u.z - z)^2 <= radius^2 then
			u.hp = math.min(u.maxHp, u.hp + amount)
			burst(u.x, 3.2, u.z, Color3.fromRGB(105, 255, 164), 3, 2.5)
			healed += 1
		end
	end
	return healed
end
Core.hooks.healAllies = healAllies

local function knockEnemies(x, z, radius, amount, yaw)
	local hits = 0
	for _, e in ipairs(Core.enemies) do
		if not e.dead and (e.x - x)^2 + (e.z - z)^2 <= radius^2 then
			pushAway(e, x, z, e.kind == "boss" and amount * 0.6 or amount, yaw)
			hits += 1
		end
	end
	return hits
end
Core.hooks.knockEnemies = knockEnemies

local function damageUnit(u, dmg)
	if u.dead then return end
	u.hp = u.hp - dmg
	damagePopup(u.x, 7, u.z, dmg, Color3.fromRGB(255, 127, 117))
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

local function damageEnemy(e, dmg, owner, crit)
	if e.dead then return end
	-- V8 결사 항전(+35%) · 전용 장비(+30%) — 보스에게만 적용
	if e.kind == "boss" then dmg = dmg * Core.bossDmgMul(owner) end
	e.hp = e.hp - dmg
	e.flash = 0.13
	e.highlight.Enabled = true
	damagePopup(e.x, e.y + (e.t.hover and 6 or 9 * e.scale), e.z, dmg,
		Color3.fromRGB(255, 230, 144), crit)
	if crit then
		burst(e.x, e.y + 4, e.z, Color3.fromRGB(255, 176, 46), 10, 8)
		pulse(Vector3.new(e.x, e.y + 0.4, e.z), 7, Color3.fromRGB(255, 196, 90), 0.24, 0.3)
	end
	if e.hp <= 0 then
		e.dead = true
		if e.kind == "caster" then
			addZone("poison", Vector3.new(e.x, e.y + 0.25, e.z), e.t.poisonRadius, e.t.poisonTime,
				e.t.poisonDps * (e.atk / e.t.atk), nil)
		end
		local gold = math.floor(e.t.gold * (1 + (Core.world.wave - 1) * 0.05) * Core.edictMul("gold"))
		local pd = owner and Core.playerData[owner]
		if pd then
			Core.addMoney(pd, gold)
			Core.addExp(pd, e.t.exp)
			pd.kills = pd.kills + 1
		end
		Core.world.kills = Core.world.kills + 1
		Core.progress.bump("kill20", 1)
		-- V10: 처치 경험치(캐릭터 Lv) + 보석 드롭 + 일일 퀘스트
		if Core.progress.v10Kill then Core.progress.v10Kill(pd, e) end
		-- V11: Lv.10 장비·보석 필드 드랍 + 필드 월드 보스 보상
		if Core.progress.v11Kill then Core.progress.v11Kill(pd, e) end
		burst(e.x, 2.4 * (e.scale or 1), e.z, COL.gold, e.kind == "boss" and 26 or 10, e.kind == "boss" and 10 or 5)
		-- 분열 귀신: 소형 2기로 갈라진다
		if e.t.splits and spawnEnemy then
			for i = 1, e.t.splits do
				local g = spawnEnemy("splitmini", e.routeIdx or 1, e, (i == 1 and -3 or 3))
				if g then g.hp = g.maxHp end
			end
			pulse(Vector3.new(e.x, e.y + 0.3, e.z), 9, Color3.fromRGB(255, 122, 224), 0.32)
		end
		-- 황금 도깨비: 대량 전리품
		if e.t.flee then
			for _, p in ipairs(Players:GetPlayers()) do
				local gpd = Core.playerData[p]
				if gpd then
					gpd.wood = gpd.wood + 18
					gpd.stone = gpd.stone + 14
					Core.notify(p, "황금 도깨비 처치! 목재 +18 · 석재 +14 · +" .. gold .. "냥", "gold")
				end
			end
			burst(e.x, 3, e.z, Color3.fromRGB(255, 224, 102), 40, 12)
			pulse(Vector3.new(e.x, 0.4, e.z), 20, Color3.fromRGB(255, 208, 90), 0.55, 0.4)
			Core.hooks.banner("황금 도깨비 처치!", "목재 +18 · 석재 +14", "jackpot")
		end
		-- 필드 구슬 12%
		if math.random() < CFG.ORB_CHANCE then
			Core.hooks.spawnOrb(e.x + (math.random() - 0.5) * 6, e.z + (math.random() - 0.5) * 6)
		end
		if e.model then
			if e.bar then e.bar:Destroy() end
			e.model:Destroy()
		end
		if e.kind == "boss" then
			if owner then Core.notify(owner, "창귀 대장 처치! +" .. gold .. "냥", "gold") end
			Core.broadcast("창귀 대장이 쓰러졌습니다!", "gold")
			-- V6: 보스 처치 장비 드롭 (전설 · 가끔 신화)
			if owner and math.random() < 0.85 then
				local pd = Core.playerData[owner]
				local rarity = math.random() < 0.25 and "mythic" or "legendary"
				local pool = Shared.gearPoolOf(rarity)
				local gpick = pool[math.random(1, math.max(1, #pool))]
				if pd and gpick then
					local res = Core.grantGear(pd, gpick.id, true)
					Core.notify(owner, (res and res.dup) and ("중복 장비 · 옥패 +" .. tostring(res.jade or 0))
						or ("장비 획득! " .. gpick.ko), "gold")
				end
			end
		end
		if e.barFill then e.barFill = nil end
	end
end

-- 번개 변종: 30% 확률로 반경 30stud 안 최대 3기를 60% 피해로 연쇄 감전
local function chainBolt(from, target, dmg, owner)
	if not target or target.dead then return 0 end
	beam("BoltArc", Vector3.new(from.x, 4.6, from.z), Vector3.new(target.x, (target.y or 0) + 4.6, target.z),
		0.5, Color3.fromRGB(159, 232, 255), 0, 0.2)
	damageEnemy(target, dmg, owner)
	local used = { target }
	for _ = 1, CFG.BOLT_TARGETS do
		local base = used[#used]
		local best, bestD = nil, CFG.BOLT_RADIUS * CFG.BOLT_RADIUS
		for _, e in ipairs(Core.enemies) do
			if not e.dead and not table.find(used, e) then
				local dx, dz = e.x - base.x, e.z - base.z
				local d = dx * dx + dz * dz
				if d < bestD then bestD = d; best = e end
			end
		end
		if not best then break end
		beam("BoltArc", Vector3.new(base.x, 4.2, base.z), Vector3.new(best.x, (best.y or 0) + 4.2, best.z),
			0.4, Color3.fromRGB(196, 246, 255), 0, 0.18)
		damageEnemy(best, dmg * CFG.BOLT_RATIO, owner)
		pulse(Vector3.new(best.x, 0.4, best.z), 6, Color3.fromRGB(159, 232, 255), 0.24)
		table.insert(used, best)
	end
	return #used
end
Core.hooks.chainBolt = chainBolt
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

-- ---------------------------------------------------------------- V6 위인 스킬 (서버)
-- 배치된 위인 유닛이 cd 마다 자동으로 쓰고, HUD [위인 스킬] 버튼으로 일제 발동한다.
local function enemyNearestTo(x, z, radius)
	local best, bestD = nil, radius * radius
	for _, e in ipairs(Core.enemies) do
		if not e.dead then
			local dx, dz = e.x - x, e.z - z
			local d = dx * dx + dz * dz
			if d < bestD then bestD = d; best = e end
		end
	end
	return best
end

function Core.castHeroSkill(u)
	local sk = u and u.skill
	if not sk then return false end
	local owner = u.owner
	local mul = Core.atkBuffMul(owner)
	local tg = (u.target and not u.target.dead) and u.target or enemyNearestTo(u.x, u.z, 70)
	Core.world.skillCasts = (Core.world.skillCasts or 0) + 1

	if sk.id == "crane" then
		local ex = Core.exOf(owner)
		local cx = tg and tg.x or (u.x + math.sin(u.yaw or 0) * 14)
		local cz = tg and tg.z or (u.z + math.cos(u.yaw or 0) * 14)
		damageEnemiesInRadius(cx, cz, 26 * (ex.craneAoe or 1), 110 * mul, owner)
		addZone("fire", Vector3.new(cx, 0.3, cz), 18, 5 * (ex.burn or 1), 22 * mul * (ex.burn or 1), owner)
		pulse(Vector3.new(cx, 0.6, cz), 26, Color3.fromRGB(255, 138, 43), 0.6, 0.5)
		burst(cx, 3, cz, Color3.fromRGB(255, 179, 71), 34, 14)
	elseif sk.id == "salsu" then
		local n = 0
		for _, e in ipairs(Core.enemies) do
			if not e.dead then
				local dx, dz = e.x - u.x, e.z - u.z
				if dx * dx + dz * dz <= 34 * 34 then
					damageEnemy(e, 85 * mul, owner)
					e.slowT = math.max(e.slowT or 0, 3)
					n = n + 1
				end
			end
		end
		pulse(Vector3.new(u.x, 0.4, u.z), 16, Color3.fromRGB(111, 228, 255), 0.7, 0.3)
		pulse(Vector3.new(u.x, 0.4, u.z), 34, Color3.fromRGB(63, 184, 255), 0.9, 0.45)
		burst(u.x, 1.6, u.z, Color3.fromRGB(159, 232, 255), 36, 14)
	elseif sk.id == "gwijoo" then
		local hits = 0
		local maxHits = 5 + (Core.exOf(owner).chain or 0)
		for _, e in ipairs(Core.enemies) do
			if not e.dead and hits < maxHits then
				local dx, dz = e.x - u.x, e.z - u.z
				if dx * dx + dz * dz <= 46 * 46 then
					beam("BoltArc", Vector3.new(u.x, 4.6, u.z), Vector3.new(e.x, (e.y or 0) + 4.6, e.z),
						0.6, Color3.fromRGB(216, 251, 255), 0, 0.22)
					damageEnemy(e, 70 * mul, owner)
					if hits == 0 then chainBolt(u, e, 55 * mul, owner) end
					hits = hits + 1
				end
			end
		end
		pulse(Vector3.new(u.x, 3.2, u.z), 12, Color3.fromRGB(168, 240, 255), 0.55, 0.35)
	elseif sk.id == "elixir" then
		local w = Core.world
		local healMul = 1 + (Core.exOf(owner).heal or 0)
		w.throneHp = math.min(w.throneMax, w.throneHp + 60 * healMul)
		healAllies(u.x, u.z, 30, math.max(20, (u.maxHp or 100) * 0.22 * healMul))
		local pd = owner and Core.playerData[owner]
		if pd then pd.haste = math.max(pd.haste or 0, 6) end
		pulse(Vector3.new(u.x, 0.5, u.z), 30, Color3.fromRGB(123, 255, 176), 0.9, 0.35)
		burst(u.x, 2, u.z, Color3.fromRGB(157, 255, 196), 28, 9)
	elseif sk.id == "hwangsan" then
		if not tg then return false end
		local yaw = math.atan2(tg.x - u.x, tg.z - u.z)
		damageEnemy(tg, 240 * mul * (1 + (Core.exOf(owner).boss or 0)), owner, true)
		crescent(Vector3.new(u.x, 3, u.z), yaw, 14, Color3.fromRGB(255, 61, 99), 0, "황산벌 결사")
		burst(tg.x, 3, tg.z, Color3.fromRGB(255, 61, 99), 26, 11)
	elseif sk.id == "hunmin" then
		-- 훈민정음 어명: 전장 2초 기절 + 아군 공속·경험치 +40%
		local ex = Core.exOf(owner)
		local stunSec = 2 + (ex.stun or 0)
		for _, e in ipairs(Core.enemies) do
			if not e.dead then
				e.stunT = math.max(e.stunT or 0, stunSec)
				damageEnemy(e, 40 * mul, owner)
			end
		end
		local pd = owner and Core.playerData[owner]
		if pd then
			pd.allySpd = math.max(pd.allySpd or 0, 8 * (ex.buffDur or 1))
			pd.expBuff = math.max(pd.expBuff or 0, 8 * (ex.buffDur or 1))
		end
		pulse(Vector3.new(u.x, 1, u.z), 54, Color3.fromRGB(255, 214, 106), 1.2, 0.5)
		burst(u.x, 4, u.z, Color3.fromRGB(255, 230, 168), 40, 14)
	elseif sk.id == "hwarang" then
		if not tg then return false end
		local yaw = math.atan2(tg.x - u.x, tg.z - u.z)
		for i = 1, 5 do
			if not tg.dead then damageEnemy(tg, 46 * mul, owner) end
			crescent(Vector3.new(u.x, 3 + i * 0.3, u.z), yaw + (i - 3) * 0.3, 12, Color3.fromRGB(159, 232, 255), 0, nil)
		end
		local pd = owner and Core.playerData[owner]
		if pd then pd.critBuff = math.max(pd.critBuff or 0, 10) end
		burst(u.x, 3, u.z, Color3.fromRGB(159, 232, 255), 26, 10)
	elseif sk.id == "tangeum" then
		local yaw = tg and math.atan2(tg.x - u.x, tg.z - u.z) or (u.yaw or 0)
		local sx, sz = math.sin(yaw), math.cos(yaw)
		for _, e in ipairs(Core.enemies) do
			if not e.dead then
				local vx, vz = e.x - u.x, e.z - u.z
				local along = vx * sx + vz * sz
				local side = math.abs(vx * sz - vz * sx)
				if along >= -3 and along <= 42 and side <= 7 then
					damageEnemy(e, 120 * mul, owner)
					e.bleedT = math.max(e.bleedT or 0, 4)
					e.bleedDps = math.max(e.bleedDps or 0, 14 * mul)
				end
			end
		end
		for i = 0, 5 do
			pulse(Vector3.new(u.x + sx * (4 + i * 6), 0.6, u.z + sz * (4 + i * 6)), 9, Color3.fromRGB(255, 184, 106), 0.4, 0.12 * i)
		end
		burst(u.x + sx * 16, 2, u.z + sz * 16, Color3.fromRGB(255, 208, 160), 24, 9)
	end
	return true
end
Core.hooks.castHeroSkill = Core.castHeroSkill

-- HUD 버튼: 접속한 플레이어의 위인 유닛 전원 스킬 일제 발동
function Core.heroBurst(player)
	local now = os.clock()
	if (Core.world.heroBurstCd or 0) > now then return 0, math.ceil(Core.world.heroBurstCd - now) end
	local n = 0
	for _, u in ipairs(Core.units) do
		if not u.dead and u.skill and (not player or u.owner == player) then
			if Core.castHeroSkill(u) then
				n = n + 1
				u.skillCd = u.skill.cd * (Core.synOf(u.owner).cd or 1)
			end
		end
	end
	if n > 0 then Core.world.heroBurstCd = now + 25 end
	return n, 0
end

function spawnEnemy(kind, routeIdx, summoner, offset)
	if #Core.enemies >= CFG.ENEMY_CAP then return nil end
	local t = Shared.ENEMIES[kind]
	local route = Shared.ROUTES[routeIdx] or Shared.ROUTES[1]
	local spawnPt = Shared.SPAWNS[routeIdx] or Shared.SPAWNS[1]
	-- V5: 스테이지/난이도 배수를 적 체력·공격력에 곱한다
	local stageId = Core.world.stage or "normal"
	local waveFactor = (1 + math.max(0, Core.world.wave - 1) * 0.16) * Shared.stageMul(stageId, "hp")
	local atkFactor = (1 + math.max(0, Core.world.wave - 1) * 0.10) * Shared.stageMul(stageId, "atk")
	local scale = t.scale or 1
	local model = buildEnemyModel(kind, scale)
	local e = {
		kind = kind,
		t = t,
		model = model,
		x = summoner and (summoner.x + (offset or 0)) or spawnPt.x,
		y = summoner and summoner.y or (t.hover or 0),
		z = summoner and (summoner.z - 3) or spawnPt.z,
		hp = t.hp * waveFactor,
		maxHp = t.hp * waveFactor,
		atk = t.atk * atkFactor,
		cd = 0,
		route = route,
		routeIdx = routeIdx,
		rp = summoner and math.min(summoner.rp, #route) or 1,
		roarT = 0,
		summonT = 0,
		atThrone = false,
		dead = false,
		yaw = 0,
		bob = math.random() * 6,
		scale = scale,
		flash = 0,
	}
	local bar, fill = makeBar(model, math.floor(52 * scale), 24, t.hover and 6.5 or 8.5 * scale + 1, t.glow)
	bar.MaxDistance = kind == "boss" and 220 or 115
	local back = fill.Parent
	back.Position, back.Size = UDim2.fromOffset(0, 17), UDim2.new(1, 0, 0, 7)
	local title = Instance.new("TextLabel")
	title.Name = "EnemyName"
	title.BackgroundTransparency = 1
	title.Size, title.Position = UDim2.new(0, 128, 0, 15), UDim2.new(0.5, -64, 0, 0)
	title.Font, title.TextSize = Enum.Font.GothamBold, kind == "boss" and 15 or 12
	title.Text, title.TextColor3, title.TextStrokeTransparency = t.name, t.glow, 0.2
	title.Parent = bar
	local flash = Instance.new("Highlight")
	flash.Name, flash.Enabled, flash.Adornee = "HitFlash", false, model
	flash.FillColor, flash.FillTransparency = Color3.fromRGB(255, 245, 222), 0.24
	flash.OutlineTransparency, flash.DepthMode = 1, Enum.HighlightDepthMode.Occluded
	flash.Parent = model
	e.highlight = flash
	e.bar = bar
	e.barFill = fill
	model:PivotTo(CFrame.new(e.x, e.y, e.z))
	table.insert(Core.enemies, e)
	burst(e.x, e.y + 2, e.z, t.glow, 8, 5)
	return e
end

-- ---------------------------------------------------------------- 역병 균열 · 황금 도깨비 (V3)
-- 총공세(rush) 때 대광장·연못 바닥에 붉은 균열이 열리고 6~10기가 솟아난다
local function spawnRift()
	local n = math.random(CFG.RIFT_MIN, CFG.RIFT_MAX)
	local cx = math.random(-170, 170)
	local cz = math.random(110, 330)
	local made = 0
	for i = 1, n do
		local a = math.random() * math.pi * 2
		local r = math.random(8, 34)
		local x, z = cx + math.cos(a) * r, cz + math.sin(a) * r
		local kind = (math.random() < 0.45) and "runner" or "zombie"
		if Core.world.wave >= 7 and math.random() < 0.2 then kind = "split" end
		local e = spawnEnemy(kind, 1)
		if e then
			e.x, e.z, e.rp = x, z, 3
			e.model:PivotTo(CFrame.new(x, e.y, z))
			burst(x, 3, z, Color3.fromRGB(141, 240, 67), 10, 6)
			made = made + 1
		end
	end
	pulse(Vector3.new(cx, 0.35, cz), 46, Color3.fromRGB(255, 59, 90), 0.62, 0.5)
	pulse(Vector3.new(cx, 0.6, cz), 28, Color3.fromRGB(255, 176, 192), 0.5)
	Core.hooks.banner("역병 균열 개방!", "대광장·연못에서 " .. made .. "기 솟아납니다", "rift")
	Core.broadcast("🩸 역병 균열! 내부에서 " .. made .. "기 출현", "red")
	return made
end
Core.hooks.spawnRift = spawnRift

local function spawnGoblin()
	local lane = math.random(1, #Shared.ROUTES)
	local e = spawnEnemy("goblin", lane)
	if not e then return nil end
	e.fleeT = CFG.GOBLIN_LIFE
	burst(e.x, 4, e.z, Color3.fromRGB(255, 224, 102), 22, 8)
	Core.hooks.banner("황금 도깨비 출현!", CFG.GOBLIN_LIFE .. "초 안에 처치하면 대량 전리품", "jackpot")
	Core.broadcast("✨ 황금 도깨비가 나타났습니다! 놓치지 마세요", "gold")
	return e
end
Core.hooks.spawnGoblin = spawnGoblin

-- 도망다니는 황금 도깨비: 가장 가까운 아군/플레이어 반대로 달아나며 13초 뒤 사라진다
local function updateGoblin(e, dt)
	e.fleeT = (e.fleeT or CFG.GOBLIN_LIFE) - dt
	local ax, az, best = 0, 0, 1e18
	for _, u in ipairs(Core.units) do
		if not u.dead then
			local d = (u.x - e.x) ^ 2 + (u.z - e.z) ^ 2
			if d < best then best = d; ax, az = u.x, u.z end
		end
	end
	for _, pl in ipairs(Players:GetPlayers()) do
		local pos = Core.charPosition(pl)
		if pos then
			local d = (pos.X - e.x) ^ 2 + (pos.Z - e.z) ^ 2
			if d < best then best = d; ax, az = pos.X, pos.Z end
		end
	end
	local dx, dz = e.x - ax, e.z - az
	local d = math.sqrt(dx * dx + dz * dz)
	if d < 0.01 then dx, dz, d = 1, 0, 1 end
	e.x = math.clamp(e.x + dx / d * e.t.spd * dt, -300, 300)
	e.z = math.clamp(e.z + dz / d * e.t.spd * dt, -300, 600)
	e.yaw = math.atan2(dx, dz)
	if e.fleeT <= 0 then
		e.dead = true
		-- 모델 정리는 updateEnemies 첫머리의 사망 처리에서 한다 (여기서 지우면 PivotTo 가 깨진다)
		Core.broadcast("황금 도깨비를 놓쳤습니다…", "warn")
	end
end

-- ---------------------------------------------------------------- 투사체: 유도 화살/포탄과 고정 착탄점을 갖는 화살비
local function fireProjectile(x, y, z, target, dmg, aoe, color, owner, kind, targetPos, delay)
	if not target and not targetPos then return false end
	kind = kind or "arrow"
	color = color or Color3.fromRGB(255, 217, 160)
	local pos = Vector3.new(x, y, z)
	local aim = targetPos or Vector3.new(target.x, (target.y or 0) + (target.t.hover and 2.5 or 3.5), target.z)
	local model = newModel("Projectile_" .. kind, nil)
	local root = model.PrimaryPart
	root.CanTouch, root.CanQuery = false, false
	local cannon = kind == "cannon" or kind == "poison"
	local shaft = P(model, cannon and "Orb" or "Shaft", cannon and 1.22 or 0.23, cannon and 1.22 or 0.23, cannon and 1.22 or 2.45,
		0, 0, 0, color, { mat = Enum.Material.Neon, collide = false, shape = cannon and Enum.PartType.Ball or nil })
	shaft.CanTouch, shaft.CanQuery = false, false
	if not cannon then
		local tip = P(model, "Arrowhead", 0.54, 0.53, 0.7, 0, 0, -1.19, Color3.fromRGB(255, 235, 181), { mat = Enum.Material.Neon, collide = false })
		tip.CanTouch, tip.CanQuery = false, false
	end
	attachTrail(shaft, color, kind == "arrow" and 0.25 or 0.58, kind == "arrow" and 0.19 or 0.32)
	model:PivotTo(CFrame.new(pos))
	if not delay or delay <= 0 then model.Parent = fxFolder end
	table.insert(Core.projectiles, { model = model, pos = pos, target = target, aim = aim, dmg = dmg, aoe = aoe or 0,
		owner = owner, kind = kind, delay = delay or 0, speed = kind == "rain" and 147 or kind == "poison" and 58 or 110,
		life = math.max(2, (aim - pos).Magnitude / 68 + 1), color = color })
	return true
end
Core.hooks.fireProjectile = fireProjectile

local function updateProjectiles(dt)
	for i = #Core.projectiles, 1, -1 do
		local pr = Core.projectiles[i]
		pr.delay -= dt
		if pr.delay <= 0 then
			if not pr.model.Parent then pr.model.Parent = fxFolder end
			pr.life -= dt
			local target = pr.target
			if target and not target.dead then
				pr.aim = Vector3.new(target.x, (target.y or 0) + (target.t.hover and 2.5 or 3.5), target.z)
			end
			local delta = pr.aim - pr.pos
			local step = pr.speed * dt
			local dist = delta.Magnitude
			if dist <= math.max(step, 0.4) or pr.life <= 0 then
				local impact = pr.aim
				if dist <= math.max(step, 0.4) then
					if pr.kind == "poison" then
						if target and not target.dead then damageUnit(target, pr.dmg) end
					else
						if target and not target.dead then damageEnemy(target, pr.dmg, pr.owner) end
						if pr.aoe > 0 then damageEnemiesInRadius(impact.X, impact.Z, pr.aoe, pr.dmg * (pr.kind == "rain" and not target and 0.32 or 0.45), pr.owner) end
						if pr.kind == "rocket" or pr.kind == "rain" or pr.kind == "cannon" then
							local ground = impact - Vector3.new(0, target and (target.t.hover and target.t.hover + 2.25 or 3.25) or 0, 0)
							local shake = pr.kind == "rocket" and 0.36 or pr.kind == "cannon" and 0.28 or nil
							pulse(ground, math.max(pr.aoe, 7), pr.color, 0.44, shake)
							if pr.kind ~= "cannon" then addZone("fire", ground, math.max(5, pr.aoe * 0.65), 3.2, pr.dmg * 0.12, pr.owner) end
						end
					end
					burst(impact.X, impact.Y, impact.Z, pr.color, pr.kind == "arrow" and 4 or 7, 6)
				end
				pr.model:Destroy()
				table.remove(Core.projectiles, i)
			else
				pr.pos += delta * (step / dist)
				local up = math.abs(delta.Y / dist) > 0.97 and Vector3.xAxis or Vector3.yAxis
				pr.model:PivotTo(CFrame.lookAt(pr.pos, pr.aim, up))
			end
		end
	end
end

local function updateZones(dt)
	if #zones == 0 then return end
	for _, zone in ipairs(table.clone(zones)) do
		if not zone.part.Parent then continue end
		zone.tick += math.min(dt, zone.life)
		zone.life -= dt
		if zone.tick >= 0.5 or zone.life <= 0 then
			local damage = zone.dps * zone.tick
			zone.tick = 0
			local x, z = zone.pos.X, zone.pos.Z
			if zone.kind == "fire" then
				damageEnemiesInRadius(x, z, zone.radius, damage, zone.owner)
			else
				for _, u in ipairs(Core.units) do
					if not u.dead and (u.x - x)^2 + (u.z - z)^2 <= zone.radius^2 then damageUnit(u, damage) end
				end
			end
		end
		if zone.life <= 0 then
			local index = table.find(zones, zone)
			if index then table.remove(zones, index) end
			zone.part:Destroy()
		end
	end
end

-- ---------------------------------------------------------------- 웨이브
local startWave
Core.startWave = function(player) return startWave(player) end
startWave = function(player)
	if Core.world.waveOn then return false, "이미 웨이브가 진행 중입니다" end
	Core.world.wave = Core.world.wave + 1
	Core.world.waveOn = true
	Core.world.retry = false
	Core.world.spawnQueue = Shared.waveQueue(Core.world.wave, Core.rng, Core.world.v10zone)
	Core.world.waveTotal = #Core.world.spawnQueue
	Core.world.riftDone = 0
	Core.world.spawnT = 0.5
	Core.world.countdown = 0
	local wave = Core.world.wave
	-- V11.1: 1웨이브 시작은 새 판 → 부적(3택 카드) 중첩을 비운다
	if wave == 1 and Core.hooks.boonReset then Core.hooks.boonReset() end
	-- V5: 임무 진행 · 장착 덱 소환
	Core.progress.reach("wave3", wave)
	if Core.hooks.spawnDeck then
		local sp = player
		if not sp then
			for _, p in ipairs(Players:GetPlayers()) do sp = p; break end
		end
		Core.hooks.spawnDeck(sp)
	end
	resetBarricades(wave >= 4)
	local warning = wave <= CFG.FRONT_WAVES and "정문 한 곳에 역병 좀비 집중"
		or (wave < 5 and "동문 · 서문 · 북문까지 4방위 동시 습격!")
		or (wave < 7 and "4방위 습격 · 갑옷 좀비와 독안개 술사")
		or "4방위 총공세 · 창귀 대장 출현!"
	Core.broadcast("웨이브 " .. wave .. " — " .. warning, "red")
	Core.hooks.banner("웨이브 " .. wave, warning, wave >= 4 and "rift" or "hook")
	-- 2웨이브부터 45% 확률로 황금 도깨비 출현
	if wave >= 2 and Core.world.goblinWave ~= wave and math.random() < CFG.GOBLIN_CHANCE then
		Core.world.goblinWave = wave
		spawnGoblin()
	end
	Core.syncAll()
	return true
end

-- 15초 훅: 입장 직후 정문 앞에서 무료 의병 + 약화 좀비로 첫 처치·냥·EXP를 만든다
local function startHook(player)
	local w = Core.world
	if w.hookDone then return false end
	w.hookDone = true
	local n = math.random(1, 3)
	for i = 1, n do
		local ux = (i - (n + 1) / 2) * 12
		local u = spawnUnit("uibyeong", ux, CFG.HOOK_Z + 28, { x = ux, z = CFG.HOOK_Z + 28 }, player)
		if u then burst(u.x, 3, u.z, Color3.fromRGB(255, 224, 160), 8, 4) end
	end
	for i = 1, CFG.HOOK_COUNT do
		local e = spawnEnemy("zombie", 1)
		if e then
			e.x = (i - (CFG.HOOK_COUNT + 1) / 2) * 14
			e.z = CFG.HOOK_Z - 10 + math.random() * 18
			e.hp = e.maxHp * CFG.HOOK_WEAK
			e.maxHp = e.hp
			e.atk = e.atk * CFG.HOOK_WEAK
			e.rp = 2
			e.hook = true
			e.model:PivotTo(CFrame.new(e.x, e.y, e.z))
			burst(e.x, 2.4, e.z, Color3.fromRGB(141, 240, 67), 8, 5)
		end
	end
	Core.hooks.banner("첫 전투!", "의병 " .. n .. "기가 정문을 지킨다 · 약화 좀비 " .. CFG.HOOK_COUNT .. "기", "hook")
	Core.broadcast("⚔️ 무료 의병 " .. n .. "기 소환 — 정문 앞 첫 전투 시작!", "gold")
	task.delay(CFG.HOOK_AUTO_WAVE, function()
		if Core.world.wave == 0 and not Core.world.waveOn then startWave(nil) end
	end)
	return true
end
Core.hooks.startHook = startHook

local function waveFailed()
	Core.world.throneHp = math.floor(Core.world.throneMax * CFG.FAIL_REPAIR_RATIO)
	Core.world.waveOn = false
	Core.world.spawnQueue = {}
	Core.world.countdown = 14
	Core.world.wave = Core.world.wave - 1
	Core.world.retry = true
	for _, e in ipairs(Core.enemies) do
		e.dead = true
		if e.model then e.model:Destroy() end
		if e.bar then e.bar:Destroy() end
	end
	Core.enemies = {}
	for _, pr in ipairs(Core.projectiles) do pr.model:Destroy() end
	table.clear(Core.projectiles)
	for _, zone in ipairs(zones) do zone.part:Destroy() end
	table.clear(zones)
	resetBarricades(false)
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
				local batch = w.spawnQueue[1]
				if #Core.enemies + #batch <= CFG.ENEMY_CAP then
					table.remove(w.spawnQueue, 1)
					for _, item in ipairs(batch) do spawnEnemy(item.kind, item.route) end
					w.spawnT = w.wave >= 5 and math.max(0.65, 1.62 - w.wave * 0.055) or 0.85 - w.wave * 0.03
				else
					w.spawnT = 0.6
				end
				-- 4웨이브부터 총공세: 절반쯤 스폰되면 내부 균열이 열린다
				if w.wave >= 4 and w.riftDone ~= w.wave and (w.waveTotal or 0) > 0
					and ((w.waveTotal - #w.spawnQueue) >= w.waveTotal * 0.45) then
					w.riftDone = w.wave
					spawnRift()
				end
			elseif #Core.enemies == 0 then
				-- 웨이브 클리어
				w.waveOn = false
				w.cleared = w.cleared + 1
				local rm, re = Shared.waveReward(w.wave)
				-- V5: 스테이지 보상 배수 · 스테이지별 최고 웨이브 기록
				local goldMul = Shared.stageMul(Core.world.stage or "normal", "gold")
				rm, re = math.floor(rm * goldMul), math.floor(re * goldMul)
				-- V8 태평성대: 웨이브 금전·옥패 +20%
				local synGold = Core.worldSyn("gold")
				local synJade = Core.worldSyn("jade")
				for _, player in ipairs(Players:GetPlayers()) do
					local pd = Core.getData(player)
					if pd then
						pd.bestStage = pd.bestStage or {}
						local sid = pd.stage or "normal"
						if (pd.bestStage[sid] or 0) < w.wave then pd.bestStage[sid] = w.wave end
						local jadeGain = math.floor((3 + math.floor(w.wave / 3)) * goldMul * synJade + 0.5)
							+ (Shared.BOON and Shared.BOON.jadeBonus(Core.boonsOf(pd)) or 0)   -- V11.1 옥새의 축복
						Core.addMoney(pd, math.floor(rm * synGold + 0.5))
						Core.addExp(pd, re)
						if Core.progress.v10Wave then Core.progress.v10Wave(pd, w.wave) end
						pd.jade = math.floor((pd.jade or 0) + jadeGain)
						Core.notify(player, "웨이브 " .. w.wave .. " 클리어! +" .. math.floor(rm * synGold + 0.5) .. "냥 · 옥패 +" .. jadeGain .. " · +" .. re .. "EXP", "gold")
						-- V8: 50웨이브 달성 시 황금 5번째 칸 자동 해금
						if Shared.checkSlot5Milestone(pd, w.wave) then
							Core.notify(player, "황금 5번째 칸 해금! 덱 5명 출전", "gold")
							Core.hooks.banner("황금 칸 해금!", "덱 5번째 칸이 열렸습니다", "jackpot")
						end
					end
				end
				-- V6: 5웨이브마다 장비 드롭 (웨이브가 높을수록 높은 등급)
				if w.wave % 5 == 0 then
					local rarity = w.wave >= 15 and (math.random() < 0.3 and "mythic" or "legendary")
						or (w.wave >= 10 and "legendary" or "epic")
					local pool = Shared.gearPoolOf(rarity)
					local gpick = pool[math.random(1, math.max(1, #pool))]
					if gpick then
						for _, player in ipairs(Players:GetPlayers()) do
							local gpd = Core.getData(player)
							if gpd then
								local res = Core.grantGear(gpd, gpick.id, true)
								Core.notify(player, (res and res.dup) and ("중복 장비 · 옥패 +" .. tostring(res.jade or 0))
									or ("장비 획득! " .. gpick.ko), "gold")
							end
						end
						Core.hooks.banner("장비 획득!", Shared.gearName(gpick.id, "ko"), "wave")
					end
				end
				w.countdown = 22
				-- V11.1 의관 파견: 어좌 회복량 +40% (접속자 중 가장 좋은 값)
				w.throneHp = math.min(w.throneMax, w.throneHp + math.floor(CFG.THRONE_REPAIR * Core.worldBoonMul("heal") + 0.5))
				-- 웨이브 클리어마다 어명 1개 (4웨이브마다는 하이리스크)
				if Core.hooks.applyEdict then Core.hooks.applyEdict(w.wave) end
				-- V11.1 웨이브 클리어 3택 부적 (4의 배수는 어명이 우선 → 06_BoonSystem 이 건너뛴다)
				if Core.hooks.boonWave then Core.hooks.boonWave(w.wave) end
				Core.syncAll()
			end
		end
	else
		if w.wave > 0 or w.retry then
			-- V5: 자동 웨이브 — 클리어 후 22초 대기를 0.4초로 줄인다
			if w.autoSkip and w.countdown > 0.4 then w.countdown = 0.4 end
			w.countdown = w.countdown - dt
			if w.countdown <= 0 then
				w.countdown = 0
				startWave(nil)
			end
		end
	end
end

-- ---------------------------------------------------------------- 어명 (V3)
-- 웨이브 클리어마다 서버 전체에 어명 1개. 4웨이브마다는 하이리스크(피의/도박의 칙령).
local function applyEdict(wave)
	local risk = (wave % 4 == 0)
	local cands = {}
	for _, ed in ipairs(Shared.EDICTS) do
		if (ed.risk == true) == risk then table.insert(cands, ed) end
	end
	if #cands == 0 then cands = Shared.EDICTS end
	local ed = cands[math.random(1, #cands)]
	local w = Core.world
	w.edicts[ed.id] = (w.edicts[ed.id] or 0) + 1
	w.edictRound = (w.edictRound or 0) + 1
	local title, desc = "어명 · " .. ed.name, ed.desc
	if ed.id == "blood" then
		w.throneMax = math.max(300, math.floor(w.throneMax * 0.8))
		w.throneHp = math.min(w.throneHp, w.throneMax)
		title = "어명 · 피의 칙령"
		desc = "어좌 최대 HP -20% · 아군 공격력 +50%"
	elseif ed.id == "gamble" then
		local win = math.random() < 0.5
		for _, p in ipairs(Players:GetPlayers()) do
			local pd = Core.playerData[p]
			if pd then
				if win then pd.money = pd.money * 2 end
				Core.notify(p, win and "🎲 도박 성공! 보유 금전 2배" or "🎲 도박 실패… 변화 없음", win and "gold" or "warn")
			end
		end
		title = "어명 · 도박의 칙령 — " .. (win and "성공!" or "실패")
		desc = win and "모두의 보유 금전 2배" or "아무 일도 일어나지 않았다"
	end
	Core.hooks.banner(title, desc, risk and "rift" or "rank")
	Core.broadcast("📜 " .. title .. " — " .. desc, risk and "red" or "gold")
	Core.syncAll()
	return ed
end
Core.hooks.applyEdict = applyEdict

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
						local r = math.random()
						if r < 0.10 then kind = "bolt"
						elseif b.lv >= 2 and r < 0.45 then kind = "changbyeong"
						else kind = "uibyeong" end
					else
						local r = math.random()
						if r < 0.20 then kind = "hwacha"
						elseif r < 0.32 then kind = "bolt"
						elseif r < 0.62 then kind = "posu"
						else kind = "gungsu" end
					end
					local nu = spawnUnit(kind, b.x + (math.random() - 0.5) * 8, b.z + 8, { x = b.x + 7, z = b.z + 8 }, b.owner)
					tryLegendary(nu)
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
			local ox, oz = u.x, u.z
			local hpd = u.owner and Core.playerData[u.owner]
			local haste = (hpd and (hpd.haste or 0) > 0) and 1.7 or 1
			-- V6 장비: 공속(쿨)·사거리·치명타
			local gearSpd = Core.gearMul(u.owner, "spd")
			local gearRng = Core.gearMul(u.owner, "rng")
			u.cd = u.cd - dt * haste * gearSpd * Core.boonMul(u.owner, "spd")   -- V11.1 진군의 북
			u.bob = u.bob + dt * 6
			-- V8 훈민정음: 아군 공속 +40% (유지 시간 동안)
			if hpd and (hpd.allySpd or 0) > 0 then u.cd = u.cd - dt * 0.4 * gearSpd end
			-- V6 위인 스킬: cd 마다 자동 발동
			if u.skill then
				u.skillCd = (u.skillCd or 0) - dt
				if u.skillCd <= 0 and (u.skill.id == "elixir" or u.skill.id == "hunmin" or #Core.enemies > 0) then
					u.skillCd = u.skill.cd * (Core.synOf(u.owner).cd or 1)
					if Core.castHeroSkill then Core.castHeroSkill(u) end
				end
			end
			local range = throneHit and 4000 or 240 * gearRng
			local tg = unitNearestEnemy(u, range)
			if tg and not throneHit and not Core.world.waveOn then
				local hdx = u.x - u.home.x
				local hdz = u.z - u.home.z
				if hdx * hdx + hdz * hdz > 300 * 300 then tg = nil end
			end

			local yaw = u.yaw
			if updatePush(u, dt) then
				-- Staggered units cannot chase or attack until they land.
			elseif tg then
				local dx = tg.x - u.x
				local dz = tg.z - u.z
				local dist = math.sqrt(dx * dx + dz * dz)
				local want = t.rng * 0.72 * gearRng
				if dist > 0.01 then yaw = math.atan2(dx, dz) end
				if dist > want then
					local sp = t.spd * ((dist > 60) and 1.9 or 1)
					u.x = u.x + dx / dist * sp * dt
					u.z = u.z + dz / dist * sp * dt
					yaw = math.atan2(dx, dz)
				elseif u.cd <= 0 then
					u.cd = t.cd / gearSpd
					u.swing = 0.3
					local mul = Core.atkBuffMul(u.owner)
					local synU = Core.synOf(u.owner)
					local exU = Core.exOf(u.owner)
					local critBuff = (hpd and (hpd.critBuff or 0) > 0) and 0.20 or 0
					local crit = math.random() < (CFG.CRIT_CHANCE + Core.gearCrit(u.owner) + (synU.crit or 0) + (exU.crit or 0) + critBuff)
					local dmg = t.atk * mul * (crit and (CFG.CRIT_MULT * (synU.critDmg or 1)) or 1)
					if t.bolt and math.random() < CFG.BOLT_CHANCE then
						-- 번개 변종: 연쇄 감전
						chainBolt(u, tg, t.atk * mul, u.owner)
					elseif t.ranged then
						local mode = u.kind == "hwacha" and "rocket" or (u.kind == "posu" and "cannon" or "arrow")
						dmg = dmg * Core.boonMul(u.owner, "ranged")   -- V11.1 화살 세례
						fireProjectile(u.x, 4.4, u.z, tg, dmg, t.aoe or (mode == "cannon" and 7 or 0),
							mode == "rocket" and Color3.fromRGB(255, 138, 42) or Color3.fromRGB(255, 217, 160), u.owner, mode)
					else
						local slashColor = Color3.fromRGB(255, 224, 160)
						crescent(Vector3.new(u.x, 3, u.z), yaw, math.clamp(dist, 3, 9), slashColor)
						damageEnemy(tg, dmg, u.owner, crit)
						burst(tg.x, tg.y + 3, tg.z, slashColor, 5, 5)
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
			local airborne = u.pushT and math.sin(math.pi * u.pushT / 0.42) * 2.4 or 0
			local bob = math.abs(math.sin(u.bob)) * 0.12 + airborne
			u.moving = (math.abs(u.x - ox) + math.abs(u.z - oz)) > 0.02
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
local function bossActions(e, dt, engaged)
	e.roarT -= dt
	e.summonT -= dt
	if e.roarWindup then
		e.roarWindup -= dt
		if e.roarWindup <= 0 then
			e.roarWindup = nil
			e.roarT = e.t.roarCd
			pulse(Vector3.new(e.x, e.y + 0.45, e.z), e.t.roarRadius, e.t.glow, 0.55, 0.78)
			for _, u in ipairs(Core.units) do
				if not u.dead and (u.x - e.x)^2 + (u.z - e.z)^2 <= e.t.roarRadius^2 then
					damageUnit(u, e.atk * 0.62)
					if not u.dead then pushAway(u, e.x, e.z, 8, e.yaw) end
				end
			end
		end
		return true
	end
	if engaged and e.summonT <= 0 then
		local summoned = 0
		for i, kind in ipairs({"zombie", "runner", "armor"}) do
			if spawnEnemy(kind, e.routeIdx, e, (i - 2) * 5) then summoned += 1 end
		end
		e.summonT = summoned > 0 and e.t.summonCd or 1.5
		if summoned > 0 then
			burst(e.x, e.y + 3, e.z, e.t.glow, 18, 7)
		end
	end
	if engaged and e.roarT <= 0 then
		e.roarWindup = 0.6
		pulse(Vector3.new(e.x, e.y + 0.27, e.z), e.t.roarRadius, Color3.fromRGB(255, 167, 108), 0.6)
		return true
	end
	return false
end

local function updateEnemies(dt)
	local w = Core.world
	local boonSlow = Core.worldBoonMul("slow")   -- V11.1 서리 결계
	for i = #Core.enemies, 1, -1 do
		local e = Core.enemies[i]
		if e.dead then
			if e.model then
				if e.bar then e.bar:Destroy() end
				e.model:Destroy()
				e.model = nil
			end
			table.remove(Core.enemies, i)
		else
			e.cd -= dt
			e.bob += dt * 5.5
			if e.slowT and e.slowT > 0 then e.slowT = math.max(0, e.slowT - dt) end
			-- V8 출혈(신립) · 기절(세종)
			if e.bleedT and e.bleedT > 0 then
				e.bleedT = math.max(0, e.bleedT - dt)
				damageEnemy(e, (e.bleedDps or 0) * dt, nil)
				if e.dead then
					if e.model then e.model:Destroy(); e.model = nil end
					table.remove(Core.enemies, i)
					break
				end
			end
			if e.stunT and e.stunT > 0 then e.stunT = math.max(0, e.stunT - dt) end
			local stunned = (e.stunT or 0) > 0
			if e.flash > 0 then
				e.flash -= dt
				if e.flash <= 0 then e.highlight.Enabled = false end
			end
			local t = e.t
			local hover = t.hover and (t.hover + math.sin(e.bob) * 0.52) or 0
			local wp = e.route[e.rp]
			local targetY = (wp and (wp[3] or 0) or Shared.THRONE.y) + hover
			local tu = enemyNearestUnit(e, t.range and (t.range + 15) or 42)
			local b = e.kind == "bull" and barricades[e.routeIdx] or nil
			local ox, oz = e.x, e.z
			if e.fleeT then
				-- 황금 도깨비: 공격도 진격도 하지 않고 도망만 친다.
				updateGoblin(e, dt)
			elseif updatePush(e, dt) then
				-- Knockback has priority over both attacks and route movement.
			elseif e.kind == "boss" and bossActions(e, dt, e.atThrone or (tu and (tu.x - e.x)^2 + (tu.z - e.z)^2 <= t.roarRadius^2)) then
				-- Hold position while roaring so the telegraph remains accurate.
			elseif b and not b.age and (b.x - e.x)^2 + (b.z - e.z)^2 <= 11^2 then
				if e.cd <= 0 then
					shoveBarricade(e, b)
					e.cd = t.cd
					e.swing = 0.3
				end
			elseif tu then
				local dx, dz = tu.x - e.x, tu.z - e.z
				local d = math.sqrt(dx * dx + dz * dz)
				local range = t.range or (e.kind == "bull" and 10.5 or e.kind == "boss" and 9 or 6.2)
				if d > 0.01 then e.yaw = math.atan2(dx, dz) end
				if stunned then
					-- 기절 중에는 움직이지도 공격하지도 않는다
				elseif d > range then
					local slowMul = ((e.slowT and e.slowT > 0) and 0.6 or 1) * boonSlow
					local step = math.min(t.spd * slowMul * dt, d - range + 0.1)
					e.x += dx / d * step
					e.z += dz / d * step
				elseif e.cd <= 0 then
					e.cd = t.cd
					e.swing = 0.3
					if t.range then
						fireProjectile(e.x, e.y + 6, e.z, tu, e.atk, 0, t.glow, nil, "poison")
					elseif e.kind == "bull" then
						pulse(Vector3.new(e.x, e.y + 0.35, e.z), 12, t.glow, 0.4, 0.38)
						for _, u in ipairs(Core.units) do
							if not u.dead and (u == tu or (not u.ranged and (u.x - e.x)^2 + (u.z - e.z)^2 <= 12^2)) then
								damageUnit(u, e.atk * (u == tu and 1 or 0.65))
								if not u.dead and not u.ranged then pushAway(u, e.x, e.z, t.shove, e.yaw) end
							end
						end
					else
						damageUnit(tu, e.atk)
						burst(tu.x, 3, tu.z, Color3.fromRGB(255, 122, 90), 4, 3)
					end
				end
			elseif not e.atThrone then
				local dx, dz = wp[1] - e.x, wp[2] - e.z
				local dist = math.sqrt(dx * dx + dz * dz)
				if dist < 4 then
					e.rp += 1
					e.atThrone = e.rp > #e.route
				else
					local slowMul = ((e.slowT and e.slowT > 0) and 0.6 or 1) * boonSlow
					local step = math.min(dt * t.spd * slowMul, dist)
					e.x += dx / dist * step
					e.z += dz / dist * step
					e.yaw = math.atan2(dx, dz)
				end
			elseif (e.x - Shared.THRONE.x)^2 + (e.z - Shared.THRONE.z)^2 > 10^2 then
				e.atThrone = false
				e.rp = #e.route
			elseif e.cd <= 0 then
				e.cd = t.cd
				e.swing = 0.3
				damageThrone(e.atk)
				burst(Shared.THRONE.x, Shared.THRONE.y + 4, Shared.THRONE.z, Color3.fromRGB(255, 90, 60), 6, 4)
				if not w.waveOn then return end -- Failure removed the enemies and their models.
			end

			e.y += (targetY - e.y) * math.min(1, dt * 6)
			e.moving = (math.abs(e.x - ox) + math.abs(e.z - oz)) > 0.02
			local bob = t.hover and 0 or math.abs(math.sin(e.bob)) * 0.13
			if e.model and not e.dead and (e.x ~= ox or e.z ~= oz or e.visualY ~= e.y + bob or e.visualYaw ~= e.yaw) then
				e.visualY, e.visualYaw = e.y + bob, e.yaw
				e.model:PivotTo(CFrame.new(e.x, e.visualY, e.z) * CFrame.Angles(0, e.yaw, 0))
			end
			if e.barFill then e.barFill.Size = UDim2.fromScale(math.clamp(e.hp / e.maxHp, 0, 1), 1) end
		end
	end
end

-- 상점 · 옥패 소환은 08_Monetization 이 PalaceShared.DEV_PRODUCTS / GAMEPASSES 로 담당한다.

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
	elseif action == "Menu" then
		local nearPad = Core.nearestEmptyPad(player)
		Core.getRemote(Shared.REMOTES.SYNC):FireClient(player, {
			kind = "menu",
			build = Core.buildMenu(player),
			nearPad = nearPad and nearPad.id or 0,
			nearPadZone = nearPad and Shared.ZONE_NAME[nearPad.zone] or "",
		})
	end
end)

-- ---------------------------------------------------------------- 접속 처리
local function onPlayerAdded(player)
	local pd = Core.getData(player)
	local post = Core.postFor(player)
	Core.notify(player, "노비 " .. player.Name .. " 님, 궁궐을 지키세요! 금전 150냥·목재 16·석재 10·옥패 50으로 시작합니다", "gold")
	if post then
		Core.notify(player, "🤝 협동 자리: " .. post.name .. " 영지 — 4인이 정문 좌/우·동문·서문을 나눠 지킵니다", "info")
	end
	task.delay(1.5, function()
		Core.syncPlayer(player)
		if Core.hooks.refreshLook then Core.hooks.refreshLook(player) end
	end)
	Core.syncPlayer(player)
	-- 15초 훅: 첫 접속(또는 첫 입장) 때 정문 앞 첫 전투를 열어 준다
	if Core.hooks.startHook then
		task.delay(0.8, function()
			if player.Parent then Core.hooks.startHook(player) end
		end)
	end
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
	-- V5: 전투 2배속 — 게임 진행에 쓰는 시간만 배속한다 (동기화·경과 시간은 실제 시간)
	local gdt = dt * (Core.world.speed or 1)

	for _, pd in pairs(Core.playerData) do
		if pd.skillCd > 0 then pd.skillCd = math.max(0, pd.skillCd - gdt) end
		if pd.gatherCd > 0 then pd.gatherCd = math.max(0, pd.gatherCd - gdt) end
		if pd.gatherBuff > 0 then pd.gatherBuff = math.max(0, pd.gatherBuff - gdt) end
		if pd.atkBuff > 0 then pd.atkBuff = math.max(0, pd.atkBuff - gdt) end
		if pd.vip > 0 then pd.vip = math.max(0, pd.vip - gdt) end
		if (pd.haste or 0) > 0 then pd.haste = math.max(0, pd.haste - gdt) end
		if (pd.allySpd or 0) > 0 then pd.allySpd = math.max(0, pd.allySpd - gdt) end
		if (pd.expBuff or 0) > 0 then pd.expBuff = math.max(0, pd.expBuff - gdt) end
		if (pd.critBuff or 0) > 0 then pd.critBuff = math.max(0, pd.critBuff - gdt) end
	end
	-- V8 태평성대: 어좌 자동 회복
	local healRate = Core.worldSynHeal()
	if healRate > 0 and Core.world.throneHp > 0 and Core.world.throneHp < Core.world.throneMax then
		Core.world.throneHp = math.min(Core.world.throneMax, Core.world.throneHp + healRate * gdt)
	end

	updateRigs(gdt)
	updateBuildings(gdt)
	updateWave(gdt)
	updateUnits(gdt)
	updateEnemies(gdt)
	updateProjectiles(gdt)
	updateZones(gdt)
	updateBarricades(gdt)
	updateEffects(gdt)
	updateOrbs(gdt)
	reviveNodes(gdt)

	syncAcc = syncAcc + dt
	if syncAcc >= CFG.SYNC_INTERVAL then
		syncAcc = 0
		Core.syncAll()
	end
end)

print("[PalaceDefense] 02_EconomyAndDefense 시작 — 건설 터 " .. #Shared.PADS .. "곳, 자원 노드 " .. #Shared.NODES .. "곳")
