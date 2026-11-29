# 정문 지붕 — Roblox Studio 테스트 배치

`Palace-Gate-Roof-Opt.glb`는 Blender에서 원본 214개를 재질별 메시 5개로 통합한 파일입니다. GLB 원점은 두 지붕을 함께 배치하는 기준점입니다. 용마루·기와 골의 Slate 메시만 삼각형 수를 줄였으며, 메시마다 10,000개 이하입니다.

1. `PalaceDefense-V2.rbxlx`의 **로컬 테스트 복사본**을 Studio에서 열고, Play를 멈춘 상태에서 GLB를 3D Import로 가져옵니다. 재질을 분리한 5개 메시를 유지하세요.
2. 임포트한 메시를 하나의 `Model`로 묶고 이름을 `GateRoof`로 지정하세요. 모델 Pivot이 GLB 원점에 있는지 확인하세요. 폭은 약 114 studs, 수직 축은 Y, 두 지붕은 같은 중심선에 있어야 합니다. 모델을 `ReplicatedStorage` 바로 아래로 옮기세요.
3. Play 중 `Workspace > PalaceWorld > Zone_Gate > GateRoof`가 `(0, 55, 470)`에 배치되는지 확인하세요. 원본 2층 지붕과 겹치지 않는지, 정문 기둥 위에 앉는지, 협문 지붕이 그대로인지 확인합니다. `GateRoof`가 없거나 사용할 수 없으면 경고와 함께 기존 지붕이 생성됩니다.
4. StreamingEnabled를 사용하므로 저사양 모바일에서 정문에 접근했을 때 모델이 보이는지, 건설·자원 채집이 계속 되는지 확인하세요. Roblox 자산 권한 및 실제 프레임 개선은 이 저장소의 GLB나 헤드리스 테스트만으로 검증되지 않습니다.

재생성: Blender에서 `tools/optimize_gate_roof.py -- INPUT.glb OUTPUT.glb`를 백그라운드 실행합니다. 입력 원본은 `hermes/palace-blender-pickle` 브랜치의 같은 아트 폴더에 있습니다.
