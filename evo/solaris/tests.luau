local M = require("./src/Match")
local function tick(s, n, x, z, held)
	for _ = 1, math.ceil(n * 30) do
		M.step(s, 1 / 30, x or 0, z or 0, held or false)
	end
end
local function run(s, x, z)
	for _ = 1, 520 do
		local dx, dz = x - s.p.x, z - s.p.z
		if dx ^ 2 + dz ^ 2 < 1 then
			return
		end
		M.step(s, 1 / 30, dx, dz, false)
	end
	error("Travel failed")
end
for _, d in { 180, 600 } do
	local s = M.new(d)
	assert(#s.goals == 10 and #s.mobs == 12)
	M.act(s, "R", 0, 0)
	assert(s.ult == 0)
	M.act(s, "E", 0, 0)
	assert(not s.trap)
	run(s, -77, -15)
	tick(s, 2, 0, 0, true)
	assert(s.lv == 2 and s.energy == 8)
	run(s, -44, -17)
	tick(s, 3, 0, 0, true)
	assert(s.lv == 3)
	run(s, -44, 17)
	M.act(s, "E", 0, 0)
	tick(s, 2, 0, 0, true)
	run(s, -77, 15)
	tick(s, 2, 0, 0, true)
	assert(s.lv >= 5 and s.cap == 40)
	run(s, 34, 40)
	M.act(s, "F", 0, 0)
	tick(s, 1.6)
	assert(s.blue > 0 and s.energy == 0)
	for _, m in s.mobs do
		if not m.boss and m.hx > 0 and m ~= s.bot then
			run(s, m.x, m.z)
			tick(s, 2, 0, 0, true)
		end
	end
	assert(s.lv >= 9 and s.cap == 50)
	M.act(s, "R", 0, 0)
	assert(s.ult == s.t + 8 and s.cd.R == s.t + 45)
	M.act(s, "B", 0, 0)
	tick(s, 3.2)
	assert(s.p.x == -96)
	tick(s, 8)
	assert(s.t > s.ult)
	M.act(s, "Q", 1, 0)
	assert(s.p.x == -78)
	M.act(s, "Q", 1, 0)
	assert(s.p.x == -78)
	tick(s, d)
	assert(s.done and s.orange > 0 and s.left == 0)
	print("PASS real movement / hunting / scoring / evolution / recall / bot / timeout", d, s.blue, s.orange, s.kills)
end
local s = M.new(600)
tick(s, 181)
assert(M.alive(s, s.mobs[9]) and M.alive(s, s.mobs[10]))
tick(s, 300)
assert(not M.alive(s, s.mobs[9]) and M.alive(s, s.mobs[11]))
s.p.x = 0
s.p.z = 0
tick(s, 19)
assert(s.p.hp == 0)
tick(s, 5)
assert(s.p.hp > 0 and s.p.x == -96)
tick(s, 40)
s.energy = 40
s.p.x = 34
s.p.z = -40
M.act(s, "F", 0, 0)
tick(s, 0.2, 1)
assert(not s.channel)
M.act(s, "F", 0, 0)
tick(s, 2)
assert(s.blue == 80)
local g = M.goal(s, s.p, 1)
assert(g.x == 70)
print("PASS boss windows / respawn / cancellation / 2x / goal unlock")
