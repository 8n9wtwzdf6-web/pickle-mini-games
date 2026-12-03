# V12 PBR 모델 폴더

노트북 블렌더 5.3에서 만든 `.glb` 를 이 폴더에 넣으면 웹판이 자동으로 읽습니다.
스펙은 `roblox-palace-defense/art/v12-pbr-blender/SPEC_V12_PBR.md` 를 보세요.

## 사용법

1. `hero_yisunsin.glb` 같은 파일을 이 폴더에 복사합니다. (권장 1~3MB, 10k~15k tris)
2. `manifest.json` 의 `models` 배열에 한 줄 추가합니다.

```json
{
  "models": [
    { "url": "assets/models/hero_yisunsin.glb", "place": false }
  ]
}
```

- `place: false` — 파싱만 하고 `GAME.models()` 에 등록합니다. (개발 확인용)
- `place: true` — 씬에 배치합니다. `x`, `y`, `z`, `scale`, `rotY` 로 위치를 정합니다.
  좌표계는 웹 3D 씬과 같습니다(1유닛 = 1m, 정문 z≈1000, 정전 z≈-190).

## 지금 상태

`models` 가 비어 있으므로 아무 것도 내려받지 않습니다(404 없음). GLTFLoader 는
jsdelivr 의 three@0.160.0 ESM 을 동적 import 로 불러오며, 첫 호출 때만 네트워크를 씁니다.
