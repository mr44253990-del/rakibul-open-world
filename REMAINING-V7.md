# REMAINING — v7 (reviewed from screenshots/v7_*.png, 2026-11-27)

## Fixed in v7 (verified)
- Touch controls (joystick + Jump/Sprint/Crouch/Punch) visible in all 12
  screenshots — root cause was `emulate_touch_from_mouse=true` making
  the old visibility formula always false.
- No building sinks (self-test `building_sink_violations() == 0`).
- Cars/police upright, GLB cars face travel direction, steering uses
  front wheels; NPC down pose lies on the back.
- Welcome toast says v7; fall-damage toast and Settings button are
  English-only now (game text is English-only).
- Tour no longer kills the player (health + fall tracker reset per stop);
  farm/night shots no longer show "YOU DIED!".
- v6 HUD status bar hidden during the tour (no duplicated "Weather:
  Sunny" overlapping 3D labels in screenshots).

## Still wrong / weak (seen in the v7 screenshots)
- **v7_4 river:** the river is a flat blue strip and a grass hill blocks
  the right half of the frame; the waterfall is not in frame. The river
  needs a viewpoint from the valley floor, not the bank.
- **v7_5 beach:** the camera at (1830,0) is IN the sea — the shot proves
  swimming works ("You are swimming!", Swim button visible) but the beach
  itself (sand, palms, lifeguard tower) is not in frame. A stop at
  x≈1750 looking east would show both sand and sea.
- **v7_6 market:** stale "You are swimming!" toast carries over from the
  beach stop (toasts are not cleared between tour stops). Market stalls
  are plain boxes with umbrella planes — fine low-poly, but sparse.
- **v7_3 mountains:** foreground is bare grass; the snow peaks read as a
  pale band on the horizon, not as mountains. Needs a closer viewpoint
  or taller peaks.
- **v7_1 village / v7_0 city:** large empty flat ground between buildings;
  the city skyline reads as scattered boxes. More mid-distance props and
  street-level detail would help, but that is a bigger art pass.
- **v7_7 bank interior:** flat blue walls, oversized blocky 3D text
  ("BANK (Exit: press F at the door)" clipped at the frame edge). The
  interior is functional (vault, counter, Exit button) but not pretty.
- **v7_8 highway:** a wide dark shadow band crosses the road at noon.
- **Park stop (620,700):** the camera ends up UNDER a big flat surface
  (solid teal above, grey below) — suspected cause is a v7 model's ground
  plane near the park, but the exact model was not identified; the
  workaround is the (700,800) viewpoint used in the final screenshots.
  A v7 model with an oversized ground plane should be found and fixed
  (or its placement zone changed) rather than worked around.

## Carried over from v6 (not fixed in v7)
- Minimap markers still cluster in the city.
- "Weather: Sunny" text is duplicated in normal play (profile panel +
  v6 HUD bar) — only hidden during the tour.
- No Android device to measure real FPS (VM tour runs ~1 FPS under
  llvmpipe software rendering).
- Headless self-test prints ~2000 "Parameter m is null" lines from the
  dummy renderer (pre-existing: 1986 in v6, 2009 in v7) — noise, not a
  game error; import and self-test are clean.

## Honest limits
- Poly Pizza "all models" is impossible: 148 models downloaded of
  thousands (91 MB). 114 distinct models placed; 34 downloaded models
  were not placed (road clearance, zone retries, per-category caps).
- Characters are static Poly Pizza GLB figures (park/market/village);
  the 27 gameplay NPCs still use the existing models/animations.
- No AAA graphics in one session; visuals are still low-poly schematic.
- APK size: debug was 173 MB in v5; v7 sizes are in APK-BUILD.md.
- Release APK signing: the release keystore is generated fresh in CI
  each run and uploaded as an artifact. Future updates MUST reuse the
  same keystore (put it in repo secrets) or Android will treat the app
  as a different app and users cannot update in place.
