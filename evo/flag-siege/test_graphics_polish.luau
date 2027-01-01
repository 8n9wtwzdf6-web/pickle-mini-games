-- EVO code-level graphics polish checks (run: lune run test_graphics_polish).
-- Covers the 2026-01-01 graphics upgrade: Lighting sky stack (Atmosphere / Clouds / Sky / SunRaysEffect
-- + environment scales) and phase tinting for sky1..sky4, the ArenaPolish floor overlay in the
-- serialized place, waterfall mist emitters + SolarisFoam rings, UniteVfx pillar halo/motes/hero light,
-- the client-only CombatVfx foot/flash pool, Blender palette tuning + Reflectance, and a scan for
-- fake rbxassetid:// strings. Everything here is a local Lune check (mock or Lune Roblox instances),
-- NOT a Roblox Studio render or device test.
local R = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")
local LP = require("./src/LightingPhase")
local PolishFactory = require("./src/ArenaPolish")
local UniteVfxFactory = require("./src/UniteVfx")
local CombatVfxFactory = require("./src/CombatVfx")
local BlenderAssets = require("./src/BlenderAssets")

local Polish = PolishFactory(R)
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

local place = R.deserializePlace(fs.readFile("EVO_Alpha_0.5_FlagSiege.rbxl"))
local ws = place:GetService("Workspace")
local light = place:GetService("Lighting")
local rs = place:GetService("ReplicatedStorage")
local function childrenOf(parent, class)
	local out = {}
	for _, o in ipairs(parent:GetChildren()) do
		if o:IsA(class) then out[#out + 1] = o end
	end
	return out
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

--============================================================ 1) Lighting sky stack in the place
local s1 = LP.presets.sky1
do
	local ok, err = pcall(function()
		local atms, cloudsList, skies, raysList = childrenOf(light, "Atmosphere"), childrenOf(light, "Clouds"), childrenOf(light, "Sky"), childrenOf(light, "SunRaysEffect")
		local blooms, grades = childrenOf(light, "BloomEffect"), childrenOf(light, "ColorCorrectionEffect")
		check(
			#atms == 1 and atms[1].Name == "SolarisAtmosphere"
				and #cloudsList == 1 and cloudsList[1].Name == "SolarisClouds"
				and #skies == 1 and skies[1].Name == "SolarisSky"
				and #raysList == 1 and raysList[1].Name == "SolarRays"
				and #blooms == 1 and blooms[1].Name == "SolarHalo"
				and #grades == 1 and grades[1].Name == "SolarisGrade",
			"place: exactly one Atmosphere SolarisAtmosphere, Clouds SolarisClouds, Sky SolarisSky, SunRaysEffect SolarRays (+ one SolarHalo Bloom and SolarisGrade kept)"
		)
		local atm = atms[1] or {}
		check(
			near(atm.Density, s1.atmosphere.density) and near(atm.Offset, s1.atmosphere.offset) and near(atm.Haze, s1.atmosphere.haze) and near(atm.Glare, s1.atmosphere.glare)
				and nearRGB(atm.Color, s1.atmosphere.color[1], s1.atmosphere.color[2], s1.atmosphere.color[3])
				and nearRGB(atm.Decay, s1.atmosphere.decay[1], s1.atmosphere.decay[2], s1.atmosphere.decay[3]),
			"place: Atmosphere matches sky1 preset (density 0.22 · offset 0.08 · haze 1.05 · glare 0.12 · crisp blue-white tint)"
		)
		local cl = cloudsList[1] or {}
		check(
			near(cl.Cover, s1.clouds.cover) and near(cl.Density, s1.clouds.density) and nearRGB(cl.Color, s1.clouds.color[1], s1.clouds.color[2], s1.clouds.color[3]) and cl.Enabled == true,
			"place: Clouds match sky1 preset (Cover 0.60 · Density 0.36 · white · Enabled)"
		)
		local rays = raysList[1] or {}
		check(
			near(rays.Intensity, s1.sunRays.intensity) and near(rays.Spread, s1.sunRays.spread) and rays.Enabled == true,
			"place: SunRaysEffect SolarRays matches sky1 preset (Intensity 0.06 · Spread 0.86 · Enabled)"
		)
		local sky = skies[1] or {}
		local faces = { sky.SkyboxBk, sky.SkyboxDn, sky.SkyboxFt, sky.SkyboxLf, sky.SkyboxRt, sky.SkyboxUp }
		local goodFaces = true
		for _, f in ipairs(faces) do
			if type(f) ~= "string" or f:sub(1, 30) ~= "rbxasset://textures/sky/sky512" then goodFaces = false end
		end
		check(
			goodFaces and sky.CelestialBodiesShown == true and sky.StarCount == 3000 and near(sky.SunAngularSize, 14) and near(sky.MoonAngularSize, 9),
			"place: Sky SolarisSky keeps Roblox's built-in rbxasset://textures/sky skybox on all 6 faces (no uploaded ID), shows celestial bodies and a 14 deg sun"
		)
		check(
			near(light.EnvironmentDiffuseScale, s1.envDiffuse) and near(light.EnvironmentSpecularScale, s1.envSpecular) and light.GlobalShadows == true and tostring(light.Technology):find("Future") ~= nil,
			"place: Lighting.EnvironmentDiffuseScale 0.55 / EnvironmentSpecularScale 0.55, GlobalShadows=true and Technology=Future"
		)
	end)
	if not ok then check(false, "place lighting sky stack block errored: " .. tostring(err)) end
end

--============================================================ 2) LightingPhase phase tinting
local function fakeLight(withChildren)
	local store, kids = {}, {}
	store.EnvironmentDiffuseScale = 0.55
	store.EnvironmentSpecularScale = 0.55
	local obj = setmetatable({}, {
		__index = function(_, k) return store[k] end,
		__newindex = function(_, k, v) store[k] = v end,
	})
	if withChildren then
		for _, n in ipairs({ "SolarisAtmosphere", "SolarisClouds", "SolarRays" }) do kids[n] = { Name = n } end
		obj.FindFirstChild = function(_, name) return kids[name] end
	end
	return obj, store, kids
end
do
	local ok, err = pcall(function()
		local rangesOk = true
		local colors = {}
		for _, name in ipairs({ "sky1", "sky2", "sky3", "sky4" }) do
			local p = LP.presets[name]
			local a, c, r = p and p.atmosphere, p and p.clouds, p and p.sunRays
			if not a or not c or not r then rangesOk = false else
				if not (a.density >= 0.1 and a.density <= 0.5 and a.haze >= 0.5 and a.haze <= 2 and a.glare >= 0 and a.glare <= 0.3 and a.offset >= 0 and a.offset <= 0.3) then rangesOk = false end
				if not (c.cover >= 0.3 and c.cover <= 0.7 and c.density >= 0.2 and c.density <= 0.6) then rangesOk = false end
				if not (r.intensity >= 0 and r.intensity <= 0.15 and r.spread >= 0.5 and r.spread <= 1.2) then rangesOk = false end
				if not (p.envDiffuse >= 0.3 and p.envDiffuse <= 0.7 and p.envSpecular >= 0.3 and p.envSpecular <= 0.7) then rangesOk = false end
				colors[name] = table.concat(a.color, ",")
			end
		end
		check(rangesOk, "phase presets: sky1..sky4 atmosphere/clouds/sunRays/environment values stay inside the tuned safe ranges")
		check(
			colors.sky1 ~= colors.sky2 and colors.sky1 ~= colors.sky3 and colors.sky1 ~= colors.sky4 and colors.sky2 ~= colors.sky3 and colors.sky3 ~= colors.sky4
				and LP.presets.sky2.atmosphere.haze > LP.presets.sky1.atmosphere.haze and LP.presets.sky1.sunRays.intensity > 0 and LP.presets.sky4.sunRays.intensity == 0,
			"phase presets: each phase has its own atmosphere tint (sunset haze higher than noon, night rays off)"
		)
		for _, name in ipairs({ "sky1", "sky2", "sky3", "sky4" }) do
			local pr = LP.presets[name]
			local l, store, kids = fakeLight(true)
			local applied = LP.apply(l, name, R.Color3)
			local atm, cl, rays = kids.SolarisAtmosphere, kids.SolarisClouds, kids.SolarRays
			check(
				applied == true
					and near(store.ClockTime, pr.clockTime) and near(store.Brightness, pr.brightness)
					and near(store.EnvironmentDiffuseScale, pr.envDiffuse) and near(store.EnvironmentSpecularScale, pr.envSpecular)
					and near(atm.Density, pr.atmosphere.density) and near(atm.Offset, pr.atmosphere.offset) and near(atm.Haze, pr.atmosphere.haze) and near(atm.Glare, pr.atmosphere.glare)
					and nearRGB(atm.Color, pr.atmosphere.color[1], pr.atmosphere.color[2], pr.atmosphere.color[3])
					and nearRGB(atm.Decay, pr.atmosphere.decay[1], pr.atmosphere.decay[2], pr.atmosphere.decay[3])
					and near(cl.Cover, pr.clouds.cover) and near(cl.Density, pr.clouds.density) and nearRGB(cl.Color, pr.clouds.color[1], pr.clouds.color[2], pr.clouds.color[3]) and cl.Enabled == true
					and near(rays.Intensity, pr.sunRays.intensity) and near(rays.Spread, pr.sunRays.spread) and rays.Enabled == (pr.sunRays.intensity > 0),
				"phase tint " .. name .. ": Lighting + Atmosphere + Clouds + SunRaysEffect + environment scales all follow the preset"
			)
		end
		-- legacy / mock Lighting without the new children: the 4 base fields still apply, unknown phases write nothing.
		local legacy, lstore = fakeLight(false)
		lstore.EnvironmentDiffuseScale, lstore.EnvironmentSpecularScale = nil, nil
		local okLegacy = LP.apply(legacy, "sky2", R.Color3)
		check(
			okLegacy == true and near(lstore.ClockTime, 17.0) and near(lstore.Brightness, 2.42) and lstore.EnvironmentDiffuseScale == nil and lstore.EnvironmentSpecularScale == nil
				and nearRGB(lstore.Ambient, 200, 148, 134) and nearRGB(lstore.OutdoorAmbient, 246, 184, 142),
			"phase tint legacy: Lighting without Atmosphere/Clouds/SunRaysEffect/env scales applies only the base sky fields without error"
		)
		local before = lstore.ClockTime
		local okUnknown = LP.apply(legacy, "sky9", R.Color3)
		check(okUnknown == false and lstore.ClockTime == before, "phase tint: unknown phase returns false and writes nothing")
	end)
	if not ok then check(false, "phase tint block errored: " .. tostring(err)) end
end

--============================================================ 3) ArenaPolish floor overlay in the place
do
	local ok, err = pcall(function()
		local polish = ws:FindFirstChild("ArenaPolish")
		check(polish ~= nil and polish:IsA("Folder"), "polish: Workspace.ArenaPolish folder exists (separate from SiegeStage)")
		local parts, byName, lights = {}, {}, {}
		local badFlags, badSmooth, outOfSlab, courtOut, tooTall, maxTop = 0, 0, 0, 0, 0, -math.huge
		local materials = {}
		if polish then
			for _, d in ipairs(polish:GetDescendants()) do
				if d:IsA("BasePart") then
					parts[#parts + 1] = d
					byName[d.Name] = (byName[d.Name] or 0) + 1
					materials[tostring(d.Material)] = true
					if not (d.Anchored == true and d.CanCollide == false and d.CanTouch == false and d.CanQuery == false and d.CastShadow == false) then badFlags += 1 end
					if d.TopSurface ~= R.Enum.SurfaceType.Smooth or d.BottomSurface ~= R.Enum.SurfaceType.Smooth then badSmooth += 1 end
					local x0, x1, y0, y1, z0, z1 = aabb(d)
					if x0 < -73 or x1 > 73 or z0 < -41 or z1 > 41 then outOfSlab += 1 end
					if not d.Name:find("^Sanctum") and (x0 < -69 or x1 > 69 or z0 < -37 or z1 > 37) then courtOut += 1 end
					if y1 > maxTop then maxTop = y1 end
					if y1 > Polish.MAX_TOP + 1e-3 then tooTall += 1 end
				elseif d.ClassName == "PointLight" then
					lights[#lights + 1] = d
				end
			end
		end
		check(#parts == Polish.TOTAL and Polish.TOTAL == 218, "polish: exactly 218 overlay parts in Workspace.ArenaPolish")
		local badName, totalNamed = 0, 0
		for name, want in pairs(Polish.COUNTS) do
			totalNamed += want
			if (byName[name] or 0) ~= want then badName += 1 end
		end
		check(badName == 0 and totalNamed == Polish.TOTAL, "polish: per-name counts match the plan (MedallionStone/Inner/Core 3, CaptureCyan 28, CaptureGold 24, RuneTick 12, CompassGem 4, RuneStone 8, LaneCircuit 6, LaneCrystal 6, LaneArrow 24, LaneCurb 4, SanctumHalo 32, SanctumGold 32, SanctumArc 24, SanctumPylon 4, SanctumCap 4, SanctumLight/FlagLight 3)")
		check(badFlags == 0 and badSmooth == 0, "polish: every part is Anchored=true, CanCollide/CanTouch/CanQuery/CastShadow=false and Smooth-surfaced (no gameplay collision, raycast or shadow change)")
		check(outOfSlab == 0 and courtOut == 0, "polish: every part sits on the arena slab (|x|<=73, |z|<=41) and the capture rings + lane circuits stay inside the court box |x|<=69, |z|<=37")
		check(tooTall == 0 and maxTop <= 2.8, ("polish: nothing rises above the hero camera line (highest part top %.2f <= %.1f studs)"):format(maxTop, Polish.MAX_TOP))
		check(materials[tostring(R.Enum.Material.Neon)] and materials[tostring(R.Enum.Material.Metal)] and materials[tostring(R.Enum.Material.Glass)] and materials[tostring(R.Enum.Material.Marble)] and materials[tostring(R.Enum.Material.Slate)], "polish: material contrast uses Neon + Metal + Glass + Marble + Slate accents")

		-- Geometry of the three feature groups.
		local function radial(list, cx, cz, want, tol)
			local bad = 0
			for _, p in ipairs(list) do
				local pos = p.CFrame.Position
				local r = math.sqrt((pos.X - cx) ^ 2 + (pos.Z - cz) ^ 2)
				if math.abs(r - want) > tol then bad += 1 end
			end
			return bad
		end
		local function group(name)
			local out = {}
			for _, p in ipairs(parts) do
				if p.Name == name then out[#out + 1] = p end
			end
			return out
		end
		local cyan, gold, ticks, gems, stones = group("CaptureCyan"), group("CaptureGold"), group("RuneTick"), group("CompassGem"), group("RuneStone")
		local goldHex, cyanHex = true, true
		for _, p in ipairs(cyan) do
			if not nearRGB(p.Color, 0x2C, 0xD7, 0xE8) or p.Material ~= R.Enum.Material.Neon then cyanHex = false end
		end
		for _, p in ipairs(gold) do
			if not nearRGB(p.Color, 0xE6, 0xB1, 0x3C) or p.Material ~= R.Enum.Material.Metal then goldHex = false end
		end
		check(
			radial(cyan, 0, 0, Polish.CAPTURE.cyan, 0.05) == 0 and cyanHex
				and radial(gold, 0, 0, Polish.CAPTURE.gold, 0.05) == 0 and goldHex
				and radial(ticks, 0, 0, Polish.CAPTURE.tick, 0.05) == 0 and radial(gems, 0, 0, Polish.CAPTURE.rune, 0.05) == 0 and radial(stones, 0, 0, Polish.CAPTURE.rune, 0.05) == 0,
			"polish: central capture medallion is concentric at (0,0) — cream Marble discs + cyan Neon #2CD7E8 r11.25, royal Metal gold #E6B13C r12.15, 12 rune ticks r12.95, 4 glass gems + 8 marble stones r14.45"
		)
		local lanes, arrows, curbs, crystals = group("LaneCircuit"), group("LaneArrow"), group("LaneCurb"), group("LaneCrystal")
		local laneBad, lanesByZ = 0, {}
		for _, p in ipairs(lanes) do
			local x0, x1, _, _, z0, z1 = aabb(p)
			local zc = math.floor((z0 + z1) / 2 + 0.5)
			lanesByZ[zc] = (lanesByZ[zc] or 0) + 1
			if not nearRGB(p.Color, 0x2C, 0xD7, 0xE8) or p.Material ~= R.Enum.Material.Neon then laneBad += 1 end
			if not (math.abs(math.min(math.abs(x0), math.abs(x1)) - Polish.LANE_START) < 0.2 and math.abs(math.max(math.abs(x0), math.abs(x1)) - Polish.LANE_END) < 0.2) then laneBad += 1 end
			if p.CFrame.Position.Y > 0.06 then laneBad += 1 end
		end
		check(
			laneBad == 0 and lanesByZ[-14] == 2 and lanesByZ[0] == 2 and lanesByZ[14] == 2 and #crystals == 6 and #arrows == 24 and #curbs == 4,
			"polish: 6 cyan lane circuits run from |x|=11.35 to 48.4 on the three hero lanes (z=-14,0,14) with 6 glass crystals, 24 inward chevron bars and 4 gold ribbon rails flanking the centre lane"
		)
		local halos, sgold, arcs, pylons, caps = group("SanctumHalo"), group("SanctumGold"), group("SanctumArc"), group("SanctumPylon"), group("SanctumCap")
		local haloBad, arcBad, pylonBad = 0, 0, 0
		for _, p in ipairs(halos) do
			local x = p.CFrame.Position.X
			local side = x < 0 and -61 or 61
			local r = math.sqrt((x - side) ^ 2 + p.CFrame.Position.Z ^ 2)
			if math.abs(r - Polish.SANCTUM.halo) > 0.05 then haloBad += 1 end
			if side < 0 and not nearRGB(p.Color, 0x4E, 0xE6, 0xFF) then haloBad += 1 end
			if side > 0 and not nearRGB(p.Color, 0xFF, 0x9B, 0x63) then haloBad += 1 end
		end
		for _, p in ipairs(arcs) do
			local x = p.CFrame.Position.X
			local side = x < 0 and -61 or 61
			local r = math.sqrt((x - side) ^ 2 + p.CFrame.Position.Z ^ 2)
			if math.abs(r - Polish.SANCTUM.arc) > 0.05 or not near(p.CFrame.Position.Y, Polish.SANCTUM.arcY) then arcBad += 1 end
		end
		for _, p in ipairs(pylons) do
			if p.Material ~= R.Enum.Material.Metal or not nearRGB(p.Color, 0xF0, 0xC1, 0x4B) then pylonBad += 1 end
			if not near(math.abs(p.CFrame.Position.X), 61 - Polish.SANCTUM.pylonX) then pylonBad += 1 end
		end
		local sgldBad = 0
		for _, p in ipairs(sgold) do
			local x = p.CFrame.Position.X
			local side = x < 0 and -61 or 61
			local r = math.sqrt((x - side) ^ 2 + p.CFrame.Position.Z ^ 2)
			if math.abs(r - Polish.SANCTUM.gold) > 0.05 or p.Material ~= R.Enum.Material.Metal or not nearRGB(p.Color, 0xF0, 0xC1, 0x4B) then sgldBad += 1 end
		end
		check(
			haloBad == 0 and #halos == 32 and #sgold == 32 and sgldBad == 0
				and arcBad == 0 and #arcs == 24 and #pylons == 4 and pylonBad == 0 and #caps == 4,
			"polish: base sanctums at x=±61 — team halo rings (blue #4EE6FF / amber #FF9B63 r9.9), gold Metal rings r11.0, elevated gold arc r6.6 at y1.0, 4 gold pylons + cyan caps"
		)
		local plBad, plNames = 0, {}
		for _, l in ipairs(lights) do
			plNames[l.Name] = (plNames[l.Name] or 0) + 1
			if l.Shadows ~= false or l.Range > 16 or l.Brightness > 1.2 then plBad += 1 end
		end
		check(
			#lights == 3 and plNames.SanctumGlow == 2 and plNames.FlagGlow == 1 and plBad == 0,
			"polish: 3 short-range PointLights only (2 SanctumGlow team-coloured + 1 FlagGlow gold), all Shadows=false, Range<=16, Brightness<=1.2"
		)
		check(#ws.SiegeStage:GetDescendants() == 347 and #ws.SolarisStreams:GetChildren() == 18, "polish: SiegeStage still has its 347 descendants and SolarisStreams its 18 streams")
	end)
	if not ok then check(false, "polish block errored: " .. tostring(err)) end
end

--============================================================ 4) Waterfall mist emitters + foam rings
do
	local ok, err = pcall(function()
		local rim = ws:FindFirstChild("SolarisRim")
		local emitters, emittersBad, rateSum, rimParts = {}, 0, 0, 0
		if rim then
			for _, d in ipairs(rim:GetDescendants()) do
				if d:IsA("BasePart") then rimParts += 1 end
				if d.ClassName == "ParticleEmitter" then
					emitters[#emitters + 1] = d
					rateSum += d.Rate or 0
					if d.Name ~= "MistEmitter" or d.Rate == nil or d.Rate <= 0 or d.Rate > 12 or d.Enabled ~= true then emittersBad += 1 end
					local parent = d.Parent
					if not (parent and parent.ClassName == "Part" and parent.Name == "Spray") then emittersBad += 1 end
					if d.Lifetime == nil or d.Speed == nil then emittersBad += 1 end
				end
			end
		end
		check(#emitters == 9 and emittersBad == 0 and rateSum <= 80, ("mist: 9 MistEmitter ParticleEmitters on rim Spray parts, Rate<=12 each, total %.0f/s <= 80/s mobile budget"):format(rateSum))
		check(rimParts == 96, "mist: SolarisRim BaseParts stay at 96 (114 with the 18 streams; emitters are not BaseParts, rim budget unchanged)")
		local foam = ws:FindFirstChild("SolarisFoam")
		local foamParts, foamBad, foamCourt, foamFront = {}, 0, 0, 0
		if foam then
			for _, d in ipairs(foam:GetChildren()) do
				if d:IsA("BasePart") then
					foamParts[#foamParts + 1] = d
					if not (d.Anchored == true and d.CanCollide == false and d.CanTouch == false and d.CanQuery == false and d.CastShadow == false) then foamBad += 1 end
					if d.Name ~= "FoamRing" or d.Transparency < 0.4 or d.Material ~= R.Enum.Material.SmoothPlastic then foamBad += 1 end
					local x0, x1, _, _, z0, z1 = aabb(d)
					if x1 > -69 and x0 < 69 and z1 > -37 and z0 < 37 then foamCourt += 1 end
					if z1 > 37 then foamFront += 1 end
				end
			end
		end
		check(#foamParts == 9 and foamBad == 0 and foamCourt == 0 and foamFront == 0, "foam: Workspace.SolarisFoam holds 9 translucent FoamRing discs at the waterfall bases — 0 inside court, 0 on the +Z camera side, all non-colliding/no-shadow")
		local streams = ws:FindFirstChild("SolarisStreams")
		local streamCount = 0
		if streams then
			for _, d in ipairs(streams:GetChildren()) do
				if d:IsA("BasePart") and d:GetAttribute("BaseY") ~= nil then streamCount += 1 end
			end
		end
		check(streamCount == 18, "foam: the 18 animated Stream parts in SolarisStreams are untouched")
	end)
	if not ok then check(false, "rim mist/foam block errored: " .. tostring(err)) end
end

--============================================================ 5) UniteVfx pillar halo, motes and hero light (mock instances)
local function fakeFactory()
	local all = {}
	local function create(class)
		local q = { Name = class, ClassName = class, attrs = {} }
		function q:Destroy() self.dead = true end
		function q:GetChildren()
			local out = {}
			for _, v in ipairs(all) do
				if not v.dead and v.Parent == self then out[#out + 1] = v end
			end
			return out
		end
		function q:IsA(k) return self.ClassName == k or (k == "BasePart" and self.ClassName == "Part") end
		function q:FindFirstChildOfClass(k)
			for _, v in ipairs(self:GetChildren()) do
				if v:IsA(k) then return v end
			end
		end
		function q:PivotTo(cf) self.cf = cf end
		function q:GetAttribute(k) return self.attrs[k] end
		function q:SetAttribute(k, v) self.attrs[k] = v end
		all[#all + 1] = q
		return q
	end
	return create, all
end
local function findFake(all, name, class)
	local out = {}
	for _, o in ipairs(all) do
		if not o.dead and o.Name == name and (class == nil or o.ClassName == class) then out[#out + 1] = o end
	end
	return out
end
do
	local ok, err = pcall(function()
		local create, all = fakeFactory()
		local RF = {
			Vector3 = R.Vector3, CFrame = R.CFrame, Instance = { new = create }, Enum = R.Enum, Color3 = R.Color3, Vector2 = R.Vector2,
			NumberRange = R.NumberRange, NumberSequence = R.NumberSequence, NumberSequenceKeypoint = R.NumberSequenceKeypoint, ColorSequence = R.ColorSequence,
		}
		local Vfx = UniteVfxFactory(RF)
		local fakeWs = create("Workspace")
		local h = Vfx.start(fakeWs)
		local function state(over)
			local s = { play = true, t = 1, flag = { team = 0, p = 0, ready = 0, contested = false }, open = 0, hero = { x = 4, z = -3, fx = 0, fz = 1, role = "RUBIT", alive = true } }
			for k, v in pairs(over or {}) do s[k] = v end
			return s
		end
		local parts = {}
		for _, o in ipairs(all) do
			if o.ClassName == "Part" then parts[#parts + 1] = o end
		end
		local oldParts, haloParts = 0, findFake(all, "PillarHalo", "Part")
		local badFlags, haloBad = 0, 0
		for _, p in ipairs(parts) do
			if not (p.Anchored == true and p.CanCollide == false and p.CanTouch == false and p.CanQuery == false and p.CastShadow == false) then badFlags += 1 end
		end
		for _, p in ipairs(haloParts) do
			local pos = p.CFrame.Position
			if math.abs(pos.Y - Vfx.HALO_Y) > 0.01 or math.abs(math.sqrt(pos.X * pos.X + pos.Z * pos.Z) - Vfx.HALO_RADIUS) > 0.05 then haloBad += 1 end
		end
		for _, o in ipairs(all) do
			if o.ClassName == "Part" and (o.Name:find("^FlagPillar") or o.Name:find("^Range") or o.Name:find("^AimArrow")) then oldParts += 1 end
		end
		check(oldParts == 64 and #parts == 76 and badFlags == 0, "unitevfx: original 64 pillar/range/arrow parts unchanged + 12 new PillarHalo parts = 76, all Anchored / collision-free / no shadow")
		check(#haloParts == 12 and haloBad == 0 and haloParts[1].Material == R.Enum.Material.Neon, "unitevfx: PillarHalo is a 12-segment Neon ring at radius 3.5, height 1.35 inside the FlagPillar folder")
		local motes = h.pillar.motes
		check(motes ~= nil and motes.ClassName == "ParticleEmitter" and motes.Name == "PillarMotes" and motes.Parent == h.pillar.base and motes.Rate <= Vfx.MAX_EMITTER_RATE, "unitevfx: PillarMotes ParticleEmitter is parented to the FlagPillarBase disc (hidden with the pillar) and starts within the rate budget")
		Vfx.update(h, state())
		check(motes.Rate == 8 and nearRGB(haloParts[1].Color, 0xFF, 0xB8, 0x30) and math.abs(haloParts[1].Transparency - (Vfx.HALO_TRANSPARENCY.neutral + 0.04 * math.sin(4))) < 0.02, "unitevfx: neutral state — motes rate 8/s, halo warm amber-gold #FFB830 at ~0.50 transparency")
		Vfx.update(h, state({ t = 1, flag = { team = -1, p = 2, ready = 0, contested = false } }))
		check(motes.Rate == 12 and nearRGB(haloParts[1].Color, 0x4E, 0xE6, 0xFF), "unitevfx: capturing (blue) — motes rate 12/s, halo takes the capturing team colour #4EE6FF")
		Vfx.update(h, state({ t = 1, flag = { team = -1, p = 2, ready = 0, contested = true } }))
		check(motes.Rate == 12 and nearRGB(haloParts[1].Color, 0xFF, 0xA6, 0x3D), "unitevfx: contested — motes rate 12/s, halo amber #FFA63D")
		Vfx.update(h, state({ t = 1, open = 1, flag = { team = 1, p = 0, ready = 0, contested = false } }))
		check(motes.Rate == 14 and nearRGB(haloParts[1].Color, 0xFF, 0x8A, 0x62), "unitevfx: breach (amber core open) — motes rate 14/s, halo team colour #FF8A62")
		Vfx.update(h, state({ t = 1, flag = { team = 0, p = 0, ready = 3, contested = false } }))
		check(motes.Rate == 5 and nearRGB(haloParts[1].Color, 0xE8, 0xC1, 0x5A) and haloParts[1].Transparency > 0.55, "unitevfx: flag waiting — motes dim to 5/s, halo dim gold #E8C15A")
		local rateOk = true
		for _, o in ipairs(all) do
			if o.ClassName == "ParticleEmitter" and (o.Rate or 0) > Vfx.MAX_EMITTER_RATE then rateOk = false end
		end
		check(rateOk, "unitevfx: every ParticleEmitter stays within the 16/s mobile budget")
		local glow = findFake(all, "HeroGlow", "PointLight")
		check(#glow == 1 and glow[1].Range <= 8 and glow[1].Shadows == false and glow[1].Brightness <= 0.6 and glow[1].Parent == h.ring.model.PrimaryPart, "unitevfx: HeroGlow PointLight (Range<=8, Shadows=false) sits on the range ring pivot as the single hero light")
		Vfx.update(h, state({ hero = { x = 4, z = -3, fx = 0, fz = 1, role = "RUBIT", alive = false } }))
		check(h.ring.model.Parent == nil and h.arrow.model.Parent == nil and h.pillar.folder.Parent ~= nil, "unitevfx: downed hero unparents the range ring (and its light) and arrow; the pillar halo + motes stay with the pillar")
		Vfx.update(h, state({ play = false }))
		local haloInside = true
		for _, p in ipairs(haloParts) do
			if p.Parent ~= h.pillar.folder then haloInside = false end
		end
		check(h.pillar.folder.Parent == nil and motes.Parent == h.pillar.base and haloInside, "unitevfx: leaving play unparents the whole pillar folder — halo and motes hide together with the pillar")
	end)
	if not ok then check(false, "unitevfx block errored: " .. tostring(err)) end
end

--============================================================ 6) CombatVfx foot pool + impact flashes (Lune Roblox instances)
do
	local ok, err = pcall(function()
		local Vfx = CombatVfxFactory(R)
		local dm = R.Instance.new("DataModel")
		local cws = dm:GetService("Workspace")
		local h = Vfx.start(cws)
		check(h.root.Name == "CombatVfx" and h.root.Parent == cws and #h.feet == 10 and #h.flashes == 6, "combatvfx: Workspace.CombatVfx with 10 HeroFoot slots and 6 ImpactFlash slots")
		local badFlags, hidden, dustOk = 0, 0, true
		for _, slot in ipairs(h.feet) do
			for _, p in ipairs({ slot.shadow, slot.glow }) do
				if not (p.Anchored == true and p.CanCollide == false and p.CanTouch == false and p.CanQuery == false and p.CastShadow == false) then badFlags += 1 end
				if p.Parent ~= nil then hidden += 1 end
			end
			if slot.dust == nil or slot.dust.Rate > Vfx.MAX_RATE or slot.dust.Enabled ~= false then dustOk = false end
		end
		check(badFlags == 0 and hidden == 0, "combatvfx: foot shadow/glow parts are Anchored, collision/query/shadow free and start unparented (pool hidden)")
		check(dustOk, "combatvfx: each foot slot has a DustEmitter (Rate 9/s <= 10 budget) that starts disabled")
		local flashFlags, flashHidden = 0, 0
		for _, slot in ipairs(h.flashes) do
			for _, p in ipairs({ slot.ring, slot.spark }) do
				if not (p.Anchored == true and p.CanCollide == false and p.CanTouch == false and p.CanQuery == false and p.CastShadow == false) then flashFlags += 1 end
				if p.Parent ~= nil then flashHidden += 1 end
			end
			if slot.burst == nil or slot.burst.Rate ~= 0 then flashFlags += 1 end
		end
		check(flashFlags == 0 and flashHidden == 0 and #h.flashes == Vfx.FLASH_SLOTS, "combatvfx: 6 pooled hit flashes (ring + spark + Rate 0 burst emitter), all hidden and collision-free")

		local function step(over, dt)
			local s = { play = true, t = 1, dt = dt or 0.05, epoch = 1, actors = {}, events = {}, blue = 2100, amber = 2100 }
			for k, v in pairs(over or {}) do s[k] = v end
			Vfx.update(h, s)
		end
		step({ actors = { { x = 5, z = -4, team = -1, moving = true }, { x = -10, z = 12, team = 1, moving = false } } })
		local s1, s2 = h.feet[1], h.feet[2]
		check(
			s1.shadow.Parent == h.footFolder and s1.glow.Parent == h.footFolder and near(s1.shadow.Position.X, 5) and near(s1.shadow.Position.Z, -4)
				and nearRGB(s1.glow.Color, 0x4E, 0xE6, 0xFF) and s1.dust.Enabled == true,
			"combatvfx: live moving hero gets a contact shadow + team glow #4EE6FF at its ground position with dust enabled"
		)
		check(
			s2.shadow.Parent == h.footFolder and nearRGB(s2.glow.Color, 0xFF, 0x8A, 0x62) and s2.dust.Enabled == false and h.feet[3].shadow.Parent == nil,
			"combatvfx: standing amber hero glow #FF8A62 keeps dust off; unused slots stay hidden"
		)
		step({ actors = { { x = 5, z = -4, team = -1, moving = false } } })
		check(h.feet[2].shadow.Parent == nil and h.feet[1].dust.Enabled == false, "combatvfx: a hero that stops/leaves hides dust and frees its slot")
		local function activeFlashes()
			local n = 0
			for _, slot in ipairs(h.flashes) do
				if slot.life then n += 1 end
			end
			return n
		end
		step({ actors = { { x = 5, z = -4, team = -1, moving = false } }, events = { { i = 1, k = "hero", x = 3, z = 2, n = 80, team = 1 } } })
		local f1 = h.flashes[1]
		check(activeFlashes() == 1 and f1.ring.Parent == h.flashFolder and near(f1.ring.Position.X, 3) and near(f1.ring.Position.Z, 2) and nearRGB(f1.ring.Color, 0xFF, 0x8A, 0x62), "combatvfx: a new hero-hit event flashes once at the victim position in the attacker's team colour")
		local nextBefore = h.flashNext
		step({ actors = { { x = 5, z = -4, team = -1, moving = false } }, events = { { i = 1, k = "hero", x = 3, z = 2, n = 80, team = 1 } } })
		check(h.flashNext == nextBefore and activeFlashes() == 1, "combatvfx: the same event id is not re-triggered on the next snapshot (delta only)")
		for _ = 1, 8 do
			step({ actors = { { x = 5, z = -4, team = -1, moving = false } }, events = { { i = 1, k = "hero", x = 3, z = 2, n = 80, team = 1 } } })
		end
		check(f1.life == nil and f1.ring.Parent == nil and f1.spark.Parent == nil, "combatvfx: hit flash expands, fades and hides itself after FLASH_LIFE")
		step({ actors = {}, events = { { i = 2, k = "heal", x = -6, z = 7, n = 30, team = -1 } } })
		local heal
		for _, slot in ipairs(h.flashes) do
			if slot.life and slot.kind == "heal" then heal = slot end
		end
		check(heal ~= nil and near(heal.ring.Position.X, -6) and near(heal.ring.Position.Z, 7) and nearRGB(heal.ring.Color, 0x77, 0xFF, 0xAD), "combatvfx: heal events flash soft green #77FFAD at the healer position")
		for _ = 1, 8 do
			step({ actors = {}, events = { { i = 2, k = "heal", x = -6, z = 7, n = 30, team = -1 } } })
		end
		-- core HP delta: first snapshot only sets the baseline, drops trigger a gold flash at the damaged core.
		step({ actors = {}, events = {}, blue = 1900, amber = 2100, epoch = 2 })
		check(activeFlashes() == 0, "combatvfx: the first snapshot of an epoch only records core HP (no phantom flash)")
		step({ actors = {}, events = {}, blue = 1600, amber = 2100, epoch = 2 })
		local coreFlash
		for _, slot in ipairs(h.flashes) do
			if slot.life and slot.kind == "core" then coreFlash = slot end
		end
		check(coreFlash ~= nil and near(coreFlash.ring.Position.X, -61) and near(coreFlash.ring.Position.Z, 0) and nearRGB(coreFlash.ring.Color, 0xFF, 0xD3, 0x6B) and coreFlash.ring.Transparency < 0.4, "combatvfx: a blue-core HP drop flashes gold #FFD36B at the -61 core")
		step({ actors = {}, events = {}, blue = 1600, amber = 1400, epoch = 2 })
		local amberFlash
		for _, slot in ipairs(h.flashes) do
			if slot.life and slot.kind == "core" and slot.ring.Position.X > 0 then amberFlash = slot end
		end
		check(amberFlash ~= nil and near(amberFlash.ring.Position.X, 61), "combatvfx: an amber-core HP drop flashes at the +61 core")
		-- epoch change resets the event cursor so a restarted match flashes on event id 1 again.
		step({ actors = {}, events = { { i = 1, k = "hero", x = 1, z = 1, n = 50, team = -1 } }, blue = 2100, amber = 2100, epoch = 3 })
		check(h.seen == 1 and activeFlashes() >= 1, "combatvfx: a new epoch resets the event cursor and core baseline (event id 1 flashes again)")
		-- pool stays bounded: 8 new events in one snapshot -> at most 6 active flashes.
		local burst = {}
		for i = 1, 8 do
			burst[i] = { i = 100 + i, k = "hero", x = i, z = -i, n = 10, team = -1 }
		end
		step({ actors = {}, events = burst, blue = 2100, amber = 2100, epoch = 3 })
		check(activeFlashes() <= Vfx.FLASH_SLOTS and h.flashNext >= 1 and h.flashNext <= Vfx.FLASH_SLOTS, "combatvfx: the 6-slot pool caps simultaneous flashes and wraps round-robin")
		step({ play = false, actors = {}, events = {} })
		local feetHidden, flashesHidden = 0, 0
		for _, slot in ipairs(h.feet) do
			if slot.shadow.Parent == nil and slot.glow.Parent == nil and slot.dust.Enabled == false then feetHidden += 1 end
		end
		for _, slot in ipairs(h.flashes) do
			if slot.life == nil and slot.ring.Parent == nil and slot.spark.Parent == nil then flashesHidden += 1 end
		end
		check(feetHidden == #h.feet and flashesHidden == #h.flashes, "combatvfx: leaving play hides every foot slot, flash and emitter (no idle parts in Workspace)")
		local rateOk = true
		for _, slot in ipairs(h.feet) do
			if slot.dust.Rate > Vfx.MAX_RATE then rateOk = false end
		end
		for _, slot in ipairs(h.flashes) do
			if slot.burst.Rate > Vfx.MAX_RATE then rateOk = false end
		end
		check(rateOk and Vfx.MAX_RATE <= 10, "combatvfx: all emitters respect the <=10/s mobile budget (bursts emit 6-10 particles by Emit, Rate 0)")
	end)
	if not ok then check(false, "combatvfx block errored: " .. tostring(err)) end
end

--============================================================ 6b) SiegeClient wiring (mocked client run with CombatVfx + UniteVfx)
do
	local ok, err = pcall(function()
		local clientSource = place:GetService("StarterPlayer").StarterPlayerScripts.SiegeClient.Source
		local function signal()
			local q = {}
			function q:Connect(f) table.insert(q, f) end
			function q:fire(...) for _, f in ipairs(q) do f(...) end end
			return q
		end
		local all = {}
		local function create(class)
			local q = { Name = class, ClassName = class, InputBegan = signal(), InputEnded = signal(), Abs = true, Activated = signal(), AbsolutePosition = R.Vector2.new(8, 410), AbsoluteSize = R.Vector2.new(120, 120), attrs = {} }
			function q:Destroy() self.dead = true; self.Parent = nil end
			function q:GetChildren()
				local out = {}
				for _, v in ipairs(all) do if not v.dead and v.Parent == self then out[#out + 1] = v end end
				return out
			end
			function q:IsA(k) return self.ClassName == k or (k == "BasePart" and self.ClassName == "Part") end
			function q:FindFirstChildOfClass(k) for _, v in ipairs(self:GetChildren()) do if v:IsA(k) then return v end end end
			function q:PivotTo(cf) self.cf = cf end
			function q:ScaleTo(s) self.scale = s end
			function q:GetAttribute(k) return self.attrs[k] end
			function q:SetAttribute(k, v) self.attrs[k] = v end
			all[#all + 1] = q
			return q
		end
		local input = { OnServerEvent = signal() }
		function input:FireServer() end
		local state = { OnClientEvent = signal() }
		local peer = { UserId = 0 }
		function peer:WaitForChild(n) assert(n == "PlayerGui"); return {} end
		local players = { LocalPlayer = peer, GetPlayers = function() return { peer } end }
		local wire = { Input = input, State = state, WaitForChild = function(self, k) return self[k] end }
		local rsMock = { WaitForChild = function(_, n) if n == "SiegeWire" then return wire end return n end }
		local run = { Heartbeat = signal(), RenderStepped = signal() }
		local uis = { TouchEnabled = false, KeyboardEnabled = true, InputBegan = signal(), InputEnded = signal(), InputChanged = signal(), WindowFocusReleased = signal(), LastInputTypeChanged = signal() }
		function uis:IsKeyDown() return false end
		local stage = { ShieldBlue = create("Part"), ShieldAmber = create("Part"), Beacon = { Standard = create("Part") } }
		function stage:WaitForChild(n) return self[n] end
		function stage.Beacon:WaitForChild(n) return self[n] end
		local workspaceMock = { CurrentCamera = {}, SiegeStage = stage, WaitForChild = function(self, n) return self[n] end, FindFirstChild = function(self, n) return self[n] end }
		local store, writes = {}, {}
		local lighting = setmetatable({}, {
			__index = function(_, k) return store[k] end,
			__newindex = function(_, k, v) writes[k] = (writes[k] or 0) + 1; store[k] = v end,
		})
		local services = { Players = players, ReplicatedStorage = rsMock, RunService = run, UserInputService = uis, TweenService = { Create = function() return { Play = function() end } end }, Debris = { AddItem = function() end }, Lighting = lighting }
		local env = {
			workspace = workspaceMock,
			game = { GetService = function(_, k) return assert(services[k], k) end },
			os = { clock = function() return 0 end },
			Instance = { new = create },
			TweenInfo = { new = function() return {} end },
			require = function(k)
				if k == "Siege" then return require("./src/Siege") end
				if k == "LightingPhase" then return LP end
				if k == "UniteVfx" then return UniteVfxFactory end
				if k == "CombatVfx" then return CombatVfxFactory end
				if k == "Arena" then return require("./src/Arena") end
				if k == "RubitVisual" then return { start = function() return { status = "fallback" } end, install = function() return nil end } end
				if k == "RubitMeshData" then return {} end
				error(k)
			end,
		}
		for _, k in ipairs({ "CFrame", "Vector3", "Vector2", "Color3", "Enum", "UDim", "UDim2" }) do env[k] = R[k] end
		luau.load(clientSource, { environment = env, injectGlobals = true })()
		local function fire(p) state.OnClientEvent:fire(p) end
		local function tick(n) for _ = 1, n do run.RenderStepped:fire(.05) end end
		local root
		for _, o in ipairs(all) do if o.ClassName == "Folder" and o.Name == "CombatVfx" then root = o end end
		check(root ~= nil and root.Parent == workspaceMock, "client wiring: SiegeClient starts CombatVfx and parents Workspace.CombatVfx")
		local function snapshot(over)
			local p = { epoch = 1, mode = "play", t = 10, left = 350, ot = false, open = 0, breach = 0, blue = 2100, amber = 2100, blueTakes = 0, amberTakes = 0, flag = { team = 0, p = 0, ready = 0, contested = false }, actors = {}, decoys = {}, events = {}, me = 1, team = -1, charge = 0, q = 0, e = 0 }
			for k, v in pairs(over or {}) do p[k] = v end
			return p
		end
		local function row(over)
			local a = { id = 1, team = -1, role = "RUBIT", bot = false, x = 0, z = 0, fx = 1, fz = 0, hp = 1000, max = 1000, respawn = 0, ult = false, safe = false, swing = 0, stats = { hero = 0, core = 0, hold = 0, heal = 0, ko = 0, dead = 0 } }
			for k, v in pairs(over or {}) do a[k] = v end
			return a
		end
		fire(snapshot({ actors = { row({ x = 4, z = -3 }) }, events = { { i = 1, k = "hero", x = 2, z = 1, n = 50, team = 1 } } }))
		tick(2)
		local shadows, flashes, halos = 0, 0, 0
		for _, o in ipairs(all) do
			if o.ClassName == "Part" and o.Name == "ContactShadow" and o.Parent ~= nil then shadows += 1 end
			if o.ClassName == "Part" and o.Name == "HitFlash" and o.Parent ~= nil then flashes += 1 end
			if o.ClassName == "Part" and o.Name == "PillarHalo" then halos += 1 end
		end
		check(shadows == 1 and flashes == 1 and halos == 12, "client wiring: a live snapshot shows 1 hero contact shadow, fires 1 hit flash for the new event and keeps the 12-part pillar halo")
		check(writes.ClockTime == 1 and near(store.ClockTime, 13.2), "client wiring: sky1 is applied once on the first snapshot through the new LightingPhase")
		for _ = 1, 12 do tick(1) end
		local afterFlashes = 0
		for _, o in ipairs(all) do if o.ClassName == "Part" and o.Name == "HitFlash" and o.Parent ~= nil then afterFlashes += 1 end end
		check(afterFlashes == 0, "client wiring: the hit flash hides itself once FLASH_LIFE passes (pool returns to idle)")
	end)
	if not ok then check(false, "client wiring block errored: " .. tostring(err)) end
end

--============================================================ 7) Blender palette tuning + Reflectance polish
do
	local ok, err = pcall(function()
		check(type(BlenderAssets.REFLECTANCE) == "number" and BlenderAssets.REFLECTANCE > 0 and BlenderAssets.REFLECTANCE <= 0.1, "blender: BlenderAssets.REFLECTANCE is a subtle 0.04 specular polish (0 < r <= 0.1)")
		local hexOk, spreadOk = true, true
		for _, hex in ipairs({ "4dadff", "D18631", "FFFFFF", "000000", "132746" }) do
			local out = BlenderAssets.tuneHex(hex)
			if type(out) ~= "string" or #out ~= 6 or out:match("^%x%x%x%x%x%x$") == nil or out ~= out:upper() then hexOk = false end
		end
		local function spread(hex)
			local r, g, b = tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16)
			return math.max(r, g, b) - math.min(r, g, b)
		end
		local tuned = BlenderAssets.tuneHex("4dadff")
		if spread(tuned) < spread("4DADFF") then spreadOk = false end
		check(hexOk and spreadOk and BlenderAssets.tuneHex("4dadff") ~= "4DADFF", "blender: tuneHex returns valid uppercase 6-digit hex and boosts saturation for chromatic palette colours")
		check(BlenderAssets.tuneHex("zzzzzz") == "zzzzzz" and BlenderAssets.tuneHex(nil) == nil, "blender: tuneHex passes invalid input through untouched")
		local baSrc, btSrc = fs.readFile("src/BlenderAssets.luau"), fs.readFile("src/BlenderTerrain.luau")
		check(baSrc:find("BlenderAssets.tuneHex(palette[i])", 1, true) ~= nil and baSrc:find("part.Reflectance = BlenderAssets.REFLECTANCE", 1, true) ~= nil and btSrc:find("part.Reflectance = d.assets.REFLECTANCE", 1, true) ~= nil, "blender: hero/terrain bakes use tuned palette colours and set Reflectance on every MeshPart")

		-- mocked static bake of Mesh50 (CyanCrystal, 472 verts) -> verifies the applied material/reflection/colour.
		local raw = serde.decode("json", luau.load(fs.readFile("src/blender/Mesh50.luau"))())
		local log = { colors = {}, parts = 0 }
		local fakeAsset = {}
		local function fakeMesh()
			local m = { verts = 0, tris = 0 }
			function m:AddColor(c, a) log.colors[#log.colors + 1] = c; return #log.colors end
			function m:AddVertex() self.verts += 1; return self.verts end
			function m:AddTriangle() self.tris += 1; return self.tris end
			function m:SetFaceColors() end
			function m:Destroy() self.destroyed = true end
			return m
		end
		fakeAsset.CreateEditableMesh = function() return fakeMesh() end
		fakeAsset.CreateDataModelContentAsync = function(_, content) return R.Enum.CreateContentResult.Success, { content = content } end
		fakeAsset.CreateEditableMeshAsync = function() return nil end
		fakeAsset.CreateMeshPartAsync = function(_, content)
			log.parts += 1
			return { Name = "MeshPart", Anchored = false, CanCollide = true, CanTouch = true, CanQuery = true, CastShadow = true }
		end
		local env = {
			game = { GetService = function(_, k) if k == "AssetService" then return fakeAsset end error(k) end },
			Vector3 = R.Vector3, CFrame = R.CFrame, Color3 = R.Color3, Enum = R.Enum,
			Content = { fromObject = function(o) return o end },
			task = { wait = function() end }, warn = function() end, print = function() end,
		}
		local Assets2 = luau.load(fs.readFile("src/BlenderAssets.luau"), { environment = env, injectGlobals = true })()
		local info = Assets2.build(raw, { name = "PolishProbe", scale = 1 })
		local wantFirst = R.Color3.fromHex(BlenderAssets.tuneHex(raw[1][1]))
		local gotFirst = log.colors[1]
		check(
			info ~= nil and info.mode == "static" and log.parts == 1 and info.part.Material == R.Enum.Material.SmoothPlastic and info.part.Reflectance == BlenderAssets.REFLECTANCE
				and info.part.Color.R == 1 and info.part.Color.G == 1 and info.part.Color.B == 1 and gotFirst ~= nil
				and math.abs(gotFirst.R - wantFirst.R) < 1e-4 and math.abs(gotFirst.G - wantFirst.G) < 1e-4 and math.abs(gotFirst.B - wantFirst.B) < 1e-4,
			"blender: mocked Mesh50 bake sets Material SmoothPlastic, white tint, Reflectance 0.04 and feeds tuned palette colours to AddColor"
		)
	end)
	if not ok then check(false, "blender polish block errored: " .. tostring(err)) end
end

--============================================================ 8) No fake asset IDs + new modules shipped
do
	local ok, err = pcall(function()
		local files = {
			"build.luau", "src/Arena.luau", "src/ArenaPolish.luau", "src/BlenderAssets.luau", "src/BlenderCast.luau", "src/BlenderTerrain.luau",
			"src/CombatVfx.luau", "src/GardenArena.luau", "src/LightingPhase.luau", "src/RubitMeshData.luau", "src/RubitVisual.luau", "src/Siege.luau",
			"src/SiegeClient.luau", "src/SiegeServer.luau", "src/SolarisRim.luau", "src/UniteVfx.luau",
			"src/blender/Mesh41.luau", "src/blender/Mesh42.luau", "src/blender/Mesh48.luau", "src/blender/Mesh49.luau",
			"src/blender/Mesh50.luau", "src/blender/Mesh51.luau", "src/blender/Mesh52.luau", "src/blender/Mesh53.luau",
		}
		local hits, assetHits = {}, {}
		for _, f in ipairs(files) do
			local src = fs.readFile(f)
			if src:find("rbxassetid", 1, true) then hits[#hits + 1] = f end
			if f ~= "build.luau" and src:find("rbxasset://", 1, true) then assetHits[#assetHits + 1] = f end
		end
		check(#hits == 0, "assets: no rbxassetid:// upload strings in any source file or build script")
		check(#assetHits == 0, "assets: shipped src modules reference no rbxasset:// path either (only built-in instance defaults are used)")
		local scriptHits, scriptsScanned = 0, 0
		local roots = { rs, place:GetService("StarterPlayer"), place:GetService("ServerScriptService") }
		for _, root in ipairs(roots) do
			for _, o in ipairs(root:GetDescendants()) do
				if o.ClassName == "ModuleScript" or o.ClassName == "Script" or o.ClassName == "LocalScript" then
					scriptsScanned += 1
					local src = o.Source or ""
					if src:find("rbxassetid", 1, true) ~= nil then scriptHits += 1 end
				end
			end
		end
		check(scriptsScanned >= 15 and scriptHits == 0, ("assets: %d scripts inside the place contain zero rbxassetid references"):format(scriptsScanned))
		local bytes = fs.readFile("EVO_Alpha_0.5_FlagSiege.rbxl")
		check(bytes:find("rbxassetid", 1, true) == nil, "assets: the serialized place file contains no rbxassetid string at all")
		local ap, cv, ux, lp, ga = rs:FindFirstChild("ArenaPolish"), rs:FindFirstChild("CombatVfx"), rs:FindFirstChild("UniteVfx"), rs:FindFirstChild("LightingPhase"), rs:FindFirstChild("GardenArena")
		check(
			ap and ap:IsA("ModuleScript") and ap.Source == fs.readFile("src/ArenaPolish.luau")
				and cv and cv:IsA("ModuleScript") and cv.Source == fs.readFile("src/CombatVfx.luau")
				and ux and ux:IsA("ModuleScript") and ux.Source == fs.readFile("src/UniteVfx.luau")
				and lp and lp:IsA("ModuleScript") and lp.Source == fs.readFile("src/LightingPhase.luau")
				and ga and ga:IsA("ModuleScript") and ga.Source == fs.readFile("src/GardenArena.luau"),
			"modules: ReplicatedStorage.ArenaPolish, CombatVfx, UniteVfx, LightingPhase and GardenArena ModuleScripts match their source files"
		)
	end)
	if not ok then check(false, "asset scan block errored: " .. tostring(err)) end
end

--============================================================ 9) Warm cream court + GardenArena v3 oval stadium (2027-01-01, v3)
do
	local GardenFactory = require("./src/GardenArena")
	local Garden = GardenFactory(R)
	local Siege = require("./src/Siege")
	local OVAL = Garden.OVAL
	local function ovalE(p) -- superellipse value at the part centre: 1.0 = exactly on the oval boundary
		local pos = p.CFrame.Position
		return (math.abs(pos.X) / OVAL.a) ^ OVAL.n + (math.abs(pos.Z) / OVAL.b) ^ OVAL.n
	end
	local ok, err = pcall(function()
		-- 9a) GardenArena folder in the place: counts, flags, placement, shadows.
		local garden = ws:FindFirstChild("GardenArena")
		check(garden ~= nil and garden:IsA("Folder"), "garden: Workspace.GardenArena folder exists (separate from SiegeStage)")
		local parts, byName, badFlags, badSmooth, insideCourt, tooTall, camSideTall, maxTop, casters = {}, {}, 0, 0, 0, 0, 0, -math.huge, 0
		local groups = {}
		if garden then
			for _, ch in ipairs(garden:GetChildren()) do
				if ch:IsA("Folder") then groups[ch.Name] = (groups[ch.Name] or 0) + 1 end
			end
			for _, d in ipairs(garden:GetDescendants()) do
				if d:IsA("BasePart") then
					parts[#parts + 1] = d
					byName[d.Name] = (byName[d.Name] or 0) + 1
					if not (d.Anchored == true and d.CanCollide == false and d.CanTouch == false and d.CanQuery == false) then badFlags += 1 end
					if d.TopSurface ~= R.Enum.SurfaceType.Smooth or d.BottomSurface ~= R.Enum.SurfaceType.Smooth then badSmooth += 1 end
					if d.CastShadow == true then casters += 1 end
					local x0, x1, y0, y1, z0, z1 = aabb(d)
					if not (x1 < -69 or x0 > 69 or z1 < -37 or z0 > 37) then insideCourt += 1 end
					if y1 > maxTop then maxTop = y1 end
					if y1 > Garden.MAX_TOP + 1e-3 then tooTall += 1 end
					if z0 > 37 and y1 > Garden.MAX_TOP_CAMERA_SIDE + 1e-3 then camSideTall += 1 end
				end
			end
		end
		check(#parts == Garden.TOTAL and Garden.TOTAL == 1058, ("garden: exactly %d GardenArena parts in the place (v3 oval stadium)"):format(Garden.TOTAL))
		local badName, named = 0, 0
		for name, want in pairs(Garden.COUNTS) do
			named += want
			if (byName[name] or 0) ~= want then badName += 1 end
		end
		for name in pairs(byName) do if not Garden.COUNTS[name] then badName += 1 end end
		check(badName == 0 and named == Garden.TOTAL, "garden: per-name counts match the plan (oval parapet, promenade + gold/cyan inlays, terraces, arched sanctuary gates, 4-tier curved grandstand + aqueduct outlets, terrain pedestals)")
		check(badFlags == 0 and badSmooth == 0, "garden: every part Anchored=true, CanCollide/CanTouch/CanQuery=false, Smooth-surfaced")
		check(insideCourt == 0, "garden: zero garden parts touch the playable court box |x|<=69, |z|<=37")
		check(tooTall == 0 and camSideTall == 0, ("garden: tallest part %.2f <= %.1f studs and nothing on the +Z camera side rises above %.1f studs"):format(maxTop, Garden.MAX_TOP, Garden.MAX_TOP_CAMERA_SIDE))
		check(casters > 0 and casters <= Garden.MAX_SHADOW_CASTERS, ("garden: only trees/hedges/boulders cast shadows (%d <= %d mobile GPU budget)"):format(casters, Garden.MAX_SHADOW_CASTERS))
		check(groups.OvalWall == 1 and groups.Concourse == 1 and groups.SkyGardens == 1 and groups.Gates == 1 and groups.Grandstand == 1 and groups.TerrainBase == 1, "garden: 6 sub-folders OvalWall / Concourse / SkyGardens / Gates / Grandstand / TerrainBase")
		local function named(name)
			local out = {}
			for _, p in ipairs(parts) do if p.Name == name then out[#out + 1] = p end end
			return out
		end
		-- 9b) Curved oval parapet: 32 wall sectors on the superellipse, teal Glass band, gold crest + posts.
		local walls, glassOk, baseOk, crestOk, wallOnOval = named("WallBase"), 0, 0, 0, 0
		for _, p in ipairs(walls) do
			if p.Material == R.Enum.Material.Marble and nearRGB(p.Color, 0xF3, 0xE4, 0xC4) then baseOk += 1 end
			local e = ovalE(p)
			if e > 0.93 and e < 1.07 then wallOnOval += 1 end
		end
		for _, p in ipairs(named("WallGlass")) do
			if p.Material == R.Enum.Material.Glass and nearRGB(p.Color, 0x2C, 0xD7, 0xE8) and math.abs(p.Transparency - 0.22) < 1e-3 then glassOk += 1 end
		end
		for _, p in ipairs(named("WallCrest")) do
			if p.Material == R.Enum.Material.Metal and nearRGB(p.Color, 0xF0, 0xC1, 0x4B) then crestOk += 1 end
		end
		check(#walls == 32 and baseOk == 32 and wallOnOval == 32 and glassOk == 32 and crestOk == 32 and #named("WallPost") == 10 and #named("WallCap") == 10,
			"garden: curved oval parapet — 32 WallBase sectors on the superellipse |x/110|^2.35+|z/66|^2.35=1, 32 teal Glass panels #2CD7E8 (0.22), 32 gold Metal crest rails, 10 gold posts + 10 glowing caps")
		check(#named("StandPillar") == 6 and #named("StandCapital") == 6 and #named("StandFinial") == 6, "garden: stand back wall carries 6 marble pillars with gold capitals + glowing finials")
		-- 9c) Promenade ring + concentric gold/cyan inlay bands + floating hull skirt.
		local promOnRing = 0
		for _, p in ipairs(named("Promenade")) do
			local e = ovalE(p)
			if e > 0.86 and e < 1.02 then promOnRing += 1 end
		end
		check(#named("Promenade") == 36 and promOnRing == 36 and #named("InlayGold") == 36 and #named("InlayCyan") == 36,
			"garden: 36-sector travertine promenade ring on the oval with 36 gold + 36 cyan concentric inlay bands")
		check(#named("SkirtFace") == 36 and #named("SkirtRock") == 44 and #named("SkirtKeel") == 8 and #named("Deck") == 8 and #named("GateDeck") == 2,
			"garden: inner deck slabs close every gap to the court (8 Deck + 2 GateDeck) and a 3-band floating rock hull (36 SkirtFace + 44 SkirtRock + 8 SkirtKeel) carries the bowl")
		-- 9d) Arched sanctuary gates at x = +-96: voussoir arch + gold rim, pillars, glowing core rings in team colours.
		local ringBlue, ringAmber, ringRad = 0, 0, true
		for _, p in ipairs(named("GateRing")) do
			local pos = p.CFrame.Position
			local r = math.sqrt((math.abs(pos.X) - 96) ^ 2 + (pos.Y - Garden.GATE.ringY) ^ 2 + pos.Z ^ 2)
			if math.abs(r - Garden.GATE.ringR) > 0.06 then ringRad = false end
			if pos.X < 0 and nearRGB(p.Color, 0x4E, 0xE6, 0xFF) then ringBlue += 1 end
			if pos.X > 0 and nearRGB(p.Color, 0xFF, 0x9B, 0x63) then ringAmber += 1 end
		end
		local archMinZ, archMaxZ, archTop, archN = math.huge, -math.huge, -math.huge, 0
		for _, p in ipairs(named("GateArch")) do
			local x0, x1, y0, y1, z0, z1 = aabb(p)
			if z0 < archMinZ then archMinZ = z0 end
			if z1 > archMaxZ then archMaxZ = z1 end
			if y1 > archTop then archTop = y1 end
			archN += 1
		end
		check(archN == 18 and #named("GateTrim") == 18 and #named("GateKey") == 2 and #named("GateGem") == 2 and #named("GatePillar") == 8 and #named("GateCapital") == 4 and #named("GatePlinth") == 6
			and archMinZ < -12.5 and archMaxZ > 12.5 and archTop > 9.5 and archTop < 10.8,
			("garden: two monumental arched gates at x=+-96 — 18 voussoir blocks spanning z %.1f..%.1f (crown %.1f), 18 gold rim blocks, gold keystone + finial gem, 8 fluted pillars, 4 gold capitals, 6 stepped plinth tiers"):format(archMinZ, archMaxZ, archTop))
		check(#named("GateRing") == 20 and ringBlue == 10 and ringAmber == 10 and ringRad and #named("GateCore") == 2, "garden: gate core rings — 10 blue #4EE6FF (west) + 10 amber #FF9B63 (east) Neon segments on the 2.7-stud ring at y 8.15 around the gate core gem")
		-- 9e) Sweeping curved 4-tier amphitheater on the north arc + carved aqueduct waterfall outlets.
		local tierNorth, tierTopMin, tierTopMax = 0, math.huge, -math.huge
		for _, p in ipairs(named("StandTier")) do
			local _, _, _, y1, z0, z1 = aabb(p)
			if z1 < -40 then tierNorth += 1 end
			if y1 < tierTopMin then tierTopMin = y1 end
			if y1 > tierTopMax then tierTopMax = y1 end
		end
		local onArc, seatNorth = 0, 0
		for _, p in ipairs(named("Spectator")) do
			local _, _, _, _, z0, z1 = aabb(p)
			if z1 < -40 then seatNorth += 1 end
		end
		for _, p in ipairs(named("PodiumTile")) do
			local e = ovalE(p)
			if e > 0.70 and e < 1.05 then onArc += 1 end
		end
		check(#named("StandTier") == 40 and tierNorth == 40 and #named("StandRail") == 40 and #named("Spectator") == 30 and seatNorth == 30 and #named("PodiumTile") == 10 and #named("PodiumLawn") == 10,
			("garden: sweeping curved 4-tier marble amphitheater on the north arc (220..320 deg) — 40 StandTier blocks (tops %.2f..%.2f), 40 gold nosing rails, 30 colourful spectators, 10 podium tiles + 10 podium lawns"):format(tierTopMin, tierTopMax))
		local outl, basin, alcove, banner = {}, 0, 0, 0
		for _, p in ipairs(named("AqJamb")) do
			local pos = p.CFrame.Position
			local bx = pos.X < -23 and -46 or (pos.X > 23 and 46 or 0)
			outl[bx] = true
		end
		local nOutl = 0
		for _ in pairs(outl) do nOutl += 1 end
		for _, p in ipairs(named("AqWater")) do
			local pos = p.CFrame.Position
			if nearRGB(p.Color, 0x6F, 0xD8, 0xFF) and pos.Y > 0.9 and pos.Y < 1.3 and pos.Z < -40 and pos.Z > -43.5 then basin += 1 end
		end
		for _, p in ipairs(named("AqAlcove")) do
			if nearRGB(p.Color, 0x2C, 0xD7, 0xE8) and p.Material == R.Enum.Material.Glass then alcove += 1 end
		end
		local banCols = {}
		for _, p in ipairs(named("Banner")) do banCols[p.Color.R .. "_" .. p.Color.G .. "_" .. p.Color.B] = true end
		local nBan = 0
		for _ in pairs(banCols) do nBan += 1 end
		check(#named("AqJamb") == 6 and nOutl == 3 and #named("AqLip") == 3 and #named("AqArch") == 12 and basin == 3 and #named("AqueductWall") == 1 and #named("AqueductCoping") == 1 and alcove == 4 and #named("Banner") == 5 and nBan == 3 and #named("BannerPole") == 5,
			"garden: carved north aqueduct front wall — 3 arched waterfall outlets at x = -46/0/46 (6 jambs, 3 spout lips, 12 arch voussoirs, 3 mist-line basins), 4 teal Glass alcoves, 5 awning banners in blue/amber/gold")
		-- 9f) Sky-garden terraces: grass rings + curbs, wing beds, fluffy multi-puff trees, hedges, flowers, lanterns.
		local canopies, canopyParts = 0, 0
		for _, p in ipairs(named("TreeCanopy")) do canopyParts += 1 end
		check(#named("TerraceA") == 18 and #named("TerraceB") == 12 and #named("TerraceCurb") == 30 and #named("WingBed") == 2 and #named("WingBedTop") == 2 and #named("WingCurb") == 2 and #named("SouthBed") == 1 and #named("CornerBed") == 4,
			"garden: tiered sky-garden terraces — 18 TerraceA + 12 TerraceB grass rings with 30 moss-stone curbs, 2 wing beds + 2 inner beds + 2 curbs, south bed and 4 corner beds")
		check(#named("TreeTrunk") == 24 and canopyParts == 56 and #named("TreeTrunk") == 8 * 3, "garden: 8 fluffy multi-cluster trees — 3 tapered trunk segments + 7 overlapping canopy puffs each (24 trunks, 56 canopy puffs)")
		check(#named("Hedge") >= 80 and #named("Hedge") % 2 == 0 and #named("FlowerLeaf") == #named("FlowerPetal") and #named("GrassTuft") > 0 and #named("LanternPost") == 4 and #named("LanternLight") == 4 and #named("LanternCap") == 4 and #named("Boulder") % 2 == 0,
			"garden: hedge banks, pastel flower clusters (leaf+blossom pairs), grass tufts, 4 stone lantern posts with glowing heads, boulders")
		-- 9g) Terrain pedestals: 8 tree islands + 2 outer reed islands grounded, 5 sky-city keels. Crags + 2 inner reeds sit inside the bowl;
		-- the 2 crystals and 6 inner reeds now stand inside the stadium (sanctuary deck / wing beds).
		local collars, skyKeel, soil, rockTip = #named("IslandCollar"), #named("SkyKeel"), #named("IslandSoil"), #named("IslandRockTip")
		local outsideCollars = 0
		for _, p in ipairs(named("IslandCollar")) do
			local pos = p.CFrame.Position
			if (math.abs(pos.X) / 110) ^ 2.35 + (math.abs(pos.Z) / 66) ^ 2.35 > 1.0 then outsideCollars += 1 end
		end
		check(collars == 8 and soil == 8 and #named("IslandRock") == 16 and rockTip == 8 and skyKeel == 15 and #named("CragKeel") == 0 and #named("CragBush") == 0 and #named("SkyKeel") == 15 and outsideCollars == 8,
			"garden: every visible outer terrain placement is grounded — 8 tree-island pedestals (collar+soil+2 rock+tip) outside the oval, 5 sky-city keels (15); the 2 inner tree islands and all crags sit behind the stand wall / under the bowl deck")
		-- 9h) Warm cream court recolour in SiegeStage (still 347 parts) + cyan lanes / gold capture ring.
		local stage = ws:FindFirstChild("SiegeStage")
		local cream, warmRim, cyanLanes, warmInlay = 0, 0, 0, 0
		if stage then
			for _, p in ipairs(stage:GetChildren()) do
				if p.Name == "Tessera" then
					if nearRGB(p.Color, 0xD8, 0xBE, 0x9A) or nearRGB(p.Color, 0xC9, 0xAC, 0x84) then cream += 1 end
				elseif p.Name == "Side rim" or p.Name == "End rim" then
					if nearRGB(p.Color, 0xC7, 0xA1, 0x60) then warmRim += 1 end
				elseif p.Name == "Rim conductor" then
					if nearRGB(p.Color, 0x2C, 0xD7, 0xE8) then cyanLanes += 1 end
				elseif p.Name == "Side inlay" then
					if nearRGB(p.Color, 0xE3, 0xC2, 0x7E) or nearRGB(p.Color, 0xF0, 0xC1, 0x4B) then warmInlay += 1 end
				end
			end
		end
		check(#ws.SiegeStage:GetDescendants() == 347 and cream == 91 and warmRim == 4 and cyanLanes == 4 and warmInlay == 22, "court: SiegeStage keeps 347 parts — 91 warm cream Tessera #D8BE9A/#C9AC84, 4 warm stone rims, 4 cyan rim conductors #2CD7E8, 22 warm gold inlays")
		local laneCyan, goldRing, medallion = 0, 0, 0
		local polish = ws:FindFirstChild("ArenaPolish")
		if polish then
			for _, p in ipairs(polish:GetDescendants()) do
				if p:IsA("BasePart") and (p.Name == "LaneCircuit" or p.Name == "LaneArrow") and nearRGB(p.Color, 0x2C, 0xD7, 0xE8) and p.Material == R.Enum.Material.Neon then laneCyan += 1 end
				if p:IsA("BasePart") and p.Name == "CaptureGold" and nearRGB(p.Color, 0xE6, 0xB1, 0x3C) then goldRing += 1 end
				if p:IsA("BasePart") and (p.Name == "MedallionStone" or p.Name == "MedallionInner" or p.Name == "MedallionCore") then medallion += 1 end
			end
		end
		check(laneCyan == 30 and goldRing == 24 and medallion == 3, "court: ArenaPolish lane circuits/chevrons glow cyan #2CD7E8 (30 Neon), the capture ring is royal gold #E6B13C (24 Metal arcs) around the 3-disc cream medallion")
		-- 9i) Hero visual scale balance (Siege.roles scale × 0.95 idle): RUBIT 8.5-9.0, BASTION 10.2-10.8, LUMI ~8.5.
		local rubitH = 6.35 * Siege.roles.RUBIT.scale * 0.95
		local bastionH = 10 * Siege.roles.BASTION.scale * 0.95
		local lumiH = 10 * Siege.roles.LUMI.scale * 0.95
		check(Siege.roles.RUBIT.scale == 1.45 and Siege.roles.BASTION.scale == 1.10 and Siege.roles.LUMI.scale == 0.90
			and rubitH >= 8.5 and rubitH <= 9.0 and bastionH >= 10.2 and bastionH <= 10.8 and lumiH >= 8.2 and lumiH <= 8.8,
			("hero scale: RUBIT ×1.45 (%.2f studs), BASTION ×1.10 (%.2f), LUMI ×0.90 (%.2f) — no 2x disparity"):format(rubitH, bastionH, lumiH))
		-- 9j) Warm sky2 sunset preset (higher sun, peach ambient/outdoor, atmosphere tint).
		local s2 = LP.presets.sky2
		check(s2.clockTime == 17.0 and s2.brightness == 2.42 and s2.ambient[1] > s2.ambient[2] and s2.ambient[2] > s2.ambient[3]
			and s2.outdoorAmbient[1] > s2.outdoorAmbient[3] + 60 and s2.atmosphere.color[1] == 255 and s2.atmosphere.color[2] <= 210,
			"sky2: golden-hour sunset — 17.0h, warm ambient 200,148,134 / outdoor 246,184,142, peach atmosphere 255,204,154")
	end)
	if not ok then check(false, "garden block errored: " .. tostring(err)) end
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
print(("PASS %d / %d graphics polish checks"):format(passed, passed + failed))
assert(failed == 0, failed .. " graphics polish checks failed")
