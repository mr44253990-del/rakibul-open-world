# ASSETS-V10 — Stream A: Airport + Island + Plane

> Stream A scope only (other streams add their own sections below).
> No new downloads in this stream. No credentials are stored anywhere.

## Honest note: no plane GLB

The Poly Pizza API returns **401 without a key, and no key is stored
in this project** (see `POLY-PIZZA-TEST.md`), so no plane GLB could be
downloaded. **Both planes are procedural low-poly code-built models**
(`scripts/plane_system.gd` `_build_airliner()` / `_build_prop_plane()`:
fuselage, nose/tail cones, wings, tailplane, fin, engines, landing
gear, windows, nav lights, "RAKIBUL AIR" fin text). This is stated
plainly here and in the code — it is not a downloaded asset.

## Reused GLBs (already in the repo, no download)

| Asset | File | Used for |
|---|---|---|
| Palm trees | `assets/poly_pizza_v7/palm/bismarck_palm_tree.glb`, `olive_palm_tree.glb`, `small_palm_trees_3.glb` | Island palms (MultiMesh, ~14 each) |
| Coconut palms | `assets/poly_pizza_v8/coconut_tree/coconut_palm_tree.glb`, `palm_tree.glb` | Island palms (MultiMesh, ~14 each) |
| Boat | `assets/poly_pizza_v7/boat/boat.glb` | Ferry beach dock ↔ island dock (falls back to a code-built hull if missing) |
| Cars | `assets/poly_pizza_v7/car/car.glb`, `taxi.glb`, `sports_car.glb`, `old_car.glb` | 4 parked cars in the airport parking lot |
| Rocks | `assets/poly_pizza_v7/rock/rock.glb`, `rocks.glb` | Island shore rocks |

## Procedural assets (new in v10 Stream A, no download needed)

| Asset | File | Description |
|---|---|---|
| Airliner (~30 m) | `scripts/plane_system.gd` `_build_airliner()` | White/blue fuselage, 34 m wings, flaps, 2 engines, retractable gear, nav lights, seat node for boarding |
| Prop shuttle (~12 m) | `scripts/plane_system.gd` `_build_prop_plane()` | Yellow island shuttle, spinning prop, fixed gear |
| Engine drone WAV | `scripts/plane_system.gd` `_make_engine_drone()` | Procedural 2 s loop, 55 Hz saw + noise (SoundManager `_make_loop_saw` / `_samples_to_wav` pattern), distance-attenuated via `AudioStreamPlayer3D` |
| Main airport | `scripts/airport_system.gd` | Runway 520×40 m @ (900,1400), centreline dashes, threshold stripes, flat "09"/"27", 28 emissive edge lights + 4 night OmniLights, glass terminal, control tower, hangar, parking, fuel truck, windsock |
| Island airport | `scripts/airport_system.gd` | Runway 400×40 m @ (2600,-100), terminal hut, small tower, emissive edge lights only |
| Lighthouse | `scripts/airport_system.gd` | (2880,-320), white/red tower, rotating emissive beam + SpotLight3D (night only) |
| Ferry docks | `scripts/airport_system.gd` | Beach pier (1810,300) + island pier (2217,-100), wooden planks on piles |
| Island grass | `scripts/airport_system.gd` `_build_island_grass()` | 800 crossed-quad tufts, MultiMesh, `shaders/grass.gdshader` |

## Terrain (shared constants, `scripts/terrain_math.gd`)

- `AIRPORT_CENTER = (900,1400)`, radius 340 m, flattened to 0.4 m (city-flatten pattern).
- `ISLAND_CENTER = (2600,-100)`, radius 420 m, x-stretch 1.15 (egg-shaped); centre 4.5 m, rim 0.6 m, sea floor −5 m; island runway rect (2400,−120,400,40) flattened to 3.0 m.
- Airport spur road: (900,1500)–(900,1400).
- Island terrain patch: `scripts/world_builder.gd` `_build_island_terrain()` — SurfaceTool x 2100–3100, z −560–360, 20 m grid (spec range 2140–3060 extended 40 m west so the full elliptical beach rim is meshed; the ellipse reaches x=2117), own `StaticBody3D` collision, same terrain shader/texture as the main terrain.
- Sea plane widened 560 → 1700 m, re-centred (1900,0) → (2400,0); foam strip unchanged.

## Counts (self-test verified)

- Main runway edge lights: 28 emissive + 4 night OmniLights
- Island palms: ~70 MultiMesh instances (5 models × ~14)
- Island grass tufts: 800
- Parked cars: 4 · Island rocks: 6
- Flight: airliner cruise 200–210 m @ 55 m/s; prop shuttle cruise 80–120 m @ 40 m/s; ferry 12 m/s beach ↔ island

## Known limits (Stream A)

- Planes are procedural, not real GLB models (API 401, no stored key).
- Ferry boat GLB forward direction is unverified — if it sails backwards, flip the model yaw 180° in `_build_ferry()`.
- The airport spur road ends on the runway centreline at (900,1400) per the fixed spec coordinates (access road meets the runway); the self-test exempts only that spur.
- No Android FPS measured for the new systems (headless import only).
