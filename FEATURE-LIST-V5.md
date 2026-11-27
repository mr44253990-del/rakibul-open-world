# Feature List — v5 (2026-11-27)

Complete open-world map expansion & realistic world development.
Engine: Godot 4.3, GL Compatibility. No Linux export (per user request).
No GitHub repo created (see "GitHub / APK" below — `gh` is not logged
in and no token exists; do not claim otherwise).

## DONE (implemented + self-tested)

### Map expansion (Phase 2)
- South Town (second town, 1100,1100): town hall, market, hotel, houses
- Suburb (-200,1100): detached GLB houses with garden gaps
- Industrial zone (1150,-1150): warehouse, factory, depot, 2 silos
- Farmland (-1150,150): 3 crop plots, 400 crop instances, farmhouse GLB, red barn, fences
- Hidden Valley (-1600,-1600): dead trees, stump, explorer NPC
- Third peak (1500,1500) + snow caps on two peaks + rocky cliffs
- River (peak → lake) + waterfall + foam; new zones in minimap list
- New roads: town grid, suburb streets, farm dirt roads, industrial
  roads, valley access road, river bridge, highway spurs
- **Bug fix:** diagonal roads now rotate to their true direction
  (v4 rendered them axis-aligned)

### Vegetation & nature (Phase 3)
- 900 tall grass, 300 ferns, 120 mushrooms, 260 rocks (MultiMesh)
- Dead/fall trees + stumps in valley/jungle; all placements pass
  road-clearance check (self-test: 0 violations)

### Roads (Phase 4)
- Roundabout at city centre (400,400) with palm island
- Highway direction signs, bank parking lot with bay lines
- Rain puddles (appear in rain) + wet-road darkening

### City & buildings (Phase 5)
- 15+ new district buildings with collision, roofs, lit windows, signs
- Restaurant + supermarket commercial strip

### Bank & interiors (Phase 6)
- Bank exterior: glass canopy, 2 security cameras, parking, 2nd ATM area
- Bank interior (index 2): vault room + VAULT sign, glass partition,
  teller counter, 3 waiting chairs, emissive computer screen
- Bank-guard NPC (Rashed) at the door

### Character animation (Phase 7)
- `AnimationStateMachine` (27 states, 0.18 s blends, anti-slide speed
  bands) wired into `Player`; GLB animations still used when present
  (NPCs). No new rigged/animated GLB could be downloaded (see below).

### Smart NPC & AI (Phase 8)
- 3 new NPCs: farmer Belal (farm), explorer Shanto (valley),
  guard Rashed (bank) — total 25 NPCs. Existing waypoint/avoid/
  react/umbrella systems preserved.

### Wildlife (Phase 9)
- 62 animals, 12 species: deer 6, rabbit 8, dog 4, cat 3, cow 4,
  goat 4, sheep 4, chicken 6, bird 10, fish 8, boar 3, fox 2
- States: graze/walk/sleep/flee; birds circle + flap; fish swim in
  the lake; distance-based AI (far animals idle)
- Code-built low-poly models (no animal GLB downloadable — see below)

### Vehicles & traffic (Phase 10)
- Preserved v4 system (18 cars, 10 AI traffic, bus, police chase).
  No new vehicle models added (no GLB downloadable).

### Mountains / terrain / water (Phase 11)
- River channel carved in terrain, waterfall, snow caps, cliffs,
  third peak, valley floor flattening

### Graphics system (Phase 12)
- Presets Low/Medium/High/**Ultra** (0–3) with per-preset resolution
  scale, shadow quality, view distance (1000–3500 m), grass density,
  reflection, AO, VSync, FPS limit, streaming radius
- Settings UI: Ultra option + device-recommended preset hint +
  streaming-radius note; `Settings.recommend_preset()` heuristic
  (RAM + CPU cores)

### World streaming & memory (Phase 13)
- `WorldStreaming`: 8×8 = 64 chunks of 500 m; distance-based
  load/unload of discrete nodes (wildlife), configurable radius
  (400/600/800/1000 m by preset); terrain/roads/water/buildings
  never hidden; MultiMesh vegetation deliberately not chunked by
  node position (its node sits at origin — chunking it would hide
  whole forests at once)

### Weather & day-night (Phase 14)
- 7 states: Sunny, Cloudy, Rain, **Heavy Rain, Fog, Thunderstorm**,
  Storm; heavy rain = 2400 particles; fog raises fog density;
  puddles + wet roads appear in rain

### Interactivity & audio (Phase 15)
- Preserved: enterable buildings, shop/ATM/bank, vehicle entry,
  collectibles, missions. New: bank vault interior, farm/valley
  exploration. No new audio files (procedural sounds preserved);
  spatial 3D audio for new content not added (see Partial).

## PARTIAL
- NPC daily routines: existing waypoint/stand/sit/phone/play
  activities only; no full day-night schedule per NPC.
- Traffic: existing lane-following + signals; no new vehicle types
  (motorcycle/bicycle/emergency) — no GLB models available.
- Restaurant/supermarket: exteriors only, no interiors (bank was
  the upgraded interior; adding 2 more interiors was cut for time).
- Animal models: code-built, not real GLBs (download blocked).
- Minimap: v4-UI SubViewport minimap already renders the real world;
  new zones added to the zone list (drawn layer), not re-rendered.
- Wind-responsive vegetation: not implemented (would need a wind
  shader on MultiMesh; noted in REMAINING-V5.md).
- Sounds: no new ambient tracks (forest/birds/water spatial audio
  not added as files); existing procedural sounds kept.

## NOT DONE (and why)
- **GitHub repo creation:** `gh auth status` = "not logged in"; no
  token/credential exists and the task forbids asking for one.
  Repo NOT created; project is GitHub-ready instead (see below).
- **Android APK:** no Android SDK/export templates on this VM and no
  CI run (no repo). Workflow file provided; APK must be built by
  GitHub Actions after the user creates the repo + adds secrets.
- **New real GLB assets (animals, vehicles, Kenney Nature Kit):**
  Poly Pizza API needs an API key; Kenney direct zip = 403
  (donation/session flow); guessed GitHub release URL = 404.
  Only in-project GLBs + code models used. Download links are
  documented in ASSETS.md for a manual/browser download later.
- **AAA graphics:** not possible in one session / GL Compatibility
  renderer (see README honest note).
- **Multiplayer, flyable helicopter, bus boarding:** unchanged from v4.

## GitHub / APK (prepared, not executed)
- `.gitignore` (`.godot/`, `exports/`, backups, `*.pck`, `*.x86_64`)
- `README.md` — build + APK instructions, secrets needed
- `.github/workflows/android-apk.yml` — Godot 4.3 export via
  barichello/godot-ci, Android arm64 release build, texture
  compression, debug APK without keystore / signed release with
  secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`,
  `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`)
- Local `git init` + first commit: attempted in this session
  (see report for result)
- APK size techniques (README): ETC2/ASTC texture compression,
  arm64 only, strip debug symbols, exclude unused resources,
  `export_filter` per preset.

## Tests
- `godot --headless --import`: 0 script errors
- `-- --selftest`: **ALL PASS — 141 checks** (includes v5: zones,
  districts, bank vault, wildlife 62/12 species, streaming
  load/unload, presets Ultra/Low, Heavy Rain/Fog/Thunderstorm,
  road violations 0, 25 NPCs, anim states)
- Tour: `screenshots/v5_0.png`–`v5_7.png` (Xvfb, 1280×720)
