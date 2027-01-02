-- EVO v5 Minimap — crisp top-left corner tactical minimap for FlagSiege.
--
-- Pure projection + snapshot marks (no Roblox datatypes) are shared with the Lune tests and the
-- software 3D showcase renderer; `Minimap.build(parent, R)` / `Minimap.update(handle, snapshot)`
-- draw it in the Roblox HUD as ~50 lightweight Frames (no TextLabels, no images, no assets).
-- Contents: 3 lanes (Mid + Top/Bot with their r13.6 corner arcs), the central river, the golden
-- Flag Altar, the 2 river boss pits (LUMION cyan / TERRAGON orange), the 2 team core bars
-- (HP fill), the flag marker and live hero / decoy dots (my hero ringed in gold).
-- Geometry mirrors BattlefieldMap: BOUNDS { x = 74, z = 41.5 }, PITS (6.5,-21.5) / (-6.5,21.5),
-- cores x = +-61, lanes |z| = 30.6, straight |x| <= 40, corner arcs r 13.6 around (+-40, +-17).
local Minimap = {}
Minimap.VERSION = "5.0"
Minimap.BOUNDS = { x = 74, z = 41.5 }
Minimap.W, Minimap.H = 100, 56
Minimap.POS = { x = 4, y = 6 }
Minimap.CORE_MAX = 2100
Minimap.FLAG_HOLD = 6
Minimap.MAX_DOTS = 12

Minimap.LANE = { z = 30.6, straightHalf = 40, cornerR = 13.6, cornerCZ = 17, midEnd = 52, arcEndX = 52.0, arcEndZ = 10.6 }
Minimap.RIVER = { half = 7.2, innerZ = 15.2, outerZ = 36.8 }
Minimap.PITS = {
	{ x = 6.5, z = -21.5, hex = "2CD7E8", boss = "LUMION" },
	{ x = -6.5, z = 21.5, hex = "FF8A3D", boss = "TERRAGON" },
}
Minimap.CORES = {
	{ team = -1, x = -61, hex = "4EE6FF" },
	{ team = 1, x = 61, hex = "FF8A62" },
}
Minimap.COLORS = {
	bg = "0E2233", stroke = "E8C15A", lane = "E7D2A8", laneMid = "F6E3B8",
	river = "4FD3F2", altar = "F0C14B", flagGold = "FFD45E", amber = "FFE066", white = "FFFFFF",
	barBg = "163245", coreBlue = "4EE6FF", coreAmber = "FF8A62", dead = "5C7A8C",
}

local function clamp(x, a, b)
	if x < a then return a elseif x > b then return b end
	return x
end

-- Pure: world (x, z) -> normalised minimap (u, v). u: x -74 (Blue) .. +74 (Amber); v: z -41.5 (north, top) .. +41.5 (south).
function Minimap.project(x, z)
	x, z = tonumber(x) or 0, tonumber(z) or 0
	return (x + Minimap.BOUNDS.x) / (2 * Minimap.BOUNDS.x), (z + Minimap.BOUNDS.z) / (2 * Minimap.BOUNDS.z)
end

-- Pure: inverse of project.
function Minimap.unproject(u, v)
	return (tonumber(u) or 0) * 2 * Minimap.BOUNDS.x - Minimap.BOUNDS.x, (tonumber(v) or 0) * 2 * Minimap.BOUNDS.z - Minimap.BOUNDS.z
end

-- Pure: normalised (u, v) -> pixel inside a w x h minimap.
function Minimap.px(u, v, w, h)
	return u * (w or Minimap.W), v * (h or Minimap.H)
end

-- Pure: the three lane polylines in world X/Z (same numbers as BattlefieldMap.laneSegments()).
function Minimap.lanePolylines()
	local L = Minimap.LANE
	local out = { { kind = "mid", pts = { { -L.midEnd, 0 }, { L.midEnd, 0 } } } }
	-- east corner arc point (x > 0) at sweep angle `deg` (+28 .. -90); z is mirrored by sz
	local function arcPt(deg, sz)
		local a = math.rad(deg)
		return L.straightHalf + L.cornerR * math.cos(a), sz * (L.cornerCZ - L.cornerR * math.sin(a))
	end
	for _, sz in ipairs({ -1, 1 }) do
		local pts = {}
		local steps = 5
		pts[#pts + 1] = { -L.arcEndX, sz * L.arcEndZ }
		for i = 1, steps do
			local x, z = arcPt(28 - 118 * i / steps, sz)
			pts[#pts + 1] = { -x, z }
		end
		pts[#pts + 1] = { L.straightHalf, sz * L.z }
		pts[#pts + 1] = { -L.straightHalf, sz * L.z }
		for i = steps - 1, 1, -1 do
			local x, z = arcPt(28 - 118 * i / steps, sz)
			pts[#pts + 1] = { x, z }
		end
		pts[#pts + 1] = { L.arcEndX, sz * L.arcEndZ }
		out[#out + 1] = { kind = sz < 0 and "top" or "bot", pts = pts }
	end
	return out
end

-- Pure: snapshot -> marks for the minimap (heroes, decoys, cores, flag).
function Minimap.sample(snap)
	snap = type(snap) == "table" and snap or {}
	local out = { heroes = {}, decoys = {}, cores = {} }
	for _, a in ipairs(type(snap.actors) == "table" and snap.actors or {}) do
		if type(a) == "table" and (a.hp or 0) > 0 then
			local u, v = Minimap.project(a.x, a.z)
			out.heroes[#out.heroes + 1] = {
				id = a.id, team = a.team or 0, role = a.role, bot = a.bot == true, me = a.id == snap.me,
				u = clamp(u, 0, 1), v = clamp(v, 0, 1), hp = clamp((a.hp or 0) / math.max(1, a.max or 1), 0, 1),
			}
		end
	end
	for _, d in ipairs(type(snap.decoys) == "table" and snap.decoys or {}) do
		if type(d) == "table" then
			local u, v = Minimap.project(d.x, d.z)
			out.decoys[#out.decoys + 1] = { id = d.id, team = d.team or 0, owner = d.owner, u = clamp(u, 0, 1), v = clamp(v, 0, 1) }
		end
	end
	local maxHP = Minimap.CORE_MAX
	out.cores[1] = { team = -1, hex = Minimap.COLORS.coreBlue, frac = clamp((tonumber(snap.blue) or maxHP) / maxHP, 0, 1) }
	out.cores[2] = { team = 1, hex = Minimap.COLORS.coreAmber, frac = clamp((tonumber(snap.amber) or maxHP) / maxHP, 0, 1) }
	local flag = type(snap.flag) == "table" and snap.flag or {}
	local open = tonumber(snap.open) or 0
	local flagTeam = (flag.team == -1 or flag.team == 1) and flag.team or 0
	local hex, kind
	if open ~= 0 then
		local team = flagTeam ~= 0 and flagTeam or -open
		hex = Minimap.teamHex(team)
		kind = "breach"
	elseif flag.contested then
		hex = "FFA63D"
		kind = "contested"
	elseif (flag.p or 0) > 0 then
		hex = Minimap.teamHex(flagTeam)
		kind = "capturing"
	elseif (flag.ready or 0) > 0 then
		hex = "E8C15A"
		kind = "waiting"
	else
		hex = Minimap.COLORS.flagGold
		kind = "neutral"
	end
	out.flag = { u = 0.5, v = 0.5, hex = hex, kind = kind, team = flag.team or 0, progress = clamp((flag.p or 0) / Minimap.FLAG_HOLD, 0, 1), contested = flag.contested == true }
	return out
end

-- Pure: flag / core colour helper reused by tests.
function Minimap.teamHex(team)
	if team == -1 then return Minimap.COLORS.coreBlue end
	if team == 1 then return Minimap.COLORS.coreAmber end
	return Minimap.COLORS.flagGold
end

--============================================================ Roblox GUI
local function buildGui(parent, R)
	local I, K, UDim2, UDim, V2 = R.Instance, R.Color3, R.UDim2, R.UDim, R.Vector2
	local W, H = Minimap.W, Minimap.H
	local function offset(x, y, w, h)
		return UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
	end
	local function frame(name, x, y, w, h, hex, alpha, par)
		local f = I.new("Frame")
		f.Name = name
		f.AnchorPoint = V2.new(0, 0)
		f.Position, f.Size = offset(x, y, w, h)
		f.BackgroundColor3 = K.fromHex(hex)
		f.BackgroundTransparency = alpha or 0
		f.BorderSizePixel = 0
		f.Parent = par
		return f
	end
	local root = frame("Minimap", Minimap.POS.x, Minimap.POS.y, W, H, Minimap.COLORS.bg, 0.14, parent)
	local corner = I.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = root
	local rim = I.new("UIStroke")
	rim.Color = K.fromHex(Minimap.COLORS.stroke)
	rim.Thickness = 1.6
	rim.Transparency = 0.08
	rim.Parent = root

	-- river bands (north / south of the Flag Altar island)
	local RV = Minimap.RIVER
	local ru0, ru1 = Minimap.project(-RV.half, 0)
	for _, sz in ipairs({ -1, 1 }) do
		local z0, z1 = sz * RV.innerZ, sz * RV.outerZ
		local _, v0 = Minimap.project(0, z0)
		local _, v1 = Minimap.project(0, z1)
		local y0, y1 = math.min(v0, v1) * H, math.max(v0, v1) * H
		frame("River", ru0 * W, y0, (ru1 - ru0) * W, y1 - y0, Minimap.COLORS.river, 0.42, root)
	end

	-- lanes: mid line + top/bot polylines (rotated thin Frames between projected points)
	local function polyline(kind, pts, thickness, hex, alpha)
		for i = 1, #pts - 1 do
			local u1, v1 = Minimap.project(pts[i][1], pts[i][2])
			local u2, v2 = Minimap.project(pts[i + 1][1], pts[i + 1][2])
			local x1, y1 = u1 * W, v1 * H
			local x2, y2 = u2 * W, v2 * H
			local dx, dy = x2 - x1, y2 - y1
			local len = math.sqrt(dx * dx + dy * dy)
			if len > 0.05 then
				local f = frame("Lane", 0, 0, len, thickness, hex, alpha, root)
				f.AnchorPoint = V2.new(0.5, 0.5)
				f.Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2)
				f.Rotation = math.deg(math.atan2(dy, dx))
			end
		end
	end
	for _, lane in ipairs(Minimap.lanePolylines()) do
		if lane.kind == "mid" then
			polyline(lane.kind, lane.pts, 1.6, Minimap.COLORS.laneMid, 0.32)
		else
			polyline(lane.kind, lane.pts, 1.25, Minimap.COLORS.lane, 0.46)
		end
	end

	-- Flag Altar
	local au, av = Minimap.project(0, 0)
	local ax, ay = au * W, av * H
	local altar = frame("Altar", ax - 6, ay - 6, 12, 12, Minimap.COLORS.altar, 0.55, root)
	altar.AnchorPoint = V2.new(0.5, 0.5)
	altar.Position = UDim2.fromOffset(ax, ay)
	local altarCorner = I.new("UICorner")
	altarCorner.CornerRadius = UDim.new(1, 0)
	altarCorner.Parent = altar

	-- boss pits
	local pits = {}
	for i, p in ipairs(Minimap.PITS) do
		local u, v = Minimap.project(p.x, p.z)
		local b = frame("Pit", 0, 0, 5, 5, p.hex, 0.05, root)
		b.AnchorPoint = V2.new(0.5, 0.5)
		b.Position = UDim2.fromOffset(u * W, v * H)
		b.Rotation = 45
		pits[i] = b
	end

	-- team core bars (HP fill anchored to the bottom of each bar)
	local cores = {}
	for _, c in ipairs(Minimap.CORES) do
		local u, v = Minimap.project(c.x, 0)
		local cx, cy = u * W, v * H
		local barH = 18
		local bgBar = frame("CoreBar", cx - 2.5, cy - barH / 2, 5, barH, Minimap.COLORS.barBg, 0.15, root)
		bgBar.AnchorPoint = V2.new(0, 0.5)
		bgBar.Position = UDim2.fromOffset(cx, cy)
		local fill = frame("CoreFill", cx, cy + barH / 2, 5, barH, c.hex, 0.05, root)
		fill.AnchorPoint = V2.new(0.5, 1)
		fill.Position = UDim2.fromOffset(cx, cy + barH / 2)
		cores[#cores + 1] = { fill = fill, frac = 1, hex = c.hex, barH = barH }
	end

	-- flag diamond at the altar centre
	local flag = frame("FlagMark", 0, 0, 6, 6, Minimap.COLORS.flagGold, 0.05, root)
	flag.AnchorPoint = V2.new(0.5, 0.5)
	flag.Position = UDim2.fromOffset(ax, ay)
	flag.Rotation = 45

	-- hero dots pool (6 heroes + up to 6 decoy slots)
	local dots = {}
	for i = 1, Minimap.MAX_DOTS do
		local d = frame("HeroDot", 0, 0, 5, 5, Minimap.COLORS.white, 0.05, root)
		d.AnchorPoint = V2.new(0.5, 0.5)
		d.Visible = false
		local c = I.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = d
		dots[i] = { dot = d, key = nil, ring = nil }
	end

	return { root = root, parent = parent, altar = altar, pits = pits, cores = cores, flag = flag, dots = dots, W = W, H = H, shown = 0 }
end

-- Snapshot -> GUI state. All writes are diffed so idle snapshots cost nothing.
function Minimap.update(h, snap, R)
	if not h then return end
	local K = R.Color3
	local W, H = h.W, h.H
	local s = Minimap.sample(snap)
	local n = 0
	local function placeDot(slot, alphaBg, hex, size, ringHex)
		n += 1
		local d = slot.dot
		local key = hex .. "|" .. tostring(size) .. "|" .. tostring(alphaBg) .. "|" .. tostring(ringHex)
		if slot.key ~= key then
			slot.key = key
			d.BackgroundColor3 = K.fromHex(hex)
			d.BackgroundTransparency = alphaBg
			d.Size = R.UDim2.fromOffset(size, size)
			if ringHex then
				if not slot.ring then
					local st = R.Instance.new("UIStroke")
					st.Parent = d
					slot.ring = st
				end
				slot.ring.Color = K.fromHex(ringHex)
				slot.ring.Thickness = 1.5
				slot.ring.Transparency = 0
			elseif slot.ring then
				slot.ring.Transparency = 1
			end
		end
		if not d.Visible then d.Visible = true end
	end
	for _, d in ipairs(s.decoys) do
		local slot = h.dots[n + 1]
		if not slot then break end
		placeDot(slot, 0.45, Minimap.teamHex(d.team), 4, nil)
		slot.dot.Position = R.UDim2.fromOffset(d.u * W, d.v * H)
	end
	for _, a in ipairs(s.heroes) do
		local slot = h.dots[n + 1]
		if not slot then break end
		local hex = Minimap.teamHex(a.team)
		if a.me then
			placeDot(slot, 0, Minimap.COLORS.white, 7, Minimap.COLORS.stroke)
			slot.dot.BackgroundColor3 = K.fromHex(hex)
		else
			placeDot(slot, 0.05, hex, 5, nil)
		end
		slot.dot.Position = R.UDim2.fromOffset(a.u * W, a.v * H)
	end
	for i = n + 1, #h.dots do
		local slot = h.dots[i]
		if slot.dot.Visible then slot.dot.Visible = false end
	end
	h.shown = n

	-- core HP bars
	for i, c in ipairs(h.cores) do
		local sc = s.cores[i]
		if sc then
			local frac = math.floor(sc.frac * 20 + 0.5) / 20
			if c.frac ~= frac then
				c.frac = frac
				c.fill.Size = R.UDim2.fromOffset(5, math.max(0.5, c.barH * frac))
			end
		end
	end

	-- flag marker colour by state
	local fk = s.flag.hex
	if h.flagKey ~= fk then
		h.flagKey = fk
		h.flag.BackgroundColor3 = K.fromHex(fk)
	end
	return s
end

function Minimap.build(parent, R)
	return buildGui(parent, R)
end

return Minimap
