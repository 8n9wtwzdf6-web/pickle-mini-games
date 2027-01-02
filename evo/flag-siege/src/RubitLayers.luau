-- EVO v7 RubitLayers — RUBIT (루빗) adopts the HeroLayers modular layered blueprint.
--
-- Factory: local RubitLayers = require("./RubitLayers")(R, HeroLayers)
--   R = { Vector3, CFrame, Instance, Enum, Color3 } (@lune/roblox in tests, Roblox globals in game)
--   HeroLayers = the shared contract module (defaults to ./HeroLayers when omitted).
--
-- Pure data + pure generator functions build the hero definition (RubitLayers.schema), which
-- HeroLayers.validate/resolve consume. The runtime half (install / apply / pose / clear) turns the
-- resolved primitives into anchored Roblox parts parented to the actor model and moves them with
-- the exact same joint math RubitVisual.pose uses for the nine Blender mesh groups:
--   base * C(joint * s) * CFrame.Angles(bend, 0, roll) * C(offset * s) * [orbit spin] * localRot
-- so every layer (boots on the foot pivots, cape streamers on the scarf pivots, claws on the arm
-- pivots, headgear on the head, aura behind the body) follows HeroAnim limb bends automatically.
--
-- RUBIT's base body stays the real nine-group Blender mesh rig (RubitMeshData + RubitVisual):
--   Body, EarL, EarR, ArmL, ArmR, FootL, FootR, ScarfL, ScarfR (6.35 studs tall, feet at y 0.03).
-- Slots: body (that rig) + headgear, cape, shoes, weapon, aura (this file).
-- Skins: classic (기본), moonlight (달빛 루빗).
-- Stages: 1 (Lv.1) -> 5 (Lv.5) -> 9 (Lv.9) -> "ult" (ULT 각성).
local function factory(R, HeroLayers)
	local HL = HeroLayers
	if not HL then
		HL = require("./HeroLayers")
	end
	local V, C, I, E, K = R.Vector3, R.CFrame, R.Instance, R.Enum, R.Color3
	local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
	local sqrt = math.sqrt

	local RubitLayers = {}
	RubitLayers.VERSION = "7.0"
	RubitLayers.NAME = "RUBIT"
	RubitLayers.SKINS = { "classic", "moonlight" }
	RubitLayers.DEFAULT_SKIN = "classic"

	local function add(out, list)
		for _, q in ipairs(list) do
			out[#out + 1] = q
		end
		return out
	end

	-- ---------------------------------------------------------------- primitive spec helper
	local function P(id, shape, x, y, z, sx, sy, sz, color, o)
		o = o or {}
		local mat = o.mat or "SmoothPlastic"
		local cast = o.cast
		if cast == nil then
			cast = mat == "SmoothPlastic"
		end
		return {
			id = id, shape = shape, pos = { x, y, z }, size = { sx, sy, sz },
			rot = o.rot or { 0, 0, 0 }, color = color, mat = mat, tr = o.tr or 0, cast = cast,
			anchor = o.anchor or "root", spin = o.spin, bob = o.bob,
		}
	end

	-- Rotation of CFrame.Angles(rx, ry, rz) = Rx * Ry * Rz applied to a vector.
	local function rotVec(rx, ry, rz, x, y, z)
		local x1 = x * cos(rz) - y * sin(rz)
		local y1 = x * sin(rz) + y * cos(rz)
		local z1 = z
		local x2 = x1 * cos(ry) + z1 * sin(ry)
		local y2 = y1
		local z2 = -x1 * sin(ry) + z1 * cos(ry)
		local x3 = x2
		local y3 = y2 * cos(rx) - z2 * sin(rx)
		local z3 = y2 * sin(rx) + z2 * cos(rx)
		return x3, y3, z3
	end

	-- A gold/neon diamond star facing -Z (front). rot z +45 degrees turns the square into a diamond.
	local function starDiamond(id, x, y, z, s, color, o)
		o = o or {}
		local r = o.rot or { 0, 0, 0 }
		return P(id, "Block", x, y, z, s * 0.7071, s * 0.7071, o.depth or 0.08, color, {
			rot = { r[1], r[2], r[3] + pi / 4 }, mat = o.mat or "Neon", tr = o.tr, cast = false,
			anchor = o.anchor or "root", bob = o.bob, spin = o.spin,
		})
	end

	-- Four-point sparkle: vertical blade + horizontal blade + centre diamond.
	local function sparkle(prefix, x, y, z, s, color, o)
		o = o or {}
		local d = o.depth or 0.10
		local anchor = o.anchor or "root"
		return {
			P(prefix .. "_v", "Block", x, y, z, s * 0.30, s * 1.5, d, color, { mat = "Neon", cast = false, anchor = anchor, bob = o.bob, spin = o.spin, tr = o.tr }),
			P(prefix .. "_h", "Block", x, y, z, s * 1.5, s * 0.30, d, color, { mat = "Neon", cast = false, anchor = anchor, bob = o.bob, spin = o.spin, tr = o.tr }),
			starDiamond(prefix .. "_c", x, y, z, s * 0.62, color, { mat = "Neon", depth = d + 0.04, anchor = anchor, bob = o.bob, spin = o.spin }),
		}
	end

	-- Horizontal ring/arc in the XZ plane (angle 0 = +X, 90 = +Z back, 270 = -Z front).
	-- Segments are tangent blocks; centred on the anchor axis so orbit spin stays centred.
	local function arcXZ(prefix, cx, cy, cz, r, a0, a1, n, thickness, height, color, o)
		o = o or {}
		local out = {}
		local step = (a1 - a0) / n
		local seg = 2 * r * math.tan(math.abs(step) / 2) * 1.08
		for i = 1, n do
			local a = a0 + (i - 0.5) * step
			local k = 1
			if o.taper then
				k = 0.5 + 0.5 * sin(pi * (i - 0.5) / n)
			end
			out[#out + 1] = P(prefix .. "_" .. i, "Block", cx + cos(a) * r, cy, cz + sin(a) * r, seg, height * k, thickness * k, color, {
				rot = { 0, -(a + pi / 2), 0 }, mat = o.mat, tr = o.tr, cast = o.cast, anchor = o.anchor, spin = o.spin, bob = o.bob,
			})
		end
		return out
	end

	-- Vertical arc in the XY plane facing the camera (crescents, forehead circlets).
	local function arcXY(prefix, cx, cy, cz, r, a0, a1, n, thickness, depth, color, o)
		o = o or {}
		local out = {}
		local step = (a1 - a0) / n
		local seg = 2 * r * math.tan(math.abs(step) / 2) * 1.08
		for i = 1, n do
			local a = a0 + (i - 0.5) * step
			local k = 1
			if o.taper then
				k = 0.45 + 0.55 * sin(pi * (i - 0.5) / n)
			end
			out[#out + 1] = P(prefix .. "_" .. i, "Block", cx + cos(a) * r, cy + sin(a) * r, cz, seg, thickness * k, depth, color, {
				rot = { 0, 0, a + pi / 2 }, mat = o.mat, tr = o.tr, cast = o.cast, anchor = o.anchor, bob = o.bob,
			})
		end
		return out
	end

	-- Crescent moon: an arc whose gap is centred on +X (opens to the right from the front view).
	local function crescent(prefix, cx, cy, cz, r, gapDeg, thick, depth, color, o)
		o = o or {}
		local a0 = rad(gapDeg / 2)
		local a1 = rad(360 - gapDeg / 2)
		return arcXY(prefix, cx, cy, cz, r, a0, a1, 9, thick, depth, color, {
			taper = true, mat = o.mat or "SmoothPlastic", tr = o.tr, cast = o.cast, anchor = o.anchor or "root", bob = o.bob,
		})
	end

	-- A rotated cloth panel with its hem trim (and optional thin neon glow line) and surface stars.
	-- Local panel coordinates: u across width, v along height; stars sit on the +Z face.
	local function panel(prefix, cx, cy, cz, w, h, d, rx, ry, rz, color, o)
		o = o or {}
		local anchor = o.anchor or "root"
		local out = {}
		out[#out + 1] = P(prefix .. "_cloth", "Block", cx, cy, cz, w, h, d, color, { rot = { rx, ry, rz }, anchor = anchor, cast = o.cast, mat = o.mat, tr = o.tr, bob = o.bob })
		local function toWorld(u, v, w0)
			local lx, ly, lz = rotVec(rx, ry, rz, u, v, w0)
			return cx + lx, cy + ly, cz + lz
		end
		if o.trim then
			local tx, ty, tz = toWorld(0, -h / 2 - 0.02, 0)
			out[#out + 1] = P(prefix .. "_trim", "Block", tx, ty, tz, w + 0.08, o.trimH or 0.2, d + 0.08, o.trim, { rot = { rx, ry, rz }, anchor = anchor, cast = false })
			if o.trimNeon then
				local nx, ny, nz = toWorld(0, -h / 2 - 0.02 - (o.trimH or 0.2) * 0.62, 0)
				out[#out + 1] = P(prefix .. "_glow", "Block", nx, ny, nz, w * 0.96, 0.07, d + 0.12, o.trimNeon, { rot = { rx, ry, rz }, anchor = anchor, mat = "Neon", tr = o.trimNeonTr or 0.1, cast = false })
			end
		end
		for i, s in ipairs(o.stars or {}) do
			local sx, sy, sz = toWorld(s[1], s[2], d / 2 + 0.05)
			out[#out + 1] = starDiamond(prefix .. "_star" .. i, sx, sy, sz, s[3], o.starColor or "FFE9A8", { mat = "Neon", depth = 0.06, rot = { rx, ry, rz }, anchor = anchor })
			if o.starsBoth then
				local bx, by, bz = toWorld(s[1], s[2], -d / 2 - 0.05)
				out[#out + 1] = starDiamond(prefix .. "_starB" .. i, bx, by, bz, s[3], o.starColor or "FFE9A8", { mat = "Neon", depth = 0.06, rot = { rx, ry, rz }, anchor = anchor })
			end
		end
		return out
	end

	-- ---------------------------------------------------------------- slot builders: shoes
	local function boots(p)
		local out = {}
		for _, s in ipairs({ -1, 1 }) do
			local tag = s < 0 and "L" or "R"
			local anchor = s < 0 and "footL" or "footR"
			local x = 0.70 * s
			out[#out + 1] = P("toe_" .. tag, "Block", x, 0.34, -0.82, 0.94, 0.46, 0.42, p.toe, { anchor = anchor })
			out[#out + 1] = P("toeTip_" .. tag, "Block", x, 0.30, -1.035, 0.96, 0.18, 0.09, p.toeTip, { anchor = anchor, cast = false })
			out[#out + 1] = P("sole_" .. tag, "Block", x, 0.10, -0.80, 0.96, 0.10, 0.50, p.sole, { anchor = anchor, mat = p.soleMat, tr = p.soleTr, cast = false })
			out[#out + 1] = P("heel_" .. tag, "Block", x, 0.46, 0.80, 0.86, 0.60, 0.20, p.toe, { anchor = anchor })
			out[#out + 1] = P("heelTrim_" .. tag, "Block", x, 0.70, 0.84, 0.88, 0.14, 0.16, p.toeTip, { anchor = anchor, cast = false })
			out[#out + 1] = P("shaft_" .. tag, "Cylinder", x, 0.90, -0.04, 0.62, 1.10, 1.10, p.shaft, { anchor = anchor, rot = { 0, 0, pi / 2 } })
			out[#out + 1] = P("cuff_" .. tag, "Cylinder", x, 1.16, -0.04, 0.16, 1.16, 1.16, p.cuff, { anchor = anchor, rot = { 0, 0, pi / 2 } })
			out[#out + 1] = P("cuffRim_" .. tag, "Cylinder", x, 1.25, -0.04, 0.06, 1.05, 1.05, p.rim, { anchor = anchor, rot = { 0, 0, pi / 2 }, mat = p.rimMat, tr = p.rimTr, cast = false })
			out[#out + 1] = starDiamond("gem_" .. tag, s * 1.17, 1.10, -0.40, p.gemSize or 0.24, p.gem, { mat = "Neon", anchor = anchor })
			if p.star then
				out[#out + 1] = P("spark_" .. tag, "Ball", s * 0.95, 0.70, -0.88, 0.13, 0.13, 0.13, p.star, { anchor = anchor, mat = "Neon", cast = false })
			end
		end
		return out
	end

	local function ankleTrails(p)
		local out = {}
		for _, s in ipairs({ -1, 1 }) do
			local tag = s < 0 and "L" or "R"
			local anchor = s < 0 and "footL" or "footR"
			local x = 0.70 * s
			out[#out + 1] = P("ring_" .. tag, "Cylinder", x, 1.33, -0.04, 0.09, 1.24, 1.24, p.ring, { anchor = anchor, rot = { 0, 0, pi / 2 }, mat = "Neon", tr = 0.1, cast = false })
			out[#out + 1] = P("trail_" .. tag, "Block", x, 1.22, 0.94, 0.14, 0.14, 1.0, p.trail, { anchor = anchor, mat = "Neon", tr = 0.25, cast = false, rot = { rad(16), 0, 0 } })
			out[#out + 1] = P("mote_" .. tag, "Ball", x * 0.9, 1.36, 0.70, 0.16, 0.16, 0.16, p.mote, { anchor = anchor, mat = "Neon", cast = false })
		end
		return out
	end

	-- ---------------------------------------------------------------- slot builders: cape
	local function classicMantle()
		-- The base Blender Body already carries the crimson neck scarf ring (y 1.87..2.61); the
		-- classic cape layer adds the gold hem arc, the side knot and its two hanging ribbon ends.
		local out = {}
		add(out, arcXZ("hem", 0, 2.08, 0, 1.24, rad(212), rad(328), 6, 0.14, 0.15, "FABE59", {}))
		out[#out + 1] = P("knot", "Ball", -1.08, 2.30, -0.92, 0.46, 0.44, 0.42, "F94343")
		out[#out + 1] = starDiamond("clasp", -1.16, 2.30, -1.14, 0.20, "FFD45E", { mat = "Neon" })
		out[#out + 1] = P("ribbonA", "Block", -1.30, 1.74, -1.00, 0.30, 0.92, 0.14, "F94343", { rot = { rad(-10), 0, rad(-20) } })
		out[#out + 1] = P("ribbonB", "Block", -0.94, 1.70, -1.08, 0.32, 0.86, 0.14, "FF5F6E", { rot = { rad(-12), 0, rad(6) } })
		out[#out + 1] = P("ribbonATip", "Block", -1.46, 1.30, -1.08, 0.26, 0.22, 0.12, "FABE59", { rot = { rad(-12), 0, rad(-20) }, mat = "Neon", tr = 0.1, cast = false })
		return out
	end

	local function classicTails()
		local out = {}
		out[#out + 1] = P("tailL1", "Block", -2.02, 2.46, 3.28, 0.52, 0.15, 1.45, "F94343", { anchor = "capeL", rot = { rad(-14), rad(-12), rad(-6) } })
		out[#out + 1] = P("tailL2", "Block", -1.58, 2.74, 3.02, 0.34, 0.12, 0.95, "FF6A76", { anchor = "capeL", rot = { rad(-10), rad(-4), rad(-4) } })
		out[#out + 1] = P("tailLTip", "Block", -2.36, 2.28, 4.02, 0.38, 0.13, 0.62, "FFD45E", { anchor = "capeL", rot = { rad(-18), rad(-18), 0 }, mat = "Neon", tr = 0.08, cast = false })
		out[#out + 1] = P("tailR1", "Block", 0.52, 2.72, 2.86, 0.44, 0.14, 1.25, "F94343", { anchor = "capeR", rot = { rad(-12), rad(16), rad(4) } })
		out[#out + 1] = P("tailRTip", "Block", 0.80, 2.90, 3.42, 0.32, 0.12, 0.52, "FFD45E", { anchor = "capeR", rot = { rad(-16), rad(20), 0 }, mat = "Neon", tr = 0.08, cast = false })
		return out
	end

	local function moonCape()
		local out = {}
		local D, R0, L0 = "131D5E", "22349F", "2E46C2"
		local G, GH, C0 = "F0C14B", "FFD45E", "6FE6FF"
		-- indigo neck wrap hiding the classic crimson scarf ring kept inside the Body mesh group
		add(out, arcXZ("neckWrap", 0, 2.19, 0, 1.08, 0, 2 * pi, 14, 0.24, 0.58, "1B2A7A", {}))
		add(out, arcXZ("neckGold", 0, 2.49, 0, 1.09, rad(206), rad(334), 8, 0.10, 0.08, G, { mat = "Neon", tr = 0.1, cast = false }))
		add(out, arcXZ("neckLower", 0, 1.78, 0, 1.30, 0, 2 * pi, 16, 0.24, 0.24, D, {}))
		-- shoulder mantle caps with gold front trim
		for _, s in ipairs({ -1, 1 }) do
			local tag = s < 0 and "L" or "R"
			out[#out + 1] = P("mantle_" .. tag, "Block", s * 1.20, 2.48, 0.02, 0.98, 0.40, 1.16, R0, { rot = { 0, 0, rad(-12 * s) } })
			out[#out + 1] = P("mantleTrim_" .. tag, "Block", s * 1.34, 2.40, -0.50, 0.90, 0.10, 0.15, G, { rot = { 0, 0, rad(-12 * s) }, cast = false })
		end
		-- main back cape
		add(out, panel("capeMid", 0, 1.30, 1.42, 3.0, 2.35, 0.15, rad(-12), 0, 0, D, {
			trim = G, trimH = 0.20, trimNeon = GH, trimNeonTr = 0.1,
			stars = { { -0.95, 0.55, 0.40 }, { 0.70, 0.15, 0.32 }, { -0.25, -0.45, 0.34 }, { 0.95, -0.62, 0.26 } },
		}))
		-- flared side wings hanging from the shoulders (visible from the front)
		add(out, panel("capeWingL", 2.28, 1.25, 0.62, 1.60, 2.20, 0.15, rad(-10), rad(26), rad(20), R0, {
			trim = G, trimH = 0.20, trimNeon = C0, trimNeonTr = 0.25, starsBoth = true,
			stars = { { -0.30, 0.60, 0.42 }, { 0.28, 0.10, 0.34 }, { -0.22, -0.42, 0.36 }, { 0.36, -0.72, 0.30 } },
		}))
		add(out, panel("capeWingR", -2.20, 1.40, 0.58, 1.30, 2.05, 0.14, rad(-10), rad(-26), rad(-18), D, {
			trim = G, trimH = 0.18, trimNeon = C0, trimNeonTr = 0.25, starsBoth = true,
			stars = { { -0.22, 0.56, 0.36 }, { 0.24, 0.02, 0.30 }, { -0.12, -0.55, 0.34 } },
		}))
		-- inner lining flash
		out[#out + 1] = P("lining", "Block", -0.1, 1.22, 1.20, 2.5, 2.10, 0.09, L0, { rot = { rad(-12), 0, 0 } })
		-- crescent brooch at the collar front
		add(out, crescent("brooch", 0, 2.14, -1.36, 0.26, 80, 0.12, 0.13, GH, { mat = "Neon", tr = 0.05 }))
		out[#out + 1] = P("broochGem", "Ball", 0.04, 2.14, -1.42, 0.13, 0.13, 0.08, C0, { mat = "Neon", cast = false })
		local charms = {
			{ "charmA", 2.95, 0.60, 0.86, 0.46 },
			{ "charmB", -2.98, 0.92, 0.74, 0.40 },
			{ "charmC", 1.52, 1.95, 1.10, 0.30 },
		}
		for i, c in ipairs(charms) do
			local bob = { amp = 0.10, speed = 0.45, phase = i * 0.9 }
			add(out, sparkle(c[1], c[2], c[3], c[4], c[5], GH, { anchor = "root", bob = bob }))
			out[#out + 1] = P(c[1] .. "_chain", "Block", c[2], c[3] + c[5] * 0.62 + 0.30, c[4] - 0.02, 0.055, 0.70, 0.055, G, { anchor = "root", cast = false, bob = bob })
		end
		-- cyan aurora streamers attached to the scarf pivots (flutter with HeroAnim scarf limb)
		out[#out + 1] = P("auroraL", "Block", -1.95, 1.98, 1.30, 0.62, 0.10, 1.5, C0, { mat = "Neon", tr = 0.35, cast = false, anchor = "capeL", rot = { rad(-18), rad(-16), rad(-8) } })
		out[#out + 1] = P("auroraR", "Block", 0.42, 2.22, 1.28, 0.55, 0.10, 1.3, C0, { mat = "Neon", tr = 0.35, cast = false, anchor = "capeR", rot = { rad(-14), rad(14), rad(6) } })
		return out
	end

	local function moonTails()
		local out = {}
		out[#out + 1] = P("tailL1", "Block", -2.42, 1.86, 2.62, 0.56, 0.12, 1.55, "2E43B5", { anchor = "capeL", rot = { rad(-16), rad(-14), rad(-8) } })
		out[#out + 1] = P("tailL2", "Block", -2.72, 1.62, 3.45, 0.42, 0.10, 0.85, "6FE6FF", { anchor = "capeL", mat = "Neon", tr = 0.25, cast = false, rot = { rad(-22), rad(-18), 0 } })
		out[#out + 1] = P("tailR1", "Block", 0.60, 2.28, 2.42, 0.48, 0.12, 1.30, "2E43B5", { anchor = "capeR", rot = { rad(-12), rad(14), rad(6) } })
		out[#out + 1] = P("tailR2", "Block", 0.86, 2.46, 3.02, 0.36, 0.10, 0.75, "6FE6FF", { anchor = "capeR", mat = "Neon", tr = 0.25, cast = false, rot = { rad(-16), rad(18), 0 } })
		local bob1 = { amp = 0.09, speed = 0.5, phase = 0.3 }
		local bob2 = { amp = 0.09, speed = 0.5, phase = 1.4 }
		add(out, sparkle("charmD", -3.05, 1.85, 1.45, 0.32, "FFE9A8", { anchor = "root", bob = bob1 }))
		add(out, sparkle("charmE", 2.15, 1.72, 1.20, 0.30, "FFE9A8", { anchor = "root", bob = bob2 }))
		return out
	end

	-- ---------------------------------------------------------------- slot builders: weapon
	local function clawGlove(p)
		local out = {}
		for _, s in ipairs({ -1, 1 }) do
			local tag = s < 0 and "L" or "R"
			local anchor = s < 0 and "handL" or "handR"
			out[#out + 1] = P("cuff_" .. tag, "Block", s * 1.10, 1.64, -0.08, 0.78, 0.36, 1.0, p.cuff, { anchor = anchor, rot = { 0, 0, rad(-10 * s) } })
			out[#out + 1] = P("cuffTrim_" .. tag, "Block", s * 1.13, 1.62, -0.60, 0.62, 0.15, 0.12, p.cuffTrim, { anchor = anchor, mat = "Neon", tr = 0.1, cast = false, rot = { 0, 0, rad(-10 * s) } })
			out[#out + 1] = starDiamond("knuckle_" .. tag, s * 1.16, 1.34, -0.32, 0.22, p.gem, { mat = "Neon", anchor = anchor })
			for j = -1, 1 do
				local bx = s * (1.14 + j * 0.26)
				local by = 1.06 + (j == 0 and 0.05 or 0)
				local bz = -0.80 - (j == 0 and 0.10 or 0)
				out[#out + 1] = P("claw_" .. tag .. (j + 2), "Block", bx, by, bz, 0.17, 0.17, 1.05, p.claw, { anchor = anchor, mat = "Neon", tr = 0.08, cast = false, rot = { rad(-14), rad(j * 14), 0 } })
				if p.core then
					out[#out + 1] = P("core_" .. tag .. (j + 2), "Block", bx, by + 0.01, bz - 0.04, 0.075, 0.075, 0.95, p.core, { anchor = anchor, mat = "Neon", cast = false, rot = { rad(-14), rad(j * 14), 0 } })
				end
			end
		end
		return out
	end

	-- ---------------------------------------------------------------- slot builders: headgear
	local function moonCirclet()
		local out = {}
		local G, GH, C0 = "F0C14B", "FFD45E", "6FE6FF"
		-- forehead band hugging the head (head front at y 3.80 is z -1.1, half width 1.2)
		add(out, arcXZ("band", 0, 3.80, -0.06, 1.24, rad(204), rad(336), 7, 0.10, 0.12, "E8C15A", {}))
		add(out, crescent("crest", 0, 4.08, -0.97, 0.26, 80, 0.11, 0.11, GH, { mat = "Neon", tr = 0.05 }))
		out[#out + 1] = P("crestGem", "Ball", 0.02, 4.08, -1.02, 0.12, 0.12, 0.08, C0, { mat = "Neon", cast = false })
		out[#out + 1] = starDiamond("pinL", -0.90, 3.88, -0.96, 0.18, GH, { mat = "Neon" })
		out[#out + 1] = starDiamond("pinR", 0.90, 3.88, -0.96, 0.18, GH, { mat = "Neon" })
		out[#out + 1] = starDiamond("pinMid", 0.62, 4.12, -0.82, 0.14, C0, { mat = "Neon" })
		out[#out + 1] = P("earTipL", "Ball", -1.42, 5.72, 0.26, 0.50, 0.95, 0.36, C0, { mat = "Neon", tr = 0.45, cast = false, anchor = "earL", rot = { 0, 0, rad(-14) } })
		out[#out + 1] = P("earTipR", "Ball", 1.42, 5.82, 0.26, 0.50, 0.95, 0.36, C0, { mat = "Neon", tr = 0.45, cast = false, anchor = "earR", rot = { 0, 0, rad(14) } })
		return out
	end

	local function crescentHalo()
		local out = {}
		local bob = { amp = 0.14, speed = 0.55 }
		add(out, arcXZ("halo", 0, 6.95, 0, 1.28, rad(40), rad(320), 10, 0.16, 0.16, "FFD45E", { mat = "Neon", cast = false, anchor = "aura", spin = { speed = 0.7 }, bob = bob }))
		add(out, arcXZ("haloInner", 0, 6.95, 0, 1.05, rad(64), rad(296), 8, 0.10, 0.11, "C65CFF", { mat = "Neon", tr = 0.15, cast = false, anchor = "aura", spin = { speed = 0.95 }, bob = { amp = 0.14, speed = 0.55, phase = 0.6 } }))
		add(out, sparkle("haloStar", 0, 6.95, 1.28, 0.42, "FFE9A8", { anchor = "aura", bob = bob, spin = { speed = 0.7 } }))
		return out
	end

	local function hornCrown(p)
		local out = {}
		-- head top at y 3.9 is x +-0.95, z -0.86..0.50: a snug crown band + forehead gem + side horns
		add(out, arcXZ("crownBand", 0, 3.98, -0.10, 1.08, rad(206), rad(334), 6, 0.24, 0.30, p.base, {}))
		add(out, arcXZ("crownGold", 0, 4.14, -0.10, 1.08, rad(210), rad(330), 6, 0.09, 0.10, p.gold, { mat = "Neon", tr = 0.1, cast = false }))
		out[#out + 1] = starDiamond("crownGem", 0, 4.22, -1.04, 0.32, p.gem, { mat = "Neon" })
		out[#out + 1] = P("crownPeakC", "Block", 0, 4.58, -0.92, 0.24, 0.66, 0.20, p.horn, { rot = { rad(-8), 0, 0 } })
		out[#out + 1] = P("crownPeakCTip", "Block", 0, 4.96, -0.96, 0.16, 0.30, 0.16, p.tip, { mat = "Neon", tr = 0.1, cast = false, rot = { rad(-10), 0, 0 } })
		out[#out + 1] = P("crownPeakL", "Block", -0.50, 4.42, -0.94, 0.22, 0.54, 0.18, p.horn, { rot = { rad(-8), 0, rad(14) } })
		out[#out + 1] = P("crownPeakR", "Block", 0.50, 4.42, -0.94, 0.22, 0.54, 0.18, p.horn, { rot = { rad(-8), 0, rad(-14) } })
		out[#out + 1] = starDiamond("crownPeakLTip", -0.56, 4.72, -0.98, 0.16, p.tip, { mat = "Neon" })
		out[#out + 1] = starDiamond("crownPeakRTip", 0.56, 4.72, -0.98, 0.16, p.tip, { mat = "Neon" })
		for _, s in ipairs({ -1, 1 }) do
			local tag = s < 0 and "L" or "R"
			out[#out + 1] = P("horn" .. tag .. "A", "Block", s * 1.06, 4.34, -0.80, 0.34, 0.92, 0.34, p.horn, { rot = { rad(-10), 0, rad(-14 * s) } })
			out[#out + 1] = P("horn" .. tag .. "Band", "Block", s * 1.12, 4.62, -0.82, 0.38, 0.10, 0.38, p.gold, { rot = { rad(-10), 0, rad(-16 * s) }, cast = false })
			out[#out + 1] = P("horn" .. tag .. "B", "Block", s * 1.30, 5.04, -0.86, 0.26, 0.86, 0.26, p.horn, { rot = { rad(-12), 0, rad(-24 * s) } })
			out[#out + 1] = P("horn" .. tag .. "Tip", "Block", s * 1.48, 5.62, -0.92, 0.18, 0.62, 0.18, p.tip, { mat = "Neon", tr = 0.1, cast = false, rot = { rad(-14), 0, rad(-34 * s) } })
		end
		return out
	end

	-- ---------------------------------------------------------------- slot builders: aura
	local function spiritPartial(p)
		local a = "aura"
		local out = {}
		out[#out + 1] = P("haze", "Ball", -0.15, 4.60, 1.82, 2.35, 2.15, 1.5, p.haze, { anchor = a, tr = 0.62, cast = false })
		out[#out + 1] = P("head", "Ball", -0.15, 4.52, 1.52, 1.78, 1.56, 1.25, p.dark, { anchor = a, tr = 0.06 })
		out[#out + 1] = P("earL", "Ball", -0.86, 5.85, 1.56, 0.66, 1.95, 0.45, p.mid, { anchor = a, rot = { rad(-8), 0, rad(18) } })
		out[#out + 1] = P("earR", "Ball", 0.50, 5.92, 1.58, 0.62, 1.85, 0.43, p.mid, { anchor = a, rot = { rad(-8), 0, rad(-14) } })
		out[#out + 1] = P("earGlowL", "Block", -0.82, 5.82, 1.34, 0.16, 1.15, 0.08, p.eye, { anchor = a, mat = "Neon", tr = 0.35, cast = false, rot = { rad(-8), 0, rad(18) } })
		out[#out + 1] = P("earGlowR", "Block", 0.47, 5.88, 1.36, 0.15, 1.05, 0.08, p.eye, { anchor = a, mat = "Neon", tr = 0.35, cast = false, rot = { rad(-8), 0, rad(-14) } })
		out[#out + 1] = P("eyeL", "Block", -0.50, 4.64, 0.90, 0.44, 0.17, 0.12, p.eye, { anchor = a, mat = "Neon", cast = false, rot = { 0, 0, rad(-20) } })
		out[#out + 1] = P("eyeR", "Block", 0.22, 4.64, 0.90, 0.44, 0.17, 0.12, p.eye, { anchor = a, mat = "Neon", cast = false, rot = { 0, 0, rad(20) } })
		out[#out + 1] = P("eyeGlowL", "Ball", -0.50, 4.64, 0.94, 0.72, 0.5, 0.12, p.eye, { anchor = a, mat = "Neon", tr = 0.6, cast = false })
		out[#out + 1] = P("eyeGlowR", "Ball", 0.22, 4.64, 0.94, 0.72, 0.5, 0.12, p.eye, { anchor = a, mat = "Neon", tr = 0.6, cast = false })
		out[#out + 1] = P("browL", "Block", -0.52, 4.94, 0.94, 0.52, 0.18, 0.14, p.mid, { anchor = a, rot = { 0, 0, rad(-28) } })
		out[#out + 1] = P("browR", "Block", 0.26, 4.94, 0.94, 0.52, 0.18, 0.14, p.mid, { anchor = a, rot = { 0, 0, rad(28) } })
		out[#out + 1] = P("wispL1", "Block", -1.30, 3.78, 1.52, 0.44, 1.2, 0.38, p.mid, { anchor = a, rot = { rad(-14), 0, rad(28) } })
		out[#out + 1] = P("wispL2", "Block", -1.74, 3.22, 1.30, 0.30, 0.78, 0.30, p.dark, { anchor = a, rot = { rad(-12), 0, rad(54) } })
		out[#out + 1] = P("wispR1", "Block", 1.08, 3.88, 1.56, 0.40, 1.1, 0.36, p.mid, { anchor = a, rot = { rad(-14), 0, rad(-30) } })
		out[#out + 1] = P("wispR2", "Block", 1.46, 3.36, 1.34, 0.28, 0.72, 0.28, p.dark, { anchor = a, rot = { rad(-12), 0, rad(-56) } })
		out[#out + 1] = P("wispGlowL", "Block", -1.30, 3.74, 1.31, 0.10, 0.95, 0.06, p.eye, { anchor = a, mat = "Neon", tr = 0.3, cast = false, rot = { rad(-14), 0, rad(28) } })
		out[#out + 1] = P("wispGlowR", "Block", 1.08, 3.84, 1.36, 0.09, 0.86, 0.06, p.eye, { anchor = a, mat = "Neon", tr = 0.3, cast = false, rot = { rad(-14), 0, rad(-30) } })
		return out
	end

	local function shadowStand(p)
		local a = "aura"
		local out = {}
		-- double crimson-violet ring aura (centred on the aura anchor axis so the orbit spin stays centred)
		add(out, arcXZ("ringA", 0, 0.16, 0, 3.05, 0, 2 * pi, 18, 0.16, 0.12, p.ring1, { mat = "Neon", cast = false, anchor = a, spin = { speed = 0.55 } }))
		add(out, arcXZ("ringB", 0, 0.34, 0, 3.65, 0, 2 * pi, 22, 0.13, 0.10, p.ring2, { mat = "Neon", tr = 0.12, cast = false, anchor = a, spin = { speed = -0.4 } }))
		-- hovering smoke, torso, chest core, head, cheeks
		out[#out + 1] = P("haze", "Ball", 0.30, 4.70, 2.65, 4.5, 6.0, 2.4, p.haze, { anchor = a, tr = 0.72, cast = false })
		out[#out + 1] = P("torso", "Ball", 0.30, 4.40, 2.42, 3.3, 4.6, 1.9, p.dark, { anchor = a, tr = 0.04 })
		out[#out + 1] = P("chestCore", "Ball", 0.30, 4.35, 2.14, 1.7, 2.7, 0.8, p.mid, { anchor = a, tr = 0.35, mat = "Neon" })
		out[#out + 1] = P("head", "Ball", 0.10, 6.60, 1.92, 2.8, 2.4, 1.9, p.mid, { anchor = a, tr = 0.04 })
		out[#out + 1] = P("cheekL", "Ball", -1.16, 6.25, 1.82, 0.95, 1.15, 0.95, p.mid, { anchor = a })
		out[#out + 1] = P("cheekR", "Ball", 1.36, 6.25, 1.82, 0.95, 1.15, 0.95, p.mid, { anchor = a })
		-- towering ears
		out[#out + 1] = P("earL", "Ball", -1.02, 9.10, 1.98, 1.0, 3.55, 0.64, p.dark, { anchor = a, rot = { rad(-8), 0, rad(12) } })
		out[#out + 1] = P("earR", "Ball", 1.14, 8.88, 2.02, 0.95, 3.30, 0.62, p.dark, { anchor = a, rot = { rad(-8), 0, rad(-14) } })
		out[#out + 1] = P("earGlowL", "Block", -1.0, 9.02, 1.62, 0.34, 2.2, 0.12, p.light, { anchor = a, mat = "Neon", tr = 0.4, cast = false, rot = { rad(-8), 0, rad(12) } })
		out[#out + 1] = P("earGlowR", "Block", 1.12, 8.82, 1.66, 0.30, 2.0, 0.12, p.light, { anchor = a, mat = "Neon", tr = 0.4, cast = false, rot = { rad(-8), 0, rad(-14) } })
		-- angry brows + neon eyes with halos
		out[#out + 1] = P("browL", "Block", -0.32, 7.06, 1.02, 0.86, 0.22, 0.16, p.dark, { anchor = a, rot = { 0, 0, rad(-24) } })
		out[#out + 1] = P("browR", "Block", 0.56, 7.06, 1.02, 0.86, 0.22, 0.16, p.dark, { anchor = a, rot = { 0, 0, rad(24) } })
		out[#out + 1] = P("eyeL", "Block", -0.60, 6.74, 0.94, 0.76, 0.30, 0.16, p.eye, { anchor = a, mat = "Neon", cast = false, rot = { 0, 0, rad(-22) } })
		out[#out + 1] = P("eyeR", "Block", 0.82, 6.74, 0.94, 0.76, 0.30, 0.16, p.eye, { anchor = a, mat = "Neon", cast = false, rot = { 0, 0, rad(22) } })
		out[#out + 1] = P("eyeHaloL", "Ball", -0.60, 6.74, 1.01, 1.15, 0.66, 0.10, p.eyeHot, { anchor = a, mat = "Neon", tr = 0.62, cast = false })
		out[#out + 1] = P("eyeHaloR", "Ball", 0.82, 6.74, 1.01, 1.15, 0.66, 0.10, p.eyeHot, { anchor = a, mat = "Neon", tr = 0.62, cast = false })
		-- grin with fangs
		out[#out + 1] = P("mouth", "Block", 0.12, 6.02, 1.02, 1.55, 0.52, 0.16, "12061F", { anchor = a, rot = { 0, 0, rad(-4) } })
		for i, fx in ipairs({ -0.44, -0.14, 0.20, 0.52 }) do
			out[#out + 1] = P("fangU" .. i, "Block", fx, 5.88 + (i % 2) * 0.03, 0.94, 0.17, 0.36, 0.10, p.fang, { anchor = a, mat = "Neon", tr = 0.05, cast = false, rot = { 0, 0, rad(8) } })
			out[#out + 1] = P("fangD" .. i, "Block", fx + 0.12, 6.17, 0.94, 0.16, 0.32, 0.10, p.fang, { anchor = a, mat = "Neon", tr = 0.05, cast = false, rot = { 0, 0, rad(-8) } })
		end
		-- sweeping dark-purple claws (three per side, curling toward the viewer)
		local claws = {
			{ "L1", { { -2.20, 5.55, 1.90, 0.66, 1.60, 0.54, 24, -22 }, { -2.92, 5.05, 1.36, 0.56, 1.42, 0.47, 46, -38 }, { -3.40, 4.40, 0.74, 0.46, 1.26, 0.40, 66, -58 } }, { -3.62, 3.78, 0.10, 0.34, 0.95, 0.30, 84, -78 }, p.eye, 0.1 },
			{ "L2", { { -2.55, 4.65, 1.76, 0.58, 1.45, 0.48, 40, -30 }, { -3.08, 4.10, 1.16, 0.48, 1.28, 0.42, 62, -48 } }, { -3.42, 3.42, 0.54, 0.38, 1.05, 0.34, 82, -70 }, p.mid, 0.15 },
			{ "L3", { { -2.42, 3.72, 1.66, 0.50, 1.25, 0.42, 56, -34 }, { -2.86, 3.18, 1.10, 0.42, 1.08, 0.36, 76, -52 } }, { -3.10, 2.55, 0.54, 0.32, 0.88, 0.30, 94, -74 }, p.mid, 0.15 },
			{ "R1", { { 2.32, 5.68, 1.86, 0.64, 1.54, 0.52, -26, -22 }, { 3.02, 5.20, 1.34, 0.54, 1.36, 0.45, -48, -38 }, { 3.50, 4.55, 0.72, 0.44, 1.20, 0.38, -68, -58 } }, { 3.70, 3.96, 0.10, 0.32, 0.90, 0.28, -86, -78 }, p.eye, 0.1 },
			{ "R2", { { 2.70, 4.78, 1.74, 0.56, 1.40, 0.46, -42, -30 }, { 3.22, 4.24, 1.14, 0.46, 1.22, 0.40, -64, -48 } }, { 3.56, 3.58, 0.54, 0.36, 1.02, 0.32, -84, -70 }, p.mid, 0.15 },
			{ "R3", { { 2.55, 3.86, 1.62, 0.48, 1.20, 0.40, -58, -34 }, { 2.96, 3.32, 1.06, 0.40, 1.02, 0.34, -78, -52 } }, { 3.20, 2.70, 0.54, 0.30, 0.84, 0.28, -96, -74 }, p.mid, 0.15 },
		}
		for _, cl in ipairs(claws) do
			local id, mids, tip, tipColor, tipTr = cl[1], cl[2], cl[3], cl[4], cl[5]
			for j, seg in ipairs(mids) do
				out[#out + 1] = P("claw" .. id .. "_" .. j, "Block", seg[1], seg[2], seg[3], seg[4], seg[5], seg[6], p.mid, { anchor = a, rot = { rad(seg[8]), 0, rad(seg[7]) } })
			end
			out[#out + 1] = P("claw" .. id .. "_tip", "Block", tip[1], tip[2], tip[3], tip[4], tip[5], tip[6], tipColor, { anchor = a, rot = { rad(tip[8]), 0, rad(tip[7]) }, mat = "Neon", tr = tipTr, cast = false })
		end
		-- smoke wisps around the base
		out[#out + 1] = P("smokeL", "Block", -2.90, 1.50, 2.05, 0.5, 1.9, 0.4, p.haze, { anchor = a, rot = { 0, 0, rad(22) }, tr = 0.4, cast = false })
		out[#out + 1] = P("smokeR", "Block", 3.00, 1.60, 2.10, 0.5, 1.9, 0.4, p.haze, { anchor = a, rot = { 0, 0, rad(-20) }, tr = 0.4, cast = false })
		out[#out + 1] = P("smokeBL", "Block", -1.60, 0.90, 2.65, 0.6, 1.5, 0.45, p.haze, { anchor = a, rot = { 0, 0, rad(10) }, tr = 0.45, cast = false })
		out[#out + 1] = P("smokeBR", "Block", 1.90, 1.00, 2.65, 0.6, 1.5, 0.45, p.haze, { anchor = a, rot = { 0, 0, rad(-12) }, tr = 0.45, cast = false })
		out[#out + 1] = P("smokeC", "Block", 0.30, 0.80, 2.75, 0.7, 1.4, 0.45, p.haze, { anchor = a, rot = { 0, 0, rad(4) }, tr = 0.5, cast = false })
		return out
	end

	-- ---------------------------------------------------------------- palettes
	local P_CLASSIC_BOOT = { toe = "FFF3EE", toeTip = "DD263A", sole = "DD263A", shaft = "FFF3EE", cuff = "DD263A", rim = "FABE59", gem = "FFD45E", gemSize = 0.24 }
	local P_MOON_BOOT = { toe = "E8EEFA", toeTip = "F0C14B", sole = "6FE6FF", soleMat = "Neon", soleTr = 0.15, shaft = "D6E4FF", cuff = "B9CEFF", rim = "F0C14B", gem = "6FE6FF", star = "7FEFFF" }
	local P_CLASSIC_TRAIL = { ring = "FF5F73", trail = "FF6E82", mote = "FFD45E" }
	local P_MOON_TRAIL = { ring = "6FE6FF", trail = "7FEFFF", mote = "FFE9A8" }
	local P_CLASSIC_CLAW = { cuff = "3A2233", cuffTrim = "FF4354", claw = "FF3B5C", core = "FFF1F0", gem = "FFD45E" }
	local P_MOON_CLAW = { cuff = "24379E", cuffTrim = "6FE6FF", claw = "B9CEFF", core = "6FE6FF", gem = "FFD45E" }
	local P_CLASSIC_CROWN = { base = "2B1046", horn = "8A55E8", tip = "FF4FD8", gem = "FF4FD8", gold = "FFD45E" }
	local P_MOON_CROWN = { base = "142059", horn = "4E86F0", tip = "5FE8FF", gem = "5FE8FF", gold = "FFD45E" }
	local P_CLASSIC_AURA = { dark = "2B1046", mid = "3B1A66", haze = "5A1E86", light = "7A2CC0", eye = "FF2FD0", eyeHot = "FF8AE8", fang = "FFF1F8", ring1 = "FF2E63", ring2 = "A45CFF" }
	local P_MOON_AURA = { dark = "142059", mid = "1C2D7A", haze = "2B44A8", light = "3D6BE0", eye = "5FE8FF", eyeHot = "B8FAFF", fang = "F2FBFF", ring1 = "5F8DFF", ring2 = "8CEBFF" }

	-- ---------------------------------------------------------------- hero definition
	local function buildSchema()
		local tint = { 0.62, 0.40, 0.84 }
		local ultGroups = {}
		for _, g in ipairs({ "Body", "EarL", "EarR", "ArmL", "ArmR", "FootL", "FootR", "ScarfL", "ScarfR" }) do
			ultGroups[g] = { tint = tint }
		end
		return {
			name = "RUBIT", title = "루빗", rig = "Blender",
			skins = { "classic", "moonlight" }, defaultSkin = "classic",
			anchors = {
				root = { joint = { 0, 0, 0 }, limb = "root" },
				head = { joint = { 0, 3.55, -0.10 }, limb = "root" },
				earL = { joint = { -0.68, 3.98, -0.08 }, limb = "earL", sign = -1 },
				earR = { joint = { 0.68, 3.98, -0.08 }, limb = "earR", sign = 1 },
				handL = { joint = { -0.91, 2.00, -0.01 }, limb = "armL", sign = -1 },
				handR = { joint = { 0.91, 2.00, -0.01 }, limb = "armR", sign = 1 },
				footL = { joint = { -0.68, 0.90, -0.04 }, limb = "footL", sign = -1 },
				footR = { joint = { 0.68, 0.90, -0.04 }, limb = "footR", sign = 1 },
				capeL = { joint = { -0.73, 2.15, 0.55 }, limb = "scarfL", sign = -1 },
				capeR = { joint = { -0.66, 2.12, 0.53 }, limb = "scarfR", sign = 1 },
				aura = { joint = { 0, 0, 0 }, limb = "root" },
			},
			body = {
				rig = "Blender",
				height = 6.35,
				groups = { "Body", "EarL", "EarR", "ArmL", "ArmR", "FootL", "FootR", "ScarfL", "ScarfR" },
				bounds = {
					Body = { min = { -1.72, 0.29, -1.44 }, max = { 1.72, 4.23, 1.45 } },
					EarL = { min = { -1.94, 3.86, -0.25 }, max = { -0.51, 6.18, 0.62 } },
					EarR = { min = { 0.51, 3.86, -0.22 }, max = { 1.94, 6.38, 0.69 } },
					ArmL = { min = { -1.64, 1.05, -0.77 }, max = { -0.56, 2.40, 0.37 } },
					ArmR = { min = { 0.56, 1.05, -0.77 }, max = { 1.64, 2.40, 0.37 } },
					FootL = { min = { -1.23, 0.03, -0.96 }, max = { -0.21, 1.30, 0.72 } },
					FootR = { min = { 0.21, 0.03, -0.96 }, max = { 1.23, 1.30, 0.72 } },
					ScarfL = { min = { -2.21, 1.93, 0.53 }, max = { -0.28, 3.24, 3.09 } },
					ScarfR = { min = { -0.87, 2.15, 0.53 }, max = { 0.82, 3.05, 2.68 } },
				},
			},
			layers = {
				body = {},
				shoes = {
					{ id = "classic_starter_boots", slot = "shoes", skin = "classic", minStage = 1, parts = boots(P_CLASSIC_BOOT) },
					{ id = "classic_ankle_trails", slot = "shoes", skin = "classic", minStage = 5, parts = ankleTrails(P_CLASSIC_TRAIL) },
					{ id = "moon_starlight_boots", slot = "shoes", skin = "moonlight", minStage = 1, parts = boots(P_MOON_BOOT) },
					{ id = "moon_ankle_trails", slot = "shoes", skin = "moonlight", minStage = 5, parts = ankleTrails(P_MOON_TRAIL) },
				},
				cape = {
					{ id = "classic_scarf_mantle", slot = "cape", skin = "classic", minStage = 1, parts = classicMantle() },
					{ id = "classic_scarf_tails", slot = "cape", skin = "classic", minStage = 5, parts = classicTails() },
					{ id = "moon_crescent_cape", slot = "cape", skin = "moonlight", minStage = 1, parts = moonCape() },
					{ id = "moon_cape_tails", slot = "cape", skin = "moonlight", minStage = 5, parts = moonTails() },
				},
				weapon = {
					{ id = "classic_claw_gloves", slot = "weapon", skin = "classic", minStage = 5, parts = clawGlove(P_CLASSIC_CLAW) },
					{ id = "moon_claw_gloves", slot = "weapon", skin = "moonlight", minStage = 5, parts = clawGlove(P_MOON_CLAW) },
				},
				headgear = {
					{ id = "moon_circlet", slot = "headgear", skin = "moonlight", minStage = 1, parts = moonCirclet() },
					{ id = "crescent_halo", slot = "headgear", minStage = 9, maxStage = 9, parts = crescentHalo() },
					{ id = "classic_horned_crown", slot = "headgear", skin = "classic", minStage = "ult", parts = hornCrown(P_CLASSIC_CROWN) },
					{ id = "moon_horned_crown", slot = "headgear", skin = "moonlight", minStage = "ult", parts = hornCrown(P_MOON_CROWN) },
				},
				aura = {
					{ id = "classic_shadow_spirit", slot = "aura", skin = "classic", minStage = 9, maxStage = 9, parts = spiritPartial(P_CLASSIC_AURA) },
					{ id = "moon_shadow_spirit", slot = "aura", skin = "moonlight", minStage = 9, maxStage = 9, parts = spiritPartial(P_MOON_AURA) },
					{ id = "classic_shadow_stand", slot = "aura", skin = "classic", minStage = "ult", parts = shadowStand(P_CLASSIC_AURA) },
					{ id = "moon_shadow_stand", slot = "aura", skin = "moonlight", minStage = "ult", parts = shadowStand(P_MOON_AURA) },
				},
			},
			bodyOverrides = {
				{ id = "moon_scarf_and_ears", skin = "moonlight", groups = {
					ScarfL = { hide = true }, ScarfR = { hide = true },
					EarL = { tint = { 0.70, 0.92, 1.0 } }, EarR = { tint = { 0.70, 0.92, 1.0 } },
				} },
				{ id = "ult_violet_awakening", skin = "classic", stage = "ult", groups = ultGroups },
			},
		}
	end

	RubitLayers.schema = buildSchema()

	function RubitLayers.resolve(options)
		return HL.resolve(RubitLayers.schema, options)
	end

	-- Charge 0..100 -> evolution stage; an active ultimate always shows the ULT stage.
	function RubitLayers.stageForCharge(charge, ult)
		if ult then
			return "ult"
		end
		local c = tonumber(charge) or 0
		if c >= 67 then
			return 9
		elseif c >= 34 then
			return 5
		end
		return 1
	end

	-- ================================================================ runtime (Roblox parts)
	local function createPart(spec, scale)
		local part = I.new("Part")
		part.Name = spec.id
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Material = E.Material[spec.mat] or E.Material.SmoothPlastic
		part.Color = K.fromHex(spec.color)
		part.Transparency = spec.tr or 0
		part.CastShadow = spec.cast == true
		part.TopSurface = E.SurfaceType.Smooth
		part.BottomSurface = E.SurfaceType.Smooth
		local sx, sy, sz = spec.size[1] * scale, spec.size[2] * scale, spec.size[3] * scale
		part.Size = V.new(sx, sy, sz)
		if spec.shape == "Ball" then
			part.Shape = E.PartType.Ball
			if sx ~= sy or sx ~= sz then
				-- explicit ellipsoid, same trick as Arena.part
				local mesh = I.new("SpecialMesh")
				mesh.MeshType = E.MeshType.Sphere
				mesh.Parent = part
			end
		elseif spec.shape == "Cylinder" then
			part.Shape = E.PartType.Cylinder
		else
			part.Shape = E.PartType.Block
		end
		return part
	end

	local function limbAngles(anchor, t, moving, punch, limb)
		local key = anchor.limb
		if key == "root" then
			return 0, 0
		end
		if limb then
			local bend = limb[key] or 0
			local roll = 0
			if key == "earL" then
				roll = limb.earRollL or 0
			elseif key == "earR" then
				roll = limb.earRollR or 0
			elseif key == "armL" then
				roll = limb.armRollL or 0
			elseif key == "armR" then
				roll = limb.armRollR or 0
			elseif key == "scarfL" then
				roll = limb.scarfRollL or 0
			elseif key == "scarfR" then
				roll = limb.scarfRollR or 0
			end
			return bend, roll
		end
		-- legacy idle/run fallback identical to RubitVisual.pose without a HeroAnim pose
		local sign = anchor.sign or 1
		local phase = t * 10
		local step = moving and sin(phase) * 0.44 or 0
		local squash = sin(t * 4) * 0.046
		if key == "earL" or key == "earR" then
			local bend = squash + (moving and sin(phase + sign * 0.76) * 0.15 or 0) + 0.17 * punch
			return bend, sin(t * 4 + sign) * 0.055
		elseif key == "armL" or key == "armR" then
			local bend = sign * step - (sign < 0 and 0.66 or 0.38) * punch
			return bend, 0.10 * sign * punch
		elseif key == "footL" or key == "footR" then
			return -sign * step, 0
		elseif key == "scarfL" or key == "scarfR" then
			local bend = sin(t * (moving and 9 or 4) + sign) * 0.16 + punch * 0.13
			return bend, sin(t * 5 + sign) * 0.07
		end
		return 0, 0
	end

	-- Creates the layer runtime on one actor model. meshes = RubitVisual.install rows (optional),
	-- scale = model scale (S.roles.RUBIT.scale * 0.95), base = initial root CFrame,
	-- opts = optional { skin, stage } to build straight into that outfit.
	function RubitLayers.install(model, meshes, scale, base, opts)
		local st = {
			model = model, scale = tonumber(scale) or 1, base = base or C.new(),
			anchors = RubitLayers.schema.anchors, rows = {}, folder = nil,
			meshParts = {}, saved = {}, sig = nil, skin = nil, stage = nil, resolved = nil,
		}
		if type(meshes) == "table" then
			for _, row in ipairs(meshes) do
				local part = row and (row.part or row)
				if part and type(part.Name) == "string" and part.Name ~= "" then
					st.meshParts[part.Name] = part
				end
			end
		end
		opts = type(opts) == "table" and opts or {}
		RubitLayers.apply(st, opts.skin or RubitLayers.DEFAULT_SKIN, opts.stage or 1)
		return st
	end

	local function restoreGroup(st, group)
		local save = st.saved[group]
		local part = st.meshParts[group]
		if save and part then
			part.Transparency = save.Transparency
			part.Color = save.Color
		end
		st.saved[group] = nil
	end

	local function applyBodyOverrides(st, overrides)
		for group in pairs(st.saved) do
			if overrides[group] == nil then
				restoreGroup(st, group)
			end
		end
		for group, ov in pairs(overrides) do
			local part = st.meshParts[group]
			if part then
				if not st.saved[group] then
					st.saved[group] = { Transparency = part.Transparency, Color = part.Color }
				end
				local save = st.saved[group]
				if ov.hide then
					part.Transparency = 1
				elseif ov.transparency ~= nil then
					part.Transparency = 1 - (1 - (save.Transparency or 0)) * (1 - ov.transparency)
				else
					part.Transparency = save.Transparency
				end
				if ov.tint then
					part.Color = K.new(ov.tint[1], ov.tint[2], ov.tint[3])
				else
					part.Color = save.Color
				end
			end
		end
	end

	local function clearFolder(st)
		if st.folder then
			st.folder:Destroy()
			st.folder = nil
		end
		st.rows = {}
		st.sig = nil
	end

	-- Rebuilds the layered parts when skin/stage changes; no-op when the signature is unchanged.
	-- Returns the resolved outfit table.
	function RubitLayers.apply(st, skin, stage)
		local res = RubitLayers.resolve({ skin = skin, stage = stage })
		local sig = res.skin .. "|" .. tostring(res.stage)
		if st.sig == sig then
			return st.resolved
		end
		clearFolder(st)
		local folder = I.new("Folder")
		folder.Name = "HeroLayers"
		folder.Parent = st.model
		st.folder = folder
		for _, spec in ipairs(res.parts) do
			local part = createPart(spec, st.scale)
			part.Parent = folder
			st.rows[#st.rows + 1] = { part = part, spec = spec, anchor = st.anchors[spec.anchor] }
		end
		applyBodyOverrides(st, res.bodyOverrides)
		st.sig = sig
		st.skin = res.skin
		st.stage = res.stage
		st.resolved = res
		RubitLayers.pose(st, st.base, st.scale, 0, false, 0, nil)
		return res
	end

	-- Moves every layered part with the same joint math as RubitVisual.pose (plus orbit spin/bob).
	function RubitLayers.pose(st, base, scale, t, moving, punch, pose)
		if not st or not st.rows then
			return
		end
		scale = tonumber(scale) or st.scale or 1
		t = type(t) == "number" and t or 0
		punch = tonumber(punch) or 0
		local sx, sy = scale, scale
		if type(pose) == "table" then
			sx = scale * (pose.sx or 1)
			sy = scale * (pose.sy or 1)
		end
		local limb = type(pose) == "table" and type(pose.limb) == "table" and pose.limb or nil
		for _, row in ipairs(st.rows) do
			local spec = row.spec
			local anchor = row.anchor
			local jx, jy, jz = anchor.joint[1], anchor.joint[2], anchor.joint[3]
			local bend, roll = limbAngles(anchor, t, moving, punch, limb)
			local dx = spec.pos[1] - jx
			local dy = spec.pos[2] - jy
			local dz = spec.pos[3] - jz
			local bobY = 0
			if spec.bob then
				local speed = spec.bob.speed or spec.bob.hz or 0
				bobY = (spec.bob.amp or 0) * sin(t * speed * 2 * pi + (spec.bob.phase or 0)) * scale
			end
			local spinY = 0
			if spec.spin then
				spinY = (spec.spin.speed or 0) * t
			end
			local localRot = C.Angles(spec.rot[1], spec.rot[2], spec.rot[3])
			row.part.CFrame = base
				* C.new(jx * sx, jy * sy, jz * sx)
				* C.Angles(bend, 0, roll)
				* C.Angles(0, spinY, 0)
				* C.new(dx * sx, dy * sy + bobY, dz * sx)
				* localRot
		end
	end

	-- Destroys every layered part and restores the base rig groups exactly as installed.
	function RubitLayers.clear(st)
		if not st then
			return
		end
		clearFolder(st)
		for group in pairs(st.saved) do
			restoreGroup(st, group)
		end
		st.skin = nil
		st.stage = nil
		st.resolved = nil
	end

	function RubitLayers.summary(st)
		local counts = {}
		for _, row in ipairs(st.rows or {}) do
			local slot = row.spec.slot
			counts[slot] = (counts[slot] or 0) + 1
		end
		local overrides = {}
		for group, save in pairs(st.saved or {}) do
			overrides[group] = { transparency = save.Transparency, tint = { save.Color.R, save.Color.G, save.Color.B } }
		end
		return { skin = st.skin, stage = st.stage, parts = #(st.rows or {}), slots = counts, overrides = overrides }
	end

	return RubitLayers
end

return factory
