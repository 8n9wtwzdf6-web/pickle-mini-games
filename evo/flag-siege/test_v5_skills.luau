-- EVO v5 checks (run: lune run test_v5_skills).
-- Covers the v5 competitive upgrade: HeroAnim kinetic poses (all 3 roles), SkillVfx per-hero skill
-- descriptors / geometry / ground telegraphs / turret auras + pooled Roblox part updates, Minimap
-- projection + snapshot marks + mocked GUI, the canyon-corner / bush / turret Crystal polish in the
-- built place, mocked SiegeClient wiring of the three new modules, and a deterministic pure-bot 3v3
-- match exercising the new snapshot event stream (skill / ult / dash / hero src). Lune 0.11.2.
local R = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Siege = require("./src/Siege")
local HeroAnim = require("./src/HeroAnim")
local Minimap = require("./src/Minimap")
local SkillFactory = require("./src/SkillVfx")
local SkillVfx = SkillFactory(R)
local BattleFactory = require("./src/BattlefieldMap")
local Field = BattleFactory(R)
local LP = require("./src/LightingPhase")

local place = R.deserializePlace(fs.readFile("EVO_Alpha_0.5_FlagSiege.rbxl"))
local ws = place:GetService("Workspace")
local rs = place:GetService("ReplicatedStorage")
local clientSource = place:GetService("StarterPlayer").StarterPlayerScripts.SiegeClient.Source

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
local function validHex(h)
	return type(h) == "string" and #h == 6 and h:match("^%x%x%x%x%x%x$") ~= nil
end
local function signal()
	local q = {}
	function q:Connect(f) table.insert(q, f) end
	function q:fire(...) for _, f in ipairs(q) do f(...) end end
	return q
end
local function mockInstances()
	local all = {}
	local function create(class)
		local q = { Name = class, ClassName = class, InputBegan = signal(), InputEnded = signal(), Activated = signal(),
			AbsolutePosition = R.Vector2.new(8, 410), AbsoluteSize = R.Vector2.new(120, 120) }
		function q:Destroy() self.dead = true; self.Parent = nil end
		function q:GetChildren()
			local out = {}
			for _, v in ipairs(all) do if not v.dead and v.Parent == self then out[#out + 1] = v end end
			return out
		end
		function q:IsA(k) return self.ClassName == k or (k == "BasePart" and (self.ClassName == "Part" or self.ClassName == "MeshPart")) end
		function q:FindFirstChildOfClass(k) for _, v in ipairs(self:GetChildren()) do if v:IsA(k) then return v end end end
		function q:PivotTo(c) self.cf = c end
		function q:ScaleTo(s) self.scale = s end
		function q:GetAttribute() return nil end
		table.insert(all, q)
		return q
	end
	return create, all
end

--============================================================ 1) HeroAnim kinetic poses
do
	local ok, err = pcall(function()
		local bad, swept = 0, 0
		local states = {
			{},
			{ moving = true, speed = 1 },
			{ moving = true, speed = 1, turn = 1.4 },
			{ swing = 0.18 }, { swing = 0.10 }, { swing = 0.03 },
			{ dashAge = 0.02 }, { hitAge = 0.02, hitSide = -1 }, { deadAge = 0.30 }, { riseAge = 0.08 },
			{ castAge = 0.10 }, { ult = true }, { moving = true, speed = 0.4, swing = 0.09, ult = true, turn = -1.2 },
			{ moving = "junk", swing = 0 / 0, turn = math.huge, dashAge = -5, hitAge = "x", deadAge = 0 / 0, riseAge = math.huge },
		}
		for _, role in ipairs(HeroAnim.ROLES) do
			for _, st in ipairs(states) do
				for ti = 0, 12 do
					local pose = HeroAnim.pose(role, ti * 0.137, st)
					swept += 1
					for _, k in ipairs(HeroAnim.POSE_KEYS) do
						if not finite(pose[k]) then bad += 1 end
					end
					for _, k in ipairs({ "windup", "strike", "dash", "hit", "dead", "ult", "cast" }) do
						if not finite(pose[k]) or pose[k] < -1e-6 then bad += 1 end
					end
					if not finite(pose.stride) or not finite(pose.rise) or pose.rise < -1e-6 or pose.rise > 1 + 1e-6 then bad += 1 end
				end
			end
		end
		check(bad == 0 and swept > 500, ("heroanim: %d poses across RUBIT/BASTION/LUMI and 14 states stay finite and non-negative (junk input clamped, no NaN)"):format(swept))

		-- idle breathing oscillates inside the style amplitude, each role has its own identity
		local function idleSpan(role)
			local lo, hi = math.huge, -math.huge
			for i = 0, 60 do
				local y = HeroAnim.pose(role, i * 0.05, {}).y
				lo = math.min(lo, y); hi = math.max(hi, y)
			end
			return hi - lo
		end
		local sR, sB, sL = HeroAnim.STYLE.RUBIT, HeroAnim.STYLE.BASTION, HeroAnim.STYLE.LUMI
		local spanR, spanB = idleSpan("RUBIT"), idleSpan("BASTION")
		local hoverL = HeroAnim.pose("LUMI", 0.3, {}).y
		local spanL = idleSpan("LUMI")
		check(spanR > 0.05 and spanB > 0.02 and spanB < spanR and spanL > 0.05 and hoverL > 0.5,
			("heroanim: idle breathing differs per role — RUBIT bob %.3f, BASTION heavy %.3f, LUMI hovers %.2f studs above ground"):format(spanR, spanB, hoverL))
		check(sR.hop > sB.hop and sB.hop > sL.hop and sL.hop == 0 and sR.strideHz > sB.strideHz and sR.runLean > sB.runLean and sL.hover > 0,
			"heroanim: role signatures — RUBIT is the springiest (hop/stride/lean), BASTION slower and heavier, LUMI glides (no hop, hover)")

		-- run: stride + forward lean + turn banking (positive turn banks the roll)
		local run = HeroAnim.pose("RUBIT", 0.21, { moving = true, speed = 1 })
		local still = HeroAnim.pose("RUBIT", 0.21, {})
		check(math.abs(run.stride) > 0.05 and run.pitch > still.pitch + 0.15 and run.moving == true,
			("heroanim: running adds stride oscillation (%.2f) and a forward lean (%.2f > idle %.2f)"):format(run.stride, run.pitch, still.pitch))
		local bankR = HeroAnim.pose("LUMI", 0.4, { moving = true, speed = 1, turn = 1.2 }).roll - HeroAnim.pose("LUMI", 0.4, { moving = true, speed = 1, turn = 0 }).roll
		local bankL = HeroAnim.pose("LUMI", 0.4, { moving = true, speed = 1, turn = -1.2 }).roll - HeroAnim.pose("LUMI", 0.4, { moving = true, speed = 1, turn = 0 }).roll
		check(bankR > 0.05 and bankL < -0.05 and near(bankR, -bankL, 0.02),
			("heroanim: turn banking leans into the curve (roll %+.3f right / %+.3f left, mirrored)"):format(bankR, bankL))

		-- attack swing: wind-up leans back + squashes, strike lunges forward + stretches + twists, then recovers
		local wu = HeroAnim.pose("RUBIT", 0.0, { swing = 0.185 })
		local stk = HeroAnim.pose("RUBIT", 0.0, { swing = 0.095 })
		local rec = HeroAnim.pose("RUBIT", 0.0, { swing = 0.004 })
		check(wu.windup > 0.6 and wu.pitch < still.pitch - 0.05 and wu.sy < 1.0 - 0.005,
			("heroanim: swing wind-up leans back and squashes (windup %.2f, pitch %.2f, sy %.2f)"):format(wu.windup, wu.pitch, wu.sy))
		check(stk.strike > 0.9 and stk.pitch > still.pitch + 0.2 and stk.z < -0.5 and stk.sy > 1.05 and math.abs(stk.yaw) > 0.2,
			("heroanim: swing strike lunges forward (z %.2f), stretches (sy %.2f) and twists (yaw %.2f)"):format(stk.z, stk.sy, stk.yaw))
		check(rec.strike < 0.15 and math.abs(rec.z) < 0.2, "heroanim: swing recovers back toward the idle pose by the end of the window")

		-- dash, hit, death, rise, ult, cast
		local dash = HeroAnim.pose("RUBIT", 0.0, { dashAge = 0.01 })
		check(dash.dash > 0.8 and dash.pitch > still.pitch + 0.45 and dash.z < -0.1 and dash.sy > 1.1,
			("heroanim: dash leans hard forward and stretches (dash %.2f, pitch %.2f, z %.2f, sy %.2f)"):format(dash.dash, dash.pitch, dash.z, dash.sy))
		local hitL = HeroAnim.pose("BASTION", 0.0, { hitAge = 0.02, hitSide = 1 })
		local hitR = HeroAnim.pose("BASTION", 0.0, { hitAge = 0.02, hitSide = -1 })
		check(hitL.pitch < -0.15 and hitL.hit > 0.8 and hitL.roll > 0.05 and hitR.roll < -0.05 and hitL.sy < 1.0 - 0.05,
			("heroanim: hit recoil tilts back, squashes and rolls to the hit side (pitch %.2f, roll %+.2f / %+.2f, sy %.2f)"):format(hitL.pitch, hitL.roll, hitR.roll, hitL.sy))
		local d0 = HeroAnim.pose("BASTION", 0, { deadAge = 0.001 }).y
		local dMid = HeroAnim.pose("BASTION", 0, { deadAge = 0.28 }).y
		local d1 = HeroAnim.pose("BASTION", 0, { deadAge = HeroAnim.TIMING.death }).y
		local deadPose = HeroAnim.pose("BASTION", 0, { deadAge = HeroAnim.TIMING.death, hitSide = -1 })
		check(d0 > dMid and dMid > d1 and d1 < -0.6 and deadPose.roll < -0.3 and deadPose.pitch > 0.15,
			("heroanim: death sinks and rolls over (y %.2f -> %.2f -> %.2f, roll %.2f)"):format(d0, dMid, d1, deadPose.roll))
		local r0 = HeroAnim.pose("BASTION", 0, { riseAge = 0.001 }).y
		local r1 = HeroAnim.pose("BASTION", 0, { riseAge = HeroAnim.TIMING.rise }).y
		local rMid = HeroAnim.pose("BASTION", 0, { riseAge = 0.12 })
		check(r0 < -0.5 and r1 > r0 + 0.5 and rMid.sy > 1.0 + 0.05,
			("heroanim: respawn rises from below with a stretch pop (y %.2f -> %.2f, sy %.2f)"):format(r0, r1, rMid.sy))
		local ult = HeroAnim.pose("RUBIT", 0.3, { ult = true })
		check(ult.ult == 1 and ult.y > still.y + 0.15 and math.abs(ult.yaw) > 0.02,
			("heroanim: awakened ultimate poise lifts and spins slightly (y +%.2f, yaw %.2f)"):format(ult.y - still.y, ult.yaw))
		local cast = HeroAnim.pose("LUMI", 0, { castAge = 0.17 })
		check(cast.cast > 0.9 and cast.y > HeroAnim.pose("LUMI", 0, {}).y + 0.05, "heroanim: E-skill cast lifts the hero in a short channel poise")
		check(HeroAnim.TIMING.swing == 0.17 and HeroAnim.TIMING.swingLong == 0.20 and HeroAnim.TIMING.hit > 0 and HeroAnim.TIMING.dash < HeroAnim.TIMING.death,
			"heroanim: clip timings match the server swing window (0.17 normal / 0.20 long) and ordered hit < dash < death")

		-- RUBIT limbs: nine-group rig angles are present and react to attack / run
		local limbIdle = HeroAnim.pose("RUBIT", 0.1, {}).limb
		local limbRun = HeroAnim.pose("RUBIT", 0.1, { moving = true, speed = 1 }).limb
		local limbStk = HeroAnim.pose("RUBIT", 0.0, { swing = 0.095 }).limb
		local limbIdle0 = HeroAnim.pose("RUBIT", 0.0, {}).limb
		local keys = { "earL", "earR", "earRollL", "earRollR", "armL", "armR", "armRollL", "armRollR", "footL", "footR", "scarfL", "scarfR", "scarfRollL", "scarfRollR" }
		local limbOk = limbIdle ~= nil
		for _, k in ipairs(keys) do if not finite(limbIdle[k]) or not finite(limbRun[k]) or not finite(limbStk[k]) then limbOk = false end end
		check(limbOk and math.abs(limbRun.armL - limbIdle.armL) > 0.05 and limbStk.armR < limbIdle0.armR - 0.2 and limbStk.scarfL > limbIdle0.scarfL + 0.05,
			"heroanim: RUBIT rig limb angles (14 channels) react to stride, strike and scarf trail — BASTION/LUMI have no limb table (whole-mesh squash)")
		check(HeroAnim.pose("BASTION", 0, {}).limb == nil and HeroAnim.pose("LUMI", 0, {}).limb == nil and HeroAnim.pose("NOPE", 0, {}).role == "NOPE" and finite(HeroAnim.pose("NOPE", 0, {}).y),
			"heroanim: whole-mesh heroes (BASTION/LUMI) transform without limbs and unknown roles fall back safely")
		check(HeroAnim.magnitude(HeroAnim.pose("RUBIT", 0, { swing = 0.095 })) > 0.5 and HeroAnim.magnitude(nil) == 0, "heroanim: magnitude helper reports pose offset and tolerates nil")
	end)
	if not ok then check(false, "heroanim block errored: " .. tostring(err)) end
end

--============================================================ 2) SkillVfx pure data (kits, descriptors, geometry, telegraphs, turrets)
do
	local ok, err = pcall(function()
		local K = SkillVfx.KITS
		local ru = Siege.roles
		check(K.RUBIT.reach == ru.RUBIT.reach and K.BASTION.reach == ru.BASTION.reach and K.LUMI.reach == ru.LUMI.reach
			and K.RUBIT.dashLen == 13 and K.BASTION.dashLen == 9.5 and K.LUMI.dashLen == 9.5
			and K.BASTION.skillR == 8.5 and K.LUMI.skillR == 13 and K.LUMI.ultR == 18 and K.BASTION.ultR == 11 and K.LUMI.heal == 155 and K.RUBIT.ultR == 7.5,
			"skillvfx: kit numbers mirror Siege rules — reach 11.5/10.5/14, dash 13/9.5, BASTION slam 8.5, LUMI heal 13 + ult 18, BASTION ult push 11")

		local kinds = { RUBIT = { "slash", "dash", "phantom", "crescent" }, BASTION = { "stomp", "dash", "slam", "lava" }, LUMI = { "orb", "dash", "heal", "nova" } }
		local bad, checked = 0, 0
		local contains = {}
		for role, list in pairs(kinds) do
			for _, kind in ipairs(list) do
				local e = SkillVfx.descriptor(kind, role, 2.5, -3.5, 0, 0)
				if not near(e.fx, 1) or not near(e.fz, 0) then bad += 1 end -- zero facing normalises to +X
				if e.dur ~= SkillVfx.duration(kind, role) or e.dur <= 0 then bad += 1 end
				local prev = 1e9
				for step = 0, 10 do
					local age = e.dur * step / 10
					local prims = SkillVfx.geometry(e, age)
					checked += 1
					if step < 10 and #prims == 0 then bad += 1 end
					if step == 10 and #prims ~= 0 then bad += 1 end
					if #prims > SkillVfx.POOL_CELLS then bad += 1 end
					for _, p in ipairs(prims) do
						if not (p.s == "disc" or p.s == "box" or p.s == "ball") then bad += 1 end
						if not validHex(p.c) or not finite(p.a) or p.a < 0 or p.a > 1 then bad += 1 end
						if not finite(p.x) or not finite(p.y) or not finite(p.z) then bad += 1 end
						if p.s == "disc" and (not finite(p.r) or p.r <= 0 or not finite(p.h)) then bad += 1 end
						if p.s == "ball" and (not finite(p.r) or p.r <= 0) then bad += 1 end
						if p.s == "box" and (not finite(p.sx) or not finite(p.sy) or not finite(p.sz) or p.sx <= 0 or p.sy <= 0 or p.sz <= 0) then bad += 1 end
					end
					if step == 3 then
						contains[role .. "." .. kind] = {}
						for _, p in ipairs(prims) do contains[role .. "." .. kind][p.c] = true end
					end
				end
			end
		end
		for _, kind in ipairs({ "hit", "pop" }) do
			local e = SkillVfx.descriptor(kind, "RUBIT", 0, 0, 1, 0)
			local mid = SkillVfx.geometry(e, e.dur * 0.4)
			if #mid == 0 or #mid > SkillVfx.POOL_CELLS then bad += 1 end
			contains["RUBIT." .. kind] = {}
			for _, p in ipairs(mid) do contains["RUBIT." .. kind][p.c] = true end
		end
		check(bad == 0 and checked >= 130, ("skillvfx: %d sampled clip frames — every role/kind descriptor + primitive stays finite, within %d pool cells, valid hex/alpha and ends empty at dur"):format(checked, SkillVfx.POOL_CELLS))

		-- per-hero signature colours & shapes
		local function has(key, hex) return contains[key] ~= nil and contains[key][hex] == true end
		check(has("RUBIT.slash", "EAFBFF") and has("RUBIT.slash", "52E8FF") and has("RUBIT.dash", "FF2D55") and has("RUBIT.phantom", "B07CFF") and has("RUBIT.crescent", "FFD45E") and has("RUBIT.crescent", "FF3B5C"),
			"skillvfx RUBIT: cyan-white slash arcs, crimson scarf dash (#FF2D55) + afterimages, violet phantom (#B07CFF), spinning golden crescent (#FFD45E) + crimson ring")
		check(has("BASTION.stomp", "FF9B3D") and has("BASTION.slam", "FF9B3D") and has("BASTION.slam", "FF6A1F") and has("BASTION.slam", "FFE1A8") and has("BASTION.lava", "FF5A1F") and has("BASTION.lava", "FF9B3D"),
			"skillvfx BASTION: amber seismic stomp, molten slam cone (#FF9B3D/#FF6A1F/#FFE1A8) with knock arrows, erupting magma ring (#FF5A1F/#FF9B3D) with 8 flame pillars")
		check(has("LUMI.orb", "F4FEFF") and has("LUMI.orb", "7DE8FF") and has("LUMI.heal", "6FE8B0") and has("LUMI.heal", "77FFAD") and has("LUMI.heal", "A8FFE0") and has("LUMI.nova", "FFE9A8") and has("LUMI.nova", "7DE8FF"),
			"skillvfx LUMI: sky-cyan orb volley (#F4FEFF/#7DE8FF), green healing circle + plus marks (#6FE8B0/#77FFAD), radiant golden-cyan feather nova (#FFE9A8/#7DE8FF)")
		local dist = {}
		for _, group in ipairs({ { "RUBIT.slash", "BASTION.stomp", "LUMI.orb" }, { "RUBIT.phantom", "BASTION.slam", "LUMI.heal" }, { "RUBIT.crescent", "BASTION.lava", "LUMI.nova" } }) do
			local distinct = true
			for i = 1, #group do for j = i + 1, #group do
				distinct = distinct and contains[group[i]] ~= nil and contains[group[j]] ~= nil
				for hex in pairs(contains[group[i]] or {}) do if (contains[group[j]] or {})[hex] then distinct = false end end
			end end
			dist[#dist + 1] = distinct
		end
		check(dist[1] and dist[2] and dist[3], "skillvfx: basic / E / ultimate palettes are disjoint per hero (no shared colour set between slash-stomp-orb, phantom-slam-heal, crescent-lava-nova)")
		-- dash lanes: RUBIT crimson scarf extra prims vs the generic team dash
		local rd = SkillVfx.descriptor("dash", "RUBIT", 5, 0, 1, 0)
		local bd = SkillVfx.descriptor("dash", "BASTION", 5, 0, 1, 0)
		check(#SkillVfx.geometry(rd, 0.1) > #SkillVfx.geometry(bd, 0.1) and has("RUBIT.dash", "FF2D55") and not has("BASTION.dash", "FF2D55") and not has("LUMI.dash", "FF2D55"),
			"skillvfx: RUBIT dash carries the crimson scarf ribbon + afterimage trail beyond the generic team dash")

		-- ground telegraphs per role
		local tR = SkillVfx.telegraph("RUBIT", 0, 0, 1, 0, 0, { eReady = true })
		local tB = SkillVfx.telegraph("BASTION", 0, 0, 1, 0, 0, { eReady = true })
		local tL = SkillVfx.telegraph("LUMI", 0, 0, 1, 0, 0, { eReady = true })
		local laneFound, laneLen, laneHex = false, 0, nil
		for _, p in ipairs(tR) do if p.s == "box" and p.sx > 10 then laneFound = true; laneLen = p.sx; laneHex = p.c end end
		local coneMax, coneColors = 0, {}
		for _, p in ipairs(tB) do if p.y < 0.40 then coneMax = math.max(coneMax, p.sx + 0) end; coneColors[p.c] = true end
		local healDisc, healSeg = nil, 0
		for _, p in ipairs(tL) do if p.s == "disc" then healDisc = p.r elseif p.s == "box" then healSeg += 1 end end
		check(laneFound and near(laneLen, 13, 0.01) and laneHex == "FF3B5C" and #tR <= SkillVfx.TELEGRAPH_CELLS,
			("skillvfx telegraph RUBIT: crimson dash lane 13 studs long (#FF3B5C) + landing ring + chevrons (%d prims)"):format(#tR))
		check(#tB <= SkillVfx.TELEGRAPH_CELLS and coneColors["FF9B3D"] and coneColors["FFE1A8"] and coneMax <= 8.5 + 0.01,
			("skillvfx telegraph BASTION: amber slam cone wedges inside r 8.5 + rim arc (%d prims)"):format(#tB))
		check(healDisc ~= nil and near(healDisc, 13, 0.01) and healSeg == 8 and #tL <= SkillVfx.TELEGRAPH_CELLS,
			("skillvfx telegraph LUMI: green heal circle r 13 + 8 ring segments (%d prims)"):format(#tL))
		local tRoff = SkillVfx.telegraph("RUBIT", 0, 0, 1, 0, 0, { eReady = false })
		local tRult = SkillVfx.telegraph("RUBIT", 0, 0, 1, 0, 0, { eReady = false, ultReady = true })
		local ultRingOk = #tRult == 8
		for _, p in ipairs(tRult) do if p.c ~= "FFD45E" then ultRingOk = false end end
		check(#tRoff == 0 and ultRingOk and #tRult < #SkillVfx.telegraph("LUMI", 0, 0, 1, 0, 0, { eReady = true, ultReady = true }),
			"skillvfx telegraph: cooldown hides the E telegraph, a charged ultimate adds the 8-segment gold ring at the role's ult radius")

		-- turret auras
		local tg = SkillVfx.turretGeometry(1.0, false)
		local tgOn = SkillVfx.turretGeometry(1.0, true)
		check(#SkillVfx.TURRETS == 12 and #tg == 36 and #tgOn == 36, "skillvfx turrets: 12 lane turrets x 3 primitives (team aura disc, bright core, rotating scan beam) = 36")
		local teamOk, brighter = true, nil
		for i, tu in ipairs(SkillVfx.TURRETS) do
			local want = tu.team < 0 and "4EE6FF" or "FF8A62"
			if tg[(i - 1) * 3 + 1].c ~= want or math.abs(tu.x) < 21.9 or (math.abs(tu.x) < 22.1 and math.abs(tu.x) > 38.1) then teamOk = false end
		end
		brighter = tgOn[1].a < tg[1].a
		check(teamOk and brighter, "skillvfx turrets: blue left / amber right team colours at |x| = 22 and 38, auras brighten while a core is open (breach)")

		-- source hygiene: no fake assets in the new v5 modules
		local clean = true
		for _, f in ipairs({ "src/HeroAnim.luau", "src/SkillVfx.luau", "src/Minimap.luau" }) do
			local src = fs.readFile(f)
			if src:find("rbxassetid", 1, true) or src:find("rbxasset://", 1, true) then clean = false end
		end
		check(clean, "skillvfx: v5 modules (HeroAnim, SkillVfx, Minimap) contain no rbxassetid:// or rbxasset:// strings")
	end)
	if not ok then check(false, "skillvfx pure block errored: " .. tostring(err)) end
end

--============================================================ 3) SkillVfx Roblox pool (mocked)
do
	local ok, err = pcall(function()
		local create, all = mockInstances()
		local SV = SkillFactory({ Vector3 = R.Vector3, CFrame = R.CFrame, Instance = { new = create }, Enum = R.Enum, Color3 = R.Color3 })
		local mockWs = {}
		local h = SV.start(mockWs)
		local function count(name, parentNotNil)
			local n = 0
			for _, o in ipairs(all) do
				if not o.dead and o.Name == name and (parentNotNil == nil or (o.Parent ~= nil) == parentNotNil) then n += 1 end
			end
			return n
		end
		local flagsOk, inStart = true, 0
		for _, o in ipairs(all) do
			if o.ClassName == "Part" then
				inStart += 1
				if not (o.Anchored == true and o.CanCollide == false and o.CanTouch == false and o.CanQuery == false and o.CastShadow == false) then flagsOk = false end
			end
		end
		check(h.root.Parent == mockWs and h.root.Name == "SkillVfx" and flagsOk and inStart == SV.POOL_SLOTS * SV.POOL_CELLS + SV.TELEGRAPH_CELLS + 36,
			("skillvfx pool: Workspace.SkillVfx builds %d pooled Parts (8 slots x %d burst cells + 18 telegraph + 36 turret), all anchored / non-colliding / no shadow"):format(inStart, SV.POOL_CELLS))

		local function row(over)
			local a = { id = 1, team = -1, role = "RUBIT", bot = false, x = 0, z = 0, fx = 1, fz = 0, hp = 1000, max = 1000, respawn = 0, ult = false, safe = false, swing = 0 }
			for k, v in pairs(over or {}) do a[k] = v end
			return a
		end
		local dt = 0.05
		SV.update(h, { play = false, t = 0, dt = dt, epoch = 1 })
		check(h.activeCount == 0 and count("SkillCell", true) == 0 and count("TelegraphCell", true) == 0 and count("TurretCell", true) == 0,
			"skillvfx pool: leaving play hides every burst, telegraph and turret cell")

		local state = { play = true, t = 1.0, dt = dt, epoch = 2, me = 1, charge = 40, eReady = true, ultReady = false, open = 0,
			actors = { row() }, events = {}, hero = { role = "RUBIT", x = 0, z = 0, fx = 1, fz = 0, alive = true } }
		SV.update(h, state)
		check(count("TurretCell", true) == 36 and count("TelegraphCell", true) == 4 and count("SkillCell", true) == 0,
			("skillvfx pool: live play shows 36 turret cells + %d RUBIT dash-lane telegraph cells (E ready, ult not charged)"):format(count("TelegraphCell", true)))
		state.charge = 100; state.ultReady = true
		SV.update(h, state)
		check(count("TelegraphCell", true) == 12, ("skillvfx pool: charged ultimate adds the gold ult ring (%d telegraph cells)"):format(count("TelegraphCell", true)))
		state.eReady = false; state.ultReady = false; state.charge = 30
		SV.update(h, state)
		check(count("TelegraphCell", true) == 0, "skillvfx pool: no telegraph while E is cooling down and the ult is not charged")

		-- swing rising edge -> basic attack effect once; repeated snapshots with the same swing do not re-fire
		state.eReady = true
		state.t = 1.1; state.actors = { row({ swing = 0.15, x = 4, z = -2 }) }; SV.update(h, state)
		local spawns1 = h.spawnCount
		local cellParented = count("SkillCell", true)
		state.t = 1.15; state.actors = { row({ swing = 0.09, x = 4, z = -2 }) }; SV.update(h, state)
		check(spawns1 == 1 and h.spawnCount == 1 and h.activeCount == 1 and cellParented > 0,
			("skillvfx pool: a swing rising edge fires the role basic attack ONCE (slash, %d active cells) and a continued swing does not re-trigger"):format(cellParented))
		state.t = 1.2; state.actors = { row({ swing = 0, x = 4, z = -2 }) }; SV.update(h, state)
		state.t = 1.28; state.actors = { row({ swing = 0.16, x = 4, z = -2 }) }; SV.update(h, state)
		check(h.spawnCount == 2, "skillvfx pool: a second swing after the window closes fires again (1 -> 2)")
		for _ = 1, 12 do state.t += dt; SV.update(h, state) end
		check(h.activeCount == 0 and count("SkillCell", true) == 0, "skillvfx pool: effects expire within their clip duration and return all burst cells to the idle pool")

		-- snapshot events: skill / ult / dash / hero(src) spawn the right role effect at the right place
		state.epoch = 3
		state.t = 10
		local baseSpawn = h.spawnCount
		state.actors = { row({ id = 1, role = "RUBIT", x = 4, z = -2 }), row({ id = 2, role = "LUMI", team = -1, x = 6, z = -2 }), row({ id = 3, role = "BASTION", team = 1, x = 8, z = -2, hp = 900 }) }
		state.events = {
			{ i = 1, k = "skill", target = 2, x = 6, z = -2, n = 0, team = -1, src = 2 },
			{ i = 2, k = "ult", target = 3, x = 8, z = -2, n = 0, team = 1, src = 3 },
			{ i = 3, k = "dash", target = 1, x = 9.5, z = -2, n = 0, team = -1, src = 1 },
			{ i = 4, k = "hero", target = 3, x = 8, z = -2, n = 80, team = -1, src = 1 },
		}
		SV.update(h, state)
		local kinds = {}
		for _, slot in ipairs(h.slots) do if slot.active and slot.effect then kinds[slot.effect.kind] = (kinds[slot.effect.kind] or 0) + 1 end end
		check(h.spawnCount == baseSpawn + 4 and kinds.heal == 1 and kinds.lava == 1 and kinds.dash == 1 and kinds.hit == 1,
			"skillvfx pool: new snapshot events spawn the matching hero effects — LUMI skill -> heal circle, BASTION ult -> lava ring, RUBIT dash -> crimson dash trail, RUBIT hit -> golden hit burst")
		-- same events again: no duplicate
		SV.update(h, state)
		check(h.spawnCount == baseSpawn + 4, "skillvfx pool: snapshot events are delta-only (same ids do not re-trigger)")
		-- pool bounded under flood
		local flood = {}
		for i = 10, 49 do flood[#flood + 1] = { i = i, k = "hero", target = 1, x = 0, z = 0, n = 10, team = -1, src = 2 } end
		state.events = flood
		SV.update(h, state)
		check(h.activeCount <= SV.POOL_SLOTS and h.spawnCount >= baseSpawn + 44, ("skillvfx pool: a 40-event flood wraps the %d-slot pool (active %d <= %d, spawned %d)"):format(SV.POOL_SLOTS, h.activeCount, SV.POOL_SLOTS, h.spawnCount))
		-- epoch reset clears everything
		state.epoch = 4; state.events = {}
		SV.update(h, state)
		check(h.activeCount == 0, "skillvfx pool: a new epoch clears the event cursor, swing memory and all active effects")
		-- downed hero hides the ground telegraph while the turret auras stay on
		state.actors = { row({ hp = 0, respawn = 5 }) }; state.hero = { role = "RUBIT", x = 0, z = 0, fx = 1, fz = 0, alive = false }
		SV.update(h, state)
		check(count("TelegraphCell", true) == 0 and count("TurretCell", true) == 36, "skillvfx pool: a downed hero hides the ground telegraph while the turret auras stay on")
	end)
	if not ok then check(false, "skillvfx pool block errored: " .. tostring(err)) end
end

--============================================================ 4) Minimap (pure + mocked GUI)
do
	local ok, err = pcall(function()
		local u, v = Minimap.project(-74, -41.5)
		local u2, v2 = Minimap.project(74, 41.5)
		local cu, cv = Minimap.project(0, 0)
		check(near(u, 0) and near(v, 0) and near(u2, 1) and near(v2, 1) and near(cu, 0.5) and near(cv, 0.5),
			"minimap: project maps the 148x83 slab corners to (0,0)/(1,1) and the Flag Altar to the centre (0.5,0.5)")
		local bx, bz = Minimap.unproject(Minimap.project(37.25, -12.5))
		check(near(bx, 37.25) and near(bz, -12.5), "minimap: unproject is the exact inverse of project")
		check(Minimap.BOUNDS.x == Field.BOUNDS.x and Minimap.BOUNDS.z == Field.BOUNDS.z and #Minimap.PITS == 2
			and Minimap.PITS[1].x == Field.PITS[1].x and Minimap.PITS[1].z == Field.PITS[1].z and Minimap.PITS[2].x == Field.PITS[2].x and Minimap.PITS[2].z == Field.PITS[2].z
			and Minimap.CORES[1].x == -Field.CITADEL.coreX and Minimap.CORES[2].x == Field.CITADEL.coreX and Minimap.CORE_MAX == Siege.rules.coreHP,
			"minimap: bounds, both boss pits, core x = +-61 and coreHP 2100 mirror BattlefieldMap / Siege rules")

		-- lanes: 3 polylines consistent with BattlefieldMap.laneSegments()
		local lanes = Minimap.lanePolylines()
		local segs = Field.laneSegments()
		local function segDist(x, z)
			local best = math.huge
			for _, s in ipairs(segs) do
				local dx, dz = s[3] - s[1], s[4] - s[2]
				local l2 = dx * dx + dz * dz
				local t = l2 > 0 and math.max(0, math.min(1, ((x - s[1]) * dx + (z - s[2]) * dz) / l2)) or 0
				local d = math.sqrt((x - (s[1] + dx * t)) ^ 2 + (z - (s[2] + dz * t)) ^ 2)
				if d < best then best = d end
			end
			return best
		end
		local laneOk, ptsTotal = #lanes == 3, 0
		local maxDev = 0
		for _, lane in ipairs(lanes) do
			if #lane.pts < 2 then laneOk = false end
			for _, p in ipairs(lane.pts) do
				ptsTotal += 1
				local dev = segDist(p[1], p[2])
				if dev > maxDev then maxDev = dev end
				if dev > 1.5 then laneOk = false end
				if lane.kind == "top" and p[2] > 0.01 then laneOk = false end
				if lane.kind == "bot" and p[2] < -0.01 then laneOk = false end
			end
		end
		check(laneOk and ptsTotal >= 24 and maxDev < 1.5, ("minimap: 3 lane polylines (%d points) stay within %.2f studs of the real BattlefieldMap lane centreline; top lane north, bot lane south"):format(ptsTotal, maxDev))

		-- snapshot samples
		local snap = { epoch = 1, mode = "play", blue = 1050, amber = 2100, me = 2, team = -1, open = 0,
			flag = { team = -1, p = 3, ready = 0, contested = false },
			actors = {
				{ id = 1, team = -1, role = "RUBIT", x = -30, z = 0, hp = 1000, max = 1000 },
				{ id = 2, team = -1, role = "LUMI", x = 30, z = -30.6, hp = 500, max = 950 },
				{ id = 3, team = 1, role = "BASTION", x = 61, z = 0, hp = 0, max = 1300 },
			},
			decoys = { { id = 10001, team = -1, owner = 1, x = 5, z = 5 } },
		}
		local s = Minimap.sample(snap)
		check(#s.heroes == 2 and #s.decoys == 1 and s.heroes[2].me == true and s.heroes[2].bot == false and near(s.heroes[1].u, (-30 + 74) / 148) and near(s.heroes[1].hp, 1),
			"minimap: sample() keeps only living heroes, flags my seat, maps world -> normalised coordinates and carries decoys")
		check(near(s.cores[1].frac, 0.5) and near(s.cores[2].frac, 1) and s.cores[1].hex == "4EE6FF" and s.cores[2].hex == "FF8A62",
			"minimap: core bars show blue 1050/2100 = 0.5 and amber 2100/2100 = 1.0 in team colours")
		check(s.flag.kind == "capturing" and s.flag.hex == "4EE6FF" and near(s.flag.progress, 0.5), "minimap: flag marker turns blue while the blue team holds the capture (p 3/6 = 0.5)")
		local kinds = {}
		for _, over in ipairs({
			{ flag = { team = 0, p = 0, ready = 0, contested = false }, open = 0 },
			{ flag = { team = 0, p = 0, ready = 2, contested = false }, open = 0 },
			{ flag = { team = 0, p = 1.2, ready = 0, contested = true }, open = 0 },
			{ flag = { team = -1, p = 3, ready = 0, contested = false }, open = 0 },
			{ flag = { team = 1, p = 0, ready = 0, contested = false }, open = -1 },
		}) do
			local q = { epoch = 1, blue = 2100, amber = 2100, actors = {}, decoys = {}, flag = over.flag, open = over.open }
			local ss = Minimap.sample(q)
			kinds[ss.flag.kind] = ss.flag.hex
		end
		check(kinds.neutral == "FFD45E" and kinds.waiting == "E8C15A" and kinds.contested == "FFA63D" and kinds.breach == "FF8A62" and kinds.capturing == "4EE6FF",
			"minimap: flag colours follow the state — neutral gold #FFD45E, waiting dim gold #E8C15A, contested amber #FFA63D, blue capturing #4EE6FF, amber breach #FF8A62")
		local clamped = Minimap.sample({ actors = { { id = 1, team = -1, x = 999, z = -999, hp = 10, max = 10 } }, flag = {}, blue = -50, amber = 99999 })
		check(clamped.heroes[1].u == 1 and clamped.heroes[1].v == 0 and clamped.cores[1].frac == 0 and clamped.cores[2].frac == 1,
			"minimap: out-of-range positions and core HP clamp to the 0..1 frame")

		-- mocked GUI build + update
		local create, all = mockInstances()
		local RUI = { Instance = { new = create }, Color3 = R.Color3, UDim2 = R.UDim2, UDim = R.UDim, Vector2 = R.Vector2, Enum = R.Enum }
		local hud = create("Frame")
		local h = Minimap.build(hud, RUI)
		local root = h.root
		local frames, textKids = 0, 0
		for _, ch in ipairs(root:GetChildren()) do
			if ch.ClassName == "Frame" then frames += 1 end
			if ch.ClassName == "TextLabel" or ch.ClassName == "TextButton" or ch.ClassName == "ImageLabel" then textKids += 1 end
		end
		local cornerOk = root:FindFirstChildOfClass("UICorner") ~= nil and root:FindFirstChildOfClass("UIStroke") ~= nil
		local pos, size = root.Position, root.Size
		check(root.Name == "Minimap" and root.Parent == hud and near(size.X.Offset, 100) and near(size.Y.Offset, 56) and near(pos.X.Offset, 4) and near(pos.Y.Offset, 6) and cornerOk and textKids == 0 and frames >= 40,
			("minimap GUI: 100x56 rounded gold-rim frame at the top-left (4,6) inside the HUD, %d Frame children and zero TextLabel/TextButton/ImageLabel children"):format(frames))
		-- layout clearance: right edge clears the blue score capsule, bottom clears the touch pad on iPhone sizes
		local function capsuleLeft(w) return 0.16 * w end
		local padTopAt844x390 = 0.640 * 390 - math.min(0.19 * 844, 0.296 * 390) -- UIAspectRatioConstraint=1 square pad
		check(Minimap.POS.x + Minimap.W < capsuleLeft(667) and Minimap.POS.x + Minimap.W < capsuleLeft(844) and Minimap.POS.y + Minimap.H < padTopAt844x390,
			("minimap GUI: right edge %dpx clears the blue capsule at 667px width (%.1fpx) and the bottom %dpx clears the pad top at 844x390 (%.1fpx)"):format(Minimap.POS.x + Minimap.W, capsuleLeft(667), Minimap.POS.y + Minimap.H, padTopAt844x390))

		local function visibleDots() local n = 0 for _, slot in ipairs(h.dots) do if slot.dot.Visible then n += 1 end end return n end
		Minimap.update(h, snap, RUI)
		local meSlot = nil
		for _, slot in ipairs(h.dots) do if slot.ring and slot.dot.Visible and slot.dot.BackgroundColor3 == R.Color3.fromHex("4EE6FF") then meSlot = slot end end
		local inside = true
		for _, slot in ipairs(h.dots) do
			if slot.dot.Visible then
				local px, py = slot.dot.Position.X.Offset, slot.dot.Position.Y.Offset
				if px < 0 or px > Minimap.W or py < 0 or py > Minimap.H then inside = false end
			end
		end
		check(visibleDots() == 3 and meSlot ~= nil and inside, "minimap GUI: update shows 2 live hero dots + 1 decoy dot inside the 100x56 frame, my hero ringed in gold (#E8C15A)")
		local before = visibleDots()
		Minimap.update(h, { epoch = 1, blue = 420, amber = 2100, actors = {}, decoys = {}, flag = { team = 1, p = 1.5, ready = 0, contested = false }, open = 0 }, RUI)
		local fill1 = h.cores[1].fill.Size.Y.Offset
		check(visibleDots() == 0 and before == 3 and near(fill1, 18 * 0.2, 1.0) and h.flag.BackgroundColor3 == R.Color3.fromHex("FF8A62"),
			("minimap GUI: empty snapshot hides dots, blue core bar shrinks to 20%% (%.1fpx) and the flag marker turns amber"):format(fill1))
		check(h.shown == 0 and h.cores[1].frac == 0.2, "minimap GUI: update diff bookkeeping (shown=0, core frac 0.2)")
	end)
	if not ok then check(false, "minimap block errored: " .. tostring(err)) end
end

--============================================================ 5) v5 buildings in the place: canyon corners, bush tips, turret crystals
do
	local ok, err = pcall(function()
		local folder = ws:FindFirstChild("BattlefieldMap")
		local function collect(name)
			local out = {}
			if folder then
				for _, d in ipairs(folder:GetDescendants()) do
					if d:IsA("BasePart") and d.Name == name then out[#out + 1] = d end
				end
			end
			return out
		end
		local function aabb(p)
			local cf, sz = p.CFrame, p.Size
			local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
			local hx = 0.5 * (math.abs(r.X) * sz.X + math.abs(u.X) * sz.Y + math.abs(l.X) * sz.Z)
			local hy = 0.5 * (math.abs(r.Y) * sz.X + math.abs(u.Y) * sz.Y + math.abs(l.Y) * sz.Z)
			local hz = 0.5 * (math.abs(r.Z) * sz.X + math.abs(u.Z) * sz.Y + math.abs(l.Z) * sz.Z)
			local pos = cf.Position
			return pos.X - hx, pos.X + hx, pos.Y - hy, pos.Y + hy, pos.Z - hz, pos.Z + hz
		end
		local terrace, cliff, shrub, grass, rock, tip, crystal = collect("CanyonTerrace"), collect("CanyonCliff"), collect("CanyonShrub"), collect("CanyonGrass"), collect("CanyonRock"), collect("BushTip"), collect("TurretCrystal")
		check(#terrace == 8 and #cliff == 12 and #shrub == 12 and #grass == 12 and #rock == 20,
			"v5 polish: canyon corners dressed — 8 CanyonTerrace ledges, 12 CanyonCliff stacks, 12 CanyonShrub, 12 CanyonGrass, 20 CanyonRock")
		check(#tip == 20 and #crystal == 12, "v5 polish: 20 bush highlight tips (BushTip) and 12 white-hot TurretCrystal cores")

		-- every corner has its own set and is x-mirrored
		local perCorner = {}
		for _, p in ipairs(cliff) do
			local x, _, z = p.CFrame.Position.X, 0, p.CFrame.Position.Z
			local key = (x < 0 and "W" or "E") .. (z < 0 and "N" or "S")
			perCorner[key] = (perCorner[key] or 0) + 1
		end
		check(perCorner.WN == 3 and perCorner.EN == 3 and perCorner.WS == 3 and perCorner.ES == 3, "v5 polish: all four slab corners carry a 3-stack CanyonCliff cluster (NW/NE/SW/SE = 3 each)")
		local xSet = {}
		for _, name in ipairs({ "CanyonTerrace", "CanyonCliff", "CanyonShrub", "CanyonGrass", "CanyonRock" }) do
			for _, p in ipairs(collect(name)) do
				local x = p.CFrame.Position.X
				xSet[name .. "|" .. math.floor(-x * 20 + 0.5)] = true
			end
		end
		local asym = 0
		for _, name in ipairs({ "CanyonTerrace", "CanyonCliff", "CanyonShrub", "CanyonGrass", "CanyonRock" }) do
			for _, p in ipairs(collect(name)) do if not xSet[name .. "|" .. math.floor(p.CFrame.Position.X * 20 + 0.5)] then asym += 1 end end
		end
		check(asym == 0, "v5 polish: canyon corner dressing mirrors 1:1 across x -> -x (Blue and Amber corners identical)")

		-- sightline: south corner dressing stays low, bounds kept
		local tooHigh, outBounds, badFlags = 0, 0, 0
		for _, name in ipairs({ "CanyonTerrace", "CanyonCliff", "CanyonShrub", "CanyonGrass", "CanyonRock", "BushTip", "TurretCrystal" }) do
			for _, p in ipairs(collect(name)) do
				local x0, x1, y0, y1, z0, z1 = aabb(p)
				if z0 > 10 and y1 > Field.MAX_TOP_SOUTH + 1e-3 then tooHigh += 1 end
				if z0 > Field.EDGE_Z and y1 > Field.MAX_TOP_EDGE + 1e-3 then tooHigh += 1 end
				if x0 < -Field.BOUNDS.x - 1e-3 or x1 > Field.BOUNDS.x + 1e-3 or z0 < -Field.BOUNDS.z - 1e-3 or z1 > Field.BOUNDS.z + 1e-3 then outBounds += 1 end
				if not (p.Anchored == true and p.CanCollide == false and p.CanTouch == false and p.CanQuery == false) then badFlags += 1 end
			end
		end
		check(tooHigh == 0 and outBounds == 0 and badFlags == 0, "v5 polish: every new corner/bush/turret part stays on the slab, stays <= 4.6 / 3.2 in the +Z foreground and is anchored / non-colliding")
		local northH, southH = 0, 0
		for _, p in ipairs(cliff) do
			local _, _, _, y1, _, z1 = aabb(p)
			if z1 < 0 then northH = math.max(northH, y1) else southH = math.max(southH, y1) end
		end
		check(northH > 3.5 and southH < northH and southH <= 3.2, ("v5 polish: north corner cliffs rise to %.2f studs while the south corner stacks top out at %.2f (low for the +Z quarter-view)"):format(northH, southH))

		-- pine clusters
		local pines = collect("PineTrunk")
		local southPines, northPines = 0, 0
		for _, p in ipairs(pines) do
			local _, _, _, _, z0, z1 = aabb(p)
			if z1 < -25 then northPines += 1 elseif z0 > 20 then southPines += 1 end
		end
		check(#pines == 22 and northPines >= 14 and southPines == 6, ("v5 polish: 22 pines — %d north (8 backdrop + corner clusters) and %d small south corner pines"):format(northPines, southPines))

		-- bush tips: bright leaf highlight above each dark green bush cluster, below the 3.0 south budget
		local tipOk, tipTops = true, 0
		for _, p in ipairs(tip) do
			local _, _, _, y1, _, z1 = aabb(p)
			if z1 > 10 and y1 > 3.0 then tipOk = false end
			if not (p.Color.R > 0.4 and p.Color.G > 0.7 and p.Color.B < 0.5) or p.Material ~= R.Enum.Material.Neon then tipOk = false end
			tipTops = math.max(tipTops, y1)
		end
		check(tipOk and tipTops <= 3.0, ("v5 polish: BushTip highlights are bright Neon green (#7ED957) on top of the dark ambush bushes, max top %.2f <= 3.0 in the south"):format(tipTops))

		-- turret crystal cores: white-hot, inside the v6 team beacon at y 9.30 and below the 12.0 sightline
		local crystalOk, crystalTop = true, 0
		for _, p in ipairs(crystal) do
			local _, _, _, y1 = aabb(p)
			if p.Color.R < 0.99 or p.Color.G < 0.95 or p.Color.B < 0.85 or p.Material ~= R.Enum.Material.Neon then crystalOk = false end
			crystalTop = math.max(crystalTop, y1)
		end
		check(crystalOk and crystalTop <= Field.MAX_TOP_SOUTH and crystalTop > 10.0, ("v5 polish / v6: TurretCrystal white-hot Neon cores top out at %.2f studs (<= %.1f south-lane sightline) inside each towering team beacon"):format(crystalTop, Field.MAX_TOP_SOUTH))
		check(Field.TOTAL == 1249 and Field.MAX_SHADOW_CASTERS == 140, "v6 polish: BattlefieldMap 1,249 parts and shadow budget 140 (actual 130 casters)")
	end)
	if not ok then check(false, "v5 place block errored: " .. tostring(err)) end
end

--============================================================ 6) mocked SiegeClient wiring of HeroAnim + SkillVfx + Minimap
do
	local ok, err = pcall(function()
		local create, all = mockInstances()
		local sent = {}
		local input, state = { OnServerEvent = signal() }, { OnClientEvent = signal() }
		local peer = { UserId = 0 }
		function peer:WaitForChild(n) assert(n == "PlayerGui"); return {} end
		local players = { LocalPlayer = peer, GetPlayers = function() return { peer } end }
		local proxy = table.clone(Siege)
		local model
		proxy.new = function() model = Siege.new({ flagDelay = 0 }); return model end
		function input:FireServer(...) sent[#sent + 1] = { ... }; input.OnServerEvent:fire(peer, ...) end
		local wire = { Input = input, State = state, WaitForChild = function(self, k) return self[k] end }
		local mockRs = { WaitForChild = function(_, n) if n == "SiegeWire" then return wire end; return n end }
		local run = { Heartbeat = signal(), RenderStepped = signal() }
		local uis = { TouchEnabled = true, KeyboardEnabled = false, InputBegan = signal(), InputEnded = signal(), InputChanged = signal(), WindowFocusReleased = signal(), LastInputTypeChanged = signal() }
		function uis:IsKeyDown() return false end
		local stage = { ShieldBlue = create("Part"), ShieldAmber = create("Part"), Beacon = { Standard = create("Part") } }
		function stage:WaitForChild(n) return self[n] end
		function stage.Beacon:WaitForChild(n) return self[n] end
		local workspace = { CurrentCamera = {}, SiegeStage = stage, WaitForChild = function(self, n) return self[n] end }
		local services = { Players = players, ReplicatedStorage = mockRs, RunService = run, UserInputService = uis,
			TweenService = { Create = function() return { Play = function() end } end }, Debris = { AddItem = function() end } }
		local env = {
			workspace = workspace,
			game = { GetService = function(_, k) return assert(services[k], k) end },
			os = { clock = function() return 0 end },
			Instance = { new = create },
			TweenInfo = { new = function() return {} end },
			require = function(k)
				if k == "Siege" then return Siege end
				if k == "Arena" then return require("./src/Arena") end
				if k == "RubitVisual" then return { start = function() return { status = "fallback" } end, install = function() return nil end } end
				if k == "RubitMeshData" then return {} end
				if k == "HeroAnim" then return HeroAnim end
				if k == "SkillVfx" then return SkillFactory end
				if k == "Minimap" then return Minimap end
				error(k)
			end,
		}
		for _, k in ipairs({ "CFrame", "Vector3", "Vector2", "Color3", "Enum", "UDim", "UDim2" }) do env[k] = R[k] end
		luau.load(clientSource, { environment = env, injectGlobals = true })()
		local function fire(p) state.OnClientEvent:fire(p) end
		local function tick(n) for _ = 1, n do run.RenderStepped:fire(0.05) end end
		local function snapshot(over)
			local p = { epoch = 1, mode = "play", t = 10, left = 350, ot = false, open = 0, breach = 0, blue = 2100, amber = 2100, blueTakes = 0, amberTakes = 0,
				flag = { team = 0, p = 0, ready = 0, contested = false }, actors = {}, decoys = {}, events = {}, me = 1, team = -1, charge = 40, q = 0, e = 0 }
			for k, v in pairs(over or {}) do p[k] = v end
			return p
		end
		local function row(over)
			local a = { id = 1, team = -1, role = "RUBIT", bot = false, x = 0, z = 0, fx = 1, fz = 0, hp = 1000, max = 1000, respawn = 0, ult = false, safe = false, swing = 0, stats = { hero = 0, core = 0, hold = 0, heal = 0, ko = 0, dead = 0 } }
			for k, v in pairs(over or {}) do a[k] = v end
			return a
		end
		local function countPart(name)
			local n = 0
			for _, o in ipairs(all) do if not o.dead and o.ClassName == "Part" and o.Name == name and o.Parent ~= nil then n += 1 end end
			return n
		end
		local skillRoot
		for _, o in ipairs(all) do if o.ClassName == "Folder" and o.Name == "SkillVfx" then skillRoot = o end end
		local okMini = false
		for _, o in ipairs(all) do if o.ClassName == "Frame" and o.Name == "Minimap" then okMini = true end end
		check(skillRoot ~= nil and skillRoot.Parent == workspace and okMini, "client wiring: SiegeClient builds Workspace.SkillVfx and the HUD Minimap frame when the v5 modules exist")

		fire(snapshot({ t = 10.0, actors = { row({ x = 4, z = -3 }) } }))
		tick(2)
		local dots = 0
		for _, o in ipairs(all) do if not o.dead and o.ClassName == "Frame" and o.Name == "HeroDot" and o.Visible then dots += 1 end end
		check(dots == 1 and countPart("TurretCell") == 36 and countPart("TelegraphCell") > 0,
			("client wiring: live snapshot -> 1 minimap hero dot, 36 turret aura cells and %d RUBIT telegraph/dash cells"):format(countPart("TelegraphCell")))

		-- swing + events through the client pipeline
		fire(snapshot({ t = 10.1, actors = { row({ x = 4, z = -3, swing = 0.15 }) } }))
		tick(2)
		check(countPart("SkillCell") > 0, "client wiring: a swing snapshot fires the per-hero basic attack VFX through SkillVfx.update")
		fire(snapshot({ t = 10.2, charge = 100, actors = { row({ x = 4, z = -3 }), row({ id = 2, team = -1, role = "LUMI", x = 6, z = -3 }) },
			events = { { i = 1, k = "ult", target = 1, x = 4, z = -3, n = 0, team = -1, src = 1 } } }))
		tick(2)
		check(countPart("SkillCell") > 0 and countPart("TelegraphCell") > 4, "client wiring: an ult event + full charge spawns the golden crescent burst and expands the minimap-free gold telegraph ring")
		fire(snapshot({ epoch = 2, t = 0, mode = "lobby", actors = {} }))
		tick(2)
		check(countPart("SkillCell") == 0 and countPart("TelegraphCell") == 0 and countPart("TurretCell") == 0, "client wiring: returning to the lobby hides every SkillVfx pool cell")
	end)
	if not ok then check(false, "client wiring block errored: " .. tostring(err)) end
end

--============================================================ 7) deterministic pure-bot 3v3 with the v5 event stream
do
	local ok, err = pcall(function()
		local function runMatch()
			local s = Siege.new()
			assert(Siege.claim(s, 77777, "RUBIT"))
			Siege.release(s, 77777)
			local lastPhase, phaseAt = nil, {}
			local path, still, maxStill, minX, maxX, prev = {}, {}, {}, {}, {}, {}
			local pathTot, stillTot, koTot, oob, monotonic = 0, 0, 0, 0, true
			for _, a in ipairs(s.actors) do path[a.id], still[a.id], maxStill[a.id], minX[a.id], maxX[a.id] = 0, 0, 0, math.huge, -math.huge end
			local prevC = { [-1] = s.cores[-1], [1] = s.cores[1] }
			local seenEvent = 0
			local evKinds, srcBad, v5Events, maxEvents = {}, 0, 0, 0
			local actorIds = {}
			for _, a in ipairs(s.actors) do actorIds[a.id] = true end
			local function drain()
				for _, e in ipairs(s.events) do
					if e.i > seenEvent then
						seenEvent = e.i
						evKinds[e.k] = (evKinds[e.k] or 0) + 1
						if e.k == "hero" or e.k == "heal" or e.k == "core" or e.k == "skill" or e.k == "ult" or e.k == "dash" then
							if type(e.src) ~= "number" then srcBad += 1 end
							if e.k == "skill" or e.k == "ult" or e.k == "dash" then v5Events += 1 end
						end
						if not finite(e.x) or not finite(e.z) or not finite(e.n or 0) then srcBad += 1 end
					end
				end
				if #s.events > maxEvents then maxEvents = #s.events end
			end
			for _ = 1, math.floor(400 * 30) do
				for _, a in ipairs(s.actors) do if a.hp > 0 then prev[a.id] = { a.x, a.z } end end
				Siege.step(s, 1 / 30, false)
				drain()
				for _, a in ipairs(s.actors) do
					if a.hp > 0 and prev[a.id] then
						local d = math.sqrt((a.x - prev[a.id][1]) ^ 2 + (a.z - prev[a.id][2]) ^ 2)
						path[a.id] += d
						if d < 0.01 then still[a.id] += 1 / 30 else still[a.id] = 0 end
						if still[a.id] > maxStill[a.id] then maxStill[a.id] = still[a.id] end
						if a.x < minX[a.id] then minX[a.id] = a.x end
						if a.x > maxX[a.id] then maxX[a.id] = a.x end
					end
					if math.abs(a.x) > 69.0001 or math.abs(a.z) > 37.0001 or a.hp < 0 or a.hp > a.max then oob += 1 end
				end
				if s.cores[-1] > prevC[-1] or s.cores[1] > prevC[1] then monotonic = false end
				prevC[-1], prevC[1] = s.cores[-1], s.cores[1]
				local ph = LP.phaseFor(math.max(0, s.rules.duration - s.t), s.rules.duration, s.ot)
				if ph ~= lastPhase then phaseAt[ph] = s.t; lastPhase = ph end
				if s.done then break end
			end
			for _, a in ipairs(s.actors) do
				pathTot += path[a.id]
				if still[a.id] > stillTot then stillTot = still[a.id] end
				koTot += a.stats.ko
			end
			return { s = s, phaseAt = phaseAt, path = path, maxStill = maxStill, minX = minX, maxX = maxX, pathTot = pathTot, still = stillTot, koTot = koTot, oob = oob, monotonic = monotonic, evKinds = evKinds, srcBad = srcBad, v5Events = v5Events, maxEvents = maxEvents }
		end
		local r1 = runMatch()
		local r2 = runMatch()
		local s = r1.s
		print(("  pure-bot 3v3 v5: %.1fs winner %s (%s) · captures %d:%d · core %d:%d · events skill %d / ult %d / dash %d / hero %d · KOs %d"):format(
			s.t, tostring(s.winner), tostring(s.reason), s.captures[-1], s.captures[1], s.cores[-1], s.cores[1],
			r1.evKinds.skill or 0, r1.evKinds.ult or 0, r1.evKinds.dash or 0, r1.evKinds.hero or 0, r1.koTot))
		check(s.done and s.winner ~= nil and s.reason == "time" and s.t >= 300 and s.t <= 361, ("bot match v5: pure-bot 3v3 finishes at %.1fs (time limit)"):format(s.t))
		check(s.captures[-1] >= 1 and s.captures[1] >= 1 and s.captures[-1] + s.captures[1] >= 5 and s.cores[-1] < 2100 and s.cores[1] < 2100 and r1.monotonic,
			("bot match v5: %d:%d captures, both cores damaged (%d / %d), coreHP monotonic"):format(s.captures[-1], s.captures[1], s.cores[-1], s.cores[1]))
		local stuck, crossed = 0, true
		for _, a in ipairs(s.actors) do
			if r1.path[a.id] < 1500 or r1.maxStill[a.id] > 24 then stuck += 1 end
			if not (r1.minX[a.id] < -20 and r1.maxX[a.id] > 20) then crossed = false end
		end
		check(stuck == 0 and crossed and r1.koTot >= 6 and r1.oob == 0, ("bot match v5: zero stuck bots (longest still %.1fs), zero out-of-bounds ticks, %d KOs"):format(r1.still, r1.koTot))
		check((r1.evKinds.skill or 0) > 20 and (r1.evKinds.ult or 0) > 5 and (r1.evKinds.dash or 0) > 20 and (r1.evKinds.hero or 0) > 50,
			("bot match v5: snapshot event stream carries the v5 skill feed — %d skill, %d ult, %d dash, %d hero, %d heal events"):format(r1.evKinds.skill or 0, r1.evKinds.ult or 0, r1.evKinds.dash or 0, r1.evKinds.hero or 0, r1.evKinds.heal or 0))
		check(r1.srcBad == 0 and r1.v5Events == (r1.evKinds.skill or 0) + (r1.evKinds.ult or 0) + (r1.evKinds.dash or 0) and r1.maxEvents <= 40,
			"bot match v5: every hero/heal/core/skill/ult/dash event carries a finite src attacker id and finite x/z/n; the event window never exceeds 40")
		check(r2.s.winner == s.winner and r2.s.captures[-1] == s.captures[-1] and r2.s.captures[1] == s.captures[1] and r2.s.cores[-1] == s.cores[-1] and r2.s.cores[1] == s.cores[1] and near(r2.s.t, s.t, 0.001)
			and (r2.evKinds.skill or 0) == (r1.evKinds.skill or 0) and (r2.evKinds.ult or 0) == (r1.evKinds.ult or 0),
			"bot match v5: deterministic — a second run repeats winner, captures, coreHP, finish time and the v5 skill/ult event counts")
		local ru = Siege.rules
		check(ru.coreHP == 2100 and ru.hold == 6 and ru.breach == 20 and ru.respawn == 7 and ru.duration == 360 and ru.overtime == 60 and ru.xMax == 69 and ru.zMax == 37,
			"bot match v5: FlagSiege 0.5 rules untouched (coreHP 2100, 6s hold, 20s breach, 7s respawn, 6min + 60s overtime, |x|<=69 |z|<=37)")
	end)
	if not ok then check(false, "bot match v5 block errored: " .. tostring(err)) end
end

local passed, failed = 0, 0
for _, r in ipairs(results) do
	if r.ok then passed += 1; print("PASS " .. r.name)
	else failed += 1; print("FAIL " .. r.name) end
end
print(("PASS %d / %d v5 skill checks"):format(passed, passed + failed))
assert(failed == 0, failed .. " v5 checks failed")
