--[[ ============================================================
  PalaceShared  (ModuleScript)
  붙여넣는 곳 : ReplicatedStorage → ModuleScript, 이름을 정확히 "PalaceShared"

  궁궐 신분상승 디펜스 V3 — 서버·클라이언트 공용 설정 한 곳.
    · 신분 5단계 (노비 → 양민 → 무관 → 대신 → 왕) 와 전용 스킬
    · 건물 6종 (주점·상점·대장간·병영·사격장·망루)
    · 아군 유닛 7종 (번개 변종 포함) · 적 10종 (분열 귀신·황금 도깨비 포함)
    · 5개 구역(정문·대광장·연못 누각·정전·뒷산 성곽) 건설 터 45곳 · 자원 노드 24곳
    · 적 진격로 4개(정문·동문·서문·북문) · 어좌 좌표 · 웨이브 규칙 · 어명 5종 · 4인 코옵 자리
  서버와 클라이언트가 같은 이름/같은 숫자를 보게 하려고 여기만 고치면 된다.
  ============================================================ ]]

local Shared = {}

Shared.VERSION = "3.0"

-- RemoteEvent 이름 (ServerScriptService · StarterPlayerScripts 양쪽에서 이 이름만 쓴다)
Shared.REMOTES = {
	ACTION = "PalaceAction",   -- 클라이언트 → 서버 (건설·승급·스킬·채집·상점·웨이브)
	SYNC = "PalaceSync",       -- 서버 → 클라이언트 (HUD 상태 스냅샷)
	NOTICE = "PalaceNotice",   -- 서버 → 클라이언트 (토스트 알림)
	IMPACT = "PalaceImpact",   -- 서버 → 클라이언트 (근거리 화면 진동)
	BANNER = "PalaceBanner",   -- 서버 → 클라이언트 (화면 중앙 대형 금빛 배너: 승급·잭팟·균열)
}

Shared.CFG = {
	START_MONEY = 150,
	START_WOOD = 16,
	START_STONE = 10,
	THRONE_HP = 1000,
	WAVE_CD = 15,
	ENEMY_CAP = 46,
	UNIT_CAP = 34,
	GATHER_CD = 0.75,
	GATHER_AMOUNT = 4,
	NODE_CHARGES = 8,
	NODE_RESPAWN = 22,
	SYNC_INTERVAL = 0.2,
	BUILD_RADIUS = 48,
	THRONE_REPAIR = 60,
	FAIL_REPAIR_RATIO = 0.55,

	-- V3 : 15초 훅 · 전투 RNG · 보상
	HOOK_Z = 445,             -- 입장 직후 약화 좀비가 서는 정문 앞 z
	HOOK_COUNT = 5,           -- 그 좀비 수
	HOOK_WEAK = 0.55,         -- 약화 배율 (체력·공격력)
	HOOK_AUTO_WAVE = 4,       -- 입장 몇 초 뒤 1웨이브 자동 시작
	FRONT_WAVES = 3,          -- 1~3웨이브는 정문 한 곳으로 압축
	CRIT_CHANCE = 0.15,       -- 치명타 확률
	CRIT_MULT = 2.5,          -- 치명타 배율
	BOLT_CHANCE = 0.30,       -- 번개 변종 연쇄 확률
	BOLT_RADIUS = 30,         -- 연쇄 반경 (stud)
	BOLT_TARGETS = 3,         -- 최대 연쇄 기수
	BOLT_RATIO = 0.60,        -- 연쇄 피해 비율
	ORB_CHANCE = 0.12,        -- 처치 시 필드 구음 드롭률
	ORB_GOLD = 35,            -- 금전 구음
	ORB_HASTE = 10,           -- 신속 구음 지속 초
	ORB_PICK = 12,            -- 자동 획득 반경 (stud)
	ORB_LIFE = 20,            -- 소멸까지 초
	ORB_CAP = 20,             -- 동시 존재 상한
	GOBLIN_CHANCE = 0.45,     -- 웨이브당 황금 도깨비 출현 확률 (2웨이브부터)
	GOBLIN_LIFE = 13,         -- 도주까지 초
	LEGEND_CHANCE = 0.03,     -- 소환 전설 영웅 확률
	MERGE_JACKPOT = 0.15,     -- 3기 합성 1+1 대성공 확률
	RIFT_MIN = 6,             -- 역병 균열 최소 스폰
	RIFT_MAX = 10,            -- 역병 귀열 최대 스폰
	EDICT_EVERY = 1,          -- 웨이브 클리어 때마다 어명 1개
}

-- ---------------------------------------------------------------- 5개 구역
Shared.ZONES = {
	{ id = "gate",  name = "정문",      warp = { x = 0, y = 5, z = 445 } },
	{ id = "plaza", name = "대광장",    warp = { x = 0, y = 5, z = 300 } },
	{ id = "pond",  name = "연못 누각", warp = { x = 0, y = 5, z = 182 } },
	{ id = "hall",  name = "정전 어좌", warp = { x = 0, y = 11, z = -55 } },
	{ id = "ridge", name = "뒷산 성곽", warp = { x = 0, y = 5, z = -268 } },
}

Shared.ZONE_NAME = {}
for _, z in ipairs(Shared.ZONES) do Shared.ZONE_NAME[z.id] = z.name end

-- ---------------------------------------------------------------- 신분 5단계
-- money/exp : 그 신분으로 올라가는 데 필요한 금전·경험치
Shared.RANKS = {
	{
		name = "노비", money = 0, exp = 0,
		robe = Color3.fromRGB(124, 106, 79), trim = Color3.fromRGB(156, 139, 99),
		hat = "sangtu", hatSize = 1.0,
		skill = { id = "gather", name = "억척 채집", cd = 16, dur = 12, desc = "12초간 금전·경험치·채집 2배" },
	},
	{
		name = "양민", money = 400, exp = 120,
		robe = Color3.fromRGB(47, 95, 138), trim = Color3.fromRGB(207, 199, 176),
		hat = "gat", hatSize = 1.0,
		skill = { id = "jackpot", name = "시전 대박", cd = 20, radius = 30, heal = 45, desc = "주변 아군 45 회복 · 건물 수에 비례해 금전 획득" },
	},
	{
		name = "무관", money = 1800, exp = 700,
		robe = Color3.fromRGB(125, 42, 32), trim = Color3.fromRGB(217, 166, 60),
		hat = "jeonrip", hatSize = 1.1,
		skill = { id = "slash", name = "일섬 검기", cd = 22, radius = 34, dmg = 320, desc = "푸른 삼연검기 · 주변 적에게 총 320 피해" },
	},
	{
		name = "대신", money = 6000, exp = 2400,
		robe = Color3.fromRGB(58, 47, 110), trim = Color3.fromRGB(217, 166, 60),
		hat = "samo", hatSize = 1.0,
		skill = { id = "volley", name = "화차 일제사격", cd = 26, shots = 15, dmg = 150, aoe = 12, range = 95, desc = "전방 화살비 15발 · 광역 화염" },
	},
	{
		name = "왕", money = 15000, exp = 6000,
		robe = Color3.fromRGB(141, 31, 24), trim = Color3.fromRGB(241, 207, 122),
		hat = "wang", hatSize = 1.15,
		skill = { id = "royal", name = "어명·금위군", cd = 34, count = 3, buff = 20, radius = 42, knock = 23, desc = "황금 용뢰로 주변 적 밀치기 · 금위군 3기 · 20초 공격력 +60%" },
	},
}

Shared.MAX_RANK = #Shared.RANKS

function Shared.rankName(index)
	local r = Shared.RANKS[index + 1]
	return r and r.name or "?"
end

-- ---------------------------------------------------------------- 건물 6종
Shared.BUILDINGS = {
	jumak = {
		name = "주점", cost = { money = 60, wood = 8, stone = 0 },
		money = 2.4, exp = 0.9, color = Color3.fromRGB(150, 106, 62),
		desc = "초당 금전 + 경험치 자동 생산",
	},
	sangjeom = {
		name = "상점", cost = { money = 90, wood = 10, stone = 0 },
		money = 1.8, exp = 0.3, color = Color3.fromRGB(58, 122, 134),
		desc = "초당 금전 생산 · 물자 보너스",
	},
	smith = {
		name = "대장간", cost = { money = 100, wood = 12, stone = 6 },
		money = 1.0, exp = 0.2, color = Color3.fromRGB(104, 96, 88),
		desc = "아군 공격력·방어력 +25% (레벨당)",
	},
	barrack = {
		name = "병영", cost = { money = 120, wood = 14, stone = 8 },
		money = 0.6, exp = 0.3, color = Color3.fromRGB(126, 86, 52),
		desc = "의병·창병 자동 소환",
	},
	range = {
		name = "사격장", cost = { money = 140, wood = 12, stone = 12 },
		money = 0.6, exp = 0.4, color = Color3.fromRGB(96, 112, 74),
		desc = "궁수·포수·화차 소환",
	},
	tower = {
		name = "망루", cost = { money = 80, wood = 16, stone = 4 },
		money = 0.4, exp = 0.2, color = Color3.fromRGB(138, 122, 96),
		desc = "접근하는 적 자동 사격",
	},
}

Shared.BUILDING_ORDER = { "jumak", "sangjeom", "smith", "barrack", "range", "tower" }

function Shared.upgradeCost(btype, lv)
	local b = Shared.BUILDINGS[btype]
	if not b then return { money = 0, wood = 0, stone = 0 } end
	local k = (lv == 1) and 1.9 or 2.7
	return {
		money = math.floor(b.cost.money * k + 0.5),
		wood = math.floor(b.cost.wood * k + 0.5),
		stone = math.floor(b.cost.stone * k + 0.5),
	}
end

function Shared.canPay(data, cost)
	if not data then return false end
	return data.money >= cost.money and data.wood >= cost.wood and data.stone >= cost.stone
end

function Shared.costText(cost)
	local parts = {}
	if cost.money > 0 then parts[#parts + 1] = cost.money .. "냥" end
	if cost.wood > 0 then parts[#parts + 1] = "목재 " .. cost.wood end
	if cost.stone > 0 then parts[#parts + 1] = "석재 " .. cost.stone end
	return table.concat(parts, " · ")
end

-- ---------------------------------------------------------------- 아군 유닛
-- rng·spd 는 stud 단위 (사파리판 수치를 로블록스 캐릭터 크기에 맞춰 환산)
Shared.UNITS = {
	uibyeong = { name = "의병", hp = 90, atk = 11, rng = 8, spd = 14, cd = 0.9,
		robe = Color3.fromRGB(44, 74, 114), dark = Color3.fromRGB(29, 51, 80), trim = Color3.fromRGB(159, 179, 196) },
	changbyeong = { name = "창병", hp = 160, atk = 21, rng = 11, spd = 13, cd = 1.15,
		robe = Color3.fromRGB(138, 43, 34), dark = Color3.fromRGB(87, 27, 20), trim = Color3.fromRGB(208, 176, 112) },
	gungsu = { name = "궁수", hp = 72, atk = 17, rng = 55, spd = 12, cd = 1.25, ranged = true,
		robe = Color3.fromRGB(47, 91, 60), dark = Color3.fromRGB(30, 61, 40), trim = Color3.fromRGB(183, 168, 106) },
	posu = { name = "포수", hp = 88, atk = 36, rng = 45, spd = 11, cd = 1.9, ranged = true,
		robe = Color3.fromRGB(74, 66, 48), dark = Color3.fromRGB(47, 42, 29), trim = Color3.fromRGB(154, 143, 112) },
	hwacha = { name = "화차", hp = 210, atk = 44, rng = 60, spd = 4, cd = 2.6, ranged = true, aoe = 12, big = true,
		robe = Color3.fromRGB(90, 67, 38), dark = Color3.fromRGB(57, 42, 23), trim = Color3.fromRGB(201, 162, 74) },
	geumwi = { name = "금위군", hp = 430, atk = 62, rng = 9, spd = 16, cd = 0.8,
		robe = Color3.fromRGB(107, 26, 26), dark = Color3.fromRGB(61, 15, 15), trim = Color3.fromRGB(239, 201, 106) },
	bolt = { name = "번개 무당", hp = 84, atk = 15, rng = 44, spd = 13, cd = 1.15, ranged = true, bolt = true,
		robe = Color3.fromRGB(29, 58, 120), dark = Color3.fromRGB(18, 35, 70), trim = Color3.fromRGB(159, 232, 255) },
}

-- ---------------------------------------------------------------- 적 7종
Shared.ENEMIES = {
	zombie = { name = "역병 좀비", hp = 68, atk = 9, spd = 16, cd = 1.3, scale = 1.0,
		skin = Color3.fromRGB(143, 160, 106), robe = Color3.fromRGB(88, 90, 60), glow = Color3.fromRGB(127, 255, 74), gold = 12, exp = 9 },
	armor = { name = "갑옷 좀비", hp = 265, atk = 19, spd = 9, cd = 1.5, scale = 1.22,
		skin = Color3.fromRGB(127, 143, 102), robe = Color3.fromRGB(59, 58, 53), glow = Color3.fromRGB(212, 168, 107), gold = 24, exp = 20 },
	runner = { name = "질주 귀신", hp = 47, atk = 8, spd = 28, cd = 0.95, scale = 0.91,
		skin = Color3.fromRGB(178, 146, 229), robe = Color3.fromRGB(58, 29, 91), glow = Color3.fromRGB(194, 75, 255), gold = 15, exp = 12 },
	caster = { name = "독안개 술사", hp = 115, atk = 18, spd = 12, cd = 2.25, scale = 1.08, range = 36,
		poisonRadius = 13, poisonTime = 5, poisonDps = 9,
		skin = Color3.fromRGB(184, 218, 123), robe = Color3.fromRGB(42, 66, 40), glow = Color3.fromRGB(169, 245, 73), gold = 30, exp = 27 },
	wisp = { name = "도깨비불 요괴", hp = 150, atk = 19, spd = 22, cd = 1.1, scale = 1.0, hover = 3.8,
		skin = Color3.fromRGB(157, 231, 255), robe = Color3.fromRGB(44, 89, 190), glow = Color3.fromRGB(87, 193, 255), gold = 38, exp = 31 },
	bull = { name = "공성 우마왕", hp = 680, atk = 43, spd = 10, cd = 2.05, scale = 1.75, shove = 16,
		skin = Color3.fromRGB(170, 93, 58), robe = Color3.fromRGB(79, 38, 33), glow = Color3.fromRGB(255, 155, 66), gold = 75, exp = 61 },
	boss = { name = "창귀 대장", hp = 2150, atk = 57, spd = 9, cd = 1.6, scale = 1.95,
		roarRadius = 29, roarCd = 12, summonCd = 19,
		skin = Color3.fromRGB(150, 129, 106), robe = Color3.fromRGB(49, 28, 58), glow = Color3.fromRGB(255, 83, 118), gold = 320, exp = 260 },
	split = { name = "분열 귀신", hp = 132, atk = 14, spd = 21, cd = 1.05, scale = 1.12, splits = 2,
		skin = Color3.fromRGB(201, 168, 232), robe = Color3.fromRGB(74, 42, 106), glow = Color3.fromRGB(255, 122, 224), gold = 26, exp = 22 },
	splitmini = { name = "분열 조각", hp = 42, atk = 7, spd = 26, cd = 0.9, scale = 0.62,
		skin = Color3.fromRGB(216, 186, 240), robe = Color3.fromRGB(83, 48, 122), glow = Color3.fromRGB(255, 154, 232), gold = 8, exp = 6 },
	goblin = { name = "황금 도깨비", hp = 190, atk = 0, spd = 27, cd = 3, scale = 0.98, flee = true,
		skin = Color3.fromRGB(255, 212, 94), robe = Color3.fromRGB(138, 90, 18), glow = Color3.fromRGB(255, 224, 102), gold = 240, exp = 120 },
}

-- ---------------------------------------------------------------- 진격로
-- { x, z, y } — y 생략 시 0
Shared.THRONE = { x = 0, y = 6, z = -118 }

Shared.ROUTES = {
	{ -- 정문 (광화문) → 대광장 → 연못 다리 → 답도 → 어좌
		{ 0, 600 }, { 0, 545 }, { 0, 500 }, { 0, 470 }, { 0, 430 }, { 0, 340 },
		{ 0, 240 }, { 0, 185 }, { 45, 165 }, { 45, 110 }, { 45, 45 }, { 10, 15 },
		{ 0, -15 }, { 0, -30, 2 }, { 0, -42, 4 }, { 0, -52, 6 }, { 0, -100, 6 }, { 0, -116, 6 },
	},
	{ -- 동문 → 대광장 합류
		{ 330, 330 }, { 285, 330 }, { 260, 330 }, { 200, 300 }, { 120, 260 }, { 40, 220 },
		{ 0, 185 }, { 45, 165 }, { 45, 110 }, { 45, 45 }, { 10, 15 },
		{ 0, -15 }, { 0, -30, 2 }, { 0, -42, 4 }, { 0, -52, 6 }, { 0, -100, 6 }, { 0, -116, 6 },
	},
	{ -- 서문 → 대광장 합류
		{ -330, 330 }, { -285, 330 }, { -260, 330 }, { -200, 300 }, { -120, 260 }, { -40, 220 },
		{ 0, 185 }, { 45, 165 }, { 45, 110 }, { 45, 45 }, { 10, 15 },
		{ 0, -15 }, { 0, -30, 2 }, { 0, -42, 4 }, { 0, -52, 6 }, { 0, -100, 6 }, { 0, -116, 6 },
	},
	{ -- 북문 (뒷산 성곽 너머 → 북문 → 내전 → 정전 뒤 → 어좌) 4번째 침공 루트
		{ 0, -420 }, { 0, -350 }, { 0, -268 }, { 0, -240 },
		{ -40, -212 }, { -110, -195 }, { -150, -150 }, { -150, -70 },
		{ -120, -30 }, { -60, -18 }, { 0, -15 },
		{ 0, -30, 2 }, { 0, -42, 4 }, { 0, -52, 6 }, { 0, -100, 6 }, { 0, -116, 6 },
	},
}

Shared.SPAWNS = {
	{ x = 0, z = 600 },
	{ x = 330, z = 330 },
	{ x = -330, z = 330 },
	{ x = 0, z = -420 },
}

-- ---------------------------------------------------------------- 4인 코옵 자리
-- 접속 순서대로 정문 좌 → 정문 우 → 동문 → 서문 영지를 나눠 맡는다.
Shared.COOP_POSTS = {
	{ id = "gateL", name = "정문 좌", x = -52, z = 440 },
	{ id = "gateR", name = "정문 우", x = 52, z = 440 },
	{ id = "east", name = "동문", x = 300, z = 330 },
	{ id = "west", name = "서문", x = -300, z = 330 },
}

-- ---------------------------------------------------------------- 어명(하이리스크 포함)
Shared.EDICTS = {
	{ id = "blood", name = "피의 칙령", risk = true, desc = "어좌 최대 HP -20% 대신 아군 전체 공격력 +50%" },
	{ id = "gamble", name = "도박의 칙령", risk = true, desc = "50% 확률로 보유 금전 2배, 실패하면 아무 변화 없음" },
	{ id = "interest", name = "주점 이자", risk = false, desc = "웨이브 클리어 이자 +5%p" },
	{ id = "arsenal", name = "군기 강화", risk = false, desc = "아군 전체 공격력 +15%" },
	{ id = "bounty", name = "현상금", risk = false, desc = "적 처치 금전 +20%" },
}

-- ---------------------------------------------------------------- 건설 터 45곳
-- zone : 5개 구역, y : 바닥 높이 (뒷산 성벽 위 2곳은 48)
local PAD_DEFS = {
	{ zone = "gate", y = 0, pts = {
		{ -70, 430 }, { 70, 430 }, { -140, 430 }, { 140, 430 },
		{ -70, 375 }, { 70, 375 }, { -140, 375 }, { 140, 375 },
		{ -205, 405 }, { 205, 405 },
	} },
	{ zone = "plaza", y = 0, pts = {
		{ -85, 330 }, { 85, 330 }, { -190, 330 }, { 190, 330 },
		{ -85, 260 }, { 85, 260 }, { -190, 260 }, { 190, 260 },
		{ -55, 205 }, { 55, 205 },
	} },
	{ zone = "pond", y = 0, pts = {
		{ -200, 150 }, { 200, 150 }, { -200, 105 }, { 200, 105 },
		{ -200, 55 }, { 200, 55 }, { -110, 185 }, { 110, 185 },
	} },
	{ zone = "hall", y = 0, pts = {
		{ -150, -25 }, { 150, -25 }, { -150, -80 }, { 150, -80 },
		{ -150, -135 }, { 150, -135 }, { -225, -60 }, { 225, -60 },
		{ 225, -120 },
	} },
	{ zone = "ridge", y = 0, pts = {
		{ -80, -285 }, { 80, -285 }, { -170, -295 }, { 170, -295 },
		{ -250, -310 }, { 250, -310 },
		{ -60, -230, 48 }, { 60, -230, 48 },
	} },
}

Shared.PADS = {}
do
	local id = 0
	for _, def in ipairs(PAD_DEFS) do
		for _, pt in ipairs(def.pts) do
			id = id + 1
			Shared.PADS[id] = {
				id = id,
				zone = def.zone,
				x = pt[1],
				z = pt[2],
				y = pt[3] or def.y,
			}
		end
	end
end

-- ---------------------------------------------------------------- 자원 노드 24곳
local NODE_DEFS = {
	{ "wood", -48, 455 }, { "wood", -112, 458 }, { "wood", 62, 448 },
	{ "ore", -150, 470 }, { "ore", 150, 470 },
	{ "wood", -120, 335 }, { "ore", 120, 335 }, { "wood", -230, 300 }, { "ore", 230, 300 },
	{ "wood", -95, 210 }, { "ore", 95, 210 },
	{ "wood", -170, 175 }, { "ore", 170, 175 }, { "wood", -165, 45 }, { "ore", 165, 45 },
	{ "wood", -190, -40 }, { "ore", 190, -40 }, { "wood", -200, -150 }, { "ore", 200, -150 },
	{ "wood", -120, -200 }, { "ore", 120, -200 }, { "wood", 0, -212 }, { "ore", -250, -252 },
	{ "ore", -60, -252 },
}

Shared.NODES = {}
for i, n in ipairs(NODE_DEFS) do
	Shared.NODES[i] = { id = i, kind = n[1], x = n[2], z = n[3], zone = "?" }
end

-- ---------------------------------------------------------------- 웨이브 규칙
-- Each inner list is an atomic spawn beat. Late waves admit all three lanes or wait for capacity.
function Shared.waveQueue(n, rng)
	local batches = {}
	local routeCount = #Shared.ROUTES
	local front = n <= Shared.CFG.FRONT_WAVES
	if n < 5 then
		local kinds = { "zombie", "runner" }
		if n >= 3 then
			kinds = { "zombie", "runner", "armor", "caster", "armor", "caster" }
		end
		for i = #kinds + 1, 5 + 2 * n do
			if rng:NextInteger(1, 3) == 1 then
				kinds[i] = "runner"
			else
				kinds[i] = "zombie"
			end
		end
		for i = #kinds, 2, -1 do
			local j = rng:NextInteger(1, i)
			kinds[i], kinds[j] = kinds[j], kinds[i]
		end
		for i, kind in ipairs(kinds) do
			-- 1~3웨이브는 정문 한 곳에 전선을 압축하고, 4웨이브부터 동문·서문·북문까지 벌린다.
			local route = 1
			if not front then route = ((i - 1) % routeCount) + 1 end
			batches[i] = { { kind = kind, route = route } }
		end
	else
		local pool = { "zombie", "runner", "armor", "caster", "wisp", "wisp", "bull", "split" }
		local offset = rng:NextInteger(0, routeCount - 1)
		for i = 1, math.min(7 + (n - 5), 28) do
			local batch = {}
			for slot = 1, 3 do
				local kind = pool[rng:NextInteger(1, #pool)]
				if i == 1 then
					local first = { "runner", "wisp", "bull" }
					if n >= 7 then first[1] = "boss" end
					kind = first[slot]
				elseif n >= 12 and i == 7 and slot == 1 then
					kind = "boss"
				end
				batch[slot] = { kind = kind, route = ((offset + slot + i - 2) % routeCount) + 1 }
			end
			batches[i] = batch
		end
	end
	return batches
end

function Shared.waveReward(n)
	return 70 + 28 * n, 90 + 50 * n
end

return Shared
