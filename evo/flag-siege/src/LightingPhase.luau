-- Solaris 0.7 four-stage lighting, ported as a pure decision function + one-shot apply.
-- sky1 (>50% time left) -> sky2 (>20%) -> sky3 (>10%) -> sky4 (<=10% or overtime).
local LightingPhase = {}

LightingPhase.DURATION = 360

-- Unite-style bright clear daytime tone (official art reference, 2026-12-31): sky1 is a brighter, bluer
-- noon sky; sky2..sky4 keep the Solaris sunset/dusk/night progression but are lifted a little so the
-- court, heroes and HUD stay readable in the last minutes of a match.
-- Warm cream court pass (2027-01-01): sky2 is a golden-hour peach sunset — the sun stays higher
-- (17.0h, ~19 deg) and Ambient/OutdoorAmbient/Atmosphere are pushed warm so the sand-stone court glows
-- peach-gold instead of turning dull slate-blue.
-- Graphics polish (2026-01-01): each phase also grades the built-in Atmosphere, Clouds and SunRaysEffect
-- plus Lighting.EnvironmentDiffuseScale/EnvironmentSpecularScale so sky, haze, cloud tint and rays all
-- move together. Every value is a plain number/colour — no uploaded asset IDs.
LightingPhase.presets = {
	sky1 = {
		clockTime = 13.2, ambient = { 165, 185, 212 }, outdoorAmbient = { 198, 220, 245 }, brightness = 2.35,
		atmosphere = { density = 0.22, offset = 0.08, haze = 1.05, glare = 0.12, color = { 199, 226, 255 }, decay = { 124, 170, 222 } },
		clouds = { cover = 0.60, density = 0.36, color = { 255, 255, 255 } },
		sunRays = { intensity = 0.06, spread = 0.86 },
		envDiffuse = 0.55, envSpecular = 0.55,
	},
	sky2 = {
		clockTime = 17.0, ambient = { 200, 148, 134 }, outdoorAmbient = { 246, 184, 142 }, brightness = 2.42,
		atmosphere = { density = 0.30, offset = 0.10, haze = 1.55, glare = 0.22, color = { 255, 204, 154 }, decay = { 214, 122, 88 } },
		clouds = { cover = 0.55, density = 0.40, color = { 255, 220, 190 } },
		sunRays = { intensity = 0.11, spread = 1.0 },
		envDiffuse = 0.52, envSpecular = 0.62,
	},
	sky3 = {
		clockTime = 18.56, ambient = { 99, 94, 148 }, outdoorAmbient = { 137, 150, 202 }, brightness = 1.74,
		atmosphere = { density = 0.30, offset = 0.12, haze = 1.25, glare = 0.10, color = { 150, 152, 214 }, decay = { 74, 76, 132 } },
		clouds = { cover = 0.48, density = 0.42, color = { 190, 184, 230 } },
		sunRays = { intensity = 0.035, spread = 0.75 },
		envDiffuse = 0.45, envSpecular = 0.58,
	},
	sky4 = {
		clockTime = 19.4, ambient = { 97, 84, 141 }, outdoorAmbient = { 153, 135, 202 }, brightness = 2.04,
		atmosphere = { density = 0.26, offset = 0.14, haze = 0.95, glare = 0.06, color = { 118, 124, 198 }, decay = { 40, 42, 92 } },
		clouds = { cover = 0.40, density = 0.44, color = { 152, 152, 208 } },
		sunRays = { intensity = 0.0, spread = 0.6 },
		envDiffuse = 0.42, envSpecular = 0.60,
	},
}

-- Pure: remaining seconds / match duration / overtime flag -> phase name.
function LightingPhase.phaseFor(left, duration, ot)
	if ot then
		return "sky4"
	end
	local d = (type(duration) == "number" and duration > 0) and duration or LightingPhase.DURATION
	local ratio = (type(left) == "number" and left or 0) / d
	if ratio > 0.5 then
		return "sky1"
	elseif ratio > 0.2 then
		return "sky2"
	elseif ratio > 0.1 then
		return "sky3"
	end
	return "sky4"
end

local function rgb(K, c)
	return K.fromRGB(c[1], c[2], c[3])
end

-- Child lookup that stays safe on mock/legacy Lighting tables without FindFirstChild.
local function child(lighting, name)
	if type(lighting.FindFirstChild) ~= "function" then
		return nil
	end
	local ok, found = pcall(function()
		return lighting:FindFirstChild(name)
	end)
	if ok then
		return found
	end
	return nil
end

-- Writes the Lighting properties for one phase. Callers only invoke this on a phase change.
-- The Atmosphere / Clouds / SunRaysEffect / environment scales are optional: when a legacy build or a
-- mock Lighting does not expose them the four base fields still apply unchanged.
function LightingPhase.apply(lighting, phase, color3)
	local p = LightingPhase.presets[phase]
	if not p then
		return false
	end
	local K = color3 or Color3
	lighting.ClockTime = p.clockTime
	lighting.Ambient = K.fromRGB(p.ambient[1], p.ambient[2], p.ambient[3])
	lighting.OutdoorAmbient = K.fromRGB(p.outdoorAmbient[1], p.outdoorAmbient[2], p.outdoorAmbient[3])
	lighting.Brightness = p.brightness
	if type(lighting.EnvironmentDiffuseScale) == "number" then
		lighting.EnvironmentDiffuseScale = p.envDiffuse
	end
	if type(lighting.EnvironmentSpecularScale) == "number" then
		lighting.EnvironmentSpecularScale = p.envSpecular
	end
	local atm = child(lighting, "SolarisAtmosphere")
	if atm then
		atm.Density = p.atmosphere.density
		atm.Offset = p.atmosphere.offset
		atm.Haze = p.atmosphere.haze
		atm.Glare = p.atmosphere.glare
		atm.Color = rgb(K, p.atmosphere.color)
		atm.Decay = rgb(K, p.atmosphere.decay)
	end
	local clouds = child(lighting, "SolarisClouds")
	if clouds then
		clouds.Cover = p.clouds.cover
		clouds.Density = p.clouds.density
		clouds.Color = rgb(K, p.clouds.color)
		clouds.Enabled = true
	end
	local rays = child(lighting, "SolarRays")
	if rays then
		rays.Intensity = p.sunRays.intensity
		rays.Spread = p.sunRays.spread
		rays.Enabled = p.sunRays.intensity > 0
	end
	return true
end

return LightingPhase
