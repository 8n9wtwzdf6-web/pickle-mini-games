#!/usr/bin/env python3
"""궁궐 디펜스 V4 — 다국어 · 상점 · 옥패 소환 화면 캡처.

  SHOT_DIR (기본: 워크스페이스 downloads/) 에 PNG 로 저장한다.
    palace-v4-en-mobile-hud.png      영어 HUD (390x844)
    palace-v4-en-mobile-shop.png     영어 상점 탭 (옥패 상품 · 게임패스)
    palace-v4-en-mobile-gacha.png    영어 옥패 소환 탭 (결과 카드)
    palace-v4-en-desktop-gacha.png   영어 데스크톱 (1280x800)
    palace-v4-ko-mobile-gacha.png    한국어 옥패 소환 (비교용)
사용: SHOT_DIR=... python3 shots_v4.py
"""
import os
import sys

from playwright.sync_api import sync_playwright

HERE = os.path.dirname(os.path.abspath(__file__))
BASE = "file://" + os.path.join(HERE, "index.html")
OUT = os.environ.get("SHOT_DIR", os.path.abspath(os.path.join(HERE, "..", "..", "..", "downloads")))


def shot(page, name):
    path = os.path.join(OUT, name)
    page.screenshot(path=path, timeout=120000)
    print("saved", path, os.path.getsize(path))


def open_game(browser, lang, viewport, mobile):
    page = browser.new_page(viewport=viewport, device_scale_factor=2, is_mobile=mobile, has_touch=mobile)
    page.goto(BASE + "?skip=1&lang=" + lang, wait_until="load", timeout=90000)
    page.wait_for_function("() => window.GAME && window.GAME.state().started", timeout=60000)
    page.wait_for_timeout(1500)
    return page


def main():
    os.makedirs(OUT, exist_ok=True)
    with sync_playwright() as p:
        browser = p.chromium.launch(args=["--use-gl=swiftshader", "--enable-unsafe-swiftshader",
                                          "--disable-dev-shm-usage"])
        # 1) 영어 · 모바일 HUD (첫 전투 + 상단 재화 줄에 옥패)
        m = open_game(browser, "en", {"width": 390, "height": 844}, True)
        m.evaluate("() => { GAME.sim(2); GAME.freeCam(); }")
        m.wait_for_timeout(900)
        shot(m, "palace-v4-en-mobile-hud.png")

        # 2) 영어 · 상점 탭
        m.evaluate("() => GAME.openShop('shop')")
        m.wait_for_timeout(700)
        shot(m, "palace-v4-en-mobile-shop.png")

        # 3) 영어 · 옥패 소환 탭 + 5회 결과
        m.evaluate("() => { GAME.setJade(400); GAME.gacha(5); }")
        m.wait_for_timeout(900)
        shot(m, "palace-v4-en-mobile-gacha.png")
        m.close()

        # 4) 영어 · 데스크톱
        d = open_game(browser, "en", {"width": 1280, "height": 800}, False)
        d.evaluate("() => { GAME.setJade(400); GAME.openShop('gacha'); GAME.gacha(5); }")
        d.wait_for_timeout(900)
        shot(d, "palace-v4-en-desktop-gacha.png")
        d.close()

        # 5) 한국어 · 비교용
        k = open_game(browser, "ko", {"width": 390, "height": 844}, True)
        k.evaluate("() => { GAME.setJade(400); GAME.openShop('gacha'); GAME.gacha(5); }")
        k.wait_for_timeout(900)
        shot(k, "palace-v4-ko-mobile-gacha.png")
        k.close()
        browser.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
