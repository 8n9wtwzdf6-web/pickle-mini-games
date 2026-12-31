-- Solaris 0.7 four-stage lighting, ported as a pure decision function + one-shot apply.
-- sky1 (>50% time left) -> sky2 (>20%) -> sky3 (>10%) -> sky4 (<=10% or overtime).
local LightingPhase = {}

LightingPhase.DURATION = 360

-- Unite-style bright clear daytime tone (official art reference, 2026-12-31): sky1 is a brighter, bluer
-- noon sky; sky2..sky4 keep the Solaris sunset/dusk/night progression but are lifted a little so the
-- court, heroes and HUD stay readable in the last minutes of a match.
LightingPhase.presets = {
	sky1 = { clockTime = 13.2, ambient = { 165, 185, 212 }, outdoorAmbient = { 198, 220, 245 }, brightness = 2.35 },
	sky2 = { clockTime = 17.55, ambient = { 182, 138, 156 }, outdoorAmbient = { 229, 176, 162 }, brightness = 2.38 },
	sky3 = { clockTime = 18.56, ambient = { 99, 94, 148 }, outdoorAmbient = { 137, 150, 202 }, brightness = 1.74 },
	sky4 = { clockTime = 19.4, ambient = { 97, 84, 141 }, outdoorAmbient = { 153, 135, 202 }, brightness = 2.04 },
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

-- Writes the Lighting properties for one phase. Callers only invoke this on a phase change.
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
	return true
end

return LightingPhase
