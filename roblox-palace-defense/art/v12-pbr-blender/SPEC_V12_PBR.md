# V12 PBR 에셋 스펙 — 노트북 블렌더 5.3 → Roblox / 웹

확정 시안: `downloads/palace-v12-battle-concept.png`, `downloads/palace-v12-hero-portrait-concept.png`
작성: 다둥이보안관 (V12 리얼 PBR 그래픽 전환)

이 문서대로 만들면 **로블록스 Studio**(SurfaceAppearance + MeshPart)와 **웹판**(`palace-world/assets/models/*.glb`, GLTFLoader)에 같은 파일을 그대로 쓸 수 있습니다.

---

## 0. 한눈에 보는 규격

| 구분 | 삼각형(tris) | 텍스처 | 파일 | 비고 |
|---|---|---|---|---|
| 영웅(위인) 1인 | **10,000 ~ 15,000** | Albedo/Normal/Roughness/Metallic 각 **2048²** | `hero_이름.glb` | 눈·손·무기 포함, 리깅 선택 |
| 잡몹(역병 좀비) | **3,000 ~ 5,000** | 4종 각 **1024²** | `zombie_역병.glb` | 3종 변형은 텍스처만 교체 |
| 건물(근정전·광화문·행각) | **12,000 ~ 20,000** | 4종 각 **2048²** | `bldg_근정전.glb` | 지붕·기둥·단청 분리 금지(재질 4개 이내) |
| 소품(화로·초롱·기와·석등) | **500 ~ 2,000** | 4종 각 **512²** | `prop_화로.glb` | 인스턴스로 복제해 쓴다 |
| 지형/담장 | **2,000 이하** | 4종 각 **1024²** | `env_담장.glb` | 모듈 1개를 이어 붙인다 |

- **단위**: 1 Blender unit = 1 m (씬 Unit Scale 1.0). 로블록스 스터드 환산은 1 m ≈ 3.13 studs이므로, 로블록스에서 3.13배로 키우지 말고 **GLB 를 그대로 임포트한 뒤 `Scale` 로 3.13 을 준다**(아래 5장).
- **좌표**: 웹은 +Y 위, -Z 앞. Blender 내보내기에서 `+Y Up` 을 반드시 체크한다.
- **원점(pivot)**: 캐릭터는 **발바닥 중앙(0,0,0)**, 건물은 **1층 바닥 중앙**, 소품은 **바닥 중앙**. 로블록스에서 `PivotTo` 로 바닥에 붙이므로 원점이 틀어지면 땅에 박히거나 뜬다.
- **회전**: 정면은 **-Z**(웹) / 임포트 후 로블록스에서는 `-Z` 가 앞. 좌우 대칭은 X축.

---

## 1. 시안에서 반드시 살릴 요소 (체크리스트)

### 위인 — 이순신 (대표 무장, `hero_yisunsin.glb`)
- [ ] **붉은 두정갑**: 짙은 홍색(絳紅) 가죽·비단 위에 **금박 징(studs)** 이 규칙적으로 박힌 갑옷. 징은 노멀맵으로도 표현하되, 실루엣이 보이는 어깨·가슴 8~12개는 실제 지오메트리로.
- [ ] **모피 귀달이**: 투구 좌우로 늘어지는 담갈색 모피. 알파 카드 대신 **굵은 스트랜드 12~16가닥**을 지오메트리로(가까이서 볼 때 카드 티가 나지 않게).
- [ ] **흑철 용무늬 투구**: 검은 철 투구 정면에 **금빛 용 문양**(양각). 문양은 노멀+러프니스로 빛이 흐르게.
- [ ] **붉은 상모**: 정수리 붉은 털술. 6~10장의 얇은 판 + 알파.
- [ ] 얼굴: 40~50대, 깊은 주름, 짙은 수염. 눈은 별도 재질(작은 발광 없음).
- [ ] 무기: 장검 1자루(칼날 metallic 0.9 / roughness 0.25), 손에 쥔 상태.

### 잡몹 — 역병 좀비 (`zombie_plague.glb`)
- [ ] 창백한 회록 피부, **썩은 상처(roughness 0.85, subsurface 없음)**, 찢긴 누더기.
- [ ] 눈은 **약한 황록 발광**(Emissive 0.35) — 밤 전장에서 실루엣이 읽히게.
- [ ] 3종 변형: `A`(맨몸·빠름), `B`(갑옷 조각·느림), `C`(큰 체형·보스급 아님).
- [ ] 같은 메시에 텍스처만 3벌(1024²) → 드로우콜 절약.

### 배경 — 근정전·광화문
- [ ] **단청**: 청록 바탕 + 주홍·황금 문양. 지붕 아래 도리·평고대에만 사용(면적 대비 텍셀 확보).
- [ ] **기와**: 검푸른 기와 골, 용마루 양 끝 취두. 골은 노멀맵으로, 용마루는 지오메트리로.
- [ ] **석재**: 화강암 박석·계단·난간. 거칠기 0.85~0.95, 금속성 0.
- [ ] 처마 밑 어둠이 깊어야 횃불 빛이 살아난다. **ambient occlusion 을 Albedo 에 굽지 말고** Roughness 맵의 어두운 부분으로 힌트만 준다(로블록스는 별도 AO 슬롯이 없다).

---

## 2. 텍스처 규격

| 맵 | 포맷 | 색공간 | 설명 |
|---|---|---|---|
| **Albedo** (Color) | PNG → glTF 내장 | **sRGB** | 금속 부분은 밝기만, 색은 중성. AO 그라데이션 금지(과하면 죽는다) |
| **Normal** | PNG (DirectX 아님, **OpenGL +Y**) | Linear | 강도 1.0 기준. Blender 내보내기 기본값 그대로 |
| **Roughness** | PNG **그레이스케일** | Linear | 금속 0.15~0.35 / 가죽 0.55~0.7 / 천 0.8~0.9 / 석재 0.85~0.95 |
| **Metallic** | PNG **그레이스케일** | Linear | 금박·칼날 1.0, 나머지 0. 금속이 아닌 곳은 반드시 0 |

- **ORM 패킹 금지**: Roblox `SurfaceAppearance` 는 맵을 따로 받는다. 웹 three.js 도 `metalnessMap`/`roughnessMap` 을 따로 읽으므로 **분리 저장**이 안전하다.
- **텍스처 이름 규칙**: `<에셋>_<부위>_Albedo.png`, `_Normal.png`, `_Roughness.png`, `_Metallic.png`
  예: `yisunsin_armor_Albedo.png`
- **UV**: 0~1 안에 겹침 없이(라이트맵 불필요). 텍셀 밀도는 얼굴·가슴 512 px/m 이상, 등·안쪽 128 px/m 허용.
- **압축**: 내보낼 때 `Image Format: Automatic`, 품질 손실이 싫으면 PNG. 로블록스 업로드 후 자동 압축된다.

---

## 3. 블렌더 5.3 작업 순서

1. **씬 준비**
   - `Scene Properties > Units > Unit Scale = 1.0`, Length = Meters.
   - 컬렉션: `EXPORT_HERO`, `EXPORT_BLDG`, `EXPORT_PROP` — 내보낼 것만 컬렉션에 넣는다.
2. **모델링**
   - 캐릭터는 A-포즈(팔 45°). 로블록스에서 리깅하지 않고 통짜 메시로 쓸 경우 **정지 자세**로.
   - 리깅한다면 `Armature` 이름 `Rig`, 본 이름은 `Root/Hips/Spine/Chest/Neck/Head/UpperArm.L/...` (Roblox Humanoid 호환).
   - 삼각형 수는 `Statistics` 패널의 `Tris` 로 확인. 목표치의 80%에서 멈추고 노멀맵으로 디테일을 옮긴다.
3. **UV**
   - `Smart UV Project`(angle 66°, island margin 0.003) 후 손으로 얼굴·무기 정렬.
4. **베이킹 말고 직접 페인트**
   - Blender 5.3 의 `Texture Paint` + `Bake` 는 하이폴리에서 노멀만 굽는다.
   - Roughness/Metallic 은 **Shader 의 값이 아니라 이미지로** 저장해야 glTF 에 실린다.
5. **재질**
   - `Principled BSDF` 하나에 `Base Color ← Albedo`, `Roughness ← Roughness`, `Metallic ← Metallic`, `Normal ← Normal Map`.
   - 재질 이름은 `M_<에셋>_<부위>` (예: `M_yisunsin_armor`). **재질 4개 이하**로 묶는다(로블록스 드로우콜).
6. **내보내기 (glTF 2.0)**
   ```
   File > Export > glTF 2.0 (.glb)
     Format: glTF Binary (.glb)
     Include: Selected Objects  ☑  (Apply Modifiers ☑)
     Transform: +Y Up ☑ , Apply Modifiers ☑
     Data: Normals ☑ , Tangents ☑ , Materials ☑ , Images: Automatic
     Compression: Draco ✗  (로블록스/three 둘 다 지원하지만 이번엔 끈다)
   ```
   - 파일명: `hero_yisunsin.glb`, `zombie_plague_a.glb`, `bldg_geunjeongjeon.glb`, `prop_brazier.glb`
7. **검증**
   - Blender 에서 다시 임포트해 삼각형 수·재질 수·텍스처 4장을 확인.
   - `gltf-transform inspect` 또는 https://gltf-viewer.donmccurdy.com 에서 PBR 이 보이는지 확인.

---

## 4. 로블록스 반영 (Studio)

1. `Asset Manager > Meshes` 로 `.glb` 임포트 → `MeshPart` 가 생긴다.
2. 파트 이름을 아래 **매핑 이름**과 똑같이 짓는다. `07_PbrLighting` 이 이름으로 `SurfaceAppearance` 를 붙인다.
   - `Hero_YiSunSin`, `Zombie_Plague_A/B/C`, `Bldg_Geunjeongjeon`, `Bldg_Gwanghwamun`, `Prop_Brazier`
3. 텍스처 4장을 Roblox 에 업로드(`Creator Dashboard > Development Items > Images`)하고 ID 를 얻는다.
4. `ReplicatedStorage/PalaceShared.lua` 의 `PBR.SURFACE` 에 채운다.
   ```lua
   PBR.SURFACE["Hero_YiSunSin"] = {
       colorMap = "rbxassetid://0000000001",
       normalMap = "rbxassetid://0000000002",
       roughnessMap = "rbxassetid://0000000003",
       metalnessMap = "rbxassetid://0000000004",
   }
   ```
5. **스케일**: 임포트한 MeshPart 는 보통 매우 작다. `Size` 를 직접 만지지 말고 **`Model` 로 감싼 뒤 `Scale` 3.13** (1 m → 3.13 studs). 원점이 발바닥이면 바닥에 정확히 붙는다.
6. **충돌**: 건물은 `CollisionFidelity = Hull`(계단은 `Precise`), 캐릭터는 `Box`. `CanTouch/CanQuery` 는 캐릭터만 켠다.
7. **그림자**: 캐릭터·건물 `CastShadow = true`, 소품 `false`(성능). 횃불 PointLight 는 `Shadows = false`.
8. **LOD**: 로블록스는 자동 LOD 를 쓰지만, 20k 초과 메시는 `RenderFidelity = Automatic` 으로 두고 **삼각형 예산을 지키는 것이 우선**이다.

---

## 5. 웹 반영 (palace-world)

1. GLB 를 `palace-world/assets/models/` 에 넣는다.
2. `palace-world/assets/models/manifest.json` 에 추가한다.
   ```json
   { "models": [ { "url": "assets/models/hero_yisunsin.glb", "place": true,
                   "x": 0, "y": 0, "z": 900, "scale": 1, "rotY": 0 } ] }
   ```
3. 페이지가 뜨면 `GLTFLoader`(ESM 동적 import)가 읽어 `world` 그룹에 붙인다. `GAME.models()` 로 로드 목록을 확인할 수 있다.
   - 웹 3D 씬 좌표: 1 unit = 1 m, 정문 `z ≈ 1000`, 광장 `z ≈ 600`, 정전 `z ≈ -190`.
   - 웹은 +Y up 이므로 Blender 에서 `+Y Up` 으로 내보낸 그대로가 맞는다.
4. 성능: 웹은 모바일 사파리 기준 **총 3MB 이하**, 동시 표시 60k tris 이하를 권장. 히어로 1 + 건물 2 + 소품 4 정도가 한 화면 예산이다.

---

## 6. 파일·커밋 규칙

```
roblox-palace-defense/art/v12-pbr-blender/
  SPEC_V12_PBR.md            ← 이 문서
  hero_yisunsin.glb
  hero_yisunsin_Albedo.png   Normal / Roughness / Metallic
  bldg_geunjeongjeon.glb ...
  preview/                   ← Blender 뷰포트 캡처 3장(앞/측/뒤)
palace-world/assets/models/
  manifest.json              ← 웹 로더가 읽는 목록
  hero_yisunsin.glb          ← 위와 같은 파일(복사)
```

커밋 메시지: `feat(palace-v12): <에셋> PBR glb + 4맵 (tris N, tex 2048)`

---

## 7. 자주 나는 실수

| 증상 | 원인 | 해결 |
|---|---|---|
| 로블록스에서 새까맣다 | Metallic=1 인데 Roughness 가 0.05 | 금속은 roughness 0.2~0.35, 비금속 metallic 0 |
| 금빛이 안 보인다 | EnvironmentDiffuseScale 낮음 + 환경맵 없음 | `Lighting.EnvironmentDiffuseScale ≥ 0.5`, V12 조명 스크립트 사용 |
| 발이 땅에 박힌다 | 원점이 모델 중앙 | 발바닥 중앙으로 원점 이동 후 재내보내기 |
| 텍스처가 늘어난다 | UV 없이 Smart Project 만 | 얼굴·무기 수동 정렬, margin 0.003 |
| 웹에서 404 | manifest 경로 오타 | `assets/models/` 기준 상대경로 확인 |
| 너무 밝다/어둡다 | Albedo 에 AO·그림자 구움 | Albedo 는 순수 색만, 음영은 조명이 만든다 |
