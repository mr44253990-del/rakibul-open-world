# What is still not perfect in v6 (screenshot review, 2026-11-27)

Self-test: **ALL PASS (198 checks)**. Import: **0 errors, 0 script errors**.
Tour: `screenshots/v6_0.png`–`v6_7.png` (1280x720, Xvfb + llvmpipe software
rendering at ~1 FPS — the VM has no GPU; on real hardware the game
runs far faster).

## Fixed in this session (after the first screenshot review)

1. **v6_0 jam was invisible** — the forced-jam cars were braking far
   from the camera. The tour now teleports 3 AI cars onto the avenue
   ahead of the camera; the jam, the honking toast and the HUD
   "JAM AHEAD!" warning are all visible in v6_0.
2. **v6_1 NPC blocked the camera** — Sumi (bus-stop waiter) stood
   right in front of the lens. The camera moved onto the avenue
   (400,288), looking straight at the City Center sign; Sumi is now
   behind the camera.
3. **Road-sign text was invisible** — white Label3D text on white
   boards (SPEED 50, HOSPITAL). Text colour is now picked from the
   board luminance (black on light boards, white on dark) with a
   contrasting outline, and the board was widened (2.2 → 3.8 m) with
   a smaller font so "CITY CENTER" fits on it.
4. **"Weather: Sunny" was clipped under the health bar** (known since
   v4-UI) — the weather label now lives inside the status VBox and
   the panel is taller (96 → 122 px). Fixed.
5. **V6 HUD strip overlapped the minimap zoom buttons** — moved from
   y=150 to y=265 (below the Menu button). Fixed.
6. **v6_2 construction shot was too distant; v6_3 gas-station label
   hid behind the canopy; v6_4 market too far; v6_6 showed trees but
   no animals; v6_7 overpass too far** — cameras moved closer,
   the CONSTRUCTION label lowered to 7 m, the GAS STATION label moved
   to the forecourt at 4 m, and 3 deer are placed in front of the
   wildlife camera. All verified in the final tour.
7. **Stale event banner** — a world event stayed "current" forever,
   so the HUD showed "Event: market_crowd" in later shots. Events
   now expire after 8 s.
8. **Jam warning fired for a single car braking** — `jam_active()`
   now needs 2+ cars braking; a forced jam can be cleared
   (`clear_jam()`), which the tour uses after the jam shot.
9. **Car wheels vanished (script error)** — `Array[float]` ternary
   assignment in `car.gd` failed for every car, so no wheels were
   built. Fixed with explicit appends; 0 script errors since.
10. **Road-sign text was blank on the near side** — the Label3D sat
    at board-local z +0.1, i.e. behind the board for traffic coming
    from -Z, so the board hid it (only text overflowing the board
    edges showed, e.g. "CIT…TER"). The label now uses
    `no_depth_test = true` so it draws on top of its board.
11. **V6 HUD strip cut long status lines off** ("Event: market_c…")
    — the label now wraps to a second line.

## Still remaining (for a future session)

1. **Minimap POI markers cluster** in the top-right of the circular
   minimap (known since v4-UI) — markers for nearby POIs overlap.
   Needs marker decluttering / zoom-dependent filtering.
2. **WANTED stars overlap the mission text** (v6_5) — the red
   "WANTED ★★" label is drawn over the mission banner. Needs its own
   row/position in the HUD.
3. **Toasts linger across tour shots** — e.g. "Traffic jam!" is still
   visible in the road-sign shot and "Police roadblock ahead!" in the
   wildlife shot. Toasts have no per-shot expiry; harmless in play.
4. **Snow zone is still a big flat white plain** from ground level
   (known since v5) — pines and dunes but no drifts/ice details; the
   waterfall is a flat white sheet with no animated falling-water
   shader or mist.
5. **Bank interior walls are flat blue** (known since v5) — no wall
   panels, floor tiles or ceiling detail.
6. **Restaurant / supermarket have exteriors only** — no interiors
   (known since v5).
7. **Headless dummy-renderer noise (pre-existing, not v6):** the
   headless self-test prints ~1700 `ERROR: Parameter "m" is null`
   lines from `mesh_get_surface_count` in the dummy rendering server.
   The same errors (1690) appear on the clean v5 baseline with 0
   script errors and ALL PASS — they come from GLB/mesh handling
   under the headless dummy renderer, not from game code. They do
   not appear in the Xvfb (real GL) tour runs.
8. **Visuals are still low-poly, not AAA** — by design for this
   session: code-built props, Poly Haven PBR textures only, GL
   Compatibility renderer. Real GLB downloads were blocked again
   (Poly Pizza needs an API key, Kenney zip is 403, Mixamo not
   attempted per instructions), so all v6 props/vehicles are
   code-built (see ASSETS.md §10).
9. **Traffic police hand signals are visual only** — Polash waves his
   arm, but cars are released by the traffic lights + TrafficAIv2,
   not by his gestures. True gesture-driven traffic control needs a
   hand-signal → light-state link.
10. **NPC perception has no line-of-sight check** — NPCs/police react
    by distance (gunshot/horn/flee), not by facing or occlusion;
    an NPC can "hear" a gunshot through a building.
11. **Shop buy/sell is limited** — the gun shop and phone shop work,
    but there is no general store where the player buys/sells goods;
    the economy is still ATM/bank + taxi fares + mission money.
12. **No Android APK / GitHub repo** — same as v5: no Android SDK or
    CI run on this VM, `gh` is not logged in. The project stays
    GitHub-ready (`.github/workflows/android-apk.yml`).
13. **Guardrails read as floating white slabs on slopes** (v6_7) —
    they follow `height_at` per segment but the terrain between
    segments slopes, so long rails can hover. Shorter segments or
    terrain-following rails would fix it.
14. **Deer look like plain brown boxes at distance** — code-built
    low-poly animals with no visible legs/antlers from afar (real
    animal GLBs could not be downloaded; see §8).
15. **No Linux export** — by request, same as v4/v5.
