#!/usr/bin/env python3
"""궁궐 디펜스 V3 — 모바일/데스크톱 화면 캡처 (다운로드 폴더에 저장)."""
import os
import sys

from playwright.sync_api import sync_playwright

HERE = os.path.dirname(os.path.abspath(__file__))
URL = "file://" + os.path.join(HERE, "index.html") + "?skip=1&lang=ko"
OUT = os.environ.get("SHOT_DIR", os.path.join(HERE, "shots"))


def shot(page, name):
    path = os.path.join(OUT, name)
    try:
        page.screenshot(path=path, timeout=120000)
        print("saved", path, os.path.getsize(path))
    except Exception as exc:  # noqa: BLE001
        print("FAILED", name, exc)


def main():
    os.makedirs(OUT, exist_ok=True)
    with sync_playwright() as p:
        browser = p.chromium.launch(args=["--use-gl=swiftshader", "--enable-unsafe-swiftshader",
                                          "--disable-dev-shm-usage"])
        # 1) 모바일 — 입장 직후 15초 훅 (배너 + 정문 첫 전투)
        m = browser.new_page(viewport={"width": 390, "height": 844}, device_scale_factor=2,
                             is_mobile=True, has_touch=True)
        m.goto(URL, wait_until="load", timeout=90000)
        m.wait_for_function("() => window.GAME && window.GAME.state().started", timeout=60000)
        m.wait_for_timeout(2200)
        shot(m, "palace-v3-mobile-hook.png")
        # 전투가 이어지는 장면 (게임 시간 9초 진행 + 전투 클로즈업)
        m.evaluate("() => { window.GAME.sim(9); window.GAME.view(0, 7, 520, 0, 2.4, 446, 60); }")
        m.wait_for_timeout(1200)
        shot(m, "palace-v3-mobile-battle.png")
        m.evaluate("() => window.GAME.freeCam()")
        # 승급 배너 (금빛 중앙 배너 + 폭발)
        m.evaluate("() => { GAME.setRes(40000, 200, 200, 9000); GAME.rankUp(); }")
        m.wait_for_timeout(700)
        shot(m, "palace-v3-mobile-rankup.png")
        # 2) 데스크톱 — 4방위 웨이브 + 역병 균열
        d = browser.new_page(viewport={"width": 1440, "height": 900}, device_scale_factor=1)
        d.goto(URL, wait_until="load", timeout=90000)
        d.wait_for_function("() => window.GAME && window.GAME.state().started", timeout=60000)
        d.wait_for_timeout(2400)
        shot(d, "palace-v3-desktop-hook.png")
        d.evaluate("""() => {
          GAME.setRes(99999, 200, 200, 4000);
          GAME.setWave(4); GAME.wave();
          GAME.sim(6);
          GAME.riftAt(5);
          GAME.sim(1.2);
          const byZ = {};
          GAME.foes().forEach(e => { const k = Math.round(e.z / 40) * 40; byZ[k] = (byZ[k] || 0) + 1; });
          let cz = 430, best = 0;
          Object.keys(byZ).forEach(k => { if (byZ[k] > best && +k > 150 && +k < 700) { best = byZ[k]; cz = +k; } });
          GAME.view(70, 105, cz + 160, 0, 0, cz - 10, 55);
        }""")
        d.wait_for_timeout(1200)
        shot(d, "palace-v3-desktop-wave5.png")
        browser.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
