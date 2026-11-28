# REMAINING-V9 — honest limits after the v9 visual / grass update (2026-11-28)

Self-test: **304 PASS, 0 FAIL** (`-- --selftest`, headless) — v8 had 290;
14 new v9 checks pass (grass system, grass shader, terrain shader, tufts
>= 40000, hero lawns >= 20000, hero lawn nodes == 10, chunks >= 40, road
violations 0, flowers >= 2000, ground cover >= 800, undergrowth >= 1000,
instances > v4 tufts, Low preset really cuts a chunk to ~25%). Import:
0 errors. Tour: `-- --tour8` (Xvfb), 12 steps; shots in
`screenshots/v9_0..11.png` — all 12 viewed and verified (6 tour runs;
final run after the last fix).

## Fixed in v9 (verified)
- **Root cause found (screenshot inspection): the terrain texture
  `polyhaven_leafy_grass` is mostly BROWN dry leaves** — that is why
  the whole map read as tan dirt. The terrain now uses a procedural
  vivid-green grass texture (512×512, blotches + blade streaks + tiny
  flower dots, generated once in `world_builder.gd`
  `_grass_terrain_texture()`). This also fixes the orange minimap (its
  saturation boost turned the brown texture orange).
- **Grass system** (`scripts/grass_system.gd` + `shaders/grass.gdshader`):
  **77,995 blade tufts** (was 2,500 cone tufts in v4): 47,995 in 64
  500 m chunks (zone-weighted density: meadow 0.55/m², jungle 0.45,
  farm 0.45, valley 0.50, roadside verge band 8–14 m, roads/water/
  desert/snow 0) + **30,000 in 10 hero lawns** (3,000 each, r=32 m, at
  the tour stops / hotspots, blades 0.4–0.95 m, ~1 tuft/m²).
  Per-instance zone tint (bright meadow green, dark jungle green,
  yellow dune grass, pale farm grass). Wind shader (ripple +
  travelling gust, tip-weighted sway, base→tip gradient). Each tuft is
  8 tapered, radially-spread blades (16 tris). Road violations 0.
- **Ground cover**: 4,000 procedural flowers (white/yellow/purple/pink/
  blue cross-quads, same wind shader) + 1,500 clover/leaf discs + 3,000
  real Poly Pizza v8 bush/grass undergrowth instances in jungle/valley/
  farm/park. Park lawn slab removed (it buried every grass blade).
- **Terrain shader** (`shaders/terrain.gdshader`): the green procedural
  texture multiplied by a sand/snow vertex tint still read green, so
  the beach/desert/snow rendered as green fields. The shader corrects
  by tint hue — warm tints (R−G) blend toward sand (0.88,0.74,0.45),
  near-white tints toward snow white. Beach is now tan sand, desert
  sand, snow white; grass zones are untouched (R−G is negative there).
- **Desert relocated** (`terrain_math.gd`): the old desert centre
  (820,820) r=260 covered the city park (700,700) — invisible before
  because the old texture × sand tint rendered dark green, but the v9
  terrain shader turned the park into a desert. Desert centre moved to
  (1350,650) (open south-east wilderness; clears park, city, Town2 and
  beach). All desert-dependent systems (roads, trees, grass density,
  car sand) move with it via `is_in_desert()`. One self-test check
  updated to the new coordinates.
- **Hero-lawn culling bug found + fixed**: the first v9 tour showed the
  valley / suburb / mountain / beach / farm lawns almost empty while
  meadow / park / jungle / village / river were dense. Root cause: the
  10 hero lawns were ONE map-spanning MultiMesh, and
  `visibility_range_end` is measured from the MultiMesh AABB centre —
  so the whole node was culled whenever the player was >1000 m from
  the map centre. Fix: one MultiMeshInstance3D per lawn
  (`V9HeroGrass_0..9`, 32 m AABBs) + no distance cull on the
  map-spanning flowers / ground-cover / undergrowth nodes
  (`settings.gd` `_apply_vegetation` now only range-culls small-AABB
  nodes). All 12 tour shots re-verified dense after the fix.
- Terrain tint deepened + mottled (dark/light blotches) so bare ground
  no longer reads as flat pale texture; city grey reduced.
- Graphics presets really scale the grass: Low cuts a chunk to ~25%
  visible instances (self-test verified), High/Ultra 100%.
- Welcome toast bumped to v9. Farm tour stop moved to the lawn's west
  edge facing east (was facing west into flat crop plots).

## Still not done / known issues
- **No new Poly Pizza downloads in v9**: the API key is not stored
  anywhere (see ASSETS-V9.md). Fern / clover / tall-grass / dune-grass
  GLBs could not be fetched; the undergrowth reuses v8 bush/grass GLBs.
  If the key is provided again, those models can be added.
- **Grass is procedural low-poly, not AAA**: blades are flat quads;
  close up (under ~1 m) they read as crossed cards, not individual
  round blades. The reference images are AI-generated AAA renders —
  the game is still low-poly/schematic, just much fuller now.
- **City street is not the reference city**: buildings are still
  low-poly boxes/GLBs with flat signs; no glass balconies, neon shop
  signs or palm-lined avenue from the reference image. Grass verges
  were added, but the architecture upgrade itself is not done.
- **Forest has no god-rays / volumetric light**: the reference jungle
  has light shafts; Godot GL Compatibility on Android has no
  volumetric fog. Dappled light is faked only by tree shadows.
- **Beach sand is flat-shaded** (no wet-sand band / foam animation
  beyond the existing water shader); the sea reads as a thin pale band
  from the promenade in the tour shot. Dune grass added.
- **Mountain peak barely visible** in the mountain-meadow tour shot:
  the peak (650,-650, 42 m) is ~1 km from the stop and washes out in
  distance haze; the meadow grass itself is dense.
- **Real Android FPS not measured** — VM tour runs at ~1 FPS under
  llvmpipe software rendering; **77,995 tufts × 16 tris ≈ 1.25M tris
  at High** is the heaviest single addition so far (Low preset 25% ≈
  19.5k tufts). Low is the safe default on low-end devices; measure
  on a real phone before raising the default.
- Headless log noise (~2000 "Parameter m is null" lines, pre-existing
  v6 dummy-renderer noise) unchanged.
- Minimap marker clustering + Weather text duplication (v6 issues)
  unchanged. Road graph still has 9 disconnected components (v8).
  Release keystore is still generated fresh each CI run (v8).
