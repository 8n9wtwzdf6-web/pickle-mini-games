#!/usr/bin/env python3
"""궁궐 디펜스 V4 — 옥패 수익화 · 소환 · KO/EN 다국어 브라우저 검증.

  · 옥패: 시작 50 · 1회 소환 50 · 5회 소환 225 · 천장 40(행운의 옥패 30) 카운터
  · 상점/소환 모달: 상품 3종 · 게임패스 3종 · 결과 카드 렌더
  · 다국어: ?lang=ko 는 한국어, ?lang=en 은 (HUD·상점·소환·가이드에) 한글 0개
  · 모바일(390x844)·데스크톱 모두 콘솔 오류 0
종료 코드 0 = 전부 통과.
"""
import os
import sys

from playwright.sync_api import sync_playwright

HERE = os.path.dirname(os.path.abspath(__file__))
BASE = "file://" + os.path.join(HERE, "index.html")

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
    if (v && /[가-힣]/.test(v)) bad.push(v.trim().slice(0, 80));
  }
  return [...new Set(bad)];
}
"""


def run(lang, viewport, mobile):
    rows = []

    def ok(name, passed, detail=""):
        rows.append((name, bool(passed), detail))

    with sync_playwright() as p:
        browser = p.chromium.launch(args=["--use-gl=swiftshader", "--enable-unsafe-swiftshader",
                                          "--disable-dev-shm-usage"])
        page = browser.new_page(viewport=viewport, device_scale_factor=2, is_mobile=mobile, has_touch=mobile)
        errors = []
        page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
        page.on("pageerror", lambda e: errors.append(str(e)))
        page.goto(BASE + "?skip=1&lang=" + lang, wait_until="load", timeout=90000)
        page.wait_for_function("() => window.GAME && window.GAME.state().started", timeout=60000)
        page.wait_for_timeout(1200)

        tag = lang + "." + str(viewport["width"])
        ok(tag + ".loaded", page.evaluate("() => GAME.state().wave >= 1"),
           page.evaluate("() => JSON.stringify(GAME.state())")[:120])
        ok(tag + ".lang", page.evaluate("() => GAME.lang()") == lang, page.evaluate("() => GAME.lang()"))

        # 옥패 · 소환
        ok(tag + ".jadeStart", page.evaluate("() => GAME.jade()") == 50, page.evaluate("() => GAME.jade()"))
        pulls = page.evaluate("() => { const r = GAME.gacha(1); return { n: r.length, jade: GAME.jade(), pity: GAME.pity() }; }")
        ok(tag + ".gacha1", pulls["n"] == 1 and pulls["jade"] == 0, str(pulls))
        ok(tag + ".pityUp", pulls["pity"]["pity"] == 1, str(pulls["pity"]))
        page.evaluate("() => { GAME.addJade(500); }")
        five = page.evaluate("() => { const before = GAME.jade(); const r = GAME.gacha(5); return { n: r.length, spent: before - GAME.jade() }; }")
        # 옥패 60 환급(전설)이 나오면 차감액이 225보다 작아진다
        ok(tag + ".gacha5", five["n"] == 5 and 0 <= five["spent"] <= 225, str(five))
        short = page.evaluate("() => { GAME.setJade(10); const before = GAME.jade(); const r = GAME.gacha(5); return { n: r.length, before: before, after: GAME.jade() }; }")
        ok(tag + ".gachaNoJade", short["n"] == 0 and short["after"] == short["before"], str(short))

        # 상점 · 게임패스(행운의 옥패 → 천장 30)
        page.evaluate("() => GAME.openShop('shop')")
        page.wait_for_timeout(400)
        ok(tag + ".shopOpen", page.evaluate("() => GAME.modalOpen()") is True, "")
        # V9: 영구 게임패스 → 기간제 이용권(1일/7일). 행운의 옥패 1일권(120옥패)
        page.evaluate("() => { GAME.setJade(400); GAME.buyPass('lucky', 24); }")
        page.wait_for_timeout(400)
        ok(tag + ".passLucky", page.evaluate("() => GAME.pity().limit") == 30, page.evaluate("() => GAME.pity().limit"))

        # 소환 탭 · 5회 결과 카드
        page.evaluate("() => GAME.openShop('gacha')")
        page.wait_for_timeout(300)
        cards = page.evaluate("() => document.querySelectorAll('#modal .card').length")
        ok(tag + ".gachaTabCards", cards >= 2, str(cards))

        # 언어: en 은 한글 0개, ko 는 한글 있음
        leftover = page.evaluate(HANGUL_JS)
        if lang == "en":
            ok(tag + ".noHangul", len(leftover) == 0, "; ".join(leftover[:4]))
        else:
            ok(tag + ".koreanHud", len(leftover) > 0, str(leftover[:2]))

        # 언어 토글 왕복
        page.evaluate("() => document.getElementById('bLang').click()")
        page.wait_for_timeout(500)
        flipped = page.evaluate("() => GAME.lang()")
        ok(tag + ".toggle", flipped == ("ko" if lang == "en" else "en"), flipped)
        page.evaluate("() => document.getElementById('bLang').click()")
        page.wait_for_timeout(500)
        ok(tag + ".toggleBack", page.evaluate("() => GAME.lang()") == lang, page.evaluate("() => GAME.lang()"))

        ok(tag + ".noConsoleErrors", len(errors) == 0, " | ".join(errors[:3]))
        browser.close()
    return rows


def main():
    rows = []
    rows += run("ko", {"width": 390, "height": 844}, True)
    rows += run("en", {"width": 390, "height": 844}, True)
    rows += run("en", {"width": 1280, "height": 800}, False)
    fails = 0
    for name, passed, detail in rows:
        print(("PASS " if passed else "FAIL ") + name + (("  " + str(detail)) if detail else ""))
        if not passed:
            fails += 1
    print(f"\n{len(rows) - fails}/{len(rows)} passed")
    return 0 if fails == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
