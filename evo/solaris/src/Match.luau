-- Engine-independent, local solo simulation. Coordinates are arena studs (X,Z).
local M = {}
local sqrt, abs, max, min = math.sqrt, math.abs, math.max, math.min
local function distance(a, b)
	return sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
end
M.distance = distance
local function move(a, x, z, length)
	local dx, dz = x - a.x, z - a.z
	local d = sqrt(dx * dx + dz * dz)
	if d < 0.001 then
		return
	end
	a.fx, a.fz = dx / d, dz / d
	a.x += a.fx * min(length, d)
	a.z += a.fz * min(length, d)
end
local function clamp(a)
	a.x = math.clamp(a.x, -108, 108)
	a.z = math.clamp(a.z, -54, 54)
	local n = max(0, abs(a.x) + abs(a.z) - 137)
	a.x -= math.sign(a.x) * n * 0.5
	a.z -= math.sign(a.z) * n * 0.5
 local dx=max(0,abs(a.x)-64)
 local r=sqrt(dx*dx+a.z*a.z)
 if r>54 then
  a.x=math.sign(a.x)*(64+dx*54/r)
  a.z=a.z*54/r
 end
end
local function note(s, msg)
	s.msg = msg
	s.untilMsg = s.t + 2.3
end
local function fx(s, a, r, k)
	table.insert(s.effects, { x = a.x, z = a.z, r = r, k = k })
end
local function mob(s, name, x, z, hp, xp, points, hit, first)
	table.insert(s.mobs, {
		name = name,
		x = x,
		z = z,
		hx = x,
		hz = z,
		hp = hp,
		max = hp,
		xp = xp,
		points = points,
		hit = hit,
		spawn = first or 0,
		nextHit = 0,
		root = 0,
		fx = -1,
		fz = 0,
		boss = first ~= nil,
	})
end
function M.new(seconds)
	local s = {
		duration = seconds,
		t = 0,
		left = seconds,
		rate = 600 / seconds,
		blue = 0,
		orange = 0,
		kills = 0,
		p = { x = -96, z = 0, fx = 1, fz = 0, hp = 1100, max = 1100 },
		lv = 1,
		xp = 0,
		energy = 0,
		cap = 30,
		mobs = {},
		goals = {},
		effects = {},
		heal = {},
		cd = { A = 0, Q = 0, E = 0, R = 0 },
		buff = {},
		trap = nil,
		ult = 0,
		combo = 0,
		dead = 0,
		channel = nil,
		progress = 0,
		msg = "",
		untilMsg = 0,
		botRound = 0,
	}
	for _, side in { -1, 1 } do
		for _, lane in { -1, 1 } do
			for i, x in { 34, 70 } do
				table.insert(s.goals, { x = side * x, z = lane * 40, side = side, need = i == 1 and 80 or 100, id = i })
			end
			table.insert(s.heal, { x = side * 24, z = lane * 30, ready = 0 })
		end
		table.insert(s.goals, { x = side * 98, z = 0, side = side, need = math.huge, id = 3 })
		mob(s, "PIP", side * 77, -15, 260, 110, 8, 16)
		mob(s, "ZIPP", side * 77, 15, 320, 125, 9, 20)
		mob(s, "ROLLY", side * 44, -17, 470, 155, 12, 26)
		mob(s, "PRIZ", side * 44, 17, 440, 170, 12, 27)
	end
	mob(s, "LUMION", 0, -46, 1800, 240, 22, 48, 180 / s.rate)
	mob(s, "TERRAGON", 0, 46, 2100, 260, 25, 44, 180 / s.rate)
	mob(s, "SOLARION", 0, 0, 4800, 450, 45, 78, 480 / s.rate)
	mob(s, "BOT", 96, 0, 660, 140, 15, 36, nil)
	s.bot = s.mobs[#s.mobs]
	s.bot.spawn = 10 / s.rate
	s.bot.lane = -1
	note(s, "가까운 몬스터에게 다가가 공격을 길게 누르세요")
	return s
end
function M.alive(s, m)
	return m.hp > 0 and s.t >= m.spawn
end
function M.open(s, g)
	if g.need <= 0 then
		return false
	end
	if g.id == 1 then
		return true
	end
	for _, v in s.goals do
		if v.side == g.side and v.id < g.id and v.need > 0 and (v.z == g.z or g.id == 3) then
			return false
		end
	end
	return true
end
function M.goal(s, a, side)
	local best, dist = nil, math.huge
	for _, g in s.goals do
		if g.side == side and M.open(s, g) and distance(a, g) < dist then
			best, dist = g, distance(a, g)
		end
	end
	return best, dist
end
local function score(s, g, n)
	local points = n * (s.left * s.rate <= 60 and 2 or 1)
	g.need -= points
	if g.side == 1 then
		s.blue += points
	else
		s.orange += points
	end
	fx(s, g, 10, "gold")
	note(s, (g.side == 1 and "우리 팀 +" or "상대 봇 +") .. points .. (g.need <= 0 and "  ·  링 해제!" or ""))
end
local function gain(s, m)
	s.kills += 1
	s.energy = min(s.cap, s.energy + m.points)
	s.xp += m.xp
	note(s, m.name .. "  +" .. m.xp .. " XP    +" .. m.points .. " 에너지")
	while s.lv < 15 and s.xp >= 100 do
		s.lv += 1
		s.xp -= 100
		s.p.max += 70
		s.p.hp = min(s.p.max, s.p.hp + 125)
		if s.lv == 3 then
			note(s, "Lv.3   그림자 덫 해금")
		end
		if s.lv == 5 or s.lv == 9 then
			s.cap += 10
			fx(s, s.p, 12, "gold")
			note(s, s.lv == 5 and "Lv.5   그림자 루빗 진화!" or "Lv.9   최종 진화 · 궁극기 해금!")
		end
	end
	if s.lv == 15 then
		s.xp = 100
	end
	s.buff[m.name] = s.t + (m.boss and 60 or 15)
	if m.name == "PIP" then
		s.p.hp = min(s.p.max, s.p.hp + s.p.max * 0.1)
	end
	if m.name == "SOLARION" then
		s.buff.SOLARION = s.t + 45
		s.shield = s.p.max * 0.35
	end
end
local function hurt(s, m, n)
	if not M.alive(s, m) then
		return
	end
	if (s.buff.LUMION or 0) > s.t then
		n *= 1.15
	end
	m.hp -= n
	m.flash = s.t + 0.12
	if m.hp <= 0 then
		gain(s, m)
		fx(s, m, 5, "gold")
		m.spawn = s.t + (m == s.bot and 12 or (m.boss and 120 or 45) / s.rate)
		if m.name == "SOLARION" or (m.boss and m.spawn >= 480 / s.rate) then
			m.spawn = math.huge
		end
		m.x, m.z, m.hp = m.hx, m.hz, m.max
		m.root = 0
		m.nextHit = m.spawn + 1
		m.wait = nil
		if m == s.bot then
			m.lane = -m.lane
		end
	end
end
function M.target(s, range)
	local best, d = nil, range
	for _, m in s.mobs do
		if M.alive(s, m) and distance(m, s.p) <= d then
			best = m
			d = distance(m, s.p)
		end
	end
	return best
end
local function area(s, a, r, n)
	for _, m in s.mobs do
		if M.alive(s, m) and distance(a, m) <= r then
			hurt(s, m, n)
		end
	end
end
function M.act(s, key, dx, dz)
	if s.done or s.t < s.dead then
		return
	end
	local p, t = s.p, s.t
	if key == "B" or key == "F" then
		if s.channel then
			s.channel = nil
			return
		end
		local g, d = M.goal(s, p, 1)
		if key == "F" and (s.energy == 0 or d > 8) then
			note(s, "에너지를 모은 뒤 열린 주황 링 안에서 득점하세요")
			return
		end
		s.channel = key
		s.start = t
		s.goal = g
		s.progress = 0
		s.length = key == "B" and 3 or ((s.buff.SOLARION or 0) > t and 0.8 or 1.5)
		return
	end
	if not s.cd[key] or t < s.cd[key] then
		return
	end
	s.channel = nil
	local power = 64 + s.lv * 9
	local cd = (s.left * s.rate <= 60 and 0.8 or 1) * ((s.buff.PRIZ or 0) > t and 0.85 or 1)
	if key == "A" then
		local m = M.target(s, t < s.ult and 16 or 12)
		if not m then
			return
		end
		move(p, m.x, m.z, 0)
		s.combo = (s.combo + 1) % 3
		s.cd.A = t + (t < s.ult and 0.32 or 0.45)
		p.swing = t + 0.16
		local n = power * (s.combo == 0 and 1.8 or 1) * (s.lv >= 5 and 1.15 or 1)
		fx(s, m, s.combo == 0 and 5 or 2.5, "hit")
		if t < s.ult or s.combo == 0 then
			area(s, m, 7, n)
		else
			hurt(s, m, n)
		end
	elseif key == "Q" then
		local len = sqrt(dx * dx + dz * dz)
		if len < 0.1 then
			dx, dz = p.fx, p.fz
		else
			dx /= len
			dz /= len
		end
		local x, z = p.x, p.z
		move(p, x + dx * 18, z + dz * 18, 18)
		clamp(p)
		for _, m in s.mobs do
			local u = math.clamp((m.x - x) * dx + (m.z - z) * dz, 0, distance({ x = x, z = z }, p))
			if distance(m, { x = x + dx * u, z = z + dz * u }) < 7 then
				hurt(s, m, power * (s.lv >= 5 and 2.4 or 1.7))
			end
		end
		fx(s, p, 7, "dash")
		s.cd.Q = t + (s.lv >= 11 and 5 or 6) * cd
	elseif key == "E" and s.lv >= 3 then
		local m = M.target(s, 22) or p
		s.trap = { x = m.x, z = m.z, expires = t + 6 }
		s.cd.E = t + (s.lv >= 13 and 7 or 9) * cd
	elseif key == "R" and s.lv >= 9 then
		s.ult = t + 8
		s.cd.R = t + 45 * (s.left * s.rate <= 60 and 0.8 or 1)
		fx(s, p, 16, "hit")
		note(s, "악몽의 지배자  ·  8초 각성")
	end
end
local function take(s, m)
	local p = s.p
	local n = m.hit * ((s.buff.TERRAGON or 0) > s.t and 0.8 or 1) * ((s.buff.ROLLY or 0) > s.t and 0.8 or 1)
	local block = min(s.shield or 0, n)
	s.shield = (s.shield or 0) - block
	p.hp -= n - block
	if s.channel then
		s.channel = nil
		note(s, "피격으로 중단")
	end
	if p.hp <= 0 then
		s.dead = s.t + 4
		s.energy = math.floor(s.energy / 2)
		p.hp = 0
		s.ult = 0
		s.trap = nil
	end
end
local function botMove(s, b, dt)
	local g
	for _, v in s.goals do
		if v.side == -1 and M.open(s, v) and (v.z == b.lane * 40 or v.id == 3) then
			g = v
			break
		end
	end
	if not g then
		b.lane = -b.lane
		return
	end
	if b.root > s.t then
		b.wait = nil
		return
	end
	if distance(b, g) < 6 then
		b.wait = b.wait or s.t + 3
		if s.t >= b.wait then
			score(s, g, 18)
			b.wait = nil
			b.x, b.z = 96, 0
			b.lane = -b.lane
			b.spawn = s.t + 13 / s.rate
		end
	elseif b.x > 78 then
		move(b, 76, 40 * b.lane, dt * 7 * s.rate)
	else
		move(b, g.x, g.z, dt * 7 * s.rate)
	end
end
function M.step(s, dt, dx, dz, held)
	if s.done then
		return
	end
	s.t += dt
	s.left = max(0, s.duration - s.t)
	if s.left == 0 then
		s.done = true
		return
	end
	local t, p = s.t, s.p
	if t >= s.dead and p.hp <= 0 then
		p.x, p.z, p.hp = -96, 0, p.max
	end
	if t >= (s.buff.SOLARION or 0) then
		s.shield = 0
	end
	if p.hp > 0 then
		local speed = 19 * (t < s.ult and 1.25 or 1) * ((s.buff.ZIPP or 0) > t and 1.2 or 1)
		if dx * dx + dz * dz > 0.01 then
			s.channel = nil
			move(p, p.x + dx * 100, p.z + dz * 100, speed * dt)
			clamp(p)
		end
		if held and not s.channel then
			M.act(s, "A", dx, dz)
		end
		if s.channel then
			s.progress = (t - s.start) / s.length
			if s.progress >= 1 then
				if s.channel == "B" then
					p.x, p.z = -96, 0
				else
					score(s, s.goal, s.energy)
					s.energy = 0
				end
				s.channel = nil
			end
		end
		if distance(p, { x = -98, z = 0 }) < 11 or (s.buff.TERRAGON or 0) > t then
			p.hp = min(p.max, p.hp + dt * (p.x < -87 and 350 or 12))
		end
		for _, h in s.heal do
			if t >= h.ready and p.hp < p.max and distance(p, h) < 5 then
				p.hp = min(p.max, p.hp + p.max * 0.2)
				h.ready = t + 25
				fx(s, p, 5, "heal")
			end
		end
	end
	for _, m in s.mobs do
		if m.boss and m.name ~= "SOLARION" and t >= 480 / s.rate then
			m.spawn = math.huge
		end
		if not M.alive(s, m) then
			continue
		end
		if s.trap and t >= s.trap.expires then
			s.trap = nil
		end
		if s.trap and distance(s.trap, m) < 7 then
			local trap = s.trap
			s.trap = nil
			fx(s, trap, 8, "hit")
			for _, a in s.mobs do
				if M.alive(s, a) and distance(a, trap) < 8 then
					a.root = t + 2
					hurt(s, a, (s.lv >= 7 and 3 or 2) * (60 + 9 * s.lv))
				end
			end
		end
		if not M.alive(s, m) then
			continue
		end
		if m == s.bot then
			botMove(s, m, dt)
		end
		if p.hp > 0 and M.alive(s, m) and t >= m.root and distance(m, p) < (m.boss and 20 or 13) and t >= m.nextHit then
			m.nextHit = t + 1.2
			take(s, m)
			fx(s, p, 3, "red")
		end
	end
end
return M
