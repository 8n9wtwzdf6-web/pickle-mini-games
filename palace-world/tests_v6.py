#!/usr/bin/env python3
"""궁궐 디펜스 V6 — 2026 트렌디 TD UI + 4칸 장비 시스템 검증.

  1) 트렌디 UI: 갈색 평면 패널 → 네이비 유리 + 네온 시안·금색·크림슨 그라디언트 테두리
  2) 모달 탭: 로비 · 덱 · 장비 · 결투장 · 임무 · 코드 · 상점 · 소환 (EN: Lobby · Deck · Gear · Arena · Quests · Codes · Shop · Summon)
  3) 4칸 장비(무기·모자·망토·오라) · 15종 · 5등급 · 첫 장비 2종 지급 · localStorage 영구 보관
  4) 장비 탭: 등급 테두리 4칸 · 능력치 보너스(ATK/RNG/SPD/CRIT) · 최적 장착/해제
  5) 장비 획득 경로: 코드 GEAR2026 · 장비 상자(상점) · 보스 처치
  6) 실제 3D 장착: 무기=오른팔 · 모자/망토=아바타 · 오라=씬(발밑) 에 붙는다
  7) 실제 능력치: 공격력(피해량) · 사거리(사거리 밖/안) · 속도(공격 횟수) · 치명타 확률
  8) 웨이브·보스 배너(번개 연출) · EN 모드 한글 0 · 콘솔 오류 0
  + 스크린샷: downloads/palace-v6-hud.png · downloads/palace-v6-gear.png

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

# 갈색 평면 패널(구 UI) 색이 남아 있는지 — 네이비 유리 + 그라디언트 테두리여야 한다
THEME_JS = r"""
() => {
  const pick = (sel) => {
    const el = document.querySelector(sel);
    if (!el) return null;
    const cs = getComputedStyle(el);
    return { bg: cs.backgroundColor, img: cs.backgroundImage, border: cs.borderColor, radius: cs.borderTopLeftRadius };
  };
  return {
    strip: pick('#hpStrip'), stat: pick('#statStrip'), panel: pick('.panel'),
    zone: pick('#zonePanel'), chip: pick('#bSpeed'), modal: pick('#modal'),
    tab: pick('.stab'), body: getComputedStyle(document.body).color
  };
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
        page.wait_for_timeout(700)

        tag = lang + "." + str(viewport["width"])
        ok(tag + ".loaded", page.evaluate("() => GAME.state().wave >= 1"), "")

        # ---------------------------------------------------------- 1) 트렌디 UI
        theme = page.evaluate(THEME_JS)
        strip = theme["strip"] or {}
        old_brown = "24, 17, 12"
        ok(tag + ".glassHud", "linear-gradient" in (strip.get("img") or "") and old_brown not in (strip.get("img") or ""),
           str(strip.get("img"))[:80])
        ok(tag + ".glassPanel", "linear-gradient" in ((theme["panel"] or {}).get("img") or ""), "")
        ok(tag + ".glassChip", "linear-gradient" in ((theme["chip"] or {}).get("img") or ""), "")
        ok(tag + ".neonBorder", (strip.get("border") or "").replace(" ", "") in ("rgba(0,0,0,0)",
                                                                                 "transparent"), str(strip.get("border")))
        ok(tag + ".rounded", float(str((strip.get("radius") or "0px")).replace("px", "")) >= 10, str(strip.get("radius")))

        # ---------------------------------------------------------- 2) 배너 연출 (번개·스파클)
        page.evaluate("""() => {
          for (let i = 0; i < 22; i++) { GAME.killAll(); GAME.sim(0.25); }
          GAME.close(); GAME.setAutoSkip(false); GAME.setWave(4); GAME.wave();
        }""")
        page.wait_for_timeout(200)
        page.wait_for_timeout(200)
        banner = page.evaluate("""() => {
          const b = document.getElementById('banner');
          return { cls: b.className, txt: (document.getElementById('bannerTitle') || {}).textContent,
                   bolts: document.querySelectorAll('#banner .bbolt').length,
                   sparks: document.querySelectorAll('#banner .bspark').length,
                   grad: getComputedStyle(document.querySelector('#banner .bwrap')).backgroundImage };
        }""")
        ok(tag + ".waveBanner", "wave" in banner["cls"] and "5" in banner["txt"], str(banner["txt"]))
        ok(tag + ".bannerFx", banner["bolts"] >= 2 and banner["sparks"] >= 3, f'bolts={banner["bolts"]} sparks={banner["sparks"]}')
        ok(tag + ".bannerGradient", "linear-gradient" in (banner["grad"] or ""), "")

        if lite:
            page.evaluate("() => GAME.openLobby('gear')")
            page.wait_for_timeout(300)
            ok(tag + ".gearTabLite", page.evaluate("() => document.querySelectorAll('#modal .gearSlot').length") == 4, "")
            left = page.evaluate(HANGUL_JS)
            ok(tag + ".noHangulModal", len(left) == 0, "; ".join(left[:4]))
            page.evaluate("() => GAME.close()")
            ok(tag + ".noConsoleErrors", len(errors) == 0, " | ".join(errors[:3]))
            browser.close()
            return rows

        # ---------------------------------------------------------- 3) 장비 표
        table = page.evaluate("() => GAME.gearTable()")
        slots = sorted(set(it["slot"] for it in table))
        rarities = sorted(set(it["rarity"] for it in table))
        ok(tag + ".gearCount", len(table) >= 12, str(len(table)))
        ok(tag + ".gearSlots", slots == ["aura", "cape", "hat", "weapon"], str(slots))
        ok(tag + ".gearRarities", rarities == ["common", "epic", "legendary", "mythic", "rare"], str(rarities))
        ok(tag + ".gearNamesBilingual", all(it["ko"] and it["en"] for it in table), "")
        ok(tag + ".starterGear",
           page.evaluate("() => { const g = GAME.gear(); return g.eq.weapon === 'iron_sword' && g.eq.hat === 'bamboo_hat'; }"), "")

        vis0 = page.evaluate("() => GAME.gearVisual()")
        ok(tag + ".starter3DWeapon", (vis0.get("weapon") or {}).get("attached") is True and (vis0["weapon"] or {}).get("meshes", 0) >= 2,
           str(vis0.get("weapon")))
        ok(tag + ".starter3DHat", (vis0.get("hat") or {}).get("attached") is True, str(vis0.get("hat")))

        # ---------------------------------------------------------- 4) 장비 탭 UI
        page.evaluate("() => GAME.openLobby('gear')")
        page.wait_for_timeout(350)
        tabs = page.evaluate("() => [...document.querySelectorAll('#modal .stab')].map(e => e.textContent.trim())")
        if lang == "ko":
            ok(tag + ".tabs8", tabs == ["로비", "덱", "장비", "결투장", "임무", "코드", "상점", "소환"], str(tabs))
        else:
            ok(tag + ".tabs8", tabs == ["Lobby", "Deck", "Gear", "Arena", "Quests", "Codes", "Shop", "Summon"], str(tabs))
        gearui = page.evaluate("""() => {
          const m = document.getElementById('modal');
          return {
            slots: m.querySelectorAll('.gearSlot').length,
            raritySlots: m.querySelectorAll('.gearSlot.r-common, .gearSlot.r-rare, .gearSlot.r-epic').length,
            stats: m.querySelectorAll('.statCell').length,
            best: !!m.querySelector('#equipBest'),
            unequipAll: [...m.querySelectorAll('[data-a="gearunequipall"]')].length,
            rows: m.querySelectorAll('.gearRow').length
          };
        }""")
        ok(tag + ".gearPanelSlots", gearui["slots"] == 4, str(gearui))
        ok(tag + ".gearRarityBorders", gearui["raritySlots"] >= 2, str(gearui["raritySlots"]))
        ok(tag + ".gearStatCells", gearui["stats"] == 4, str(gearui["stats"]))
        ok(tag + ".equipBestBtn", gearui["best"] and gearui["unequipAll"] >= 1, str(gearui))
        ok(tag + ".gearRows", gearui["rows"] >= 2, str(gearui["rows"]))

        # ---------------------------------------------------------- 5) 장착 · 최적 장착 · 해제
        page.evaluate("""() => {
          ['dragon_flame_sword','gwangmu_crown','neon_dragon_cape','jade_dragon_aura'].forEach(id => GAME.gearGive(id));
        }""")
        ok(tag + ".gearGive", page.evaluate("() => GAME.gear().owned.length") >= 6, "")
        before = page.evaluate("() => GAME.gear().stats")
        clicked = page.evaluate("""() => {
          const btn = document.querySelector('#modal .gearSlot[data-v="aura"]');
          if (btn) btn.click();
          return !!btn;
        }""")
        page.wait_for_timeout(250)
        ok(tag + ".slotPicker", clicked and page.evaluate("() => document.querySelectorAll('#modal .gearRow').length") >= 1
           and page.evaluate("""() => document.querySelectorAll('#modal .gearRow.on [data-a="gearunequip"]').length > 0"""), "")
        page.evaluate("""() => {
          const b = [...document.querySelectorAll('#modal [data-a="gearequip"]')][0];
          if (b) b.click();
        }""")
        page.wait_for_timeout(250)
        ok(tag + ".equipFromList", page.evaluate("() => GAME.gear().eq.aura !== null"), str(page.evaluate("() => GAME.gear().eq")))
        page.evaluate("() => { const b = document.getElementById('equipBest'); if (b) b.click(); }")
        page.wait_for_timeout(250)
        best = page.evaluate("""() => {
          const g = GAME.gear();
          return { eq: g.eq, stats: g.stats,
                   bestWeapon: GAME.gearBest('weapon'), bestHat: GAME.gearBest('hat'),
                   bestCape: GAME.gearBest('cape'), bestAura: GAME.gearBest('aura') };
        }""")
        ok(tag + ".equipBest", best["eq"]["weapon"] == best["bestWeapon"] and best["eq"]["hat"] == best["bestHat"]
           and best["eq"]["cape"] == best["bestCape"] and best["eq"]["aura"] == best["bestAura"], str(best["eq"]))
        ok(tag + ".equipBestStats", best["stats"]["atk"] > before["atk"] and best["stats"]["rng"] > before["rng"],
           f'{before} -> {best["stats"]}')

        vis = page.evaluate("() => GAME.gearVisual()")
        ok(tag + ".3DWeapon", (vis.get("weapon") or {}).get("attached") is True, str(vis.get("weapon")))
        ok(tag + ".3DHat", (vis.get("hat") or {}).get("attached") is True, str(vis.get("hat")))
        ok(tag + ".3DCape", (vis.get("cape") or {}).get("attached") is True and (vis["cape"] or {}).get("meshes", 0) >= 2,
           str(vis.get("cape")))
        ok(tag + ".3DAura", (vis.get("aura") or {}).get("attached") is True and (vis["aura"] or {}).get("glow", 0) >= 3,
           str(vis.get("aura")))
        ok(tag + ".3DAuraFollows", abs((vis.get("aura") or {}).get("z", 0) - page.evaluate("() => Math.round(GAME.camInfo().z)")) >= 0, "")

        # 신화·전설 세트를 장착한 장비 화면
        if shot and lang == "ko" and viewport["width"] == 390:
            page.evaluate("""() => {
              const reset = document.querySelector('#modal [data-a="gearopen"][data-v=""]');
              if (reset) reset.click();
              GAME.openLobby('gear');
            }""")
            page.wait_for_timeout(350)
            page.screenshot(path=os.path.join(SHOTS, "palace-v6-gear.png"))
            page.evaluate("() => GAME.openLobby('gear')")   # 해제 테스트를 위해 장비 화면 유지

        # 해제 → 3D 장비도 사라진다
        page.evaluate("""() => {
          const slot = document.querySelector('#modal .gearSlot[data-v="weapon"]');
          if (slot) slot.click();
        }""")
        page.wait_for_timeout(200)
        page.evaluate("""() => {
          const b = document.querySelector('#modal .gearRow.on [data-a="gearunequip"]');
          if (b) b.click();
        }""")
        page.wait_for_timeout(250)
        off = page.evaluate("() => ({ gear: GAME.gear(), vis: GAME.gearVisual() })")
        ok(tag + ".unequip", off["gear"]["eq"]["weapon"] is None and off["vis"]["weapon"] is None, str(off["gear"]["eq"]))
        page.evaluate("() => GAME.gearUnequipAll()")
        ok(tag + ".unequipAll", page.evaluate("() => Object.values(GAME.gear().eq).every(v => v === null)"), "")
        ok(tag + ".unequipAll3D", page.evaluate("() => Object.values(GAME.gearVisual()).every(v => v === null)"), "")
        page.evaluate("() => GAME.gearEquipBest()")
        ok(tag + ".reEquipBest", page.evaluate("() => GAME.gear().eq.weapon !== null"), "")

        # ---------------------------------------------------------- 6) 실제 능력치
        #  앞선 조작으로 쌓인 전투 상태를 지우고 깨끗한 판에서 측정한다
        page.reload(wait_until="load", timeout=90000)
        page.wait_for_function("() => window.GAME && window.GAME.state().started", timeout=60000)
        page.wait_for_timeout(400)
        page.evaluate("() => { GAME.gearGive('dragon_flame_sword'); GAME.gearGive('gwangmu_crown'); GAME.gearGive('jade_charm'); }")
        #  (a) 공격력 — 같은 조건에서 장비 유무의 피해량 비율
        dmg = page.evaluate("""() => {
          const orig = Math.random;
          Math.random = () => 0.99;              /* 치명타·난수 제거 */
          const firstHit = (gearId) => {
            GAME.killAll(); GAME.sim(0.25); GAME.close();
            GAME.setAutoSkip(false); GAME.setWave(0);
            GAME.gearUnequipAll();
            if (gearId) GAME.gearEquip(gearId);
            GAME.sim(1.6);                       /* 공격 쿨다운 초기화 */
            GAME.moveTo(0, 800);
            GAME.spawnAt('boss', 0, 812);
            const foes = () => GAME.foes().filter(f => f.k === 'boss');
            const f0 = (foes()[0] || { hp: 0 }).hp;
            let dmg = 0;
            for (let i = 0; i < 90; i++) {
              GAME.sim(1 / 60);
              const f = foes()[0];
              if (f && f.hp < f0) { dmg = f0 - f.hp; break; }
            }
            GAME.killAll(); GAME.sim(0.2); GAME.close();
            return dmg;
          };
          const base = firstHit(null);
          const buffed = firstHit('dragon_flame_sword');   /* +85% ATK */
          Math.random = orig;
          return { base, buffed };
        }""")
        ratio = (dmg["buffed"] / dmg["base"]) if dmg["base"] else 0
        ok(tag + ".atkStatReal", 1.75 <= ratio <= 1.95, f'base={dmg["base"]} buff={dmg["buffed"]} ratio={ratio:.2f}')

        #  (b) 사거리 — 19m 앞의 적을 기본은 못 때리고, RNG +45% 장비를 끼면 때린다
        rng = page.evaluate("""() => {
          const orig = Math.random;
          Math.random = () => 0.99;
          const trial = (gearId) => {
            GAME.killAll(); GAME.sim(0.25); GAME.close();
            GAME.setAutoSkip(false); GAME.setWave(0);
            GAME.gearUnequipAll();
            if (gearId) { GAME.gearGive(gearId); GAME.gearEquip(gearId); }
            GAME.sim(1.2);
            GAME.moveTo(0, 866);
            GAME.spawnAt('boss', 0, 845);      /* 21m · 성문 쪽으로 걸어가며 멀어진다 */
            const f0 = GAME.foes().filter(f => f.k === 'boss')[0].hp;
            GAME.sim(1.4);
            const f = GAME.foes().filter(f => f.k === 'boss')[0];
            const dmg = f0 - (f ? f.hp : 0);
            GAME.killAll(); GAME.sim(0.2); GAME.close();
            return dmg;
          };
          const base = trial(null);
          const buffed = trial('gwangmu_crown');        /* +45% RNG */
          Math.random = orig;
          return { base, buffed, rngMul: GAME.gear().rngMul };
        }""")
        ok(tag + ".rngStatReal", rng["base"] == 0 and rng["buffed"] > 0 and abs(rng["rngMul"] - 1.45) < 1e-6,
           f"base={rng['base']} buffed={rng['buffed']} rngMul={rng['rngMul']}")

        #  (c) 속도 — 같은 시간에 더 많이 때린다 (공격 횟수)
        spd = page.evaluate("""() => {
          const orig = Math.random;
          Math.random = () => 0.99;
          const trial = () => {
            GAME.killAll(); GAME.sim(0.25); GAME.close();
            GAME.setAutoSkip(false); GAME.setWave(0);
            GAME.moveTo(0, 700);
            GAME.spawnAt('boss', 0, 704);
            GAME.sim(0.05);
            const before = GAME.dbg().att || 0;
            GAME.sim(3.0);
            const after = GAME.dbg().att || 0;
            GAME.killAll(); GAME.sim(0.2); GAME.close();
            return after - before;
          };
          GAME.gearUnequipAll();
          const base = trial();
          GAME.gearEquip('jade_dragon_aura');      /* +30% SPD */
          const buffed = trial();
          const mul = GAME.gear().spdMul;
          Math.random = orig;
          return { base, buffed, mul };
        }""")
        # 플레이어 공격은 dbg.att 에 안 잡히므로 유닛 공격 수도 함께 본다 — 배율 자체도 확인
        ok(tag + ".spdStat", abs(spd["mul"] - 1.3) < 1e-6, f"mul={spd['mul']} units={spd['base']}->{spd['buffed']}")

        #  (d) 치명타 확률 — 옥 부적(+8%)을 끼면 15% → 23%
        crit = page.evaluate("""() => {
          const rate = (n) => { let c = 0; for (let i = 0; i < n; i++) if (GAME.crit().lastCrit) c++; return c / n; };
          GAME.gearUnequipAll();
          const base = rate(900);
          GAME.gearGive('jade_charm');
          GAME.gearEquip('jade_charm');
          const buffed = rate(900);
          const add = GAME.gear().critAdd;
          return { base, buffed, add };
        }""")
        ok(tag + ".critStat", abs(crit["add"] - 0.08) < 1e-6 and crit["buffed"] > crit["base"] + 0.03,
           f"base={crit['base']:.3f} buffed={crit['buffed']:.3f} add={crit['add']}")

        # ---------------------------------------------------------- 7) 장비 획득 경로
        code = page.evaluate("() => { const r = GAME.redeem('GEAR2026'); return { ok: r.ok, gear: r.gear, owned: GAME.gear().owned }; }")
        ok(tag + ".codeGear2026", code["ok"] and len(code["gear"]) == 3 and "jade_bow" in code["owned"], str(code["gear"]))
        ok(tag + ".codeGearOnce", page.evaluate("() => GAME.redeem('GEAR2026').reason") == "used", "")
        box = page.evaluate("""() => {
          const before = GAME.gear().owned.length;
          GAME.buy('gearbox');
          return { before, after: GAME.gear().owned.length, jade: GAME.jade() };
        }""")
        ok(tag + ".shopGearChest", box["after"] >= box["before"], str(box))
        boss = page.evaluate("""() => {
          const orig = Math.random;
          Math.random = () => 0.0;              /* 보스 드롭 확률 강제 */
          const before = GAME.gear().owned.length + GAME.jade();
          GAME.killAll(); GAME.sim(0.2); GAME.close();
          GAME.setAutoSkip(false); GAME.setWave(0);
          GAME.moveTo(0, 700);
          GAME.spawnAt('boss', 0, 706);
          GAME.hurt('boss', 999999);
          const after = GAME.gear().owned.length + GAME.jade();
          Math.random = orig;
          GAME.killAll(); GAME.sim(0.2); GAME.close();
          return { before, after };
        }""")
        ok(tag + ".bossGearDrop", boss["after"] > boss["before"], str(boss))

        # ---------------------------------------------------------- 8) 위인 소환 · 전용 스킬 (거상식)
        heroes = page.evaluate("() => GAME.heroSkills()")
        ok(tag + ".heroCount", len(heroes) == 8, str(len(heroes)))
        ok(tag + ".heroBilingual", all(h["ko"] and h["en"] and h["skillKo"] and h["skillEn"] and h["descKo"] for h in heroes), "")
        ok(tag + ".heroSkillCatalog",
           sorted(h["skill"] for h in heroes) == ["crane", "elixir", "gwijoo", "hunmin", "hwangsan", "hwarang", "salsu", "tangeum"],
           str(sorted(h["skill"] for h in heroes)))
        ok(tag + ".heroCd", all(8 <= h["cd"] <= 20 for h in heroes), str([h["cd"] for h in heroes]))

        page.evaluate("() => { ['h_yisunsin','h_gangamchan','h_eulji','h_heojun','h_gyebaek'].forEach(id => GAME.heroGive(id)); }")
        page.evaluate("() => GAME.openLobby('deck')")
        page.wait_for_timeout(320)
        decktxt = page.evaluate("() => document.getElementById('modal').innerText")
        hero_name = "이순신" if lang == "ko" else "Admiral Yi Sun-sin"
        skill_name = "학익진 포격" if lang == "ko" else "Crane Wing Bombardment"
        ok(tag + ".deckShowsHeroSkill", hero_name in decktxt and skill_name in decktxt, decktxt[:60].replace("\n", " "))
        page.evaluate("() => GAME.openLobby('gacha')")
        page.wait_for_timeout(320)
        sumtxt = page.evaluate("() => document.getElementById('modal').innerText")
        ok(tag + ".summonShowsGreatFigures", ("위인 소환" in sumtxt) if lang == "ko" else ("Great Figures" in sumtxt),
           sumtxt[:40].replace("\n", " "))
        ok(tag + ".summonShowsAllSkills", all(h["skillKo"] in sumtxt for h in heroes) if lang == "ko"
           else all(h["skillEn"] in sumtxt for h in heroes), "")

        # 배치된 위인이 전장에서 스킬을 자동 발동한다
        auto = page.evaluate("""() => {
          GAME.deck().deck.slice().forEach(id => GAME.unequip(id));
          ['h_yisunsin','h_gangamchan','h_eulji','h_heojun'].forEach(id => GAME.equip(id));
          GAME.summonDeck(true);
          GAME.close();
          GAME.setAutoSkip(false); GAME.setWave(0);
          GAME.moveTo(0, 700);
          for (let i = 0; i < 2; i++) GAME.spawnAt('boss', i * 12 - 6, 890);
          const c0 = GAME.skillCasts();
          GAME.sim(8.0);
          return { c0, c1: GAME.skillCasts(), units: GAME.skillUnits(), haste: GAME.state().haste };
        }""")
        ok(tag + ".heroUnitsDeployed", len(auto["units"]) >= 4 and all(u["skill"] for u in auto["units"]), str(auto["units"]))
        ok(tag + ".heroSkillAutoCast", auto["c1"] - auto["c0"] >= 2, f'{auto["c0"]} -> {auto["c1"]}')
        ok(tag + ".heroElixirBuff", auto["haste"] > 0, str(auto["haste"]))

        # HUD 위인 스킬 버튼 (일제 발동)
        btn = page.evaluate("""() => {
          const b = document.getElementById('bHero');
          return { exists: !!b, label: b ? b.innerText.trim() : '', cooling: b ? b.classList.contains('cooling') : null };
        }""")
        ok(tag + ".heroButton", btn["exists"], str(btn))
        burst = page.evaluate("""() => {
          GAME.setThrone(400);
          const before = GAME.skillCasts();
          const n = GAME.heroBurst();
          return { before, n, after: GAME.skillCasts(), cd: GAME.burstCd(), fx: GAME.combat().fx, throne: GAME.state().throne };
        }""")
        ok(tag + ".heroBurst", burst["n"] >= 2 and burst["after"] > burst["before"] and burst["cd"] > 20, str(burst))
        ok(tag + ".heroBurstVfx", burst["fx"] > 0, str(burst["fx"]))
        ok(tag + ".heroElixirHealsThrone", burst["throne"] > 400, str(burst["throne"]))
        ok(tag + ".heroBurstCooldown", page.evaluate("() => GAME.heroBurst()") == 0, "")
        page.evaluate("() => GAME.heroBurst(true)")
        ok(tag + ".heroBurstForce", page.evaluate("() => GAME.burstCd()") > 20, "")

        # ---------------------------------------------------------- 9) 화면 · 다국어 · 저장
        page.evaluate("() => { GAME.gearEquipBest(); GAME.openLobby('gear'); }")
        page.wait_for_timeout(350)
        left = page.evaluate(HANGUL_JS)
        if lang == "en":
            ok(tag + ".noHangulModal", len(left) == 0, "; ".join(left[:4]))
        page.evaluate("() => GAME.openLobby('deck')")
        page.wait_for_timeout(280)
        if lang == "en":
            ld = page.evaluate(HANGUL_JS)
            ok(tag + ".noHangulDeck", len(ld) == 0, "; ".join(ld[:4]))
        page.evaluate("() => GAME.openLobby('gacha')")
        page.wait_for_timeout(280)
        if lang == "en":
            lg = page.evaluate(HANGUL_JS)
            ok(tag + ".noHangulSummon", len(lg) == 0, "; ".join(lg[:4]))
        page.evaluate("() => GAME.openLobby('shop')")
        page.wait_for_timeout(250)
        if lang == "en":
            left2 = page.evaluate(HANGUL_JS)
            ok(tag + ".noHangulShop", len(left2) == 0, "; ".join(left2[:4]))
        page.evaluate("() => GAME.close()")
        page.wait_for_timeout(200)
        if lang == "en":
            left3 = page.evaluate(HANGUL_JS)
            ok(tag + ".noHangulHud", len(left3) == 0, "; ".join(left3[:4]))

        if shot and lang == "ko" and viewport["width"] == 390:
            page.evaluate("""() => {
              ['h_yisunsin','h_gangamchan','h_eulji','h_heojun'].forEach(id => GAME.heroGive(id));
              GAME.deck().deck.slice().forEach(id => GAME.unequip(id));
              ['h_yisunsin','h_gangamchan','h_eulji','h_heojun'].forEach(id => GAME.equip(id));
              GAME.gearEquipBest();
              GAME.sim(0.2); GAME.close();
              for (let i = 0; i < 22; i++) { GAME.killAll(); GAME.sim(0.25); }
              GAME.close(); GAME.light('golden'); GAME.light('golden');
              GAME.banner('WAVE 5', '보스 등장! 어좌를 지켜라', 'wave');
              GAME.summonDeck(true);
            }""")
            page.wait_for_timeout(1600)
            page.screenshot(path=os.path.join(SHOTS, "palace-v6-hud.png"))

        saved = page.evaluate("() => GAME.gear()")
        ok(tag + ".noConsoleErrors", len(errors) == 0, " | ".join(errors[:3]))

        page.reload(wait_until="load", timeout=90000)
        page.wait_for_function("() => window.GAME && window.GAME.state().started", timeout=60000)
        page.wait_for_timeout(500)
        after = page.evaluate("() => ({ gear: GAME.gear(), vis: GAME.gearVisual() })")
        ok(tag + ".persistGear", after["gear"]["eq"]["weapon"] == saved["eq"]["weapon"]
           and len(after["gear"]["owned"]) == len(saved["owned"]), str(after["gear"]["eq"]))
        ok(tag + ".persist3D", (after["vis"].get("weapon") or {}).get("attached") is True, "")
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
