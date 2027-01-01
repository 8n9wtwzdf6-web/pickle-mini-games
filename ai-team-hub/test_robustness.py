"""Offline tests for graceful degradation + transient retry/fallback.

Covers:
- HTTP 503/429/Timeout/Empty response → transient classification
- retry with backoff (2s → 5s), succeeding on a later attempt without skip
- Gemini fallback model chain (GEMINI_FALLBACK_MODELS) when primary keeps failing 503
- clean [건너뜀: ...] (ok_partial) only after all retries + fallbacks fail
- NO retry for 401/403/BudgetBlocked/secret blocks
- dashboard badge/section compatibility

Run: python3 -m unittest test_safety.py test_robustness.py  (no paid API calls, no network)
"""
import os
import pathlib
import sys
import unittest
from unittest import mock

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))

import dashboard  # noqa: E402
import watcher  # noqa: E402

HERE = pathlib.Path(__file__).resolve().parent

DEFAULT_FALLBACKS = "gemini/gemini-2.5-flash,gemini/gemini-2.0-flash"


class ProviderHTTPError(Exception):
    """litellm APIError 와 비슷한 모양: status_code 속성 보유."""

    def __init__(self, status):
        super().__init__(f"provider returned error {status}")
        self.status_code = status


class Timeout(Exception):
    pass


class APIConnectionError(Exception):
    pass


class AuthenticationError(Exception):
    def __init__(self):
        super().__init__("bad key")
        self.status_code = 401


class FakeLLM:
    """call_model 대체: 에이전트/모델별로 지정한 예외를 던지거나 정상 텍스트를 반환한다."""

    def __init__(self, fail_map=None, secret_for=None):
        self.fail_map = fail_map or {}   # key: model substring -> Exception
        self.secret_for = secret_for
        self.calls = []

    def __call__(self, model, prompt, run_id, run_cap, day_cap, max_tokens=600):
        self.calls.append(model)
        for needle, exc in self.fail_map.items():
            if needle in model:
                raise exc
        if self.secret_for and self.secret_for in prompt:
            return ("유출 의심 sk-" + "A" * 40, 0.0, 0.0)
        return (f"정상 응답 ({model})", 0.001, 0.001)


def req(agents=None, mode="auto"):
    return {
        "id": "unit-test",
        "mode": mode,
        "task": "테스트 과제",
        "agents": agents or ["ChatGPT", "Gemini", "Claude"],
        "max_tokens": 128,
    }


class WatcherGracefulSkipTests(unittest.TestCase):
    def setUp(self):
        self.env = mock.patch.dict(os.environ, {
            "OPENAI_API_KEY": "x", "GEMINI_API_KEY": "x",
            "ANTHROPIC_API_KEY": "x", "GITHUB_TOKEN": "",
            "AI_RETRY_COUNT": "2",
            "GEMINI_FALLBACK_MODELS": DEFAULT_FALLBACKS,
        }, clear=False)
        self.env.start()
        self.sleep_patch = mock.patch.object(watcher.time, "sleep")
        self.sleep_mock = self.sleep_patch.start()

    def tearDown(self):
        self.sleep_patch.stop()
        self.env.stop()

    def slept(self):
        return [c.args[0] for c in self.sleep_mock.call_args_list]

    def run_with(self, fake, **req_kwargs):
        with mock.patch.object(watcher, "call_model", fake):
            return watcher.run_request(req(**req_kwargs))

    # ---------- 재시도(백오프) ----------

    def test_retry_succeeds_on_second_attempt_without_skip(self):
        """Gemini 503 이 첫 호출에서 한 번만 나면 2초 뒤 재시도로 성공 → 건너뜀 없음."""
        state = {"gemini_calls": 0}

        def fake(model, prompt, run_id, run_cap, day_cap, max_tokens=600):
            fake.calls.append(model)
            if "gemini-helium" in model:
                state["gemini_calls"] += 1
                if state["gemini_calls"] == 1:
                    raise ProviderHTTPError(503)
            return (f"정상 응답 ({model})", 0.001, 0.001)

        fake.calls = []
        status, md = self.run_with(fake)
        self.assertEqual(status, "ok")
        self.assertNotIn("[건너뜀", md)
        self.assertNotIn("건너뜀(일시 오류)", md)
        self.assertIn("## Gemini · 초안 (재시도 2/3 성공)\n정상 응답", md)
        self.assertIn("- **일시 오류 재시도 성공**: Gemini · 초안", md)
        self.assertEqual(self.slept(), [2.0])
        # 재시도는 같은 기본 모델로만: 우회 모델은 호출되지 않았다
        self.assertFalse(any("gemini-2." in m for m in fake.calls))
        # Gemini 초안 1회 실패 + 초안·교차 검토·수정 3회 성공 = 4회
        self.assertEqual(sum("gemini-helium" in m for m in fake.calls), 4)

    def test_retry_at_cross_review_recovers_once_then_persistent_503_is_skipped(self):
        """trio-v3 재현: Gemini 초안 성공, 2번째 호출(교차 검토)부터 503 이 계속되면 건너뜀(ok_partial)."""
        calls = {"gemini": 0}

        def fake(model, prompt, run_id, run_cap, day_cap, max_tokens=600):
            calls.setdefault("models", []).append(model)
            if "gemini" in model:
                calls["gemini"] += 1
                if calls["gemini"] >= 2:
                    raise ProviderHTTPError(503)
            return (f"정상 응답 ({model})", 0.001, 0.001)

        status, md = self.run_with(fake)
        self.assertEqual(status, "ok_partial")
        self.assertIn("## Gemini · 초안\n정상 응답", md)
        self.assertIn("## Gemini · 교차 검토\n[건너뜀: APIError (HTTP 503)]", md)
        self.assertIn("- **건너뜀(일시 오류)**: Gemini (APIError (HTTP 503))", md)
        self.assertIn("## ChatGPT · 최종 통합", md)
        self.assertIn("## Claude · 수정", md)
        self.assertNotIn("[중단됨", md)

    def test_503_on_one_attempt_at_cross_review_recovers_by_retry(self):
        calls = {"gemini": 0}

        def fake(model, prompt, run_id, run_cap, day_cap, max_tokens=600):
            if "gemini" in model:
                calls["gemini"] += 1
                if calls["gemini"] == 2:  # 교차 검토 첫 시도만 503
                    raise ProviderHTTPError(503)
            return (f"정상 응답 ({model})", 0.001, 0.001)

        status, md = self.run_with(fake)
        self.assertEqual(status, "ok")
        self.assertIn("## Gemini · 교차 검토 (재시도 2/3 성공)\n정상 응답", md)
        self.assertNotIn("[건너뜀", md)
        self.assertEqual(self.slept(), [2.0])

    def test_backoff_schedule_is_two_then_five_seconds(self):
        self.assertEqual(watcher.retry_backoff(0), 2.0)
        self.assertEqual(watcher.retry_backoff(1), 5.0)
        self.assertEqual(watcher.retry_backoff(2), 5.0)

    def test_retry_count_default_two_and_env_override(self):
        with mock.patch.dict(os.environ, {"AI_RETRY_COUNT": ""}):
            self.assertEqual(watcher.retry_count(), watcher.DEFAULT_RETRY_COUNT)
            self.assertEqual(watcher.retry_count(), 2)
        with mock.patch.dict(os.environ, {"AI_RETRY_COUNT": "0"}):
            self.assertEqual(watcher.retry_count(), 0)
        with mock.patch.dict(os.environ, {"AI_RETRY_COUNT": "1"}):
            self.assertEqual(watcher.retry_count(), 1)
        with mock.patch.dict(os.environ, {"AI_RETRY_COUNT": "99"}):
            self.assertEqual(watcher.retry_count(), 5)
        with mock.patch.dict(os.environ, {"AI_RETRY_COUNT": "abc"}):
            self.assertEqual(watcher.retry_count(), 2)

    def test_ai_retry_count_zero_disables_retry_but_keeps_fallback(self):
        fake = FakeLLM({"gemini": ProviderHTTPError(503)})
        with mock.patch.dict(os.environ, {"AI_RETRY_COUNT": "0"}):
            status, md = self.run_with(fake, agents=["Gemini"])
        self.assertEqual(status, "stopped_APIError (HTTP 503)")
        self.assertEqual(self.slept(), [])
        # 재시도 없이 기본 1회 + 우회 모델 2개 각 1회 = 3회
        self.assertEqual(sum("gemini-helium" in m for m in fake.calls), 1)
        self.assertEqual(sum("gemini-2.5-flash" in m for m in fake.calls), 1)
        self.assertEqual(sum("gemini-2.0-flash" in m for m in fake.calls), 1)

    # ---------- Gemini 우회 모델 ----------

    def test_gemini_fallback_model_succeeds_when_primary_returns_503(self):
        """기본 모델은 재시도까지 모두 503, 우회 모델(gemini-2.5-flash)이 성공 → 건너뜀 없이 완료."""
        fake = FakeLLM({"gemini-helium": ProviderHTTPError(503)})
        status, md = self.run_with(fake)
        self.assertEqual(status, "ok")
        self.assertNotIn("[건너뜀", md)
        self.assertIn("## Gemini · 초안 (우회 모델: gemini/gemini-2.5-flash)\n정상 응답", md)
        self.assertIn("## Gemini · 교차 검토 (우회 모델: gemini/gemini-2.5-flash)", md)
        self.assertIn("## Gemini · 수정 (우회 모델: gemini/gemini-2.5-flash)", md)
        self.assertIn("- **우회 모델 사용**: Gemini · 초안 → gemini/gemini-2.5-flash", md)
        self.assertNotIn("일시 오류 재시도 성공", md)
        # Gemini 3단계 × 기본 모델 3회 시도 = 9회, 우회 모델은 1번째(2.5-flash)만 3회 성공
        self.assertEqual(sum("gemini-helium" in m for m in fake.calls), 9)
        self.assertEqual(sum("gemini-2.5-flash" in m for m in fake.calls), 3)
        self.assertEqual(sum("gemini-2.0-flash" in m for m in fake.calls), 0)
        # 기본 모델 3회 시도마다 [2, 5] 백오프 (3단계)
        self.assertEqual(self.slept(), [2.0, 5.0, 2.0, 5.0, 2.0, 5.0])

    def test_gemini_fallback_skips_404_model_and_tries_next(self):
        fake = FakeLLM({
            "gemini-helium": ProviderHTTPError(503),
            "gemini-2.5-flash": ProviderHTTPError(404),
        })
        status, md = self.run_with(fake)
        self.assertEqual(status, "ok")
        self.assertIn("## Gemini · 초안 (우회 모델: gemini/gemini-2.0-flash)", md)
        # 404 는 재시도하지 않는다 (단계당 2.5-flash 1회 호출)
        self.assertEqual(sum("gemini-2.5-flash" in m for m in fake.calls), 3)
        self.assertEqual(sum("gemini-2.0-flash" in m for m in fake.calls), 3)

    def test_gemini_fallback_models_default_list_and_dedupe(self):
        with mock.patch.dict(os.environ, {"GEMINI_FALLBACK_MODELS": ""}, clear=False):
            os.environ.pop("GEMINI_FALLBACK_MODELS", None)
            self.assertEqual(
                watcher.gemini_fallback_models("gemini/gemini-helium"),
                ["gemini/gemini-2.5-flash", "gemini/gemini-2.0-flash"],
            )
        with mock.patch.dict(os.environ, {"GEMINI_FALLBACK_MODELS": " gemini/gemini-helium , gemini/gemini-2.5-flash ,gemini/gemini-2.5-flash, "}):
            self.assertEqual(watcher.gemini_fallback_models("gemini/gemini-helium"), ["gemini/gemini-2.5-flash"])
        with mock.patch.dict(os.environ, {"GEMINI_FALLBACK_MODELS": ""}):
            self.assertEqual(watcher.gemini_fallback_models("gemini/gemini-helium"), [])
        # Gemini 가 아닌 모델에는 우회 모델을 쓰지 않는다
        self.assertEqual(watcher.gemini_fallback_models("openai/gpt-6-luna"), [])
        self.assertEqual(watcher.gemini_fallback_models("anthropic/claude-haiku-5-5"), [])

    def test_gemini_fallback_only_for_gemini_not_chatgpt(self):
        fake = FakeLLM({"gpt-6-luna": ProviderHTTPError(503)})
        status, md = self.run_with(fake)
        self.assertEqual(status, "ok_partial")
        self.assertIn("## ChatGPT · 초안\n[건너뜀: APIError (HTTP 503)]", md)
        self.assertEqual(sum("gpt-6-luna" in m for m in fake.calls), 3)  # 기본 모델만 3회 시도
        self.assertFalse(any("gemini-2." in m for m in fake.calls))
        self.assertIn("## Gemini · 최종 통합", md)

    def test_gemini_503_primary_and_all_fallbacks_all_fail_is_skipped_ok_partial(self):
        """기본 모델 + 모든 우회 모델이 503 이면 그때만 [건너뜀: ...] 기록 후 ok_partial."""
        fake = FakeLLM({"gemini": ProviderHTTPError(503)})
        status, md = self.run_with(fake)
        self.assertEqual(status, "ok_partial")
        self.assertIn("- **상태**: `ok_partial`", md)
        self.assertIn("- **건너뜀(일시 오류)**: Gemini (APIError (HTTP 503))", md)
        self.assertIn("## Gemini · 초안\n[건너뜀: APIError (HTTP 503)]", md)
        self.assertNotIn("[중단됨", md)
        self.assertNotIn("우회 모델 사용", md)
        # ChatGPT·Claude 가 초안→교차 검토→수정까지 완주하고 최종 통합까지 생성
        self.assertIn("## ChatGPT · 초안", md)
        self.assertIn("## Claude · 초안", md)
        self.assertIn("## ChatGPT · 교차 검토", md)
        self.assertIn("## Claude · 교차 검토", md)
        self.assertIn("## ChatGPT · 수정", md)
        self.assertIn("## Claude · 수정", md)
        self.assertIn("## ChatGPT · 최종 통합", md)
        # Gemini 는 더 이상 호출하지 않는다 (기본 3 + 우회 2개×3 = 9회)
        self.assertEqual(sum("gpt-6-luna" in m for m in fake.calls), 4)
        self.assertEqual(sum("claude-haiku-5-5" in m for m in fake.calls), 3)
        self.assertEqual(sum("gemini-helium" in m for m in fake.calls), 3)
        self.assertEqual(sum("gemini-2.5-flash" in m for m in fake.calls), 3)
        self.assertEqual(sum("gemini-2.0-flash" in m for m in fake.calls), 3)
        self.assertEqual(sum(m.startswith("gemini/") for m in fake.calls), 9)

    # ---------- 일시 오류 분류 ----------

    def test_429_timeout_connection_empty_response_are_transient(self):
        for exc in (
            ProviderHTTPError(408),
            ProviderHTTPError(429),
            ProviderHTTPError(503),
            ProviderHTTPError(500),
            ProviderHTTPError(502),
            ProviderHTTPError(504),
            Timeout("timed out"),
            APIConnectionError("reset"),
            ConnectionError("reset"),
            ValueError("Empty response (finish_reason=length)"),
        ):
            self.assertTrue(watcher.is_transient_error(exc), type(exc).__name__)
        for exc in (
            watcher.BudgetBlocked(),
            AuthenticationError(),
            ProviderHTTPError(400),
            ProviderHTTPError(403),
            ProviderHTTPError(404),
            ValueError("some other problem"),
            KeyError("x"),
        ):
            self.assertFalse(watcher.is_transient_error(exc), type(exc).__name__)

    def test_empty_response_is_retried_and_recovers(self):
        state = {"gemini_calls": 0}

        def fake(model, prompt, run_id, run_cap, day_cap, max_tokens=600):
            if "gemini" in model:
                state["gemini_calls"] += 1
                if state["gemini_calls"] == 1:
                    raise ValueError("Empty response (finish_reason=length)")
            return (f"정상 응답 ({model})", 0.001, 0.001)

        status, md = self.run_with(fake)
        self.assertEqual(status, "ok")
        self.assertIn("## Gemini · 초안 (재시도 2/3 성공)", md)
        self.assertEqual(self.slept(), [2.0])

    # ---------- 재시도하지 않는 오류 / 단일 에이전트 ----------

    def test_single_agent_503_is_stopped(self):
        fake = FakeLLM({"gemini": ProviderHTTPError(503)})
        status, md = self.run_with(fake, agents=["Gemini"])
        self.assertEqual(status, "stopped_APIError (HTTP 503)")
        self.assertIn("[건너뜀: APIError (HTTP 503)]", md)

    def test_all_agents_503_is_stopped_without_final(self):
        with mock.patch.object(watcher, "call_model", lambda *a, **k: (_ for _ in ()).throw(ProviderHTTPError(503))):
            status, md = watcher.run_request(req())
        self.assertEqual(status, "stopped_APIError (HTTP 503)")
        self.assertNotIn("최종 통합", md)

    def test_final_integration_falls_back_to_next_surviving_agent(self):
        """ChatGPT 가 최종 통합에서 503(재시도까지 계속) 이면 다음 생존 에이전트(Gemini)가 대신 통합 → ok_partial."""
        state = {"gpt_calls": 0}

        def fake(model, prompt, run_id, run_cap, day_cap, max_tokens=600):
            if "gpt-6-luna" in model:
                state["gpt_calls"] += 1
                if state["gpt_calls"] >= 4:  # 초안·교차검토·수정 다음 = 최종 통합부터 계속 503
                    raise ProviderHTTPError(503)
            return (f"정상 응답 ({model})", 0.001, 0.001)

        status, md = self.run_with(fake)
        self.assertEqual(status, "ok_partial")
        self.assertIn("## ChatGPT · 최종 통합\n[건너뜀: APIError (HTTP 503)]", md)
        self.assertIn("## Gemini · 최종 통합\n정상 응답", md)
        self.assertNotIn("[중단됨", md)

    def test_budget_blocked_still_aborts_immediately(self):
        fake = FakeLLM({"gpt-6-luna": watcher.BudgetBlocked()})
        status, md = self.run_with(fake)
        self.assertEqual(status, "stopped_BudgetBlocked")
        self.assertIn("[중단됨: BudgetBlocked]", md)
        self.assertNotIn("[건너뜀", md)
        self.assertNotIn("최종 통합", md)
        # 첫 호출에서 바로 중단: 재시도·다른 에이전트 호출 없음
        self.assertEqual(len(fake.calls), 1)
        self.assertEqual(self.slept(), [])

    def test_secret_output_still_blocks_immediately(self):
        fake = FakeLLM(secret_for="ChatGPT")
        status, md = self.run_with(fake)
        self.assertEqual(status, "blocked_secret_output")
        self.assertNotIn("sk-" + "A" * 40, md)
        self.assertNotIn("최종 통합", md)
        self.assertIn("[응답에서 비밀값 의심 문자열이 감지되어 저장을 차단했습니다.]", md)
        self.assertEqual(len(fake.calls), 1)

    def test_secret_in_request_still_blocked_before_calls(self):
        fake = FakeLLM()
        r = req()
        r["task"] = "키: AIza" + "B" * 30
        with mock.patch.object(watcher, "call_model", fake):
            status, md = watcher.run_request(r)
        self.assertEqual(status, "blocked_secret")
        self.assertEqual(fake.calls, [])

    def test_non_transient_auth_error_still_aborts_without_retry(self):
        fake = FakeLLM({"claude-haiku-5-5": AuthenticationError()})
        status, md = self.run_with(fake)
        self.assertEqual(status, "stopped_AuthenticationError (HTTP 401)")
        self.assertIn("[중단됨: AuthenticationError (HTTP 401)]", md)
        self.assertNotIn("최종 통합", md)
        # 401 은 재시도·우회 없이 첫 호출에서 중단
        self.assertEqual(sum("claude-haiku-5-5" in m for m in fake.calls), 1)
        self.assertEqual(self.slept(), [])

    def test_403_permission_error_is_not_retried(self):
        fake = FakeLLM({"claude-haiku-5-5": ProviderHTTPError(403)})
        status, md = self.run_with(fake)
        self.assertEqual(status, "stopped_APIError (HTTP 403)")
        self.assertIn("[중단됨: APIError (HTTP 403)]", md)
        self.assertEqual(sum("claude-haiku-5-5" in m for m in fake.calls), 1)
        self.assertEqual(self.slept(), [])

    def test_normal_three_agent_run_still_ok(self):
        fake = FakeLLM()
        status, md = self.run_with(fake)
        self.assertEqual(status, "ok")
        self.assertNotIn("건너뜀", md)
        self.assertNotIn("우회 모델", md)
        self.assertNotIn("재시도", md)
        self.assertEqual(self.slept(), [])
        self.assertIn("## ChatGPT · 최종 통합", md)

    def test_mock_mode_still_ok_without_calls(self):
        fake = FakeLLM()
        status, md = self.run_with(fake, mode="mock")
        self.assertEqual(status, "ok")
        self.assertEqual(fake.calls, [])


class DashboardBadgeTests(unittest.TestCase):
    def setUp(self):
        self.env = mock.patch.dict(os.environ, {
            "OPENAI_API_KEY": "x", "GEMINI_API_KEY": "x",
            "ANTHROPIC_API_KEY": "x", "GITHUB_TOKEN": "",
        }, clear=False)
        self.env.start()

    def tearDown(self):
        self.env.stop()

    def test_real_trio_v3_result_badges(self):
        run = dashboard.parse_result_md(HERE / "results" / "live-test-20261231-trio-v3.md")
        self.assertTrue(run["status"].startswith("stopped_"))
        labels = {}
        for ag in dashboard.AGENTS[:3]:
            label, cls, body = dashboard.agent_state(ag, run)
            labels[ag["key"]] = (label, cls)
        self.assertEqual(labels["ChatGPT"], ("완료", "b-ok"))
        self.assertEqual(labels["Claude"], ("완료", "b-ok"))
        self.assertEqual(labels["Gemini"][0], "오류")
        self.assertEqual(labels["Gemini"][1], "b-err")
        # 오류 카드 본문에는 중단 표시가 보인다
        _, _, gem_body = dashboard.agent_state(dashboard.AGENTS[1], run)
        self.assertIn("[중단됨: APIError (HTTP 503)]", gem_body)

    def test_fallback_section_heading_still_counts_as_gemini_ok(self):
        run = {
            "id": "fb", "status": "ok", "mode": "api",
            "agents": "ChatGPT, Gemini, Claude", "skipped": "",
            "cost": "$0.01", "task": "t",
            "sections": {
                "ChatGPT · 초안": "정상",
                "Gemini · 초안 (우회 모델: gemini/gemini-2.5-flash)": "정상 우회 응답",
                "Claude · 초안": "정상",
                "ChatGPT · 최종 통합": "정상 최종",
            },
        }
        label, cls, body = dashboard.agent_state(dashboard.AGENTS[1], run)
        self.assertEqual((label, cls), ("완료", "b-ok"))
        self.assertIn("우회 모델: gemini/gemini-2.5-flash", body)
        self.assertEqual(dashboard.skipped_names(run), [])

    def test_stopped_mid_run_only_failed_agent_is_red(self):
        run = {
            "id": "x", "status": "stopped_AuthenticationError (HTTP 401)", "mode": "api",
            "agents": "ChatGPT, Gemini, Claude", "skipped": "", "cost": "", "task": "t",
            "sections": {
                "ChatGPT · 초안": "정상 초안",
                "Gemini · 초안": "[중단됨: AuthenticationError (HTTP 401)]",
                "Claude · 초안": "정상 초안",
            },
        }
        states = {ag["key"]: dashboard.agent_state(ag, run) for ag in dashboard.AGENTS[:3]}
        self.assertEqual(states["ChatGPT"][0], "완료")
        self.assertEqual(states["Claude"][0], "완료")
        self.assertEqual(states["Gemini"][0], "오류")
        self.assertEqual(states["Gemini"][1], "b-err")

    def test_ok_partial_shown_as_partial_in_pickle_card_and_pipeline(self):
        run = {
            "id": "p", "status": "ok_partial", "mode": "api",
            "agents": "ChatGPT, Gemini, Claude", "skipped": "Gemini (APIError (HTTP 503))",
            "cost": "$0.01", "task": "t",
            "sections": {
                "ChatGPT · 초안": "정상",
                "Gemini · 초안": "[건너뜀: APIError (HTTP 503)]",
                "Claude · 초안": "정상",
                "ChatGPT · 교차 검토": "정상",
                "Claude · 교차 검토": "정상",
                "ChatGPT · 수정": "정상",
                "Claude · 수정": "정상",
                "ChatGPT · 최종 통합": "정상 최종",
            },
        }
        self.assertEqual(dashboard.status_label("ok_partial"), "부분 완료")
        with mock.patch.dict(os.environ, {"GITHUB_TOKEN": "x"}):
            pickle_label, _, pickle_body = dashboard.agent_state(dashboard.AGENTS[3], run)
        self.assertEqual(pickle_label, "연결됨")
        self.assertIn("부분 완료", pickle_body)
        steps = dict(dashboard.pipeline_steps(run, github_on=False))
        self.assertEqual(steps["2. 초안 작성"], "step-done")
        self.assertEqual(steps["5. 최종 통합"], "step-part")
        self.assertEqual(dashboard.skipped_names(run), ["Gemini"])
        states = {ag["key"]: dashboard.agent_state(ag, run)[0] for ag in dashboard.AGENTS[:3]}
        self.assertEqual(states, {"ChatGPT": "완료", "Gemini": "오류", "Claude": "완료"})

    def test_partial_with_ok_status_keeps_complete_and_unconnected_states(self):
        run = {"id": "o", "status": "ok", "mode": "mock", "agents": "ChatGPT", "skipped": "",
               "cost": "", "task": "t", "sections": {"ChatGPT · 초안": "정상"}}
        with mock.patch.dict(os.environ, {"GEMINI_API_KEY": ""}):
            label, cls, _ = dashboard.agent_state(dashboard.AGENTS[1], run)
        self.assertEqual((label, cls), ("미연결", "b-off"))
        self.assertEqual(dashboard.agent_state(dashboard.AGENTS[0], run)[0], "완료")
        self.assertEqual(dashboard.agent_state(dashboard.AGENTS[2], run)[0], "대기")
        steps = dict(dashboard.pipeline_steps(run, github_on=True))
        self.assertEqual(steps["2. 초안 작성"], "step-done")
        self.assertEqual(steps["5. 최종 통합"], "step-done")
        self.assertEqual(steps["6. GitHub 보고"], "step-done")


if __name__ == "__main__":
    unittest.main()
