-- Blender hero meshes for the FlagSiege roles BASTION (돌가온) and LUMI (빛모아).
--
-- Mesh mapping was read from the Solaris 0.7 sources (evo/solaris, f04c991), not guessed:
--   src/Client.luau : local mobIds={LUMION=41,TERRAGON=42,SOLARION=43,PIP=44,ZIPP=45,ROLLY=46,PRIZ=47}
--   Studio.py       : names[9]='Lumion' -> export index 41+j-9 = 41 ; names[10]='Terragon' -> 42
--   Cast.py         : terragon() is the orange volcanic rock golem ; lumion() the white/cyan light bird
--   Match.luau      : mob(s,"LUMION",0,-46,...) and mob(s,"TERRAGON",0,46,...) — the light / earth pair
--   Mesh5..40       : ten other Solaris heroes (Bubblekong, Turbo, Cosmo, Volke, Jipper, Inky,
--                     Moffle, Piac, Batz) — none is a stone or light character.
-- So BASTION (돌가온, heavy pusher, hp 1300) -> Mesh42 TERRAGON and LUMI (빛모아, ranged healer,
-- hp 950) -> Mesh41 LUMION.
--
-- Both hero meshes are normalised to 10 studs tall at model scale 1. FlagSiege then applies
-- S.roles[role].scale (v6 true-MOBA: BASTION 0.39, LUMI 0.33 ; v5 was 1.10 / 0.90) times 0.95 / 1.12
-- (ult), so v6 idle heights are RUBIT 2.96 / BASTION 3.71 / LUMI 3.14 studs — dwarfed by the
-- 10.65-stud turrets and 16.75-stud citadel spires.
-- Installed hero MeshParts cast a shadow (CastShadow = true) so the big hulls sit on the court;
-- distant terrain MeshParts stay CastShadow = false for the mobile GPU.
local BlenderCast = {}

BlenderCast.roles = {
	BASTION = { mesh = 42, name = "TERRAGON", height = 10 },
	LUMI = { mesh = 41, name = "LUMION", height = 10 },
}
BlenderCast.order = { "BASTION", "LUMI" }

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

local function build(state, role)
	local cfg = BlenderCast.roles[role]
	local entry = state[role]
	local ok, why = pcall(function()
		local d = services()
		local folder = d.rs:WaitForChild("BlenderMeshes")
		local raw = d.json:JSONDecode(require(folder:WaitForChild("Mesh" .. cfg.mesh)))
		local info, reason = d.assets.build(raw, { name = "Blender_" .. role, height = cfg.height })
		if not info then error(reason, 0) end
		entry.part = info.part
		entry.offset = info.part.CFrame
		entry.size = info.size
		entry.mode = info.mode
		entry.status = "ready"
		print("[EVO] " .. role .. " Blender mesh ready (Mesh" .. cfg.mesh .. " " .. cfg.name .. ", " .. info.mode .. ")")
	end)
	if not ok then
		entry.status = "fallback"
		entry.reason = tostring(why)
		warn("[EVO | MESH] " .. role .. " (Mesh" .. cfg.mesh .. " " .. cfg.name .. ") fallback, basic model kept: " .. tostring(why))
	end
end

-- Starts building BASTION and LUMI meshes off the main thread. Returns a state table whose
-- per-role status is "loading" -> "ready" or "fallback".
function BlenderCast.start()
	local state = { done = false }
	for _, role in ipairs(BlenderCast.order) do
		state[role] = { status = "loading", mesh = BlenderCast.roles[role].mesh }
	end
	task.spawn(function()
		for _, role in ipairs(BlenderCast.order) do
			build(state, role)
			task.wait()
		end
		state.done = true
	end)
	return state
end

function BlenderCast.state(state, role)
	local entry = state and state[role]
	return entry and entry.status or "off"
end

-- Clones the role's Blender MeshPart into a freshly built A.actor model and strips the basic
-- placeholder pieces (PrimaryPart and ShadowAura are preserved, as RubitVisual does).
-- Returns the installed part, or nil when the mesh is not ready (basic model stays).
function BlenderCast.install(state, role, model)
	local entry = state and state[role]
	if not entry or entry.status ~= "ready" then return nil end
	local part
	local ok, issue = pcall(function()
		part = assert(entry.part:Clone(), "MeshPart clone unavailable")
		local root = model:GetPivot()
		part.CFrame = root * entry.offset
		part.CastShadow = true
		part.Parent = model
		for _, child in ipairs(model:GetChildren()) do
			if child:IsA("BasePart") and child ~= model.PrimaryPart and child ~= part and child.Name ~= "ShadowAura" then
				child:Destroy()
			end
		end
	end)
	if not ok then
		if part then pcall(function() part:Destroy() end) end
		entry.status = "fallback"
		entry.reason = tostring(issue)
		warn("[EVO | MESH] " .. role .. " clone fallback, basic model kept: " .. tostring(issue))
		return nil
	end
	return part
end

return BlenderCast
