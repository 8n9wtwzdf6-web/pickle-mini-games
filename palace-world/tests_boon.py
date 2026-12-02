#!/usr/bin/env python3
"""궁궐 디펜스 V11.1 — 웨이브 클리어 3택 부적(Boon) 카드 검증 (사파리 웹)

  1) 카탈로그: 부적 13종 · 희귀도 4단계(일반/희귀/영웅/전설) · 최대 중첩
  2) 3택 오퍼: 서로 다른 3장 · 하단 HUD를 가리지 않는 바텀 시트 · 카드 3장 DOM
  3) 선택: 중첩 누적 · 효과 배율(공격·금전·경험치) · 성벽 HP · 긴급 증원 소환
  4) 자동 선택: AI 자동 전투 1.2초 · 미선택 15초 폴백
  5) 웨이브 클리어 연동: 4의 배수는 어명, 그 밖은 부적 (선택창이 겹치지 않음)
  6) 최대 중첩 카드는 다시 나오지 않음 · 환생/리셋
  7) EN 모드 한글 0 · 콘솔 오류 0 · HUD 가림 없음

사용: python3 tests_boon.py [--shots]
종료 코드 0 = 전부 통과.
"""
import os
import sys
import time

_T0 = time.time()


def mark(msg):
    print("  [%.1fs] %s" % (time.time() - _T0, msg), flush=True)


from playwright.sync_api import sync_playwright

HERE = os.path.dirname(os.path.abspath(__file__))
BASE = "file://" + os.path.join(HERE, "index.html")
SHOTS = os.path.abspath(os.path.join(HERE, "..", "..", "..", "downloads"))

HANGUL_JS = r"""
() => {
  const bad = [];
  const w = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT, null);
  let n;
  while ((n = w.nextNode())) {
    const p = n.parentNode;
    if (!p) continue;
    if (['SCRIPT','STYLE','CANVAS','NOSCRIPT'].includes(p.nodeName)) continue;
    let el = p, hidden = false;
    while (el && el.nodeType === 1) {
      const cs = getComputedStyle(el);
      if (cs.display === 'none' || cs.visibility === 'hidden' || parseFloat(cs.opacity) === 0) { hidden = true; break; }
      el = el.parentElement;
    }
    if (hidden) continue;
    const v = n.nodeValue;
    if (v && /[가-힣]/.test(v)) bad.push(v.trim().slice(0, 60));
  }
  return [...new Set(bad)];
}
"""


def run(lang, viewport, mobile, shot=False, lite=False):
    rows = []

    def ok(name, passed, detail=""):
        rows.append((name, bool(passed), detail))
        print(("PASS " if passed else "FAIL ") + name + (("  " + str(detail)) if detail else ""), flush=True)

    with sync_playwright() as p:
        browser = p.chromium.launch(args=["--use-gl=swiftshader", "--enable-unsafe-swiftshader",
                                          "--disable-dev-shm-usage"])
        ctx = browser.new_context(viewport=viewport, device_scale_factor=2 if mobile else 1,
                                  is_mobile=mobile, has_touch=mobile)
        page = ctx.new_page()
        errors = []
        page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
        page.on("pageerror", lambda e: errors.append(str(e)))
        page.goto(BASE + "?skip=1&lang=" + lang, wait_until="load", timeout=90000)
        page.wait_for_function("() => window.GAME && window.GAME.state().started", timeout=60000)
        page.wait_for_timeout(700)
        tag = lang + "." + str(viewport["width"])
        mark("loaded " + tag)
        page.evaluate("() => { try { localStorage.setItem('palace_v10_job_picked', '1'); } catch (e) {} }")
        page.evaluate("() => { GAME.close(); GAME.setAutoSkip(false); document.getElementById('guide').classList.add('off'); }")

        # ------------------------------------------------------ 1) 카탈로그
        ok(tag + ".version", page.evaluate("() => GAME.boon.version()") == "11.1",
           page.evaluate("() => GAME.boon.version()"))
        cat = page.evaluate("() => GAME.boon.catalog()")
        ok(tag + ".catalog13", len(cat) == 13 and len({c["id"] for c in cat}) == 13, len(cat))
        rar = page.evaluate("() => [...new Set(GAME.boon.catalog().map(c => c.r))].sort()")
        ok(tag + ".rarities4", rar == ["common", "epic", "legendary", "rare"], rar)
        ok(tag + ".bilingual", all(c["ko"] and c["en"] for c in cat), cat[0])

        st0 = page.evaluate("() => GAME.boon.state()")
        ok(tag + ".cleanStart", st0["picks"] == 0 and st0["count"] == 0 and st0["open"] is False, st0["stacks"])

        if lite:
            r = page.evaluate("() => GAME.boon.offer(7)")
            h = page.evaluate("() => GAME.boon.hud()")
            ok(tag + ".offer3", r["ok"] is True and len(set(r["ids"])) == 3, r)
            ok(tag + ".sheetDom", h["open"] is True and h["cards"] == 3 and h["w"] <= 560, h)
            if lang == "en":
                left = page.evaluate(HANGUL_JS)
                ok(tag + ".noHangul", len(left) == 0, "; ".join(left[:4]))
            page.evaluate("() => GAME.boon.close()")
            ok(tag + ".noConsoleErrors", len(errors) == 0, " | ".join(errors[:3]))
            browser.close()
            return rows

        # --------------------------------------------------- 2) 3택 오퍼/레이아웃
        page.evaluate("() => GAME.boon.reset()")
        r = page.evaluate("() => GAME.boon.offer(7)")
        ok(tag + ".offer3", r["ok"] is True and len(r["ids"]) == 3 and len(set(r["ids"])) == 3, r)
        ok(tag + ".noAutoWait", r["auto"] is False and r["secs"] == 15, r)
        h = page.evaluate("() => GAME.boon.hud()")
        ok(tag + ".sheet", h["open"] is True and h["cards"] == 3, {k: h[k] for k in ("open", "cards", "w", "h")})
        ok(tag + ".clearsBottomHud", h["clearsHud"] is True and h["hudTop"] > h["y"], {k: h[k] for k in ("y", "h", "hudTop")})
        ok(tag + ".cardTapTarget", h["firstCard"] is not None and h["firstCard"]["w"] >= 90 and h["firstCard"]["h"] >= 100,
           h["firstCard"])
        # 시트가 떠 있어도 하단 HUD 버튼은 그대로 눌린다 (비차단)
        page.wait_for_timeout(320)   # 카드 등장 애니메이션(0.22s)이 끝난 뒤 측정
        top = page.evaluate("""() => {
          const b = document.querySelector('#bottomRight .rbtn');
          if (!b) return null;
          const r = b.getBoundingClientRect();
          const e = document.elementFromPoint(r.x + r.width / 2, r.y + r.height / 2);
          return { inBoon: !!(e && e.closest && e.closest('#boon')), tag: e ? e.tagName : null };
        }""")
        ok(tag + ".nonBlockingHud", top is not None and top["inBoon"] is False, top)
        clean = page.evaluate("() => GAME.cleanHud()")
        ok(tag + ".coverageLow", clean["coverage"] <= 40, clean["coverage"])
        cards = page.evaluate("() => GAME.boon.cards()")
        ok(tag + ".cardText", len(cards) == 3 and all(len(c["text"]) > 12 for c in cards), cards[0]["text"])

        # ------------------------------------------------------- 3) 선택/중첩
        ids = r["ids"]
        page.evaluate("(id) => GAME.boon.pick(id)", ids[0])
        st1 = page.evaluate("() => GAME.boon.state()")
        ok(tag + ".pickStack", st1["picks"] == 1 and st1["stacks"].get(ids[0]) == 1 and st1["open"] is False,
           {ids[0]: st1["stacks"].get(ids[0])})
        again = page.evaluate("(id) => GAME.boon.pick(id)", ids[0])
        ok(tag + ".pickOnce", again["ok"] is False and again["reason"] == "notoffered", again)

        page.evaluate("() => { GAME.boon.reset(); GAME.boon.grant('iron', 3); GAME.boon.grant('dragon', 1); GAME.boon.grant('tax', 2); GAME.boon.grant('scholar', 1); }")
        mul = page.evaluate("() => ({atk: GAME.boon.mul('atk'), gold: GAME.boon.mul('gold'), xp: GAME.boon.mul('xp'), slow: GAME.boon.mul('slow')})")
        ok(tag + ".mulAtk", abs(mul["atk"] - (1 + 0.12 * 3) * 1.35) < 0.002, mul["atk"])
        ok(tag + ".mulGold", abs(mul["gold"] - (1 + 0.15 * 2)) < 0.002, mul["gold"])
        ok(tag + ".mulXp", abs(mul["xp"] - 1.2) < 0.002, mul["xp"])

        # 실전 효과: 금전 +15% (tax 2중첩 → 1.30배) · 경험치 +20% (scholar 1중첩 → 1.20배)
        # 한 번의 evaluate 안에서 재야 한다 — 실시간 루프의 건물 수입이 끼어들지 않는다.
        g = page.evaluate("""() => {
          GAME.boon.reset(); GAME.v10.setGold(0);
          const a = GAME.state().money; GAME.boon.addGold(200); const b = GAME.state().money;
          GAME.boon.grant('tax', 2);
          const c = GAME.state().money; GAME.boon.addGold(200); const d = GAME.state().money;
          GAME.boon.reset();
          const e = GAME.state().exp; GAME.boon.addExp(300); const f = GAME.state().exp;
          GAME.boon.grant('scholar', 1);
          const h = GAME.state().exp; GAME.boon.addExp(300); const i = GAME.state().exp;
          GAME.boon.reset();
          return { goldBase: b - a, goldBoost: d - c, xpBase: f - e, xpBoost: i - h };
        }""")
        ok(tag + ".goldBonusLive", g["goldBase"] > 0 and abs(g["goldBoost"] / g["goldBase"] - 1.3) < 0.01, g)
        ok(tag + ".xpBonusLive", g["xpBase"] > 0 and abs(g["xpBoost"] / g["xpBase"] - 1.2) < 0.01, g)

        # 성벽 보강 + 긴급 증원 (즉시 효과)
        tm0 = page.evaluate("() => GAME.state().throneMax")
        units0 = page.evaluate("() => GAME.state().units")
        page.evaluate("() => { GAME.boon.grant('wall', 1); GAME.boon.grant('reinforce', 1); }")
        tm1 = page.evaluate("() => GAME.state().throneMax")
        units1 = page.evaluate("() => GAME.state().units")
        ok(tag + ".wallImmediate", tm1 == tm0 + 150, {"before": tm0, "after": tm1})
        ok(tag + ".reinforceSummon", units1 >= units0 + 2, {"before": units0, "after": units1})

        # 최대 중첩 카드는 오퍼에서 빠진다
        page.evaluate("""() => {
          GAME.boon.reset();
          GAME.boon.catalog().forEach(c => GAME.boon.grant(c.id, c.max));
        }""")
        full = page.evaluate("() => GAME.boon.offer(6, true)")
        ok(tag + ".maxedNoOffer", full["ok"] is False and full["reason"] == "maxed", full)
        page.evaluate("() => GAME.boon.reset()")

        # --------------------------------------------------- 4) 자동 선택/폴백
        page.evaluate("() => { GAME.boon.reset(); GAME.boon.offer(5); }")
        page.evaluate("() => GAME.boon.tick(16)")
        auto = page.evaluate("() => GAME.boon.state()")
        ok(tag + ".timeoutFallback", auto["picks"] == 1 and auto["open"] is False, auto["stacks"])

        page.evaluate("() => { GAME.boon.reset(); GAME.setAutoSkip(true); }")
        r2 = page.evaluate("() => GAME.boon.offer(5)")
        ok(tag + ".autoShort", r2["auto"] is True and r2["secs"] == 1.2, r2)
        page.evaluate("() => GAME.boon.tick(1.4)")
        st2 = page.evaluate("() => GAME.boon.state()")
        ok(tag + ".autoPicked", st2["picks"] == 1 and st2["open"] is False, st2["stacks"])
        page.evaluate("() => GAME.setAutoSkip(false)")

        # --------------------------------------------- 5) 웨이브 클리어 연동
        # clearWaveAt(n): n웨이브를 세우고 스폰·적을 비워 다음 프레임에 반드시 클리어되게 한다.
        # (예전처럼 killAll+sim 반복에 기대면 스폰 큐에 따라 웨이브가 밀려 결과가 흔들렸다)
        page.evaluate("() => { GAME.boon.reset(); GAME.close(); GAME.setAutoSkip(false); GAME.clearWaveAt(3); GAME.sim(0.1); }")
        wc = page.evaluate("() => GAME.boon.state()")
        ok(tag + ".waveClearOffer", wc["open"] is True and len(wc["offer"] or []) == 3 and wc["wave"] == 3,
           {"wave": wc["wave"], "open": wc["open"], "offer": wc["offer"]})
        page.evaluate("() => GAME.boon.pick(GAME.boon.state().offer[0])")
        ok(tag + ".waveClearPicked", page.evaluate("() => GAME.boon.state().picks") == 1)

        # 4의 배수 웨이브는 어명(모달)이 뜨고 부적 카드는 뜨지 않는다 — 선택창이 겹치지 않음
        page.evaluate("() => { GAME.boon.reset(); GAME.close(); GAME.clearWaveAt(4); GAME.sim(0.1); }")
        w4 = page.evaluate("() => ({boon: GAME.boon.state().open, modal: document.getElementById('modal').classList.contains('on'), wave: GAME.boon.state().wave})")
        ok(tag + ".edictWaveNoBoon", w4["boon"] is False and w4["modal"] is True, w4)
        page.evaluate("() => GAME.close()")

        # 새 스테이지 입궁 = 새 판 → 부적 초기화
        page.evaluate("() => { GAME.boon.reset(); GAME.boon.grant('iron', 2); GAME.close(); GAME.launchStage(); GAME.boon.close(); }")
        ok(tag + ".resetOnStage", page.evaluate("() => { const s = GAME.boon.state(); return s.picks === 0 && s.count === 0; }"))

        page.evaluate("() => GAME.boon.reset()")
        skip = page.evaluate("() => GAME.boon.offer(8, false)")
        ok(tag + ".edictSkipName", skip["ok"] is False and skip["reason"] == "edict", skip)
        ok(tag + ".resetEmpty", page.evaluate("() => GAME.boon.state().picks") == 0)

        # ------------------------------------------------------- EN 한글 누출
        if lang == "en":
            page.evaluate("() => GAME.boon.offer(9)")
            page.wait_for_timeout(250)
            left = page.evaluate(HANGUL_JS)
            ok(tag + ".noHangulSheet", len(left) == 0, "; ".join(left[:4]))
            page.evaluate("() => GAME.boon.close()")

        # ---------------------------------------------------------- 스크린샷
        if shot and lang == "ko" and viewport["width"] == 390:
            page.evaluate("""() => {
              GAME.close(); GAME.setMode('battle'); GAME.killAll(); GAME.setWave(6);
              GAME.moveTo(0, 560); GAME.bannerClear();
              document.getElementById('guide').classList.add('off');
              GAME.boon.reset(); GAME.boon.grant('dragon', 1); GAME.boon.grant('iron', 3); GAME.boon.grant('greed', 2);
              GAME.boon.offer(GAME.state().wave);
            }""")
            page.wait_for_timeout(600)
            page.screenshot(path=os.path.join(SHOTS, "palace-v11-boon-ko.png"))

        if shot and lang == "en" and viewport["width"] == 390:
            page.evaluate("""() => {
              GAME.close(); GAME.setMode('battle'); GAME.killAll(); GAME.setWave(6);
              GAME.moveTo(0, 560); GAME.bannerClear();
              document.getElementById('guide').classList.add('off');
              GAME.boon.reset(); GAME.boon.grant('dragon', 1); GAME.boon.grant('iron', 3); GAME.boon.grant('greed', 2);
              GAME.boon.offer(GAME.state().wave);
            }""")
            page.wait_for_timeout(600)
            page.screenshot(path=os.path.join(SHOTS, "palace-v11-boon-en.png"))

        ok(tag + ".noConsoleErrors", len(errors) == 0, " | ".join(errors[:3]))
        browser.close()
    return rows


def main():
    shot = "--shots" in sys.argv
    rows = []
    rows += run("ko", {"width": 390, "height": 844}, True, shot=shot)
    rows += run("en", {"width": 390, "height": 844}, True, shot=shot)
    rows += run("en", {"width": 1280, "height": 800}, False, lite=True)
    bad = [r for r in rows if not r[1]]
    print("\n%d/%d passed" % (len(rows) - len(bad), len(rows)))
    if bad:
        for r in bad:
            print("  FAILED:", r[0], r[2])
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
