#!/usr/bin/env python3
"""궁궐 디펜스 V8 — 위인 8인 · 인연 시너지 4종 · 황금 5번째 칸 · 전용 장비 매칭 · 각성 · 모던 HUD/배너.

  1) 위인 8인 (신화 2 · 전설 3 · 영웅 3) — 전용 스킬 8종 · 명언 · KO/EN
  2) 덱 기본 4칸 + 황금 5번째 칸 (코드 HERO5 · 황금 패스 · 50웨이브) — 영구 보관(localStorage)
  3) 인연 시너지 4종: 구국의 명장(ATK+25%) · 천재 병법가(쿨-20%·치명피해+30%) ·
     태평성대(금전·옥패+20%·어좌 회복) · 결사 항전(보스 피해+35%) — 필드·결투장 공통 적용
  4) 전용 장비 매칭 5종 — 장비·덱 UI ✨ 배지 + 전투 수치 반영
  5) 병사 각성(카드 3장 + 옥패 300 → 위인) · 위인 소환 컷신(빛기둥·실루엣·명언)
  6) 모던 HUD: 상단 필 바 · 아이콘 독 · 컴팩트 가이드 필 · 크레스트 리본 배너
  7) EN 모드 한글 0 · 콘솔 오류 0
  + 스크린샷: downloads/palace-v8-heroes.png · downloads/palace-v8-hud.png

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

HUD_JS = r"""
() => {
  const box = (sel) => {
    const e = document.querySelector(sel);
    if (!e) return null;
    const r = e.getBoundingClientRect(), cs = getComputedStyle(e);
    return { w: Math.round(r.width), h: Math.round(r.height), x: Math.round(r.x), y: Math.round(r.y),
      bg: cs.backgroundImage, border: cs.borderColor, radius: cs.borderTopLeftRadius,
      dir: cs.flexDirection, clip: cs.webkitBackgroundClip || cs.backgroundClip };
  };
  const chips = [...document.querySelectorAll('#lightBar .lchip')].map(e => Math.round(e.getBoundingClientRect().width));
  const warps = [...document.querySelectorAll('#warpBar .tchip')].map(e => Math.round(e.getBoundingClientRect().width));
  return { hp: box('#hpStrip'), stat: box('#statStrip'), zone: box('#zonePanel'),
    light: box('#lightBar'), chips: chips, warp: box('#warpBar'), warps: warps,
    guide: box('#guide'), banner: box('#banner .bwrap') };
}
"""

BANNER_JS = r"""
() => {
  const b = document.getElementById('banner');
  const ribbon = document.querySelector('#banner .bribbon');
  const t = document.querySelector('#banner .bt');
  return {
    cls: b.className,
    title: (document.getElementById('bannerTitle') || {}).textContent,
    sub: (document.getElementById('bannerSub') || {}).textContent,
    kick: (document.getElementById('bannerKick') || {}).textContent,
    crest: (document.getElementById('bannerCrest') || {}).textContent,
    ribbon: ribbon ? getComputedStyle(ribbon).clipPath : null,
    ribbonBg: ribbon ? getComputedStyle(ribbon).backgroundImage : null,
    wings: document.querySelectorAll('#banner .bwing').length,
    bolts: document.querySelectorAll('#banner .bbolt').length,
    sparks: document.querySelectorAll('#banner .bspark').length,
    textClip: t ? (getComputedStyle(t).webkitBackgroundClip || getComputedStyle(t).backgroundClip) : null,
    textBg: t ? getComputedStyle(t).backgroundImage : null,
    radius: ribbon ? getComputedStyle(ribbon).clipPath : null
  };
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
        page.wait_for_timeout(500)
        tag = lang + "." + str(viewport["width"])
        ok(tag + ".loaded", page.evaluate("() => GAME.state().wave >= 1"), "")
        ok(tag + ".version", page.evaluate("() => GAME.version()") == "8.0", page.evaluate("() => GAME.version()"))

        # ---------------------------------------------------------- 1) 위인 8인
        heroes = page.evaluate("() => GAME.heroSkills()")
        ok(tag + ".heroCount8", len(heroes) == 8, str(len(heroes)))
        ids = sorted(h["heroId"] for h in heroes)
        ok(tag + ".heroIds",
           ids == sorted(["h_yisunsin", "h_sejong", "h_eulji", "h_gangamchan", "h_kimyusin",
                          "h_heojun", "h_gyebaek", "h_shinlip"]), str(ids))
        ok(tag + ".heroSkills8", sorted(h["skill"] for h in heroes) ==
           sorted(["crane", "hunmin", "salsu", "gwijoo", "hwarang", "elixir", "hwangsan", "tangeum"]),
           str(sorted(h["skill"] for h in heroes)))
        tiers = page.evaluate("() => { const t = {}; GAME.heroes().filter(h => h.sk).forEach(h => t[h.tier] = (t[h.tier]||0)+1); return t; }")
        ok(tag + ".heroTiers", tiers.get("mythic") == 2 and tiers.get("legendary") == 3 and tiers.get("epic") == 3, str(tiers))
        ok(tag + ".heroBilingual", all(h["ko"] and h["en"] and h["skillKo"] and h["skillEn"] and h["descKo"] and h["descEn"] for h in heroes), "")
        quotes = page.evaluate("() => GAME.heroQuotes()")
        ok(tag + ".heroQuotes", len(quotes) == 8 and all(q["ko"] and q["en"] for q in quotes), str(len(quotes)))
        ok(tag + ".newSkillText", any(h["skill"] == "hunmin" and ("훈민정음" in h["skillKo"] or "Hunminjeongeum" in h["skillEn"]) for h in heroes)
           and any(h["skill"] == "tangeum" for h in heroes), "")

        # ---------------------------------------------------------- 2) 모던 HUD
        hud = page.evaluate(HUD_JS)
        ok(tag + ".hudSlim", hud["hp"]["h"] <= 32 and hud["stat"]["h"] <= 62, str([hud["hp"]["h"], hud["stat"]["h"]]))
        ok(tag + ".hudGlass", "linear-gradient" in (hud["hp"]["bg"] or "") and hud["hp"]["border"].replace(" ", "") in ("rgba(0,0,0,0)", "transparent"), str(hud["hp"]["bg"])[:40])
        ok(tag + ".hudPill", float(str(hud["hp"]["radius"]).replace("px", "")) >= 20, hud["hp"]["radius"])
        ok(tag + ".lightDock", len(hud["chips"]) == 5 and all(c <= 30 for c in hud["chips"]), str(hud["chips"]))
        ok(tag + ".warpDock", hud["warp"]["dir"] == "row" and len(hud["warps"]) == 5 and all(w <= 44 for w in hud["warps"])
           and hud["warp"]["w"] <= 240, str([hud["warp"]["dir"], hud["warps"], hud["warp"]["w"]]))
        ok(tag + ".guidePill", hud["guide"] is None or (hud["guide"]["w"] <= 400 and float(str(hud["guide"]["radius"]).replace("px", "")) >= 16),
           str(hud["guide"]))
        ok(tag + ".zoneCompact", hud["zone"]["h"] <= 56 and hud["zone"]["w"] <= 170, str([hud["zone"]["w"], hud["zone"]["h"]]))

        # ---------------------------------------------------------- 3) 크레스트 배너
        page.evaluate("() => GAME.banner('WAVE 5', 'BOSS', 'wave')")
        page.wait_for_timeout(260)
        bn = page.evaluate(BANNER_JS)
        ok(tag + ".bannerRibbon", (bn["ribbon"] or "").startswith("polygon") and "linear-gradient" in (bn["ribbonBg"] or ""),
           str(bn["ribbon"]))
        ok(tag + ".bannerWings", bn["wings"] == 2 and bn["bolts"] >= 2 and bn["sparks"] >= 3,
           str([bn["wings"], bn["bolts"], bn["sparks"]]))
        ok(tag + ".bannerGradientText", bn["textClip"] == "text" and "linear-gradient" in (bn["textBg"] or ""),
           str([bn["textClip"], (bn["textBg"] or "")[:30]]))
        ok(tag + ".bannerKicker", (bn["kick"] or "") in ("WAVE", "BOSS") and bn["crest"], str([bn["kick"], bn["crest"]]))
        page.evaluate("() => GAME.banner('전설 강림!', '황금 변이!', 'jackpot')")
        page.wait_for_timeout(200)
        bj = page.evaluate(BANNER_JS)
        ok(tag + ".bannerJackpot", "jackpot" in bj["cls"] and bj["kick"] == "JACKPOT", bj["kick"])

        if lite:
            page.evaluate("() => GAME.openLobby('deck')")
            page.wait_for_timeout(300)
            ok(tag + ".deckSlots5Lite", page.evaluate("() => document.querySelectorAll('#modal .slot').length") == 5, "")
            if lang == "en":
                ok(tag + ".noHangulDeck", len(page.evaluate(HANGUL_JS)) == 0, "")
            ok(tag + ".noConsoleErrors", len(errors) == 0, " | ".join(errors[:3]))
            browser.close()
            return rows

        # ---------------------------------------------------------- 4) 덱 4 + 황금 5번째 칸
        s5 = page.evaluate("() => GAME.slot5()")
        ok(tag + ".slot5Locked", s5["unlocked"] is False and s5["slots"] == 4 and s5["max"] == 5, str(s5))
        page.evaluate("() => GAME.openLobby('deck')")
        page.wait_for_timeout(300)
        deckdom = page.evaluate("""() => ({
          slots: document.querySelectorAll('#modal .slot').length,
          gold: document.querySelectorAll('#modal .slot.gold-slot').length,
          locked: document.querySelectorAll('#modal .slot.gold-slot.empty').length
        })""")
        ok(tag + ".deckDom5", deckdom["slots"] == 5 and deckdom["gold"] == 1 and deckdom["locked"] == 1, str(deckdom))
        code = page.evaluate("() => { const j = GAME.jade(); const r = GAME.redeem('HERO5'); return { r, gain: GAME.jade() - j, s5: GAME.slot5() }; }")
        ok(tag + ".codeHero5", code["r"]["ok"] is True and code["s5"]["unlocked"] is True and code["s5"]["slots"] == 5,
           str(code.get("s5")))
        heroes4 = ["h_yisunsin", "h_eulji", "h_gangamchan", "h_heojun"]
        page.evaluate("""() => {
          ['h_yisunsin','h_eulji','h_gangamchan','h_heojun','h_sejong'].forEach(id => GAME.heroGive(id));
          GAME.deck().deck.slice().forEach(id => GAME.unequip(id));
          ['h_yisunsin','h_eulji','h_gangamchan','h_heojun'].forEach(id => GAME.equip(id));
          GAME.equip('h_sejong');
        }""")
        deck5 = page.evaluate("() => GAME.deck()")
        ok(tag + ".deckFive", deck5["slots"] == 5 and len(deck5["deck"]) == 5, str(deck5["deck"]))
        key = page.evaluate("() => localStorage.getItem('palace_def_inv_v5')")
        ok(tag + ".slot5Saved", key is not None and '"slot5":1' in key, str(key)[:60])

        # ---------------------------------------------------------- 5) 인연 시너지
        syn = page.evaluate("() => GAME.synergies()")
        act = set(syn["active"])
        ok(tag + ".synSavior", "savior" in act and abs(syn["bonus"]["atk"] - 1.25) < 1e-6, str(syn["bonus"]))
        ok(tag + ".synTable", len(syn["list"]) == 4, str([s["id"] for s in syn["list"]]))
        ok(tag + ".synBilingual", all(s["ko"] and s["en"] and s["dsKo"] and s["dsEn"] for s in syn["list"]), "")
        page.evaluate("() => { GAME.deck().deck.slice().forEach(id => GAME.unequip(id)); ['h_gangamchan','h_kimyusin'].forEach(id => GAME.heroGive(id)); ['h_gangamchan','h_kimyusin'].forEach(id => GAME.equip(id)); }")
        g = page.evaluate("() => GAME.synergies()")
        ok(tag + ".synGenius", "genius" in g["active"] and abs(g["bonus"]["cd"] - 0.8) < 1e-6 and abs(g["bonus"]["critDmg"] - 1.3) < 1e-6,
           str(g["bonus"]))
        page.evaluate("() => { GAME.deck().deck.slice().forEach(id => GAME.unequip(id)); ['h_sejong','h_heojun'].forEach(id => GAME.equip(id)); }")
        pc = page.evaluate("() => GAME.synergies()")
        ok(tag + ".synPeace", "peace" in pc["active"] and abs(pc["bonus"]["gold"] - 1.2) < 1e-6 and pc["bonus"]["heal"] == 6, str(pc["bonus"]))
        page.evaluate("() => { GAME.deck().deck.slice().forEach(id => GAME.unequip(id)); ['h_gyebaek','h_shinlip'].forEach(id => GAME.heroGive(id)); ['h_gyebaek','h_shinlip'].forEach(id => GAME.equip(id)); }")
        ls = page.evaluate("() => GAME.synergies()")
        ok(tag + ".synLastStand", "laststand" in ls["active"] and abs(ls["bonus"]["boss"] - 1.35) < 1e-6, str(ls["bonus"]))

        # 보스 피해 +35%가 실제 데미지에 들어간다
        boss = page.evaluate("""() => {
          GAME.close(); GAME.setAutoSkip(false); GAME.setWave(0);
          GAME.killAll(); GAME.sim(0.2);
          GAME.moveTo(0, 700); GAME.spawnAt('boss', 30, 705);
          return GAME.hurtBoss(100);
        }""")
        ok(tag + ".bossDamage", boss is not None and 134 <= boss["drop"] <= 136, str(boss))

        # 필드 아군 ATK +25%
        field = page.evaluate("""() => {
          GAME.deck().deck.slice().forEach(id => GAME.unequip(id));
          GAME.heroGive('h_yisunsin');
          GAME.equip('h_yisunsin');
          const solo = GAME.buffs().atkMul;
          GAME.heroGive('h_eulji'); GAME.equip('h_eulji');
          const duo = GAME.buffs().atkMul;
          return { solo, duo, ratio: duo / Math.max(0.0001, solo) };
        }""")
        ok(tag + ".synAtkField", 1.2 <= field["ratio"] <= 1.3, str(field))

        # ---------------------------------------------------------- 6) 전용 장비 매칭
        page.evaluate("""() => {
          ['h_yisunsin','h_sejong','h_eulji','h_kimyusin','h_heojun','h_gangamchan'].forEach(id => GAME.heroGive(id));
          GAME.deck().deck.slice().forEach(id => GAME.unequip(id));
          ['h_yisunsin','h_eulji','h_gangamchan','h_kimyusin','h_heojun'].forEach(id => GAME.equip(id));
          ['dragon_flame_sword','gwangmu_crown','lightning_spear','joseon_blade','jade_charm','jade_dragon_aura','white_tiger_aura'].forEach(id => GAME.gearGive(id));
          GAME.gearEquip('dragon_flame_sword');
        }""")
        ex = page.evaluate("() => ({ e: GAME.exclusive(), eq: GAME.gear().eq })")
        ids_ex = set(m["id"] for m in ex["e"]["matches"])
        ok(tag + ".exYiSunSin", "yisunsin" in ids_ex and abs(ex["e"]["bonus"]["craneAoe"] - 1.4) < 1e-6 and ex["e"]["bonus"]["burn"] == 2,
           str([ex["e"]["matches"], ex["eq"]]))
        page.evaluate("() => { GAME.unequip('h_kimyusin'); GAME.equip('h_sejong'); GAME.gearEquip('gwangmu_crown'); }")
        ex2 = page.evaluate("() => GAME.exclusive()")
        ok(tag + ".exSejong", "sejong" in set(m["id"] for m in ex2["matches"]) and abs(ex2["bonus"]["stun"] - 1.5) < 1e-6
           and abs(ex2["bonus"]["buffDur"] - 1.5) < 1e-6, str(ex2["bonus"]))
        # 같은 칸(무기·오라)은 하나만 장착되므로 차례대로 확인한다
        page.evaluate("() => { GAME.gearEquip('lightning_spear'); GAME.gearEquip('jade_dragon_aura'); }")
        ex3 = page.evaluate("() => GAME.exclusive()")
        ok(tag + ".exChain", "storm" in set(m["id"] for m in ex3["matches"]) and ex3["bonus"]["chain"] == 3, str(ex3["bonus"]))
        page.evaluate("() => { GAME.unequip('h_sejong'); GAME.equip('h_kimyusin'); GAME.gearEquip('joseon_blade'); GAME.gearEquip('white_tiger_aura'); }")
        ex4 = page.evaluate("() => GAME.exclusive()")
        ok(tag + ".exBlade", "blade" in set(m["id"] for m in ex4["matches"]) and abs(ex4["bonus"]["crit"] - 0.15) < 1e-6
           and abs(ex4["bonus"]["boss"] - 0.3) < 1e-6, str(ex4["bonus"]))
        page.evaluate("() => { GAME.gearEquip('jade_charm'); }")
        ex5 = page.evaluate("() => GAME.exclusive()")
        ok(tag + ".exHealer", "healer" in set(m["id"] for m in ex5["matches"]) and abs(ex5["bonus"]["heal"] - 0.5) < 1e-6, str(ex5["bonus"]))
        ok(tag + ".exTable", len(ex["e"]["table"]) == 5 and all(t["ko"] and t["en"] for t in ex["e"]["table"]), "")
        page.evaluate("() => GAME.openLobby('gear')")
        page.wait_for_timeout(320)
        dom = page.evaluate("() => ({ badge: document.querySelectorAll('#modal .exBadge').length, txt: document.getElementById('modal').innerText })")
        ok(tag + ".exBadgeGear", dom["badge"] >= 1 and (("전용 매칭" in dom["txt"]) if lang == "ko" else ("EXCLUSIVE" in dom["txt"])), str(dom["badge"]))
        page.evaluate("() => GAME.openLobby('deck')")
        page.wait_for_timeout(300)
        dom2 = page.evaluate("() => ({ badge: document.querySelectorAll('#modal .exBadge').length, syn: document.querySelectorAll('#modal .synBadge').length })")
        ok(tag + ".badgeDeck", dom2["badge"] >= 1 and dom2["syn"] >= 4, str(dom2))

        # ---------------------------------------------------------- 7) 병사 각성
        page.evaluate("""() => {
          GAME.deck().deck.slice().forEach(id => GAME.unequip(id));
          GAME.heroGive('h_militia'); GAME.heroGive('h_militia');
          GAME.setJade(400);
        }""")
        aw = page.evaluate("() => { const r = GAME.awaken('h_militia'); return { r, jade: GAME.jade(), cut: GAME.cutscene() }; }")
        ok(tag + ".awaken", aw["r"]["ok"] is True and aw["r"]["hero"] in
           ["h_eulji", "h_gangamchan", "h_kimyusin", "h_heojun", "h_gyebaek", "h_shinlip"], str(aw["r"]))
        ok(tag + ".awakenCost", aw["jade"] == 100, str(aw["jade"]))
        ok(tag + ".awakenCutscene", aw["cut"]["on"] is True and aw["cut"]["hero"] == aw["r"]["hero"], str(aw["cut"]))
        bad = page.evaluate("() => GAME.awaken('h_yisunsin')")
        ok(tag + ".awakenHeroBlocked", bad["ok"] is False and bad["reason"] == "not-soldier", str(bad))

        # ---------------------------------------------------------- 8) 위인 소환 컷신
        cut = page.evaluate("""() => {
          GAME.heroCutscene('h_sejong');
          const e = document.getElementById('cutscene');
          const r = e.getBoundingClientRect();
          return { cls: e.className, name: document.getElementById('cutName').textContent,
                   quote: document.getElementById('cutQuote').textContent,
                   kicker: document.getElementById('cutKicker').textContent,
                   icon: document.getElementById('cutIcon').textContent,
                   pillar: !!document.querySelector('#cutscene .cPillar'),
                   on: GAME.cutscene().on, w: Math.round(r.width) };
        }""")
        ok(tag + ".cutsceneDom", cut["on"] is True and "on" in cut["cls"] and cut["pillar"] and cut["icon"],
           str([cut["cls"], cut["icon"]]))
        ok(tag + ".cutsceneName", ("세종" in cut["name"]) if lang == "ko" else ("Sejong" in cut["name"]), cut["name"])
        ok(tag + ".cutsceneQuote", len(cut["quote"]) > 3, cut["quote"])
        page.click("#cutscene")
        page.wait_for_timeout(150)
        ok(tag + ".cutsceneSkip", page.evaluate("() => GAME.cutscene().on") is False, "")

        # ---------------------------------------------------------- 9) 새 위인 스킬 3종
        page.evaluate("""() => {
          GAME.deck().deck.slice().forEach(id => GAME.unequip(id));
          ['h_sejong','h_kimyusin','h_shinlip'].forEach(id => { GAME.heroGive(id); GAME.equip(id); });
          GAME.close(); GAME.setAutoSkip(false); GAME.setWave(0); GAME.killAll(); GAME.sim(0.2);
          GAME.moveTo(0, 700);
          GAME.spawnAt('boss', 0, 724); GAME.spawnAt('boss', 6, 730); GAME.spawnAt('boss', -6, 736);
          GAME.summonDeck(true);
        }""")
        page.wait_for_timeout(250)
        skills = page.evaluate("""() => {
          GAME.heroBurst(true);
          return { stun: GAME.stunCount(), bleed: GAME.bleedCount(), st: GAME.state(),
                   units: GAME.cardUnits(), casts: GAME.skillCasts() };
        }""")
        ok(tag + ".skillHunmin", skills["stun"]["n"] >= 1 and skills["stun"]["max"] >= 2.0, str(skills["stun"]))
        ok(tag + ".skillHunminBuff", skills["st"]["allySpd"] > 0 and skills["st"]["expBuff"] > 0, str([skills["st"]["allySpd"], skills["st"]["expBuff"]]))
        ok(tag + ".skillHwarang", skills["st"]["critBuff"] > 0, str(skills["st"]["critBuff"]))
        ok(tag + ".skillTangeum", skills["bleed"] >= 1, str(skills["bleed"]))
        ok(tag + ".heroUnitsSkill", len([u for u in skills["units"] if u["skill"]]) >= 2, str(skills["units"]))

        # ---------------------------------------------------------- 10) 결투장 (5칸 + 시너지)
        page.evaluate("""() => {
          GAME.deck().deck.slice().forEach(id => GAME.unequip(id));
          ['h_yisunsin','h_eulji','h_gangamchan','h_kimyusin','h_sejong'].forEach(id => GAME.heroGive(id));
          ['h_yisunsin','h_eulji','h_gangamchan','h_kimyusin','h_sejong'].forEach(id => GAME.equip(id));
          GAME.arenaReset();
        }""")
        p5 = page.evaluate("() => GAME.arena().power")
        page.evaluate("() => { GAME.unequip('h_sejong'); }")
        p4 = page.evaluate("() => GAME.arena().power")
        ok(tag + ".arenaFivePower", p5 > p4, str([p4, p5]))
        page.evaluate("() => { GAME.equip('h_sejong'); }")
        du = page.evaluate("() => { const a = GAME.arena(); return GAME.arenaFight(a.opponents[0].key, 9, 0.5); }")
        ok(tag + ".arenaDuel5", du["actions"] > 2 and len(du["events"]) > 4, str([du["actions"], len(du["events"])]))
        ok(tag + ".arenaSynBadge", page.evaluate("""() => { GAME.openLobby('arena'); return document.querySelectorAll('#modal .synBadge.on').length; }""") >= 1, "")

        # ---------------------------------------------------------- 11) 다국어
        if lang == "en":
            for tab, nm in (("lobby", "Lobby"), ("deck", "Deck"), ("gear", "Gear"), ("arena", "Arena"), ("gacha", "Summon")):
                page.evaluate("(t) => GAME.openLobby(t)", tab)
                page.wait_for_timeout(300)
                left = page.evaluate(HANGUL_JS)
                ok(tag + ".noHangul-" + tab, len(left) == 0, "; ".join(left[:4]))
            page.evaluate("() => GAME.heroCutscene('h_sejong')")
            page.wait_for_timeout(300)
            lc = page.evaluate(HANGUL_JS)
            ok(tag + ".noHangulCutscene", len(lc) == 0, "; ".join(lc[:4]))
            page.evaluate("() => GAME.close()")
            page.wait_for_timeout(200)
            page.evaluate("() => GAME.banner('WAVE 5', 'BOSS', 'wave')")
            page.wait_for_timeout(300)
            lb = page.evaluate(HANGUL_JS)
            ok(tag + ".noHangulBanner", len(lb) == 0, "; ".join(lb[:4]))
            page.wait_for_timeout(120)
            ok(tag + ".noHangulHud", len(page.evaluate(HANGUL_JS)) == 0, "")

        # ---------------------------------------------------------- 12) 영구 보관
        page.evaluate("() => { GAME.arenaReset(); GAME.arenaSetPoints(500); }")
        page.reload(wait_until="load", timeout=90000)
        page.wait_for_function("() => window.GAME && window.GAME.state().started", timeout=60000)
        page.wait_for_timeout(400)
        after = page.evaluate("() => ({ s5: GAME.slot5(), deck: GAME.deck().deck, arena: GAME.arena().points })")
        ok(tag + ".persistSlot5", after["s5"]["unlocked"] is True and len(after["deck"]) == 5 and after["arena"] == 500, str(after))

        # ---------------------------------------------------------- 13) 스크린샷
        if shot and lang == "ko" and viewport["width"] == 390:
            page.evaluate("""() => {
              ['h_yisunsin','h_sejong','h_eulji','h_gangamchan','h_kimyusin','h_heojun','h_gyebaek','h_shinlip'].forEach(id => GAME.heroGive(id));
              GAME.deck().deck.slice().forEach(id => GAME.unequip(id));
              ['h_yisunsin','h_sejong','h_eulji','h_gangamchan','h_kimyusin'].forEach(id => GAME.equip(id));
              ['dragon_flame_sword','gwangmu_crown','lightning_spear','joseon_blade','jade_charm','turtle_flag','yongpo_robe','white_tiger_aura','jade_dragon_aura'].forEach(id => GAME.gearGive(id));
              GAME.gearEquipBest();
              GAME.setJade(1200);
              GAME.openLobby('deck');
            }""")
            page.wait_for_timeout(600)
            page.screenshot(path=os.path.join(SHOTS, "palace-v8-heroes.png"))
            page.evaluate("() => { GAME.close(); GAME.heroCutscene('h_sejong'); }")
            page.wait_for_timeout(700)
            page.screenshot(path=os.path.join(SHOTS, "palace-v8-cutscene.png"))
            # 깨끗한 인게임 화면: 새로고침 후 영웅 5명만 세우고 배너를 띄운다
            page.reload(wait_until="load", timeout=90000)
            page.wait_for_function("() => window.GAME && window.GAME.state().started", timeout=60000)
            page.wait_for_timeout(700)
            page.evaluate("""() => {
              GAME.close();
              GAME.moveTo(0, 600);
              GAME.cam(0.45, 0.18, 26);
              ['h_yisunsin','h_sejong','h_eulji','h_gangamchan','h_kimyusin'].forEach(id => { GAME.heroGive(id); GAME.equip(id); });
              GAME.summonDeck(true);
              GAME.setWave(4);
            }""")
            page.wait_for_timeout(1600)
            page.evaluate("() => GAME.banner('WAVE 5', '보스 등장! 어좌를 지켜라', 'wave', 6)")
            page.wait_for_timeout(900)
            page.screenshot(path=os.path.join(SHOTS, "palace-v8-hud.png"))

        ok(tag + ".noConsoleErrors", len(errors) == 0, " | ".join(errors[:3]))
        browser.close()
    return rows


def main():
    rows = []
    only = os.environ.get("V8_ONLY", "")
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
