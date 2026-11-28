# PLAN-V11 — Cinematic Jungle / Snow / River Look (target: video 2)

> Date: 2026-11-28. Parent watched both videos frame by frame.
> Video 1 = the game's own footage (highway supercar, snow mountain,
> airport plane) — that is the baseline, it already exists.
> Video 2 = the target cinematic look (dense jungle, snow mountains,
> rainbow, river, fog, golden sun, minimap bottom-left, HUD bottom-right).
> This plan maps **every element of video 2** against the current v10 game
> and says exactly what has to change. No code was changed in this task;
> implementation + Godot import / self-test is the next step.
> No GTA logo / name / asset is used. No Mixamo.

## 0. Assets available for this plan

65 new verified glTF 2.0 models in `assets/v11/` (see `ASSETS-V11.md`,
all Kenney CC0, total ~4.6 MB): 16 trees, 15 cars, 8 buildings, 26 props.
Use the v10 pattern everywhere: one merged mesh per model, placed via
**MultiMesh** with scale / rotation / colour variation, never one node per
tree, never trees/grass on roads, in buildings, in water, or on runways
(`scripts/v10_vegetation.gd`, `scripts/terrain_math.gd` zones).

## 1. Element-by-element gap analysis

### 1.1 Dense jungle — BIGGEST GAP

| | |
|---|---|
| **Video 2** | Wall-to-wall jungle: layered canopy, dark undergrowth, hanging moss, bamboo, ferns, fallen logs, mushrooms, mist between trunks. |
| **Current (v10)** | Jungle zone exists (`terrain_math.gd`: `JUNGLE_CENTER (-550,-550)`, radius 400 m) but it is thin: `v10_vegetation.gd _build_jungle_undergrowth()` scatters only bushes + grass tufts on the floor. Trees come from the generic sparse scatter (town/park/hills), not a jungle canopy. No moss, bamboo, logs or mushrooms placed anywhere. |
| **Change** | 1. New `v11_jungle.gd` (or extend `v10_vegetation.gd`): 3 canopy layers in the jungle disc — tall emergents (`trees/thin.glb`, `trees/plateau.glb`, `trees/broadleaf_detailed.glb`), mid canopy (`trees/oak.glb`, `trees/oak_dark.glb` — dark variant for depth), low layer (`trees/cone.glb`, `trees/blocks_fall.glb` as accent). Target density ~3–4× the current jungle tree count, clustered (clumps with clearings) instead of uniform scatter, so the minimap still reads as forest, not noise. 2. Floor layer with the new props: `props/bamboo.glb` (bamboo groves at jungle edge), `props/hanging_moss.glb` (under tall trees), `props/mushroom_red_group.glb`, `props/log_large.glb`, `props/stump_round_detailed.glb`, `props/bush_detailed.glb`, `props/bush_large.glb`, `props/grass_large.glb`. 3. Keep the jungle floor walkable: no collision on scatter props, keep paths/roads clear (reuse `_valid()` clearance). 4. Optional: darken the jungle floor via the terrain shader (existing `shaders/terrain.gdshader`) so light filtering reads as canopy shade. |
| **Priority** | P0 — this is the defining look of video 2. |

### 1.2 Snow mountains — PRESENT BUT BARE

| | |
|---|---|
| **Video 2** | White peaks with snow pines on the slopes, bright snow glare, cold blue shadows. |
| **Current (v10)** | Snow biome exists (`SNOW_CENTER (-820,-820)`, radius 240 m; terrain height + flattening in `terrain_math.gd`). But `v10_vegetation.gd` **deliberately skips trees in snow** ("never in desert/snow (except rocks)") — the peaks are bare rock/white ground only. There is **no snow ground texture** in `assets/textures/` (grass/rock/aerial only). |
| **Change** | 1. Snow pines on the snow rim/slopes (not the peak centre): `trees/pine_tall_a_detailed.glb`, `trees/pine_tall_c_detailed.glb`, `trees/pine_default_a.glb`, `trees/pine_round_a.glb`, `trees/pine_ground_a.glb` (low scrub at the treeline). 2. Snow look without a new texture: white-tint the pine material / use a white `StandardMaterial3D` albedo override on snow-zone instances, or a second terrain-shader snow branch that brightens + desaturates above the snow line. 3. Fetch a real snow PBR texture when Poly Haven is back (API returned HTTP 522 twice — see ASSETS-V11.md §4) and apply it to the snow disc; `assets/v11/textures/` is created and empty for this. 4. Do NOT put palms/broadleaf in snow; keep rocks (`props/rock_tall_a.glb`, `props/stone_large_a.glb`) on the peaks as v10 does. |
| **Priority** | P0 — video 2 opens on snow peaks; video 1 already has a snow mountain, so this is polish, not new terrain. |

### 1.3 Rainbow — MISSING ENTIRELY

| | |
|---|---|
| **Video 2** | Full rainbow arc over the valley after rain, visible against the mist. |
| **Current (v10)** | **Zero matches** for "rainbow" in `scripts/` and `shaders/` — the feature does not exist. Weather (`scripts/weather.gd`) has sunny / cloudy / rain / storm / fog, and rain already dims sky + thickens fog (`day_night.gd`). |
| **Change** | New small system (`scripts/rainbow.gd` or inside `weather.gd`): a curved transparent band mesh (torus segment / custom ribbon with a rainbow gradient shader, `shaders/rainbow.gdshader`, unshaded + transparent, fog-immune) spawned high over the valley **only in the 20–40 s after rain/storm ends while the sun is up** (classic post-rain window), fading in/out. Anchor it over the river valley (river polyline area) so it reads with the water below. Add a self-test: rainbow node exists only in the post-rain window, never at night, never during rain. This is cheap (one mesh, no particles) and safe on mobile. |
| **Priority** | P1 — high visual payoff, small code, but it is new code, not assets. |

### 1.4 River — EXISTS, NEEDS DRESSING

| | |
|---|---|
| **Video 2** | Wide reflective river winding through jungle, banks with grass/flowers, a wooden bridge, still pools with lilies. |
| **Current (v10)** | River exists: polyline `(650,-650) → (300,-680) → (-150,-700)` into the lake (`terrain_math.gd` `RIVER_A/B/C`), `RiverWater` planes with `shaders/water.gdshader` (`world_builder.gd _build_v5_river()`), a waterfall sheet at the mountain foot, and riverbank scatter spots. But there is **no bridge, no boat, no lilies, no bank flowers**. |
| **Change** | 1. Wooden bridge across the river at the narrow point near `(300,-680)`: `props/bridge_wood.glb`, aligned to the river angle, with a short dirt path on both banks. 2. River life: `props/canoe.glb` (moored at the bank + one drifting slowly), `props/lily_large.glb` in the slow pool near the lake end, bank dressing with `props/grass_large.glb`, `props/flower_red/yellow/purple_a.glb`, `props/bush_large.glb`. 3. Waterfall dressing: `props/cliff_waterfall_rock.glb` at the existing waterfall sheet foot + `props/rock_large_a.glb` / `props/rock_small_a.glb` in the riverbed edges (never blocking the channel). 4. Keep the river swimmable — no collision on dressing props in the water. |
| **Priority** | P0 — the river is already there; this is placement work using v11 props. |

### 1.5 Fog / mist — EXISTS, NEEDS LAYERS

| | |
|---|---|
| **Video 2** | Low mist hugging the valley floor and river, soft haze on distant peaks — not uniform grey fog. |
| **Current (v10)** | Uniform distance fog only: `day_night.gd` sets `env.fog_density` 0.0008–0.0018 (night higher), +0.004 in rain, +0.012 in `Fog` weather (`weather.gd` `Game.weather_fog`). No layered mist, no valley fog volumes. |
| **Change** | 1. Add 6–10 large, very transparent white fog quads / soft billboards lying low over the river valley + jungle floor + lake at dawn (a `mist` layer in `day_night.gd` or `weather.gd`), opacity tied to `golden_hour` and `weather_fog` so mist is strongest at sunrise after rain. 2. Keep the existing distance-fog numbers — do not raise global density (it would grey out the whole scene and hurt the golden-hour look). 3. Quality-gate it: mist layer hidden on Low preset (`settings.gd` fog factor), so low-end Android keeps 30 FPS. |
| **Priority** | P1 — sells the cinematic depth; must stay cheap (few transparent quads, no volumetric fog — GL Compatibility renderer has none). |

### 1.6 Golden sun / golden-hour light — EXISTS, NEEDS A SHOWCASE

| | |
|---|---|
| **Video 2** | Low golden sun, warm orange light on tree tops and water, long soft shadows, warm clouds. |
| **Current (v10)** | Golden hour **already implemented**: `day_night.gd golden_hour_factor()` = 1.0 at sun elevation ~0.15, sun colour lerps to `(1.0, 0.5, 0.18)`, ambient warms, clouds warm (`cloud_col` lerp), sunset horizon glow + `sky_energy_multiplier` +0.35. It only happens at ~07:00 / ~18:00 game time, so most play sessions never see it. |
| **Change** | 1. No new lighting code needed. 2. Add a **"Golden Hour" showcase**: a settings / photo-mode option (or a debug tour stop) that locks time to ~17:40 so the target look is one tap away — this is also the screenshot setup for verifying v11. 3. Check the warm light against the new jungle canopy (dense trees + low sun = heavy shadows; shadow distance is 260 m in `day_night.gd` — confirm the jungle at (-550,-550) is inside the shadow camera when the player is there, or the canopy will look flat). |
| **Priority** | P1 — code exists; make it reachable and verify it on the new vegetation. |

### 1.7 Minimap + HUD — EXISTS, LAYOUT DIFFERS FROM VIDEO 2

| | |
|---|---|
| **Video 2** | Minimap bottom-left, HUD buttons bottom-right, clean and minimal. |
| **Current (v10)** | Circular **satellite-style minimap rendered from the real 3D world** (SubViewport + top-down orthographic Camera3D, `scripts/circular_minimap.gd`, ~160–180 dp) sits **top-right** with a Quick Menu button below it; contextual buttons bottom-centre; joystick bottom-left; Jump/Sprint/Crouch bottom-right (v4 UI redesign, verified by the v10 button audit: 69/77 controls OK, 10 fixed). Expanded map is **schematic, not a live satellite render** (known v10 limit). |
| **Change** | 1. **Do not move the minimap** to bottom-left — top-right is the deliberate v4 redesign decision (joystick lives bottom-left); moving it would collide with the joystick and re-open the audit. Note the difference to the user instead. 2. Minimap content upgrade (cheap, high value): the new jungle disc, snow pines, river bridge and rainbow area should appear as POI/zone marks on the expanded map (`scripts/minimap.gd`: add "Jungle", "Snow Peaks", "River Bridge" labels; jungle/snow zone circles already exist in `terrain_math.gd` zone list). 3. Expanded map stays schematic for v11 (live-render expansion is a separate, larger task — see REMAINING-V10.md). 4. New traffic variety on the roads: `cars/sedan.glb`, `cars/sedan_sports.glb`, `cars/suv.glb`, `cars/suv_luxury.glb`, `cars/truck.glb`, `cars/truck_flat.glb`, `cars/van.glb`, `cars/delivery.glb`, `cars/taxi.glb`, `cars/hatchback_sports.glb`, `cars/race.glb` as parked / traffic visuals; `cars/police.glb`, `cars/ambulance.glb`, `cars/firetruck.glb`, `cars/garbage_truck.glb` for services. Note: Kenney cars are single-piece low-poly (wheels part of the mesh) — they suit parked/traffic use; the drivable-car system (`scripts/car.gd`) keeps its own models unless a Kenney car is re-rigged. |
| **Priority** | P2 — HUD is already correct; only map labels + traffic variety. |

### 1.8 City / houses — FILLER FOR EMPTY AREAS

| | |
|---|---|
| **Video 2** | No city in frame — this is a nature shot. Included because v10 still has flat empty areas. |
| **Current (v10)** | City + South Town + suburb exist; v10 filled gaps with vegetation, but flat empty patches remain (REMAINING-V10.md). |
| **Change** | Use `buildings/house_a/b/t.glb` (suburban houses) for village gaps, `buildings/commercial_a/j.glb` + `buildings/skyscraper_a.glb` for the city edge, and `buildings/low_detail_a.glb` / `low_detail_wide_a.glb` as cheap distant-city fillers (they exist precisely for this). Interiors: `props/bench.glb`, `props/table_coffee.glb`, `props/lamp_floor.glb`, `props/potted_plant.glb`, `props/trashcan.glb` for enterable-house dressing (houses are enterable per v4 spec). |
| **Priority** | P2 — not in the video 2 frame, but cheap and closes the "empty areas" complaint. |

## 2. Suggested implementation order

1. **Import + verify** (parent's step): import `assets/v11/`, 0 errors, confirm each model's real height/scale in the editor, set per-model target heights in the vegetation script.
2. **Jungle density** (§1.1) — the headline change; screenshot from inside the jungle at golden hour.
3. **River dressing + bridge** (§1.4) — placement only.
4. **Snow pines** (§1.2) — placement + white tint.
5. **Rainbow** (§1.3) — new small system, post-rain window.
6. **Valley mist** (§1.5) — cheap transparent layer, quality-gated.
7. **Golden-hour showcase + map labels + traffic variety** (§1.6, §1.7).
8. **City filler houses** (§1.8) if time remains.

## 3. Testing checklist (for the implementer)

- [ ] Godot 4.3 import: 0 errors for all 65 v11 GLBs; no missing-texture warnings (Kenney is vertex-coloured).
- [ ] Self-test: vegetation counts increase (jungle trees, snow pines, river props > 0); no road/building/water placement violations (existing `road_violations()` check).
- [ ] Screenshots: (a) inside jungle looking up at canopy, (b) snow peaks with pines, (c) river + bridge at golden hour, (d) rainbow in the post-rain window, (e) mist over the valley at sunrise.
- [ ] Performance: MultiMesh only; mist + rainbow hidden on Low preset; check the tour FPS doesn't drop below the v10 baseline (~1 FPS headless is the VM artefact — judge on device, not here).
- [ ] Minimap: new zone labels visible on the expanded map; circular minimap still shows player direction + route.
- [ ] No regressions: missions, vehicle entry, weapons, ATM/bank, Quick Menu (v10 button audit baseline: 69 OK).

## 4. Risks / open gaps

- **APK size**: +4.6 MB raw is small, but v10 APK is already ~282–284 MB — prune unused old GLBs/textures before the next release build; do not add the unselected Kenney kit contents (535 more GLBs sit in the kit zips, deliberately not copied).
- **Sketchfab / Poly Pizza**: still blocked without tokens (401) — the higher-detail realistic trees/cars from those catalogues (candidate uids in ASSETS-V11.md §1) need a token; Kenney low-poly is the right style match for this game anyway, so this is not blocking v11.
- **Snow texture**: Poly Haven API down (522) — retry later; until then snow is shader/tint only.
- **Rainbow + mist are new code**: keep them tiny and quality-gated; if either hurts FPS on low-end Android, cut mist first (rainbow is one mesh).
- **Quaternius**: only reachable via browser (Google Drive / itch) — optional extra tree variety, not needed for v11.
- **Heights unmeasured**: Kenney model heights were not measured here (Godot was not run per task) — the implementer must set target heights at import; wrong heights are the most likely first-run visual bug.
- **Parallel-stream overlap (noted 2026-11-28 ~05:48, during this task):**
  untracked shader files `shaders/clouds_v11.gdshader`,
  `shaders/flap_v11.gdshader` and `shaders/rainbow_v11.gdshader` appeared
  in the repo while this asset task was running — **I did not create or
  edit them** (a parallel v11 stream owns them; their headers reference
  `sky_v11.gd`, `sky_life_v11.gd`, `rainbow_v11.gd`). The rainbow system
  proposed in §1.3 may therefore already exist: the implementer must check
  those shaders + their driver scripts first and reuse them instead of
  writing a second rainbow. Same for the cloud dome (it overlaps §1.6's
  golden-hour sky work) and the bird/butterfly flap shader.
