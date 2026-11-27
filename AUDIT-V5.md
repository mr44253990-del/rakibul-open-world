# Audit — v5 (2026-11-27)

## Project
- `~/workspace/godot-open-world/`, Godot 4.3 stable, GL Compatibility
  renderer, main scene `res://main.tscn` (6 lines, everything built in
  code by `Main._ready()`).
- Size before v5: 428 MB (mostly `.godot/` import cache + textures +
  Kenney/Poly Pizza GLBs). Scripts: 8,523 lines across 19 files.
- Backup taken: `~/workspace/godot-open-world-backup-v5/` (428 MB copy;
  `cp` ownership warnings only, contents verified by size).

## Engine / rendering pipeline
- GL Compatibility (OpenGL) — no ray tracing, no SSR, no planar
  reflections. Shadows + glow + fog via WorldEnvironment; MSAA 0/2x/4x.
- Terrain: single large mesh, height from `TerrainMath.height_at()`
  (deterministic noise + zone flattening + peaks + lake basin). All
  systems sample the same function — visuals and physics agree.
- Vegetation: merged-GLB MultiMesh (oaks/pines/palms) + cone/sphere
  MultiMesh (grass/flowers/bushes). Cheap, GPU-instanced.
- Water: shader planes (lake, sea, now river) + foam strip.
- Bottlenecks (unchanged from v4): llvmpipe software rendering on this
  VM (~1 FPS in tours — VM limitation, not a game bug); ~1000 harmless
  `mesh_get_surface_count` headless log errors at shutdown + ALSA
  errors (no sound hardware). Many individual MeshInstance3D nodes
  (buildings, props, signs) — draw-call heavy but fine on real GPUs.

## Map architecture (v4, before v5)
- 4 km x 4 km. Zones: city, village, jungle, lake, 2 peaks, desert,
  snow, beach+sea, mela street. Roads: cross highways, ring road,
  city grid, village ring, dirt roads, promenade, bridge, mountain
  road, park/jungle access.
- **Bug found in audit:** `_build_roads()` rendered diagonal segments
  as axis-aligned boxes (no rotation). The v4 mountain/valley roads
  were visually wrong. Fixed in v5 (rotate by `atan2(dx, dz)`, skip
  lane lines on diagonals).
- **Gap found:** large empty in-between land (west, south, south-east)
  — only scattered trees. No farm, no second town, no industrial,
  no river, no wildlife, no rocks system.

## Scripts (what each does, v4 state)
- `main.gd` (1575 lines): boot, cars, NPCs, traffic, missions, HUD,
  menu, self-test (64+ checks), tour/uitour screenshot modes.
- `world_builder.gd` (1754 lines): terrain, roads, GLB buildings,
  filler buildings, trees, mela, streetlights, water, Kenney props,
  glass towers, biome props, bus stop, roof, helicopter, grass,
  beach, ferris wheel, park, bridge, shops + 5 interiors, hospital.
- `terrain_math.gd` (242): height, road segments, zones, clearance.
- `player.gd` (113): first-person controller, swim, fall damage.
- `npc.gd` (313): GLB pedestrians, waypoints, health/combat, umbrella.
- `traffic.gd`, `car.gd`, `weapon_system.gd`, `mission_manager.gd`,
  `hud.gd` (1283), `menu.gd`, `circular_minimap.gd`, `settings.gd`,
  `day_night.gd`, `weather.gd`, `sound_manager.gd`, `game_state.gd`,
  `apple_orchard.gd`, `glb_util.gd`, `terrain_math.gd`, `ui_*`.
- Settings had only 3 quality levels (Low/Medium/High), no Ultra,
  no resolution scale / shadow quality / view distance / streaming
  radius fields.
- Weather had 4 states (Sunny/Cloudy/Rain/Storm), no heavy rain/fog/
  thunderstorm, no puddles.
- No wildlife system, no streaming system, no animation state machine
  (NPCs play GLB anims if present, else procedural bob).
- Player is first-person with no visible body rig; GLB characters
  ship with few/no named animations (verified in v3/v4: `GlbUtil`
  picks Walk/Run/Idle if present, else falls back).

## Assets (in-project, already licensed)
- Poly Pizza GLBs (CC-BY 3.0): trees (Oak, Pine, Palm, Dead, Fall,
  Stump), houses, characters, cars, props — already in
  `assets/poly-pizza/` with `*.json` manifests.
- Kenney City Kit Roads (CC0): `assets/city-kit-roads/` (FBX/GLB/OBJ).
- Poly Haven PBR textures (CC0): `assets/textures/`.
- **v5 download attempts (failed, honestly):** Poly Pizza API needs an
  API key (`{"error":"You need an API key..."}`); Kenney direct zip
  URL returns 403 (donation/session flow); a guessed GitHub release
  URL 404s. No new animal/vehicle GLBs could be fetched without a
  browser login flow. v5 therefore uses in-project GLBs + code-built
  low-poly models for new content (animals, farm, districts).
  Mixamo was NOT attempted (per instructions).

## Performance / memory (v5 design decisions)
- Whole world is NOT kept active at once: v5 adds `WorldStreaming`
  (64 chunks, 500 m each) toggling visibility of discrete nodes
  (wildlife) by distance; MultiMesh vegetation stays (GPU-instanced,
  cheap) and terrain/roads/water/buildings are never hidden.
- New v5 node budget: ~15 district buildings, farm (400 crop
  instances in 1 MultiMesh), 260 rocks (1 MultiMesh), 1320 grass/
  fern/mushroom instances (3 MultiMeshes), 62 animals (~6 meshes
  each), river (2 shader planes), waterfall, signs, roundabout.
- Graphics presets now scale view distance (1000–3500 m), shadows,
  MSAA (0/2x/4x), grass density, streaming radius (400–1000 m).

## What v5 preserves (do-not-break list)
- All v4 gameplay: player, UI (dark-glass HUD, circular minimap,
  Quick Menu, phone, inventory), weapons (5), vehicles (18),
  missions (6), traffic, wanted/police/helicopter, bank/ATM/gun
  shop, 5 interiors, day/night, weather cycle, settings save.
- Self-test stage structure kept; v5 checks appended to stage 0.
- No Linux export (per user request). No GitHub repo creation
  possible (see FEATURE-LIST-V5.md — `gh` not logged in, no token).
