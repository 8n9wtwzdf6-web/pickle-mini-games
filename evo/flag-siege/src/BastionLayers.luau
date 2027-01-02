-- EVO v8 BastionLayers — BASTION (돌가온 / Mesh42 TERRAGON volcanic rock golem) adopts the
-- HeroLayers modular layered blueprint (same contract as RUBIT in v7).
--
-- Factory: local BastionLayers = require("./BastionLayers")(R, HeroLayers)
--   R = { Vector3, CFrame, Instance, Enum, Color3 } (@lune/roblox in tests, Roblox globals in game)
--   HeroLayers = the shared contract module (defaults to ./HeroLayers when omitted).
--
-- BASTION's base body is the single baked Blender MeshPart (Mesh42 TERRAGON, normalised to 10 studs
-- tall at model scale 1, bottom grounded at y 0, facing -Z: jaw + amber eyes on the front, volcano
-- hump and magma spikes on the back, massive rock fists at both flanks). Unlike RUBIT's nine-group
-- rig, a single MeshPart has no per-limb pivots, so every anchor carries limb = "root": the whole
-- layered outfit follows the actor basis (HeroAnim whole-mesh squash/stretch, lift, lean, roll)
-- exactly like the MeshPart does, while each anchor still records the real body landmark joint
-- (jaw, fists, feet, shoulders, shell) the layer attaches to.
--
-- Slots: body (the MeshPart) + shoes, cape, weapon, headgear, aura (this file).
-- Skins: classic (청동 골렘), magma_king (용암왕).
-- Stages: 1 (Lv.1) -> 5 (Lv.5) -> 9 (Lv.9) -> "ult" (ULT 각성).
--   Lv.1  basalt starter boots (shoes) + bronze rim collar (cape)
--   Lv.5  carved gold-trimmed bronze shoulder armor (cape) + glowing amber rune gauntlets (weapon)
--         + ember tread soles (shoes)
--   Lv.9  glowing mini volcano crater cap on the back shell (headgear) + cute floating ember lava wisp (aura)
--   ULT   roaring magma eruption shield halo ring + eruption crown (headgear) + heightened molten
--         shoulder plates + molten greaves + magma fist cores + body ember glow override
local function factory(R, HeroLayers)
	local HL = HeroLayers
	if not HL then
		HL = require("./HeroLayers")
	end
	local V, C, I, E, K = R.Vector3, R.CFrame, R.Instance, R.Enum, R.Color3
	local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
	-- Mesh42 TERRAGON's Blender pivot sits 0.6839 studs behind the actor origin along Z: BlenderAssets
	-- centres the MeshPart (+cz*scale CFrame) while a vertex lands at v*scale in actor space, so every
	-- primitive below is authored against the centred mesh profile and shifted by ZOFF here.
	local ZOFF = -0.6839

	local BastionLayers = {}
	BastionLayers.VERSION = "8.0"
	BastionLayers.NAME = "BASTION"
	BastionLayers.SKINS = { "classic", "magma_king" }
	BastionLayers.DEFAULT_SKIN = "classic"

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

	-- Gold/neon diamond facing -Z (front). Optional rot turns it to face radially outward.
	local function starDiamond(id, x, y, z, s, color, o)
		o = o or {}
		local r = o.rot or { 0, 0, 0 }
		return P(id, "Block", x, y, z, s * 0.7071, s * 0.7071, o.depth or 0.10, color, {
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

	-- Vertical arch in the XY plane at fixed z (shoulder pauldrons over the rock shoulders).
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
	local function rockBoots(p)
		-- chunky basalt boots jutting out under the golem's jaw (the jaw overhangs z -4.0), so the boot
		-- is fully visible in the y 0..1.1 band below it and never sinks under the floor (sole y 0).
		local out = {}
		for _, s in ipairs({ -1, 1 }) do
			local tag = s < 0 and "L" or "R"
			local anchor = s < 0 and "footL" or "footR"
			local x = 0.98 * s
			out[#out + 1] = P("sole_" .. tag, "Block", x, 0.10, -3.30, 1.12, 0.20, 1.90, p.sole, { anchor = anchor })
			out[#out + 1] = P("welt_" .. tag, "Block", x, 0.22, -3.30, 1.20, 0.10, 1.98, p.trim, { anchor = anchor, cast = false })
			out[#out + 1] = P("toe_" .. tag, "Block", x, 0.54, -3.70, 1.05, 0.70, 0.86, p.toe, { anchor = anchor })
			out[#out + 1] = P("toeCap_" .. tag, "Block", x, 0.52, -4.17, 1.10, 0.58, 0.22, p.toeCap, { anchor = anchor, mat = p.toeCapMat, cast = false })
			out[#out + 1] = P("instep_" .. tag, "Block", x, 0.82, -3.02, 1.02, 0.42, 1.00, p.instep, { anchor = anchor })
			out[#out + 1] = P("heel_" .. tag, "Block", x, 0.72, -2.42, 0.98, 0.60, 0.62, p.toe, { anchor = anchor })
			out[#out + 1] = P("cuff_" .. tag, "Cylinder", x, 1.00, -3.44, 0.18, 1.12, 1.12, p.cuff, { anchor = anchor, rot = { 0, 0, pi / 2 } })
			out[#out + 1] = P("cuffRim_" .. tag, "Cylinder", x, 1.10, -3.44, 0.08, 1.20, 1.20, p.trim, { anchor = anchor, rot = { 0, 0, pi / 2 }, cast = false })
			out[#out + 1] = starDiamond("gem_" .. tag, x, 0.86, -4.31, 0.28, p.gem, { mat = "Neon", anchor = anchor })
			for k, dx in ipairs({ -0.30, 0.30 }) do
				out[#out + 1] = P("toeStud_" .. tag .. k, "Block", x + dx, 0.40, -4.32, 0.24, 0.26, 0.10, p.stud, { anchor = anchor, cast = false })
			end
		end
		return out
	end

	local function emberTreads(p)
		local out = {}
		for _, s in ipairs({ -1, 1 }) do
			local tag = s < 0 and "L" or "R"
			local anchor = s < 0 and "footL" or "footR"
			local x = 0.98 * s
			out[#out + 1] = P("treadA_" .. tag, "Block", x, 0.04, -3.86, 1.06, 0.07, 0.34, p.lava, { anchor = anchor, mat = "Neon", tr = 0.08, cast = false })
			out[#out + 1] = P("treadB_" .. tag, "Block", x, 0.04, -3.10, 1.10, 0.07, 0.30, p.lava, { anchor = anchor, mat = "Neon", tr = 0.14, cast = false })
			out[#out + 1] = P("treadC_" .. tag, "Block", x, 0.04, -2.45, 1.00, 0.07, 0.28, p.lava, { anchor = anchor, mat = "Neon", tr = 0.14, cast = false })
			out[#out + 1] = P("emberHeel_" .. tag, "Ball", x, 0.80, -2.08, 0.24, 0.24, 0.24, p.gem, { anchor = anchor, mat = "Neon", cast = false })
			out[#out + 1] = P("emberSide_" .. tag, "Block", x + 0.60 * s, 0.46, -3.50, 0.12, 0.24, 0.50, p.gem, { anchor = anchor, mat = "Neon", tr = 0.08, cast = false })
		end
		return out
	end

	local function moltenGreaves(p)
		local out = {}
		for _, s in ipairs({ -1, 1 }) do
			local tag = s < 0 and "L" or "R"
			local anchor = s < 0 and "footL" or "footR"
			local x = 0.98 * s
			out[#out + 1] = P("shinPlate_" .. tag, "Block", x, 1.00, -3.96, 1.08, 0.42, 0.30, p.plate, { anchor = anchor, cast = false })
			out[#out + 1] = P("shinGlow_" .. tag, "Block", x, 1.00, -4.13, 0.86, 0.16, 0.10, p.lava, { anchor = anchor, mat = "Neon", tr = 0.06, cast = false })
			out[#out + 1] = starDiamond("kneeCrest_" .. tag, x, 1.28, -3.62, 0.30, p.gem, { mat = "Neon", anchor = anchor })
			out[#out + 1] = P("sideGuard_" .. tag, "Block", x + 0.58 * s, 0.70, -3.30, 0.16, 0.44, 0.76, p.toeCap, { anchor = anchor, cast = false })
		end
		return out
	end

	-- ---------------------------------------------------------------- slot builders: cape
	local function rimCollar(p)
		-- subtle bronze rim collar seated on the shoulder line (front arc z -1.5 stands proud of the chest)
		local out = {}
		add(out, arcXZ("collar", 0, 5.15, 0.08, 1.62, rad(200), rad(340), 10, 0.32, 0.30, p.bronze, { anchor = "root" }))
		add(out, arcXZ("collarGold", 0, 5.24, 0.08, 1.64, rad(212), rad(328), 6, 0.11, 0.10, p.gold, { mat = "Neon", tr = 0.10, cast = false }))
		out[#out + 1] = starDiamond("collarClasp", 0, 5.15, -1.66, 0.40, p.gem, { mat = "Neon" })
		out[#out + 1] = P("collarRivetL", "Ball", -1.08, 5.15, -1.32, 0.22, 0.22, 0.22, p.gold, { cast = false })
		out[#out + 1] = P("collarRivetR", "Ball", 1.08, 5.15, -1.32, 0.22, 0.22, 0.22, p.gold, { cast = false })
		return out
	end

	local function pauldrons(p)
		-- carved gold-trimmed bronze shoulder armor hugging the rock shoulder: thick arch cap + front plate
		-- + glowing gold rim + amber medallion + top horn
		local out = {}
		for _, s in ipairs({ -1, 1 }) do
			local tag = s < 0 and "L" or "R"
			local cx = 3.05 * s
			local anchor = s < 0 and "capeL" or "capeR"
			add(out, arcXY("pauldron" .. tag, cx, 4.20, 0.35, 1.52, rad(15), rad(165), 5, 0.52, 2.30, p.bronze, { anchor = anchor }))
			add(out, arcXY("pauldronIn" .. tag, cx, 4.28, 0.35, 1.10, rad(42), rad(138), 3, 0.36, 1.80, p.bronzeLight, { anchor = anchor }))
			add(out, arcXY("pauldronRim" .. tag, cx, 4.20, -0.84, 1.60, rad(20), rad(160), 5, 0.12, 0.20, p.gold, { mat = "Neon", tr = 0.12, cast = false, anchor = anchor }))
			out[#out + 1] = P("frontPlate" .. tag, "Block", cx, 4.66, -1.58, 1.45, 0.98, 0.26, p.bronze, { anchor = anchor, rot = { rad(-8), 0, 0 } })
			out[#out + 1] = P("frontTrim" .. tag, "Block", cx, 5.14, -1.55, 1.50, 0.12, 0.30, p.gold, { anchor = anchor, mat = "Neon", tr = 0.10, cast = false, rot = { rad(-8), 0, 0 } })
			out[#out + 1] = starDiamond("pauldronGem" .. tag, cx + 0.06 * s, 4.64, -1.82, 0.48, p.gem, { mat = "Neon", anchor = anchor, depth = 0.14 })
			out[#out + 1] = P("pauldronSpike" .. tag, "Block", cx, 5.88, 0.35, 0.40, 0.86, 0.40, p.bronze, { anchor = anchor, rot = { 0, 0, rad(-14 * s) } })
			out[#out + 1] = starDiamond("pauldronTip" .. tag, cx + 0.18 * s, 6.40, 0.35, 0.30, p.gold, { mat = "Neon", anchor = anchor })
		end
		return out
	end

	local function moltenPauldrons(p)
		-- heightened molten shoulder plates on top of the Lv.5 pauldrons: three crown horns + lava slab
		-- + glowing seam + swept wing blade
		local out = {}
		for _, s in ipairs({ -1, 1 }) do
			local tag = s < 0 and "L" or "R"
			local cx = 3.05 * s
			local anchor = s < 0 and "capeL" or "capeR"
			out[#out + 1] = P("crownL" .. tag, "Block", cx - 0.40, 6.02, 0.35, 0.32, 0.80, 0.34, p.bronze, { anchor = anchor, rot = { 0, 0, rad(28) } })
			out[#out + 1] = P("crownC" .. tag, "Block", cx, 6.26, 0.35, 0.40, 1.10, 0.42, p.bronzeLight, { anchor = anchor })
			out[#out + 1] = P("crownR" .. tag, "Block", cx + 0.40, 6.02, 0.35, 0.32, 0.80, 0.34, p.bronze, { anchor = anchor, rot = { 0, 0, rad(-28) } })
			out[#out + 1] = starDiamond("crownTip" .. tag, cx, 6.96, 0.35, 0.34, p.gem, { mat = "Neon", anchor = anchor })
			out[#out + 1] = P("lavaSlab" .. tag, "Block", cx, 5.80, 0.10, 1.40, 0.22, 1.72, p.plate, { anchor = anchor })
			out[#out + 1] = P("lavaSeam" .. tag, "Block", cx, 5.70, -0.82, 1.10, 0.14, 0.14, p.lava, { anchor = anchor, mat = "Neon", tr = 0.06, cast = false })
			out[#out + 1] = P("blade" .. tag, "Block", cx + 1.45 * s, 5.45, 0.45, 0.26, 0.92, 1.10, p.bronzeLight, { anchor = anchor, rot = { 0, 0, rad(-46 * s) } })
			out[#out + 1] = P("bladeGlow" .. tag, "Block", cx + 1.53 * s, 5.17, 0.45, 0.12, 0.62, 0.70, p.lava, { anchor = anchor, mat = "Neon", tr = 0.12, cast = false, rot = { 0, 0, rad(-46 * s) } })
		end
		return out
	end

	-- ---------------------------------------------------------------- slot builders: weapon
	local function runeGauntlets(p)
		local out = {}
		for _, s in ipairs({ -1, 1 }) do
			local tag = s < 0 and "L" or "R"
			local anchor = s < 0 and "handL" or "handR"
			local x = 3.42 * s
			out[#out + 1] = P("cuff_" .. tag, "Cylinder", x, 2.86, -1.55, 0.46, 2.50, 2.50, p.bronze, { anchor = anchor, rot = { 0, 0, pi / 2 } })
			out[#out + 1] = P("cuffTrim_" .. tag, "Cylinder", x, 3.12, -1.55, 0.14, 2.62, 2.62, p.gold, { anchor = anchor, rot = { 0, 0, pi / 2 }, cast = false })
			out[#out + 1] = P("knuckleC_" .. tag, "Block", x, 1.76, -3.28, 0.46, 0.88, 0.34, p.bronzeLight, { anchor = anchor })
			out[#out + 1] = P("knuckleL_" .. tag, "Block", x - 0.58 * s, 1.72, -3.02, 0.44, 0.82, 0.32, p.bronze, { anchor = anchor, rot = { 0, rad(-18 * s), 0 } })
			out[#out + 1] = P("knuckleR_" .. tag, "Block", x + 0.58 * s, 1.72, -3.02, 0.44, 0.82, 0.32, p.bronze, { anchor = anchor, rot = { 0, rad(18 * s), 0 } })
			out[#out + 1] = starDiamond("rune_" .. tag, x, 2.06, -3.50, 0.44, p.gem, { mat = "Neon", anchor = anchor, depth = 0.10 })
			out[#out + 1] = P("rib_" .. tag, "Block", x + 0.96 * s, 2.02, -2.05, 0.10, 0.18, 0.86, p.lava, { anchor = anchor, mat = "Neon", tr = 0.10, cast = false })
			out[#out + 1] = P("ribIn_" .. tag, "Block", x - 0.94 * s, 2.02, -2.05, 0.10, 0.18, 0.80, p.lava, { anchor = anchor, mat = "Neon", tr = 0.10, cast = false })
		end
		return out
	end

	local function magmaFists(p)
		local out = {}
		for _, s in ipairs({ -1, 1 }) do
			local tag = s < 0 and "L" or "R"
			local anchor = s < 0 and "handL" or "handR"
			local x = 3.42 * s
			out[#out + 1] = P("core_" .. tag, "Ball", x, 1.82, -3.32, 0.42, 0.42, 0.42, p.core, { anchor = anchor, mat = "Neon", tr = 0.04, cast = false })
			out[#out + 1] = starDiamond("emberA_" .. tag, x - 0.70 * s, 2.28, -3.06, 0.26, p.lava, { mat = "Neon", anchor = anchor })
			out[#out + 1] = starDiamond("emberB_" .. tag, x + 0.70 * s, 2.28, -3.06, 0.26, p.lava, { mat = "Neon", anchor = anchor })
		end
		return out
	end

	-- ---------------------------------------------------------------- slot builders: headgear
	local function volcanoCap(p)
		-- glowing mini volcano crater cap hugging the back shell peak: stacked basalt tiers with lava
		-- bands between them, lava drips running down the shell front, smoke puffs above
		local out = {}
		local cz = 0.78
		add(out, arcXZ("tierLow", 0, 8.55, cz, 1.55, 0, 2 * pi, 10, 0.46, 0.42, p.basalt, {}))
		add(out, arcXZ("tierTop", 0, 9.15, cz, 1.05, 0, 2 * pi, 5, 0.38, 0.38, p.basaltLight, {}))
		add(out, arcXZ("lavaLow", 0, 8.28, cz, 1.61, 0, 2 * pi, 8, 0.20, 0.22, p.lava, { mat = "Neon", tr = 0.05, cast = false }))
		add(out, arcXZ("lavaUp", 0, 8.86, cz, 1.30, 0, 2 * pi, 6, 0.20, 0.18, p.lavaHot, { mat = "Neon", tr = 0.05, cast = false }))
		out[#out + 1] = P("dripA", "Block", 0.58, 7.58, 0.30, 0.22, 1.00, 0.20, p.lava, { mat = "Neon", tr = 0.06, cast = false, rot = { 0, 0, rad(12) } })
		out[#out + 1] = P("dripB", "Block", -0.64, 7.62, 0.26, 0.20, 0.90, 0.18, p.lava, { mat = "Neon", tr = 0.06, cast = false, rot = { 0, 0, rad(-10) } })
		out[#out + 1] = P("dripC", "Block", 0.04, 7.66, -0.20, 0.18, 0.82, 0.18, p.lava, { mat = "Neon", tr = 0.06, cast = false })
		out[#out + 1] = starDiamond("rimStudL", -0.80, 8.62, cz - 1.22, 0.26, p.gem, { mat = "Neon" })
		out[#out + 1] = starDiamond("rimStudR", 0.80, 8.62, cz - 1.22, 0.26, p.gem, { mat = "Neon" })
		out[#out + 1] = P("puffA", "Ball", 0.18, 9.96, 0.82, 0.60, 0.60, 0.60, p.smoke, { tr = 0.22, cast = false })
		out[#out + 1] = P("puffB", "Ball", -0.26, 10.24, 0.88, 0.44, 0.44, 0.44, p.smoke, { tr = 0.30, cast = false })
		return out
	end

	local function eruptionCrown(p)
		local out = {}
		local cz = 0.80
		out[#out + 1] = P("spoutC", "Block", 0, 10.55, cz, 0.54, 2.50, 0.54, p.lava, { mat = "Neon", tr = 0.05, cast = false })
		out[#out + 1] = P("spoutCTip", "Ball", 0, 12.02, cz, 0.42, 0.42, 0.42, p.core, { mat = "Neon", tr = 0.05, cast = false })
		out[#out + 1] = P("spoutL", "Block", -0.64, 10.15, cz - 0.06, 0.34, 1.70, 0.34, p.lava, { mat = "Neon", tr = 0.08, cast = false, rot = { 0, 0, rad(12) } })
		out[#out + 1] = P("spoutLTip", "Ball", -0.86, 11.06, cz - 0.06, 0.30, 0.30, 0.30, p.core, { mat = "Neon", tr = 0.08, cast = false })
		out[#out + 1] = P("spoutR", "Block", 0.64, 10.15, cz + 0.06, 0.34, 1.70, 0.34, p.lava, { mat = "Neon", tr = 0.08, cast = false, rot = { 0, 0, rad(-12) } })
		out[#out + 1] = P("spoutRTip", "Ball", 0.86, 11.06, cz + 0.06, 0.30, 0.30, 0.30, p.core, { mat = "Neon", tr = 0.08, cast = false })
		add(out, arcXZ("crownRing", 0, 9.52, cz, 0.94, 0, 2 * pi, 6, 0.16, 0.18, p.gold, { mat = "Neon", tr = 0.10, cast = false }))
		out[#out + 1] = P("emberA", "Ball", -1.18, 10.55, 0.30, 0.26, 0.26, 0.26, p.gem, { mat = "Neon", cast = false })
		out[#out + 1] = P("emberB", "Ball", 1.16, 10.72, 1.24, 0.26, 0.26, 0.26, p.gem, { mat = "Neon", cast = false })
		out[#out + 1] = P("emberC", "Ball", 0.22, 11.32, 0.16, 0.20, 0.20, 0.20, p.gem, { mat = "Neon", cast = false })
		return out
	end

	-- ---------------------------------------------------------------- slot builders: aura
	local function emberWisp(p)
		-- cute floating ember lava wisp orbiting the golem at radius 3.5 (starts front-right so it is in
		-- frame next to the volcano); face is built toward -Z
		local a = "aura"
		local bob = { amp = 0.22, speed = 0.5 }
		local sp = { speed = 0.5 }
		local ox, oy, oz = 2.02, 6.95, -2.86
		local out = {}
		out[#out + 1] = P("body", "Ball", ox, oy, oz, 1.00, 1.10, 0.94, p.wisp, { anchor = a, mat = "Neon", tr = 0.03, cast = false, bob = bob, spin = sp })
		out[#out + 1] = P("belly", "Ball", ox, oy - 0.14, oz - 0.30, 0.58, 0.62, 0.42, p.core, { anchor = a, mat = "Neon", tr = 0.05, cast = false, bob = bob, spin = sp })
		out[#out + 1] = P("eyeL", "Ball", ox - 0.23, oy + 0.14, oz - 0.40, 0.17, 0.21, 0.10, "2A1A12", { anchor = a, cast = false, bob = bob, spin = sp })
		out[#out + 1] = P("eyeR", "Ball", ox + 0.23, oy + 0.14, oz - 0.40, 0.17, 0.21, 0.10, "2A1A12", { anchor = a, cast = false, bob = bob, spin = sp })
		out[#out + 1] = P("glintL", "Ball", ox - 0.19, oy + 0.20, oz - 0.44, 0.07, 0.07, 0.05, "FFF6E0", { anchor = a, mat = "Neon", cast = false, bob = bob, spin = sp })
		out[#out + 1] = P("glintR", "Ball", ox + 0.27, oy + 0.20, oz - 0.44, 0.07, 0.07, 0.05, "FFF6E0", { anchor = a, mat = "Neon", cast = false, bob = bob, spin = sp })
		out[#out + 1] = P("smile", "Block", ox, oy - 0.18, oz - 0.43, 0.22, 0.08, 0.06, "7A2C12", { anchor = a, cast = false, bob = bob, spin = sp })
		out[#out + 1] = P("flameTip", "Block", ox, oy + 0.70, oz, 0.38, 0.64, 0.36, p.wisp, { anchor = a, mat = "Neon", tr = 0.05, cast = false, rot = { 0, 0, rad(10) }, bob = bob, spin = sp })
		out[#out + 1] = P("flameTip2", "Block", ox + 0.16, oy + 1.08, oz, 0.22, 0.42, 0.22, p.wispHot, { anchor = a, mat = "Neon", tr = 0.05, cast = false, rot = { 0, 0, rad(-16) }, bob = bob, spin = sp })
		out[#out + 1] = P("flameL", "Block", ox - 0.46, oy + 0.52, oz, 0.20, 0.36, 0.20, p.wispHot, { anchor = a, mat = "Neon", tr = 0.08, cast = false, rot = { 0, 0, rad(38) }, bob = bob, spin = sp })
		out[#out + 1] = P("flameR", "Block", ox + 0.48, oy + 0.46, oz, 0.20, 0.32, 0.20, p.wispHot, { anchor = a, mat = "Neon", tr = 0.08, cast = false, rot = { 0, 0, rad(-34) }, bob = bob, spin = sp })
		out[#out + 1] = P("sparkA", "Ball", ox + 0.92, oy + 0.46, oz + 0.26, 0.15, 0.15, 0.15, p.gem, { anchor = a, mat = "Neon", cast = false, bob = bob, spin = sp })
		out[#out + 1] = P("sparkB", "Ball", ox - 0.88, oy - 0.50, oz + 0.26, 0.15, 0.15, 0.15, p.gem, { anchor = a, mat = "Neon", cast = false, bob = bob, spin = sp })
		return out
	end

	local function magmaShieldHalo(p)
		-- roaring magma eruption shield halo ring: basalt rim + molten lava ring + gold inner ring,
		-- 5 tower shields facing outward (front sector left open so the volcano cap stays visible),
		-- 6 eruption flame jets rising from the ring
		local a = "aura"
		local sp = { speed = 0.42 }
		local out = {}
		add(out, arcXZ("ringLava", 0, 7.25, 0, 4.35, 0, 2 * pi, 14, 0.50, 0.48, p.lava, { mat = "Neon", tr = 0.05, cast = false, anchor = a, spin = sp }))
		add(out, arcXZ("ringRim", 0, 7.25, 0, 4.64, 0, 2 * pi, 16, 0.30, 0.36, p.basaltDark, { anchor = a, spin = sp }))
		add(out, arcXZ("ringInner", 0, 7.25, 0, 3.95, 0, 2 * pi, 12, 0.16, 0.20, p.gold, { mat = "Neon", tr = 0.12, cast = false, anchor = a, spin = sp }))
		for _, deg in ipairs({ 30, 90, 150, 210, 330 }) do
			local ang = rad(deg)
			local c, s2 = cos(ang), sin(ang)
			local ry = pi / 2 - ang
			local tag = tostring(deg)
			out[#out + 1] = P("shield" .. tag, "Block", c * 4.44, 7.56, s2 * 4.44, 1.20, 1.40, 0.18, p.bronzeLight, { anchor = a, rot = { 0, ry, 0 }, spin = sp })
			out[#out + 1] = starDiamond("shieldGem" .. tag, c * 4.30, 7.56, s2 * 4.30, 0.56, p.gem, { mat = "Neon", rot = { 0, ry, 0 }, anchor = a, spin = sp, depth = 0.14 })
			out[#out + 1] = P("shieldCrest" .. tag, "Block", c * 4.44, 8.34, s2 * 4.44, 1.30, 0.16, 0.26, p.gold, { anchor = a, rot = { 0, ry, 0 }, cast = false, spin = sp })
		end
		for i = 0, 5 do
			local ang = rad(i * 60)
			local c, s2 = cos(ang), sin(ang)
			local ry = pi / 2 - ang
			out[#out + 1] = P("jetBase" .. (i + 1), "Block", c * 4.34, 8.08, s2 * 4.34, 0.56, 0.86, 0.56, p.lava, { anchor = a, mat = "Neon", tr = 0.06, cast = false, rot = { 0, ry, 0 }, spin = sp })
			out[#out + 1] = P("jetMid" .. (i + 1), "Block", c * 4.34, 9.04, s2 * 4.34, 0.36, 1.10, 0.36, p.lavaHot, { anchor = a, mat = "Neon", tr = 0.06, cast = false, rot = { 0, ry, 0 }, spin = sp })
			out[#out + 1] = starDiamond("jetTip" .. (i + 1), c * 4.34, 9.82, s2 * 4.34, 0.40, p.core, { mat = "Neon", tr = 0.05, anchor = a, rot = { 0, ry, 0 }, spin = sp })
		end
		return out
	end

	-- ---------------------------------------------------------------- palettes
	local P_BOOT_CLASSIC = { sole = "26242E", trim = "D9A35A", toe = "46424E", toeCap = "C98A3C", instep = "38343F", cuff = "B47A38", gem = "FFB23D", stud = "5A5566", lava = "FF8A2B", plate = "B47A38" }
	local P_BOOT_MAGMA = { sole = "191521", trim = "FFD257", toe = "2B2434", toeCap = "FF8A2B", toeCapMat = "Neon", instep = "241E2E", cuff = "5A3A1E", gem = "FF6A1F", stud = "4A3B58", lava = "FF6A1F", plate = "6A4020" }
	local P_CAPE_CLASSIC = { bronze = "B47A38", bronzeLight = "D9A35A", gold = "F2C25B", gem = "FFB23D", lava = "FF8A2B", plate = "8A5A2A" }
	local P_CAPE_MAGMA = { bronze = "3A2C47", bronzeLight = "6A4020", gold = "FFD257", gem = "FF6A1F", lava = "FF7A1E", plate = "5A2A12" }
	local P_WEAPON_CLASSIC = { bronze = "B47A38", bronzeLight = "D9A35A", gold = "F2C25B", gem = "FFB23D", lava = "FF8A2B", core = "FFE9B8" }
	local P_WEAPON_MAGMA = { bronze = "3A2C47", bronzeLight = "5A3A1E", gold = "FFD257", gem = "FF6A1F", lava = "FF6A1F", core = "FFE2A0" }
	local P_HEAD_CLASSIC = { basalt = "4A4554", basaltLight = "6B6474", basaltDark = "2E2836", lava = "FF7A1E", lavaHot = "FFB23D", core = "FFE9B8", gem = "FFB23D", gold = "F2C25B", smoke = "C9C4C0" }
	local P_HEAD_MAGMA = { basalt = "241E2E", basaltLight = "3A2C47", basaltDark = "1A1622", lava = "FF5A1F", lavaHot = "FF9A2E", core = "FFE2A0", gem = "FF6A1F", gold = "FFD257", smoke = "D8C8C0" }
	local P_AURA_CLASSIC = { wisp = "FF8A2B", wispHot = "FFD257", core = "FFE9B8", gem = "FFB23D", lava = "FF6A1F", lavaHot = "FFB23D", basaltDark = "2E2836", bronzeLight = "C98A3C", gold = "F2C25B" }
	local P_AURA_MAGMA = { wisp = "FF5A1F", wispHot = "FFB347", core = "FFE2A0", gem = "FF6A1F", lava = "FF4A12", lavaHot = "FF9A2E", basaltDark = "1A1622", bronzeLight = "6A4020", gold = "FFD257" }

	-- ---------------------------------------------------------------- hero definition
	local function buildSchema()
		local group = "Blender_BASTION"
		return {
			name = "BASTION", title = "돌가온", rig = "Blender",
			skins = { "classic", "magma_king" }, defaultSkin = "classic",
			anchors = {
				root = { joint = { 0, 0, 0 }, limb = "root" },
				head = { joint = { 0, 3.30, -3.90 + ZOFF }, limb = "root" },
				earL = { joint = { -1.20, 3.40, -3.20 + ZOFF }, limb = "root", sign = -1 },
				earR = { joint = { 1.20, 3.40, -3.20 + ZOFF }, limb = "root", sign = 1 },
				handL = { joint = { -3.42, 1.66, -1.75 + ZOFF }, limb = "root", sign = -1 },
				handR = { joint = { 3.42, 1.66, -1.75 + ZOFF }, limb = "root", sign = 1 },
				footL = { joint = { -1.18, 0.55, -1.90 + ZOFF }, limb = "root", sign = -1 },
				footR = { joint = { 1.18, 0.55, -1.90 + ZOFF }, limb = "root", sign = 1 },
				capeL = { joint = { -3.05, 4.55, 0.35 + ZOFF }, limb = "root", sign = -1 },
				capeR = { joint = { 3.05, 4.55, 0.35 + ZOFF }, limb = "root", sign = 1 },
				aura = { joint = { 0, 0, ZOFF }, limb = "root" },
			},
			body = {
				rig = "Blender",
				height = 10.0,
				groups = { group },
				bounds = {
					[group] = { min = { -4.603, 0.000, -5.351 }, max = { 4.603, 10.000, 3.983 } },
				},
			},
			layers = {
				body = {},
				shoes = {
					{ id = "classic_basalt_boots", slot = "shoes", skin = "classic", minStage = 1, parts = rockBoots(P_BOOT_CLASSIC) },
					{ id = "classic_ember_treads", slot = "shoes", skin = "classic", minStage = 5, parts = emberTreads(P_BOOT_CLASSIC) },
					{ id = "classic_molten_greaves", slot = "shoes", skin = "classic", minStage = "ult", parts = moltenGreaves(P_BOOT_CLASSIC) },
					{ id = "magma_obsidian_boots", slot = "shoes", skin = "magma_king", minStage = 1, parts = rockBoots(P_BOOT_MAGMA) },
					{ id = "magma_ember_treads", slot = "shoes", skin = "magma_king", minStage = 5, parts = emberTreads(P_BOOT_MAGMA) },
					{ id = "magma_molten_greaves", slot = "shoes", skin = "magma_king", minStage = "ult", parts = moltenGreaves(P_BOOT_MAGMA) },
				},
				cape = {
					{ id = "classic_bronze_rim_collar", slot = "cape", skin = "classic", minStage = 1, parts = rimCollar(P_CAPE_CLASSIC) },
					{ id = "classic_bronze_pauldrons", slot = "cape", skin = "classic", minStage = 5, parts = pauldrons(P_CAPE_CLASSIC) },
					{ id = "classic_molten_pauldrons", slot = "cape", skin = "classic", minStage = "ult", parts = moltenPauldrons(P_CAPE_CLASSIC) },
					{ id = "magma_gold_rim_collar", slot = "cape", skin = "magma_king", minStage = 1, parts = rimCollar(P_CAPE_MAGMA) },
					{ id = "magma_obsidian_pauldrons", slot = "cape", skin = "magma_king", minStage = 5, parts = pauldrons(P_CAPE_MAGMA) },
					{ id = "magma_molten_pauldrons", slot = "cape", skin = "magma_king", minStage = "ult", parts = moltenPauldrons(P_CAPE_MAGMA) },
				},
				weapon = {
					{ id = "classic_rune_gauntlets", slot = "weapon", skin = "classic", minStage = 5, parts = runeGauntlets(P_WEAPON_CLASSIC) },
					{ id = "classic_magma_fists", slot = "weapon", skin = "classic", minStage = "ult", parts = magmaFists(P_WEAPON_CLASSIC) },
					{ id = "magma_rune_gauntlets", slot = "weapon", skin = "magma_king", minStage = 5, parts = runeGauntlets(P_WEAPON_MAGMA) },
					{ id = "magma_magma_fists", slot = "weapon", skin = "magma_king", minStage = "ult", parts = magmaFists(P_WEAPON_MAGMA) },
				},
				headgear = {
					{ id = "classic_volcano_cap", slot = "headgear", skin = "classic", minStage = 9, parts = volcanoCap(P_HEAD_CLASSIC) },
					{ id = "classic_eruption_crown", slot = "headgear", skin = "classic", minStage = "ult", parts = eruptionCrown(P_HEAD_CLASSIC) },
					{ id = "magma_volcano_cap", slot = "headgear", skin = "magma_king", minStage = 9, parts = volcanoCap(P_HEAD_MAGMA) },
					{ id = "magma_eruption_crown", slot = "headgear", skin = "magma_king", minStage = "ult", parts = eruptionCrown(P_HEAD_MAGMA) },
				},
				aura = {
					{ id = "classic_ember_wisp", slot = "aura", skin = "classic", minStage = 9, maxStage = 9, parts = emberWisp(P_AURA_CLASSIC) },
					{ id = "classic_magma_shield_halo", slot = "aura", skin = "classic", minStage = "ult", parts = magmaShieldHalo(P_AURA_CLASSIC) },
					{ id = "magma_ember_wisp", slot = "aura", skin = "magma_king", minStage = 9, maxStage = 9, parts = emberWisp(P_AURA_MAGMA) },
					{ id = "magma_magma_shield_halo", slot = "aura", skin = "magma_king", minStage = "ult", parts = magmaShieldHalo(P_AURA_MAGMA) },
				},
			},
			bodyOverrides = {
				{ id = "magma_king_obsidian_body", skin = "magma_king", groups = { [group] = { tint = { 0.80, 0.66, 0.78 } } } },
				{ id = "classic_ult_ember_glow", skin = "classic", stage = "ult", groups = { [group] = { tint = { 1.0, 0.80, 0.56 } } } },
				{ id = "magma_king_ult_ember_glow", skin = "magma_king", stage = "ult", groups = { [group] = { tint = { 1.0, 0.64, 0.42 } } } },
			},
		}
	end

	BastionLayers.schema = buildSchema()

	function BastionLayers.resolve(options)
		return HL.resolve(BastionLayers.schema, options)
	end

	-- Charge 0..100 -> evolution stage; an active ultimate always shows the ULT stage.
	function BastionLayers.stageForCharge(charge, ult)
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

	-- BASTION is a single MeshPart (no per-limb Blender groups), so its HeroAnim pose carries no limb
	-- table; the layered outfit simply follows the whole-model basis. Limb channels stay supported for
	-- completeness if a limb table is ever supplied.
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

	-- Creates the layer runtime on one actor model. meshes = { Blender_BASTION MeshPart } (or rows),
	-- scale = model scale (S.roles.BASTION.scale * 0.95), base = initial root CFrame,
	-- opts = optional { skin, stage } to build straight into that outfit.
	function BastionLayers.install(model, meshes, scale, base, opts)
		local st = {
			model = model, scale = tonumber(scale) or 1, base = base or C.new(),
			anchors = BastionLayers.schema.anchors, rows = {}, folder = nil,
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
		BastionLayers.apply(st, opts.skin or BastionLayers.DEFAULT_SKIN, opts.stage or 1)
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
	function BastionLayers.apply(st, skin, stage)
		local res = BastionLayers.resolve({ skin = skin, stage = stage })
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
		BastionLayers.pose(st, st.base, st.scale, 0, false, 0, nil)
		return res
	end

	-- Moves every layered part with the actor basis (whole-mesh squash/stretch via pose.sx/sy,
	-- lift, lean, roll) plus orbit spin/bob for the wisp, halo ring and eruption crown.
	function BastionLayers.pose(st, base, scale, t, moving, punch, pose)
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

	-- Destroys every layered part and restores the base MeshPart exactly as installed.
	function BastionLayers.clear(st)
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

	function BastionLayers.summary(st)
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

	return BastionLayers
end

return factory
