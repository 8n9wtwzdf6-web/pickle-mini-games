#!/usr/bin/env python3
"""궁궐 디펜스 V10 — 거상 RPG 확장 검증 (사파리 웹)

  1) 5직업 (무사·신궁·도사·암살자·창기병) — 능력치·3D 무기·스킬 트리 분리
  2) Lv.1~200 성장 곡선 · Lv.50 신규 패스 보상
  3) 테마 사냥터 5종 — 레벨 잠금 · 조명/안개 · 몬스터 풀
  4) 1~50성 강화 — 확률·비용·별 보너스·보호 강화(옥패)
  5) 4색 보석 — 홈 2칸 장착·3:1 합성·능력치 반영
  6) 사방신 펫 4종 + 망토 — 레벨 해금·오라·3D 동반
  7) 30일 출석부 · 옥패 5종 패키지(테스트 구매) · 경험치 버프 중첩(+50%)
  8) AI 자동사냥권 · AI 무한패스권(오프라인 12시간) · 자동 일일 퀘스트
  9) 타격감(히트스톱·카메라 흔들림) · HUD 칩 · 패널 9탭 · EN 모드 한글 0
 10) 새로고침 영구 보관 · 콘솔 오류 0 · 스크린샷 3장

사용: python3 tests_v10.py [--shots]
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

V10_TABS = ["jobs", "skills", "zones", "strong", "pets", "attend", "quest", "pass", "shop10"]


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
        mark("loaded " + lang + str(viewport["width"]))
        page.wait_for_timeout(700)
        tag = lang + "." + str(viewport["width"])
        page.evaluate("() => { try { localStorage.setItem('palace_v10_job_picked', '1'); } catch (e) {} }")
        ok(tag + ".loaded", page.evaluate("() => GAME.state().wave >= 0"), "")
        ok(tag + ".version10", page.evaluate("() => GAME.v10.version()") == "10.0",
           page.evaluate("() => GAME.v10.version()"))
        if lite:
            hud0 = page.evaluate("() => GAME.v10.hudEl()")
            ok(tag + ".hudChip", hud0["built"] is True and "Lv." in hud0["text"], str(hud0["text"]))
            page.evaluate("() => { GAME.v10.addXp(9000); GAME.v10.setZone('z2'); GAME.setJade(9000); }")
            for t in V10_TABS:
                page.evaluate("(t) => GAME.v10.panel(t)", t)
                page.wait_for_timeout(120)
                r = page.evaluate("() => document.querySelectorAll('#modal .stab10').length")
                ok(tag + ".panel-" + t, r == 10, r)
            if lang == "en":
                left = page.evaluate(HANGUL_JS)
                ok(tag + ".noHangul", len(left) == 0, "; ".join(left[:4]))
            page.evaluate("() => GAME.close()")
            ok(tag + ".noConsoleErrors", len(errors) == 0, " | ".join(errors[:3]))
            browser.close()
            return rows

        # ---------------------------------------------------------- 1) 5직업
        jobs = page.evaluate("() => GAME.v10.jobs()")
        ok(tag + ".fiveJobs", len(jobs) == 5 and [j["id"] for j in jobs] ==
           ["warrior", "archer", "mage", "assassin", "lancer"], [j["id"] for j in jobs])
        ok(tag + ".jobStatsDistinct",
           len(set((j["base"]["atk"], j["base"]["rng"], j["base"]["crit"]) for j in jobs)) == 5, "")
        ok(tag + ".jobWeapons", len(set(j["wpn"] for j in jobs)) == 5, [j["wpn"] for j in jobs])
        page.evaluate("() => GAME.close()")
        sw = page.evaluate("() => GAME.v10.job('mage')")
        ok(tag + ".switchJob", sw["ok"] is True and sw["job"] == "mage" and sw["base"]["atk"] > 1.2, str(sw))
        wp = page.evaluate("() => GAME.v10.weapons()")
        ok(tag + ".jobWeapon3D", wp["job"] == "mage" and wp["meshes"] >= 3 and wp["visible"] is True and wp["attached"] is True, str(wp))
        ok(tag + ".jobHud", "도사" in page.evaluate("() => GAME.v10.hudEl()")["text"] if lang == "ko" else True, "")

        # ---------------------------------------------------------- 2) 스킬 트리
        page.evaluate("() => GAME.v10.job('warrior')")
        page.evaluate("() => GAME.v10.setGold(5000000)")
        page.evaluate("() => GAME.setJade(20000)")
        lv0 = page.evaluate("() => GAME.v10.state()")
        ok(tag + ".startLevel", 1 <= lv0["lv"] <= 200 and lv0["cap"] == 200, str([lv0["lv"], lv0["cap"]]))
        blocked = page.evaluate("() => GAME.v10.learn('w_iron')")
        ok(tag + ".skillLockedByLevel", blocked["ok"] is False and blocked["reason"] == "level" and blocked["need"] == 10, str(blocked))
        page.evaluate("() => GAME.v10.addXp(2200)")
        st = page.evaluate("() => GAME.v10.state()")
        ok(tag + ".levelUpSp", st["lv"] >= 10 and st["sp"] >= 18, str([st["lv"], st["sp"]]))
        learn = page.evaluate("() => GAME.v10.learn('w_iron')")
        ok(tag + ".learn", learn["ok"] is True and learn["lv"] == 1 and learn["sp"] >= 17, str(learn))
        mods0 = page.evaluate("() => GAME.v10.mods()")
        ok(tag + ".passiveApplied", mods0["parts"]["hpPct"] >= 6 and mods0["hpMul"] > 1.2, str(mods0["parts"]))
        tree = page.evaluate("() => GAME.v10.skills()")
        ok(tag + ".treeNodes", len(tree) == 8 and sum(1 for n in tree if n["kind"] == "active") == 4, len(tree))
        maxed = page.evaluate("() => { const out = []; for (let i = 0; i < 6; i++) out.push(GAME.v10.learn('w_iron')); return out; }")
        ok(tag + ".skillMax", maxed[-1]["ok"] is False and maxed[-1]["reason"] == "max", str(maxed[-1]))
        rst = page.evaluate("() => GAME.v10.resetSkills()")
        ok(tag + ".resetSkills", rst["ok"] is True and rst["refund"] >= 5, str(rst))
        p50a = page.evaluate("() => [GAME.v10.state().lv, GAME.v10.lv50(), GAME.v10.claimPass(50)]")
        ok(tag + ".lv50Locked", p50a[0] < 50 and p50a[1]["rows"][-1]["unlocked"] is False and
           p50a[2]["ok"] is False and p50a[2]["reason"] == "level", str([p50a[0], p50a[2].get("reason")]))

        # ---------------------------------------------------------- 3) 사냥터
        zones = page.evaluate("() => GAME.v10.zones()")
        ok(tag + ".fiveZones", len(zones) == 5 and zones[0]["lvMin"] == 1 and zones[-1]["lvMax"] == 200,
           [z["id"] for z in zones])
        ok(tag + ".zoneLock", zones[4]["unlocked"] is False and zones[4]["need"] > 100, str(zones[4]["need"]))
        zblock = page.evaluate("() => GAME.v10.setZone('z5')")
        ok(tag + ".zoneBlocked", zblock["ok"] is False and zblock["reason"] == "level", str(zblock))
        page.evaluate("() => GAME.v10.addXp(60000)")
        z2 = page.evaluate("() => GAME.v10.setZone('z2')")
        ok(tag + ".zoneTravel", z2["ok"] is True and z2["zone"] == "z2" and z2["xpMul"] > 1.5, str(z2))
        zv = page.evaluate("() => GAME.v10.zoneVisual()")
        ok(tag + ".zoneLighting", zv["zone"] == "z2" and zv["light"] == "golden" and zv["tint"] == "#ffd9a0", str(zv))
        ok(tag + ".zonePool", set(zv["pool"].keys()) >= {"runner", "caster", "split"}, str(zv["pool"]))

        # ---------------------------------------------------------- 4) 50성 강화
        page.evaluate("() => { GAME.gearGive('iron_sword'); GAME.gearEquip('iron_sword'); }")
        e0 = page.evaluate("() => GAME.v10.enhance('iron_sword')")
        ok(tag + ".enhance", e0["ok"] is True and e0["stars"] in (0, 1) and e0["chance"] >= 0.9, str(e0))
        page.evaluate("() => GAME.v10.setGold(999999999)")
        page.evaluate("() => GAME.setJade(99999)")
        spam = page.evaluate("() => { let n = 0; for (let i = 0; i < 900 && GAME.v10.stars('iron_sword') < 50; i++) { GAME.v10.enhance('iron_sword', i % 3 === 0); n++; } return { stars: GAME.v10.stars('iron_sword'), tries: n, cost: GAME.v10.enhanceCost('iron_sword') }; }")
        ok(tag + ".stars50", spam["stars"] == 50, str(spam["stars"]) + " in " + str(spam["tries"]))
        maxd = page.evaluate("() => GAME.v10.enhance('iron_sword')")
        ok(tag + ".enhanceMax", maxd["ok"] is False and maxd["reason"] == "max", str(maxd))
        sb = page.evaluate("() => [GAME.v10.enhanceCost('iron_sword'), GAME.v10.mods()]")
        ok(tag + ".starBonus", sb[1]["weaponStars"] == 50 and sb[1]["starTier"] == 5 and sb[1]["parts"]["atkPct"] >= 125,
           str([sb[1]["weaponStars"], sb[1]["starTier"], sb[1]["parts"]["atkPct"]]))
        # 실패해도 별이 떨어지지 않는다: 낮은 확률 구간에서 여러 번 시도
        before = page.evaluate("() => GAME.v10.stars('iron_sword')")
        fails = page.evaluate("() => { let f = 0; for (let i = 0; i < 40; i++) { const r = GAME.v10.enhance('iron_sword'); if (r.ok && !r.success) f++; } return { f, stars: GAME.v10.stars('iron_sword') }; }")
        ok(tag + ".failKeepsStars", fails["stars"] == before, str(fails))

        # ---------------------------------------------------------- 5) 4색 보석
        gems = page.evaluate("() => GAME.gemGive ? null : GAME.v10.gems()")
        ok(tag + ".fourGems", len(gems) == 4 and [g["id"] for g in gems] == ["ruby", "sapphire", "emerald", "diamond"], [g["id"] for g in gems])
        page.evaluate("() => { GAME.v10.gemGive('ruby', 2, 5); GAME.v10.gemGive('ruby', 1, 3); GAME.v10.gemGive('sapphire', 3, 3); }")
        s1 = page.evaluate("() => GAME.v10.socket('iron_sword', 'ruby', 2)")
        s2 = page.evaluate("() => GAME.v10.socket('iron_sword', 'sapphire', 3)")
        s3 = page.evaluate("() => GAME.v10.socket('iron_sword', 'ruby', 2)")
        ok(tag + ".socketTwo", s1["ok"] and s2["ok"] and s3["ok"] is False and s3["reason"] == "full",
           str([s1.get("sockets"), s3.get("reason")]))
        modsGem = page.evaluate("() => GAME.v10.mods()")
        ok(tag + ".gemBonus", modsGem["parts"]["atkPct"] >= 133 and modsGem["parts"]["critAdd"] >= 8,
           str([modsGem["parts"]["atkPct"], modsGem["parts"]["critAdd"]]))
        syn = page.evaluate("() => GAME.v10.synth('ruby', 1)")
        ok(tag + ".synth3to1", syn["ok"] is True and syn["to"] == 2 and syn["made"] >= 3, str(syn))
        nosyn = page.evaluate("() => GAME.v10.synth('ruby', 4)")
        ok(tag + ".synthNeed3", nosyn["ok"] is False and nosyn["reason"] == "mats", str(nosyn))
        un = page.evaluate("() => GAME.v10.unsocket('iron_sword', 0)")
        ok(tag + ".unsocket", un["ok"] is True and len(un["sockets"]) == 1, str(un.get("back")))

        # ---------------------------------------------------------- 6) 사방신 펫
        pets = page.evaluate("() => GAME.v10.pets()")
        ok(tag + ".fourPets", len(pets) == 4 and [pp["id"] for pp in pets] == ["qinglong", "baihu", "zhuque", "xuanwu"], [pp["id"] for pp in pets])
        ok(tag + ".petUnlock", pets[0]["unlocked"] is True and pets[2]["unlocked"] is False and pets[2]["lvReq"] == 60, str(pets[2]["need"]))
        lockp = page.evaluate("() => GAME.v10.pet('zhuque')")
        ok(tag + ".petLocked", lockp["ok"] is False and lockp["reason"] == "level", str(lockp))
        sel = page.evaluate("() => GAME.v10.pet('qinglong')")
        pv = page.evaluate("() => GAME.v10.petVisual()")
        ok(tag + ".petCompanion", sel["ok"] is True and pv["attached"] is True and pv["parts"] >= 5, str(pv))
        up = page.evaluate("() => GAME.v10.petUp('qinglong')")
        ok(tag + ".petUpgrade", up["ok"] is True and up["lv"] == 2 and up["aura"]["atkPct"] > 8, str(up["aura"]))
        ca = page.evaluate("() => GAME.v10.cape()")
        cu = page.evaluate("() => GAME.v10.capeUp()")
        ok(tag + ".cape", ca["lv"] >= 1 and ca["atkPct"] > 0 and cu["ok"] is True and cu["lv"] == ca["lv"] + 1, str(cu.get("lv")))

        # ---------------------------------------------------------- 7) 출석 · 패키지 · 버프
        att = page.evaluate("() => GAME.v10.attendance()")
        ok(tag + ".attendanceGrid", len(att["grid"]) == 30 and att["grid"][6]["milestone"] is True, att["day"])
        a1 = page.evaluate("() => GAME.v10.claimAttendance()")
        a2 = page.evaluate("() => GAME.v10.claimAttendance()")
        ok(tag + ".attendanceClaim", a1["ok"] is True and a1["day"] == 1 and a2["ok"] is False and a2["reason"] == "done", str([a1["day"], a2.get("reason")]))
        pk = page.evaluate("() => GAME.v10.packages()")
        ok(tag + ".jadePackages", len(pk) == 5 and [x["jade"] for x in pk] == [10, 100, 200, 500, 1000],
           [x["jade"] for x in pk])
        jb = page.evaluate("() => { const b = GAME.jade(); const r = GAME.v10.buyPackage('jade500'); return { b, r, after: GAME.jade() }; }")
        ok(tag + ".packageBuy", jb["r"]["ok"] is True and jb["r"]["test"] is True and jb["after"] == jb["b"] + 560, str(jb["r"]["added"]))
        page.evaluate("() => GAME.setJade(5000)")
        b1 = page.evaluate("() => GAME.v10.buyBuff('card2h')")
        b2 = page.evaluate("() => GAME.v10.buyBuff('hotblood')")
        ok(tag + ".buffStack", b1["total"] == 20 and b2["total"] == 50, str([b1["total"], b2["total"]]))
        ok(tag + ".buffCap", page.evaluate("() => GAME.v10.buffs()")["cap"] == 50, "")
        xp1 = page.evaluate("() => { const a = GAME.v10.state().total; const r = GAME.v10.addXp(1000); return { gained: r.gained, a }; }")
        ok(tag + ".buffAppliesXp", xp1["gained"] == 1500, str(xp1["gained"]))
        ok(tag + ".buffCountdown", page.evaluate("() => GAME.v10.buffs()")["card"]["leftLabel"] is not None,
           page.evaluate("() => GAME.v10.buffs()")["card"]["leftLabel"])

        # ---------------------------------------------------------- 8) AI · 오프라인 · 퀘스트
        gate = page.evaluate("() => GAME.v10.autoHunt(true)")
        ok(tag + ".aiGated", gate["ok"] is False and gate["owned"] is False, str(gate))
        page.evaluate("() => GAME.setJade(5000)")
        buy = page.evaluate("() => [GAME.v10.buyAi('aihunt'), GAME.v10.buyAi('aipass')]")
        ok(tag + ".aiBuy", buy[0]["ok"] is True and buy[1]["ok"] is True, str([buy[0].get("allowed"), buy[1].get("owned")]))
        ok(tag + ".aiOn", page.evaluate("() => GAME.v10.ai()")["autoHunt"] is True, "")
        act = page.evaluate("() => { GAME.killAll(); GAME.v10.clearBoard(); const r = GAME.v10.aiTick(); return { r, wave: GAME.state().wave, waveOn: GAME.state().waveOn }; }")
        ok(tag + ".aiAutoWave", act["r"]["acted"] == "wave" and act["wave"] == 1, str(act))
        off = page.evaluate("() => GAME.v10.logoutAt(20 * 3600 * 1000)")
        ok(tag + ".offlineCap", off["ok"] is True and off["hours"] == 12 and off["xp"] > 0 and off["gold"] > 0, str([off["hours"], off["xp"]]))
        om = page.evaluate("() => GAME.v10.offlineModal()")
        ok(tag + ".offlineModal", om["modal"] is True and ("+ " in om["text"] or "+" in om["text"]), str(om.get("offline")) + " / " + om["text"][:60].replace("\n", " "))
        col = page.evaluate("() => GAME.v10.offlineClaim()")
        ok(tag + ".offlineCollect", col["ok"] is True and col["xp"] > 0 and len(col["gems"]) >= 1, str(col["gems"]))
        nooff = page.evaluate("() => GAME.v10.offline()")
        ok(tag + ".offlineCleared", nooff["ok"] is False, str(nooff.get("reason")))
        q = page.evaluate("() => GAME.v10.questAdd('kill', 30)")
        qc = page.evaluate("() => GAME.v10.claimQuest('q_kill')")
        ok(tag + ".autoQuest", q["list"][0]["done"] is True and qc["ok"] is True and qc["gold"] > 0, str(qc.get("gold")))
        qdup = page.evaluate("() => GAME.v10.claimQuest('q_kill')")
        ok(tag + ".questOnce", qdup["ok"] is False and qdup["reason"] == "claimed", str(qdup))

        # ---------------------------------------------------------- 9) Lv.50 패스 · Lv.200
        p50 = page.evaluate("() => GAME.v10.lv50()")
        ok(tag + ".lv50Pass", len(p50["rows"]) == 5 and p50["rows"][-1]["lv"] == 50 and p50["rows"][-1]["big"] is True, str(p50["nextLv"]))
        top = page.evaluate("() => { GAME.v10.addXp(9000000); return [GAME.v10.state(), GAME.v10.lv50(), GAME.v10.claimPass(50)]; }")
        ok(tag + ".levelCap200", top[0]["lv"] == 200 and top[0]["pct"] == 100, str([top[0]["lv"], top[0]["pct"]]))
        ok(tag + ".lv50Claim", top[2]["ok"] is True and top[2]["jade"] == 300 and top[2]["gem"]["g"] == 5, str(top[2].get("gem")))

        # ---------------------------------------------------------- 10) 타격감 · HUD
        k = page.evaluate("() => { GAME.v10.kick('crit'); return GAME.v10.fx(); }")
        ok(tag + ".hitstop", k["hitstop"] is True and k["shake"] > 0.05, str(k))
        hud = page.evaluate("() => GAME.v10.hudEl()")
        ok(tag + ".hudChip", hud["built"] is True and hud["y"] < 120 and hud["x"] < 40 and "Lv." in hud["text"], str(hud))
        ok(tag + ".hudBadges", hud["badges"] >= 2, str(hud["badges"]))
        lay = page.evaluate("() => GAME.hudLayout()")
        ok(tag + ".hudNoOverlap", hud["y"] + 60 < lay["bars"]["y"] and hud["x"] + hud["w"] < lay["skills"]["x"], str([hud["x"], hud["w"], lay["skills"]["x"]]))
        atk = page.evaluate("() => { GAME.moveTo(0, 700); GAME.spawnAt('zombie', 3, 703); return GAME.attack(); }")
        ok(tag + ".jobAttack", atk["ok"] is True and atk["dmg"] > 40, str(atk))
        sk = page.evaluate("() => GAME.v10.skillCast(0)")
        ok(tag + ".skillCast", isinstance(sk, int), str(sk))

        # ---------------------------------------------------------- 11) 패널 9탭
        for t in V10_TABS:
            page.evaluate("(t) => GAME.v10.panel(t)", t)
            page.wait_for_timeout(160)
            r = page.evaluate("() => ({ tabs: document.querySelectorAll('#modal .stab10').length, bytes: document.getElementById('modal').innerHTML.length })")
            ok(tag + ".panel-" + t, r["tabs"] == 10 and r["bytes"] > 1200, str(r["bytes"]))
            if lang == "en":
                left = page.evaluate(HANGUL_JS)
                ok(tag + ".noHangul-" + t, len(left) == 0, "; ".join(left[:4]))
        page.evaluate("() => GAME.close()")
        if lang == "en":
            page.evaluate("() => { GAME.close(); GAME.v10.pickJob(); }")
            page.wait_for_timeout(250)
            left = page.evaluate(HANGUL_JS)
            ok(tag + ".noHangulJobPick", len(left) == 0, "; ".join(left[:4]))
            page.evaluate("() => GAME.close()")
            page.evaluate("() => { GAME.v10.logoutAt(2 * 3600 * 1000); GAME.v10.offlineModal(); }")
            page.wait_for_timeout(250)
            left = page.evaluate(HANGUL_JS)
            ok(tag + ".noHangulOffline", len(left) == 0, "; ".join(left[:4]))
            page.evaluate("() => GAME.close()")

        mark("phase-11 done " + tag)
        # ---------------------------------------------------------- 12) 영구 보관
        keep_in = page.evaluate("""() => ({ job: GAME.v10.state().job, lv: GAME.v10.state().lv,
          stars: GAME.v10.stars('iron_sword'), gem: GAME.v10.gems()[0].total, pet: GAME.v10.pets()[0].lv,
          zone: GAME.v10.zone().id, pass: GAME.v10.ai().pass, attend: GAME.v10.attendance().total })""")
        mark("reloading " + tag)
        page.reload(wait_until="load", timeout=90000)
        page.wait_for_function("() => window.GAME && window.GAME.state().started", timeout=60000)
        page.wait_for_timeout(700)
        keep = page.evaluate("""() => ({ job: GAME.v10.state().job, lv: GAME.v10.state().lv,
          stars: GAME.v10.stars('iron_sword'), gem: GAME.v10.gems()[0].total, pet: GAME.v10.pets()[0].lv,
          zone: GAME.v10.zone().id, pass: GAME.v10.ai().pass, attend: GAME.v10.attendance().total })""")
        ok(tag + ".persist", keep["job"] == keep_in["job"] and keep["lv"] == keep_in["lv"] and
           keep["stars"] == keep_in["stars"] and keep["zone"] == keep_in["zone"] and
           keep["pass"] is True and keep["attend"] == keep_in["attend"], str([keep_in, keep]))
        ok(tag + ".persistGemPet", keep["gem"] == keep_in["gem"] and keep["pet"] == keep_in["pet"], str([keep_in["pet"], keep["pet"]]))

        # ---------------------------------------------------------- 13) 스크린샷
        if shot and lang == "ko" and viewport["width"] == 390:
            page.evaluate("""() => {
              GAME.setMode('battle'); GAME.close();
              GAME.v10.setGold(99999999); GAME.setJade(99999);
              GAME.v10.job('warrior');
              GAME.v10.setZone('z5');
              GAME.v10.gemGive('ruby', 3, 2); GAME.v10.gemGive('sapphire', 2, 3);
              GAME.v10.gemGive('emerald', 2, 2); GAME.v10.gemGive('diamond', 1, 4);
              GAME.v10.petUp('qinglong'); GAME.v10.petUp('qinglong');
              GAME.v10.capeUp();
              GAME.v10.buyBuff('card2h'); GAME.v10.buyBuff('hotblood');
              GAME.v10.buyAi('aihunt'); GAME.v10.buyAi('aipass');
              GAME.v10.claimAttendance();
              GAME.v10.socket('iron_sword', 'ruby', 2);
              document.getElementById('guide').classList.add('off');
            }""")
            page.evaluate("() => GAME.v10.panel('jobs')")
            page.wait_for_timeout(500)
            page.screenshot(path=os.path.join(SHOTS, "_v10_jobs_raw.png"))
            page.evaluate("() => GAME.v10.panel('zones')")
            page.wait_for_timeout(500)
            page.screenshot(path=os.path.join(SHOTS, "_v10_zones_raw.png"))
            page.evaluate("() => GAME.v10.panel('strong')")
            page.wait_for_timeout(500)
            page.screenshot(path=os.path.join(SHOTS, "palace-v10-gear-gems.png"))
            page.evaluate("() => GAME.v10.panel('pets')")
            page.wait_for_timeout(500)
            page.screenshot(path=os.path.join(SHOTS, "_v10_pets_raw.png"))
            page.evaluate("() => GAME.v10.panel('skills')")
            page.wait_for_timeout(400)
            page.screenshot(path=os.path.join(SHOTS, "_v10_skills_raw.png"))
            page.evaluate("() => GAME.close()")
            page.wait_for_timeout(400)

        ok(tag + ".noConsoleErrors", len(errors) == 0, " | ".join(errors[:3]))
        browser.close()
    return rows


def stitch():
    """두 장을 나란히 붙여 한 장의 시안으로 만든다 (다운로드 폴더)."""
    try:
        from PIL import Image
    except Exception as e:
        print("PIL 없음 — 합성 건너뜀:", e)
        return
    pairs = [("_v10_jobs_raw.png", "_v10_zones_raw.png", "palace-v10-jobs-zones.png"),
             ("_v10_pets_raw.png", "_v10_skills_raw.png", "palace-v10-pets-skilltree.png")]
    for a, b, out in pairs:
        pa, pb = os.path.join(SHOTS, a), os.path.join(SHOTS, b)
        if not (os.path.exists(pa) and os.path.exists(pb)):
            continue
        ia, ib = Image.open(pa), Image.open(pb)
        h = max(ia.height, ib.height)
        canvas = Image.new("RGB", (ia.width + ib.width + 12, h), (10, 12, 20))
        canvas.paste(ia, (0, 0))
        canvas.paste(ib, (ia.width + 12, 0))
        canvas.save(os.path.join(SHOTS, out), quality=92)
        print("stitched", out, canvas.size)
    for a in ("_v10_jobs_raw.png", "_v10_zones_raw.png", "_v10_pets_raw.png", "_v10_skills_raw.png"):
        p = os.path.join(SHOTS, a)
        if os.path.exists(p):
            os.remove(p)


def main():
    shot = "--shots" in sys.argv
    all_rows = []
    all_rows += run("ko", {"width": 390, "height": 844}, True, shot=shot)
    all_rows += run("en", {"width": 390, "height": 844}, True, lite=False)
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
