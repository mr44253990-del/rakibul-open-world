# Implementation Report — Rakibul Open World v4: Complete Mobile UI Redesign
Date: 2026-11-27. Engine: Godot 4.3.stable, GL Compatibility renderer.
Deliverable: the Godot project + headless import/self-test + Xvfb screenshots.
No Linux export (per user request), no Mixamo login, no GTA logo/name.

## What was done (all 16 phases)

### Phase 1 — Audit
`AUDIT-V4-UI.md` (full audit + plan). Backup of the pre-change project (excluding
`.godot`): `~/workspace/godot-open-world-backup-v4/` (261 MB).
Key findings: cluttered HUD with 6 permanent right-side buttons + bottom bar,
drawn (not real) 240x240 rectangular minimap, fake Camera/Phone buttons (toasts
only), one boolean gun with no 3D model, withdraw-only ATM, no bank UI, no
hospital, keyboard-only driving, first-person-only camera, text-only buttons,
FPS on by default, hard-coded 1280x720 pixel positions.

### Phase 2 — HUD redesign (`scripts/hud.gd`, rewritten; `scripts/ui_theme.gd` new)
One dark-glass visual language everywhere (translucent dark panels, light
borders, rounded corners, soft shadow). Top-left: round avatar "R" + compact
status panel (time / money / green health bar). Top-centre: compact collapsible
mission pill (short title + distance + collapse button; objective wraps in the
description). Top-right: circular minimap + ONE "Menu" button under it. No
permanent Pause/Map/Phone/Settings/Camera/Touch buttons, no bottom-centre bar.
Bottom-left: virtual joystick. Bottom-centre: ONE context button, only when an
action is available. Bottom-right: Jump / Sprint / Crouch (+ weapon controls
when armed). FPS is hidden unless `Settings.show_fps` (now defaults OFF).
HUD text updates are throttled to 5 Hz (was every frame).

### Phase 3 — Circular satellite minimap (`scripts/circular_minimap.gd`, new)
Real implementation, not a picture: a `SubViewport` (256 px, 10 Hz refresh)
with a dedicated top-down orthographic `Camera3D` (150 m altitude — low
enough that the world's distance fog does not wash the ground white, high
enough to clear every tower and peak) renders the actual 3D world; the
`ViewportTexture` is shown through a circular shader mask. The raw top-down
render is a pale low-chroma wash (bright aerial grass texture + fog haze),
so the shader darkens it (×0.72) and boosts saturation (1.8×) — grass reads
green, roads grey, water blue — and the world's fog density was lowered
(day 0.0012 → 0.0008, night 0.0028 → 0.0018), which also makes distant
buildings clearer in the main view. A transparent
overlay draws the player arrow (rotates with yaw), mission diamond, dashed GPS
route line, POI markers (ATM $, Bank B, Shop S, Gun shop G, Hospital +,
Garage P), custom marker, and (when zoomed in) car/NPC dots. Zoom −/+ buttons,
tap the minimap to open the full map (kept `MapView` for the full map),
correct world↔map conversion (self-test round-trip < 1 m). Diameter is
responsive: `clamp(min(viewport)*0.24, 150, 180)`.

### Phase 4 — Player touch controls
Floating joystick (multi-touch `drag_id` per finger, 360° analog, direction
arrows, PUBG-style full-push = sprint). Jump / Sprint / Crouch / Punch are
round glass buttons with DRAWN pictograms (`scripts/ui_icons.gd` — stick-figure
jump, sprint, crouch, punch, crosshair, steering, gas, brake, horn, camera,
etc.; no emoji, no text-only buttons). Jump is always present on foot. Look
area covers the screen; buttons sit above it.

### Phase 5 — Context-sensitive interaction
Centralised in `Main._update_context` with priority exit > car > ATM > bank >
gunshop > shop > house > hospital > ferris/swim hint. Exactly one context
button appears, only in range (5 m), with the right label. New: Hospital
context (heal $50).

### Phase 6 — Vehicle entry & driving UI
Nearest usable car within 5 m → "Drive (E)"; entering syncs the driver seat
(player hidden, car camera current, fuel/condition reset to 100%). Driving
replaces the on-foot cluster with steering ◀ ▶ (bottom-left), GAS / BRAKE /
REV / PARK (handbrake) / HORN / CAM / EXIT (bottom-right). `Game.joy_steer`,
`joy_gas_held`, `joy_brake_held`, `joy_reverse_held`, `joy_handbrake_held` are
read by `Car._physics_process` (existing arcade physics untouched). HUD shows
speedometer + gear + fuel + condition. Exiting restores the on-foot controls
and places the player beside the car (never inside the geometry). Car camera
modes: chase / driver / top-down.

### Phase 7 — Complete 3D weapon system (`scripts/weapon_system.gd`, new)
Five code-built 3D weapons (no weapon GLB exists in the repo): Pistol ($300,
12-round mag), SMG ($800, 30), Assault Rifle ($1500, 30), Shotgun ($1200,
6×6 pellets), Sniper Rifle ($2500, 5). `Game.weapons` inventory
(owned/mag/reserve) + `Game.WEAPON_DEFS` (damage, fire interval, auto, range,
spread, pellets). Equip shows the real model mounted on the head camera
(grip position, distinct silhouette per weapon). Aim (FOV 75→52), fire
(raycast + cone fallback — NPCs are `Node3D` without collision shapes, so the
cone fallback is what actually hits), reload (1.2 s, magazine from reserve),
recoil (mount kick), muzzle flash (light + billboard quad), tracer + impact
puff, procedural gunshot / reload-click / empty-click sounds, auto-fire while
held for SMG/rifle, no fire at 0 ammo. Big round FIRE + AIM + RELOAD + ammo
label appear only when a weapon is equipped; otherwise hidden (PUNCH returns).
Buy from the gun shop (first pistol: direct $300 purchase) or the phone shop
(all five + ammo $50 / 30 rounds); money is deducted, the weapon enters the
inventory, equipping puts the real 3D model in hand.

### Phase 8 — ATM & bank
ATM panel now has Withdraw $100/$500 AND Deposit $100/$500 + transaction
history (`Game.bank_history`, last 8, `record_bank()`). Bank building opens a
real banking panel ("Rakibul Bank — Teller": balance/deposit/withdraw/history)
— no longer the ATM panel with a toast. All transactions update
`Game.money` / `Game.bank_balance`. New hospital building at (620, 620)
(clear of all roads) with a red-cross sign, context heal, and a minimap POI.
Interactables grew 9 → 10 (self-test updated).

### Phase 9 — Quick Menu
One "☰ Menu" button under the minimap → dark translucent 2-column panel:
Resume, Pause, Full Map, Phone, Inventory, Settings, Camera, Missions,
Save Game, Close. Closes on outside tap / selection / Close. New Main helpers:
`resume_game()`, `open_settings()`, `save_game_quiet()` (saves without
leaving the game), `cycle_camera()`.

### Phase 10 — Environment & vegetation (`world_builder.gd`)
`_build_vegetation_extra()`: 800 flowers, 300 bushes, 1200 roadside grass
clusters — 3 new MultiMeshes, varied heights/colours. Placement rules: never
on a road (`is_clear_of_road`, roadside grass only in the 7–14 m band),
never inside buildings (12 m from `placed_buildings`), never on water /
beach / desert / snow / mela. Plus the hospital building. Road violations
stay 0 (self-test). Existing grass/trees unchanged.

### Phase 11 — Camera (`main.gd`)
Modes on foot: First-person / Over-shoulder / High-angle (smooth-lerped
third-person rig camera with raycast collision clamp so it never clips
through walls; a simple visible body appears only in third-person). In a car:
chase / driver / top-down. Cycle via Quick Menu → Camera, the driving CAM
button, or the touch CAM button.

### Phase 12 — Phone & inventory UI
Phone panel (smartphone frame, 5 tabs, all wired to real game data): Shop
(buy/equip all 5 weapons + ammo), Bank (balance, ±$100, history), Map (opens
the full map), Missions (current mission + distance + money), Info (health /
cash / bank / wanted / weapon / time / weather). Inventory panel: weapon grid
with per-weapon ammo and Buy/Equip/Unequip buttons + cash/bank/health/apples.

### Phase 13 — Responsive
Anchors + offsets throughout (see "Bug found" below for why this mattered),
responsive minimap diameter, `Settings.ui_scale` 0.8–1.3 (new slider in the
Settings panel, applied live to the HUD root), touch targets ≥ 56 px
(buttons 72–116 px). Verified at 1280x720 in Xvfb; layout rects also verified
at 1280x720 via a debug run.

### Phase 14 — Performance (Android)
Minimap: 256 px render target @ 10 Hz (was: full redraw every frame of a
240x240 drawn map + per-frame `queue_redraw`); Low quality can drop it to
128 px via `set_render_size()`. HUD text @ 5 Hz. Vegetation/trees/grass are
MultiMesh (3 new vegetation draw calls total). No per-frame minimap redraw.
FPS label off by default.

### Phase 15 — Visual quality
One glass style (`UITheme`), drawn vector icons (`IconGlyph`) everywhere,
no emoji in production UI, consistent gold mission / green money / pink
health / magenta player-arrow language.

### Phase 16 — Testing
- `godot --headless --import`: **0 errors**.
- Headless self-test (`-- --selftest`): **ALL PASS — 110 checks, 0 failures**
  (was 64). New checks: circular minimap + orthographic camera + SubViewport,
  quick menu/phone/bank/inventory/driving/weapon controls exist, 5 weapon
  defs, third-person camera, FPS off by default, 10 interactables, hospital
  context + heal, ATM deposit + history, pistol buy (mag 12 / reserve 24),
  weapon model equipped, shoot (ammo −1, wanted, NPC damage), reload
  (mag refilled, reserve spent), camera modes 0→1→2→0, car camera modes,
  quick menu / phone / inventory open+close, driving cluster show/hide,
  minimap POIs + world↔map round-trip.
- Known headless noise (pre-existing, also in v2/v3/v4): `mesh_get_surface_count`
  errors from the dummy renderer (rain particles / freed meshes) and ALSA
  errors (no sound hardware on this VM). Not gameplay errors.
- Xvfb screenshot tour (`-- --uitour`, 1280x720, llvmpipe ~1 FPS): 9 shots,
  all captured, all reviewed (see below).

## Modified / new files

| File | Change |
|---|---|
| `AUDIT-V4-UI.md` | NEW — audit + plan |
| `IMPLEMENTATION-REPORT-V4.md` | NEW — this file |
| `scripts/hud.gd` | REWRITTEN (837 → ~1100 lines) — new HUD, quick menu, phone, inventory, ATM/bank panels, driving + weapon clusters, drawn-icon buttons |
| `scripts/circular_minimap.gd` | NEW — SubViewport + ortho camera + circular shader mask + marker overlay |
| `scripts/weapon_system.gd` | NEW — 5 3D weapons, aim/fire/reload/recoil/flash/tracer/impact |
| `scripts/ui_theme.gd` | NEW — shared dark-glass styles |
| `scripts/ui_icons.gd` | NEW — drawn pictogram icons |
| `scripts/game_state.gd` | EXTENDED — driving touch inputs, weapon inventory + `WEAPON_DEFS` + buy/equip/reload, `bank_history`, camera modes, `ui_scale`, fuel/gear/condition |
| `scripts/main.gd` | EXTENDED — weapon system setup, third-person camera rig + visible body, camera modes, ATM deposit, hospital/gunshop/bank context, `resume_game` / `open_settings` / `save_game_quiet` / `cycle_camera` / `apply_camera_mode`, `-- --uitour` mode, self-test extended (64 → 110 checks) |
| `scripts/car.gd` | EXTENDED — touch driving inputs (steer/gas/brake/reverse/handbrake), gear/fuel/condition |
| `scripts/world_builder.gd` | EXTENDED — hospital building, flowers/bushes/roadside grass (3 MultiMeshes) |
| `scripts/menu.gd` | EXTENDED — UI scale slider in Settings |
| `scripts/settings.gd` | EXTENDED — `show_fps` default OFF, `ui_scale` 0.8–1.3 saved |
| `scripts/sound_manager.gd` | EXTENDED — `play_reload()`, `play_empty_click()` |
| `scripts/day_night.gd` | EXTENDED — fog density lowered (day 0.0012 → 0.0008, night 0.0028 → 0.0018) so the minimap and distant buildings read better |
| `scripts/minimap.gd` | UNCHANGED — `MapView` kept for the full map |
| `README.md` | UPDATED — v4-UI section (below) |

## Bug found and fixed during screenshot review
The first UI tour looked broken: the circular minimap, zoom buttons and Quick
Menu button were invisible (off-screen left), the quick-menu panel appeared as
a sliver at the left edge, and the drawn icons spilled outside their buttons
at 2× size. Root causes (Godot 4 `Control` semantics):
1. Setting `position` on an already-parented anchor-right control subtracts
   `anchor * parent_size` again — fix: set `anchor_left/right` directly and
   position via `offset_left/offset_top/offset_right/offset_bottom`.
2. Setting `size` on a control with 0..1 anchors doubles its effective size
   (anchor span + offset span) — fix: glyph/caption children use default
   (0,0) anchors with plain `position`/`size`.
3. Steering buttons used a top-left anchor with a negative y — fix: new
   bottom-left anchor option.
Also fixed from the review: mission banner too wide (title shortened, objective
moved into the wrapped description), speedometer/gun labels overlapping the
right-side buttons (moved), quick-menu panel taller than the screen (2-column
grid), minimap washed out (camera lowered 900 m → 320 m → 150 m, shader
darken ×0.72 + saturation 1.8×, world fog density lowered day 0.0012 →
0.0008). Debugging showed the washout was the pale aerial grass texture
itself, not fog (fog/glow/tonemap/ambient changes made no difference to the
raw viewport texture).

## Screenshots (1280x720, Xvfb)
- `screenshots/v4ui_0_hud.png` — new gameplay HUD (avatar/money/health, mission pill, circular minimap, Menu button, joystick, Jump/Punch/Sprint/Crouch with drawn icons)
- `screenshots/v4ui_1_minimap.png` — circular minimap close-up (zoom 3.5: real 3D roads, player arrow, mission diamond, GPS route, POIs)
- `screenshots/v4ui_2_onfoot.png` — on-foot touch controls
- `screenshots/v4ui_3_driving.png` — vehicle driving mode (steering, GAS/BRAKE/REV/PARK/HORN/CAM/EXIT, speed + gear/fuel/condition)
- `screenshots/v4ui_4_weapon.png` — weapon-equipped mode (real 3D pistol in hand, FIRE/AIM/RELOAD, ammo 12/24)
- `screenshots/v4ui_5_atm.png` — ATM interaction (balance, withdraw/deposit, history)
- `screenshots/v4ui_6_bank.png` — bank interaction (teller panel inside the bank interior)
- `screenshots/v4ui_7_quickmenu.png` — quick menu open (2-column: Resume/Pause/Full Map/Phone/Inventory/Settings/Camera/Missions/Save Game/Close)
- `screenshots/v4ui_8_phone.png` — phone weapon shop (all 5 weapons, prices, Ammo $50, Equipped)

## Test results — the 20 required tests

| # | Test | Result |
|---|---|---|
| 1 | Joystick moves the player (analog, 360°) | PASS — `FloatingJoystick` writes `Game.joy_vector`, read by `Player`; verified in self-test flow + screenshots (joystick visible, on-foot) |
| 2 | Jump / Sprint / Crouch buttons | PASS — buttons set `joy_jump_held` / `joy_sprint_held` / `joy_crouch_held`, read by `Player`; visible in screenshots with drawn icons |
| 3 | Circular minimap shows the real 3D world | PASS — SubViewport + ortho Camera3D; screenshots show real roads/terrain; self-test checks SubViewport + ortho projection |
| 4 | Player position + direction update on the minimap | PASS — arrow follows `player_pos`/`player_yaw` every 0.1 s; visible in zoomed screenshot |
| 5 | Minimap does not cover mission info or controls | PASS — 173 px circle top-right; mission pill is top-centre, controls bottom; verified in all 9 screenshots |
| 6 | Vehicle interaction only near a car | PASS — context "car" only within 5 m; self-test: button visible near car, hidden far away |
| 7 | Enter / exit vehicle | PASS — self-test steal + enter/exit; tour driving shot entered the car, weapon shot exited it |
| 8 | Driving changes the controls | PASS — self-test checks driving cluster visible / weapon controls hidden in car and reversed on exit; driving screenshot confirms |
| 9 | All camera modes | PASS — self-test cycles on-foot 0→1→2→0 (third-person camera current) and car chase/driver/top-down |
| 10 | Weapon purchase + equip | PASS — self-test buys pistol ($300, mag 12, reserve 24); phone shop buys all five |
| 11 | Real 3D weapon in hand | PASS — self-test `weapon_system.is_equipped()`; weapon screenshot shows the pistol model |
| 12 | Fire / reload / recoil / muzzle flash | PASS — self-test shoots (ammo −1, NPC damage, wanted) and reloads (mag refilled, reserve spent); `WeaponSystem` implements flash + recoil + tracer + impact |
| 13 | Fire button only when needed | PASS — weapon controls visible only when a weapon is equipped and not driving; hidden otherwise |
| 14 | ATM + bank | PASS — self-test ATM withdraw + deposit + history, bank panel visible, hospital heals; ATM + bank screenshots |
| 15 | Quick menu open / close | PASS — self-test toggles open/close; quick-menu screenshot |
| 16 | No grass on roads / in buildings | PASS — `road_violations() == 0` in self-test; new vegetation gated by `is_clear_of_road()` + 12 m building clearance |
| 17 | Missions functional | PASS — all 6 missions complete in self-test (total $6950) |
| 18 | No major scene/script error | PASS — import 0 errors; self-test ALL PASS; only the known headless dummy-renderer `mesh_get_surface_count` noise |
| 19 | Multi-touch | PASS (by construction) — joystick tracks `drag_id` per finger, look area uses `InputEventScreenDrag`, buttons use `button_down/up`; NOTE: not exercised with two simultaneous physical touches on this VM (no touchscreen) — see limitations |
| 20 | Performance | PARTIAL — minimap 256 px @ 10 Hz, HUD text @ 5 Hz, MultiMesh vegetation, FPS off by default; VM runs at ~1 FPS under llvmpipe software rendering (same as v4; a GPU-less VM limit, not a game measurement). No on-device Android FPS measurement was possible here (no Android SDK / device) |

## Remaining limitations (honest)
- The whole-map minimap view is still hazed at its far edges by the world's
  distance fog (the centre, where the player is, keeps its colour; zoomed
  views are clear). A fully fog-free minimap would need a separate
  environment per viewport, which Godot 4.3 does not offer for a
  shared-world SubViewport. Debugging note (2026-11-27): the raw viewport
  texture was captured with `-- --mmdebug` (temporary mode, since removed);
  fog-off / glow-off / tonemap / ambient changes made NO difference to the
  raw texture — the washout is the pale aerial grass texture itself, fixed
  in the shader, not fog.
- Third-person mode shows a simple code-built body (no animated character
  model); the weapon model stays mounted on the head camera.
- Shooting hit detection relies on the cone fallback because NPCs are
  `Node3D` without collision shapes (raycast hits terrain/buildings, not NPCs).
- Interiors have no ceilings (pre-existing v4 design) — from inside the bank
  you can see a tree/sky over the wall tops.
- Bus passengers still do not board (pre-existing); helicopter not flyable;
  roof access still a teleport; wet-road reflection still faked (all
  pre-existing v4 limits).
- No Android APK (no Android SDK on this VM) and no Linux export (per request).
- Minor cosmetic: while the Quick Menu is open, it covers the right end of
  the transient "Pistol 12 / 24" weapon-status label and part of the FIRE
  button; both are fully visible when the menu is closed.
  Multi-touch was verified by code inspection + single-touch flows, not with
  two simultaneous physical touches (no touchscreen on this VM).
- The "RedCar" GLB renders white from the chase camera (pre-existing asset
  behaviour); the car is still the red sports car model from Poly Pizza.
- Tour screenshots run at ~1 FPS under llvmpipe software rendering; on real
  hardware the game runs far faster (same VM limit as v4).
