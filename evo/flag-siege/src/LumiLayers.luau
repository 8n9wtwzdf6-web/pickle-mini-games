-- EVO v8 LumiLayers — LUMI (빛모아 / Mesh41 LUMION celestial light bird) adopts the HeroLayers
-- modular layered blueprint (same contract as RUBIT in v7 and BASTION in v8).
--
-- Factory: local LumiLayers = require("./LumiLayers")(R, HeroLayers)
--   R = { Vector3, CFrame, Instance, Enum, Color3 } (@lune/roblox in tests, Roblox globals in game)
--   HeroLayers = the shared contract module (defaults to ./HeroLayers when omitted).
--
-- LUMI's base body is the single baked Blender MeshPart (Mesh41 LUMION, normalised to 10 studs tall
-- at model scale 1, bottom grounded at y 0, facing -Z: round white head with amber eyes + gold beak,
-- a gold halo ring behind the head, wide gold/cyan/teal wings swept up-out to x +-7.35, a cyan chest
-- star, a long white tail spike reaching the ground and no legs — the bird hovers with HeroAnim
-- hover 0.62). A single MeshPart has no per-limb pivots, so every anchor carries limb = "root": the
-- layered outfit follows the actor basis (HeroAnim hover, glide roll, squash/stretch, lean) exactly
-- like the MeshPart does, while each anchor still records the real body landmark joint.
--
-- Slots: body (the MeshPart) + shoes, cape, weapon, headgear, aura (this file).
-- Skins: classic (빛모아 기본), aurora (오로라 빛모아).
-- Stages: 1 (Lv.1) -> 5 (Lv.5) -> 9 (Lv.9) -> "ult" (ULT 각성).
--   Lv.1  dainty ivory-and-gold ankle rings (shoes) + subtle sky-blue ribbon stole (cape)
--   Lv.5  shimmering outer wing tips + crystal-tipped winged staff wand (weapon) + anklet trails (shoes)
--         + flowing stole streamers (cape)
--   Lv.9  golden crescent-sun crown crest (headgear) + hovering mini feather sprites (aura)
--   ULT   radiant golden-cyan mandala halo behind shoulders + deep-sapphire/indigo contrast aura rings
--         + radiant aurora wing trail (cape) + sun-moon crown (headgear) + staff radiance (weapon)
local function factory(R, HeroLayers)
	local HL = HeroLayers
	if not HL then
		HL = require("./HeroLayers")
	end
	local V, C, I, E, K = R.Vector3, R.CFrame, R.Instance, R.Enum, R.Color3
	local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
	-- Mesh41 LUMION's Blender pivot sits 0.5503 studs behind the actor origin along Z: BlenderAssets
	-- centres the MeshPart (+cz*scale CFrame) while a vertex lands at v*scale in actor space, so every
	-- primitive below is authored against the centred mesh profile and shifted by ZOFF here.
	local ZOFF = -0.5503

	local LumiLayers = {}
	LumiLayers.VERSION = "8.0"
	LumiLayers.NAME = "LUMI"
	LumiLayers.SKINS = { "classic", "aurora" }
	LumiLayers.DEFAULT_SKIN = "classic"

	local function add(out, list)
		for _, q in ipairs(list) do
			out[#out + 1] = q
		end
		return out
	end

	-- ---------------------------------------------------------------- primitive spec helpers
	local function P(id, shape, x, y, z, sx, sy, sz, color, o)
		o = o or {}
		local mat = o.mat or "SmoothPlastic"
		local cast = o.cast
		if cast == nil then
			cast = mat == "SmoothPlastic"
		end
		return {
			id = id, shape = shape, pos = { x, y, z + ZOFF }, size = { sx, sy, sz },
			rot = o.rot or { 0, 0, 0 }, color = color, mat = mat, tr = o.tr or 0, cast = cast,
			anchor = o.anchor or "root", spin = o.spin, bob = o.bob,
		}
	end

	local function starDiamond(id, x, y, z, s, color, o)
		o = o or {}
		local r = o.rot or { 0, 0, 0 }
		return P(id, "Block", x, y, z, s * 0.7071, s * 0.7071, o.depth or 0.09, color, {
			rot = { r[1], r[2], r[3] + pi / 4 }, mat = o.mat or "Neon", tr = o.tr, cast = false,
			anchor = o.anchor or "root", bob = o.bob, spin = o.spin,
		})
	end

	-- Horizontal ring/arc in the XZ plane (angle 0 = +X, 90 = +Z back, 270 = -Z front).
	local function arcXZ(prefix, cx, cy, cz, r, a0, a1, n, thickness, height, color, o)
		o = o or {}
		local out = {}
		local step = (a1 - a0) / n
		local seg = 2 * r * math.tan(math.abs(step) / 2) * 1.08
		for i = 1, n do
			local a = a0 + (i - 0.5) * step
			out[#out + 1] = P(prefix .. "_" .. i, "Block", cx + cos(a) * r, cy, cz + sin(a) * r, seg, height, thickness, color, {
				rot = { 0, -(a + pi / 2), 0 }, mat = o.mat, tr = o.tr, cast = o.cast, anchor = o.anchor, spin = o.spin, bob = o.bob,
			})
		end
		return out
	end

	-- Vertical ring/arc in the XY plane facing the camera (crowns, crescents, mandala wheel).
	local function arcXY(prefix, cx, cy, cz, r, a0, a1, n, thickness, depth, color, o)
		o = o or {}
		local out = {}
		local step = (a1 - a0) / n
		local seg = 2 * r * math.tan(math.abs(step) / 2) * 1.08
		for i = 1, n do
			local a = a0 + (i - 0.5) * step
			out[#out + 1] = P(prefix .. "_" .. i, "Block", cx + cos(a) * r, cy + sin(a) * r, cz, seg, thickness, depth, color, {
				rot = { 0, 0, a + pi / 2 }, mat = o.mat, tr = o.tr, cast = o.cast, anchor = o.anchor, bob = o.bob,
			})
		end
		return out
	end

	-- ---------------------------------------------------------------- slot builders: shoes
	local function ankleRings(p)
		local out = {}
		for _, s in ipairs({ -1, 1 }) do
			local tag = s < 0 and "L" or "R"
			local anchor = s < 0 and "footL" or "footR"
			local x, y, z = 0.58 * s, 0.94, 0.44
			add(out, arcXZ("ring" .. tag, x, y, z, 0.40, 0, 2 * pi, 8, 0.14, 0.17, p.ivory, { anchor = anchor }))
			add(out, arcXZ("ringGold" .. tag, x, y, z, 0.29, 0, 2 * pi, 4, 0.09, 0.12, p.gold, { mat = "Neon", tr = 0.08, cast = false, anchor = anchor }))
			out[#out + 1] = starDiamond("ankletGem" .. tag, x, y - 0.02, z - 0.45, 0.22, p.goldHot, { mat = "Neon", anchor = anchor })
			out[#out + 1] = P("tasselA" .. tag, "Block", x, y - 0.30, z - 0.40, 0.10, 0.32, 0.07, p.ivory, { anchor = anchor, rot = { 0, 0, rad(14) } })
			out[#out + 1] = P("tasselB" .. tag, "Block", x + 0.14 * s, y - 0.26, z - 0.36, 0.08, 0.24, 0.07, p.gold, { anchor = anchor, rot = { 0, 0, rad(-10) } })
		end
		return out
	end

	local function ankletTrails(p)
		local out = {}
		for _, s in ipairs({ -1, 1 }) do
			local tag = s < 0 and "L" or "R"
			local anchor = s < 0 and "footL" or "footR"
			local x = 0.58 * s
			out[#out + 1] = P("trail" .. tag, "Block", x, 0.80, 1.02, 0.10, 0.10, 0.86, p.glow, { anchor = anchor, mat = "Neon", tr = 0.25, cast = false, rot = { rad(26), 0, 0 } })
			out[#out + 1] = P("mote" .. tag, "Ball", x * 1.15, 0.86, 1.32, 0.15, 0.15, 0.15, p.star, { anchor = anchor, mat = "Neon", cast = false })
			out[#out + 1] = starDiamond("trailStarA" .. tag, x + 0.26 * s, 1.22, 0.05, 0.18, p.star, { mat = "Neon", anchor = anchor })
			out[#out + 1] = starDiamond("trailStarB" .. tag, x - 0.22 * s, 0.66, 0.30, 0.15, p.glow, { mat = "Neon", anchor = anchor })
		end
		return out
	end

	local function radiantAnklets(p)
		local out = {}
		for _, s in ipairs({ -1, 1 }) do
			local tag = s < 0 and "L" or "R"
			local anchor = s < 0 and "footL" or "footR"
			local x = 0.58 * s
			out[#out + 1] = P("plumeA" .. tag, "Block", x + 0.46 * s, 1.06, 0.42, 0.42, 0.14, 0.09, p.ivory, { anchor = anchor, rot = { 0, 0, rad(34 * s) } })
			out[#out + 1] = P("plumeB" .. tag, "Block", x + 0.62 * s, 1.24, 0.42, 0.36, 0.12, 0.08, p.goldHot, { anchor = anchor, mat = "Neon", tr = 0.05, cast = false, rot = { 0, 0, rad(46 * s) } })
			out[#out + 1] = starDiamond("haloStar" .. tag, x, 1.38, 0.06, 0.24, p.star, { mat = "Neon", anchor = anchor })
		end
		return out
	end

	-- ---------------------------------------------------------------- slot builders: cape
	local function skyStole(p)
		-- subtle sky-blue ribbon stole: collar band below the beak + two short stole ends hanging down
		-- the chest either side of the chest star, gold fringe and star embroidery
		local out = {}
		add(out, arcXZ("stole", 0, 5.86, 0.10, 1.26, rad(205), rad(335), 8, 0.24, 0.26, p.ribbon, {}))
		add(out, arcXZ("stoleGold", 0, 5.76, 0.10, 1.28, rad(216), rad(324), 5, 0.08, 0.09, p.gold, { mat = "Neon", tr = 0.10, cast = false }))
		out[#out + 1] = starDiamond("stoleClasp", 0, 5.62, -1.19, 0.30, p.goldHot, { mat = "Neon" })
		for _, s in ipairs({ -1, 1 }) do
			local tag = s < 0 and "L" or "R"
			local x = 0.80 * s
			out[#out + 1] = P("end" .. tag, "Block", x, 5.02, -0.72, 0.40, 1.36, 0.11, (s < 0) and p.ribbon or p.ribbonLight, { rot = { rad(-6), 0, rad(-8 * s) } })
			out[#out + 1] = P("endTrim" .. tag, "Block", x + 0.10 * s, 4.36, -0.68, 0.42, 0.16, 0.13, p.gold, { rot = { rad(-6), 0, rad(-8 * s) }, cast = false })
			out[#out + 1] = starDiamond("endStar" .. tag, x, 5.04, -0.80, 0.24, p.star, { mat = "Neon" })
			out[#out + 1] = P("tassel" .. tag, "Ball", x + 0.16 * s, 4.16, -0.66, 0.14, 0.18, 0.14, p.gold, { cast = false })
		end
		return out
	end

	local function stoleStreamers(p)
		-- flowing stole streamers fluttering from both shoulders outward (visible either side of the
		-- body between chest and wings) plus long trailing ribbons behind
		local out = {}
		for _, s in ipairs({ -1, 1 }) do
			local tag = s < 0 and "L" or "R"
			local anchor = s < 0 and "capeL" or "capeR"
			out[#out + 1] = P("wingRibbon" .. tag, "Block", 1.66 * s, 5.28, -0.86, 1.55, 0.12, 0.40, p.ribbon, { anchor = anchor, rot = { rad(-8), rad(14 * s), rad(-26 * s) } })
			out[#out + 1] = P("wingRibbonTip" .. tag, "Block", 2.36 * s, 4.84, -0.78, 0.52, 0.10, 0.32, p.goldHot, { anchor = anchor, mat = "Neon", tr = 0.08, cast = false, rot = { rad(-8), rad(18 * s), rad(-34 * s) } })
			out[#out + 1] = P("streamer" .. tag, "Block", 0.78 * s, 5.02, 1.52, 0.44, 0.10, 1.80, p.ribbonLight, { anchor = anchor, rot = { rad(-8), rad(10 * s), rad(4 * s) } })
			out[#out + 1] = starDiamond("streamerStar" .. tag, 1.66 * s, 5.56, -0.94, 0.22, p.star, { mat = "Neon", anchor = anchor })
		end
		return out
	end

	local function auroraWingTrails(p)
		local out = {}
		local a = 0.64 -- leading-edge slope of the Mesh41 wings
		local ux, uy = cos(a), sin(a)
		local cols = { p.trailA, p.trailB, p.trailC, p.trailB }
		for _, s in ipairs({ -1, 1 }) do
			local tag = s < 0 and "L" or "R"
			for i = 1, 4 do
				local u = 0.80 + (i - 1) * 1.52
				local x = (2.15 + u * ux) * s
				local y = 6.05 + u * uy
				local z = 0.16 + (i - 1) * 0.26
				out[#out + 1] = P("trail" .. tag .. i, "Block", x, y, z, 1.62, 0.24, 0.10, cols[i], { mat = "Neon", tr = 0.06, cast = false, rot = { 0, 0, rad(37) * s } })
			end
			out[#out + 1] = starDiamond("trailTip" .. tag, 7.18 * s, 9.96, 1.14, 0.44, p.star, { mat = "Neon" })
			out[#out + 1] = P("trailThinA" .. tag, "Block", 3.86 * s, 7.74, 0.34, 1.36, 0.10, 0.08, p.trailC, { mat = "Neon", tr = 0.30, cast = false, rot = { 0, 0, rad(37) * s } })
			out[#out + 1] = P("trailThinB" .. tag, "Block", 6.06 * s, 9.28, 0.94, 1.44, 0.10, 0.08, p.trailA, { mat = "Neon", tr = 0.30, cast = false, rot = { 0, 0, rad(37) * s } })
		end
		return out
	end

	-- ---------------------------------------------------------------- slot builders: weapon
	local function crystalStaff(p)
		local out = {}
		local bx, by, bz = 1.10, 1.30, -1.38
		local a = 0.39
		local dx, dy = sin(a), cos(a) -- along the staff (bottom -> crystal)
		local px, py = cos(a), -sin(a) -- perpendicular
		local rz = pi / 2 - a
		local function at(u, side)
			return bx + dx * u + px * (side or 0), by + dy * u + py * (side or 0)
		end
		local function part(id, shape, u, side, sx, sy, sz, color, o)
			local x, y = at(u, side)
			o = o or {}
			o.anchor = "handR"
			o.rot = o.rot or { 0, 0, rz }
			return P(id, shape, x, y, bz, sx, sy, sz, color, o)
		end
		out[#out + 1] = part("shaft", "Cylinder", 1.75, 0, 2.75, 0.17, 0.17, p.staff)
		out[#out + 1] = part("grip", "Cylinder", 1.05, 0, 0.46, 0.24, 0.24, p.gold)
		out[#out + 1] = part("pommel", "Ball", 0.05, 0, 0.26, 0.26, 0.26, p.goldHot)
		local pmx, pmy = at(0.05)
		out[#out + 1] = starDiamond("pommelGem", pmx, pmy, bz - 0.16, 0.24, p.crystalDeep, { mat = "Neon", anchor = "handR" })
		out[#out + 1] = part("collarA", "Cylinder", 3.28, 0, 0.12, 0.32, 0.32, p.gold)
		out[#out + 1] = part("collarB", "Cylinder", 3.50, 0, 0.10, 0.44, 0.44, p.goldHot)
		out[#out + 1] = part("headCore", "Ball", 3.86, 0, 0.34, 0.36, 0.30, p.goldHot)
		for _, k in ipairs({ -1, 1 }) do
			local kt = k < 0 and "L" or "R"
			out[#out + 1] = part("wingA" .. kt, "Block", 3.96, k * 0.34, 0.68, 0.22, 0.10, p.ivory, { rot = { 0, 0, rz + k * 0.52 } })
			out[#out + 1] = part("wingB" .. kt, "Block", 4.16, k * 0.62, 0.56, 0.19, 0.10, p.gold, { rot = { 0, 0, rz + k * 0.88 } })
			out[#out + 1] = part("wingC" .. kt, "Block", 3.68, k * 0.52, 0.44, 0.16, 0.09, p.ivory, { rot = { 0, 0, rz + k * 0.16 } })
		end
		local gx, gy = at(4.34)
		out[#out + 1] = P("crystalGem", "Block", gx, gy, bz, 0.26, 0.48, 0.26, p.crystalDeep, { anchor = "handR", mat = "Glass", tr = 0.12, cast = false, rot = { 0, 0, -a } })
		out[#out + 1] = starDiamond("crystalDiamond", gx, gy, bz - 0.02, 0.98, p.crystal, { mat = "Neon", anchor = "handR", depth = 0.22 })
		local tx, ty = at(4.82)
		out[#out + 1] = P("crystalTip", "Ball", tx, ty, bz, 0.24, 0.24, 0.24, p.crystalHot, { anchor = "handR", mat = "Neon", cast = false })
		local s1x, s1y = at(4.02, 0.84)
		local s2x, s2y = at(4.62, -0.68)
		out[#out + 1] = starDiamond("staffSparkA", s1x, s1y, bz - 0.06, 0.26, p.star, { mat = "Neon", anchor = "handR" })
		out[#out + 1] = starDiamond("staffSparkB", s2x, s2y, bz - 0.06, 0.22, p.star, { mat = "Neon", anchor = "handR" })
		return out
	end

	local function wingTipSparkles(p)
		local out = {}
		for _, s in ipairs({ -1, 1 }) do
			local tag = s < 0 and "L" or "R"
			local anchor = s < 0 and "handL" or "handR"
			out[#out + 1] = P("shimmerA" .. tag, "Block", 5.45 * s, 8.50, 0.62, 0.62, 0.20, 0.10, p.goldHot, { anchor = anchor, mat = "Neon", tr = 0.05, cast = false, rot = { 0, 0, rad(34) * s } })
			out[#out + 1] = P("shimmerB" .. tag, "Block", 6.15 * s, 9.03, 0.86, 0.68, 0.22, 0.10, p.goldHot, { anchor = anchor, mat = "Neon", tr = 0.05, cast = false, rot = { 0, 0, rad(34) * s } })
			out[#out + 1] = P("shimmerC" .. tag, "Block", 6.93 * s, 9.66, 1.10, 0.72, 0.24, 0.10, p.goldHot, { anchor = anchor, mat = "Neon", tr = 0.05, cast = false, rot = { 0, 0, rad(34) * s } })
			out[#out + 1] = starDiamond("tipStar" .. tag, 7.34 * s, 10.04, 1.24, 0.48, p.star, { mat = "Neon", anchor = anchor })
			out[#out + 1] = P("tipMote" .. tag, "Ball", 6.56 * s, 9.36, 0.98, 0.18, 0.18, 0.18, p.crystalHot, { anchor = anchor, mat = "Neon", tr = 0.10, cast = false })
		end
		return out
	end

	local function scepterRadiance(p)
		local out = {}
		local cx, cy, cz = 2.75, 5.45, -1.36
		add(out, arcXY("staffHalo", cx, cy, cz, 0.74, 0, 2 * pi, 8, 0.09, 0.08, p.goldHot, { mat = "Neon", tr = 0.10, cast = false, anchor = "handR" }))
		add(out, arcXY("staffHaloIn", cx, cy, cz, 0.46, 0, 2 * pi, 4, 0.07, 0.07, p.crystal, { mat = "Neon", tr = 0.15, cast = false, anchor = "handR" }))
		out[#out + 1] = starDiamond("rayUp", cx, cy + 0.98, cz, 0.28, p.star, { mat = "Neon", anchor = "handR" })
		out[#out + 1] = starDiamond("rayDown", cx, cy - 0.98, cz, 0.28, p.star, { mat = "Neon", anchor = "handR" })
		out[#out + 1] = starDiamond("rayR", cx + 0.98, cy, cz, 0.26, p.star, { mat = "Neon", anchor = "handR" })
		out[#out + 1] = starDiamond("rayL", cx - 0.98, cy, cz, 0.26, p.star, { mat = "Neon", anchor = "handR" })
		return out
	end

	-- ---------------------------------------------------------------- slot builders: headgear
	local function sunCrescentCrown(p)
		local out = {}
		add(out, arcXZ("band", 0, 7.78, -0.02, 1.22, rad(198), rad(342), 7, 0.14, 0.18, p.gold, {}))
		add(out, arcXZ("bandGlow", 0, 7.90, -0.02, 1.24, rad(210), rad(330), 4, 0.07, 0.08, p.goldHot, { mat = "Neon", tr = 0.10, cast = false }))
		out[#out + 1] = P("sunDisc", "Ball", 0, 8.02, -1.22, 0.42, 0.42, 0.14, p.goldHot, { mat = "Neon", cast = false })
		out[#out + 1] = starDiamond("sunCore", 0, 8.02, -1.32, 0.30, p.crystalHot, { mat = "Neon" })
		add(out, arcXY("crescent", -0.02, 8.02, -1.24, 0.42, rad(46), rad(314), 5, 0.11, 0.10, p.gold, {}))
		out[#out + 1] = P("rayUp", "Block", 0, 8.50, -1.20, 0.10, 0.34, 0.08, p.goldHot, { mat = "Neon", cast = false })
		out[#out + 1] = P("rayL", "Block", -0.44, 8.34, -1.20, 0.09, 0.28, 0.08, p.goldHot, { mat = "Neon", cast = false, rot = { 0, 0, rad(52) } })
		out[#out + 1] = P("rayR", "Block", 0.44, 8.34, -1.20, 0.09, 0.28, 0.08, p.goldHot, { mat = "Neon", cast = false, rot = { 0, 0, rad(-52) } })
		for _, s in ipairs({ -1, 1 }) do
			local tag = s < 0 and "L" or "R"
			out[#out + 1] = P("plume" .. tag, "Block", 1.04 * s, 8.28, -0.76, 0.20, 0.52, 0.11, p.ivory, { rot = { 0, 0, rad(-24 * s) } })
			out[#out + 1] = starDiamond("plumeTip" .. tag, 1.26 * s, 8.54, -0.76, 0.18, p.star, { mat = "Neon" })
		end
		return out
	end

	local function sunMoonCrown(p)
		local out = {}
		add(out, arcXZ("band", 0, 7.80, -0.02, 1.26, rad(196), rad(344), 8, 0.16, 0.20, p.gold, {}))
		out[#out + 1] = starDiamond("bandJewel", 0, 7.84, -1.36, 0.34, p.crystal, { mat = "Neon" })
		out[#out + 1] = P("sunDisc", "Ball", 0, 8.36, -1.14, 0.74, 0.74, 0.18, p.goldHot, { mat = "Neon", cast = false })
		out[#out + 1] = starDiamond("sunCore", 0, 8.36, -1.28, 0.48, p.crystalHot, { mat = "Neon" })
		for i = 0, 7 do
			local a = rad(i * 45)
			local len = (i % 2 == 0) and 0.36 or 0.24
			out[#out + 1] = P("sunRay" .. (i + 1), "Block", cos(a) * 0.66, 8.36 + sin(a) * 0.66, -1.16, 0.11, len, 0.08, p.goldHot, { mat = "Neon", cast = false, rot = { 0, 0, a - pi / 2 } })
		end
		add(out, arcXY("moonCradle", 0, 8.36, -1.20, 0.86, rad(54), rad(306), 6, 0.15, 0.10, p.ivory, {}))
		out[#out + 1] = starDiamond("moonTipL", -0.56, 9.02, -1.20, 0.20, p.star, { mat = "Neon" })
		out[#out + 1] = starDiamond("moonTipR", 0.56, 9.02, -1.20, 0.20, p.star, { mat = "Neon" })
		for _, s in ipairs({ -1, 1 }) do
			local tag = s < 0 and "L" or "R"
			out[#out + 1] = P("plumeA" .. tag, "Block", 1.22 * s, 8.36, -0.62, 0.20, 0.62, 0.11, p.ivory, { rot = { 0, 0, rad(-22 * s) } })
			out[#out + 1] = P("plumeB" .. tag, "Block", 1.50 * s, 8.80, -0.62, 0.16, 0.52, 0.10, p.goldHot, { mat = "Neon", tr = 0.08, cast = false, rot = { 0, 0, rad(-36 * s) } })
		end
		out[#out + 1] = P("topPlume", "Block", 0, 9.24, -1.02, 0.20, 0.62, 0.11, p.goldHot, { mat = "Neon", tr = 0.08, cast = false, rot = { 0, 0, rad(4) } })
		out[#out + 1] = starDiamond("topPlumeTip", 0.03, 9.62, -1.04, 0.24, p.star, { mat = "Neon" })
		out[#out + 1] = starDiamond("orbitStarL", -0.96, 9.36, 0.18, 0.18, p.star, { mat = "Neon" })
		out[#out + 1] = starDiamond("orbitStarR", 0.96, 9.30, 0.18, 0.18, p.star, { mat = "Neon" })
		return out
	end

	-- ---------------------------------------------------------------- slot builders: aura
	local function featherSprites(p)
		-- three hovering mini feather sprites orbiting the head (aura anchor spin) with bob
		local a = "aura"
		local out = {}
		for i = 0, 2 do
			local ang = rad(20 + i * 120)
			local r = 2.90
			local x, y, z = cos(ang) * r, 7.55 + 0.20 * (i % 2), sin(ang) * r
			local bob = { amp = 0.25, speed = 0.55, phase = i * 0.8 }
			local ry = -(ang)
			out[#out + 1] = P("vaneA" .. (i + 1), "Block", x, y + 0.30, z, 0.20, 0.68, 0.10, p.spriteA, { anchor = a, mat = "Neon", tr = 0.06, cast = false, rot = { rad(10), ry, rad(32) }, bob = bob })
			out[#out + 1] = P("vaneB" .. (i + 1), "Block", x, y - 0.10, z, 0.15, 0.52, 0.09, p.spriteB, { anchor = a, mat = "Neon", tr = 0.10, cast = false, rot = { rad(10), ry, rad(14) }, bob = bob })
			out[#out + 1] = P("quill" .. (i + 1), "Block", x, y + 0.10, z, 0.06, 1.02, 0.06, p.gold, { anchor = a, cast = false, rot = { rad(10), ry, rad(28) }, bob = bob })
			out[#out + 1] = starDiamond("spark" .. (i + 1), x, y + 0.72, z, 0.22, p.star, { mat = "Neon", anchor = a, bob = bob })
			out[#out + 1] = P("mote" .. (i + 1), "Ball", x * 0.92, y - 0.54, z * 0.92, 0.14, 0.14, 0.14, p.goldHot, { anchor = a, mat = "Neon", cast = false, bob = bob })
		end
		return out
	end

	local function mandalaHalo(p)
		-- radiant golden-cyan mandala wheel behind the shoulders (vertical XY plane, z 2.72) ringed by a
		-- deep-sapphire rim, plus deep-sapphire / royal-indigo contrast aura rings orbiting under the bird
		local a = "aura"
		local out = {}
		local mz, my = 2.72, 6.05
		add(out, arcXY("wheelRim", 0, my, mz, 3.90, 0, 2 * pi, 14, 0.36, 0.16, p.contrast1, { mat = "Neon", tr = 0.10, cast = false, anchor = a }))
		add(out, arcXY("wheelGold", 0, my, mz - 0.04, 3.48, 0, 2 * pi, 12, 0.19, 0.12, p.gold, { mat = "Neon", tr = 0.04, cast = false, anchor = a }))
		add(out, arcXY("wheelCyan", 0, my, mz - 0.08, 2.86, 0, 2 * pi, 8, 0.16, 0.10, p.crystal, { mat = "Neon", tr = 0.10, cast = false, anchor = a }))
		for i = 0, 7 do
			local ang = rad(i * 45)
			out[#out + 1] = P("spoke" .. (i + 1), "Block", cos(ang) * 2.06, my + sin(ang) * 2.06, mz - 0.06, 0.15, 1.58, 0.08, p.goldHot, { anchor = a, mat = "Neon", tr = 0.08, cast = false, rot = { 0, 0, ang - pi / 2 } })
		end
		for i = 0, 5 do
			local ang = rad(i * 60 + 30)
			out[#out + 1] = starDiamond("petal" .. (i + 1), cos(ang) * 3.18, my + sin(ang) * 3.18, mz - 0.10, 0.46, p.crystalHot, { mat = "Neon", anchor = a, rot = { 0, 0, ang } })
		end
		out[#out + 1] = P("wheelSun", "Ball", 0, my, mz - 0.06, 1.15, 1.15, 0.14, p.goldHot, { anchor = a, mat = "Neon", tr = 0.05, cast = false })
		out[#out + 1] = starDiamond("wheelCore", 0, my, mz - 0.18, 0.64, p.crystalHot, { mat = "Neon", anchor = a })
		add(out, arcXZ("contrastRingA", 0, 0.22, 0, 3.15, 0, 2 * pi, 12, 0.24, 0.12, p.contrast1, { mat = "Neon", tr = 0.08, cast = false, anchor = a, spin = { speed = 0.35 } }))
		add(out, arcXZ("contrastRingB", 0, 0.36, 0, 3.68, 0, 2 * pi, 10, 0.16, 0.10, p.contrast2, { mat = "Neon", tr = 0.12, cast = false, anchor = a, spin = { speed = -0.28 } }))
		out[#out + 1] = P("orbitStarA", "Ball", 2.30, 9.45, 2.30, 0.24, 0.24, 0.24, p.star, { anchor = a, mat = "Neon", cast = false })
		out[#out + 1] = P("orbitStarB", "Ball", -2.50, 9.05, 2.15, 0.20, 0.20, 0.20, p.star, { anchor = a, mat = "Neon", cast = false })
		out[#out + 1] = starDiamond("orbitStarC", 2.05, 2.35, 2.45, 0.26, p.goldHot, { mat = "Neon", anchor = a })
		return out
	end

	-- ---------------------------------------------------------------- palettes
	local P_SHOE_CLASSIC = { ivory = "FFF6E6", gold = "F0C14B", goldHot = "FFD873", glow = "8FE4FF", star = "FFE9A8" }
	local P_SHOE_AURORA = { ivory = "F4ECFF", gold = "FFD98A", goldHot = "FFE9B0", glow = "C8A0FF", star = "FFD6F4" }
	local P_CAPE_CLASSIC = { ribbon = "74BAEA", ribbonShade = "4A94CE", ribbonLight = "B4E4FF", gold = "F0C14B", goldHot = "FFD873", star = "FFE9A8", ivory = "FFF6E6", glow = "8FE4FF", trailA = "7DE8FF", trailB = "FFE9A8", trailC = "B894FF" }
	local P_CAPE_AURORA = { ribbon = "C08CFF", ribbonShade = "8A5CE0", ribbonLight = "E6D0FF", gold = "FFD98A", goldHot = "FFE9B0", star = "FFD6F4", ivory = "F4ECFF", glow = "FF9AD9", trailA = "FF9AD9", trailB = "FFE9B0", trailC = "5BE8D0" }
	local P_WEAPON_CLASSIC = { staff = "F3E6C8", ivory = "FFFBF0", gold = "F0C14B", goldHot = "FFD873", crystal = "6FE6FF", crystalDeep = "3F9FE0", crystalHot = "E6FBFF", star = "FFE9A8" }
	local P_WEAPON_AURORA = { staff = "E9DDFA", ivory = "FBF6FF", gold = "FFD98A", goldHot = "FFE9B0", crystal = "FF8AE0", crystalDeep = "B052D8", crystalHot = "FFE6FB", star = "FFD6F4" }
	local P_HEAD_CLASSIC = { ivory = "FFF6E6", gold = "F0C14B", goldHot = "FFD873", crystal = "6FE6FF", crystalHot = "E6FBFF", star = "FFE9A8", spriteA = "8FE4FF", spriteB = "FFE9A8" }
	local P_HEAD_AURORA = { ivory = "F4ECFF", gold = "FFD98A", goldHot = "FFE9B0", crystal = "FF8AE0", crystalHot = "FFE6FB", star = "FFD6F4", spriteA = "FF9AD9", spriteB = "5BE8D0" }
	local P_AURA_CLASSIC = { gold = "F0C14B", goldHot = "FFD873", crystal = "6FE6FF", crystalHot = "E6FBFF", star = "FFE9A8", spriteA = "8FE4FF", spriteB = "FFE9A8", contrast1 = "1B2BA8", contrast2 = "3A2AB8" }
	local P_AURA_AURORA = { gold = "FFD98A", goldHot = "FFE9B0", crystal = "FF8AE0", crystalHot = "FFE6FB", star = "FFD6F4", spriteA = "FF9AD9", spriteB = "5BE8D0", contrast1 = "1B2BA8", contrast2 = "5A2AA8" }

	-- ---------------------------------------------------------------- hero definition
	local function buildSchema()
		local group = "Blender_LUMI"
		return {
			name = "LUMI", title = "빛모아", rig = "Blender",
			skins = { "classic", "aurora" }, defaultSkin = "classic",
			anchors = {
				root = { joint = { 0, 0, 0 }, limb = "root" },
				head = { joint = { 0, 7.20, -0.20 + ZOFF }, limb = "root" },
				earL = { joint = { -1.10, 8.10, 0.20 + ZOFF }, limb = "root", sign = -1 },
				earR = { joint = { 1.10, 8.10, 0.20 + ZOFF }, limb = "root", sign = 1 },
				handL = { joint = { -2.40, 6.05, 0.35 + ZOFF }, limb = "root", sign = -1 },
				handR = { joint = { 2.40, 6.05, 0.35 + ZOFF }, limb = "root", sign = 1 },
				footL = { joint = { -0.58, 0.94, 0.44 + ZOFF }, limb = "root", sign = -1 },
				footR = { joint = { 0.58, 0.94, 0.44 + ZOFF }, limb = "root", sign = 1 },
				capeL = { joint = { -0.90, 5.60, 0.40 + ZOFF }, limb = "root", sign = -1 },
				capeR = { joint = { 0.90, 5.60, 0.40 + ZOFF }, limb = "root", sign = 1 },
				aura = { joint = { 0, 0, ZOFF }, limb = "root" },
			},
			body = {
				rig = "Blender",
				height = 10.0,
				groups = { group },
				bounds = {
					[group] = { min = { -7.345, 0.000, -2.540 }, max = { 7.345, 10.000, 1.439 } },
				},
			},
			layers = {
				body = {},
				shoes = {
					{ id = "classic_ivory_ankle_rings", slot = "shoes", skin = "classic", minStage = 1, parts = ankleRings(P_SHOE_CLASSIC) },
					{ id = "classic_anklet_trails", slot = "shoes", skin = "classic", minStage = 5, parts = ankletTrails(P_SHOE_CLASSIC) },
					{ id = "classic_radiant_anklets", slot = "shoes", skin = "classic", minStage = "ult", parts = radiantAnklets(P_SHOE_CLASSIC) },
					{ id = "aurora_ankle_rings", slot = "shoes", skin = "aurora", minStage = 1, parts = ankleRings(P_SHOE_AURORA) },
					{ id = "aurora_anklet_trails", slot = "shoes", skin = "aurora", minStage = 5, parts = ankletTrails(P_SHOE_AURORA) },
					{ id = "aurora_radiant_anklets", slot = "shoes", skin = "aurora", minStage = "ult", parts = radiantAnklets(P_SHOE_AURORA) },
				},
				cape = {
					{ id = "classic_sky_ribbon_stole", slot = "cape", skin = "classic", minStage = 1, parts = skyStole(P_CAPE_CLASSIC) },
					{ id = "classic_stole_streamers", slot = "cape", skin = "classic", minStage = 5, parts = stoleStreamers(P_CAPE_CLASSIC) },
					{ id = "classic_aurora_wing_trail", slot = "cape", skin = "classic", minStage = "ult", parts = auroraWingTrails(P_CAPE_CLASSIC) },
					{ id = "aurora_ribbon_stole", slot = "cape", skin = "aurora", minStage = 1, parts = skyStole(P_CAPE_AURORA) },
					{ id = "aurora_stole_streamers", slot = "cape", skin = "aurora", minStage = 5, parts = stoleStreamers(P_CAPE_AURORA) },
					{ id = "aurora_wing_trail", slot = "cape", skin = "aurora", minStage = "ult", parts = auroraWingTrails(P_CAPE_AURORA) },
				},
				weapon = {
					{ id = "classic_crystal_winged_staff", slot = "weapon", skin = "classic", minStage = 5, parts = crystalStaff(P_WEAPON_CLASSIC) },
					{ id = "classic_wing_tip_sparkles", slot = "weapon", skin = "classic", minStage = 5, parts = wingTipSparkles(P_WEAPON_CLASSIC) },
					{ id = "classic_scepter_radiance", slot = "weapon", skin = "classic", minStage = "ult", parts = scepterRadiance(P_WEAPON_CLASSIC) },
					{ id = "aurora_crystal_winged_staff", slot = "weapon", skin = "aurora", minStage = 5, parts = crystalStaff(P_WEAPON_AURORA) },
					{ id = "aurora_wing_tip_sparkles", slot = "weapon", skin = "aurora", minStage = 5, parts = wingTipSparkles(P_WEAPON_AURORA) },
					{ id = "aurora_scepter_radiance", slot = "weapon", skin = "aurora", minStage = "ult", parts = scepterRadiance(P_WEAPON_AURORA) },
				},
				headgear = {
					{ id = "classic_sun_crescent_crown", slot = "headgear", skin = "classic", minStage = 9, maxStage = 9, parts = sunCrescentCrown(P_HEAD_CLASSIC) },
					{ id = "classic_sun_moon_crown", slot = "headgear", skin = "classic", minStage = "ult", parts = sunMoonCrown(P_HEAD_CLASSIC) },
					{ id = "aurora_sun_crescent_crown", slot = "headgear", skin = "aurora", minStage = 9, maxStage = 9, parts = sunCrescentCrown(P_HEAD_AURORA) },
					{ id = "aurora_sun_moon_crown", slot = "headgear", skin = "aurora", minStage = "ult", parts = sunMoonCrown(P_HEAD_AURORA) },
				},
				aura = {
					{ id = "classic_feather_sprites", slot = "aura", skin = "classic", minStage = 9, maxStage = 9, parts = featherSprites(P_HEAD_CLASSIC) },
					{ id = "classic_mandala_halo", slot = "aura", skin = "classic", minStage = "ult", parts = mandalaHalo(P_AURA_CLASSIC) },
					{ id = "aurora_feather_sprites", slot = "aura", skin = "aurora", minStage = 9, maxStage = 9, parts = featherSprites(P_HEAD_AURORA) },
					{ id = "aurora_mandala_halo", slot = "aura", skin = "aurora", minStage = "ult", parts = mandalaHalo(P_AURA_AURORA) },
				},
			},
			bodyOverrides = {
				{ id = "aurora_lavender_body", skin = "aurora", groups = { [group] = { tint = { 0.86, 0.80, 1.0 } } } },
				{ id = "classic_ult_radiance", skin = "classic", stage = "ult", groups = { [group] = { tint = { 1.0, 0.95, 0.82 } } } },
				{ id = "aurora_ult_radiance", skin = "aurora", stage = "ult", groups = { [group] = { tint = { 1.0, 0.86, 1.0 } } } },
			},
		}
	end

	LumiLayers.schema = buildSchema()

	function LumiLayers.resolve(options)
		return HL.resolve(LumiLayers.schema, options)
	end

	-- Charge 0..100 -> evolution stage; an active ultimate always shows the ULT stage.
	function LumiLayers.stageForCharge(charge, ult)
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

	-- LUMI is a single MeshPart (no per-limb Blender groups): HeroAnim.pose returns no limb table for
	-- the light bird, so the layered outfit follows the whole-model basis (hover, glide roll, squash).
	local function limbAngles(anchor, limbs)
		local key = anchor.limb
		if key == "root" or not limbs then
			return 0, 0
		end
		local bend = limbs[key] or 0
		local roll = 0
		if key == "earL" then
			roll = limbs.earRollL or 0
		elseif key == "earR" then
			roll = limbs.earRollR or 0
		elseif key == "armL" then
			roll = limbs.armRollL or 0
		elseif key == "armR" then
			roll = limbs.armRollR or 0
		elseif key == "scarfL" then
			roll = limbs.scarfRollL or 0
		elseif key == "scarfR" then
			roll = limbs.scarfRollR or 0
		end
		return bend, roll
	end

	-- meshes = { Blender_LUMI MeshPart } (or rows), scale = model scale (S.roles.LUMI.scale * 0.95),
	-- base = initial root CFrame, opts = optional { skin, stage }.
	function LumiLayers.install(model, meshes, scale, base, opts)
		local st = {
			model = model, scale = tonumber(scale) or 1, base = base or C.new(),
			anchors = LumiLayers.schema.anchors, rows = {}, folder = nil,
			meshParts = {}, saved = {}, sig = nil, skin = nil, stage = nil, resolved = nil,
		}
		if type(meshes) == "table" then
			for _, row in ipairs(meshes) do
				local part = row
				if type(row) == "table" then part = row.part or row end
				if part and type(part.Name) == "string" and part.Name ~= "" then
					st.meshParts[part.Name] = part
				end
			end
		end
		opts = type(opts) == "table" and opts or {}
		LumiLayers.apply(st, opts.skin or LumiLayers.DEFAULT_SKIN, opts.stage or 1)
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

	function LumiLayers.apply(st, skin, stage)
		local res = LumiLayers.resolve({ skin = skin, stage = stage })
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
		LumiLayers.pose(st, st.base, st.scale, 0, false, 0, nil)
		return res
	end

	function LumiLayers.pose(st, base, scale, t, moving, punch, pose)
		if not st or not st.rows then
			return
		end
		scale = tonumber(scale) or st.scale or 1
		t = type(t) == "number" and t or 0
		local sx, sy = scale, scale
		if type(pose) == "table" then
			sx = scale * (pose.sx or 1)
			sy = scale * (pose.sy or 1)
		end
		local limbs = type(pose) == "table" and type(pose.limb) == "table" and pose.limb or nil
		for _, row in ipairs(st.rows) do
			local spec = row.spec
			local anchor = row.anchor
			local jx, jy, jz = anchor.joint[1], anchor.joint[2], anchor.joint[3]
			local bend, roll = limbAngles(anchor, limbs)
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

	function LumiLayers.clear(st)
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

	function LumiLayers.summary(st)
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

	return LumiLayers
end

return factory
