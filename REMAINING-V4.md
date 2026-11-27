# What is still not perfect in v4 (screenshot review, 2026-11-27)

Self-test: **ALL PASS (64 checks)**. Import: **0 errors**. Tour: 9 screenshots
(`screenshots/v4_0.png`–`v4_8.png`, 960x540, Xvfb + llvmpipe software
rendering at ~1 FPS — the VM has no GPU; on real hardware the game runs
far faster).

## Fixed in this session (after the first screenshot review)

1. **Health bar hidden behind the mission banner** — the banner was too
   wide at 960 px. Banner narrowed to 400 px and moved left; the green
   Health bar is now visible.
2. **Touch controls (joystick / JUMP / PUNCH / SPRINT / CROUCH) showed on
   desktop** — `Main._on_play_requested` / `apply_settings` did not check
   `emulate_touch_from_mouse`. Fixed; touch controls now only appear on
   real touch devices, and the tour hides them.
3. **Toast text crossed the right-side buttons and the speedometer** —
   toast was 800 px wide. Now 440 px, centred, word-wrapped.
4. **Mission distance ("413 m") was cut off by the minimap** — banner
   narrowed/shifted so the distance stays clear of the minimap.
5. **Player spawned in the lake for the bridge shot** — the tour view was
   inside the lake basin (and showed a swim toast). The bridge view is now
   taken from the west bank, facing east across the bridge.
6. **Ferris-wheel shot was too close/low** — camera moved back and pitched
   up; the whole wheel, cabins and sign are visible.
7. **Trees growing on the beach** — scattered trees now skip the
   beach/sea zones (palms are the only beach trees).
8. **Beach was flat at height 0.3 under a highway that crossed the sea**
   — the east-west highway ended at the promenade (x=1600) instead of
   running into the sea, and the beach is now a flat sand plain dropping
   to the sea floor (-4.5 m).
9. **Glass towers were flat coloured slabs** — window bands (box towers)
   and glowing rings (cylinder towers) added.
10. **Bridge/ferris signs were edge-on from the tour camera** — rotated to
    face west (the approach direction).
11. **Shop-row shot was too far to show the ATM context button** — the
    tour now stands next to the ATM so the "ATM (E)" contextual button
    appears.

## Still remaining (for a future session)

1. **Minimap is still a drawn map, not a render-to-texture satellite view.**
   It now looks satellite-style (mottled ground, parks, blocks, sea), but
   the ground detail is procedural speckle, not the real terrain. A true
   top-down render-to-texture minimap is the next step.
2. **Glass towers are still simple boxes/cylinders with bands** — no
   window grids, balconies or rooftop detail; the "Rakibul City" billboard
   is partly hidden behind a tower from some angles.
3. **Rain is visible as particles but has no splashes or ripples** on the
   ground/water; wet-road reflection is still faked (darker + shinier).
4. **Bus NPCs do not board** — the bus stops, NPCs wait, nobody gets on.
5. **Phone is a toast + context panel**, not a full smartphone UI;
   inventory is a simple list, not a grid.
6. **Roof access is still a teleport** (stairs are visual); only one roof.
7. **Only apple trees sway in storms** — MultiMesh trees and grass do not
   (would need a wind shader; performance risk under software rendering).
8. **Helicopter is not flyable** — ambient + wanted-3 patrol only.
9. **Desert dunes look pale/white from some angles** (flattened spheres
   with flat sand colour); real dune shapes would need sculpted meshes.
10. **Snow-road centre line is yellow** (same as city roads) — in snow it
    should be white/blue.
11. **"LAKE BRIDGE" sign is too small to read from the bank** (2 m text at
    230 m); the bridge itself reads clearly. The sign needs to be bigger
    or placed at the bridge entrance.
12. **Mission distance sits tight against the minimap edge at 960 px**
    ("413 m" is readable but touches the minimap border); at 1280 px it
    is clear.
13. **The sea reads as a horizon band from the beach promenade** — the
    water starts ~200 m east of the player spawn; walking closer to the
    shore shows the waves and foam properly.
14. **No Android APK / no Linux export this session** — no Android SDK on
    this VM, and the user explicitly asked for no Linux export this time.
12. **Headless log noise (not a gameplay bug):** the dummy renderer prints
    `mesh_get_surface_count` errors (rain particles, also in v2/v3) and
    ALSA errors (no sound hardware on this VM); ~1000 of the former appear
    at shutdown while freeing meshes. Ignore them in headless runs.
13. **Tour screenshots are 960x540 at ~1 FPS** under llvmpipe. On a real
    GPU the game is much faster; the 1 FPS is a VM limitation, not a game
    bug — but it means screenshot tours take ~4 minutes here.

## Honest limits (unchanged)

No AAA graphics/physics (no ray tracing, SSR or planar reflections in the
GL Compatibility renderer), no facial animation or cutscenes, arcade car
physics (CharacterBody, not VehicleBody3D), no multiplayer, no Mixamo
(login failed before, no password).
