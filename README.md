# 🎮 미니게임 아케이드 (pickle-mini-games)

아이폰 사파리에서 바로 즐기는 미니게임 5종을 GitHub Pages로 서비스하는 저장소입니다.
로켓 타이쿤·스타 디펜스는 **단일 HTML 파일**(외부 라이브러리·CDN 없음)이고,
네온 볼트는 3D(WebGL) 게임이라 **three.min.js 한 개를 같은 폴더에 함께 올려** CDN 없이도 100% 뜨게 했습니다.

## 링크

| 게임 | 주소 |
|---|---|
| 메인 메뉴 | https://8n9wtwzdf6-web.github.io/pickle-mini-games/ |
| 🚀 로켓 타이쿤 | https://8n9wtwzdf6-web.github.io/pickle-mini-games/rocket-tycoon/ |
| 👾 스타 랜덤 디펜스 | https://8n9wtwzdf6-web.github.io/pickle-mini-games/star-defense/ |
| 🛸 네온 볼트 약탈자 3D | https://8n9wtwzdf6-web.github.io/pickle-mini-games/neon-vault/ |
| 🧚 매직 하트핑 요정 캐치 | https://8n9wtwzdf6-web.github.io/pickle-mini-games/fairy-catch/ |
| 🍀 운빨·조합 터렛 디펜스 | https://8n9wtwzdf6-web.github.io/pickle-mini-games/turret-defense/ |

## 폴더 구성

| 경로 | 내용 |
|---|---|
| `index.html` | 메인 메뉴 (네 게임으로 들어가는 카드 4개) |
| `rocket-tycoon/index.html` | 로켓 타이쿤 — 사파리 미니 테스트판 (광석 → 컨베이어 → 수거 → 업그레이드 → 로켓 발사) |
| `star-defense/index.html` | 스타 랜덤 디펜스 — 브루드워 유즈맵 감성 4×4 디펜스, 20웨이브 (매 5웨이브 울트라리스크 보스) |
| `neon-vault/index.html` | 네온 볼트 약탈자 3D — 3레인 전략 오픈 월드, 뽑기·전시 수익·은신 수풀·황금 코어·미니맵 |
| `neon-vault/three.min.js` | Three.js r128 (로컬 번들 — CDN 의존 없음) |
| `neon-vault/preview-neon-vault.png` | 네온 볼트 미리보기 이미지 |
| `roblox-neon-vault/` | Roblox Studio 스타터 키트 (가이드·Luau 스크립트 4개·아이콘/썸네일) |
| `fairy-catch/index.html` | 매직 하트핑 요정 캐치 & 하우스 — 마법 마을 탐험 · 콤팩트 타이밍 포획 · **직접 들어가는 요정의 집(실내 맵)** · **가구 12종** · **요정별 옷·악세사리 16종 코디** · 요정 자유 놀이 AI · 육성 · 도감 12종 (단일 HTML, 외부 의존 0) |
| `fairy-catch/preview-fairy-catch.png` | 매직 하트핑 마을 플레이 미리보기 |
| `fairy-catch/preview-fairy-house.png` | 요정의 집 실내에서 요정들이 노는 화면 미리보기 |
| `fairy-catch/preview-fairy-dressup.png` | 새 가구(피아노·욕조·텐트·책장·화장대·목마·디저트 진열장)와 코디한 요정들이 함께 있는 미리보기 |
| `fairy-catch/preview-fairy-dress.png` | 요정 꾸미기(코디) 화면 — 라이브 프리뷰·슬롯 칩·아이템 목록 |
| `roblox-fairy-catch/` | 매직 하트핑 Roblox 스타터 키트 (가이드·Luau 4개·아이콘/썸네일) |
| `palace-world/assets/portraits/` | **V12 실사 PBR 초상화 13장** — 위인 8인(이순신·세종·을지문덕·강감찬·김유신·허준·계백·신립) + 5직업, 512×512 WebP (총 449KB). 프롬프트 기록은 `PROMPTS.md` |
| `palace-world/assets/banners/battle-bg.jpg` | **V12 전장 배너** — 확정 시안(`palace-v12-battle-concept.png`)을 1200×800 JPEG 로 최적화 (157KB) |
| `palace-world/assets/models/` | V12 GLB 자동 로더 — `manifest.json` 에 `.glb` 를 적으면 `GLTFLoader` 가 읽어 씬에 배치한다 (`README.md` 참고) |
| `palace-world/tests_v12.py` | V12 검증 (초상화 13장 디코드·404 0 · 도감/덱/컷신/직업/로비 연결 · PBR 환경맵·횃불 8 · 네이비·골드 HUD · GLB 훅, 43 checks / `--glb` 47) |
| `palace-world/index.html` | 🏯 궁궐 신분상승 디펜스 **V12** —  V10(5직업·Lv.200·테마 사냥터·50성 강화·4색 보석·사방신·출석·옥패·버프·AI 자동사냥) 위에 **리얼 PBR 그래픽 전환(실사 위인 초상화·황혼 궁궐 조명·IBL 환경맵)·이벤트 던전 3종·문파·개인 상점·Lv.10 장비 20단계·1~3차 차수 강화** — 로직·화면은 `js/v11-*.js` 모듈, KO/EN (Three.js) |
| `palace-world/js/v11-data.js` | V11 데이터 표 (던전 3종·필드 보스·문파 레벨/상점/문파전·Lv.10 장비 20단계·차수 4단계·노점 시세/이웃 노점) |
| `palace-world/js/v11-core.js` | V11 로직 (일일 입장권·던전 보상·보스 리젠·문파 공헌/레벨/상점/문파전·Lv.10 드랍·차수 강화·노점 등록/판매/구매·필드 드랍) |
| `palace-world/js/v11-ui.js` | V11 화면 (5탭 패널: 이벤트 던전·문파·개인 상점·Lv.10 장비·차수 강화) |
| `palace-world/js/v11-fx.js` | V11 차수 연출 (파랑→빨강→보라 검광·잔상·오라 링·스킬 색 파라미터) |
| `palace-world/tests_v11.py` | 궁궐 디펜스 V11 브라우저 검증 (던전 3종·필드 드랍/보스·문파·노점·Lv.10 장비·차수 3단계 색·EN 한글 0·영구 보관, 137 checks) |
| `palace-world/shots_v11.py` | V11 시안 스크린샷 3장 생성기 (downloads/palace-v11-*.png) |
| `palace-world/index.html` | 🏯 궁궐 신분상승 디펜스 **V10** — V9(광장·월드 보스·황금 동상·환생·100층 탑·거래소·위인 전직) 위에 **5직업(무사·신궁·도사·암살자·창기병) · Lv.1~200 · Lv.50 패스 · 테마 사냥터 5종 · 장비 1~50성 강화 · 4색 보석 홈/합성 · 사방신 펫 4종+망토 · 30일 출석부 · 옥패 5종 패키지 · 경험치 버프 중첩(+50%) · AI 자동사냥/오프라인 무한패스 · 자동 일일 퀘스트 · 히트스톱·카메라 흔들림** — 로직·화면은 `js/v10-*.js` 모듈로 분리, KO/EN (Three.js) |
| `palace-world/js/v10-data.js` | V10 데이터 표 (5직업·스킬 트리·사냥터 5종·4색 보석·사방신·30일 출석·옥패 패키지·버프·AI) |
| `palace-world/js/v10-core.js` | V10 성장 로직 (Lv.200 곡선·강화 확률·보석 합성·펫 오라·버프 중첩·오프라인 보상·퀘스트·전투 보정치) |
| `palace-world/js/v10-ui.js` | V10 화면 (9탭 패널·오프라인/직업 선택 모달·HUD 칩) |
| `palace-world/js/v10-fx.js` | V10 타격감 (히트스톱·카메라 흔들림·무기 궤적 파라미터) |
| `palace-world/tests_v10.py` | 궁궐 디펜스 V10 브라우저 검증 (5직업·Lv.200·사냥터·50성·보석·사방신·출석·패키지·버프 중첩·오프라인·퀘스트·EN 한글 0·영구 보관, 183 checks) |
| `palace-world/tests_v9.py` | 궁궐 디펜스 V9 브라우저 검증 (광장/전투 분리·월드 보스 레이드·황금 동상·환생·100층 탑·주간 한정·거래소·친구 초대·기간제 이용권·위인 전직·확정 HUD·웨이브 지도·PVP 피규어, 97/107/13 checks) |
| `palace-world/tests_v8.py` | 궁궐 디펜스 V8 브라우저 검증 (위인 8인·황금 5번째 칸·시너지 4종·전용 장비 매칭·각성·컷신·모던 HUD/배너·KO/EN, 152 checks) |
| `palace-world/tests_v7.py` | 궁궐 디펜스 V7 브라우저 검증 (결투장 탭·전투력 공식·상대 매칭·대결 연출·보상·등급·영구 보관·KO/EN, 92 checks) |
| `palace-world/tests_v6.py` | 궁궐 디펜스 V6 브라우저 검증 (트렌디 UI·장비 4칸·실제 능력치·위인 스킬·KO/EN, 143 checks) |
| `palace-world/tests_v5.py` | 궁궐 디펜스 V5 브라우저 검증 (도감·덱·2배속·코드·임무·스테이지·리그·KO/EN, 69 checks) |
| `palace-world/tests_v4.py` | 궁궐 디펜스 V4 회귀 검증 (옥패·소환·상점, 42 checks) |
| `palace-world/shots_v4.py` | 궁궐 디펜스 화면 캡처 (영어 HUD·상점·소환, 데스크톱) |
| `roblox-palace-defense/ServerScriptService/13_V11Endgame.server.lua` | Roblox V11 — 이벤트 던전·문파(UpdateAsync 동시성)·개인 상점(공유 장터 UpdateAsync)·Lv.10 장비·차수 강화 |
| `roblox-palace-defense/` | 궁궐 디펜스 Roblox 판 **V10**(`PalaceShared.V10_VERSION = "10.0"` — 5직업·Lv.200·사냥터 5종·50성 강화·4색 보석·사방신·30일 출석·옥패 5종 Developer Product·경험치 버프 중첩·AI 자동사냥/오프라인·자동 퀘스트·Bloom/ColorCorrection) + V9(`PalaceShared.VERSION = "9.0"` — 광장 로비↔전투 스테이지·월드 보스 레이드·황금 동상·환생·100층 시련의 탑·주간 한정·거래소·친구 초대·기간제 이용권(1일/7일)·위인 1~5차 전직) — 모던 크레스트 배너·컴팩트 HUD · 위인 8인 스킬·소환 컷신 · **황금 5번째 칸(DataStore)** · 인연 시너지 4종 · 전용 장비 매칭 5종 · 병사 각성 · 장비 4칸(DataStore·3D 장착) · 1대1 결투장 · 도감·덱·코드·임무·스테이지·2배속 ([안내](roblox-palace-defense/README.md)) |
| `turret-defense/index.html` | 🍀 운빨·조합 터렛 디펜스 — **4인 협동 4레인** + 중앙 넥서스 · 랜덤 뽑기 · 합성 진화(신화 ★3) · 보스 공성 · 유물 3지선다 (Three.js 3D) |
| `turret-defense/three.min.js` | Three.js 로컬 번들 (CDN 의존 없음) |
| `turret-defense/preview-turret-defense.png` | 터렛 디펜스 미리보기 (390×844) |
| `roblox-turret-defense/` | 터렛 디펜스 Roblox 4인 협동 키트 (설계서·Luau 4개·가이드) |
| `pc-agent-bridge/` | 🖥️ 윈도우 노트북용 자동 동기화 브릿지 — 15초마다 새 커밋을 PC(`C:\PickleGames`)로 받아오고 Discord로 알림 ([안내](pc-agent-bridge/README.md)) |

## 배포 방식

- 브랜치: `main` (루트)
- GitHub Pages: `main` 브랜치 루트(`/`)에서 정적 파일 그대로 서비스

## 🖥️ 노트북 자동 동기화 (pc-agent-bridge)

윈도우 노트북에서 `pc-agent-bridge\Start_Pickle_Agent.bat` 을 한 번 더블클릭해 두면,
이 저장소의 새 커밋(새 게임·3D 모델·스크립트)을 **15초 안에 자동으로 내려받고** 휴대폰 Discord로 알려 줍니다.
설치·Discord 연결·문제 해결은 **[pc-agent-bridge/README.md](pc-agent-bridge/README.md)** 를 따라 하세요.
