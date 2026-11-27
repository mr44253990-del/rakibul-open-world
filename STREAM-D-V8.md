# Stream D — v8 Graphics / Performance / Animation (Phase 5+7+8)

Owner files only: `scripts/settings.gd`, `scripts/world_streaming.gd`,
`scripts/animation_state.gd`, `scripts/object_pool.gd`, `scripts/weather.gd`,
`scripts/day_night.gd`. No other `.gd` file was edited. No Mixamo, no GTA
logo/name, no Linux export.

## 1. Graphics presets — what each preset actually changes

`Settings.PRESETS` grew from 10 to 18 fields per preset. Every field is a
real runtime lever (nothing is label-only):

| Lever | Low | Medium | High | Ultra |
|---|---|---|---|---|
| Resolution scale (bilinear upscale) | 0.6 | 0.8 | 1.0 | 1.0 |
| Shadows | off | on, ortho, 260 m | on, PSSM-2, 500 m | on, PSSM-4, 800 m |
| View distance / camera far | 1000 m | 1500 m | 2500 m | 3500 m |
| Grass density (visible instances) | 25% | 60% | 100% | 100% |
| Vegetation distance (MultiMesh cull) | 600 m | 1000 m | 1600 m | 2500 m |
| MSAA | off | off | 2x | 4x |
| Texture filter | nearest mipmaps | linear mipmaps | anisotropic | anisotropic |
| Reflections | off | sky | sky + SSR flag | sky + SSR flag |
| Ambient occlusion flag | off | off | on | on |
| Glow | off | 0.35 | 0.5 | 0.65 |
| Fog | off | 1.0x | 1.1x | 1.25x |
| Cloud density | 50% | 75% | 100% | 100% |
| NPC density (AI sleep distance) | 50% / 315 m | 75% / 382 m | 100% / 450 m | 100% / 450 m |
| Object density (detail LOD radius) | 50% | 75% | 100% | 100% |
| Streaming radius | 400 m | 600 m | 800 m | 1000 m |
| FPS limit | 30 | 60 | 60 | uncapped |

How it applies: `Settings.apply_preset()` applies the global levers
immediately (`apply_rendering_now()`: VSync, `Engine.max_fps`, MSAA +
bilinear scale on the root viewport). `Settings.apply_quality()` (already
called by `Main.apply_settings()` at boot and when leaving the Settings
screen) applies the scene levers: sun shadow mode/distance/opacity,
glow/fog/reflections, camera far, grass `visible_instance_count` +
`visibility_range_end`, texture filtering (bounded 20 000-node scan,
only materials that differ). So a preset change in the Settings menu
takes effect on Back — no restart. `Settings.validate_presets()`
checks all 4 presets (field count, ranges, monotonic far/resolution,
live apply) and is exercised by the headless validation run.

Notes / honest limits:
- Shadow map *size* cannot be set at runtime in Godot 4.3 (no
  `RenderingServer.directional_shadow_size_set`); quality is driven by
  split mode (ortho / PSSM-2 / PSSM-4) + max distance + opacity instead.
- SSR/SSAO flags are Forward+ only; setting them is harmless in the GL
  Compatibility renderer used on Android.
- NPC density never hides or removes NPCs (all 27 are needed by
  missions); it only shortens the distance at which their AI sleeps.

## 2. Streaming / LOD / pooling

`world_streaming.gd` (v8):
- Radii come from the preset: `streaming_radius` (Settings),
  `detail_radius()` = radius × (0.4 + 0.3 × object_density),
  `ai_sleep_radius()` = 180 + 270 × npc_density.
- Hysteresis: a loaded chunk unloads only past load radius + 100 m, so
  boundary chunks never flicker.
- Two-tier LOD: mid-range loaded chunks show base nodes only; detail
  nodes (registered via `register_node_detailed(..., detail=true)`)
  hide beyond the detail radius. `detail_nodes_hidden` is counted.
- Throttled re-evaluation: at most every 0.25 s and only after the
  player moved > 20 m (was: every frame).
- Distance-based AI sleep: `update_ai_sleep(nodes, player_pos)` turns
  `_process`/`_physics_process` off past the sleep radius (visibility
  untouched — a sleeping animal is still drawn if its chunk is loaded).
  `sleeps_at()` is the pure query version.
- Proof counters: `loaded_chunks` / 64, `peak_loaded_chunks`,
  `visible_nodes` / `hidden_nodes`, `sleeping_ai`,
  `loaded_fraction()`, `status_text()` / `log_status()` (logged every
  10 s). `self_check()` validates chunk total, radii ordering,
  loaded + unloaded == registered chunks, peak ≤ total.
- `apply_from_settings()` re-syncs radii after a preset change.

`object_pool.gd` (v8):
- **Bug fix:** `release()` turned `_process` off but `obtain()` never
  turned it back on — reused nodes stayed frozen. `obtain()` now
  restores `_process`/`_physics_process` and unfreezes `RigidBody3D`.
- `register_factory()` + `prewarm()` (fill a kind up front: grass /
  leaves / trash / smoke), `obtain_at()` (obtain + place),
  per-kind cap `max_per_kind` (default 64; surplus releases are freed,
  not hoarded), active tracking (`active_count()`, `total_active()`,
  `release_all()`, `trim()`, `stats()`), freed-node skipping in
  `obtain()`, `self_check()` round-trip test.
- No caller was changed (other streams own the callers); the pool API
  is ready for grass/leaf/trash pooling by whoever wires it.

## 3. Character animation fixes

`animation_state.gd` (v8, still 27 states):
- **Jump vs fall:** old code requested `"fall"` for every airborne
  frame, so `"jump"` was unreachable. Now vertical velocity (optional
  parameter; air time when the caller does not pass it) picks jump
  (rising / first 0.18 s) vs fall; landings after > 0.3 s airborne go
  through `"land"` (0.28 s hold) instead of snapping to idle/walk.
- **Action lock:** punch/kick/block/dodge/hit/knockback/get_up etc.
  used to be overwritten on the next frame by `update_locomotion`.
  They now lock locomotion for their duration (`ACTION_DURATIONS`);
  `"death"` locks until an explicit `get_up`; `"sit"` holds until an
  explicit request.
- **Speed bands** now match the real player (walk 5.0, crouch 2.25,
  sprint 9.0 m/s): idle < 0.4, walk < 5.5, run 5.5–8, sprint ≥ 8.
- **Transition table** (`TRANSITIONS`): implausible moves are counted
  in `illegal_transitions` + `last_illegal` and warned, never blocked
  (a bad call cannot freeze gameplay).
- `"attack"` accepted as an alias of `"punch"`; `"get-up"` → `"get_up"`.
- New helpers: `tick(delta)`, `update_turn(delta, yaw_rate, speed,
  grounded)`, `expected_speed()`, `speed_matches_state()`
  (anti-slide check), `self_check()` / `validate()`.

## 4. Weather / lighting

- `weather.gd`: rain amount fades toward its target instead of popping;
  particle counts scale with preset (Low 0.5×, Medium 0.75×, High 1×,
  Ultra 1.25×; heavy rain 2400 base); thunderstorm lightning builds a
  `lightning_flash` 0..1 value (random flash every 4–9 s, fast decay);
  `cloud_density` follows the preset; `self_check()` round-trips
  Heavy Rain → Fog → Thunderstorm → Sunny and restores the prior weather.
  Rain fades to amount 1 (not 0 — GPUParticles3D rejects amount < 1)
  while `emitting=false` hides it.
- `day_night.gd`: `golden_hour_factor(time_hour)` (pure, tested:
  > 0 at 07:00 and 18:00, 0 at noon/midnight) drives the warm sun
  colour and a warm ambient tint; fog density is multiplied by the
  preset `fog_density_factor`; clouds beyond the preset density are
  hidden (`_apply_cloud_density()`); lightning flash from the sibling
  `Weather` node boosts ambient energy with a cool tint; `self_check()`
  validates golden-hour windows, fog factor, cloud count/visibility.

## 5. Self-test checks (to wire into main.gd — NOT done here)

`main.gd` is owned by the orchestrator / another stream, so the new
checks were added as callable validators instead of editing it. Wire
these `_check` lines into `_run_selftest` stage 0 (near the existing
preset/streaming/anim checks):

```gdscript
var pv := Settings.validate_presets()
_check("v8 presets validate", bool(pv["ok"]))
Settings.apply_preset(3)
_check("v8 ultra applies msaa 4", Settings.msaa_level == 4)
_check("v8 ultra applies veg distance 2500", Settings.vegetation_distance == 2500.0)
_check("v8 ultra shadow splits 4", Settings.shadow_splits == 4)
Settings.apply_preset(0)
_check("v8 low applies shadows off", Settings.shadow_quality == 0)
_check("v8 low applies grass 0.25", Settings.grass_density == 0.25)
_check("v8 low applies msaa 0", Settings.msaa_level == 0)
Settings.apply_preset(1)
_check("v8 streaming self-check", bool(streaming.self_check()["ok"]))
_check("v8 streaming loaded within total", streaming.loaded_chunks <= 64)
_check("v8 streaming detail radius <= stream radius", streaming.detail_radius() <= streaming.streaming_radius)
_check("v8 streaming ai sleep radius > 0", streaming.ai_sleep_radius() > 0.0)
_check("v8 anim states 27", AnimationStateMachine.STATES.size() == 27)
_check("v8 anim validate", bool(AnimationStateMachine.validate()["ok"]))
_check("v8 anim attack alias is punch", String(AnimationStateMachine.ALIASES.get("attack", "")) == "punch")
_check("v8 pool self-check", bool(pool.self_check()["ok"]))
_check("v8 weather self-check", bool(weather.self_check()["ok"]))
_check("v8 daynight self-check", bool(day_night.self_check()["ok"]))
_check("v8 golden hour at sunset", DayNight.golden_hour_factor(18.0) > 0.0)
```

Headless validation (script in `~/.cache/v8d/validate.gd`, run with
`godot --headless --path . -s`): presets validate, all 4 presets apply,
animation walk/sprint/jump/fall/land/punch-lock/death/get_up/attack-alias
transitions, pool round-trip, streaming city↔valley flip + AI sleep,
golden-hour factors — see the run log in the final report. (The run
shared the VM with other streams' Godot processes; see limits.)

## 6. Screenshots (verified by viewing)

` screenshots/v8_graphics_*.png` (1280×720, Xvfb/llvmpipe) — all 4
captured by a throwaway SceneTree driver (`~/.cache/v8d/shot_driver.gd`,
not in the repo) that boots `main.tscn`, calls `_on_play_requested(false)`,
freezes `Settings.day_speed = 0`, and uses the same city viewpoint
`(400, 0, 320)`, yaw 180°, pitch −2° for every shot:

- `v8_graphics_ultra_day.png` — Ultra, 12:00, Sunny: bright, fog haze
  on the horizon, soft shadows, lighter road.
- `v8_graphics_low_day.png` — Low, 12:00, Sunny: same viewpoint —
  visibly darker/saturated, no fog haze, crunchier textures (nearest
  mipmaps + 0.6 resolution scale), darker road. The ULTRA vs LOW
  difference is real and visible.
- `v8_graphics_night.png` — Ultra, 23:00: dark sky, stars, moonlit road.
- `v8_graphics_sunset.png` — Ultra, 18:00: purple-orange horizon
  gradient (golden hour), stars appearing.

In-game self-checks printed by the same driver run — all ok:
daynight `{"ok": true}`, weather `{"ok": true}`, golden-hour factors
07:00 = 0.456 / 12:00 = 0 / 18:00 = 0.25 / 00:00 = 0, streaming
`{"ok": true}`, pool `{"ok": true}`, animation `{"ok": true}`.
Headless validation (`~/.cache/v8d/validate.gd`) also passed: presets
validate, all 4 presets apply, animation walk/sprint/jump/fall/land/
punch-lock/death/get_up/attack-alias, pool round-trip, streaming
city↔valley flip + AI sleep 1 of 2. (DayNight/Weather static calls
cannot run in a `-s` harness — autoload `Game` does not resolve there;
they were verified in-game instead, see above.)
VM FPS is llvmpipe ~1 FPS under Xvfb — a VM rendering limit, not a
game measurement; no real Android FPS is claimed.

## 7. What was NOT done / limits

- `main.gd` self-test `_check` lines are **not** wired in (file owned
  outside this stream) — the validators exist and the exact lines are
  in section 5 above.
- Other streams' in-progress files have parse errors at the time of
  this work (`scripts/hud.gd`, `scripts/touch_zones.gd`,
  `scripts/v8_vegetation.gd` — "Cannot infer the type of car/zone").
  They are NOT Stream D files and were left untouched; they block the
  full game boot / self-test / screenshots until their owners fix them.
  `godot --headless --import` shows 0 errors in the 6 Stream D files.
- No new GLB assets, no NPC hiding for density (by design — missions),
  no object-density hiding of placed props (density drives LOD radii,
  not removal).
- VM FPS is llvmpipe ~1 FPS under Xvfb — that is a VM rendering limit,
  not a game measurement; no real Android FPS is claimed.
