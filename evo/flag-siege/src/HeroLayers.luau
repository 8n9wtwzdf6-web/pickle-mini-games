-- EVO v7 HeroLayers — modular layered hero blueprint shared by every EVO hero (contract/schema).
--
-- Pure Luau data + validators only (no Roblox datatypes, no Instance access), so the Lune test
-- suite, the software 3D showcase dump and the Roblox client evaluate the exact same contract.
--
-- A hero joins the blueprint by describing itself in one table:
--   name, title, rig            hero id + the base rig it stands on ("Blender" / "Procedural")
--   skins = { "classic", "moonlight" }, defaultSkin
--   anchors[anchorId]           = { joint = { x, y, z } (hero-local studs at model scale 1),
--                                   limb  = bone channel driven by HeroAnim ("root" | "earL" | ...),
--                                   sign  = -1 left / +1 right (optional) }
--   body[groupName]             = base rig group metadata { bounds = { min = {...}, max = {...} }, pivot = {...} }
--   layers[slot]                = ordered list of layer entries:
--                                 { id, slot, skin = nil (all skins) | "classic" | "moonlight",
--                                   minStage = 1 | 5 | 9 | "ult", maxStage = optional upper bound,
--                                   parts = { { id, shape, pos, size, rot,
--                                   color, mat, tr, cast, anchor, spin, bob }, ... } }
--   bodyOverrides               = optional list { id, skin?, stage?, groups = { Group = { hide=true,
--                                 tint={r,g,b}, transparency=n } } } applied to the base rig groups.
--
-- Slot order is fixed for every hero (body -> shoes -> cape -> weapon -> headgear -> aura); each
-- slot attaches to named anchors so every layered part follows HeroAnim limb bends exactly like
-- RubitVisual.pose moves the nine Blender groups.
local HeroLayers = {}

HeroLayers.VERSION = "7.0"

-- The six fixed layer slots every EVO hero implements.
HeroLayers.SLOTS = { "body", "shoes", "cape", "weapon", "headgear", "aura" }

-- Render / build order (body first, aura last) and human-readable contract metadata.
HeroLayers.SLOT_INFO = {
	body = { ko = "몸체", en = "Body rig", drawOrder = 1, required = true, anchors = { "root" }, desc = "영웅의 기본 Blender 메시 리그(파츠 그룹 전체)" },
	shoes = { ko = "신발", en = "Shoes / boots", drawOrder = 2, anchors = { "footL", "footR" }, desc = "발 피벗에 붙어 HeroAnim 보행 굽힘을 따라가는 부츠·발목 장식" },
	cape = { ko = "망토", en = "Cape / scarf", drawOrder = 3, anchors = { "capeL", "capeR", "root" }, desc = "목·어깨에 붙는 망토/스카프(스킨별 교체)" },
	weapon = { ko = "무기", en = "Weapon / gloves", drawOrder = 4, anchors = { "handL", "handR" }, desc = "손 피벗에 붙는 장갑·발톱·무기" },
	headgear = { ko = "머리장식", en = "Headgear", drawOrder = 5, anchors = { "head", "earL", "earR", "root" }, desc = "머리띠·관·후광 등 머리 위 레이어" },
	aura = { ko = "오라", en = "Aura / shadow stand", drawOrder = 6, anchors = { "aura", "root" }, desc = "그림자 토끼 스탠드·진화 오라 등 몸 뒤 레이어" },
}

-- Anchor ids the contract requires from every hero. Joints mirror the Blender pivots.
HeroLayers.ANCHORS = { "root", "head", "earL", "earR", "handL", "handR", "footL", "footR", "capeL", "capeR", "aura" }

-- Bone channels an anchor's limb may follow (HeroAnim pose.limb keys; "root" = no limb bend).
HeroLayers.LIMBS = { root = true, earL = true, earR = true, armL = true, armR = true, footL = true, footR = true, scarfL = true, scarfR = true }

-- Evolution stages shown on the character-select row (Lv.1 -> Lv.5 -> Lv.9 -> ULT).
HeroLayers.STAGES = { 1, 5, 9, "ult" }
HeroLayers.STAGE_RANK = { [1] = 1, [5] = 2, [9] = 3, ult = 4 }
HeroLayers.STAGE_NAMES = { [1] = "Lv.1 기본", [5] = "Lv.5 진화", [9] = "Lv.9 각성 전조", ult = "ULT 각성" }

HeroLayers.SHAPES = { Block = true, Ball = true, Cylinder = true }
HeroLayers.MATERIALS = { SmoothPlastic = true, Neon = true, Glass = true }

local function finite(x)
	return type(x) == "number" and x == x and math.abs(x) < 1e6
end

local function vec3(v)
	return type(v) == "table" and finite(v[1]) and finite(v[2]) and finite(v[3])
end

local function hex6(h)
	return type(h) == "string" and #h == 6 and h:match("^%x%x%x%x%x%x$") ~= nil
end

function HeroLayers.stageRank(stage)
	local s = HeroLayers.normalizeStage(stage)
	return HeroLayers.STAGE_RANK[s]
end

-- Accepts 1 / 5 / 9 / "ult" (also "1" / "5" / "9" / "ULT"); unknown input falls back to stage 1.
function HeroLayers.normalizeStage(stage)
	if stage == "ult" or stage == "ULT" or stage == "Ult" then
		return "ult"
	end
	local n = tonumber(stage)
	if n == 5 then
		return 5
	elseif n == 9 then
		return 9
	end
	return 1
end

function HeroLayers.normalizeSkin(hero, skin)
	local skins = hero and hero.skins or { "classic" }
	if type(skin) == "string" then
		for _, s in ipairs(skins) do
			if s == skin then
				return s
			end
		end
	end
	return hero and hero.defaultSkin or skins[1]
end

-- Validates one hero definition against the contract. Returns ok, list of error strings.
function HeroLayers.validate(hero)
	local errs = {}
	local function err(msg)
		errs[#errs + 1] = msg
	end
	if type(hero) ~= "table" then
		return false, { "hero definition must be a table" }
	end
	if type(hero.name) ~= "string" or hero.name == "" then
		err("hero.name missing")
	end
	if type(hero.rig) ~= "string" then
		err("hero.rig missing")
	end
	-- skins
	if type(hero.skins) ~= "table" or #hero.skins == 0 then
		err("hero.skins empty")
	else
		local seen = {}
		for _, s in ipairs(hero.skins) do
			if type(s) ~= "string" or seen[s] then
				err("bad or duplicate skin " .. tostring(s))
			end
			seen[s] = true
		end
		if not seen[HeroLayers.normalizeSkin(hero, hero.defaultSkin)] then
			err("defaultSkin not in skins")
		end
	end
	-- anchors
	if type(hero.anchors) ~= "table" then
		err("hero.anchors missing")
	else
		for _, a in ipairs(HeroLayers.ANCHORS) do
			local def = hero.anchors[a]
			if type(def) ~= "table" then
				err("anchor missing: " .. a)
			else
				if not vec3(def.joint) then
					err("anchor joint not finite: " .. a)
				end
				if type(def.limb) ~= "string" or not HeroLayers.LIMBS[def.limb] then
					err("anchor limb invalid: " .. a)
				end
				if def.sign ~= nil and def.sign ~= -1 and def.sign ~= 1 then
					err("anchor sign invalid: " .. a)
				end
			end
		end
		for a in pairs(hero.anchors) do
			if not table.find(HeroLayers.ANCHORS, a) then
				err("unknown anchor: " .. tostring(a))
			end
		end
	end
	-- base rig groups
	local bodyGroups = {}
	if type(hero.body) ~= "table" or type(hero.body.groups) ~= "table" or #hero.body.groups == 0 then
		err("hero.body.groups empty")
	else
		for _, g in ipairs(hero.body.groups) do
			if type(g) ~= "string" or g == "" or bodyGroups[g] then
				err("bad or duplicate body group " .. tostring(g))
			end
			bodyGroups[g] = true
			local b = hero.body.bounds and hero.body.bounds[g]
			if b then
				if not vec3(b.min) or not vec3(b.max) then
					err("body bounds not finite: " .. g)
				elseif b.max[1] <= b.min[1] or b.max[2] <= b.min[2] or b.max[3] <= b.min[3] then
					err("body bounds degenerate: " .. g)
				end
			end
		end
		if not hero.body.height or not finite(hero.body.height) or hero.body.height <= 0 then
			err("hero.body.height invalid")
		end
	end
	-- layers
	if type(hero.layers) ~= "table" then
		err("hero.layers missing")
	else
		local ids = {}
		for _, slot in ipairs(HeroLayers.SLOTS) do
			if slot == "body" then
				if hero.layers.body and #hero.layers.body > 0 then
					err("body slot is the base rig; declare overlays in the other five slots")
				end
			else
				local list = hero.layers[slot]
				if list == nil then
					err("layers missing slot: " .. slot)
				elseif type(list) ~= "table" then
					err("layers slot not a table: " .. slot)
				else
					for _, e in ipairs(list) do
						local tag = slot .. ":" .. tostring(e.id)
						if type(e.id) ~= "string" or e.id == "" then
							err("entry id missing in " .. slot)
						elseif ids[e.id] then
							err("duplicate entry id " .. e.id)
						else
							ids[e.id] = true
						end
						if e.slot ~= slot then
							err("entry slot mismatch " .. tag)
						end
						if e.skin ~= nil and not table.find(hero.skins or {}, e.skin) then
							err("entry skin invalid " .. tag)
						end
						if e.minStage ~= nil and HeroLayers.STAGE_RANK[HeroLayers.normalizeStage(e.minStage)] == nil then
							err("entry minStage invalid " .. tag)
						end
						if e.minStage ~= nil and HeroLayers.normalizeStage(e.minStage) ~= e.minStage then
							err("entry minStage must be canonical 1/5/9/ult " .. tag)
						end
						if e.maxStage ~= nil and HeroLayers.normalizeStage(e.maxStage) ~= e.maxStage then
							err("entry maxStage must be canonical 1/5/9/ult " .. tag)
						end
						if type(e.parts) ~= "table" or #e.parts == 0 then
							err("entry has no parts " .. tag)
						else
							local pids = {}
							for _, p in ipairs(e.parts) do
								local ptag = tag .. "/" .. tostring(p.id)
								if type(p.id) ~= "string" or p.id == "" then
									err("part id missing " .. tag)
								elseif pids[p.id] then
									err("duplicate part id " .. ptag)
								else
									pids[p.id] = true
								end
								if not HeroLayers.SHAPES[p.shape] then
									err("part shape invalid " .. ptag)
								end
								if not vec3(p.pos) or not vec3(p.size) or not vec3(p.rot or { 0, 0, 0 }) then
									err("part transform not finite " .. ptag)
								elseif p.size[1] <= 0 or p.size[2] <= 0 or p.size[3] <= 0 then
									err("part size must be positive " .. ptag)
								elseif p.size[1] > 80 or p.size[2] > 80 or p.size[3] > 80 then
									err("part size out of hero scale " .. ptag)
								end
								if not hex6(p.color) then
									err("part colour not RRGGBB " .. ptag)
								end
								if p.mat ~= nil and not HeroLayers.MATERIALS[p.mat] then
									err("part material invalid " .. ptag)
								end
								if not finite(p.tr or 0) or (p.tr or 0) < 0 or (p.tr or 0) > 1 then
									err("part transparency out of range " .. ptag)
								end
								if type(p.anchor) ~= "string" or not hero.anchors or not hero.anchors[p.anchor] then
									err("part anchor invalid " .. ptag)
								end
								if p.spin ~= nil and (not finite(p.spin.speed) or (p.spin.axis ~= nil and p.spin.axis ~= "y")) then
									err("part spin invalid " .. ptag)
								end
								if p.bob ~= nil and (not finite(p.bob.amp) or not finite(p.bob.speed or p.bob.hz or 0)) then
									err("part bob invalid " .. ptag)
								end
							end
						end
					end
				end
			end
		end
	end
	-- body overrides
	if hero.bodyOverrides ~= nil then
		if type(hero.bodyOverrides) ~= "table" then
			err("bodyOverrides must be a list")
		else
			for _, o in ipairs(hero.bodyOverrides) do
				local tag = "override:" .. tostring(o.id)
				if o.skin ~= nil and not table.find(hero.skins or {}, o.skin) then
					err("override skin invalid " .. tag)
				end
				if o.stage ~= nil and HeroLayers.STAGE_RANK[HeroLayers.normalizeStage(o.stage)] == nil then
					err("override stage invalid " .. tag)
				end
				if type(o.groups) ~= "table" then
					err("override groups missing " .. tag)
				else
					for g, ov in pairs(o.groups) do
						if not bodyGroups[g] then
							err("override group unknown: " .. tostring(g) .. " in " .. tag)
						end
						if type(ov) ~= "table" then
							err("override value not a table " .. tag)
						else
							if ov.tint ~= nil and not vec3(ov.tint) then
								err("override tint not finite " .. tag)
							end
							if ov.transparency ~= nil and (not finite(ov.transparency) or ov.transparency < 0 or ov.transparency > 1) then
								err("override transparency invalid " .. tag)
							end
							if ov.hide == nil and ov.tint == nil and ov.transparency == nil then
								err("override value empty " .. tag)
							end
						end
					end
				end
			end
		end
	end
	return #errs == 0, errs
end

-- True when a layer entry is shown for this skin and stage rank.
function HeroLayers.entryActive(entry, skin, rank)
	if entry.skin ~= nil and entry.skin ~= skin then
		return false
	end
	local need = HeroLayers.STAGE_RANK[HeroLayers.normalizeStage(entry.minStage or 1)]
	if need == nil or need > rank then
		return false
	end
	if entry.maxStage ~= nil then
		local cap = HeroLayers.STAGE_RANK[HeroLayers.normalizeStage(entry.maxStage)]
		if cap ~= nil and rank > cap then
			return false
		end
	end
	return true
end

-- Resolves what a hero wears for { skin, stage }: active entries per slot, the flat primitive
-- list in draw order, and the merged body-rig overrides.
function HeroLayers.resolve(hero, options)
	options = type(options) == "table" and options or {}
	local skin = HeroLayers.normalizeSkin(hero, options.skin)
	local stage = HeroLayers.normalizeStage(options.stage)
	local rank = HeroLayers.STAGE_RANK[stage]
	local bySlot, entries, parts = {}, {}, {}
	for _, slot in ipairs(HeroLayers.SLOTS) do
		bySlot[slot] = {}
	end
	for _, slot in ipairs(HeroLayers.SLOTS) do
		for _, e in ipairs(hero.layers[slot] or {}) do
			if HeroLayers.entryActive(e, skin, rank) then
				local inst = { entry = e, id = e.id, slot = slot, minStage = HeroLayers.normalizeStage(e.minStage or 1), maxStage = e.maxStage and HeroLayers.normalizeStage(e.maxStage) or nil, skin = e.skin, partCount = #e.parts }
				bySlot[slot][#bySlot[slot] + 1] = inst
				entries[#entries + 1] = inst
				for _, p in ipairs(e.parts) do
					local mat = p.mat or "SmoothPlastic"
					local cast = p.cast
					if cast == nil then
						cast = mat == "SmoothPlastic"
					end
					parts[#parts + 1] = {
						id = slot .. "." .. e.id .. "." .. p.id,
						partId = p.id, entry = e.id, slot = slot,
						shape = p.shape, pos = p.pos, size = p.size, rot = p.rot or { 0, 0, 0 },
						color = p.color, mat = mat, tr = p.tr or 0, cast = cast,
						anchor = p.anchor or "root", spin = p.spin, bob = p.bob,
					}
				end
			end
		end
	end
	-- body overrides merge in declaration order (field-wise per group)
	local overrides = {}
	for _, o in ipairs(hero.bodyOverrides or {}) do
		local skinOk = o.skin == nil or o.skin == skin
		local stageOk = o.stage == nil or HeroLayers.normalizeStage(o.stage) == stage
		if skinOk and stageOk then
			for g, ov in pairs(o.groups) do
				local cur = overrides[g] or {}
				for k, v in pairs(ov) do
					cur[k] = v
				end
				overrides[g] = cur
			end
		end
	end
	return {
		hero = hero.name, skin = skin, stage = stage, rank = rank,
		slots = bySlot, entries = entries, parts = parts, bodyOverrides = overrides,
		stageName = HeroLayers.STAGE_NAMES[stage],
	}
end

-- Axis-aligned bounds of a primitive list (pos +/- size/2, rotations ignored).
function HeroLayers.boundsOfParts(parts)
	local lo = { math.huge, math.huge, math.huge }
	local hi = { -math.huge, -math.huge, -math.huge }
	for _, p in ipairs(parts) do
		for i = 1, 3 do
			local h = p.size[i] * 0.5
			lo[i] = math.min(lo[i], p.pos[i] - h)
			hi[i] = math.max(hi[i], p.pos[i] + h)
		end
	end
	if #parts == 0 then
		return nil
	end
	return { min = lo, max = hi, center = { (lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2, (lo[3] + hi[3]) / 2 }, size = { hi[1] - lo[1], hi[2] - lo[2], hi[3] - lo[3] } }
end

-- Bounds of one slot inside a resolved outfit.
function HeroLayers.slotBounds(resolved, slot)
	local pick = {}
	for _, p in ipairs(resolved.parts) do
		if p.slot == slot then
			pick[#pick + 1] = p
		end
	end
	return HeroLayers.boundsOfParts(pick)
end

-- Compact per-slot summary used by docs and tests: which entry ids are active for each skin/stage.
function HeroLayers.describe(hero)
	local out = { hero = hero.name, version = HeroLayers.VERSION, slots = {}, skins = hero.skins, stages = HeroLayers.STAGES }
	for _, slot in ipairs(HeroLayers.SLOTS) do
		out.slots[slot] = {}
		for _, e in ipairs(hero.layers[slot] or {}) do
			out.slots[slot][#out.slots[slot] + 1] = { id = e.id, skin = e.skin or "all", minStage = e.minStage or 1, maxStage = e.maxStage, parts = #e.parts }
		end
	end
	return out
end

return HeroLayers
