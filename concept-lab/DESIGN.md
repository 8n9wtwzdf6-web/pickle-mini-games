# STAR ALTAR · 별빛 제단 — Game Design & Balance (overnight 2027-01-03)

## 1. One-line pitch

하늘 제단에서 **버튼 한 번**으로 유물을 각성시키고, 31종의 3D 성광(星光) 유물을 도감에 모아
**확정 제작**과 **각인(★)**으로 제단을 완성하는 1버튼 RNG 수집형. 뽑기는 무료(별가루·시간), 과금은 편의·확정 재화 중심.

## 2. Why this concept (#1 of 5)

Scored in `downloads/overnight-roblox-report-20270103.md`: **42 / 50** (next best 32).
- 코드·조명·파티클만으로 화면이 상업 수준 → 리깅 캐릭터 0 (EVO와 달리 1주 검증 가능).
- 10초 안에 "뽑기 → 각성 공개" 쾌감이 성립하고, RNG 장르의 과금 깊이는 이미 증명됨.
- 실패 시 매몰 비용이 EVO의 1/10.

### Differentiation (anti-clone checklist)
1. 유물이 캐릭터가 아니라 **제단 위 3D 성광 구조물** (궤도 고리·빛기둥·별자리·날개·펄·번개·은하 나선·블랙홀·오로라·시공 톱니).
2. **이중 종착점**: RNG + 별가루 **확정 제작**(확률 없음) → 도박 피로 이탈 방지.
3. **중복 = 각인(★)**: 중복 3개마다 ★1 (최대 ★5). 광채 확대 + 수거율 +50%/★.
4. **천상의 시간**: 168초 주기 중 마지막 28초, 하늘·조명이 오로라 밤으로 바뀌고 희귀 이상 확률 ×1.5.
5. **확률 전면 공개 패널**: 현재 배수 기준 31종 %·1/N 실시간 표시(합 100%).

## 3. Core loop (60 seconds)

각성(쿨다운 1.5초) → 1초 연출 + 유물 공개 → 신규는 자동 진열 / 중복은 **별가루 25% + 각인 카운트**(자동 분해 기준 이하면 100% 별가루)
→ 별가루로 강화(행운·연성 속도·진열 슬롯·수거율·일괄 각성·자동 분해) → 진열 유물이 오프라인 포함 초당 별가루 수거(최대 8시간)
→ 도감 31/31 · 확정 제작 · ★5.

## 4. Relic table (31 relics, weights Σ = 1,000,000)

| Tier | Name | Count | Weight each | P each (base) | 1/N | Dust | Craft (별가루) |
|---|---|---|---|---|---|---|---|
| 1 | 일반 | 6 | 97,416 (last 97,419) | 9.7416% | 1 in 10.3 | 12 | 80 |
| 2 | 고급 | 5 | 48,000 | 4.8% | 1 in 20.8 | 35 | 240 |
| 3 | 희귀 | 5 | 22,000 | 2.2% | 1 in 45.5 | 110 | 800 |
| 4 | 영웅 | 4 | 10,000 | 1.0% | 1 in 100 | 400 | 3,000 |
| 5 | 전설 | 3 | 5,000 | 0.5% | 1 in 200 | 1,500 | 12,000 |
| 6 | 신화 | 3 | 2,500 | 0.25% | 1 in 400 | 8,000 | 70,000 |
| 7 | 천상 | 2 | 1,200 | 0.12% | 1 in 833 | 45,000 | 400,000 |
| 8 | 초월 | 2 | 300 | 0.03% | 1 in 3,333 | 220,000 | 2,000,000 |
| 9 | 창세 | 1 | 1 | 0.0001% | **1 in 1,000,000** | 1,500,000 | 12,000,000 |

Banner relics: `solar-crown` (1 in 200), `crimson-eclipse` (1 in 400), `aurora-crown` (1 in 833),
`infinite-mobius` · `platinum-constellation` (1 in 3,333), `genesis-star` (1 in 1,000,000).

### Odds scaling (disclosed live)
`effectiveWeight = weight × (tier >= 3 and luckMult × tideMult or 1)`
- `luckMult = (1 + 0.10 × 행운 Lv) × (Lucky Sigil pass ? 1.25 : 1)` → max ×5.0 at Lv30 + pass.
- `tideMult = 1.5` during 천상의 시간 (cycle 140–168 s, 28 s) or 3-min 각성 촉진제.
- Odds table renormalises, so percentages always sum to 100%.

## 5. Economy

- **Duplicate**: kept dup → `floor(dust × 0.25)` + `dups += 1`; every 3 dups → ★+1 (max ★5).
- **Auto-sell** (Lv1 일반 / Lv2 고급 / Lv3 희귀 이하): duplicate at or below threshold → 100% dust, no dup/star progress.
- **Idle**: per displayed relic `dust × 0.04 × starMult(★) × yieldMult` / s, cap 8 h. `starMult = 1 + 0.5×(★−1)`; `yieldMult = (1 + 0.25×Lv) × (VIP ? 1.25 : 1)`.
- **Upgrades** (`cost = floor(base × growth^level)`):

| id | name | base | growth | max | effect |
|---|---|---|---|---|---|
| luck | 행운 각인 | 120 | 1.28 | 30 | Rare+ weights ×(1+0.10 Lv) |
| speed | 연성 속도 | 180 | 1.32 | 16 | cooldown −0.06 s/Lv |
| slots | 진열 슬롯 | 600 | 4.00 | 3 | +1 display slot (base 1 → 4; pass → 5) |
| yield | 수거율 | 400 | 1.45 | 20 | idle +25%/Lv |
| multi | 일괄 각성 | 900 | 2.20 | 5 | unlocks ×10 roll (Lv1) · cooldown −0.15 s/Lv |
| autosell | 자동 분해 | 500 | 9.00 | 3 | threshold 일반 → 고급 → 희귀 |

- **Cooldown**: `max(0.55, 1.5 − 0.06×speed − 0.15×multi)`, halved by Fast Forge pass (floor 0.35).
- **×10 roll**: cooldown `max(cd×1.5, 1.2)` s, best of 10 becomes the featured aura.

## 6. Monetization (ShopCatalog.luau)

| Item | Kind | Robux | Effect | Classification |
|---|---|---|---|---|
| 자동 각성 | pass | 199 | auto roll on cooldown | deterministic (QoL) |
| 행운 각인 패스 | pass | 249 | luck ×1.25 permanently | **probability adjustment** |
| 연성 가속 | pass | 299 | cooldown ×0.5 | deterministic (QoL) |
| 진열 슬롯 +1 | pass | 149 | +1 display slot | deterministic |
| VIP 제단 | pass | 399 | idle +25%, badge, gold aura | deterministic |
| 별가루 꾸러미 S/M/L | product | 25 / 99 / 399 | +2,000 / +10,000 / +50,000 dust | deterministic |
| 각성 촉진제 | product | 39 | 3 min ×1.5 Rare+ window | **probability adjustment** |
| 시즌 패스 (planned) | pass | 499 | 30-step track, guaranteed rewards | deterministic |
| 유물 제작권 (planned) | product | 99 | choose one ≤ Legendary relic | deterministic |
| 프라이빗 서버 (planned) | server | 50/mo | private altar with friends | deterministic |

**Paid Random Items policy (Roblox, clarified 2026-05-26):**
- The roll itself is **free** (earned 별가루/time). No Robux item yields a random relic.
- Probability-Adjustment Items (luck pass, tide charge) are still Paid Random Items → numeric odds are disclosed
  before purchase and update dynamically in the 확률 공개 panel; both are flagged `paidRandomItem = true`.
- On the server, such purchases pass `PolicyService:GetPolicyInfoForPlayerAsync().ArePaidRandomItemsRestricted`
  (fail-closed) before granting; trading of paid outcomes is not offered (`IsPaidItemTradingAllowed` respected).
- Every roll outcome has value (new relic → collection, duplicate → dust/star, auto-sell → dust): no "blank" outcome.
- No paid pity system exists; the deterministic **확정 제작** is the compliant alternative for restricted users.

## 7. Visual direction (Unite-style sky sanctuary)

Cream stone + gold trim + teal glass balustrade + lantern golds + gold gate arch — the palette EVO settled on
(cream / gold / teal) reused without any rigged character.
- **Sky phases**: 여명 (0–106 s) → 황혼 (114–134 s) → 천상의 시간 (142–164 s, aurora night + stars) → wrap.
- **Aura archetypes**: core glow/flare, orbit rings (+ 3 beads each), halo, light pillar, black hole + accretion ring,
  aurora ribbons, wings (7 feathers/side), prism beams, gear ring + 12 teeth, constellation (9 stars + lines),
  galaxy spiral (80–160 particles), crystals (orbiting octahedra), petals / embers / snow, lightning arcs.
- **Camera**: portrait-framed orbit sway at distance 9.6, look-at (0, 1.72, 0), fov 46°, reveal punch + shake.
- **WebGL vs Roblox**: the web slice draws additive billboards + ribbon rings + dynamic mesh crystals;
  `AuraSpec.buildPartList()` maps the same spec to Neon/Torus/ParticleEmitter parts for the Roblox client.

## 8. Brutal failure risks & kill criteria

| Risk | Evidence / mitigation | Kill signal (check after 1 week live) |
|---|---|---|
| RNG saturation (Sol's RNG holds 77% of niche) | 5 differentiators + 확정 제작 | D1 retention < 18%, CTR < 3% |
| Content burn (31 relics seen in ~2 weeks) | weekly aura/relic pack + season pass track | average session < 4 min by day 7 |
| Reveal fatigue at 100th roll | ×10 roll, auto pass, reveal ≤ 2.1 s | roll cadence drops below 1 per 4 s |
| Policy / region restriction | free roll, deterministic products, PolicyService gate, live odds panel | any PolicyService rejection in top region |
| Studio performance (Neon particles on phones) | particle budgets in AuraSpec; low-tier uses ≤ 1 emitter | < 30 fps on iPhone Roblox app |

## 9. Roadmap

- **Week 1 (done tonight):** concept lab, Lune-verified core (100+ checks), playable web slice (31 relics, all screens).
- **Week 2:** Studio F5 pass on the laptop → fix Torus/Particle visuals → publish privately → iPhone smoke test → 5 friends.
- **Week 3:** weekly relic pack (+6 relics, 2 tier-9 candidates), season pass track, leaderboard (rare collection score), rewarded ad? (no — keep clean first).
- **Week 4:** retention spreadsheet (D1/D7, rolls per session, bottleneck), then decide: scale ads/sponsorship vs pivot to candidate #2 (템포 결투).
