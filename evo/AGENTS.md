# EVO 작업 인계 | Pickle 및 협업 에이전트

- `flag-siege/src/Siege.luau`: 경기 규칙, 시간, 피해, 깃발과 코어 상태의 단일 원천.
- `flag-siege/src/SiegeServer.luau`: 플레이어 슬롯, 입력 검증 및 경기 상태 배포.
- `flag-siege/src/SiegeClient.luau`: PC·터치 입력, HUD, 카메라 및 표시. 피해·승패는 확정하지 않음.
- `flag-siege/src/Arena.luau`, `flag-siege/build.luau`: 전장·플레이스 생성. 루빗의 Blender 파생 메시 데이터는 `src/RubitMeshData.luau`에 있으며 메시 실패 시 기본 모델로 대체.
- `flag-siege/test_siege.luau`, `flag-siege/test_transport.luau`: 규칙 회귀와 빌드에 포함된 서버·클라이언트 모의 연결 테스트.

## 작업 순서

1. 변경 전후 빌드 및 두 테스트를 실행하고, 모의 테스트와 실제 Studio 검증을 구분해 기록한다.
2. Solaris 작업을 맡으면 깃발 공성전의 맵 충돌, 깃발 위치, 코어 위치, 6초/20초 규칙은 보존한다. 득점 링·보스·마지막 2배 등 Solaris 규칙을 복사하지 않는다. 장식부터 작은 구간에 적용하고 실제 모바일 화면에서 확인한다.
3. 장비는 검토 중이다. 구현으로 기록하지 않는다. 랭크나 영구 강화는 이 테스트 범위에 넣지 않는다.
4. 다른 게임과 main 브랜치를 변경하지 않는다. 실제 Studio 테스트, 실기기 결과, 아직 미확인인 항목을 보고서에서 분리한다.
