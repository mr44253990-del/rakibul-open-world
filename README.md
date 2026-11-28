# Rakibul Open World v11 — Godot 4 Game

**Engine:** Godot 4.3 stable (GL Compatibility renderer)
**Type:** First-person open-world game — **4 km x 4 km map**, day/night,
weather (Sunny/Cloudy/Rain/Heavy Rain/Fog/Thunderstorm/Storm), desert +
snow biomes, **beach + sea**, ferris wheel, swimming, AI traffic +
signals, car stealing, **wanted stars + police chase + roadblocks**,
bank/ATM, gun shop, enterable interiors, glass skyline, satellite-style
minimap, **26 vehicles**, **27 NPCs**, **62 wildlife animals (12 species)**,
6 missions, **taxi rides, dynamic world events**, **199 Poly Pizza 3D models
+ 65 Kenney CC0 models (v11)**, **77,995 grass blade tufts + 4,000 flowers
+ 1,500 ground-cover patches**, **airport + palm island + flying planes + ferry**.

## What's new in v11 (2026-11-28, video reference + GTA 6-standard report)

Assets manifest: `ASSETS-V11.md`. Plan: `PLAN-V11.md`. Remaining: `REMAINING-V11.md`.

- **Video analysis:** two reference videos analysed frame-by-frame — video 1
  is the game's own driving footage (highway supercar, snow mountains,
  airport plane); video 2 is the cinematic target (dense jungle, snow
  peaks, rainbow, river, valley fog, golden sun). `PLAN-V11.md` maps every
  video element against the current game.
- **Sketchfab (no plugin):** public search API works (HTTP 200, 240 results,
  108 downloadable) but download is **HTTP 401 without an OAuth token** — 0
  models from Sketchfab. Poly Pizza also 401 (key not stored). Fallback:
  **65 Kenney CC0 models** (16 trees, 15 cars, 8 buildings, 26 props),
  all glTF 2.0 verified, placed in the world (`_build_v11_assets()`).
  The kits' shared `Textures/colormap.png` had to be restored per kit
  (buildings split into `suburban/` + `commercial/` so each palette stays
  correct) — without it the import errored.
- **Lighting (critical):** time-of-day grades — 06:00 golden hour, 12:00
  harsh white, 18:00 orange sunset (sun colour/angle, sky gradient, fog).
  **Honest limit: SDFGI/VoxelGI/SSAO/SSR do not exist in Godot 4.3's GL
  Compatibility renderer** — fake GI (sky ambient + glow + fog) + soft
  shadows are used instead; real GI needs the Forward+ renderer.
- **Sky/weather:** 2-layer procedural cloud dome (not billboards), rainbow
  after rain (rain→sun, low sun only), valley fog at dawn, birds in
  V-formation + butterflies (LOD-gated), wet roads after rain (roughness
  1.0→0.18, 24 puddle decals, dries in 180 s).
- **Snow/water:** terrain shader snow by height + slope (peaks white, steep
  slopes rock); river deepened (saturated blue-green, flow + bank foam),
  sun glint + rain ripples on all water.
- **Cars/roads:** Police_Car sideways bug fixed (AABB-measured ±90° yaw);
  GLB wheels now actually spin + steer (pivot at axle centre); code wheels
  spun backwards — fixed; 2 new GLB cars (RaceCar AI highway, AirportTaxi);
  PBR asphalt resurface patches, cracks, curb fixed to the asphalt edge,
  new sidewalk, 56 highway edge lines, 24 streetlights.
- **Grass interaction:** walking through grass bends it away from the
  player (shader `player_pos` uniform, 3 m radius, root fixed).
- **Jungle:** +720 trees (v11 dense jungle) + 64 Kenney tree spots.
- **HUD:** health-bar gradient hue (green→amber→red) + glow, minimap
  moving-AI amber dots + building-height tiers, press feedback on all
  buttons, weather shown once (v6 duplicate removed — this also fixed a
  real bug: an invalid `StyleBoxTexture.shadow_color` assignment aborted
  `_build_top_left`, so the weather label was never created and the marker
  distance never updated).
- **Tests:** import 0 errors, self-test **369 PASS, 0 FAIL** (v10: 344).
  12 screenshots `screenshots/v11_*.png` (tour10).

## What's new in v10 (2026-11-28, airport + island + plane + skybox + smart map)

Assets manifest: `ASSETS-V10.md`. Remaining: `REMAINING-V10.md`.
Button audit: `BUTTON-AUDIT-V10.md`. Image analysis: `IMAGE-ANALYSIS-V10.md`.

- **Airport + island (Stream A):** main airport at (900,1400) — 520×40 m
  runway 09/27 with markings + edge lights, glass terminal, 28 m control
  tower, hangar, parking, fuel truck, windsock; **palm island at
  (2600,-100)** in the sea (egg-shaped, own terrain patch + collision) with
  a second 400 m runway, terminal hut, tower, ~70 palms, 800 grass tufts,
  lighthouse with rotating beam, ferry docks.
- **Planes + ferry:** procedural airliner (~30 m) + prop shuttle fly a
  loop island ↔ main airport (cruise 200 m @ 55 m/s, gear/flap, landing);
  **board the parked plane** to fly to the island, or **board the ferry**
  at the beach dock to sail there. Procedural engine drone (AudioStreamPlayer3D,
  volume by distance). **Honest note:** no real plane GLB — the Poly Pizza
  API key is not stored anywhere (401 without it), so both planes are
  code-built low-poly models.
- **Skybox (Stream B):** stars 900 → 3000 (2048 texture, coloured tints),
  **Milky Way band**, crater-textured moon, shooting stars, clouds 12 → 20,
  richer day gradient + sunset glow.
- **Vegetation (Stream B):** +3,146 spots — 651 trees, 2,031 grass, 162
  flowers, 120 bushes, 132 rocks, 16 benches, 22 lamps (8 real OmniLights),
  12 umbrellas; road violations 0.
- **Smart satellite map (Stream C):** POI clustering (×N badge), stronger
  contrast/saturation, **icon + label for every POI** (incl. AIRPORT and
  ISLAND), tap-to-mark + GPS route + distance, expanded full-screen map
  (zoom +/-, scale bar, North compass, legend, mission card, Layers /
  Legend / Quests / Menu).
- **Button audit (Stream C):** 77 controls audited — 69 OK, 8 fixed:
  Weather label duplicated (reparent bug), gun/ammo duplicate, touch
  controls below 44 px, Ferris Wheel now a real ride, Swim button now
  answers, Bank withdraw no longer pops the ATM panel over it, Resume
  no longer pauses a running game, v6 strip "Weather:" prefix removed.
  **Plus a 9th fix found by the tour:** the expanded full-screen map
  never rendered — `FullMap` was stuck at size (0, 0) because
  `set_anchors_preset(PRESET_FULL_RECT)` with default `keep_offsets=true`
  froze its 0-size creation rect; fixed with `keep_offsets=false` and a
  forced viewport size in `_layout()` (see `REMAINING-V10.md`).
- **Skill used:** `godot-genre-open-world` — MultiMesh foliage, HLOD
  visibility ranges, far-logic gate for plane sound/anim, POI density,
  `_physics_process()` flight movement.
- **Self-test: 344 checks ALL PASS** (was 304 in v9) — including 40 new
  v10 checks. 12 v10 screenshots (`screenshots/v10_*.png`, `-- --tour9`).

## What's new in v9 (2026-11-28, visual / grass update)

Assets manifest: `ASSETS-V9.md`. Remaining: `REMAINING-V9.md`.

- **Grass system (the fix for the empty-field look):** `scripts/grass_system.gd` +
  `shaders/grass.gdshader` — **77,995 procedural tapered grass blades** (was 2,500
  cone tufts in v4): 47,995 in 64 chunked MultiMeshes (500 m cells,
  visibility-range culling) + 30,000 in 10 hero lawns (one MultiMesh per
  lawn, 3,000 tufts each), zone-weighted density (meadow 0.55/m², jungle
  0.45, farm 0.45, roadside verge band, roads/water/desert/snow 0),
  per-instance zone tint, wind shader (ripple + travelling gust,
  tip-weighted sway, base→tip gradient). Road violations 0. **Root cause
  found: the old `leafy_grass` terrain texture is mostly brown dry
  leaves** — the terrain now uses a procedural vivid-green grass texture
  (`world_builder.gd` `_grass_terrain_texture()`), which also fixes the
  orange minimap. The approach follows the `godot-genre-open-world`
  skill's MultiMesh foliage pattern (chunked batches + visibility
  ranges). **Two v9 bugs found by screenshot inspection and fixed:**
  hero lawns were one map-spanning MultiMesh that got distance-culled
  whole away from the map centre (now one node per lawn), and the
  terrain shader (`shaders/terrain.gdshader`) corrects sand/snow hues
  the green texture used to swallow — the beach is tan sand again, and
  the desert was moved (820,820) → (1350,650) because it covered the
  city park.
- **Ground cover:** 1,500 clover/leaf discs, 4,000 procedural flowers
  (white/yellow/purple/pink), 3,000 real Poly Pizza v8 bush/grass undergrowth
  instances in jungle/valley/farm/park — the forest floor is no longer bare dirt.
- **Terrain:** deeper, mottled grass green (dark/light blotches), less grey in the city.
- **Presets really scale grass:** Low cuts a grass chunk to ~25% visible instances
  (self-test verified), High/Ultra 100%.
- **Self-test: 304 checks ALL PASS** (was 290 in v8) — including 14 new v9
  checks. 12 v9 screenshots (`screenshots/v9_*.png`, `-- --tour8`).
- **Honest note:** no new Poly Pizza models could be downloaded in v9 — the API
  key is not stored anywhere (see `ASSETS-V9.md`). The city architecture from
  the reference image (glass balconies, neon signs) is still not built.

## What's new in v8 (2026-11-27, overnight mission)

Plan: `PLAN-V8.md`. Assets manifest: `ASSETS-V8.md`. Remaining: `REMAINING-V8.md`.

- **Landscape mode:** `project.godot` orientation was Portrait (1) — now Landscape (0).
- **Split-screen touch:** left half = virtual joystick, right half = camera drag (multitouch,
  no overlap, buttons don't rotate the camera) — `scripts/touch_zones.gd`.
- **Car interior:** dashboard + instrument cluster + spinning steering wheel + seats + seated
  driver figure; CAM cycles first-person interior / third-person / high-angle — `scripts/vehicle_interior.gd`.
- **Road graph + traffic AI v3:** 512 nodes / 1036 edges / 30 intersections, A* routing, lane
  following, signal stops, reroute, parking, off-road guard — `scripts/road_graph.gd`.
  Also fixed the car AI steering-sign bug (`car.gd`: left turns went the long way round) and
  moved 2 off-road spawns (AICar3, police cars) onto roads.
- **World:** +51 Poly Pizza models (mango/apple/coconut/banana/fruit trees, flowers, grass,
  rocks, fallen logs, modern houses, villas, apartments, skyscrapers, restaurants, hotels,
  factories, warehouses), orchard 192 trees, 360 clusters, 23 buildings — road/sink violations 0.
- **Graphics presets:** LOW/MEDIUM/HIGH/ULTRA with 18 real levers (MSAA, shadows, grass density,
  view distance, streaming radius, FPS limit); streaming hysteresis + distance AI sleep;
  animation jump/fall/land split, punch lock, death/get-up; rain fade, lightning, golden hour.
- **Self-test: 290 checks ALL PASS** (was 212 in v7) — including 29 controls checks, 22 road/AI
  checks, 18 graphics/streaming/animation checks, 7 world checks. 30 v8 screenshots.

> **Honest note:** This is not a GTA 6-style AAA game — that is not
> possible in one session. But v7 adds 148 real 3D models, real physics
> props, and fixes the hidden touch controls, sunk buildings and
> upside-down cars — working systems, not just pictures. The GTA VI
> logo/name is never used (trademark) — the city is **"Rakibul City"**,
> written on the neon billboard. **No Linux export this time** (by request):
> the deliverable is the Godot project + headless import/self-test +
> Xvfb screenshots + **debug and release Android APKs** (GitHub Actions).

## What's new in v7 (2026-11-27)

Plan: `PLAN-V7.md`. Assets manifest: `ASSETS-V7.md`. Remaining: `REMAINING-V7.md`.

- **148 Poly Pizza 3D models** (`assets/poly_pizza_v7/`, 91 MB, CC0/CC-BY, full credits in `ASSETS-V7.md`): houses, buildings, trees, cars, characters, shops, bank, hospital, boats, benches, bicycles, tractors and more — **114 distinct models placed** in the world by `world_builder.gd` → `_build_v7_assets()`, each category where it belongs (houses in residential areas, shops in the city, trees in jungle/park, boats on the lake/sea). "All" Poly Pizza models literally cannot be downloaded (thousands of models, GBs) — v7 took the best per category, target 120+, achieved 148.
- **Buildings no longer sink:** placement now uses `_ground_height()` — the maximum terrain height at the centre + 4 footprint corners, minus 0.15 m — and the self-test proves `building_sink_violations() == 0`.
- **Cars/police no longer upside-down:** GLB cars are flipped `rotation.y = PI` (their forward is +Z, the game's is −Z), headlights/cabs/seats moved to the correct side, steering now uses the front wheels (`pos.z < 0`); knocked-down NPCs lie on their back, face up, instead of face-planting.
- **Touch controls fixed (root cause):** `emulate_touch_from_mouse=true` made the old visibility formula always false, so the joystick was hidden on every device. Now `Settings.touch_mode` (Auto/Always/Hide) + `Settings.should_show_touch()`, with a Settings menu button; joystick + Jump/Sprint/Crouch are visible in every v7 screenshot.
- **Physics:** 24 RigidBody3D trash items that get knocked aside when the player walks into them, falling leaves (GPU particles + fluttering leaf planes) under hero trees, 900 extra grass/flower/bush instances (`scripts/v7_physics.gd`).
- **Self-test:** 14 new v7 checks (touch visible, sink 0, cars upright, steering wheels front, NPCs upright, trash/leaves counts, 114 models placed) — ALL PASS.
- **Android:** the GitHub workflow now builds **both debug and release APKs** in one run (two artifacts) plus a release-keystore artifact (keystore generated in CI with `keytool -genkeypair`, never committed).

## What's new in v6 (2026-11-27)

Full feature list: `FEATURE-LIST-V6.md` (88 items). Remaining: `REMAINING-V6.md`.

- **Smart NPC AI:** real `NavigationRegion3D` + `NavigationAgent3D`
  pathfinding in the city plaza, sidewalk/zebra-crossing routes, daily
  routine (morning→shop, noon→park, night→home), NPC–NPC talk, flee
  from gunshots / speeding cars, react to horns, distance-based AI LOD.
- **Traffic AI v2:** lane following, yield at intersections, jam horn +
  HUD jam warning, accident reroute, AI parking in marked bays.
- **Police AI v2:** wanted-level chase (foot + car), roadblocks at
  wanted ≥ 2, helicopter support at 3 stars, search when the player
  hides, arrest with a fine, flashing red/blue lights + siren.
- **Wildlife AI v2:** herds with shared targets, drinking at water,
  bird flock with a shared centre, flee from cars as well as the player.
- **Realistic roads:** zebra crossings, stop lines, turn arrows,
  8 road signs (City Center / Airport / Beach / Stop / Speed 50…),
  guardrails, highway overpass, parking lot + 8 bays, pothole decals,
  gutters, sidewalks + curbs — 0 road-clearance violations.
- **New sets (10, 30+ props):** construction site (crane, scaffold,
  barriers, cement mixer), gas station, market, playground + fountain,
  bus station, hospital helipad, police station, farm (tractor, hay),
  beach (lifeguard tower, surfboards), mountain cable-car + viewpoint.
- **New vehicles (6):** motorcycle, bicycle, ambulance, fire truck,
  delivery van, **taxi** — enter the taxi and it autopilots you to a
  destination for a distance-based fare.
- **New tech:** behaviour state machines, GPU particles (accident
  smoke), wind shader on grass, water shader v2 (foam + reflection),
  spatial 3D audio, surface-based footsteps, rain ambience, object pooling.
- **Dynamic world events:** road accidents, market crowds, park games,
  umbrellas in rain — plus a smart HUD strip (weather, jam, wanted, event).
- **NPCs:** +2 (construction worker Kamal, gas attendant Roni) = 27 total.
- **Self-test: ALL PASS — 198 checks.** Tour: `screenshots/v6_0.png`–`v6_7.png`.

> **Honest note (unchanged):** This is not a GTA 6-style AAA game —
> that is not possible in one session with the GL Compatibility
> renderer and low-poly assets. No GTA logo/name/assets are used.
> **No Linux export** (by request). **No GitHub repo was created**
> (`gh` is not logged in, no token exists) and **no APK was built**
> (no Android SDK on this VM, no CI run) — the project is GitHub-ready
> instead: see "GitHub & Android APK" below.

## What's new in v5 (2026-11-27)

Full analysis: `IMAGE-ANALYSIS-V5.md`. Audit: `AUDIT-V5.md`.
Feature list: `FEATURE-LIST-V5.md`. Remaining: `REMAINING-V5.md`.

- **Map expansion (inside the same 4 km map):** South Town, suburb,
  industrial zone, farmland (fields/crops/barn/farmhouse), hidden
  valley, third peak, river + waterfall, snow caps, rocky cliffs.
- **Nature:** 900 tall grass, 300 ferns, 120 mushrooms, 260 rocks,
  dead/fall trees, stumps — all road-clearance checked (0 violations).
- **Wildlife:** 62 animals, 12 species (deer, rabbit, dog, cat, cow,
  goat, sheep, chicken, bird, fish, boar, fox) with graze/walk/sleep/
  flee behaviour; birds fly, fish swim in the lake.
- **Roads:** roundabout, highway direction signs, bank parking lot,
  highway spurs; diagonal roads now render in their true direction
  (v4 bug fix).
- **Bank upgrade:** glass canopy, security cameras, vault room, glass
  partition, teller counter, waiting chairs, computer screen, guard NPC.
- **Graphics:** Low/Medium/High/**Ultra** presets + resolution scale,
  shadow quality, view distance (1000–3500 m), grass density,
  reflection, AO, VSync, FPS limit, device-recommended preset.
- **World streaming:** 64 chunks (500 m), distance load/unload,
  configurable radius (400–1000 m by preset).
- **Weather:** Heavy Rain, Fog, Thunderstorm added; rain puddles +
  wet roads.
- **Animation:** `AnimationStateMachine` (27 states, blended
  transitions, anti-slide speed bands) driving the player.
- **NPCs:** +3 (farmer, forest explorer, bank guard) = 25 total.
- **Self-test: ALL PASS — 141 checks.** Tour: `screenshots/v5_0.png`–`v5_7.png`.

> **Honest note (unchanged):** This is not a GTA 6-style AAA game —
> that is not possible in one session with the GL Compatibility
> renderer and low-poly assets. No GTA logo/name/assets are used.
> **No Linux export** (by request). **No GitHub repo was created**
> (`gh` is not logged in, no token exists) and **no APK was built**
> (no Android SDK on this VM, no CI run) — the project is GitHub-ready
> instead: see "GitHub & Android APK" below.

## GitHub & Android APK

The project is ready to push; the repo itself was NOT created in this
session because `gh auth login` is interactive and no credential was
available (do not treat the workflow file as a built APK).

1. Create a public repo on GitHub named `rakibul-open-world`
   (or `rakibul-open-world-v5` if taken), then:
   `git remote add origin https://github.com/<you>/rakibul-open-world.git`
   `git push -u origin main`
2. The workflow `.github/workflows/android-apk.yml` builds an Android
   APK on every push to `main` (Godot 4.3, barichello/godot-ci).
   A **debug APK** needs no secrets. For a signed release APK add
   repository secrets: `ANDROID_KEYSTORE_BASE64`,
   `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`,
   `ANDROID_KEY_PASSWORD` (create the keystore once with `keytool`).
3. Android export preset is in `export_presets.cfg` ("Android",
   arm64 only, ETC2/ASTC compression, `screenshots/*` excluded).
4. Keeping the APK small: arm64 only, texture compression on,
   debug symbols stripped, no x86/32-bit builds, unused FBX/OBJ
   formats in `assets/city-kit-roads/Models/` can be deleted
   (GLB is what the game loads).

## What's new in v4

- **4 km x 4 km map** (was 2 km): new outer ring road, beach promenade
  road, winding mountain road, bridge road, park/jungle access roads.
- **Road-clearance fix (the big bug fix):** placement now uses one
  segment-based road-distance function. Every tree/building/prop must
  pass `TerrainMath.is_clear_of_road()` (≥ 9 m from any road centreline),
  and the self-test asserts **0 trees/buildings on any road**.
- **4-lane city avenues:** double yellow centre lines + white lane
  dashes, like the reference image.
- **Beach + sea:** east edge of the map — sand beach, animated wave
  shader with foam, palm trees, colourful umbrellas, benches, NPCs
  sunbathing and walking on the promenade.
- **Ferris wheel:** big rotating wheel with 8 coloured cabins (they stay
  upright), rim lights that glow at night, "RAKIBUL CITY WHEEL" sign.
- **Swimming:** walk into the lake or sea and the player swims (slower,
  paddle with SPACE, HUD swim hint); walk back to shore to walk again.
- **Bridge over the lake:** deck + pillars + railings + yellow lines,
  walkable (collision), with a "LAKE BRIDGE" sign.
- **Satellite-style minimap (rebuilt):** mottled satellite ground, parks,
  building blocks, beach/sea blue, desert/snow zones, roads with dark
  outlines, N compass, magenta player arrow, yellow mission diamond,
  **- / + zoom buttons**, neon purple border. No more dark schematic map.
- **English HUD, liquid glass:** every panel/button uses one shared
  translucent "liquid glass" style (rounded corners, light border, soft
  shadow). All text is English. Top-left avatar circle + time/sun + $ +
  Health bar; top-centre mission banner + distance; right-side
  Pause/Map/Touch/Settings/Camera/Phone; bottom-centre
  Inventory/Map/Phone/Menu; bottom-right speedometer + **FPS display**
  (toggle in Settings); gun/ammo label when armed; wanted stars.
- **Contextual action button:** only appears when useful, with the right
  label — Drive (E) near a car, ATM (E) near an ATM, Shop (E), Bank (E),
  Buy Gun $300 (E), Enter House (E), Exit (F) inside, Swim hint in water.
  Unneeded buttons stay hidden.
- **Animated loading screen:** "RAKIBUL OPEN WORLD" + progress bar +
  rotating gameplay tips, then the home screen.
- **Home screen (English):** Play / Continue / Settings / Quit, cinematic
  panning camera behind it. Settings: Graphics Quality, Sound, Mouse
  Sensitivity, Day Speed, **Show FPS** — saved in ConfigFile.
- **Bank + ATM:** bank building + 3 ATMs (bank, city, beach). Press E at
  an ATM for the ATM menu — withdraw $100/$500 (bank balance falls, cash
  rises).
- **Gun shop:** buy a gun for $300 (60 ammo, ammo HUD), left-click to
  shoot — gunshot sound, NPC takes damage and reacts, wanted stars rise.
- **Wanted stars 1→3:** crimes (stealing, shooting, hitting NPCs) raise
  stars. Police chase cars pursue you, siren sounds, at 3 stars the
  helicopter patrols low and fast. Stars decay over time — faster while
  hidden inside a building.
- **Enterable interiors (5):** Galaxy Mart, RAKIB shop, Bank, Gun Shop and
  a city house — press E at the door, walk into a furnished interior
  (floor, furniture, light, shopkeeper NPC), press F at the exit door to
  leave. Hiding inside decays wanted faster.
- **More life:** 10 AI traffic cars (city/beach/mountain/highway routes),
  park NPCs playing, beach NPCs, 2 police patrol cars.
- **More sounds (procedural, no audio files):** engine, horn, gunshot,
  police siren, waves, splash, birdsong, footsteps, mission chime.

## What's new in v4-UI (complete mobile UI redesign, 2026-11-27)

Full audit + plan: `AUDIT-V4-UI.md`. Full report + test results:
`IMPLEMENTATION-REPORT-V4.md`. Screenshots: `screenshots/v4ui_*.png` (9 shots).

- **Clean dark-glass HUD:** avatar + money + health top-left, compact
  collapsible mission pill top-centre, circular minimap + ONE Menu button
  top-right, joystick bottom-left, ONE context button bottom-centre,
  Jump/Sprint/Crouch bottom-right. No permanent Pause/Map/Phone/Settings/
  Camera/Touch buttons, no bottom bar. FPS is a debug setting (off by default).
- **Real circular satellite minimap:** a `SubViewport` + top-down orthographic
  camera renders the actual 3D world (256 px, 10 Hz) through a circular mask,
  with player arrow, mission beacon, dashed GPS route and POI markers
  (ATM/Bank/Shop/Gun shop/Hospital/Garage). Zoom −/+, tap for the full map.
- **Drawn icons everywhere** (no emoji, no text-only buttons): jump, sprint,
  crouch, punch, fire/aim/reload, steering, gas, brake, horn, camera.
- **Driving UI:** steering ◀ ▶, GAS, BRAKE, REV, handbrake, horn, camera,
  exit — replacing the on-foot controls while driving; speed + gear + fuel +
  condition. Camera modes: first-person / over-shoulder / high-angle on foot,
  chase / driver / top-down in a car.
- **Real 3D weapon system:** Pistol, SMG, Assault Rifle, Shotgun, Sniper Rifle
  (code-built models held in hand) — aim, fire (raycast + tracer + muzzle
  flash + recoil), reload, per-weapon ammo, auto-fire. Buy from the gun shop
  or the phone shop; FIRE/AIM/RELOAD appear only when armed.
- **ATM + bank:** withdraw AND deposit + transaction history; the bank has a
  real teller panel; new hospital building (heal $50) with a minimap marker.
- **Quick Menu** (one button): Resume, Pause, Full Map, Phone, Inventory,
  Settings, Camera, Missions, Save Game, Close.
- **Phone** (Shop/Bank/Map/Missions/Info tabs, all real game data) and a
  **weapon inventory grid** (Buy/Equip/Unequip + ammo).
- **More vegetation:** flowers, bushes and roadside grass (MultiMesh), all
  placed clear of roads and buildings.
- **UI scale setting** (0.8–1.3) in Settings; responsive minimap sizing.
- **Tests:** `godot --headless --import` — 0 errors;
  `-- --selftest` — **ALL PASS (110 checks)**;
  `-- --uitour` under Xvfb captures the 9 `v4ui_*` screenshots.

## Running

### In the Godot editor
```bash
~/workspace/tools/godot/Godot_v4.3-stable_linux.x86_64 --path ~/workspace/godot-open-world
# Press F5 / ▶ in the editor
```

### Headless import check (0 errors expected)
```bash
~/workspace/tools/godot/Godot_v4.3-stable_linux.x86_64 --headless --import --path ~/workspace/godot-open-world
```

### Headless self-test (missions + traffic + steal + weather + apple + punch + roof + marker + ATM + gun + swim + ferris + interiors + context)
```bash
~/workspace/tools/godot/Godot_v4.3-stable_linux.x86_64 --headless --path ~/workspace/godot-open-world -- --selftest
```

### Screenshot tour (Xvfb, software rendering — slow, ~1 FPS on this VM)
```bash
Xvfb :99 -screen 0 1280x720x24 &
DISPLAY=:99 ~/workspace/tools/godot/Godot_v4.3-stable_linux.x86_64 --resolution 960x540 --path ~/workspace/godot-open-world -- --tour
# Screenshots land in: godot-open-world/screenshots/v4_*.png
```

### UI screenshot tour (v4-UI: HUD, circular minimap, on-foot, driving, weapon, ATM, bank, quick menu, phone)
```bash
Xvfb :99 -screen 0 1280x720x24 &
DISPLAY=:99 ~/workspace/tools/godot/Godot_v4.3-stable_linux.x86_64 --resolution 1280x720 --path ~/workspace/godot-open-world -- --uitour
# Screenshots land in: godot-open-world/screenshots/v4ui_*.png
```

## Controls

| Action | PC | Mobile |
|---|---|---|
| Walk | W A S D / arrows | Floating joystick (neon blue, bottom-left) |
| Look | Mouse | Drag on the right side |
| Sprint | Shift / push joystick fully | SPRINT button (hold) |
| Jump | Space | Big purple JUMP button |
| Punch | Q / left click | PUNCH button |
| Shoot (with gun) | Left click | Big red FIRE button (hold for auto weapons) |
| Aim | Right mouse (hold) | AIM button (hold) |
| Reload | R (via weapon system) | RELOAD button |
| Drive (touch) | W/S + A/D | GAS / BRAKE / REV + ◀ ▶ steering, PARK, HORN |
| Camera mode | — | CAM button / Quick Menu → Camera |
| Quick Menu | Esc (pause) | ☰ Menu button under the minimap |
| Crouch | C | CROUCH button |
| Enter/exit car (incl. stealing) | E / Drive button | Drive button (appears near a car) |
| Interact (mission/apple/roof/door/ATM/shop) | F / contextual button | Contextual button |
| Full map | M | Map button |
| Pause / menu | Esc | Pause button |
| Release/capture mouse | Esc / click | — |

## Missions (6, GTA-style, English)

1. Drive to the checkpoint (+$500)
2. Deliver the package to Rahim (+$750)
3. Go to the lake at night (+$1000)
4. Find the package in the jungle (+$1200)
5. Deliver goods to the fair shop (+$1500)
6. Climb the mountain peak at night (+$2000)

Total: $6950.

## Project structure (v4 new/changed)

```
godot-open-world/
├── IMAGE-ANALYSIS-V4.md   # Reference-image analysis (what v3 got wrong + v4 changes)
├── FEATURE-LIST-V4.md     # v4 feature list (Done / Partial / Not possible)
├── REMAINING-V4.md        # Screenshot review — what is still not perfect
├── README.md              # This file (English)
├── scripts/
│   ├── main.gd            # v4: 18 cars, 22 NPCs, context/ATM/gun/wanted/interiors/swim, tour v4
│   ├── terrain_math.gd    # v4: 4km map, segment-based road distance + clearance, beach/sea
│   ├── world_builder.gd   # v4: beach, ferris wheel, park, bridge, shops/interiors, grass, cylinders
│   ├── hud.gd             # v4: English liquid-glass HUD, context button, ATM/inventory panels, FPS
│   ├── minimap.gd         # v4: satellite-style map
│   ├── menu.gd            # v4: loading screen, English home, FPS setting
│   ├── game_state.gd      # v4: wanted stars, bank, gun/ammo, swimming, indoors
│   ├── weather.gd         # v4: English weather names
│   ├── sound_manager.gd   # v4: gunshot, siren, horn, splash, waves, birds
│   ├── player.gd          # v4: swimming
│   ├── npc.gd             # v4: play/sunbathe activities, English lines
│   └── ... (rest as in v3)
└── screenshots/v4_*.png   # v4 tour screenshots (9 views)
```

## Test results (2026-11-27, v4)

- **Godot version:** 4.3.stable.official.77dcf97d8
- **Import:** `godot --headless --import` — **0 errors**.
- **Gameplay self-test (headless, `-- --selftest`):** **ALL PASS (110 checks)**
  (was 64 in v4) — everything v4 checked plus the v4-UI systems: circular
  minimap (SubViewport + orthographic camera), quick menu, phone, bank,
  inventory, 5-weapon system (buy/equip/fire/reload), ATM deposit + history,
  hospital heal, camera modes (on-foot + car), driving-cluster show/hide,
  minimap POIs + world↔map round-trip. Full list:
  `IMPLEMENTATION-REPORT-V4.md`.
  — 22 NPCs, 18 cars, 10 AI cars, 4 traffic lights, bus, 6 apple trees,
  6 missions (total $6950), weather Sunny→Rain→Storm, rain particles,
  apple fall + pickup (+15 Health), car steal (Wanted + driver ejected),
  punch damage + provoke, roof access, marker, full map, save/load,
  **map 4 km, road violations 0, ferris wheel, 5 interiors,
  9 interactables, loading panel, context button, FPS label, ATM panel,
  ATM withdraw, gun purchase, shooting (ammo + wanted + NPC damage),
  swimming in the sea, ferris wheel rotation, interior enter/exit,
  contextual Drive button show/hide, minimap zoom**.
- **Screenshot tour (Xvfb + llvmpipe):** 9 views — loading screen, city
  HUD + satellite minimap, beach + sea, ferris wheel, lake bridge, snow,
  desert, ATM/bank/gun-shop row, glass towers at sunset.
- **Known headless noise:** the dummy renderer prints
  `mesh_get_surface_count` errors (rain particles in the dummy renderer,
  also present in v2/v3 — not a gameplay error), and ALSA errors (no
  sound hardware on this VM). On real hardware with a GPU the game runs
  far faster than the ~1 FPS seen under llvmpipe software rendering.

## What is still code-generated / remaining (honest)

- Phone and inventory are now real UIs (v4-UI): phone tabs for the weapon
  shop, banking, map, missions and info; inventory grid with Buy/Equip/
  Unequip and ammo counts. ATM now supports deposits + history, and the bank
  has a real teller panel.
- Bus stops and waits, NPCs wait — nobody boards the bus yet.
- Helicopter is ambient + wanted-3 patrol, not flyable.
- Roof access is still a teleport (stairs are visual); only one roof.
- Wet-road reflection is faked (darker + shinier), no real SSR/planar
  reflection in the GL Compatibility renderer.
- Only the apple trees sway in storms; the MultiMesh trees/grass do not.
- No Android APK (no Android SDK on this VM) and no Linux export this
  time (by request).
- Mixamo was not attempted (login failed before, no password).
- Full remaining list with screenshot notes: `REMAINING-V4.md`.

## Credits

- Godot Engine 4.3 — https://godotengine.org (MIT)
- Poly Haven (CC0) — https://polyhaven.com — PBR textures
- ambientCG (CC0) — https://ambientcg.com — PBR textures
- Poly Pizza (CC0/CC-BY 3.0) — https://poly.pizza — GLB models
  (CC-BY creators listed in `ASSETS.md`)
- Kenney City Kit (Roads) — https://kenney.nl (CC0)
- Everything else (shaders, scripts, sounds) is code-generated.
