# EVO v7 모듈 레이어 영웅 청사진 — HeroLayers 계약 · RubitLayers 표준 모델

> 대상: `evo-development` 브랜치 `evo/flag-siege/` · 계약 모듈 `src/HeroLayers.luau` · 루빗 구현 `src/RubitLayers.luau` · v8 돌가온 구현 `src/BastionLayers.luau` · v8 빛모아 구현 `src/LumiLayers.luau`
> 첫 적용 영웅: **RUBIT(루빗)** — 기존 9그룹 Blender 리깅(`RubitMeshData.luau` + `RubitVisual.luau`)은 그대로 두고, 그 위에 6개 슬롯 레이어 · 2개 스킨 · 4단계 진화를 얹는다.

## 1. 왜 레이어 청사진인가

EVO의 목표 그래픽(캐릭터 선택의 `Lv.1 → Lv.5 → Lv.9 → ULT` 그림자 토끼 진화, 상점의 `달빛 루빗` 별빛 망토 스킨)은 영웅마다 **같은 부위·같은 부착점·같은 진화 단계**로 반복된다. `HeroLayers.luau`는 그 공통 규격(계약)만 순수 Luau 데이터로 정의하고, 각 영웅은 자기 좌표·부품 목록만 채워 넣는다. `RubitLayers.luau`가 그 첫 표준 모델(참조 구현)이다.

- **계약(`HeroLayers`)**: Roblox 자료형 없음. 슬롯 6종·앵커 11개·진화 4단계·프리미티브 규격·검증(`validate`)·해석(`resolve`). Lune 테스트, 소프트웨어 3D 렌더 덤프, Roblox 클라이언트가 **같은 함수**를 쓴다.
- **영웅 구현(`RubitLayers`)**: `factory(R, HeroLayers)` → 순수 데이터(`schema`) + 런타임(`install/apply/pose/clear`). `R = { Vector3, CFrame, Instance, Enum, Color3 }` (`@lune/roblox` 또는 Roblox 전역).
- **기존 코드와의 관계**: `RubitVisual.luau`는 무수정. `RubitLayers.install(model, meshes, scale, base, opts)`가 `RubitVisual.install`이 돌려준 9그룹 행(`{part, center, joint}`)을 받아 부위별 `Transparency/Color`만 건드리고, `RubitLayers.pose`가 **`RubitVisual.pose`와 똑같은 관절 수식**으로 레이어 파츠를 움직인다.

## 2. 고정 레이어 슬롯 6종 (`HeroLayers.SLOTS`, 그리기 순서)

| 순서 | 슬롯 | 이름 | 붙는 앵커 | 내용 |
|---|---|---|---|---|
| 1 | `body` | 몸체 | `root` | 영웅의 기본 Blender 메시 리그(파츠 그룹 전체). 레이어 프리미티브를 두지 않고 `body.groups`·`body.bounds`·`body.height`로 선언만 한다. |
| 2 | `shoes` | 신발 | `footL`, `footR` | 부츠·발목 트레일. 발 피벗의 보행 굽힘(`footL/R`)을 따라간다. |
| 3 | `cape` | 망토 | `root`, `capeL`, `capeR` | 스카프/망토. 뒤꼬리는 `ScarfL/R` 피벗(`scarfL/R`·`scarfRollL/R`)을 따라 흔들린다. |
| 4 | `weapon` | 무기 | `handL`, `handR` | 장갑·발톱·무기. 팔 피벗(`armL/R`·`armRollL/R`)을 따라간다. |
| 5 | `headgear` | 머리장식 | `head`, `earL`, `earR`, `root`, `aura` | 머리띠·관·후광. 귀 장식은 `earL/R` 피벗을 따라간다. |
| 6 | `aura` | 오라 | `aura`, `root` | 그림자 토끼 영체/스탠드·이중 링. 몸 뒤에서 `spin`(Y축 공전)·`bob`으로 부양한다. |

## 3. 앵커 11개 (`HeroLayers.ANCHORS`)

`anchors[id] = { joint = {x,y,z}, limb = "...", sign = -1|+1 }` — `joint`는 모델 스케일 1 기준 영웅 로컬 좌표(studs). RUBIT은 Blender 리그의 실제 피벗을 그대로 쓴다.

| 앵커 | RUBIT joint (x, y, z) | `limb` 채널 | 대응 Blender 그룹 |
|---|---|---|---|
| `root` | 0, 0, 0 | `root` | — (모델 기준) |
| `head` | 0, 3.55, -0.10 | `root` | 몸통과 함께 이동 |
| `earL` / `earR` | ∓0.68, 3.98, -0.08 | `earL` / `earR` | EarL / EarR |
| `handL` / `handR` | ∓0.91, 2.00, -0.01 | `armL` / `armR` | ArmL / ArmR |
| `footL` / `footR` | ∓0.68, 0.90, -0.04 | `footL` / `footR` | FootL / FootR |
| `capeL` / `capeR` | -0.73, 2.15, 0.55 / -0.66, 2.12, 0.53 | `scarfL` / `scarfR` | ScarfL / ScarfR |
| `aura` | 0, 0, 0 | `root` | 몸 뒤(오라 전용) |

## 4. 프리미티브 규격 (레이어 엔트리의 `parts[i]`)

```lua
{
  id = "claw_L2",               -- 엔트리 안에서 고유
  shape = "Block" | "Ball" | "Cylinder",
  pos = { x, y, z },            -- 모델 스케일 1, 영웅 로컬 좌표 (studs) — 파츠 중심
  size = { sx, sy, sz },        -- > 0. Cylinder는 Roblox 규격(축=X, 길이=X, 지름=min(Y,Z))
  rot = { rx, ry, rz },         -- 라디안, CFrame.Angles(rx,ry,rz) = Rx*Ry*Rz
  color = "RRGGBB",
  mat = "SmoothPlastic" | "Neon" | "Glass",
  tr = 0..1,                    -- 생략 시 0
  cast = true|false,            -- 생략 시 mat=="SmoothPlastic"일 때만 true
  anchor = "footL",             -- §3의 앵커 id
  spin = { speed = 0.7 },       -- 선택: 앵커 Y축(원점) 기준 초당 라디안 공전
  bob = { amp = 0.14, speed = 0.55, phase = 0.6 }, -- 선택: sin(t*speed*2π+phase)*amp 부양
}
```

엔트리: `{ id, slot, skin = nil|"classic"|"moonlight", minStage = 1|5|9|"ult", maxStage = (선택), parts = {...} }`
- `skin = nil` → 모든 스킨 공통. `minStage`/`maxStage`로 단계 구간을 잡는다(예: Lv.9 전용 후광·부분 영체는 `minStage=9, maxStage=9`).

## 5. RUBIT 스킨 2종

| 스킨 | 슬롯 구성 (최소 단계) | 몸체 오버라이드 (`bodyOverrides`) |
|---|---|---|
| `classic` (기본) | `cape`: 붉은 스카프 망토(1)·강화 꼬리(5) / `shoes`: starter 부츠(1)·발목 트레일(5) / `weapon`: 에너지 클로 장갑(5) / `headgear`: 초승달 후광(9·전용)·뿔 왕관(ult) / `aura`: 부분 그림자 영체(9·전용)·그림자 스탠드+이중 링(ult) | 없음. 단 `stage="ult"`에서 9그룹 전체에 보랏빛 각성 틴트 `{0.62, 0.40, 0.84}` |
| `moonlight` (달빛 루빗) | `cape`: 별빛 초승달 망토(1)·별꼬리(5) / `shoes`: 별빛 부츠(1)·발목 트레일(5) / `headgear`: 초승달 머리띠+귀끝 발광(1)·뿔 왕관(ult) / `weapon`: 별빛 발톱 장갑(5) / `aura`: 푸른 영체(9·전용)·푸른 스탠드(ult) | `ScarfL/ScarfR 숨김`(별빛 망토가 대신), `EarL/EarR 틴트 {0.70, 0.92, 1.0}`(청람빛 귀) |

RUBIT 파츠 수(모델 스케일 1, `resolve()` 실측):

| | Lv.1 | Lv.5 | Lv.9 | ULT |
|---|---|---|---|---|
| classic | 29 | 58 | 97 | 175 |
| moonlight | 136 | 170 | 209 | 287 |

(위 표는 코드 변경 시 `test_rubit_layers.luau`가 실제 값으로 다시 검증한다.)

## 6. 진화 4단계 (`HeroLayers.STAGES`)

| 단계 | 순위 | classic | moonlight | 게임 내 매핑 (`StageForCharge`) |
|---|---|---|---|---|
| `1` (Lv.1) | 1 | 시작 스카프·부츠 | 별빛 망토·머리띠·부츠 | 각성 게이지 0–33 |
| `5` (Lv.5) | 2 | + 강화 꼬리·발목 트레일·클로 장갑 | + 별꼬리·발목 트레일·별빛 발톱 | 34–66 |
| `9` (Lv.9) | 3 | + 초승달 후광·부분 그림자 영체 | + 초승달 후광·푸른 영체 | 67–99 |
| `"ult"` | 4 | 뿔 왕관 + 그림자 토끼 스탠드 + 이중 링, 9그룹 보랏빛 각성 | 달 머리띠+뿔 왕관 + 푸른 스탠드 + 이중 링 | 궁극기(`ult=true`) |

- 단계가 오르면 이전 엔트리는 유지(`minStage ≤ rank`)되고, `maxStage`가 있는 Lv.9 전용 엔트리는 ULT에서 자동으로 빠진다. 내려가면 `apply`가 폴더를 통째로 재생성해 **누수 없이** 되돌린다.
- ULT classic의 각성 틴트는 `bodyOverrides`로 9개 리그 그룹의 `Part.Color`를 바꾼다(메시 정점 색 × 틴트). moonlight는 흰 몸을 그대로 둔다.

## 7. 런타임 API (`RubitLayers`)

```lua
local RubitLayers = require(ReplicatedStorage.RubitLayers)({Vector3=Vector3,CFrame=CFrame,Instance=Instance,Enum=Enum,Color3=Color3}, require(ReplicatedStorage.HeroLayers))

local st = RubitLayers.install(model, meshes, scale, baseCFrame, { skin = "classic", stage = 1 })
RubitLayers.apply(st, "moonlight", 5)     -- 스킨/단계 변경 시에만 폴더 재생성(같은 서명이면 무동작)
RubitLayers.pose(st, basis, scale, t, moving, punch, pose)  -- 매 프레임, HeroAnim.pose 결과를 그대로 받는다
RubitLayers.clear(st)                     -- 폴더 제거 + 9그룹 Transparency/Color 원복
```

- `pose` 수식(=`RubitVisual.pose`와 동일):
  `part.CFrame = base * C(joint·s) * Angles(bend,0,roll) * Angles(0,spinY,0) * C((pos-joint)·s + (0,bobY,0)) * Angles(rot)`
  여기서 `sx=scale*pose.sx, sy=scale*pose.sy`. `bend/roll`은 `pose.limb`의 채널(`earL`, `armR`, `footL`, `scarfL`, `…Roll*`)을 읽고, `pose.limb`이 없으면 `RubitVisual.pose`와 같은 레거시 대기/보행 식을 쓴다.
- 파츠 크기는 런타임 `scale`을 곱해 만들고(`Size = spec.size * scale`), `spin`은 앵커 원점 Y축 공전(후광·오라 링), `bob`은 부양이다.
- `RubitLayers.summary(st)` → `{ skin, stage, parts, slots, overrides }`, `RubitLayers.resolve({skin,stage})` → 순수 해석 결과, `RubitLayers.stageForCharge(charge, ult)` → 단계.

## 8. SiegeClient 배선 (하위 호환)

- `HeroLayers`·`RubitLayers`는 `pcall` 선택 로드다. 없는 빌드/모의 테스트에서는 `RubitLayers = nil` → 기존 v6 경로 그대로.
- 로드되면: RUBIT 액터는 ULT에서도 어두운 대체 모델로 바꾸지 않고 9그룹 Blender 리그 + 레이어를 유지한다(`rubitDark(a)`는 decoy 또는 모듈 없음일 때만 true). `visualActor`에서 `RubitLayers.install(..., {skin="classic", stage=stageForCharge(a.charge, a.ult)})`, 렌더 루프에서 단계가 바뀔 때만 `apply` + 매 프레임 `pose`.
- ULT 토글 시 액터를 한 번 재생성해 `scale 1.12`/`.95`를 반영한다. 피격 플래시 틴트는 `r.layers.saved`에 있는(오버라이드 중인) 그룹을 건드리지 않는다.
- `build.luau`: 두 모듈을 ReplicatedStorage에 포함하고 계약 검증·단계별 파츠 증가를 assert.

## 9. 나머지 9영웅에 복제하는 순서

1. **리그 고정**: 대상 영웅의 메시(Blender 그룹 또는 단일 MeshPart)에서 `body.groups`·그룹별 `bounds`·`height`를 적고, 피벗 좌표로 `anchors` 11개를 채운다(단일 메시 영웅은 루트/발/손/머리 5~6개 앵커만 실제 피벗으로, 나머지는 `root`·`root` limb로 선언).
2. **스킨 정의**: `skins = {"classic", …}`, `defaultSkin`. 각 스킨의 슬롯별 엔트리(최소 `cape`·`shoes`)를 만든다.
3. **진화 정의**: `minStage` 5(꼬리·발목·무기), 9(후광급 `headgear`+부분 영체 `aura`, `maxStage=9`), `"ult"`(왕관·스탠드) 엔트리를 쌓는다.
4. **오버라이드**: 스킨 숨김/틴트, ULT 각성 틴트를 `bodyOverrides`에 적는다(그룹 이름은 `body.groups` 안에서만).
5. **모듈 작성**: `RubitLayers.luau`를 본떠 `XxxLayers.luau`(factory(R, HeroLayers))를 만들고 `RubitLayers.schema` 자리를 자기 `schema`로. `install/apply/pose/clear`는 `RubitVisual` 그룹 대신 `BlenderCast`/`BlenderAssets` 메시 행을 넘기거나 동일 런타임을 공유한다.
6. **배선·검증**: `build.luau` 모듈 목록에 추가, `SiegeClient`의 선택 로더에 등록, `test_rubit_layers.luau`의 1·3·4번 블록을 영웅별 사본으로 복제해 검증.

## 10. 현재 한계 (정직한 격차)

- 레이어 파츠는 **Luau 절차적 프리미티브**(Block/Ball/Cylinder)다. 최종 목표인 Blender UV 텍스처 `.glb` 액세서리(별빛 그라데이션 망토·성운 패턴)는 아직 아니다. `HeroLayers`의 엔트리 `parts`에 `glb`/`meshId` 필드를 추가해 같은 슬롯·앵커·단계 규칙으로 교체하는 확장 지점만 열어 두었다.
- Roblox Studio F5·실기기에서의 실제 렌더링/성능(ULT 175파츠 × RUBIT 2명)은 아직 확인하지 않았다. 검증은 Lune 0.11.2 자동 테스트와 실제 v7 Luau 좌표를 그대로 그린 소프트웨어 3D 렌더(`evo-v7-rubit-layers-comparison.png`, `evo-v7-rubit-exploded-layers.png`)까지다.
- 상점 UI(구매·체험하기)는 이번 범위 밖이다. 스킨 전환 API(`apply(st, "moonlight", …)`)만 준비되어 있다.


---

# v8 적용 — BASTION(돌가온 · Mesh42 TERRAGON) & LUMI(빛모아 · Mesh41 LUMION)

> 2027-01-02 · `src/BastionLayers.luau` · `src/LumiLayers.luau` · `src/SkillVfx.luau` LUMI ULT nova 대비 보강
> `test_v8_layers.luau`가 계약·진화·런타임·배선을 검증한다.

## 11. 단일 MeshPart 영웅을 위한 계약 적응

RUBIT은 9그룹 Blender 리깅 위에 레이어를 얹었지만, BASTION(돌가온)과 LUMI(빛모아)는 **단일 베이크 MeshPart**다(`BlenderCast.install`이 이름을 `Blender_BASTION` / `Blender_LUMI`로 붙이고 높이 10 studs로 정규화). 그래서:

- `body.groups = { "Blender_BASTION" }` / `{ "Blender_LUMI" }`, `body.height = 10`. `body.bounds`는 실제 Blender 정점(높이 10 정규화)과 일치한다(Mesh42 x ±4.603 y 0..10 z -5.351..3.983 / Mesh41 x ±7.345 y 0..10 z -2.540..1.439).
- 앵커 11개는 모두 `limb = "root"`다. 단일 MeshPart에는 부위별 피벗이 없고 `HeroAnim.pose`도 BASTION/LUMI에는 `limb` 테이블을 만들지 않기 때문에, 레이어 파츠 전체가 액터 basis(호버·기울기·roll·squash/stretch·리프트)를 메시와 똑같이 따라간다. `joint`는 실제 신체 지형(턱·주먹·부츠·어깨·날개 손목·발목링)을 기록하는 용도이며, `aura` 앵커의 `joint.z`만 회전축이다.
- **ZOFF**: BlenderAssets는 메시를 중심에 두고 파츠 CFrame을 `+center*scale`로 옮기므로 액터 좌표계의 정점은 `v_raw * (10 / height)`이고, 메시 중심은 원점에서 Z로 -0.6839(Mesh42) / -0.5503(Mesh41) studs 어긋난다. 각 모듈은 중심 기준 프로파일로 파츠를 적고 `P()`에서 `z + ZOFF`, 앵커 `joint.z`에도 같은 보정을 넣는다(그래서 `aura` 회전축이 메시 중심을 지난다).
- 런타임 API는 RUBIT과 동일: `install(model, { meshPart }, scale, base, { skin, stage })` → `apply(st, skin, stage)` → `pose(st, basis, scale, t, moving, punch, pose)` → `clear(st)` → `summary(st)` → `stageForCharge(charge, ult)`. `applyBodyOverrides`는 MeshPart의 `Color`(틴트)·`Transparency`를 저장/적용/복원한다.

## 12. BASTION (돌가온) — `BastionLayers.luau`

스킨 `classic`(청동·황동 + 앰버 룬) / `magma_king`(용암왕: 흑요석·주황 용암 + 금). 진화 4단계:

| 단계 | shoes | cape | weapon | headgear | aura |
|---|---|---|---|---|---|
| Lv.1 | `*_basalt/obsidian_boots` — 턱 밑으로 솟은 현무암 부츠 + 청동 굽테 | `*_bronze/gold_rim_collar` — 어깨선 청동 목걸이·걸쇠 | — | — | — |
| Lv.5 | `*_ember_treads` — 발밑 잿불 트레드 + 뒤꿈치 불씨 | `*_bronze/obsidian_pauldrons` — 아치 + 앞판 + 금테 + 앰버 문장 + 뿔 | `*_rune_gauntlets` — 양 주먹 손목띠·손가락 판금·앰버 룬 | — | — |
| Lv.9 | — | — | — | `*_volcano_cap` — 뒷껍질 화산 정상에 얹은 미니 화구 캡(현무암 2단 + 용암 밴드 + 흘러내리는 용암 + 연기) | `*_ember_wisp` (Lv.9 전용) — 궤도 반경 3.5를 도는 아기 불씨 정령(눈·미소·불꽃 끝) |
| ULT | `*_molten_greaves` | `*_molten_pauldrons` — 높아진 용융 어깨판(3뿔 + 용암 슬래브 + 날개 칼날) | `*_magma_fists` — 주먹 마그마 코어 | `*_eruption_crown` — 용암 분출 왕관(3기둥 + 금테 링 + 불씨) | `*_magma_shield_halo` — 지름 9.3 studs 용암 방패 후광 링(용암 링·현무암 림·금 내륜 + 5개 방패 + 6개 분출 제트) |

`bodyOverrides`(그룹 `Blender_BASTION`): `magma_king` 기본 틴트 `{0.80, 0.66, 0.78}`, classic ULT `{1.0, 0.80, 0.56}`(몸 전체 잿불 글로우), magma_king ULT `{1.0, 0.64, 0.42}`.

파츠 수(실측): `classic` 41 → 103 → 152 → 259, `magma_king` 41 → 103 → 152 → 259.

## 13. LUMI (빛모아) — `LumiLayers.luau`

스킨 `classic`(백아이보리·금 + 하늘빛 리본) / `aurora`(오로라: 라벤더·분홍·금). 진화 4단계:

| 단계 | shoes | cape | weapon | headgear | aura |
|---|---|---|---|---|---|
| Lv.1 | `*_ivory_ankle_rings` — 꼬리 양옆에 떠 있는 아이보리·금 발목링(술 장식) | `*_sky_ribbon_stole`(aurora는 `aurora_ribbon_stole`) — 부리 밑 칼라 + 가슴 별 양옆으로 늘어뜨린 두 자락 | — | — | — |
| Lv.5 | `*_anklet_trails` — 발목링 궤적·별 | `*_stole_streamers` — 어깨에서 양옆으로 펄럭이는 리본 + 뒤 스트리머 | `*_crystal_winged_staff` — 수정 머리 날개 지팡이(손잡이·깃 장식·유리 수정) + `*_wing_tip_sparkles` — 양 날개 끝 반짝이는 깃 | — | — |
| Lv.9 | — | — | — | `*_sun_crescent_crown` (Lv.9 전용) — 이마 띠 + 해 원반 + 초승달 + 광선 3 + 옆 깃 | `*_feather_sprites` (Lv.9 전용) — 머리 주위를 도는 미니 깃털 정령 3 |
| ULT | `*_radiant_anklets` | `*_aurora_wing_trail` — 날개 앞가장자리를 따라 흐르는 오로라 궤적 14 | `*_scepter_radiance` — 지팡이 머리 후광 링 + 별 광선 | `*_sun_moon_crown` — 큰 해 원반 + 8광선 + 초승달 요람 + 옆·위 깃 장식 | `*_mandala_halo` — 어깨 뒤 만다라 휠(z 2.72, 반경 3.9: 사파이어 림·금·시안·스포크 8·꽃잎 6·해) + 아래를 도는 **짙은 사파이어/인디고 대비 링** 22 |

`bodyOverrides`(그룹 `Blender_LUMI`): `aurora` 기본 틴트 `{0.86, 0.80, 1.0}`, classic ULT `{1.0, 0.95, 0.82}`, aurora ULT `{1.0, 0.86, 1.0}`.

파츠 수(실측): `classic` 52 → 96 → 136 → 242, `aurora` 52 → 96 → 136 → 242.

## 14. LUMI ULT 노바 대비 보강 (`SkillVfx.luau` `nova`)

v6의 창백한 시안·흰 깃 노바는 밝은 크림색 법정(`sky1`, Tessera `D8BE9A`) 위에서 묻혔다. 같은 30개 풀 셀 안에서:

- 12개 날개깃 광선을 **밝은 깃 6개(금 `FFE9A8`·시안 `7DE8FF`·민트 `6FE8B0`) + 더 길고 두꺼운 바깥 깃 테두리 6개(딥 사파이어 `1B2BA8` / 로열 인디고 `2E1C8C`)** 교차로 재구성.
- 바깥 충격파 링 8분할 = 딥 사파이어 `1B2BA8`, 안쪽 만다라 링 6분할 = 짙은 청록 `0B6B66`, 코어·빛기둥은 기존 금·시안 유지.
- 크림 법정 대비 WCAG 휘도비: 사파이어 6.0:1, 청록 3.55:1 (기존 창백 `F4FEFF` 1.74:1). RUBIT 초승달·BASTION 용암 팔레트와는 겹치지 않는다.

## 15. SiegeClient·build 배선

- `SiegeClient`는 `HeroLayers`를 한 번 로드한 뒤 `RubitLayers` / `BastionLayers` / `LumiLayers`를 각각 pcall로 선택 로드한다. BASTION/LUMI는 `BlenderCast.install`이 실제 MeshPart(`bodyPart`)를 돌려준 경우에만 `{ bodyPart }`로 레이어를 설치하고, 폴백 기본 모델이면 v6 경로 그대로 둔다. `layerModule`/`layerStage`/`layerPose` 헬퍼가 세 영웅의 설치·단계 전환(`stageForCharge`)·프레임 포즈를 공용 처리한다.
- `build.luau`는 두 모듈을 `ReplicatedStorage`에 포함하고 계약 검증·진화 파츠 증가(`41→103→152→259`, `52→96→136→242`)·LUMI 노바 대비 팔레트를 assert한다.
- `test_v8_layers.luau`가 스키마 유효성·스킨 전환·Lv.1→5→9→ULT 파츠 수·오버라이드 복원·누수 0·접지·회전/부양·노바 대비 팔레트·배선을 검증한다.

## 16. 남은 격차 (v8)

- 레이어는 여전히 Luau 절차적 프리미티브(Block/Ball/Cylinder)이며 Blender UV 텍스처 `.glb` 액세서리는 아니다.
- ULT 파츠 수가 BASTION 259 / LUMI 242로 RUBIT(175)보다 많다 — 실기기 60fps·발열과 Roblox Studio F5 렌더 룩은 미검증.
- 노바 대비 보강의 실제 Roblox Bloom/Neon 표현과 스킨 상점 UI는 범위 밖이다.
