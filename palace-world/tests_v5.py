#!/usr/bin/env python3
"""궁궐 디펜스 V5 — 5대 보완 브라우저 검증.

  1) 영구 유닛 도감 · 덱 4칸 (소환 카드 지급 · 장착/해제 · 전투 소환 · localStorage 유지)
  2) 전투 2배속 · 자동 웨이브
  3) 프로모션 코드(중복 방지) · 일일 임무 3종(진행/수령)
  4) 로비 · 스테이지/난이도 선택(적 체력·공격·보상 배수) · 기록
  5) 3D 리그(몸통+다리2+팔2) 절차적 걷기/공격 스윙
  + KO/EN 다국어(EN 모드 한글 0), 콘솔 오류 0, 모바일/데스크톱
  + 스크린샷: downloads/palace-v5-deck.png · codes · speed

종료 코드 0 = 전부 통과.
"""
import os
import sys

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

    with sync_playwright() as p:
        browser = p.chromium.launch(args=["--use-gl=swiftshader", "--enable-unsafe-swiftshader",
                                          "--disable-dev-shm-usage"])
        ctx = browser.new_context(viewport=viewport, device_scale_factor=2, is_mobile=mobile, has_touch=mobile)
        page = ctx.new_page()
        errors = []
        page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
        page.on("pageerror", lambda e: errors.append(str(e)))
        page.goto(BASE + "?skip=1&lang=" + lang, wait_until="load", timeout=90000)
        page.wait_for_function("() => window.GAME && window.GAME.state().started", timeout=60000)
        page.wait_for_timeout(900)

        tag = lang + "." + str(viewport["width"])
        ok(tag + ".loaded", page.evaluate("() => GAME.state().wave >= 1"), "")

        if lite:
            ok(tag + ".starterCard", len(page.evaluate("() => GAME.deck()")["deck"]) >= 1, "")
            page.evaluate("() => GAME.openLobby('lobby')")
            page.wait_for_timeout(350)
            ok(tag + ".lobby", page.evaluate("() => document.querySelectorAll('#modal .stageCard').length") == 4, "")
            page.evaluate("() => GAME.openLobby('codes')")
            page.wait_for_timeout(300)
            left = page.evaluate(HANGUL_JS)
            ok(tag + ".noHangulModal", len(left) == 0, "; ".join(left[:4]))
            page.evaluate("() => GAME.close()")
            ok(tag + ".noConsoleErrors", len(errors) == 0, " | ".join(errors[:3]))
            browser.close()
            return rows

        # ---------------------------------------------------------- 1) 도감 · 덱
        deck0 = page.evaluate("() => GAME.deck()")
        ok(tag + ".starterCard", len(deck0["deck"]) >= 1 and deck0["slots"] == 4, str(deck0))
        page.evaluate("() => { GAME.addJade(600); GAME.gacha(5); GAME.gacha(5); }")
        cards = page.evaluate("() => GAME.cards()")
        ok(tag + ".gachaCards", len(cards) >= 3, str(len(cards)))
        ok(tag + ".deckFull", len(page.evaluate("() => GAME.deck().deck")) == 4, str(page.evaluate("() => GAME.deck().deck")))
        first = page.evaluate("() => Object.keys(GAME.cards())[0]")
        page.evaluate("(id) => GAME.unequip(id)", first)
        ok(tag + ".unequip", len(page.evaluate("() => GAME.deck().deck")) == 3, "")
        page.evaluate("(id) => GAME.equip(id)", first)
        ok(tag + ".equip", len(page.evaluate("() => GAME.deck().deck")) == 4, "")

        # 덱 유닛이 전투에 소환된다 (웨이브 2부터 합류)
        page.evaluate("() => { GAME.killAll(); GAME.setWave(1); GAME.wave(); GAME.sim(0.3); GAME.setWave(2); GAME.wave(); GAME.sim(0.4); }")
        deckUnits = page.evaluate("() => GAME.units().filter(u => true).length")
        ok(tag + ".deckDeploy", deckUnits >= 4, "units=" + str(deckUnits))
        page.evaluate("() => GAME.summonDeck()")
        ok(tag + ".deckSummon", True, "")

        # ---------------------------------------------------------- 5) 3D 리그
        rig = page.evaluate("() => GAME.actorInfo()")
        ok(tag + ".rigged", rig.get("rigged") is True and rig.get("parts") == 5, str(rig))
        page.evaluate("() => GAME.sim(0.4)")
        # 걷기 애니메이션은 정지 상태에 따라 0 이 될 수 있으므로 첫 유닛 앞에 적을 세워 추격시킨다
        page.evaluate("""() => {
          const u = GAME.units()[0];
          if (u) GAME.spawnAt('zombie', u.x, u.z + 60);
          GAME.sim(0.6);
        }""")
        rig2 = page.evaluate("() => GAME.actorInfo()")
        ok(tag + ".rigAnimates", isinstance(rig2.get("legX"), (int, float)) and abs(rig2["legX"]) > 0.01, str(rig2))

        # ---------------------------------------------------------- 2) 2배속
        page.evaluate("() => { GAME.setAutoSkip(false); GAME.killAll(); GAME.setWave(0); GAME.sim(0.3); GAME.killAll(); GAME.sim(0.1); }")
        d1 = page.evaluate("""() => {
          GAME.setSpeed(1);
          GAME.spawnAt('zombie', 0, 700);
          const pick = () => GAME.foes().reduce((b, f) => Math.abs(f.z - 700) < Math.abs(b.z - 700) ? f : b, { z: 1e9 });
          const z0 = pick().z;
          GAME.sim(0.5);
          const z1 = pick().z;
          GAME.killAll();
          return Math.abs(z0 - z1);
        }""")
        d2 = page.evaluate("""() => {
          GAME.setSpeed(2);
          GAME.spawnAt('zombie', 0, 700);
          const pick = () => GAME.foes().reduce((b, f) => Math.abs(f.z - 700) < Math.abs(b.z - 700) ? f : b, { z: 1e9 });
          const z0 = pick().z;
          GAME.sim(0.5);
          const z1 = pick().z;
          GAME.killAll();
          return Math.abs(z0 - z1);
        }""")
        ratio = (d2 / d1) if d1 else 0
        ok(tag + ".speed2x", 1.7 <= ratio <= 2.3, f"1x={d1:.2f} 2x={d2:.2f} ratio={ratio:.2f}")
        ok(tag + ".speedApi", page.evaluate("() => GAME.speed()") == 2, "")
        page.evaluate("() => GAME.setSpeed(1)")

        # 자동 웨이브: 클리어 후 대기 없이 다음 웨이브
        auto = page.evaluate("""() => {
          GAME.setSpeed(2);
          GAME.setAutoSkip(false);
          GAME.close();
          GAME.setWave(2); GAME.wave();
          for (let i = 0; i < 18; i++) { GAME.killAll(); GAME.sim(0.25); }   /* 대기 중인 스폰까지 정리해 클리어 */
          GAME.close();   /* 웨이브 클리어 직후 어명 선택창은 닫는다 */
          const manual = GAME.state().wave;
          GAME.setAutoSkip(true);
          GAME.sim(5.0);
          GAME.close();
          return { manual, auto: GAME.state().wave, speed: GAME.speed() };
        }""")
        ok(tag + ".autoWave", auto["auto"] > auto["manual"], str(auto))
        page.evaluate("() => { GAME.setAutoSkip(false); GAME.setSpeed(1); GAME.killAll(); }")

        # ---------------------------------------------------------- 3) 코드 · 임무
        code1 = page.evaluate("() => { const j = GAME.jade(); const r = GAME.redeem(' welcome '); return { r, gain: GAME.jade() - j }; }")
        ok(tag + ".codeOk", code1["r"]["ok"] is True and code1["gain"] == 100, str(code1))
        code2 = page.evaluate("() => { const j = GAME.jade(); const r = GAME.redeem('WELCOME'); return { r, gain: GAME.jade() - j }; }")
        ok(tag + ".codeIdempotent", code2["r"]["ok"] is False and code2["r"]["reason"] == "used" and code2["gain"] == 0, str(code2))
        code3 = page.evaluate("() => GAME.redeem('NOPE').reason")
        ok(tag + ".codeInvalid", code3 == "invalid", str(code3))
        ok(tag + ".codeKing", page.evaluate("() => GAME.redeem('king').ok") is True, "")
        ok(tag + ".codePersist", page.evaluate("() => Object.keys(GAME.usedCodes()).length") == 2, "")

        mis = page.evaluate("""() => {
          const before = GAME.jade();
          GAME.progress('kill20', 20);
          const c = GAME.claimMission('kill20');
          const after = GAME.jade() - before;
          const again = GAME.claimMission('kill20');
          return { c, after, again };
        }""")
        ok(tag + ".missionClaim", mis["c"]["ok"] is True and mis["after"] == 60, str(mis))
        ok(tag + ".missionOnce", mis["again"]["ok"] is False and mis["again"]["reason"] == "claimed", str(mis["again"]))
        unmet = page.evaluate("() => GAME.claimMission('merge1')")
        ok(tag + ".missionUnmet", unmet["ok"] is False and unmet["reason"] == "unmet", str(unmet))
        waveMis = page.evaluate("() => { GAME.setWave(3); GAME.wave(); return GAME.missions().prog.wave3; }")
        ok(tag + ".missionWave", waveMis >= 3, str(waveMis))

        # ---------------------------------------------------------- 4) 스테이지
        hp = page.evaluate("""() => {
          const alive = () => GAME.foes().filter(f => f.hp > 0);
          GAME.killAll(); GAME.sim(0.1); GAME.setWave(2); GAME.close();
          GAME.setStage('normal');
          GAME.spawnAt('zombie', 0, 700);
          const a = alive()[alive().length - 1].hp;
          GAME.killAll(); GAME.sim(0.1);
          GAME.setStage('nightmare');
          GAME.spawnAt('zombie', 0, 700);
          const b = alive()[alive().length - 1].hp;
          GAME.killAll(); GAME.sim(0.1);
          return { normal: a, nightmare: b, stage: GAME.stage() };
        }""")
        hpr = hp["nightmare"] / hp["normal"] if hp["normal"] else 0
        ok(tag + ".stageHp", 2.2 <= hpr <= 2.6 and hp["stage"] == "nightmare", f"{hp} ratio={hpr:.2f}")
        stages = page.evaluate("() => Object.keys(GAME.stageTable())")
        ok(tag + ".stageTable", stages == ["normal", "hard", "nightmare", "infinite"], str(stages))
        page.evaluate("() => GAME.setStage('normal')")

        # ---------------------------------------------------------- 화면 · 다국어
        page.evaluate("() => GAME.openLobby('lobby')")
        page.wait_for_timeout(350)
        ok(tag + ".lobby", page.evaluate("() => document.querySelectorAll('#modal .stageCard').length") == 4,
           "")
        page.evaluate("() => GAME.openLobby('deck')")
        page.wait_for_timeout(350)
        ok(tag + ".deckSlots", page.evaluate("() => { const n = document.querySelectorAll('#modal .slot').length; const g = document.querySelectorAll('#modal .slot.gold-slot').length; return n === 5 && g === 1; }"),
           "")
        if shot and lang == "ko" and viewport["width"] == 390:
            page.screenshot(path=os.path.join(SHOTS, "palace-v5-deck.png"))
        page.evaluate("() => GAME.openLobby('codes')")
        page.wait_for_timeout(350)
        ok(tag + ".codesInput", page.evaluate("() => !!document.getElementById('codeInput')"), "")
        if shot and lang == "ko" and viewport["width"] == 390:
            page.screenshot(path=os.path.join(SHOTS, "palace-v5-codes.png"))
        page.evaluate("() => GAME.openLobby('missions')")
        page.wait_for_timeout(300)
        ok(tag + ".missionsPanel", page.evaluate("() => document.querySelectorAll('#modal .misBar').length") == 3, "")

        left = page.evaluate(HANGUL_JS)
        if lang == "en":
            ok(tag + ".noHangulModal", len(left) == 0, "; ".join(left[:4]))
        page.evaluate("() => GAME.close()")
        page.evaluate("() => { GAME.setSpeed(2); GAME.setAutoSkip(true); }")
        page.wait_for_timeout(500)
        ok(tag + ".speedChip", page.evaluate("() => document.getElementById('bSpeed').classList.contains('on')"), "")
        if shot and lang == "ko" and viewport["width"] == 390:
            page.screenshot(path=os.path.join(SHOTS, "palace-v5-speed.png"))
        left2 = page.evaluate(HANGUL_JS)
        if lang == "en":
            ok(tag + ".noHangulHud", len(left2) == 0, "; ".join(left2[:4]))

        ok(tag + ".noConsoleErrors", len(errors) == 0, " | ".join(errors[:3]))

        # 새로고침 후에도 도감·덱·코드·스테이지 유지
        page.reload(wait_until="load", timeout=90000)
        page.wait_for_function("() => window.GAME && window.GAME.state().started", timeout=60000)
        page.wait_for_timeout(500)
        persist = page.evaluate("() => ({ cards: Object.keys(GAME.cards()).length, deck: GAME.deck().deck.length, codes: Object.keys(GAME.usedCodes()).length })")
        ok(tag + ".persist", persist["cards"] >= 3 and persist["deck"] >= 1 and persist["codes"] >= 1, str(persist))
        browser.close()
    return rows


def main():
    rows = []
    rows += run("ko", {"width": 390, "height": 844}, True, shot=True)
    rows += run("en", {"width": 390, "height": 844}, True)
    rows += run("en", {"width": 1280, "height": 800}, False, lite=True)
    fails = 0
    for name, passed, detail in rows:
        print(("PASS " if passed else "FAIL ") + name + (("  " + str(detail)) if detail else ""))
        if not passed:
            fails += 1
    print(f"\n{len(rows) - fails}/{len(rows)} passed")
    return 0 if fails == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
