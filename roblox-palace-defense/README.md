# 🏯 궁궐 신분상승 디펜스 — Roblox V12

V11 엔드게임 위에 **V12 리얼 PBR 조명 전환**을 얹었다.
`PalaceShared.V12_VERSION = "12.0"` · 스크립트 15개 · 확정 시안 `palace-v12-battle-concept`.

## V12에 추가된 것 (PBR · 황혼 궁궐)
| 영역 | 내용 | 파일 |
|---|---|---|
| 조명 기술 | `Lighting.Technology = Future` (rbxlx Lighting 노드에 `token Technology=4`, 런타임은 `pcall`) | `PalaceDefense-V2.rbxlx` · `07_PbrLighting` |
| 황혼 Atmosphere | Density 0.42 · Haze 0.9 · Decay 남색 · Glare 0.35 (지평선은 따뜻하게) | `PalaceShared.PBR.ATMOSPHERE` |
| 후처리 | Bloom 0.55/30/0.92 · ColorCorrection(−0.012/0.10/0.12) · SunRays · DepthOfField | `PBR.BLOOM/COLOR/SUNRAYS/DOF` |
| 횃불 PointLight | 태그 `PalaceTorch` 또는 이름(Torch/Lantern/화로/횃불/초롱) 자동 부착 · 두 주기 사인 흔들림 · 그림자 없음 | `07_PbrLighting` |
| 프리셋 | `dusk`(기본) · `day` · `night` — 좌측 조명 버튼 3개가 그대로 호출 | `PBR.LIGHTING` |
| SurfaceAppearance | 파트 이름 → Albedo/Normal/Roughness/Metallic 텍스처 ID 매핑(`PBR.SURFACE`)만 채우면 적용 | `07_PbrLighting` |
| 블렌더 스펙 | 캐릭터 10k~15k / 건물 20k tris · 2048² 4맵 · glTF 2.0(+Y Up) · 로블록스 3.13 studs | `art/v12-pbr-blender/SPEC_V12_PBR.md` |

## V12 검증
```
python3 tools/luau_check.py           # 17 files, 0 problems
python3 tools/stub_test.py            # 436/436 passed (PBR 11항목 포함)
python3 tools/build_rbxlx.py --verify # 17 scripts, 0 problems
```

# 🏯 궁궐 신분상승 디펜스 — Roblox V11

V10(5직업·Lv.200·테마 사냥터·50성 강화·4색 보석·사방신·출석·옥패·경험치 버프·AI 자동사냥) 위에
**V11 엔드게임 확장**을 얹었다. `PalaceShared.V11_VERSION = "11.0"` · 스크립트 14개.

## V11에 추가된 것
| 영역 | 내용 | 파일 |
|---|---|---|
| 경험치 던전 | 하루 3회 · 3웨이브 · 60초 · 보너스 XP 4,200 + 옥패/보석/Lv.10 장비 | `13_V11Endgame` |
| 3분 무한 웨이브 | 180초 · 처치 수 = 점수 · 점수 비례 XP/금전/옥패 · 최고 점수 저장 | `13_V11Endgame` |
| 필드 월드 보스 | 180초 리젠 · 알림 · 처치 시 옥패 80 + 금전 9만 + 보석 4 + Lv.10 장비 | `13_V11Endgame` |
| 문파(길드) | 창설/가입 · 공헌도→문파 레벨 12단계 · 문파 코인 · 문파 상점 7종 | `13_V11Endgame` (DataStore `UpdateAsync`) |
| 문파 PvP | 20:00~20:30 문파전 · 5라운드 · 승리 코인 320/옥패 60 · 랭킹 | `13_V11Endgame` |
| 개인 상점 | 내 노점 등록/판매(수수료 3%) · 공유 장터에서 이웃 물건 구매 | `13_V11Endgame` (`UpdateAsync` 장터) |
| Lv.10 단위 장비 | Lv.10~200 20단계 × 무기·갑주·옥구슬 3종 = 60종 · 필드 드랍/던전/문파 상점 | `V11.TIER_GEAR` |
| 차수 강화 | 1차 파랑 `#3b82f6` → 2차 빨강 `#ef4444` → 3차 보라 `#a855f7` · 공격 +10/22/38% · 치명 +3/7/12 | `V11.CHASU` · `V11.mods` |
| 저장 | `pd.v11` 전체를 `Core.v11SaveInto` / `v11ApplyFrom` 이 DataStore 저장본에 담는다 | `PalaceCore` |

## 검증
```
python3 tools/luau_check.py           # 14 files, 0 problems
python3 tools/stub_test.py            # 398/398 passed (V11 36항목 포함)
python3 tools/build_rbxlx.py --verify # 14 scripts, 0 problems
```

# 🏯 궁궐 신분상승 디펜스 — Roblox V10

V9(광장 로비·월드 보스·황금 동상·환생·100층 탑·주간 한정·거래소·기간제 이용권·위인 전직) 위에
**V10 거상 RPG 확장**을 얹었다. `PalaceShared.V10_VERSION = "10.0"` · 스크립트 13개.

## V10에 추가된 것
| 영역 | 내용 | 파일 |
|---|---|---|
| 5직업 | 무사·신궁·도사·암살자·창기병 — 기본 능력치(ATK/HP/SPD/CRIT/RNG)·무기·스킬 트리 분리, 언제든 전환 | `12_V10Progression` · `04_PalaceClientHUD` |
| Lv.1~200 | 처치 경험치 = 적 EXP × 5 × 사냥터 배율 × (1+버프). 2포인트/레벨 · **Lv.50 신규 패스** 5단계 보상 | `PalaceShared.V10` · `12_V10Progression` |
| 테마 사냥터 5종 | 초보 연병장(1~30)·남산 도깨비 숲(31~70)·한강 왜구 선착장(71~110)·백두산 설원 요새(111~150)·암흑 마계 궁궐(151~200). 경험치·금전·보석 배율 + 조명/틴트 + `waveQueue(n, rng, zoneId)` 몬스터 풀 | `PalaceShared.waveQueue` · `02_EconomyAndDefense` |
| 1~50성 강화 | 별당 공격력 +2.5% · 50성에서 치명타 +10%. **실패해도 별 유지**, 옥패 20 보호 강화는 성공률 +25% | `12_V10Progression` |
| 4색 보석 | 루비(공격)·사파이어(치명·마나)·에메랄드(속도·사거리)·다이아(체력·방어), 장비당 홈 **2칸**, **3개 합성 → 상위 등급** | `12_V10Progression` |
| 사방신 펫 4종 | 청룡(Lv.1)·백호(Lv.30)·주작(Lv.60)·현무(Lv.100) — 동행 + 오라(레벨당 8% 성장) + 망토 10단계 | `12_V10Progression` |
| 30일 출석부 | 7·14·21·28·30일 마일스톤 · 하루 1회 | `Shared.V10.ATTENDANCE` |
| 옥패 5종 패키지 | 10/100/200/500/1000 (+보너스) — **Developer Product** `productId` 자리표시자 0, Studio 테스트에서는 즉시 지급 | `12_V10Progression` |
| 경험치 버프 중첩 | 카드(+20%) + 열혈권(+30%) = **+50% 상한**, 만료 시각 저장 | `Shared.V10.buffPct` |
| AI 자동사냥 · 무한패스 | 자동사냥권(영구)은 서버가 빈 웨이브를 이어서 시작, 무한패스권은 **오프라인 최대 12시간** 사냥 보상 (접속 시 알림 → 받기) | `12_V10Progression` |
| 자동 일일 퀘스트 | 처치 30 · 강화 1 · 웨이브 3 완료 → 금전·옥패, 날짜 바뀌면 초기화 | `12_V10Progression` |
| 타격감 | 히트스톱은 기존 카메라 셰이크에 얹고, **BloomEffect + ColorCorrectionEffect** 로 스킬·치명타 순간 플래시 | `04_PalaceClientHUD` |
| 저장 | `pd.v10` 전체를 `Core.v10SaveInto` / `v10ApplyFrom` 이 DataStore 저장본에 담는다 | `PalaceCore` · `05_Persistence` |

## 조작
- 하단 좌측 **🏯 V10 성장** 버튼 → 7탭(직업·사냥터·강화·보석·사방신·버프/AI·출석/패스) 모달.

## 검증
```
python3 tools/luau_check.py          # 13 files, 0 problems
python3 tools/stub_test.py           # 362/362 passed (V10 42항목 포함)
python3 tools/build_rbxlx.py --verify # 13 scripts, 0 problems
```

# (이전) 궁궐 신분상승 디펜스 — Roblox V9

V8(위인 8인·인연 시너지·황금 5번째 칸·전용 장비·각성) 위에 **V9 규모 확장·리텐션**을 얹었다.
`PalaceShared.VERSION = "9.0"`.

## V9에 추가된 것
| 영역 | 내용 | 파일 |
|---|---|---|
| 광장 로비 ↔ 전투 스테이지 | 인플레이스 전환 + `Shared.PLAZA.SUBPLACE_ID` 텔레포트 훅(발행 후 사용) | `11_WorldBossRaid` |
| 월드 보스 레이드 | 매시 정각 · 서버 공용 보스 HP · 피해 순위 · 1~3위 신화 보물상자 · DataStore 기록 | `11_WorldBossRaid` |
| 광장 1위 황금 동상 | OrderedDataStore/스냅샷 → 3D 동상 + 머리 위 명판(이름·전투력·덱) | `11_WorldBossRaid` |
| 환생 | 30웨이브부터 · 영구 ATK/금전 +25% · 토큰 · 황금 5번째 칸 | `PalaceCore` / `PalaceShared` |
| 시련의 탑 100층 | 요구 전투력 · 층 돌파 보상 · 최고 층 영구 저장 | `PalaceCore` |
| 주간 한정 신화 | 충무공 각성 이순신 / 광개토대왕 · 천장 40 · 조각 | `PalaceCore` |
| 거래소 · 친구 초대 | 중복 장비·조각 ↔ 옥패 · INVITE 코드 · +15%/명 | `PalaceCore` |
| 기간제 이용권 | 영구 게임패스 → **1일/7일 이용권** (Developer Product, `expiresAt` DataStore) | `08_Monetization` |
| 위인 레벨·전직 | Lv.10/25/45/70/100 → 1~5차 전직 · ATK/HP 배수 · 배지 | `PalaceCore` / `04_PalaceClientHUD` |
| 확정 HUD | 상단 슬림 필 · 서랍(☰) · 좌하단 미니맵 · 중앙 HP/MP · 우하단 원형 스킬 | `04_PalaceClientHUD` |

## 검증
```
python3 tools/luau_check.py          # 12 files, 0 problems
python3 tools/stub_test.py           # 320/320 passed (V9 40+ 항목 포함)
python3 tools/build_rbxlx.py --verify # 12 scripts, 0 problems
```

# 🏯 궁궐 신분상승 디펜스 V8 — Roblox Studio 판 (모던 HUD · 위인 8인 · 인연 시너지 · 황금 5번째 칸 · 전용 장비)

`PalaceShared.VERSION = "8.0"` · 테스트 `tools/stub_test.py` 263 checks

V8에서 새로 생긴 것 (사파리판 `palace-world/index.html` 과 같은 수치)
- **위인 8인**: 기존 5인(이순신·강감찬·을지문덕·허준·계백)에 **세종대왕(훈민정음 어명)** · **김유신(화랑 통일검)** · **신립(탄금대 기병돌격)** 을 더했습니다. 신화 2 · 전설 3 · 영웅 3.
  - 훈민정음: 전장 2초 기절 + 아군 공속·경험치 +40% / 화랑 통일검: 5연타 + 아군 치명타 +20% / 기병돌격: 직선 돌격 + 출혈(쿨 9초)
  - 위인 카드가 새로 들어오면 **소환 컷신**(빛기둥·실루엣·명언)이 재생됩니다.
- **황금 5번째 덱 칸**: 기본 4칸 + 코드 `HERO5`, **황금 패스** 게임패스, **50웨이브 달성**으로 해금. `pd.slot5` 가 `DataStore` 에 저장되고 덱·전투력·결투장이 5칸을 씁니다.
- **인연 시너지 4종**: 🌊 구국의 명장(이순신+을지문덕, ATK+25%) · ⚡ 천재 병법가(강감찬+김유신, 쿨-20%·치명피해+30%) · 👑 태평성대(세종+허준, 금전·옥패+20%·어좌 자동회복) · 🔥 결사 항전(계백+신립, 보스 피해+35%). 필드와 결투장 모두 적용.
- **전용 장비 매칭 5종**: 이순신×용염검/거북선 깃발 · 세종×광무관/용포 도포 · 을지문덕·강감찬×뇌전창/청룡 오라 · 김유신·계백×조선 명검/백호 오라 · 허준×옥 부적/비단 도포. 장비·덱 UI 에 ✨ 전용 매칭 배지.
- **병사 각성**: 병사 카드 3장 + 옥패 300 → 무작위 위인 각성(덱 탭).
- **모던 HUD·배너**: 상단바를 납작한 유리 필 바로 압축하고, 좌측 워프·조명·언어를 작은 아이콘 독으로 묶었습니다. 웨이브·보스·승급·잭팟 배너는 **사선 메탈 리본 + 측면 날개 + 크레스트 엠블럼**의 크레스트 배너로 바뀌었습니다.
- 장비 18종(조선 명검·거북선 깃발·용포 도포 추가) · 코드 `HERO5` · 로비 덱 탭에 시너지/각성/황금 칸 UI.

V7에서 새로 생긴 것 (사파리판 `palace-world/index.html` 과 같은 수치)
- **1대1 PvP 결투장**: 로비 **결투장** 탭. **전투력** = 장착 덱 4칸(황금 변이 포함) + 장비 4칸 능력치 + 신분(`Shared.arenaPower`).
- **점수 · 승/패 · 등급 5단계**: 훈련병(0) → 수문장(250) → 금위군(700) → 대장군(1,500) → 어사대장(3,000). `pd.arena` 에 남고 `05_Persistence` 가 DataStore 에 저장합니다.
- **상대 3명**: 같은 서버 접속자 → `PalaceArenaSnap`/`PalaceArenaPoints`(OrderedDataStore 순위표)에 저장된 다른 플레이어 스냅샷 → 조선 라이벌 프리셋(김돌쇠·박만복·이천용·최영·하륜·무명 별감) 순으로 채우고, 내 전투력과 가까운 3명을 보여 줍니다.
- **서버 판정 대결**: `Shared.arenaDuel` 이 양쪽 4영웅 편성으로 60수 안에 승부를 계산하고, 위인 전용 스킬(학익진 포격·귀주 천뢰·살수 수공·동의보감 비술·황산벌 결사)·치명타·HP를 이벤트로 보냅니다. 클라이언트는 HP 바·전투 기록·스킬 배너로 연출합니다.
- **보상**: 승리 점수 +25~35 · 옥패 +30~80 · 금전 +300~800 / 패배 점수 -10(0 아래 없음) · 금전 +60~120. 등급이 오르면 금빛 배너.
- `.rbxlx` 에 **10_PvPArena** 스크립트가 포함됩니다.

V6에서 새로 생긴 것 (사파리판 `palace-world/index.html` 과 같은 수치)
- **2026 트렌디 HUD**: 갈색 평면 패널을 없애고 **네이비 유리**(rgba(10,16,38)) + `UIGradient` · `UIStroke` · `UICorner` 로 네온 시안·금색·크림슨 테두리. 배너는 번개 줄기·스파클 장식의 네온 배너로 웨이브·보스·승급·잭팟을 한 틀에서 색만 바꿔 보여 줍니다.
- **8탭 로비**: 로비 · 덱 · **장비** · **결투장** · 임무 · 코드 · 상점 · 소환 (`Lobby · Deck · Gear · Arena · Quests · Codes · Shop · Summon`).
- **4칸 장비 시스템**: `weapon` · `hat` · `cape` · `aura` 4칸, **조선 판타지 장비 15종**(철검·옥궁·뇌전창·용염검 / 죽립·투구·익선관·광무관 / 진홍 망토·비단 도포·네온 용 망토 / 옥 부적·백호·청룡·뇌신 오라), 5등급(일반·희귀·영웅·전설·신화).
  - 첫 입궁 시 **철검 + 죽립** 지급. `DataStore`(`05_Persistence`)에 보유·장착이 저장됩니다.
  - 획득: 옥패 소환(55%) · 상점 **장비 상자** · 보스 처치 · 5웨이브마다 · 코드 `GEAR2026`.
  - 장비 탭: 4칸 요약 · 능력치 보너스(ATK/RNG/SPD/CRIT) · **최적 장착** · **전체 해제** · 칸별 보유 목록.
  - **실제 능력치**: `Core.gearMul` 로 공격력·사거리·공속(쿨다운)·치명타 확률이 전투 계산에 들어갑니다.
  - **실제 3D 장착**: 캐릭터 오른손에 무기, 머리에 모자, 등에 망토, 발밑에 회전 오라 파트가 붙습니다(`04_PalaceClientHUD`).
- **거상식 위인 소환 · 전용 스킬 5인**: **이순신(학익진 포격)** · **강감찬(귀주 천뢰)** · **을지문덕(살수 수공)** · **허준(동의보감 비술)** · **계백(황산벌 결사)**
  - 덱에 넣으면 전장에서 **cd 마다 자동 발동**(포격 화상 지대 · 파도 광역+둔화 · 다중 연쇄 번개 · 어좌 회복+아군 공속 · 단일 치명타).
  - 우측 **[🏛️ 위인 스킬]** 버튼으로 배치된 위인 전원 스킬을 한 번에 발동(쿨 25초, 02/09 공용).
  - 덱·소환 탭 카드에 스킬 이름·설명·쿨다운이 표시됩니다.

V5에서 새로 생긴 것 (사파리판 `palace-world/index.html` 과 같은 수치)
- **영구 유닛 도감 · 덱 4칸**: 옥패 소환에서 같은 등급의 **영웅 카드**가 함께 나오고 `DataStore` 에 영구 보관됩니다. 얻은 카드는 빈 덱 칸에 자동 장착되고, **웨이브가 시작될 때마다 장착한 4기**가 실제 유닛으로 소환됩니다(황금 변이는 공·체 1.6배). 우측 **[궁궐 로비] → 덱** 탭에서 장착/해제/즉시 소환.
- **전투 2배속 · 자동 웨이브**: 우측 `2배속` 버튼. `GameSpeed2x` 게임패스(id=0 → Studio 테스트 모드 무료)로 켜며, 적 이동·공격·투사체·웨이브 타이머가 함께 빨라집니다. `자동` 버튼은 웨이브 클리어 후 22초 대기를 0.4초로 줄입니다.
- **프로모션 코드**: `WELCOME`(옥패 100·500냥) · `PALACE2026`(200·1,000냥) · `KING`(300·2,000냥). `usedCodes` 로 중복 수령을 막습니다. 로비 → 코드 탭에서 입력.
- **일일 임무 3종**: 좀비 20기 처치(옥패 60) · 웨이브 3 도달(80) · 유닛 합성 1회(50). 날짜가 바뀌면 자동 초기화되고 1회만 수령됩니다.
- **로비 · 스테이지/난이도**: 보통(×1.0) · 어려움(체력 ×1.6) · 악몽(×2.4) · 무한(×3.2). 적 체력·공격과 웨이브 보상이 함께 배수되고, 스테이지별 최고 웨이브가 저장됩니다.
- **절차적 3D 리그**: 유닛·적 모델에 견갑·흉갑·등깃발·투구 깃을 더하고, 다리·팔 파트를 관절 기준으로 돌려 **걷기 스윙**과 **공격 휘두르기**를 재생합니다(0.1초 간격).
- `.rbxlx` 에 **09_Progression** 스크립트가 포함됩니다.
- **KO/EN**: 새 화면도 모두 `Shared.I18N` 키로 두 언어를 씁니다(키 누락 0 검사).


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
