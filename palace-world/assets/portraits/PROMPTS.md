# V12 초상화 프롬프트 · 재생성 기록

확정 시안(`downloads/palace-v12-hero-portrait-concept.png`)과 같은 화풍으로 만든 13장.
`images` CLI 로 생성 → `make_portraits.py` 로 512×512 WebP(품질 82) 변환.

## 공통 스타일 문장 (모든 컷에 붙임)

```
Hyperrealistic cinematic 3D render, museum-quality figurine realism: waist-up half-body figure,
no pedestal, no base. Background: dark Korean royal palace courtyard at night, warm torch fire glow
and drifting embers, deep blue-black shadows, cinematic rim lighting, physically based materials with
metallic and leather micro-detail, shallow depth of field, strong vignette, vertical portrait,
no text, no letters, no border, no watermark.
```

## 위인 8인

| 파일 | 인물 | 장면 |
|---|---|---|
| `hero-yisunsin.webp` | 이순신 | **확정 시안 원본 크롭** (생성하지 않음) |
| `hero-sejong.webp` | 세종대왕 | grey beard, black ikseongwan winged crown with gold trim, crimson dragon-embroidered royal robe, holding an open book |
| `hero-eulji.webp` | 을지문덕 | dark iron lamellar armor with teal-blue silk accents, long white beard, long spear, river mist |
| `hero-gangamchan.webp` | 강감찬 | purple-black lamellar armor with brass thunder medallions, command sword, storm-lit face |
| `hero-kimyusin.webp` | 김유신 | silver-white scale armor, blue silk sash, gold ornaments, white feather plume, straight sword |
| `hero-heojun.webp` | 허준 | dark green durumagi, black gat hat, wooden medicine chest, dried herbs |
| `hero-gyebaek.webp` | 계백 | black and crimson lamellar armor, blood-red sash, heavy battle axe |
| `hero-shinlip.webp` | 신립 | brown leather and iron armor, round helmet with red tassel, horn bow |

## 5직업

| 파일 | 직업 | 장면 |
|---|---|---|
| `job-warrior.webp` | 무사 | crimson-studded lamellar armor, fur-trimmed helmet with red plume, wide single-edged sword |
| `job-archer.webp` | 신궁 | dark green leather armor, quiver, horn bow drawn, black hair tied back |
| `job-mage.webp` | 도사 | layered indigo robes, white paper talismans, feathered fan, blue spirit fire, wide hat |
| `job-assassin.webp` | 암살자 | black layered cloth wraps, half-face mask, twin curved daggers, magenta edge light |
| `job-lancer.webp` | 창기병 | dark blue iron scales with gold trim, plumed helmet, long leaf-bladed spear |

## 전장 배너

`assets/banners/battle-bg.jpg` — `downloads/palace-v12-battle-concept.png` 를 1200×800 JPEG(q80)로 최적화.
