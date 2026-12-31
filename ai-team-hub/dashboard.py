"""AI 협업실 실시간 관제실 (dashboard.py)

역할:
- `watcher.py`가 처리 중인 `results/*.md`와 로컬 상태를 한 화면에서 실시간으로 모니터링
- 각 분야 에이전트(기획·분석·코딩·통합)의 상태 카드, 진행 단계, 최신 결과/코드 미리보기 표시
- 비밀값(`.env` 내용)은 절대 표시하지 않음

카드 배지 판정 원칙:
- 각 에이전트 카드의 배지는 전체 실행 상태가 아니라 **그 에이전트의 마지막 섹션 본문**으로만 판정한다.
  - 본문이 `[중단됨:`으로 시작 → `오류`(빨강)
  - 본문이 `[건너뜀:`으로 시작 → `오류`(주황: 일시 오류로 건너뜀)
  - 정상 응답 텍스트 → `완료`(초록) — 전체 상태가 `stopped_...`/`ok_partial`이어도 마찬가지
- 전체 상태 `ok_partial`은 `부분 완료`로 표시한다.

실행: `.venv\\Scripts\\python -m streamlit run dashboard.py --server.address 127.0.0.1`
"""

from __future__ import annotations

import os
import re
import time
from datetime import datetime
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent
RESULTS_DIR = BASE_DIR / "results"

AGENTS = [
    {"key": "ChatGPT", "icon": "🧠", "name": "ChatGPT", "role": "기획 · 구조 설계 · 최종 통합", "env": "OPENAI_API_KEY", "accent": "#10a37f"},
    {"key": "Gemini", "icon": "✨", "name": "Gemini", "role": "아이디어 · 자료 분석 (무료 티어)", "env": "GEMINI_API_KEY", "accent": "#4285f4"},
    {"key": "Claude", "icon": "🛠️", "name": "Claude", "role": "정밀 코딩 · 논리 검토", "env": "ANTHROPIC_API_KEY", "accent": "#d97757"},
    {"key": "Pickle", "icon": "🛡️", "name": "피클", "role": "단일 창구 · GitHub 배포 · 보고", "env": "GITHUB_TOKEN", "accent": "#f59e0b"},
]

STATUS_LABELS = {
    "ok": "완료",
    "ok_partial": "부분 완료",
}

CSS = """
    <style>
    .stApp { background: radial-gradient(circle at top left, #131c31 0%, #0b1020 55%, #070a14 100%); color: #e5e7eb; }
    .mc-header {
        display: flex; align-items: center; justify-content: space-between;
        padding: 16px 20px; border-radius: 16px;
        background: rgba(17, 24, 39, 0.78); border: 1px solid rgba(148, 163, 184, 0.18);
        margin-bottom: 16px;
    }
    .mc-title { font-size: 1.55rem; font-weight: 800; color: #f8fafc; letter-spacing: -0.02em; }
    .mc-sub { font-size: 0.85rem; color: #94a3b8; margin-top: 2px; }
    .mc-pill {
        display: inline-block; padding: 5px 12px; border-radius: 999px;
        font-size: 0.78rem; font-weight: 700; margin-left: 6px;
        background: rgba(16, 185, 129, 0.16); color: #6ee7b7; border: 1px solid rgba(16, 185, 129, 0.35);
    }
    .mc-pill-off {
        background: rgba(148, 163, 184, 0.14); color: #cbd5e1; border: 1px solid rgba(148, 163, 184, 0.25);
    }
    .agent-card {
        background: rgba(15, 23, 42, 0.85);
        border: 1px solid rgba(148, 163, 184, 0.2);
        border-radius: 16px; padding: 16px; min-height: 170px;
        box-shadow: 0 10px 30px rgba(0,0,0,0.28);
    }
    .agent-top { display: flex; align-items: center; justify-content: space-between; margin-bottom: 8px; }
    .agent-name { font-size: 1.1rem; font-weight: 800; color: #f8fafc; }
    .agent-role { font-size: 0.8rem; color: #94a3b8; margin-bottom: 10px; }
    .badge { padding: 3px 9px; border-radius: 999px; font-size: 0.72rem; font-weight: 700; }
    .b-ok { background: rgba(16,185,129,0.2); color: #6ee7b7; border: 1px solid rgba(16,185,129,0.4); }
    .b-wait { background: rgba(59,130,246,0.18); color: #93c5fd; border: 1px solid rgba(59,130,246,0.35); }
    .b-err { background: rgba(239,68,68,0.18); color: #fca5a5; border: 1px solid rgba(239,68,68,0.4); }
    .b-skip { background: rgba(245,158,11,0.18); color: #fcd34d; border: 1px solid rgba(245,158,11,0.4); }
    .b-off { background: rgba(100,116,139,0.2); color: #94a3b8; border: 1px solid rgba(100,116,139,0.35); }
    .agent-body { font-size: 0.83rem; color: #cbd5e1; line-height: 1.45; white-space: pre-wrap; word-break: break-word; }
    .panel {
        background: rgba(15, 23, 42, 0.8);
        border: 1px solid rgba(148, 163, 184, 0.18);
        border-radius: 16px; padding: 16px; margin-top: 14px;
    }
    .panel-title { font-size: 1rem; font-weight: 700; color: #f1f5f9; margin-bottom: 10px; }
    .step-row { display: flex; gap: 8px; flex-wrap: wrap; }
    .step {
        flex: 1; min-width: 110px; text-align: center; padding: 9px 10px;
        border-radius: 10px; font-size: 0.82rem; font-weight: 700;
        background: rgba(30, 41, 59, 0.8); border: 1px solid rgba(148,163,184,0.2); color: #94a3b8;
    }
    .step-done { background: rgba(16,185,129,0.16); border-color: rgba(16,185,129,0.45); color: #6ee7b7; }
    .step-part { background: rgba(245,158,11,0.16); border-color: rgba(245,158,11,0.45); color: #fcd34d; }
    .step-err { background: rgba(239,68,68,0.16); border-color: rgba(239,68,68,0.45); color: #fca5a5; }
    </style>
    """


def parse_result_md(path: Path) -> dict:
    raw = path.read_text(encoding="utf-8", errors="replace")

    def grab(label: str) -> str:
        m = re.search(rf"\*\*{re.escape(label)}\*\*:\s*`?([^`\n]+)`?", raw)
        return m.group(1).strip() if m else ""

    sections = {}
    for m in re.finditer(r"^##\s+(.+?)\s*\n(.*?)(?=\n##\s+|\Z)", raw, re.S | re.M):
        sections[m.group(1).strip()] = m.group(2).strip()

    return {
        "id": path.stem,
        "path": path,
        "mtime": path.stat().st_mtime,
        "status": grab("상태") or "unknown",
        "mode": grab("모드") or "auto",
        "agents": grab("참여 에이전트"),
        "skipped": grab("건너뜀(일시 오류)"),
        "cost": grab("응답 비용 / 예약 누적"),
        "time_utc": grab("완료 시각(UTC)"),
        "task": grab("원 요청"),
        "sections": sections,
        "raw": raw,
    }


def load_runs(results_dir: Path | None = None) -> list[dict]:
    base = results_dir or RESULTS_DIR
    if not base.exists():
        return []
    files = sorted(base.glob("*.md"), key=lambda p: p.stat().st_mtime, reverse=True)
    return [parse_result_md(p) for p in files[:20]]


def env_is_set(name: str) -> bool:
    return bool(os.getenv(name, "").strip())


def status_label(status: str) -> str:
    """전체 실행 상태를 사람이 읽기 쉬운 말로 바꾼다 (ok_partial → 부분 완료)."""
    if status in STATUS_LABELS:
        return STATUS_LABELS[status]
    if status.startswith("stopped_"):
        return f"중단 ({status[len('stopped_'):]})"
    if status.startswith("blocked_"):
        return f"차단 ({status[len('blocked_'):]})"
    return status


def section_outcome(body: str) -> str:
    """에이전트 섹션 본문만으로 그 에이전트의 성공/실패를 판정한다.

    Returns: "중단" (진짜 오류) | "건너뜀" (일시 오류로 건너뜀) | "정상"
    """
    text = (body or "").lstrip()
    if text.startswith("[중단됨:") or text.startswith("[응답에서 비밀값"):
        return "중단"
    if text.startswith("[건너뜀:"):
        return "건너뜀"
    return "정상"


def agent_sections(latest: dict, key: str) -> list[tuple[str, str]]:
    return [(h, b) for h, b in latest["sections"].items() if h.startswith(key)]


def latest_section_state(latest: dict, key: str) -> tuple[str, str, str] | None:
    """(마지막 섹션 제목, 본문, 판정). 해당 에이전트 섹션이 없으면 None."""
    matched = agent_sections(latest, key)
    if not matched:
        return None
    head, body = matched[-1]
    return head, body, section_outcome(body)


def agent_state(agent: dict, latest: dict | None) -> tuple[str, str, str]:
    """카드 배지(label, css class, 본문 텍스트)를 반환한다.

    배지는 그 에이전트의 마지막 섹션 본문으로만 판정한다. 전체 실행 상태가
    stopped_.../ok_partial이어도 정상 답변이 있는 카드는 `완료`로 표시한다.
    """
    key = agent["key"]
    connected = env_is_set(agent["env"])
    if not connected:
        return "미연결", "b-off", f"{agent['env']} 미설정"

    if key == "Pickle":
        if latest:
            label = status_label(latest["status"])
            return "연결됨", "b-ok", f"최근 수거: {latest['id']}\n상태: {label} (`{latest['status']}`)"
        return "대기", "b-wait", "GitHub queue/ 감시 중"

    if not latest:
        return "대기", "b-wait", "새 요청 대기 중"

    state = latest_section_state(latest, key)
    if state is None:
        return "대기", "b-wait", "이번 요청 미참여"

    last_h, last_b, outcome = state
    snippet = last_b[:140] + ("..." if len(last_b) > 140 else "")
    body_text = f"[{last_h}]\n{snippet}"
    if outcome == "중단":
        return "오류", "b-err", body_text
    if outcome == "건너뜀":
        return "오류", "b-skip", body_text
    return "완료", "b-ok", body_text


def skipped_names(latest: dict) -> list[str]:
    """일시 오류로 건너뛰어진(최종 섹션이 [건너뜀:...]) 에이전트 이름 목록."""
    names: list[str] = []
    for agent in AGENTS:
        if agent["key"] == "Pickle":
            continue
        matched = agent_sections(latest, agent["key"])
        if matched and section_outcome(matched[-1][1]) == "건너뜀" and agent["key"] not in names:
            names.append(agent["key"])
    return names


def pipeline_steps(latest: dict, github_on: bool) -> list[tuple[str, str]]:
    status = latest["status"]
    is_ok = status == "ok"
    is_partial = status == "ok_partial"
    is_err = status.startswith("stopped_") or status.startswith("blocked_")
    done = is_ok or is_partial
    base = "step-done" if done else ("step-err" if is_err else "")

    def has(word: str) -> bool:
        return any(word in h for h in latest["sections"])

    if is_partial:
        final_cls = "step-part"
    elif is_ok:
        final_cls = "step-done"
    elif is_err:
        final_cls = "step-err"
    else:
        final_cls = ""

    return [
        ("1. 요청 수신", "step-done"),
        ("2. 초안 작성", base),
        ("3. 교차 검토", "step-done" if (done and has("교차 검토")) else ""),
        ("4. 수정 반영", "step-done" if (done and has("수정")) else ""),
        ("5. 최종 통합", final_cls),
        ("6. GitHub 보고", "step-done" if github_on else ""),
    ]


def main() -> None:
    import streamlit as st

    st.set_page_config(
        page_title="AI 협업실 · 실시간 관제실",
        page_icon="🛰️",
        layout="wide",
        initial_sidebar_state="collapsed",
    )

    st.markdown(CSS, unsafe_allow_html=True)

    runs = load_runs()
    latest = runs[0] if runs else None

    c_left, c_right = st.columns([4, 1])
    with c_left:
        gh_pill = '<span class="mc-pill">GitHub 연결됨</span>' if env_is_set("GITHUB_TOKEN") else '<span class="mc-pill mc-pill-off">GitHub 미설정</span>'
        gem_pill = '<span class="mc-pill">Gemini 활성</span>' if env_is_set("GEMINI_API_KEY") else '<span class="mc-pill mc-pill-off">Gemini 미설정</span>'
        now_str = datetime.now().strftime("%H:%M:%S")
        st.markdown(
            f"""
            <div class="mc-header">
              <div>
                <div class="mc-title">🛰️ AI 협업실 · 실시간 관제실</div>
                <div class="mc-sub">8n9wtwzdf6-web/pickle-mini-games · 최근 갱신 {now_str} · 완료 로그 {len(runs)}건</div>
              </div>
              <div>{gh_pill}{gem_pill}</div>
            </div>
            """,
            unsafe_allow_html=True,
        )
    with c_right:
        auto_refresh = st.toggle("3초 자동 갱신", value=True)
        if st.button("지금 새로고침", use_container_width=True):
            st.rerun()

    # Agent Cards
    cols = st.columns(4)
    for col, ag in zip(cols, AGENTS):
        label, cls, body = agent_state(ag, latest)
        safe_body = body.replace("<", "&lt;").replace(">", "&gt;")
        with col:
            st.markdown(
                f"""
                <div class="agent-card" style="border-top: 3px solid {ag['accent']};">
                  <div class="agent-top">
                    <div class="agent-name">{ag['icon']} {ag['name']}</div>
                    <span class="badge {cls}">{label}</span>
                  </div>
                  <div class="agent-role">{ag['role']}</div>
                  <div class="agent-body">{safe_body}</div>
                </div>
                """,
                unsafe_allow_html=True,
            )

    # Pipeline Progress
    st.markdown('<div class="panel"><div class="panel-title">⚡ 최근 작업 파이프라인</div>', unsafe_allow_html=True)
    if latest:
        st.caption(
            f"요청 ID: `{latest['id']}` · 모드: `{latest['mode']}` · "
            f"상태: **{status_label(latest['status'])}** (`{latest['status']}`) · 비용: {latest['cost'] or '$0'}"
        )
        st.write(f"**요청:** {latest['task'] or '-'}")
        if latest["status"] == "ok_partial":
            who = ", ".join(skipped_names(latest)) or latest.get("skipped") or "일부 에이전트"
            st.info(f"🟡 부분 완료: {who} 이(가) 일시적 API 오류로 건너뛰어졌지만, 나머지 에이전트로 최종 통합까지 마쳤습니다.")
        labels = pipeline_steps(latest, env_is_set("GITHUB_TOKEN"))
        html = '<div class="step-row">' + "".join(
            f'<div class="step {cls}">{name}</div>' for name, cls in labels
        ) + "</div>"
        st.markdown(html, unsafe_allow_html=True)
    else:
        st.info("아직 `results/` 폴더에 완료된 작업이 없어요. `watcher.py`가 요청을 처리하면 여기에 실시간으로 뜹니다.")
    st.markdown("</div>", unsafe_allow_html=True)

    # Output Preview + Recent Runs
    col_out, col_log = st.columns([3, 2])
    with col_out:
        st.subheader("📄 최신 결과 · 코드 미리보기")
        if latest:
            st.markdown(latest["raw"])
        else:
            st.write("대기 중...")

    with col_log:
        st.subheader("🕒 최근 작업 이력")
        if runs:
            rows = [
                {
                    "요청 ID": r["id"],
                    "상태": r["status"],
                    "에이전트": r["agents"],
                    "시각": datetime.fromtimestamp(r["mtime"]).strftime("%m/%d %H:%M:%S"),
                }
                for r in runs
            ]
            st.dataframe(rows, use_container_width=True, hide_index=True)
        else:
            st.write("이력 없음")

    if auto_refresh:
        time.sleep(3)
        st.rerun()


if __name__ == "__main__":
    main()
