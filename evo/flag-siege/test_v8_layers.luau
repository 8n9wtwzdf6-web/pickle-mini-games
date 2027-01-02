-- EVO v8 BASTION / LUMI modular layered hero blueprint checks (run: lune run test_v8_layers).
-- Covers: HeroLayers contract validity for BastionLayers (BASTION = Mesh42 TERRAGON) and LumiLayers
-- (LUMI = Mesh41 LUMION) against the REAL Blender mesh data (bounds, 10-stud height, anchor landmarks),
-- skin switching (classic <-> magma_king / aurora), Lv.1 -> Lv.5 -> Lv.9 -> ULT progressive counts and
-- entry ids, body-override tints restored on downgrade/clear, runtime install/apply/pose/clear with zero
-- leaked parts, feet/boots grounding, aura spin+bob, the v8 LUMI ULT nova contrast palette in
-- SkillVfx, the built place modules, SiegeClient wiring and source hygiene (zero rbxassetid).
-- Lune 0.11.2 — everything here is mocked/Lune, not a Roblox Studio or device run.
local R = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local HeroLayers = require("./src/HeroLayers")
local BastionLayers = require("./src/BastionLayers")(R, HeroLayers)
local LumiLayers = require("./src/LumiLayers")(R, HeroLayers)
local HeroAnim = require("./src/HeroAnim")
local SkillVfx = require("./src/SkillVfx")(R)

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
local function countParts(list)
	local n = 0
	for _, o in ipairs(list) do
		if o.ClassName == "Part" then n += 1 end
	end
	return n
end
local function countMeshParts(list)
	local n = 0
	for _, o in ipairs(list) do
		if o.ClassName == "MeshPart" then n += 1 end
	end
	return n
end
local function hex6(h)
	return type(h) == "string" and #h == 6 and h:match("^%x%x%x%x%x%x$") ~= nil
end

-- ---- decode the real Mesh41/Mesh42 Blender data embedded in src/blender (same JSON BlenderAssets reads)
local json = require("@lune/serde")
local function meshInfo(n)
	local src = fs.readFile("src/blender/Mesh" .. n .. ".luau")
	local body = src:match("^return %[==%[(.*)%]==%]%s*$")
	local raw = json.decode("json", body)
	local verts = raw[2]
	local count = #verts / 3
	local h = 0
	local loX, hiX, loY, hiY, loZ, hiZ = math.huge, -math.huge, math.huge, -math.huge, math.huge, -math.huge
	for i = 1, count do
		local x, y, z = verts[(i - 1) * 3 + 1] / 10000, verts[(i - 1) * 3 + 2] / 10000, verts[(i - 1) * 3 + 3] / 10000
		loX = math.min(loX, x); hiX = math.max(hiX, x)
		loY = math.min(loY, y); hiY = math.max(hiY, y)
		loZ = math.min(loZ, z); hiZ = math.max(hiZ, z)
	end
	h = hiY - loY
	-- BlenderAssets.build normalises to height 10: actor-space vertex = raw * (10 / rawHeight)
	local fix = 10 / h
	return {
		raw = raw, palette = raw[1], verts = count, tris = #raw[3] / 4, height = h,
		min = { loX * fix, loY * fix, loZ * fix }, max = { hiX * fix, hiY * fix, hiZ * fix },
	}
end
local BASTION_MESH = meshInfo(42)
local LUMI_MESH = meshInfo(41)

--============================================================ 1) contract + real Blender mesh bounds
do
	local ok, err = pcall(function()
		check(HeroLayers.VERSION == "7.0" and HeroLayers.STAGE_RANK.ult == 4, "contract: shared HeroLayers contract unchanged (v7.0, 6 slots, 4 stages)")
		local bOk, bErrs = HeroLayers.validate(BastionLayers.schema)
		check(bOk and #bErrs == 0, "contract: BastionLayers.schema passes HeroLayers.validate with 0 errors" .. (bOk and "" or (" (" .. tostring(bErrs[1]) .. ")")))
		local lOk, lErrs = HeroLayers.validate(LumiLayers.schema)
		check(lOk and #lErrs == 0, "contract: LumiLayers.schema passes HeroLayers.validate with 0 errors" .. (lOk and "" or (" (" .. tostring(lErrs[1]) .. ")")))
		check(BastionLayers.NAME == "BASTION" and LumiLayers.NAME == "LUMI" and BastionLayers.VERSION == "8.0" and LumiLayers.VERSION == "8.0",
			"contract: BASTION and LUMI modules report NAME and VERSION 8.0")
		check(table.concat(BastionLayers.SKINS, ",") == "classic,magma_king" and table.concat(LumiLayers.SKINS, ",") == "classic,aurora"
			and BastionLayers.DEFAULT_SKIN == "classic" and LumiLayers.DEFAULT_SKIN == "classic",
			"skins: BASTION = classic / magma_king (용암왕), LUMI = classic / aurora (오로라 빛모아), default classic")
		-- body slots are the real baked MeshParts (BlenderCast names them "Blender_" .. role)
		check(table.concat(BastionLayers.schema.body.groups, ",") == "Blender_BASTION" and table.concat(LumiLayers.schema.body.groups, ",") == "Blender_LUMI",
			"rig: body slot is the single baked Blender MeshPart Blender_BASTION / Blender_LUMI (the name BlenderCast.install gives it)")
		check(near(BastionLayers.schema.body.height, 10, 0.001) and near(LumiLayers.schema.body.height, 10, 0.001),
			"rig: both Blender meshes are normalised to 10 studs tall at model scale 1 (MOBA scale applied by SiegeClient: 0.39 / 0.33 x 0.95)")
		-- declared bounds equal the real decoded mesh data (height normalised to 10, bottom at y 0)
		for _, pair in ipairs({ { BastionLayers.schema, BASTION_MESH, "BASTION Mesh42 TERRAGON" }, { LumiLayers.schema, LUMI_MESH, "LUMI Mesh41 LUMION" } }) do
			local schema, info, label = pair[1], pair[2], pair[3]
			local b = schema.body.bounds[schema.body.groups[1]]
			local okB = true
			for ax = 1, 3 do
				if not near(b.min[ax], info.min[ax], 0.011) or not near(b.max[ax], info.max[ax], 0.011) then okB = false end
			end
			check(okB and near(info.min[2], 0, 0.005) and near(info.max[2], 10, 0.005),
				("rig: %s declared body bounds equal the decoded Blender vertices normalised to 10 studs (x %.2f..%.2f y %.2f..%.2f z %.2f..%.2f)"):format(label, info.min[1], info.max[1], info.min[2], info.max[2], info.min[3], info.max[3]))
		end
		-- single-MeshPart heroes: all 11 anchors exist, are finite and carry limb = root
		for _, mod in ipairs({ BastionLayers, LumiLayers }) do
			local anchorsOk, allRoot = true, true
			for _, a in ipairs(HeroLayers.ANCHORS) do
				local def = mod.schema.anchors[a]
				if not def or not (finite(def.joint[1]) and finite(def.joint[2]) and finite(def.joint[3])) then anchorsOk = false end
				if def and def.limb ~= "root" then allRoot = false end
			end
			check(anchorsOk and allRoot and HeroAnim.pose(mod.NAME, 0.3, {}).limb == nil,
				("anchors %s: 11 landmarks with limb = root (single baked MeshPart has no per-limb rig; HeroAnim returns no limb table)"):format(mod.NAME))
		end
		check(near(BastionLayers.schema.anchors.root.joint[1], 0) and near(BastionLayers.schema.anchors.root.joint[3], 0)
			and near(BastionLayers.schema.anchors.aura.joint[3], -0.6839, 1e-3) and near(LumiLayers.schema.anchors.aura.joint[3], -0.5503, 1e-3),
			"anchors: root stays at the actor origin, aura spin axis sits at the mesh centre Z (Mesh42 -0.6839, Mesh41 -0.5503 stud offset)")
		-- anchor landmarks sit inside the model bounds (jaw/fists/feet for BASTION, head/wing/anklet for LUMI)
		local bb, lb = BastionLayers.schema.anchors, LumiLayers.schema.anchors
		check(bb.head.joint[3] < -3.5 and math.abs(bb.handL.joint[1] + 3.42) < 0.01 and bb.footL.joint[2] < 1.0,
			"anchors BASTION: head at the front jaw, hands at both rock fists (x -+3.42), feet at the basalt boots (y < 1)")
		check(lb.head.joint[2] > 6.5 and lb.handL.joint[1] < -2.0 and lb.footL.joint[2] < 1.5,
			"anchors LUMI: head at the white head (y 7.2), hands at the wing wrists, feet at the hovering ankle rings")
		-- broken hero is still rejected
		local bad = table.clone(BastionLayers.schema)
		bad.layers = table.clone(BastionLayers.schema.layers)
		bad.layers.cape = { { id = "x", slot = "cape", parts = { { id = "p", shape = "Block", pos = { 0, 0, 0 }, size = { 1, 1, 1 }, color = "GGGGGG", anchor = "nowhere" } } } }
		local bdOk, bdErrs = HeroLayers.validate(bad)
		check(not bdOk and #bdErrs > 0, "contract: validate rejects a broken v8 hero (bad colour / unknown anchor)")
	end)
	if not ok then check(false, "contract block errored: " .. tostring(err)) end
end

--============================================================ 2) resolution: skins, evolution, overrides
local cache = {}
do
	local ok, err = pcall(function()
		for _, pair in ipairs({ { "BASTION", BastionLayers }, { "LUMI", LumiLayers } }) do
			for _, skin in ipairs(pair[2].SKINS) do
				for _, stage in ipairs({ 1, 5, 9, "ult" }) do
					cache[pair[1] .. "|" .. skin .. "|" .. tostring(stage)] = pair[2].resolve({ skin = skin, stage = stage })
				end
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

		-- ---- BASTION
		local b1, b5, b9, bu = cache["BASTION|classic|1"], cache["BASTION|classic|5"], cache["BASTION|classic|9"], cache["BASTION|classic|ult"]
		local m1, m5, m9, mu = cache["BASTION|magma_king|1"], cache["BASTION|magma_king|5"], cache["BASTION|magma_king|9"], cache["BASTION|magma_king|ult"]
		check(ids(b1, "shoes") == "classic_basalt_boots" and ids(b1, "cape") == "classic_bronze_rim_collar" and ids(b1, "weapon") == "" and ids(b1, "headgear") == "" and ids(b1, "aura") == "",
			"BASTION Lv.1 classic: basalt starter boots + subtle bronze rim collar only (no weapon / headgear / aura)")
		check(ids(b5, "shoes") == "classic_basalt_boots,classic_ember_treads" and ids(b5, "cape") == "classic_bronze_rim_collar,classic_bronze_pauldrons" and ids(b5, "weapon") == "classic_rune_gauntlets",
			"BASTION Lv.5 classic: adds ember tread soles, carved gold-trimmed bronze pauldrons and glowing amber rune gauntlets")
		check(ids(b9, "headgear") == "classic_volcano_cap" and ids(b9, "aura") == "classic_ember_wisp",
			"BASTION Lv.9 classic: adds the glowing mini volcano crater cap on the back shell and the cute floating ember lava wisp")
		check(ids(bu, "aura") == "classic_magma_shield_halo" and ids(bu, "headgear") == "classic_volcano_cap,classic_eruption_crown"
			and ids(bu, "cape") == "classic_bronze_rim_collar,classic_bronze_pauldrons,classic_molten_pauldrons"
			and ids(bu, "weapon") == "classic_rune_gauntlets,classic_magma_fists" and ids(bu, "shoes") == "classic_basalt_boots,classic_ember_treads,classic_molten_greaves",
			"BASTION ULT classic: magma eruption shield halo replaces the wisp + eruption crown, molten shoulder plates, greaves and magma fist cores")
		-- ---- LUMI
		local l1, l5, l9, lu = cache["LUMI|classic|1"], cache["LUMI|classic|5"], cache["LUMI|classic|9"], cache["LUMI|classic|ult"]
		local a1, a5, a9, au = cache["LUMI|aurora|1"], cache["LUMI|aurora|5"], cache["LUMI|aurora|9"], cache["LUMI|aurora|ult"]
		check(ids(l1, "shoes") == "classic_ivory_ankle_rings" and ids(l1, "cape") == "classic_sky_ribbon_stole" and ids(l1, "weapon") == "" and ids(l1, "headgear") == "" and ids(l1, "aura") == "",
			"LUMI Lv.1 classic: dainty ivory-and-gold ankle rings + subtle sky-blue ribbon stole only")
		check(ids(l5, "weapon") == "classic_crystal_winged_staff,classic_wing_tip_sparkles" and ids(l5, "cape") == "classic_sky_ribbon_stole,classic_stole_streamers" and ids(l5, "shoes") == "classic_ivory_ankle_rings,classic_anklet_trails",
			"LUMI Lv.5 classic: crystal-tipped winged staff wand + shimmering outer wing tips + stole streamers + anklet trails")
		check(ids(l9, "headgear") == "classic_sun_crescent_crown" and ids(l9, "aura") == "classic_feather_sprites",
			"LUMI Lv.9 classic: golden crescent-sun crown crest + hovering mini feather sprites")
		check(ids(lu, "headgear") == "classic_sun_moon_crown" and ids(lu, "aura") == "classic_mandala_halo"
			and ids(lu, "cape") == "classic_sky_ribbon_stole,classic_stole_streamers,classic_aurora_wing_trail"
			and ids(lu, "weapon") == "classic_crystal_winged_staff,classic_wing_tip_sparkles,classic_scepter_radiance"
			and ids(lu, "shoes") == "classic_ivory_ankle_rings,classic_anklet_trails,classic_radiant_anklets",
			"LUMI ULT classic: mandala halo replaces the sprites + sun-moon crown + aurora wing trail + staff radiance + radiant anklets")

		-- ---- strict progression counts
		local bcounts = { #b1.parts, #b5.parts, #b9.parts, #bu.parts }
		local mcounts = { #m1.parts, #m5.parts, #m9.parts, #mu.parts }
		local lcounts = { #l1.parts, #l5.parts, #l9.parts, #lu.parts }
		local acounts = { #a1.parts, #a5.parts, #a9.parts, #au.parts }
		check(bcounts[1] == 41 and bcounts[2] == 103 and bcounts[3] == 152 and bcounts[4] == 259 and #m1.parts == #m5.parts - 62 and #m5.parts == #m9.parts - 49 and #m9.parts == #mu.parts - 107,
			("BASTION parts grow Lv.1 %d -> Lv.5 %d -> Lv.9 %d -> ULT %d (magma_king %d/%d/%d/%d)"):format(bcounts[1], bcounts[2], bcounts[3], bcounts[4], #m1.parts, #m5.parts, #m9.parts, #mu.parts))
		check(lcounts[1] == 52 and lcounts[2] == 96 and lcounts[3] == 136 and lcounts[4] == 242 and #a1.parts == #a5.parts - 44 and #a5.parts == #a9.parts - 40 and #a9.parts == #au.parts - 106,
			("LUMI parts grow Lv.1 %d -> Lv.5 %d -> Lv.9 %d -> ULT %d (aurora %d/%d/%d/%d)"):format(lcounts[1], lcounts[2], lcounts[3], lcounts[4], #a1.parts, #a5.parts, #a9.parts, #au.parts))
		check(bcounts[1] < bcounts[2] and bcounts[2] < bcounts[3] and bcounts[3] < bcounts[4] and mcounts[1] < mcounts[2] and mcounts[2] < mcounts[3] and mcounts[3] < mcounts[4]
			and lcounts[1] < lcounts[2] and lcounts[2] < lcounts[3] and lcounts[3] < lcounts[4] and acounts[1] < acounts[2] and acounts[2] < acounts[3] and acounts[3] < acounts[4],
			"evolution progression strictly grows layer parts for both skins of BASTION and LUMI")

		-- ---- all five overlay slots populated at ULT for all heroes/skins
		local allSlots = true
		for _, res in ipairs({ bu, mu, lu, au }) do
			for _, slot in ipairs({ "headgear", "cape", "shoes", "weapon", "aura" }) do
				if partCount(res, slot) <= 0 then allSlots = false end
			end
		end
		check(allSlots, "resolve ULT: all five overlay slots (headgear, cape, shoes, weapon, aura) carry geometry for BASTION and LUMI, both skins")

		-- ---- skin switching changes names and colours (magma_king molten orange / aurora lavender-pink)
		local function colorOf(res, partId)
			for _, p in ipairs(res.parts) do if p.partId == partId then return p.color end end
		end
		check(ids(m1, "shoes") == "magma_obsidian_boots" and ids(m9, "headgear") == "magma_volcano_cap" and ids(mu, "aura") == "magma_magma_shield_halo" and ids(a9, "headgear") == "aurora_sun_crescent_crown" and ids(au, "aura") == "aurora_mandala_halo",
			"skins: magma_king and aurora swap every layer entry to their own ids (obsidian boots, molten volcano cap, aurora crown/mandala)")
		check(colorOf(b1, "gem_L") == "FFB23D" and colorOf(m1, "gem_L") == "FF6A1F" and colorOf(bu, "shieldGem30") == "FFB23D" and colorOf(mu, "shieldGem30") == "FF6A1F"
			and colorOf(l1, "ringGoldL_1") == "F0C14B" and colorOf(a1, "ringGoldL_1") == "FFD98A" and colorOf(l9, "sunCore") == "E6FBFF" and colorOf(a9, "sunCore") == "FFE6FB",
			"skins: classic uses bronze/amber + ivory/gold while magma_king turns molten orange and aurora turns lavender-pink")
		-- contrast rings share the same deep sapphire/indigo on both LUMI skins (ground readability)
		local function hasColor(res, pfx, hex)
			for _, p in ipairs(res.parts) do if p.partId:sub(1, #pfx) == pfx and p.color == hex then return true end end
			return false
		end
		check(hasColor(lu, "contrastRingA", "1B2BA8") and hasColor(lu, "wheelRim", "1B2BA8") and hasColor(au, "contrastRingA", "1B2BA8") and hasColor(au, "wheelRim", "1B2BA8"),
			"LUMI ULT aura: deep-sapphire contrast ring + mandala rim on both skins (high contrast on the bright cream court)")

		-- ---- body overrides (MeshPart tint)
		local g = "Blender_BASTION"
		check(b1.bodyOverrides[g] == nil and m1.bodyOverrides[g] and near(m1.bodyOverrides[g].tint[1], 0.80, 1e-6) and near(m1.bodyOverrides[g].tint[3], 0.78, 1e-6),
			"overrides BASTION: classic Lv.1 leaves the MeshPart untouched; magma_king applies its obsidian tint")
		check(bu.bodyOverrides[g] and bu.bodyOverrides[g].tint[1] == 1.0 and bu.bodyOverrides[g].tint[2] < 0.85 and bu.bodyOverrides[g].tint[3] < 0.6 and mu.bodyOverrides[g] and mu.bodyOverrides[g].tint[2] < 0.7,
			"overrides BASTION ULT: body ember glow tint on the MeshPart (classic warm 1.0/0.80/0.56, magma_king hotter 1.0/0.64/0.42)")
		local lg = "Blender_LUMI"
		check(l1.bodyOverrides[lg] == nil and a1.bodyOverrides[lg] and near(a1.bodyOverrides[lg].tint[3], 1.0, 1e-6) and a1.bodyOverrides[lg].tint[1] < 0.9
			and lu.bodyOverrides[lg] and lu.bodyOverrides[lg].tint[1] == 1.0 and lu.bodyOverrides[lg].tint[3] < 0.9,
			"overrides LUMI: aurora lavender tint; ULT radiant warm-gold tint (classic 1.0/0.95/0.82, aurora 1.0/0.86/1.0)")

		-- ---- every resolved part valid across the 16 outfits
		local allValid, boundsOk = true, true
		for _, res in pairs(cache) do
			local seen = {}
			for _, p in ipairs(res.parts) do
				if seen[p.id] or not (finite(p.pos[1]) and finite(p.pos[2]) and finite(p.pos[3]) and finite(p.size[1]) and finite(p.size[2]) and finite(p.size[3]) and finite(p.rot[1]) and finite(p.rot[2]) and finite(p.rot[3])) then allValid = false end
				if p.size[1] <= 0 or p.size[2] <= 0 or p.size[3] <= 0 then allValid = false end
				if not hex6(p.color) then allValid = false end
				if p.color == "FFFFFF" then allValid = false end -- white-only placeholder colour would mean a missing palette entry
				local mod = res.hero == "BASTION" and BastionLayers or LumiLayers
				if not mod.schema.anchors[p.anchor] then allValid = false end
				seen[p.id] = true
			end
			for _, slot in ipairs(HeroLayers.SLOTS) do
				local b = HeroLayers.slotBounds(res, slot)
				if slot ~= "body" and #res.slots[slot] > 0 then
					if not b or not (finite(b.min[1]) and finite(b.max[1]) and finite(b.min[2]) and finite(b.max[2]) and finite(b.min[3]) and finite(b.max[3])) or b.size[1] <= 0 or b.size[2] <= 0 or b.size[3] <= 0 then boundsOk = false end
				end
			end
		end
		check(allValid, "resolve: every resolved part across the 16 BASTION/LUMI skin/stage outfits has finite transforms, positive size, RRGGBB colour, valid anchor and a unique id")
		check(boundsOk, "resolve: every occupied overlay slot has finite non-zero bounds")

		-- ---- layout: feet / boots grounding and silhouette landmarks (actor model space, 10-stud mesh)
		local bb1 = HeroLayers.slotBounds(b1, "shoes")
		check(bb1.min[2] >= 0 and bb1.min[2] < 0.08 and bb1.max[2] > 0.9 and bb1.max[2] < 1.8 and bb1.min[3] < -4.5,
			("layout BASTION boots: basalt boots sit on the floor (y %.2f..%.2f) and jut out under the jaw (z %.2f)"):format(bb1.min[2], bb1.max[2], bb1.min[3]))
		local bb5 = HeroLayers.slotBounds(b5, "weapon")
		check(bb5.min[1] < -4.3 and bb5.max[1] > 4.3 and bb5.min[3] < -3.6,
			("layout BASTION gauntlets: rune gauntlets wrap both rock fists (x %.2f..%.2f) with knuckle plates in front (z %.2f)"):format(bb5.min[1], bb5.max[1], bb5.min[3]))
		local vc = HeroLayers.slotBounds(b9, "headgear")
		check(vc.min[2] > 6.9 and vc.max[2] > 10.0 and vc.max[1] < 2.4,
			("layout BASTION volcano cap: sits on the back-shell peak (y %.2f..%.2f, x within +-%.2f)"):format(vc.min[2], vc.max[2], vc.max[1]))
		local wispB = HeroLayers.slotBounds(b9, "aura")
		check(wispB.size[1] > 0.8 and wispB.size[2] > 1.5 and wispB.min[3] < -1.5,
			("layout BASTION ember wisp: hovers in front-right of the volcano at orbit radius 3.5 (z %.2f..%.2f)"):format(wispB.min[3], wispB.max[3]))
		local haloB = HeroLayers.slotBounds(bu, "aura")
		check(haloB.min[1] < -4.6 and haloB.max[1] > 4.6 and haloB.min[2] > 6.0 and haloB.max[2] > 9.5,
			("layout BASTION magma shield halo: ring + shields + eruption jets encircle the shoulders (x %.2f..%.2f, y %.2f..%.2f)"):format(haloB.min[1], haloB.max[1], haloB.min[2], haloB.max[2]))
		local crownB = HeroLayers.slotBounds(bu, "headgear")
		check(crownB.max[2] > 11.5, ("layout BASTION eruption crown: rises to y %.2f above the 10-stud MeshPart"):format(crownB.max[2]))

		local lb1 = HeroLayers.slotBounds(l1, "shoes")
		check(lb1.min[2] >= 0.3 and lb1.min[2] < 0.6 and lb1.max[2] < 1.6 and lb1.min[1] < -0.9 and lb1.max[1] > 0.9 and lb1.min[1] > -1.3 and lb1.max[1] < 1.3,
			("layout LUMI ankle rings: hover at the lower body above the tail tip (y %.2f..%.2f, x %.2f..%.2f)"):format(lb1.min[2], lb1.max[2], lb1.min[1], lb1.max[1]))
		local lst = HeroLayers.slotBounds(l1, "cape")
		local stoleEndZ, stoleEndX = nil, nil
		for _, p in ipairs(l1.parts) do if p.partId == "endL" then stoleEndZ, stoleEndX = p.pos[3], p.pos[1] end end
		-- Mesh41 chest surface at x -+0.8, y 5.0 sits at actor z -1.08: the stole ends hang 0.2 studs in front of it
		check(lst.min[3] < -1.75 and lst.max[2] > 5.9 and stoleEndZ ~= nil and stoleEndZ < -1.2 and math.abs(stoleEndX) > 0.5,
			("layout LUMI stole: collar band + clasp sit under the beak and both stole ends drape over the chest (clasp z %.2f, end z %.2f, top y %.2f)"):format(lst.min[3], stoleEndZ or 0, lst.max[2]))
		local lw5 = HeroLayers.slotBounds(l5, "weapon")
		check(lw5.min[1] < -7.2 and lw5.max[1] > 7.2 and lw5.max[2] > 10.1 and lw5.min[3] < -1.2,
			("layout LUMI weapon: crystal staff at the right wing (z min %.2f) and shimmering wing tips reach both wing tips (x %.2f..%.2f, y %.2f)"):format(lw5.min[3], lw5.min[1], lw5.max[1], lw5.max[2]))
		local lhw = HeroLayers.slotBounds(lu, "headgear")
		check(lhw.min[2] > 7.2 and lhw.max[2] > 9.3,
			("layout LUMI sun-moon crown: sits on the head top above the brow band (y %.2f..%.2f)"):format(lhw.min[2], lhw.max[2]))
		local wheelZ, wheelTop, wheelX = nil, -math.huge, 0
		for _, p in ipairs(lu.parts) do
			if p.entry == "classic_mandala_halo" then
				if p.partId == "wheelRim_1" then wheelZ = p.pos[3] end
				if p.partId:sub(1, 8) == "wheelRim" then wheelTop = math.max(wheelTop, p.pos[2] + p.size[2] * 0.5); wheelX = math.max(wheelX, math.abs(p.pos[1])) end
			end
		end
		check(wheelZ ~= nil and wheelZ > 1.9 and wheelTop > 9.5 and wheelX > 3.6,
			("layout LUMI mandala halo: wheel plane behind the wings (z %.2f > mesh back 1.44), radius %.2f, top y %.2f"):format(wheelZ or 0, wheelX, wheelTop))
		local ringRows = 0
		for _, p in ipairs(lu.parts) do if p.partId:sub(1, 12) == "contrastRing" then ringRows += 1 end end
		check(ringRows == 22, ("layout LUMI contrast rings: %d orbiting deep-sapphire/indigo ring segments under the bird"):format(ringRows))
		local ltrail = nil
		for _, p in ipairs(lu.parts) do if p.entry == "classic_aurora_wing_trail" then ltrail = p break end end
		check(ltrail ~= nil and ltrail.anchor == "root" and ltrail.color ~= "FFFFFF", "layout LUMI aurora wing trail: radiant neon feathers follow both wings (entry present in ULT)")

		-- ---- fallbacks and fresh tables
		local bj = BastionLayers.resolve({ skin = "junk", stage = 6 })
		local lj = LumiLayers.resolve({ skin = "junk", stage = 6 })
		check(#bj.parts == 41 and bj.skin == "classic" and bj.stage == 1 and #lj.parts == 52 and lj.skin == "classic" and lj.stage == 1,
			"resolve: unknown skin/stage falls back to classic Lv.1 for both heroes")
		local again = BastionLayers.resolve({ skin = "classic", stage = 1 })
		check(again ~= b1 and #again.parts == #b1.parts and again.parts[1] ~= b1.parts[1], "resolve: returns fresh tables each call (no shared mutable state)")
		-- ---- charge -> stage mapping mirrors RUBIT
		for _, mod in ipairs({ BastionLayers, LumiLayers }) do
			local s = mod.stageForCharge
			check(s(0, false) == 1 and s(33, false) == 1 and s(34, false) == 5 and s(66, false) == 5 and s(67, false) == 9 and s(99, false) == 9 and s(100, true) == "ult" and s(0, true) == "ult" and s(0 / 0, false) == 1,
				"stageForCharge " .. mod.NAME .. ": 0..33 Lv.1, 34..66 Lv.5, 67..99 Lv.9, active ultimate ULT; NaN falls back to Lv.1")
		end
	end)
	if not ok then check(false, "resolve block errored: " .. tostring(err)) end
end

--============================================================ 3) runtime install / apply / swap / clear
local function makeModel(meshName)
	local model = R.Instance.new("Model")
	local part = R.Instance.new("MeshPart")
	part.Name = meshName
	part.Color = R.Color3.new(1, 1, 1)
	part.Transparency = 0
	part.Anchored = true
	part.Parent = model
	return model, part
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
		-- ---------- BASTION runtime (scale = S.roles.BASTION.scale 0.39 * 0.95)
		local scaleB = 0.39 * 0.95
		local base = R.CFrame.new(4, 0.17, -3)
		local model, meshPart = makeModel("Blender_BASTION")
		local st = BastionLayers.install(model, { meshPart }, scaleB, base, { skin = "classic", stage = 1 })
		local folder, n = layerChildren(model)
		local r1 = BastionLayers.resolve({ skin = "classic", stage = 1 })
		check(folder ~= nil and folder.ClassName == "Folder" and n == #r1.parts and n == #st.rows and n == 41,
			("runtime BASTION install: one HeroLayers folder with exactly the %d classic Lv.1 parts"):format(n))
		local flagsOk, sizeOk, colorOk, matOk, castOk = true, true, true, true, true
		for _, part in ipairs(folder:GetChildren()) do
			if not (part.Anchored == true and part.CanCollide == false and part.CanTouch == false and part.CanQuery == false) then flagsOk = false end
			if part.TopSurface ~= R.Enum.SurfaceType.Smooth or part.BottomSurface ~= R.Enum.SurfaceType.Smooth then flagsOk = false end
		end
		for i, spec in ipairs(r1.parts) do
			local part = st.rows[i].part
			for ax = 1, 3 do
				local sz = ({ part.Size.X, part.Size.Y, part.Size.Z })[ax]
				if not near(sz, spec.size[ax] * scaleB, 1e-3) then sizeOk = false end
			end
			local want = R.Color3.fromHex(spec.color)
			if not (near(part.Color.R, want.R, 2e-3) and near(part.Color.G, want.G, 2e-3) and near(part.Color.B, want.B, 2e-3)) then colorOk = false end
			if part.Material.Name ~= spec.mat then matOk = false end
			if part.CastShadow ~= (spec.cast == true) then castOk = false end
		end
		check(flagsOk, "runtime BASTION install: every layer part is Anchored, non-colliding, non-touching, non-querying, Smooth surfaces")
		check(sizeOk and colorOk and matOk and castOk, "runtime BASTION install: Size x model scale, Color, Material and CastShadow match the resolved primitives")
		-- shapes: balls + cylinders + ellipsoids present
		local ball, cyl, special = 0, 0, 0
		for _, part in ipairs(folder:GetChildren()) do
			if part.Shape == R.Enum.PartType.Ball then ball += 1 end
			if part.Shape == R.Enum.PartType.Cylinder then cyl += 1 end
			if part:FindFirstChildOfClass("SpecialMesh") then special += 1 end
		end
		check(ball > 0 and cyl > 0, ("runtime BASTION install: Ball and Cylinder primitives map to Roblox shapes (%d balls, %d cylinders)"):format(ball, cyl))

		-- same signature = no rebuild
		local first = folder:GetChildren()[1]
		BastionLayers.apply(st, "classic", 1)
		local folder2, n2, kids2 = layerChildren(model)
		check(folder2 == folder and n2 == n and kids2[1] == first, "runtime BASTION apply: unchanged skin/stage is a no-op (no rebuild, no duplicated parts)")

		-- Lv.5 swap: old folder destroyed, exact count, zero leaks (1 MeshPart + N layer parts)
		local r5 = BastionLayers.resolve({ skin = "classic", stage = 5 })
		BastionLayers.apply(st, "classic", 5)
		local folder5, n5 = layerChildren(model)
		local all = collect(model)
		check(folder5 ~= folder and n5 == #r5.parts and n5 == 103 and countParts(all) == 103 and countMeshParts(all) == 1,
			("runtime BASTION Lv.5 swap: folder rebuilt with %d parts, model holds exactly 1 MeshPart + %d layer parts (old folder destroyed, zero leaks)"):format(n5, n5))
		local hasPauldron, hasGauntlet = false, false
		for _, part in ipairs(folder5:GetChildren()) do
			if part.Name:find("classic_bronze_pauldrons", 1, true) then hasPauldron = true end
			if part.Name:find("classic_rune_gauntlets", 1, true) then hasGauntlet = true end
		end
		check(hasPauldron and hasGauntlet, "runtime BASTION Lv.5: bronze pauldrons and rune gauntlet parts are built")

		-- Lv.9 then ULT
		BastionLayers.apply(st, "classic", 9)
		local _, n9 = layerChildren(model)
		local capSeen, wispSeen = false, false
		for _, row in ipairs(st.rows) do
			if row.spec.entry == "classic_volcano_cap" then capSeen = true end
			if row.spec.entry == "classic_ember_wisp" then wispSeen = true end
		end
		local ellip9 = 0
		local folder9 = layerChildren(model)
		for _, part in ipairs(folder9:GetChildren()) do
			if part:FindFirstChildOfClass("SpecialMesh") then ellip9 += 1 end
		end
		check(n9 == 152 and capSeen and wispSeen and ellip9 > 0, ("runtime BASTION Lv.9: builds the volcano crater cap and the ember wisp (%d parts, %d ellipsoids carry a SpecialMesh)"):format(n9, ellip9))
		BastionLayers.apply(st, "classic", "ult")
		local _, nUlt = layerChildren(model)
		local haloSeen, crownSeen, wispGone = false, false, true
		for _, row in ipairs(st.rows) do
			if row.spec.entry == "classic_magma_shield_halo" then haloSeen = true end
			if row.spec.entry == "classic_eruption_crown" then crownSeen = true end
			if row.spec.entry == "classic_ember_wisp" then wispGone = false end
		end
		check(nUlt == 259 and haloSeen and crownSeen and wispGone, ("runtime BASTION ULT: Lv.9 wisp cleaned up, magma shield halo + eruption crown built (%d parts)"):format(nUlt))
		-- ULT body ember glow override tint on the MeshPart
		check(near(meshPart.Color.R, 1.0, 2e-3) and near(meshPart.Color.G, 0.80, 2e-3) and near(meshPart.Color.B, 0.56, 2e-3) and st.saved.Blender_BASTION ~= nil,
			"runtime BASTION ULT override: Blender_BASTION MeshPart receives the warm ember glow tint (1.0, 0.80, 0.56)")

		-- skin swap magma_king Lv.1: obsidian tint; back to classic restores everything
		BastionLayers.apply(st, "magma_king", 1)
		local _, nMagma = layerChildren(model)
		local rMagma = BastionLayers.resolve({ skin = "magma_king", stage = 1 })
		check(nMagma == #rMagma.parts and nMagma == 41 and near(meshPart.Color.R, 0.80, 2e-3) and near(meshPart.Color.G, 0.66, 2e-3) and near(meshPart.Color.B, 0.78, 2e-3),
			"runtime BASTION skin swap magma_king: obsidian boots/collar built and the MeshPart takes the obsidian tint (0.80, 0.66, 0.78)")
		BastionLayers.apply(st, "classic", 1)
		local _, nBack = layerChildren(model)
		check(nBack == 41 and meshPart.Color.R == 1 and meshPart.Color.G == 1 and meshPart.Color.B == 1 and next(st.saved) == nil,
			"runtime BASTION downgrade classic Lv.1: MeshPart colour restored to white and zero saved overrides left")
		-- clear: folder destroyed, mesh part restored
		BastionLayers.apply(st, "magma_king", "ult")
		BastionLayers.clear(st)
		local folderGone, nGone = layerChildren(model)
		local leftB = collect(model)
		check(folderGone == nil and nGone == 0 and meshPart.Color.R == 1 and meshPart.Color.G == 1 and meshPart.Color.B == 1 and meshPart.Transparency == 0 and countParts(leftB) == 0 and countMeshParts(leftB) == 1 and next(st.saved) == nil,
			"runtime BASTION clear: HeroLayers folder removed, MeshPart colour/transparency restored, zero layer parts left")

		-- pose: whole-model follow (no limb table), bob/spin on the wisp, feet grounded
		local model2, part2 = makeModel("Blender_BASTION")
		local base2 = R.CFrame.new(0, 0.17, 0)
		local st2 = BastionLayers.install(model2, { part2 }, scaleB, base2, { skin = "classic", stage = 1 })
		local idle = HeroAnim.pose("BASTION", 0, { moving = false })
		BastionLayers.pose(st2, base2, scaleB, 0, false, 0, idle)
		local minBottom = math.huge
		for _, row in ipairs(st2.rows) do
			local p = row.part.CFrame.Position
			minBottom = math.min(minBottom, p.Y - row.part.Size.Y * 0.5)
		end
		check(near(minBottom, 0.17, 0.02), ("runtime BASTION feet grounding: lowest boot sole rests on the hero ground y 0.17 (bottom %.4f)"):format(minBottom))
		-- squash/stretch + lift: pose the same outfit with the ULT lift pose (pose.y rose, sy changed)
		local ultPose = HeroAnim.pose("BASTION", 0.3, { moving = false, ult = true })
		-- SiegeClient lifts the actor basis by HERO_GROUND + pose.y (world studs), then poses the layers on it
		local ultBase = R.CFrame.new(0, 0.17 + ultPose.y, 0)
		BastionLayers.pose(st2, ultBase, scaleB, 0.3, false, 0, ultPose)
		local allFinite, lifted, bottomUlt = true, true, math.huge
		for _, row in ipairs(st2.rows) do
			if not cfFinite(row.part.CFrame) then allFinite = false end
			minBottom = math.min(minBottom, row.part.CFrame.Position.Y - row.part.Size.Y * 0.5)
			bottomUlt = math.min(bottomUlt, row.part.CFrame.Position.Y - row.part.Size.Y * 0.5)
			if row.part.CFrame.Position.Y < 0.17 + ultPose.y then lifted = false end
		end
		check(allFinite and lifted and near(bottomUlt, 0.17 + ultPose.y, 0.03) and ultPose.y > idle.y + 0.1,
			("runtime BASTION pose ULT: whole layer outfit lifts with HeroAnim (pose.y %.2f -> %.2f, boot sole bottom %.3f follows the ground+lift %.3f), every CFrame finite"):format(idle.y, ultPose.y, bottomUlt, 0.17 + ultPose.y))
		-- spin: wisp parts orbit the aura axis (t=0 vs t=1.4)
		local model3, part3 = makeModel("Blender_BASTION")
		local st3 = BastionLayers.install(model3, { part3 }, scaleB, base2, { skin = "classic", stage = 9 })
		local wispRow
		for _, row in ipairs(st3.rows) do if row.spec.entry == "classic_ember_wisp" and row.spec.partId == "body" then wispRow = row break end end
		BastionLayers.pose(st3, base2, scaleB, 0, false, 0, nil)
		local p0 = wispRow.part.CFrame.Position
		BastionLayers.pose(st3, base2, scaleB, 1.4, false, 0, nil)
		local p1 = wispRow.part.CFrame.Position
		local flat = math.sqrt((p1.X - p0.X) ^ 2 + (p1.Z - p0.Z) ^ 2)
		check(wispRow ~= nil and flat > 0.15 and wispRow.spec.spin ~= nil and wispRow.spec.bob ~= nil,
			("runtime BASTION wisp animation: Lv.9 ember wisp orbits the aura axis (moved %.2f studs at t=1.4) and bobs"):format(flat))
		-- ULT halo ring spin (ringLava_1 orbits, shields stay attached)
		local model4, part4 = makeModel("Blender_BASTION")
		local st4 = BastionLayers.install(model4, { part4 }, scaleB, base2, { skin = "classic", stage = "ult" })
		local ringRow
		for _, row in ipairs(st4.rows) do if row.spec.entry == "classic_magma_shield_halo" and row.spec.partId == "ringLava_1" then ringRow = row break end end
		BastionLayers.pose(st4, base2, scaleB, 0, false, 0, nil)
		local q0 = ringRow.part.CFrame.Position
		BastionLayers.pose(st4, base2, scaleB, 1.5, false, 0, nil)
		local q1 = ringRow.part.CFrame.Position
		check(ringRow ~= nil and math.sqrt((q1.X - q0.X) ^ 2 + (q1.Z - q0.Z) ^ 2) > 0.1 and ringRow.spec.spin.speed == 0.42,
			"runtime BASTION ULT halo: magma shield halo ring orbits the mesh centre axis (spin 0.42 rad/s)")
		-- clear on staged state + re-apply after clear works (no stale signature)
		BastionLayers.clear(st4)
		local _, nAfter = layerChildren(model4)
		BastionLayers.apply(st4, "classic", 9)
		local _, nAgain = layerChildren(model4)
		check(nAfter == 0 and nAgain == 152, "runtime BASTION clear then apply: folder rebuilt to the 152 Lv.9 parts after a full clear (signature reset)")

		-- ---------- LUMI runtime (scale = S.roles.LUMI.scale 0.33 * 0.95)
		local scaleL = 0.33 * 0.95
		local lmodel, lpart = makeModel("Blender_LUMI")
		local lst = LumiLayers.install(lmodel, { lpart }, scaleL, base, { skin = "classic", stage = 1 })
		local lfolder, ln = layerChildren(lmodel)
		check(lfolder ~= nil and ln == 52 and ln == #lst.rows, ("runtime LUMI install: one HeroLayers folder with exactly the %d classic Lv.1 parts"):format(ln))
		-- hover pose: SiegeClient puts the basis at HERO_GROUND + pose.y (LUMI hovers 0.62), layers ride along
		local hoverPose = HeroAnim.pose("LUMI", 0, { moving = false })
		local hoverBase = R.CFrame.new(0, 0.17 + hoverPose.y, 0)
		LumiLayers.pose(lst, hoverBase, scaleL, 0, false, 0, hoverPose)
		local lowBottom, lowX, highX = math.huge, math.huge, -math.huge
		local allFiniteL = true
		for _, row in ipairs(lst.rows) do
			if not cfFinite(row.part.CFrame) then allFiniteL = false end
			lowBottom = math.min(lowBottom, row.part.CFrame.Position.Y - row.part.Size.Y * 0.5)
			if row.spec.slot == "shoes" then
				lowX = math.min(lowX, row.part.CFrame.Position.X - row.part.Size.X * 0.5)
				highX = math.max(highX, row.part.CFrame.Position.X + row.part.Size.X * 0.5)
			end
		end
		check(allFiniteL and lowBottom >= 0.17 + hoverPose.y - 0.02,
			("runtime LUMI hover pose grounding: every layer part stays above the hovering bird's tail tip (lowest bottom %.3f >= base %.3f)"):format(lowBottom, 0.17 + hoverPose.y))
		check(lowX / scaleL < -0.9 and highX / scaleL > 0.9 and near(hoverPose.y, 0.62, 0.01), ("runtime LUMI ankle rings: both ivory rings ride at the lower body of the hovering bird (model x %.2f..%.2f, hover lift %.2f)"):format(lowX / scaleL, highX / scaleL, hoverPose.y))
		-- Lv.5 -> Lv.9 -> ULT swaps
		local rl5 = LumiLayers.resolve({ skin = "classic", stage = 5 })
		LumiLayers.apply(lst, "classic", 5)
		local lf5, ln5 = layerChildren(lmodel)
		local lall = collect(lmodel)
		check(lf5 ~= lfolder and ln5 == #rl5.parts and ln5 == 96 and countParts(lall) == 96 and countMeshParts(lall) == 1,
			("runtime LUMI Lv.5 swap: folder rebuilt with %d parts, model holds exactly 1 MeshPart + %d layer parts (zero leaks)"):format(ln5, ln5))
		LumiLayers.apply(lst, "classic", 9)
		local _, ln9 = layerChildren(lmodel)
		local crown9, sprite9 = false, false
		for _, row in ipairs(lst.rows) do
			if row.spec.entry == "classic_sun_crescent_crown" then crown9 = true end
			if row.spec.entry == "classic_feather_sprites" then sprite9 = true end
		end
		check(ln9 == 136 and crown9 and sprite9, ("runtime LUMI Lv.9: builds the crescent-sun crown crest and the 3 feather sprites (%d parts)"):format(ln9))
		LumiLayers.apply(lst, "classic", "ult")
		local _, lnUlt = layerChildren(lmodel)
		local mandala, crownUlt, spriteGone = false, false, true
		for _, row in ipairs(lst.rows) do
			if row.spec.entry == "classic_mandala_halo" then mandala = true end
			if row.spec.entry == "classic_sun_moon_crown" then crownUlt = true end
			if row.spec.entry == "classic_feather_sprites" then spriteGone = false end
		end
		check(lnUlt == 242 and mandala and crownUlt and spriteGone, ("runtime LUMI ULT: Lv.9 sprites/crown replaced by mandala halo + sun-moon crown (%d parts)"):format(lnUlt))
		check(near(lpart.Color.R, 1.0, 2e-3) and near(lpart.Color.G, 0.95, 2e-3) and near(lpart.Color.B, 0.82, 2e-3),
			"runtime LUMI ULT override: Blender_LUMI MeshPart receives the radiant warm tint (1.0, 0.95, 0.82)")
		-- aurora skin
		LumiLayers.apply(lst, "aurora", 1)
		local _, lnAurora = layerChildren(lmodel)
		check(lnAurora == 52 and near(lpart.Color.R, 0.86, 2e-3) and near(lpart.Color.G, 0.80, 2e-3) and near(lpart.Color.B, 1.0, 2e-3),
			"runtime LUMI skin swap aurora: aurora stole/rings built (52 parts) and the MeshPart takes the lavender tint (0.86, 0.80, 1.0)")
		-- feather sprite bob: y changes over time with the bob phase
		local m9, p9 = makeModel("Blender_LUMI")
		local lst9 = LumiLayers.install(m9, { p9 }, scaleL, base, { skin = "classic", stage = 9 })
		local sprRow
		for _, row in ipairs(lst9.rows) do if row.spec.entry == "classic_feather_sprites" and row.spec.partId == "spark1" then sprRow = row break end end
		LumiLayers.pose(lst9, base, scaleL, 0, false, 0, nil)
		local sy0 = sprRow.part.CFrame.Position.Y
		LumiLayers.pose(lst9, base, scaleL, 0.45, false, 0, nil)
		local sy1 = sprRow.part.CFrame.Position.Y
		check(sprRow ~= nil and math.abs(sy1 - sy0) > 0.01 and sprRow.spec.bob ~= nil, ("runtime LUMI feather sprites: bob with time (y moved %.3f studs at t=0.45)"):format(math.abs(sy1 - sy0)))
		-- clear + apply again
		LumiLayers.clear(lst)
		local lgFolder, lgN = layerChildren(lmodel)
		local lleft = collect(lmodel)
		check(lgFolder == nil and lgN == 0 and lpart.Color.R == 1 and lpart.Color.G == 1 and lpart.Color.B == 1 and countParts(lleft) == 0 and countMeshParts(lleft) == 1 and next(lst.saved) == nil,
			"runtime LUMI clear: HeroLayers folder removed, MeshPart colour restored, zero layer parts left")
		LumiLayers.apply(lst, "aurora", "ult")
		local _, lnBack = layerChildren(lmodel)
		check(lnBack == 242 and near(lpart.Color.R, 1.0, 2e-3) and near(lpart.Color.B, 1.0, 2e-3) and near(lpart.Color.G, 0.86, 2e-3),
			"runtime LUMI clear then apply aurora ULT: rebuilds 242 parts and re-applies the aurora radiant tint")
		-- cleanup models (destroy removes the layer folders with the actor model)
		for _, m in ipairs({ model, model2, model3, model4, lmodel, lst9.model }) do m:Destroy() end
	end)
	if not ok then check(false, "runtime block errored: " .. tostring(err)) end
end

--============================================================ 4) LUMI ULT nova contrast palette (SkillVfx)
do
	local ok, err = pcall(function()
		local e = SkillVfx.descriptor("nova", "LUMI", 0, 0, 1, 0)
		local pal = SkillVfx.KITS.LUMI.palette
		check(pal.sapphire == "1B2BA8" and pal.indigo == "2E1C8C" and pal.teal == "0B6B66",
			"nova palette: LUMI kit defines deep sapphire 1B2BA8, royal indigo 2E1C8C and crisp dark teal 0B6B66")
		local maxPrims = 0
		local sawSap, sawInd, sawTeal, sawGold, sawCyan = false, false, false, false, false
		local allFinite = true
		for step = 0, 10 do
			local prims = SkillVfx.geometry(e, e.dur * step / 10)
			maxPrims = math.max(maxPrims, #prims)
			for _, p in ipairs(prims) do
				if not (finite(p.x) and finite(p.y) and finite(p.z) and hex6(p.c)) then allFinite = false end
				if p.c == "1B2BA8" then sawSap = true end
				if p.c == "2E1C8C" then sawInd = true end
				if p.c == "0B6B66" then sawTeal = true end
				if p.c == "FFE9A8" then sawGold = true end
				if p.c == "7DE8FF" then sawCyan = true end
			end
		end
		check(maxPrims == 30 and maxPrims <= SkillVfx.POOL_CELLS and allFinite,
			("nova contrast: all 30 pooled cells used (<= %d budget), every primitive finite with valid hex across the clip"):format(SkillVfx.POOL_CELLS))
		check(sawSap and sawInd and sawTeal and sawGold and sawCyan,
			"nova contrast: deep-sapphire + royal-indigo outer feather edges, dark-teal inner mandala ring, sapphire shockwave ring, and the bright gold/cyan feathers at once")
		-- mid-clip geometry: 6 dark outer feathers + 6 bright feathers, 8 sapphire ring segs, 6 teal ring segs
		local mid = SkillVfx.geometry(e, e.dur * 0.45)
		local darkRays, brightRays, sapRing, tealRing = 0, 0, 0, 0
		for _, p in ipairs(mid) do
			if p.c == "1B2BA8" or p.c == "2E1C8C" then
				if p.s == "box" and math.abs((p.rz or 0) - 0.52) < 1e-6 then darkRays += 1 elseif p.s == "box" and p.y < 1.0 then sapRing += 1 end
			elseif p.c == "FFE9A8" or p.c == "7DE8FF" or p.c == "6FE8B0" then
				if p.s == "box" and math.abs((p.rz or 0) - 0.52) < 1e-6 then brightRays += 1 end
			elseif p.c == "0B6B66" and p.s == "box" then tealRing += 1 end
		end
		check(darkRays == 6 and brightRays == 6 and sapRing == 8 and tealRing == 6,
			("nova rays/rings: 6 deep-sapphire/indigo outer feather edges interleaved with 6 bright feathers, 8-segment sapphire ring, 6-segment dark-teal ring (got %d/%d/%d/%d)"):format(darkRays, brightRays, sapRing, tealRing))
		-- luminance contrast against the bright cream sky1 court tile (SiegeStage Tessera D8BE9A)
		local function lin(c) c = c / 255; return c <= 0.04045 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4 end
		local function lum(hex)
			local r, g, b = tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16)
			return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
		end
		local function ratio(a, b)
			local la, lb = lum(a), lum(b)
			if la < lb then la, lb = lb, la end
			return (la + 0.05) / (lb + 0.05)
		end
		local cream, pale, sap, teal = "D8BE9A", "F4FEFF", "1B2BA8", "0B6B66"
		check(ratio(sap, cream) >= 4.5 and ratio(teal, cream) >= 3.0 and ratio(pale, cream) < 1.85,
			("nova contrast: WCAG luminance ratio vs cream court — sapphire %.2f:1, dark teal %.2f:1 (old pale white %.2f:1)"):format(ratio(sap, cream), ratio(teal, cream), ratio(pale, cream)))
		-- palette stays disjoint from RUBIT crescent and BASTION lava ultimates at the same clip age
		local function setOf(role, kind)
			local d = SkillVfx.descriptor(kind, role, 0, 0, 1, 0)
			local s = {}
			for _, p in ipairs(SkillVfx.geometry(d, d.dur * 0.3)) do s[p.c] = true end
			return s
		end
		local nova, cres, lava = setOf("LUMI", "nova"), setOf("RUBIT", "crescent"), setOf("BASTION", "lava")
		local clash = false
		for h in pairs(nova) do if cres[h] or lava[h] then clash = true end end
		check(not clash, "nova palette: the new v8 LUMI colours collide with neither RUBIT crescent nor BASTION lava ultimate palettes")
		-- other kits untouched
		check(#SkillVfx.geometry(SkillVfx.descriptor("crescent", "RUBIT", 0, 0, 1, 0), 0.2) == 29 and #SkillVfx.geometry(SkillVfx.descriptor("lava", "BASTION", 0, 0, 1, 0), 0.2) == 28,
			"skillvfx regression: RUBIT crescent (29) and BASTION lava (28) ultimates untouched")
	end)
	if not ok then check(false, "nova block errored: " .. tostring(err)) end
end

--============================================================ 5) built place, SiegeClient wiring, source hygiene
do
	local ok, err = pcall(function()
		local sources = { "HeroLayers", "RubitLayers", "BastionLayers", "LumiLayers" }
		local clean, compiled = true, true
		for _, n in ipairs(sources) do
			local src = fs.readFile("src/" .. n .. ".luau")
			if src:find("rbxassetid", 1, true) ~= nil or src:find("rbxasset://", 1, true) ~= nil then clean = false end
			if n == "BastionLayers" or n == "LumiLayers" then
				if src:find("rbxassetid://", 1, true) ~= nil then clean = false end
			end
			local okc = pcall(luau.compile, src)
			if not okc then compiled = false end
		end
		check(clean, "hygiene: HeroLayers / RubitLayers / BastionLayers / LumiLayers contain zero rbxassetid / rbxasset:// strings (no fake asset ids)")
		check(compiled, "hygiene: all four layer modules compile with Luau 0.11.2")

		local place = R.deserializePlace(fs.readFile("EVO_Alpha_0.5_FlagSiege.rbxl"))
		local rs = place:GetService("ReplicatedStorage")
		local bl, ll = rs:FindFirstChild("BastionLayers"), rs:FindFirstChild("LumiLayers")
		check(bl and bl:IsA("ModuleScript") and bl.Source == fs.readFile("src/BastionLayers.luau") and ll and ll:IsA("ModuleScript") and ll.Source == fs.readFile("src/LumiLayers.luau"),
			"place: ReplicatedStorage.BastionLayers and LumiLayers ModuleScripts exist and match their source files")

		local client = place:GetService("StarterPlayer").StarterPlayerScripts.SiegeClient.Source
		check(client:find('WaitForChild("BastionLayers")', 1, true) ~= nil and client:find('WaitForChild("LumiLayers")', 1, true) ~= nil
				and client:find("BastionLayers.install", 1, true) ~= nil and client:find("LumiLayers.install", 1, true) ~= nil
				and client:find("BastionLayers.stageForCharge", 1, true) ~= nil and client:find("LumiLayers.stageForCharge", 1, true) ~= nil
				and client:find("BastionLayers.pose", 1, true) ~= nil and client:find("LumiLayers.pose", 1, true) ~= nil
				and client:find("layerModule", 1, true) ~= nil and client:find("layerStage", 1, true) ~= nil and client:find("layerPose", 1, true) ~= nil
				and client:find("layerMod", 1, true) ~= nil,
			"client: SiegeClient optionally loads BastionLayers/LumiLayers, installs them on the Blender_BASTION / Blender_LUMI MeshParts, syncs the charge stage and poses them")
		local sf = fs.readFile("src/SiegeClient.luau")
		check(sf:find("bodyPart and a.role==\"BASTION\" and BastionLayers", 1, true) ~= nil and sf:find("bodyPart and a.role==\"LUMI\" and LumiLayers", 1, true) ~= nil
				and sf:find("{bodyPart}", 1, true) ~= nil,
			"client: layered outfits attach to the baked MeshPart (bodyPart) only when BlenderCast produced it — fallback basic models keep the v6 path")
		check(sf:find("if a.ult==true then return RubitLayers==nil end", 1, true) ~= nil and sf:find("r.layers.saved", 1, true) ~= nil,
			"client: v7 RUBIT ULT/dark/decoy rules and hit-flash tint protection still intact")
		-- build script ships and asserts v8
		local build = fs.readFile("build.luau")
		check(build:find('"BastionLayers"', 1, true) ~= nil and build:find('"LumiLayers"', 1, true) ~= nil
				and build:find("hl.validate(bl.schema)", 1, true) ~= nil and build:find("hl.validate(ll.schema)", 1, true) ~= nil
				and build:find("v8 evolution growth", 1, true) ~= nil and build:find("v8 LUMI nova contrast palette", 1, true) ~= nil,
			"build: build.luau ships both v8 modules and asserts the HeroLayers contract, evolution growth and the LUMI nova contrast palette")
		-- docs shipped
		local docsOk, docs = pcall(fs.readFile, "../docs/MODULAR_HERO_LAYERS.md")
		check(docsOk and type(docs) == "string" and docs:find("BastionLayers", 1, true) ~= nil and docs:find("LumiLayers", 1, true) ~= nil
				and docs:find("magma_king", 1, true) ~= nil and docs:find("aurora", 1, true) ~= nil and docs:find("1B2BA8", 1, true) ~= nil,
			"docs: evo/docs/MODULAR_HERO_LAYERS.md documents the v8 BASTION/LUMI implementations, skins and nova contrast palette")
	end)
	if not ok then check(false, "place/wiring block errored: " .. tostring(err)) end
end

local passed, failed = 0, 0
for _, r in ipairs(results) do
	if r.ok then passed += 1; print("PASS " .. r.name)
	else failed += 1; print("FAIL " .. r.name) end
end
print(("PASS %d / %d v8 BASTION/LUMI layer checks"):format(passed, passed + failed))
assert(failed == 0, failed .. " v8 layer checks failed")
