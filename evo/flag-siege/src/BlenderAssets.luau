-- Builds baked MeshParts from the embedded Solaris-format Blender mesh modules
-- (return [==[[palette, flat vertex ints (1/10000 stud), flat triangle indices + palette index]]==]).
--
-- EditableMesh memory safety (checked by test_blender_assets.luau with mocked services):
--   1. static bake : AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
--                    -> CreateMeshPartAsync(content) -> mesh:Destroy()   (no editable memory kept)
--   2. fixed bake  : AssetService:CreateEditableMeshAsync(Content.fromObject(mesh), {FixedSize=true})
--                    -> CreateMeshPartAsync(Content.fromObject(fixed)) -> fixed:Destroy(), mesh:Destroy()
--   3. Solaris path: AssetService:CreateMeshPartAsync(Content.fromObject(mesh)) -> mesh kept alive
-- Failure (missing API, nil from the memory budget, throw) returns nil + reason; the caller logs
-- "[EVO | MESH]" and keeps the basic model.
local BlenderAssets = {}

-- Only the last-resort path (3) keeps an EditableMesh alive, as Solaris 0.7 did.
BlenderAssets.keepAlive = {}
BlenderAssets.lastMode = nil

-- Graphics polish (2026-01-01): baked vertex colours get a small saturation/contrast gain and the
-- MeshPart a touch of Reflectance so heroes and terrain read crisp under the bright daytime sky and
-- EnvironmentSpecularScale instead of flat matte chalk. Pure string math: no Roblox globals needed.
BlenderAssets.REFLECTANCE = 0.04
BlenderAssets.SATURATION_GAIN = 1.18
BlenderAssets.CONTRAST_GAIN = 1.06
function BlenderAssets.tuneHex(hex)
	if type(hex) ~= "string" or #hex ~= 6 or hex:match("^%x%x%x%x%x%x$") == nil then
		return hex
	end
	local r = tonumber(hex:sub(1, 2), 16) / 255
	local g = tonumber(hex:sub(3, 4), 16) / 255
	local b = tonumber(hex:sub(5, 6), 16) / 255
	local l = 0.299 * r + 0.587 * g + 0.114 * b
	r = l + (r - l) * BlenderAssets.SATURATION_GAIN
	g = l + (g - l) * BlenderAssets.SATURATION_GAIN
	b = l + (b - l) * BlenderAssets.SATURATION_GAIN
	local function curve(c)
		return 0.5 + (c - 0.5) * BlenderAssets.CONTRAST_GAIN
	end
	local function byte(c)
		return math.clamp(math.floor(math.clamp(c, 0, 1) * 255 + 0.5), 0, 255)
	end
	return string.format("%02X%02X%02X", byte(curve(r)), byte(curve(g)), byte(curve(b)))
end

local function finite(x)
	return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge
end

local function isInteger(x)
	return finite(x) and x == math.floor(x)
end

-- Validates the mesh table and measures its bounds. Never throws.
-- Bounds are in studs (vertices are stored as integers in 1/10000 stud).
function BlenderAssets.validate(raw)
	if type(raw) ~= "table" then return nil, "mesh table missing" end
	local palette, verts, faces = raw[1], raw[2], raw[3]
	if type(palette) ~= "table" or type(verts) ~= "table" or type(faces) ~= "table" then
		return nil, "mesh arrays missing"
	end
	if #palette == 0 then return nil, "palette empty" end
	if #verts < 9 or #verts % 3 ~= 0 then return nil, "vertex buffer length " .. tostring(#verts) end
	if #faces < 4 or #faces % 4 ~= 0 then return nil, "triangle buffer length " .. tostring(#faces) end
	local count = #verts / 3
	local outOfRange, badVertex, badMaterial, degenerate = 0, 0, 0, 0
	for i = 1, #palette do
		local h = palette[i]
		if type(h) ~= "string" or #h ~= 6 or h:match("^%x%x%x%x%x%x$") == nil then badMaterial += 1 end
	end
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	for i = 1, #verts do
		local v = verts[i]
		if not finite(v) then
			badVertex += 1
		else
			local axis = (i - 1) % 3
			if axis == 0 then
				if v < minX then minX = v end
				if v > maxX then maxX = v end
			elseif axis == 1 then
				if v < minY then minY = v end
				if v > maxY then maxY = v end
			else
				if v < minZ then minZ = v end
				if v > maxZ then maxZ = v end
			end
		end
	end
	for i = 1, #faces, 4 do
		local a, b, c, m = faces[i], faces[i + 1], faces[i + 2], faces[i + 3]
		if not (isInteger(a) and a >= 1 and a <= count) then outOfRange += 1 end
		if not (isInteger(b) and b >= 1 and b <= count) then outOfRange += 1 end
		if not (isInteger(c) and c >= 1 and c <= count) then outOfRange += 1 end
		if a == b or b == c or a == c then degenerate += 1 end
		if not (isInteger(m) and m >= 1 and m <= #palette) then badMaterial += 1 end
	end
	local stats = {
		palette = #palette,
		vertices = count,
		triangles = #faces / 4,
		outOfRange = outOfRange,
		badVertex = badVertex,
		badMaterial = badMaterial,
		degenerate = degenerate,
		minX = minX / 10000, minY = minY / 10000, minZ = minZ / 10000,
		maxX = maxX / 10000, maxY = maxY / 10000, maxZ = maxZ / 10000,
	}
	stats.width, stats.height, stats.depth = stats.maxX - stats.minX, stats.maxY - stats.minY, stats.maxZ - stats.minZ
	return stats
end

-- raw: decoded Solaris mesh table. opts: { name, scale | height | maxSpan }.
-- Returns { part, mode, center, size, scale, stats } or nil + reason.
-- center/size describe the MeshPart in model space (bottom at y = minY * scale, like Solaris).
function BlenderAssets.build(raw, opts)
	opts = opts or {}
	local stats, why = BlenderAssets.validate(raw)
	if not stats then return nil, why end
	if stats.badVertex > 0 or stats.outOfRange > 0 or stats.badMaterial > 0 then
		return nil, ("invalid mesh data (bad vertices %d, index out of range %d, bad materials %d)"):format(stats.badVertex, stats.outOfRange, stats.badMaterial)
	end
	local palette, verts, faces = raw[1], raw[2], raw[3]
	local span = math.max(stats.width, stats.height, stats.depth)
	local scale = 1
	if opts.height then
		if stats.height <= 0.0001 then return nil, "mesh has no height" end
		scale = opts.height / stats.height
	elseif opts.maxSpan then
		if span <= 0.0001 then return nil, "mesh has no span" end
		scale = opts.maxSpan / span
	elseif opts.scale then
		scale = opts.scale
	end
	local Asset = game:GetService("AssetService")
	if type(Asset) ~= "table" and type(Asset) ~= "userdata" then return nil, "AssetService unavailable" end
	if type(Asset.CreateEditableMesh) ~= "function" then return nil, "EditableMesh API unavailable" end
	local created, mesh = pcall(function() return Asset:CreateEditableMesh() end)
	if not created then return nil, "CreateEditableMesh failed: " .. tostring(mesh) end
	if not mesh then return nil, "EditableMesh memory budget exhausted" end

	local cx, cy, cz = (stats.minX + stats.maxX) / 2, (stats.minY + stats.maxY) / 2, (stats.minZ + stats.maxZ) / 2
	local ok, fillErr = pcall(function()
		local colors = {}
		for i = 1, #palette do
			colors[i] = mesh:AddColor(Color3.fromHex(BlenderAssets.tuneHex(palette[i])), 1)
		end
		local ids = {}
		local count = #verts / 3
		for i = 1, count do
			local p = (i - 1) * 3
			ids[i] = mesh:AddVertex(Vector3.new(verts[p + 1] / 10000 - cx, verts[p + 2] / 10000 - cy, verts[p + 3] / 10000 - cz))
		end
		local tri = 0
		for i = 1, #faces, 4 do
			local fid = mesh:AddTriangle(ids[faces[i]], ids[faces[i + 1]], ids[faces[i + 2]])
			local c = colors[faces[i + 3]]
			mesh:SetFaceColors(fid, { c, c, c })
			tri += 1
			if tri % 2400 == 0 then task.wait() end
		end
	end)
	if not ok then
		pcall(function() mesh:Destroy() end)
		return nil, "EditableMesh fill failed: " .. tostring(fillErr)
	end

	local fidelity = { CollisionFidelity = Enum.CollisionFidelity.Box }
	local part, mode, lastErr
	-- 1) static bake: opaque DataModel content, EditableMesh can be destroyed right away.
	if type(Asset.CreateDataModelContentAsync) == "function" then
		local ok1, result, baked = pcall(function()
			return Asset:CreateDataModelContentAsync(Content.fromObject(mesh))
		end)
		if ok1 and result == Enum.CreateContentResult.Success and baked ~= nil then
			local ok2, p = pcall(function() return Asset:CreateMeshPartAsync(baked, fidelity) end)
			if ok2 and p then part, mode = p, "static" else lastErr = p end
		else
			lastErr = ok1 and ("CreateDataModelContentAsync result " .. tostring(result)) or result
		end
	end
	-- 2) fixed-size copy of the EditableMesh, then MeshPart; both copies are released below.
	if not part and type(Asset.CreateEditableMeshAsync) == "function" then
		local ok1, fixed = pcall(function()
			return Asset:CreateEditableMeshAsync(Content.fromObject(mesh), { FixedSize = true })
		end)
		if ok1 and fixed then
			local ok2, p = pcall(function()
				return Asset:CreateMeshPartAsync(Content.fromObject(fixed), fidelity)
			end)
			pcall(function() fixed:Destroy() end)
			if ok2 and p then part, mode = p, "fixed" else lastErr = p end
		else
			lastErr = ok1 and "fixed EditableMesh unavailable (memory budget)" or fixed
		end
	end
	-- 3) Solaris 0.7 path (plain CreateMeshPartAsync); the source EditableMesh stays alive.
	if not part then
		local ok3, p = pcall(function()
			return Asset:CreateMeshPartAsync(Content.fromObject(mesh), fidelity)
		end)
		if ok3 and p then
			part, mode = p, "plain"
			BlenderAssets.keepAlive[#BlenderAssets.keepAlive + 1] = mesh
		else
			lastErr = p
		end
	end
	if not part then
		pcall(function() mesh:Destroy() end)
		return nil, "CreateMeshPartAsync failed: " .. tostring(lastErr)
	end
	if mode ~= "plain" then pcall(function() mesh:Destroy() end) end
	BlenderAssets.lastMode = mode

	local center = Vector3.new(cx, cy, cz) * scale
	local size = Vector3.new(stats.width, stats.height, stats.depth) * scale
	part.Name = opts.name or "BlenderMesh"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.new(1, 1, 1)
	part.Reflectance = BlenderAssets.REFLECTANCE
	part.Size = size
	part.CFrame = CFrame.new(center)
	return { part = part, mode = mode, center = center, size = size, scale = scale, stats = stats }
end

return BlenderAssets
