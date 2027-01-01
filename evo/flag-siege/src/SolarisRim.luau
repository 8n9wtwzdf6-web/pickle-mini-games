-- Solaris 0.7 inspired perimeter waterfalls (Weir / Cascade / Spray) and descending light streams.
-- Build-time decoration only. Every part sits outside the playable court (|x| <= 69, |z| <= 37):
-- behind the north rim (z <= -41) or beyond the side ends (|x| >= 73.5), never on the +Z camera side.
-- The 347 court parts in SiegeStage are untouched; streams live in Workspace.SolarisStreams.
return function(R)
	local V, C, I, K = R.Vector3, R.CFrame, R.Instance, R.Color3
	local v, c = V.new, C.new
	local Rim = {}

	local cascadeColors = { "4DADFF", "8CE5FF", "CBF7FF" }
	local NORTH_Z = -41.95
	local NORTH_WEIR_Z = -42.5
	local SIDE_X = 74.4
	local STREAM_DIR_Z = 0.38
	local STREAM_SPEED = 6 -- studs per second; must match SiegeClient stream animation

	local function cascadeHeight(j, cluster)
		return 2.5 + ((j * 7 + cluster * 5) % 4) * 0.3
	end

	function Rim.build(workspace, A)
		local folder = I.new("Folder")
		folder.Name = "SolarisRim"
		folder.Parent = workspace
		local streams = I.new("Folder")
		streams.Name = "SolarisStreams"
		streams.Parent = workspace
		local total = 0

		local function add(name, color, size, cf, shape, glow)
			local p = A.part(folder, name, color, size, cf, shape, glow)
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.CastShadow = false
			total += 1
			return p
		end

		local function addStream(x, z, baseY, dropH, phase, dirZ, length)
			local p = A.part(streams, "Stream", "C3FBFF", v(0.3, length, 0.26), c(x, baseY, z), nil, true)
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.CastShadow = false
			p:SetAttribute("BaseY", baseY)
			p:SetAttribute("DropH", dropH)
			p:SetAttribute("Phase", phase)
			p:SetAttribute("DirZ", dirZ)
			p:SetAttribute("Speed", STREAM_SPEED)
			total += 1
			return p
		end

		-- Gentle mist/spray at the base of each waterfall cluster. ParticleEmitters are not BaseParts, so
		-- the rim part budget (114) is unchanged; rates stay low for mobile (7/s each, 9 emitters).
		local function mist(parentPart, rate, size)
			if not (R.NumberRange and R.NumberSequence and R.NumberSequenceKeypoint and R.ColorSequence and R.Vector2) then
				return nil
			end
			local e = I.new("ParticleEmitter")
			e.Name = "MistEmitter"
			e.Rate = rate
			e.Lifetime = R.NumberRange.new(0.9, 1.7)
			e.Speed = R.NumberRange.new(0.35, 1.0)
			e.SpreadAngle = R.Vector2.new(55, 55)
			e.EmissionDirection = R.Enum.NormalId.Top
			e.Acceleration = R.Vector3.new(0, 1.4, 0)
			e.Drag = 2.0
			e.Size = R.NumberSequence.new({
				R.NumberSequenceKeypoint.new(0, size * 0.45),
				R.NumberSequenceKeypoint.new(0.45, size),
				R.NumberSequenceKeypoint.new(1, 0),
			})
			e.Transparency = R.NumberSequence.new({
				R.NumberSequenceKeypoint.new(0, 0.55),
				R.NumberSequenceKeypoint.new(0.5, 0.72),
				R.NumberSequenceKeypoint.new(1, 1),
			})
			e.Color = R.ColorSequence.new(R.Color3.fromRGB(232, 248, 255))
			e.LightEmission = 0.25
			e.LightInfluence = 0.3
			e.Rotation = R.NumberRange.new(0, 360)
			e.RotSpeed = R.NumberRange.new(-20, 20)
			e.ZOffset = 0.3
			e.Enabled = true
			e.Parent = parentPart
			return e
		end

		-- Weir crests: low lips on the outer rim that the cascades pour over.
		add("Weir", "008BB7", v(116, 1.15, 1.7), c(0, 0.42, NORTH_WEIR_Z))
		for _, s in ipairs({ -1, 1 }) do
			add("Weir", "008BB7", v(1.1, 1.0, 34), c(s * 74.35, 0.35, -19))
		end

		-- North backdrop: three 7-strip cascade clusters on the weir (z ~ -42), base y 0.98.
		local northBase = 0.98
		for k, X in ipairs({ -46, 0, 46 }) do
			for j = -3, 3 do
				local idx = (j + 3) % 3
				local lit = idx == 1
				local h = cascadeHeight(j, k)
				local x = X + j * 0.85
				add("Cascade", cascadeColors[idx + 1], v(0.74, h, 0.62), c(x, northBase + h / 2, NORTH_Z), nil, lit)
				if lit then
					local baseY = northBase + h
					addStream(x, NORTH_Z, baseY, h - 0.5, (j + 3) * 7 + k * 11, STREAM_DIR_Z, h * 0.72)
				end
			end
			for _, j in ipairs({ -3, 0, 3 }) do
				local spray = add("Spray", "EBFAFF", v(1.5, 1.05, 1.25), c(X + j * 0.85, northBase + 0.12, NORTH_Z + 0.5), "Ball")
				if j == 0 then mist(spray, 7, 1.6) end
			end
		end

		-- Side ends: three 5-strip cascade clusters per side beyond the end rim (x ~ +-74.4).
		local sideBase = 0.82
		for _, s in ipairs({ -1, 1 }) do
			for ci, zc in ipairs({ -30, -18, -6 }) do
				for j = -2, 2 do
					local idx = (j + 3) % 3
					local lit = idx == 1
					local h = cascadeHeight(j, ci + 4)
					local z = zc + j * 0.85
					add("Cascade", cascadeColors[idx + 1], v(0.62, h, 0.74), c(s * SIDE_X, sideBase + h / 2, z), nil, lit)
					if lit then
						local baseY = sideBase + h
						addStream(s * SIDE_X, z, baseY, h - 0.5, (j + 3) * 7 + (ci + 4) * 11, STREAM_DIR_Z, h * 0.72)
					end
				end
				for _, j in ipairs({ -2, 2 }) do
					local spray = add("Spray", "EBFAFF", v(1.15, 1.0, 1.45), c(s * (SIDE_X - 0.3), sideBase + 0.1, zc + j * 0.85), "Ball")
					if j == -2 then mist(spray, 7, 1.4) end
				end
			end
		end

		-- Unite-style gold trim + teal glass accents (official art reference 2026-12-31). 21 small parts,
		-- all outside the court and off the camera side; the rim folder total stays within 140 parts.
		local GLASS = R.Enum.Material.Glass
		local function accent(x, z)
			-- Glass keeps the neon colour but reads as a translucent teal crystal panel.
			local p = add("TealGlass", "2CD7E8", v(1.1, 2.4, 0.7), c(x, 1.32, z), nil, true)
			p.Material = GLASS
			p.Transparency = 0.18
			return p
		end
		-- North: a gold crest lip under each cascade cluster, gold finial posts at both ends, and four
		-- teal crystal panels set against the weir between the waterfalls.
		for _, X in ipairs({ -46, 0, 46 }) do
			add("GoldCrest", "E8C15A", v(5.9, 0.3, 0.95), c(X, 0.86, NORTH_Z + 0.05), nil, true)
			for _, s in ipairs({ -1, 1 }) do
				add("GoldFinial", "E8C15A", v(0.44, 1.55, 0.44), c(X + s * 3.15, 1.65, NORTH_Z + 0.08), nil, true)
			end
		end
		for _, x in ipairs({ -69, -23, 23, 69 }) do
			accent(x, NORTH_Z - 0.35)
		end
		-- Side ends: a gold crest lip under each side cascade cluster and one teal pylon between them.
		for _, s in ipairs({ -1, 1 }) do
			for _, zc in ipairs({ -30, -18, -6 }) do
				add("GoldCrest", "E8C15A", v(0.95, 0.3, 4.6), c(s * (SIDE_X + 0.05), 0.8, zc), nil, true)
			end
			local pylon = add("TealGlass", "2CD7E8", v(0.8, 2.6, 1.2), c(s * (SIDE_X + 0.1), 1.42, -24), nil, true)
			pylon.Material = GLASS
			pylon.Transparency = 0.18
		end

		-- Foam rings: faint translucent pools at each waterfall cluster base. They live in their own
		-- Workspace.SolarisFoam folder (BaseParts would count against the rim budget), stay outside the
		-- court and are not on the +Z camera side.
		local foamFolder = I.new("Folder")
		foamFolder.Name = "SolarisFoam"
		foamFolder.Parent = workspace
		local function foam(x, y, z, radius)
			local p = A.part(foamFolder, "FoamRing", "E6F8FF", v(0.07, radius * 2, radius * 2), c(x, y, z) * R.CFrame.Angles(0, 0, math.rad(90)), "Cylinder", false)
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.CastShadow = false
			p.Material = R.Enum.Material.SmoothPlastic
			p.Transparency = 0.55
			p.TopSurface = R.Enum.SurfaceType.Smooth
			p.BottomSurface = R.Enum.SurfaceType.Smooth
			return p
		end
		for _, X in ipairs({ -46, 0, 46 }) do
			foam(X, northBase + 0.04, NORTH_Z + 0.55, 1.75)
		end
		for _, s in ipairs({ -1, 1 }) do
			for _, zc in ipairs({ -30, -18, -6 }) do
				foam(s * (SIDE_X - 0.55), sideBase + 0.04, zc, 1.45)
			end
		end

		return total
	end

	Rim.cascadeColors = cascadeColors
	Rim.streamSpeed = STREAM_SPEED
	return Rim
end
