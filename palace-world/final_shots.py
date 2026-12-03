"""V12 최종 스크린샷 — 전장 + 위인 초상화(도감/컷신). 사용: python3 final_shots.py [base-url]"""
import os, sys, time
from playwright.sync_api import sync_playwright

HERE = os.path.dirname(os.path.abspath(__file__))
BASE = sys.argv[1] if len(sys.argv) > 1 else "file://" + os.path.join(HERE, "index.html")
OUT = "/workspace/downloads"
T0 = time.time()


def log(msg):
    print("  [%.1fs] %s" % (time.time() - T0, msg), flush=True)


with sync_playwright() as p:
    b = p.chromium.launch()
    ctx = b.new_context(viewport={"width": 390, "height": 844}, device_scale_factor=2,
                        is_mobile=True, has_touch=True)
    pg = ctx.new_page()
    pg.goto(BASE + "?skip=1&lang=ko", wait_until="load", timeout=90000)
    pg.wait_for_function("() => window.GAME && window.GAME.state().started", timeout=60000)
    pg.wait_for_timeout(1200)
    log("loaded")

    # ---- 1) 전장: 정문 앞 실전, 황혼 조명
    pg.evaluate("""() => {
      GAME.close(); GAME.killAll();
      document.getElementById('guide').classList.add('off');
      GAME.v10.job('warrior');
      GAME.moveTo(0, 780); GAME.snapLight(); GAME.bannerClear();
    }""")
    log("posed")
    pg.wait_for_timeout(500)
    pg.evaluate("() => { GAME.setWave(9); GAME.wave(); }")
    pg.wait_for_timeout(4200)
    pg.evaluate("() => { GAME.bannerClear(); GAME.snapLight(); }")
    pg.wait_for_timeout(1400)
    pg.screenshot(path=os.path.join(OUT, "palace-v12-live-battle.png"), timeout=60000)
    log("battle shot")

    # ---- 2) 위인 도감(초상화 8인)
    pg.evaluate("""() => {
      GAME.close();
      ['h_yisunsin','h_sejong','h_eulji','h_gangamchan','h_kimyusin','h_heojun','h_gyebaek','h_shinlip']
        .forEach(function (id) { GAME.heroGive(id); });
      GAME.equip('h_yisunsin'); GAME.equip('h_sejong'); GAME.equip('h_kimyusin'); GAME.equip('h_gyebaek');
      GAME.openShop('deck');
    }""")
    pg.wait_for_timeout(900)
    pg.screenshot(path=os.path.join(OUT, "palace-v12-live-heroes.png"), timeout=60000)
    log("heroes shot")

    # ---- 3) 소환 컷신(이순신)
    pg.evaluate("() => { GAME.close(); GAME.showCut('h_yisunsin'); }")
    pg.wait_for_timeout(700)
    pg.screenshot(path=os.path.join(OUT, "palace-v12-live-cutscene.png"), timeout=60000)
    log("cutscene shot")

    # ---- 4) 로비
    pg.evaluate("""() => {
      var c = document.getElementById('cutscene'); c.className = 'off'; c.style.display = 'none';
      var i = document.getElementById('intro'); i.style.display = 'flex'; i.classList.remove('hide');
    }""")
    pg.wait_for_timeout(700)
    pg.screenshot(path=os.path.join(OUT, "palace-v12-live-lobby.png"), timeout=60000)
    log("lobby shot")
    b.close()
print("ok")
