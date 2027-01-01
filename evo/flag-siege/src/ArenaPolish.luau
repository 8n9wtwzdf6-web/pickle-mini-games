-- Unite-style arena floor polish for FlagSiege (visual overlay only, built into Workspace.ArenaPolish).
-- Nothing here collides, touches, blocks queries/raycasts or casts a shadow, and nothing is placed in
-- Workspace.SiegeStage: the original 347 court parts, flag/core coordinates and rules stay untouched.
--
-- 1) Central capture medallion around the centre flag (0, 0): warm cream inner stone discs, luminous
--    cyan #2CD7E8 energy ring, royal gold #E6B13C bevel ring, 12 radial rune ticks, 4 cyan glass compass
--    gems and 8 marble rune stones.
-- 2b) Two gold #D9A23C ribbon rails flank the centre lane up to the base sanctum.
-- 2) Glowing cyan lane circuits from both bases toward the flag zone along the three hero spawn lanes
--    (z = -14, 0, 14), with glass lane crystals and chevrons pointing at the flag.
-- 3) Base core sanctums at x = ±61: team-colour halo ring (r9.9), gold outer ring (r11.0), elevated gold
--    halo arc around the core shield (r6.6), two gold pylons with cyan caps and a short-range
--    PointLight anchor (Shadows off). Rings stay on the arena slab (|x| <= 73).
-- 4) One gold PointLight anchor at the flag pillar base.
-- Every part stays below y = 3.0 studs; the capture rings and lane circuits stay inside |x| <= 69, |z| <= 37.
local ArenaPolish = {}

ArenaPolish.GOLD = "F0C14B"
ArenaPolish.ROYAL_GOLD = "E6B13C"
ArenaPolish.GOLD_RAIL = "D9A23C"
ArenaPolish.MEDALLION = "F6E8C8"
ArenaPolish.MEDALLION_INNER = "ECD6A8"
ArenaPolish.MEDALLION_CORE = "33465A"
ArenaPolish.CYAN = "2CD7E8"
ArenaPolish.BLUE = "4EE6FF"
ArenaPolish.AMBER = "FF9B63"
ArenaPolish.SLATE = "33465A"
ArenaPolish.MARBLE = "F1E8CC"
ArenaPolish.FOLDER = "ArenaPolish"
ArenaPolish.MAX_TOP = 3.0

ArenaPolish.CAPTURE = { cyan = 11.25, gold = 12.15, tick = 12.95, rune = 14.45 }
ArenaPolish.LANES = { -14, 0, 14 }
ArenaPolish.LANE_START = 11.35
ArenaPolish.LANE_END = 48.4
ArenaPolish.LANE_CHEVRONS = { 17.4, 40.2 }
ArenaPolish.LANE_CRYSTAL_X = 30.4
ArenaPolish.CURB_Z = 0.62
ArenaPolish.CURB_START = 13.5
ArenaPolish.CURB_END = 47.5

ArenaPolish.SANCTUM = { halo = 9.9, gold = 11.0, arc = 6.6, arcY = 1.0, pylonX = 11.0, pylonZ = 6.2, pylonY = 2.2, capY = 2.35 }
ArenaPolish.LIGHT = { flagRange = 14, flagBrightness = 0.9, coreRange = 15, coreBrightness = 1.05 }

-- Expected part counts per name (sum = 218).
ArenaPolish.COUNTS = {
	MedallionStone = 1, MedallionInner = 1, MedallionCore = 1,
	CaptureCyan = 28, CaptureGold = 24, RuneTick = 12, CompassGem = 4, RuneStone = 8,
	LaneCircuit = 6, LaneCrystal = 6, LaneArrow = 24, LaneCurb = 4,
	SanctumHalo = 32, SanctumGold = 32, SanctumArc = 24, SanctumPylon = 4, SanctumCap = 4, SanctumLight = 2,
	FlagLight = 1,
}
ArenaPolish.TOTAL = 218

return function(R)
	local V, C, I, E, K = R.Vector3, R.CFrame, R.Instance, R.Enum, R.Color3
	local v, c = V.new, C.new
	local function rot(x, y, z)
		return C.Angles(math.rad(x), math.rad(y), math.rad(z))
	end
	local P = table.clone(ArenaPolish)

	function P.build(workspace, A, rules)
		local coreX = (rules and rules.coreX) or 61
		local folder = I.new("Folder")
		folder.Name = P.FOLDER
		folder.Parent = workspace
		local count = 0

		local function piece(name, hex, size, cf, shape, glow, mat, transparency, reflectance)
			local p = A.part(folder, name, hex, size, cf, shape, glow == true)
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.CastShadow = false
			p.TopSurface = E.SurfaceType.Smooth
			p.BottomSurface = E.SurfaceType.Smooth
			if mat then p.Material = mat end
			if transparency then p.Transparency = transparency end
			if reflectance then p.Reflectance = reflectance end
			count += 1
			return p
		end

		local function arcRing(name, hex, cx, cy, cz, radius, n, width, height, glow, mat, reflectance)
			local seg = 2 * radius * math.tan(math.pi / n) + 0.05
			for i = 1, n do
				piece(name, hex, v(seg, height, width), c(cx, cy, cz) * rot(0, (i - 1) * 360 / n, 0) * c(0, 0, radius), nil, glow, mat, nil, reflectance)
			end
		end

		local function light(parent, name, hex, brightness, range)
			local l = I.new("PointLight")
			l.Name = name
			l.Brightness = brightness
			l.Range = range
			l.Color = K.fromHex(hex)
			l.Shadows = false
			l.Parent = parent
			return l
		end

		local NEON, METAL, GLASS, MARBLE, SLATE = E.Material.Neon, E.Material.Metal, E.Material.Glass, E.Material.Marble, E.Material.Slate

		-- Horizontal cylinder disc (axis Y) with its top face at `top`.
		local function discPiece(name, hex, cx, top, cz, radius, height, mat, transparency, reflectance)
			return piece(name, hex, v(height, radius * 2, radius * 2), c(cx, top - height / 2, cz) * rot(0, 0, 90), "Cylinder", false, mat, transparency, reflectance)
		end

		-- 1) Central capture medallion around the flag (0,0): warm cream inner stone, royal gold bevel
		-- ring, luminous cyan rune segments, gold ticks, glass compass gems and marble rune stones.
		-- Tiles end at y = 0 and the UniteVfx hero range ring sits at y = 0.14, so every part here stays
		-- below y = 0.125: the flag pillar / range ring / heroes are never buried.
		discPiece("MedallionStone", P.MEDALLION, 0, 0.086, 0, 10.9, 0.056, MARBLE, nil, 0.10)
		discPiece("MedallionInner", P.MEDALLION_INNER, 0, 0.104, 0, 6.4, 0.048, MARBLE, nil, 0.10)
		discPiece("MedallionCore", P.MEDALLION_CORE, 0, 0.112, 0, 2.4, 0.040, SLATE, nil, 0.05)
		arcRing("CaptureCyan", P.CYAN, 0, 0.072, 0, P.CAPTURE.cyan, 28, 0.34, 0.06, true)
		arcRing("CaptureGold", P.ROYAL_GOLD, 0, 0.062, 0, P.CAPTURE.gold, 24, 0.46, 0.12, false, METAL, 0.16)
		for k = 0, 11 do
			piece("RuneTick", P.GOLD, v(0.24, 0.07, 1.25), c(0, 0.070, 0) * rot(0, k * 30, 0) * c(0, 0, P.CAPTURE.tick), nil, true)
		end
		for k = 0, 3 do
			piece("CompassGem", P.CYAN, v(1.0, 0.08, 1.0), c(0, 0.078, 0) * rot(0, k * 90 + 45, 0) * c(0, 0, P.CAPTURE.rune), nil, false, GLASS, 0.15)
		end
		for _, deg in ipairs({ 30, 60, 120, 150, 210, 240, 300, 330 }) do
			piece("RuneStone", P.MARBLE, v(0.85, 0.10, 0.85), c(0, 0.068, 0) * rot(0, deg + 45, 0) * c(0, 0, P.CAPTURE.rune), nil, false, MARBLE, nil, 0.05)
		end

		-- 2) Glowing cyan lane circuits: three lanes per side matching the hero spawn rows (z = -14, 0, 14).
		for _, sign in ipairs({ -1, 1 }) do
			local len = P.LANE_END - P.LANE_START
			local mid = (P.LANE_START + P.LANE_END) / 2
			for _, z in ipairs(P.LANES) do
				piece("LaneCircuit", P.CYAN, v(len, 0.045, 0.32), c(sign * mid, 0.024, z), nil, true)
				piece("LaneCrystal", P.CYAN, v(0.9, 0.06, 0.9), c(sign * P.LANE_CRYSTAL_X, 0.04, z) * rot(0, 45, 0), nil, false, GLASS, 0.18)
				local dir = -sign -- +1 = chevron points to +x (toward the centre flag)
				for _, cx in ipairs(P.LANE_CHEVRONS) do
					piece("LaneArrow", P.CYAN, v(0.24, 0.05, 1.12), c(sign * cx, 0.03, z - 0.25) * rot(0, dir * 63.4, 0), nil, true)
					piece("LaneArrow", P.CYAN, v(0.24, 0.05, 1.12), c(sign * cx, 0.03, z + 0.25) * rot(0, dir * 116.6, 0), nil, true)
				end
			end
		end
		-- Gold ribbon rails flanking the centre lane (z = 0) from the medallion edge to the base sanctum,
		-- so the lane reads as one continuous ribbon leading cleanly to each sanctuary arch.
		for _, sign in ipairs({ -1, 1 }) do
			local clen = P.CURB_END - P.CURB_START
			local cmid = (P.CURB_START + P.CURB_END) / 2
			for _, dz in ipairs({ -P.CURB_Z, P.CURB_Z }) do
				piece("LaneCurb", P.GOLD_RAIL, v(clen, 0.05, 0.16), c(sign * cmid, 0.026, dz), nil, false, METAL, nil, 0.14)
			end
		end

		-- 3) Base core sanctums around the two cores at x = ±coreX.
		for _, sign in ipairs({ -1, 1 }) do
			local x0 = coreX * sign
			local teamHex = sign == -1 and P.BLUE or P.AMBER
			arcRing("SanctumHalo", teamHex, x0, 0.075, 0, P.SANCTUM.halo, 16, 0.3, 0.055, true)
			arcRing("SanctumGold", P.GOLD, x0, 0.065, 0, P.SANCTUM.gold, 16, 0.36, 0.1, false, METAL, 0.12)
			arcRing("SanctumArc", P.GOLD, x0, P.SANCTUM.arcY, 0, P.SANCTUM.arc, 12, 0.3, 0.14, true)
			local px = x0 - sign * P.SANCTUM.pylonX
			for _, dz in ipairs({ -P.SANCTUM.pylonZ, P.SANCTUM.pylonZ }) do
				piece("SanctumPylon", P.GOLD, v(0.55, P.SANCTUM.pylonY, 0.55), c(px, P.SANCTUM.pylonY / 2, dz), nil, false, METAL, nil, 0.15)
				piece("SanctumCap", P.CYAN, v(0.6, 0.6, 0.6), c(px, P.SANCTUM.capY, dz), "Ball", true)
			end
			local lamp = piece("SanctumLight", "FFFFFF", v(0.1, 0.1, 0.1), c(x0, 2.4, 0), nil, false, nil, 1)
			light(lamp, "SanctumGlow", teamHex, P.LIGHT.coreBrightness, P.LIGHT.coreRange)
		end

		-- 4) Gold light anchor at the centre flag pillar.
		local flagLamp = piece("FlagLight", "FFFFFF", v(0.1, 0.1, 0.1), c(0, 2.2, 0), nil, false, nil, 1)
		light(flagLamp, "FlagGlow", P.GOLD, P.LIGHT.flagBrightness, P.LIGHT.flagRange)

		P.count = count
		return folder, count
	end

	return P
end
