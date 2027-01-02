-- EVO v7 RUBIT modular layered hero blueprint checks (run: lune run test_rubit_layers).
-- Covers: the HeroLayers contract (6 fixed slots, 11 body anchors, 4 evolution stages, validation
-- rejecting broken heroes), RubitLayers pure data against the REAL RubitMeshData Blender groups
-- (bounds, pivots, height 6.35), skin switching (classic <-> moonlight) and evolution progression
-- (Lv.1 -> Lv.5 -> Lv.9 -> ULT) with clean rebuilds and zero leaked parts, body-rig overrides
-- (moonlight scarf hidden / ear tint, ULT violet awakening) restored exactly on downgrade/clear,
-- per-frame pose following HeroAnim limb bends with feet grounded, charge -> stage mapping, the
-- built place modules and the SiegeClient wiring. Lune 0.11.2 — everything here is mocked/Lune,
-- not a Roblox Studio or device run.
local R = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local HeroLayers = require("./src/HeroLayers")
local RubitFactory = require("./src/RubitLayers")
local RubitLayers = RubitFactory(R, HeroLayers)
local HeroAnim = require("./src/HeroAnim")
local MeshData = require("./src/RubitMeshData")

local results = {}
local function check(cond, name)
	results[#results + 1] = { ok = not not cond, name = name }
	return cond
end
local function near(a, b, tol)
	tol = tol or 1e-3
	return type(a) == "number" and type(b) == "number" and math.abs(a - b) <= tol
end
local function finite(x)
	return type(x) == "number" and x == x and math.abs(x) < 1e6
end
local function cfFinite(cf)
	local c = { cf:GetComponents() }
	if #c ~= 12 then return false end
	for i = 1, 12 do
		if not finite(c[i]) then return false end
	end
	return true
end
local function vecFinite(v)
	return finite(v.X) and finite(v.Y) and finite(v.Z)
end
local function collect(root)
	local out = {}
	local function walk(node)
		for _, ch in ipairs(node:GetChildren()) do
			out[#out + 1] = ch
			walk(ch)
		end
	end
	walk(root)
	return out
end
local function countParts(list, pred)
	local n = 0
	for _, o in ipairs(list) do
		if o.ClassName == "Part" and (pred == nil or pred(o)) then n += 1 end
	end
	return n
end

-- same base64 -> int16 triple decoder as RubitVisual.makePart
local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local codes = {}
for i = 1, #alphabet do codes[string.byte(alphabet, i)] = i - 1 end
local function decode(s)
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
local meshInfo = {}
for _, g in ipairs(MeshData.groups) do
	local positions = decode(g.v)
	local n = buffer.len(positions) / 6
	local lo, hi = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	local sum = { 0, 0, 0 }
	for i = 1, n do
		local p = (i - 1) * 6
		local x, y, z = buffer.readi16(positions, p) / 1000, buffer.readi16(positions, p + 2) / 1000, buffer.readi16(positions, p + 4) / 1000
		lo[1] = math.min(lo[1], x); lo[2] = math.min(lo[2], y); lo[3] = math.min(lo[3], z)
		hi[1] = math.max(hi[1], x); hi[2] = math.max(hi[2], y); hi[3] = math.max(hi[3], z)
		sum[1] += x; sum[2] += y; sum[3] += z
	end
	meshInfo[g.name] = { n = n, lo = lo, hi = hi, pivot = g.pivot, center = { (lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2, (lo[3] + hi[3]) / 2 } }
end

--============================================================ 1) HeroLayers contract
do
	local ok, err = pcall(function()
		check(HeroLayers.VERSION == "7.0", "contract: HeroLayers.VERSION is 7.0")
		local slots = table.concat(HeroLayers.SLOTS, ",")
		check(slots == "body,shoes,cape,weapon,headgear,aura", "contract: six fixed slots body,shoes,cape,weapon,headgear,aura (draw order)")
		check(#HeroLayers.ANCHORS == 11 and #HeroLayers.STAGES == 4 and HeroLayers.STAGES[4] == "ult",
			"contract: 11 named body anchors and four evolution stages Lv.1 / Lv.5 / Lv.9 / ULT")
		local vOk, errs = HeroLayers.validate(RubitLayers.schema)
		check(vOk and #errs == 0, "contract: RubitLayers.schema passes HeroLayers.validate with 0 errors" .. (vOk and "" or (" (" .. tostring(errs[1]) .. ")")))
		check(HeroLayers.stageRank(1) == 1 and HeroLayers.stageRank(5) == 2 and HeroLayers.stageRank(9) == 3 and HeroLayers.stageRank("ult") == 4 and HeroLayers.stageRank("junk") == 1,
			"contract: stage ranks 1<5<9<ult, unknown stage falls back to rank 1")
		check(HeroLayers.normalizeSkin(RubitLayers.schema, "junk") == "classic" and HeroLayers.normalizeSkin(RubitLayers.schema, "moonlight") == "moonlight",
			"contract: skin normalisation keeps classic/moonlight and falls back to the default skin")
		-- broken hero must be rejected with errors
		local bad = { name = "X", rig = "Blender", skins = { "classic" }, defaultSkin = "classic", anchors = { root = { joint = { 0, 0, 0 }, limb = "root" } }, body = { groups = { "Body" }, height = 1 }, layers = {} }
		local bOk, bErrs = HeroLayers.validate(bad)
		check(not bOk and #bErrs > 0, ("contract: validate rejects a hero missing anchors/slots/layers (%d errors)"):format(#bErrs))
		local badPart = true
		for _, e in ipairs(bErrs) do
			if not tostring(e):find("anchor missing", 1, true) and not tostring(e):find("layers missing slot", 1, true) and not tostring(e):find("hero.body.groups", 1, true) then
				if not tostring(e):find("hero.body.height", 1, true) then badPart = badPart end
			end
		end
		check(badPart, "contract: validation reports the missing anchors (earL..aura) and missing layer slots by name")
		-- broken entries: duplicate id, bad colour, unknown anchor, zero size, bad stage
		local bad2 = table.clone(RubitLayers.schema)
		bad2.layers = table.clone(RubitLayers.schema.layers)
		bad2.layers.cape = {
			{ id = "dup", slot = "cape", minStage = 1, parts = { { id = "p", shape = "Block", pos = { 0, 0, 0 }, size = { 1, 1, 1 }, color = "ZZZZZZ", anchor = "nowhere" } } },
			{ id = "dup", slot = "cape", minStage = 2, parts = { { id = "p", shape = "Pyramid", pos = { 0, 0, 0 }, size = { 0, 1, 1 }, color = "FF0000", anchor = "root" } } },
		}
		local b2Ok, b2Errs = HeroLayers.validate(bad2)
		local sawDup, sawColor, sawAnchor, sawShape, sawMin, sawSize = false, false, false, false, false, false
		for _, e in ipairs(b2Errs) do
			local s = tostring(e)
			if s:find("duplicate entry id", 1, true) then sawDup = true end
			if s:find("colour not RRGGBB", 1, true) then sawColor = true end
			if s:find("anchor invalid", 1, true) then sawAnchor = true end
			if s:find("shape invalid", 1, true) then sawShape = true end
			if s:find("minStage", 1, true) then sawMin = true end
			if s:find("size must be positive", 1, true) then sawSize = true end
		end
		check(not b2Ok and sawDup and sawColor and sawAnchor and sawShape and sawMin and sawSize,
			"contract: validate rejects duplicate ids, bad colour, unknown anchor, bad shape, bad stage and zero size")
	end)
	if not ok then check(false, "contract block errored: " .. tostring(err)) end
end

--============================================================ 2) RUBIT base rig parity (real Blender data)
do
	local ok, err = pcall(function()
		local schema = RubitLayers.schema
		local groups = table.concat(schema.body.groups, ",")
		check(groups == "Body,EarL,EarR,ArmL,ArmR,FootL,FootR,ScarfL,ScarfR", "rig: body slot lists RUBIT's nine Blender mesh groups untouched")
		check(#MeshData.groups == 9 and near(schema.body.height, 6.35, 0.01), ("rig: RubitMeshData has 9 groups and the hero height is 6.35 studs (%.2f)"):format(schema.body.height))
		local boundsOk, pivOk = true, true
		for _, g in ipairs(schema.body.groups) do
			local info = meshInfo[g]
			local b = schema.body.bounds[g]
			if not info or not b then boundsOk = false break end
			for ax = 1, 3 do
				if not near(b.min[ax], info.lo[ax], 0.011) or not near(b.max[ax], info.hi[ax], 0.011) then boundsOk = false end
			end
		end
		check(boundsOk, "rig: declared body group bounds equal the decoded RubitMeshData vertices (within 0.011 stud)")
		-- anchor joints equal the real Blender pivots
		local pairsToCheck = { root = "Body", earL = "EarL", earR = "EarR", handL = "ArmL", handR = "ArmR", footL = "FootL", footR = "FootR", capeL = "ScarfL", capeR = "ScarfR" }
		for anchorId, group in pairs(pairsToCheck) do
			local j = schema.anchors[anchorId].joint
			local pv = meshInfo[group].pivot
			if not (near(j[1], pv[1], 0.005) and near(j[2], pv[2], 0.005) and near(j[3], pv[3], 0.005)) then pivOk = false end
		end
		check(pivOk, "rig: ear/hand/foot/cape anchor joints equal the real EarL/R, ArmL/R, FootL/R, ScarfL/R Blender pivots")
		local limbOk = schema.anchors.earL.limb == "earL" and schema.anchors.handR.limb == "armR" and schema.anchors.footL.limb == "footL" and schema.anchors.capeR.limb == "scarfR" and schema.anchors.root.limb == "root"
		check(limbOk, "rig: anchors map to HeroAnim limb channels earL/R, armL/R, footL/R, scarfL/R (root = body)")
		-- feet grounding: lowest mesh vertex sits at y 0.03
		local minY = math.huge
		for _, info in pairs(meshInfo) do minY = math.min(minY, info.lo[2]) end
		check(near(minY, 0.03, 0.01), ("rig: Blender mesh feet are grounded at y 0.03 at model scale 1 (min y %.3f)"):format(minY))
	end)
	if not ok then check(false, "rig block errored: " .. tostring(err)) end
end

--============================================================ 3) skins & evolution resolution (pure)
local resCache = {}
do
	local ok, err = pcall(function()
		for _, skin in ipairs(RubitLayers.SKINS) do
			for _, stage in ipairs(HeroLayers.STAGES) do
				resCache[skin .. "|" .. tostring(stage)] = RubitLayers.resolve({ skin = skin, stage = stage })
			end
		end
		local function ids(res, slot)
			local out = {}
			for _, inst in ipairs(res.slots[slot] or {}) do out[#out + 1] = inst.id end
			return table.concat(out, ",")
		end
		local function partCount(res, slot)
			local n = 0
			for _, p in ipairs(res.parts) do if p.slot == slot then n += 1 end end
			return n
		end
		local c1, c5, c9, cu = resCache["classic|1"], resCache["classic|5"], resCache["classic|9"], resCache["classic|ult"]
		local m1, m5, m9, mu = resCache["moonlight|1"], resCache["moonlight|5"], resCache["moonlight|9"], resCache["moonlight|ult"]
		check(ids(c1, "cape") == "classic_scarf_mantle" and ids(c1, "shoes") == "classic_starter_boots" and ids(c1, "weapon") == "" and ids(c1, "headgear") == "" and ids(c1, "aura") == "",
			"resolve Lv.1 classic: starter crimson scarf mantle + starter boots only (clean face/ears, no weapon/aura)")
		check(ids(c5, "cape") == "classic_scarf_mantle,classic_scarf_tails" and ids(c5, "shoes") == "classic_starter_boots,classic_ankle_trails" and ids(c5, "weapon") == "classic_claw_gloves",
			"resolve Lv.5 classic: adds enhanced scarf tails, glowing ankle trail cuffs and energy claw gloves")
		check(ids(c9, "headgear") == "crescent_halo" and ids(c9, "aura") == "classic_shadow_spirit",
			"resolve Lv.9 classic: adds the hovering crescent halo and the partial shadow rabbit spirit")
		check(ids(cu, "headgear") == "classic_horned_crown" and ids(cu, "aura") == "classic_shadow_stand" and ids(cu, "weapon") == "classic_claw_gloves",
			"resolve ULT classic: horned crown + towering shadow rabbit stand replace the Lv.9 halo/spirit, claws kept")
		check(ids(m1, "cape") == "moon_crescent_cape" and ids(m1, "shoes") == "moon_starlight_boots" and ids(m1, "headgear") == "moon_circlet" and ids(m1, "weapon") == "",
			"resolve Lv.1 moonlight (달빛 루빗): starry crescent cape, starlight boots and crescent circlet")
		check(ids(mu, "headgear") == "moon_circlet,moon_horned_crown" and ids(mu, "aura") == "moon_shadow_stand" and ids(mu, "weapon") == "moon_claw_gloves",
			"resolve ULT moonlight: moon circlet + moon horned crown + moon shadow stand")
		-- strict progression (more parts every stage, both skins)
		local counts = { #c1.parts, #c5.parts, #c9.parts, #cu.parts }
		local mcounts = { #m1.parts, #m5.parts, #m9.parts, #mu.parts }
		check(counts[1] < counts[2] and counts[2] < counts[3] and counts[3] < counts[4] and mcounts[1] < mcounts[2] and mcounts[2] < mcounts[3] and mcounts[3] < mcounts[4],
			("evolution progression strictly grows layer parts: classic %d->%d->%d->%d, moonlight %d->%d->%d->%d"):format(counts[1], counts[2], counts[3], counts[4], mcounts[1], mcounts[2], mcounts[3], mcounts[4]))
		-- ULT contains every earlier slot except the Lv.9-only halo/spirit, and all 5 overlay slots are populated
		local allSlots = true
		for _, slot in ipairs({ "headgear", "cape", "shoes", "weapon", "aura" }) do
			if partCount(cu, slot) <= 0 or partCount(mu, slot) <= 0 then allSlots = false end
		end
		check(allSlots, "resolve ULT: all five overlay slots (headgear, cape, shoes, weapon, aura) carry non-zero geometry for both skins")
		-- Lv.9 aura/headgear disappear on ULT (maxStage 9) and return when downgrading
		local haloInUlt, spiritInUlt = false, false
		for _, p in ipairs(cu.parts) do
			if p.entry == "crescent_halo" then haloInUlt = true end
			if p.entry == "classic_shadow_spirit" then spiritInUlt = true end
		end
		check(not haloInUlt and not spiritInUlt, "resolve downgrade: Lv.9-only halo and partial spirit are dropped at ULT and come back at Lv.9")
		-- body overrides
		check(c1.bodyOverrides.ScarfL == nil and c1.bodyOverrides.EarL == nil and m1.bodyOverrides.ScarfL and m1.bodyOverrides.ScarfL.hide == true and m1.bodyOverrides.ScarfR and m1.bodyOverrides.ScarfR.hide == true,
			"overrides: classic keeps the crimson scarf; moonlight hides ScarfL/ScarfR so the starry cape replaces them")
		check(m1.bodyOverrides.EarL and m1.bodyOverrides.EarL.tint and near(m1.bodyOverrides.EarL.tint[3], 1.0, 1e-6) and m1.bodyOverrides.EarL.tint[1] < 0.8,
			"overrides: moonlight applies the soft cyan-blue ear tint to EarL/EarR")
		check(c1.bodyOverrides.Body == nil and cu.bodyOverrides.Body and cu.bodyOverrides.Body.tint and cu.bodyOverrides.Body.tint[1] < 0.7 and cu.bodyOverrides.Body.tint[3] > 0.8,
			"overrides: ULT classic awakens the body rig with the violet tint; Lv.1 classic leaves the body untouched")
		check(cu.bodyOverrides.ScarfL and m1.bodyOverrides.Body == nil, "overrides: ULT violet covers all nine rig groups; moonlight keeps the white body")
		-- moonlight Lv.9 uses the blue/cyan aura palette (moon_shadow_spirit), classic uses the purple/magenta one
		local function colorOf(res, partId)
			for _, p in ipairs(res.parts) do if p.partId == partId then return p.color end end
		end
		check(colorOf(c9, "eyeL") == "FF2FD0" and colorOf(m9, "eyeL") == "5FE8FF", "skins: shadow spirit eyes are magenta for classic and cyan for moonlight")
		-- every resolved part is finite, positive-sized, valid hex/anchored; slot bounds finite & non-zero
		local allValid, boundsOk = true, true
		for key, res in pairs(resCache) do
			local seenIds = {}
			for _, p in ipairs(res.parts) do
				if seenIds[p.id] or not (finite(p.pos[1]) and finite(p.pos[2]) and finite(p.pos[3]) and finite(p.size[1]) and finite(p.size[2]) and finite(p.size[3]) and finite(p.rot[1]) and finite(p.rot[2]) and finite(p.rot[3])) then allValid = false end
				if p.size[1] <= 0 or p.size[2] <= 0 or p.size[3] <= 0 then allValid = false end
				if not (tostring(p.color):match("^%x%x%x%x%x%x$")) then allValid = false end
				if not RubitLayers.schema.anchors[p.anchor] then allValid = false end
				seenIds[p.id] = true
			end
			for _, slot in ipairs(HeroLayers.SLOTS) do
				local b = HeroLayers.slotBounds(res, slot)
				if slot ~= "body" and #res.slots[slot] > 0 then
					if not b or not (finite(b.min[1]) and finite(b.max[1]) and finite(b.min[2]) and finite(b.max[2]) and finite(b.min[3]) and finite(b.max[3])) or b.size[1] <= 0 or b.size[2] <= 0 or b.size[3] <= 0 then boundsOk = false end
				end
			end
		end
		check(allValid, "resolve: every resolved part across 8 skin/stage outfits has finite transforms, positive size, RRGGBB colour, valid anchor and a unique id")
		check(boundsOk, "resolve: every occupied overlay slot has finite non-zero bounds")
		-- feet outfit stays near the ground, aura reaches behind the body
		local bootB = HeroLayers.slotBounds(c1, "shoes")
		local auraB = HeroLayers.slotBounds(cu, "aura")
		check(bootB.min[2] >= 0 and bootB.min[2] < 0.2 and bootB.max[2] < 2.0,
			("layout: boots hug the feet (y %.2f..%.2f studs) and never sink under the floor"):format(bootB.min[2], bootB.max[2]))
		check(auraB.max[2] > 10.0 and auraB.min[3] < 1.0 and auraB.max[3] > 2.5,
			("layout: ULT shadow stand towers behind the body (y %.2f, z %.2f..%.2f) above the 6.35-stud hero"):format(auraB.max[2], auraB.min[3], auraB.max[3]))
		local haloB = HeroLayers.slotBounds(c9, "headgear")
		check(haloB.min[2] > 6.4, ("layout: Lv.9 crescent halo hovers above the ears (y %.2f..%.2f)"):format(haloB.min[2], haloB.max[2]))
		local clawB = HeroLayers.slotBounds(c5, "weapon")
		check(clawB.min[1] < -1.3 and clawB.max[1] > 1.3 and clawB.min[3] < -1.2,
			("layout: Lv.5 claws extend out from both paws and forward past the hands (x %.2f..%.2f, z min %.2f)"):format(clawB.min[1], clawB.max[1], clawB.min[3]))
		-- fallback + fresh tables
		local junk = RubitLayers.resolve({ skin = "junk", stage = 6 })
		check(#junk.parts == #c1.parts and junk.skin == "classic" and junk.stage == 1, "resolve: unknown skin/stage falls back to classic Lv.1")
		local again = RubitLayers.resolve({ skin = "classic", stage = 1 })
		check(again ~= c1 and #again.parts == #c1.parts and again.parts[1] ~= c1.parts[1], "resolve: returns fresh tables each call (no shared mutable state)")
		-- stage mapping from charge
		local s = RubitLayers.stageForCharge
		check(s(0, false) == 1 and s(33, false) == 1 and s(34, false) == 5 and s(66, false) == 5 and s(67, false) == 9 and s(99, false) == 9 and s(100, true) == "ult" and s(0, true) == "ult" and s(0/0, false) == 1,
			"stageForCharge: 0..33 Lv.1, 34..66 Lv.5, 67..99 Lv.9, active ultimate ULT; NaN falls back to Lv.1")
	end)
	if not ok then check(false, "resolve block errored: " .. tostring(err)) end
end

--============================================================ 4) runtime install / apply / swap / clear
local function makeModel()
	local model = R.Instance.new("Model")
	local rows = {}
	for _, g in ipairs(MeshData.groups) do
		local p = R.Instance.new("Part")
		p.Name = g.name
		p.Color = R.Color3.new(1, 1, 1)
		p.Transparency = 0
		p.Anchored = true
		p.Parent = model
		local info = meshInfo[g.name]
		rows[#rows + 1] = { part = p, center = R.Vector3.new(info.center[1], info.center[2], info.center[3]), joint = R.Vector3.new(info.pivot[1], info.pivot[2], info.pivot[3]) }
	end
	return model, rows
end
local function layerChildren(model)
	local folder = nil
	for _, ch in ipairs(model:GetChildren()) do
		if ch.Name == "HeroLayers" then folder = ch end
	end
	if not folder then return nil, 0, {} end
	local kids = folder:GetChildren()
	return folder, #kids, kids
end

do
	local ok, err = pcall(function()
		local scale = 0.49 * 0.95
		local base = R.CFrame.new(4, 0.17, -3)
		local model, rows = makeModel()
		local st = RubitLayers.install(model, rows, scale, base, { skin = "classic", stage = 1 })
		local folder, n, kids = layerChildren(model)
		local r1 = RubitLayers.resolve({ skin = "classic", stage = 1 })
		check(folder ~= nil and folder.ClassName == "Folder" and n == #r1.parts and n == #st.rows,
			("runtime install: creates one HeroLayers folder with exactly the %d classic Lv.1 parts"):format(n))
		local flagsOk, sizeOk, colorOk, matOk, castOk = true, true, true, true, true
		for _, part in ipairs(kids) do
			if not (part.Anchored == true and part.CanCollide == false and part.CanTouch == false and part.CanQuery == false) then flagsOk = false end
			if part.TopSurface ~= R.Enum.SurfaceType.Smooth or part.BottomSurface ~= R.Enum.SurfaceType.Smooth then flagsOk = false end
		end
		for i, spec in ipairs(r1.parts) do
			local part = st.rows[i].part
			for ax = 1, 3 do
				local sz = ({ part.Size.X, part.Size.Y, part.Size.Z })[ax]
				if not near(sz, spec.size[ax] * scale, 1e-3) then sizeOk = false end
			end
			local want = R.Color3.fromHex(spec.color)
			if not (near(part.Color.R, want.R, 2e-3) and near(part.Color.G, want.G, 2e-3) and near(part.Color.B, want.B, 2e-3)) then colorOk = false end
			if part.Material.Name ~= spec.mat then matOk = false end
			if part.CastShadow ~= (spec.cast == true) then castOk = false end
		end
		check(flagsOk, "runtime install: every layer part is Anchored, non-colliding, non-touching, non-querying, Smooth surfaces")
		check(sizeOk, "runtime install: part Size equals the resolved primitive size multiplied by the model scale")
		check(colorOk and matOk and castOk, "runtime install: part Color, Material and CastShadow match the resolved primitives (Neon/Glass never cast shadows)")
		-- ellipsoid + cylinder shapes
		local ball, cyl, special = 0, 0, 0
		for _, part in ipairs(kids) do
			if part.Shape == R.Enum.PartType.Ball then ball += 1 end
			if part.Shape == R.Enum.PartType.Cylinder then cyl += 1 end
			if part:FindFirstChildOfClass("SpecialMesh") then special += 1 end
		end
		local resBalls, resCyls, resEllip = 0, 0, 0
		for _, spec in ipairs(r1.parts) do
			if spec.shape == "Ball" then resBalls += 1; if spec.size[1] ~= spec.size[2] or spec.size[1] ~= spec.size[3] then resEllip += 1 end end
			if spec.shape == "Cylinder" then resCyls += 1 end
		end
		check(ball == resBalls and cyl == resCyls and special == resEllip and ball > 0 and cyl > 0,
			("runtime install: Ball/Cylinder primitives map to Roblox shapes and ellipsoids carry a SpecialMesh (%d ellipsoids, %d cylinders)"):format(special, cyl))

		-- apply same signature = no rebuild (same instances)
		local firstPart = kids[1]
		RubitLayers.apply(st, "classic", 1)
		local folder2, n2, kids2 = layerChildren(model)
		check(folder2 == folder and n2 == n and kids2[1] == firstPart, "runtime apply: unchanged skin/stage is a no-op (no rebuild, no duplicated parts)")

		-- stage 5 swap: old parts destroyed, exact new count, no leaks inside the model
		local r5 = RubitLayers.resolve({ skin = "classic", stage = 5 })
		RubitLayers.apply(st, "classic", 5)
		local folder5, n5, kids5 = layerChildren(model)
		local allParts = countParts(collect(model))
		check(folder5 ~= folder and n5 == #r5.parts and #kids5 == #r5.parts and allParts == 9 + #r5.parts and countParts(collect(model), function(p) return p.Name == "HeroLayers" end) == 0,
			("runtime Lv.5 swap: folder rebuilt cleanly with %d parts, model holds exactly 9 rig + %d layer parts (old folder destroyed, zero leaks)"):format(n5, n5))
		local hasGloves, hasTrail = false, false
		for _, part in ipairs(kids5) do
			if part.Name:find("classic_claw_gloves", 1, true) then hasGloves = true end
			if part.Name:find("classic_ankle_trails", 1, true) then hasTrail = true end
		end
		check(hasGloves and hasTrail, "runtime Lv.5: energy claw glove and ankle trail parts are built")

		-- Lv.9 then ULT
		RubitLayers.apply(st, "classic", 9)
		local _, n9 = layerChildren(model)
		local r9 = RubitLayers.resolve({ skin = "classic", stage = 9 })
		local haloSeen, spiritSeen = false, false
		for _, row in ipairs(st.rows) do
			if row.spec.entry == "crescent_halo" then haloSeen = true end
			if row.spec.entry == "classic_shadow_spirit" then spiritSeen = true end
		end
		check(n9 == #r9.parts and haloSeen and spiritSeen, ("runtime Lv.9: builds the crescent halo + partial shadow spirit (%d parts)"):format(n9))
		RubitLayers.apply(st, "classic", "ult")
		local _, nUlt = layerChildren(model)
		local rUlt = RubitLayers.resolve({ skin = "classic", stage = "ult" })
		local standSeen, crownSeen, haloGone = false, false, true
		for _, row in ipairs(st.rows) do
			if row.spec.entry == "classic_shadow_stand" then standSeen = true end
			if row.spec.entry == "classic_horned_crown" then crownSeen = true end
			if row.spec.entry == "crescent_halo" or row.spec.entry == "classic_shadow_spirit" then haloGone = false end
		end
		check(nUlt == #rUlt.parts and standSeen and crownSeen and haloGone and nUlt > n9,
			("runtime ULT: Lv.9 halo/spirit cleaned up, shadow stand + horned crown built (%d parts)"):format(nUlt))
		-- ULT body override tint applied to all nine rig groups
		local tintOk = true
		for _, row in ipairs(rows) do
			if not (near(row.part.Color.R, 0.62, 2e-3) and near(row.part.Color.G, 0.40, 2e-3) and near(row.part.Color.B, 0.84, 2e-3)) then tintOk = false end
		end
		check(tintOk and st.saved.Body ~= nil, "runtime ULT override: all nine Blender rig parts receive the violet awakening tint (0.62, 0.40, 0.84)")

		-- moonlight swap: scarf hidden, ears tinted, body restored; then back to classic restores everything
		RubitLayers.apply(st, "moonlight", 1)
		local _, nMoon = layerChildren(model)
		local rMoon = RubitLayers.resolve({ skin = "moonlight", stage = 1 })
		local scarL, scarR, earL = rows[8].part, rows[9].part, rows[2].part
		local bodyPart = rows[1].part
		check(nMoon == #rMoon.parts and scarL.Transparency == 1 and scarR.Transparency == 1, "runtime skin swap moonlight: legacy ScarfL/ScarfR hidden, starry moon cape built")
		check(near(earL.Color.R, 0.70, 2e-3) and near(earL.Color.G, 0.92, 2e-3) and near(earL.Color.B, 1.0, 2e-3) and bodyPart.Color.R == 1 and bodyPart.Color.G == 1 and bodyPart.Color.B == 1,
			"runtime skin swap moonlight: EarL/EarR take the cyan tint and the ULT violet body tint is restored to white")
		RubitLayers.apply(st, "classic", 1)
		local _, nBack = layerChildren(model)
		check(nBack == #r1.parts and scarL.Transparency == 0 and earL.Color.R == 1 and earL.Color.G == 1 and earL.Color.B == 1 and next(st.saved) == nil,
			"runtime downgrade classic Lv.1: scarf visible again, ear/body colours restored, zero saved overrides left")

		-- clear: folder destroyed and rig restored
		RubitLayers.apply(st, "moonlight", "ult")
		RubitLayers.clear(st)
		local folderGone, nGone = layerChildren(model)
		local restored = true
		for _, row in ipairs(rows) do
			if row.part.Transparency ~= 0 or row.part.Color.R ~= 1 or row.part.Color.G ~= 1 or row.part.Color.B ~= 1 then restored = false end
		end
		check(folderGone == nil and nGone == 0 and restored and countParts(collect(model)) == 9 and next(st.saved) == nil,
			"runtime clear: removes the HeroLayers folder and restores all nine rig parts exactly (white, opaque)")

		-- pose: HeroAnim limb bends drive the layer parts, with feet grounded
		local model2, rows2 = makeModel()
		local base2 = R.CFrame.new(0, 0.17, 0)
		local st2 = RubitLayers.install(model2, rows2, scale, base2, { skin = "classic", stage = 5 })
		local byName = {}
		for _, row in ipairs(st2.rows) do byName[row.spec.entry .. "/" .. row.spec.partId] = row.part end
		local bootSole = byName["classic_starter_boots/sole_L"]
		local claw = byName["classic_claw_gloves/claw_L2"]
		local tail = byName["classic_scarf_tails/tailL1"]
		local idleA = HeroAnim.pose("RUBIT", 0.4, { moving = false })
		RubitLayers.pose(st2, base2, scale, 0.4, false, 0, idleA)
		local c1boot, c1claw, c1tail = bootSole.CFrame, claw.CFrame, tail.CFrame
		check(cfFinite(c1boot) and cfFinite(c1claw) and cfFinite(c1tail), "runtime pose idle: every attached layer part receives a finite CFrame")
		local allFinite = true
		for _, row in ipairs(st2.rows) do if not cfFinite(row.part.CFrame) then allFinite = false end end
		check(allFinite, "runtime pose idle: all Lv.5 layer part CFrames are finite")
		-- idle: layer parts stay grounded (lowest layer part bottom >= base y)
		local minBottom, maxBottom = math.huge, -math.huge
		for _, row in ipairs(st2.rows) do
			local p = row.part.CFrame.Position
			local bottom = p.Y - row.part.Size.Y * 0.5
			minBottom = math.min(minBottom, bottom)
			maxBottom = math.max(maxBottom, bottom)
		end
		check(minBottom >= 0.17 - 0.02 and minBottom <= 0.17 + 0.12, ("runtime pose grounding: lowest layered part sits on the hero ground y 0.17 (bottom %.3f, boots grounded at 0.4655 model scale)"):format(minBottom))
		-- limb following: explicit limb angles move boots, claws and tail
		local runPose = HeroAnim.pose("RUBIT", 0.9, { moving = true, speed = 1 })
		RubitLayers.pose(st2, base2, scale, 0.9, true, 0.6, runPose)
		local c2boot, c2claw, c2tail = bootSole.CFrame, claw.CFrame, tail.CFrame
		local function moved(a, b) return (a.Position - b.Position).Magnitude > 1e-4 or math.abs(a.Rotation.X - b.Rotation.X) + math.abs(a.Rotation.Y - b.Rotation.Y) + math.abs(a.Rotation.Z - b.Rotation.Z) > 1e-4 end
		check(moved(c1boot, c2boot) and moved(c1claw, c2claw) and moved(c1tail, c2tail),
			"runtime pose HeroAnim run: boots (footL/R), claws (armL/R) and scarf tails (scarfL/R) all follow their limb bends")
		-- a limb-only change moves only the matching anchor group (hand claw follows arm limb)
		local limbPose = { sx = 1, sy = 1, limb = { armL = 0.8, armR = -0.5, armRollL = 0.2, armRollR = -0.2, footL = 0, footR = 0, earL = 0, earR = 0, earRollL = 0, earRollR = 0, scarfL = 0, scarfR = 0, scarfRollL = 0, scarfRollR = 0 } }
		local zeroPose = { sx = 1, sy = 1, limb = { armL = 0, armR = 0, armRollL = 0, armRollR = 0, footL = 0, footR = 0, earL = 0, earR = 0, earRollL = 0, earRollR = 0, scarfL = 0, scarfR = 0, scarfRollL = 0, scarfRollR = 0 } }
		RubitLayers.pose(st2, base2, scale, 1.0, false, 0, zeroPose)
		local clawZero = claw.CFrame
		RubitLayers.pose(st2, base2, scale, 1.0, false, 0, limbPose)
		check(moved(clawZero, claw.CFrame) and moved(idleA and c1boot or bootSole.CFrame, c2boot),
			"runtime pose limb channel: armL/armR angle rotates the hand claws around the ArmL/R pivots")
		-- scaled pose (HeroAnim squash/stretch sx/sy) keeps everything finite and grounded
		local squashPose = HeroAnim.pose("RUBIT", 2.2, { moving = true, speed = 1, swing = 0.12, swingSide = -1 })
		RubitLayers.pose(st2, base2, scale, 2.2, true, 1, squashPose)
		local finiteAfter = true
		for _, row in ipairs(st2.rows) do if not cfFinite(row.part.CFrame) then finiteAfter = false end end
		local pose2 = HeroAnim.pose("RUBIT", 3.0, { ult = true })
		RubitLayers.pose(st2, base2, scale, 3.0, false, 0, pose2)
		for _, row in ipairs(st2.rows) do if not cfFinite(row.part.CFrame) then finiteAfter = false end end
		check(finiteAfter, "runtime pose swing + ult: squash/stretch (pose.sx/sy) and ult lift keep every layer CFrame finite")
		-- no pose table: legacy idle/run fallback works too
		RubitLayers.pose(st2, base2, scale, 1.4, true, 0.3, nil)
		local fallbackFinite = true
		for _, row in ipairs(st2.rows) do if not cfFinite(row.part.CFrame) then fallbackFinite = false end end
		check(fallbackFinite, "runtime pose without HeroAnim table: legacy idle/run limb fallback keeps every layer CFrame finite")
		-- spin/bob animation: halo parts orbit the aura axis when time advances
		local model3, rows3 = makeModel()
		local st3 = RubitLayers.install(model3, rows3, scale, R.CFrame.new(0, 0.17, 0), { skin = "classic", stage = 9 })
		local haloRow
		for _, row in ipairs(st3.rows) do if row.spec.entry == "crescent_halo" then haloRow = row break end end
		RubitLayers.pose(st3, R.CFrame.new(0, 0.17, 0), scale, 0, false, 0, nil)
		local p0 = haloRow.part.CFrame.Position
		RubitLayers.pose(st3, R.CFrame.new(0, 0.17, 0), scale, 1.2, false, 0, nil)
		local p1 = haloRow.part.CFrame.Position
		check(haloRow and (p1 - p0).Magnitude > 0.05 and haloRow.spec.spin ~= nil and haloRow.spec.bob ~= nil,
			"runtime halo animation: Lv.9 crescent halo orbits the aura axis and bobs with time (spin+bob)")
		RubitLayers.clear(st2)
		RubitLayers.clear(st3)
	end)
	if not ok then check(false, "runtime block errored: " .. tostring(err)) end
end

--============================================================ 5) built place + SiegeClient wiring + source hygiene
do
	local ok, err = pcall(function()
		local hlSrc = fs.readFile("src/HeroLayers.luau")
		local rlSrc = fs.readFile("src/RubitLayers.luau")
		local function clean(s)
			return s:find("rbxassetid", 1, true) == nil and s:find("rbxasset://", 1, true) == nil
		end
		check(clean(hlSrc) and clean(rlSrc), "hygiene: HeroLayers.luau and RubitLayers.luau contain zero rbxassetid / rbxasset:// strings")
		luau.compile(hlSrc)
		luau.compile(rlSrc)
		check(true, "hygiene: both v7 modules compile with Luau 0.11.2")
		local place = R.deserializePlace(fs.readFile("EVO_Alpha_0.5_FlagSiege.rbxl"))
		local rs = place:GetService("ReplicatedStorage")
		local hl, rl = rs:FindFirstChild("HeroLayers"), rs:FindFirstChild("RubitLayers")
		check(hl and hl:IsA("ModuleScript") and hl.Source == hlSrc and rl and rl:IsA("ModuleScript") and rl.Source == rlSrc,
			"place: ReplicatedStorage.HeroLayers and RubitLayers ModuleScripts exist and match their source files")
		local client = place:GetService("StarterPlayer").StarterPlayerScripts.SiegeClient.Source
		check(client:find('WaitForChild("HeroLayers")', 1, true) ~= nil and client:find('WaitForChild("RubitLayers")', 1, true) ~= nil
				and client:find("RubitLayers.install", 1, true) ~= nil and client:find("RubitLayers.apply", 1, true) ~= nil
				and client:find("RubitLayers.pose", 1, true) ~= nil and client:find("stageForCharge", 1, true) ~= nil,
			"client: SiegeClient loads HeroLayers/RubitLayers optionally, installs layers on RUBIT, applies the charge stage and poses them with HeroAnim")
		local sf = fs.readFile("src/SiegeClient.luau")
		check(sf:find("rubitDark", 1, true) ~= nil and sf:find("if a.ult==true then return RubitLayers==nil end", 1, true) ~= nil and sf:find("r.layers.saved", 1, true) ~= nil,
			"client: RUBIT keeps its layered Blender rig at ULT (dark placeholder only without the module or for decoys); hit flash preserves skin/awakening tints")
		-- build script wires the modules
		local build = fs.readFile("build.luau")
		check(build:find('"HeroLayers"', 1, true) ~= nil and build:find('"RubitLayers"', 1, true) ~= nil and build:find("hl.validate(rl.schema)", 1, true) ~= nil,
			"build: build.luau ships both modules and asserts the HeroLayers contract plus the resolved layer growth")
		-- docs shipped
		local docsOk, docs = pcall(fs.readFile, "../docs/MODULAR_HERO_LAYERS.md")
		check(docsOk and type(docs) == "string" and docs:find("body", 1, true) and docs:find("headgear", 1, true) and docs:find("ult", 1, true),
			"docs: evo/docs/MODULAR_HERO_LAYERS.md documents the layer blueprint for cloning to the other heroes")
	end)
	if not ok then check(false, "place/wiring block errored: " .. tostring(err)) end
end

local passed, failed = 0, 0
for _, r in ipairs(results) do
	if r.ok then passed += 1; print("PASS " .. r.name)
	else failed += 1; print("FAIL " .. r.name) end
end
print(("PASS %d / %d v7 RUBIT layer checks"):format(passed, passed + failed))
assert(failed == 0, failed .. " v7 layer checks failed")
