-- Solaris 0.7 terrain backdrop (Mesh48..53) for FlagSiege: 36 safe outer placements.
--
-- Source rows are the 52 rows of evo/solaris/src/Arena.luau A.details() (copied below verbatim
-- by BlenderTerrain.source(); test_blender_assets.luau compares them with Solaris directly).
-- FlagSiege removes the rows that would sit inside its playable court (|x| <= 69, |z| <= 37)
-- and the rows on the +Z camera side (z > 37, where the chase camera sits), which keeps 21 rows.
-- The 15 removed rows are re-coordinated as safe outer placements (north backdrop + side wings)
-- so all six terrain meshes are used and the total is 36.
local BlenderTerrain = {}

BlenderTerrain.indices = { 48, 49, 50, 51, 52, 53 }
BlenderTerrain.names = {
	[48] = "TreeIsland", [49] = "Reeds", [50] = "CyanCrystal",
	[51] = "AmberCrystal", [52] = "SkyCity", [53] = "FloatingCrag",
}
-- Largest horizontal distance from the mesh origin over all vertices at scale 1, measured from
-- Mesh48..53.luau. It is rotation invariant, so reach = radius * scale bounds any placement.
BlenderTerrain.radius = { [48] = 6.77, [49] = 6.12, [50] = 6.0, [51] = 6.0, [52] = 14.0, [53] = 9.18 }
BlenderTerrain.court = { x = 69, z = 37 }
BlenderTerrain.cameraSideZ = 37

-- 15 re-coordinated rows: { mesh, x, y, z, angleDeg, scale }.
BlenderTerrain.extra = {
	-- Mesh48 tree islands: second backdrop row north of the crag line (original 8 sat inside the court)
	{ 48, -26, 0.14, -66, -12, 0.95 }, { 48, 26, 0.14, -66, 12, 0.95 },
	{ 48, -62, 0.14, -68, -8, 1.0 }, { 48, 62, 0.14, -68, 8, 1.0 },
	{ 48, -98, 0.14, -63, -15, 0.95 }, { 48, 98, 0.14, -63, 15, 0.95 },
	{ 48, -126, 0.14, -50, -6, 0.9 }, { 48, 126, 0.14, -50, 6, 0.9 },
	-- Mesh49 reeds: side wings beyond the end rims (original inner rows sat inside the court)
	{ 49, -86, 0.15, 0, -12, 1.0 }, { 49, 86, 0.15, 0, 12, 1.0 },
	{ 49, -118, 0.15, 12, 22, 0.9 }, { 49, 118, 0.15, 12, -22, 0.9 },
	-- Mesh53 floating crags: north dip between the originals + far north-west / north-east corners
	{ 53, 0, -5.9, -68, 30, 1.07 },
	{ 53, -126, -5.9, -44, 40, 1.07 }, { 53, 126, -5.9, -44, -40, 1.07 },
}

-- The 52 rows of Solaris 0.7 Arena.details(), same order and values.
function BlenderTerrain.source()
	local rows = {}
	for _, s in { -1, 1 } do
		table.insert(rows, { s < 0 and 50 or 51, 104 * s, .37, -2.6, 0, .91 })
		for _, l in { -1, 1 } do
			for _, x in { 32, 64 } do table.insert(rows, { 48, x * s, .14, (x == 32 and 12 or 20) * l, s * l * 18, x == 32 and .86 or 1.03 }) end
			for _, x in { 24, 58, 86 } do table.insert(rows, { 49, x * s, .15, (x == 58 and 8 or 21) * l, 22 * s * l, x == 58 and .85 or 1 }) end
			for j = 1, 5 do
				local x = 9 + j * 18
				table.insert(rows, { 53, x * s, -5.9, l * (52 - math.max(0, x - 64) * .34), 17 * j, .91 + .16 * (j % 3) })
			end
		end
		for j = -2, 2 do table.insert(rows, { 52, j * 56, -14, (s == 1 and 152 or -90), 15 * j, .8 + .12 * (j % 2) }) end
	end
	return rows
end

-- Pure planner: filters the Solaris rows and appends BlenderTerrain.extra.
-- A row is kept when its rotation-invariant reach clears the court and stays off the camera side.
function BlenderTerrain.plan(rows)
	rows = rows or BlenderTerrain.source()
	local out = {}
	local cx, cz, camZ = BlenderTerrain.court.x, BlenderTerrain.court.z, BlenderTerrain.cameraSideZ
	local skippedCourt, skippedCamera = 0, 0
	for _, row in ipairs(rows) do
		local id, x, y, z, angle, scale = row[1], row[2], row[3], row[4], row[5], row[6]
		local radius = BlenderTerrain.radius[id]
		if radius then
			local reach = radius * scale
			local dx = math.max(0, math.abs(x) - cx)
			local dz = math.max(0, math.abs(z) - cz)
			local insideCourt = dx == 0 and dz == 0
			local touchesCourt = dx * dx + dz * dz < reach * reach
			local cameraSide = z + reach > camZ
			if insideCourt or touchesCourt then
				skippedCourt += 1
			elseif cameraSide then
				skippedCamera += 1
			else
				out[#out + 1] = { id, x, y, z, angle, scale }
			end
		end
	end
	for _, row in ipairs(BlenderTerrain.extra) do
		out[#out + 1] = { row[1], row[2], row[3], row[4], row[5], row[6] }
	end
	BlenderTerrain.lastSkipped = { court = skippedCourt, camera = skippedCamera }
	return out
end

local deps = nil
local function services()
	if deps then return deps end
	local rs = game:GetService("ReplicatedStorage")
	deps = {
		rs = rs,
		assets = require(rs:WaitForChild("BlenderAssets")),
		json = game:GetService("HttpService"),
	}
	return deps
end

-- Builds one template per mesh index (one EditableMesh at a time, baked and released), then
-- clones it for every planned placement under Workspace.BlenderTerrain. A mesh that fails to
-- build is skipped with an "[EVO | MESH]" warning; the rest still appear.
function BlenderTerrain.start(rows, target)
	local plan = BlenderTerrain.plan(rows)
	local state = { status = "loading", plan = plan, placed = 0, built = {}, failed = {} }
	task.spawn(function()
		local ok, why = pcall(function()
			local d = services()
			local meshes = d.rs:WaitForChild("BlenderMeshes")
			local folder = Instance.new("Folder")
			folder.Name = "BlenderTerrain"
			folder.Parent = target or workspace
			state.folder = folder
			local byIndex = {}
			for _, p in ipairs(plan) do
				byIndex[p[1]] = byIndex[p[1]] or {}
				table.insert(byIndex[p[1]], p)
			end
			for _, index in ipairs(BlenderTerrain.indices) do
				local list = byIndex[index]
				if list and #list > 0 then
					local packed = table.pack(pcall(function()
						local raw = d.json:JSONDecode(require(meshes:WaitForChild("Mesh" .. index)))
						return d.assets.build(raw, { name = "BlenderTerrain" .. index, scale = 1 })
					end))
					local template = packed[1] and packed[2] or nil
					local reason = packed[1] and packed[3] or packed[2]
					if template and template.part then
						for _, p in ipairs(list) do
							local x, y, z, angle, sc = p[2], p[3], p[4], p[5], p[6]
							local part = template.part:Clone()
							part.Name = "Terrain" .. index
							part.Anchored = true
							part.CanCollide = false
							part.CanTouch = false
							part.CanQuery = false
							part.CastShadow = false
							part.Material = Enum.Material.SmoothPlastic
							part.Color = Color3.new(1, 1, 1)
							-- Subtle specular polish shared with the hero meshes (BlenderAssets.REFLECTANCE).
							part.Reflectance = d.assets.REFLECTANCE or 0
							part.Size = template.size * sc
							part.CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(angle), 0) * CFrame.new(template.center * sc)
							part.Parent = folder
							state.placed += 1
						end
						template.part:Destroy()
						state.built[index] = #list
					else
						state.failed[index] = tostring(reason or "mesh build failed")
						warn("[EVO | MESH] terrain Mesh" .. index .. " fallback skipped: " .. tostring(reason))
					end
				end
				task.wait()
			end
			state.status = "ready"
			print("[EVO] Blender terrain ready: " .. state.placed .. " placements, " .. #BlenderTerrain.indices .. " mesh types")
		end)
		if not ok then
			state.status = "fallback"
			state.reason = tostring(why)
			warn("[EVO | MESH] terrain fallback: " .. tostring(why))
		end
	end)
	return state
end

return BlenderTerrain
