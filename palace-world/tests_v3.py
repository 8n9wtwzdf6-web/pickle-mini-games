#!/usr/bin/env python3
"""궁궐 디펜스 V3 — 브라우저 안에서 게임 로직을 직접 돌리는 자동 검증.

Playwright(Chromium headless)로 palace-world/index.html 을 ?skip=1 로 열어
입장(15초 훅)·웨이브 압축·북문 4루트·균열·분열·치명타·번개·구슬·도깨비·
잭팟·어명·승급 배너를 실제 게임 상태로 확인한다. 종료 코드 0 = 전부 통과.
"""
import json
import os
import sys

from playwright.sync_api import sync_playwright

HERE = os.path.dirname(os.path.abspath(__file__))
URL = "file://" + os.path.join(HERE, "index.html") + "?skip=1&lang=ko"   # 회귀 검사는 한국어 고정

JS = r"""
() => {
  const R = [];
  const ok = (name, pass, detail) => R.push({ name, pass: !!pass, detail });
  const st = () => GAME.state();

  // 1) 15초 훅 — 입장 직후 첫 처치·첫 냥·첫 EXP
  const t0 = st();
  let firstKill = -1;
  for (let t = 1; t <= 15; t++) {
    GAME.sim(1);
    if (firstKill < 0 && st().kills > t0.kills) firstKill = t;
  }
  const t15 = st();
  ok('hook.firstKill<=15s', firstKill > 0 && firstKill <= 15, { firstKill, kills: t15.kills - t0.kills });
  ok('hook.money+', t15.money > t0.money, { before: t0.money, after: t15.money });
  ok('hook.exp+', t15.exp > t0.exp, { before: t0.exp, after: t15.exp });
  ok('hook.starterUnits', t0.units >= 1 && t0.units <= 3, { units: t0.units });
  ok('hook.starterZombies', t0.enemies >= 5, { foes: t0.enemies });

  // 2) 웨이브 전선 압축 & 4방위 확장
  const w1 = GAME.preview(1), w3 = GAME.preview(3), w4 = GAME.preview(4), w5 = GAME.preview(5), w7 = GAME.preview(7);
  ok('wave1-3.singleFront', [1, 2, 3].every(n => GAME.preview(n).every(x => x.r === 0)),
     { w1: [...new Set(w1.map(x => x.r))], w3: [...new Set(w3.map(x => x.r))] });
  ok('wave4.4fronts', [0, 1, 2, 3].every(r => w4.some(x => x.r === r)),
     { lanes: [...new Set(w4.map(x => x.r))].sort() });
  ok('wave5.splitGhost', w5.some(x => x.t === 'split'), { kinds: [...new Set(w5.map(x => x.t))].sort() });
  ok('wave7.boss', w7.some(x => x.t === 'boss'), {});

  // 3) 역병 균열 (총공세)
  const before = st().enemies;
  const rift = GAME.riftAt(5);
  ok('rift.6to10', rift >= 6 && rift <= 10, { spawned: rift, enemiesBefore: before, enemiesAfter: st().enemies });
  ok('rift.banner', (document.getElementById('bannerTitle') || {}).textContent.includes('균열'),
     { banner: (document.getElementById('bannerTitle') || {}).textContent });

  // 4) 분열 귀신 → 소형 2기
  GAME.killAll(); GAME.sim(0.2);
  const beforeSplit = st().enemies;
  GAME.spawnAt('split', 120, 600, 0);
  const splitId = GAME.foes().findIndex(f => f.k === 'split');
  const hpBefore = GAME.foes()[splitId].hp;
  GAME.hurt('split', 99999); GAME.sim(0.1);
  const minis = GAME.foes().filter(f => f.k === 'splitmini').length;
  ok('split.spawns2minis', minis === 2, { minis, enemiesBefore: beforeSplit, splitHp: hpBefore });

  // 5) 필드 구슬 — 5m 이내 자동 획득
  GAME.killAll(); GAME.sim(0.2);
  const orbBefore = st().orbsTaken, moneyBefore = st().money;
  GAME.moveTo(0, 600);
  GAME.spawnOrbAt(0, 601, 'gold');
  const orbNow = st().orbs;
  GAME.sim(0.3);
  ok('orb.pickupGold', st().orbsTaken === orbBefore + 1 && st().money >= moneyBefore + 35,
     { orbs: orbNow, taken: st().orbsTaken - orbBefore, money: st().money - moneyBefore });
  GAME.spawnOrbAt(0, 601, 'haste');
  GAME.sim(0.3);
  ok('orb.pickupHaste', st().haste > 0, { haste: st().haste });
  const orbFar = st().orbs;
  GAME.spawnOrbAt(300, 100, 'gold');
  GAME.sim(0.3);
  ok('orb.notPickedFar', st().orbs === orbFar + 1, { orbs: st().orbs });

  // 6) 치명타 15% × 2.5
  let crits = 0, dmgSum = 0;
  for (let i = 0; i < 400; i++) { const c = GAME.crit(); if (c.lastCrit) { crits++; dmgSum += c.dmg; } }
  const rate = crits / 400;
  ok('crit.rate~15%', rate > 0.09 && rate < 0.22, { rate: Math.round(rate * 1000) / 10 + '%' });
  ok('crit.2.5x', crits === 0 || Math.abs(dmgSum / crits - 250) < 0.001, { avg: crits ? dmgSum / crits : 0 });

  // 7) 번개 변종 연쇄
  GAME.killAll(); GAME.sim(0.2);
  GAME.spawnBolt(-40, 600);
  GAME.spawnAt('zombie', -38, 598, 0);
  GAME.spawnAt('zombie', -46, 596, 0);
  GAME.spawnAt('zombie', -34, 594, 0);
  const boltHp0 = GAME.foes().reduce((s, f) => s + f.hp, 0);
  GAME.sim(6);
  const boltHp1 = GAME.foes().reduce((s, f) => s + f.hp, 0);
  ok('bolt.damagesTargets', boltHp1 < boltHp0 || GAME.foes().length < 3, { hp0: boltHp0, hp1: boltHp1 });

  // 8) 전설 영웅 (스탯 2배 + 금빛 오라)
  GAME.killAll(); GAME.sim(0.1);
  GAME.setRes(100000, 100, 100, 0);
  GAME.unit('uibyeong', 20, 620);
  const uBefore = GAME.units().slice(-1)[0];
  GAME.makeLegendary(GAME.units().length - 1);
  const uAfter = GAME.units().slice(-1)[0];
  ok('legendary.doubleHp', uAfter.legend && uAfter.maxHp === uBefore.maxHp * 2,
     { before: uBefore.maxHp, after: uAfter.maxHp });
  ok('legendary.banner', (document.getElementById('bannerTitle') || {}).textContent.includes('전설'),
     { banner: (document.getElementById('bannerTitle') || {}).textContent });

  // 9) 하이리스크 어명 2종
  const throneMax0 = st().throneMax;
  GAME.edict('edict_blood');
  const bloodAtk = st().edictAtk;
  const throneAfter = GAME.state().throneMax;
  ok('edict.blood', bloodAtk === 1 && Math.abs(throneAfter - throneMax0 * 0.8) < 2,
     { throneMax: throneMax0, after: throneAfter, atk: bloodAtk });
  const m0 = st().money;
  GAME.edict('edict_gamble');
  const m1 = st().money;
  ok('edict.gamble', m1 === m0 || Math.abs(m1 - m0 * 2) < 1, { before: m0, after: m1 });

  // 10) 승급 배너 + 금빛 연출
  GAME.setRes(40000, 100, 100, 9000);
  const rankBefore = st().rank;
  GAME.rankUp();
  const bannerTxt = (document.getElementById('bannerTitle') || {}).textContent;
  ok('rankup.banner', st().rank === rankBefore + 1 && /승급/.test(bannerTxt), { banner: bannerTxt, rank: st().rank });

  // 11) 황금 도깨비 — 출현 → 도주와 처치 전리품
  GAME.killAll(); GAME.sim(0.2);
  GAME.spawnGoblin();
  const gob = GAME.foes().filter(f => f.k === 'goblin').length;
  ok('goblin.spawn', gob === 1, { goblin: gob });
  const woodBefore = st().wood;
  GAME.killAll(); GAME.sim(0.2);
  ok('goblin.loot', st().wood === woodBefore + 18, { wood: st().wood - woodBefore });

  // 12) 4웨이브 토스트/전선
  GAME.setRes(100000, 200, 200, 0);
  GAME.setWave(3);
  GAME.wave();
  GAME.sim(1.4);
  const toastTxt = [...document.querySelectorAll('#toastWrap .toast')].map(e => e.textContent).join(' | ');
  ok('wave4.toast4fronts', /북문/.test(toastTxt) || /4방위/.test(toastTxt), { toast: toastTxt });
  const lanesNow = [...new Set(GAME.foes().map(f => f.lane))];
  ok('wave4.lanes', lanesNow.length >= 2, { lanes: lanesNow });

  // 13) 성능/안정
  GAME.killAll(); GAME.sim(5);
  ok('runtime.drawCalls', GAME.combat().drawCalls > 0 && GAME.combat().drawCalls < 400, { calls: GAME.combat().drawCalls });
  return R;
}
"""


def main():
    with sync_playwright() as p:
        browser = p.chromium.launch(args=["--use-gl=swiftshader", "--enable-unsafe-swiftshader",
                                          "--disable-dev-shm-usage"])
        page = browser.new_page(viewport={"width": 390, "height": 844}, device_scale_factor=1,
                                is_mobile=True, has_touch=True)
        errors = []
        page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
        page.on("pageerror", lambda e: errors.append(str(e)))
        page.goto(URL, wait_until="load", timeout=90000)
        page.wait_for_function("() => window.GAME && window.GAME.state().started", timeout=60000)
        page.wait_for_timeout(800)
        results = page.evaluate(JS)
        browser.close()

    fails = [r for r in results if not r["pass"]]
    for r in results:
        print(("PASS " if r["pass"] else "FAIL ") + r["name"] + "  " + json.dumps(r["detail"], ensure_ascii=False))
    if errors:
        print("console errors:", errors[:5])
    print(f"\n{len(results) - len(fails)}/{len(results)} passed")
    return 0 if not fails and not errors else 1


if __name__ == "__main__":
    sys.exit(main())
