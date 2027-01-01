# EVO | 깃발 공성전 개발 인계

EVO는 Roblox용 3대3 팀 대전 프로토타입입니다. 중앙 깃발을 6초 점령하면 상대 코어가 20초간 열립니다. 제한 시간 6분 안에 상대 코어를 파괴하거나 더 높은 코어 체력으로 승리하는 것이 목표입니다.

## 어느 버전에서 작업하나요?

| 버전 | 용도 |
| --- | --- |
| Alpha 0.5 Flag Siege | 개발 기준. 3대3, 서버가 깃발·코어·피해 판정, 빈 슬롯을 봇으로 채움. |
| Alpha 0.4 / 0.4.1 | 보존용 이전 테스트 이력. 루빗과 솔라리온, 이전 에너지 득점 방식. |
| Alpha 0.6 / 0.7 Solaris | 그래픽 참고용 별도 빌드. 0.7 소스는 [solaris/](solaris/)에 있으며, 3/10분 득점 링·보스 모드로 깃발 공성전을 대체하지 않음. |

## 시작하기

[Lune](https://lune-org.github.io/docs/) 0.11.2로 확인했습니다. 저장소 루트에서:

```sh
cd evo/flag-siege
lune run build
lune run test_siege
lune run test_transport
```

생성된 `EVO_Alpha_0.5_FlagSiege.rbxl`을 PC Roblox Studio에서 열어 F5로 1인 테스트합니다. 다중 클라이언트는 `Test → Server & Clients`에서 2~6명으로 시작합니다. 첫 플레이 때 깃발이 경합 중 멈추는지, 기지 피해가 보호막이 열린 동안에만 들어가는지 확인하세요. [자세한 실행·테스트 절차](flag-siege/README_KO.md)

자동 규칙 테스트와 PC·터치 모의 연동은 Studio 다중 플레이나 실기기 테스트가 아닙니다. 서버 간 매칭·랭크·저장·장비 시스템은 미구현입니다.

## Solaris 0.7 독립 빌드

`cd evo/solaris` 후 `lune run build.luau`로 장소 파일을 재생성합니다. [원본 실행 가이드](solaris/README_KO.md) · [반영 및 검증 범위](docs/SOLARIS_IMPORT.md) · [종합 인수인계](docs/EVO_피클_인수인계.md).

## 아트 바이블

2026-12-31 아트 바이블 이미지 17장에서 정리한 맵 6단계 시간대·보스 3종·야생 몹 4종·영웅 로스터 10종·UI 8종과 MVP→출시 로드맵은 [docs/ART_BIBLE.md](docs/ART_BIBLE.md)에 있습니다.

이 공개 인계에는 기획·소스(필수 내장 메시 데이터 포함)·빌드 및 테스트 코드만 포함합니다. Blender 원본, GLB, 렌더 이미지, ZIP, 사전 빌드 파일은 별도 보존합니다.
