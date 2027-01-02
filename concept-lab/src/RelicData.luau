--!strict
-- STAR ALTAR · RelicData — 31 relics, 9 tiers, total weight 1,000,000
-- Mirrors downloads/overnight-mvp-playable.html (single source of truth: this table).

local RelicData = {}

RelicData.TIERS = {
	{ i = 1, id = "common", name = "일반", color = "#C9D6E8", color2 = "#F2F7FF" },
	{ i = 2, id = "uncommon", name = "고급", color = "#6FE08F", color2 = "#D8FFE4" },
	{ i = 3, id = "rare", name = "희귀", color = "#5CC8FF", color2 = "#DFF4FF" },
	{ i = 4, id = "epic", name = "영웅", color = "#C084FC", color2 = "#F0E2FF" },
	{ i = 5, id = "legendary", name = "전설", color = "#FFC94A", color2 = "#FFF1C8" },
	{ i = 6, id = "mythic", name = "신화", color = "#FF5D73", color2 = "#FFD9DE" },
	{ i = 7, id = "celestial", name = "천상", color = "#7FF5E6", color2 = "#E2FFFB" },
	{ i = 8, id = "transcendent", name = "초월", color = "#E4D2FF", color2 = "#FBF5FF" },
	{ i = 9, id = "genesis", name = "창세", color = "#FFF0BF", color2 = "#FFFFFF" },
}

RelicData.DUST  = { 12, 35, 110, 400, 1500, 8000, 45000, 220000, 1500000 }
RelicData.CRAFT = { 80, 240, 800, 3000, 12000, 70000, 400000, 2000000, 12000000 }

RelicData.RARE_TIER = 3
RelicData.DUP_DUST_RATE = 0.25
RelicData.STAR_DUPS = 3
RelicData.STAR_MAX = 5
RelicData.IDLE_RATE_FACTOR = 0.04
RelicData.IDLE_CAP_SEC = 8 * 3600
RelicData.TOTAL_WEIGHT = 1000000

RelicData.RELICS = {
	{ id = "dawn-shard", name = "여명의 조각", tier = 1, w = 97416, family = "빛", colors = { "#FFE8C2", "#FFB86B", "#FFF7EA" }, fx = { rings = 1, embers = 8 }, flavor = "해가 처음 뜰 때 제단에 맺히는 빛의 결정." },
	{ id = "dew-halo", name = "이슬방울 성광", tier = 1, w = 97416, family = "물", colors = { "#D6FFF2", "#7BE0C4", "#F2FFFB" }, fx = { rings = 1, snow = 10 }, flavor = "새벽 안개에서 떨어진 이슬이 둥근 빛으로 굳었다." },
	{ id = "star-seed", name = "작은 별씨", tier = 1, w = 97416, family = "별", colors = { "#FFF6B8", "#FFD84D", "#FFFDF0" }, fx = { petals = 10 }, flavor = "별이 떨어져 남긴 씨앗. 아직 빛이 새어 나온다." },
	{ id = "ash-feather", name = "잿빛 깃털", tier = 1, w = 97416, family = "바람", colors = { "#D7E1F0", "#8FA3BF", "#F5F8FF" }, fx = { petals = 8, embers = 6 }, flavor = "불꽃이 지나간 자리에 남은 가벼운 깃털." },
	{ id = "bronze-compass", name = "청동 나침반", tier = 1, w = 97416, family = "시간", colors = { "#F2C98A", "#4FC3C8", "#FFF0D6" }, fx = { rings = 1, gear = 1 }, flavor = "어디를 가리켜도 제단의 중심을 향한다." },
	{ id = "moonlit-moss", name = "달빛 이끼", tier = 1, w = 97419, family = "빛", colors = { "#CFF0D8", "#6FD39A", "#F4FFF7" }, fx = { embers = 14, rings = 1 }, flavor = "달이 뜨는 밤에만 은은하게 숨을 쉰다." },
	{ id = "thunder-shard", name = "벼락의 파편", tier = 2, w = 48000, family = "폭풍", colors = { "#FFE66B", "#9B7BFF", "#FFFBE0" }, fx = { lightning = 1, rings = 1 }, flavor = "천둥이 부러뜨린 하늘의 조각. 아직 지직거린다." },
	{ id = "crystal-eye", name = "수정의 눈", tier = 2, w = 48000, family = "결정", colors = { "#8FF4FF", "#2BB8FF", "#EFFCFF" }, fx = { crystals = 4, rings = 1 }, flavor = "수정 한가운데가 당신을 바라본다." },
	{ id = "red-blossom", name = "붉은 매화", tier = 2, w = 48000, family = "꽃", colors = { "#FFB3C1", "#FF5C7A", "#FFF0F3" }, fx = { petals = 16 }, flavor = "전설에 따르면 한겨울 제단에서 피었다." },
	{ id = "silver-spindle", name = "은빛 물레", tier = 2, w = 48000, family = "시간", colors = { "#DCE9FF", "#8AA9FF", "#FFFFFF" }, fx = { rings = 2 }, flavor = "실을 잣듯 시간을 감아 돌린다." },
	{ id = "wind-serpent", name = "바람의 뱀", tier = 2, w = 48000, family = "바람", colors = { "#9FFFE0", "#2ED3A0", "#F0FFF9" }, fx = { rings = 2, embers = 12 }, flavor = "보이지 않는 몸으로 제단 둘레를 감돈다." },
	{ id = "teal-phoenix", name = "청록 봉황 깃", tier = 3, w = 22000, family = "바람", colors = { "#5FF2E0", "#FFD166", "#EAFFFB" }, fx = { wings = 1, petals = 12, rings = 1 }, flavor = "한 번 불탄 봉황이 다시 날개를 펴는 빛." },
	{ id = "constellation-mirror", name = "별자리 거울", tier = 3, w = 22000, family = "별", colors = { "#9FC4FF", "#57E0FF", "#F0F7FF" }, fx = { constellation = 1, rings = 1 }, flavor = "밤하늘을 거울 삼아 별의 길을 비춘다." },
	{ id = "lightning-heart", name = "번개의 심장", tier = 3, w = 22000, family = "폭풍", colors = { "#7FD8FF", "#C7B8FF", "#FFFFFF" }, fx = { lightning = 2, rings = 2 }, flavor = "박동할 때마다 하늘이 한 번 번쩍인다." },
	{ id = "dusk-bell", name = "황혼의 종", tier = 3, w = 22000, family = "빛", colors = { "#FFB37A", "#B388FF", "#FFF1E6" }, fx = { rings = 2, halo = 1, embers = 10 }, flavor = "울리면 하루의 끝과 시작이 겹쳐진다." },
	{ id = "abyssal-crown", name = "심해의 왕관", tier = 3, w = 22000, family = "물", colors = { "#5FE3D4", "#1C7FA8", "#E9FFFC" }, fx = { halo = 1, crystals = 5, rings = 1 }, flavor = "빛이 닿지 않던 바다 밑에서도 스스로 빛났다." },
	{ id = "sanctuary-pillar", name = "성역의 기둥", tier = 4, w = 10000, family = "빛", colors = { "#FFE2A6", "#FFC060", "#FFF8E8" }, fx = { pillar = 1, rings = 2, embers = 16 }, flavor = "하늘과 땅을 잇는 황금빛 기둥." },
	{ id = "comet-mane", name = "유성의 갈기", tier = 4, w = 10000, family = "별", colors = { "#FFB86B", "#5FE0FF", "#FFF4E6" }, fx = { petals = 20, rings = 2, embers = 20 }, flavor = "유성이 꼬리를 흔들 때마다 별가루가 쏟아진다." },
	{ id = "frost-throne", name = "얼음 왕좌", tier = 4, w = 10000, family = "결정", colors = { "#DFF6FF", "#86D8FF", "#FFFFFF" }, fx = { crystals = 7, halo = 1, snow = 16 }, flavor = "닿는 순간 공기마저 결정이 된다." },
	{ id = "magenta-prism", name = "자홍 렌즈", tier = 4, w = 10000, family = "결정", colors = { "#FF7AE0", "#5FE8FF", "#FFF0FC" }, fx = { prism = 6, rings = 2 }, flavor = "빛을 꺾어 일곱 갈래의 길로 나눈다." },
	{ id = "solar-crown", name = "태양의 왕관", tier = 5, w = 5000, family = "빛", colors = { "#FFD34D", "#FF8A1F", "#FFF7D6" }, fx = { halo = 1, rings = 2, pillar = 1, embers = 26 }, flavor = "작은 태양 하나를 왕관에 얹었다." },
	{ id = "galaxy-spiral", name = "은하 나선", tier = 5, w = 5000, family = "별", colors = { "#B98CFF", "#5FE0FF", "#F3ECFF" }, fx = { galaxy = 130, rings = 2 }, flavor = "수십억 개의 별이 한 점을 돌고 있다." },
	{ id = "eye-of-storm", name = "폭풍의 눈", tier = 5, w = 5000, family = "폭풍", colors = { "#9CC8FF", "#FFFFFF", "#5F8FFF" }, fx = { lightning = 3, rings = 3, halo = 1 }, flavor = "폭풍 한가운데는 언제나 고요했다." },
	{ id = "crimson-eclipse", name = "핏빛 월식", tier = 6, w = 2500, family = "심연", colors = { "#FF4D6D", "#24060E", "#FFC15E" }, fx = { blackhole = 1, rings = 2, embers = 30 }, flavor = "달이 별을 삼키던 날, 제단에 그림자가 드리웠다." },
	{ id = "seraphic-wings", name = "천상의 날개", tier = 6, w = 2500, family = "빛", colors = { "#FFF4D6", "#FFD98A", "#8FF4FF" }, fx = { wings = 1, pillar = 1, petals = 20, rings = 1 }, flavor = "여섯 장의 빛깔 날개가 제단을 감싼다." },
	{ id = "chrono-gear", name = "시공의 톱니", tier = 6, w = 2500, family = "시간", colors = { "#FFC46B", "#54E6D2", "#FFF4DE" }, fx = { gear = 1, rings = 3, constellation = 1 }, flavor = "한 톱니가 돌 때마다 과거가 하나씩 바뀐다." },
	{ id = "aurora-crown", name = "오로라 왕관", tier = 7, w = 1200, family = "바람", colors = { "#7CFFE0", "#B58CFF", "#7CFF9E" }, fx = { aurora = 3, pillar = 1, petals = 18, halo = 1 }, flavor = "극지의 밤하늘이 왕관 모양으로 내려앉았다." },
	{ id = "nebula-heart", name = "성운의 심장", tier = 7, w = 1200, family = "별", colors = { "#FF9AE6", "#7CC8FF", "#F5E8FF" }, fx = { galaxy = 160, rings = 2, constellation = 1, embers = 20 }, flavor = "새 별이 태어나는 요람을 손안에 담았다." },
	{ id = "infinite-mobius", name = "무한의 뫼비우스", tier = 8, w = 300, family = "심연", colors = { "#E8D8FF", "#7CF2FF", "#FFE58A" }, fx = { rings = 3, lightning = 2, constellation = 1, prism = 6 }, flavor = "끝을 따라가면 다시 시작이 나오는 고리." },
	{ id = "platinum-constellation", name = "백금 성좌", tier = 8, w = 300, family = "별", colors = { "#FFFFFF", "#BFE9FF", "#FFE9A8" }, fx = { constellation = 1, wings = 1, pillar = 1, galaxy = 80, rings = 2 }, flavor = "하늘의 모든 별이 백금으로 굳어 하나가 되었다." },
	{ id = "genesis-star", name = "창세의 별", tier = 9, w = 1, family = "창세", colors = { "#FFF7DD", "#FFD76A", "#8FF7FF" }, fx = { blackhole = 1, rings = 3, wings = 1, pillar = 1, constellation = 1, petals = 24, galaxy = 120, aurora = 2 }, flavor = "첫 번째 빛. 이것이 있기 전에는 아무것도 없었다." },
}

-- index maps & helpers
RelicData.BY_ID = {}
RelicData.BY_TIER = {}
for _, t in ipairs(RelicData.TIERS) do RelicData.BY_TIER[t.i] = t end
for _, r in ipairs(RelicData.RELICS) do
	assert(RelicData.BY_ID[r.id] == nil, "duplicate relic id: " .. r.id)
	RelicData.BY_ID[r.id] = r
end

function RelicData.get(id)
	return RelicData.BY_ID[id]
end

function RelicData.tier(tierIndex)
	return RelicData.BY_TIER[tierIndex]
end

function RelicData.dustValue(tierIndex)
	return RelicData.DUST[tierIndex]
end

function RelicData.craftCost(tierIndex)
	return RelicData.CRAFT[tierIndex]
end

-- Default "1 in N" for a relic at base odds (no luck / no tide)
function RelicData.oneInBase(relic)
	return RelicData.TOTAL_WEIGHT / relic.w
end

-- Convert '#RRGGBB' to a normalized { r, g, b } table (0..1) for Color3 / aura specs
function RelicData.hexToRgb(hex)
	hex = hex:gsub("#", "")
	return {
		r = tonumber(hex:sub(1, 2), 16) / 255,
		g = tonumber(hex:sub(3, 4), 16) / 255,
		b = tonumber(hex:sub(5, 6), 16) / 255,
	}
end

return RelicData
