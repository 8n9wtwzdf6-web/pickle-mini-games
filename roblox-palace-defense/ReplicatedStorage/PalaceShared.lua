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
	ARENA = "PalaceArena",     -- V7 클라이언트 ↔ 10_PvPArena (결투장 정보 · 도전 · 대결 연출)
	V9 = "PalaceV9",           -- V9 클라이언트 ↔ 11_WorldBossRaid (광장 · 동상 · 월드 보스 · 환생 · 탑 · 거래 · 한정 · 초대)
	V10 = "PalaceV10",         -- V10 클라이언트 ↔ 12_V10Progression
	V11 = "PalaceV11",         -- V11 클라이언트 ↔ 13_V11Endgame (직업 · 성장 · 강화 · 보석 · 사방신 · 출석 · 버프 · AI)
	BOON = "PalaceBoon",       -- V11.1 클라이언트 ↔ 06_BoonSystem (웨이브 클리어 3택 부적 카드)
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

function Shared.rankName(index, lang)
	local r = Shared.RANKS[index + 1]
	if not r then return "?" end
	if lang == "en" and Shared.EN_EXTRA and Shared.EN_EXTRA.rank[index + 1] then
		return Shared.EN_EXTRA.rank[index + 1]
	end
	return r.name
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

function Shared.costText(cost, lang)
	local parts = {}
	if cost.money > 0 then parts[#parts + 1] = (lang == "en") and (cost.money .. " Gold") or (cost.money .. "냥") end
	if cost.wood > 0 then parts[#parts + 1] = (lang == "en") and ("Wood " .. cost.wood) or ("목재 " .. cost.wood) end
	if cost.stone > 0 then parts[#parts + 1] = (lang == "en") and ("Stone " .. cost.stone) or ("석재 " .. cost.stone) end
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
function Shared.waveQueue(n, rng, zoneId)
	-- V10: 테마 사냥터가 있으면 잡몹 일부를 그 사냥터 몬스터로 바꾼다 (특수 몬스터는 유지)
	local zone = zoneId and Shared.V10 and Shared.V10.ZONE_BY_ID[zoneId] or nil
	local function zoneKind(kind)
		if not zone or not zone.pool then return kind end
		if kind ~= "zombie" and kind ~= "runner" and kind ~= "armor" and kind ~= "caster" then return kind end
		if rng:NextNumber(0, 1) >= 0.55 then return kind end
		return Shared.V10.zonePoolPick(zoneId, rng) or kind
	end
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
			batches[i] = { { kind = zoneKind(kind), route = route } }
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
				batch[slot] = { kind = zoneKind(kind), route = ((offset + slot + i - 2) % routeCount) + 1 }
			end
			batches[i] = batch
		end
	end
	return batches
end

function Shared.waveReward(n)
	return 70 + 28 * n, 90 + 50 * n
end

-- ================================================================ V4 : 옥패(제2화폐) · 수익화 · 다국어
-- 이 한 곳만 고치면 서버(08_Monetization) · 클라이언트(04 HUD) · 사파리판이 같은 값을 본다.

function Shared.pick(lang, ko, en)
	if lang == "en" and en ~= nil then return en end
	return ko
end

Shared.CFG.START_JADE = 50          -- 새로 입궁한 플레이어가 옥패 소환 1회를 체험하는 기본 옥패
Shared.CFG.GACHA_COST1 = 50         -- 1회 소환
Shared.CFG.GACHA_COST5 = 225        -- 5회 소환 (10% 할인)
Shared.CFG.JADE_BOOT = 0            -- 옥패를 쓰고 난 뒤 남는 하한

Shared.REMOTES.MONETIZE = "PalaceMonetize"   -- 클라이언트 ↔ 08_Monetization (상점 · 옥패 소환)

-- ---------------------------------------------------------------- 게임패스 · 개발자 상품
-- Creator Hub 에서 발행한 실제 ID 로 아래 id 만 바꾸면 된다. 0 = 아직 미발행 (Studio 테스트 모드)
-- V9: 영구 게임패스는 기간제 이용권으로 대체되었다 (아래 PASS_CATALOG / DEV_PRODUCTS.Pass_*).
-- 남아 있는 GAMEPASSES 표는 예전 저장본 호환용이며, 구매하면 7일 이용권으로 지급된다.
Shared.GAMEPASS_LEGACY_MAP = {
	DoubleSpeed = "speed", VIPRoyal = "royal", LuckySummon = "lucky", GoldenSlot = "goldenslot",
}
Shared.GAMEPASSES = {
	DoubleSpeed = { id = 0, icon = "🏃", name = "질주 옥새", nameEn = "Swift Seal",
		desc = "이동 속도 2배 (영구)", descEn = "2x walk speed (permanent)" },
	VIPRoyal    = { id = 0, icon = "👑", name = "왕실 후원", nameEn = "Royal Patron",
		desc = "금전·경험치 획득 +25% (영구)", descEn = "+25% gold & EXP (permanent)" },
	LuckySummon = { id = 0, icon = "🍀", name = "행운의 옥패", nameEn = "Lucky Jade",
		desc = "소환 천장 30회 · 전설 확률 1.5배", descEn = "Pity at 30 · 1.5x legendary rate" },
}
Shared.GAMEPASS_ORDER = { "DoubleSpeed", "VIPRoyal", "LuckySummon" }

Shared.DEV_PRODUCTS = {
	Jade100      = { id = 0, icon = "💠", name = "옥패 100", nameEn = "100 Jade",
		desc = "옥패 100개 (소환 2회)", descEn = "100 jade (2 summons)", jade = 100 },
	Jade500      = { id = 0, icon = "💎", name = "옥패 550", nameEn = "550 Jade",
		desc = "옥패 500 + 보너스 50", descEn = "500 jade + 50 bonus", jade = 550 },
	ThroneRevive = { id = 0, icon = "🏯", name = "어좌 복원", nameEn = "Throne Restore",
		desc = "어좌 HP 50% 회복 · 최대 HP +150", descEn = "Heal throne 50% · +150 max HP" },
}
Shared.DEV_PRODUCTS.GearChest = {
	id = 0, icon = "🎁", name = "장비 상자", nameEn = "Gear Chest",
	desc = "영웅~전설 등급 장비 1종", descEn = "One Epic–Legendary gear piece", gearBox = true,
}
Shared.DEV_PRODUCT_ORDER = { "Jade100", "Jade500", "ThroneRevive", "GearChest" }

-- ---------------------------------------------------------------- 옥패 소환 (가챠)
Shared.GACHA = {
	PITY = 40,                        -- 40회 안에 전설 확정
	PITY_LUCKY = 30,                  -- 행운의 옥패 보유 시 천장 30회
	RATES = { legendary = 0.03, epic = 0.12, rare = 0.30 },   -- 나머지 = common
	LEGEND_MUL_LUCKY = 1.5,           -- 전설 확률 배수
	GOLDEN_CHANCE = 0.10,             -- 희귀 이상이 황금 변이로 터질 확률
	TIERS = {
		common = { ko = "일반", en = "Common" },
		rare = { ko = "희귀", en = "Rare" },
		epic = { ko = "영웅", en = "Epic" },
		legendary = { ko = "전설", en = "Legendary" },
	},
	POOL = {
		{ id = "coin120", tier = "common", icon = "💰", ko = "금전 +120냥", en = "+120 Gold", kind = "money", amount = 120 },
		{ id = "wood30", tier = "common", icon = "🪵", ko = "목재 +30", en = "+30 Wood", kind = "wood", amount = 30 },
		{ id = "stone24", tier = "common", icon = "🪨", ko = "석재 +24", en = "+24 Stone", kind = "stone", amount = 24 },
		{ id = "militia2", tier = "common", icon = "🛡️", ko = "의병 2기 소환", en = "Summon 2 militia", kind = "unit", unitKind = "uibyeong", count = 2 },
		{ id = "spear2", tier = "rare", icon = "⚔️", ko = "창병 2기 소환", en = "Summon 2 spearmen", kind = "unit", unitKind = "changbyeong", count = 2 },
		{ id = "archer3", tier = "rare", icon = "🏹", ko = "궁수 3기 소환", en = "Summon 3 archers", kind = "unit", unitKind = "gungsu", count = 3 },
		{ id = "coin420", tier = "rare", icon = "💰", ko = "금전 +420냥", en = "+420 Gold", kind = "money", amount = 420 },
		{ id = "gather60", tier = "rare", icon = "🪓", ko = "채집 2배 60초", en = "2x gathering for 60s", kind = "buff", buff = "gather", dur = 60 },
		{ id = "hwacha1", tier = "epic", icon = "🔥", ko = "황금 화차 1대", en = "1 Golden Hwacha", kind = "unit", unitKind = "hwacha", count = 1 },
		{ id = "geumwi2", tier = "epic", icon = "👑", ko = "금위군 2기", en = "2 Royal Guards", kind = "unit", unitKind = "geumwi", count = 2 },
		{ id = "coin1300", tier = "epic", icon = "💰", ko = "금전 +1,300냥", en = "+1,300 Gold", kind = "money", amount = 1300 },
		{ id = "atk90", tier = "epic", icon = "💥", ko = "아군 공격력 +60% 90초", en = "Attack +60% for 90s", kind = "buff", buff = "atk", dur = 90 },
		{ id = "storm700", tier = "legendary", icon = "🌩️", ko = "천벌 · 적 전체 700 피해", en = "Heaven's Wrath · 700 dmg to all foes", kind = "judgment", amount = 700 },
		{ id = "royal3", tier = "legendary", icon = "🐉", ko = "금위군 3기 + 공격력 +80% 120초", en = "3 Royal Guards + Attack +80% for 120s", kind = "royal", count = 3, dur = 120 },
		{ id = "coin3600", tier = "legendary", icon = "💎", ko = "금전 +3,600냥", en = "+3,600 Gold", kind = "money", amount = 3600 },
		{ id = "jade60", tier = "legendary", icon = "💠", ko = "옥패 60개 환급", en = "60 Jade back", kind = "jade", amount = 60 },
	},
}

function Shared.gachaCost(count)
	if (tonumber(count) or 1) >= 5 then return Shared.CFG.GACHA_COST5 end
	return Shared.CFG.GACHA_COST1
end

function Shared.gachaPityLimit(lucky)
	return lucky and Shared.GACHA.PITY_LUCKY or Shared.GACHA.PITY
end

-- roll : 0 이상 1 미만 난수. pity : 지금까지 전설 없이 쌓인 소환 수.
function Shared.gachaTier(roll, pity, limit, lucky)
	pity = tonumber(pity) or 0
	limit = tonumber(limit) or Shared.GACHA.PITY
	if pity + 1 >= limit then return "legendary" end
	local r = Shared.GACHA.RATES
	local leg = r.legendary * (lucky and Shared.GACHA.LEGEND_MUL_LUCKY or 1)
	roll = tonumber(roll) or 0
	if roll < leg then return "legendary" end
	if roll < leg + r.epic then return "epic" end
	if roll < leg + r.epic + r.rare then return "rare" end
	return "common"
end

function Shared.gachaPoolOf(tier)
	local out = {}
	for _, item in ipairs(Shared.GACHA.POOL) do
		if item.tier == tier then out[#out + 1] = item end
	end
	return out
end

function Shared.gachaReward(id)
	for _, item in ipairs(Shared.GACHA.POOL) do
		if item.id == id then return item end
	end
	return nil
end

-- ---------------------------------------------------------------- 이름 (KO / EN)
Shared.EN_NAME = {
	zone = {
		gate = "Gate · Gwanghwamun", plaza = "Great Plaza", pond = "Pond Pavilion",
		hall = "Throne Hall", ridge = "Ridge Rampart",
	},
	building = {
		jumak = "Tavern", sangjeom = "Guild Shop", smith = "Forge",
		barrack = "Barracks", range = "Archery Range", tower = "Watchtower",
	},
	buildingDesc = {
		jumak = "Auto-produces gold + EXP every second",
		sangjeom = "Produces gold every second · supply bonus",
		smith = "Allies +25% attack & defense (per level)",
		barrack = "Auto-summons militia and spearmen",
		range = "Summons archers, gunners and hwacha",
		tower = "Auto-fires at approaching foes",
	},
	unit = {
		uibyeong = "Militia", changbyeong = "Spearman", gungsu = "Archer", posu = "Gunner",
		hwacha = "Hwacha", geumwi = "Royal Guard", bolt = "Storm Shaman",
	},
	enemy = {
		zombie = "Plague Zombie", armor = "Armored Zombie", runner = "Dashing Wraith",
		caster = "Miasma Shaman", wisp = "Wisp Fiend", bull = "Siege Ox King", boss = "Wraith Captain",
		split = "Splitting Ghost", splitmini = "Split Shard", goblin = "Golden Goblin",
	},
	edict = {
		blood = "Edict of Blood", gamble = "Edict of Gambling", interest = "Tavern Interest",
		arsenal = "Armory Edict", bounty = "Bounty Edict",
	},
	post = { gateL = "Gate Left", gateR = "Gate Right", east = "East Gate", west = "West Gate" },
}

Shared.EN_EXTRA = {
	rank = { "Slave", "Commoner", "Officer", "Minister", "King" },
	randDesc = {
		"12s double gold · EXP · gathering",
		"Heal nearby allies 45 · gold scaled by buildings",
		"Blue triple slash · 320 damage around you",
		"Arrow storm · 15 explosive volleys",
		"Golden dragon lightning · knockback · 3 guards · +60% attack 20s",
	},
	skillName = { "Grinding Gather", "Breath of the People", "Triple Moon Slash", "Hwacha Volley", "Golden Dragon Thunder" },
}

function Shared.zoneName(zoneId, lang)
	if lang == "en" and Shared.EN_NAME.zone[zoneId] then return Shared.EN_NAME.zone[zoneId] end
	return Shared.ZONE_NAME[zoneId] or zoneId
end

function Shared.buildingName(key, lang)
	local b = Shared.BUILDINGS[key]
	if not b then return key end
	if lang == "en" and Shared.EN_NAME.building[key] then return Shared.EN_NAME.building[key] end
	return b.name
end

function Shared.buildingDesc(key, lang)
	local b = Shared.BUILDINGS[key]
	if lang == "en" and Shared.EN_NAME.buildingDesc[key] then return Shared.EN_NAME.buildingDesc[key] end
	return b and b.desc or ""
end

function Shared.unitName(key, lang)
	local u = Shared.UNITS[key]
	if lang == "en" and Shared.EN_NAME.unit[key] then return Shared.EN_NAME.unit[key] end
	return u and u.name or key
end

function Shared.enemyName(key, lang)
	local e = Shared.ENEMIES[key]
	if lang == "en" and Shared.EN_NAME.enemy[key] then return Shared.EN_NAME.enemy[key] end
	return e and e.name or key
end

function Shared.skillName(index, lang)
	local r = Shared.RANKS[index + 1]
	if not r or not r.skill then return "" end
	if lang == "en" and Shared.EN_EXTRA.skillName[index + 1] then return Shared.EN_EXTRA.skillName[index + 1] end
	return r.skill.name
end

function Shared.skillDesc(index, lang)
	local r = Shared.RANKS[index + 1]
	if not r or not r.skill then return "" end
	if lang == "en" and Shared.EN_EXTRA.randDesc[index + 1] then return Shared.EN_EXTRA.randDesc[index + 1] end
	return r.skill.desc
end

-- ---------------------------------------------------------------- HUD 문구 (KO / EN)
Shared.I18N = { ko = {}, en = {} }
local KO, EN = Shared.I18N.ko, Shared.I18N.en
local function kv(key, ko, en) KO[key] = ko; EN[key] = en end

kv("hud.throne", "어좌", "Throne")
kv("hud.wave", "웨이브 %d · 적 %d", "Wave %d · Foes %d")
kv("hud.live", "(진행 중)", "(live)")
kv("hud.sec", "%d초", "%ds")
kv("hud.start", "웨이브 시작", "Start Wave")
kv("hud.running", "진행 중", "Running")
kv("hud.stats", "처치 %d · 클리어 %d · 건물 %d", "Kills %d · Clears %d · Builds %d")
kv("hud.money", "%d냥", "%d Gold")
kv("hud.wood", "목재 %d", "Wood %d")
kv("hud.stone", "석재 %d", "Stone %d")
kv("hud.jade", "옥패 %d", "Jade %d")
kv("hud.exp", "경험치 %d / %d", "EXP %d / %d")
kv("hud.expMax", "경험치 %d · 최고 신분", "EXP %d · top rank")
kv("hud.promote", "승급", "Promote")
kv("hud.promoteReady", "승급 가능", "Promotable")
kv("hud.gather", "채집", "Gather")
kv("hud.build", "건설", "Build")
kv("hud.skill", "스킬", "Skill")
kv("hud.shop", "상점", "Shop")
kv("hud.ready", "사용 가능", "Ready")
kv("hud.close", "닫기", "Close")
kv("hud.loading", "불러오는 중…", "Loading…")
kv("hud.nearPad", "빈 터 · %s %d", "Empty pad · %s %d")
kv("hud.day", "낮", "Day")
kv("hud.sunset", "노을", "Sunset")
kv("hud.night", "밤", "Night")
kv("hud.langTo", "EN", "한글")
kv("hud.langTip", "영어로 보기", "View in Korean")
kv("hud.welcome", "노비에서 왕까지 — 궁궐을 지키세요. 왼쪽 버튼으로 구역 이동, 오른쪽 [건설]로 시작!",
	"From slave to king — defend the palace. Warp with the left buttons, start with [Build] on the right!")
kv("build.title", "건설", "Build")
kv("build.padTitle", "건설 터 %d", "Build pad %d")
kv("build.where", "건설 위치 · %s %d번 터", "Build site · %s pad %d")
kv("build.none", "가까운 빈 건설 터가 없습니다 — 터 가까이로 이동하세요", "No empty pad nearby — move closer to a pad")
kv("build.empty", "%s · 빈 터 — 지을 건물을 고르세요", "%s · empty pad — pick a building")
kv("build.do", "건설", "Build")
kv("build.up", "업그레이드", "Upgrade")
kv("build.demolish", "철거", "Demolish")
kv("build.upgradeCost", "업그레이드 %s", "Upgrade %s")
kv("build.refund", "철거 환급 %s", "Demolish refund %s")
kv("build.moveFirst", "가까운 빈 건설 터로 먼저 이동하세요", "Move to an empty pad first")
kv("shop.title", "상점 · 옥패", "Shop · Jade")
kv("shop.tabShop", "상점", "Shop")
kv("shop.tabGacha", "옥패 소환", "Jade Summon")
kv("shop.sub", "옥패 %d개 보유 · 실결제 없이 체험할 수 있는 테스트 모드입니다", "You have %d jade · test mode, no real payment")
kv("shop.subLive", "옥패 %d개 보유", "You have %d jade")
kv("shop.buy", "구매", "Buy")
kv("shop.test", "테스트 구매", "Test buy")
kv("shop.owned", "보유 중", "Owned")
kv("shop.roblox", "로벅스 %d", "%d Robux")
kv("shop.products", "옥패 · 어좌 상품", "Jade & throne products")
kv("shop.passes", "게임패스 (영구)", "Game passes (permanent)")
kv("shop.testNote", "Studio 테스트 모드 · 실제 로벅스가 청구되지 않습니다", "Studio test mode · no Robux is charged")
kv("gacha.title", "옥패 소환", "Jade Summon")
kv("gacha.pity", "천장 %d/%d · 다음 %d회 안에 전설 확정", "Pity %d/%d · legendary within %d more")
kv("gacha.pull1", "1회 소환 · 옥패 %d", "Summon x1 · %d jade")
kv("gacha.pull5", "5회 소환 · 옥패 %d", "Summon x5 · %d jade")
kv("gacha.rates", "전설 3%% · 영웅 12%% · 희귀 30%% · 일반 55%%", "Legendary 3%% · Epic 12%% · Rare 30%% · Common 55%%")
kv("gacha.ratesLucky", "전설 4.5%% · 영웅 12%% · 희귀 30%% · 일반 53.5%%", "Legendary 4.5%% · Epic 12%% · Rare 30%% · Common 53.5%%")
kv("gacha.results", "최근 소환 결과", "Latest summons")
kv("gacha.empty", "아직 소환하지 않았습니다 — 첫 소환은 옥패 50개입니다", "No summons yet — your first pull costs 50 jade")
kv("gacha.noJade", "옥패가 부족합니다", "Not enough jade")
kv("gacha.golden", "황금 변이!", "GOLDEN!")
kv("gacha.legendBanner", "전설 강림!", "LEGENDARY!")
kv("gacha.epicBanner", "영웅 소환!", "EPIC SUMMON!")

function Shared.langFromLocale(localeId)
	local s = tostring(localeId or ""):lower()
	if s:sub(1, 2) == "ko" then return "ko" end
	return "en"
end

local unpackFn = table.unpack or unpack

function Shared.T(lang, key, ...)
	local table_ = Shared.I18N[lang] or KO
	local tmpl = table_[key]
	if tmpl == nil then tmpl = KO[key] end
	if tmpl == nil then return tostring(key) end
	local n = select("#", ...)
	if n > 0 then
		local args = { ... }
		-- %d 자리에 "3" 같은 문자열이 와도 터지지 않게 숫자로 바꿔 준다
		for i = 1, n do
			local v = args[i]
			if type(v) == "string" and tonumber(v) then args[i] = tonumber(v) end
		end
		local ok, out = pcall(string.format, tmpl, unpackFn(args, 1, n))
		if ok then return out end
	end
	return tmpl
end

-- ---------------------------------------------------------------- 서버가 보낸 한국어 문장 → 영어
-- 서버 알림·배너는 한국어 원문으로 오고, 클라이언트가 Shared.tr 로 바꿔 보여 준다.
-- 긴 문장이 짧은 조각보다 먼저 적용되도록 길이순으로 정렬한다.
Shared.PHRASES = {
	{ "1+1 대성공!", "1+1 JACKPOT!" },
	{ "전설 강림!", "LEGENDARY SUMMON!" },
	{ "전설 영웅 강림!", "Legendary Hero!" },
	{ "영웅 소환!", "EPIC SUMMON!" },
	{ "황금 변이!", "GOLDEN VARIANT!" },
	{ "옥패 소환 · 전설", "Jade Summon · Legendary" },
	{ "옥패 소환", "Jade Summon" },
	{ "옥패 충전!", "Jade Charged!" },
	{ "옥패 +", "Jade +" },
	{ "옥패가 부족합니다 (필요 ", "Not enough jade (need " },
	{ " · 보유 ", " · have " },
	{ "어좌 복원!", "Throne Restored!" },
	{ "HP 50% 회복 · 최대 HP +150", "healed 50% · +150 max HP" },
	{ "게임패스 해금!", "Game Pass Unlocked!" },
	{ "게임패스 해금: ", "Game pass unlocked: " },
	{ "질주 옥새", "Swift Seal" },
	{ "이동 속도 2배 (영구)", "2x walk speed (permanent)" },
	{ "왕실 후원", "Royal Patron" },
	{ "금전·경험치 획득 +25% (영구)", "+25% gold & EXP (permanent)" },
	{ "행운의 옥패", "Lucky Jade" },
	{ "소환 천장 30회 · 전설 확률 1.5배", "Pity at 30 · 1.5x legendary rate" },
	{ "이미 보유 중인 게임패스입니다", "You already own this game pass" },
	{ "알 수 없는 상품입니다", "Unknown product" },
	{ "첫 전투!", "First Battle!" },
	{ "역병 균열 개방!", "Plague Rift Opened!" },
	{ "역병 균열!", "Plague Rift!" },
	{ "전설 영웅 강림!", "Legendary Hero!" },
	{ "황금 도깨비 출현!", "Golden Goblin Appeared!" },
	{ "황금 도깨비 처치!", "Golden Goblin Slain!" },
	{ "황금 도깨비가 나타났습니다! 놓치지 마세요", "A golden goblin appeared! Don't miss it" },
	{ "황금 도깨비를 놓쳤습니다…", "The golden goblin escaped…" },
	{ "창귀 대장 처치!", "Wraith Captain Slain!" },
	{ "창귀 대장이 쓰러졌습니다!", "The wraith captain has fallen!" },
	{ "왕 등극!", "Coronation!" },
	{ "어좌가 함락되었습니다… 진지를 재정비하세요", "The throne has fallen… regroup and rebuild" },
	{ "님이 왕좌에 올랐습니다! 궁궐이 새 주인을 맞이합니다", " takes the throne! The palace has a new master" },
	{ "님이 정전 어좌의 주인이 되었습니다", " now holds the throne hall" },
	{ "저장소에 연결하지 못해 이번 판은 저장되지 않습니다", "Could not reach DataStore — this run will not be saved" },
	{ "건설 터 가까이로 이동하세요", "Move closer to a build pad" },
	{ "가까이에 자원 노드가 없습니다", "No resource node nearby" },
	{ "자원 노드 가까이로 이동하세요", "Move closer to a resource node" },
	{ "이미 웨이브가 진행 중입니다", "A wave is already running" },
	{ "조금 뒤에 다시 채집하세요", "Gather again in a moment" },
	{ "이미 캐낸 자원입니다", "This node is already harvested" },
	{ "이미 건물이 있는 터입니다", "This pad already has a building" },
	{ "터를 찾지 못했습니다", "Build pad not found" },
	{ "이 터에 건물이 없습니다", "No building on this pad" },
	{ "알 수 없는 건물입니다", "Unknown building" },
	{ "이미 최고 레벨입니다", "Already at max level" },
	{ "재화가 부족합니다", "Not enough resources" },
	{ "이미 왕입니다 — 더 오를 신분이 없습니다", "You are already King — no higher rank" },
	{ "이미 왕입니다", "You are already King" },
	{ "승급 조건 부족 — 금전 ", "Promotion needs " },
	{ "승급 조건 부족", "Promotion requirements not met" },
	{ "영지 — 4인이 정문 좌/우·동문·서문을 나눠 지킵니다", " territory — four players split Gate L/R, East and West gates" },
	{ "영지에 함께합니다! 4인이 자리를 나눠 어좌를 지킵니다", " territory join you! Four players split the throne's defense" },
	{ "의병 3명이 함께합니다! 위의 [웨이브 시작]을 눌러 첫 전투를 해보세요", "3 militia joined you! Press [Start Wave] above for your first fight" },
	{ "의병 3명이 ", "3 militia arrived at " },
	{ "건설 완료 (", "built (" },
	{ "번 터)", " pad)" },
	{ "철거 완료", "Demolished" },
	{ "환급", "refunded" },
	{ "업그레이드!", "upgraded!" },
	{ "출석 ", "Attendance day " },
	{ "일차!", "!" },
	{ "7일 연속 보너스!", "7-day streak bonus!" },
	{ "내일도 오면 보상이 커집니다", "come back tomorrow for a bigger reward" },
	{ "협동 클리어 보너스", "Co-op clear bonus" },
	{ "명 참여", " players" },
	{ "클리어! ", "cleared! " },
	{ "신속의 구슬 — ", "Haste orb — " },
	{ "초 공격 속도 증가", "s attack speed up" },
	{ "구슬 +", "orb +" },
	{ "황금 도깨비", "Golden Goblin" },
	{ "도박 성공! 보유 금전 2배", "Gamble won! Gold doubled" },
	{ "도박 실패… 변화 없음", "Gamble lost… no change" },
	{ "도박 실패… 아무 일도 일어나지 않았다", "Gamble lost… nothing happened" },
	{ "어명 실패", "Edict failed" },
	{ "어명 [", "Edict [" },
	{ "] 하달!", "] issued!" },
	{ " 피의 칙령!", " Edict of Blood!" },
	{ "피의 칙령!", "Edict of Blood!" },
	{ "어좌 최대 HP -20% · 아군 전체 공격력 +50%", "Throne max HP -20% · all allies +50% attack" },
	{ "SKILL 재사용 대기 ", " on cooldown " },
	{ "재사용 대기 ", "cooldown " },
	{ "억척 채집! ", "Grinding Gather! " },
	{ "초간 획득 2배", "s double gains" },
	{ "시전 대박! ", "Cast Jackpot! " },
	{ "일섬 검기! ", "Triple Moon Slash! " },
	{ "화차 일제사격! ", "Hwacha Volley! " },
	{ "기 베기", " foes cut" },
	{ "발", " shells" },
	{ "어명! 적 ", "Royal Edict! " },
	{ "기 밀치기 · 금위군 ", " foes pushed · " },
	{ "기 · 공격력 +60%", " guards · +60% attack" },
	{ "기 회복", " allies healed" },
	{ "전용 스킬 [", " exclusive skill [" },
	{ "] 사용 가능", "] unlocked" },
	{ "승급! 전용 스킬 [", "Promoted! Exclusive skill [" },
	{ "즉시 승급 → ", "Instant promotion → " },
	{ "황금 화차 소환!", "Golden Hwacha summoned!" },
	{ "천벌 부적 — 적 ", "Heaven's Wrath — " },
	{ "기 타격", " foes hit" },
	{ "적 전체 ", "all foes " },
	{ "전설 영웅 강림! ", "Legendary hero! " },
	{ "(체력·공격력 2배)", "(2x HP & attack)" },
	{ " · 체력·공격력 2배", " · 2x HP & attack" },
	{ "목재 +", "Wood +" },
	{ "석재 +", "Stone +" },
	{ "합성 완성! 체력·공격력 대폭 상승", " merge complete! HP & attack greatly boosted" },
	{ "1기 추가 소환", " extra unit summoned" },
	{ "기가 정문을 지킨다 · 약화 좀비 ", " militia hold the gate · " },
	{ "기가 정문을 지킨다", " militia hold the gate" },
	{ "약화 좀비 ", "weakened zombies " },
	{ "무료 의병 ", "Free militia x" },
	{ "기 소환 — 정문 앞 첫 전투 시작!", " summoned — first fight at the gate!" },
	{ "정문 앞 첫 전투 시작!", "first fight at the gate!" },
	{ "대광장·연못에서 ", "At the plaza and pond, " },
	{ "기 솟아납니다", " foes rise" },
	{ "역병 균열", "Plague Rift" },
	{ "내부에서 ", "From within, " },
	{ "기 출현", " foes appeared" },
	{ "초 안에 처치하면 대량 전리품", "s to slay it for a big reward" },
	{ "4방위 총공세 · 창귀 대장 출현!", "Four-front assault · Wraith Captain!" },
	{ "4방위 습격 · 갑옷 좀비와 독안개 술사", "Four-front raid · armored zombies and shamans" },
	{ "협동 자리: ", "Co-op post: " },
	{ "VIP 모의 구매 — 5분간 금전·경험치 2배", "Sandbox VIP — 2x gold & EXP for 5 min" },
	{ "옥패가 부족합니다", "Not enough jade" },
	{ "옥패를 모두 사용했습니다", "Out of jade" },
	{ "상품 ID가 아직 연결되지 않았습니다", "Product ID is not connected yet" },
	{ "처치", "Kills" },
	{ "건설 완료", "Built" },
	{ "목재 ", "Wood " },
	{ "석재 ", "Stone " },
	{ "경험치", "EXP" },
	{ "웨이브 ", "Wave " },
	{ "정문 좌", "Gate Left" }, { "정문 우", "Gate Right" },
	{ "동문", "East Gate" }, { "서문", "West Gate" }, { "북문", "North Gate" },
	{ "정문", "Gate" }, { "대광장", "Great Plaza" }, { "연못 누각", "Pond Pavilion" },
	{ "정전 어좌", "Throne Hall" }, { "뒷산 성곽", "Ridge Rampart" },
	{ "주점", "Tavern" }, { "상점", "Guild Shop" }, { "대장간", "Forge" },
	{ "병영", "Barracks" }, { "사격장", "Archery Range" }, { "망루", "Watchtower" },
	{ "의병", "Militia" }, { "창병", "Spearman" }, { "궁수", "Archer" },
	{ "포수", "Gunner" }, { "화차", "Hwacha" }, { "금위군", "Royal Guard" },
	{ "번개 무당", "Storm Shaman" },
	{ "노비", "Slave" }, { "양민", "Commoner" }, { "무관", "Officer" },
	{ "대신", "Minister" }, { "왕", "King" },
	{ "억척 채집", "Grinding Gather" }, { "민생의 숨결", "Breath of the People" },
	{ "삼연월 검기", "Triple Moon Slash" }, { "화차 일제사격", "Hwacha Volley" },
	{ "금룡 천뢰", "Golden Dragon Thunder" },
	{ "냥", " Gold" },
}

local function plainReplace(s, from, to)
	if from == "" then return s end
	local out, i = {}, 1
	while true do
		local a, b = s:find(from, i, true)
		if not a then
			out[#out + 1] = s:sub(i)
			break
		end
		out[#out + 1] = s:sub(i, a - 1)
		out[#out + 1] = to
		i = b + 1
	end
	return table.concat(out)
end

local phrasesSorted = nil
local function phrases()
	if phrasesSorted then return phrasesSorted end
	local copy = {}
	for i, pair in ipairs(Shared.PHRASES) do copy[i] = pair end
	table.sort(copy, function(a, b)
		if #a[1] == #b[1] then return a[1] < b[1] end
		return #a[1] > #b[1]
	end)
	phrasesSorted = copy
	return phrasesSorted
end

function Shared.tr(lang, text)
	if lang ~= "en" then return text end
	if text == nil then return "" end
	local s = tostring(text)
	for _, pair in ipairs(phrases()) do
		if s:find(pair[1], 1, true) then s = plainReplace(s, pair[1], pair[2]) end
	end
	return s
end

-- ================================================================ V5 : 영구 유닛 도감 · 덱 4칸 · 코드 · 일일 임무 · 스테이지
-- 사파리판(palace-world/index.html)의 HEROES / CODES / MISSIONS / STAGES 와 같은 표를 쓴다.
Shared.VERSION = "5.0"
Shared.DECK_SLOTS = 4
Shared.REMOTES.PROGRESS = "PalaceProgress"   -- 클라이언트 ↔ 09_Progression (덱 · 코드 · 임무 · 스테이지 · 2배속)

-- 전투 2배속 게임패스 (id = 0 → Studio 테스트 모드에서 무료)
Shared.GAMEPASSES.GameSpeed2x = {
	id = 0, icon = "⏩", name = "전투 2배속", nameEn = "Battle 2x Speed",
	desc = "전투 속도 2배 (영구)", descEn = "2x battle speed (permanent)",
}
Shared.GAMEPASS_ORDER = { "DoubleSpeed", "VIPRoyal", "LuckySummon", "GameSpeed2x", "GoldenSlot" }

-- V8: 황금 패스 — 덱 5번째 황금 칸 해금 (영구)
Shared.GAMEPASSES.GoldenSlot = {
	id = 0, icon = "🌟", name = "황금 패스", nameEn = "Golden Pass",
	desc = "덱 5번째 황금 칸 해금 (영구)", descEn = "Unlocks the 5th golden deck slot (permanent)",
}

-- ---------------------------------------------------------------- 영웅 카드 (영구 수집)
Shared.HEROES = {
	{ id = "h_militia", tier = "common", unitKind = "uibyeong", icon = "🛡️", mul = 1.10, ko = "정문 의병장", en = "Gate Militia Captain" },
	{ id = "h_archer", tier = "common", unitKind = "gungsu", icon = "🏹", mul = 1.10, ko = "성곽 궁수", en = "Rampart Archer" },
	{ id = "h_drummer", tier = "common", unitKind = "uibyeong", icon = "🥁", mul = 1.18, ko = "북문 북수", en = "North Gate Drummer" },
	{ id = "h_spear", tier = "rare", unitKind = "changbyeong", icon = "⚔️", mul = 1.22, ko = "금군 창병", en = "Guard Spearman" },
	{ id = "h_shaman", tier = "rare", unitKind = "bolt", icon = "⚡", mul = 1.20, ko = "번개 무당", en = "Storm Shaman" },
	{ id = "h_ranger", tier = "rare", unitKind = "gungsu", icon = "🎯", mul = 1.30, ko = "백발 신궁", en = "Deadeye Ranger" },
	{ id = "h_gunner", tier = "epic", unitKind = "posu", icon = "💥", mul = 1.35, ko = "화포 포수", en = "Cannon Gunner" },
	{ id = "h_hwacha", tier = "epic", unitKind = "hwacha", icon = "🔥", mul = 1.30, ko = "화차 장인", en = "Hwacha Master" },
	{ id = "h_guard", tier = "epic", unitKind = "geumwi", icon = "🛡️", mul = 1.35, ko = "금위군 대장", en = "Royal Guard Captain" },
	{ id = "h_dragon", tier = "legendary", unitKind = "geumwi", icon = "🐉", mul = 1.75, ko = "금룡 장군", en = "Golden Dragon General" },
	{ id = "h_thunder", tier = "legendary", unitKind = "bolt", icon = "🌩️", mul = 1.70, ko = "천벌 무당", en = "Heaven's Wrath Shaman" },
	{ id = "h_goldhwacha", tier = "legendary", unitKind = "hwacha", icon = "👑", mul = 1.65, ko = "황금 화차", en = "Golden Hwacha" },
}
Shared.HERO_BY_ID = {}
for _, h in ipairs(Shared.HEROES) do Shared.HERO_BY_ID[h.id] = h end

function Shared.heroPoolOf(tier)
	local out = {}
	for _, h in ipairs(Shared.HEROES) do
		if h.tier == tier then out[#out + 1] = h end
	end
	return out
end

function Shared.heroName(id, lang)
	local h = Shared.HERO_BY_ID[id]
	if not h then return tostring(id) end
	return (lang == "en" and h.en) or h.ko
end

-- 황금 변이는 능력치 1.6배
function Shared.heroMul(id, golden)
	local h = Shared.HERO_BY_ID[id]
	if not h then return 1 end
	return h.mul * (golden and 1.6 or 1)
end

-- ---------------------------------------------------------------- 프로모션 코드
Shared.CODES = {
	WELCOME = { jade = 100, gold = 500, ko = "환영의 옥패", en = "Welcome Jade" },
	PALACE2026 = { jade = 200, gold = 1000, ko = "궁궐 2026", en = "Palace 2026" },
	KING = { jade = 300, gold = 2000, ko = "왕의 하사품", en = "King's Gift" },
}
Shared.CODE_ORDER = { "WELCOME", "PALACE2026", "KING" }

-- 사용 이력을 받아 코드를 판정한다 (저장은 호출한 쪽이 한다) — 순수 함수라 테스트하기 쉽다
function Shared.redeemCode(usedCodes, raw)
	local code = tostring(raw or ""):gsub("%s+", ""):upper()
	if code == "" then return { ok = false, reason = "empty" } end
	local entry = Shared.CODES[code]
	if not entry then return { ok = false, reason = "invalid" } end
	usedCodes = usedCodes or {}
	if usedCodes[code] then return { ok = false, reason = "used", code = code } end
	usedCodes[code] = true
	return { ok = true, code = code, jade = entry.jade, gold = entry.gold }
end

-- ---------------------------------------------------------------- 일일 임무
Shared.MISSIONS = {
	{ id = "kill20", goal = 20, jade = 60, icon = "☠️", ko = "좀비 20기 처치", en = "Slay 20 foes" },
	{ id = "wave3", goal = 3, jade = 80, icon = "🌊", ko = "웨이브 3 도달", en = "Reach wave 3" },
	{ id = "merge1", goal = 1, jade = 50, icon = "✨", ko = "유닛 합성 1회", en = "Merge 1 unit" },
}
Shared.MISSION_BY_ID = {}
for _, m in ipairs(Shared.MISSIONS) do Shared.MISSION_BY_ID[m.id] = m end

-- ---------------------------------------------------------------- 스테이지 · 난이도
Shared.STAGES = {
	normal = { icon = "⚔️", hp = 1.0, atk = 1.0, gold = 1.0, ko = "보통", en = "Normal",
		descKo = "표준 난이도 · 보상 x1.0", descEn = "Standard · rewards x1.0" },
	hard = { icon = "🔥", hp = 1.6, atk = 1.35, gold = 1.6, ko = "어려움", en = "Hard",
		descKo = "적 체력 x1.6 · 보상 x1.6", descEn = "Foe HP x1.6 · rewards x1.6" },
	nightmare = { icon = "💀", hp = 2.4, atk = 1.8, gold = 2.4, ko = "악몽", en = "Nightmare",
		descKo = "적 체력 x2.4 · 보상 x2.4", descEn = "Foe HP x2.4 · rewards x2.4" },
	infinite = { icon = "♾️", hp = 3.2, atk = 2.3, gold = 3.2, ko = "무한", en = "Infinite",
		descKo = "무한 웨이브 · 보상 x3.2", descEn = "Endless waves · rewards x3.2" },
}
Shared.STAGE_ORDER = { "normal", "hard", "nightmare", "infinite" }

function Shared.stageMul(id, field)
	local st = Shared.STAGES[id] or Shared.STAGES.normal
	return st[field] or 1
end

-- 전투 2배속: 게임패스 보유 또는 Studio 테스트 패스가 켜져 있으면 2
function Shared.speedMul(passes)
	if passes and (passes.GameSpeed2x or passes.Speed2x) then return 2 end
	return 1
end

function Shared.todayKey(now)
	local t = os.date("*t", now or os.time())
	return string.format("%04d-%02d-%02d", t.year, t.month, t.day)
end

-- ---------------------------------------------------------------- V5 HUD 문구
kv("hud.speed", "2배속", "2x")
kv("hud.auto", "자동", "Auto")
kv("lobby.title", "궁궐 로비", "Palace Lobby")
kv("lobby.tabStage", "스테이지", "Stage")
kv("lobby.tabDeck", "덱", "Deck")
kv("lobby.tabMission", "임무", "Missions")
kv("lobby.tabCode", "코드", "Codes")
kv("lobby.sub", "난이도를 고르고 덱을 정비한 뒤 웨이브를 시작하세요", "Pick a stage, tune your deck, then start the wave")
kv("lobby.best", "최고 웨이브 %d", "best wave %d")
kv("lobby.pick", "선택", "Pick")
kv("lobby.selected", "선택됨", "Selected")
kv("lobby.deckSlots", "출전 덱 %d/%d", "Battle deck %d/%d")
kv("lobby.summonDeck", "덱 소환", "Summon deck")
kv("deck.empty", "카드가 없습니다 — 옥패 소환에서 영웅 카드를 뽑으세요", "No cards yet — pull hero cards in Jade Summon")
kv("deck.equip", "장착", "Equip")
kv("deck.unequip", "해제", "Unequip")
kv("deck.owned", "보유 %d장", "owned %d")
kv("deck.stat", "공격·체력 x%.2f", "ATK & HP x%.2f")
kv("deck.full", "덱이 가득 찼습니다 (4칸)", "Deck is full (4 slots)")
kv("mission.claim", "받기", "Claim")
kv("mission.claimed", "완료", "Claimed")
kv("mission.unmet", "미달성", "Not yet")
kv("mission.progress", "%d / %d · 옥패 %d", "%d / %d · %d jade")
kv("mission.reset", "%s 초기화", "resets %s")
kv("code.placeholder", "코드를 입력하세요", "Enter a code")
kv("code.redeem", "사용", "Redeem")
kv("code.ok", "코드 사용! 옥패 +%d · 금전 +%d", "Code redeemed! Jade +%d · Gold +%d")
kv("code.used", "이미 사용한 코드입니다", "Code already used")
kv("code.invalid", "알 수 없는 코드입니다", "Unknown code")
kv("code.empty", "코드를 입력하세요", "Enter a code")
kv("code.list", "사용 가능한 코드: WELCOME · PALACE2026 · KING", "Available codes: WELCOME · PALACE2026 · KING")
kv("code.gain", "옥패 %d · 금전 %d", "Jade %d · Gold %d")
kv("speed.on", "전투 2배속 켜짐", "Battle 2x speed ON")
kv("speed.off", "보통 속도", "Normal speed")
kv("auto.on", "웨이브 자동 시작", "Auto wave ON")
kv("auto.off", "웨이브 수동", "Auto wave OFF")

-- ================================================================ V6 : 트렌디 HUD · 4칸 장비 · 위인 소환
-- 사파리판(palace-world/index.html)의 GEAR / HERO_SKILLS 와 같은 표를 쓴다.
Shared.VERSION = "6.0"  -- (V7 에서 7.0 으로 올린다 — 파일 끝 V7 절 참고)

-- ---------------------------------------------------------------- 장비 4칸
Shared.GEAR_SLOTS = { "weapon", "hat", "cape", "aura" }
Shared.GEAR_SLOT_NAMES = {
	weapon = { ko = "무기", en = "Weapon", icon = "⚔" },
	hat = { ko = "모자", en = "Hat", icon = "👑" },
	cape = { ko = "망토", en = "Back Cape", icon = "🧣" },
	aura = { ko = "오라", en = "Accessory", icon = "💠" },
}
Shared.GEAR_RARITY_ORDER = { "common", "rare", "epic", "legendary", "mythic" }
Shared.GEAR_RARITY = {
	common = { ko = "일반", en = "Common", p = 0, r = 195, g = 203, b = 220 },
	rare = { ko = "희귀", en = "Rare", p = 1, r = 124, g = 192, b = 255 },
	epic = { ko = "영웅", en = "Epic", p = 2, r = 208, g = 162, b = 255 },
	legendary = { ko = "전설", en = "Legendary", p = 3, r = 255, g = 214, b = 106 },
	mythic = { ko = "신화", en = "Mythic", p = 4, r = 255, g = 134, b = 214 },
}

-- 장비 15종 (atk·rng·spd·crit 는 퍼센트)
Shared.GEAR = {
	{ id = "iron_sword", slot = "weapon", rarity = "common", icon = "⚔️", model = "sword", atk = 12, ko = "조선 철검", en = "Iron Sword" },
	{ id = "jade_bow", slot = "weapon", rarity = "rare", icon = "🏹", model = "bow", atk = 18, rng = 8, ko = "옥 궁", en = "Jade Bow" },
	{ id = "lightning_spear", slot = "weapon", rarity = "epic", icon = "⚡", model = "spear", atk = 34, spd = 6, ko = "뇌전 창", en = "Lightning Spear" },
	{ id = "dragon_flame_sword", slot = "weapon", rarity = "mythic", icon = "🔥", model = "blade", atk = 85, crit = 10, ko = "용염검", en = "Dragon Flame Sword" },
	{ id = "joseon_blade", slot = "weapon", rarity = "legendary", icon = "🗡️", model = "sword", atk = 62, crit = 8, ko = "조선 명검", en = "Joseon Master Blade" },
	{ id = "bamboo_hat", slot = "hat", rarity = "common", icon = "🎋", model = "bamboo", rng = 6, ko = "죽립", en = "Bamboo Hat" },
	{ id = "warrior_helm", slot = "hat", rarity = "rare", icon = "🪖", model = "helm", atk = 8, rng = 8, ko = "무사 투구", en = "Warrior Helm" },
	{ id = "winged_royal_cap", slot = "hat", rarity = "epic", icon = "🪶", model = "wingcap", rng = 18, spd = 4, ko = "익선관", en = "Winged Royal Cap" },
	{ id = "gwangmu_crown", slot = "hat", rarity = "legendary", icon = "👑", model = "crown", rng = 45, ko = "광무관", en = "Gwangmu Crown" },
	{ id = "crimson_cape", slot = "cape", rarity = "rare", icon = "🧣", model = "cape", atk = 10, ko = "진홍 망토", en = "Crimson Cape" },
	{ id = "silk_robe", slot = "cape", rarity = "epic", icon = "🥻", model = "robe", spd = 12, ko = "비단 도포", en = "Silk Robe" },
	{ id = "neon_dragon_cape", slot = "cape", rarity = "mythic", icon = "🐉", model = "dragoncape", rng = 25, atk = 20, ko = "네온 용 망토", en = "Neon Dragon Cape" },
	{ id = "turtle_flag", slot = "cape", rarity = "legendary", icon = "⚓", model = "dragoncape", atk = 28, rng = 12, ko = "거북선 깃발", en = "Turtle Ship Flag" },
	{ id = "yongpo_robe", slot = "cape", rarity = "mythic", icon = "🟡", model = "robe", atk = 30, spd = 15, crit = 6, ko = "용포 도포", en = "Dragon Robe" },
	{ id = "jade_charm", slot = "aura", rarity = "rare", icon = "🔮", model = "charm", crit = 8, ko = "옥 부적", en = "Jade Charm" },
	{ id = "white_tiger_aura", slot = "aura", rarity = "epic", icon = "🐯", model = "tigeraura", atk = 15, crit = 6, ko = "백호 오라", en = "White Tiger Aura" },
	{ id = "jade_dragon_aura", slot = "aura", rarity = "legendary", icon = "💠", model = "jadeaura", spd = 30, ko = "청룡 오라", en = "Jade Dragon Aura" },
	{ id = "storm_spirit_aura", slot = "aura", rarity = "mythic", icon = "🌩️", model = "stormaura", atk = 10, spd = 18, crit = 12, ko = "뇌신 오라", en = "Storm Spirit Aura" },
}
Shared.GEAR_BY_ID = {}
for _, item in ipairs(Shared.GEAR) do Shared.GEAR_BY_ID[item.id] = item end
Shared.STARTER_GEAR = { "iron_sword", "bamboo_hat" }

function Shared.gearName(id, lang)
	local item = Shared.GEAR_BY_ID[id]
	if not item then return tostring(id) end
	return (lang == "en" and item.en) or item.ko
end

function Shared.gearRarityName(rarity, lang)
	local r = Shared.GEAR_RARITY[rarity]
	if not r then return tostring(rarity) end
	return (lang == "en" and r.en) or r.ko
end

function Shared.gearPoolOf(rarity)
	local out = {}
	for _, item in ipairs(Shared.GEAR) do
		if item.rarity == rarity then out[#out + 1] = item end
	end
	return out
end

function Shared.gearSlotPool(slot)
	local out = {}
	for _, item in ipairs(Shared.GEAR) do
		if item.slot == slot then out[#out + 1] = item end
	end
	return out
end

-- 장비 한 벌의 점수 (최적 장착용)
function Shared.gearScore(item)
	if not item then return -1 end
	local r = Shared.GEAR_RARITY[item.rarity] or Shared.GEAR_RARITY.common
	return (item.atk or 0) + (item.rng or 0) * 0.9 + (item.spd or 0) * 0.8 + (item.crit or 0) * 1.2 + r.p * 6
end

-- equipped = { weapon = "id", hat = "id", ... } → 합산 능력치(%)
function Shared.gearStatTotals(equipped)
	local out = { atk = 0, rng = 0, spd = 0, crit = 0 }
	if type(equipped) ~= "table" then return out end
	for _, slot in ipairs(Shared.GEAR_SLOTS) do
		local item = Shared.GEAR_BY_ID[equipped[slot]]
		if item then
			out.atk = out.atk + (item.atk or 0)
			out.rng = out.rng + (item.rng or 0)
			out.spd = out.spd + (item.spd or 0)
			out.crit = out.crit + (item.crit or 0)
		end
	end
	return out
end

-- 능력치 배율: atk·rng·spd 는 1 + %/100, crit 은 가산 확률
function Shared.gearMul(equipped, key)
	local totals = Shared.gearStatTotals(equipped)
	return 1 + (totals[key] or 0) / 100
end

-- 보유 장비 중 그 칸의 최강 장비
function Shared.gearBest(owned, slot)
	local best, bestScore = nil, -1
	for _, item in ipairs(Shared.GEAR) do
		if item.slot == slot and owned and owned[item.id] then
			local score = Shared.gearScore(item)
			if score > bestScore then best, bestScore = item, score end
		end
	end
	return best
end

-- ---------------------------------------------------------------- 위인 전용 스킬 (거상식 위인 소환)
Shared.HERO_SKILLS = {
	crane = { id = "crane", cd = 14, icon = "💥", ko = "학익진 포격", en = "Crane Wing Bombardment",
		descKo = "넓은 범위 포격 + 화상 지대", descEn = "Wide cannon blast + burning ground" },
	salsu = { id = "salsu", cd = 13, icon = "🌊", ko = "살수 수공", en = "Salsu Flood",
		descKo = "파도 광역 피해 + 둔화", descEn = "Tidal AoE damage + slow" },
	gwijoo = { id = "gwijoo", cd = 12, icon = "⚡", ko = "귀주 천뢰", en = "Gwijoo Thunder",
		descKo = "다중 연쇄 번개", descEn = "Multi-target chain lightning" },
	elixir = { id = "elixir", cd = 15, icon = "🌿", ko = "동의보감 비술", en = "Royal Elixir",
		descKo = "어좌 회복 + 아군 공속 증가", descEn = "Heal throne + ally attack speed" },
	hwangsan = { id = "hwangsan", cd = 11, icon = "🩸", ko = "황산벌 결사", en = "Final Charge",
		descKo = "단일 강타 치명타", descEn = "Massive critical cleave" },
	hunmin = { id = "hunmin", cd = 16, icon = "📜", ko = "훈민정음 어명", en = "Hunminjeongeum Edict",
		descKo = "전장 2초 기절 + 아군 훈속·경험치 +40%", descEn = "Field-wide 2s stun + ally attack speed & EXP +40%" },
	hwarang = { id = "hwarang", cd = 12, icon = "🗡️", ko = "화랑 통일검", en = "Hwarang Unification Blade",
		descKo = "난무 검격 5연타 + 아군 치명타 +20%", descEn = "Five-hit sword storm + ally crit rate +20%" },
	tangeum = { id = "tangeum", cd = 9, icon = "🐎", ko = "탄금대 기병돌격", en = "Tangeum Cavalry Charge",
		descKo = "직선 돌격 + 출혈 (쿨이 가장 짧다)", descEn = "Line charge + bleed (shortest cooldown)" },
}

-- 위인 5인 — 덱에 넣으면 전장에서 전용 스킬을 자동으로 쓴다
local GREAT_FIGURES = {
	{ id = "h_yisunsin", tier = "mythic", unitKind = "geumwi", icon = "⚓", mul = 2.05, skill = "crane", ko = "이순신", en = "Admiral Yi Sun-sin" },
	{ id = "h_gangamchan", tier = "legendary", unitKind = "bolt", icon = "🌩️", mul = 1.66, skill = "gwijoo", ko = "강감찬", en = "Gen. Gang Gam-chan" },
	{ id = "h_eulji", tier = "legendary", unitKind = "changbyeong", icon = "🌊", mul = 1.62, skill = "salsu", ko = "을지문덕", en = "Gen. Eulji Mundeok" },
	{ id = "h_heojun", tier = "epic", unitKind = "uibyeong", icon = "🌿", mul = 1.40, skill = "elixir", ko = "허준", en = "Royal Physician Heo Jun" },
	{ id = "h_gyebaek", tier = "epic", unitKind = "changbyeong", icon = "🩸", mul = 1.38, skill = "hwangsan", ko = "계백", en = "Gen. Gyebaek" },
}
for _, hero in ipairs(GREAT_FIGURES) do
	if not Shared.HERO_BY_ID[hero.id] then
		table.insert(Shared.HEROES, hero)
		Shared.HERO_BY_ID[hero.id] = hero
	end
end
Shared.GREAT_FIGURES = GREAT_FIGURES

function Shared.heroSkillOf(heroId)
	local hero = Shared.HERO_BY_ID[heroId]
	if not hero or not hero.skill then return nil end
	return Shared.HERO_SKILLS[hero.skill]
end

function Shared.heroSkillName(heroId, lang)
	local sk = Shared.heroSkillOf(heroId)
	if not sk then return "" end
	return (lang == "en" and sk.en) or sk.ko
end

function Shared.heroSkillDesc(heroId, lang)
	local sk = Shared.heroSkillOf(heroId)
	if not sk then return "" end
	return (lang == "en" and sk.descEn) or sk.descKo
end

-- 장비 코드: GEAR2026 (장비 3종 + 옥패·금전)
Shared.CODES.GEAR2026 = { jade = 100, gold = 500, gear = { "jade_bow", "crimson_cape", "jade_charm" },
	ko = "장비 하사품", en = "Gear Grant" }
-- V8: 황금 5번째 덱 칸 (덱 5번째 칸 해금)
Shared.CODES.HERO5 = { jade = 150, gold = 800, slot5 = true, ko = "황금 다섯째 칸", en = "Golden Fifth Slot" }
Shared.CODE_ORDER = { "WELCOME", "PALACE2026", "KING", "GEAR2026", "HERO5" }

-- V6 HUD 문구
kv("lobby.tabGear", "장비", "Gear")
kv("gear.title", "장비 · 4칸", "Gear Loadout")
kv("gear.sub", "4칸 장비를 장착하면 캐릭터에 실제로 붙고 공격력·사거리·속도·치명타가 오릅니다",
	"Equip 4 slots — gear attaches to your character and raises ATK, RNG, SPD and CRIT")
kv("gear.stats", "능력치 보너스", "Stat boosts")
kv("gear.equip", "장착", "Equip")
kv("gear.unequip", "해제", "Unequip")
kv("gear.equipBest", "최적 장착", "Equip best")
kv("gear.unequipAll", "전체 해제", "Unequip all")
kv("gear.ownedCount", "보유 %d/%d", "collection %d/%d")
kv("gear.empty", "이 칸 장비가 없습니다 — 소환·상점·보스에서 얻습니다", "No gear for this slot yet")
kv("gear.equipped", "장착 중", "EQUIPPED")
kv("gear.dup", "중복 장비 → 옥패 %d", "Duplicate → %d jade")
kv("gear.got", "장비 획득! %s", "Gear obtained! %s")
kv("gear.bestDone", "최적 장착 완료 · %d칸 교체", "Equip best · %d slots set")
kv("gear.bestNone", "이미 최적 장비를 쓰고 있습니다", "Already using your best gear")
kv("gear.allOff", "장비를 모두 해제했습니다", "All gear unequipped")
kv("gear.noneOn", "장착한 장비가 없습니다", "No gear equipped")
kv("hero.tabTitle", "위인 소환", "Great Figures")
kv("hero.burst", "위인 스킬", "Hero skills")
kv("hero.burstCool", "위인 스킬 대기 %d초", "Hero skills cooling %ds")
kv("hero.noUnit", "위인 유닛이 없습니다 — 덱에 위인을 넣으세요", "No great-figure unit deployed — add one to your deck")
kv("hero.burstBanner", "위인 스킬!", "HERO SKILLS!")
kv("hero.cd", "쿨 %d초", "cd %ds")

-- V6: 서버가 보내는 한국어 문장 → 영어 (장비·위인)
local V6_PHRASES = {
	{ "학익진 포격", "Crane Wing Bombardment" },
	{ "살수 수공", "Salsu Flood" },
	{ "귀주 천뢰", "Gwijoo Thunder" },
	{ "동의보감 비술", "Royal Elixir" },
	{ "황산벌 결사", "Final Charge" },
	{ "위인 스킬!", "HERO SKILLS!" },
	{ "장비 획득!", "Gear drop!" },
	{ "최적 장착 완료", "Equip best" },
	{ "이순신", "Admiral Yi Sun-sin" },
	{ "강감찬", "Gen. Gang Gam-chan" },
	{ "을지문덕", "Gen. Eulji Mundeok" },
	{ "허준", "Royal Physician Heo Jun" },
	{ "계백", "Gen. Gyebaek" },
	{ "조선 철검", "Iron Sword" }, { "옥 궁", "Jade Bow" }, { "뇌전 창", "Lightning Spear" },
	{ "용염검", "Dragon Flame Sword" }, { "죽립", "Bamboo Hat" }, { "무사 투구", "Warrior Helm" },
	{ "익선관", "Winged Royal Cap" }, { "광무관", "Gwangmu Crown" }, { "진홍 망토", "Crimson Cape" },
	{ "비단 도포", "Silk Robe" }, { "네온 용 망토", "Neon Dragon Cape" }, { "옥 부적", "Jade Charm" },
	{ "백호 오라", "White Tiger Aura" }, { "청룡 오라", "Jade Dragon Aura" }, { "뇌신 오라", "Storm Spirit Aura" },
}
for _, pair in ipairs(V6_PHRASES) do
	table.insert(Shared.PHRASES, pair)
end

-- ================================================================ V7 : 1v1 PvP 결투장
-- 사파리판(palace-world/index.html)의 ARENA 절과 같은 표·같은 계산식을 쓴다.
Shared.VERSION = "7.0"
Shared.ARENA = {
	WIN_MIN = 25, WIN_MAX = 35,      -- 승리 시 점수
	LOSS = 10,                        -- 패배 시 점수 차감 (0 아래로는 내려가지 않는다)
	JADE_MIN = 30, JADE_MAX = 80,     -- 승리 옥패
	GOLD_WIN_MIN = 300, GOLD_WIN_MAX = 800,
	GOLD_LOSS_MIN = 60, GOLD_LOSS_MAX = 120,
	OPPONENTS = 3,                    -- 한 번에 보여 주는 상대 수
	MAX_ACTIONS = 60,                 -- 무승부 방지: 이 횟수를 넘으면 남은 체력 비율로 판정
	BASE_POWER = 100,
	HERO_POWER = 40,                  -- 영웅 1명당 (mul 배율)
	RANK_POWER = 40,                  -- 신분 1단계당
	BASE_HP = 520,                    -- 팀 체력 = BASE_HP + 전투력 × HP_PER_POWER
	HP_PER_POWER = 2.0,
	BASE_ATK = 70,                    -- 팀 공격 = BASE_ATK + 전투력 × ATK_PER_POWER
	ATK_PER_POWER = 0.22,
	CRIT_BASE = 0.10,
	CRIT_MULT = 1.8,
}

-- ---------------------------------------------------------------- 결투장 등급 5단계
Shared.ARENA_TIERS = {
	{ id = "trainee",    points = 0,    icon = "🥋", ko = "훈련병",   en = "Trainee",           r = 168, g = 196, b = 214 },
	{ id = "gatekeeper", points = 250,  icon = "🗡️", ko = "수문장",   en = "Gatekeeper",        r = 124, g = 192, b = 255 },
	{ id = "guard",      points = 700,  icon = "🛡️", ko = "금위군",   en = "Royal Guard",       r = 208, g = 162, b = 255 },
	{ id = "general",    points = 1500, icon = "⚔️", ko = "대장군",   en = "Grand General",     r = 255, g = 196, b = 74 },
	{ id = "inspector",  points = 3000, icon = "👑", ko = "어사대장", en = "Inspector Marshal", r = 255, g = 134, b = 214 },
}
Shared.ARENA_TIER_MAX = #Shared.ARENA_TIERS

-- 점수 → 등급 index (0 = 훈련병)
function Shared.arenaTierIndex(points)
	local p = tonumber(points) or 0
	local idx = 0
	for i = 1, #Shared.ARENA_TIERS do
		if p >= Shared.ARENA_TIERS[i].points then idx = i - 1 end
	end
	return idx
end

function Shared.arenaTier(points)
	return Shared.ARENA_TIERS[Shared.arenaTierIndex(points) + 1]
end

function Shared.arenaTierName(points, lang)
	local t = Shared.arenaTier(points)
	return (lang == "en" and t.en) or t.ko
end

-- 다음 등급까지 남은 점수 (최고 등급이면 0)
function Shared.arenaNextTier(points)
	local idx = Shared.arenaTierIndex(points)
	local nextTier = Shared.ARENA_TIERS[idx + 2]
	if not nextTier then return nil, 0 end
	return nextTier, math.max(0, nextTier.points - (tonumber(points) or 0))
end

-- ---------------------------------------------------------------- 전투력
-- 덱 4칸(황금 변이 포함) + 장비 4칸 능력치 + 신분으로 계산한다. 순수 함수.
function Shared.arenaPower(deck, cards, equipped, rank)
	local power = Shared.ARENA.BASE_POWER
	cards = cards or {}
	if type(deck) == "table" then
		for i = 1, math.min(#deck, Shared.DECK_SLOT_MAX or 5) do
			local entry = deck[i]
			local id = type(entry) == "table" and entry.id or entry
			local golden = type(entry) == "table" and entry.g or (cards[id] and cards[id].g) or false
			if id and Shared.HERO_BY_ID[id] then
				power = power + Shared.ARENA.HERO_POWER * Shared.heroMul(id, golden)
			end
		end
	end
	local totals = Shared.gearStatTotals(equipped)
	power = power + (totals.atk or 0) * 3 + (totals.rng or 0) * 2
		+ (totals.spd or 0) * 1.5 + (totals.crit or 0) * 2
	power = power + (tonumber(rank) or 0) * Shared.ARENA.RANK_POWER
	return math.floor(power + 0.5)
end

-- 대결에 나설 편성 (비어 있으면 의병장 1명)
function Shared.arenaSide(deck, cards, equipped, rank, name)
	cards = cards or {}
	local heroes = {}
	local sumMul = 0
	local syn = Shared.synBonus and Shared.synBonus(deck) or { atk = 1, cd = 1, crit = 0, critDmg = 1, boss = 1, heal = 0 }
	local ex = Shared.exclusiveBonus and Shared.exclusiveBonus(deck, equipped) or { crit = 0, heal = 0, craneAoe = 1, chain = 0, stun = 0, buffDur = 1 }
	if type(deck) == "table" then
		for i = 1, math.min(#deck, Shared.DECK_SLOT_MAX or 5) do
			local entry = deck[i]
			local id = type(entry) == "table" and entry.id or entry
			local golden = type(entry) == "table" and entry.g or (cards[id] and cards[id].g) or false
			local hero = Shared.HERO_BY_ID[id]
			if hero then
				local mul = Shared.heroMul(id, golden)
				local sk = Shared.heroSkillOf(id)
				heroes[#heroes + 1] = {
					id = id, icon = hero.icon, mul = mul, golden = golden and true or false,
					skill = sk and sk.id or nil, skillCd = 0,
				}
				sumMul = sumMul + mul
			end
		end
	end
	if #heroes == 0 then
		heroes[1] = { id = "h_militia", icon = "🛡️", mul = 1.10, golden = false, skillCd = 0 }
		sumMul = 1.10
	end
	local power = Shared.arenaPower(deck, cards, equipped, rank)
	local totals = Shared.gearStatTotals(equipped)
	local teamHp = Shared.ARENA.BASE_HP + power * Shared.ARENA.HP_PER_POWER
	local teamAtk = (Shared.ARENA.BASE_ATK + power * Shared.ARENA.ATK_PER_POWER) * (syn.atk or 1)
	local spd = 10 + (totals.spd or 0) / 6
	local per = {}
	for _, h in ipairs(heroes) do
		local share = h.mul / sumMul
		per[#per + 1] = {
			id = h.id, icon = h.icon, skill = h.skill, golden = h.golden,
			maxHp = teamHp * share, hp = teamHp * share,
			atk = teamAtk * share, spd = spd, skillCd = 0,
			meter = spd * (0.5 + 0.5 * (#per * 0.21 % 1)),
		}
	end
	return {
		name = name or "?", power = power, heroes = per,
		maxHp = teamHp, hp = teamHp,
		crit = Shared.ARENA.CRIT_BASE + (totals.crit or 0) / 100 + (syn.crit or 0) + (ex.crit or 0),
		critMult = Shared.ARENA.CRIT_MULT * (syn.critDmg or 1),
		cdMul = syn.cd or 1, buffAtk = 1, syn = syn, ex = ex,
		spd = spd,
	}
end

-- ---------------------------------------------------------------- 결정론적 대결 시뮬레이션
-- Park–Miller LCG — Lua(double)·JS 모두에서 정확히 같은 값이 나온다.
local function arenaRng(seed)
	local s = math.floor(tonumber(seed) or 1) % 2147483647
	if s <= 0 then s = s + 2147483646 end
	return function()
		s = (s * 16807) % 2147483647
		return (s - 1) / 2147483646
	end
end

local SKILL_ACTIONS = { crane = 3, gwijoo = 3, salsu = 3, elixir = 3, hwangsan = 2, hunmin = 3, hwarang = 2, tangeum = 2 }

local function aliveOf(side)
	local n = 0
	for _, h in ipairs(side.heroes) do if h.hp > 0 then n = n + 1 end end
	return n
end

local function totalOf(side)
	local t = 0
	for _, h in ipairs(side.heroes) do if h.hp > 0 then t = t + h.hp end end
	return t
end

local function lowestOf(side)
	local best = nil
	for _, h in ipairs(side.heroes) do
		if h.hp > 0 and (not best or h.hp < best.hp) then best = h end
	end
	return best
end

local function pickTarget(side, rnd)
	local alive = {}
	for _, h in ipairs(side.heroes) do if h.hp > 0 then alive[#alive + 1] = h end end
	if #alive == 0 then return nil end
	-- 70% 는 가장 약한 적, 30% 는 무작위 (마무리 위주)
	if rnd() < 0.7 then return lowestOf(side) end
	return alive[math.min(#alive, math.floor(rnd() * #alive) + 1)]
end

local function hit(side, hero, target, mult, kind, skill, rnd, critMult, events)
	if not target or target.hp <= 0 then return end
	local dmg = hero.atk * mult * (side.buffAtk or 1) * (0.88 + 0.24 * rnd())
	local crit = false
	if rnd() < (side.crit or 0) then crit = true; dmg = dmg * (side.critMult or critMult) end
	if side.ex and side.ex.boss then dmg = dmg * (1 + side.ex.boss * 0.5) end
	local before = target.hp
	target.hp = math.max(0, target.hp - dmg)
	events[#events + 1] = {
		kind = kind, side = side.tag, heroId = hero.id, skill = skill,
		targetId = target.id, targetIndex = nil, dmg = math.floor(dmg + 0.5), crit = crit,
		hp = math.floor(target.hp), maxHp = math.floor(target.maxHp),
		killed = target.hp <= 0 and before > 0 or false,
	}
end

-- aSide/bSide 는 arenaSide() 결과. 반환: { win, events, actions, aHp, bHp, winner }
function Shared.arenaDuel(aSide, bSide, seed)
	local rnd = arenaRng(seed)
	aSide.tag, bSide.tag = "a", "b"
	local events = {}
	local actions = 0
	local maxActions = Shared.ARENA.MAX_ACTIONS
	for _, s in ipairs({ aSide, bSide }) do
		for _, h in ipairs(s.heroes) do h.nextAt = (100 / math.max(1, h.spd)) * rnd() end
	end
	while actions < maxActions and aliveOf(aSide) > 0 and aliveOf(bSide) > 0 do
		actions = actions + 1
		-- 다음 차례: nextAt 이 가장 이른 영웅
		local actor, actorSide = nil, nil
		local actStart = #events + 1
		for _, s in ipairs({ aSide, bSide }) do
			for _, h in ipairs(s.heroes) do
				if h.hp > 0 and (not actor or h.nextAt < actor.nextAt) then actor, actorSide = h, s end
			end
		end
		if not actor then break end
		actor.nextAt = actor.nextAt + 100 / math.max(1, actor.spd)
		local foe = actorSide == aSide and bSide or aSide
		local ndx = { a = aSide, b = bSide }
		if actor.skill and actor.skillCd <= 0 and SKILL_ACTIONS[actor.skill] then
			actor.skillCd = math.floor(SKILL_ACTIONS[actor.skill] * (actorSide.cdMul or 1) + 0.5)
			local sk = actor.skill
			if sk == "elixir" then
				local healMul = 0.28 * (1 + (actorSide.ex and actorSide.ex.heal or 0) + ((actorSide.syn and actorSide.syn.heal or 0) > 0 and 0.2 or 0))
				for _, ally in ipairs(actorSide.heroes) do
					if ally.hp > 0 then
						local heal = math.min(ally.maxHp - ally.hp, ally.maxHp * healMul)
						ally.hp = ally.hp + heal
						if heal > 0 then
							events[#events + 1] = { kind = "heal", side = actorSide.tag, heroId = actor.id, skill = sk,
								targetId = ally.id, dmg = math.floor(heal + 0.5), crit = false,
								hp = math.floor(ally.hp), maxHp = math.floor(ally.maxHp) }
						end
					end
				end
			elseif sk == "crane" then
				local craneMult = 0.78 * (actorSide.ex and actorSide.ex.craneAoe or 1)
				for _, tgt in ipairs(foe.heroes) do hit(actorSide, actor, tgt, craneMult, "skill", sk, rnd, Shared.ARENA.CRIT_MULT, events) end
			elseif sk == "salsu" then
				for _, tgt in ipairs(foe.heroes) do
					hit(actorSide, actor, tgt, 0.62, "skill", sk, rnd, Shared.ARENA.CRIT_MULT, events)
					tgt.nextAt = tgt.nextAt + 14   -- 둔화
				end
			elseif sk == "gwijoo" then
				local hits = 2 + (actorSide.ex and actorSide.ex.chain or 0)
				for _ = 1, hits do hit(actorSide, actor, pickTarget(foe, rnd), 1.05, "skill", sk, rnd, Shared.ARENA.CRIT_MULT, events) end
			elseif sk == "hwangsan" then
				hit(actorSide, actor, pickTarget(foe, rnd), 2.3 * (1 + (actorSide.ex and actorSide.ex.boss or 0)), "skill", sk, rnd, Shared.ARENA.CRIT_MULT, events)
			elseif sk == "hunmin" then
				local stunT = 24 + (actorSide.ex and actorSide.ex.stun or 0) * 8
				for _, tgt in ipairs(foe.heroes) do
					if tgt.hp > 0 then
						hit(actorSide, actor, tgt, 0.7, "skill", sk, rnd, Shared.ARENA.CRIT_MULT, events)
						tgt.nextAt = tgt.nextAt + stunT
					end
				end
				actorSide.buffAtk = 1 + 0.4 * (actorSide.ex and actorSide.ex.buffDur or 1)
				for _, ally in ipairs(actorSide.heroes) do
					if ally.hp > 0 then ally.nextAt = math.max(0, ally.nextAt - 10) end
				end
			elseif sk == "hwarang" then
				for _ = 1, 5 do hit(actorSide, actor, pickTarget(foe, rnd), 0.55, "skill", sk, rnd, Shared.ARENA.CRIT_MULT, events) end
				actorSide.crit = math.min(0.85, (actorSide.crit or 0) + 0.20)
			elseif sk == "tangeum" then
				local tb = pickTarget(foe, rnd)
				hit(actorSide, actor, tb, 1.45, "skill", sk, rnd, Shared.ARENA.CRIT_MULT, events)
				if tb and tb.hp > 0 then
					local bleed = math.floor(tb.maxHp * 0.06)
					tb.hp = math.max(0, tb.hp - bleed)
					events[#events + 1] = { kind = "skill", side = actorSide.tag, heroId = actor.id, skill = sk,
						targetId = tb.id, dmg = bleed, crit = false, hp = math.floor(tb.hp), maxHp = math.floor(tb.maxHp),
						killed = tb.hp <= 0 or false }
				end
				for _, tgt in ipairs(foe.heroes) do
					if tgt.hp > 0 and tgt ~= tb then tgt.nextAt = tgt.nextAt + 6 end
				end
			end
		else
			hit(actorSide, actor, pickTarget(foe, rnd), 1.0, "attack", nil, rnd, Shared.ARENA.CRIT_MULT, events)
		end
		if actor.skillCd > 0 then actor.skillCd = actor.skillCd - 1 end
		-- 사망 표시
		for _, s in ipairs({ aSide, bSide }) do
			for _, h in ipairs(s.heroes) do
				if h.hp <= 0 and not h.dead then
					h.dead = true
					events[#events + 1] = { kind = "down", side = s.tag, heroId = h.id, targetId = h.id, dmg = 0, crit = false }
				end
			end
		end
		-- 이번 수의 모든 이벤트에 양 팀 남은 체력을 찍어 HP 바가 한 수마다 따라온다
		for se = actStart, #events do
			events[se].aHp = math.floor(totalOf(aSide)); events[se].bHp = math.floor(totalOf(bSide))
			events[se].aMax = aSide.maxHp; events[se].bMax = bSide.maxHp
		end
	end
	local aRatio = totalOf(aSide) / math.max(1, aSide.maxHp)
	local bRatio = totalOf(bSide) / math.max(1, bSide.maxHp)
	local winner
	if aliveOf(bSide) == 0 and aliveOf(aSide) > 0 then winner = "a"
	elseif aliveOf(aSide) == 0 and aliveOf(bSide) > 0 then winner = "b"
	elseif aRatio > bRatio + 1e-9 then winner = "a"
	elseif bRatio > aRatio + 1e-9 then winner = "b"
	else winner = aSide.power >= bSide.power and "a" or "b" end
	events[#events + 1] = { kind = "end", side = winner, winner = winner,
		aHp = math.floor(totalOf(aSide)), bHp = math.floor(totalOf(bSide)),
		aMax = aSide.maxHp, bMax = bSide.maxHp }
	return {
		win = winner == "a", winner = winner, events = events, actions = actions,
		aHp = math.floor(totalOf(aSide)), bHp = math.floor(totalOf(bSide)),
		aMax = math.floor(aSide.maxHp), bMax = math.floor(bSide.maxHp),
		aPower = aSide.power, bPower = bSide.power,
	}
end

-- ---------------------------------------------------------------- 보상 · 전적
function Shared.arenaRewards(win, roll)
	local r = math.max(0, math.min(0.999, tonumber(roll) or 0.5))
	local A = Shared.ARENA
	if win then
		return {
			points = A.WIN_MIN + math.floor(r * (A.WIN_MAX - A.WIN_MIN + 1)),
			jade = A.JADE_MIN + math.floor(r * (A.JADE_MAX - A.JADE_MIN + 1)),
			gold = A.GOLD_WIN_MIN + math.floor(r * (A.GOLD_WIN_MAX - A.GOLD_WIN_MIN + 1)),
		}
	end
	return { points = -A.LOSS, jade = 0, gold = A.GOLD_LOSS_MIN + math.floor(r * (A.GOLD_LOSS_MAX - A.GOLD_LOSS_MIN + 1)) }
end

-- record = { points, wins, losses } 를 직접 갱신하고 등급 변화를 돌려준다
function Shared.arenaApplyRecord(record, win, reward)
	record.points = math.max(0, tonumber(record.points) or 0)
	record.wins = tonumber(record.wins) or 0
	record.losses = tonumber(record.losses) or 0
	local before = Shared.arenaTierIndex(record.points)
	if win then
		record.points = record.points + math.max(1, tonumber(reward and reward.points) or Shared.ARENA.WIN_MIN)
		record.wins = record.wins + 1
	else
		record.points = math.max(0, record.points - Shared.ARENA.LOSS)
		record.losses = record.losses + 1
	end
	local after = Shared.arenaTierIndex(record.points)
	return { tierBefore = before, tierAfter = after, up = after > before, points = record.points }
end

-- ---------------------------------------------------------------- 조선 라이벌 프리셋
-- on Roblox: 접속 중인 다른 플레이어 · 저장된 전적 스냅샷이 먼저 오고, 모자라면 이 프리셋으로 채운다.
Shared.ARENA_RIVALS = {
	{ id = "kim_dolsoe", ko = "김돌쇠", en = "Dolsoe Kim", titleKo = "훈련병", titleEn = "Trainee", icon = "🥋", rank = 0, points = 0,
		deck = { "h_militia", "h_archer" },
		gear = {},
		tauntKo = "어디 한 번 붙어 보자고!", tauntEn = "Come on, let's trade blows!" },
	{ id = "park_manbok", ko = "박만복", en = "Manbok Park", titleKo = "수문장", titleEn = "Gatekeeper", icon = "🗡️", rank = 1, points = 320,
		deck = { "h_spear", "h_shaman", "h_ranger", "h_gyebaek" },
		gear = { weapon = "jade_bow", hat = "warrior_helm", cape = "crimson_cape" },
		tauntKo = "이 문은 내가 지킨다.", tauntEn = "This gate is mine to hold." },
	{ id = "lee_cheonyong", ko = "이천용", en = "Cheonyong Lee", titleKo = "금위군", titleEn = "Royal Guard", icon = "🛡️", rank = 2, points = 900,
		deck = { "h_gunner", "h_hwacha", "h_guard", "h_eulji" },
		gear = { weapon = "lightning_spear", hat = "winged_royal_cap", cape = "crimson_cape", aura = "jade_charm" },
		tauntKo = "금위군의 창끝을 피할 수 있겠나.", tauntEn = "Can you dodge a royal spear?" },
	{ id = "choi_yeong", ko = "최영", en = "General Choi Yeong", titleKo = "대장군", titleEn = "Grand General", icon = "⚔️", rank = 3, points = 1800,
		deck = { "h_dragon", "h_goldhwacha", "h_gyebaek", "h_heojun" },
		gear = { weapon = "dragon_flame_sword", hat = "gwangmu_crown", cape = "silk_robe", aura = "white_tiger_aura" },
		tauntKo = "늙은 장수라 얕보지 마라.", tauntEn = "Do not mistake age for weakness." },
	{ id = "ha_ryun", ko = "하륜", en = "Minister Ha Ryun", titleKo = "어사대장", titleEn = "Inspector Marshal", icon = "📜", rank = 4, points = 3400,
		deck = { "h_yisunsin", "h_gangamchan", "h_thunder", "h_heojun" },
		gear = { weapon = "dragon_flame_sword", hat = "gwangmu_crown", cape = "neon_dragon_cape", aura = "storm_spirit_aura" },
		tauntKo = "법도로 너를 심문하겠다.", tauntEn = "I will judge you by the law." },
	{ id = "mu_myeong", ko = "무명 별감", en = "Nameless Inspector", titleKo = "어사대장", titleEn = "Inspector Marshal", icon = "👑", rank = 4, points = 5200,
		deck = { { id = "h_dragon", g = true }, { id = "h_goldhwacha", g = true }, { id = "h_yisunsin", g = true }, { id = "h_gyebaek", g = true } },
		gear = { weapon = "dragon_flame_sword", hat = "gwangmu_crown", cape = "neon_dragon_cape", aura = "storm_spirit_aura" },
		tauntKo = "이름은 필요 없다. 실력만 있으면 된다.", tauntEn = "No name needed. Only skill." },
}

function Shared.arenaRivalPower(rival)
	return Shared.arenaPower(rival.deck, nil, rival.gear, rival.rank)
end

-- 플레이어 전투력에 가장 가까운 상대 n명 (전투력 낮은 순서로 정렬해 돌려준다)
function Shared.arenaNearestRivals(playerPower, n)
	n = n or Shared.ARENA.OPPONENTS
	local pool = {}
	for _, r in ipairs(Shared.ARENA_RIVALS) do pool[#pool + 1] = r end
	table.sort(pool, function(a, b)
		local da = math.abs(Shared.arenaRivalPower(a) - playerPower)
		local db = math.abs(Shared.arenaRivalPower(b) - playerPower)
		if da == db then return a.id < b.id end
		return da < db
	end)
	local out = {}
	for i = 1, math.min(n, #pool) do out[#out + 1] = pool[i] end
	table.sort(out, function(a, b) return Shared.arenaRivalPower(a) < Shared.arenaRivalPower(b) end)
	return out
end

-- ---------------------------------------------------------------- V7 연출 문구 (서버·클라이언트 공용)
function Shared.arenaHeroName(id, lang)
	local h = Shared.HERO_BY_ID[id]
	if not h then return tostring(id) end
	return (lang == "en" and h.en) or h.ko
end

-- 대결 이벤트 1건 → 한 줄 문장 (KO/EN 모두 같은 구조)
function Shared.arenaEventText(event, lang)
	if type(event) ~= "table" then return "" end
	local hero = Shared.arenaHeroName(event.heroId, lang)
	local target = Shared.arenaHeroName(event.targetId, lang)
	local kind = event.kind
	if kind == "heal" then
		return (lang == "en") and ("%s · %s +%d"):format(hero, Shared.heroSkillName(event.heroId, "en") ~= "" and Shared.heroSkillName(event.heroId, "en") or "Heal", event.dmg or 0)
			or ("%s · %s +%d"):format(hero, Shared.heroSkillName(event.heroId, "ko") ~= "" and Shared.heroSkillName(event.heroId, "ko") or "회복", event.dmg or 0)
	end
	if kind == "down" then
		return (lang == "en") and ("%s is down!"):format(hero) or ("%s 쓰러짐!"):format(hero)
	end
	if kind == "end" then
		return ""
	end
	local dmg = event.dmg or 0
	local skillName = event.skill and Shared.heroSkillName(event.heroId, lang) or ""
	local head = (skillName ~= "") and (hero .. " · " .. skillName) or hero
	local crit = event.crit and ((lang == "en") and " CRIT" or " 치명타") or ""
	return ("%s → %s %d%s"):format(head, target, dmg, crit)
end

-- V7 HUD 문구
kv("lobby.tabArena", "결투장", "Arena")
kv("arena.title", "1v1 결투장", "1v1 Arena")
kv("arena.sub", "전투력으로 상대를 고르고 1대1 대결을 벌이세요", "Pick a rival by combat power and fight a 1v1 duel")
kv("arena.power", "전투력 %d", "Combat Power %d")
kv("arena.tier", "%s · %d점", "%s · %d pts")
kv("arena.next", "다음 %s까지 %d점", "%s · %d pts to go")
kv("arena.maxTier", "최고 등급 달성", "Top tier reached")
kv("arena.record", "%d승 %d패", "%dW %dL")
kv("arena.opponents", "도전 상대", "CHALLENGERS")
kv("arena.challenge", "도전", "Battle")
kv("arena.reward", "승리 시 점수 +%d~%d · 옥패 +%d~%d", "Win: +%d~%d pts · +%d~%d jade")
kv("arena.you", "나", "You")
kv("arena.duelTitle", "%s vs %s", "%s vs %s")
kv("arena.win", "승리!", "VICTORY!")
kv("arena.lose", "패배", "DEFEAT")
kv("arena.gainWin", "점수 +%d · 옥패 +%d · 금전 +%d", "+%d pts · +%d jade · +%d gold")
kv("arena.gainLose", "점수 -%d · 금전 +%d", "-%d pts · +%d gold")
kv("arena.tierUp", "등급 상승! %s", "TIER UP! %s")
kv("arena.again", "다시 도전", "Fight again")
kv("arena.back", "상대 목록", "Back to list")
kv("arena.close", "닫기", "Close")
kv("arena.loading", "상대를 찾는 중", "Finding rivals")
kv("arena.live", "접속 중", "Live")
kv("arena.snapshot", "저장된 전적", "Saved record")
kv("arena.rival", "조선 라이벌", "Joseon rival")
kv("arena.log", "대결 기록", "Battle log")
kv("arena.round", "%d수", "Action %d")
kv("arena.empty", "상대가 없습니다", "No rivals available")

-- V7: 서버가 보내는 한국어 문장 → 영어 (결투장)
local V7_PHRASES = {
	-- 긴 문장을 먼저 (짧은 조각이 문장 안을 먼저 바꾸지 않게)
	{ "결투 승리! 점수 +", "Duel won! +" },
	{ "결투 패배 · 점수 -", "Duel lost · -" },
	{ "· 점수 -", "· -" },
	{ "· 금전 +", "· Gold +" },
	{ "· 옥패 +", "· Jade +" },
	{ "결투장 등급 상승!", "Arena tier up!" },
	{ "결투장", "Arena" },
	{ "결투 승리!", "Duel won!" },
	{ "결투 패배", "Duel lost" },
	{ "훈련병", "Trainee" },
	{ "수문장", "Gatekeeper" },
	{ "금위군", "Royal Guard" },
	{ "대장군", "Grand General" },
	{ "어사대장", "Inspector Marshal" },
	{ "김돌쇠", "Dolsoe Kim" },
	{ "박만복", "Manbok Park" },
	{ "이천용", "Cheonyong Lee" },
	{ "최영", "General Choi Yeong" },
	{ "하륜", "Minister Ha Ryun" },
	{ "무명 별감", "Nameless Inspector" },
	{ "어디 한 번 붙어 보자고!", "Come on, let's trade blows!" },
	{ "이 문은 내가 지킨다.", "This gate is mine to hold." },
	{ "금위군의 창끝을 피할 수 있겠나.", "Can you dodge a royal spear?" },
	{ "늙은 장수라 얕보지 마라.", "Do not mistake age for weakness." },
	{ "법도로 너를 심문하겠다.", "I will judge you by the law." },
	{ "이름은 필요 없다. 실력만 있으면 된다.", "No name needed. Only skill." },
}
for _, pair in ipairs(V7_PHRASES) do
	table.insert(Shared.PHRASES, pair)
end

-- ================================================================ V8 : 위인 8인 · 인연 시너지 · 황금 5번째 칸 · 전용 장비 매칭 · 각성
-- 사파리판(palace-world/index.html)의 HERO_SYNERGIES / EXCLUSIVE_GEAR / AWAKEN 과 같은 표를 쓴다.
Shared.VERSION = "8.0"
Shared.DECK_SLOT_BASE = 4
Shared.DECK_SLOT_MAX = 5
Shared.SLOT5 = { code = "HERO5", milestone = 50, jade = 150, gold = 800 }

-- ---------------------------------------------------------------- 위인 3인 추가 (신화 2 · 전설 3 · 영웅 3)
local V8_FIGHTERS = {
	{ id = "h_sejong", tier = "mythic", unitKind = "hwacha", icon = "📜", mul = 1.98, skill = "hunmin",
		ko = "세종대왕", en = "King Sejong the Great",
		qKo = "백성이 쉽게 읽고 쓰도록 하라.", qEn = "Let my people read and write with ease." },
	{ id = "h_kimyusin", tier = "legendary", unitKind = "geumwi", icon = "🗡️", mul = 1.60, skill = "hwarang",
		ko = "김유신", en = "Gen. Kim Yu-sin",
		qKo = "화랑의 검은 삼국을 하나로.", qEn = "The Hwarang blade unites the three realms." },
	{ id = "h_shinlip", tier = "epic", unitKind = "posu", icon = "🐎", mul = 1.36, skill = "tangeum",
		ko = "신립", en = "Gen. Shin Rip",
		qKo = "탄금대에서 기병이 달린다.", qEn = "The cavalry charges at Tangeum." },
}
for _, hero in ipairs(V8_FIGHTERS) do
	if not Shared.HERO_BY_ID[hero.id] then
		table.insert(Shared.HEROES, hero)
		Shared.HERO_BY_ID[hero.id] = hero
	end
end
Shared.V8_FIGHTERS = V8_FIGHTERS

-- 위인 명언 (소환 컷신)
Shared.HERO_QUOTES = {
	h_yisunsin = { ko = "필사즉생 필생즉사!", en = "Fight to die, and you shall live." },
	h_sejong = { ko = "백성이 쉽게 읽고 쓰도록 하라.", en = "Let my people read and write with ease." },
	h_eulji = { ko = "살수에서 강물이 적을 삼켰다.", en = "The Salsu river swallowed the enemy." },
	h_gangamchan = { ko = "귀주에서 천둥이 내리친다.", en = "Thunder falls at Gwijoo." },
	h_kimyusin = { ko = "화랑의 검은 삼국을 하나로.", en = "The Hwarang blade unites the three realms." },
	h_heojun = { ko = "약 한 첩에 목숨을 살린다.", en = "One dose revives a life." },
	h_gyebaek = { ko = "한 사람이 천 명을 당해낼 수 있다.", en = "One man can hold a thousand." },
	h_shinlip = { ko = "탄금대에서 기병이 달린다.", en = "The cavalry charges at Tangeum." },
}

function Shared.heroQuote(heroId, lang)
	local q = Shared.HERO_QUOTES[heroId]
	if not q then return "" end
	return (lang == "en" and q.en) or q.ko
end

function Shared.heroTierName(tier, lang)
	local map = { epic = { ko = "영웅", en = "Epic" }, legendary = { ko = "전설", en = "Legendary" }, mythic = { ko = "신화", en = "Mythic" } }
	local t = map[tier] or map.epic
	return (lang == "en" and t.en) or t.ko
end

-- ---------------------------------------------------------------- 황금 5번째 덱 칸
function Shared.deckSlotCount(pd)
	return (pd and pd.slot5) and Shared.DECK_SLOT_MAX or Shared.DECK_SLOT_BASE
end

-- 칸을 열고 true (이미 열려 있으면 false)
function Shared.unlockSlot5(pd, source)
	if not pd then return false end
	if pd.slot5 then return false end
	pd.slot5 = true
	pd.slot5Source = tostring(source or "manual")
	return true
end

-- 50웨이브 달성 시 자동 해금 (02 웨이브 클리어에서 호출)
function Shared.checkSlot5Milestone(pd, wave)
	if not pd or pd.slot5 then return false end
	if (tonumber(wave) or 0) < Shared.SLOT5.milestone then return false end
	return Shared.unlockSlot5(pd, "wave " .. tostring(wave))
end

-- ---------------------------------------------------------------- 인연 시너지 4종
Shared.HERO_SYNERGIES = {
	{ id = "savior", icon = "🌊", ko = "구국의 명장", en = "Saviors of the Nation",
		pair = { "h_yisunsin", "h_eulji" }, atk = 1.25,
		descKo = "모든 아군 공격력 +25%", descEn = "All allies ATK +25%" },
	{ id = "genius", icon = "⚡", ko = "천재 병법가", en = "Genius Strategists",
		pair = { "h_gangamchan", "h_kimyusin" }, cd = 0.80, critDmg = 1.30,
		descKo = "스킬 쿨다운 -20% · 치명타 피해 +30%", descEn = "Skill cooldown -20% · Crit DMG +30%" },
	{ id = "peace", icon = "👑", ko = "태평성대", en = "Golden Age",
		pair = { "h_sejong", "h_heojun" }, gold = 1.20, jade = 1.20, heal = 6,
		descKo = "웨이브 금전·옥패 +20% · 어좌 자동 회복", descEn = "Wave gold & jade +20% · Throne auto-heal" },
	{ id = "laststand", icon = "🔥", ko = "결사 항전", en = "Last Stand",
		pair = { "h_gyebaek", "h_shinlip" }, boss = 1.35,
		descKo = "보스 피해 +35%", descEn = "Boss DMG +35%" },
}

-- 덱 항목은 문자열 또는 { id = ..., g = true } 모두 받는다
function Shared.heroIdOf(entry)
	if type(entry) == "table" then return entry.id end
	return entry
end

function Shared.activeSynergies(deck)
	local ids = {}
	if type(deck) == "table" then
		for _, entry in ipairs(deck) do
			local id = Shared.heroIdOf(entry)
			if id then ids[id] = true end
		end
	end
	local out = {}
	for _, syn in ipairs(Shared.HERO_SYNERGIES) do
		local on = true
		for _, need in ipairs(syn.pair) do
			if not ids[need] then on = false; break end
		end
		if on then out[#out + 1] = syn end
	end
	return out
end

function Shared.synBonus(deck)
	local b = { atk = 1, cd = 1, crit = 0, critDmg = 1, gold = 1, jade = 1, boss = 1, heal = 0, count = 0 }
	for _, syn in ipairs(Shared.activeSynergies(deck)) do
		b.count = b.count + 1
		if syn.atk then b.atk = b.atk * syn.atk end
		if syn.cd then b.cd = b.cd * syn.cd end
		if syn.crit then b.crit = b.crit + syn.crit end
		if syn.critDmg then b.critDmg = b.critDmg * syn.critDmg end
		if syn.gold then b.gold = b.gold * syn.gold end
		if syn.jade then b.jade = b.jade * syn.jade end
		if syn.boss then b.boss = b.boss * syn.boss end
		if syn.heal then b.heal = b.heal + syn.heal end
	end
	return b
end

function Shared.synergyList(deck, lang)
	local active = {}
	for _, syn in ipairs(Shared.activeSynergies(deck)) do active[syn.id] = true end
	local out = {}
	for _, syn in ipairs(Shared.HERO_SYNERGIES) do
		out[#out + 1] = {
			id = syn.id, icon = syn.icon, on = active[syn.id] or false,
			name = (lang == "en" and syn.en) or syn.ko,
			desc = (lang == "en" and syn.descEn) or syn.descKo,
			pair = syn.pair,
		}
	end
	return out
end

-- ---------------------------------------------------------------- 전용 장비 매칭 5종
Shared.EXCLUSIVE_GEAR = {
	{ id = "yisunsin", heroes = { "h_yisunsin" }, gear = { "dragon_flame_sword", "turtle_flag" },
		icon = "⚓", craneAoe = 1.40, burn = 2,
		ko = "학익진 포격 범위 +40% · 화상 2배", en = "Crane blast AoE +40% · 2x burn" },
	{ id = "sejong", heroes = { "h_sejong" }, gear = { "gwangmu_crown", "yongpo_robe" },
		icon = "📜", stun = 1.5, buffDur = 1.5,
		ko = "기절 +1.5초 · 버프 지속 +50%", en = "Stun +1.5s · buff duration +50%" },
	{ id = "storm", heroes = { "h_eulji", "h_gangamchan" }, gear = { "lightning_spear", "jade_dragon_aura" },
		icon = "🌩️", chain = 3,
		ko = "연쇄 번개 +3기", en = "Chain lightning +3 targets" },
	{ id = "blade", heroes = { "h_kimyusin", "h_gyebaek" }, gear = { "joseon_blade", "white_tiger_aura" },
		icon = "🗡️", crit = 0.15, boss = 0.30,
		ko = "치명타 +15% · 보스·결정타 피해 +30%", en = "Crit +15% · boss & decisive DMG +30%" },
	{ id = "healer", heroes = { "h_heojun" }, gear = { "jade_charm", "silk_robe" },
		icon = "🌿", heal = 0.50,
		ko = "회복량 +50%", en = "Heal +50%" },
}

function Shared.exclusiveMatches(deck, equipped)
	local ids = {}
	if type(deck) == "table" then
		for _, entry in ipairs(deck) do
			local id = Shared.heroIdOf(entry)
			if id then ids[id] = true end
		end
	end
	equipped = equipped or {}
	local out = {}
	for _, ex in ipairs(Shared.EXCLUSIVE_GEAR) do
		local heroId, gearId = nil, nil
		for _, h in ipairs(ex.heroes) do
			if ids[h] then heroId = h; break end
		end
		if heroId then
			for _, slot in ipairs(Shared.GEAR_SLOTS) do
				local eq = equipped[slot]
				for _, g in ipairs(ex.gear) do
					if eq == g then gearId = g; break end
				end
				if gearId then break end
			end
		end
		if heroId and gearId then
			out[#out + 1] = { id = ex.id, heroId = heroId, gearId = gearId, icon = ex.icon, ex = ex }
		end
	end
	return out
end

function Shared.exclusiveBonus(deck, equipped)
	local b = { craneAoe = 1, burn = 1, stun = 0, buffDur = 1, chain = 0, crit = 0, boss = 0, heal = 0, count = 0 }
	for _, m in ipairs(Shared.exclusiveMatches(deck, equipped)) do
		local ex = m.ex
		b.count = b.count + 1
		if ex.craneAoe then b.craneAoe = math.max(b.craneAoe, ex.craneAoe) end
		if ex.burn then b.burn = math.max(b.burn, ex.burn) end
		if ex.stun then b.stun = b.stun + ex.stun end
		if ex.buffDur then b.buffDur = math.max(b.buffDur, ex.buffDur) end
		if ex.chain then b.chain = b.chain + ex.chain end
		if ex.crit then b.crit = b.crit + ex.crit end
		if ex.boss then b.boss = b.boss + ex.boss end
		if ex.heal then b.heal = b.heal + ex.heal end
	end
	return b
end

-- 장비 한 종과 덱의 매칭 여부 (UI ✨ 전용 매칭 배지)
function Shared.exclusiveBadge(gearId, deck, equipped)
	for _, m in ipairs(Shared.exclusiveMatches(deck, equipped)) do
		if m.gearId == gearId then return m end
	end
	return nil
end

function Shared.exclusiveList(deck, equipped, lang)
	local out = {}
	for _, m in ipairs(Shared.exclusiveMatches(deck, equipped)) do
		out[#out + 1] = {
			id = m.id, heroId = m.heroId, gearId = m.gearId, icon = m.icon,
			desc = (lang == "en" and m.ex.en) or m.ex.ko,
		}
	end
	return out
end

-- ---------------------------------------------------------------- 병사 각성 (병사 3장 + 옥패 300 → 위인)
Shared.AWAKEN = { cards = 3, jade = 300 }

function Shared.awakenable(cards)
	local out = {}
	cards = cards or {}
	for _, h in ipairs(Shared.HEROES) do
		if not h.skill and cards[h.id] then
			local n = cards[h.id].n or 0
			out[#out + 1] = { id = h.id, ko = h.ko, en = h.en, icon = h.icon, n = n, ok = n >= Shared.AWAKEN.cards }
		end
	end
	return out
end

function Shared.awakenPool()
	local out = {}
	for _, h in ipairs(Shared.HEROES) do
		if h.skill and h.tier ~= "mythic" then out[#out + 1] = h end
	end
	return out
end

-- ---------------------------------------------------------------- V8 HUD 문구
kv("slot5.locked", "황금 칸 (잠김)", "Golden slot (locked)")
kv("slot5.open", "황금 칸 해금!", "Golden slot unlocked!")
kv("slot5.desc", "코드 HERO5 · 황금 패스 · 50웨이브 달성으로 열립니다", "Open with code HERO5, Golden Pass, or wave 50")
kv("slot5.unlock", "5번째 황금 칸 해금", "Unlock 5th golden slot")
kv("syn.title", "인연 시너지", "Hero synergies")
kv("syn.savior", "구국의 명장", "Saviors of the Nation")
kv("syn.genius", "천재 병법가", "Genius Strategists")
kv("syn.peace", "태평성대", "Golden Age")
kv("syn.laststand", "결사 항전", "Last Stand")
kv("ex.title", "전용 장비 매칭", "Exclusive relics")
kv("ex.badge", "전용 매칭", "EXCLUSIVE")
kv("awaken.title", "병사 각성", "Awakening")
kv("awaken.desc", "병사 %d장 + 옥패 %d → 무작위 위인", "%d soldier cards + %d jade → a random great figure")
kv("awaken.ok", "각성! %s", "Awakened! %s")
kv("awaken.cards", "병사 카드가 부족합니다", "Not enough soldier cards")
kv("awaken.jade", "옥패가 부족합니다 (각성 300)", "Not enough jade (300 needed)")
kv("cut.kicker", "위인 강림", "GREAT FIGURE")
kv("cut.tier", "신화", "Mythic")
kv("banner.boss", "보스 등장", "BOSS")
kv("banner.wave", "웨이브", "WAVE")
kv("banner.jackpot", "잭팟", "JACKPOT")
kv("banner.rank", "승급", "RANK UP")

-- V8: 서버가 보내는 한국어 문장 → 영어
local V8_PHRASES = {
	{ "황금 칸 해금!", "Golden slot unlocked!" },
	{ "황금 5번째 칸 해금!", "Golden 5th slot unlocked!" },
	{ "각성!", "Awakened!" },
	{ "세종대왕", "King Sejong the Great" },
	{ "김유신", "Gen. Kim Yu-sin" },
	{ "신립", "Gen. Shin Rip" },
	{ "훈민정음 어명", "Hunminjeongeum Edict" },
	{ "화랑 통일검", "Hwarang Unification Blade" },
	{ "탄금대 기병돌격", "Tangeum Cavalry Charge" },
	{ "구국의 명장", "Saviors of the Nation" },
	{ "천재 병법가", "Genius Strategists" },
	{ "태평성대", "Golden Age" },
	{ "결사 항전", "Last Stand" },
	{ "조선 명검", "Joseon Master Blade" },
	{ "거북선 깃발", "Turtle Ship Flag" },
	{ "용포 도포", "Dragon Robe" },
}
for _, pair in ipairs(V8_PHRASES) do
	table.insert(Shared.PHRASES, pair)
end

-- ================================================================ V9 : 규모 확장 · 리텐션
-- 광장 로비 ↔ 전투 스테이지 · 월드 보스 레이드 · 광장 황금 동상 · 환생 · 100층 시련의 탑
-- 주간 한정 신화 배너 · 거래소 · 친구 초대 · 기간제 이용권(1일/7일) · 위인 레벨/1~5차 전직
-- 사파리판(palace-world/index.html)의 V9 표와 같은 수치를 쓴다.
Shared.VERSION = "9.0"

-- ---------------------------------------------------------------- 광장 로비 · 전투 스테이지
Shared.PLAZA = {
	spawn = { x = -34, y = 1.5, z = 302 },      -- 광장 로비 입장 지점
	battleSpawn = { x = 0, y = 1.5, z = 445 },  -- 전투 스테이지(정문)
	statue = { x = 0, y = 0.4, z = 330 },       -- 황금 동상 자리
	portal = { x = 74, y = 0.4, z = 352 },      -- 월드 보스 포탈
	SUBPLACE_ID = 0,                            -- 0 = 같은 플레이스(인플레이스 전환). 발행 후 하위 플레이스 ID 로 바꾸면 TeleportService 로 전환
}
Shared.MODES = {
	{ id = "plaza", ko = "광장 로비", en = "Plaza Lobby" },
	{ id = "battle", ko = "전투 스테이지", en = "Battle Stage" },
}

-- ---------------------------------------------------------------- 월드 보스 레이드
Shared.WORLD_BOSS = {
	CYCLE = 3600,          -- 매시 정각
	TIME = 70,             -- 레이드 제한 시간(초)
	ALLY_MIN = 15,         -- AI 동맹 최소 인원 (총 20~30인 느낌)
	ALLY_MAX = 25,
	HP_BASE = 26000,       -- 레이드 HP = (동맹 DPS 합 + 내 DPS) × 지속
	DPS_BASE = 360,        -- 최소 DPS
	DPS_PER_POWER = 0.9,   -- 전투력 × 0.9 = 내 DPS
	NAMES = {
		{ ko = "역병 대왕", en = "Plague King" },
		{ ko = "왜구 함대", en = "Waegu Armada" },
	},
	REWARDS = {
		{ rank = 1, tier = "mythic", jade = 300, gold = 6000, arena = 20, gear = true },
		{ rank = 3, tier = "jade", jade = 200, gold = 3600, arena = 12, gear = false },
		{ rank = 10, tier = "arena", jade = 120, gold = 1800, arena = 6, gear = false },
		{ rank = 999, tier = "none", jade = 60, gold = 800, arena = 2, gear = false },
	},
}
function Shared.bossCycleAt(unix)
	return math.floor((unix or os.time()) / Shared.WORLD_BOSS.CYCLE)
end
function Shared.bossName(cycle)
	local list = Shared.WORLD_BOSS.NAMES
	return list[(math.abs(cycle or 0) % #list) + 1]
end
function Shared.bossReward(rank)
	local r = math.max(1, math.floor(tonumber(rank) or 1))
	for _, row in ipairs(Shared.WORLD_BOSS.REWARDS) do
		if r <= row.rank then return row end
	end
	return Shared.WORLD_BOSS.REWARDS[#Shared.WORLD_BOSS.REWARDS]
end
-- 피해 목록 → 순위 (내림차순). { { name=, dmg=, me= }, ... }
function Shared.bossRank(damages)
	local list = {}
	for i, d in ipairs(damages or {}) do
		list[#list + 1] = { index = i, name = d.name, dmg = tonumber(d.dmg) or 0, me = d.me and true or false }
	end
	table.sort(list, function(a, b)
		if a.dmg == b.dmg then return a.index < b.index end
		return a.dmg > b.dmg
	end)
	for i, row in ipairs(list) do row.place = i end
	return list
end
function Shared.myPlace(rankList)
	for _, row in ipairs(rankList or {}) do
		if row.me then return row.place end
	end
	return 0
end

-- ---------------------------------------------------------------- 광장 1위 황금 동상
Shared.STATUE = {
	titleKo = "광장 1위 · 황금 동상",
	titleEn = "Plaza #1 · Golden Statue",
	placeKo = "%d위",
	placeEn = "#%d",
	powerKo = "전투력 %d",
	powerEn = "POWER %d",
	deckKo = "출전 덱",
	deckEn = "Deck",
	gearKo = "장비",
	gearEn = "Gear",
}

-- ---------------------------------------------------------------- 환생
Shared.REBIRTH = { WAVE = 30, STEP = 0.25, TOKENS = 3, JADE = 60 }
function Shared.rebirthMul(n)
	return 1 + Shared.REBIRTH.STEP * math.max(0, tonumber(n) or 0)
end
function Shared.canRebirth(wave, rebirths)
	if (tonumber(rebirths) or 0) >= 50 then return false, "max" end
	if (tonumber(wave) or 0) < Shared.REBIRTH.WAVE then return false, "wave" end
	return true
end

-- ---------------------------------------------------------------- 시련의 탑 100층
Shared.TOWER = { FLOORS = 100, BASE = 170, STEP = 14, CURVE = 1.5, EXP = 1.3 }
function Shared.towerReq(floor)
	local f = math.max(1, math.floor(tonumber(floor) or 1))
	return math.floor(Shared.TOWER.BASE + (f - 1) * Shared.TOWER.STEP + ((f - 1) ^ Shared.TOWER.EXP) * Shared.TOWER.CURVE + 0.5)
end
function Shared.towerJade(floor)
	local f = math.max(1, math.floor(tonumber(floor) or 1))
	return 20 + math.floor(f / 5) * 12 + ((f % 10 == 0) and 80 or 0)
end
function Shared.towerGold(floor)
	return 400 + math.max(1, math.floor(tonumber(floor) or 1)) * 90
end
function Shared.towerPower(power, rebirths, atkBonus)
	local p = (tonumber(power) or 0) * Shared.rebirthMul(rebirths) * (1 + (tonumber(atkBonus) or 0))
	return math.floor(p + 0.5)
end

-- ---------------------------------------------------------------- 기간제 이용권 (1일 / 7일)
Shared.PASS_HOURS = { 24, 168 }
Shared.PASS_CATALOG = {
	{ id = "speed", icon = "🏃", ko = "질주 옥새", en = "Swift Seal",
		dko = "이동 속도 2배", den = "2x move speed", price = { 120, 640 } },
	{ id = "auto", icon = "🪵", ko = "자동 채집", en = "Auto Gather",
		dko = "자동 채집 · 채집 대기 제거", den = "Auto gather · no gather cooldown", price = { 120, 640 } },
	{ id = "royal", icon = "👑", ko = "왕실 후원", en = "Royal Patron",
		dko = "금전·경험치 +25%", den = "+25% gold & EXP", price = { 150, 780 } },
	{ id = "lucky", icon = "🍀", ko = "행운의 옥패", en = "Lucky Jade",
		dko = "천장 30회 · 전설 1.5배", den = "Pity 30 · 1.5x legendary", price = { 150, 780 } },
	{ id = "goldenslot", icon = "🌟", ko = "황금 패스", en = "Golden Pass",
		dko = "덱 5번째 황금 칸", den = "5th golden deck slot", price = { 200, 980 } },
}
Shared.PASS_BY_ID = {}
for _, def in ipairs(Shared.PASS_CATALOG) do Shared.PASS_BY_ID[def.id] = def end

-- 개발자 상품(1회 구매 후 계속 갱신 가능) — Studio/웹 테스트는 id=0
Shared.DEV_PRODUCTS.Pass1Day = {
	id = 0, icon = "🌙", name = "1일 이용권", nameEn = "1-Day Pass", passHours = 24,
	desc = "24시간 동안 선택한 이용권 효과", descEn = "24 hours of the selected pass",
}
Shared.DEV_PRODUCTS.Pass7Day = {
	id = 0, icon = "🌞", name = "7일 이용권", nameEn = "7-Day Pass", passHours = 168,
	desc = "168시간 동안 선택한 이용권 효과", descEn = "168 hours of the selected pass",
}
-- 이용권 5종 × 1일/7일 = 10개 상품 (Developer Product → 계속 갱신 가능)
for _, def in ipairs(Shared.PASS_CATALOG) do
	for _, hours in ipairs(Shared.PASS_HOURS) do
		local key = "Pass_" .. def.id .. "_" .. tostring(hours)
		Shared.DEV_PRODUCTS[key] = {
			id = 0, icon = def.icon, passId = def.id, passHours = hours,
			name = def.ko .. " " .. ((hours == 24) and "1일 이용권" or "7일 이용권"),
			nameEn = def.en .. " " .. ((hours == 24) and "1-Day Pass" or "7-Day Pass"),
			desc = def.dko .. " · " .. tostring(hours) .. "시간",
			descEn = def.den .. " · " .. tostring(hours) .. "h",
			jade = (hours == 24) and def.price[1] or def.price[2],
		}
	end
end
Shared.DEV_PRODUCT_ORDER = { "Jade100", "Jade500", "ThroneRevive", "GearChest" }
for _, def in ipairs(Shared.PASS_CATALOG) do
	for _, hours in ipairs(Shared.PASS_HOURS) do
		table.insert(Shared.DEV_PRODUCT_ORDER, "Pass_" .. def.id .. "_" .. tostring(hours))
	end
end

-- ---------------------------------------------------------------- 주간 한정 신화 배너
Shared.WEEKLY = { COST = 80, COST10 = 720, PITY = 40, WEEK = 604800, EPOCH = 1735689600 }
Shared.WEEKLY_HEROES = {
	{ id = "h_awaken_yisunsin", tier = "mythic", icon = "🐉", mul = 2.35, atk = 0.12, gold = 0.10,
		ko = "충무공 각성 이순신", en = "Adm. Yi Sun-sin · Awakened",
		dko = "한정 신화 · 명량의 대승을 이끈 각성한 충무공", den = "Limited mythic · the awakened admiral of Myeongnyang" },
	{ id = "h_gwanggaeto", tier = "mythic", icon = "🏹", mul = 2.42, atk = 0.14, gold = 0.08,
		ko = "한정 신화 · 광개토대왕", en = "Limited mythic · Gwanggaeto the Great",
		dko = "한정 신화 · 영토를 넓힌 정복 군주", den = "Limited mythic · the conquering king" },
}
function Shared.weekIndex(unix)
	return math.floor(((unix or os.time()) - Shared.WEEKLY.EPOCH) / Shared.WEEKLY.WEEK)
end
function Shared.weeklyHero(unix)
	local list = Shared.WEEKLY_HEROES
	local i = math.abs(Shared.weekIndex(unix)) % #list
	return list[i + 1]
end
function Shared.weeklyNextSec(unix)
	local t = unix or os.time()
	local idx = Shared.weekIndex(t)
	return (idx + 1) * Shared.WEEKLY.WEEK + Shared.WEEKLY.EPOCH - t
end

-- ---------------------------------------------------------------- 거래소
Shared.TRADE = {
	LISTINGS = 6,
	GEAR_PRICE = { common = 90, rare = 170, epic = 340, legendary = 680, mythic = 1200 },
	SHARD_PRICE = { common = 25, rare = 40, epic = 70, legendary = 130, mythic = 240 },
	SELL_RATE = 0.7,
}
function Shared.tradeGearPrice(rarity)
	local p = Shared.TRADE.GEAR_PRICE[rarity] or 90
	return math.floor(p + 0.5)
end
function Shared.tradeShardPrice(tier)
	local p = Shared.TRADE.SHARD_PRICE[tier] or 40
	return math.floor(p + 0.5)
end

-- ---------------------------------------------------------------- 친구 초대
Shared.INVITE = { PER_ALLY = 0.15, JADE = 120, MAX = 5 }
function Shared.inviteBonus(friends)
	local n = math.max(0, math.min(Shared.INVITE.MAX, tonumber(friends) or 0))
	return 1 + Shared.INVITE.PER_ALLY * n
end
function Shared.inviteCode(userId)
	local n = math.abs(math.floor(tonumber(userId) or 0))
	local alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	local out = {}
	for i = 1, 4 do
		local idx = (n % #alphabet) + 1
		out[i] = string.sub(alphabet, idx, idx)
		n = math.floor(n / #alphabet) + 7
	end
	return "INVITE-" .. table.concat(out)
end
function Shared.validInviteCode(code)
	return type(code) == "string" and string.match(code, "^INVITE%-[A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9]$") ~= nil
end

-- ---------------------------------------------------------------- 위인 레벨 · 1~5차 전직
Shared.JOB_TIERS = {
	{ n = 1, lv = 10, mul = 1.12, ko = "1차 장수", en = "Tier 1 General" },
	{ n = 2, lv = 25, mul = 1.26, ko = "2차 명장", en = "Tier 2 Master" },
	{ n = 3, lv = 45, mul = 1.42, ko = "3차 대원수", en = "Tier 3 Grand Marshal" },
	{ n = 4, lv = 70, mul = 1.62, ko = "4차 신장", en = "Tier 4 Demigod" },
	{ n = 5, lv = 100, mul = 1.88, ko = "5차 천하무쌍", en = "Tier 5 Peerless" },
}
Shared.JOB_MAX = #Shared.JOB_TIERS
function Shared.heroLevelFromXp(xp)
	local v = math.floor(math.sqrt(math.max(0, tonumber(xp) or 0) / 9)) + 1
	return math.max(1, math.min(100, v))
end
function Shared.heroXpNeed(level)
	local l = math.max(1, math.floor(tonumber(level) or 1))
	return 9 * (l - 1) * (l - 1)
end
function Shared.heroJobMul(job)
	local j = math.max(0, math.min(Shared.JOB_MAX, math.floor(tonumber(job) or 0)))
	if j <= 0 then return 1 end
	return Shared.JOB_TIERS[j].mul
end
function Shared.heroJobTier(job)
	local j = math.max(0, math.min(Shared.JOB_MAX, math.floor(tonumber(job) or 0)))
	if j <= 0 then return nil end
	return Shared.JOB_TIERS[j]
end
function Shared.heroJobLabel(job, lang)
	local t = Shared.heroJobTier(job)
	if not t then return "" end
	if lang == "en" then return "[" .. t.en .. "]" end
	return "[" .. t.ko .. "]"
end
function Shared.heroNextTier(job)
	local j = math.max(0, math.min(Shared.JOB_MAX, math.floor(tonumber(job) or 0)))
	if j >= Shared.JOB_MAX then return nil end
	return Shared.JOB_TIERS[j + 1]
end
function Shared.heroMul(id, golden, job)
	local hero = Shared.HERO_BY_ID and Shared.HERO_BY_ID[id]
	if not hero then return 1 end
	return hero.mul * (golden and 1.6 or 1) * Shared.heroJobMul(job)
end

-- ---------------------------------------------------------------- V9 HUD 문구
kv("v9.mode", "모드", "Mode")
kv("v9.plaza", "광장 로비", "Plaza Lobby")
kv("v9.battle", "전투 스테이지", "Battle Stage")
kv("v9.statue", "광장 1위 · 황금 동상", "Plaza #1 · Golden Statue")
kv("v9.boss", "월드 보스", "World Boss")
kv("v9.tower", "시련의 탑", "Trial Tower")
kv("v9.trade", "거래소", "Exchange")
kv("v9.weekly", "주간 한정", "Limited")
kv("v9.rebirth", "환생", "Rebirth")
kv("v9.pass", "기간제 이용권", "Time-limited passes")
kv("v9.passLeft", "남은 시간: %s", "Time left: %s")
kv("v9.passNone", "보유하지 않음", "Not active")
kv("v9.job", "전직", "Promotion")
kv("v9.jobMax", "최종 전직", "MAX TIER")
kv("v9.level", "Lv.%d", "Lv.%d")
kv("v9.invite", "친구 초대", "Friend invite")

-- V9: 서버가 보내는 한국어 문장 → 영어
local V9_PHRASES = {
	{ "광장 로비", "Plaza Lobby" },
	{ "전투 스테이지", "Battle Stage" },
	{ "월드 보스", "World Boss" },
	{ "시련의 탑", "Trial Tower" },
	{ "거래소", "Exchange" },
	{ "주간 한정", "Limited" },
	{ "환생!", "Rebirth!" },
	{ "월드 보스 레이드 시작!", "World boss raid started!" },
	{ "월드 보스 처치!", "World boss defeated!" },
	{ "기간제 이용권 시작", "Time-limited pass started" },
	{ "1일 이용권", "1-Day Pass" },
	{ "7일 이용권", "7-Day Pass" },
	{ "1차 장수", "Tier 1 General" },
	{ "2차 명장", "Tier 2 Master" },
	{ "3차 대원수", "Tier 3 Grand Marshal" },
	{ "4차 신장", "Tier 4 Demigod" },
	{ "5차 천하무쌍", "Tier 5 Peerless" },
	{ "광장 1위 · 황금 동상", "Plaza #1 · Golden Statue" },
}
for _, pair in ipairs(V9_PHRASES) do
	table.insert(Shared.PHRASES, pair)
end


--[[ ============================================================
  V10 — 거상 RPG 확장 (5직업 · Lv.1~200 · 50성 강화 · 4색 보석 · 사방신 펫 ·
  30일 출석 · 옥패 5종 패키지 · 경험치 버프 중첩 · AI 자동사냥/오프라인)
  서버(12_V10Progression)와 클라이언트(04_PalaceClientHUD)가 같은 수치를 본다.
  사파리판 palace-world/js/v10-data.js · v10-core.js 와 같은 표를 쓴다.
  ============================================================ ]]

local function v10clamp(v, lo, hi)
	v = tonumber(v) or lo
	if v < lo then return lo end
	if v > hi then return hi end
	return v
end

Shared.V10_VERSION = "10.0"
Shared.V10 = {}
local V10 = Shared.V10

V10.LEVEL_CAP = 200
V10.ENHANCE_MAX = 50
V10.SOCKETS_PER_GEAR = 2
V10.PET_MAX_LV = 20
V10.XP_BUFF_CAP = 50
V10.OFFLINE_CAP = 12 * 3600      -- 초

-- ---------------------------------------------------------------- 직업 5종
V10.JOBS = {
	{ id = "warrior", icon = "⚔️", ko = "무사", en = "Warrior",
		descKo = "정면 돌파 · 높은 체력과 안정적인 근접 화력", descEn = "Front-line bruiser · high HP, steady melee",
		atk = 1.18, hp = 1.28, spd = 1.00, crit = 0.10, rng = 7, weapon = "sword",
		tagKo = "근접 · 탱커", tagEn = "Melee · Tank" },
	{ id = "archer", icon = "🏹", ko = "신궁", en = "Archer",
		descKo = "초장거리 저격 · 치명타와 사거리 특화", descEn = "Long-range sniper · crit and reach",
		atk = 1.02, hp = 0.90, spd = 1.10, crit = 0.16, rng = 22, weapon = "bow",
		tagKo = "원거리 · 치명", tagEn = "Ranged · Crit" },
	{ id = "mage", icon = "🔮", ko = "도사", en = "Mage",
		descKo = "광역 술법 · 마나가 많고 범위 피해에 강하다", descEn = "Area spells · big mana and splash",
		atk = 1.24, hp = 0.86, spd = 0.96, crit = 0.12, rng = 16, weapon = "staff",
		tagKo = "광역 · 마법", tagEn = "AoE · Magic" },
	{ id = "assassin", icon = "🗡️", ko = "암살자", en = "Assassin",
		descKo = "초고속 연격 · 최고의 치명타 확률", descEn = "Blazing combos · highest crit",
		atk = 1.06, hp = 0.84, spd = 1.28, crit = 0.26, rng = 7, weapon = "dagger",
		tagKo = "근접 · 폭딜", tagEn = "Melee · Burst" },
	{ id = "lancer", icon = "🔱", ko = "창기병", en = "Lancer",
		descKo = "긴 사거리 관통 · 기동과 방어의 균형", descEn = "Long piercing reach · mobile and sturdy",
		atk = 1.12, hp = 1.16, spd = 1.06, crit = 0.09, rng = 12, weapon = "spear",
		tagKo = "관통 · 균형", tagEn = "Pierce · Balanced" },
}
V10.JOB_BY_ID = {}
for _, j in ipairs(V10.JOBS) do V10.JOB_BY_ID[j.id] = j end
V10.JOB_ORDER = { "warrior", "archer", "mage", "assassin", "lancer" }

-- ---------------------------------------------------- 직업별 스킬 트리 (6노드)
local function v10node(id, kind, lv, max, ko, en, dko, den, eff)
	return { id = id, kind = kind, lv = lv, max = max, ko = ko, en = en, descKo = dko, descEn = den, eff = eff }
end
V10.SKILL_TREES = {
	warrior = {
		v10node("w_slash", "active", 5, 5, "일격 필살", "One Strike", "전방 3기 강타 · 레벨당 +18%", "Strike 3 foes · +18%/lv", { dmg = 180, targets = 3 }),
		v10node("w_iron", "passive", 10, 5, "철갑", "Iron Skin", "체력 +6% · 방어 +4%", "HP +6% · DEF +4%", { hpPct = 6, defPct = 4 }),
		v10node("w_rage", "passive", 20, 5, "분노", "Rage", "공격력 +5%", "ATK +5%", { atkPct = 5 }),
		v10node("w_whirl", "active", 35, 5, "회전 베기", "Whirlwind", "주변 8기 · 레벨당 +20%", "8 nearby foes · +20%/lv", { dmg = 220, targets = 8 }),
		v10node("w_master", "passive", 100, 5, "검성", "Sword Saint", "공격·체력 +4%", "ATK & HP +4%", { atkPct = 4, hpPct = 4 }),
		v10node("w_dragon", "active", 140, 5, "용살", "Dragon Slayer", "전장 강타 · 레벨당 +30%", "Field smash · +30%/lv", { dmg = 320, targets = 12 }),
	},
	archer = {
		v10node("a_shot", "active", 5, 5, "관통 사격", "Piercing Shot", "직선 4기 · 레벨당 +18%", "4 in a line · +18%/lv", { dmg = 170, targets = 4 }),
		v10node("a_eye", "passive", 10, 5, "매의 눈", "Hawk's Eye", "치명타 +3%", "Crit +3%", { critAdd = 3 }),
		v10node("a_step", "passive", 20, 5, "경보", "Light Step", "이동 +4% · 사거리 +6%", "Move +4% · Range +6%", { spdPct = 4, rngPct = 6 }),
		v10node("a_rain", "active", 35, 5, "화살비", "Arrow Rain", "광역 6기 · 레벨당 +20%", "6 foes · +20%/lv", { dmg = 200, targets = 6 }),
		v10node("a_master", "passive", 100, 5, "신궁", "Divine Bow", "사거리 +8% · 치명 피해 +8%", "Range +8% · crit dmg +8%", { rngPct = 8, critDmg = 8 }),
		v10node("a_storm", "active", 140, 5, "폭풍 궁", "Storm Bow", "화살 폭풍 · 레벨당 +28%", "Arrow storm · +28%/lv", { dmg = 300, targets = 12 }),
	},
	mage = {
		v10node("m_orb", "active", 5, 5, "진언", "Mantra", "주변 5기 · 레벨당 +18%", "5 foes · +18%/lv", { dmg = 190, targets = 5 }),
		v10node("m_mana", "passive", 10, 5, "기운", "Inner Qi", "마나 +8%", "Mana +8%", { manaPct = 8 }),
		v10node("m_ward", "passive", 20, 5, "결계", "Ward", "방어 +5% · 체력 +4%", "DEF +5% · HP +4%", { defPct = 5, hpPct = 4 }),
		v10node("m_thunder", "active", 35, 5, "뇌법", "Thunder Rite", "번개 7기 · 레벨당 +20%", "7 foes · +20%/lv", { dmg = 210, targets = 7 }),
		v10node("m_master", "passive", 100, 5, "도통", "Enlightenment", "공격력 +6%", "ATK +6%", { atkPct = 6 }),
		v10node("m_heaven", "active", 140, 5, "천뢰", "Heavenly Thunder", "천둥 폭풍 · 레벨당 +30%", "Thunder storm · +30%/lv", { dmg = 330, targets = 12 }),
	},
	assassin = {
		v10node("s_shadow", "active", 5, 5, "그림자 찌르기", "Shadow Stab", "후방 3기 · 레벨당 +20%", "3 foes · +20%/lv", { dmg = 200, targets = 3 }),
		v10node("s_quiet", "passive", 10, 5, "은신", "Stealth", "이동 +5%", "Move +5%", { spdPct = 5 }),
		v10node("s_venom", "passive", 20, 5, "독침", "Venom", "치명타 +4%", "Crit +4%", { critAdd = 4 }),
		v10node("s_dance", "active", 35, 5, "연격", "Blade Dance", "6기 연속 · 레벨당 +18%", "6 hits · +18%/lv", { dmg = 190, targets = 6 }),
		v10node("s_master", "passive", 100, 5, "암왕", "Shadow King", "공격 +5% · 치명 +2%", "ATK +5% · crit +2%", { atkPct = 5, critAdd = 2 }),
		v10node("s_reap", "active", 140, 5, "야습", "Night Raid", "전장 암습 · 레벨당 +32%", "Raid · +32%/lv", { dmg = 340, targets = 12 }),
	},
	lancer = {
		v10node("l_thrust", "active", 5, 5, "찌르기", "Thrust", "관통 4기 · 레벨당 +18%", "Pierce 4 · +18%/lv", { dmg = 185, targets = 4 }),
		v10node("l_reach", "passive", 10, 5, "장창", "Long Reach", "사거리 +7%", "Range +7%", { rngPct = 7 }),
		v10node("l_mount", "passive", 20, 5, "기마", "Cavalry", "이동 +4% · 체력 +4%", "Move +4% · HP +4%", { spdPct = 4, hpPct = 4 }),
		v10node("l_sweep", "active", 35, 5, "휩쓸기", "Sweep", "부채꼴 7기 · 레벨당 +20%", "Arc of 7 · +20%/lv", { dmg = 205, targets = 7 }),
		v10node("l_master", "passive", 100, 5, "창신", "Spear God", "공격 +5% · 사거리 +4%", "ATK +5% · range +4%", { atkPct = 5, rngPct = 4 }),
		v10node("l_heaven", "active", 140, 5, "천룡창", "Dragon Spear", "창 폭풍 · 레벨당 +30%", "Spear storm · +30%/lv", { dmg = 325, targets = 12 }),
	},
}

-- --------------------------------------------------------- 테마 사냥터 5종
V10.ZONES = {
	{ id = "z1", order = 1, icon = "🏯", ko = "초보 연병장", en = "Recruit Yard", lvMin = 1, lvMax = 30,
		xpMul = 1.0, goldMul = 1.0, dropMul = 1.0, light = "day", tint = "#cfe2ff",
		descKo = "궁궐 앞 연병장 · 좀비와 도깨비", descEn = "Parade ground · zombies and imps",
		pool = { zombie = 10, runner = 3, armor = 1 } },
	{ id = "z2", order = 2, icon = "🌲", ko = "남산 도깨비 숲", en = "Namsan Imp Forest", lvMin = 31, lvMax = 70,
		xpMul = 1.7, goldMul = 1.5, dropMul = 1.3, light = "golden", tint = "#ffd9a0",
		descKo = "안개 숲 · 분열 귀신과 술사", descEn = "Foggy woods · splitters and casters",
		pool = { zombie = 5, runner = 6, caster = 4, split = 3, armor = 2 } },
	{ id = "z3", order = 3, icon = "⚓", ko = "한강 왜구 선착장", en = "Han River Raider Dock", lvMin = 71, lvMax = 110,
		xpMul = 2.5, goldMul = 2.1, dropMul = 1.6, light = "day", tint = "#a8ccff",
		descKo = "왜구 상륙지 · 공성 우마왕", descEn = "Raider landing · siege bulls",
		pool = { runner = 6, caster = 5, armor = 4, bull = 3, split = 2 } },
	{ id = "z4", order = 4, icon = "🏔️", ko = "백두산 설원 요새", en = "Baekdu Snow Fortress", lvMin = 111, lvMax = 150,
		xpMul = 3.6, goldMul = 3.0, dropMul = 2.0, light = "day", tint = "#e8f4ff",
		descKo = "눈보라 요새 · 요괴 정예", descEn = "Blizzard fortress · elite fiends",
		pool = { armor = 6, caster = 5, bull = 4, wisp = 4, split = 3 } },
	{ id = "z5", order = 5, icon = "🌑", ko = "암흑 마계 궁궐", en = "Dark Demon Palace", lvMin = 151, lvMax = 200,
		xpMul = 5.4, goldMul = 4.6, dropMul = 2.8, light = "night", tint = "#8f6bff",
		descKo = "뒤집힌 궁궐 · 창귀 대장", descEn = "The inverted palace · warlords",
		pool = { wisp = 6, bull = 5, split = 4, boss = 1, caster = 3 } },
}
V10.ZONE_BY_ID = {}
V10.ZONE_ORDER = {}
for _, z in ipairs(V10.ZONES) do
	V10.ZONE_BY_ID[z.id] = z
	V10.ZONE_ORDER[#V10.ZONE_ORDER + 1] = z.id
end

-- ------------------------------------------------------- 4색 보석 (등급 1~5)
V10.GEM_TYPES = {
	{ id = "ruby", icon = "♦️", ko = "루비", en = "Ruby", stat = "atk", statKo = "공격력", statEn = "Attack",
		per = { 4, 8, 14, 22, 35 } },
	{ id = "sapphire", icon = "♦", ko = "사파이어", en = "Sapphire", stat = "crit", statKo = "치명타·마나", statEn = "Crit · Mana",
		per = { 3, 5, 8, 12, 18 }, perMp = { 4, 7, 11, 16, 24 } },
	{ id = "emerald", icon = "♦", ko = "에메랄드", en = "Emerald", stat = "spd", statKo = "속도·사거리", statEn = "Speed · Range",
		per = { 3, 5, 8, 12, 18 }, perRng = { 2, 4, 6, 9, 13 } },
	{ id = "diamond", icon = "♦", ko = "다이아", en = "Diamond", stat = "hp", statKo = "체력·방어", statEn = "HP · DEF",
		per = { 4, 8, 14, 22, 35 }, perDef = { 3, 6, 10, 16, 25 } },
}
V10.GEM_BY_ID = {}
V10.GEM_ORDER = {}
for _, g in ipairs(V10.GEM_TYPES) do
	V10.GEM_BY_ID[g.id] = g
	V10.GEM_ORDER[#V10.GEM_ORDER + 1] = g.id
end
V10.GEM_GRADE_COLOR = { "#c9d4e4", "#7cc0ff", "#b98bff", "#ffd05e", "#ff6ad5" }

-- --------------------------------------------------- 사방신 펫 4종 + 망토
V10.PETS = {
	{ id = "qinglong", icon = "🐉", ko = "청룡", en = "Azure Dragon", tierKo = "전설", tierEn = "Legendary",
		lvReq = 1, aura = { atkPct = 8, spdPct = 4 }, auraKo = "공격 +8% · 이동 +4%", auraEn = "ATK +8% · Move +4%",
		capeKo = "청룡의 비늘 망토", capeEn = "Azure Scale Cape", skill = "azure_breath", color = "#4fd8ff" },
	{ id = "baihu", icon = "🐯", ko = "백호", en = "White Tiger", tierKo = "영웅", tierEn = "Heroic",
		lvReq = 30, aura = { critAdd = 8, atkPct = 4 }, auraKo = "치명 +8% · 공격 +4%", auraEn = "Crit +8% · ATK +4%",
		capeKo = "백호의 포효 망토", capeEn = "White Tiger Cape", skill = "tiger_pounce", color = "#e8f2ff" },
	{ id = "zhuque", icon = "🔥", ko = "주작", en = "Vermilion Bird", tierKo = "신화", tierEn = "Mythic",
		lvReq = 60, aura = { atkPct = 12, critDmg = 10 }, auraKo = "공격 +12% · 치명 피해 +10%", auraEn = "ATK +12% · crit dmg +10%",
		capeKo = "주작의 화염 망토", capeEn = "Vermilion Flame Cape", skill = "phoenix_wave", color = "#ff7a48" },
	{ id = "xuanwu", icon = "🐢", ko = "현무", en = "Black Tortoise", tierKo = "희귀", tierEn = "Rare",
		lvReq = 100, aura = { hpPct = 12, defPct = 10 }, auraKo = "체력 +12% · 방어 +10%", auraEn = "HP +12% · DEF +10%",
		capeKo = "현무의 대지 망토", capeEn = "Tortoise Earth Cape", skill = "turtle_bulwark", color = "#6de0a8" },
}
V10.PET_BY_ID = {}
V10.PET_ORDER = {}
for _, p in ipairs(V10.PETS) do
	V10.PET_BY_ID[p.id] = p
	V10.PET_ORDER[#V10.PET_ORDER + 1] = p.id
end
V10.CAPE_TIERS = {
	{ lv = 1, ko = "낡은 망토", en = "Worn Cape", color = "#8a7f70" },
	{ lv = 3, ko = "비단 망토", en = "Silk Cape", color = "#c86a6a" },
	{ lv = 5, ko = "금실 망토", en = "Gold-thread Cape", color = "#ffcf5e" },
	{ lv = 7, ko = "용문 망토", en = "Dragon Cape", color = "#6ad4ff" },
	{ lv = 10, ko = "사방신 망토", en = "Four Gods Cape", color = "#c98bff" },
}

-- ------------------------------------------------------- 30일 출석부
V10.ATTENDANCE = {
	{ d = 1, kind = "gold", n = 800 }, { d = 2, kind = "jade", n = 10 }, { d = 3, kind = "xp", n = 300 },
	{ d = 4, kind = "gold", n = 1200 }, { d = 5, kind = "gem", n = 1, gem = "ruby" }, { d = 6, kind = "jade", n = 15 },
	{ d = 7, kind = "jade", n = 60, milestone = true }, { d = 8, kind = "gold", n = 2000 }, { d = 9, kind = "xp", n = 600 },
	{ d = 10, kind = "gem", n = 1, gem = "sapphire" }, { d = 11, kind = "gold", n = 2400 }, { d = 12, kind = "jade", n = 20 },
	{ d = 13, kind = "gold", n = 3000 }, { d = 14, kind = "gem", n = 2, gem = "emerald", milestone = true },
	{ d = 15, kind = "jade", n = 30 }, { d = 16, kind = "xp", n = 1200 }, { d = 17, kind = "gold", n = 4000 },
	{ d = 18, kind = "gem", n = 1, gem = "diamond" }, { d = 19, kind = "jade", n = 35 }, { d = 20, kind = "gold", n = 5000 },
	{ d = 21, kind = "jade", n = 100, milestone = true }, { d = 22, kind = "gem", n = 2, gem = "ruby" }, { d = 23, kind = "xp", n = 2000 },
	{ d = 24, kind = "gold", n = 6500 }, { d = 25, kind = "jade", n = 45 }, { d = 26, kind = "gem", n = 2, gem = "sapphire" },
	{ d = 27, kind = "gold", n = 8000 }, { d = 28, kind = "jade", n = 150, milestone = true },
	{ d = 29, kind = "gem", n = 3, gem = "diamond" }, { d = 30, kind = "jade", n = 300, milestone = true },
}

-- --------------------------------------------- 옥패 5종 패키지 (개발자 상품)
-- id = 0 은 자리표시자다. Creator Hub 에서 발행한 Developer Product ID 를 넣으면 실제 결제가 열린다.
V10.PACKAGES = {
	{ id = "jade10", productId = 0, jade = 10, bonus = 0, robux = 49, icon = "💠", ko = "옥패 10", en = "Jade 10" },
	{ id = "jade100", productId = 0, jade = 100, bonus = 5, robux = 249, icon = "💠", ko = "옥패 100", en = "Jade 100" },
	{ id = "jade200", productId = 0, jade = 200, bonus = 15, robux = 449, icon = "🔷", ko = "옥패 200", en = "Jade 200" },
	{ id = "jade500", productId = 0, jade = 500, bonus = 60, robux = 1099, icon = "🔶", ko = "옥패 500", en = "Jade 500", best = true },
	{ id = "jade1000", productId = 0, jade = 1000, bonus = 180, robux = 1999, icon = "👑", ko = "옥패 1000", en = "Jade 1000" },
}
V10.PACKAGE_BY_ID = {}
V10.PACKAGE_ORDER = {}
for _, p in ipairs(V10.PACKAGES) do
	V10.PACKAGE_BY_ID[p.id] = p
	V10.PACKAGE_ORDER[#V10.PACKAGE_ORDER + 1] = p.id
end

-- ------------------------------------------ 경험치 버프(중첩) · AI 이용권
V10.XP_BUFFS = {
	{ id = "card2h", kind = "card", hours = 2, pct = 20, jade = 60, icon = "🎴", ko = "경험치 카드 · 2시간", en = "EXP Card · 2h" },
	{ id = "card1d", kind = "card", hours = 24, pct = 20, jade = 180, icon = "🎴", ko = "경험치 카드 · 1일", en = "EXP Card · 1 day" },
	{ id = "card30d", kind = "card", hours = 720, pct = 20, jade = 1200, icon = "🎴", ko = "경험치 카드 · 30일", en = "EXP Card · 30 days" },
	{ id = "hotblood", kind = "hot", hours = 2, pct = 30, jade = 100, icon = "🔥", ko = "열혈권 · 2시간", en = "Hot-Blood Ticket · 2h" },
}
V10.BUFF_BY_ID = {}
for _, b in ipairs(V10.XP_BUFFS) do V10.BUFF_BY_ID[b.id] = b end

V10.AI_ITEMS = {
	{ id = "aihunt", jade = 300, productId = 0, icon = "🤖", ko = "AI 자동사냥권", en = "AI Auto-Hunt License",
		descKo = "AI 가 자동으로 사냥·웨이브를 이어갑니다 (영구)", descEn = "AI hunts and starts waves for you (permanent)" },
	{ id = "aipass", jade = 800, productId = 0, icon = "♾️", ko = "AI 무한패스권", en = "AI Infinite Pass",
		descKo = "접속을 꺼도 최대 12시간 오프라인 사냥 보상 (영구)", descEn = "Up to 12h offline hunting rewards (permanent)" },
}
V10.AI_BY_ID = {}
for _, a in ipairs(V10.AI_ITEMS) do V10.AI_BY_ID[a.id] = a end

-- ------------------------------------------------------- Lv.50 신규 패스
V10.PASS50 = {
	{ lv = 10, jade = 50, gold = 2000 },
	{ lv = 20, jade = 80, gold = 4000, gem = { t = "ruby", g = 1 } },
	{ lv = 30, jade = 120, gold = 6000 },
	{ lv = 40, jade = 180, gold = 9000, gem = { t = "sapphire", g = 2 } },
	{ lv = 50, jade = 300, gold = 15000, gem = { t = "diamond", g = 5 }, big = true },
}

-- ------------------------------------------------------- 자동 일일 퀘스트
V10.QUESTS = {
	{ id = "q_kill", goal = 30, gold = 1500, jade = 10, ko = "적 30기 처치", en = "Defeat 30 foes" },
	{ id = "q_enh", goal = 1, gold = 900, jade = 8, ko = "장비 강화 1회", en = "Enhance gear once" },
	{ id = "q_wave", goal = 3, gold = 1200, jade = 10, ko = "웨이브 3회 완료", en = "Clear 3 waves" },
}

-- ------------------------------------------------------------ 경험치 곡선
function V10.xpNeed(lv)
	lv = v10clamp(tonumber(lv) or 1, 1, V10.LEVEL_CAP)
	if lv >= V10.LEVEL_CAP then return 0 end
	return math.floor(36 + 14 * lv + 2.2 * lv * lv + 0.5)
end

local v10cum = { [1] = 0 }
do
	local acc = 0
	for lv = 1, V10.LEVEL_CAP - 1 do
		v10cum[lv] = acc
		acc = acc + V10.xpNeed(lv)
	end
	v10cum[V10.LEVEL_CAP] = acc
end
V10.CUM = v10cum

function V10.levelFromXp(total)
	total = math.max(0, tonumber(total) or 0)
	for lv = V10.LEVEL_CAP, 1, -1 do
		if total >= v10cum[lv] then return lv end
	end
	return 1
end

-- --------------------------------------------------------- 강화 규칙 (1~50성)
function V10.enhanceChance(stars)
	stars = v10clamp(tonumber(stars) or 0, 0, V10.ENHANCE_MAX)
	if stars < 15 then return 0.95 - stars * 0.012 end
	if stars < 30 then return 0.62 - (stars - 15) * 0.012 end
	if stars < 40 then return 0.40 - (stars - 30) * 0.010 end
	return 0.25 - (stars - 40) * 0.010
end

local V10_RARITY = { common = 0, rare = 1, epic = 2, legendary = 3, mythic = 4 }
function V10.enhanceCost(stars, rarity)
	stars = v10clamp(tonumber(stars) or 0, 0, V10.ENHANCE_MAX)
	local r = V10_RARITY[rarity] or 0
	return math.floor((140 + stars * stars * 46 + stars * 220) * (1 + r * 0.35) + 0.5)
end

function V10.starBonus(stars)
	stars = v10clamp(tonumber(stars) or 0, 0, V10.ENHANCE_MAX)
	return {
		atkPct = stars * 2.5,
		critAdd = stars >= V10.ENHANCE_MAX and 10 or 0,
		tier = stars >= 50 and 5 or stars >= 40 and 4 or stars >= 30 and 3 or stars >= 20 and 2 or stars >= 10 and 1 or 0,
	}
end

-- ------------------------------------------------------------- 보석 효과
function V10.gemValue(gemType, grade)
	local t = V10.GEM_BY_ID[gemType]
	if not t then return {} end
	grade = v10clamp(tonumber(grade) or 1, 1, 5)
	local v = t.per[grade] or 0
	if t.id == "ruby" then return { atkPct = v } end
	if t.id == "sapphire" then return { critAdd = v, manaPct = t.perMp and t.perMp[grade] or 0 } end
	if t.id == "emerald" then return { spdPct = v, rngPct = t.perRng and t.perRng[grade] or 0 } end
	return { hpPct = v, defPct = t.perDef and t.perDef[grade] or 0 }
end

function V10.gemSynth(count)
	return (tonumber(count) or 0) >= 3
end

-- ------------------------------------------------------------- 펫 · 망토
function V10.petAura(petId, lv)
	local p = V10.PET_BY_ID[petId]
	if not p then return {} end
	lv = v10clamp(tonumber(lv) or 1, 1, V10.PET_MAX_LV)
	local scale = 1 + (lv - 1) * 0.08
	local out = {}
	for k, v in pairs(p.aura) do out[k] = math.floor(v * scale * 10 + 0.5) / 10 end
	return out
end

function V10.capeTier(lv)
	lv = v10clamp(tonumber(lv) or 1, 1, 10)
	local tier = V10.CAPE_TIERS[1]
	for _, t in ipairs(V10.CAPE_TIERS) do if lv >= t.lv then tier = t end end
	return tier
end

-- ------------------------------------------------------- 경험치 버프 합산
function V10.buffPct(buffs, now)
	buffs = buffs or {}
	now = now or os.time()
	local p = 0
	if (tonumber(buffs.cardUntil) or 0) > now then p = p + 20 end
	if (tonumber(buffs.hotUntil) or 0) > now then p = p + 30 end
	return math.min(V10.XP_BUFF_CAP, p)
end

-- ----------------------------------------------- 오프라인 사냥 보상 (순수 함수)
function V10.offlineReward(state, now)
	state = state or {}
	now = now or os.time()
	local last = tonumber(state.lastLogoutAt) or 0
	if last <= 0 then return { ok = false, reason = "fresh" } end
	local sec = v10clamp(now - last, 0, V10.OFFLINE_CAP)
	local hours = math.floor(sec / 360) / 10
	if hours < 0.2 then return { ok = false, reason = "short", hours = hours } end
	if not state.aipass then return { ok = false, reason = "pass", hours = hours } end
	local lv = v10clamp(tonumber(state.lv) or 1, 1, V10.LEVEL_CAP)
	local z = V10.ZONE_BY_ID[state.zone] or V10.ZONES[1]
	local xp = math.floor(hours * (lv * 62 + 340) * z.xpMul)
	local gold = math.floor(hours * (lv * 48 + 260) * z.goldMul)
	local gems = v10clamp(math.floor(hours / 3 * z.dropMul), 0, 10)
	return { ok = true, hours = hours, sec = sec, capped = V10.OFFLINE_CAP,
		xp = xp, gold = gold, gems = gems, zone = z.id }
end

-- ------------------------------------------------------- 사냥터 몬스터 풀
-- 기본 웨이브 구성의 잡몹 일부만 사냥터 풀에서 다시 뽑는다 (특수 몬스터는 유지)
function V10.zonePoolPick(zoneId, rng)
	local z = V10.ZONE_BY_ID[zoneId]
	if not z or not z.pool then return nil end
	local total = 0
	for _, w in pairs(z.pool) do total = total + w end
	if total <= 0 then return nil end
	local roll = (rng and rng:NextNumber(0, total)) or (math.random() * total)
	local acc = 0
	for kind, w in pairs(z.pool) do
		acc = acc + w
		if roll <= acc then return kind end
	end
	return nil
end

-- ------------------------------------------------------------- 신분 보정치
function V10.mods(state)
	state = state or {}
	local job = V10.JOB_BY_ID[state.job] or V10.JOBS[1]
	local atkPct, hpPct, defPct, spdPct, rngPct, critAdd = 0, 0, 0, 0, 0, 0
	for id, lv in pairs(state.skillLv or {}) do
		for _, node in ipairs(V10.SKILL_TREES[state.job] or {}) do
			if node.id == id and node.kind == "passive" then
				local e = node.eff or {}
				atkPct = atkPct + (e.atkPct or 0) * lv
				hpPct = hpPct + (e.hpPct or 0) * lv
				defPct = defPct + (e.defPct or 0) * lv
				spdPct = spdPct + (e.spdPct or 0) * lv
				rngPct = rngPct + (e.rngPct or 0) * lv
				critAdd = critAdd + (e.critAdd or 0) * lv
			end
		end
	end
	local aura = V10.petAura(state.pet or "qinglong", (state.pets or {})[state.pet or "qinglong"] or 1)
	atkPct = atkPct + (aura.atkPct or 0)
	hpPct = hpPct + (aura.hpPct or 0)
	defPct = defPct + (aura.defPct or 0)
	spdPct = spdPct + (aura.spdPct or 0)
	critAdd = critAdd + (aura.critAdd or 0)
	local capeLv = v10clamp(tonumber(state.cape) or 1, 1, 10)
	atkPct = atkPct + capeLv * 2
	hpPct = hpPct + capeLv * 1
	-- 보석
	for _, socks in pairs(state.sockets or {}) do
		for _, gem in ipairs(socks) do
			local v = V10.gemValue(gem.t, gem.g)
			atkPct = atkPct + (v.atkPct or 0)
			hpPct = hpPct + (v.hpPct or 0)
			defPct = defPct + (v.defPct or 0)
			spdPct = spdPct + (v.spdPct or 0)
			rngPct = rngPct + (v.rngPct or 0)
			critAdd = critAdd + (v.critAdd or 0)
		end
	end
	return {
		job = job.id,
		atkMul = job.atk * (1 + atkPct / 100),
		hpMul = job.hp * (1 + hpPct / 100),
		defMul = 1 + defPct / 100,
		spdMul = job.spd * (1 + spdPct / 100),
		rngMul = 1 + rngPct / 100,
		crit = job.crit + critAdd / 100,
		parts = { atkPct = atkPct, hpPct = hpPct, defPct = defPct, spdPct = spdPct, rngPct = rngPct, critAdd = critAdd },
	}
end

-- ------------------------------------------------------------- 신규 상태
function V10.newState()
	return {
		job = "warrior", xp = 0, sp = 0, zone = "z1",
		skillLv = {}, enhance = {}, sockets = {}, gems = {},
		pets = {}, pet = "qinglong", cape = 1,
		attend = { total = 0, last = "", streak = 0 },
		buffs = { cardUntil = 0, hotUntil = 0 },
		own = { aihunt = false, aipass = false },
		autoHunt = true, passClaimed = {},
		lastLogoutAt = 0,
		quests = { date = "", kills = 0, enh = 0, waves = 0, claimed = {} },
	}
end

function V10.jobName(idOrState, lang)
	local st = type(idOrState) == "table" and idOrState or { job = idOrState }
	local j = V10.JOB_BY_ID[st.job or "warrior"] or V10.JOBS[1]
	return lang == "en" and j.en or j.ko
end

function V10.zoneName(id, lang)
	local z = V10.ZONE_BY_ID[id] or V10.ZONES[1]
	return lang == "en" and z.en or z.ko
end

function V10.version() return "10.0" end


--[[ ============================================================
  V11 — 이벤트 던전 · 문파(길드) · 개인 상점 · Lv.10 단위 장비 · 1~3차 차수 강화
  · 서버(13_V11Endgame)와 클라이언트가 같은 표를 본다.
  · 문파/노점처럼 여러 사람이 함께 쓰는 값은 13_V11Endgame 이 DataStore UpdateAsync 로 다룬다.
  ============================================================ ]]
Shared.V11_VERSION = "11.0"
Shared.V11 = {}
local V11 = Shared.V11

V11.DUNGEONS = {
	exp = { id = "exp", ko = "경험치 던전", en = "EXP Dungeon", icon = "🌀",
		tickets = 3, dur = 60, waves = 3, per = 6, xpMul = 6, goldMul = 2,
		bonusXp = 4200, bonusGold = 6000, bonusJade = 20, bonusGem = { t = "ruby", g = 2 } },
	rush = { id = "rush", ko = "3분 무한 웨이브", en = "3-Minute Endless Rush", icon = "⏱️",
		tickets = 5, dur = 180, interval = 0.9, pack = 3, xpMul = 3, goldMul = 1.6,
		bestGem = { t = "diamond", g = 3 } },
	boss = { id = "boss", ko = "필드 월드 보스", en = "Field World Boss", icon = "🐲",
		respawn = 180, warn = 30, hpMul = 26, expMul = 9, jade = 80, gold = 90000, gems = 4, gear = 1 },
}
V11.DUNGEON_ORDER = { "exp", "rush", "boss" }

V11.FIELD_BOSSES = {
	{ id = "gwangya", ko = "들판의 창귀", en = "Field Warden", tier = 1 },
	{ id = "hwangryong", ko = "황룡 수호자", en = "Gold Dragon Warden", tier = 2 },
	{ id = "mawang", ko = "마계 대장군", en = "Demon Warlord", tier = 3 },
}

V11.GUILD_LEVELS = {
	{ lv = 1, need = 0 }, { lv = 2, need = 500 }, { lv = 3, need = 1500 }, { lv = 4, need = 3500 },
	{ lv = 5, need = 7000 }, { lv = 6, need = 12000 }, { lv = 7, need = 20000 }, { lv = 8, need = 32000 },
	{ lv = 9, need = 50000 }, { lv = 10, need = 75000 }, { lv = 11, need = 110000 }, { lv = 12, need = 160000 },
}
V11.GUILD_CREATE_COST = 50000

V11.GUILDS = {
	{ id = "cheonha", ko = "천하제일", en = "Cheonha Jeil", crest = "🦁", power = 2345678, members = 48, cap = 50, contrib = 7850, rating = 1180 },
	{ id = "baiho", ko = "백호무문", en = "White Tiger Sect", crest = "🐯", power = 3120450, members = 50, cap = 50, contrib = 14200, rating = 1310 },
	{ id = "cheongryong", ko = "청룡회", en = "Azure Dragon Guild", crest = "🐉", power = 1980220, members = 42, cap = 50, contrib = 6100, rating = 1040 },
}
V11.GUILD_BY_ID = {}
for _, g in ipairs(V11.GUILDS) do V11.GUILD_BY_ID[g.id] = g end

V11.GUILD_SHOP = {
	{ id = "g_ruby4", kind = "gem", gem = { t = "ruby", g = 4 }, coins = 900, needLv = 3, ko = "루비 4등급", en = "Ruby Grade 4", icon = "♦️" },
	{ id = "g_sapp4", kind = "gem", gem = { t = "sapphire", g = 4 }, coins = 900, needLv = 3, ko = "사파이어 4등급", en = "Sapphire Grade 4", icon = "♦" },
	{ id = "g_dia4", kind = "gem", gem = { t = "diamond", g = 4 }, coins = 900, needLv = 3, ko = "다이아 4등급", en = "Diamond Grade 4", icon = "♦" },
	{ id = "g_scroll", kind = "buff", coins = 500, needLv = 1, ko = "문파 비급 · 경험치 카드", en = "Sect Scroll · EXP Card", icon = "📜" },
	{ id = "g_gear60", kind = "gear", gear = "t60_weapon", coins = 1400, needLv = 5, ko = "금군의 검 (Lv.60)", en = "Royal Guard Sword (Lv.60)", icon = "⚔️" },
	{ id = "g_gear100", kind = "gear", gear = "t100_weapon", coins = 2600, needLv = 8, ko = "장수의 검 (Lv.100)", en = "General Sword (Lv.100)", icon = "🗡️" },
	{ id = "g_jade", kind = "jade", jade = 120, coins = 1200, needLv = 4, ko = "옥패 120", en = "Jade 120", icon = "💠" },
}
V11.GUILD_SHOP_BY_ID = {}
for _, it in ipairs(V11.GUILD_SHOP) do V11.GUILD_SHOP_BY_ID[it.id] = it end

V11.GUILD_WAR = { openHour = 20, openMinute = 0, minutes = 30, rounds = 5,
	winCoins = 320, winJade = 60, loseCoins = 110, loseJade = 20 }

-- Lv.10 단위 장비 20단계 × 3종 (무기 · 갑주 · 옥구슬)
V11.TIER_ROOTS = {
	{ lv = 10, ko = "무명", en = "Nameless" }, { lv = 20, ko = "의병", en = "Militia" },
	{ lv = 30, ko = "별초", en = "Night Raid" }, { lv = 40, ko = "정예", en = "Elite" },
	{ lv = 50, ko = "절도", en = "Command" }, { lv = 60, ko = "금군", en = "Royal Guard" },
	{ lv = 70, ko = "선봉", en = "Vanguard" }, { lv = 80, ko = "맹호", en = "Fierce Tiger" },
	{ lv = 90, ko = "백전", en = "Veteran" }, { lv = 100, ko = "장수", en = "General" },
	{ lv = 110, ko = "설원", en = "Snowfield" }, { lv = 120, ko = "용문", en = "Dragon Gate" },
	{ lv = 130, ko = "천검", en = "Heaven Sword" }, { lv = 140, ko = "귀신", en = "Revenant" },
	{ lv = 150, ko = "마계", en = "Demon Realm" }, { lv = 160, ko = "뇌제", en = "Thunder Lord" },
	{ lv = 170, ko = "성왕", en = "Holy King" }, { lv = 180, ko = "천존", en = "Heavenly Lord" },
	{ lv = 190, ko = "신룡", en = "Divine Dragon" }, { lv = 200, ko = "천상", en = "Celestial" },
}
V11.TIER_KINDS = {
	{ id = "weapon", slot = "weapon", icon = "⚔️", model = "sword", ko = "검", en = "Sword" },
	{ id = "armor", slot = "hat", icon = "🛡️", model = "helm", ko = "갑주", en = "Armor" },
	{ id = "accessory", slot = "aura", icon = "🔮", model = "charm", ko = "옥구슬", en = "Jade Orb" },
}

function V11.tierRarity(idx)
	if idx < 5 then return "rare" elseif idx < 11 then return "epic" elseif idx < 17 then return "legendary" end
	return "mythic"
end

function V11.tierValue(idx) return 3000 + idx * 2600 end

function V11.tierStats(kind, idx)
	if kind == "weapon" then return { atk = 12 + idx * 9, crit = idx >= 10 and math.floor((idx - 9) * 0.8) or 0 } end
	if kind == "armor" then return { atk = 4 + idx * 4, rng = 2 + idx * 2 } end
	return { crit = 4 + idx, spd = math.floor(4 + idx * 1.5 + 0.5) }
end

-- Lv.10 단위 장비를 Shared.GEAR 에 실제로 넣는다 (Core.grantGear · 장착 · 3D 가 그대로 쓴다)
V11.TIERS = {}
V11.TIER_GEAR = {}
V11.TIER_BY_ID = {}
do
	for i, root in ipairs(V11.TIER_ROOTS) do
		local row = { lv = root.lv, idx = i - 1, ko = root.ko, en = root.en, rarity = V11.tierRarity(i - 1), items = {} }
		for _, kind in ipairs(V11.TIER_KINDS) do
			local st = V11.tierStats(kind.id, i - 1)
			local item = {
				id = "t" .. root.lv .. "_" .. kind.id, slot = kind.slot, rarity = row.rarity,
				icon = kind.icon, model = kind.model, tierLv = root.lv, tierKind = kind.id,
				ko = root.ko .. "의 " .. kind.ko, en = root.en .. " " .. kind.en,
			}
			for k, v in pairs(st) do item[k] = v end
			table.insert(row.items, item)
			table.insert(V11.TIER_GEAR, item)
			V11.TIER_BY_ID[item.id] = item
			-- 기본 장비 18종 표(#Shared.GEAR)는 그대로 두고, Lv.10 장비는 ID 표에만 넣는다.
			-- (Core.grantGear · equipGear 는 GEAR_BY_ID 로 찾으므로 그대로 동작한다)
			if not Shared.GEAR_BY_ID[item.id] then
				Shared.GEAR_BY_ID[item.id] = item
			end
		end
		table.insert(V11.TIERS, row)
	end
end

-- 1차 파랑 → 2차 빨강 → 3차 보라
V11.CHASU = {
	{ n = 0, col = "#9fb4d6", atkPct = 0, critAdd = 0, stars = 0, gold = 0, jade = 0 },
	{ n = 1, col = "#3b82f6", atkPct = 10, critAdd = 3, stars = 10, gold = 24000, jade = 60 },
	{ n = 2, col = "#ef4444", atkPct = 22, critAdd = 7, stars = 25, gold = 72000, jade = 150 },
	{ n = 3, col = "#a855f7", atkPct = 38, critAdd = 12, stars = 40, gold = 180000, jade = 320 },
}
V11.CHASU_MAX = 3

function V11.chasuDef(n)
	n = math.max(0, math.min(V11.CHASU_MAX, math.floor(tonumber(n) or 0)))
	return V11.CHASU[n + 1]
end

function V11.chasuBonus(n)
	local d = V11.chasuDef(n)
	return { n = d.n, atkPct = d.atkPct, critAdd = d.critAdd, col = d.col }
end

function V11.chasuCost(n)
	local nextN = math.floor(tonumber(n) or 0) + 1
	if nextN > V11.CHASU_MAX then return nil end
	local d = V11.CHASU[nextN + 1]
	return { n = nextN, gold = d.gold, jade = d.jade, stars = d.stars, atkPct = d.atkPct, col = d.col }
end

function V11.guildLevel(contrib)
	contrib = math.max(0, tonumber(contrib) or 0)
	local lv = 1
	for _, row in ipairs(V11.GUILD_LEVELS) do if contrib >= row.need then lv = row.lv end end
	return lv
end

function V11.guildNeedNext(contrib)
	contrib = math.max(0, tonumber(contrib) or 0)
	for _, row in ipairs(V11.GUILD_LEVELS) do if contrib < row.need then return row.need end end
	return V11.GUILD_LEVELS[#V11.GUILD_LEVELS].need
end

function V11.guildWarWindow(now)
	local t = now or os.time()
	local d = os.date("*t", t)
	local start = os.time({ year = d.year, month = d.month, day = d.day, hour = V11.GUILD_WAR.openHour, min = V11.GUILD_WAR.openMinute, sec = 0 })
	local finish = start + V11.GUILD_WAR.minutes * 60
	return { open = t >= start and t <= finish, start = start, finish = finish }
end

-- 보석/장비 시세 (개인 상점용)
V11.GEM_VALUE = { ruby = { 800, 2400, 6500, 16000, 40000 }, sapphire = { 800, 2400, 6500, 16000, 40000 },
	emerald = { 800, 2400, 6500, 16000, 40000 }, diamond = { 900, 2600, 7000, 17000, 42000 } }

function V11.gemValue(gemType, grade)
	local row = V11.GEM_VALUE[gemType] or V11.GEM_VALUE.ruby
	return row[math.max(1, math.min(5, math.floor(tonumber(grade) or 1)))] or 800
end

function V11.itemValue(kind, ref)
	if kind == "gem" then
		local t, g = string.match(tostring(ref or ""), "^(%a+):(%d+)$")
		return V11.gemValue(t or "ruby", tonumber(g) or 1)
	end
	local item = V11.TIER_BY_ID[ref] or Shared.GEAR_BY_ID[ref]
	if not item then return 3000 end
	if item.tierLv then return V11.tierValue(item.tierLv / 10 - 1) end
	local rar = { common = 900, rare = 2400, epic = 6500, legendary = 16000, mythic = 40000 }
	return rar[item.rarity] or 900
end

-- 장비 처치 드랍: 레벨에 맞는 Lv.10 단계 (보스는 한 단계 위)
function V11.tierDropId(level, bonus, rng)
	local idx = math.max(0, math.min(#V11.TIERS - 1, math.floor(((tonumber(level) or 1) - 1) / 10)))
	idx = idx + (tonumber(bonus) or 0)
	if rng and rng:NextNumber(0, 1) < 0.45 then idx = idx + 1 end
	idx = math.max(0, math.min(#V11.TIERS - 1, idx))
	local row = V11.TIERS[idx + 1]
	return row.items[math.random(1, #row.items)].id
end

-- 차수까지 반영한 전투 보정치 (V10 화면 보정 위에 곱해 쓴다)
function V11.mods(state, equipped)
	state = state or {}
	local chasu = state.chasu or {}
	local equippedList = equipped or {}
	local atkPct, critAdd, top = 0, 0, 0
	for _, id in pairs(equippedList) do
		local n = math.max(0, math.min(V11.CHASU_MAX, math.floor(tonumber(chasu[id]) or 0)))
		if n > top then top = n end
		atkPct = atkPct + V11.chasuDef(n).atkPct
		critAdd = critAdd + V11.chasuDef(n).critAdd
	end
	return { chasu = top, atkPct = atkPct, critAdd = critAdd, col = V11.chasuDef(top).col }
end

function V11.dayKey(t)
	return os.date("%Y-%m-%d", t or os.time())
end

function V11.newState()
	return {
		version = 11,
		day = "",
		tickets = { exp = V11.DUNGEONS.exp.tickets, rush = V11.DUNGEONS.rush.tickets },
		runs = { exp = 0, rush = 0 },
		rushBest = { score = 0, kills = 0 },
		boss = { nextAt = 0, kills = 0, last = nil },
		guild = { id = "", name = "무명 문파", created = false, contrib = 0, coins = 0, members = 1,
			shop = {}, pvp = { wins = 0, losses = 0, rating = 1000, played = 0, last = nil } },
		tiers = {}, chasu = {},
		stall = { listings = {}, nextId = 1, sold = {}, bought = {} },
		drops = 0, lastDrop = nil,
	}
end

function V11.version() return "11.0" end

--[[ ============================================================
  V11.1 — 웨이브 클리어 3택 부적(Boon) 카드
  · 웨이브를 깰 때마다 카드 3장 중 1장을 골라 중첩한다 (로그라이크)
  · 어명이 내리는 4의 배수 웨이브에서는 열지 않는다 (선택창이 겹치지 않게)
  · 사파리판 palace-world/js/v11-boon.js 와 같은 13종 · 같은 수치
  · 06_BoonSystem(서버) 이 오퍼·선택·중첩을, 06_BoonUI(클라이언트) 가 카드 UI 를 맡는다
  ============================================================ ]]
Shared.BOON_VERSION = "11.1"
Shared.BOON = {}
local Boon = Shared.BOON

Boon.MAX_CARDS = 3        -- 한 번에 보여 주는 카드 수
Boon.AUTO_SECONDS = 15    -- 사람이 고르지 않으면 자동 선택까지
Boon.AUTO_FAST = 1.2      -- AI 자동사냥 중에는 빠르게
Boon.EDICT_EVERY = 4      -- 어명 웨이브 (부적을 열지 않는다)

Boon.RARITY = {
	common = { w = 60, score = 1, col = "#9fb4d6", ko = "일반", en = "Common" },
	rare = { w = 27, score = 2, col = "#5ab0ff", ko = "희귀", en = "Rare" },
	epic = { w = 10, score = 3, col = "#b483ff", ko = "영웅", en = "Epic" },
	legendary = { w = 3, score = 4, col = "#ffd05e", ko = "전설", en = "Legendary" },
}
Boon.RARITY_ORDER = { "common", "rare", "epic", "legendary" }

-- key = 전투에서 읽는 배율 이름 (Boon.mul) · val = 1중첩당 값
Boon.CARDS = {
	{ id = "iron", icon = "⚔️", rarity = "common", max = 5, key = "atk", val = 0.12,
		ko = "무쇠 검결", en = "Iron Edge",
		koDesc = "아군·탑 공격력 +12%", enDesc = "Allies & towers ATK +12%" },
	{ id = "tax", icon = "🪙", rarity = "common", max = 5, key = "gold", val = 0.15,
		ko = "세도가의 인장", en = "Tax Seal",
		koDesc = "금전 획득 +15%", enDesc = "Gold gain +15%" },
	{ id = "scholar", icon = "📜", rarity = "common", max = 5, key = "xp", val = 0.20,
		ko = "장원급제", en = "Top Scholar",
		koDesc = "경험치 획득 +20%", enDesc = "EXP gain +20%" },
	{ id = "wall", icon = "🧱", rarity = "common", max = 5, key = "hp", val = 150,
		ko = "성벽 보강", en = "Rampart",
		koDesc = "어좌 최대 HP +150 · 즉시 +150 회복", enDesc = "Throne max HP +150, heal +150 now" },

	{ id = "volley", icon = "🏹", rarity = "rare", max = 4, key = "ranged", val = 0.18,
		ko = "화살 세례", en = "Arrow Volley",
		koDesc = "원거리 유닛 공격력 +18%", enDesc = "Ranged units ATK +18%" },
	{ id = "medic", icon = "⚕️", rarity = "rare", max = 3, key = "heal", val = 0.40,
		ko = "의관 파견", en = "Royal Physician",
		koDesc = "어좌 회복량 +40%", enDesc = "Throne healing +40%" },
	{ id = "reinforce", icon = "🛡️", rarity = "rare", max = 3, key = "summon", val = 0,
		ko = "긴급 증원", en = "Emergency Muster",
		koDesc = "정전 앞에 창병·포수 즉시 소환", enDesc = "Summon a spear & cannon guard at once" },
	{ id = "greed", icon = "🏆", rarity = "rare", max = 3, key = "gold", val = 0.30,
		ko = "탐욕의 성배", en = "Goblet of Greed",
		koDesc = "금전 획득 +30%", enDesc = "Gold gain +30%" },

	{ id = "drum", icon = "🥁", rarity = "epic", max = 3, key = "spd", val = 0.10,
		ko = "진군의 북", en = "War Drum",
		koDesc = "아군 공격 속도 +10%", enDesc = "Ally attack speed +10%" },
	{ id = "frost", icon = "❄️", rarity = "epic", max = 3, key = "slow", val = 0.08,
		ko = "서리 결계", en = "Frost Ward",
		koDesc = "적 이동 속도 -8%", enDesc = "Enemy move speed -8%" },
	{ id = "talisman", icon = "⚡", rarity = "epic", max = 3, key = "skill", val = 0.08,
		ko = "천둥 부적", en = "Thunder Charm",
		koDesc = "신분 스킬 재사용 대기 -8%", enDesc = "Skill cooldown -8%" },

	{ id = "dragon", icon = "🐉", rarity = "legendary", max = 2, key = "atk", val = 0.35,
		ko = "황룡의 가호", en = "Gold Dragon",
		koDesc = "전군 공격력 +35%", enDesc = "All forces ATK +35%" },
	{ id = "jade", icon = "💠", rarity = "legendary", max = 2, key = "jade", val = 2,
		ko = "옥새의 축복", en = "Jade Seal",
		koDesc = "웨이브 클리어 옥패 +2", enDesc = "Wave clear jade +2" },
}

Boon.BY_ID = {}
Boon.ORDER = {}
for _, card in ipairs(Boon.CARDS) do
	Boon.BY_ID[card.id] = card
	table.insert(Boon.ORDER, card.id)
end

-- 부적 상태표 (플레이어별 pd.boons) : [cardId] = 중첩 수
function Boon.newState() return {} end

function Boon.stack(st, id)
	if type(st) ~= "table" then return 0 end
	return tonumber(st[id]) or 0
end

function Boon.count(st)
	local n = 0
	if type(st) ~= "table" then return 0 end
	for id, v in pairs(st) do
		if Boon.BY_ID[id] and (tonumber(v) or 0) > 0 then n = n + 1 end
	end
	return n
end

function Boon.totalStacks(st)
	local n = 0
	if type(st) ~= "table" then return 0 end
	for id, v in pairs(st) do
		if Boon.BY_ID[id] then n = n + math.max(0, math.floor(tonumber(v) or 0)) end
	end
	return n
end

-- 1중첩 추가. 이미 최대면 false (오퍼에서도 빠진다)
function Boon.addStack(st, id)
	local card = Boon.BY_ID[id]
	if not card or type(st) ~= "table" then return false end
	local n = Boon.stack(st, id)
	if n >= card.max then return false end
	st[id] = n + 1
	return true
end

function Boon.isMaxed(st, id)
	local card = Boon.BY_ID[id]
	if not card then return true end
	return Boon.stack(st, id) >= card.max
end

-- 전투 배율. 모르는 키는 1
function Boon.mul(st, key)
	local iron, dragon = Boon.stack(st, "iron"), Boon.stack(st, "dragon")
	local tax, greed = Boon.stack(st, "tax"), Boon.stack(st, "greed")
	if key == "atk" then return (1 + 0.12 * iron) * (1 + 0.35 * dragon) end
	if key == "gold" then return (1 + 0.15 * tax) * (1 + 0.30 * greed) end
	if key == "xp" then return 1 + 0.20 * Boon.stack(st, "scholar") end
	if key == "ranged" then return 1 + 0.18 * Boon.stack(st, "volley") end
	if key == "heal" then return 1 + 0.40 * Boon.stack(st, "medic") end
	if key == "spd" then return 1 + 0.10 * Boon.stack(st, "drum") end
	if key == "slow" then return 0.92 ^ Boon.stack(st, "frost") end
	if key == "skill" then return math.max(0.4, 1 - 0.08 * Boon.stack(st, "talisman")) end
	return 1
end

function Boon.jadeBonus(st) return 2 * Boon.stack(st, "jade") end

function Boon.weight(rarity, wave)
	local row = Boon.RARITY[rarity] or Boon.RARITY.common
	local w = row.w
	wave = math.max(0, tonumber(wave) or 0)
	if rarity == "legendary" then w = w + math.min(12, math.floor(wave / 6)) end
	if rarity == "epic" then w = w + math.min(8, math.floor(wave / 10)) end
	return w
end

function Boon.eligible(st)
	local out = {}
	for _, card in ipairs(Boon.CARDS) do
		if not Boon.isMaxed(st, card.id) then table.insert(out, card) end
	end
	return out
end

-- 카드 n장 뽑기 (같은 카드가 두 번 나오지 않는다). rng 는 Random.new() 또는 math.random
function Boon.roll(st, wave, rng, n)
	n = math.max(1, math.min(Boon.MAX_CARDS, tonumber(n) or Boon.MAX_CARDS))
	local pool = Boon.eligible(st)
	local picked, guard = {}, 0
	while #picked < n and #pool > 0 and guard < 80 do
		guard = guard + 1
		local sum = 0
		for _, card in ipairs(pool) do sum = sum + Boon.weight(card.rarity, wave) end
		local roll
		if rng and rng.NextNumber then roll = rng:NextNumber(0, sum) else roll = math.random() * sum end
		local acc, idx = 0, #pool
		for i, card in ipairs(pool) do
			acc = acc + Boon.weight(card.rarity, wave)
			if roll <= acc then idx = i break end
		end
		table.insert(picked, pool[idx].id)
		table.remove(pool, idx)
	end
	return picked
end

-- 자동 선택: 가장 희귀한 카드, 같은 희귀도면 덜 쌓인 카드
function Boon.best(ids, st)
	local best, bestScore = nil, -1
	for _, id in ipairs(ids or {}) do
		local card = Boon.BY_ID[id]
		if card then
			local s = (Boon.RARITY[card.rarity] or Boon.RARITY.common).score / (1 + 0.35 * Boon.stack(st, id))
			if s > bestScore then bestScore, best = s, id end
		end
	end
	return best
end

function Boon.name(id, lang)
	local card = Boon.BY_ID[id]
	if not card then return tostring(id) end
	return (lang == "en") and card.en or card.ko
end

function Boon.desc(id, lang)
	local card = Boon.BY_ID[id]
	if not card then return "" end
	return (lang == "en") and card.enDesc or card.koDesc
end

function Boon.rarityName(rarity, lang)
	local row = Boon.RARITY[rarity] or Boon.RARITY.common
	return (lang == "en") and row.en or row.ko
end

-- 요약 (토스트·툴팁): "무쇠 검결 3 · 세도가의 인장 2"
function Boon.summary(st, lang)
	local parts = {}
	for _, id in ipairs(Boon.ORDER) do
		local n = Boon.stack(st, id)
		if n > 0 then table.insert(parts, Boon.name(id, lang) .. " " .. n) end
	end
	return table.concat(parts, " · ")
end

function Boon.version() return Shared.BOON_VERSION end


--[[ ============================================================
  V12 — 리얼 PBR · 황혼 궁궐 조명 (palace-v12-battle-concept 확정 시안)
  · Lighting.Technology = Future (rbxlx 의 Lighting 노드에 이미 4 로 들어 있다)
  · 황혼 Atmosphere(연기·안개) + Bloom + ColorCorrection + SunRays
  · 횃불 PointLight 를 태그(PalaceTorch) 또는 이름(Torch/Lantern/화로)으로 찾아 붙인다
  · 블렌더에서 만든 .glb 의 SurfaceAppearance 텍스처를 파트 이름으로 매칭한다
  · 실제 적용은 StarterPlayerScripts/07_PbrLighting.client.lua 가 한다
  ============================================================ ]]
Shared.V12_VERSION = "12.0"
Shared.PBR = {}
local PBR = Shared.PBR

PBR.TAG = "PalaceTorch"

-- 프리셋: 시안의 황혼(dusk)이 기본, 낮/밤은 기존 버튼과 호환
PBR.LIGHTING = {
	dusk = {
		name = "dusk", clockTime = 18.35, brightness = 1.75, exposure = 0.12, environmentDiffuse = 0.55,
		ambient = { 46, 40, 52 }, outdoor = { 132, 96, 78 }, shadowSoftness = 0.35,
	},
	day = {
		name = "day", clockTime = 14.4, brightness = 2.6, exposure = 0.0, environmentDiffuse = 0.6,
		ambient = { 72, 74, 84 }, outdoor = { 132, 138, 148 }, shadowSoftness = 0.25,
	},
	night = {
		name = "night", clockTime = 22.0, brightness = 0.95, exposure = 0.18, environmentDiffuse = 0.45,
		ambient = { 30, 34, 48 }, outdoor = { 58, 66, 88 }, shadowSoftness = 0.45,
	},
}
PBR.DEFAULT_PRESET = "dusk"

-- 황혼 연무: 지평선은 따뜻하고 위는 짙은 남색 (Haze 0 = 검정, 1 = 회백)
PBR.ATMOSPHERE = {
	density = 0.42, offset = 0.05, color = { 122, 96, 84 }, decay = { 74, 68, 72 },
	glare = 0.35, haze = 0.9,
}
PBR.BLOOM = { intensity = 0.55, size = 30, threshold = 0.92 }
PBR.COLOR = { brightness = -0.012, contrast = 0.1, saturation = 0.12, tint = { 255, 246, 232 } }
PBR.SUNRAYS = { intensity = 0.06, spread = 0.55 }
PBR.DOF = { focusDistance = 42, inFocusRadius = 60, farIntensity = 0.12, nearIntensity = 0 }

-- 횃불: 부드러운 감쇠, 그림자 없음(성능), 두 주기 사인으로 흔든다
PBR.TORCH = {
	color = { 255, 150, 74 }, brightness = 2.4, range = 30, flicker = 0.16, shadows = false,
	secondary = { color = { 255, 196, 132 }, brightness = 0.7, range = 9 },
	names = { "torch", "lantern", "brazier", "화로", "횃불", "초롱" },
}

-- 블렌더 .glb 를 올린 뒤 여기에 파트 이름 → 텍스처 자산 ID 를 채운다 (rbxassetid://...)
-- 예) ["GateRoof"] = { colorMap = "rbxassetid://0", normalMap = "rbxassetid://0",
--                      roughnessMap = "rbxassetid://0", metalnessMap = "rbxassetid://0" }
PBR.SURFACE = {}
PBR.SURFACE_HINT = { "Albedo", "Normal", "Roughness", "Metallic" }

function PBR.preset(id)
	return PBR.LIGHTING[id or PBR.DEFAULT_PRESET] or PBR.LIGHTING[PBR.DEFAULT_PRESET]
end

-- 파트 이름이 횃불 후보인가 (태그가 있으면 항상 참)
function PBR.isTorch(name)
	local low = string.lower(tostring(name or ""))
	for _, key in ipairs(PBR.TORCH.names) do
		if string.find(low, string.lower(key), 1, true) then return true end
	end
	return false
end


return Shared
