---
name: pixelfx
description: >-
  Author, customize, bake, and validate pixel-art VFX sprite sheets for PROJECT
  SCRAP using the bundled local PixelFx engine (`.local/pixelfx`, 244 presets +
  custom JS effect authoring) and `node tools/asset_generators/bake_pixelfx.mjs`.
  Activate whenever adding or updating combat, weapon, boss, hazard, traversal,
  or interaction visual effects.
---

# PixelFx VFX Skill for PROJECT SCRAP (Godot 4.7)

All combat, weapon, boss pattern, terrain device, environmental hazard, and interaction VFX in PROJECT SCRAP MUST use **PixelFx sprite sheets** rather than ad-hoc `draw_rect`/`draw_line`/`draw_arc` placeholder shapes (`AGENTS.md`).

## 1. Local PixelFx Checkout & Tools

The complete PixelFx engine and 244 built-in presets live at `.local/pixelfx` (Node 18+, zero npm install required):
- **Search existing presets**:
  ```sh
  node .local/pixelfx/tools/list.mjs <keywords>
  ```
  Categories in `.local/pixelfx/src/fx/`: `arcane`, `critters`, `explosions`, `fire`, `holy`, `ice`, `impacts`, `lightning`, `melee`, `moves`, `nature`, `pickups`, `projectiles`, `scifi`, `shadow`, `spawn`, `status`, `transitions`, `ui`, `water`, `weather`.
- **Preview & inspect contact sheets**:
  ```sh
  node .local/pixelfx/tools/render.mjs <category>/<name> --opts '{"palette":["#102","#215","#43a","#8cf","#fff"]}'
  ```
  Writes `.local/pixelfx/records/<category>/<name>/contact.png` — inspect `contact.png` visually to verify 1x readability, silhouette punch, and palette contrast.

## 2. Authoring Brand-New Custom PixelFx Effects (`draft -> render -> look -> refine -> check`)

When none of the 244 presets (even with custom `palette`, `seed`, `light`, and `extra` knobs) fits a specific mechanic, author a new effect `.js` file inside `.local/pixelfx/src/fx/<category>/<name>.js`:
1. Read `.local/pixelfx/docs/AUTHORING.md` and 2–3 closest `.local/pixelfx/src/fx/<category>/*.js` files (`Particles`, `Bits` in `src/core/sim.js`, two-buffer `color` + additive `light`, deterministic seeded RNG — NEVER `Math.random`).
2. Scaffold with `node .local/pixelfx/tools/new.mjs <category>/<name>` (use `--loop` for looping hazards/auras).
3. Render `node .local/pixelfx/tools/render.mjs <category>/<name>`, inspect `.local/pixelfx/records/<category>/<name>/contact.png`, refine at least 2–3 passes for punchy easing (`outQuart`/`outExpo`), clear focal core, and clean fade-out.
4. Validate with `node .local/pixelfx/tools/check.mjs <category>/<name>` (catches canvas spills, loop seams, non-empty final frames, unseeded randomness).
5. **Important**: Keep `.local/pixelfx` git `HEAD` at `5294518ce7c72e48b6100a744596e0acf57f2826` (do NOT make git commits inside `.local/pixelfx`; untracked new `.js` files work seamlessly with `loadEffect()` while keeping `rev-parse HEAD` intact!).

## 3. Baking into PROJECT SCRAP (`bake_pixelfx.mjs`)

1. Register new clips in `tools/asset_generators/bake_pixelfx.mjs` under `const effects = { ... }`:
   - **NEVER remove or alter the 9 core clips**: `pulse_flash`, `cannon_flash`, `slash`, `enemy_slash`, `impact`, `blast`, `wreck`, `guard`, `collect`.
   - For each new clip, configure `source`, `palette`, `seed`, `light`, `offset`, `crop: [left, top, right, bottom]` relative to gameplay pivot, `scale`, `life`, `front`, `sourceFrames`, and optional `extra`.
2. Run the baker:
   ```sh
   node tools/asset_generators/bake_pixelfx.mjs
   ```
   This writes:
   - `assets/effects/pixelfx/<name>.png` (RGBA sprite atlas)
   - `.local/pixelfx-preview/<name>.png` (2x contact sheet — inspect these visually!)
   - `assets/effects/pixelfx/sheets.json`
   - `scripts/combat/pixelfx_clips.gd` (`const CLIPS := { ... }`)
3. Run Godot import so `.import` files exist for all new PNG atlases:
   ```sh
   HOME=/tmp/godot_home .local/Godot.app/Contents/MacOS/Godot --headless --path . --editor --import
   ```
4. Ensure `tests/check_art.py` checks `expected.issubset(items)` for the 9 core clips AND validates frame layout, pivot bounds, and exact PNG RGBA dimensions for **every** clip in `sheets.json` (`python3 tests/check_art.py` must print `ART PASS`).
