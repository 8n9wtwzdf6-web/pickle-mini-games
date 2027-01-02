-- Shared renderer for Blender geometry. The Match module owns solo rules.
local Visual = {}
local V, C = Vector3.new, CFrame.new
local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local codes = {}
for i = 1, #alphabet do
	codes[string.byte(alphabet, i)] = i - 1
end
local function decode(s)
	assert(#s % 4 == 0, "Invalid Rubit mesh encoding")
	local length = #s * 3 / 4 - (s:sub(-2) == "==" and 2 or (s:sub(-1) == "=" and 1 or 0))
	local result = buffer.create(length)
	local offset = 0
	for i = 1, #s, 4 do
		local a, b, c, d = string.byte(s, i, i + 3)
		local x = assert(codes[a]) * 262144 + assert(codes[b]) * 4096 + (codes[c] or 0) * 64 + (codes[d] or 0)
		buffer.writeu8(result, offset, math.floor(x / 65536))
		if offset + 1 < length then buffer.writeu8(result, offset + 1, math.floor(x / 256) % 256) end
		if offset + 2 < length then buffer.writeu8(result, offset + 2, x % 256) end
		offset += 3
	end
	return result
end

local function makePart(asset, item, data, cache)
	local positions, faces = decode(item.v), decode(item.f)
	assert(buffer.len(positions) % 6 == 0 and buffer.len(faces) % 7 == 0, "Invalid Rubit mesh length")
	local mesh = asset:CreateEditableMesh()
	assert(mesh, "EditableMesh memory budget")
	table.insert(cache, mesh)
	local n = buffer.len(positions) / 6
	local points, ids = table.create(n), table.create(n)
	local low, high = V(math.huge,math.huge,math.huge), V(-math.huge,-math.huge,-math.huge)
	for i = 1, n do
		local p = (i - 1) * 6
		local x, y, z = buffer.readi16(positions,p)/1000, buffer.readi16(positions,p+2)/1000, buffer.readi16(positions,p+4)/1000
		local q = V(x,y,z)
		low = V(math.min(low.X,x),math.min(low.Y,y),math.min(low.Z,z))
		high = V(math.max(high.X,x),math.max(high.Y,y),math.max(high.Z,z))
		points[i] = q
	end
	local center = (low + high) / 2
	for i, q in ipairs(points) do
		ids[i] = mesh:AddVertex(q-center)
	end
	local colors = table.create(#data.palette)
	for i, h in ipairs(data.palette) do
		local color = mesh:AddColor(Color3.fromHex(h),1)
		colors[i] = {color,color,color}
	end
	for p = 0, buffer.len(faces)-1, 7 do
		local face = mesh:AddTriangle(ids[buffer.readu16(faces,p)],ids[buffer.readu16(faces,p+2)],ids[buffer.readu16(faces,p+4)])
		mesh:SetFaceColors(face,colors[buffer.readu8(faces,p+6)])
	end
	local part = asset:CreateMeshPartAsync(Content.fromObject(mesh),{CollisionFidelity=Enum.CollisionFidelity.Box})
	table.insert(cache, part)
	part.Name = item.name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.new(1,1,1)
	return {part=part,center=center,joint=V(table.unpack(item.pivot))}
end

function Visual.start(data, name)
	local state = {status="building",name=name or "RUBIT"}
	task.defer(function()
		local resources = {}
		local ok, result = pcall(function()
			local asset = game:GetService("AssetService")
			assert(asset and type(asset.CreateEditableMesh) == "function", "EditableMesh API unavailable")
			assert(type(data) == "table" and type(data.groups) == "table", "Rubit mesh data unavailable")
			local pieces = {}
			for _, group in ipairs(data.groups) do
				pieces[#pieces+1] = makePart(asset, group, data, resources)
				task.wait()
			end
			return pieces
		end)
		if ok then
			state.pieces = result
			state.resources = resources -- hold EditableMesh references for all playback models
			state.status = "ready"
			print("[EVO] " .. state.name .. " Blender mesh ready")
		else
			for i = #resources,1,-1 do
				pcall(function() resources[i]:Destroy() end)
			end
			state.status = "fallback"
			state.reason = tostring(result)
			warn("[EVO | MESH] " .. state.name .. " EditableMesh fallback, basic model kept: " .. tostring(result))
		end
	end)
	return state
end

function Visual.install(state, model)
	if not state or state.status ~= "ready" then return nil end
	local parts = {}
	local ok, issue = pcall(function()
		local root = model:GetPivot()
		for _, template in ipairs(state.pieces) do
			local p = assert(template.part:Clone(),"MeshPart clone unavailable")
			table.insert(parts, {part=p,center=template.center,joint=template.joint})
			p.CFrame = root * C(template.center)
			p.Parent = model
		end
	end)
	if not ok then
		for _, row in ipairs(parts) do row.part:Destroy() end
		state.status = "fallback"
		state.reason = tostring(issue)
		warn("[EVO | MESH] " .. state.name .. " clone fallback, basic model kept: " .. tostring(issue))
		return nil
	end
	local keep = {}
	for _, row in ipairs(parts) do keep[row.part] = true end
	for _, child in ipairs(model:GetChildren()) do
		if child:IsA("BasePart") and child ~= model.PrimaryPart and child.Name ~= "ShadowAura" and not keep[child] then
			child:Destroy()
		end
	end
	return parts
end

function Visual.pose(parts, base, scale, t, moving, punch, pose)
	-- v5: an optional HeroAnim pose table drives per-group limb angles (ears, arms, feet, scarf) and
	-- vertical/horizontal squash-stretch. Without it the legacy phase math is used unchanged.
	local limb = type(pose) == "table" and pose.limb or nil
	local sx, sy = scale, scale
	if type(pose) == "table" then
		sx = scale * (pose.sx or 1)
		sy = scale * (pose.sy or 1)
	end
	local phase = t*10
	local step = moving and math.sin(phase)*.44 or 0
	local squash = math.sin(t*4)*.046
	for _, row in ipairs(parts) do
		local name = row.part.Name
		local bend, roll = 0,0
		local left = name:sub(-1) == "L"
		local sign = left and -1 or 1
		if limb then
			if name:sub(1,3) == "Ear" then
				bend = left and limb.earL or limb.earR
				roll = left and limb.earRollL or limb.earRollR
			elseif name:sub(1,3) == "Arm" then
				bend = left and limb.armL or limb.armR
				roll = left and limb.armRollL or limb.armRollR
			elseif name:sub(1,4) == "Foot" then
				bend = left and limb.footL or limb.footR
			elseif name:sub(1,5) == "Scarf" then
				bend = left and limb.scarfL or limb.scarfR
				roll = left and limb.scarfRollL or limb.scarfRollR
			end
		elseif name:sub(1,3) == "Ear" then
			bend = squash + (moving and math.sin(phase+sign*.76)*.15 or 0) + .17*punch
			roll = math.sin(t*4+sign)*.055
		elseif name:sub(1,3) == "Arm" then
			bend = sign*step - (left and .66 or .38)*punch
			roll = .10*sign*punch
		elseif name:sub(1,4) == "Foot" then
			bend = -sign*step
		elseif name:sub(1,5) == "Scarf" then
			bend = math.sin(t*(moving and 9 or 4)+sign)*.16 + punch*.13
			roll = math.sin(t*5+sign)*.07
		end
		local jx, jy, jz = row.joint.X, row.joint.Y, row.joint.Z
		local cx, cy, cz = row.center.X - jx, row.center.Y - jy, row.center.Z - jz
		row.part.CFrame = base * C(jx*sx, jy*sy, jz*sx) * CFrame.Angles(bend,0,roll) * C(cx*sx, cy*sy, cz*sx)
	end
end

return Visual
