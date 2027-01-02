# STAR ALTAR · 별빛 제단 — concept lab (overnight 2027-01-03)

> 1-button RNG relic collector for Roblox. **Branch:** `concept-lab/overnight-20270103` only.
> EVO (`evo-development`, `main`, `evo/solaris/`) is untouched — this folder is an isolated experiment.

- Playable web vertical slice (iPhone-size, WebGL 3D altar): `downloads/overnight-mvp-playable.html`
- Market research + 5-concept shortlist + decision: `downloads/overnight-roblox-report-20270103.md`
- Design & balance: [`DESIGN.md`](./DESIGN.md)

## What is in this folder

| Path | Role | Runs in |
|---|---|---|
| `src/RelicData.luau` | 31 relics × 9 tiers, weights (Σ = 1,000,000), dust / craft values, fx tables, hex→rgb | Lune ✓, Roblox ✓ |
| `src/Rng.luau` | Mulberry32 PRNG, luck/tide weighting, weighted pick, **transparent odds table** (sums to 1), tide cycle (168 s / 140 s / ×1.5) | Lune ✓, Roblox ✓ |
| `src/Economy.luau` | 6 upgrades (cost curves), star fusion (3 dups → ★, max ★5), idle yield (8 h cap), craft costs, text formatters | Lune ✓, Roblox ✓ |
| `src/ShopCatalog.luau` | 5 game passes, 4 developer products, 3 planned items + **2026-05-26 Paid Random Items policy classification**, `passEffects`, `policyChecklist`, `validate` | Lune ✓, Roblox ✓ |
| `src/Progress.luau` | Authoritative player state: roll / rollMany / craft / buyUpgrade / equip / setPass / applyProduct / collectIdle / odds / summary, sanitising load, JSON-safe `toTable`/`fromTable` | Lune ✓, Roblox ✓ |
| `src/AuraSpec.luau` | Relic fx → renderer-agnostic aura spec (layers, emitters, light) + `buildPartList()` for Roblox part instancing | Lune ✓, Roblox ✓ |
| `src/AltarLayout.luau` | Procedural altar geometry (114 parts: island, 3 steps, 14-post balustrade with teal glass, pedestal/bowl, 6 lanterns, gate arch, backdrop islands) | Lune ✓, Roblox ✓ |
| `roblox/AltarServer.luau` | Roblox glue: RemoteEvents, DataStore profiles, MarketplaceService receipts/passes, **PolicyService gating** for probability-adjustment items | Studio only (parse-checked) |
| `roblox/AltarClient.luau` | Roblox glue: builds altar + aura from the specs, ScreenGui (각성/×10/확률 공개), Heartbeat aura animation | Studio only (parse-checked) |
| `tests/*.luau` | Lune 0.11.2 verification suite (7 files) | Lune ✓ |

## Run the verification suite

```bash
cd concept-lab
LUNE=/path/to/lune        # Lune 0.11.2
for f in tests/test_*.luau; do "$LUNE" run "$f" || exit 1; done
# parity test reads the web slice (optional arg overrides the default path):
"$LUNE" run tests/test_scripts_compile.luau ../../../downloads/overnight-mvp-playable.html
```

`tests/run_all.sh` does exactly this and prints the PASS/FAIL totals.

## What is verified — and what is NOT

**Verified (this run, Lune 0.11.2):**
- All 7 pure modules + 2 Roblox glue scripts + 7 test files compile (`@lune/luau`).
- Odds table sums to 1 (floating error < 1e-9) at base and boosted (luck 4.25 × tide 1.5 = 6.375).
- 40,000 seeded base draws approximate the published tier table; luck 5.0 more than doubles the rare+ share.
- Roll / duplicate / star / auto-sell / craft / upgrade / equip / pass / product / idle / cooldown / persistence (JSON round-trip) flow.
- Shop policy invariants: no Robux item grants a random relic; probability-adjustment items flagged for odds disclosure + PolicyService gate.
- Altar geometry bounds (radius 3.45, 114 parts, 6 lanterns on the rear arc, 7 lights) and aura spec for all 31 relics.
- Web slice parity: every relic id and every balance/pricing constant matches this Luau data.

**NOT verified (must be done in Roblox Studio on the Windows laptop):**
- `roblox/AltarServer.luau` and `roblox/AltarClient.luau` have **never executed** in Studio; they are parse-checked glue only.
- Studio F5 rendering, Part/SpecialMesh Torus look, `ParticleEmitter`, DataStore quota behaviour, real `PolicyService` responses, Marketplace product/pass ids, and iPhone Roblox-app performance.

## Studio port checklist (when the concept is green-lit)

1. `git pull` → `git checkout concept-lab/overnight-20270103` on the laptop.
2. In Studio: create a Folder `ConceptLab` under `ReplicatedStorage`, and one ModuleScript per file in `src/` (names exactly `RelicData`, `Rng`, `Economy`, `ShopCatalog`, `Progress`, `AuraSpec`, `AltarLayout`).
3. Put `roblox/AltarServer.luau` into `ServerScriptService`, `roblox/AltarClient.luau` into `StarterPlayer.StarterPlayerScripts`.
4. Create game passes and developer products in the Creator Dashboard, fill `robloxPassId` / `robloxProductId` in `ShopCatalog.luau` (fields are optional today).
5. In Studio: **F5** → check altar framing at 9:16 → publish privately → test in the iPhone Roblox app.
6. Only then consider EVO-style asset upgrades (PNG aura textures, sounds, thumbnail) — the geometry/lighting first.
