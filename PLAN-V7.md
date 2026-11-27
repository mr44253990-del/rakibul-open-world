# PLAN-V7 — Poly Pizza assets, correct placement, physics, control fix, debug+release APK

Date: 2026-11-27. Godot 4.3. Existing project, no rebuild. No Linux export.

## 1. Poly Pizza — what is there, what to download
- Poly Pizza has thousands of models; literally "all" cannot be downloaded
  (GBs, hours, and the game could never load them). Plan: best/needed models
  per category, target **120+ new models** (see ASSETS-V7.md for the manifest).
- Categories: house, building, tree, pine, palm, grass, flower, bush, rock,
  car, truck, bus, bicycle, motorcycle, police, character, person, animal,
  dog, cat, deer, shop, bank, hospital, bench, lamp, sign, trash, fence,
  bridge, boat, umbrella, table, chair, fruit, apple, mango, tractor, crane,
  market, fountain, lifeguard, surfboard.
- API: base https://api.poly.pizza/v1.1, header `x-auth-token`,
  `GET /v1.1/search/<keyword>` then GLB URL from the model JSON.
  Only CC0/CC-BY models; CC-BY creators credited in ASSETS-V7.md.
  Files: `assets/poly_pizza_v7/<category>/<name>.glb`.

## 2. Where each asset goes (placement rules)
- Houses: residential zones (city blocks, village ring, suburb, South Town).
- Shops/bank/hospital/police station: commercial district / city centre.
- Trees: jungle, park, forest, wilderness, beach palms — NEVER on roads
  (TerrainMath.is_clear_of_road >= 9 m, self-test asserts 0 violations).
- Grass/flowers/bushes: fields, parks, jungle floor — never through roads.
- Bicycle: park / roadside. Trash bins: roadside / market. Benches: park / beach.
- Same tree model reused in many places (MultiMesh / instancing).
- Boats: lake / sea shore. Bridge: river crossing. Umbrellas: beach / market.

## 3. Why buildings sank (root cause)
- `_place_glb_building()` sampled terrain height only at the building CENTRE.
  On a slope the terrain under one corner can be metres higher, so the
  opposite corner sinks below ground (and the collision box, built from the
  centre height, floats/sinks with it).
- Fix (v7): `ground_height_for footprint` = max of height_at() sampled at
  centre + 4 corners of the footprint, minus a 0.15 m sink-in. Applied to
  GLB buildings, filler buildings and glass towers. Self-test asserts:
  no building base below terrain at any corner.

## 4. Why cars / police looked upside-down (root cause)
- Cars: GLB car models face +Z in some files and -Z in others; headlights
  and the chase camera assume +Z is forward. A backwards-facing GLB looks
  like it drives in reverse ("ulta-palta"). NPC down-pose rotates
  model_root 80 deg on X (intentional "knocked down"), and if an NPC is
  knocked down repeatedly it spends a lot of time lying flat — read by the
  user as "police upside down".
- Fix (v7): `Car` measures the GLB AABB after normalize: if the model is
  longer behind the origin than ahead, flip it 180 deg on Y so the long
  end is the front; verify with a front-view screenshot. NPC down-pose
  changed to a gentler fall (rotation.x = -70 deg, i.e. lying on the back
  with the head up-slope) and down-time shortened; police NPCs get a
  distinct uniform so they are recognisable upright. Self-test asserts:
  all cars rotation.x/z == 0, all NPC model_root rotation.x in [0, 90].

## 5. Why the touch controls were hidden (root cause — found in audit)
- `project.godot` sets `input_devices/pointing/emulate_touch_from_mouse=true`.
- HUD/Main visibility formula was:
  `visible = Settings.touch_visible AND is_touchscreen_available()
  AND NOT emulate_touch`.
  Because emulate_touch is always true in this project, the last term is
  always false → touch controls were ALWAYS hidden, on every device.
- Fix (v7): central rule `Settings.should_show_touch()`:
  - mode "always" → show; "hide" → hide;
  - mode "auto" (default) → show when a touchscreen exists OR touch
    emulation is on (desktop testing / Android emulator).
  Applied in hud.gd, main.gd (apply_settings + state updates). New setting
  "Show Touch Controls: Always / Auto / Hide" in Settings UI + ConfigFile.
  Self-test + screenshots assert the joystick is visible.

## 6. Physics (only where it belongs)
- Trash / bottles / bins: RigidBody3D — knocked aside / roll when the
  player walks into them or a car passes (impulse on body_entered).
- Falling leaves: GPUParticles3D under hero trees + slow-spinning leaf
  meshes that fall and fade on the ground (wind shader sway).
- Cars: existing arcade CharacterBody3D physics kept; add flip recovery
  (if up-vector deviates > 60 deg for 1 s, ease back upright).
- NPCs/props: StaticBody3D collision where needed; no walking through walls.
- Water/swim, doors: existing systems preserved.

## 7. More vegetation & 3D
- More trees/grass/flowers/bushes everywhere, none on roads/buildings.
  Same tree reused many places (MultiMesh).

## 8. APK — debug + release
- Workflow `.github/workflows/android-apk.yml` updated to build BOTH
  debug APK and release APK in one run (two artifacts).
- Release: keystore generated in CI with keytool (no repo secret exists);
  the generated keystore is uploaded as a separate artifact so future
  updates can be signed with the same key. Keystore is NEVER committed.
- Build triggered, `gh run watch` until done, max 3 retries on error.
- Both APKs downloaded with `gh run download` and verified locally.

## 9. Status (updated 2026-11-27, in progress)
- [ ] Poly Pizza downloads (target 120+) — download subagent running; confirmed the search JSON already carries a `Download` GLB URL per model, so no extra detail calls are needed
- [x] Placement / building-sink fix — `_ground_height()` (max of centre + 4 corners, −0.15 m) in `world_builder.gd`; self-test `building_sink_violations() == 0`
- [x] Car/police orientation fix — `car.gd`: GLB models flipped `rotation.y = PI`, lights/cab/seat moved to the correct (−Z front) side, `front_wheels` now `pos.z < 0`; `npc.gd`: down pose `rotation.x = −80°` (lying on back, face up)
- [x] Touch controls visible — root cause: `emulate_touch_from_mouse=true` made the old `touch_visible AND is_touchscreen_available() AND NOT emulate_touch` formula always false. Fixed with `Settings.touch_mode` (Auto/Always/Hide) + `Settings.should_show_touch()`; used in `hud.gd`, `main.gd` (incl. tours) and a Settings button in `menu.gd`
- [x] Trash + leaves physics — `scripts/v7_physics.gd`: 24 RigidBody3D trash items (proximity impulse), 6 GPU leaf emitters + 14 fluttering leaf planes, 900 extra grass/flower/bush instances; hooked into `WorldBuilder.build()`
- [x] More vegetation — via `v7_physics.gd` MultiMesh (900 instances, road/water/city filtered)
- [ ] Self-test ALL PASS, 12+ screenshots — v7 checks added to `main.gd` self-test stage 0; `--tour7` mode added (12 stops: city, village, jungle, mountains, river, beach, market, bank, highway, park, farm, night)
- [ ] Debug + release APK built — workflow update pending (after screenshots pass)
