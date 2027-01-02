-- EVO v5 HeroAnim — shared kinetic hero animation math for all three FlagSiege heroes.
--
-- Pure numbers only (no Roblox datatypes, no Instance access) so the Lune test suite and the
-- software 3D showcase renderer evaluate the exact same pose function as the Roblox client
-- (SiegeClient builds CFrame.lookAt(pos, pos + facing) * C(0, 0, pose.z) * CFrame.Angles(pose.pitch,
-- pose.yaw, pose.roll) and scales the model by (pose.sx, pose.sy, pose.sz); RUBIT's nine Blender
-- mesh groups get pose.limb angles through RubitVisual.pose, BASTION/LUMI transform as whole
-- MeshParts because they are single baked Blender meshes).
--
-- Clips (seconds):
--   idle     breathing bob (RUBIT/BASTION) or wing hover (LUMI), ear / scarf sway
--   run      stride bounce + forward lean + turn banking (lean into the curve)
--   swing    attack wind-up (squash back) -> lunge + stretch + twist -> recover
--   dash     sharp forward lean + body stretch (used with SkillVfx dash afterimages)
--   hit      recoil tilt back + squash (hit flash)
--   dead     death sink + sideways roll (then the client removes the model)
--   rise     respawn rise from below with a stretch pop
--   ult      awakened poise lift + gentle spin (paired with the per-hero ultimate burst)
--   cast     E skill poise lift (plant and channel)
local HeroAnim = {}
HeroAnim.VERSION = "5.0"
HeroAnim.ROLES = { "RUBIT", "BASTION", "LUMI" }
HeroAnim.TIMING = { swing = 0.17, swingLong = 0.20, dash = 0.30, hit = 0.16, death = 0.55, rise = 0.46, cast = 0.34 }
HeroAnim.POSE_KEYS = { "y", "z", "pitch", "yaw", "roll", "sx", "sy", "sz" }

-- Per-role motion identity: RUBIT is a springy, high-frequency rabbit; BASTION a slow heavy golem
-- with a grounded stomp; LUMI a hovering light bird that glides on wing flutter.
HeroAnim.STYLE = {
	RUBIT = {
		bobAmp = 0.085, bobHz = 1.3, hover = 0,
		hop = 0.34, strideHz = 1.85, strideAmp = 0.46,
		runLean = 0.30, bank = 0.26,
		windupLean = -0.24, strikeLean = 0.40, lunge = 0.95, twist = 0.55,
		stretch = 0.14, squash = 0.82, dashLean = 0.62, dashStretch = 0.22,
		hitLean = -0.34, hitRoll = 0.18, ultLift = 0.26, ultSpin = 2.8,
		deathRoll = 1.15, deathPitch = 0.55, riseStretch = 0.20, ear = 0.20,
	},
	BASTION = {
		bobAmp = 0.045, bobHz = 0.8, hover = 0,
		hop = 0.30, strideHz = 1.10, strideAmp = 0.18,
		runLean = 0.13, bank = 0.08,
		windupLean = -0.20, strikeLean = 0.34, lunge = 0.80, twist = 0.22,
		stretch = 0.10, squash = 0.78, dashLean = 0.36, dashStretch = 0.10,
		hitLean = -0.22, hitRoll = 0.10, ultLift = 0.22, ultSpin = 0.9,
		deathRoll = 0.95, deathPitch = 0.48, riseStretch = 0.16, ear = 0,
	},
	LUMI = {
		bobAmp = 0.14, bobHz = 1.0, hover = 0.62,
		hop = 0, strideHz = 1.30, strideAmp = 0,
		runLean = 0.20, bank = 0.30,
		windupLean = -0.18, strikeLean = 0.26, lunge = 0.35, twist = 0.18,
		stretch = 0.12, squash = 0.84, dashLean = 0.46, dashStretch = 0.16,
		hitLean = -0.28, hitRoll = 0.16, ultLift = 0.45, ultSpin = 1.6,
		deathRoll = 0.85, deathPitch = 0.40, riseStretch = 0.18, ear = 0,
		glide = 1,
	},
}

local TAU = math.pi * 2
local function clamp(x, a, b)
	if x < a then return a elseif x > b then return b end
	return x
end
local function finite(x)
	return type(x) == "number" and x == x and math.abs(x) < 1e6
end

-- Pure: (role, t, state) -> pose table.
-- state = { moving, speed (0..1), turn (rad/s, + = turning right), swing (remaining seconds of the
-- server swing window 0..0.20), swingSide (+1/-1), dashAge, hitAge, hitSide, deadAge, riseAge,
-- castAge, ult (bool) }. Every field is optional and clamped; junk input yields a neutral idle pose.
function HeroAnim.pose(role, t, state)
	local st = HeroAnim.STYLE[role] or HeroAnim.STYLE.RUBIT
	state = type(state) == "table" and state or {}
	local time = finite(t) and t or 0
	local moving = state.moving == true
	local speed = finite(state.speed) and clamp(state.speed, 0, 1) or (moving and 1 or 0)
	if moving and speed <= 0 then speed = 0.6 end
	local turn = finite(state.turn) and clamp(state.turn, -2.2, 2.2) or 0

	-- attack swing: p goes 0 (wind-up start) -> 1 (recovered)
	local swing = finite(state.swing) and clamp(state.swing, 0, 0.24) or 0
	local p = 1 - clamp(swing / HeroAnim.TIMING.swingLong, 0, 1)
	local swinging = swing > 0.001
	local windup = swinging and math.sin(math.pi * clamp(p / 0.36, 0, 1)) or 0
	local strike = swinging and math.sin(math.pi * clamp((p - 0.20) / 0.64, 0, 1)) or 0
	local swingSide = state.swingSide == -1 and -1 or 1

	local dashAge = finite(state.dashAge) and state.dashAge or nil
	local dash = 0
	if dashAge and dashAge >= 0 and dashAge < HeroAnim.TIMING.dash then
		local e = 1 - clamp(dashAge / HeroAnim.TIMING.dash, 0, 1)
		dash = e * e * (0.55 + 0.45 * e)
	end
	local hitAge = finite(state.hitAge) and state.hitAge or nil
	local hit = 0
	if hitAge and hitAge >= 0 and hitAge < HeroAnim.TIMING.hit then
		local e = 1 - clamp(hitAge / HeroAnim.TIMING.hit, 0, 1)
		hit = e * (0.6 + 0.4 * e)
	end
	local hitSide = state.hitSide == -1 and -1 or 1
	local deadAge = finite(state.deadAge) and state.deadAge or nil
	local dead = 0
	if deadAge and deadAge >= 0 then
		local k = clamp(deadAge / HeroAnim.TIMING.death, 0, 1)
		dead = k * k * (3 - 2 * k)
	end
	local riseAge = finite(state.riseAge) and state.riseAge or nil
	local rise, risePop = 1, 0
	if riseAge and riseAge >= 0 and riseAge < HeroAnim.TIMING.rise then
		local k = clamp(riseAge / HeroAnim.TIMING.rise, 0, 1)
		rise = 1 - (1 - k) ^ 3
		risePop = math.sin(math.pi * k)
	end
	local castAge = finite(state.castAge) and state.castAge or nil
	local cast = 0
	if castAge and castAge >= 0 and castAge < HeroAnim.TIMING.cast then
		cast = math.sin(math.pi * clamp(castAge / HeroAnim.TIMING.cast, 0, 1))
	end
	local alive = dead <= 0.001
	local ult = state.ult == true and alive

	-- idle breathing / hover
	local breathe = math.sin(time * st.bobHz * TAU) * st.bobAmp * (1 - 0.55 * speed)
	local hover = st.hover
	if hover > 0 then hover = hover + math.sin(time * 2.3) * 0.05 end
	-- locomotion: stride bounce, lean, bank into turns
	local stride = moving and math.sin(time * st.strideHz * TAU) or 0
	local bounce = math.abs(stride) * st.hop * speed
	local lean = st.runLean * speed + st.windupLean * windup + st.strikeLean * strike + st.dashLean * dash + st.hitLean * hit
	local bank = clamp(turn * 0.55, -1, 1) * st.bank * (0.35 + 0.65 * speed)
	local fwd = st.lunge * (strike - 0.35 * windup) + 0.30 * dash
	local twist = st.twist * strike * swingSide
	local ultLift = ult and (st.ultLift + 0.06 * math.sin(time * 6.0)) or 0
	local ultYaw = ult and math.sin(time * st.ultSpin) * 0.12 or 0

	local sink = -1.15 * dead
	local riseY = -0.85 * (1 - rise)
	local y = breathe + hover + bounce + 0.10 * cast + ultLift + sink + riseY
	local pitch = lean + st.deathPitch * dead
	local roll = bank + st.hitRoll * hit * hitSide + st.deathRoll * dead * hitSide
	if st.glide then
		roll = roll + st.glide * math.sin(time * 7.5) * (0.045 + 0.03 * speed)
		twist = twist + st.glide * math.sin(time * 2.1) * 0.04
	end
	local yaw = twist + ultYaw

	-- squash / stretch: wind-up squashes, strike stretches tall, hit compresses, dash elongates
	local sy = 1 + st.stretch * strike - (1 - st.squash) * windup - 0.09 * hit + st.dashStretch * dash + st.riseStretch * risePop - 0.14 * dead
	local sxz = 1 - 0.55 * (sy - 1)

	local pose = {
		role = role, t = time,
		y = y, z = -fwd, pitch = pitch, yaw = yaw, roll = roll,
		sx = sxz, sy = sy, sz = sxz,
		stride = stride, windup = windup, strike = strike, dash = dash, hit = hit,
		dead = dead, rise = rise, ult = ult and 1 or 0, cast = cast, moving = moving,
	}

	-- RUBIT limb angles for RubitVisual.pose (nine Blender mesh groups: ears, arms, feet, scarf, body).
	if role == "RUBIT" then
		local phase = time * st.strideHz * TAU
		local step = moving and math.sin(phase) * st.strideAmp * (0.4 + 0.6 * speed) or 0
		local idle4 = math.sin(time * 4) * 0.046
		local earBase = idle4 + 0.20 * strike + 0.12 * windup + 0.24 * dash + 0.16 * hit - 0.10 * dead
		local earSwing = moving and math.sin(phase + 0.76) * 0.15 * speed or 0
		local earL = earBase - earSwing
		local earR = earBase + earSwing
		local earRollL = math.sin(time * 5 - 1) * 0.055 - 0.05 * bank
		local earRollR = math.sin(time * 5 + 1) * 0.055 - 0.05 * bank
		local armL = -step - 0.66 * strike + 0.30 * windup + 0.20 * dash
		local armR = step - 0.38 * strike + 0.45 * windup + 0.20 * dash
		local armRollL = -0.10 * strike - 0.06 * windup
		local armRollR = 0.10 * strike + 0.06 * windup
		local footL = step
		local footR = -step
		local scarfBase = math.sin(time * (moving and 9 or 4)) * 0.16 * 0.75 + 0.13 * strike + 0.35 * dash + 0.16 * speed
		pose.limb = {
			earL = earL, earR = earR, earRollL = earRollL, earRollR = earRollR,
			armL = armL, armR = armR, armRollL = armRollL, armRollR = armRollR,
			footL = footL, footR = footR,
			scarfL = scarfBase, scarfR = scarfBase,
			scarfRollL = math.sin(time * 5 - 1) * 0.07, scarfRollR = math.sin(time * 5 + 1) * 0.07,
		}
	end
	return pose
end

-- Convenience for clients: the horizontal magnitude of a pose offset (used by tests / debug HUD).
function HeroAnim.magnitude(pose)
	if type(pose) ~= "table" then return 0 end
	return math.abs(pose.y or 0) + math.abs(pose.z or 0)
end

return HeroAnim
