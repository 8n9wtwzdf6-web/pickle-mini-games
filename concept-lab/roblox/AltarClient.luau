--!strict
-- STAR ALTAR · AltarClient (Roblox LocalScript — StarterPlayerScripts)
-- Builds the altar from AltarLayout descriptors, renders the featured relic aura from AuraSpec,
-- and wires a mobile-first ScreenGui (각성 / 도감 / 강화 / 확률 공개). Server owns all state.
-- This file is the Roblox glue only; it is syntax-checked by tests/run_all.sh and is NOT run in Lune.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ConceptLab = ReplicatedStorage:WaitForChild("ConceptLab")
local RelicData = require(ConceptLab:WaitForChild("RelicData"))
local Rng = require(ConceptLab:WaitForChild("Rng"))
local Economy = require(ConceptLab:WaitForChild("Economy"))
local ShopCatalog = require(ConceptLab:WaitForChild("ShopCatalog"))
local AuraSpec = require(ConceptLab:WaitForChild("AuraSpec"))
local AltarLayout = require(ConceptLab:WaitForChild("AltarLayout"))

local player = Players.LocalPlayer
local actionRemote = ReplicatedStorage:WaitForChild("AltarAction") :: RemoteEvent
local stateRemote = ReplicatedStorage:WaitForChild("AltarState") :: RemoteEvent
local rollRemote = ReplicatedStorage:WaitForChild("AltarRoll") :: RemoteEvent

local function color3(hex: string): Color3
	local c = RelicData.hexToRgb(hex)
	return Color3.new(c.r, c.g, c.b)
end
local function color3rgb(c: { r: number, g: number, b: number }): Color3
	return Color3.new(c.r, c.g, c.b)
end

-- ---------------------------------------------------------------- altar construction
local world = Instance.new("Folder")
world.Name = "StarAltarWorld"
world.Parent = workspace

local function buildPart(desc: any, parent: Instance): BasePart
	local size = desc.size or { x = 1, y = 1, z = 1 }
	local part = Instance.new("Part")
	part.Name = desc.name
	part.Anchored = true
	part.CanCollide = desc.canCollide == true
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = desc.category ~= "backdrop"
	part.Color = color3(desc.color)
	part.Transparency = desc.transparency or 0
	part.Material = if desc.material == "Glass" then Enum.Material.Glass
		elseif desc.material == "Neon" then Enum.Material.Neon
		elseif desc.material == "Marble" then Enum.Material.Marble
		else Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth

	if desc.shape == "Ball" then
		part.Shape = Enum.PartType.Ball
		part.Size = Vector3.new(size.x, size.x, size.x)
	elseif desc.shape == "Cylinder" then
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(desc.height or size.y, size.x, size.z)
		part.CFrame = CFrame.new(desc.pos.x, desc.pos.y, desc.pos.z) * CFrame.Angles(0, 0, math.rad(90))
	elseif desc.shape == "Torus" then
		part.Size = Vector3.new(desc.tube * 2, desc.radius * 2, desc.radius * 2)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Torus
		mesh.Scale = Vector3.new(1.6, 1, 1)
		mesh.Parent = part
		local base = CFrame.new(desc.pos.x, desc.pos.y, desc.pos.z)
		if desc.axis == "z" then
			part.CFrame = base * CFrame.Angles(math.rad(-90), 0, 0) * CFrame.Angles(0, 0, math.rad(180 - (desc.arcDeg or 360) / 2))
		else
			part.CFrame = base
		end
	else
		part.Size = Vector3.new(size.x, size.y, size.z)
		part.CFrame = CFrame.new(desc.pos.x, desc.pos.y, desc.pos.z) * CFrame.Angles(0, math.rad(desc.rotY or 0), 0)
	end

	if desc.lightRange then
		local light = Instance.new("PointLight")
		light.Range = desc.lightRange
		light.Brightness = desc.lightBrightness or 2
		light.Color = color3(desc.color)
		light.Parent = part
	end
	part.Parent = parent
	return part
end

local layout = AltarLayout.build()
local altarFolder = Instance.new("Folder")
altarFolder.Name = "Altar"
altarFolder.Parent = world
for _, desc in ipairs(layout.parts) do
	buildPart(desc, altarFolder)
end

-- ---------------------------------------------------------------- aura runner
type AuraLayer = { part: BasePart, layer: any, basePos: Vector3, phase: number }
local auraFolder = Instance.new("Folder")
auraFolder.Name = "FeaturedAura"
auraFolder.Parent = world
local auraLayers: { AuraLayer } = {}

local function clearAura()
	for _, l in ipairs(auraLayers) do l.part:Destroy() end
	table.clear(auraLayers)
end

local function renderAura(relicId: string, star: number)
	clearAura()
	local spec = AuraSpec.build(relicId, star)
	if not spec then return end
	for _, p in ipairs(AuraSpec.buildPartList(spec)) do
		if p.shape == "Emitter" then
			local host = Instance.new("Part")
			host.Name = p.name
			host.Anchored = true
			host.CanCollide = false
			host.Transparency = 1
			host.Size = Vector3.new(1, 1, 1)
			host.CFrame = CFrame.new(spec.center.x, spec.center.y, spec.center.z)
			local emitter = Instance.new("ParticleEmitter")
			emitter.Name = p.emitterKind .. "Emitter"
			emitter.Rate = p.rate or 10
			emitter.Lifetime = NumberRange.new(0.8, 1.8)
			emitter.Speed = NumberRange.new(0.6, 1.6)
			emitter.Size = NumberSequence.new(p.size or 0.2)
			emitter.Color = ColorSequence.new(color3rgb(p.color))
			emitter.LightEmission = 1
			emitter.Parent = host
			host.Parent = auraFolder
		else
			local desc = p
			if desc.shape == "Beam" then
				desc = table.clone(p)
				desc.shape = "Block"
			elseif desc.shape == "Ball" and p.transparency and p.transparency > 0.5 then
				-- glow sprites become additive-looking Neon spheres
				desc = table.clone(p)
				desc.size = { p.size[1] * 0.8, p.size[1] * 0.8, p.size[1] * 0.8 }
			end
			local base = {
				name = desc.name, color = desc.color or "#FFFFFF", shape = desc.shape,
				pos = { x = desc.position.x, y = desc.position.y, z = desc.position.z },
				size = desc.size or { desc.radius and desc.radius * 2 or 1, desc.radius and desc.radius * 2 or 1, desc.radius and desc.radius * 2 or 1 },
				tube = desc.tube, radius = desc.radius, transparency = desc.transparency, material = desc.material, rotY = 0,
			}
			if desc.shape == "Torus" then
				base.pos = { x = spec.center.x, y = spec.center.y, z = spec.center.z }
				base.radius = desc.radius
				base.tube = desc.tube
			end
			local part = buildPart(base, auraFolder)
			local layer = nil
			for _, l in ipairs(spec.layers) do
				if l.tag == desc.name then layer = l break end
			end
			table.insert(auraLayers, {
				part = part,
				layer = layer or { kind = "Glow" },
				basePos = part.Position,
				phase = math.rad((layer and layer.phaseDeg) or 0),
			})
		end
	end
end

RunService.Heartbeat:Connect(function(dt)
	local t = os.clock()
	for _, l in ipairs(auraLayers) do
		local layer = l.layer
		if layer.kind == "Ring" and layer.spinDegPerSec then
			l.part.CFrame = CFrame.new(l.part.Position) * CFrame.Angles(math.rad(layer.tiltDeg or 0), t * math.rad(layer.spinDegPerSec), 0)
		elseif layer.kind == "Crystal" then
			local bob = math.sin(t * 1.1 + l.phase) * (layer.bobAmplitude or 0.3)
			local orbit = l.phase + t * math.rad(layer.spinDegPerSec or 0)
			local r = layer.orbitRadius or 1.2
			l.part.CFrame = CFrame.new(l.basePos.X - (l.basePos.X - math.cos(orbit) * r), l.basePos.Y + bob, math.sin(orbit) * r) * CFrame.Angles(t, t * 0.7, 0)
		elseif layer.kind == "Glow" and layer.pulse then
			local k = 1 + layer.pulse * math.sin(t * 2.4)
			l.part.Size = Vector3.new(l.part.Size.X * 0, 0, 0) + Vector3.new(k, k, k) * (layer.size or 1)
		end
	end
end)

-- ---------------------------------------------------------------- UI
local gui = Instance.new("ScreenGui")
gui.Name = "StarAltarUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local function makeLabel(parent: Instance, name: string, text: string, size: UDim2, pos: UDim2, textSize: number?): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.Text = text
	l.Size = size
	l.Position = pos
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBold
	l.TextSize = textSize or 16
	l.TextColor3 = Color3.fromRGB(255, 240, 210)
	l.TextStrokeTransparency = 0.6
	l.Parent = parent
	return l
end

local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.Size = UDim2.new(1, 0, 0, 86)
topBar.BackgroundTransparency = 1
topBar.Parent = gui
makeLabel(topBar, "Title", "별빛 제단 · STAR ALTAR", UDim2.new(1, 0, 0, 24), UDim2.new(0, 14, 0, 10), 16)
local dustLabel = makeLabel(topBar, "Dust", "★ 0", UDim2.new(0, 160, 0, 22), UDim2.new(0, 14, 0, 38), 15)
local luckLabel = makeLabel(topBar, "Luck", "✧ ×1.00", UDim2.new(0, 110, 0, 22), UDim2.new(0, 180, 0, 38), 15)
local tideLabel = makeLabel(topBar, "Tide", "다음 천상", UDim2.new(0, 170, 0, 22), UDim2.new(0, 292, 0, 38), 14)

local oddsButton = Instance.new("TextButton")
oddsButton.Name = "OddsButton"
oddsButton.Size = UDim2.new(0, 92, 0, 30)
oddsButton.Position = UDim2.new(1, -104, 0, 8)
oddsButton.Text = "확률 공개"
oddsButton.Font = Enum.Font.GothamBold
oddsButton.TextSize = 13
oddsButton.TextColor3 = Color3.fromRGB(255, 233, 184)
oddsButton.BackgroundColor3 = Color3.fromRGB(18, 24, 52)
oddsButton.BackgroundTransparency = 0.25
oddsButton.Parent = topBar

local rollButton = Instance.new("TextButton")
rollButton.Name = "RollButton"
rollButton.Size = UDim2.new(0, 116, 0, 116)
rollButton.AnchorPoint = Vector2.new(0.5, 1)
rollButton.Position = UDim2.new(0.5, 0, 1, -96)
rollButton.Text = "각성"
rollButton.Font = Enum.Font.GothamBlack
rollButton.TextSize = 28
rollButton.TextColor3 = Color3.fromRGB(58, 34, 0)
rollButton.BackgroundColor3 = Color3.fromRGB(246, 178, 60)
rollButton.Parent = gui
Instance.new("UICorner", rollButton).CornerRadius = UDim.new(1, 0)

local multiButton = Instance.new("TextButton")
multiButton.Name = "MultiButton"
multiButton.Size = UDim2.new(0, 62, 0, 62)
multiButton.AnchorPoint = Vector2.new(0.5, 1)
multiButton.Position = UDim2.new(0.5, 126, 1, -122)
multiButton.Text = "×10"
multiButton.Font = Enum.Font.GothamBold
multiButton.TextSize = 16
multiButton.TextColor3 = Color3.fromRGB(255, 233, 184)
multiButton.BackgroundColor3 = Color3.fromRGB(18, 24, 52)
multiButton.BackgroundTransparency = 0.25
multiButton.Parent = gui
Instance.new("UICorner", multiButton).CornerRadius = UDim.new(0, 20)

local revealLabel = makeLabel(gui, "Reveal", "", UDim2.new(1, 0, 0, 80), UDim2.new(0, 0, 0, 130), 34)
revealLabel.TextTransparency = 1

local oddsFrame = Instance.new("ScrollingFrame")
oddsFrame.Name = "OddsFrame"
oddsFrame.Size = UDim2.new(1, -24, 0, 420)
oddsFrame.Position = UDim2.new(0, 12, 0.5, -210)
oddsFrame.BackgroundColor3 = Color3.fromRGB(255, 248, 236)
oddsFrame.Visible = false
oddsFrame.BorderSizePixel = 0
oddsFrame.ScrollBarThickness = 6
oddsFrame.Parent = gui
Instance.new("UICorner", oddsFrame).CornerRadius = UDim.new(0, 20)

local oddsLayout = Instance.new("UIListLayout")
oddsLayout.Parent = oddsFrame
oddsLayout.Padding = UDim.new(0, 4)

local cachedState: any = nil
local cachedPolicy = { ArePaidRandomItemsRestricted = true, IsPaidItemTradingAllowed = false }

local function refreshOdds()
	if not cachedState then return end
	for _, child in ipairs(oddsFrame:GetChildren()) do
		if child:IsA("TextLabel") then child:Destroy() end
	end
	local nowMs = math.floor(workspace:GetServerTimeNow() * 1000)
	local ti = Rng.tideAt((nowMs - cachedState.born) / 1000, nowMs, cachedState.boostUntil)
	local luck = Economy.luckMult(cachedState.up.luck, cachedState.passes.lucky == true)
	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, -16, 0, 34)
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.GothamBold
	header.TextSize = 14
	header.TextColor3 = Color3.fromRGB(60, 44, 16)
	header.Text = string.format("행운 ×%.2f · 천상의 시간 ×%.1f%s · 희귀 이상 ×%.2f", luck, ti.mult, if ti.tide then " (적용 중)" else "", luck * ti.mult)
	header.Parent = oddsFrame
	for _, o in ipairs(Rng.odds(luck, ti.mult)) do
		local row = Instance.new("TextLabel")
		row.Size = UDim2.new(1, -16, 0, 24)
		row.BackgroundTransparency = 1
		row.Font = Enum.Font.GothamMedium
		row.TextSize = 12
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = Color3.fromRGB(50, 38, 16)
		row.Text = string.format("%s  [%s]  %s  (%s)", o.relic.name, RelicData.TIERS[o.relic.tier].name, Economy.pctText(o.p), Economy.oneInText(o.oneIn))
		row.Parent = oddsFrame
	end
	oddsFrame.CanvasSize = UDim2.new(0, 0, 0, #RelicData.RELICS * 28 + 60)
end

oddsButton.MouseButton1Click:Connect(function()
	oddsFrame.Visible = not oddsFrame.Visible
	refreshOdds()
end)

local function showReveal(outcome: any)
	local r = RelicData.BY_ID[outcome.relicId]
	if not r then return end
	local tier = RelicData.TIERS[r.tier]
	revealLabel.Text = string.format("[%s] %s%s", tier.name, r.name, if outcome.isNew then "  NEW!" else "")
	revealLabel.TextColor3 = color3(tier.color2)
	revealLabel.TextTransparency = 0
	TweenService:Create(revealLabel, TweenInfo.new(1.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { TextTransparency = 1 }):Play()
	renderAura(r.id, outcome.newStar or 1)
end

local function applyServerState(msg: any)
	cachedState = msg.state
	if msg.policy then cachedPolicy = msg.policy end
	local sum = msg.summary
	if sum then
		dustLabel.Text = string.format("★ %d", math.floor(sum.dust))
		luckLabel.Text = string.format("✧ ×%.2f", sum.luckMult)
		local tideTag = if sum.tide then string.format("천상의 시간 ×1.5 · %ds", math.ceil(sum.tideLeftSec)) else string.format("다음 천상 %ds", math.ceil(sum.tideLeftSec))
		tideLabel.Text = tideTag
	end
	if oddsFrame.Visible then refreshOdds() end
end

stateRemote.OnClientEvent:Connect(applyServerState)

rollRemote.OnClientEvent:Connect(function(msg: any)
	if msg.best then showReveal(msg.best) end
	if msg.craft and msg.craft.ok then
		showReveal({ relicId = msg.craft.relicId, isNew = msg.craft.result.isNew, newStar = msg.craft.result.newStar })
	end
	if msg.error then revealLabel.Text = "" end
end)

rollButton.MouseButton1Click:Connect(function()
	actionRemote:FireServer("roll", {})
end)
multiButton.MouseButton1Click:Connect(function()
	actionRemote:FireServer("multi", {})
end)

-- first aura: best equipped relic once the first state arrives
local firstState = true
stateRemote.OnClientEvent:Connect(function(msg: any)
	if firstState and msg and msg.state then
		firstState = false
		local best, bestTier = nil, -1
		for _, id in ipairs(msg.state.equipped) do
			local r = RelicData.BY_ID[id]
			if r and r.tier > bestTier then best, bestTier = id, r.tier end
		end
		local entry = best and msg.state.relics[best]
		renderAura(best or "dawn-shard", if entry then Economy.starOf(entry.dups or 0) else 1)
	end
end)

-- probability-adjustment purchases must be checked against PolicyService on the server first
local function purchaseProduct(itemId: string)
	actionRemote:FireServer("purchase_check", { itemId = itemId })
end
local _ = purchaseProduct
local _ = cachedPolicy
local _ = ShopCatalog.policyChecklist()
local _ = AuraSpec.CENTER
