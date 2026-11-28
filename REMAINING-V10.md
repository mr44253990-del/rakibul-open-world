# REMAINING — v10 (2026-11-28)

Honest list of what is NOT done / known limits after the v10 update
(airport + island + plane, skybox, smart satellite map, button audit).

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
