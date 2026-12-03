import os
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
P = os.path.join(HERE, "assets", "portraits")
B = os.path.join(HERE, "assets", "banners")
os.makedirs(P, exist_ok=True)
os.makedirs(B, exist_ok=True)

PAIRS = [
    ("_raw_sejong.png", "hero-sejong"),
    ("_raw_eulji.png", "hero-eulji"),
    ("_raw_gangamchan.png", "hero-gangamchan"),
    ("_raw_kimyusin.png", "hero-kimyusin"),
    ("_raw_heojun.png", "hero-heojun"),
    ("_raw_gyebaek.png", "hero-gyebaek"),
    ("_raw_shinlip.png", "hero-shinlip"),
    ("_raw_job_warrior.png", "job-warrior"),
    ("_raw_job_archer.png", "job-archer"),
    ("_raw_job_mage.png", "job-mage"),
    ("_raw_job_assassin.png", "job-assassin"),
    ("_raw_job_lancer.png", "job-lancer"),
]

def square(im, top_bias=0.0):
    w, h = im.size
    s = min(w, h)
    x = (w - s) // 2
    y = int((h - s) * top_bias)
    return im.crop((x, y, x + s, y + s))

for src, out in PAIRS:
    im = Image.open(os.path.join(P, src)).convert("RGB")
    im = square(im, 0.0).resize((512, 512), Image.LANCZOS)
    im.save(os.path.join(P, out + ".webp"), "WEBP", quality=82, method=6)
    print(out, os.path.getsize(os.path.join(P, out + ".webp")))

# 이순신 — 확정 시안 원본을 그대로 사용
ref = Image.open("/workspace/downloads/palace-v12-hero-portrait-concept.png").convert("RGB")
ref = square(ref, 0.0).resize((512, 512), Image.LANCZOS)
ref.save(os.path.join(P, "hero-yisunsin.webp"), "WEBP", quality=84, method=6)
print("hero-yisunsin", os.path.getsize(os.path.join(P, "hero-yisunsin.webp")))

# 전장 배너
bg = Image.open("/workspace/downloads/palace-v12-battle-concept.png").convert("RGB")
w, h = bg.size
nw = 1200
bg = bg.resize((nw, int(h * nw / w)), Image.LANCZOS)
bg.save(os.path.join(B, "battle-bg.jpg"), "JPEG", quality=80, progressive=True, optimize=True)
print("battle-bg", bg.size, os.path.getsize(os.path.join(B, "battle-bg.jpg")))
