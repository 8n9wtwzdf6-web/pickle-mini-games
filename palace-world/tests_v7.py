#!/usr/bin/env python3
"""궁궐 디펜스 V7 — 1대1 PvP 결투장 검증.

  1) 모달 탭 8종: 로비 · 덱 · 장비 · 결투장 · 임무 · 코드 · 상점 · 소환 (EN: Lobby · Deck · Gear · Arena · Quests · Codes · Shop · Summon)
  2) 전투력 = 장착 덱 4칸(황금 변이 포함) + 장비 4칸 + 신분 — 화면 값과 독립 계산이 일치
  3) 점수 · 승/패 · 등급 5단계(훈련병·수문장·금위군·대장군·어사대장) · localStorage 영구 보관
  4) 상대 3명: 내 전투력과 가까운 순 · 전투력·등급·보상 표시
  5) 도전 → 1대1 대결 연출: 양쪽 HP 바 · 데미지/치명타 숫자 · 전투 기록 · 위인 전용 스킬
  6) 보상: 승리 점수 +25~35 · 옥패 +30~80 · 금전 / 패배 -10(0 아래 없음) · 금전
  7) 등급 상승 판정 · EN 모드 한글 0 · 콘솔 오류 0
  + 스크린샷: downloads/palace-v7-pvp.png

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

# 서버/화면과 무관하게 공개 표만으로 전투력을 다시 계산한다 (화면 값이 공식과 맞는지)
POWER_JS = r"""
() => {
  var d = GAME.deck(), c = GAME.cards(), g = GAME.gear(), t = GAME.gearTable(), s = GAME.state();
  var heroes = {};
  GAME.heroes().forEach(function (h) { heroes[h.id] = h; });
  var p = 100;
  d.deck.forEach(function (id) {
    var h = heroes[id];
    if (!h) return;
    var golden = !!(c[id] && c[id].g);
    p += 40 * h.mul * (golden ? 1.6 : 1);
  });
  var st = { atk: 0, rng: 0, spd: 0, crit: 0 };
  t.forEach(function (it) {
    for (var k in st) if (it.st && it.st[k] && g.eq[it.slot] === it.id) st[k] += it.st[k];
  });
  p += st.atk * 3 + st.rng * 2 + st.spd * 1.5 + st.crit * 2;
  p += (s.rank || 0) * 40;
  return Math.floor(p + 0.5);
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
        ctx = browser.new_context(viewport=viewport, device_scale_factor=2, is_mobile=mobile, has_touch=mobile)
        page = ctx.new_page()
        errors = []
        page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
        page.on("pageerror", lambda e: errors.append(str(e)))
        page.goto(BASE + "?skip=1&lang=" + lang, wait_until="load", timeout=90000)
        page.wait_for_function("() => window.GAME && window.GAME.state().started", timeout=60000)
        page.wait_for_timeout(600)
        tag = lang + "." + str(viewport["width"])
        ok(tag + ".loaded", page.evaluate("() => GAME.state().wave >= 1"), "")

        # ---------------------------------------------------------- 1) 탭 8종
        page.evaluate("() => GAME.openLobby('arena')")
        page.wait_for_timeout(320)
        tabs = page.evaluate("() => [...document.querySelectorAll('#modal .stab')].map(e => e.textContent.trim())")
        expect = (["로비", "덱", "장비", "결투장", "임무", "코드", "상점", "소환"] if lang == "ko"
                  else ["Lobby", "Deck", "Gear", "Arena", "Quests", "Codes", "Shop", "Summon"])
        ok(tag + ".tabs8", tabs == expect, str(tabs))
        panel = page.evaluate("() => document.getElementById('modal').innerText")
        ok(tag + ".arenaTitle", ("1v1 결투장" in panel) if lang == "ko" else ("1v1 Arena" in panel), panel[:40])

        # ---------------------------------------------------------- 2) 전투력 공식
        arena = page.evaluate("() => GAME.arena()")
        expect_power = page.evaluate(POWER_JS)
        ok(tag + ".powerMatches", arena["power"] == expect_power, str(arena["power"]) + "/" + str(expect_power))
        ok(tag + ".powerShown", str(arena["power"]) in panel, str(arena["power"]))
        ok(tag + ".tierStarter", arena["tierIndex"] == 0 and arena["tierKo"] == "훈련병" and arena["tier"] == "Trainee",
           str(arena["tierKo"]))
        tiers = page.evaluate("() => GAME.arenaTiers()")
        ok(tag + ".tiers5", [t["ko"] for t in tiers] == ["훈련병", "수문장", "금위군", "대장군", "어사대장"]
           and [t["en"] for t in tiers] == ["Trainee", "Gatekeeper", "Royal Guard", "Grand General", "Inspector Marshal"],
           str([t["ko"] for t in tiers]))

        # ---------------------------------------------------------- 3) 상대 3명
        ops = arena["opponents"]
        ok(tag + ".opponents3", len(ops) == 3 and len(set(o["key"] for o in ops)) == 3, str([o["key"] for o in ops]))
        pw = [o["power"] for o in ops]
        ok(tag + ".opponentsSorted", pw == sorted(pw), str(pw))
        nearest = page.evaluate("() => GAME.arenaRivals().slice().sort((a,b) => Math.abs(a.power-GAME.arena().power) - Math.abs(b.power-GAME.arena().power)).slice(0,3).map(r => r.power)")
        ok(tag + ".opponentsNearest", sorted(nearest) == sorted(pw), str(nearest) + "/" + str(pw))
        ok(tag + ".opponentsShown", all(str(o["power"]) in panel for o in ops), "")
        reward_txt = ("승리 시 점수 +25~35" if lang == "ko" else "Win: +25~35 pts")
        ok(tag + ".rewardPreview", reward_txt in panel, reward_txt)

        if lite:
            # 데스크톱은 배치·문구만 확인하고 대결 연출은 모바일에서 검중한다
            page.evaluate("() => GAME.close()")
            if lang == "en":
                ok(tag + ".noHangulArena", len(page.evaluate(HANGUL_JS)) == 0, "")
            ok(tag + ".noConsoleErrors", len(errors) == 0, " | ".join(errors[:3]))
            browser.close()
            return rows

        # ---------------------------------------------------------- 4) 위인 결투 (스킬·연출)
        page.evaluate("""() => {
          ['h_yisunsin','h_gangamchan','h_eulji','h_heojun'].forEach(id => GAME.heroGive(id));
          GAME.deck().deck.slice().forEach(id => GAME.unequip(id));
          ['h_yisunsin','h_gangamchan','h_eulji','h_heojun'].forEach(id => GAME.equip(id));
          ['dragon_flame_sword','gwangmu_crown','neon_dragon_cape','storm_spirit_aura'].forEach(id => GAME.gearGive(id));
          GAME.gearEquipBest();
          GAME.arenaReset();
        }""")
        strong_power = page.evaluate("() => ({ arena: GAME.arena().power, expect: null })")
        exp2 = page.evaluate(POWER_JS)
        ok(tag + ".powerRises", strong_power["arena"] == exp2 and exp2 > 900, str(strong_power["arena"]))
        top = page.evaluate("() => GAME.arena().opponents[GAME.arena().opponents.length-1].key")
        res = page.evaluate("(k) => GAME.arenaFight(k, 11, 0.5)", top)
        ok(tag + ".duelRuns", res["actions"] > 3 and res["actions"] <= 60 and len(res["events"]) > 5,
           str(res["actions"]) + "/" + str(len(res["events"])))
        skill_ids = set(e.get("skill") for e in res["events"] if e.get("skill"))
        ok(tag + ".signatureSkills", len(skill_ids) >= 2 and skill_ids.issubset({"crane", "salsu", "gwijoo", "elixir", "hwangsan"}),
           str(skill_ids))
        ok(tag + ".skillEvents", sum(1 for e in res["events"] if e.get("skill")) >= 2, "")
        ok(tag + ".hpBars", all("aHp" in e for e in res["events"] if e["kind"] == "end") and res["aMax"] > 0, "")

        # 승리 보상 (최강 덱 vs 가장 약한 상대)
        page.evaluate("() => { GAME.arenaReset(); GAME.setJade(100); }")
        low = page.evaluate("() => GAME.arena().opponents[0].key")
        jade0 = page.evaluate("() => GAME.jade()")
        money0 = page.evaluate("() => GAME.state().money")
        win = page.evaluate("(k) => GAME.arenaFight(k, 3, 0.5)", low)
        ok(tag + ".winLikely", win["win"] is True, str(win["win"]) + "/" + str(win["aPower"]) + "v" + str(win["bPower"]))
        rw = win["rewards"]
        ok(tag + ".winPoints", 25 <= rw["points"] <= 35 and win["points"] == rw["points"], str(rw["points"]))
        ok(tag + ".winJade", 30 <= rw["jade"] <= 80 and page.evaluate("() => GAME.jade()") == jade0 + rw["jade"], str(rw["jade"]))
        ok(tag + ".winGold", 300 <= rw["gold"] <= 800 and page.evaluate("() => GAME.state().money") >= money0 + rw["gold"],
           str(rw["gold"]))
        ok(tag + ".winRecord", win["wins"] == 1 and win["losses"] == 0, str(win["wins"]) + "/" + str(win["losses"]))

        # 등급 상승: 240점에서 +30 이면 수문장
        page.evaluate("() => { GAME.arenaReset(); GAME.arenaSetPoints(240); }")
        up = page.evaluate("(k) => GAME.arenaFight(k, 3, 0.5)", low)
        ok(tag + ".tierUp", up["tierBefore"] == 0 and up["tierAfter"] == 1 and up["tierUp"] is True and up["points"] >= 265,
           str(up["tierBefore"]) + "->" + str(up["tierAfter"]) + " " + str(up["points"]))
        trang = page.evaluate("() => GAME.arena()")
        ok(tag + ".tierNameNow", trang["tierIndex"] == 1 and trang["tierKo"] == "수문장" and trang["tier"] == "Gatekeeper",
           str(trang["tierKo"]))

        # 패배: 덱·장비를 비우고 최강 상대로 → -10, 0 아래로는 내려가지 않는다
        page.evaluate("""() => {
          GAME.deck().deck.slice().forEach(id => GAME.unequip(id));
          GAME.gearUnequipAll();
          GAME.arenaReset();
          GAME.arenaSetPoints(5);
        }""")
        strongest = page.evaluate("() => GAME.arena().opponents[GAME.arena().opponents.length-1].key")
        lose = page.evaluate("(k) => GAME.arenaFight(k, 1, 0.5)", strongest)
        ok(tag + ".lossRuns", lose["win"] is False and lose["points"] == 0, str(lose["win"]) + "/" + str(lose["points"]))
        ok(tag + ".lossGold", 60 <= lose["rewards"]["gold"] <= 120 and lose["rewards"]["jade"] == 0, str(lose["rewards"]))
        ok(tag + ".lossRecord", lose["losses"] == 1 and lose["wins"] == 0, "")
        floor = page.evaluate("() => GAME.arenaApply(false, 0.5)")
        ok(tag + ".lossFloor", floor["points"] == 0 and floor["reward"]["points"] == -10, str(floor["points"]))

        # ---------------------------------------------------------- 5) 대결 연출 (DOM)
        page.evaluate("""() => {
          ['h_yisunsin','h_gangamchan','h_eulji','h_heojun'].forEach(id => GAME.heroGive(id));
          GAME.deck().deck.slice().forEach(id => GAME.unequip(id));
          ['h_yisunsin','h_gangamchan','h_eulji','h_heojun'].forEach(id => GAME.equip(id));
          GAME.arenaReset(); GAME.arenaSetPoints(0);
        }""")
        page.evaluate("() => GAME.openLobby('arena')")
        page.wait_for_timeout(250)
        page.evaluate("() => GAME.arenaPlay(GAME.arena().opponents[1].key)")
        page.wait_for_timeout(300)
        dom = page.evaluate("""() => {
          const m = document.getElementById('modal');
          return {
            stage: !!document.getElementById('duelStage'),
            bars: !!document.getElementById('dbarA') && !!document.getElementById('dbarB'),
            heroes: m.querySelectorAll('.dHero').length,
            vs: !!m.querySelector('.duelVS'),
            log: (document.getElementById('duelLog') || {}).innerText || ''
          };
        }""")
        ok(tag + ".duelDom", dom["stage"] and dom["bars"] and dom["heroes"] >= 5 and dom["vs"], str(dom)[:80])
        page.wait_for_timeout(1900)
        mid = page.evaluate("""() => ({
          log: (document.getElementById('duelLog') || {}).innerText || '',
          dmg: document.querySelectorAll('.dmgPop').length,
          widthA: (document.getElementById('dbarA') || {style:{}}).style.width,
          widthB: (document.getElementById('dbarB') || {style:{}}).style.width
        })""")
        ok(tag + ".duelLogLines", len(mid["log"].split("\n")) >= 2 and "→" in mid["log"], mid["log"][:50])
        ok(tag + ".duelHpDrops", mid["widthA"] != "100%" or mid["widthB"] != "100%", mid["widthA"] + "/" + mid["widthB"])
        page.click("#duelSkip")
        page.wait_for_timeout(250)
        done = page.evaluate("""() => ({
          res: (document.getElementById('duelRes') || {}).innerText || '',
          btns: [...document.querySelectorAll('#duelBtns [data-a]')].map(b => b.getAttribute('data-a'))
        })""")
        ok(tag + ".duelResult", ("승리" in done["res"] or "패배" in done["res"] or "VICTORY" in done["res"] or "DEFEAT" in done["res"]),
           done["res"][:60])
        ok(tag + ".duelResultReward", ("점수" in done["res"] or "pts" in done["res"]), done["res"][:60])
        ok(tag + ".duelButtons", "arenaback" in done["btns"] and "arenachallenge" in done["btns"], str(done["btns"]))

        # ---------------------------------------------------------- 6) 다국어
        if lang == "en":
            page.evaluate("() => GAME.openLobby('arena')")
            page.wait_for_timeout(280)
            left = page.evaluate(HANGUL_JS)
            ok(tag + ".noHangulArena", len(left) == 0, "; ".join(left[:4]))
            page.evaluate("() => GAME.arenaInstant(GAME.arena().opponents[0].key)")
            page.wait_for_timeout(300)
            ld = page.evaluate(HANGUL_JS)
            ok(tag + ".noHangulDuel", len(ld) == 0, "; ".join(ld[:4]))
            page.wait_for_timeout(150)
            lr = page.evaluate(HANGUL_JS)
            ok(tag + ".noHangulResult", len(lr) == 0, "; ".join(lr[:4]))
            page.evaluate("() => GAME.close()")
            page.wait_for_timeout(150)
            ok(tag + ".noHangulHud", len(page.evaluate(HANGUL_JS)) == 0, "")

        # ---------------------------------------------------------- 7) 영구 보관
        page.evaluate("() => { GAME.arenaReset(); GAME.arenaSetPoints(760); GAME.arenaSetRecord(7, 3); }")
        page.wait_for_timeout(120)
        keyjson = page.evaluate("() => localStorage.getItem('palace_def_arena_v7')")
        ok(tag + ".saved", keyjson is not None and "760" in keyjson, str(keyjson))
        page.reload(wait_until="load", timeout=90000)
        window = page.wait_for_function("() => window.GAME && window.GAME.state().started", timeout=60000)
        page.wait_for_timeout(400)
        after = page.evaluate("() => GAME.arena()")
        ok(tag + ".persist", after["points"] == 760 and after["wins"] == 7 and after["losses"] == 3
           and after["tierIndex"] == 2, str(after["points"]) + "/" + str(after["tierIndex"]))

        # ---------------------------------------------------------- 8) 스크린샷
        if shot and lang == "ko" and viewport["width"] == 390:
            page.evaluate("""() => {
              ['h_yisunsin','h_gangamchan','h_eulji','h_heojun'].forEach(id => GAME.heroGive(id));
              GAME.deck().deck.slice().forEach(id => GAME.unequip(id));
              ['h_yisunsin','h_gangamchan','h_eulji','h_heojun'].forEach(id => GAME.equip(id));
              ['dragon_flame_sword','gwangmu_crown','neon_dragon_cape','storm_spirit_aura'].forEach(id => GAME.gearGive(id));
              GAME.gearEquipBest();
              GAME.arenaReset(); GAME.arenaSetPoints(1180); GAME.arenaSetRecord(12, 4);
              GAME.openLobby('arena');
            }""")
            page.wait_for_timeout(600)
            page.screenshot(path=os.path.join(SHOTS, "palace-v7-pvp-panel.png"))
            page.evaluate("() => GAME.arenaPlay(GAME.arena().opponents[1].key)")
            page.wait_for_timeout(1500)
            page.screenshot(path=os.path.join(SHOTS, "palace-v7-pvp.png"))

        ok(tag + ".noConsoleErrors", len(errors) == 0, " | ".join(errors[:3]))
        browser.close()
    return rows


def main():
    rows = []
    only = os.environ.get("V7_ONLY", "")
    if only in ("", "ko"):
        rows += run("ko", {"width": 390, "height": 844}, True, shot=True)
    if only in ("", "en"):
        rows += run("en", {"width": 390, "height": 844}, True)
    if only in ("", "desk"):
        rows += run("en", {"width": 1280, "height": 800}, False, lite=True)
    fails = sum(1 for _n, p, _d in rows if not p)
    for name, passed, detail in rows:
        if not passed:
            print("FAIL " + name + (("  " + str(detail)) if detail else ""))
    print(f"\n{len(rows) - fails}/{len(rows)} passed")
    return 0 if fails == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
