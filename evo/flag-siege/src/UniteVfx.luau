-- Unite-style client VFX (official art reference, 2026-12-31), built like Arena: factory(R) -> Vfx.
-- 1) FlagPillar: a translucent warm amber-gold light pillar standing on the centre flag (0, 0) with a
--    gold top ring, bottom ring and base disc. Colour/transparency shift lightly with the flag state.
-- 2) HeroRange: a cyan range ring (#52E8FF) under my hero, radius = that role's basic attack reach.
-- 3) AimArrow: three light cyan chevrons in front of my hero, pointing along its facing (fx, fz).
-- Everything lives in Workspace.UniteVfx (client-only). No part collides, casts a shadow, blocks
-- queries/clicks or rises into the camera line: the SiegeStage court (347 descendants) is untouched.
return function(R)
	local V, C, I, E, K = R.Vector3, R.CFrame, R.Instance, R.Enum, R.Color3
	local v, c = V.new, C.new
	local function rot(x, y, z)
		return C.Angles(math.rad(x), math.rad(y), math.rad(z))
	end

	local Vfx = {}
	-- Warm amber-gold pillar palette (2027-01-01): the old FFC44A body + FFE9A0 core stacked into a
	-- white-hot neon column under bright sky1. Warm amber #FFB830 body, #FFD45E core and lighter rings
	-- keep the pillar glowing richly golden in daylight instead of blowing out to white.
	Vfx.GOLD = "FFB830"
	Vfx.GOLD_TRIM = "E8C15A"
	Vfx.GOLD_CORE = "FFD45E"
	Vfx.AMBER = "FFA63D"
	Vfx.CYAN = "52E8FF"
	Vfx.TEAM = { [-1] = "4EE6FF", [0] = "FFC44A", [1] = "FF8A62" }
	Vfx.NEUTRAL_TRANSPARENCY = 0.70
	Vfx.REACH = { RUBIT = 11.5, BASTION = 10.5, LUMI = 14 }
	Vfx.RING_SEGMENTS = 28
	Vfx.PILLAR_HEIGHT = 7.6
	Vfx.PILLAR_RADIUS = 1.75
	-- v3 "elegant beam" tuning: slimmer diameter (3.5 studs), taller (7.6), softer layered opacities
	-- (body 0.70, inner core 0.80, rings 0.30, base disc 0.58) so the golden light reads as a
	-- translucent beam instead of a thick solid stick or a blown-out white bar.
	Vfx.PILLAR_CORE_TRANSPARENCY = 0.80
	Vfx.PILLAR_RING_TRANSPARENCY = 0.30
	Vfx.PILLAR_BASE_TRANSPARENCY = 0.58
	Vfx.RING_Y = 0.14
	Vfx.ARROW_DISTANCES = { 2.2, 3.6, 5.0 }
	-- Graphics polish (2026-01-01): floating halo ring + rising gold motes on the flag pillar and a small
	-- hero glow light on the range ring pivot. Halo is 12 parts (outside the 64 pillar/range/arrow parts).
	Vfx.HALO_Y = 1.35
	Vfx.HALO_RADIUS = 3.5
	Vfx.HALO_TRANSPARENCY = { neutral = 0.50, capturing = 0.34, contested = 0.36, breach = 0.28, waiting = 0.62 }
	-- v6 towering golden light spire: translucent upper beam continuing the FlagPillar upward from y 8.0
	-- to ~17.4 studs (heroes are now ~3 studs tall, so the central beacon dominates the skyline).
	Vfx.SPIRE_BASE = 8.0
	Vfx.SPIRE_HEIGHT = 8.4
	Vfx.SPIRE_RADIUS = 1.15
	Vfx.SPIRE_CORE_RADIUS = 0.50
	Vfx.SPIRE_TRANSPARENCY = 0.76
	Vfx.SPIRE_CORE_TRANSPARENCY = 0.60
	Vfx.SPIRE_CROWN_RADIUS = 0.75
	Vfx.SPARK_RATE = { neutral = 8, capturing = 12, contested = 12, breach = 14, waiting = 5 }
	Vfx.MAX_EMITTER_RATE = 16
	Vfx.HERO_LIGHT = { brightness = 0.55, range = 7 }

	local function part(parent, name, hex, size, cf, shape, transparency)
		local p = I.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Material = E.Material.Neon
		p.Color = K.fromHex(hex)
		p.Transparency = transparency
		p.TopSurface = E.SurfaceType.Smooth
		p.BottomSurface = E.SurfaceType.Smooth
		p.Size = size
		p.CFrame = cf
		if shape then p.Shape = E.PartType[shape] end
		p.Parent = parent
		return p
	end

	local function disc(parent, name, hex, y, radius, height, transparency)
		return part(parent, name, hex, v(height, radius * 2, radius * 2), c(0, y, 0) * rot(0, 0, 90), "Cylinder", transparency)
	end

	local function ringSegments(parent, name, hex, y, radius, n, width, height, transparency)
		local out = {}
		local seg = 2 * radius * math.tan(math.pi / n) + 0.05
		for i = 1, n do
			out[i] = part(parent, name, hex, v(seg, height, width), c(0, y, 0) * rot(0, (i - 1) * 360 / n, 0) * c(0, 0, radius), nil, transparency)
		end
		return out
	end

	function Vfx.start(workspace)
		local root = I.new("Folder")
		root.Name = "UniteVfx"
		root.Parent = workspace

		-- 1) Golden flag light pillar on the centre flag.
		local pillarFolder = I.new("Folder")
		pillarFolder.Name = "FlagPillar"
		pillarFolder.Parent = root
		local H, RAD = Vfx.PILLAR_HEIGHT, Vfx.PILLAR_RADIUS
		local base = disc(pillarFolder, "FlagPillarBase", Vfx.GOLD_TRIM, 0.2, 3.2, 0.3, Vfx.PILLAR_BASE_TRANSPARENCY)
		local core = part(pillarFolder, "FlagPillar", Vfx.GOLD, v(H, RAD * 2, RAD * 2), c(0, 0.5 + H / 2, 0) * rot(0, 0, 90), "Cylinder", Vfx.NEUTRAL_TRANSPARENCY)
		local inner = part(pillarFolder, "FlagPillarCore", Vfx.GOLD_CORE, v(H - 0.4, 1.30, 1.30), c(0, 0.5 + H / 2, 0) * rot(0, 0, 90), "Cylinder", Vfx.PILLAR_CORE_TRANSPARENCY)
		local top = ringSegments(pillarFolder, "FlagPillarTop", Vfx.GOLD_TRIM, 0.5 + H, RAD + 0.10, 12, 0.40, 0.30, Vfx.PILLAR_RING_TRANSPARENCY)
		local bottom = ringSegments(pillarFolder, "FlagPillarBottom", Vfx.GOLD_TRIM, 0.42, RAD + 0.10, 12, 0.40, 0.30, Vfx.PILLAR_RING_TRANSPARENCY)
		-- v6 towering translucent golden light spire piercing upward above the pillar (3 parts)
		local SH = Vfx.SPIRE_HEIGHT
		local spire = part(pillarFolder, "FlagSpire", Vfx.GOLD_CORE, v(SH, Vfx.SPIRE_RADIUS * 2, Vfx.SPIRE_RADIUS * 2), c(0, Vfx.SPIRE_BASE + SH / 2, 0) * rot(0, 0, 90), "Cylinder", Vfx.SPIRE_TRANSPARENCY)
		local spireCore = part(pillarFolder, "FlagSpireCore", "FFF3C4", v(SH - 1.4, Vfx.SPIRE_CORE_RADIUS * 2, Vfx.SPIRE_CORE_RADIUS * 2), c(0, Vfx.SPIRE_BASE + (SH - 1.4) / 2, 0) * rot(0, 0, 90), "Cylinder", Vfx.SPIRE_CORE_TRANSPARENCY)
		local spireCrown = part(pillarFolder, "FlagSpireCrown", Vfx.GOLD_CORE, v(Vfx.SPIRE_CROWN_RADIUS * 2, Vfx.SPIRE_CROWN_RADIUS * 2, Vfx.SPIRE_CROWN_RADIUS * 2), c(0, Vfx.SPIRE_BASE + SH + 0.3, 0), "Ball", Vfx.SPIRE_TRANSPARENCY)
		-- Floating gold halo ring around the pillar; brightens with the flag state and hides with the folder.
		local halo = ringSegments(pillarFolder, "PillarHalo", Vfx.GOLD_TRIM, Vfx.HALO_Y, Vfx.HALO_RADIUS, 12, 0.34, 0.12, Vfx.HALO_TRANSPARENCY.neutral)
		-- Rising gold motes: ParticleEmitter parented to the pillar base disc (local +X = world up after the
		-- 90 deg Z turn). Built only when the sequence constructors are available (real engine); mocks skip it.
		local motes = nil
		do
			local NR, NS, NSK, CS, V2 = R.NumberRange or NumberRange, R.NumberSequence or NumberSequence, R.NumberSequenceKeypoint or NumberSequenceKeypoint, R.ColorSequence or ColorSequence, R.Vector2 or Vector2
			if NR and NS and NSK and CS and V2 then
				local ok, pe = pcall(function()
					local e = I.new("ParticleEmitter")
					e.Name = "PillarMotes"
					e.Rate = Vfx.SPARK_RATE.neutral
					e.Lifetime = NR.new(1.1, 1.9)
					e.Speed = NR.new(1.4, 2.6)
					e.SpreadAngle = V2.new(14, 14)
					e.EmissionDirection = E.NormalId.Right
					e.Acceleration = v(0, 1.1, 0)
					e.Drag = 0.8
					e.Size = NS.new({ NSK.new(0, 0.18), NSK.new(0.4, 0.42), NSK.new(1, 0) })
					e.Transparency = NS.new({ NSK.new(0, 0.25), NSK.new(1, 1) })
					e.Color = CS.new(K.fromHex(Vfx.GOLD_CORE))
					e.LightEmission = 1
					e.LightInfluence = 0
					e.Rotation = NR.new(0, 360)
					e.RotSpeed = NR.new(-40, 40)
					e.ZOffset = 0.2
					e.Enabled = true
					e.Parent = base
					return e
				end)
				if ok then motes = pe end
			end
		end

		-- 2) Cyan hero range ring (parented to a Model whose pivot is the ring centre).
		-- The pivot is an unrotated transparent part at the origin: the disc itself is rotated 90deg about Z
		-- to stand a Roblox cylinder upright, and a rotated PrimaryPart would tilt every child on PivotTo.
		local ring = {}
		ring.model = I.new("Model")
		ring.model.Name = "HeroRange"
		ring.model.Parent = root
		local ringPivot = part(ring.model, "RangePivot", "FFFFFF", v(0.1, 0.1, 0.1), c(0, 0, 0), nil, 1)
		-- One short-range hero glow light (Shadows off, 1 light for the whole match) hidden with the range ring.
		do
			pcall(function()
				local pl = I.new("PointLight")
				pl.Name = "HeroGlow"
				pl.Brightness = Vfx.HERO_LIGHT.brightness
				pl.Range = Vfx.HERO_LIGHT.range
				pl.Color = K.fromHex(Vfx.CYAN)
				pl.Shadows = false
				pl.Parent = ringPivot
			end)
		end
		ring.fill = disc(ring.model, "RangeFill", Vfx.CYAN, 0, Vfx.REACH.RUBIT, 0.05, 0.88)
		ring.arcs = ringSegments(ring.model, "RangeRing", Vfx.CYAN, 0, Vfx.REACH.RUBIT, Vfx.RING_SEGMENTS, 0.36, 0.1, 0.2)
		ring.model.PrimaryPart = ringPivot
		ring.model.WorldPivot = c(0, 0, 0)
		ring.radius = Vfx.REACH.RUBIT

		-- 3) Cyan aim chevrons (">>>") pointing along the hero's facing vector.
		local arrow = {}
		arrow.model = I.new("Model")
		arrow.model.Name = "AimArrow"
		arrow.model.Parent = root
		local anchor = part(arrow.model, "AimArrowPivot", "FFFFFF", v(0.1, 0.1, 0.1), c(0, 0, 0), nil, 1)
		arrow.model.PrimaryPart = anchor
		arrow.model.WorldPivot = c(0, 0, 0)
		arrow.bars = {}
		local W, A = 0.62, 0.62
		local len = math.sqrt(W * W + A * A) + 0.2
		for _, d in ipairs(Vfx.ARROW_DISTANCES) do
			local leftBar = part(arrow.model, "AimArrow", Vfx.CYAN, v(0.30, 0.08, len), c(-W / 2, 0.1, -(d + A / 2)) * rot(0, 135, 0), nil, 0.25)
			local rightBar = part(arrow.model, "AimArrow", Vfx.CYAN, v(0.30, 0.08, len), c(W / 2, 0.1, -(d + A / 2)) * rot(0, 45, 0), nil, 0.25)
			arrow.bars[#arrow.bars + 1] = leftBar
			arrow.bars[#arrow.bars + 1] = rightBar
		end

		return {
			workspace = workspace, root = root,
			pillar = { folder = pillarFolder, base = base, core = core, inner = inner, top = top, bottom = bottom, halo = halo, motes = motes, spire = spire, spireCore = spireCore, spireCrown = spireCrown },
			ring = ring, arrow = arrow,
		}
	end

	-- Pure: flag/breach state -> pillar colour hex + base transparency.
	function Vfx.pillarLook(state)
		local flag = state.flag or {}
		local open = state.open or 0
		if open ~= 0 then
			local team = flag.team
			if team ~= -1 and team ~= 1 then team = -open end
			return Vfx.TEAM[team] or Vfx.GOLD, 0.5
		end
		if flag.contested then return Vfx.AMBER, 0.54 end
		if (flag.p or 0) > 0 then return Vfx.TEAM[flag.team] or Vfx.GOLD, 0.56 end
		if (flag.ready or 0) > 0 then return Vfx.GOLD_TRIM, 0.74 end
		return Vfx.GOLD, Vfx.NEUTRAL_TRANSPARENCY
	end

	-- Pure: same inputs -> pillar state name used for the halo transparency and the mote emission rate.
	function Vfx.pillarKind(state)
		local flag = state.flag or {}
		local open = state.open or 0
		if open ~= 0 then return "breach" end
		if flag.contested then return "contested" end
		if (flag.p or 0) > 0 then return "capturing" end
		if (flag.ready or 0) > 0 then return "waiting" end
		return "neutral"
	end

	local function resizeRing(ring, radius)
		if ring.radius == radius then return end
		ring.radius = radius
		local n = #ring.arcs
		local seg = 2 * radius * math.tan(math.pi / n) + 0.05
		for i, arc in ipairs(ring.arcs) do
			arc.Size = v(seg, 0.1, 0.36)
			arc.CFrame = rot(0, (i - 1) * 360 / n, 0) * c(0, 0, radius)
		end
		ring.fill.Size = v(0.05, radius * 2, radius * 2)
	end

	local function setParent(obj, parent)
		if obj.Parent ~= parent then obj.Parent = parent end
	end

	-- state = { play, t, flag = {team, p, contested, ready}, open, hero = {x, z, fx, fz, role, alive} }
	function Vfx.update(h, state)
		if not h then return end
		local play = state ~= nil and state.play == true
		local hero = state and state.hero
		local heroOn = play and hero ~= nil and hero.alive ~= false
		local ws = h.workspace
		setParent(h.pillar.folder, play and ws or nil)
		setParent(h.ring.model, heroOn and ws or nil)
		setParent(h.arrow.model, heroOn and ws or nil)
		if not play then return end
		local t = state.t or 0
		local hex, alpha = Vfx.pillarLook(state)
		local pulse = 0.035 * math.sin(t * 3)
		h.pillar.core.Color = K.fromHex(hex)
		h.pillar.core.Transparency = math.clamp(alpha + pulse, 0, 1)
		local kind = Vfx.pillarKind(state)
		if h.pillar.halo then
			local vis = math.clamp((Vfx.HALO_TRANSPARENCY[kind] or Vfx.HALO_TRANSPARENCY.neutral) + 0.04 * math.sin(t * 4), 0, 1)
			for _, seg in ipairs(h.pillar.halo) do
				seg.Color = K.fromHex(hex)
				seg.Transparency = vis
			end
		end
		if h.pillar.motes then
			local rate = Vfx.SPARK_RATE[kind] or Vfx.SPARK_RATE.neutral
			if h.sparkRate ~= rate then h.sparkRate = rate; h.pillar.motes.Rate = rate end
		end
		-- v6 spire: follows the same flag colour as the pillar and breathes softly
		if h.pillar.spire then
			local breathe = 0.03 * math.sin(t * 2.2)
			h.pillar.spire.Color = K.fromHex(hex)
			h.pillar.spire.Transparency = math.clamp(Vfx.SPIRE_TRANSPARENCY + breathe, 0, 1)
			h.pillar.spireCore.Transparency = math.clamp(Vfx.SPIRE_CORE_TRANSPARENCY + breathe, 0, 1)
			h.pillar.spireCrown.Color = K.fromHex(hex)
			h.pillar.spireCrown.Transparency = math.clamp(Vfx.SPIRE_TRANSPARENCY + 0.10 + breathe, 0, 1)
		end
		if heroOn then
			resizeRing(h.ring, Vfx.REACH[hero.role] or Vfx.REACH.RUBIT)
			h.ring.model:PivotTo(c(hero.x, Vfx.RING_Y, hero.z))
			local fx, fz = hero.fx or 0, hero.fz or 0
			if fx * fx + fz * fz < 1e-4 then fx, fz = 1, 0 end
			h.arrow.model:PivotTo(C.lookAt(v(hero.x, Vfx.RING_Y, hero.z), v(hero.x + fx, Vfx.RING_Y, hero.z + fz)))
		end
	end

	return Vfx
end
