# What is still not perfect in v5 (screenshot review, 2026-11-27)

Self-test: **ALL PASS (141 checks)**. Import: **0 errors**. Tour:
`screenshots/v5_0.png`–`v5_7.png` (1280x720, Xvfb + llvmpipe software
rendering at ~1 FPS — the VM has no GPU; on real hardware the game
runs far faster).

## Fixed in this session (after the first screenshot review)

1. **v5_0 vista was a flat white snow plain** — the camera stood in the
   snow zone at (-900,-900). Retaken from the main-peak slope
   (720,-580), yaw 162°, looking over the city.
2. **v5_2 bank shot showed only the bank panel** — the panel covered
   the 3D interior and the camera faced the back wall. The tour now
   keeps the panel closed and turns the player to face the counter/
   vault (-Z).
3. **v5_3 was inside the snow-cap cone** — the peak snow caps were
   radius 90 m, height 18 m, sitting at terrain+6, so the player stood
   inside a white cone. Caps shrunk to radius 42 m / height 10 m at
   terrain+8 (they now sit on the peak top only). Shot retaken from
   the river bank facing the waterfall.
4. **v5_4 village shot faced an empty field** — yaw was 0° (-Z) while
   the village centre is +Z from the camera. Fixed to yaw 180°.
5. **v5_7 South Town shot was too distant** — camera stood on the town
   road looking down it. Moved between the buildings (1080,1120),
   yaw 30°, facing town hall/market.
6. **Welcome toast still said "v4!"** — now "Welcome to Rakibul Open
   World v5!".
9. **The river did not actually flow from the mountain** — the peak
   gaussian was added after the river carve, burying the channel and
   its water planes under ~40 m of rock, and the waterfall sheet stood
   on a slope with no water at its base (foam buried). Fixed: the
   river is re-carved AFTER the peaks in `TerrainMath.height_at()`,
   the waterfall moved to the gorge mouth (520,-665) with foam at its
   base, and the tour shot (v5_3) now shows the river + waterfall in
   the gorge. Self-test re-run after the fix: still ALL PASS.
10. **VAULT label overlapped the big "BANK (Exit...)" sign** — moved
    onto the vault door (y 2.0, z -4.3); now readable in v5_2.
7. **Diagonal roads rendered axis-aligned (v4 bug)** — fixed in v5
   (rotated boxes); verified in the highway shot (v5_5) and the
   mountain road.
8. **Road violation found by the self-test** — a dead tree sat exactly
   on the hidden-valley access road end (-1600,-1600). Moved to
   (-1650,-1550); self-test road violations back to 0.

## Still remaining (for a future session)

1. **Minimap POI markers cluster** in the top-right of the circular
   minimap (known since v4-UI) — markers for nearby POIs overlap.
   Needs marker decluttering / zoom-dependent filtering.
2. **"Weather: Sunny" text is clipped** under the health bar (known
   since v4-UI) — the status panel is too short for the weather line.
3. **Snow zone is still a big flat white plain** from ground level —
   the snow biome has pines and dunes but no drifts/ice details.
   (The waterfall itself is now visible in v5_3, but it is a flat
   white sheet — no animated falling-water shader or mist.)
4. **Bank interior walls are flat blue** (tint colour) — no wall
   panels, floor tiles or ceiling detail; the vault/counter read
   well, the room shell does not.
5. **Restaurant / supermarket have exteriors only** — no interiors
   (bank was the upgraded interior this session).
6. **Wildlife models are code-built**, not real GLBs (Poly Pizza API
   needs a key; Kenney direct zip is 403). Animals read as low-poly
   shapes; deer antlers/bird wings/fish tails are the only
   species-specific features.
7. **No wind-responsive vegetation** — MultiMesh trees/grass do not
   sway (needs a wind shader; performance risk under software
   rendering).
8. **No new vehicle types** (motorcycle/bicycle/emergency) and no new
   real vehicle GLBs — download blocked (see ASSETS.md §9).
9. **NPCs have no full day-night routine** — waypoint/stand/sit/phone/
   play activities only; no per-NPC schedule.
10. **Rain has no splashes/ripples** (v4 issue, unchanged) — puddles
    now appear, but no splash particles on the ground/water.
11. **Bus NPCs still do not board** (v4 issue, unchanged).
12. **Minimap is render-to-texture (v4-UI) but the drawn zone overlay
    for the new districts is a flat tint** — the satellite view shows
    the real world; the zone labels come from `TerrainMath.zones()`.
13. **No Android APK / no GitHub repo this session** — `gh` is not
    logged in (no token), no Android SDK on this VM. Workflow +
    preset + README instructions are ready (see FEATURE-LIST-V5.md).
14. **Headless log noise (not a gameplay bug):** the dummy renderer
    prints `mesh_get_surface_count` errors at shutdown and ALSA
    errors (no sound hardware on this VM). Ignore in headless runs.
15. **Tour screenshots are 1280x720 at ~1 FPS** under llvmpipe. On a
    real GPU the game is much faster; the 1 FPS is a VM limitation.

## Honest limits (unchanged)

No AAA graphics/physics (no ray tracing, SSR or planar reflections in
the GL Compatibility renderer), no facial animation or cutscenes,
arcade car physics (CharacterBody, not VehicleBody3D), no
multiplayer, no Mixamo (not attempted per instructions), no
"RAKIB" hoodie text on the player body (first-person; the
third-person placeholder body is a plain blue torso).
