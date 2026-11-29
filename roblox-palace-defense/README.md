# 🏯 궁궐 신분상승 디펜스 v2 — Roblox Studio 판

사파리판 「궁궐 신분상승 디펜스 v2」와 같은 게임 루프를 로블록스 스튜디오에서
**파일 하나 열고 Play(F5)** 만으로 실행할 수 있게 만든 패키지입니다.

## 여는 방법
1. `PalaceDefense-V2.rbxlx` 를 더블클릭 (또는 Roblox Studio → File → Open)
2. 위쪽 **Play (F5)** — 서버 스크립트 3개와 HUD 가 자동으로 궁궐을 짓고 게임을 시작합니다.
3. 처음 시작: **노비** (금전 150냥 · 목재 16 · 석재 10 · 경험치 0)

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
| 우측 `상점` | 모의 결제 4종 (DevProduct ID 자리 `0`) |
| PC 단축키 | E 건설 · Q 스킬 · F 채집 · R 웨이브 시작 |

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
StarterPlayerScripts/04_PalaceClientHUD.client.lua    모바일/PC 공용 HUD
PalaceDefense-V2.rbxlx                      위 6개 스크립트가 모두 들어 있는 플레이스 파일
```

RemoteEvent 이름은 `PalaceAction`(클라→서버) · `PalaceSync`(서버→클라) · `PalaceNotice` 이며
`PalaceShared.REMOTES` 한 곳에서만 정의합니다.
