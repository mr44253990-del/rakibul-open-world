# REMAINING — v11 (honest list, 2026-11-28)

## What the GTA 6-standard report asked for that Godot 4.3 cannot do

- **Unreal Engine 5 (Nanite / Lumen), Quixel Megascans, SpeedTree,
  MetaHuman, ray-traced reflections/shadows** — the report's recommended
  stack is a different engine. The game stays on Godot 4.3 (GL
  Compatibility renderer, required for broad Android support). Godot
  equivalents were used instead: PBR textures (Poly Haven), procedural
  sky/cloud shaders, SDFGI-substitute ambient lift, glow/bloom, fog.
- **SDFGI / VoxelGI / SSAO / SSIL / SSR / volumetric fog** — none of these
  exist in Godot 4.3's GL Compatibility renderer (SDFGI/VoxelGI/SSAO only
  in Forward+, VoxelGI/SSAO in Mobile). v11 uses fake GI (sky ambient +
  glow + height fog) and `shadow_blur` soft shadows. Real GI/AO would
  need a switch to the Forward+ renderer, which is heavy on low-end
  Android phones.
- **Photorealism / AAA look** — not achieved in one session. Grass is
  still low-poly flat quads (card-like within ~1 m); trees are low-poly
  Kenney/Poly Pizza models; buildings are simple GLB boxes with palette
  textures; water reflection is fresnel sky-tint + sun glint (fake —
  no planar reflection); clouds are a procedural FBM dome (not true
  volumetric clouds); birds/butterflies are silhouettes.
- **Ray-traced wet-road reflections** — wet roads are roughness + albedo
  darkening + puddle decals (fake reflection). No planar reflection.

## Asset gaps

- **Sketchfab: 0 models** — public search works (HTTP 200) but download
  is HTTP 401 without an OAuth token. The best CC-BY low-poly candidates
  (with uids) are listed in ASSETS-V11.md §1 — with a token they can be
  downloaded directly. Same for a real plane GLB (Poly Pizza key not
  stored → 401); both v10 planes stay procedural.
- **Poly Haven textures: 0 new** — API returned HTTP 522 twice (Cloudflare
  origin timeout). No new snow texture; snow is shader colour only.
- **Quaternius packs** — site has 84 CC0 packs but downloads go through
  Google Drive / itch modals; no direct zip link, needs a browser task.
- **Mango/coconut trees** — not in the Kenney kits; covered by existing
  Poly Pizza v7/v8 models.
- **Bus wheels stay static** — `Bus.glb` is a single mesh with no wheel
  nodes, so its wheels cannot spin (validator exempts the bus).
- **RoadSystem's own materials** (zebra crossings, signs, parking) do not
  get wet — they are created per-call in `road_system.gd` and stored
  nowhere; wetting them needs a material registry in RoadSystem.
- **Orchard not densified** — `apple_orchard.gd` was outside the v11
  gameplay stream's file list; only the jungle was densified.

## Visual issues seen in the v11 tour screenshots (2nd run, 12/12, 960x540)

- **Rainbow verified visible** (v11_3, 17:00, sunset sky, city + palm).
  But two tour-driven artefacts were found and fixed in code: (a) the
  rainbow's 30 s hold outlasts the tour's 3 s steps, so it leaked into
  v11_9/v11_11 — `RainbowV11.hide_now()` added and called at tour step
  4 (in real gameplay it always faded on its own after 30 s); (b) the
  **18:00 sunset grade was missing**: at 18:03 the sun is just below
  the horizon and `warm_factor()` returned 0.0, snapping the sky back
  to noon blue — fixed with a civil-twilight fade (warm until the sun
  is ~8.6° below the horizon), plus self-test checks
  (`warm_factor(18.1) > 0.5`, `warm_factor(5.9) > 0.5`). Tour re-run
  after the fix to verify the sunset farm shot.
- **River (v11_2, 2nd run):** fresnel cap 0.85 → 0.65 helped — the
  left half now reads blue instead of white — but a visible seam
  remains mid-river where two water segments meet (right half still
  bright with sun glint). Segment joins need matched flow/foam phase.
- **Beach (v11_5, 2nd run):** sea STILL reads as a flat white/pale
  band at 10:00 — the fresnel cap did not fix it at this grazing
  angle, and the sand wedge dominates the frame. The sea shader needs
  a stronger deep-colour floor at grazing angles (future work).
- **Snow peak (v11_1, 2nd run):** fixed — snowy summits now fill the
  frame with a snowfield foreground. A dark bar (mountain road) still
  crosses the frame horizontally.
- **Night sky (v11_8, 2nd run):** fixed — pitch 15° shows stars, road
  with yellow lines, buildings and a car with headlights. The
  "Traffic jam!" toast overlaps the skyline and PUNCH overlaps the
  SPEED 50 sign from this angle (HUD over 3D, cluttered but not a bug).
- **Sunset farm (v11_9, 2nd run):** fixed — 18:03 now shows a real
  orange/purple sunset sky with warm light (twilight fix verified);
  no rainbow leak in v11_9/v11_11 (hide_now works).
- **City road (v11_4):** PBR asphalt + markings + sidewalk + Kenney
  buildings read well; distant buildings are still flat grey boxes.
  The PUNCH button overlaps the SPEED 50 sign from this angle (HUD
  over 3D sign, not a bug, but cluttered).
- **Runways (v11_6/v11_7):** read dark blue-grey, more like roads
  than runways; "Island Airport (E)" prompt works. Jungle (v11_0),
  park grass (v11_10) and village (v11_11) read dense and good.
- **Tour is very slow in the VM** (~1 FPS under llvmpipe; the first
  tour10 run timed out at 280 s after 3 shots; the 12-shot re-run took
  ~872 s). Real Android FPS was not measured on a device.

## Performance / build

- **APK keeps growing** (v10: 297/296 MB artifact → v11 pending; local
  v10 copies 284/282 MB). The 65 Kenney models are small (~4.9 MB) but
  the 199 Poly Pizza GLBs + PBR textures dominate. Real size cuts need
  unused-GLB/texture pruning (see v10 priorities).
- **Release keystore is generated fresh every CI run** (not a repo
  secret) — a future update may not install over this build.
- **Pre-existing engine warnings (not v11):** NavigationServer cell
  size/height mismatch (nav mesh 0.5/0.4 vs map 0.25) — NPC navigation
  still works, but the region update errors on every load. ALSA errors
  in headless runs are VM noise.
- **Road graph still has 9 disconnected components** (from v8); the
  city–highway connection is missing.
