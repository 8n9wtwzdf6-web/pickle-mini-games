# 자동 우편함 (`watcher.py`) 사용법

## 동작 흐름
1. 피클(폰)이 GitHub `ai-team-hub/queue/<id>.json` 요청 파일을 올림
2. 항상 켜져 있는 노트북의 `watcher.py`가 20초마다 자동 감지
3. 키가 있는 에이전트(ChatGPT · Gemini · Claude)끼리 `초안 → 교차 검토 → 수정 → 최종 통합` 자동 실행
4. 결과는 노트북 `results/<id>.md`에 저장 (+ `GITHUB_TOKEN`이 있으면 GitHub `ai-team-hub/results/<id>.md`에도 자동 업로드)

## 노트북 실행 (PowerShell)
```powershell
Invoke-WebRequest "https://raw.githubusercontent.com/8n9wtwzdf6-web/pickle-mini-games/ai-team-hub-20261223-1935/ai-team-hub/watcher.py" -OutFile "C:\Users\N7-K4\Shared\AI-Team-20261223-192818\watcher.py"
cd C:\Users\N7-K4\Shared\AI-Team-20261223-192818
$env:GEMINI_API_KEY="새_GEMINI_키"
# 나중에 충전 후 추가:
# $env:OPENAI_API_KEY="OPENAI_키"
# $env:ANTHROPIC_API_KEY="CLAUDE_키"
# GitHub 결과 자동 업로드까지 원할 때:
# $env:GITHUB_TOKEN="repo_권한_토큰"
.venv\Scripts\python watcher.py
```

- 기본은 `run_cap_usd: 0.20`, `day_cap_usd: 0.75` 예산 예약 상한이 적용됩니다.
- `mode: "mock"` 요청은 외부 API 호출 없이 0원으로 파이프라인 전체를 검증합니다.
- 비밀값(`sk-`, `AIza`, `ghp_`, `github_pat_`, 개인키) 의심 문자열은 전송·저장 전에 자동 차단됩니다.
