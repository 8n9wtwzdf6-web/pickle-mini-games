# 🏯 궁궐 신분상승 디펜스 V4 — Roblox Studio 판 (수익화 · KO/EN)

사파리판 「궁궐 신분상승 디펜스 V3」와 같은 게임 루프를 로블록스 스튜디오에서
**파일 하나 열고 Play(F5)** 만으로 실행할 수 있게 만든 패키지입니다.

## V4에서 새로 생긴 것 (수익화 · 제2화폐 옥패 · 한/영)
- **옥패(제2화폐)**: 신규 입궁 시 **50개**(소환 1회 체험). `05_Persistence` 가 금전·목재·석재와 함께 저장하고, 소환 천장 카운터(`pity`)도 저장합니다.
- **옥패 소환(가챠)**: 1회 50 · 5회 225. 일반(55%) · 희귀(30%) · 영웅(12%) · 전설(3%) + **황금 변이**(희귀 이상 10%, 보상 2배) + **천장 40회**(전설 확정, 행운의 옥패 보유 시 30회)
  - 보상: 금전·목재·석재·옥패, 아군 소환(의병·창병·궁수·화차·금위군), 채집 2배/공격력 +60% 런 버프, 천벌(전체 700 피해), 금룡 3기 + 공격력 +80%
- **상점 HUD**: 우측 `상점` → **상점 탭**(개발자 상품 3종 + 게임패스 3종) / **옥패 소환 탭**(천장 게이지 · 1회/5회 · 최근 결과 카드)
- **MarketplaceService**: `ProcessReceipt`(DataStore 구매 이력으로 **중복 지급 차단**) · `UserOwnsGamePassAsync`(보유 확인) · `PromptProductPurchase`/`PromptGamePassPurchase`
  - **Studio 테스트 모드**: `id = 0`(미발행)이면 로벅스 없이 즉시 지급. 발행 후에는 `PalaceShared` 의 `id` 만 바꾸면 실결제로 연결됩니다.
- **게임패스 효과**: 질주 옥새(이동 2배) · 왕실 후원(획득 +25%) · 행운의 옥패(천장 30 · 전설 1.5배)
- **한/영 자동 + 1탭 전환**: `LocalizationService.RobloxLocaleId` 가 `ko*` 면 한국어, 아니면 영어. 좌측 하단 **[EN]/[한글]** 버튼 또는 PC `L` 키.
  - HUD·신분·건물·유닛·구역·상점/소환 모달은 사전 키로, 서버가 보낸 알림·배너는 `Shared.tr` 문장 사전으로 번역합니다.

## V3에서 새로 생긴 것 (도파민 · 15초 훅 · 4인 코옵)
- **15초 훅**: 입장 직후 정문 앞(z≈445)에 무료 의병 1~3기 + 약화 좀비 5기 → 10~15초 안에 첫 처치·냥·EXP, 4초 뒤 1웨이브 자동 시작
- **전선 압축 → 4방위 확장**: 1~3웨이브는 정문 한 곳, **4웨이브부터 동문·서문·북문**(뒷산 성곽 너머 내전 → 어좌) 동시 침공
- **역병 균열**: 총공세 때 대광장·연못에 붉은 균열이 열리고 6~10기 돌발 스폰
- **분열 귀신**(처치 시 소형 2기) · **황금 도깨비**(도주, 처치 시 목재·석재 대량) · **필드 구슬**(냥/10초 공속, 12stud 자동 획득)
- **전투 RNG**: 아군 15% 치명타(2.5배, 주황 큰 숫자) · **번개 무당** 30% 확률 3기 연쇄 감전
- **잭팟**: 소환 3% 전설 영웅(스탯 2배 + 금빛 오라) · 3기 합성 15% 1+1 대성공
- **어명**: 웨이브 클리어마다 1개(4웨이브마다 하이리스크) — 피의 칙령(어좌 HP -20% / 공격력 +50%), 도박의 칙령(50% 금전 2배)
- **금빛 배너**: 승급 · 잭팟 · 균열 · 어명 · **왕 등극 서버 전체 공지**
- **4인 코옵**: 접속 순서대로 정문 좌 → 정문 우 → 동문 → 서문 자리를 나눠 맡고, 의병도 그 자리에 소환
- `.rbxlx` 에 **05_Persistence**(저장·출석·협동 보너스)와 **07_UnitMerge**(3기 합성, `ScaleTo` 후 `WorldPivot`/`PivotTo` 로 발밑 y 보정) 포함

## 여는 방법
1. `PalaceDefense-V2.rbxlx` 를 더블클릭 (또는 Roblox Studio → File → Open)
2. 위쪽 **Play (F5)** — 서버 스크립트 3개와 HUD 가 자동으로 궁궐을 짓고 게임을 시작합니다.
3. 처음 시작: **노비** (금전 150냥 · 목재 16 · 석재 10 · 옥패 50 · 경험치 0)

## 플레이
| 조작 | 내용 |
|---|---|
| 상단 `어좌 HP` | 정전 어좌 체력 1000. 0이 되면 웨이브 실패 → 재정비 |
| `▶ 웨이브 시작` | 정문·동문·서문에서 좀비 → 갑옷 좀비 → 요괴 → 창귀 대장(보스) 진격 |
| 좌측 5버튼 | 정문 · 대광장 · 연못 누각 · 정전 어좌 · 뒷산 성곽 으로 즉시 이동 |
| 좌측 낮/노을/밤 | 조명 전환 |
| 우측 `채집` | 가까운 목재/석재 노드 채집 (ProximityPrompt F 키도 가능) |
| 우측 `건설` | 가까운 빈 건설 터에 건물 6종 건설 |
| 우측 `스킬` | 현재 신분 전용 액티브 스킬 |
| 우측 `상점` | 상점(옥패 상품·게임패스) + 옥패 소환 탭 |
| PC 단축키 | E 건설 · Q 스킬 · F 채집 · R 웨이브 · G 소환 · L 언어 |

건설 터에 다가가 **E** 를 누르면 그 터의 건설 창이 열리고, 지은 건물은
업그레이드(Lv.1~3)와 철거(50% 환급)가 가능합니다.

## 신분 5단계
`노비` → `양민`(400냥·120EXP) → `무관`(1800·700) → `대신`(6000·2400) → `왕`(15000·6000)
승급하면 모자·옷 색·신분 표찰이 즉시 바뀝니다.

| 신분 | 스킬 |
|---|---|
| 노비 | 억척 채집 — 12초 획득 2배 |
| 양민 | 시전 대박 — 즉시 금전 (건물 수 비례) |
| 무관 | 일섬 검기 — 주변 34스터드 320 피해 |
| 대신 | 화차 일제사격 — 화살 15발 광역 |
| 왕 | 어명·금위군 — 금위군 3기 + 20초 공격력 +60% |

## 건물 6종
주점 · 상점 · 대장간(+25%/Lv 공격력) · 병영(의병/창병) · 사격장(궁수/포수/화차) · 망루(자동 사격)

## 파일 구성
```
ReplicatedStorage/PalaceShared.lua          설정 한 곳 (신분·건물·유닛·적·진격로·건설 터·노드)
ServerScriptService/PalaceCore.lua          서버 공유 상태 · Remote · HUD 동기화 (ModuleScript)
ServerScriptService/01_PalaceWorld.server.lua    5개 구역 월드 · 건설 터 45 · 노드 24 · 조명
ServerScriptService/02_EconomyAndDefense.server.lua  경제 · 건설 · 유닛 · 웨이브 · 어좌 · 상점
ServerScriptService/03_RankAndSkills.server.lua       신분 승급 · 전용 스킬 · 외형
ServerScriptService/05_Persistence.server.lua          저장(DataStore) · 일일 출석 · 협동 보너스 · 첫 접속 의병
ServerScriptService/07_UnitMerge.server.lua            같은 병종 3기 자동 합성(★3) + 15% 1+1 잭팟
ServerScriptService/08_Monetization.server.lua         옥패 · 상점 · ProcessReceipt · 게임패스 · 옥패 소환
StarterPlayerScripts/04_PalaceClientHUD.client.lua    모바일/PC 공용 HUD + 대형 금빛 배너
PalaceDefense-V2.rbxlx                      위 8개 스크립트가 모두 들어 있는 플레이스 파일
tools/luau_check.py                         런타임 없이 문법·블록·연결(Core.hooks/Shared) 검사
tools/stub_test.py                          LuaJIT 스텁으로 합성·지면 보정·어명 로직 헤드리스 테스트
tools/build_rbxlx.py                        .lua 원본을 .rbxlx 안으로 다시 넣는 빌드 도구 (--verify: 원본과 일치 검사)
```

RemoteEvent 이름은 `PalaceAction`(클라→서버) · `PalaceSync`(서버→클라) · `PalaceNotice` · `PalaceBanner` · `PalaceMonetize`(상점·소환) 이며
`PalaceShared.REMOTES` 한 곳에서만 정의합니다.

## 실제 판매로 전환하기 (Roblox)
1. Creator Hub → 이 플레이스 → **Monetization → Game Passes** 에서 3종 생성
2. **Monetization → Developer Products** 에서 옥패 100 / 옥패 550 / 어좌 복원 생성
3. `ReplicatedStorage/PalaceShared.lua` 의 `Shared.GAMEPASSES.*.id` · `Shared.DEV_PRODUCTS.*.id` 에 발행 ID 입력 (그 한 곳만)
4. `python3 tools/build_rbxlx.py` 로 `.rbxlx` 다시 빌드 → Studio 에서 Play, 실제 구매 흐름 확인 (Studio 는 테스트 모드로 즉시 지급)

## 검증
```bash
python3 tools/luau_check.py          # 9개 스크립트 구조·연결 검사 (0 problems)
python3 tools/stub_test.py           # 옥패·소환·ProcessReceipt 중복 지급·i18n KO/EN 포함 93 tests
python3 tools/build_rbxlx.py --verify # .rbxlx 9개 Source 가 .lua 와 일치하는지
```
