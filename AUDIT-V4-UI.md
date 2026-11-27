# Audit — Rakibul Open World v4: Mobile UI Redesign (2026-11-27)

Engine: Godot 4.3.stable, GL Compatibility renderer, `run/main_scene = res://main.tscn`
(only a `Node3D` + `scripts/main.gd`; the whole world/HUD/menu are built in code).
Target: Android, landscape 1280x720 viewport, `emulate_touch_from_mouse=true`.
Autoload: `Game` (`scripts/game_state.gd`). No `.tscn` scenes for HUD/world.

## Inventory (what exists, all code-built)

| Area | File | State |
|---|---|---|
| World | `scripts/world_builder.gd` (1640 lines) | 4 km x 4 km terrain, roads, GLB buildings, MultiMesh trees/grass, beach/sea, ferris wheel, park, bridge, 5 interiors (y=-40), shops row, 3 ATMs, glass towers, bus stop, helicopter |
| Terrain math | `scripts/terrain_math.gd` | `height_at()`, `road_segments()` (single source of truth), `is_clear_of_road()` (9 m), zones, water/sea |
| Player | `scripts/player.gd` (113 lines) | First-person only, WASD+mouse, jump/sprint/crouch/swim, head bob, fall damage. No third-person, no visible body, no weapon mount |
| Cars | `scripts/car.gd` (399 lines) | CharacterBody arcade physics (NOT VehicleBody3D), AI waypoints, brake/reverse lights, tyre tracks, headlights, engine sound. Steering/throttle read keyboard + `Game.joy_vector` only — no dedicated drive touch inputs |
| NPCs | `scripts/npc.gd` | GLB/code bodies, walk/sit/play/sunbathe/police activities, health/provoke. No collision shape on code body (raycast shooting needs a fallback) |
| Missions | `scripts/mission_manager.gd` (6 missions, $6950) | Beacon + target; works, headless self-test passes |
| HUD | `scripts/hud.gd` (837 lines) | See problems below |
| Minimap | `scripts/minimap.gd` (`MapView`, 153 lines) | Drawn 2D satellite-style map (`_draw`), NOT real 3D render; 240x240 rectangular panel, neon purple border |
| Menu | `scripts/menu.gd` | Loading screen, home, pause, settings (quality/volume/sensitivity/day speed/touch/show-FPS) |
| State | `scripts/game_state.gd` | money, health, bank_balance ($500 start), `has_gun` bool + single `ammo` int, wanted 0-3, swimming, indoors, `joy_*` touch flags, `context_pressed`, `look_delta` |
| Sound | `scripts/sound_manager.gd` | All procedural WAV (gunshot, horn, siren, splash, waves, birds, footsteps, engine). No reload/fire-mode sounds |
| Settings | `scripts/settings.gd` | ConfigFile save; `show_fps` defaults **true** (FPS on production HUD) |
| Weather/day-night/traffic | `scripts/weather.gd`, `day_night.gd`, `traffic.gd` | Working; rain particles, traffic lights, AI traffic, police chase, helicopter at wanted 3 |

## Problems found (what this redesign fixes)

1. **HUD clutter (v4):** top-left status panel + separate weather label; top-centre 400 px mission
   banner (previously hid the health bar / clipped the distance at 960 px); top-right 240x240
   rectangular minimap + separate `-`/`+` zoom buttons + 6 permanent right-side buttons
   (Pause/Map/Touch/Settings/Camera/Phone) + bottom-centre Inventory/Map/Phone/Menu bar +
   speedometer + FPS label + gun label + swim hint + toast — the screen edges are all occupied.
2. **Minimap is not real satellite imagery:** `MapView._draw()` paints a procedural
   speckle/zone/road picture. REMAINING-V4.md #1 already flags this: "drawn map, not a
   render-to-texture satellite view". No POI markers for ATM/bank/garage/shop/hospital, no GPS route.
3. **Fake buttons:** "Camera" only shows a toast ("Camera: first-person view") and does nothing;
   "Phone" only shows a toast ("no new messages"); "Touch" toggles controls; "Settings" just
   opens pause. Phone is a toast + context panel, inventory is a one-line text panel
   (REMAINING-V4.md #5). No real phone UI, no inventory grid, no weapon selection.
4. **Weapon system is a boolean:** one gun (`has_gun`, 60 ammo, $300 at the gun shop),
   no 3D model in the player's hand, no aim/reload/recoil/muzzle flash/animation, shooting is
   a cone check for the nearest NPC in front (`Main._do_shoot`), no raycast, no tracer/impact,
   fire only on PC left-click — no mobile FIRE button at all. No weapon assets in the repo
   (no gun/weapon GLB under `assets/`; searched `*gun*/*weapon*/*pistol*` — none).
5. **ATM/bank are withdraw-only:** ATM panel has Withdraw $100/$500 only — no deposit, no
   history. Bank context just re-opens the same ATM panel ("use the ATM") — no bank interior
   banking UI, no teller. No hospital in the world at all.
6. **Driving UI is keyboard-only on mobile:** no steering/gas/brake/reverse/handbrake/horn
   touch controls; the on-foot joystick is reused for steering (imprecise) and Jump/Punch/
   Sprint/Crouch stay visible while driving. Car camera is a single fixed chase camera.
7. **Camera is first-person only:** no third-person / over-shoulder / high-angle mode, no
   camera collision handling, no smooth mode switching.
8. **Touch controls:** joystick is floating but its base is drawn at a fixed spot when idle;
   Jump is a text-only purple circle ("JUMP") — no pictogram; buttons are text-only everywhere
   (no drawn icons). `touch_controls` are hidden on desktop via `emulate_touch_from_mouse`,
   so mobile layout is hard to verify on desktop.
9. **Vegetation collision rules are partially enforced:** grass placement already checks
   `is_clear_of_road(8 m)` and skips city/beach/sea/lake/desert/snow, but there are no
   flowers/bushes/roadside vegetation, no height variety beyond a 0.7–1.6 scale, and no
   vegetation LOD/culling notes. Trees are MultiMesh (good) but grass is a single 2500-instance
   MultiMesh with no distance culling.
10. **Performance risks for Android:** minimap redraws every frame (`queue_redraw` in
    `HUD._process`), full 4 km world + MSAA 2x on High, no UI update throttling, FPS label
    always on by default, rain particles + ferris-wheel per-frame work unthrottled.
11. **Duplicates / dead code:** `hud.gd` `_panel_style()` ignores its `bg`/`border`/`width`
    args (hard-codes colours); `mission_label` is an alias kept "for compatibility";
    `Game.in_car_text` is never read; `world_builder` duplicates road/zone data in the
    minimap; `menu.gd` pause "Settings" label mixes Bengali + English while the game is
    English-only by v4 decision. `Main._update_context` "ferris" context has no action.
12. **No responsive layout:** HUD positions are hard-coded pixel offsets for 1280x720
    (e.g. minimap at `(-252, 12)`, banner `(-220, 10)`); at 960x540 the banner already
    clipped the minimap (fixed by narrowing, not by responsive anchors). No UI scale setting.

## What is preserved (do not rebuild)

World, terrain, roads, missions (6), player physics, car physics (CharacterBody arcade),
NPC/traffic/weather/day-night systems, save/load (ConfigFile), procedural sounds,
existing GLB assets (Poly Pizza / Kenney, CC0/CC-BY, see `ASSETS.md`), self-test
(`-- --selftest`, 64 checks) and tour (`-- --tour`) harnesses. No Linux export
(per user request), no Mixamo login, no GTA logo/name (city stays "Rakibul City").

## Implementation plan (phases 2–16)

- **P2 HUD:** rewrite `scripts/hud.gd` on one dark-glass style (`scripts/ui_theme.gd`):
  top-left avatar+money+health, compact top-centre mission pill (collapsible),
  top-right circular minimap + one Quick Menu button under it, bottom-left joystick,
  bottom-centre context button only, bottom-right Jump/Sprint/Crouch (+ weapon
  controls when armed). FPS moved behind `Settings.show_fps` (default **off**).
  Remove permanent Pause/Map/Phone/Settings/Camera/Touch buttons and the
  bottom-centre bar.
- **P3 Minimap:** new `scripts/circular_minimap.gd` — `SubViewport` (256 px, low-res,
  10 Hz refresh) + top-down orthographic `Camera3D` following the player, rendered
  as `ViewportTexture` in a circular-masked `TextureRect` (shader), plus a transparent
  marker overlay (player arrow, mission diamond, GPS route line, ATM/bank/shop/
  gunshop/hospital/garage POIs, custom marker). Keep `MapView` for the full map.
  Zoom +/−, tap to expand to full map, correct world→map conversion.
- **P4 Touch:** keep floating joystick (multi-touch, 360° analog, `drag_id` per
  finger), add drawn pictogram icons (`scripts/ui_icons.gd` — `_draw`n stick-figure
  jump, sprint, crouch, crosshair, steering) instead of text-only buttons.
  Jump is always present on foot. Look area stays on the right half only.
- **P5 Context:** centralise in `Main._update_context` with priority
  exit > car > ATM > bank > gunshop > shop > house > hospital; HUD shows exactly
  one context button. Add `hospital` context (heal).
- **P6 Driving:** `Game.joy_steer/gas/brake/reverse/handbrake/horn` read by
  `Car._physics_process`; HUD driving cluster (steer ◀ ▶, GAS, BRAKE, REV, handbrake,
  horn, camera, EXIT) replaces on-foot controls; speedometer + fuel + gear + condition.
  Camera modes: chase / driver / top-down, smooth switch.
- **P7 Weapons:** new `scripts/weapon_system.gd` — 5 code-built 3D models
  (Pistol, SMG, Assault Rifle, Shotgun, Sniper) attached to the player camera,
  inventory in `Game` (`weapons` dict: owned/mag/reserve), equip/unequip, aim (FOV
  zoom + crosshair), fire (raycast + cone fallback, recoil, muzzle flash light+quad,
  tracer, impact puff, procedural gunshot/reload sounds), reload, auto-fire for
  SMG/rifle, no fire at 0 ammo. Buy from gun shop / phone shop: money deducted,
  weapon enters inventory, equip shows the real 3D model in hand.
- **P8 ATM & bank:** ATM panel gains Deposit $100/$500 + transaction history
  (`Game.bank_history`); bank interior gets a real banking panel (balance/deposit/
  withdraw/history) via the teller; all transactions update `Game.money` /
  `Game.bank_balance`. New hospital building (heal for $50) + minimap POI.
- **P9 Quick Menu:** one button under the minimap → dark translucent panel:
  Pause/Resume, Full Map, Phone, Inventory, Settings, Camera, Missions, Save Game.
  Closes on outside tap / selection / Close.
- **P10 Vegetation:** `WorldBuilder._build_vegetation_extra()` — flowers (800),
  bushes (300), roadside grass clusters, all gated by `is_clear_of_road()` and
  never inside buildings / on roads / on the mela; MultiMesh, varied heights.
  Plus a real hospital building (see P8).
- **P11 Camera:** `Main` camera modes — First-person / Over-shoulder /
  High-angle (+ car chase/driver/top-down), smooth lerp switching, raycast
  collision clamp so the camera never clips through walls.
- **P12 Phone & inventory:** phone panel (smartphone frame: Shop/weapons,
  Map, Banking, Missions, Info — all wired to real game data); inventory grid
  (weapon slots with ammo, items, equip/unequip).
- **P13 Responsive:** anchors + `Settings.ui_scale` (0.8–1.3) applied to the HUD
  root; minimap diameter responsive (`clamp(viewport*0.22, 140, 190)`); touch
  targets ≥ 56 dp; verified at 1280x720 and 960x540.
- **P14 Performance:** minimap SubViewport 256 px @ 10 Hz, HUD text updates
  throttled to 5 Hz (except speed), grass/trees MultiMesh, Low quality =
  shadows off + minimap 128 px, no per-frame minimap redraw.
- **P15 Visuals:** one glass style everywhere, drawn icons (no emoji in
  production UI), subtle press animations (scale on `button_down`).
- **P16 Testing:** extend the self-test with UI checks (quick menu, phone,
  inventory, weapon buy/equip/fire/reload, ATM deposit, bank, driving cluster,
  camera modes, circular minimap SubViewport) and add a `-- --uitour` mode that
  captures 8 `screenshots/v4ui_*.png` shots under Xvfb. Report all 20 required
  tests in `IMPLEMENTATION-REPORT-V4.md`.
