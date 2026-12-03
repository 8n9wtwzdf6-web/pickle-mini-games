--[[ =========================================================================
  V12 — 리얼 PBR · 황혼 궁궐 조명 (클라이언트)
  · Lighting.Technology = Future (Studio 편집 모드에서만 쓰기 가능 → pcall)
  · 황혼 Atmosphere(연기·안개) · Bloom · ColorCorrection · SunRays · DOF
  · 횃불 PointLight: CollectionService 태그(PalaceTorch) 또는 이름(Torch/Lantern/화로)
    로 찾아 붙이고, 두 주기 사인으로 밝기를 흔든다 (그림자 없음 = 성능)
  · SurfaceAppearance: Shared.PBR.SURFACE 의 파트 이름 → 텍스처 ID 매핑을 읽어 적용
    (블렌더 .glb 를 올리고 ID 만 채우면 바로 PBR 로 바뀐다)
  · 기존 V10Bloom / V10Color 가 있으면 그것을 그대로 쓰고 값만 맞춘다
  ========================================================================= ]]
local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = require(ReplicatedStorage:WaitForChild("PalaceShared"))
local PBR = Shared.PBR
if not PBR then
	warn("[V12] PalaceShared.PBR missing — skip PBR lighting")
	return
end

-- ------------------------------------------------------------ 기술: Future
-- Technology 는 런타임에 못 바꾸는 경우가 있어 실패해도 조명 나머지는 계속 적용한다.
pcall(function()
	Lighting.Technology = Enum.Technology.Future
end)

local function c3(rgb, fallback)
	if typeof and typeof(rgb) == "Color3" then return rgb end
	if type(rgb) == "table" then
		return Color3.fromRGB(rgb[1] or 0, rgb[2] or 0, rgb[3] or 0)
	end
	return fallback or Color3.fromRGB(255, 255, 255)
end

local function ensure(className, name)
	local found = Lighting:FindFirstChild(name)
	if found and found.ClassName == className then return found end
	if found then found:Destroy() end
	local inst = Instance.new(className)
	inst.Name = name
	inst.Parent = Lighting
	return inst
end

-- ------------------------------------------------------------ 후처리 이펙트
local atmosphere = ensure("Atmosphere", "V12Atmosphere")
atmosphere.Density = PBR.ATMOSPHERE.density
atmosphere.Offset = PBR.ATMOSPHERE.offset
atmosphere.Color = c3(PBR.ATMOSPHERE.color)
atmosphere.Decay = c3(PBR.ATMOSPHERE.decay)
atmosphere.Glare = PBR.ATMOSPHERE.glare
atmosphere.Haze = PBR.ATMOSPHERE.haze

local bloom = Lighting:FindFirstChild("V10Bloom") or ensure("BloomEffect", "V12Bloom")
bloom.Intensity = PBR.BLOOM.intensity
bloom.Size = PBR.BLOOM.size
bloom.Threshold = PBR.BLOOM.threshold

local color = Lighting:FindFirstChild("V10Color") or ensure("ColorCorrectionEffect", "V12Color")
color.Brightness = PBR.COLOR.brightness
color.Contrast = PBR.COLOR.contrast
color.Saturation = PBR.COLOR.saturation
color.TintColor = c3(PBR.COLOR.tint)

local rays = ensure("SunRaysEffect", "V12SunRays")
rays.Intensity = PBR.SUNRAYS.intensity
rays.Spread = PBR.SUNRAYS.spread

local dof = ensure("DepthOfFieldEffect", "V12Dof")
dof.FocusDistance = PBR.DOF.focusDistance
dof.InFocusRadius = PBR.DOF.inFocusRadius
dof.FarIntensity = PBR.DOF.farIntensity
dof.NearIntensity = PBR.DOF.nearIntensity

-- ------------------------------------------------------------ 조명 프리셋
local current = PBR.DEFAULT_PRESET

local function applyPreset(id)
	local p = PBR.preset(id)
	current = p.name or id
	Lighting.ClockTime = p.clockTime
	Lighting.Brightness = p.brightness
	Lighting.ExposureCompensation = p.exposure or 0
	Lighting.EnvironmentDiffuseScale = p.environmentDiffuse or 0.5
	Lighting.Ambient = c3(p.ambient)
	Lighting.OutdoorAmbient = c3(p.outdoor)
	Lighting.GlobalShadows = true
	if Lighting:FindFirstChild("ShadowSoftness") then end
	pcall(function() Lighting.ShadowSoftness = p.shadowSoftness or 0.3 end)
	-- 시간대에 따라 연무 농도를 조금 바꾼다
	if current == "day" then
		atmosphere.Density = PBR.ATMOSPHERE.density * 0.45
		rays.Intensity = 0.14
	elseif current == "night" then
		atmosphere.Density = PBR.ATMOSPHERE.density * 1.15
		atmosphere.Color = Color3.fromRGB(60, 72, 96)
		rays.Intensity = 0.04
	else
		atmosphere.Density = PBR.ATMOSPHERE.density
		atmosphere.Color = c3(PBR.ATMOSPHERE.color)
		rays.Intensity = PBR.SUNRAYS.intensity
	end
	return current
end

applyPreset(current)

-- ------------------------------------------------------------ 횃불 PointLight
local torches = {}      -- { light = PointLight, base = number, phase = number }
local seen = {}

local function addTorch(part)
	if not part or not part:IsA("BasePart") then return end
	if seen[part] then return end
	seen[part] = true
	local light = Instance.new("PointLight")
	light.Name = "V12Torch"
	light.Color = c3(PBR.TORCH.color)
	light.Brightness = PBR.TORCH.brightness
	light.Range = PBR.TORCH.range
	light.Shadows = PBR.TORCH.shadows and true or false
	light.Parent = part
	table.insert(torches, {
		light = light,
		base = PBR.TORCH.brightness,
		phase = (#torches + 1) * 1.73,
	})
	-- 불꽃 바로 위 작은 할로 (따뜻한 코어)
	local core = Instance.new("PointLight")
	core.Name = "V12TorchCore"
	core.Color = c3(PBR.TORCH.secondary.color)
	core.Brightness = PBR.TORCH.secondary.brightness
	core.Range = PBR.TORCH.secondary.range
	core.Shadows = false
	core.Parent = part
end

local function scanTorches(root)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") and PBR.isTorch(d.Name) then addTorch(d) end
	end
end

for _, tagged in ipairs(CollectionService:GetTagged(PBR.TAG)) do
	addTorch(tagged)
end
CollectionService:GetInstanceAddedSignal(PBR.TAG):Connect(function(inst)
	addTorch(inst)
	if inst:IsA("Model") then scanTorches(inst) end
end)

scanTorches(workspace)

-- 새로 지어진 건물·초롱도 따라간다 (2초에 한 번, 새 파트만)
task.spawn(function()
	while true do
		task.wait(2)
		local count = 0
		for _, d in ipairs(workspace:GetDescendants()) do
			if d:IsA("BasePart") and not seen[d] and PBR.isTorch(d.Name) then
				addTorch(d)
				count = count + 1
				if count >= 24 then break end
			end
		end
	end
end)

-- 흔들림: 두 주기 사인 (빠른 불꽃 + 느린 숨)
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for _, item in ipairs(torches) do
		local f = 1 + math.sin(t * 7.3 + item.phase) * PBR.TORCH.flicker
			+ math.sin(t * 17.7 + item.phase * 3.1) * (PBR.TORCH.flicker * 0.5)
		item.light.Brightness = item.base * f
	end
end)

-- ------------------------------------------------------------ SurfaceAppearance
local function applySurface(mesh, spec)
	if not mesh or not mesh:IsA("MeshPart") or type(spec) ~= "table" then return false end
	local sa = mesh:FindFirstChildOfClass("SurfaceAppearance")
	if not sa then
		sa = Instance.new("SurfaceAppearance")
		sa.Name = "V12Surface"
		sa.Parent = mesh
	end
	if spec.colorMap then sa.ColorMap = spec.colorMap end
	if spec.normalMap then sa.NormalMap = spec.normalMap end
	if spec.roughnessMap then sa.RoughnessMap = spec.roughnessMap end
	if spec.metalnessMap then sa.MetalnessMap = spec.metalnessMap end
	if spec.alphaMode then sa.AlphaMode = spec.alphaMode end
	return true
end

local function scanSurfaces()
	local n = 0
	for name, spec in pairs(PBR.SURFACE or {}) do
		for _, d in ipairs(workspace:GetDescendants()) do
			if d:IsA("MeshPart") and d.Name == name then
				if applySurface(d, spec) then n = n + 1 end
			end
		end
	end
	return n
end

task.defer(function()
	local n = scanSurfaces()
	if n > 0 then print(("[V12] PBR SurfaceAppearance applied → %d mesh(es)"):format(n)) end
end)

-- Studio·테스트에서 상태를 읽을 수 있게 남긴다
_G.PALACE_PBR = {
	preset = function() return current end,
	torches = function() return #torches end,
	setPreset = applyPreset,
	surfaces = scanSurfaces,
	version = Shared.V12_VERSION,
}

print(("[V12] PBR lighting ready · %s · torches %d · atmosphere %.2f")
	:format(current, #torches, atmosphere.Density))
