# EVO Alpha 0.5 깃발 공성전 · 아이폰(모바일) 세팅·테스트 안내

## 1. 왜 `.rbxl`을 아이폰에서 바로 열 수 없나요?

- `EVO_Alpha_0.5_FlagSiege.rbxl`은 **Roblox Studio(PC/Mac) 전용 로컬 place 파일**입니다.
- 아이폰 **Roblox 앱은 로컬 파일을 열 수 없습니다.** 앱은 Roblox 서버에 올라간(게시된) experience만 실행합니다.
- 그래서 순서는 **PC Studio에서 열기 → (필요하면) 기기 에뮬레이터로 확인 → Roblox에 비공개(Private) 게시 → 아이폰 Roblox 앱에서 그 experience 실행**입니다.
- 이 빌드는 공개 배포·서버 간 매칭·랭크·저장 기능이 없습니다. **Private(비공개)** 또는 Friends로만 게시하면 나와 초대된 친구만 플레이합니다.

## 2. PC Studio → 비공개 게시 → 아이폰 플레이 5단계

### 1단계 · PC Studio에서 파일 열기
1. PC에서 Roblox Studio를 실행합니다.
2. `File → Open from File…` → `EVO_Alpha_0.5_FlagSiege.rbxl` 선택.
   (저장소에는 `.rbxl`이 커밋되지 않으므로, `evo/flag-siege`에서 `lune run build`로 생성하거나 전달받은 파일을 엽니다.)
3. Output 창에 컴파일 오류가 없는지 확인합니다.

### 2단계 · 기기 에뮬레이터로 아이폰 가로 화면 확인 (터치 UI)
1. Studio 상단 `Test` 탭 → **Device** 드롭다운 → **Phone** 그룹에서 **iPhone 14**(또는 iPhone 15)를 고릅니다.
2. 에뮬레이터 화면을 **가로(landscape)** 로 돌립니다. (아이폰 가로 기준 844×390 전후)
3. `F5` 실행 → **로비 화면**에서 `캐릭터 선택`을 눌러 영웅 카드(루빗·돌가온·빛모아)를 마우스로 클릭(=터치)하거나, 로비의 `플레이`를 눌러 입장합니다. (카드를 누르면 선택과 함께 입장, `닫기`는 선택 화면만 닫고 로비로 복귀)
   - Studio 에뮬레이터는 마우스 클릭을 **터치로 변환**합니다. 화면을 한 번 클릭하면 터치 레이아웃(왼쪽 이동 패드 + 오른쪽 공격/대시/기술/각성 버튼)으로 전환되고, 키보드를 누르면 PC 레이아웃으로 돌아갑니다.
4. 확인할 것:
   - 왼쪽 이동 패드가 화면 왼쪽 아래에 있고, 손가락을 끌면 그 방향으로 이동.
   - 오른쪽 버튼(공격 크게, 대시·기술·각성·기지)이 최소 86×52px 이상이고 서로 겹치지 않으며 노치·홈 인디케이터 안쪽에 들어옴.
   - 왼손으로 이동 패드를 잡은 채 오른손으로 공격 버튼을 눌러도 이동이 끊기거나 방향이 튀지 않음.
   - 쿨다운 중 버튼이 어두워지고 남은 초(예: `대시 3`)가 보이며, 각성 게이지 100%에서 금색 `각성 가능`으로 바뀜.
   - 적 기지 보호막이 열렸을 때만 `기지` 버튼이 나타남.
   - 화면 위 목표 문구·남은 시간·체력 바가 버튼이나 노치에 가리지 않음.

### 3단계 · 멀티플레이(2~6명) 확인
1. Studio `Test` 탭 → **Clients and Servers**(또는 **Server & Clients**) → Players를 **2~6**으로 설정 → **Start**.
   - 서버당 슬롯 6개(3대3), 사람이 없는 자리는 봇이 채웁니다.
2. 각 클라이언트 창에서 서로 다른 영웅을 선택합니다.
3. 한 판 동안 확인:
   - 중앙 깃발 원 안에 양 팀이 함께 있으면 점령 카운트가 멈추고, 한 팀만 남으면 6초 뒤 상대 기지 보호막이 20초 동안 열림.
   - 보호막이 열린 동안 적 기지 근처에서 `F`(터치에서는 `기지` 버튼)로 기지 피해가 들어가고, 보호막이 닫히면 피해가 0.
   - 한 명이 쓰러지면 7초 뒤 부활, 결과 화면에서 `다시 경기`로 새 에포크(새 판)가 시작되며 이전 터치 입력이 남지 않음. `로비로`를 누르면 결과가 닫히고 로비로 돌아오며, 로비에서 `플레이`를 누르면 선택 영웅으로 새 판이 시작됨.

### 4단계 · Roblox에 비공개(Private) 게시
1. Studio 메뉴 `File → Publish to Roblox As…` (또는 `Publish to Roblox`) 클릭.
2. `Create new experience` → 이름 예: **EVO Alpha 0.5 Flag Siege** → `Create`.
3. 게시 후 **경험 설정(Experience Settings / Place Settings)** 에서 공개 범위(Visibility/Playability)를 **Private(비공개)** 또는 **Friends** 로 설정하고 저장합니다.
   - **Public(공개)으로 두지 마세요.** 테스트 빌드입니다.
4. `Publish` 완료 메시지를 확인합니다. (같은 계정의 아이폰 Roblox 앱에 몇 분 안에 반영됩니다.)

### 5단계 · 아이폰 Roblox 앱에서 플레이
1. 아이폰 **Roblox 앱**을 열고 PC Studio와 **같은 계정**으로 로그인합니다.
2. Home 검색 또는 Creator(내 경험) 목록·경험 링크에서 **EVO Alpha 0.5 Flag Siege**를 엽니다.
3. 아이폰을 **가로**로 들고 `Play` → 로비에서 `캐릭터 선택`(영웅 카드) 또는 `플레이` → 경기 시작. 결과 화면의 `다시 경기`·`로비로`로 재경기/로비 복귀.
4. 친구와 함께 하려면 Visible을 Friends로 두고 경험 링크를 공유해 같은 서버에 참가하게 합니다(최대 6명, 나머지는 봇).
5. 코드를 고친 뒤 다시 올릴 때도 같은 절차(PC Studio에서 열기 → `File → Publish to Roblox`)로 갱신합니다.

> 참고: PC 에뮬레이터와 실제 아이폰은 터치 감도·발열·배터리·네트워크 지연이 다릅니다. 게시 후 실제 아이폰에서 최소 1판은 직접 확인하세요.

## 3. 이번 커밋에서 적용한 모바일 최적화 목록

### 화면·터치 (SiegeClient.luau)
- **Safe area**: `ScreenGui.ScreenInsets = CoreUISafeInsets`, `IgnoreGuiInset = false` → 가로 아이폰의 노치·홈 인디케이터와 Roblox 상단 바를 피해 HUD 배치.
- **하이브리드 기기 터치 감지**: 시작 시 `TouchEnabled and not KeyboardEnabled`, 이후 `LastInputTypeChanged`로 터치 입력이면 터치 UI, 키보드 입력이면 PC UI로 자동 전환(마우스는 무시해 Studio 기기 에뮬레이터의 마우스→터치 변환을 방해하지 않음).
- **이동 썸스틱**: 패드 `Active = true`로 첫 터치를 확실히 받음, 손가락(InputObject) ID 추적 유지(오른손 버튼 터치가 스틱을 빼앗거나 초기화하지 않음), 반경의 16% **데드존** + 데드존 이후 부드러운 재스케일, 최대 반경 클램프, 손잡이 시각 이동 0.29 제한.
- **버튼 크기·간격**: 오른쪽 아래 모서리 기준 AnchorPoint(1,1) 클러스터 + `UISizeConstraint` 최소 크기(공격 116×62px, 대시·기술·각성·기지 86×52px, 다시 경기 220×48px). 844×390 / 667×375 / 932×430 모두 최소 터치 타깃 확보·겹침 없음·화면 밖으로 나가지 않음(자동 회귀 검사로 확인).
- **버튼 상태 표시**: 누르는 동안 밝은 눌림 색(`AutoButtonColor` 꺼서 직접 색 제어), 쿨다운/비활성 색 + 남은 초(`대시 3`, `기술 4`), 각성 100%에서 금색 `각성 가능`, `기지` 버튼은 상대 보호막이 열렸을 때만 표시. `show()`가 12Hz로 갱신하므로 쿨다운 초 표시도 실시간에 가깝게 갱신.
- **HUD 겹침 정리**: 하단 본인 상태·체력 바·부활 문구를 살짝 왼쪽으로 옮겨 667×375에서도 오른쪽 버튼 클러스터와 겹치지 않게 함.
- **입력 걸림 방지**: 사망·경기 종료·에포크 변경·`WindowFocusReleased`·기기 전환 시 스틱/공격/눌림 상태를 `resetInputs()` 하나로 일괄 초기화하고 서버로 정지 입력 전송. 새 판에서 이전에 누르던 공격·이동이 남지 않음.
- **카메라**: 가로 화면은 기존 53° FOV 유지, 좁은 화면비(세로 포함, aspect < 1.25)에서는 세로 FOV를 최대 78°까지 넓혀 깃발·영웅이 화면에 남도록 보정. 매 프레임 동일 값 속성 쓰기(CameraType/FOV) 제거.

### 성능 (SiegeClient.luau)
- `RenderStepped`에서 매 프레임 하던 이름표 문자열 연결·팀 색(Color3) 생성·체력 바 UDim2 쓰기를 **값이 바뀔 때만** 갱신(캐시 비교). `1-exp(-dt*19)` 보간 계수는 프레임당 1회 계산.
- 입력 전송 최적화: 스틱/키/공격이 **변할 때 즉시** 전송하고, 변화가 없으면 **0.22초 유지 신호**만 전송(서버 입력 타임아웃 0.39초보다 짧음). 초당 원격 호출이 ~15회 고정에서 유휴 시 ~4.5회로 감소.
- `show()`의 목표/본인/부활/입력 상태 문구도 문자열이 바뀔 때만 대입.

### 서버 (SiegeServer.luau)
- 원격 이벤트 **초당 32회** 상한 유지·강화(초과분은 처리 없이 폐기), 허용되지 않은 `action` 문자열은 윈도우 카운트 전에 조기 차단. `join`은 역할 화이트리스트·길이·0.6초 간격 검증(기존 유지).
- `restart()` 헬퍼로 경기 초기화 시 **sim 누적기까지 0으로 초기화** → 새 판이 이전 판의 캐치업 버스트 없이 시작.
- 이탈(`PlayerRemoving`) 시 해당 좌석을 봇으로 되돌리고, 마지막 참가자가 나가면 상태·에포크 초기화(기존 동작 유지). 재경기는 요청자 역할 우선 배정 + 나머지 역할 복원(기존 유지).

### 루빗 메시 (RubitVisual.luau)
- `EditableMesh` API 부재(구버전 클라이언트)·메모리 예산 초과(nil 반환)·생성 오류·클론 실패를 모두 `pcall`로 잡아 **기본 파트 모델로 자동 폴백**.
- 부분 생성된 EditableMesh/MeshPart는 역순 `pcall(Destroy)`로 정리하고, 원인을 `state.reason`에 저장하며 **`[EVO | MESH]`** 경고 로그를 남김.
- 정상 경로(9/9 그룹 생성 → 클론 설치 → 포즈)는 로컬 회귀 검사로 확인.

### 전투 가독성
- 보호막 해제 **남은 5초 이하**일 때 목표 문구 색 강조 + `!` 표시, 진행 바를 주황색(`FF6A4D`)으로 바꿔 폐막 임박을 알림. (6초 점령 / 20초 보호막 / 5초 재가동 / 7초 부활 / 6분 / 60초 연장 규칙·좌표·충돌은 변경 없음)
- 피해·회복 숫자 최대 크기 30 → 32.

### Solaris 0.7 1순위 시각 효과 이식 (규칙·코트 무변경)
- **4단계 조명 (`src/LightingPhase.luau`)**: 남은 시간 비율 `>50%`=`sky1`(14시), `>20%`=`sky2`(17.55시), `>10%`=`sky3`(18.56시), `≤10%` 또는 연장전=`sky4`(19.4시). `apply()`는 단계가 **바뀔 때만** `Lighting`을 갱신합니다(매 프레임 속성 덮어쓰기 없음). 재경기(새 에포크)에서는 `sky1`부터 다시 시작합니다.
- **후처리**: `Lighting`에 `GlobalShadows=true`, `BloomEffect "SolarHalo"`(Intensity 0.28 · Size 23 · Threshold 1.12) 1개, `ColorCorrectionEffect "SolarisGrade"`(Saturation 0.17 · Contrast 0.075) 1개만 생성합니다(중복 없음).
- **외곽 폭포·빛줄기 (`src/SolarisRim.luau`, 빌드 시 생성)**: 북쪽 배경 `z≈-42`의 `Weir` 1개 + 7줄 폭포 3군데, 좌우 끝 `x≈±74`의 5줄 폭포 3군데씩. 하강 빛줄기 `Stream` 18개는 `Workspace.SolarisStreams` 폴더에 두고 `BaseY`·`DropH`·`Phase`·`DirZ` 속성으로 클라이언트가 스냅샷 시간 기준으로 내립니다.
- **추가 파트 93개** (원본 212개보다 적은 ≤120 예산). 전부 `Anchored=true`, `CanCollide/CanTouch/CanQuery/CastShadow=false`. 코트(`|x|≤69`, `|z|≤37`) 침범 0개, 카메라 쪽(+Z, `z>37`) 가림 0개. 기존 코트 347개 파트·규칙(`Siege`/`SiegeServer`/`RubitVisual`/`RubitMeshData`)은 수정하지 않았습니다.
- `SiegeClient`는 `LightingPhase`나 `SolarisStreams`가 없는 환경(구버전 빌드·모의 테스트)에서도 오류 없이 건너뜁니다.

### 블렌더 3D 영웅·지형 전면 적용 (2026-12-31)
- **영웅 3종**: 루빗은 기존 리깅 `RubitVisual.luau` + `RubitMeshData.luau`(9그룹·포즈) 유지. 돌가온(BASTION) → Solaris **TERRAGON(Mesh42, `src/blender/Mesh42.luau`)**, 빛모아(LUMI) → Solaris **LUMION(Mesh41, `src/blender/Mesh41.luau`)** 메시를 `src/BlenderCast.luau`가 설치해 기본 도형을 교체합니다(높이 10스터드 정규화 → 역할 배율 1.25/0.98 × 0.95/1.12 그대로 적용, 머리 위 이름표 높이도 모델 키에 맞춰 올림).
- **EditableMesh 메모리 안전(`src/BlenderAssets.luau`)**: ① `CreateDataModelContentAsync` 정적 베이크 → ② `CreateEditableMeshAsync(Content.fromObject(mesh), {FixedSize=true})` → ③ Solaris식 `CreateMeshPartAsync` 순으로 `pcall` 시도, 원본 `EditableMesh`는 구운 직후 `Destroy()`. 실패·nil(메모리 예산)·API 부재·클론 실패는 `[EVO | MESH]` 경고 후 기본 도형 유지.
- **지형 6종 36곳(`src/BlenderTerrain.luau`)**: Solaris `Arena.details()` 52행 중 코트 안 16곳·카메라 쪽(+Z, `z>37`) 15곳을 제외한 21곳 + 북쪽 배경·옆날개 재배치 15곳 = 36곳(48×8, 49×8, 50×1, 51×1, 52×5, 53×13). 6종당 1회만 메시를 굽고 `:Clone()` 재사용, 전부 `Anchored=true`·`CanCollide/CanTouch/CanQuery/CastShadow=false`, 코트 침범 0개.
- **빌드 순서**: 클라이언트 시작 시 블렌더 영웅·지형을 먼저 구워(임시 EditableMesh는 즉시 파괴) 그 뒤 `RubitVisual`이 9개 비고정 EditableMesh를 만들게 했습니다.
- **밸런스**: 기지 체력 `coreHP` 1800 → **2100**(6초 점령·20초 보호막·5초 재가동·7초 부활·360초·60초 연장은 그대로). 순수 봇 3대3이 81.9초에 끝나던 문제가 360초 만료 경기(4:5 점령, 168:1536)로 풀리며 sky1→sky2(180초)→sky3(288초)→sky4(324초)가 모두 재생됩니다.
- **복사한 데이터 모듈**: `src/blender/Mesh41·42·48~53.luau` 8개(합 363,297바이트) → 빌드 시 `ReplicatedStorage.BlenderMeshes`에 포함. 기존 코트 347파트·외곽 폭포 93파트·HUD·터치·서버 규칙은 변경 없습니다.

## 4. 자동 검증 (Lune 0.11.2)

```sh
cd evo/flag-siege
lune run build             # Luau 컴파일 + rbxl 재개방 검증 (blender meshes 8 포함)
lune run test_siege        # 규칙 회귀 14건(튜닝 고정값·순수 봇 3대3 sky1~4 포함) + 봇 풀 매치
lune run test_transport    # 직렬화된 서버·클라이언트 PC/터치 모의 연결
lune run test_mobile       # 모바일·보안 감사 회귀 73건(서버 검증·레이트리밋·이탈/재경기/터치 멀티터치·리셋·레이아웃·FOV·EditableMesh 폴백)
lune run test_solaris_fx   # Solaris 0.7 시각 효과 35건(조명 단계 경계·Bloom/Grade 중복 없음·외곽 파트 93개 안전·빛줄기·클라이언트 단계 전환)
lune run test_blender_assets # 블렌더 영웅·지형 58건(메시 데이터·매핑 근거·에디터블메시 베이크/폴백·지형 36곳 코트 침범 0·클라이언트 설치)
```

- 위 검사는 모두 **모의 서비스 기반 자동 검사**이며, 실제 Roblox Studio Play·실제 아이폰 하드웨어 검증이 아닙니다.
- Studio F5 / Server & Clients / 실제 아이폰 확인 항목은 위 2장 절차를 따라 직접 확인해야 합니다.
- 실기기 미검증 항목: ① 6분 동안 sky1→sky4 조명 전환의 체감 밝기·가독성, ② Bloom(0.28)/ColorCorrection(0.17·0.075) 세기, ③ 외곽 폭포·빛줄기·블렌더 지형 36곳·영웅 메시(TERRAGON/LUMION)가 카메라에 들어오는지와 자연스러운지, ④ **실기기 EditableMesh 메모리 예산**(정적 베이크/고정 크기 변환/원본 Destroy가 실제로 통하는지, `RubitVisual` 9개 비고정 메시와 예산을 다투지 않는지), ⑤ 새 파트(외곽 93 + 지형 36 + 영웅 메시) 추가 후 아이폰 60fps·발열.
