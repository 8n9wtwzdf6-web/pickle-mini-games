# EVO Alpha 0.5 · 깃발 공성전 테스트

**파일**: EVO_Alpha_0.5_FlagSiege.rbxl  
**실행**: PC Roblox Studio → File → Open from File → F5 → 로비 화면에서 `캐릭터 선택`(3영웅 카드) 또는 `플레이`.  
**아이폰(모바일) 세팅·비공개 게시 절차**: [MOBILE_SETUP_KO.md](MOBILE_SETUP_KO.md) 참고.  
**같은 서버 테스트**: Test → Server & Clients로 2~6개 플레이어 세션을 열고, 각 세션에서 영웅을 선택합니다. 서버당 플레이 슬롯은 6개이며 플레이어가 없는 자리는 봇으로 채웁니다. 나머지는 관전 대기 상태입니다. F5 한 명이면 본인+봇 5명의 3대3입니다. 공개 배포, 서버 간 매칭, 랭크, 저장은 포함하지 않습니다.

## 한 판 규칙

1. 경기 목표는 **적 기지 파괴**입니다. 보호막이 켜진 쪽 기지에는 피해가 들어가지 않습니다. 양쪽 기지 체력은 **2100**입니다(2026-12-31 밸런스 개편: 1800에서 상향 — 순수 봇 3대3이 81.9초 만에 끝나 sky1만 보이던 스노우볼을 없앰).
2. 중앙 깃발 구역을 6초간 점령하면 상대 기지 보호막이 20초 동안 꺼집니다. 적이 함께 들어오면 점령 타이머가 멈춥니다. 구역이 비거나 점령 팀이 바뀌면 누적 시간은 초기화됩니다.
3. 보호막이 재가동되고 5초가 지나야 다음 깃발을 점령할 수 있습니다. 쓰러진 영웅은 7초 뒤 부활합니다. 루빗의 그림자는 상대를 끌어내는 용도이며 점령 인원으로 세지 않습니다.
4. 최장 6분. 양쪽 기지가 남으면 체력이 높은 팀이 승리합니다. 동률이면 연장 최대 60초 동안 먼저 깃발을 점령한 팀이 승리하고, 그래도 결정되지 않으면 무승부입니다.
5. 수치: 영웅 피해, 기지 피해, 깃발 유지 시간, 지원 회복을 분리합니다. 랭크를 붙일 때는 팀 승패를 중심으로 설계하고, 테스트 경기 기록은 랭크에 반영하지 않습니다.

| 조작 | PC | 가로 모바일 |
|---|---|---|
| 이동 | WASD | 왼쪽 터치 패드 |
| 기본 공격 | Space 또는 마우스 왼쪽 버튼 | 공격 버튼을 누르기 |
| 대시 / 역할 기술 / 각성 | Q / E / R | 버튼에서 선택 |
| 적 기지 집중 공격 | F (적 기지 보호막 해제 중, 근처에서) | 기지 버튼 (공성 중 표시) |

기본 공격은 가까운 적에게 향합니다. 보호막이 열렸을 때 방어자보다 기지를 바로 때리려면 F를 쓰세요. 각성은 전투 참여와 깃발 유지로 차는 시각 게이지가 100%일 때 쓸 수 있습니다.

### 테스트 역할

- 루빗: 대시 피해와 유인용 잔상. 일반형에 기존 Blender 리깅 모델(`RubitVisual.luau` + `RubitMeshData.luau`, 9개 그룹 포즈 애니메이션)을 연결합니다.
- 돌가온: 근거리 밀어내기. Solaris 0.7의 바위·화산 골렘 **TERRAGON(Mesh42, `src/blender/Mesh42.luau`)** 블렌더 메시를 기본 도형 대신 적용합니다.
- 빛모아: 범위 회복과 각성 보호. Solaris 0.7의 빛새 **LUMION(Mesh41, `src/blender/Mesh41.luau`)** 블렌더 메시를 적용합니다.
- 세 영웅 모두 `EditableMesh` 생성이 불가하거나 메모리 예산이 바닥나면 `[EVO | MESH]` 경고를 남기고 기존 기본 도형으로 자동 대체합니다(게임은 계속 진행).
- 구 알파의 보스·에너지 골인·막판 2배·타워·미니언·아이템 상점은 이 테스트에서 사용하지 않습니다. 구 알파 파일은 별도로 보존합니다.

### 블렌더 지형 배경 (Mesh48~53)

- Solaris 0.7의 지형 6종 — 나무섬(48)·풀숲(49)·청수정(50)·주황수정(51)·공중도시(52)·부유암벽(53) — 을 클라이언트 시작 시 한 번씩만 메시로 굽고 `:Clone()`으로 36곳에 배치합니다(`src/BlenderTerrain.luau`, `Workspace.BlenderTerrain`).
- 배치: Solaris `Arena.details()` 52행 중 코트 안 16곳·카메라 쪽(+Z, `z>37`) 15곳을 제외한 21곳 + 북쪽 배경/옆날개로 좌표를 다시 잡은 15곳 = **36곳**(48×8, 49×8, 50×1, 51×1, 52×5, 53×13). 전부 코트(`|x|≤69,|z|≤37`) 침범 0개, `CastShadow=false`.
- 지형 메시는 1개씩 만들고 바로 원본 `EditableMesh`를 파괴합니다(`CreateDataModelContentAsync` 정적 베이크 우선 → `CreateEditableMeshAsync(FixedSize)` → Solaris식 `CreateMeshPartAsync`). 실패한 종류만 `[EVO | MESH] terrain Mesh<n>` 경고와 함께 건너뜁니다.

### 유나이트풍 아트 선반영 (2026-12-31 공식 아트 기준 이미지)

- **밝은 낮 톤**: `LightingPhase.luau`의 `sky1`(경기 전반 50%)을 13.2시·밝기 2.35·Ambient `165,185,212`·OutdoorAmbient `198,220,245`로 올린 맑은 낮 하늘로 바꿨습니다. `sky2`(석양)·`sky3`(황혼)·`sky4`(밤하늘)도 가독성이 떨어지지 않게 밝기만 조금씩 올렸습니다(2.38 / 1.74 / 2.04).
- **금테·청록 유리 악센트**: `SolarisRim.luau`가 폭포 클러스터 아래 금테 크레스트 9개·양끝 금테 피니얼 6개(`#E8C15A`)와 청록 유리 패널 6개(`#2CD7E8`, Glass)를 더합니다. `SolarisRim`+`SolarisStreams`는 93 → **114파트**(예산 140), 전부 `CastShadow=false`, 코트 침범 0·카메라 가림 0.
- **황금 빛기둥**: `src/UniteVfx.luau`(신규, 클라이언트 전용 `Workspace.UniteVfx`)가 중앙 깃발 `(0,0)`에 반투명 황금 빛기둥 `FlagPillar`(높이 7.2·지름 4.6·투명도 0.62, Neon)와 상·하 12분할 금테 링, 바닥 원판을 놓습니다. 점령 중에는 점령 팀 색(0.56), 경합 중에는 호박색(0.54), 보호막 해제 중에는 점령 팀 색(0.50), 깃발 등장 대기 중에는 흐린 금색(0.74)으로 색·투명도만 가볍게 바뀝니다.
- **청록 범위 링·조준 화살표**: 내 영웅 발밑에 청록 `#52E8FF` 원형 범위 링(28조각 + 반투명 원판, 반지름 = 역할 기본 공격 사거리 RUBIT 11.5·BASTION 10.5·LUMI 14)과 바라보는 방향의 청록 화살표 `AimArrow`(갈매기형 3개 × 2막대)를 표시합니다. 쓰러지면 둘 다 숨고, 결과 화면·로비에서는 빛기둥까지 숨습니다.
- **반투명 원형 유리 터치 HUD**: 좌하단 조이스틱은 금테(`#E8C15A`) 원형 유리 패드 + 청록 안쪽 링 + 청록 유리 노브. 우하단은 고정 픽셀 원형 버튼 — 공격 112px(보라 `#5B2F86` + 금테 4px), 각성 80px(진보라 + 마젠타 테두리, 게이지 100%면 황금 `#FFD35C` 5px 링 + 밝은 금색 바탕), 대시 80px(청록, 쿨다운 중 어두운 테두리), 기술 80px(역할별 테두리 — 루빗 보라·돌가온 주황·빛모아 초록), 기지 76px(호박색, 보호막 해제 중에만 표시). 상단 스코어바는 금테 둥근 캡슐. `CoreUISafeInsets`, 데드존 16%, 멀티터치 ID 격리, 버튼 겹침 0은 그대로이며 `844×390`·`667×375`·`932×430` 세 해상도에서 검사합니다.

### 게임 흐름 UI (로비 · 캐릭터 선택 · MVP 결과, 2026-01-01 추가)

- **로비 / 타이틀**: 접속하면 경기 전에 로비가 먼저 뜹니다. `EVO` 로고, 부제 `3v3 깃발 공성전 · Solaris Arena`, **선택 영웅 요약 배지**(이름·역할·특징), 금색 주 버튼 **`플레이`**, 보조 버튼 **`캐릭터 선택`**. `플레이`는 지금 선택된 영웅(기본 `RUBIT`)으로 기존 서버 `join` 클레임을 보내 경기에 들어갑니다. 진행 중인 경기에 빈자리가 있을 때 들어온 경우에도 로비가 뜨고 상태 줄에 참가 안내가 나옵니다.
- **캐릭터 선택 오버레이**: 블렌더 3D로 지금 플레이 가능한 3영웅 카드 — **루빗 `RUBIT`** (근거리 · 기동 / 스피드 대시 · 잔상 유인), **돌가온 `BASTION`** (탱커 · 방어 / 밀어내기 · Mesh42 TERRAGON), **빛모아 `LUMI`** (원거리 · 지원 / 범위 회복 · Mesh41 LUMION). `닫기`로 그냥 닫거나, 카드를 누르면 로컬 선택(배지·카드 금테 강조)과 함께 기존 서버 클레임(`join`, 서버 `S.claim`)이 전송되어 바로 경기에 들어갑니다. 역할 이름은 `S.roles` 화이트리스트 3종만 허용하고, 서버의 0.6초 join 쿨다운·32회/초 제한·`s.done` 재시작(`sim=0`) 규칙은 그대로입니다.
- **경기 결과 / MVP 오버레이 (`s.done`)**: **승리/패배/무승부 배너**(내가 이기면 `#8EFFE0`, 지면 `#FFD3B0`, 무승부·관전 무승부는 중립 `#E8D8A8`, 좌석 없는 관전은 팀 승리 문구 `#FFD3B0` — 기존 고정 로직 유지). **경기 요약**은 스냅샷의 실제 필드(기지 `blue:amber`, 깃발 점령 `blueTakes:amberTakes`, 경기 시간 `p.t`)만 사용합니다. **MVP**는 스냅샷 `actors[].stats`의 실제 값으로만 계산하며(`종합 기여 = 영웅 피해 + 기지 피해 + 처치×100 + 회복×0.5 + 깃발 유지 초×20`, 승리 팀 기준·무승부는 양 팀), 액터/통계가 없는 스냅샷에는 `MVP 집계 없음`으로 표시하고 수치를 지어내지 않습니다. 내 기록 4카드(영웅 피해·기지 피해·깃발 유지·지원 회복)와 **`다시 경기`**(기존 `join(선택 영웅)` 재경기), **`로비로`**(서버 패킷 없이 결과를 닫고 로비로 복귀, 로비에서 `플레이`를 누르면 새 에포크로 재시작) 버튼이 있습니다. `테스트 경기 · 랭크 점수는 반영되지 않습니다.` 문구 유지.
- **화면 배치**: 기존 원형 터치 HUD/조이스틱과 겹치지 않게 로비·선택·결과를 모두 `CoreUISafeInsets` 안의 별도 패널로 두었고, 경기 중에는 세 오버레이가 모두 숨습니다. `844×390`·`667×375`·`932×430`에서 요소 겹침 0을 `test_ui_flow.luau`로 검사합니다.
- **배치 스케치**: `downloads/evo-ui-flow-preview.png` (파일 저장소 외부 산출물) — 로비/캐릭터 선택/결과 화면의 UDim2 비율 좌표를 844×390 기준으로 그린 레이아웃 스케치이며 Studio 3D 렌더·실기기 캡처가 아닙니다.

### 코드 레벨 그래픽 상향 (Sky·회로·파티클·재질, 2026-01-01 추가)

"그래픽 상향시킬 수 없는거야?" 요청에 맞춰 업로드 에셋 없이(가짜 `rbxassetid://` 0건) Roblox 내장 인스턴스·재질·조명·파티클만으로 그래픽을 올렸습니다. 기존 FlagSiege 규칙·좌표·충돌·로비/선택/결과 UI·원형 유리 HUD·`CoreUISafeInsets`·Blender 3D 적용(TERRAGON·LUMION·지형 36곳)은 그대로입니다.

- **하늘 스택 (`src/LightingPhase.luau`, `build.luau`)**: `Lighting`에 **`Atmosphere` `SolarisAtmosphere`**(Density 0.22 · Offset 0.08 · Haze 1.05 · Glare 0.12 · 하늘색 `199,226,255`), **`Clouds` `SolarisClouds`**(Cover 0.60 · Density 0.36 · 흰색), **`Sky` `SolarisSky`**(Roblox 기본 내장 `rbxasset://textures/sky/sky512_*` 스카이박스 그대로, SunAngularSize 14 · MoonAngularSize 9 · CelestialBodiesShown), **`SunRaysEffect` `SolarRays`**(Intensity 0.06 · Spread 0.86)를 정확히 1개씩 추가하고 `EnvironmentDiffuseScale 0.55` · `EnvironmentSpecularScale 0.55` · `GlobalShadows=true` · `Technology=Future`(pcall)로 세팅했습니다. 기존 `BloomEffect SolarHalo`(0.28/23/1.12)와 `ColorCorrectionEffect SolarisGrade`(0.17/0.075)는 기존 테스트가 값을 고정하고 있어 **변경하지 않았습니다**.
- **4단계 하늘 틴트**: `LightingPhase.apply`는 단계가 바뀔 때만 `ClockTime`/`Ambient`/`OutdoorAmbient`/`Brightness` + 환경 스케일 + `Atmosphere`(Density·Offset·Haze·Glare·Color·Decay) + `Clouds`(Cover·Density·Color·Enabled) + `SunRaysEffect`(Intensity·Spread·Enabled)를 함께 갱신합니다. `sky1`(맑은 낮) → `sky2`(석양, Haze 1.55·광선 0.10) → `sky3`(황혼) → `sky4`(밤, 광선 0). 새 자식이 없는 구버전/모의 Lighting에서는 기존 4개 값만 적용하고 오류 없이 넘어갑니다.
- **바닥 오버레이 `Workspace.ArenaPolish` 215파트 (`src/ArenaPolish.luau`, 빌드 시 생성)**: `SiegeStage`(347파트)는 손대지 않고 별도 폴더로 추가했습니다. 전 파트 `Anchored=true`, `CanCollide/CanTouch/CanQuery/CastShadow=false`, Smooth 표면으로 충돌·레이캐스트·그림자에 영향이 없습니다.
  - **중앙 깃발 캡처 링**: 청록 Neon `#2CD7E8` 링 r11.25(28) · 금속 금테 `#E8C15A` 링 r12.15(24) · 룬 눈금 12(r12.95) · 청록 유리 컴퍼스 4 + 대리석 룬석 8(r14.45).
  - **청록 레인 회로**: 영웅 스폰 줄(z=-14, 0, 14)을 따라 양 기지에서 깃발 존까지(|x| 11.35→48.4) 청록 Neon 스트립 6개, 깃발 쪽을 가리키는 갈매기 화살표 24개, 유리 결정 6개, 중앙 레인 Slate 커브 4개.
  - **기지 성소(±61)**: 팀 색(청록 `#4EE6FF` / 주황 `#FF9B63`) 반지름 9.9 링 16분할 ×2, 금속 금테 r11.0 ×2, 코어 보호막을 감싸는 높이 1.0의 금테 아크 r6.6 ×2, 금색 파일런 4 + 청록 캡 4.
  - **재질 대비**: Neon · Metal · Glass · Marble · Slate 를 섞어 밝은 낮 조명에서도 바닥이 밋밋하지 않게 했습니다. 파트 최고 높이 2.65스터드(카메라 시야를 가리지 않음), 캡처 링·레인은 |x|≤69·|z|≤37 안, 성소 링은 슬래브(|x|≤73) 안.
  - **짧은 PointLight 3개**: `SanctumGlow` 2(팀 색, Range 15, Brightness 1.05) + `FlagGlow` 1(금색, Range 14, Brightness 0.9) — 모두 `Shadows=false`.
- **폭포 미스트·거품 (`src/SolarisRim.luau`)**: 북쪽 3 + 좌우 6 = 9개 폭포 클러스터의 기존 `Spray` 파트에 `MistEmitter` `ParticleEmitter`를 붙였습니다(각 7/s, 합 63/s ≤ 80/s, 0.9~1.7초 수명). `SolarisRim` 기본 파트 수는 114 그대로이며, 폭포 기저의 반투명 `FoamRing` 9개(Transparency 0.55, SmoothPlastic)는 별도 `Workspace.SolarisFoam` 폴더에 두어 코트 침범 0·카메라 쪽(+Z) 0을 유지합니다.
- **깃발 빛기둥 강화 (`src/UniteVfx.luau`)**: 기존 64파트(pillar/range/arrow)는 그대로 두고, `FlagPillar` 폴더 안에 **`PillarHalo`** 금테 링 12조각(r3.5, 높이 1.35, Neon)과 `FlagPillarBase`에 붙은 **`PillarMotes`** 상승 금가루 이미터를 추가했습니다. 모트 Rate는 중립 8/s · 점령 12/s · 경합 12/s · 보호막 해제 14/s · 대기 5/s(예산 ≤16/s)로 상태에 따라 변하고, 할로 링 색·투명도도 같은 상태를 따릅니다. `HeroRange` 피벗에는 단 하나의 **`HeroGlow` PointLight**(Range 7, Brightness 0.55, Shadows=false)가 붙어 영웅이 쓰러지면 링과 함께 사라집니다. 로비/결과로 나가면 빛기둥 폴더가 통째로 숨겨져 할로·모트도 함께 사라집니다.
- **전투 연출 `Workspace.CombatVfx` (`src/CombatVfx.luau`, 신규·클라이언트 전용)**: 서버 통신 추가 0 — 기존 스냅샷만 사용합니다.
  - **HeroFoot 10슬롯**: 살아 있는 영웅마다 접촉 그림자(`ContactShadow`) + 팀 색 글로우(`FootGlow`) + 이동 중에만 켜지는 `DustEmitter`(9/s). 미사용 슬롯은 `Parent=nil`로 숨겨 Workspace에 유휴 파트가 남지 않습니다.
  - **ImpactFlash 6슬롯**: 새 이벤트(`events[].i`)의 `hero`(공격 팀 색)/`heal`(연두 `#77FFAD`)과 스냅샷 코어 HP 감소(청록 코어 -61 / 주황 코어 +61, 금색 `#FFD36B`)에 충격 링+스파크가 0.34초 동안 확장·소멸합니다. 같은 이벤트는 한 번만, 에포크가 바뀌면 커서/코어 기준값을 초기화합니다. 폭발 파티클은 Rate 0 + `Emit`(6~10개)로만 터뜨립니다.
- **Blender 재질 보정 (`src/BlenderAssets.luau`, `src/BlenderTerrain.luau`)**: 팔레트를 `tuneHex`로 채도 ×1.18 · 대비 ×1.06 보정해 구운 뒤 `AddColor`로 넣고, 모든 영웅·지형 MeshPart에 `Reflectance = 0.04`와 `SmoothPlastic`을 적용해 밝은 낮 환경 스페큘러에서도 분필처럼 평평하지 않게 했습니다. 메시 데이터·EditableMesh 베이크/폴백 경로는 그대로입니다.
- **블루프린트 이미지**: `downloads/evo-graphics-polish-preview.png` — BEFORE/AFTER 탑뷰 좌표 설계도(추가된 링·회로·성소·거품·미스트·라이트 위치)와 sky1~4 하늘 틴트 표. **Studio 3D 렌더·실기기 캡처가 아닙니다.**

### 크림·정원 아레나 전면 개편 (2027-01-01 추가)

유나이트풍 따뜻한 크림 석재 코트 + 초록 정원 레퍼런스에 맞춰 색감·환경·영웅 비율·깃발 기둥·석양을 한 번에 개편했습니다. FlagSiege 규칙(coreHP 2100, 6초 점령, 20초 보호막, 7초 부활, 6m+연장)·UI 흐름·원형 유리 HUD·`CoreUISafeInsets`·`SiegeStage` 347파트·Blender 3D 적용은 그대로이며, 추가 파트는 전부 비충돌·비쿼리 시각 레이어입니다(가짜 `rbxassetid://` 0건).

- **코트 색감 (`build.luau`)**: `SiegeStage` 347파트 수·좌표를 유지한 채 색만 바꿨습니다. 차가운 청색 체커보드 → **따뜻한 크림·모래 석재 타일 `#D8BE9A`/`#C9AC84`**(91장), 타일 홈 `#B08A5F`, 바깥 석재 `#C2A47B`, 바닥 기저 `#7A5C43`. 사이드/엔드 림은 따뜻한 황금 석재 `#C7A160`, 림 도체는 청록 `#2CD7E8`, 사이드 인레이는 웜골드 `#F0C14B`/`#E3C27E`, 랜턴은 황동 `#B98B4A`, 기지 패드·코어 좌대는 크림 대리석 계열, 깃발 인레이 링은 금 `#F0C14B` + 청록 `#2CD7E8`, 비콘 마스트·표준기는 골드 계열로 바꿨습니다.
- **`ArenaPolish` 금색**: 캡처 링·성소 금테·파일런을 `#F0C14B`로 맞춰(215파트 그대로) 크림 바닥 위에서 링·레인(`#2CD7E8`)이 또렷합니다.
- **정원 레이어 `Workspace.GardenArena` 732파트 (`src/GardenArena.luau` 신규, 빌드 시 생성)**: 전 파트 `Anchored=true`, `CanCollide/CanTouch/CanQuery=false`, Smooth 표면, 코트(|x|≤69,|z|≤37) 안 0파트.
  - **림 월 122파트**: 사이드/엔드 림 위 금테 레일 4, 금속 기둥 42 + 빛나는 금 캡 42, 기둥 사이 반투명 청록 유리 패널 34(`Glass` `#2CD7E8`, Transparency 0.30).
  - **정원섬·화단**: 동/서 정원 잔디 테라스 2겹(반지름 34·24) + 흙 + 부양섬 바위 용골, 남쪽 전경 화단(100×9.6) + 모서리 화단 2, 북/남 림 뒤 잔디 띠 2, 사이드 폭포 6곳 아래 연못 패드(잔디+유리 물+바위 3단).
  - **식생**: 둥근 활엽수 16그루(잎 3덩이), 둥근 덤불 19개, 키 큰 풀숲 16군데(잎 4장씩), 작은 꽃 18송이, 따뜻한 회보라 바위 8개. 그림자는 나무·덤불·바위만 캐스팅(67파트 ≤ 90 모바일 예산), +Z 카메라 쪽(z>37)은 3.2스터드 이하만 두어 시야를 가리지 않습니다.
  - **관중석(Grandstand)**: 북동쪽 부양섬 `(80, -69)`에 코트를 바라보게 배치 — 금테+청록 유리 전면, 4단 석조 계단, **관중 48명**(컬러 캡슐), 네온 스코어 화면, 금색 코너 타워 2, 양옆 나무 2·앞 덤불 2.
  - **지형 페데스탈(TerrainBase)**: 바깥 Blender 지형 36곳 모두 아래에 섬을 받칩니다 — 리드(Mesh49) 8곳·수정(Mesh50/51) 2곳·나무섬(Mesh48) 8곳 아래 잔디/흙 칼라 + 흙 + 3단 바위 용골(18×5파트), 부유 암괴(Mesh53) 13곳은 꼭대기에 덤불 2개 + 바닥 팁 아래 바위 용골 3단, 공중도시(Mesh52) 5곳 아래 푸른 바위 용골 3단. 지형 배치 좌표(`BlenderTerrain.plan()`)는 변경 없음.
- **영웅 키 균형 (`src/Siege.luau`, `SiegeClient.luau`)**: `RUBIT` 모델 배율 1 → **1.45**(대기 8.75스터드), `BASTION` 1.25 → **1.10**(10.45스터드), `LUMI` 0.98 → **0.90**(8.55스터드). RUBIT 이름표 높이는 새 키(`6.4×scale+1.4`)를 따라갑니다.
- **영웅 그림자 (`src/BlenderCast.luau`)**: `BlenderCast.install`이 복제한 BASTION/LUMI 히어로 MeshPart에 **`CastShadow=true`**를 켭니다. 지형 MeshPart는 `CastShadow=false` 유지(모바일 GPU 절약).
- **깃발 빛기둥 (`src/UniteVfx.luau`)**: 밝은 `sky1`에서 세 겹 Neon이 흰색으로 타던 문제를 막기 위해 몸통 `#FFB830`·코어 `#FFD45E`(Transparency 0.62→코어 0.68), 상·하단 링 0.18, 바닥 원판 0.46으로 조정해 따뜻한 앰버골드로 빛납니다. 상태별 투명도(0.62/0.56/0.54/0.50/0.74)와 파트 수는 그대로입니다.
- **`sky2` 노을 (`src/LightingPhase.luau`)**: 해 시각 17.55h → **17.0h**(고도 약 19°), Brightness 2.42, Ambient `200,148,134`, OutdoorAmbient `246,184,142`, 대기 `255,204,154`/`214,122,88`, 구름 `255,220,190`, 광선 0.11. 크림 코트가 회색빛 대신 따뜻한 복숭아빛 금색으로 물듭니다.

### v4 「쌍둥이 계곡 · 3레인 협곡 전장」 맵 전면 개편 (2027-01-02 v4)

"EVO / 맵 설계 다시 / 전장에 어울릴만한 것으로 / 예를들면 롤처럼" 요청에 맞춰 v3 타원형 스카이 스타디움(`Workspace.GardenArena` 1058파트)을 지우고, 확정 시안(`evo-map-concept-2-classic-3lane.png` — 롤 소환사의 협곡풍 3레인 전장)을 그대로 옮긴 **`Workspace.BattlefieldMap` 947파트 (`src/BattlefieldMap.luau` 신규, 빌드 시 생성)**로 전면 교체했습니다. 게임 규칙(6초 점령·20초 보호막·7초 부활·6분+연장·`coreHP 2100`·코트 |x|≤69,|z|≤37)·HUD·`SiegeStage` 347파트·`ArenaPolish` 218파트·`SolarisRim`·Blender 지형 배치·`main` 브랜치는 그대로입니다. 전 파트 `Anchored=true`, `CanCollide/CanTouch/CanQuery=false`, Smooth 표면(장식 전용, 충돌·레이캐스트 영향 0), 가짜 `rbxassetid://` 0건.

- **9개 하위 폴더**: `Ground` / `River` / `Altar` / `BossPits` / `Citadels` / `Turrets` / `Jungle` / `Walls` / `TerrainBase`.
- **3개 코블스톤 레인 (`Ground` 90파트)**: 미드는 `z=0` 직선(|x| 17→52, 폭 8.0)으로 양쪽 성채 문까지, 탑·봇은 `|z|=30.6` 직선(|x|≤40)과 반지름 13.6 코너 아크(4모서리, |x| 53.5까지 부풀어 성채로 진입)로 된 둥근 사각형 고리입니다. `LaneCobble` 58조각(미드 10·탑 24·봇 24, 상단 y 0.17, 크림 `#D8BE9A`/`#C6AC86` 교차) + 흙 `LaneShoulder` 32 + 미드 중앙 금 `LaneInlay` 2. 자연 장애물(절벽바위·덤불·나무·캠프터)은 레인 중심선에서 5.0스터드(캠프터 6.8) 안에 하나도 없어 통로가 열려 있습니다.
- **중앙 세로 강 (`River` 60파트)**: 폭 14.4(`x ±7.2`) 청록 유리 물길 `RiverWater` 2(Glass `#4FD3F2`, 0.18) + 강바닥 `RiverBed` 2가 제단 섬을 사이에 두고 북(−15.2~−36.8)·남(15.2~36.8)으로 흐릅니다. 이끼 강바위 `BankRock` 26(양쪽 기슭 |x|=7.9), 입구 바위 `BankBoulder` 8, 여울 물결 `RiverRipple` 10, 그리고 탑·봇 레인이 강을 건너는 지점(`z=±30.6`)에 대리석 **석교 2개**(`LaneBridge` 6 + `BridgePost` 8 + 금 `BridgeRail` 4, 교면 정점 0.34).
- **중앙 황금 깃발 제단 (`Altar` 64파트)**: (0,0)에 16각 고리 3겹 — 바깥 계단 r16.85(0.19) · 안쪽 계단 r16.0(0.24) · 금속 금테 `#F0C14B` r15.35(0.30) + 바깥 계단 위 화로 8 + 불꽃 8(미드 레인 입구 각도는 비움). **반지름 15.10 안쪽에는 이 모듈의 파트를 하나도 만들지 않습니다** — `ArenaPolish` 메달리온·룬 링(r≤14.45)과 `UniteVfx` 깃발 빛기둥이 그대로 제단 위에 남습니다.
- **강 보스 소굴 2 (`BossPits` 94파트)**: 180° 점대칭 — 북쪽 소굴 **(6.5, −21.5) LUMION 청록 `#2CD7E8`**, 남쪽 소굴 **(−6.5, 21.5) TERRAGON 주황 `#FF8A3D`**. 각 소굴은 반지름 4.2 원형 16각 석벽(안쪽 립 포함 32조각), 룬 8, 네온 수정 1, 횃불 2, 바닥·연못. 남쪽 소굴은 +Z 전경 시야를 위해 벽 높이를 낮춤(정점 0.78 vs 북 1.14). 두 소굴 모두 제단 테두리(17.55)와 레인 코블(3.6)에 닿지 않습니다.
- **쌍둥이 성채 2 (`Citadels` 88파트)**: (−61,0) 블루(쿨 그레이 `#D6E2EC`) / (+61,0) 앰버(웜 크림 `#F1E2C4`) — 반지름 12.5 마당, 팀 인레이 링 r11.0(청록 `#4EE6FF` 16 + 호박 `#FF9B63` 16 Neon), r7.0 중앙 좌대, 4모서리 탑 r10.4(대리석 기둥+금관+팀 보석, 그림자), 바깥쪽 배너 성벽 3블록+금 캡+현수막 2, 미드 레인 출구 문기둥 2(금 캡+팀 오브).
- **레인 수호탑 12 (`Turrets` 60파트)**: 팀별·레인별 2기, `|x|=22`(안쪽)·`|x|=38`(바깥쪽), `z=−30.6/0/+30.6`. 석재 받침+그림자 기둥+금 칼라+금 왕관+팀 색 네온 오브(정점 4.06).
- **정글 4분면 (`Jungle` 228파트)**: 레인과 강 사이 4개 구역(로컬 u=|x|, v=|z|). 잔디 패치 16, 이끼 절벽바위 C자 통로 3클러스터×4분면(`CliffRock` 60 + `CliffMoss` 24, 수평 우회로·목구), 흙 캠프터 4 + 캠프 돌 8, 어두운 초록 **매복 덤불** 5클러스터×3덩이×4분면(`Bush` 20 + `BushLeaf` 40, `#1F6B33`/`#2E8A40`/`#185A2C`), 나무 8(줄기+잎 3덩이), 꽃 12송이. 남쪽(+Z) 정글 수목·덤불은 낮춰 전경 시야 유지.
- **외곽 협곡 성벽 (`Walls` 132파트)**: 북쪽 높은 성벽(정점 3.1, 금 캡) · 남쪽 낮은 성벽(2.4) 각 12블록, 모서리 곡면 성벽 5블록×4, 모서리 보루 4(팀 오브), 성벽 뒤·모서리 소나무 10(최고 7.66스터드), 성벽 밖 슬래브 모서리의 빈 크림 타일을 덮는 `CanyonGrass` 8 + `CanyonRock` 12.
- **지형 받침 (`TerrainBase` 95파트)**: 바깥에서 보이는 Blender 지형 — 나무섬(Mesh48) 8곳·갈대(Mesh49) 8곳에 `IslandCollar`+`IslandSoil`+`IslandRock`×2+`IslandRockTip`(80파트), 공중도시(Mesh52) 5곳에 `SkyKeel`×3(15파트). 받침 상단이 메시 원점 위로 올라와 떠 있는 섬 0곳. `BlenderTerrain.plan()` 36행은 변경 없음.
- **카메라·성능 규율**: 전장 파트 AABB는 슬래브(|x|≤74, |z|≤41.5) 안. AABB가 z>10에서 시작하는 파트는 정점 ≤4.6스터드, z>33은 ≤3.2스터드(+Z 쿼터뷰 시야 보존). 그림자 캐스터는 절벽·나무·성채 탑·수호탑 기둥·소나무·보북만 **92파트 ≤ 110** 모바일 예산. `ArenaPolish`·`SolarisRim`·`SolarisFoam`·`UniteVfx`·`SiegeStage` 수정 없음.
- **대칭**: `River`·`BossPits`는 180° 점대칭(롤 협곡처럼 강·소굴을 양 팀이 동등하게 사용), 나머지 7개 그룹은 x→−x 완전 거울 대칭(블루=−X / 앰버=+X).
- **자동 검증**: `test_battlefield.luau` 신규 68검사(대칭·3레인·통로 확보·강·소굴·제단·성채·수호탑·정글·성벽·페데스탈·시야·에셋 ID 0 + **순수 봇 3v3 전체 경기 시뮬레이션**: 360.0초 종료, 점령 4:5, 코어 168:1536 단조 감소, sky1→sky2→sky3→sky4 도달, 스턱 봇 0, 결정성). `test_graphics_polish.luau` 9번 섹션도 v4용으로 교체(98→85검사).
- **3D 미리보기(소프트웨어 렌더, Studio 캡처 아님)**: `downloads/evo-v4-battlefield-overview.png`, `downloads/evo-v4-battlefield-river-clash.png`, `downloads/evo-v4-side-by-side-v3-vs-v4.png`(v3 원본 컷과 같은 카메라 비교).
- **아직 남은 격차**: Roblox Studio F5 실물 조명·그림자·유리 정렬·실제 충돌 체감, 아이폰 60fps/발열, `.glb` 텍스처 히어로 교체 전까지의 프리미티브/블렌더 메시 캐릭터, 스킬 HUD 아이콘 PNG 업로드 전 미리보기. 이 미리보기 3장은 NumPy/Numba Z버퍼 소프트웨어 렌더이며 Roblox Studio 렌더가 아닙니다.

### v5 경쟁력 강화 — 키네틱 모션 · 영웅별 스킬 VFX/텔레그래프 · 미니맵 · 모서리 마감 (2027-01-02 v5)

"롤·포켓몬 유나이트와 완성도 차이가 크다 → 차이를 분석하고 경쟁력 있는 모델로 바꿔 달라"는 피드백에 맞춘 v5 코드 업그레이드입니다. 상세 격차 분석은 [../docs/V5_COMPETITIVE_AUDIT.md](../docs/V5_COMPETITIVE_AUDIT.md). 규칙(`coreHP 2100`, 6초 점령, 20초 보호막, 7초 부활, 6분+60초, |x|≤69 |z|≤37)·`SiegeStage` 347파트·`ArenaPolish` 218파트·`SolarisRim`·`UniteVfx`·`main` 브랜치는 그대로이고, 가짜 `rbxassetid://` 0건입니다.

- **`src/HeroAnim.luau` (신규, 순수 수학)**: 세 영웅 공용 키네틱 자세 함수 `HeroAnim.pose(role, t, state)` — 대기 호흡(RUBIT 1.3Hz·BASTION 0.8Hz·LUMI 0.62스터드 호버+날개), 달리기 스트라이드·전방 리드·턴 뱅킹, 공격 윈드업(뒤로 기울고 압축)→타격(전방 런지·세로 스트레치·좌우 교대 비틀림)→복귀, 대시 리드, 피격 반동(좌우 롤), 사망 가라앉기(0.55s), 부활 솟아오름(0.46s), 각성 부양·스핀, E 시전 포즈. RUBIT은 9그룹 리그 14채널(귀·팔·발·스카프)을 `RubitVisual.pose(..., pose)`로, BASTION/LUMI는 단일 Blender MeshPart 스쿼시-스트레치(`ScaleTo`)로 적용합니다.
- **`src/SkillVfx.luau` (신규, 클라이언트 전용 풀)**: 순수 함수 `geometry(effect, age)`가 프리미티브를 계산하고 Roblox 클라이언트가 `Workspace.SkillVfx`의 풀(8슬롯×18셀=144 + 텔레그래프 18 + 수호탑 36 = 198파트, 미사용 시 부모 해제)에 매핑합니다. RUBIT = 청백 슬래시 아크·진홍 스카프 대시 잔상(`#FF2D55`)·보라 분신·회전 금빛 초승달 궁극, BASTION = 지진 스톰프·용암 슬램 원뿔+밀치기 화살·용암 분화 링+불기둥 8, LUMI = 빛구체 3발·초록 치유 성원(r13)+십자·광휘 깃털 노바(r18). **지상 텔레그래프**: E 준비 시 역할별 형태(대시 레인 13·슬램 원뿔 r8.5·치유 원 r13), 각성 100%면 궁극 반경 금빛 링. **수호탑 오라**: 12기 팀 색 범위 디스크(r5.2)+코어+회전 스캔 빔(공성 중 밝아짐). 새 파티클 이미터 0.
- **이벤트 피드 확장(규칙 불변)**: `Siege.luau`의 모든 피해·회복·코어·궁극·대시 이벤트에 `src`(공격자 actor id), E 기술 발동에 `k="skill"` 이벤트 추가 → 클라이언트가 "누가 어떤 스킬을" 썼는지 정확히 재생. 스냅샷 이벤트 창 ≤40 유지.
- **`src/Minimap.luau` (신규)**: HUD 왼쪽 위 100×56 둥근 금테 미니맵(Frame 약 49개, TextLabel·이미지 0). 3레인(실제 레인 중심선과 ≤1.5스터드 일치)·중앙 강·황금 제단·보스 소굴 2·성채 코어 HP 바 2·깃발 상태 마커·영웅/분신 점(내 영웅 금테). 순수 `project/sample`은 Lune 테스트·3D 영상 오버레이가 공유.
- **`src/BattlefieldMap.luau` v5 마감**: 네 모서리에 `CanyonTerrace` 8 + `CanyonCliff` 12(북 최고 4.50 / 남 2.40) + `CanyonShrub` 12 + `CanyonGrass` 12 + `CanyonRock` 20 + 소나무 22(북 8 배경 + 모서리 군락, 남 소형 6). 매복 덤불마다 밝은 `BushTip` 20(`#7ED957`), 수호탑마다 백열 `TurretCrystal` 12(`#FFF6E8`). 파트 947→**1,071**, 그림자 캐스터 92→**122 ≤ 128**, x→−x 대칭·+Z 시야 상한 유지.
- **`src/SiegeClient.luau` 배선**: 위 세 모듈을 선택적(pcall)으로 불러 `RenderStepped`에서 자세·VFX·미니맵을 갱신. 사망 모델은 0.55초 가라앉은 뒤 제거, 부활 시 솟아오름, 피격 시 웜 화이트 틴트 플래시.
- **자동 검증**: `test_v5_skills.luau` 신규 **81검사**(HeroAnim 546자세 유한성·역할 정체성·공격 3단·사망/부활·RUBIT 림 14채널, SkillVfx 전 역할·클립 132프레임 프리미티브 검증·팔레트 분리·텔레그래프·수호탑·모의 풀 동작, Minimap 투영·레인 일치·상태 색·모의 GUI 배치, 모서리/덤불/수호탑 마감 지오메트리, 모의 클라이언트 배선, 순수 봇 3v3 이벤트 스트림 결정성). 전체 **525 PASS / 0 FAIL**.
- **3D 미리보기(소프트웨어 렌더, Studio 캡처 아님)**: `downloads/evo-v5-hero-skills-showcase.mp4`(1280×720, 24fps, 5막 — v5 전장 팬·미니맵 / RUBIT / BASTION / LUMI / 3v3 리버 클래시), `downloads/evo-v5-hero-skills-preview.png`(2×2 콘택트 시트). 커밋된 v5 Luau 수식을 Lune으로 평가한 수치를 NumPy/Numba Z 버퍼 렌더러로 그렸고 화면에 "Software 3D preview from real v5 code — not Roblox Studio capture" 문구를 넣습니다.
- **아직 남은 격차**: 리깅 `.glb` 텍스처 히어로(BASTION/LUMI는 단일 메시), 실제 오디오 SFX(업로드 에셋 필요), HUD 스킬 아이콘 PNG, Roblox Studio F5 `Future` 조명·블룸·아이폰 60fps/발열(약 1,950파트·캐스터 122·풀 198셀).

### v6 스케일 정상화 · 웅장한 전장 · 화려한 스킬 VFX (2027-01-02 v6)

사용자 피드백: `"맵 보다 캐릭터가 더 큰데? / 맵이 조금 더 웅장했으면 좋겠고. / 캐릭터 별 스킬 화려함도 부족해"` → 후속 `"캐릭터 작게"`.

- **진짜 MOBA 비율**: `src/Siege.luau` `S.roles`의 시각 `scale`만 낮춤 — **RUBIT 1.45→0.49 (8.75→2.96스터드), BASTION 1.10→0.39 (10.45→3.71), LUMI 0.90→0.33 (8.55→3.14)**. 체력·속도·사거리·쿨다운·데미지·점령·부활 수치는 한 글자도 안 바꿈. 발 높이 `y=0.36→0.17`(8.0 넓이 레인 코블 상판), 팀 할로·머리 위 이름표 높이는 스케일된 메시 키(6.35/10 × scale) 기준으로 재계산, `CombatVfx` 발밑 그림자 반지름 1.95→1.15·팀 글로우 1.55→0.92, 데미지 팝업 4.4→3.4.
- **`src/BattlefieldMap.luau` v6 (1,071→1,249파트, 그림자 캐스터 122→130 ≤ 140)**: 수호탑 12기 **10.65스터드**(계단식 기단·홈 파인 기둥 4핀·금 칼라·다이아몬드 왕관·떠 있는 팀 수정 비컨 r1.35·백열 코어·적도 에너지 할로), 성채 첨탑 **16.75스터드**(탑→2층→금 왕관→팀 보석→금 첨탑), 코어 옆 성소 기둥 8개(9.42), 미드 출구 성문 아치(8.77), 5.4스터드 배너 벽·4.7스터드 수직 깃발, 제단 금화로 8개(3.55), 보스 소굴 룬 기둥 8·아치 2(북 5.1/남 3.5)·LUMION 수정 모놀리스(6.5)·TERRAGON 현무암 마그마 균열(4.65), **북쪽 협곡 능선 24개(6~17.5스터드) + 높이 2배 소나무(최고 ~15.3스터드)** — x=-46/0/46 폭포 통로는 비워 둠. +Z 시야 상한: z>10 ≤ 12.0(남쪽 레인 수호탑 비컨 10.65만 도달), z>33 ≤ 3.2 유지.
- **`src/UniteVfx.luau` 황금 빛첨탑**: 기존 7.6스터드 기둥 위로 반투명 `FlagSpire`(8.0→16.4)·`FlagSpireCore`·`FlagSpireCrown` 3파트 추가, 깃발 상태 색을 따라 숨을 쉼(총 79파트).
- **`src/SkillVfx.luau` v6**: 풀 셀 18→30(8슬롯×30=240셀, 총 294풀 파트). `ring()` 박스를 접선 방향으로 고침(v5는 방사형 바퀴살). RUBIT 이중 슬래시 아크+금빛 스파크, 대시 잔상 5·진홍 번개 리본 3단·착지 충격파 링, E 보라-자홍 룬 링, 궁 쌍초승달 10판+금빛 기둥(최대 12.5스터드)+이중 링+꽃잎 8. BASTION 이중 충격파 링+암석 파편, ±42° 용암 슬램+균열 4줄+불꽃 벽 5+3, 궁 대분화 12기둥(최대 ~7.4)+잿불 돔+백열 핵. LUMI 3구체 별빛 탄막+혜성 꼬리, 10+4 만다라·기둥 6·십자 4, 궁 대성당 빛기둥(최대 14)+상승 날개깃 12발+삼중 링. 수호탑 스캔 빔 높이 3.9→9.3(비컨 높이), 발치 글로우 링 y 1.316.
- **자동 검증**: `build` + 9개 스위트 **531 PASS / 0 FAIL** (test_battlefield 68→74: v6 제단·성채·수호탑·소굴·북쪽 능선 검사 6건 추가, test_graphics_polish 85·test_v5_skills 81 핀 갱신, 순수 봇 3v3 360.0초 4:5 코어 168:1536 그대로).
- **3D 미리보기(소프트웨어 렌더, Studio 캡처 아님)**: `downloads/evo-v6-side-by-side-v5-vs-v6.png`, `downloads/evo-v6-hero-skills-preview.png`(2×2), `downloads/evo-v6-hero-skills-showcase.mp4`(1280×720 24fps 5막).
- **아직 남은 격차**: Studio F5 실기 확인·아이폰 60fps/발열, `.glb` PBR 텍스처, 실제 SFX, HUD 스킬 아이콘 PNG.

### v7 모듈 레이어 영웅 청사진 — RUBIT 표준 모델 · 달빛 스킨 · 진화 4단계 (2027-01-02 v7)

사용자 `"그래"` 확인으로 RUBIT(루빗)을 EVO 10영웅 공통 **모듈 레이어 표준 모델(EVO v7)**로 만들었습니다. 기존 9그룹 Blender 리깅(`RubitMeshData` + `RubitVisual.pose`)과 FlagSiege 0.5 규칙·전장·그래픽은 그대로이고, 그 위에 **슬롯 6종 · 스킨 2종 · 진화 4단계**를 얹었습니다. 가짜 `rbxassetid://` 0건, `main`·`evo/solaris/` 무변경.

- **`src/HeroLayers.luau` (신규, 순수 계약)**: 모든 영웅이 따를 고정 슬롯 `body · shoes · cape · weapon · headgear · aura`(그리기 순서), 본체 앵커 11개(`root, head, earL/R, handL/R, footL/R, capeL/R, aura` — HeroAnim `limb` 채널과 1:1), 진화 4단계(`1, 5, 9, ult`; `minStage`/`maxStage`), 프리미티브 규격(Block/Ball/Cylinder, 위치·크기·회전·색·재질·투명도·그림자·`spin` 공전·`bob` 부양), `validate`(누락 앵커·슬롯·중복 id·잘못된 색/모양/단계를 이름으로 거부), `resolve`, `slotBounds`, `describe`.
- **`src/RubitLayers.luau` (신규, RUBIT 참조 구현)**: `factory(R, HeroLayers)` → 순수 `schema` + 런타임 `install/apply/pose/clear/summary/stageForCharge`. **classic(Lv.1→5→9→ULT)**: 붉은 스카프 망토(금 장식 띠·옆매듭·리본)+starter 부츠 → 강화 꼬리·발목 트레일 링·에너지 클로 장갑 → 초승달 후광·부분 그림자 토끼 영체 → **뿔 왕관 + 그림자 토끼 스탠드(마젠타 눈·송곳니·갈고리 발톱 6)·이중 진홍/보라 링 + 9그룹 보랏빛 각성 틴트**. **moonlight(달빛 루빗)**: 별빛 인디고·골드 초승달 망토(94파츠, 별 4점·초승달 브로치·별 매달린 참)·초승달 머리띠·귀끝 청광·별빛 부츠, `ScarfL/R` 숨김 + 귀 청람 틴트, 푸른 영체/스탠드. 파츠 수 classic **29→58→97→175**, moonlight **136→170→209→287**.
- **런타임**: `RubitVisual.pose`와 같은 관절 수식(`base * C(joint·s) * Angles(bend,0,roll) * C(offset·s) * localRot` + 선택 공전/부양)으로 발·팔·스카프·귀 부착 레이어가 HeroAnim을 따라갑니다. 스킨/단계가 바뀔 때만 `HeroLayers` 폴더를 통째로 재생성(누수 0), `bodyOverrides`는 9그룹 `Transparency/Color`를 저장해 두고 내리거나 `clear`하면 정확히 원복합니다. `stageForCharge`: 게이지 0–33 Lv.1 · 34–66 Lv.5 · 67–99 Lv.9 · 궁극기 ULT.
- **`src/SiegeClient.luau` 배선(하위 호환)**: `HeroLayers`·`RubitLayers` 선택(pcall) 로드. 로드되면 RUBIT은 ULT에서도 어두운 대체 모델 대신 Blender 리그+레이어 유지(어두운 모델은 decoy·모듈 없음일 때만), 피격 플래시가 스킨/각성 틴트를 덮지 않음. 모듈이 없으면 기존 v6 경로 그대로.
- **`build.luau`**: 두 모듈을 ReplicatedStorage에 포함하고 계약 검증·단계별 레이어 증가를 assert.
- **문서**: [../docs/MODULAR_HERO_LAYERS.md](../docs/MODULAR_HERO_LAYERS.md) — 슬롯·앵커·프리미티브 규격·스킨/진화 표·런타임 API·나머지 9영웅 복제 순서·현재 한계.
- **자동 검증**: `test_rubit_layers.luau` 신규 **68검사**, 전체 **599 PASS / 0 FAIL** (build 1 + siege 14 + transport 2 + mobile 83 + solaris_fx 45 + blender_assets 53 + ui_flow 93 + graphics_polish 85 + battlefield 74 + v5_skills 81 + rubit_layers 68).
- **3D 미리보기(소프트웨어 렌더, Studio 캡처 아님)**: `downloads/evo-v7-rubit-layers-comparison.png`(1920×800, 4단: 기본 Lv.1 classic · 진화 Lv.5 · 스킨 달빛 루빗 · 각성 ULT), `downloads/evo-v7-rubit-exploded-layers.png`(1920×1280, 6슬롯 레이어 스택 분해도). 실제 커밋된 v7 Luau(`resolve`·`RubitLayers.pose`·`RubitVisual.pose`·`HeroAnim.pose`)의 좌표와 `RubitMeshData` Blender 정점으로 그렸습니다.
- **아직 남은 격차**: 레이어는 Luau 절차적 프리미티브(Block/Ball/Cylinder)이며, 최종 목표인 Blender UV 텍스처 `.glb` 액세서리·스킨 상점 UI·Studio F5 실기/아이폰 60fps(ULT 175파츠×RUBIT 2명)는 아직 확인 전입니다.

### v8 돌가온·빛모아 모듈 레이어 + LUMI ULT 노바 대비 보강 (2027-01-02 v8)

v7에서 RUBIT에 증명한 `HeroLayers` 6슬롯 계약을 나머지 두 플레이 영웅 **BASTION(돌가온 · Mesh42 TERRAGON)** 과 **LUMI(빛모아 · Mesh41 LUMION)** 에 복제하고, 남아 있던 v6 최대 약점인 **LUMI ULT 노바가 밝은 크림 법정에서 묻히는 문제**를 고쳤습니다. `main`(`e471da4`)·`evo/solaris/`·RUBIT(`RubitLayers.luau`)·기존 599검사는 그대로이고, 가짜 `rbxassetid://` 0건입니다.

- **`src/BastionLayers.luau` (신규)**: `factory(R, HeroLayers)`. 몸체는 단일 베이크 `Blender_BASTION` MeshPart(높이 10 정규화), 스킨 `classic`(청동·앰버 룬) / `magma_king`(용암왕: 흑요석·용암·금). **Lv.1** 턱 밑 현무암 부츠 + 어깨선 청동 림 칼라 → **Lv.5** 아치·앞판·금테·문장·뿔 청동 어깨갑옷, 양 주먹 앰버 룬 건틀릿, 잿불 트레드 → **Lv.9** 뒷껍질 화산 정상의 미니 화구 캡(현무암 2단+용암 밴드+흘러내리는 용암+연기) + 궤도 반경 3.5의 아기 불씨 정령 → **ULT** 어깨를 감싸는 용암 방패 후광 링(링·5방패·6분출 제트) + 분출 왕관 + 용융 어깨판·정강이 판금·주먹 마그마 코어 + 몸체 잿불 글로우 틴트. 파츠 **41→103→152→259**(두 스킨 동일).
- **`src/LumiLayers.luau` (신규)**: 몸체 `Blender_LUMI` MeshPart, 스킨 `classic`(아이보리·금·하늘빛) / `aurora`(라벤더·분홍·금). **Lv.1** 꼬리 양옆에 떠 있는 아이보리·금 발목링 + 부리 밑 칼라와 가슴 양옆으로 늘어뜨린 하늘빛 리본 스톨 → **Lv.5** 날개 끝 반짝이는 깃 + 수정 머리 날개 지팡이 + 스톨 스트리머·발목 궤적 → **Lv.9** 이마 해·초승달 왕관 + 머리 주위 미니 깃털 정령 3 → **ULT** 어깨 뒤 만다라 휠(딥 사파이어 림·금·시안·스포크·꽃잎)+짙은 사파이어/인디고 대비 링 + 해·달 왕관 + 지팡이 후광 + 오로라 날개 궤적 + 몸체 광휘 틴트. 파츠 **52→96→136→242**(두 스킨 동일).
- **단일 MeshPart 적응**: 앵커 11개 모두 `limb="root"`(부위 리그 없음), `joint`는 실제 지형 기록. BlenderAssets 정점이 `v_raw*(10/height)`로 액터 원점에 놓이고 메시 중심이 Z로 -0.6839(Mesh42)/-0.5503(Mesh41) 어긋나므로 각 모듈 `P()`와 앵커에 `ZOFF`를 적용했습니다. 런타임 API(`install(model,{meshPart},scale,base,{skin,stage})/apply/pose/clear/summary/stageForCharge`)와 `bodyOverrides`(MeshPart Color 틴트 저장→적용→원복)는 RUBIT과 동일합니다.
- **`src/SkillVfx.luau` LUMI ULT `nova` 대비 보강(v8)**: 같은 30개 풀 셀 안에서 12개 날개깃 광선을 **밝은 깃 6개(금 `FFE9A8`·시안 `7DE8FF`·민트 `6FE8B0`) + 더 길고 두꺼운 딥 사파이어 `1B2BA8` / 로열 인디고 `2E1C8C` 바깥 깃 테두리 6개**로 교차, 바깥 충격파 링 8분할 = 딥 사파이어, 안쪽 만다라 링 6분할 = 짙은 청록 `0B6B66`. 크림 법정(`D8BE9A`) 대비 WCAG 휘도비 사파이어 **6.0:1**·청록 **3.55:1**(기존 창백 `F4FEFF` 1.74:1). RUBIT 초승달·BASTION 용암 팔레트와 불충돌. 내부 확인용 소프트웨어 3D 프리뷰 `work/evo_render_v8/out/nova_v8_k45.png`(밝은 크림 법정 위).
- **`src/SiegeClient.luau` 배선(하위 호환)**: `HeroLayers` 1회 로드 후 `RubitLayers`/`BastionLayers`/`LumiLayers`를 각각 pcall 선택 로드. BASTION/LUMI는 `BlenderCast.install`이 실제 MeshPart를 돌려준 경우에만 `{ bodyPart }`로 레이어를 설치하고 폴백 기본 모델은 v6 경로 유지. `layerModule/layerStage/layerPose` 헬퍼가 3영웅의 설치·단계 전환·프레임 포즈를 처리합니다.
- **`build.luau`**: 두 모듈을 ReplicatedStorage에 포함하고 계약 검증·진화 파츠 증가(41→103→152→259 / 52→96→136→242)·LUMI 노바 대비 팔레트를 assert.
- **문서**: [../docs/MODULAR_HERO_LAYERS.md](../docs/MODULAR_HERO_LAYERS.md) §11~16에 v8 BASTION/LUMI 스키마·스킨/진화 표·ZOFF·노바 대비·배선·남은 격차를 추가.
- **자동 검증**: `test_v8_layers.luau` 신규 **96검사**, 전체 **695 PASS / 0 FAIL** (build 1 + siege 14 + transport 2 + mobile 83 + solaris_fx 45 + blender_assets 53 + ui_flow 93 + graphics_polish 85 + battlefield 74 + v5_skills 81 + rubit_layers 68 + v8_layers 96).
- **3D 미리보기(소프트웨어 렌더, Studio 캡처 아님)**: `downloads/evo-v8-3heroes-layered-lineup.png`(1920×800, ss=2.0, 3패널: ① RUBIT ULT 그림자 스탠드 ② BASTION ULT 청동 어깨갑옷·화산 캡·용암 방패 후광 ③ LUMI ULT 해·달 왕관·수정 지팡이·만다라 후광 + 사파이어 대비 링). 배지 `Software 3D preview from real v8 code — not Roblox Studio capture`.
- **아직 남은 격차**: Studio F5 실사 확인, 실제 iPhone 60fps/발열(ULT 파츠 BASTION 259·LUMI 242·RUBIT 175), Blender UV `.glb` 텍스처 액세서리, 스킨 상점 UI 화면.

### v3 타원형 스카이 스타디움 전면 재설계 (2027-01-01 v3)

"EVO 시안과 너무 다르고 완성도도 부족하다"는 지적에 맞춰 `Workspace.GardenArena`를 **평평한 직사각형 석판 + 정원**에서 **진짜 곡면 타원 스타디움**으로 전면 교체했습니다. 게임 규칙(6초 점령·20초 보호막·7초 부활·6분+연장·`coreHP 2100`·코트 |x|≤69,|z|≤37)·HUD·`SiegeStage` 347파트·Blender 지형 배치·`main` 브랜치는 그대로입니다.

- **형상 모델**: 코트를 감싸는 슈퍼엘립스 `|x/110|^2.35 + |z/66|^2.35 = 1`(약 220×132스터드)을 36개 극좌표 섹터(10°)의 링 조각으로 쌓았습니다. 모든 조각은 코트 박스 밖(법선 인셋)이고, AABB 검사를 통과한 조각만 생성합니다. 전 파트 `Anchored`, `CanCollide/CanTouch/CanQuery=false`, Smooth 표면.
- **곡면 파라펫 (`OvalWall` 134파트)**: 32개 섹터의 `WallBase`(대리석 `#F3E4C4`) + 반투명 청록 유리 `WallGlass`(`#2CD7E8`, 0.22) + 금 `WallCrest`(`#F0C14B`) + 금 기둥 10·빛나는 캡 10, 관중석 뒤벽에는 대리석 기둥 6 + 금 머리 + 금 파이널 6.
- **산책로·인레이·선체 (`Concourse` 206파트)**: 타원을 따라 36섹션 트래버틴 산책로 + 동심 금 인레이 36 + 청록 인레이 36, 코트와의 빈틈을 메우는 내부 데크 10, 그리고 3단 부양 바위 선체(36+44+8)로 공중 스타디움 느낌을 냅니다.
- **성소 아치 게이트 2개 (`Gates` 92파트)**: x=±96에 9개 보우소아르 아치 블록 + 금 테 9 + 금 키스톤·파이널 보석, 다리마다 쌍기둥(원기둥 2개) + 금 머리, 3단 계단 좌대, 아치 안 10분할 발광 코어 링(서쪽 청록 `#4EE6FF` / 동쪽 호박 `#FF9B63`)과 코어 보석, 수정 성소 옆 파라펫 틈을 막는 금 캡 게이트 피어 4개.
- **북쪽 곡면 4단 대리석 원형극장 (`Grandstand` 184파트)**: 섹터 220°~320° 아크를 따라 4단 석조 좌석(상단 5.78/6.76/7.74/8.72) + 금 노징 레일 40 + 관중 30 + 포디움 타일·잔디 20. 앞면은 **조각된 수로 벽**(x −62..62)으로, x=−46/0/46 세 곳에 **아치형 폭포 배출구**(좌우 측벽·아치 4조각·처마 립·분수 연못·물판)를 두어 기존 `SolarisRim` 폭포가 수로에서 연못으로 떨어지는 모습으로 연결했습니다. 그 사이 청록 유리 아치 4개, 뒤벽에는 파랑/금/호박 어닝 배너 5개.
- **하늘정원 계단식 화단 (`SkyGardens` 387파트)**: 잔디 링 TerraceA 18 + TerraceB 12 + 이끼석 커브 30, 동/서 정원 베드(안쪽 2단 계단식 베드), 남쪽 베드 + 모서리 베드 4, **푹신한 7덩이 수관 나무 8그루**(줄기 3단 + 잎 7덩이, 24+56), 덤불 47(2파트씩), 꽃 46송이, 풀 mound, 석등 4, 바위 8. 기존 갈대(Mesh49) 6그루는 정원 베드와 성소 광장에 그대로 서 있습니다.
- **지형 페데스탈 (`TerrainBase` 55파트)**: 타원 밖에서 보이는 나무섬 8곳 + 공중도시 5곳만 받칩니다. 13개 부유 암괴와 안쪽 나무섬 2곳은 관중석 벽 뒤/데크 아래로 숨고, 수정 봉우리 2개(Mesh50/51)는 성소 아치 바로 뒤 성소 광장에 서서 게이트의 초점이 됩니다.
- **중앙 메달리온·레인 리본 (`ArenaPolish` 215→218파트)**: 크림 대리석 석판 3장(반지름 10.9/6.4/2.4) 위에 로열골드 `#E6B13C` 베벨 링(24, 폭 0.46) + 청록 룬 링 `#2CD7E8`(28) + 룬 틱 12 + 보석·석재. 중앙 레인의 `LaneCurb` 4개는 금 `#D9A23C` 리본 레일로 바꿔 성소 아치까지 이어지는 리본처럼 보이게 했습니다. 모든 파트는 y≤0.13로 영웅 범위 링(y 0.14) 아래를 유지합니다.
- **깃발 빛기둥 (`UniteVfx`)**: 지름 4.6→**3.5**, 높이 7.2→**7.6**, 몸통 0.62→**0.70**, 코어 지름 2.0→1.3·0.68→**0.80**, 링 0.18→**0.30**, 바닥 0.46→**0.58** — 뚱뚱한 막대·흰 번짐 대신 가는 반투명 금빛 빔으로 읽힙니다.
- **3D 미리보기(소프트웨어 렌더, Studio 캡처 아님)**: `downloads/evo-3d-overview-v3.png`, `downloads/evo-3d-side-by-side-v2-vs-v3.png`(같은 카메라 v2→v3), `downloads/evo-3d-stadium-closeup-v3.png`.
- **아직 남은 격차**: 캐릭터·소품의 `.glb` 업로드 전까지는 코드 히어로(기본 프리미티브/블렌더 메시)가 시안 일러스트 수준의 피규어가 아닙니다. Roblox Studio F5 실물 조명·그림자·유리 정렬, 아이폰 60fps/발열은 실기기 확인이 필요합니다.

- 아트 바이블(맵 6단계·보스·야생 몹·영웅 10종·UI 8종·로드맵)은 [../docs/ART_BIBLE.md](../docs/ART_BIBLE.md) 참고.

## 개발자 빌드·검증

Lune 0.11.2에서 수행했습니다.

```sh
lune run build
lune run test_siege
lune run test_transport
lune run test_mobile
lune run test_solaris_fx
lune run test_blender_assets
lune run test_ui_flow
lune run test_graphics_polish
lune run test_battlefield
lune run test_v5_skills
lune run test_rubit_layers
lune run test_v8_layers
```

`CHECKS.txt`: place 재개방·Luau 컴파일·경기 규칙 14건(튜닝 고정값·순수 봇 3대3 포함)·실제 빌드에 포함된 서버/클라이언트 코드의 PC 및 터치 모의 연결, 모바일/보안 감사 회귀 83건(원형 버튼·유리 스타일 검사 포함), Solaris 0.7 시각 효과 + UniteVfx 45건, 블렌더 영웅·지형 자산 53건, 게임 흐름 UI 93건(로비→캐릭터 선택→경기 시작→결과/MVP→다시 경기/로비로, MVP·요약 계산, 3해상도 겹침 0), 그래픽 상향 85건(하늘 스택·sky1~4 틴트·ArenaPolish 218파트 메달리온·미스트/거품·PillarHalo/PillarMotes/HeroGlow·CombatVfx 풀·tuneHex/Reflectance·에셋 ID 스캔·v4 BattlefieldMap 947파트·영웅 키·sky2 노을), v4 전장 68건(대칭·3레인·강·소굴·제단·성채·수호탑·정글·성벽·페데스탈·시야·순수 봇 3v3 시뮬레이션) 결과 — 합계 **444 PASS / 0 FAIL** (build 1 포함). Roblox Studio 플레이 및 실기기에서 직접 실행한 기록은 아닙니다.

### Studio에서 추가로 할 확인
1. PC F5 → 로비 화면 확인(금색 `플레이`, `캐릭터 선택`) → `캐릭터 선택`에서 루빗 카드 클릭 → 경기 시작(HUD 표시, 로비 숨김). 캐릭터가 정상 표시되는지, 지연 없이 이동하는지, 깃발 중앙의 메시와 배너가 보이는지 확인.
2. 돌가온·빛모아 선택 → 출력 창에 `[EVO] BASTION Blender mesh ready`, `[EVO] LUMI Blender mesh ready`, `[EVO] Blender terrain ready: 36 placements` 로그가 뜨고, 두 영웅이 기본 도형이 아닌 블렌더 메시(바위 골렘·빛새)로 보이는지, 크기·발 위치·머리 위 이름표 높이가 자연스러운지 확인. `[EVO | MESH]` 경고가 뜨면 기본 도형으로 대체된 것입니다.
3. 북쪽 배경의 부유 암벽·나무섬·공중도시·수정과 좌우 끝 수정·풀숲이 코트·깃발·폭포를 가리지 않는지, 프레임이 떨어지지 않는지 확인.
2. Server & Clients에서 2~6개 세션으로 양 팀에 넣고, 한 명이 중앙에 있을 때 다른 팀이 들어가면 점령이 멈추는지 확인.
3. 보호막 해제 20초 동안 기지 근처에서 F로 공격해 떠오르는 데미지와 결과창 수치를 대조. 보호막이 돌아온 후 기지 피해가 증가하지 않는지 확인.
3-1. 결과 화면에서 승리/패배/무승부 배너·경기 요약·MVP(이름·종합 기여·스탯)·내 4카드를 확인 → `다시 경기`(새 경기 시작) → 다시 결과에서 `로비로`(로비 복귀) → `플레이`(선택 영웅으로 재시작) 순서 확인.
4. Device Simulator에서 가로 전화기 화면. 왼손 조이스틱+오른손 원형 버튼 동시 입력, 6초 점령·20초 보호막 타이머 가독성, 원형 버튼과 체력·깃발이 겹치지 않는지, 조이스틱 금테/청록 링이 의도대로 그려지는지 확인.
5. 경기 시작 직후 밝은 낮 하늘과 중앙 황금 빛기둥(할로 링·금가루 포함), 내 영웅 발밑 청록 범위 링·조준 화살표가 폭포·지형을 가리지 않고 프레임이 떨어지지 않는지 확인.
5-1. 그래픽 상향 확인: (a) 경기 시작 직후 하늘에 옅은 안개·구름이 보이고 180초(석양)·288초(황혼)·324초(밤)에 `Atmosphere`/`Clouds` 색과 `SunRaysEffect` 세기가 함께 바뀌는지, (b) 중앙 캡처 링(청록+금테)·룬 눈금과 좌우 기지에서 깃발로 이어지는 청록 레인 회로·화살표가 바닥에서 읽히는지, (c) 양 기지 성소의 팀 색 링·금테 링·아크와 금색 파일런, 3개 PointLight(깃발 금색·기지 팀 색)가 과하게 밝지 않은지, (d) 폭포 기저의 미스트·거품과 깃발 빛기둥의 할로 링·금가루가 자연스러운지, (e) 영웅 이동 시 먼지, 피격/회복 시 충격 링, 코어 타격 시 금색 링이 보이는지, (f) Blender 영웅(TERRAGON·LUMION·루빗)과 지형이 이전보다 선명하고 너무 번들거리지 않는지, (g) 아이폰에서 프레임·발열이 괜찮은지.
6. 네트워크 지연과 실제 기기 성능을 측정한 뒤 공개 여부를 판단. 랭크는 서버 간 매칭·이탈 처리·영속 기록이 테스트되기 전에는 안 켭니다.

### 블렌더 자산 코드 메모 (아이폰 실기기 미검증)
- `src/BlenderAssets.luau`: Solaris 형식 메시(`[팔레트, 정점, 삼각형+재질]`)를 검증·측정하고 `EditableMesh`로 구워 MeshPart를 만듭니다. 정적 베이크(`CreateDataModelContentAsync`) → 고정 크기(`CreateEditableMeshAsync(FixedSize=true)`) → Solaris식 `CreateMeshPartAsync` 순서로 시도하고, 중간에 만든 `EditableMesh`는 만들자마자 `Destroy()`합니다(마지막 경로만 유지). 실패하면 `nil, 이유`를 돌려줍니다.
- `src/BlenderCast.luau`: 역할→메시 번호(BASTION=42 TERRAGON, LUMI=41 LUMION, 높이 10스터드 정규화)를 정의하고 `A.actor` 모델에 메시를 설치·기본 부품 제거(PrimaryPart·ShadowAura 유지).
- `src/BlenderTerrain.luau`: Solaris `Arena.details()` 52행 + 재배치 15행(순수 `plan()`), 6종 메시를 1회씩 구워 36개 `MeshPart`를 `:Clone()` 배치.
- `src/blender/Mesh41·42·48~53.luau`: `evo/solaris/src/`에서 바이트 그대로 복사한 8개 데이터 모듈(빌드 시 `ReplicatedStorage.BlenderMeshes`에 포함).
