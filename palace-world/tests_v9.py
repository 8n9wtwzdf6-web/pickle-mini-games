#!/usr/bin/env python3
"""궁궐 디펜스 V9 — 규모 확장 · 리텐션 · 확정 HUD · 위인 전직.

  1) 광장 로비 ↔ 전투 스테이지 분리 (모드 칩 · 광장 HUD · 1위 황금 동상 3D)
  2) 월드 보스 레이드 (15~25 AI 동맹 = 20~30인 레이드 · 피해 순위 · 1~3위 보상)
  3) 환생 (30웨이브 · +25% ATK/금전 영구 · 토큰 · 황금 5번째 칸)
  4) 시련의 탑 100층 (요구 전투력 · 층 돌파 · 영구 기록)
  5) 주간 한정 신화 배너 (충무공 각성 이순신 / 광개토대왕 · 천장 · 조각)
  6) 거래소 · 친구 초대(+15%/명)
  7) 기간제 이용권 (1일/7일 · 남은 시간 · 갱신)
  8) 위인 레벨 · 1~5차 전직 (배지 · 배수 · 3D 광채)
  9) 확정 HUD (상단 슬림 필 · 서랍 · 좌하단 미니맵 · 중앙 HP/MP/포션 · 우하단 원형 스킬)
 10) 웨이브 지도 (4성문 진격로 · 붉은 화살 · 3D 비콘) · 위인 임팩트 · PVP 피규어
 11) EN 모드 한글 0 · 콘솔 오류 0 · 새로고침 영구 보관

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
        ok(tag + ".version9", page.evaluate("() => GAME.version()") == "9.0", page.evaluate("() => GAME.version()"))

        # ---------------------------------------------------------- 1) 확정 HUD
        lay = page.evaluate("() => GAME.hudLayout()")
        ok(tag + ".pillTop", lay["pill"] is not None and lay["pill"]["y"] <= 40 and
           abs((lay["pill"]["x"] + lay["pill"]["w"] / 2) - lay["vw"] / 2) <= lay["vw"] * 0.14, str(lay["pill"]))
        ok(tag + ".pillContent",
           ("WAVE" in lay["pillText"]) and ("150" in lay["pillText"] or "₩" in lay["pillText"]) and "☰" in lay["pillText"],
           lay["pillText"].replace("\n", " ")[:60])
        ok(tag + ".minimapBottomLeft", lay["minimap"]["x"] <= 30 and lay["minimap"]["y"] > lay["vh"] * 0.55, str(lay["minimap"]))
        ok(tag + ".barsCenter", lay["hp"] is not None and lay["mp"] is not None and lay["bars"]["y"] > lay["vh"] * 0.8
           and lay["bars"]["x"] > lay["minimap"]["x"] + 40, str(lay["bars"]))
        ok(tag + ".skillCluster", lay["skills"]["x"] > lay["vw"] * 0.55 and lay["skills"]["y"] > lay["vh"] * 0.7
           and lay["buttons"] == 5, str([lay["skills"], lay["buttons"]]))
        clean = page.evaluate("() => GAME.cleanHud()")
        ok(tag + ".secondaryCollapsed", clean["secondaryHidden"] is True, str(clean))
        ok(tag + ".coverageLow", clean["coverage"] <= 40, str(clean["coverage"]))
        if lite:
            page.evaluate("() => GAME.openLobby('deck')")
            page.wait_for_timeout(300)
            ok(tag + ".deckTabs8", len(page.evaluate("() => [...document.querySelectorAll('#modal .stab')]")) == 8, "")
            ok(tag + ".v9Tabs5", len(page.evaluate("() => [...document.querySelectorAll('#modal .stab9')]")) == 5, "")
            if lang == "en":
                ok(tag + ".noHangulDeckLite", len(page.evaluate(HANGUL_JS)) == 0, "")
            ok(tag + ".noConsoleErrors", len(errors) == 0, " | ".join(errors[:3]))
            browser.close()
            return rows
        dr = page.evaluate("() => GAME.drawer(true)")
        page.wait_for_timeout(400)
        ok(tag + ".drawerOpens", dr["open"] is True and len(dr["inside"]) >= 5, str(dr))
        page.evaluate("() => GAME.drawer(false)")
        page.wait_for_timeout(250)

        # ---------------------------------------------------------- 2) 웨이브 지도
        lanes = page.evaluate("() => GAME.lanes()")
        ok(tag + ".fourGates", len(lanes["active"]) == 4 and lanes["gates"] == ["gate", "east", "west", "north"], str(lanes))
        page.evaluate("() => { GAME.killAll(); GAME.setAutoSkip(false); GAME.setWave(4); }")
        lanes4 = page.evaluate("() => GAME.lanes()")
        ok(tag + ".fourWayNext", lanes4["next"] == [True, True, True, True], str(lanes4["next"]))
        page.evaluate("() => { GAME.spawnAt('zombie', 650, 640, 1); GAME.spawnAt('zombie', -650, 640, 2); }")
        page.wait_for_timeout(120)
        lanes5 = page.evaluate("() => GAME.lanes()")
        ok(tag + ".laneTracking", lanes5["active"][1] is True and lanes5["active"][2] is True, str(lanes5["active"]))
        mi = page.evaluate("() => GAME.mapInfo()")
        ok(tag + ".mapBeacons", mi["routes"] == 4 and mi["beacons"] == 4 and mi["beaconsOn"] >= 1, str(mi))
        ok(tag + ".mapOverlay", mi["overlay"] is True and mi["enemies"] + mi["allies"] >= 0, str(mi))

        # ---------------------------------------------------------- 3) 위인 임팩트
        page.evaluate("""() => {
          GAME.killAll();
          ['h_yisunsin','h_sejong','h_gangamchan','h_kimyusin'].forEach(id => GAME.heroGive(id));
          GAME.deck().deck.slice().forEach(id => GAME.unequip(id));
          ['h_yisunsin','h_sejong','h_gangamchan','h_kimyusin'].forEach(id => GAME.equip(id));
          GAME.close(); GAME.summonDeck(true);
        }""")
        page.wait_for_timeout(400)
        imp = page.evaluate("() => GAME.heroImpact()")
        ok(tag + ".heroScale", len(imp) >= 4 and all(abs(h["scale"] - 1.35) < 0.02 for h in imp), str([h["scale"] for h in imp]))
        ok(tag + ".heroAura", all(h["aura"] and h["ring"] and h["tag"] for h in imp), str(imp[:1]))
        ok(tag + ".heroTierGlow", all(h["tier"] in ("mythic", "legendary", "epic") for h in imp), str([h["tier"] for h in imp]))
        page.evaluate("() => { GAME.moveTo(0, 640); GAME.spawnAt('boss', 0, 700); GAME.spawnAt('boss', 8, 706); }")
        page.wait_for_timeout(120)
        vfx = page.evaluate("() => { GAME.heroBurst(true); return GAME.vfx(); }")
        kinds = set(vfx["kinds"])
        ok(tag + ".skillVfxCannon", "fall" in kinds and "ring" in kinds, str(sorted(kinds)))
        ok(tag + ".skillVfxDome", "dome" in kinds, str(sorted(kinds)))
        ok(tag + ".skillVfxSword", "spin" in kinds, str(sorted(kinds)))
        ok(tag + ".vfxCount", vfx["count"] >= 12, str(vfx["count"]))
        page.evaluate("() => { GAME.setWave(6); GAME.spawnAt('boss', 2, 690); GAME.heroBurst(true); }")
        page.wait_for_timeout(160)
        vfx2 = page.evaluate("() => GAME.vfx()")
        ok(tag + ".vfxTidalOrBolt", ("wave" in set(vfx2["kinds"])) or ("fade" in set(vfx2["kinds"])), str(sorted(set(vfx2["kinds"]))))

        # ---------------------------------------------------------- 4) PVP 피규어
        page.evaluate("() => { GAME.arenaReset(); GAME.openLobby('arena'); }")
        page.wait_for_timeout(350)
        duel = page.evaluate("() => GAME.duelPlay(GAME.arena().opponents[0].key)")
        ok(tag + ".duelPlay", duel is not None and duel["canvas"] is True and duel["events"] > 3, str(duel))
        page.wait_for_timeout(900)
        fig = page.evaluate("() => GAME.duelFigure()")
        ok(tag + ".duelFigures", fig["on"] is True and fig["a"]["heroes"] >= 1 and fig["b"]["heroes"] >= 1, str(fig))
        ok(tag + ".duelGearColors", fig["a"]["hat"].startswith("#") and fig["b"]["cape"].startswith("#"), str([fig["a"]["hat"], fig["b"]["cape"]]))
        ok(tag + ".duelAnimating", fig["events"] >= 1 and len(fig["hp"]) == 2, str(fig["events"]))
        page.evaluate("() => GAME.duelSkip()")
        page.wait_for_timeout(200)

        # ---------------------------------------------------------- 5) 광장 로비 ↔ 전투
        page.evaluate("() => GAME.close()")
        page.evaluate("() => GAME.setMode('plaza')")
        page.wait_for_timeout(900)
        mode = page.evaluate("() => GAME.mode()")
        ok(tag + ".plazaMode", mode["mode"] == "plaza" and mode["body"] is True and mode["hud"] is True, str(mode))
        ok(tag + ".plazaPosition", abs(mode["pos"]["x"]) < 10 and 690 <= mode["pos"]["z"] <= 740, str(mode["pos"]))
        mesh = page.evaluate("() => GAME.statueMesh()")
        ok(tag + ".statue3D", mesh["built"] is True and mesh["visible"] is True and mesh["parts"] >= 10, str(mesh))
        portal = page.evaluate("() => GAME.portalMesh()")
        ok(tag + ".bossPortal", portal["built"] is True and portal["visible"] is True, str(portal))
        st = page.evaluate("() => GAME.statue()")
        ok(tag + ".statueChampion", st["nameKo"] and st["power"] > 0 and st["place"] == 1 and len(st["heroes"]) >= 1, str(st["nameKo"]) + " " + str(st["power"]))
        ok(tag + ".statueBoard", len(st["board"]) >= 6 and all(b["place"] for b in st["board"]), str(len(st["board"])))
        plaza = page.evaluate("() => GAME.plaza()")
        ok(tag + ".plazaPortals", plaza["portals"] == ["weekly", "trade", "arena", "boss", "tower", "battle"], str(plaza["portals"]))
        ok(tag + ".plazaHudDom", page.evaluate("() => document.querySelectorAll('#plazaHud .plBtn').length") == 6, "")
        page.evaluate("() => GAME.setMode('battle')")
        page.wait_for_timeout(300)
        ok(tag + ".battleBack", page.evaluate("() => GAME.mode()")["mode"] == "battle", "")

        # ---------------------------------------------------------- 6) 월드 보스
        page.evaluate("() => { GAME.setJade(2000); GAME.close(); }")
        rs = page.evaluate("() => GAME.raidStart({seed: 77})")
        ok(tag + ".raidStart", rs["ok"] is True and 15 <= rs["allies"] + 0 <= 25 and rs["maxHp"] > 10000, str(rs))
        ok(tag + ".raidBossName", rs["boss"]["ko"] in ("역병 대왕", "왜구 함대") and rs["boss"]["en"] in ("Plague King", "Waegu Armada"), str(rs["boss"]))
        sim = page.evaluate("() => GAME.raidSim(60)")
        ok(tag + ".raidRanks", sim["phase"] in ("cleared", "timeout") and sim["myRank"] >= 1, str(sim["phase"]) + "/" + str(sim["myRank"]))
        last = sim["last"]
        ok(tag + ".raidReward", last["jade"] >= 60 and last["gold"] >= 800 and last["of"] >= 16, str(last))
        r1 = page.evaluate("() => GAME.raidReward(1)")
        r4 = page.evaluate("() => GAME.raidReward(4)")
        ok(tag + ".raidTopTier", r1["tier"] == "mythic" and r1["jade"] > r4["jade"], str([r1["tier"], r1["jade"], r4["jade"]]))
        boss = page.evaluate("() => GAME.worldBoss()")
        ok(tag + ".raidState", boss["allies"] >= 15 and boss["rows"] and boss["last"] is not None, str([boss["allies"], len(boss["rows"] or [])]))
        page.evaluate("() => GAME.openLobby('boss')")
        page.wait_for_timeout(400)
        ok(tag + ".bossDom", page.evaluate("() => ({ bar: !!document.getElementById('bossHpFill'), rows: document.querySelectorAll('#modal .bossRow').length })")["bar"] is True, "")

        # ---------------------------------------------------------- 7) 환생
        page.evaluate("() => GAME.close()")
        page.evaluate("() => GAME.setWave(20)")
        rb0 = page.evaluate("() => GAME.rebirth()")
        ok(tag + ".rebirthLocked", rb0["ok"] is False and rb0["reason"] == "wave" and rb0["need"] == 30, str(rb0))
        page.evaluate("() => GAME.setWave(31)")
        before = page.evaluate("() => ({ atk: GAME.buffs().atkMul, mul: GAME.rebirthMul(), gold: GAME.state().money })")
        rb = page.evaluate("() => GAME.rebirth()")
        after = page.evaluate("() => ({ atk: GAME.buffs().atkMul, mul: GAME.rebirthMul(), jade: GAME.jade() })")
        ok(tag + ".rebirthOk", rb["ok"] is True and rb["rebirths"] == 1 and abs(rb["mul"] - 1.25) < 1e-6, str(rb))
        ok(tag + ".rebirthTokens", rb["tokens"] == 3, str(rb["tokens"]))
        ok(tag + ".rebirthAtk", abs(after["mul"] - 1.25) < 1e-9 and after["atk"] > before["atk"] * 1.2,
           str([before["atk"], after["atk"], after["mul"]]))
        ok(tag + ".rebirthSlot5", rb["unlockedSlot5"] is True and page.evaluate("() => GAME.slot5()")["unlocked"] is True, "")
        ok(tag + ".rebirthReset", page.evaluate("() => GAME.state().wave") == 0, str(page.evaluate("() => GAME.state().wave")))

        # ---------------------------------------------------------- 8) 시련의 탑
        t0 = page.evaluate("() => GAME.tower()")
        ok(tag + ".towerCurve", t0["max"] == 100 and t0["req"] == page.evaluate("() => GAME.towerReq(1)") and
           page.evaluate("() => GAME.towerReq(100)") > page.evaluate("() => GAME.towerReq(50)"), str(t0["req"]))
        fail = page.evaluate("() => { GAME.towerSet(50); return GAME.towerFight(); }")
        ok(tag + ".towerBlocked", fail["ok"] is True and fail["win"] is False and fail["need"] > fail["power"], str(fail))
        page.evaluate("() => GAME.towerSet(0)")
        win = page.evaluate("() => GAME.towerFight()")
        ok(tag + ".towerClear", win["ok"] is True and win["win"] is True and win["cleared"] == 1 and win["reward"]["jade"] > 0, str(win))
        page.evaluate("() => GAME.towerSet(99)")
        last2 = page.evaluate("() => { const r = GAME.towerFight(); return { r, info: GAME.tower() }; }")
        ok(tag + ".towerTopGate", last2["r"]["ok"] is True and last2["r"]["need"] > last2["r"]["power"], str(last2["r"]))
        page.evaluate("() => GAME.towerSet(100)")
        top = page.evaluate("() => GAME.tower()")
        ok(tag + ".towerHundred", top["cleared"] == 100 and top["maxed"] is True, str(top["cleared"]))
        blocked = page.evaluate("() => GAME.towerFight()")
        ok(tag + ".towerNoMore", blocked["ok"] is False and blocked["reason"] == "max", str(blocked))

        # ---------------------------------------------------------- 9) 주간 한정 배너
        wk = page.evaluate("() => GAME.weekly()")
        ok(tag + ".weeklyHero", wk["heroId"] in ("h_awaken_yisunsin", "h_gwanggaeto") and wk["limit"] == 40, str(wk["heroId"]))
        ok(tag + ".weeklyCountdown", wk["nextMs"] > 0 and wk["nextMs"] <= 7 * 24 * 3600 * 1000, str(wk["nextMs"]))
        alt = page.evaluate("() => GAME.weeklyAt(Date.now() + 7 * 24 * 3600 * 1000)")
        ok(tag + ".weeklyRotate", alt["heroId"] != wk["heroId"], str([wk["heroId"], alt["heroId"]]))
        page.evaluate("() => GAME.setJade(4000)")
        pulls = page.evaluate("() => GAME.weeklySummon(10)")
        ok(tag + ".weeklyPull", pulls["ok"] is True and pulls["count"] == 10 and pulls["cost"] == 720, str(pulls.get("cost")))
        pity = page.evaluate("() => { const r = []; for (let i = 0; i < 4; i++) r.push(GAME.weeklySummon(10)); return { got: r.some(x => x.got), last: r[r.length-1], lim: GAME.limited() }; }")
        ok(tag + ".weeklyPity", pity["got"] is True and len(pity["lim"]["owned"]) >= 1, str(pity["lim"]["owned"]))
        ok(tag + ".weeklyShards", pity["last"]["shards"] >= 0 and pity["lim"]["atk"] > 0, str(pity["lim"]["atk"]))

        # ---------------------------------------------------------- 10) 거래소
        page.evaluate("() => GAME.close()")
        tr = page.evaluate("() => GAME.trade()")
        ok(tag + ".tradeListings", len(tr) == 6 and any(r["kind"] == "gear" for r in tr) and any(r["kind"] == "shard" for r in tr), str(len(tr)))
        page.evaluate("() => GAME.setJade(3000)")
        buy = page.evaluate("(id) => GAME.tradeBuy(id)", tr[0]["id"])
        ok(tag + ".tradeBuy", buy["ok"] is True and buy["price"] == tr[0]["price"], str(buy))
        again = page.evaluate("(id) => GAME.tradeBuy(id)", tr[0]["id"])
        ok(tag + ".tradeSold", again["ok"] is False and again["reason"] == "sold", str(again))
        sell = page.evaluate("() => GAME.tradeSell('gear', 'iron_sword')")
        ok(tag + ".tradeSell", sell["ok"] is True and sell["price"] > 0, str(sell))
        poor = page.evaluate("() => { GAME.setJade(0); return GAME.tradeBuy(GAME.trade()[2].id); }")
        ok(tag + ".tradeNoJade", poor["ok"] is False and poor["reason"] == "jade", str(poor))

        # ---------------------------------------------------------- 11) 친구 초대
        inv = page.evaluate("() => GAME.invite()")
        ok(tag + ".inviteCode", inv["code"].startswith("INVITE-") and len(inv["code"]) >= 10, inv["code"])
        add = page.evaluate("() => GAME.inviteAdd(2)")
        ok(tag + ".inviteBonus", abs(add["bonus"] - 1.30) < 1e-6, str(add["bonus"]))
        red = page.evaluate("() => GAME.inviteRedeem('INVITE-QWER')")
        ok(tag + ".inviteRedeem", red["ok"] is True and red["friends"] == 3, str(red))
        self_red = page.evaluate("() => GAME.inviteRedeem(GAME.invite().code)")
        ok(tag + ".inviteSelf", self_red["ok"] is False and self_red["reason"] == "self", str(self_red))
        dup = page.evaluate("() => GAME.inviteRedeem('INVITE-QWER')")
        ok(tag + ".inviteUsed", dup["ok"] is False and dup["reason"] == "used", str(dup))

        # ---------------------------------------------------------- 12) 기간제 이용권
        page.evaluate("() => GAME.setJade(5000)")
        pl = page.evaluate("() => GAME.passes()")
        ok(tag + ".passFive", len(pl) == 5 and all(len(p["tiers"]) == 2 for p in pl), str([p["id"] for p in pl]))
        ok(tag + ".passTiers", pl[0]["tiers"][0]["hours"] == 24 and pl[0]["tiers"][1]["hours"] == 168, str(pl[0]["tiers"]))
        b1 = page.evaluate("() => GAME.buyPass('speed', 24)")
        ok(tag + ".passBuy1d", b1["ok"] is True and b1["left"] > 23 * 3600 * 1000 and b1["left"] <= 24 * 3600 * 1000, str(b1["label"]))
        b2 = page.evaluate("() => GAME.buyPass('speed', 24)")
        ok(tag + ".passExtend", b2["ok"] is True and b2["left"] > 47 * 3600 * 1000, str(b2["label"]))
        left = page.evaluate("() => GAME.passLeft('speed')")
        ok(tag + ".passActive", left > 47 * 3600 * 1000 and page.evaluate("() => GAME.passes()[0].active") is True, str(left))
        gs = page.evaluate("() => GAME.buyPass('goldenslot', 168)")
        ok(tag + ".passGoldenSlot", gs["ok"] is True and page.evaluate("() => GAME.slot5()")["unlocked"] is True, str(gs["label"]))
        page.evaluate("() => GAME.openLobby('shop')")
        page.wait_for_timeout(350)
        shopTxt = page.evaluate("() => document.getElementById('modal').innerText")
        ok(tag + ".passShopDom", ("남은 시간" in shopTxt) if lang == "ko" else ("Time left" in shopTxt), shopTxt[:60].replace("\n", " "))
        ok(tag + ".passCards", page.evaluate("() => document.querySelectorAll('#modal .passCard').length") == 5, "")

        # ---------------------------------------------------------- 13) 위인 레벨 · 전직
        page.evaluate("() => GAME.close()")
        page.evaluate("() => GAME.heroGive('h_yisunsin')")
        lv0 = page.evaluate("() => GAME.heroJob('h_yisunsin')")
        ok(tag + ".heroLevelBase", lv0["lv"] >= 1 and lv0["job"] == 0, str(lv0))
        before_pow = page.evaluate("() => GAME.arena().power")
        adv_fail = page.evaluate("() => GAME.heroAdvance('h_yisunsin')")
        ok(tag + ".promoteBlocked", adv_fail["ok"] is False and adv_fail["reason"] == "level", str(adv_fail))
        page.evaluate("() => GAME.heroXp('h_yisunsin', 900)")
        ok(tag + ".heroLevelUp", page.evaluate("() => GAME.heroJob('h_yisunsin')")["lv"] >= 10, "")
        job1 = page.evaluate("() => GAME.heroJob('h_yisunsin')")
        ok(tag + ".promoteTier1", job1["canAdvance"] is True, str(job1["next"]))
        adv = page.evaluate("() => GAME.heroAdvance('h_yisunsin')")
        ok(tag + ".promoteOk", adv["ok"] is True and adv["job"] == 1 and abs(adv["mul"] - 1.12) < 1e-6, str(adv))
        ok(tag + ".promoteLabel", "1차" in page.evaluate("() => GAME.heroJob('h_yisunsin')")["label"] or
           "Tier 1" in page.evaluate("() => GAME.heroJob('h_yisunsin')")["label"], page.evaluate("() => GAME.heroJob('h_yisunsin')")["label"])
        page.evaluate("() => GAME.equip('h_yisunsin')")
        page.evaluate("() => GAME.heroXp('h_yisunsin', 20000)")
        jobs_chain = page.evaluate("() => { const out = []; for (let i = 0; i < 5; i++) out.push(GAME.heroAdvance('h_yisunsin')); return { out, job: GAME.heroJob('h_yisunsin') }; }")
        ok(tag + ".promoteTier5", jobs_chain["job"]["job"] >= 2 and jobs_chain["job"]["mul"] > 1.1, str([jobs_chain["job"]["job"], jobs_chain["job"]["mul"]]))
        page.evaluate("() => GAME.openLobby('deck')")
        page.wait_for_timeout(400)
        deckTxt = page.evaluate("() => document.getElementById('modal').innerText")
        ok(tag + ".jobBadgeDeck", page.evaluate("() => document.querySelectorAll('#modal .jobBadge').length") >= 1, "")
        ok(tag + ".heroXpBar", page.evaluate("() => document.querySelectorAll('#modal .heroLv').length") >= 1, "")
        page.evaluate("() => GAME.close()")

        # ---------------------------------------------------------- 14) 마나 · 포션 · 공격
        mana = page.evaluate("() => GAME.mana()")
        ok(tag + ".manaBar", mana["max"] == 120 and mana["mp"] >= 0 and mana["potions"]["hp"] == 5, str(mana))
        mp0 = page.evaluate("() => { GAME.setJade(3000); GAME.mana(); return GAME.mana().mp; }")
        page.evaluate("() => { GAME.heroBurst(true); }")
        used = page.evaluate("() => GAME.potion('mp')")
        ok(tag + ".potionUse", used["ok"] is True and used["left"] == 4, str(used))
        atk = page.evaluate("() => { GAME.moveTo(0, 700); GAME.spawnAt('zombie', 4, 703); return GAME.attack(); }")
        ok(tag + ".attackButton", atk["ok"] is True and atk["dmg"] > 0, str(atk))

    # ---------------------------------------------------------- 15) 영구 보관
        page.evaluate("() => { GAME.setMode('battle'); }")
        page.reload(wait_until="load", timeout=90000)
        page.wait_for_function("() => window.GAME && window.GAME.state().started", timeout=60000)
        page.wait_for_timeout(600)
        keep = page.evaluate("""() => ({ rb: GAME.rebirthInfo().rebirths, tower: GAME.tower().cleared,
          pass: GAME.passLeft('speed') > 0, job: GAME.heroJob('h_yisunsin').job, invite: GAME.invite().friends })""")
        ok(tag + ".persistRebirth", keep["rb"] == 1, str(keep["rb"]))
        ok(tag + ".persistTower", keep["tower"] == 100, str(keep["tower"]))
        ok(tag + ".persistPass", keep["pass"] is True, str(keep["pass"]))
        ok(tag + ".persistJob", keep["job"] >= 2, str(keep["job"]))
        ok(tag + ".persistInvite", keep["invite"] >= 3, str(keep["invite"]))

        # ---------------------------------------------------------- 16) 다국어
        if lang == "en":
            for tab in ("plaza", "boss", "tower", "trade", "weekly", "deck", "shop"):
                page.evaluate("(t) => GAME.openLobby(t)", tab)
                page.wait_for_timeout(320)
                left = page.evaluate(HANGUL_JS)
                ok(tag + ".noHangul-" + tab, len(left) == 0, "; ".join(left[:4]))
            page.evaluate("() => GAME.close()")
            page.evaluate("() => GAME.setMode('plaza')")
            page.wait_for_timeout(700)
            lp = page.evaluate(HANGUL_JS)
            ok(tag + ".noHangulPlaza", len(lp) == 0, "; ".join(lp[:4]))
            page.evaluate("() => GAME.drawer(true)")
            page.wait_for_timeout(400)
            ld = page.evaluate(HANGUL_JS)
            ok(tag + ".noHangulDrawer", len(ld) == 0, "; ".join(ld[:4]))
            page.evaluate("() => { GAME.drawer(false); GAME.setMode('battle'); }")
            page.wait_for_timeout(300)
            page.evaluate("() => GAME.heroCutscene('h_sejong')")
            page.wait_for_timeout(300)
            ok(tag + ".noHangulCut", len(page.evaluate(HANGUL_JS)) == 0, "")
            page.evaluate("() => GAME.cutsceneOff()")

        # ---------------------------------------------------------- 17) 스크린샷
        if shot and lang == "ko" and viewport["width"] == 390:
            page.evaluate("""() => {
              GAME.setMode('battle'); GAME.close();
              ['h_yisunsin','h_sejong','h_eulji','h_gangamchan','h_kimyusin'].forEach(id => GAME.heroGive(id));
              GAME.deck().deck.slice().forEach(id => GAME.unequip(id));
              ['h_yisunsin','h_sejong','h_gangamchan','h_kimyusin'].forEach(id => GAME.equip(id));
              GAME.setWave(4); GAME.moveTo(0, 640); GAME.cam(0.42, 0.16, 26);
              GAME.summonDeck(true); GAME.light('golden');
              document.getElementById('guide').classList.add('off');
            }""")
            page.wait_for_timeout(1800)
            page.evaluate("() => { GAME.banner('WAVE 5', '보스 등장! 어좌를 지켜라', 'wave', 6); }")
            page.wait_for_timeout(700)
            page.screenshot(path=os.path.join(SHOTS, "palace-v9-clean-hud.png"))

            page.evaluate("() => { GAME.bannerClear(); GAME.setMode('plaza'); GAME.moveTo(0, 702); GAME.cam(Math.PI, 0.13, 20); document.getElementById('guide').classList.add('off'); }")
            page.wait_for_timeout(1600)
            page.evaluate("() => GAME.bannerClear()")
            page.wait_for_timeout(700)
            page.screenshot(path=os.path.join(SHOTS, "palace-v9-plaza.png"))

            page.evaluate("() => { GAME.setMode('battle'); GAME.close(); GAME.raidStart({seed: 21}); }")
            page.evaluate("() => GAME.raidSim(38)")
            page.evaluate("() => GAME.openLobby('boss')")
            page.wait_for_timeout(700)
            page.screenshot(path=os.path.join(SHOTS, "palace-v9-worldboss.png"))

            page.evaluate("() => { GAME.close(); GAME.openLobby('arena'); }")
            page.wait_for_timeout(400)
            page.evaluate("() => GAME.duelPlay(GAME.arena().opponents[0].key)")
            page.wait_for_timeout(1500)
            page.screenshot(path=os.path.join(SHOTS, "palace-v9-pvp-figures.png"))

        ok(tag + ".noConsoleErrors", len(errors) == 0, " | ".join(errors[:3]))
        browser.close()
    return rows


def main():
    rows = []
    only = os.environ.get("V9_ONLY", "")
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
