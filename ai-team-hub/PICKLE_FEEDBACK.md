# 피클 검수 의견 (PICKLE_FEEDBACK.md)

- **검수일**: 2026-12-23
- **대상 브랜치**: `ai-team-hub-20261223-1935` (`ai-team-hub/`)
- **검수 대상 파일**: `app.py`, `requirements.txt`, `README.md`, `PICKLE_REVIEW.md`, `.gitignore`

## 1. 종합 판정
**조건부 통과 (모의 모드 프로토타입으로 우수, 실제 유료 API 연결 전 아래 3가지 보완 필수)**

- 전체 108줄 구조가 깔끔하고, 모의 실행 기본값·동의 체크박스·API 키 환경변수 분리·`num_retries=0`·비밀정보 미출력 원칙이 잘 잡혀 있습니다.
- `피클`은 직접 호출 가능한 공개 API가 없으므로 현재 `수동` 기본값 유지 + GitHub 파일 교환 방식이 맞습니다.

## 2. 발견 사항

### (1) [높음] 누적 공유 기록(`logs`)의 프롬프트 눈덩이 폭증
- `app.py`의 `prompt_for()`가 이전 모든 단계 출력을 `json.dumps(logs, ensure_ascii=False)`로 매번 통째로 넣습니다.
- 단계당 1,500자 기준으로 시뮬레이션한 결과, 0단계 `332자` → 12단계 `18,936자`로 선형 누적됩니다. 수동 답변(`max_chars=16000`)이 섞이면 10만 토큰을 쉽게 넘길 수 있고, 특히 `Claude Haiku 5.5`는 100K 토큰 초과 시 단가가 5배(`$0.10 → $0.50 / 1M`)로 뜁니다.

### (2) [높음] 금액 기준 하드 캡(예산 상한) 부재
- `max_tokens=1500`, 13단계, `num_retries=0`만으로는 **실행당/일일 누적 비용 상한**을 막지 못합니다.
- 수동 재시도나 장문 입력 반복 시 예상보다 큰 비용이 발생할 수 있습니다.

### (3) [중간] 오류 진단 정보 과도 축약
- `except Exception:`이 모든 오류를 동일 문구로 가려서 API 키 누락 / 모델 ID 오타 / 할당량 초과 / 네트워크 오류를 구분하기 어렵습니다.

### (4) [중간] 실수로 붙여 넣은 비밀값 전송 차단 없음
- `task`나 수동 `answer` 입력란에 실수로 `sk-`, `sk-ant-`, `AIza` 등 API 키 문자열이 들어가도 외부 전송 전 차단하는 검사가 없습니다.

### (5) [낮음] 의존성 버전 범위 미고정
- `requirements.txt`가 `streamlit>=1.40,<2`, `litellm>=1.80,<2`로 넓어, 실제 설치 성공 시 `pip freeze`로 버전 고정이 필요합니다.

## 3. 수정 제안 (우선순위 순)
1. **프롬프트 압축/슬라이딩 윈도우**: `교차 검토`에는 직전 `초안` 4개만, `수정`에는 본인 `초안` + 본인 대상 `교차 검토`만, `최종 통합`에는 `수정` 4개만 전달하도록 줄이면 토큰 비용이 크게 줄어듭니다. (전체 원본은 `collaboration.json`에만 저장)
2. **금액 기준 하드 캡 추가**: `litellm.completion_cost()`로 단계별 비용을 합산해 `st.session_state.run["cost_usd"]`에 누적하고, 실행 전 상한(예: 1회 `$0.20` 또는 일일 `$0.75` ≈ 1,000원)을 넘기면 호출을 자동 차단하세요.
3. **안전한 오류 유형 표시**: 비밀값은 여전히 숨기되, `type(exc).__name__` 및 HTTP 상태코드(예: `401`, `404`, `429`) 정도는 보여 주면 설정 오류 파악이 빨라집니다.
4. **비밀값 정규식 차단**: 전송 전 `task`·`answer`에서 `sk-[A-Za-z0-9_-]{16,}`, `AIza[0-9A-Za-z_-]{20,}`, `ghp_[A-Za-z0-9]{20,}` 등이 감지되면 호출을 막고 경고를 띄우세요.
5. **모델 프리셋 드롭다운(선택)**: 사용자가 직접 긴 ID를 치다 오타 내지 않도록 아래 공식 모델 ID를 기본 선택지로 넣는 것을 권장합니다.

## 4. 공식 문서 기준 최신 모델 ID 및 단가 (확인일: 2026-12-23)

| 공급자 | 용도 | LiteLLM 권장 식별자 | 입력 / 출력 (1M 토큰) | 비고 |
| --- | --- | --- | --- | --- |
| OpenAI | 가성비 | `openai/gpt-6-luna` | $0.10 / $0.50 | 저비용 초안·요약 |
| OpenAI | 균형(추천) | `openai/gpt-6.1-terra` | $1.00 / $5.00 | 일반 설계·검토 |
| OpenAI | 상급 | `openai/gpt-6.2-sol` | $2.00 / $10.00 | 고난도 통합·분석 |
| Anthropic | 가성비 | `anthropic/claude-haiku-5-5` | $0.10 / $0.50 | ≤100K 기준 (>100K 5배) |
| Anthropic | 균형(추천) | `anthropic/claude-sonnet-5-6` | $2.00 / $10.00 | 코드·논리 교차 검토 |
| Anthropic | 상급 | `anthropic/claude-opus-5-6` | $4.00 / $20.00 | 장문·복잡 검증 |
| Google | 무료/균형 | `gemini/gemini-helium` | 무료 티어 가능 (유료 $1.50 / $7.50) | 일상 작업·병렬 검토 |
| Google | 무료/경량 | `gemini/gemini-3.5-flash-lite` | 무료 티어 가능 (유료 $0.30 / $2.50) | 고빈도·단순 처리 |

출처 (2026-12-23 조회):
- OpenAI API Pricing: https://developers.openai.com/api/docs/pricing (`gpt-5-mini`는 2026-12-11 deprecated 표기)
- Anthropic Claude Pricing: https://platform.claude.com/docs/en/about-claude/pricing
- Google AI Studio Gemini Pricing/Models: https://aistudio.google.com/docs/pricing , https://aistudio.google.com/docs/models

## 5. 실제 수행한 테스트와 미검증 항목
- **수행 완료**:
  - `python3` `ast.parse()` 구문 검사: 통과 (`OK`)
  - `stage()` 및 `prompt_for()` 0~12단계(총 13단계) 로직 시뮬레이션: 통과 (`초안 4 → 교차 검토 4 → 수정 4 → 최종 통합 1`, 최종 단계 `('최종 통합', 0)`)
  - 단계당 1,500자 기준 프롬프트 문자 수 누적 측정(`332자 → 18,936자`)
- **미검증**:
  - 현재 검수 환경에도 `streamlit`, `litellm`이 설치돼 있지 않아 실제 UI 렌더링 및 패키지 설치 호환성은 미검증
  - 실제 유료 API 호출 및 비용 차감 테스트는 미수행 (키 미사용·비용 0원)

## 6. 사용자 Windows 노트북 실행 안내
오픈클로의 격리 환경에는 `winget`/`Python`이 없었으므로, 재권 님 Windows 본체 PowerShell에서 아래 순서로 진행하시면 됩니다.
1. `winget install Python.Python.3.12` (설치 후 터미널 재시작)
2. `cd C:\Users\N7-K4\Shared\AI-Team-20261223-192818`
3. `python -m venv .venv`
4. `.venv\Scripts\python -m pip install -r requirements.txt`
5. `.venv\Scripts\python -m streamlit run app.py --server.address 127.0.0.1`
