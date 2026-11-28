# REMAINING — v10 (2026-11-28)

Honest list of what is NOT done / known limits after the v10 update
(airport + island + plane, skybox, smart satellite map, button audit).

## Tour-9 screenshot findings (fixed in code, re-tour running)
- **Tour pitch sign was inverted** — first tour run: step 1 (island, pitch
  +18) looked UP at the sky, steps 2–3 (plane/night, pitch −35) looked
  DOWN at the ground. Positive pitch = look UP in this game. Fixed in
  `main.gd`: island −12, plane +35, night sky +35. Second tour verified:
  night sky (v10_3) now shows thousands of stars + Milky Way band;
  island runway (v10_1) shows palms + lighthouse + "Island Airport (E)".
- **Expanded-map bug — ROOT CAUSE FOUND (fixed, verified by tour):**
  `FullMap` stayed at size (0, 0) forever. `[MAPDBG] show_map size=(0, 0)
  vp=(1280, 720) map_view pos=(60, 90) size=(0, 0)` proved it. Cause:
  `set_anchors_preset(PRESET_FULL_RECT)` with the default
  `keep_offsets=true` froze the rect at the 0x0 size the Control has when
  it is created under the CanvasLayer `ui_root`. Fix in `hud.gd`:
  `set_anchors_preset(PRESET_FULL_RECT, false)` in `_ready` (and for the
  dim rect), plus `_layout()` now forces `size = get_viewport_rect().size`
  every pass. Re-tour confirmed: `size=(1280, 720)`, map_view 600×600,
  and v10_4 shows the full map with title, mission card, POI labels,
  compass, scale bar and side buttons. This was a real gameplay bug
  (tap the Map button → the expanded map never rendered), not a tour
  artifact. The 2.5 s capture delay for the map step (tour timing at
  ~1 FPS) stays as well.
- **Minimap floated on top of the expanded map** — the circular minimap,
  its zoom buttons and the Menu button are added to `ui_root` after
  `full_map`, so they rendered bright over the dimmed map (tour v10_4:
  the minimap covered the "N ↑" compass and the Layers button). Fix:
  `FullMap.on_visibility_changed` callback hides the minimap cluster
  while the map is open and restores it on close (all show/hide paths
  go through `show_map()`/`hide_map()`). Final tour verifies.
- **Expanded map is schematic, not a live satellite render** — the
  circular minimap renders the real 3D world (SubViewport top-down
  camera), but the expanded `MapView` draws a stylised zone diagram
  (coloured zone circles + straight road lines + POI labels). It looks
  clean and is fully labelled, but it is not a satellite photo of the
  3D world. Making the expanded map use the minimap's SubViewport
  texture is a future change.
- **Beach tour stop put the player in the water** — (1850,300) is past
  the shoreline (sea starts x=1780); v10_7 showed the player swimming
  with no dock in frame. Moved to (1795,300) — still in the shallows
  (the swimming flag is computed every frame from terrain height vs
  water level, so the "You are swimming!" toast proved the feet were
  wet). Moved again to (1770,300) on dry sand; final tour verifies.
  The swimming system itself worked (toast + Swim button appeared).
- **River tour stop faced away from the river** — (300,-740) yaw 0 looked
  north; the river runs (650,-650)→(300,-680)→(-150,-700), i.e. behind
  the camera. Fixed: (300,-730) yaw 180.
- **Plane not clearly visible in the tour shot** — v10_2 (sky, pitch +35)
  shows blue sky + clouds but no airliner; there is an unexplained dark
  blurred blob in the upper sky. The flight system itself passes its
  self-test (plane flies the island↔main loop at 200 m, engine sound
  distance-attenuated), so this is likely a framing/timing miss (the
  plane was elsewhere in its loop when the shot was taken), but the blob
  needs a closer look before claiming the flyover is verified. In the
  final tour the same shot again showed sky + clouds with no plane in
  frame (the blob was not in this run's shot).
- **Expanded-map label overlaps** — in the final v10_4, several labels
  still collide near the dense city centre ("2 places" / "×2" / "×3"
  cluster badges, "Farmland" over "FARM", "RAKIBUL INTERNATIONAL
  AIRPORT" over the "South Town" circle). Cosmetic; clustering is
  distance-based only.
- **Expanded-map label overlaps** — in the final v10_4, several labels
  still collide near the dense city centre ("2 places" / "×2" / "×3"
  cluster badges, "Farmland" over "FARM", "RAKIBUL INTERNATIONAL
  AIRPORT" over the "South Town" circle). Cosmetic; clustering is
  distance-based only.
- **Xvfb died in a runtime restart** (2026-11-28 ~03:10) — the second tour
  run was killed with it and a re-run segfaulted with "X11 Display is not
  available". Xvfb :99 was restarted manually before the current re-tour.

## Not done
- **No real Poly Pizza plane GLB** — the Poly Pizza API key is not stored
  anywhere (API returns 401 without it), so both planes are procedural
  low-poly code-built models. If the key is supplied again, a real GLB
  airliner can replace the procedural one (see `plane_system.gd` header).
- **Ferry boat GLB forward direction not verified visually** — headless
  screenshots cannot show it clearly; if the boat sails backwards,
  rotate the model `PI` in `_build_ferry()`.
- **No real Android device test** — no FPS measured on a real phone
  (VM tour runs ~1 FPS under llvmpipe software rendering); touch
  tap-to-mark and multitouch were verified only in code + headless tests.
- **AAA visuals not reached** — planes/interiors are low-poly code-built;
  the reference night-city facade detail (lit windows, neon) is not built;
  no volumetric fog / god-rays in GL Compatibility renderer.
- **Building facades, floating statue leg, "CITY PARK" text, car models,
  minimap colours** — listed in IMAGE-ANALYSIS-V10.md as out of scope
  for Stream B; still open.
- **Road graph still has 9 disconnected components** (v8, unchanged).
- **Minimap marker clustering is distance-based only** — POIs far apart
  on the zoomed-out map can still look crowded in the dense city.
- **Island is outside the 4 km map** (x = 2600, HALF = 2000) — the
  minimap only shows it at the east edge / when panned; the world map
  itself is still 4 km. A future version could extend the map bounds.
- **Release keystore is generated fresh every CI run** (not a repo
  secret) — future updates may not install over this build.
- **APK keeps growing** (v9: 277/276 MB → v10: see APK-BUILD.md) —
  assets dominate the size; unused GLB/texture pruning is still pending.

## Fixed in v10 (from the button audit)
- Weather label duplicated (reparent bug) — fixed, exactly 1 label.
- Gun/ammo duplicate labels — gun_label hidden, ammo_label is the source.
- Touch controls below 44 px — minimap zoom 40→48 px, mission collapse
  28→44 px.
- Ferris Wheel button did nothing — now a real ride (Cabin0).
- Swim button did nothing (`pass`) — now shows swimming instructions
  (swimming itself is automatic in water).
- Bank withdraw/deposit popped the ATM panel over the Bank panel —
  now only refreshes the open panel's text.
- Resume button called toggle_pause() — if the game was NOT paused it
  would PAUSE it; now calls resume_game() (no-op unless paused).
- v6 HUD strip "Weather: Sunny" duplicated the status panel — the
  "Weather:" prefix was removed (weather name stays, self-tests pass).

## Still cosmetic (from the audit, not fixed)
- REV button reuses the GAS glyph; context labels say "(E)/(F)" on
  touch devices; "Close (Esc)" label on the map; mission banner can
  overlap the status panel on screens ≤ 900 px wide.
