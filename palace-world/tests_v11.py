#!/usr/bin/env python3
"""궁궐 디펜스 V11 — 이벤트 던전 · 문파 · personal 상점 · Lv.10 장비 · 차수 강화 검증 (사파리 웹)

  1) 이벤트 던전: 경험치 던전(일일 3회·웨이브·보너스) · 3분 무한 웨이브(점수·최고기록) · 필드 월드 보스(리젠 카운트다운·드랍)
  2) 필드 몬스터 보석/장비 드랍: 빛나는 3D 전리품 · 자동 획득 · 드랍 로그
  3) 문파: 창설/가입 · 레벨/공헌도 · 문파 상점(코인) · 문파 PvP(길드전) · 랭킹
  4) 개인 상점(노점): 내 물건 등록/판매(수수료 3%) · 이웃 노점 구매/새로고침
  5) Lv.10 단위 장비 20단계 × 3종 · 단계별 능력치/등급 · 자동 장착
  6) 1~3차 차수 강화: 파랑 #3b82f6 → 빨강 #ef4444 → 보라 #a855f7 (능력치 + 3D 오라/잔상/스킬 색)
  7) HUD 칩 · 패널 5탭 · EN 모드 한글 0 · 영구 보관 · 콘솔 오류 0 · 스크린샷 3장

사용: python3 tests_v11.py [--shots]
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

V11_TABS = ["dungeon", "guild", "stall", "tier", "chasu"]


def run(lang, viewport, mobile, shot=False, lite=False):
    rows = []

    def ok(name, passed, detail=""):
        rows.append((name, bool(passed), detail))
        print(("PASS " if passed else "FAIL ") + name + (("  " + str(detail)) if detail else ""), flush=True)

    with sync_playwright() as p:
        browser = p.chromium.launch(args=["--use-gl=swiftshader", "--enable-unsafe-swiftshader",
                                          "--disable-dev-shm-usage"])
        ctx = browser.new_context(viewport=viewport, device_scale_factor=1, is_mobile=mobile, has_touch=mobile)
        page = ctx.new_page()
        errors = []
        page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
        page.on("pageerror", lambda e: errors.append(str(e)))
        page.goto(BASE + "?skip=1&lang=" + lang, wait_until="load", timeout=90000)
        page.wait_for_function("() => window.GAME && window.GAME.state().started", timeout=60000)
        page.wait_for_timeout(700)
        mark("loaded " + lang + str(viewport["width"]))
        tag = lang + "." + str(viewport["width"])
        page.evaluate("() => { try { localStorage.setItem('palace_v10_job_picked', '1'); } catch (e) {} }")
        page.evaluate("() => { GAME.v10.setGold(90000000); GAME.setJade(90000); }")

        ok(tag + ".version11", page.evaluate("() => GAME.v11.version()") == "11.0",
           page.evaluate("() => GAME.v11.version()"))
        chip = page.evaluate("() => GAME.v11.chip()")
        ok(tag + ".hudChip", chip["built"] is True and chip["y"] < 200 and chip["x"] < 40, str(chip.get("text")))

        if lite:
            for t in V11_TABS:
                page.evaluate("(t) => GAME.v11.panel(t)", t)
                page.wait_for_timeout(120)
                r = page.evaluate("() => document.querySelectorAll('#modal .stab11').length")
                ok(tag + ".panel-" + t, r == 5, r)
            if lang == "en":
                left = page.evaluate(HANGUL_JS)
                ok(tag + ".noHangul", len(left) == 0, "; ".join(left[:4]))
            page.evaluate("() => GAME.close()")
            ok(tag + ".noConsoleErrors", len(errors) == 0, " | ".join(errors[:3]))
            browser.close()
            return rows

        # ------------------------------------------------------- 1) 이벤트 던전
        dg = page.evaluate("() => GAME.v11.dungeons()")
        ok(tag + ".threeDungeons", len(dg) == 3 and [d["id"] for d in dg] == ["exp", "rush", "boss"],
           [d["id"] for d in dg])
        ok(tag + ".tickets", dg[0]["left"] == 3 and dg[0]["tickets"] == 3 and dg[1]["left"] == 5, str([dg[0]["left"], dg[1]["left"]]))
        ok(tag + ".bossCountdown", dg[2]["countdown"].count(":") == 1 or dg[2]["leftMs"] >= 0, str(dg[2]["countdown"]))
        ent = page.evaluate("() => GAME.v11.enter('exp')")
        live = page.evaluate("() => GAME.v11.live()")
        foes = page.evaluate("() => GAME.state().enemies")
        ok(tag + ".expEnter", ent["ok"] is True and ent["left"] == 2 and live["type"] == "exp" and foes >= 6,
           str([ent.get("left"), foes]))
        ok(tag + ".expTimer", ":" in live["time"], live["time"])
        page.evaluate("() => { for (let i = 0; i < 8; i++) { GAME.killAll(); GAME.sim(0.2); if (!GAME.v11.live()) break; } }")
        lv0 = page.evaluate("() => GAME.v11.state()")
        res = page.evaluate("() => { const m = document.getElementById('modal'); return m ? m.innerText : ''; }")
        ok(tag + ".expClear", page.evaluate("() => GAME.v11.live()") is None and lv0["runs"]["exp"] == 1,
           str(lv0["runs"]))
        ok(tag + ".expRewardModal", ("EXP" in res) and ("+" in res), res[:60].replace("\n", " "))
        page.evaluate("() => GAME.close()")
        # 입장권 소진
        page.evaluate("() => { GAME.v11.enter('exp'); GAME.v11.finish(true); GAME.close(); GAME.v11.enter('exp'); GAME.v11.finish(true); GAME.close(); }")
        out = page.evaluate("() => GAME.v11.enter('exp')")
        ok(tag + ".expTicketsOut", out["ok"] is False and out["reason"] == "tickets", str(out))

        # 3분 무한 웨이브
        rush = page.evaluate("() => GAME.v11.enter('rush')")
        ok(tag + ".rushEnter", rush["ok"] is True and rush["dur"] == 180, str(rush.get("dur")))
        page.evaluate("() => { for (let i = 0; i < 5; i++) { GAME.killAll(); GAME.sim(0.6); } }")
        rlive = page.evaluate("() => GAME.v11.live()")
        page.evaluate("() => { const r = GAME.v11.finish(true); window.__rush = r; GAME.close(); }")
        rr = page.evaluate("() => window.__rush")
        best = page.evaluate("() => GAME.v11.state().rushBest")
        ok(tag + ".rushScore", rlive is not None and rlive["kills"] >= 3 and rlive["score"] >= 36,
           str([rlive and rlive["kills"], rlive and rlive["score"]]))
        ok(tag + ".rushBest", rr["score"] > 0 and best["score"] == rr["score"] and rr["gold"] > 0,
           str([rr["score"], best["score"]]))

        # 필드 월드 보스
        b0 = page.evaluate("() => GAME.v11.boss()")
        sp = page.evaluate("() => GAME.v11.spawnBoss()")
        ok(tag + ".fieldBoss", sp is not None and sp["boss"] is True and sp["hp"] > 20000 and sp["scale"] > 3,
           str([sp and sp["hp"], sp and sp["scale"]]))
        kb = page.evaluate("() => GAME.v11.killBoss()")
        b1 = page.evaluate("() => GAME.v11.boss()")
        ok(tag + ".bossKill", kb["dead"] is True and b1["kills"] == 1 and b1["leftMs"] > 150000,
           str([b1["kills"], b1["countdown"]]))

        # ------------------------------------------------------- 2) 필드 드랍
        page.evaluate("() => { GAME.v11.state().loot = []; }")
        n = page.evaluate("() => GAME.v11.drop(60)")
        loot = page.evaluate("() => GAME.v11.lootObjects()")
        log = page.evaluate("() => GAME.v11.lootLog()")
        ok(tag + ".fieldDrop3D", len(loot) >= 1 and loot[0]["y"] > 0.5 and len(log) >= 1,
           str([len(loot), log[0]["ko"] if log else None, n]))
        kinds = set(x["kind"] for x in loot)
        ok(tag + ".lootKinds", kinds <= {"gem", "gear"}, str(kinds))
        page.evaluate("() => GAME.sim(1.6)")
        left_loot = page.evaluate("() => GAME.v11.lootObjects().length")
        ok(tag + ".autoPickup", left_loot < len(loot), str([len(loot), left_loot]))

        # ------------------------------------------------------- 3) 문파
        gl = page.evaluate("() => GAME.v11.guildList()")
        ok(tag + ".guildList", len(gl) == 3 and gl[0]["power"] > 1000000, [g["ko"] for g in gl])
        ok(tag + ".guildNotJoined", page.evaluate("() => GAME.v11.guildInfo()")["joined"] is False, "")
        jn = page.evaluate("() => GAME.v11.guildJoin('cheonha')")
        gi = page.evaluate("() => GAME.v11.guildInfo()")
        ok(tag + ".guildJoin", jn["ok"] is True and gi["joined"] is True and gi["members"] >= 49,
           str([gi["name"], gi["level"], gi["coins"]]))
        c1 = page.evaluate("() => GAME.v11.gcontrib(100000)")
        c2 = page.evaluate("() => GAME.v11.gcontrib(30000)")
        gi2 = page.evaluate("() => GAME.v11.guildInfo()")
        ok(tag + ".guildLevel", c1["level"] == 2 and gi2["level"] == 3 and gi2["contrib"] == 1550,
           str([c1["level"], gi2["level"], gi2["contrib"]]))
        gs = page.evaluate("() => GAME.v11.gshop()")
        locked = [x for x in gs if x["locked"]]
        ok(tag + ".guildShopGate", len(gs) == 7 and len(locked) >= 1, str([x["id"] for x in locked]))
        page.evaluate("() => { GAME.v11.state().guild.coins = 3000; }")
        gate = page.evaluate("() => GAME.v11.gbuy('g_gear100')")
        buy = page.evaluate("() => { const b = GAME.v11.state().guild.coins; const r = GAME.v11.gbuy('g_scroll'); return { b, r, a: GAME.v11.state().guild.coins }; }")
        ok(tag + ".guildShopBuy", gate["ok"] is False and buy["r"]["ok"] is True and buy["a"] == buy["b"] - 500,
           str([gate.get("reason"), buy["r"].get("got")]))
        war = page.evaluate("() => GAME.v11.gwar(true)")
        ok(tag + ".guildWar", war["ok"] is True and war["win"] is True and war["coins"] == 320 and len(war["rounds"]) >= 1,
           str([war["rank"], war["rating"]]))
        rk = page.evaluate("() => GAME.v11.grank()")
        names = [r["ko"] for r in rk]
        ok(tag + ".guildRanking", len(rk) == 3 and len(names) == len(set(names)) and any(r["mine"] for r in rk),
           str([(r["ko"], r["rank"]) for r in rk]))

        # ------------------------------------------------------- 4) Lv.10 장비
        tiers = page.evaluate("() => GAME.v11.tiers()")
        ok(tag + ".twentyTiers", len(tiers) == 20 and tiers[0]["lv"] == 10 and tiers[-1]["lv"] == 200,
           str([tiers[0]["lv"], tiers[-1]["lv"]]))
        ok(tag + ".threeKinds", all(len(t["items"]) == 3 for t in tiers) and
           [i["kind"] for i in tiers[0]["items"]] == ["weapon", "armor", "accessory"], "")
        w10 = tiers[0]["items"][0]["st"]["atk"]
        w200 = tiers[-1]["items"][0]["st"]["atk"]
        ok(tag + ".tierScaling", w200 > w10 * 10 and tiers[-1]["items"][0]["rarity"] == "mythic",
           str([w10, w200]))
        ok(tag + ".tierLock", tiers[-1]["unlocked"] is False, tiers[-1]["lv"])
        g1 = page.evaluate("() => GAME.v11.grant('t40_weapon', 1)")
        page.evaluate("() => GAME.gearEquip('t40_weapon')")
        eq = page.evaluate("() => GAME.v11.gearList().filter(g => g.equipped).map(g => g.id)")
        own = page.evaluate("() => GAME.v11.gearList().filter(g => g.id === 't40_weapon').map(g => g.owned)")
        ok(tag + ".tierGrantEquip", g1["ok"] is True and "t40_weapon" in eq and own == [True], str([g1.get("id"), eq]))
        ti = page.evaluate("() => GAME.v11.tierInfo('t40_weapon')")
        ok(tag + ".tierStats", ti["lv"] == 40 and ti["st"]["atk"] >= 35 and ti["owned"] is True, str(ti["st"]))

        # ------------------------------------------------------- 5) 차수 강화
        ok(tag + ".chasuLocked", page.evaluate("() => GAME.v11.chasuUp('t40_weapon')")["reason"] == "stars", "")
        star = page.evaluate("""() => { for (let i = 0; i < 400; i++) { if (GAME.v10.stars('t40_weapon') >= 40) break; GAME.v10.enhance('t40_weapon'); } return GAME.v10.stars('t40_weapon'); }""")
        c1 = page.evaluate("() => GAME.v11.chasuUp('t40_weapon')")
        page.evaluate("() => GAME.sim(0.2)")
        a1 = page.evaluate("() => GAME.v11.aura()")
        f1 = page.evaluate("() => GAME.v11.fx()")
        ok(tag + ".chasu1", star >= 40 and c1["ok"] is True and c1["n"] == 1 and c1["col"] == "#3b82f6",
           str([star, c1.get("n"), c1.get("col")]))
        ok(tag + ".chasuAuraBlue", a1["visible"] is True and a1["color"] == "#3b82f6" and a1["n"] == 1, str(a1))
        ok(tag + ".chasuTrailBlue", f1["chasu"] == 1 and f1["col"] == "#3b82f6" and f1["slash"]["ghosts"] >= 3, str(f1["col"]))
        c2 = page.evaluate("() => GAME.v11.chasuUp('t40_weapon')")
        c3 = page.evaluate("() => GAME.v11.chasuUp('t40_weapon')")
        page.evaluate("() => GAME.sim(0.2)")
        a3 = page.evaluate("() => GAME.v11.aura()")
        f3 = page.evaluate("() => GAME.v11.fx()")
        mods = page.evaluate("() => GAME.v11.mods()")
        ok(tag + ".chasu2", c2["ok"] is True and c2["col"] == "#ef4444", str(c2.get("col")))
        ok(tag + ".chasu3", c3["ok"] is True and c3["col"] == "#a855f7" and a3["color"] == "#a855f7",
           str([c3.get("col"), a3["color"]]))
        ok(tag + ".chasuMax", page.evaluate("() => GAME.v11.chasuUp('t40_weapon')")["reason"] == "max", "")
        ok(tag + ".chasuBonus", mods["chasuAtkPct"] >= 38 and mods["chasuCrit"] >= 12, str(mods))
        ok(tag + ".chasuVfxColor", f3["vfx"]["ring"] == 0xa855f7 and f3["trail"]["col"] == 0xa855f7, str(f3["vfx"]))
        slash = page.evaluate("() => { GAME.moveTo(0, 700); GAME.spawnAt('zombie', 3, 703); GAME.attack(); return GAME.v11.slash(); }")
        ok(tag + ".chasuAfterimage", slash >= 3, slash)
        skc = page.evaluate("() => GAME.v10.skillCast(0)")
        ok(tag + ".chasuSkill", isinstance(skc, int), skc)

        # ------------------------------------------------------- 6) 개인 상점
        page.evaluate("() => { GAME.setJade(9000); GAME.gearUnequip('weapon'); }")
        lst = page.evaluate("() => GAME.v11.stallList('gear', 't40_weapon', 60000)")
        view = page.evaluate("() => GAME.v11.stall()")
        ok(tag + ".stallList", lst["ok"] is True and lst["listings"] == 1 and view["count"] == 1, str(lst.get("listing", {}).get("price")))
        ok(tag + ".stallRivals", len(view["stalls"]) == 3 and len(view["stalls"][0]["items"]) == 4,
           str([s["ko"] for s in view["stalls"]]))
        srv = page.evaluate("() => GAME.v11.stallServe(true)")
        ok(tag + ".stallServe", srv["ok"] is True and srv["sold"][0]["fee"] == 1800 and srv["gold"] == 58200,
           str([srv["gold"], srv["sold"][0]["net"]]))
        # 두 번째 물건 → 내리기
        page.evaluate("() => { GAME.v11.grant('t50_accessory', 1); GAME.gearUnequip('aura'); }")
        l2 = page.evaluate("() => GAME.v11.stallList('gear', 't50_accessory', 30000)")
        un = page.evaluate("() => GAME.v11.stallUnlist(%d)" % l2["listing"]["id"])
        ok(tag + ".stallUnlist", un["ok"] is True and page.evaluate("() => GAME.v11.stall()")["count"] == 0, "")
        # 보석 등록
        page.evaluate("() => { GAME.v10.gemGive('ruby', 3, 2); }")
        lg = page.evaluate("() => GAME.v11.stallList('gem', 'ruby:3', 9000)")
        ok(tag + ".stallGem", lg["ok"] is True and lg["listing"]["kind"] == "gem", str(lg.get("listing", {}).get("ko")))
        page.evaluate("() => GAME.v11.stallUnlist(%d)" % lg["listing"]["id"])
        # 이웃 노점 구매 (금전/옥패) + 새로고침
        b1 = page.evaluate("() => { const g0 = GAME.state().money; const r = GAME.v11.stallBuy('wang', 0); return { g0, r, g1: GAME.state().money }; }")
        ok(tag + ".stallBuyGold", b1["r"]["ok"] is True and b1["g1"] == b1["g0"] - 168000, str(b1["r"].get("ko")))
        dup = page.evaluate("() => GAME.v11.stallBuy('wang', 0)")
        ok(tag + ".stallSoldOut", dup["ok"] is False and dup["reason"] == "sold", str(dup))
        jb = page.evaluate("() => { const j0 = GAME.jade(); const r = GAME.v11.stallBuy('wang', 2); return { j0, r, j1: GAME.jade() }; }")
        ok(tag + ".stallBuyJade", jb["r"]["ok"] is True and jb["j1"] == jb["j0"] - 120, str([jb["j0"], jb["j1"]]))
        rf = page.evaluate("() => GAME.v11.stallRefresh()")
        ok(tag + ".stallRefresh", rf["ok"] is True and rf["cost"] == 50, str(rf.get("cost")))

        # ------------------------------------------------------- 7) 패널 5탭 + EN
        for t in V11_TABS:
            page.evaluate("(t) => GAME.v11.panel(t)", t)
            page.wait_for_timeout(140)
            r = page.evaluate("() => ({ tabs: document.querySelectorAll('#modal .stab11').length, bytes: document.getElementById('modal').innerHTML.length })")
            ok(tag + ".panel-" + t, r["tabs"] == 5 and r["bytes"] > 1800, str(r["bytes"]))
            if lang == "en":
                left = page.evaluate(HANGUL_JS)
                ok(tag + ".noHangul-" + t, len(left) == 0, "; ".join(left[:4]))
        page.evaluate("() => GAME.close()")
        if lang == "en":
            page.evaluate("() => GAME.v11.sellMenu()")
            page.wait_for_timeout(200)
            left = page.evaluate(HANGUL_JS)
            ok(tag + ".noHangulSell", len(left) == 0, "; ".join(left[:4]))
            page.evaluate("() => GAME.close()")

        # ------------------------------------------------------- 8) 영구 보관
        keep_in = page.evaluate("""() => { const s = GAME.v11.state();
          return { exp: s.tickets.exp, guild: s.guild.id, contrib: s.guild.contrib, best: s.rushBest.score,
            chasu: s.chasu['t40_weapon'] || 0, tier: Object.keys(s.tiers).length, boss: s.boss.kills,
            loot: s.drops, stall: s.stall.listings.length }; }""")
        mark("reloading " + tag)
        page.reload(wait_until="load", timeout=90000)
        page.wait_for_function("() => window.GAME && window.GAME.state().started", timeout=60000)
        page.wait_for_timeout(700)
        keep = page.evaluate("""() => { const s = GAME.v11.state();
          return { exp: s.tickets.exp, guild: s.guild.id, contrib: s.guild.contrib, best: s.rushBest.score,
            chasu: s.chasu['t40_weapon'] || 0, tier: Object.keys(s.tiers).length, boss: s.boss.kills,
            loot: s.drops, stall: s.stall.listings.length }; }""")
        ok(tag + ".persist", keep["guild"] == keep_in["guild"] and keep["contrib"] == keep_in["contrib"] and
           keep["best"] == keep_in["best"] and keep["boss"] == keep_in["boss"], str([keep_in, keep]))
        ok(tag + ".persistGear", keep["chasu"] == 3 and keep["tier"] >= 1 and keep["loot"] >= keep_in["loot"],
           str([keep["chasu"], keep["tier"]]))
        ok(tag + ".persistTickets", keep["exp"] == keep_in["exp"], str([keep_in["exp"], keep["exp"]]))

        # ------------------------------------------------------- 9) 스크린샷
        if shot and lang == "ko" and viewport["width"] == 390:
            page.set_viewport_size({"width": 390, "height": 1240})
            page.evaluate("""() => {
              GAME.close();
              GAME.v10.setGold(99999999); GAME.setJade(99999);
              GAME.v10.job('warrior'); GAME.v10.setZone('z1');
              GAME.v10.addXp(900000);
              GAME.v11.grant('t90_weapon', 2); GAME.v11.grant('t100_armor', 1); GAME.v11.grant('t100_accessory', 1);
              GAME.v11.guildCreate('천하제일'); GAME.v11.gcontrib(120000);
              GAME.v11.gbuy('g_scroll');
              GAME.v11.stallList('gem', 'ruby:3', 9000);
              document.getElementById('guide').classList.add('off');
            }""")
            page.evaluate("() => GAME.v11.panel('dungeon')")
            page.wait_for_timeout(500)
            page.screenshot(path=os.path.join(SHOTS, "_v11_dungeon_raw.png"))
            page.evaluate("() => GAME.v11.panel('guild')")
            page.wait_for_timeout(450)
            page.screenshot(path=os.path.join(SHOTS, "_v11_guild_raw.png"))
            page.evaluate("() => GAME.v11.panel('stall')")
            page.wait_for_timeout(450)
            page.screenshot(path=os.path.join(SHOTS, "_v11_stall_raw.png"))
            page.evaluate("() => GAME.v11.panel('tier')")
            page.wait_for_timeout(450)
            page.screenshot(path=os.path.join(SHOTS, "_v11_tier_raw.png"))
            page.evaluate("() => GAME.v11.panel('chasu')")
            page.wait_for_timeout(450)
            page.screenshot(path=os.path.join(SHOTS, "_v11_chasu_raw.png"))
            # 3D: 3차 보라 오라 + 잔상 + 전리품
            page.set_viewport_size({"width": 390, "height": 1000})
            page.evaluate("""() => {
              GAME.close(); GAME.setMode('battle'); GAME.killAll(); GAME.light('night');
              GAME.moveTo(0, 600);
              GAME.v11.grant('t40_weapon', 1); GAME.gearEquip('t40_weapon');
              for (let i = 0; i < 400; i++) { if (GAME.v10.stars('t40_weapon') >= 40) break; GAME.v10.enhance('t40_weapon'); }
              GAME.v11.chasuUp('t40_weapon'); GAME.v11.chasuUp('t40_weapon'); GAME.v11.chasuUp('t40_weapon');
              GAME.bannerClear();
            }""")
            page.wait_for_timeout(5200)
            page.evaluate("""() => {
              GAME.bannerClear(); GAME.killAll(); GAME.sim(0.2);
              GAME.v11.dropAt(2.4, 601.6, 'gem'); GAME.v11.dropAt(-2.2, 601.0, 'gear');
            }""")
            page.wait_for_timeout(1600)
            page.evaluate("() => { GAME.view(8.6, 3.8, 609.5, 0, 1.5, 600, 54); GAME.sim(0.05); }")
            page.wait_for_timeout(280)
            page.evaluate("() => { GAME.v11.slash(); }")
            page.wait_for_timeout(90)
            page.screenshot(path=os.path.join(SHOTS, "_v11_aura3d_raw.png"))
            # 3D: 진행 중인 경험치 던전 (몬스터 웨이브 · 타이머)
            page.evaluate("""() => {
              GAME.close(); GAME.setMode('battle'); GAME.killAll(); GAME.sim(0.3);
              GAME.light('night'); GAME.moveTo(0, 600); GAME.bannerClear();
              GAME.v11.resetDungeon ? 0 : 0;
              GAME.v11.enter('exp');
            }""")
            page.wait_for_timeout(900)
            page.evaluate("() => { GAME.view(9.5, 5.2, 611, 0, 1.4, 600, 56); GAME.bannerClear(); }")
            page.wait_for_timeout(700)
            page.screenshot(path=os.path.join(SHOTS, "_v11_dungeonlive_raw.png"))
            page.evaluate("() => GAME.close()")
            page.set_viewport_size({"width": 390, "height": 844})
            page.wait_for_timeout(300)

        ok(tag + ".noConsoleErrors", len(errors) == 0, " | ".join(errors[:3]))
        browser.close()
    return rows


def stitch():
    """3장을 가로로 붙여 시안 한 장으로 만든다."""
    try:
        from PIL import Image
    except Exception as e:
        print("PIL 없음 — 합성 건너뜀:", e)
        return
    groups = [
        (["_v11_dungeon_raw.png", "_v11_dungeonlive_raw.png"], "palace-v11-dungeons.png"),
        (["_v11_guild_raw.png", "_v11_stall_raw.png"], "palace-v11-guild-stall.png"),
        (["_v11_tier_raw.png", "_v11_chasu_raw.png", "_v11_aura3d_raw.png"], "palace-v11-tier-aura.png"),
    ]
    for files, out in groups:
        imgs = [Image.open(os.path.join(SHOTS, f)) for f in files if os.path.exists(os.path.join(SHOTS, f))]
        if not imgs:
            continue
        h = max(i.height for i in imgs)
        w = sum(i.width for i in imgs) + 12 * (len(imgs) - 1)
        canvas = Image.new("RGB", (w, h), (8, 10, 18))
        x = 0
        for im in imgs:
            canvas.paste(im, (x, 0))
            x += im.width + 12
        canvas.save(os.path.join(SHOTS, out), quality=93)
        print("stitched", out, canvas.size)
    for f in ["_v11_dungeon_raw.png", "_v11_guild_raw.png", "_v11_stall_raw.png",
              "_v11_tier_raw.png", "_v11_chasu_raw.png", "_v11_aura3d_raw.png", "_v11_dungeonlive_raw.png"]:
        p2 = os.path.join(SHOTS, f)
        if os.path.exists(p2):
            os.remove(p2)


def main():
    shot = "--shots" in sys.argv
    all_rows = []
    all_rows += run("ko", {"width": 390, "height": 844}, True, shot=shot)
    all_rows += run("en", {"width": 390, "height": 844}, True)
    all_rows += run("en", {"width": 1280, "height": 800}, False, lite=True)
    if shot:
        stitch()
    bad = [r for r in all_rows if not r[1]]
    print("\n%d/%d passed" % (len(all_rows) - len(bad), len(all_rows)))
    if bad:
        for r in bad:
            print("  FAILED:", r[0], r[2])
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
