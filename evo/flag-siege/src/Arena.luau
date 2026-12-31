-- Shared procedural art, no external asset IDs.
return function(R)
	local V, C, I, E, K = R.Vector3, R.CFrame, R.Instance, R.Enum, R.Color3
	local v, c = V.new, C.new
	local function rot(x, y, z)
		return C.Angles(math.rad(x), math.rad(y), math.rad(z))
	end
	local cyan, orange, white, gold, dark = "1CDEFF", "FF843D", "F4F6FE", "FFCC56", "132746"
	local A = {}
	function A.part(parent, name, color, size, cf, shape, glow)
		local p = I.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Color = K.fromHex(color)
		p.Material = glow and E.Material.Neon or E.Material.SmoothPlastic
		if shape == "Ball" and (size.X ~= size.Y or size.X ~= size.Z) then
			-- Explicit ellipsoids retain the length of ears, scarf and leaves.
			local mesh = I.new("SpecialMesh")
			mesh.MeshType = E.MeshType.Sphere
			mesh.Parent = p
		else
			p.Shape = E.PartType[shape or "Block"]
		end
		p.Size = size
		p.CFrame = cf
		p.CastShadow = not glow
		p.Parent = parent
		return p
	end
	local P = A.part
	function A.disc(f, name, color, x, y, z, r, h, lit)
		return P(f, name, color, v(h, r * 2, r * 2), c(x, y, z) * rot(0, 0, 90), "Cylinder", lit)
	end
	local D = A.disc
	function A.ring(f, col, x, y, z, r, n, w)
		for i = 1, n do
			P(
				f,
				"Arc",
				col,
				v(2 * r * math.tan(math.pi / n) + 0.05, 0.16, w or 0.32),
				c(x, y, z) * rot(0, i * 360 / n, 0) * c(0, 0, r),
				nil,
				true
			)
		end
	end
	function A.actor(name, lv, ult)
		local model = I.new("Model")
		model.Name = name
		local root = P(model, "Pivot", dark, v(0.1, 0.1, 0.1), c())
		root.Transparency = 1
		model.PrimaryPart = root
		local function b(col, x, y, z, w, h, d, ang, lit, pieceName)
			return P(model, pieceName or "Piece", col, v(w, h, d), c(x, y, z) * rot(0, 0, ang or 0), "Ball", lit)
		end
		local function face(y, z, shade)
			for _, a in { -1, 1 } do
				b(shade, a * 0.59, y, z, 0.35, 0.53, 0.26, 12 * a, true)
			end
		end
		if name == "SOLARION" then
			local metal = "1B1D34"
			local brass = "D18631"
			b(metal, 0, 2.23, 0.45, 3.24, 2.94, 5.72)
			b("393352", 0, 2.94, 1.08, 2.6, 1.27, 3.8)
			for _, a in { -1, 1 } do
				for _, z in { -1.52, 2.18 } do
					local x = a * (z < 0 and 1.48 or 1.22)
					b(metal, x, 1.65, z, 1.26, 2.86, 1.55, -a * 9)
					b(brass, x, 1, z, 1.36, 0.55, 1.46)
					b(metal, x, 0.5, z - 0.41, 1.56, 1.02, 1.96)
					for j = -1, 1 do
						b(gold, x + j * 0.42, 0.39, z - 1.13, 0.37, 0.46, 0.72)
					end
					b(brass, x, 2.49, z, 1.56, 1.28, 1.66)
					b(metal, x, 2.68, z, 1.62, 1.17, 1.66)
				end
			end
			b("BB5920", 0, 3.27, -1.94, 4.15, 4.08, 2.64)
			for i = 0, 15 do
				local cf = c(0, 3.38, -2.12) * rot(0, 0, 22.5 * i) * c(0, 1.91, 0) * rot(29, 0, -11)
				P(
					model,
					"SolarMane",
					i % 2 == 0 and "FCB83A" or "E1781D",
					v(0.94, i % 2 == 0 and 2.42 or 1.92, 1.12),
					cf,
					"Ball"
				)
				if i % 2 == 0 then
					P(model, "SolarEdge", "FFF0A7", v(0.2, 1.68, 0.25), cf * c(0, 0.15, -0.5), "Ball", true)
				end
			end
			b(metal, 0, 3.65, -3.04, 3.48, 3.15, 2.6)
			for _, a in { -1, 1 } do
				b(brass, a * 1.24, 4.85, -2.92, 0.99, 1.07, 0.65)
				b(metal, a * 1.24, 4.89, -3.15, 0.66, 0.75, 0.44)
				b(gold, a * 0.75, 4.12, -4.06, 0.87, 0.39, 0.34, a * 25, true)
				b(brass, a * 0.49, 3.38, -4.13, 1.18, 0.89, 1.09)
				b(white, a * 0.61, 2.99, -4.41, 0.24, 0.77, 0.24)
			end
			b("101522", 0, 3.74, -4.57, 0.92, 0.54, 0.59)
			b(gold, 0, 4.9, -3.58, 0.62, 1.12, 0.48, 0, true)
			for i = 0, 10 do
				b(metal, math.sin(i * 0.31) * 1.52, 2.37 + i * 0.22, 2.82 + i * 0.28, 0.62, 0.68, 0.72)
			end
			b("FB911C", 0, 4.72, 5.65, 1.15, 1.63, 1.05)
			b(gold, 0, 5.09, 5.65, 0.67, 1.19, 0.72, 0, true)
		elseif name == "RUBBIT" then
			local fur = ult and "241739" or white
			local pink = ult and "FF32DC" or "FFABB9"
			b(fur, 0, 1.55, 0, 2.6, 2.7, 2.4)
			b(fur, 0, 3.3, -0.4, 3.4, 2.8, 3)
			for _, a in { -1, 1 } do
				local tilt = lv < 5 and a == -1 and 44 or -a * 19
				local ear = c(a * 0.87, 4.22, -0.25) * rot(27, 0, tilt)
				P(model, "Ear", fur, v(1.17, 4.2, 1.04), ear * c(0, 1.37, 0), "Ball")
				P(model, "EarPink", pink, v(0.72, 3.32, 0.46), ear * c(0, 1.47, -0.4), "Ball", ult)
				b(fur, a * 1.3, 1.8, -0.5, ult and 1.7 or 0.86, 1.65, 1.2, 22 * a)
				b(white, a * 0.77, 0.55, -0.45, 1.15, 1, 1.8)
			end
			face(3.35, -1.8, ult and pink or dark)
			b("FF8798", 0, 3, -1.93, 0.4, 0.25, 0.23)
			b("F23448", 0, 2.26, 0, 3.15, 0.8, 2.86)
			P(model, "Ribbon", "DF183F", v(1.42, 0.62, 5.9), c(-1.35, 2.8, 2.55) * rot(-10, -25, 4), "Ball")
			b("FF2A49", -1.38, 2.3, 0.65, 1.46, 1.27, 1.4)
			P(model, "Ribbon", "FF4354", v(1.1, 0.59, 4.8), c(1.21, 2.7, 2.07) * rot(-8, 24, 0), "Ball")
			for _, a in { -1, 1 } do
				b("FF98AA", a * 0.99, 3.05, -1.59, 0.51, 0.24, 0.23)
				b(white, a * 0.59, 3.47, -1.945, 0.12, 0.14, 0.11)
			end
			b(white, 0, 1.45, 1.27, 0.9, 0.9, 0.9)
			if lv >= 5 and not ult then
				local h = lv >= 9 and 5.35 or 2.8
				local k = lv >= 9 and 1.65 or 0.88
				b("241739", 0, h, 2.8, k * 2.3, k * 2.4, k * 2, nil, false, "ShadowAura")
				for _, a in { -1, 1 } do
					b("241739", a * k * 0.55, h + k * 1.25, 2.8, k * 0.8, k * 2, k * 0.7, -22 * a, false, "ShadowAura")
					b("FF33C6", a * k * 0.7, h + k * 0.35, 2.8 - k * 0.72, 0.5, 0.38, 0.42, 18 * a, true, "ShadowAura")
				end
			end
		else
			local palette = {
				PIP = "73EC93",
				ZIPP = gold,
				ROLLY = "4F83ED",
				PRIZ = "B871F0",
				BOT = orange,
				LUMION = cyan,
				TERRAGON = orange,
				SOLARION = gold,
			}
			local col = palette[name]
			b(white, 0, 1.6, 0, 3.9, 3.3, 3.5)
			b(dark, 0, 1.8, -1.18, 3.36, 2.05, 1.6)
			face(1.85, -1.96, col)
			for _, a in { -1, 1 } do
				b(col, a * 1.1, 0.49, 0, 1.25, 1, 1.65)
				if name == "PIP" then
					b(col, a * 0.8, 3.6, 0, 1.2, 2.3, 0.9, -55 * a)
				elseif name == "ZIPP" or name == "LUMION" then
					b(col, 2 * a, 2.65, 0.3, 3.9, 1.08, 1.95, 32 * a, true)
				elseif name == "PRIZ" then
					b(col, a * 0.9, 3.7, 1, 1.3, 2.7, 1.4, -22 * a)
				elseif name == "BOT" then
					b(col, a * 2.1, 1.7, -0.6, 1.6, 2, 1.6)
				else
					b(col, a * 0.75, 2.55, 0.85, 2.6, 2.4, 3)
				end
			end
		end
		return model
	end
	return A
end
