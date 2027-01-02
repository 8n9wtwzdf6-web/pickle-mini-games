-- Client-only combat juice for FlagSiege (visual only, zero new server traffic).
-- Built like Arena/UniteVfx: factory(R) -> Vfx. Everything lives in Workspace.CombatVfx and is pooled;
-- unused slots are unparented so no idle part or emitter stays in the workspace.
--
-- 1) HeroFoot: one pooled slot per live actor (max 10 incl. decoys): soft contact shadow disc, a small
--    glowing team disc and a movement dust ParticleEmitter that only runs while the actor is moving.
-- 2) ImpactFlash: pooled hit rings for NEW snapshot events (hero/heal) and for core HP drops read from
--    the snapshot's blue/amber values. Each flash expands, fades over FLASH_LIFE seconds, then hides.
-- All parts are Anchored=true, CanCollide/CanTouch/CanQuery/CastShadow=false. Emitter rates are capped
-- (dust 9/s, bursts 0/s + Emit) for mobile. Sequence constructors fall back to engine globals and the
-- module skips emitters silently in mocked harnesses that do not provide them.
return function(R)
	local V, C, I, E, K = R.Vector3, R.CFrame, R.Instance, R.Enum, R.Color3
	local v, c = V.new, C.new
	local NR = R.NumberRange or NumberRange
	local NS = R.NumberSequence or NumberSequence
	local NSK = R.NumberSequenceKeypoint or NumberSequenceKeypoint
	local CS = R.ColorSequence or ColorSequence
	local V2 = R.Vector2 or Vector2
	local function rot(x, y, z)
		return C.Angles(math.rad(x), math.rad(y), math.rad(z))
	end

	local Vfx = {}
	Vfx.FOLDER = "CombatVfx"
	Vfx.TEAM = { [-1] = "4EE6FF", [0] = "FFC44A", [1] = "FF8A62" }
	Vfx.GOLD = "FFD36B"
	Vfx.CYAN = "52E8FF"
	Vfx.HEAL = "77FFAD"
	Vfx.HERO = "FFF6E8"
	Vfx.FOOT_SLOTS = 10
	Vfx.FLASH_SLOTS = 6
	Vfx.FLASH_LIFE = 0.34
	Vfx.CORE_MULT = 1.5
	Vfx.FOOT_Y = 0.045
	-- v6: heroes are ~3 stud tall (was ~9-10), so the contact shadow and team glow disc shrink with them.
	Vfx.SHADOW_RADIUS = 1.15
	Vfx.GLOW_RADIUS = 0.92
	Vfx.DUST_RATE = 9
	Vfx.MAX_RATE = 10
	Vfx.CORE_X = 61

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

	local function setParent(obj, parent)
		if obj.Parent ~= parent then obj.Parent = parent end
	end

	local function dustEmitter(parent)
		if not (NR and NS and NSK and CS and V2) then return nil end
		local ok, e = pcall(function()
			local pe = I.new("ParticleEmitter")
			pe.Name = "DustEmitter"
			pe.Rate = Vfx.DUST_RATE
			pe.Lifetime = NR.new(0.45, 0.8)
			pe.Speed = NR.new(0.25, 0.7)
			pe.SpreadAngle = V2.new(28, 28)
			pe.EmissionDirection = E.NormalId.Right
			pe.Acceleration = v(0, 1.2, 0)
			pe.Drag = 1.6
			pe.Size = NS.new({ NSK.new(0, 0.3), NSK.new(1, 0.05) })
			pe.Transparency = NS.new({ NSK.new(0, 0.5), NSK.new(1, 1) })
			pe.Color = CS.new(K.fromHex("FFF3DC"))
			pe.LightEmission = 0.3
			pe.LightInfluence = 0.4
			pe.Rotation = NR.new(0, 360)
			pe.RotSpeed = NR.new(-30, 30)
			pe.ZOffset = 0.2
			pe.Enabled = false
			pe.Parent = parent
			return pe
		end)
		if ok then return e end
		return nil
	end

	local function burstEmitter(parent)
		if not (NR and NS and NSK and CS and V2) then return nil end
		local ok, e = pcall(function()
			local pe = I.new("ParticleEmitter")
			pe.Name = "HitBurst"
			pe.Rate = 0
			pe.Lifetime = NR.new(0.2, 0.36)
			pe.Speed = NR.new(3.5, 6.5)
			pe.SpreadAngle = V2.new(180, 180)
			pe.EmissionDirection = E.NormalId.Right
			pe.Acceleration = v(0, -6, 0)
			pe.Drag = 3
			pe.Size = NS.new({ NSK.new(0, 0.34), NSK.new(1, 0) })
			pe.Transparency = NS.new({ NSK.new(0, 0.15), NSK.new(1, 1) })
			pe.Color = CS.new(K.fromHex("FFF6E8"))
			pe.LightEmission = 1
			pe.LightInfluence = 0
			pe.Rotation = NR.new(0, 360)
			pe.RotSpeed = NR.new(-120, 120)
			pe.ZOffset = 0.4
			pe.Enabled = true
			pe.Parent = parent
			return pe
		end)
		if ok then return e end
		return nil
	end

	function Vfx.start(workspace)
		local root = I.new("Folder")
		root.Name = Vfx.FOLDER
		root.Parent = workspace
		local footFolder = I.new("Folder")
		footFolder.Name = "HeroFoot"
		footFolder.Parent = root
		local flashFolder = I.new("Folder")
		flashFolder.Name = "ImpactFlash"
		flashFolder.Parent = root

		local feet = {}
		for i = 1, Vfx.FOOT_SLOTS do
			local shadow = disc(footFolder, "ContactShadow", "0B1724", Vfx.FOOT_Y, Vfx.SHADOW_RADIUS, 0.03, 0.58)
			shadow.Material = E.Material.SmoothPlastic
			local glow = disc(footFolder, "FootGlow", Vfx.CYAN, Vfx.FOOT_Y + 0.025, Vfx.GLOW_RADIUS, 0.04, 0.42)
			local dust = dustEmitter(shadow)
			shadow.Parent = nil
			glow.Parent = nil
			feet[i] = { shadow = shadow, glow = glow, dust = dust, active = false, moving = false, hex = nil }
		end

		local flashes = {}
		for i = 1, Vfx.FLASH_SLOTS do
			local ring = disc(flashFolder, "HitFlash", Vfx.CYAN, 0.07, 1.0, 0.06, 0.15)
			local spark = part(flashFolder, "HitSpark", Vfx.CYAN, v(0.6, 0.6, 0.6), c(0, 0.5, 0), "Ball", 0.1)
			local burst = burstEmitter(spark)
			ring.Parent = nil
			spark.Parent = nil
			flashes[i] = { ring = ring, spark = spark, burst = burst, life = nil, age = 0, x = 0, z = 0, kind = "hero", hex = Vfx.CYAN }
		end

		return {
			workspace = workspace, root = root, footFolder = footFolder, flashFolder = flashFolder,
			feet = feet, flashes = flashes, flashNext = 1, seen = 0, epoch = nil, blue = nil, amber = nil,
		}
	end

	local function spawnFlash(h, kind, x, z, hex)
		local slot = h.flashes[h.flashNext]
		if not slot then return nil end
		h.flashNext = h.flashNext % #h.flashes + 1
		slot.kind = kind
		slot.hex = hex
		slot.x, slot.z = x, z
		slot.age = 0
		slot.life = kind == "core" and Vfx.FLASH_LIFE * 1.25 or Vfx.FLASH_LIFE
		slot.ring.Color = K.fromHex(hex)
		slot.ring.Size = v(0.06, 2 * (kind == "core" and Vfx.CORE_MULT or 1) * 0.6, 2 * (kind == "core" and Vfx.CORE_MULT or 1) * 0.6)
		slot.ring.Transparency = 0.15
		slot.ring.Position = v(x, 0.07, z)
		slot.spark.Color = K.fromHex(hex)
		slot.spark.Size = v(0.7, 0.7, 0.7)
		slot.spark.Transparency = 0.1
		slot.spark.Position = v(x, 0.5, z)
		setParent(slot.ring, h.flashFolder)
		setParent(slot.spark, h.flashFolder)
		if slot.burst then
			pcall(function() slot.burst:Emit(kind == "core" and 10 or 6) end)
		end
		return slot
	end
	Vfx.spawnFlash = spawnFlash

	-- state = { play, t, dt, epoch, actors = { {x, z, team, moving} ... }, events, blue, amber }
	function Vfx.update(h, state)
		if not h then return end
		local play = state ~= nil and state.play == true
		local t = state and type(state.t) == "number" and state.t or 0
		local dt = state and type(state.dt) == "number" and state.dt or 0
		if state and state.epoch ~= h.epoch then
			h.epoch = state.epoch
			h.seen = 0
			h.blue, h.amber = nil, nil
		end

		-- 1) Hero foot slots: contact shadow + team glow + dust while moving.
		local list = (play and type(state.actors) == "table") and state.actors or {}
		for i, slot in ipairs(h.feet) do
			local a = list[i]
			if a then
				if not slot.active then
					slot.active = true
					setParent(slot.shadow, h.footFolder)
					setParent(slot.glow, h.footFolder)
				end
				slot.shadow.Position = v(a.x, Vfx.FOOT_Y, a.z)
				slot.glow.Position = v(a.x, Vfx.FOOT_Y + 0.025, a.z)
				local hex = Vfx.TEAM[a.team] or Vfx.TEAM[0]
				if slot.hex ~= hex then
					slot.hex = hex
					slot.glow.Color = K.fromHex(hex)
				end
				local want = a.moving == true
				if slot.moving ~= want then
					slot.moving = want
					if slot.dust then slot.dust.Enabled = want end
				end
			elseif slot.active then
				slot.active = false
				slot.moving = false
				if slot.dust then slot.dust.Enabled = false end
				slot.shadow.Parent = nil
				slot.glow.Parent = nil
			end
		end

		if not play then
			for _, slot in ipairs(h.flashes) do
				if slot.life then
					slot.life = nil
					slot.ring.Parent = nil
					slot.spark.Parent = nil
				end
			end
			return
		end

		-- 2) New snapshot events: hero/heal hits flash once per event id (events[].i is monotonic).
		for _, e in ipairs(state.events or {}) do
			if type(e.i) == "number" and e.i > h.seen then
				h.seen = e.i
				if e.k == "hero" then
					local hex = (e.team ~= nil and Vfx.TEAM[e.team]) or Vfx.HERO
					spawnFlash(h, "hero", e.x or 0, e.z or 0, hex)
				elseif e.k == "heal" then
					spawnFlash(h, "heal", e.x or 0, e.z or 0, Vfx.HEAL)
				end
			end
		end

		-- 3) Core damage from snapshot HP delta (blue = -X base, amber = +X base).
		local blue, amber = state.blue, state.amber
		if type(blue) == "number" and type(amber) == "number" then
			if h.blue and blue < h.blue - 1 then spawnFlash(h, "core", -Vfx.CORE_X, 0, Vfx.GOLD) end
			if h.amber and amber < h.amber - 1 then spawnFlash(h, "core", Vfx.CORE_X, 0, Vfx.GOLD) end
			h.blue, h.amber = blue, amber
		end

		-- 4) Advance active flashes (expand + fade), hide when finished.
		for _, slot in ipairs(h.flashes) do
			if slot.life then
				slot.age += dt
				local k = slot.age / slot.life
				if k >= 1 then
					slot.life = nil
					slot.ring.Parent = nil
					slot.spark.Parent = nil
				else
					local base = slot.kind == "core" and Vfx.CORE_MULT or 1
					local r = base * (0.6 + 1.9 * k)
					slot.ring.Size = v(0.06, r * 2, r * 2)
					slot.ring.Transparency = math.clamp(0.15 + 0.8 * k, 0, 1)
					local s = 0.7 * (1 - k) + 0.08
					slot.spark.Size = v(s, s, s)
					slot.spark.Transparency = math.clamp(0.1 + 0.9 * k, 0, 1)
					slot.spark.Position = v(slot.x, 0.5 + 1.5 * k, slot.z)
				end
			end
		end
	end

	return Vfx
end
