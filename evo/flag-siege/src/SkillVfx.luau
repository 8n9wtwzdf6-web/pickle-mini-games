-- EVO v6 SkillVfx — per-hero signature skill VFX, ground telegraphs and turret range auras.
-- v6 "화려한 스킬": heroes are now ~3 studs tall (Siege.roles scale 0.49/0.39/0.33), so every clip is
-- re-choreographed as a multi-layer spectacle that towers over them: white-hot cores, saturated
-- outer halos, vertical height (beams to 14 studs), layered shockwave rings, bursts and orbiting
-- petals — all still within the pooled cell budget (8 slots x 30 cells).
-- Built like CombatVfx / UniteVfx: factory(R) -> Vfx, client-only, zero new server traffic.
--
-- Design: every visual is first computed by the pure functions `SkillVfx.geometry(effect, age)`,
-- `SkillVfx.telegraph(role, ...)` and `SkillVfx.turretGeometry(t, active)` as plain numeric
-- primitives:  { s = "disc"|"box"|"ball", x, y, z, r | sx,sy,sz, yaw, hex, a (transparency 0..1), m }.
-- The Roblox client maps those primitives onto a small fixed pool of Neon parts (Workspace.SkillVfx),
-- and the software 3D showcase renderer evaluates the exact same functions under Lune, so the video
-- shows the real v5 skill math.
--
-- Kit numbers mirror Siege.luau (never invented): RUBIT reach 11.5 / dash 13, BASTION reach 10.5 /
-- slam cone 8.5 / ult push 11, LUMI reach 14 / heal circle 13 / ult radius 18.
--
-- Hero identity:
--   RUBIT   (루빗, assassin)   cyan-white slash arcs, crimson scarf dash + afterimages, violet phantom
--                               decoy, spinning golden crescent ultimate.
--   BASTION (돌가온, tank)      amber seismic stomp, molten slam cone + knock arrows, magma ring
--                               eruption ultimate with flame pillars.
--   LUMI    (빛모아, mage)      sky-cyan light orb volley, green healing circle, radiant feather nova.
return function(R)
	local V, C, I, E, K = R.Vector3, R.CFrame, R.Instance, R.Enum, R.Color3
	local v, c = V.new, C.new
	local PT = E.PartType
	local MATS = { Neon = E.Material.Neon, SmoothPlastic = E.Material.SmoothPlastic, Glass = E.Material.Glass }

	local SkillVfx = {}
	SkillVfx.FOLDER = "SkillVfx"
	SkillVfx.POOL_SLOTS = 8
	SkillVfx.POOL_CELLS = 30
	SkillVfx.TELEGRAPH_CELLS = 18
	SkillVfx.TURRET_AURA_R = 5.2
	SkillVfx.TURRET_AURAS = 36 -- 12 turrets x 3 pooled cells
	SkillVfx.TURRET_BEAM_LEN = 5.2
	SkillVfx.TURRET_Y = 0.186
	SkillVfx.TURRET_CORE_Y = 1.316 -- glowing foot ring just above the v6 turret plinth (top 1.30)
	SkillVfx.TURRET_BEAM_Y = 9.30 -- scan beam sweeps at the v6 floating beacon height (BattlefieldMap.TURRET.orbY)
	SkillVfx.DURS = { hit = 0.20, pop = 0.24, dash = 0.32, crescent = 0.95, lava = 0.95, nova = 0.95, slam = 0.42, heal = 0.50, phantom = 0.50, slash = 0.26, stomp = 0.30, orb = 0.34 }
	SkillVfx.TEAM = { [-1] = "4EE6FF", [0] = "FFC44A", [1] = "FF8A62" }

	-- 12 lane turrets, identical to BattlefieldMap.TURRET (|x| = 22 / 38, lanes z = -30.6 / 0 / +30.6).
	SkillVfx.TURRETS = {}
	for _, sx in ipairs({ -1, 1 }) do
		for _, lz in ipairs({ -30.6, 0, 30.6 }) do
			for _, lx in ipairs({ 22, 38 }) do
				SkillVfx.TURRETS[#SkillVfx.TURRETS + 1] = { x = sx * lx, z = lz, team = sx < 0 and -1 or 1 }
			end
		end
	end

	SkillVfx.KITS = {
		RUBIT = {
			ko = "루빗", style = "달빛 가속 · 그림자 잔상", reach = 11.5, dashLen = 13, skillR = 0, ultR = 7.5,
			basic = { kind = "slash" }, skill = { kind = "phantom" }, ult = { kind = "crescent" }, dash = { kind = "dash" },
			palette = { primary = "EAFBFF", accent = "52E8FF", hot = "FF3B5C", ult = "FFD45E", deep = "B07CFF", spark = "FFE08A", magenta = "D96BFF" },
		},
		BASTION = {
			ko = "돌가온", style = "대지 강타 · 용암 방벽", reach = 10.5, dashLen = 9.5, skillR = 8.5, skillArc = 0.733, ultR = 11, push = 6.5,
			basic = { kind = "stomp" }, skill = { kind = "slam" }, ult = { kind = "lava" }, dash = { kind = "dash" },
			palette = { primary = "FFE1A8", accent = "FF9B3D", hot = "FF6A1F", ult = "FF5A1F", deep = "8A3B12", rock = "F5E6C8", ember = "FFB24D", white = "FFF0D0" },
		},
		LUMI = {
			ko = "빛모아", style = "빛깃 폭격 · 치유 성역", reach = 14, dashLen = 9.5, skillR = 13, ultR = 18, heal = 155,
			basic = { kind = "orb" }, skill = { kind = "heal" }, ult = { kind = "nova" }, dash = { kind = "dash" },
			palette = { primary = "F4FEFF", accent = "7DE8FF", hot = "6FE8B0", ult = "FFE9A8", deep = "2C9E8A", star = "FFE9A8", prism = "B8F4FF", aurora = "C9FFE8", sapphire = "1B2BA8", indigo = "2E1C8C", teal = "0B6B66" },
		},
	}

	local function clamp(x, a, b)
		if x < a then return a elseif x > b then return b end
		return x
	end

	--============================================================ pure geometry primitives
	local function disc(x, y, z, r, h, hex, a, yaw)
		return { s = "disc", x = x, y = y, z = z, r = r, h = h, c = hex, a = a, yaw = yaw or 0 }
	end
	local function box(x, y, z, sx, sy, sz, hex, a, ry, rx, rz, m)
		return { s = "box", x = x, y = y, z = z, sx = sx, sy = sy, sz = sz, c = hex, a = a, ry = ry or 0, rx = rx or 0, rz = rz or 0, m = m }
	end
	local function ball(x, y, z, r, hex, a)
		return { s = "ball", x = x, y = y, z = z, r = r, c = hex, a = a }
	end
	-- Direction for yaw angle `y` (Roblox CFrame.Angles(0, y, 0) maps +X to (cos y, 0, -sin y)).
	local function dirAt(yaw, da)
		local y = yaw + (da or 0)
		return math.cos(y), -math.sin(y)
	end
	local function ring(out, cx, cz, y, r, n, chord, height, width, hex, a, phase)
		for i = 0, n - 1 do
			local ang = (phase or 0) + i * 2 * math.pi / n
			local dx, dz = math.cos(ang), math.sin(ang)
			-- v6 fix: tangent orientation (local +X along (-dz, dx)) so the n boxes close into a real ring;
			-- v5 pointed them radially, which read as spokes instead of a shockwave ring.
			out[#out + 1] = box(cx + dx * r, y, cz + dz * r, chord, height, width, hex, a, math.atan2(-dx, -dz))
		end
	end

	-- Pure: duration of an effect kind for a role.
	function SkillVfx.duration(kind, role)
		return SkillVfx.DURS[kind] or ((SkillVfx.KITS[role] or SkillVfx.KITS.RUBIT).basic.dur or 0.30)
	end

	-- Pure: build an effect record. fx/fz are normalised; kind defaults to the role's basic attack.
	function SkillVfx.descriptor(kind, role, x, z, fx, fz, opts)
		local kit = SkillVfx.KITS[role] or SkillVfx.KITS.RUBIT
		if not kit then kit = SkillVfx.KITS.RUBIT end
		opts = type(opts) == "table" and opts or {}
		x, z = tonumber(x) or 0, tonumber(z) or 0
		fx, fz = tonumber(fx) or 1, tonumber(fz) or 0
		local len = math.sqrt(fx * fx + fz * fz)
		if len < 1e-6 then fx, fz = 1, 0 else fx, fz = fx / len, fz / len end
		return {
			kind = kind or kit.basic.kind, role = role, x = x, z = z, fx = fx, fz = fz,
			dur = opts.dur or SkillVfx.duration(kind or kit.basic.kind, role),
			seed = tonumber(opts.seed) or 0, hex = opts.hex,
		}
	end

	-- Pure: effect record + age (seconds) -> list of primitives (empty once the clip has finished).
	function SkillVfx.geometry(e, age)
		local out = {}
		if type(e) ~= "table" then return out end
		local age = tonumber(age) or 0
		if age < 0 or age >= e.dur then return out end
		local kit = SkillVfx.KITS[e.role] or SkillVfx.KITS.RUBIT
		local pal = kit.palette
		local kind = e.kind
		local k = clamp(age / e.dur, 0, 1)
		local ease = 1 - (1 - k) * (1 - k)
		local x, z, fx, fz = e.x, e.z, e.fx, e.fz
		local yaw0 = math.atan2(-fz, fx)
		local seed = e.seed or 0

		if kind == "hit" then
			local hex = e.hex or pal.ult
			out[#out + 1] = disc(x, 0.345, z, 0.7 + 2.4 * ease, 0.05, hex, 0.22 + 0.68 * k)
			out[#out + 1] = disc(x, 0.365, z, 0.4 + 1.2 * ease, 0.05, "FFF6E8", 0.25 + 0.65 * k)
			for i = 0, 3 do
				local ang = i * 0.5 * math.pi + seed * 0.7
				local dx, dz = math.cos(ang), math.sin(ang)
				local rr = 1.1 + 1.8 * ease
				out[#out + 1] = box(x + dx * rr, 1.6 + 0.9 * ease, z + dz * rr, 1.2 * (1 - 0.5 * k), 0.14, 0.16, "FFF6E8", 0.15 + 0.75 * k, math.atan2(-dz, dx))
			end
			out[#out + 1] = ball(x, 1.6 + 1.0 * ease, z, 0.72 * (1 - 0.6 * k), hex, 0.15 + 0.7 * k)
			out[#out + 1] = ball(x, 1.7 + 1.0 * ease, z, 0.42 * (1 - 0.55 * k), "FFF6E8", 0.10 + 0.6 * k)

		elseif kind == "pop" then
			out[#out + 1] = disc(x, 0.345, z, 0.5 + 1.6 * ease, 0.05, pal.deep, 0.25 + 0.65 * k)
			for i = 0, 2 do
				local ang = seed + i * 2.1
				out[#out + 1] = ball(x + math.cos(ang) * (0.6 + 0.9 * ease), 1.2 + 0.8 * ease, z + math.sin(ang) * (0.6 + 0.9 * ease), 0.36 * (1 - 0.5 * k), pal.accent, 0.2 + 0.7 * k)
			end

		elseif kind == "slash" then -- RUBIT basic: wide dual-layered cyan-white slash arcs + trailing golden sparks
			local R = kit.reach * (0.34 + 0.62 * ease)
			local y = 2.2 + 0.45 * ease
			local n, span = 7, 2.2
			local chord = R * span / n * 1.04
			for i = 1, n do
				local a = -span / 2 + span * (i - 0.5) / n
				local dx, dz = dirAt(yaw0, a)
				local col = i >= 4 and pal.primary or pal.accent
				out[#out + 1] = box(x + dx * R, y, z + dz * R, chord, 0.24, 0.66, col, 0.08 + 0.76 * k, yaw0 + a)
			end
			local R2 = R * 0.68
			for i = 1, 4 do
				local a = -0.7 + 1.4 * (i - 0.5) / 4
				local dx, dz = dirAt(yaw0, a)
				out[#out + 1] = box(x + dx * R2, y - 0.36, z + dz * R2, R2 * 1.4 / 4 * 1.04, 0.16, 0.34, pal.accent, 0.28 + 0.62 * k, yaw0 + a)
			end
			for i = 1, 4 do
				local a = span / 2 - (i - 1) * 0.16
				local dx, dz = dirAt(yaw0, a)
				local rr = R * (1.04 - 0.05 * i)
				out[#out + 1] = ball(x + dx * rr, y + 0.18 * math.sin(i * 1.7 + k * 6.0), z + dz * rr, 0.34 * (1 - 0.3 * k), pal.spark, 0.12 + 0.7 * k)
			end

		elseif kind == "stomp" then -- BASTION basic: layered orange-gold seismic shockwave ring + flying rock shards
			local R = kit.reach * (0.30 + 0.65 * ease)
			ring(out, x, z, 0.34, R, 10, R * 2 * math.tan(math.pi / 10) * 1.02, 0.09, 0.44, pal.accent, 0.14 + 0.70 * k)
			ring(out, x, z, 0.36, R * 0.70, 8, R * 0.70 * 2 * math.tan(math.pi / 8) * 1.02, 0.07, 0.30, pal.primary, 0.20 + 0.66 * k)
			for i = 1, 4 do
				local a = -0.74 + 1.48 * (i - 0.5) / 4
				local dx, dz = dirAt(yaw0, a)
				local rr = R * 0.82
				out[#out + 1] = box(x + dx * rr, 0.365, z + dz * rr, rr * 1.48 / 4 * 1.05, 0.16, 0.85, pal.primary, 0.14 + 0.72 * k, yaw0 + a)
			end
			for i = 0, 3 do
				local ang = seed + i * 1.57 + 0.4
				local rr = R * (0.62 + 0.12 * (i % 2))
				out[#out + 1] = ball(x + math.cos(ang) * rr, 0.55 + 1.9 * ease, z + math.sin(ang) * rr, 0.52 * (1 - 0.45 * k), (i % 2 == 0) and pal.rock or pal.hot, 0.24 + 0.52 * k)
			end
			out[#out + 1] = ball(x + fx * kit.reach * 0.55, 2.3, z + fz * kit.reach * 0.55, 0.8 * (1 - 0.5 * k), pal.primary, 0.12 + 0.7 * k)

		elseif kind == "orb" then -- LUMI basic: glowing 3-orb prismatic cyan-gold star volley with comet tails
			local reach = kit.reach
			local ended = k > 0.70 and (k - 0.70) / 0.30 or 0
			for i = -1, 1 do
				local off = i * 0.14
				local dx, dz = dirAt(yaw0, off)
				local d = 1.2 + (reach - 1.2) * ease
				local wob = math.sin(k * math.pi * 2 + i) * 0.35 * (1 - k)
				local px, pz = x + dx * d - dz * wob, z + dz * d + dx * wob
				local py = 2.2 + 0.30 * math.sin(k * 6.28 + i)
				out[#out + 1] = ball(px, py, pz, 0.58, pal.primary, 0.06 + 0.36 * k)
				out[#out + 1] = ball(px, py, pz, 0.36, pal.star, 0.10 + 0.30 * k)
				out[#out + 1] = ball(px - dx * 1.1, py, pz - dz * 1.1, 0.36, pal.accent, 0.22 + 0.48 * k)
				out[#out + 1] = box(px - dx * 2.6, py, pz - dz * 2.6, 2.4, 0.12, 0.14, pal.accent, 0.30 + 0.55 * k, yaw0 + off)
				out[#out + 1] = box(px - dx * 4.0, py, pz - dz * 4.0, 1.4, 0.10, 0.10, pal.primary, 0.45 + 0.45 * k, yaw0 + off)
			end
			if k < 0.5 then
				out[#out + 1] = disc(x + fx * 1.0, 2.6, z + fz * 1.0, 0.9 + 0.8 * k, 0.05, pal.primary, 0.2 + 1.4 * k)
			end
			if ended > 0 then
				out[#out + 1] = disc(x + fx * reach * 0.95, 0.345, z + fz * reach * 0.95, 1.1 + 2.4 * ended, 0.05, pal.accent, 0.2 + 0.7 * ended)
				out[#out + 1] = ball(x + fx * reach * 0.95, 2.4, z + fz * reach * 0.95, 1.0 * (1 - 0.5 * ended), pal.prism, 0.2 + 0.6 * ended)
			end

		elseif kind == "dash" then -- Q dash: afterimage silhouettes + speed streaks + crimson lightning ribbon + landing ring
			local L = kit.dashLen
			local rubit = e.role == "RUBIT"
			local sx0, sz0 = x - fx * L, z - fz * L
			local ghosts = rubit and 5 or 3
			for i = 1, ghosts do
				local q = i / (ghosts + 1)
				local px, pz = sx0 + fx * L * q, sz0 + fz * L * q
				local tr = clamp(0.40 + 0.52 * k, 0, 1)
				local hex = (rubit and i % 2 == 0) and pal.hot or pal.accent
				out[#out + 1] = box(px, 0.36 + 1.35, pz, 1.15, 2.35, 0.85, hex, tr, yaw0, 0, 0, "SmoothPlastic")
				out[#out + 1] = ball(px + fx * 0.2, 0.36 + 2.95, pz + fz * 0.2, 0.55, pal.primary, tr)
			end
			out[#out + 1] = box(x - fx * L * 0.5, 0.9, z - fz * L * 0.5, L * 0.8, 0.12, 0.18, pal.primary, 0.25 + 0.65 * k, yaw0)
			out[#out + 1] = box(x - fx * L * 0.5, 2.2, z - fz * L * 0.5, L * 0.7, 0.14, 0.24, pal.accent, 0.30 + 0.60 * k, yaw0)
			if rubit then
				-- blazing crimson lightning ribbon: three staggered bolts trailing the dash
				for i = 0, 2 do
					local q = 0.30 + i * 0.28
					local bx, bz = sx0 + fx * L * q, sz0 + fz * L * q
					local side = (i % 2 == 0) and 1 or -1
					out[#out + 1] = box(bx - fz * side * 0.35, 1.25 + 0.55 * i, bz + fx * side * 0.35, L * 0.30, 0.20, 0.42, "FF2D55", 0.10 + 0.66 * k, yaw0 + side * 0.35)
				end
				out[#out + 1] = box(x - fx * L * 0.5, 3.2, z - fz * L * 0.5, L * 0.62, 0.16, 0.22, "FF3B5C", 0.18 + 0.62 * k, yaw0)
			end
			local segs = rubit and 8 or 6
			local rr = 1.4 + 2.4 * ease
			ring(out, x, z, 0.345, rr, segs, rr * 2 * math.tan(math.pi / segs) * 1.02, 0.07, 0.34, pal.primary, 0.18 + 0.68 * k)
			out[#out + 1] = disc(x, 0.34, z, 1.2 + 2.2 * ease, 0.05, pal.accent, 0.25 + 0.65 * k)

		elseif kind == "phantom" then -- RUBIT E: luminous violet-magenta burst + rune ring + clone shimmer
			local RR = 1.5 + 2.6 * ease
			out[#out + 1] = disc(x, 0.345, z, 1.0 + 3.0 * ease, 0.05, pal.deep, 0.20 + 0.70 * k)
			ring(out, x, z, 0.35, RR, 8, RR * 2 * math.tan(math.pi / 8) * 1.02, 0.07, 0.32, pal.magenta, 0.18 + 0.66 * k)
			out[#out + 1] = box(x, 0.36 + 1.55 + 0.9 * ease, z, 1.15, 2.35, 0.85, pal.deep, 0.28 + 0.55 * k, yaw0, 0, 0, "SmoothPlastic")
			out[#out + 1] = ball(x, 0.36 + 2.95 + 0.9 * ease, z, 0.55, pal.magenta, 0.24 + 0.55 * k)
			for i = 0, 3 do
				local ang = seed * 0.9 + i * 1.57 + 0.4
				local rr = 1.6 + 2.2 * ease
				out[#out + 1] = ball(x + math.cos(ang) * rr, 0.7 + 2.6 * ease + 0.3 * (i % 2), z + math.sin(ang) * rr, 0.42 * (1 - 0.4 * k), pal.magenta, 0.14 + 0.66 * k)
			end
			out[#out + 1] = disc(x, 0.365, z, 0.7 + 1.6 * ease, 0.05, pal.accent, 0.30 + 0.55 * k)

		elseif kind == "slam" then -- BASTION E: +-42 deg blazing molten cone + lava fissure rays + rising flame wall crest
			local R, arc = kit.skillR, kit.skillArc
			local tr = 0.28 + 0.60 * k
			for i = 1, 5 do
				local a = -arc + 2 * arc * (i - 0.5) / 5
				local dx, dz = dirAt(yaw0, a)
				local mid = (1.2 + R) / 2
				local w = (2 * arc * mid) / 5 * 1.04
				out[#out + 1] = box(x + dx * mid, 0.342, z + dz * mid, R - 1.2, 0.05, w, pal.accent, tr, yaw0 + a)
			end
			for i = 1, 4 do
				local a = -arc + 2 * arc * (i - 0.5) / 4
				local dx, dz = dirAt(yaw0, a)
				out[#out + 1] = box(x + dx * R, 0.352, z + dz * R, R * 2 * arc / 4 * 1.05, 0.10, 0.40, pal.primary, 0.16 + 0.68 * k, yaw0 + a)
			end
			out[#out + 1] = disc(x, 0.36, z, 1.5 + 7.0 * ease, 0.07, pal.hot, 0.15 + 0.70 * k)
			for i = 1, 4 do
				local off = (i - 1.5) * 0.37
				local dx, dz = dirAt(yaw0, off)
				local rr = 1.4 + (R - 1.9) * 0.5 * ease
				out[#out + 1] = box(x + dx * rr, 0.36, z + dz * rr, (R - 1.9) * ease + 0.8, 0.055, 0.20, pal.ult, 0.12 + 0.66 * k, yaw0 + off)
			end
			local wallH = 1.1 + 2.6 * ease
			for i = 1, 5 do
				local a = -arc + 2 * arc * (i - 0.5) / 5
				local dx, dz = dirAt(yaw0, a)
				out[#out + 1] = box(x + dx * R, 0.36 + wallH / 2, z + dz * R, 0.62, wallH, 0.5, (i % 2 == 1) and pal.primary or pal.accent, 0.18 + 0.62 * k, yaw0 + a)
			end
			for i = 1, 3 do
				local a = -arc + 2 * arc * (i - 0.5) / 3
				local dx, dz = dirAt(yaw0, a)
				out[#out + 1] = ball(x + dx * R, 0.36 + wallH + 0.2, z + dz * R, 0.42 * (1 - 0.4 * k), pal.ult, 0.14 + 0.62 * k)
			end

		elseif kind == "heal" then -- LUMI E: rotating sky-cyan & emerald mandala + 6 rising beam pillars + glyph crosses
			local R = kit.skillR
			out[#out + 1] = disc(x, 0.338, z, math.max(0.35, R * ease), 0.04, pal.hot, 0.80 + 0.15 * k)
			local rr1 = 1.4 + (R - 1.4) * ease
			ring(out, x, z, 0.346, rr1, 10, rr1 * 2 * math.tan(math.pi / 10) * 1.02, 0.06, 0.36, "77FFAD", 0.15 + 0.68 * k, k * 0.7)
			local rr2 = 2.4 + (R - 2.4) * 0.62 * ease
			ring(out, x, z, 0.350, rr2, 4, rr2 * 2 * math.tan(math.pi / 4) * 1.02, 0.055, 0.30, "A8FFE0", 0.20 + 0.62 * k, -k * 1.1)
			for i = 0, 5 do
				local ang = seed * 1.3 + i * math.pi / 3
				local rr = R * (0.40 + 0.16 * (i % 2)) * (0.4 + 0.6 * ease)
				local h = 1.6 + 3.4 * ease + 0.4 * (i % 2)
				out[#out + 1] = box(x + math.cos(ang) * rr, 0.34 + h / 2, z + math.sin(ang) * rr, 0.42, h, 0.42, pal.primary, 0.18 + 0.60 * k, 0)
			end
			for i = 0, 3 do
				local ang = seed * 0.8 + i * 1.57
				local rr = 2.2 + 6.0 * ease * ((i % 2 == 0) and 1 or 0.6)
				local px, pz = x + math.cos(ang) * rr, z + math.sin(ang) * rr
				local py = 1.2 + 3.0 * ease + 0.3 * (i % 2)
				local tr = 0.15 + 0.62 * k
				out[#out + 1] = box(px, py, pz, 0.92, 0.17, 0.26, "A8FFE0", tr, 0)
				out[#out + 1] = box(px, py, pz, 0.26, 0.92, 0.26, "A8FFE0", tr, 0)
			end

		elseif kind == "crescent" then -- RUBIT ult: twin giant golden crescent blades + towering beam + double ring + 8 petals
			local R = kit.ultR
			local r = 2.2 + (R - 2.2) * ease
			for b = 0, 1 do
				local base = k * math.pi * 2 * 1.4 + b * math.pi
				for i = 0, 4 do
					local aa = base + (-0.66 + i * 0.33)
					local dx, dz = dirAt(yaw0, aa)
					out[#out + 1] = box(x + dx * r, 2.5 + 0.5 * math.sin(k * 3.14 + b), z + dz * r, r * 0.38, 0.38, (b == 0) and 1.35 or 1.0, (b == 0) and pal.ult or pal.primary, 0.06 + 0.74 * k, yaw0 + aa)
				end
			end
			out[#out + 1] = disc(x, 0.345, z, 1.4 + (R - 1.4) * ease, 0.05, pal.ult, 0.26 + 0.60 * k)
			out[#out + 1] = disc(x, 0.365, z, 0.8 + R * 0.55 * ease, 0.05, "FF3B5C", 0.34 + 0.55 * k)
			local rr = 1.6 + (R - 1.6) * ease
			ring(out, x, z, 0.352, rr, 6, rr * 2 * math.tan(math.pi / 6) * 1.02, 0.06, 0.34, pal.ult, 0.16 + 0.66 * k, k * 1.6)
			for i = 0, 7 do
				local aa = -k * math.pi * 2 * 1.6 + i * math.pi / 4
				local dx, dz = dirAt(yaw0, aa)
				local pr = r * (0.86 + 0.08 * (i % 2))
				out[#out + 1] = ball(x + dx * pr, 2.6 + 0.7 * math.sin(k * 6.28 + i), z + dz * pr, 0.30, pal.spark, 0.12 + 0.66 * k)
			end
			local H = 5.5 + 7.0 * ease
			out[#out + 1] = box(x, 0.345 + H / 2, z, 1.2, H, 1.2, pal.ult, 0.28 + 0.50 * k, 0)
			out[#out + 1] = box(x, 0.345 + H * 0.46, z, 0.5, H * 0.92, 0.5, pal.primary, 0.16 + 0.5 * k, 0)
			out[#out + 1] = ball(x, 0.345 + H, z, 0.85 * (1 - 0.35 * k), pal.ult, 0.12 + 0.6 * k)

		elseif kind == "lava" then -- BASTION ult: massive crater ring + 12 towering magma pillars + ember dome + white-hot core
			local R = kit.ultR
			out[#out + 1] = disc(x, 0.345, z, 2.0 + (R - 2.0) * ease, 0.07, pal.ult, 0.15 + 0.62 * k)
			out[#out + 1] = disc(x, 0.365, z, 1.0 + R * 0.62 * ease, 0.06, pal.accent, 0.24 + 0.62 * k)
			local rr = math.max(0.4, R * 0.94 * ease)
			ring(out, x, z, 0.36, rr, 8, rr * 2 * math.tan(math.pi / 8) + 0.1, 0.08, 0.42, pal.primary, 0.14 + 0.68 * k)
			for i = 0, 11 do
				local ang = i * math.pi / 6 + 0.25
				local dx, dz = math.cos(ang), math.sin(ang)
				local pr = R * 0.94 * (0.55 + 0.45 * ease)
				local st = clamp((k - i * 0.030) / 0.55, 0, 1)
				local h = (1.6 + 5.8 * st) * (1 - 0.35 * k)
				local tr = clamp(0.08 + 0.62 * k + i * 0.012, 0, 1)
				out[#out + 1] = box(x + dx * pr, 0.345 + h / 2, z + dz * pr, 0.72, h, 0.72, (i % 2 == 0) and pal.accent or pal.ult, tr, 0)
				if i % 3 == 0 then
					out[#out + 1] = ball(x + dx * pr, 0.345 + h, z + dz * pr, 0.55 * (1 - 0.25 * k), pal.hot, tr)
				end
			end
			out[#out + 1] = ball(x, 0.345 + 0.4, z, 3.4 + 2.2 * ease, pal.ember, 0.56 + 0.28 * k)
			out[#out + 1] = ball(x, 1.35, z, 1.9 * (1 - 0.45 * k), pal.white, 0.22 + 0.50 * k)

		elseif kind == "nova" then -- LUMI ult: colossal solar-aurora feather nova — cathedral pillar + 12 sweeping wing rays + triple rings
			-- v8 contrast fix: the pale cyan/white v6 nova washed out against the bright cream court under
			-- sky1. Every second wing ray is now a longer, thicker deep-sapphire / royal-indigo OUTER feather
			-- edge framing the bright gold/cyan/green feathers, the outer shockwave ring is deep sapphire and
			-- the inner mandala ring is crisp dark teal (same 30 pooled cells as v6).
			local R = kit.ultR
			for i = 0, 11 do
				local ang = i * math.pi / 6 + k * 0.45
				local dx, dz = math.cos(ang), math.sin(ang)
				if i % 2 == 0 then
					local pr = 1.6 + (R - 1.6) * ease * (0.80 + 0.20 * ((i % 4 == 0) and 1 or 0.72))
					local hex = (i % 6 == 0) and pal.ult or ((i % 6 == 2) and pal.accent or pal.hot)
					out[#out + 1] = box(x + dx * pr, 1.3 + 0.42 * pr + 0.35 * math.sin(k * 6.28 + i), z + dz * pr, 3.8 * (1 - 0.20 * k), 0.44, 1.30, hex, 0.03 + 0.44 * k, math.atan2(-dz, dx), 0, 0.52)
				else
					local pr = 1.9 + (R - 1.9) * ease * (0.86 + 0.14 * (((i % 4) == 1) and 1 or 0.78))
					local hex = ((i % 4) == 1) and pal.sapphire or pal.indigo
					out[#out + 1] = box(x + dx * pr, 1.15 + 0.40 * pr + 0.35 * math.sin(k * 6.28 + i), z + dz * pr, 4.4 * (1 - 0.20 * k), 0.36, 1.52, hex, 0.03 + 0.34 * k, math.atan2(-dz, dx), 0, 0.52)
				end
			end
			-- deep-sapphire outer shockwave ring + crisp dark-teal inner mandala ring + glowing core disc
			local r1 = math.max(0.4, R * ease)
			ring(out, x, z, 0.352, r1, 8, r1 * 2 * math.tan(math.pi / 8) * 1.02, 0.07, 0.46, pal.sapphire, 0.10 + 0.50 * k, k * 0.6)
			local r2 = math.max(0.3, R * 0.62 * ease)
			ring(out, x, z, 0.362, r2, 6, r2 * 2 * math.tan(math.pi / 6) * 1.02, 0.06, 0.40, pal.teal, 0.14 + 0.52 * k, -k * 0.9)
			out[#out + 1] = disc(x, 0.345, z, 0.6 + R * 0.34 * ease, 0.05, pal.primary, 0.40 + 0.42 * k)
			-- towering cyan-gold cathedral light pillar (2 boxes + prism crown)
			local H = 6.5 + 7.5 * ease
			out[#out + 1] = box(x, 0.345 + H / 2, z, 1.5, H, 1.5, pal.accent, 0.40 + 0.38 * k, 0)
			out[#out + 1] = box(x, 0.345 + H * 0.48, z, 0.72, H * 0.96, 0.72, pal.ult, 0.24 + 0.40 * k, 0)
			out[#out + 1] = ball(x, 0.345 + H, z, 0.80 * (1 - 0.3 * k), pal.prism, 0.16 + 0.50 * k)
		end
		return out
	end

	-- Pure: ground telegraphs around my hero. opts = { eReady, ultReady, t }.
	--   RUBIT   dash lane (13 long, 2.4 wide) + landing ring + 2 chevrons
	--   BASTION slam cone (r 8.5, +-0.63 rad = +-36 deg) + rim arc
	--   LUMI    heal circle (r 13) + 8 ring segments
	--   ultReady adds a gold ring at the role's ultimate radius.
	function SkillVfx.telegraph(role, x, z, fx, fz, t, opts)
		local out = {}
		local kit = SkillVfx.KITS[role] or SkillVfx.KITS.RUBIT
		local pal = kit.palette
		opts = type(opts) == "table" and opts or {}
		fx, fz = tonumber(fx) or 1, tonumber(fz) or 0
		local len = math.sqrt(fx * fx + fz * fz)
		if len < 1e-6 then fx, fz = 1, 0 else fx, fz = fx / len, fz / len end
		x, z = tonumber(x) or 0, tonumber(z) or 0
		local yaw0 = math.atan2(-fz, fx)
		local t = tonumber(t) or 0
		local pulse = 0.03 * math.sin(t * 4.0)
		if opts.eReady ~= false then
			if role == "RUBIT" then
				local L = kit.dashLen
				out[#out + 1] = box(x + fx * (0.9 + L / 2), 0.338, z + fz * (0.9 + L / 2), L, 0.035, 2.4, pal.hot, clamp(0.76 + pulse, 0, 1), yaw0)
				out[#out + 1] = box(x + fx * (0.9 + L * 0.35), 0.341, z + fz * (0.9 + L * 0.35), 0.9, 0.02, 1.5, pal.primary, clamp(0.55 + pulse, 0, 1), yaw0)
				out[#out + 1] = box(x + fx * (0.9 + L * 0.68), 0.341, z + fz * (0.9 + L * 0.68), 0.9, 0.02, 1.5, pal.primary, clamp(0.55 + pulse, 0, 1), yaw0)
				out[#out + 1] = disc(x + fx * (0.9 + L), 0.340, z + fz * (0.9 + L), 1.7, 0.03, pal.hot, clamp(0.58 + pulse, 0, 1))
			elseif role == "BASTION" then
				local R, arc = kit.skillR, kit.skillArc
				for i = 1, 4 do
					local a = -arc + 2 * arc * (i - 0.5) / 4
					local dx, dz = dirAt(yaw0, a)
					local mid = (1.2 + R) / 2
					local w = (2 * arc * mid) / 4 * 1.04
					out[#out + 1] = box(x + dx * mid, 0.338, z + dz * mid, R - 1.2, 0.035, w, pal.accent, clamp(0.72 + pulse, 0, 1), yaw0 + a)
				end
				for i = 1, 3 do
					local a = -arc + 2 * arc * (i - 0.5) / 3
					local dx, dz = dirAt(yaw0, a)
					out[#out + 1] = box(x + dx * R, 0.341, z + dz * R, R * 2 * arc / 3 * 1.05, 0.03, 0.42, pal.primary, clamp(0.55 + pulse, 0, 1), yaw0 + a)
				end
			else
				local R = kit.skillR
				out[#out + 1] = disc(x, 0.337, z, R, 0.03, pal.hot, clamp(0.86 + pulse * 0.5, 0, 1))
				for i = 0, 7 do
					local a = i * math.pi / 4
					local dx, dz = math.cos(a), math.sin(a)
					out[#out + 1] = box(x + dx * R, 0.342, z + dz * R, R * 2 * math.tan(math.pi / 8) + 0.1, 0.035, 0.42, "77FFAD", clamp(0.50 + pulse, 0, 1), math.atan2(-dz, dx))
				end
			end
		end
		if opts.ultReady == true then
			local R = kit.ultR
			for i = 0, 7 do
				local a = i * math.pi / 4
				local dx, dz = math.cos(a), math.sin(a)
				out[#out + 1] = box(x + dx * R, 0.344, z + dz * R, R * 2 * math.tan(math.pi / 8) + 0.1, 0.035, 0.34, "FFD45E", clamp(0.55 + 0.06 * math.sin(t * 6), 0, 1), math.atan2(-dz, dx))
			end
		end
		return out
	end

	-- Pure: 12 turret range auras (soft team disc + bright core + rotating scan beam). 36 primitives.
	function SkillVfx.turretGeometry(t, active)
		local out = {}
		local time = tonumber(t) or 0
		local pulse = math.sin(time * 2.2)
		for i, tu in ipairs(SkillVfx.TURRETS) do
			local hex = tu.team < 0 and SkillVfx.TEAM[-1] or SkillVfx.TEAM[1]
			out[#out + 1] = disc(tu.x, SkillVfx.TURRET_Y, tu.z, SkillVfx.TURRET_AURA_R, 0.03, hex, clamp((active and 0.74 or 0.82) + 0.02 * pulse, 0, 1))
			out[#out + 1] = disc(tu.x, SkillVfx.TURRET_CORE_Y, tu.z, 1.70, 0.03, hex, active and 0.40 or 0.52)
			local yaw = time * 1.15 + i * 0.7
			local dx, dz = dirAt(yaw, 0)
			out[#out + 1] = box(tu.x + dx * (1.0 + SkillVfx.TURRET_BEAM_LEN / 2), SkillVfx.TURRET_BEAM_Y, tu.z + dz * (1.0 + SkillVfx.TURRET_BEAM_LEN / 2), SkillVfx.TURRET_BEAM_LEN, 0.14, 0.20, hex, active and 0.24 or 0.42, yaw)
		end
		return out
	end

	--============================================================ Roblox part pool
	local function makeCell(parent, name)
		local p = I.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.TopSurface = E.SurfaceType.Smooth
		p.BottomSurface = E.SurfaceType.Smooth
		p.Material = E.Material.Neon
		p.Color = K.fromHex("FFFFFF")
		p.Transparency = 1
		p.Size = v(0.1, 0.1, 0.1)
		p.CFrame = c(0, -50, 0)
		p.Parent = parent
		return p
	end

	local function applyPrim(p, prim)
		p.Material = MATS[prim.m or "Neon"] or MATS.Neon
		p.Color = K.fromHex(prim.c)
		p.Transparency = clamp(prim.a or 0, 0, 1)
		if prim.s == "disc" then
			p.Shape = PT.Cylinder
			p.Size = v(prim.h or 0.05, prim.r * 2, prim.r * 2)
			p.CFrame = c(prim.x, prim.y, prim.z) * C.Angles(0, prim.yaw or 0, math.pi / 2)
		elseif prim.s == "ball" then
			p.Shape = PT.Ball
			p.Size = v(prim.r * 2, prim.r * 2, prim.r * 2)
			p.CFrame = c(prim.x, prim.y, prim.z)
		else
			p.Shape = PT.Block
			p.Size = v(prim.sx, prim.sy, prim.sz)
			p.CFrame = c(prim.x, prim.y, prim.z) * C.Angles(prim.rx or 0, prim.ry or 0, prim.rz or 0)
		end
	end
	SkillVfx.applyPrim = applyPrim

	local function setParent(obj, parent)
		if obj.Parent ~= parent then obj.Parent = parent end
	end

	function SkillVfx.start(workspace)
		local root = I.new("Folder")
		root.Name = SkillVfx.FOLDER
		root.Parent = workspace
		local burstFolder = I.new("Folder")
		burstFolder.Name = "Burst"
		burstFolder.Parent = root
		local teleFolder = I.new("Folder")
		teleFolder.Name = "Telegraph"
		teleFolder.Parent = root
		local turretFolder = I.new("Folder")
		turretFolder.Name = "TurretAuras"
		turretFolder.Parent = root

		local slots = {}
		for i = 1, SkillVfx.POOL_SLOTS do
			local cells = {}
			for j = 1, SkillVfx.POOL_CELLS do
				cells[j] = makeCell(burstFolder, "SkillCell")
				cells[j].Parent = nil
			end
			slots[i] = { cells = cells, effect = nil, age = 0, active = false }
		end
		local teleCells = {}
		for j = 1, SkillVfx.TELEGRAPH_CELLS do teleCells[j] = makeCell(teleFolder, "TelegraphCell") end
		local turretCells = {}
		for j = 1, SkillVfx.TURRET_AURAS do turretCells[j] = makeCell(turretFolder, "TurretCell") end
		return {
			workspace = workspace, root = root, burstFolder = burstFolder, teleFolder = teleFolder, turretFolder = turretFolder,
			slots = slots, nextSlot = 1, teleCells = teleCells, turretCells = turretCells,
			seen = 0, epoch = nil, prevSwing = {}, spawnCount = 0, activeCount = 0,
		}
	end

	-- state = { play, t, dt, epoch, me, charge, eReady, open, actors = snapshot actor rows, events }
	function SkillVfx.update(h, state)
		if not h then return end
		state = type(state) == "table" and state or {}
		local play = state.play == true
		local t = tonumber(state.t) or 0
		local dt = tonumber(state.dt) or 0
		if state.epoch ~= h.epoch then
			h.epoch = state.epoch
			h.seen = 0
			h.prevSwing = {}
			for _, slot in ipairs(h.slots) do
				if slot.active then
					slot.active = false
					slot.effect = nil
					for _, cell in ipairs(slot.cells) do cell.Parent = nil end
				end
			end
		end
		if not play then
			for _, slot in ipairs(h.slots) do
				if slot.active then
					slot.active = false
					slot.effect = nil
					for _, cell in ipairs(slot.cells) do cell.Parent = nil end
				end
			end
			for _, cell in ipairs(h.teleCells) do if cell.Parent ~= nil then cell.Parent = nil end end
			for _, cell in ipairs(h.turretCells) do if cell.Parent ~= nil then cell.Parent = nil end end
			h.activeCount = 0
			return
		end

		local rows = type(state.actors) == "table" and state.actors or {}
		local byId = {}
		for _, a in ipairs(rows) do if type(a) == "table" then byId[a.id] = a end end

		local function spawn(kind, role, x, z, fx, fz, opts)
			local slot = h.slots[h.nextSlot]
			if not slot then return end
			h.nextSlot = h.nextSlot % #h.slots + 1
			opts = opts or {}
			opts.seed = h.spawnCount
			slot.effect = SkillVfx.descriptor(kind, role, x, z, fx, fz, opts)
			slot.age = 0
			slot.active = true
			h.spawnCount += 1
			for _, cell in ipairs(slot.cells) do setParent(cell, h.burstFolder) end
		end

		-- 1) Snapshot events (monotonic id): skill / ult / dash / hero hit / decoy pop.
		for _, e in ipairs(type(state.events) == "table" and state.events or {}) do
			if type(e.i) == "number" and e.i > h.seen then
				h.seen = e.i
				local src = e.src and byId[e.src] or nil
				local tgt = e.target and byId[e.target] or nil
				if e.k == "skill" or e.k == "ult" then
					local who = tgt or src
					if who then
						local kit = SkillVfx.KITS[who.role] or SkillVfx.KITS.RUBIT
						local kind = e.k == "ult" and kit.ult.kind or kit.skill.kind
						spawn(kind, who.role, e.x or who.x or 0, e.z or who.z or 0, who.fx or 1, who.fz or 0)
					end
				elseif e.k == "dash" then
					local who = tgt or src
					if who then spawn("dash", who.role, e.x or who.x or 0, e.z or who.z or 0, who.fx or 1, who.fz or 0) end
				elseif e.k == "hero" or e.k == "pop" then
					local role = src and src.role or "RUBIT"
					local kit = SkillVfx.KITS[role] or SkillVfx.KITS.RUBIT
					if e.k == "pop" then
						spawn("pop", "RUBIT", e.x or 0, e.z or 0, 1, 0)
					else
						spawn("hit", role, e.x or 0, e.z or 0, 1, 0, { hex = kit.palette.ult })
					end
				end
			end
		end

		-- 2) Basic attack swings: rising edge of the snapshot `swing` window (seconds remaining).
		local prev = h.prevSwing
		for _, a in ipairs(rows) do
			if type(a) == "table" and a.id ~= nil then
				local sw = tonumber(a.swing) or 0
				local old = prev[a.id] or 0
				if sw > 0 and a.hp and a.hp > 0 and (old <= 0.0001 or sw > old + 0.02) then
					local kit = SkillVfx.KITS[a.role] or SkillVfx.KITS.RUBIT
					spawn(kit.basic.kind, a.role, a.x or 0, a.z or 0, a.fx or 1, a.fz or 0)
				end
				prev[a.id] = sw
			end
		end

		-- 3) Advance active effects and write their primitives into the pooled cells.
		local active = 0
		for _, slot in ipairs(h.slots) do
			if slot.active then
				slot.age += dt
				local prims = slot.effect and SkillVfx.geometry(slot.effect, slot.age) or nil
				if not prims or #prims == 0 or slot.age >= (slot.effect.dur or 0.3) then
					slot.active = false
					slot.effect = nil
					for _, cell in ipairs(slot.cells) do cell.Parent = nil end
				else
					active += 1
					for j, cell in ipairs(slot.cells) do
						local prim = prims[j]
						if prim then applyPrim(cell, prim) else cell.Transparency = 1 end
					end
				end
			end
		end
		h.activeCount = active

		-- 4) Ground telegraphs around my hero (drawn while its skill is ready / ultimate is charged).
		local hero = state.hero
		local tele = nil
		if type(hero) == "table" and hero.alive ~= false then
			tele = SkillVfx.telegraph(hero.role, hero.x or 0, hero.z or 0, hero.fx or 1, hero.fz or 0, t, { eReady = state.eReady ~= false, ultReady = state.ultReady == true })
		end
		for j, cell in ipairs(h.teleCells) do
			local prim = tele and tele[j] or nil
			if prim then
				setParent(cell, h.teleFolder)
				applyPrim(cell, prim)
			elseif cell.Parent ~= nil then
				cell.Parent = nil
			end
		end

		-- 5) Turret range auras (always while playing; brighter + faster scan while a core is open).
		local turrets = SkillVfx.turretGeometry(t, (state.open or 0) ~= 0)
		for j, cell in ipairs(h.turretCells) do
			local prim = turrets[j]
			if prim then
				setParent(cell, h.turretFolder)
				applyPrim(cell, prim)
			elseif cell.Parent ~= nil then
				cell.Parent = nil
			end
		end
	end

	return SkillVfx
end
