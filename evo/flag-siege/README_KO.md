# EVO Alpha 0.5 · 깃발 공성전 테스트

**파일**: EVO_Alpha_0.5_FlagSiege.rbxl  
**실행**: PC Roblox Studio → File → Open from File → F5 → 화면에서 영웅 선택.  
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

## 개발자 빌드·검증

Lune 0.11.2에서 수행했습니다.

```sh
lune run build
lune run test_siege
lune run test_transport
lune run test_mobile
lune run test_solaris_fx
lune run test_blender_assets
```

`CHECKS.txt`: place 재개방·Luau 컴파일·경기 규칙 14건(튜닝 고정값·순수 봇 3대3 포함)·실제 빌드에 포함된 서버/클라이언트 코드의 PC 및 터치 모의 연결, 모바일/보안 감사 회귀 73건, Solaris 0.7 시각 효과 35건, 블렌더 영웅·지형 자산 58건 결과. Roblox Studio 플레이 및 실기기에서 직접 실행한 기록은 아닙니다.

### Studio에서 추가로 할 확인
1. PC F5를 누르고 루빗 선택. 캐릭터가 정상 표시되는지, 지연 없이 이동하는지, 깃발 중앙의 메시와 배너가 보이는지 확인.
2. 돌가온·빛모아 선택 → 출력 창에 `[EVO] BASTION Blender mesh ready`, `[EVO] LUMI Blender mesh ready`, `[EVO] Blender terrain ready: 36 placements` 로그가 뜨고, 두 영웅이 기본 도형이 아닌 블렌더 메시(바위 골렘·빛새)로 보이는지, 크기·발 위치·머리 위 이름표 높이가 자연스러운지 확인. `[EVO | MESH]` 경고가 뜨면 기본 도형으로 대체된 것입니다.
3. 북쪽 배경의 부유 암벽·나무섬·공중도시·수정과 좌우 끝 수정·풀숲이 코트·깃발·폭포를 가리지 않는지, 프레임이 떨어지지 않는지 확인.
2. Server & Clients에서 2~6개 세션으로 양 팀에 넣고, 한 명이 중앙에 있을 때 다른 팀이 들어가면 점령이 멈추는지 확인.
3. 보호막 해제 20초 동안 기지 근처에서 F로 공격해 떠오르는 데미지와 결과창 수치를 대조. 보호막이 돌아온 후 기지 피해가 증가하지 않는지 확인.
4. Device Simulator에서 가로 전화기 화면. 왼손 이동+오른손 공격 동시 입력, 6초 점령·20초 보호막 타이머 가독성, 버튼이 체력이나 깃발을 가리지 않는지 확인.
5. 네트워크 지연과 실제 기기 성능을 측정한 뒤 공개 여부를 판단. 랭크는 서버 간 매칭·이탈 처리·영속 기록이 테스트되기 전에는 안 켭니다.

### 블렌더 자산 코드 메모 (아이폰 실기기 미검증)
- `src/BlenderAssets.luau`: Solaris 형식 메시(`[팔레트, 정점, 삼각형+재질]`)를 검증·측정하고 `EditableMesh`로 구워 MeshPart를 만듭니다. 정적 베이크(`CreateDataModelContentAsync`) → 고정 크기(`CreateEditableMeshAsync(FixedSize=true)`) → Solaris식 `CreateMeshPartAsync` 순서로 시도하고, 중간에 만든 `EditableMesh`는 만들자마자 `Destroy()`합니다(마지막 경로만 유지). 실패하면 `nil, 이유`를 돌려줍니다.
- `src/BlenderCast.luau`: 역할→메시 번호(BASTION=42 TERRAGON, LUMI=41 LUMION, 높이 10스터드 정규화)를 정의하고 `A.actor` 모델에 메시를 설치·기본 부품 제거(PrimaryPart·ShadowAura 유지).
- `src/BlenderTerrain.luau`: Solaris `Arena.details()` 52행 + 재배치 15행(순수 `plan()`), 6종 메시를 1회씩 구워 36개 `MeshPart`를 `:Clone()` 배치.
- `src/blender/Mesh41·42·48~53.luau`: `evo/solaris/src/`에서 바이트 그대로 복사한 8개 데이터 모듈(빌드 시 `ReplicatedStorage.BlenderMeshes`에 포함).
