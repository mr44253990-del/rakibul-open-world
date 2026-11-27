# V8 Stream A — Controls: landscape + split touch zones + car interior cameras

Branch: `v8-controls`. Scope: `project.godot`, `export_presets.cfg`,
`scripts/hud.gd`, `scripts/player.gd` (camera), `scripts/car.gd` (interior),
new `scripts/touch_zones.gd` + `scripts/vehicle_interior.gd`.
No other `.gd` file was edited. No Linux export, no Mixamo, no GTA logo/name.

## 1. Landscape mode
- `project.godot`: `window/handheld/orientation=1` (Portrait) → `0` (Landscape).
  PC viewport stays 1280x720.
- `export_presets.cfg`: **no change needed.** The Android preset has no
  orientation key in Godot 4.3 — verified from the binary: the APK manifest's
  `android:screenOrientation` comes from `display/window/handheld/orientation`
  in `project.godot`. The preset's `display/window_size=1280x720` is already
  landscape.

## 2. Split-screen touch (`scripts/touch_zones.gd`, `scripts/hud.gd`)
- New `TouchZones` control (full-rect, `MOUSE_FILTER_PASS`, first child of
  `touch_controls`, i.e. below the joystick and all buttons):
  - **Left half** (`x < 50%` of viewport) = virtual joystick (movement).
  - **Right half** = camera drag (yaw/pitch, `0.0045 * Settings.mouse_sensitivity`).
  - **Multitouch**: joystick finger and camera finger are tracked by separate
    touch indices; one touch can never be both, and releasing one never
    cancels the other.
  - **Buttons never rotate the camera**: buttons sit above TouchZones and
    consume their touches; minimap / Quick Menu / context button / mission
    banner / status panel rects are also excluded (the touch falls through
    to the control underneath). The minimap tap now also accepts
    `InputEventScreenTouch` (it previously only handled mouse clicks).
  - On foot the drag calls `Player.apply_touch_look()` (new in `player.gd`;
    captured-mouse look uses the same path, WASD unchanged). While driving
    it calls `Car.apply_look_delta()` on the driven car.
  - While driving the joystick is hidden, so a left-half touch does not
    drive it (steer buttons own that half).
  - The old `LookArea` is removed; `FloatingJoystick` no longer consumes
    GUI input itself (now `MOUSE_FILTER_IGNORE` + `touch_begin/drag/end`
    API driven by TouchZones). This also fixes the old bug where the
    full-rect joystick (STOP) swallowed every touch, including minimap taps.
  - Settings touch mode Auto/Always/Hide (`Settings.should_show_touch()`,
    v7) is preserved untouched; hiding the controls resets in-flight touches.
- Verified live: joystick finger index 0 + camera finger index 1 at once,
  `joy_vector=(0.707, -0.707)`, player yaw −135° → −109.2°, clean release
  (`joy=-1, cam=-1, joy_vector=(0,0)`).
- Xvfb note: `Input.parse_input_event` screen touches do **not** reach GUI
  controls while the mouse is captured on desktop, so the verification
  driver also calls `TouchZones._gui_input` directly (that is the code
  under test). On a real Android device touches arrive via the OS pipeline.

## 3. Car interior (`scripts/vehicle_interior.gd`, `scripts/car.gd`)
- New `VehicleInterior` node attached inside every `Car` by `car.gd`:
  dashboard + instrument cluster with glowing dials, steering wheel
  (torus + spoke, spins with `steer_angle`), driver + passenger seats,
  gear stick, rear-view mirror. Right-hand drive (driver seat x=+0.55).
- If the car's GLB already has interior meshes (descendant named
  *seat*/*dash*/*interior*/*steering*/*cockpit*/*driver*), only the wheel
  + head anchor are added — no duplication.
- **Fitted to the real GLB roof**: the roof height is measured with
  `GlbUtil.measure_aabb_collect()` (sports car roof ≈ 1.35 m →
  `cabin_top=1.30`); seat / dashboard / wheel are lowered and the seated
  driver figure is shrunk so nothing pokes through the roof in
  third-person view (first version did poke through; fixed and re-shot).
- **Seated driver**: a code-built mannequin in a seated pose (torso, head,
  thighs, shins, arms reaching the wheel), visible only while the car is
  driven, hidden when parked. The first-person player rig itself is still
  hidden by Main while driving, so the mannequin is what you see from
  outside; in first-person interior mode its head is hidden so the camera
  (at the head position) does not clip it.
- **Camera modes** (CAM button / `cycle_camera()` in Main, unchanged):
  `Game.car_camera_mode` 0 = third-person chase `(0, 3.4, 7.5)`, 1 =
  first-person interior at the driver head `(0.55, ~1.13, 0.35)` with
  dashboard + steering visible, 2 = high-angle `(0, 16, 6)`. `Car` enforces
  the pose every physics frame while driving, so Main's one-shot pose can
  never drift. Chase + high-angle are raycast-clamped in front of
  obstacles (self + hidden player excluded); the interior camera is never
  clamped. In-car drag orbits the camera in place (yaw ±1.2 rad,
  pitch −0.45..+0.6 rad); offsets reset on mode change.

## 4. Tests
- `godot --headless --import` in an isolated worktree: exit 0,
  **0 SCRIPT ERRORs** (my files; the main tree currently has a parse error
  in Stream B's `scripts/v8_vegetation.gd:154`, unrelated).
- Existing `-- --selftest`: **ALL PASS (212 checks)**, exit 0 — no regression.
- New v8 checks (29): `TouchZones.selftest_checks(hud)` +
  `VehicleInterior.selftest_checks(car)` — **29/29 PASS**, headless and
  under Xvfb. They live in the two new scripts as callable checks because
  `main.gd` (where `_run_selftest` lives) is outside this stream's file
  ownership; wiring them into `-- --selftest` needs a `main.gd` edit by the
  orchestrator / owning stream (one-line-per-check call sites exist in the
  check functions' doc comments).
- Headless note: the headless viewport is 64x64 and the minimap covers
  most of it, so the multitouch check picks its test points by scanning
  for the first non-excluded point (`_pick_test_point`).

## 5. Screenshots (`screenshots/v8_controls_*.png`, 1280x720, Xvfb/llvmpipe)
- `0_landscape_hud` — landscape HUD, joystick bottom-left, buttons right.
- `1_split_touch` — joystick displaced up-right + view rotated at once.
- `2_interior_first_person` — driver head view: wheel, dials, dashboard.
- `3_car_third_person` — chase view, parked car, 0 km/h.
- `4_car_high_angle` — top-down view.

## 6. What did NOT happen / honest limits
- The v8 checks are **not** wired into `main.gd -- --selftest` (see §4).
- The interior is low-poly code-built, not a real modelled cabin; the
  dashboard reads as a large black slab and the mirror floats without a
  windshield frame. On code-built (non-GLB) cars the cabin is roomier
  than the GLB fit; on tall vehicles (bus/truck/van) the interior uses
  the tall defaults, not a measured roof.
- The seated driver is a mannequin, not the player's own rig; it has no
  steering animation beyond the wheel spin and no leg animation.
- Two Xvfb runs were OOM-killed (exit 137) while another stream's Godot
  run held ~2 GB at the same time; the final run completed cleanly once
  that run had finished. No real Android device was available, so the
  touch zones are verified with synthetic touches, not a finger.
- `Game.look_delta` (old LookArea path) is now unwritten; Main still
  consumes it (harmless no-op, always ~0).

## 7. Branch incident (for the orchestrator)
While this stream worked, another stream checked out branch `v8-graphics`
in the shared tree. This stream's `git commit --amend` briefly landed on
that branch; it was immediately undone with `git reset --soft 3d5e4b9`
(Stream D's original commit, verified byte-identical via reflog), and
later commits to `v8-controls` were made with plumbing (`read-tree` +
`commit-tree` + `update-ref`) without checking out any branch, so no
other stream's uncommitted work was touched. Recommendation: one branch
checkout per worktree, or coordinate checkouts.
