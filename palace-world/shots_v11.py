#!/usr/bin/env python3
"""궁궐 디펜스 V11 시안 스크린샷 3장 생성 (사파리 웹 · 모바일 390 기준).

  downloads/palace-v11-dungeons.png    경험치 던전 · 3분 무한 웨이브 · 필드 보스 (+ 진행 중 던전 3D)
  downloads/palace-v11-guild-stall.png 문파 · 문파 PvP/상점 · 개인 상점 노점
  downloads/palace-v11-tier-aura.png   Lv.10 단위 장비 · 1~3차 파랑/빨강/보라 차수 · 3D 잔상/오라

사용: python3 shots_v11.py
"""
import os
import sys

from playwright.sync_api import sync_playwright

HERE = os.path.dirname(os.path.abspath(__file__))
BASE = "file://" + os.path.join(HERE, "index.html")
SHOTS = os.path.abspath(os.path.join(HERE, "..", "..", "..", "downloads"))

PANEL_JS = """
() => {
  try { localStorage.setItem('palace_v10_job_picked', '1'); } catch (e) {}
  GAME.setMode('battle'); GAME.close(); GAME.killAll(); GAME.light('night');
  GAME.v10.setGold(99999999); GAME.setJade(99999);
  GAME.v10.job('warrior'); GAME.v10.setZone('z5'); GAME.v10.addXp(1200000);
  document.getElementById('guide').classList.add('off');
}
"""


def page_of(browser, h):
    ctx = browser.new_context(viewport={"width": 390, "height": h}, device_scale_factor=1,
                              is_mobile=True, has_touch=True)
    pg = ctx.new_page()
    pg.goto(BASE + "?skip=1&lang=ko", wait_until="load", timeout=90000)
    pg.wait_for_function("() => window.GAME && window.GAME.state().started", timeout=60000)
    pg.wait_for_timeout(800)
    return ctx, pg


def panels(browser):
    ctx, pg = page_of(browser, 1240)
    ev = pg.evaluate
    ev(PANEL_JS)
    ev("""() => {
      GAME.v11.grant('t90_weapon', 2); GAME.v11.grant('t100_armor', 1); GAME.v11.grant('t100_accessory', 1);
      GAME.v11.guildCreate('천하제일'); GAME.v11.gcontrib(200000); GAME.v11.gcontrib(200000);
      GAME.v11.gbuy('g_ruby4');
      GAME.v10.gemGive('ruby', 3, 2); GAME.v10.gemGive('emerald', 2, 2);
      GAME.v11.stallList('gem', 'ruby:3', 9000);
      GAME.v11.grant('t80_accessory', 1); GAME.v11.stallList('gear', 't80_accessory', 26000);
      GAME.v11.grant('t70_armor', 1); GAME.v11.stallList('gear', 't70_armor', 21000);
      GAME.v11.stallServe(true);
      GAME.v10.gemGive('sapphire', 4, 2); GAME.v10.gemGive('diamond', 3, 1);
      GAME.v11.stallList('gem', 'sapphire:4', 26000);
      GAME.v11.stallList('gem', 'diamond:3', 24000);
    }""")
    # 차수: t90_weapon 3차, t100_armor 2차, t100_accessory 1차
    ev("""() => {
      const up = (id, n) => { GAME.gearEquip(id); for (let i = 0; i < 500; i++) { if (GAME.v10.stars(id) >= 40) break; GAME.v10.enhance(id); }
        for (let k = 0; k < n; k++) GAME.v11.chasuUp(id); };
      up('t90_weapon', 3); up('t100_armor', 2); up('t100_accessory', 1);
      GAME.gearEquip('t90_weapon'); GAME.bannerClear();
    }""")
    pg.wait_for_timeout(600)
    for tab, name in [("dungeon", "_p_dungeon.png"), ("guild", "_p_guild.png"), ("stall", "_p_stall.png"),
                      ("tier", "_p_tier.png"), ("chasu", "_p_chasu.png")]:
        ev("(t) => GAME.v11.panel(t)", tab)
        pg.wait_for_timeout(500)
        pg.screenshot(path=os.path.join(SHOTS, name))
    ctx.close()


def scene_dungeon(browser):
    """진행 중인 경험치 던전 — 남은 시간·처치 수가 던전 패널에 그대로 보인다."""
    ctx, pg = page_of(browser, 1240)
    ev = pg.evaluate
    ev(PANEL_JS)
    ev("""() => { GAME.killAll(); GAME.sim(0.3); GAME.moveTo(0, 600); GAME.bannerClear();
      GAME.v11.enter('exp'); GAME.close(); }""")
    pg.wait_for_timeout(700)
    ev("() => { GAME.killAll(); GAME.sim(0.35); GAME.v11.panel('dungeon'); }")
    pg.wait_for_timeout(500)
    pg.screenshot(path=os.path.join(SHOTS, "_p_dungeonlive.png"))
    ctx.close()


def scene_aura(browser):
    ctx, pg = page_of(browser, 1240)
    ev = pg.evaluate
    ev(PANEL_JS)
    ev("""() => {
      GAME.moveTo(0, 600);
      GAME.v11.grant('t40_weapon', 1); GAME.gearEquip('t40_weapon');
      for (let i = 0; i < 500; i++) { if (GAME.v10.stars('t40_weapon') >= 40) break; GAME.v10.enhance('t40_weapon'); }
      GAME.v11.chasuUp('t40_weapon'); GAME.v11.chasuUp('t40_weapon'); GAME.v11.chasuUp('t40_weapon');
      GAME.bannerClear();
    }""")
    pg.wait_for_timeout(5500)
    ev("""() => { GAME.bannerClear(); GAME.killAll(); GAME.sim(0.2);
      GAME.v11.dropAt(2.4, 601.6, 'gem'); GAME.v11.dropAt(-2.2, 601.0, 'gear'); }""")
    pg.wait_for_timeout(1600)
    ev("() => { GAME.view(8.6, 3.8, 609.5, 0, 1.5, 600, 54); GAME.sim(0.05); }")
    pg.wait_for_timeout(300)
    ev("() => GAME.v11.slash()")
    pg.wait_for_timeout(90)
    pg.screenshot(path=os.path.join(SHOTS, "_p_aura3d.png"))
    ctx.close()


def stitch():
    from PIL import Image
    groups = [
        (["_p_dungeon.png", "_p_dungeonlive.png"], "palace-v11-dungeons.png"),
        (["_p_guild.png", "_p_stall.png"], "palace-v11-guild-stall.png"),
        (["_p_tier.png", "_p_chasu.png", "_p_aura3d.png"], "palace-v11-tier-aura.png"),
    ]
    for files, out in groups:
        imgs = [Image.open(os.path.join(SHOTS, f)) for f in files]
        h = max(i.height for i in imgs)
        w = sum(i.width for i in imgs) + 12 * (len(imgs) - 1)
        canvas = Image.new("RGB", (w, h), (8, 10, 18))
        x = 0
        for im in imgs:
            canvas.paste(im, (x, 0))
            x += im.width + 12
        canvas.save(os.path.join(SHOTS, out), quality=93)
        print("wrote", out, canvas.size)
    for f in ["_p_dungeon.png", "_p_guild.png", "_p_stall.png", "_p_tier.png", "_p_chasu.png",
              "_p_dungeonlive.png", "_p_aura3d.png"]:
        p = os.path.join(SHOTS, f)
        if os.path.exists(p):
            os.remove(p)


def main():
    with sync_playwright() as p:
        browser = p.chromium.launch(args=["--use-gl=swiftshader", "--enable-unsafe-swiftshader",
                                          "--disable-dev-shm-usage"])
        panels(browser)
        scene_dungeon(browser)
        scene_aura(browser)
        browser.close()
    stitch()
    return 0


if __name__ == "__main__":
    sys.exit(main())
