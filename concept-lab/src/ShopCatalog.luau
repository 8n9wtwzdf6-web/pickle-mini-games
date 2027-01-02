--!strict
-- STAR ALTAR · ShopCatalog — Roblox monetization catalog + 2026 Paid Random Items policy classification
--
-- Policy basis (Roblox, clarified 2026-05-26 "Clarifying Requirements for Paid Random Items"):
--   * Paid Random Item = anything bought (directly or via a paid currency) that yields a random outcome,
--     INCLUDING Probability-Adjustment Items such as luck boosts, pity systems and rate-up items.
--   * Requirements: numeric odds for every outcome before purchase (sum = 100%), every outcome must give
--     some benefit (no pure loss), PolicyService.ArePaidRandomItemsRestricted gating for ineligible users,
--     and IsPaidItemTradingAllowed gating if paid items can be traded.
-- Design choice for STAR ALTAR: the roll (각성) itself is FREE — paid for with earned 별가루/time only.
--   No Robux item yields a random relic. Luck pass and tide charge are Probability-Adjustment Items,
--   so they are flagged here and their numeric effect is echoed live in the odds panel.

local ShopCatalog = {}

ShopCatalog.PASSES = {
	{ id = "auto",      name = "자동 각성",     robux = 199, kind = "gamepass", paidRandomItem = false, requiresOddsDisclosure = false, requiresPolicyGate = false,
	  desc = "쿨다운마다 자동으로 각성합니다. (편의 · 확정)" },
	{ id = "lucky",     name = "행운 각인 패스", robux = 249, kind = "gamepass", paidRandomItem = true,  requiresOddsDisclosure = true,  requiresPolicyGate = true,
	  desc = "영구 행운 ×1.25. 확률 조정 아이템 — 확률표에 실시간 반영됩니다." },
	{ id = "fastforge", name = "연성 가속",     robux = 299, kind = "gamepass", paidRandomItem = false, requiresOddsDisclosure = false, requiresPolicyGate = false,
	  desc = "각성 쿨다운 절반. (편의 · 확정)" },
	{ id = "slot",      name = "진열 슬롯 +1",  robux = 149, kind = "gamepass", paidRandomItem = false, requiresOddsDisclosure = false, requiresPolicyGate = false,
	  desc = "제단 진열 슬롯 1칸 추가. (확정)" },
	{ id = "vip",       name = "VIP 제단",      robux = 399, kind = "gamepass", paidRandomItem = false, requiresOddsDisclosure = false, requiresPolicyGate = false,
	  desc = "별가루 수거 +25% · VIP 배지 · 제단 금빛 광채. (확정)" },
}

ShopCatalog.PRODUCTS = {
	{ id = "dustS", name = "별가루 꾸러미 S", robux = 25,  kind = "developer_product", dust = 2000,  paidRandomItem = false, requiresOddsDisclosure = false, requiresPolicyGate = false,
	  desc = "별가루 2,000개 즉시 지급 (확정)" },
	{ id = "dustM", name = "별가루 꾸러미 M", robux = 99,  kind = "developer_product", dust = 10000, paidRandomItem = false, requiresOddsDisclosure = false, requiresPolicyGate = false,
	  desc = "별가루 10,000개 즉시 지급 (확정)" },
	{ id = "dustL", name = "별가루 꾸러미 L", robux = 399, kind = "developer_product", dust = 50000, paidRandomItem = false, requiresOddsDisclosure = false, requiresPolicyGate = false,
	  desc = "별가루 50,000개 즉시 지급 (확정)" },
	{ id = "tide",  name = "각성 촉진제",      robux = 39,  kind = "developer_product", tideSec = 180, paidRandomItem = true, requiresOddsDisclosure = true, requiresPolicyGate = true,
	  desc = "3분간 천상의 시간(희귀 이상 ×1.5). 확률 조정 아이템 — 확률표에 반영." },
}

ShopCatalog.PLANNED = {
	{ id = "season",  name = "시즌 패스",        robux = 499, kind = "season_pass", paidRandomItem = false,
	  desc = "30단계 보상 트랙(무료 트랙 포함) · 시즌 한정 외형. 확정 보상." },
	{ id = "voucher", name = "유물 제작권",      robux = 99,  kind = "developer_product", paidRandomItem = false,
	  desc = "원하는 전설 이하 유물 1종 확정 제작. 확정 상품." },
	{ id = "server",  name = "프라이빗 서버",    robux = 50,  kind = "private_server", paidRandomItem = false,
	  desc = "친구와 각자 제단에서 각성. Roblox 프라이빗 서버 기능(월 단위)." },
}

ShopCatalog.BY_ID = {}
for _, list in ipairs({ ShopCatalog.PASSES, ShopCatalog.PRODUCTS, ShopCatalog.PLANNED }) do
	for _, item in ipairs(list) do
		ShopCatalog.BY_ID[item.id] = item
	end
end

-- Pass flags → multipliers used by Economy / Rng / Progress.
function ShopCatalog.passEffects(passes: { [string]: boolean }?): { [string]: any }
	local p = passes or {}
	return {
		auto = p.auto == true,
		luckyPass = p.lucky == true,
		fastForge = p.fastforge == true,
		extraSlot = p.slot == true,
		vip = p.vip == true,
		luckMult = if p.lucky == true then 1.25 else 1,
		yieldMult = if p.vip == true then 1.25 else 1,
		extraSlots = if p.slot == true then 1 else 0,
	}
end

-- Deterministic or probability-adjustment? (Used to drive the odds-disclosure badge in the UI.)
function ShopCatalog.classification(id: string): string?
	local item = ShopCatalog.BY_ID[id]
	if not item then return nil end
	return if item.paidRandomItem then "probability_adjustment" else "deterministic"
end

-- Requirements that must be satisfied for any paid random / probability-adjustment item on Roblox.
function ShopCatalog.policyChecklist(): { string }
	return {
		"Odds: show numerical probability (%) for every possible outcome BEFORE purchase; percentages must sum to 100%.",
		"Odds must update dynamically when luck boosts / tide windows / passes change the effective rates.",
		"Every possible outcome must provide some benefit — no outcome may leave the payer with nothing.",
		"Paid random items include Probability-Adjustment Items: luck boosts, pity systems, rate-up items, tide charges.",
		"Gate paid random purchases with PolicyService:GetPolicyInfoForPlayerAsync().ArePaidRandomItemsRestricted and offer a compliant alternative when restricted.",
		"If paid random outcomes can be traded, gate trading separately with IsPaidItemTradingAllowed.",
		"Disclose pity thresholds (this game has none for paid items; 확정 제작 is a deterministic alternative).",
	}
end

-- Static invariants checked by tests and by the server at boot.
function ShopCatalog.validate(): (boolean, { string })
	local errors = {}
	local seen = {}
	local function check(list, prefix)
		for _, item in ipairs(list) do
			if seen[item.id] then
				table.insert(errors, prefix .. ": duplicate id " .. item.id)
			end
			seen[item.id] = true
			if type(item.robux) ~= "number" or item.robux <= 0 or item.robux > 100000 then
				table.insert(errors, prefix .. ": invalid robux price for " .. item.id)
			end
			if item.paidRandomItem and not item.requiresOddsDisclosure then
				table.insert(errors, prefix .. ": paid random item without odds disclosure: " .. item.id)
			end
			if item.paidRandomItem and not item.requiresPolicyGate then
				table.insert(errors, prefix .. ": paid random item without PolicyService gate: " .. item.id)
			end
			if item.kind == "developer_product" and item.dust == nil and item.tideSec == nil then
				-- planned voucher has neither dust nor tideSec; only listed products must be concrete
				if prefix == "products" then
					table.insert(errors, prefix .. ": product has no deliverable: " .. item.id)
				end
			end
		end
	end
	check(ShopCatalog.PASSES, "passes")
	check(ShopCatalog.PRODUCTS, "products")
	check(ShopCatalog.PLANNED, "planned")
	return #errors == 0, errors
end

return ShopCatalog
