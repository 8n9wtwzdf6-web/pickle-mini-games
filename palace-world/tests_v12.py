#!/usr/bin/env python3
"""궁궐 디펜스 V12 — 리얼 PBR 그래픽 전환 검증 (사파리 웹)

  1) 실사 초상화: 위인 8인 + 5직업 WebP 13장이 모두 실제로 디코드된다 (broken image 0)
  2) 연결: 도감 카드 · 덱 슬롯 · 소환 컷신 · 직업 선택 · 로비 키아트/히어로 스트립
  3) PBR 씬: 환경맵(IBL) · 횃불 8개 · 황혼 프리셋 값(태양·헤미·안개·노출)
  4) HUD: 네이비·골드 다크 글래스 (원형 미니맵 · 골드 링 스킬 버튼 · HP/MP 트랙)
  5) GLB 훅: http 로 서빙했을 때 assets/models/manifest.json + GLTFLoader 동작
  6) 404·broken image 0 · 콘솔 오류 0 · EN 모드 한글 0

사용: python3 tests_v12.py [--glb]   (--glb 는 로컬 http 서버를 띄워 GLB 로더까지 확인)
종료 코드 0 = 전부 통과.
"""
import os
import sys
import time
import threading
import functools
import http.server
import socketserver

_T0 = time.time()


def mark(msg):
    print("  [%.1fs] %s" % (time.time() - _T0, msg), flush=True)


from playwright.sync_api import sync_playwright

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
BASE = "file://" + os.path.join(HERE, "index.html")

PORTS = [
    "hero-yisunsin", "hero-sejong", "hero-eulji", "hero-gangamchan",
    "hero-kimyusin", "hero-heojun", "hero-gyebaek", "hero-shinlip",
]

ART_CHECK_JS = r"""
(ports) => {
  const out = { missing: [], loaded: [], broken: [] };
  return new Promise((resolve) => {
    let left = ports.length;
    ports.forEach((name) => {
      const im = new Image();
      im.onload = () => {
        if (im.naturalWidth > 0) out.loaded.push([name, im.naturalWidth]);
        else out.broken.push(name);
        if (--left === 0) resolve(out);
      };
      im.onerror = () => { out.missing.push(name); if (--left === 0) resolve(out); };
      im.src = 'assets/portraits/' + name + '.webp';
    });
  });
}
"""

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
    if (v && /[\uAC00-\uD7A3]/.test(v)) bad.push(v.trim().slice(0, 60));
  }
  return [...new Set(bad)];
}
"""


def bg_of(page, sel):
    return page.evaluate("""(s) => {
      const el = document.querySelector(s);
      if (!el) return null;
      return getComputedStyle(el).backgroundImage;
    }""", sel)


def run(lang, viewport, mobile, base=None):
    rows = []

    def ok(name, passed, detail=""):
        rows.append((name, bool(passed), detail))

    with sync_playwright() as p:
        browser = p.chromium.launch(args=["--use-gl=swiftshader", "--enable-unsafe-swiftshader",
                                          "--disable-dev-shm-usage"])
        ctx = browser.new_context(viewport=viewport, device_scale_factor=2, is_mobile=mobile, has_touch=mobile)
        page = ctx.new_page()
        errors, failed = [], []
        page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
        page.on("pageerror", lambda e: errors.append(str(e)))
        page.on("requestfailed", lambda r: failed.append(r.url.split("/")[-1]))
        page.on("response", lambda r: failed.append("%d %s" % (r.status, r.url.split("/")[-1])) if r.status >= 400 else None)

        url = (base or BASE) + "?skip=1&lang=" + lang
        page.goto(url, wait_until="load", timeout=90000)
        page.wait_for_function("() => window.GAME && window.GAME.state().started", timeout=60000)
        page.wait_for_timeout(900)
        tag = lang + "." + str(viewport["width"])

        # ---------------------------------------------------------- 1) 초상화 자산
        art = page.evaluate(ART_CHECK_JS, PORTS + ["job-warrior", "job-archer", "job-mage",
                                                   "job-assassin", "job-lancer"])
        ok(tag + ".portraits13", len(art["loaded"]) == 13 and not art["missing"] and not art["broken"],
           "loaded=%d missing=%s" % (len(art["loaded"]), art["missing"][:3]))
        ok(tag + ".portraitRes", all(w >= 512 for _, w in art["loaded"]), str(art["loaded"][:2]))

        # 전장 배너
        banner = page.evaluate("""() => new Promise((res) => {
          const im = new Image();
          im.onload = () => res({ ok: im.naturalWidth > 0, w: im.naturalWidth, h: im.naturalHeight });
          im.onerror = () => res({ ok: false });
          im.src = 'assets/banners/battle-bg.jpg';
        })""")
        ok(tag + ".battleBanner", banner.get("ok") and banner.get("w", 0) >= 1000, str(banner))

        # 로비 키아트 + 히어로 스트립
        ok(tag + ".introKeyArt", "battle-bg.jpg" in (bg_of(page, "#introKeyArt") or ""), "")
        strip = page.evaluate("() => document.querySelectorAll('#introHeroes i').length")
        ok(tag + ".introHeroStrip", strip == 8, str(strip))

        # ---------------------------------------------------------- 2) UI 연결
        page.evaluate("""() => {
          GAME.close();
          ['h_yisunsin','h_sejong','h_eulji','h_gangamchan','h_kimyusin','h_heojun','h_gyebaek','h_shinlip']
            .forEach(function (id) { GAME.heroGive(id); });
          GAME.equip('h_yisunsin'); GAME.equip('h_sejong');
          GAME.equip('h_kimyusin'); GAME.equip('h_gyebaek');
          GAME.openShop('deck');
        }""")
        page.wait_for_timeout(700)
        deck = page.evaluate("""() => {
          const slots = [...document.querySelectorAll('#modal .deckRow .slot.art')];
          return { art: slots.length,
                   bg: slots.map(s => (s.style.getPropertyValue('--art') || '')).slice(0, 4),
                   cards: document.querySelectorAll('#modal .card .ico.art').length };
        }""")
        ok(tag + ".deckPortraits", deck["art"] == 4 and all("portraits/" in b for b in deck["bg"]), str(deck["bg"][:2]))
        ok(tag + ".codexPortraits", deck["cards"] >= 4, str(deck["cards"]))

        page.evaluate("() => { GAME.close(); GAME.openShop('jobs'); }")
        page.wait_for_timeout(500)
        jobs = page.evaluate("""() => {
          const cards = [...document.querySelectorAll('#modal .v10card.jobart')];
          return { n: cards.length, arts: cards.map(c => c.querySelectorAll('.v10jobArt').length),
                   url: cards.length ? getComputedStyle(cards[0]).getPropertyValue('--art') : '' };
        }""")
        ok(tag + ".jobPortraits", jobs["n"] == 5 and all(a == 1 for a in jobs["arts"]) and "portraits/" in jobs["url"],
           "n=%s arts=%s url=%s" % (jobs["n"], jobs["arts"], jobs["url"][:46]))

        # 컷신
        page.evaluate("() => { GAME.close(); GAME.showCut('h_yisunsin'); }")
        page.wait_for_timeout(600)
        cut = page.evaluate("""() => {
          const art = document.getElementById('cutArt');
          const sil = document.getElementById('cutIcon');
          return { bg: getComputedStyle(art).backgroundImage, off: art.classList.contains('off'),
                   hidden: getComputedStyle(sil).display, name: document.getElementById('cutName').textContent };
        }""")
        ok(tag + ".cutscenePortrait", "portraits/hero-yisunsin.webp" in cut["bg"] and not cut["off"]
           and cut["hidden"] == "none", cut["bg"][:70])
        ok(tag + ".cutsceneName", cut["name"] == ("Admiral Yi Sun-sin" if lang == "en" else "이순신"), cut["name"])
        page.evaluate("() => { const c = document.getElementById('cutscene'); c.className = 'off'; c.style.display = 'none'; }")

        # ---------------------------------------------------------- 3) PBR 씬
        env = page.evaluate("() => GAME.env()")
        light = page.evaluate("() => GAME.lightInfo()")
        ok(tag + ".pbrEnv", env.get("pbr") is True, str(env))
        ok(tag + ".pbrTorches", env.get("torches") == 8, str(env.get("torches")))
        ok(tag + ".duskPreset", light.get("name") == "golden" and light.get("sunI", 0) >= 2.0
           and light.get("hemiI", 0) >= 0.8 and light.get("fogD", 0) >= 0.2, str(light))
        ok(tag + ".torchLight", light.get("torch0", 0) > 30, str(light.get("torch0")))
        ok(tag + ".goldPbr", page.evaluate("() => GAME.env().pbr && true"), "")

        # ---------------------------------------------------------- 4) HUD 재질
        hud = page.evaluate("""() => {
          const cs = (s) => { const e = document.querySelector(s); return e ? getComputedStyle(e) : null; };
          const track = cs('#bottomCenter .bcTrack'), rbtn = cs('#bottomRight .rbtn.hero'),
                map = cs('#mapWrap'), joy = cs('#joy');
          return {
            track: track && { border: track.borderTopColor, h: track.height, bg: track.backgroundImage.slice(0, 40) },
            rbtn: rbtn && { border: rbtn.borderTopColor, bg: rbtn.backgroundImage.slice(0, 40) },
            map: map && { radius: map.borderTopLeftRadius, overflow: map.overflow },
            joy: joy && { bg: joy.backgroundImage.slice(0, 30) }
          };
        }""")
        ok(tag + ".hudHpTrack", hud["track"] and "gradient" in (hud["track"]["bg"] or "")
           and "rgba(216, 177, 104" in (hud["track"]["border"] or ""), str(hud["track"]))
        ok(tag + ".hudGoldRing", hud["rbtn"] and "gradient" in (hud["rbtn"]["bg"] or "")
           and ("216, 177" in (hud["rbtn"]["border"] or "") or "255, 226" in (hud["rbtn"]["border"] or "")),
           str(hud["rbtn"]))
        ok(tag + ".hudRoundMap", hud["map"] and hud["map"]["radius"].startswith("50%"), str(hud["map"]))
        ok(tag + ".hudJoyGlass", hud["joy"] and "gradient" in (hud["joy"]["bg"] or ""), str(hud["joy"]))

        # ---------------------------------------------------------- 5) GLB 훅 (http 일 때만)
        if base and base.startswith("http"):
            glb = page.evaluate("""() => GAME.loadGLB('/roblox-palace-defense/art/gate-roof/Palace-Gate-Roof-Opt.glb')
                .then(r => r).catch(e => ({ ok: false, err: String(e && e.message || e).slice(0, 120) }))""")
            ok(tag + ".glbHook", glb.get("ok") and glb.get("meshes", 0) > 0, str(glb)[:120])
            models = page.evaluate("() => GAME.models()")
            ok(tag + ".glbCache", isinstance(models, list) and len(models) >= 1, str(models)[:80])

        # ---------------------------------------------------------- 6) 상태
        if lang == "en":
            bad = page.evaluate(HANGUL_JS)
            ok(tag + ".noHangul", len(bad) == 0, " | ".join(bad[:4]))
        ok(tag + ".no404", not [f for f in failed if f], " | ".join(failed[:4]))
        ok(tag + ".noConsoleErrors", not errors, " | ".join(errors[:3]))

        browser.close()
    return rows


def serve(root, port):
    handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=root)
    httpd = socketserver.TCPServer(("127.0.0.1", port), handler)
    httpd.allow_reuse_address = True
    t = threading.Thread(target=httpd.serve_forever, daemon=True)
    t.start()
    return httpd


def main():
    want_glb = "--glb" in sys.argv
    rows = []
    base = None
    if want_glb:
        port = 8731
        httpd = serve(REPO, port)
        base = "http://127.0.0.1:%d/palace-world/index.html" % port
        mark("http server on %s" % base)

    rows += run("ko", {"width": 390, "height": 844}, True, base=base)
    rows += run("en", {"width": 1280, "height": 800}, False, base=base)

    bad = [r for r in rows if not r[1]]
    for name, passed, detail in rows:
        print(("PASS " if passed else "FAIL ") + name + ("  " + str(detail) if detail else ""))
    print("\n%d/%d passed" % (len(rows) - len(bad), len(rows)))
    if bad:
        for r in bad:
            print("  FAILED:", r[0], r[2])
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
