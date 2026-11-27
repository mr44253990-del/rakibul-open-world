# REMAINING-V8 — honest limits after the v8 overnight mission (2026-11-27)

Merged into main: Stream A (controls), B (world), C (roads/AI), D (graphics/perf).
Self-test: **290 PASS, 0 FAIL** (`-- --selftest`, headless). Import: 0 errors.
Tour: `-- --tour7` on the merged build, 12 steps, exit 0; shots copied to `screenshots/v8_final_0..11.png`.
Total v8 screenshots: 30 (`v8_controls_*` 5, `v8_world_*` 5, `v8_traffic_*` 4, `v8_graphics_*` 4, `v8_final_*` 12).

## Fixed in v8 (verified)
- Landscape: `project.godot` orientation 1 (Portrait) → 0 (Landscape).
- Split touch: left-half joystick / right-half camera drag, multitouch, buttons don't rotate camera.
- Car interior: dashboard + instrument cluster + steering wheel (spins) + seats + driver figure,
  3 camera modes via CAM (first-person interior / third-person / high-angle).
- Car AI steering sign bug (Stream C root cause): `car.gd` AI branch `rotate_y(-steer)` turned every
  left turn the long way round; fixed to `+steer_angle` (AI branch only; player branch unchanged).
- AI spawn off-road: AICar3 (540,540) was 10 m off the road, police cars (380,230) 20 m off — both
  moved onto roads; self-test off-road checks now pass at stage 0.
- Road graph: 512 nodes / 1036 edges / 30 intersections / 9 components; traffic lane-following,
  signal stops, reroute, parking; NPC sidewalk routes; wildlife herds + LOD.
- World: +51 Poly Pizza models (19 categories, 31.8 MB), orchard 192 fruit trees, 360 clusters,
  23 buildings; road violations 0, sink violations 0.
- Graphics: 18-field presets LOW/MEDIUM/HIGH/ULTRA actually applied (MSAA, shadows, grass density,
  view distance, streaming radius); streaming hysteresis + AI sleep; animation jump/fall/land split,
  punch lock, death/get-up; rain fade, lightning, golden hour.

## Still not done / known issues
- **Mango tree: 0 models** — Poly Pizza has no dedicated mango-tree model (only mango fruit).
- **Road graph has 9 disconnected components** — city grid does not connect to highway/mela network;
  cross-island routes return empty (needs a new road segment in TerrainMath, not done).
- **Beach palm trunk strongly curved/leaning** in v8_final_5 — a coconut palm model leans far over the
  water; placement/rotation of that model needs review.
- **Minimap markers still cluster** (v6/v7 issue, unchanged); Weather text can duplicate in normal
  play (v6 issue, unchanged); waterfall not in frame in tour shot; little sand visible on beach shot.
- **Interior is low-poly code-built** (dashboard is a big dark slab, no windshield frame); seated
  driver is a mannequin, not the real player rig.
- **Real Android FPS not measured** — VM tour runs at ~1 FPS under llvmpipe software rendering;
  30/45/60 FPS targets are untested on a real device.
- **Headless log noise**: ~2000 "Parameter m is null" lines (v6 dummy-renderer noise, pre-existing);
  v7 multimesh `use_colors` warnings (900x, pre-existing).
- **NPC shop visits implemented but not observed live end-to-end** (needs minutes of game time);
  wildlife flee home-blend is overridden each frame by Wildlife._process (not Stream C's file).
- **Release keystore is generated fresh each CI run** (not a repo secret) — future updates may not
  install over this build. Release APK barely smaller than debug (assets dominate).
- **AAA graphics not achieved** — visuals are still low-poly/schematic, not close to AAA references.
- 4 orphan `.import` files from dropped v8 models (christmas/oak/palm tree, coffee mug) — harmless,
  cleanup pending.
- Stream branches pushed for reference: v8-controls, v8-world, v8-roads, v8-graphics.
