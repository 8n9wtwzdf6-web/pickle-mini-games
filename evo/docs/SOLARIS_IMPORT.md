# Alpha 0.7 Solaris 공개 소스 인계 (2026-12-31)

- 원본: EVO_0.7_Solaris.zip
- 원본 ZIP SHA-256: `004cbbf88082e666ca0259309635985088a222d1433786733f21d6d5e4e45ab5`
- 소스 원본 바이트 그대로 보존: Luau, Python, 셸, README_KO.md, CHECKS.txt.
- 실행에 필요한 Mesh1~53.luau는 포함했다. 생성물인 Solaris.json / Details.json, .rbxl, .blend, .glb, .png 및 원본 ZIP 자체는 공개 저장소에서 제외했다.
- 깃발 공성전과 Solaris는 각각 독립 프로젝트이다. 통합 경기·랭크·실제 모바일/멀티플레이 검증은 별도 작업이다.

## 재현
```sh
cd evo/solaris
lune run build.luau
lune run scene.luau
lune run meshcheck.luau
lune run smoke.luau
luau tests.luau
lune run artcheck.luau
```

Lune 0.11.2와 Luau CLI가 필요하다. 생성된 EVO_Alpha_0.7.rbxl을 Roblox Studio로 열고 F5(Play)로 실행한다. scene.luau가 제외된 장면 JSON을 생성한다. Blender 원본/렌더/GLB 검증은 별도 원본 패키지를 복원한 뒤 README_KO.md를 따른다.

## 검증 범위
이번 반영에서 원본 ZIP CRC, 추출 파일 원본 바이트 일치, Python 구문 및 53개 내장 메시 JSON의 배열·인덱스 범위를 확인했다. 기존 CHECKS.txt는 원본의 이전 모의 테스트 기록이다. 이번 환경에는 Lune 및 Luau CLI가 없어 새 빌드·모의 게임 테스트를 재실행하지 않았으며 Roblox Studio 실기기 테스트 역시 미실행 상태이다.
