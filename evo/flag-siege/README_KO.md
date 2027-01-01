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
```

`CHECKS.txt`: place 재개방·Luau 컴파일·경기 규칙 14건(튜닝 고정값·순수 봇 3대3 포함)·실제 빌드에 포함된 서버/클라이언트 코드의 PC 및 터치 모의 연결, 모바일/보안 감사 회귀 83건(원형 버튼·유리 스타일 검사 포함), Solaris 0.7 시각 효과 + UniteVfx 45건, 블렌더 영웅·지형 자산 53건, 게임 흐름 UI 93건(로비→캐릭터 선택→경기 시작→결과/MVP→다시 경기/로비로, MVP·요약 계산, 3해상도 겹침 0), 그래픽 상향 89건(하늘 스택·sky1~4 틴트·ArenaPolish 215파트·미스트/거품·PillarHalo/PillarMotes/HeroGlow·CombatVfx 풀·tuneHex/Reflectance·에셋 ID 스캔·크림 코트/정원 732파트·영웅 키·sky2 노을) 결과 — 합계 **380 PASS / 0 FAIL** (build 1 포함). Roblox Studio 플레이 및 실기기에서 직접 실행한 기록은 아닙니다.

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
