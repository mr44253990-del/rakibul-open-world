# Image Analysis — v5 (English)

Reference images analysed for v5 (2026-11-27):
- `~/workspace/user/files/1000110526_2_c7ih.png` — "Next-Gen Open World" collage (7 panels + feature strip)
- `~/workspace/user/files/1000110521_3_me9z.png` — 6 gameplay panels (RAKIB hoodie, missions, driving, weapons, ATM/bank, world vista)

Note: both images are AI-generated mock-ups / concept art, not screenshots
of a real build. They set the *target look*; v5 implements the systems
behind them in Godot 4.3 (GL Compatibility), not the photorealism.

## Image 1 — Next-Gen Open World collage

### Panel 1 — Massive Open World
Hillside viewpoint over a coastal city: dense skyline, bay, bridges,
helicopter, player in a "KING" hoodie, circular minimap top-left, 5 wanted
stars + $00024870 top-right, joystick bottom-left, run/car buttons right.
- v4 had: 4 km map, city, beach, helicopter, minimap, wanted stars.
- v4 lacked: a real vista viewpoint, mountain-to-city-to-sea continuity,
  a second town, farmland/industrial districts filling the empty
  in-between land.
- v5 change: South Town, suburb, farm, industrial zone, hidden valley,
  third peak, river + waterfall; tour shot v5_0 is taken from the
  north-west hills looking over the whole world.

### Panel 2 — Realistic City & Traffic
Palm-lined multi-lane avenue, glass towers, billboards ("DREAM BIG"),
red sports car, bus, pedestrians on sidewalks, traffic.
- v4 had: avenues, glass towers, bus, traffic cars, pedestrians.
- v4 lacked: billboards with varied ads, a roundabout, highway direction
  signs, parking lots, commercial variety (restaurant/supermarket).
- v5 change: roundabout at (400,400), highway signs, bank parking lot,
  restaurant + supermarket buildings, more traffic variety stays
  (existing 10 AI cars + bus).

### Panel 3 — Realistic Bank (Glass Interior)
Exterior: modern glass bank with big BANK sign, palms, plaza.
Interior: floor-to-ceiling glass, reception/counters, queues of customers,
staff behind counters, polished floor.
- v4 had: a bank box with a glass front, a plain interior (table/chairs/
  shelf), ATM menu.
- v4 lacked: glass canopy, security cameras, vault, glass partition,
  proper teller counter, waiting chairs, computer screens, guard.
- v5 change: glass canopy + 2 exterior cameras + bank parking; interior
  upgraded with vault room ("VAULT" sign), glass partition, teller
  counter, 3 waiting chairs, emissive computer screen; a bank-guard NPC
  (Rashed) stands at the door.

### Panel 4 — Nature, Wildlife & Mountains
Snow peaks, waterfall into a lake, pine forest, deer (stag + fawn),
birds, flowers, rocks.
- v4 had: mountain peaks, lake, jungle, snow zone, apple trees.
- v4 lacked: any wildlife at all, any river, any waterfall, snow-capped
  peaks, rocks/boulders as a system.
- v5 change: river carved from the main peak to the lake + waterfall
  sheet + foam; snow caps on two peaks; rocky cliffs; 62 animals in
  12 species (deer, rabbit, dog, cat, cow, goat, sheep, chicken, bird,
  fish, boar, fox) with graze/walk/sleep/flee behaviour.

### Panel 5 — Village & Rural Area
Dirt road, small houses, market stall with fruit, rickshaw, villagers,
city skyline in the distance.
- v4 had: village zone + dirt roads + mela market street.
- v4 lacked: a working farm (fields/crops/barn/fences), farm animals,
  a farmer NPC.
- v5 change: farmland district with 3 crop plots + 400 crop instances,
  farmhouse GLB, red barn, fence posts, cows/goats/sheep/chickens,
  farmer NPC (Belal) walking the fields.

### Panel 6 — Advanced Roads & Highway
Multi-lane highway, overpass bridge, green direction signs
("City Center ↑ / Airport → / Beach →"), bus + cars, lane markings.
- v4 had: highways, lake bridge, lane markings, bus.
- v4 lacked: direction signs, roundabout, highway spurs to new
  districts, diagonal-road rendering (diagonal road boxes were
  rendered axis-aligned — a real bug).
- v5 change: diagonal roads now rotate to their true direction;
  green highway signs; highway spur to South Town + industrial spur;
  roundabout; parking.

### Panel 7 — Dense Forest & Grasslands
Tall grass, flowers, ferns, dense trees, tiger, god-rays.
- v4 had: jungle (900 oaks), grass/flower/bush MultiMesh.
- v4 lacked: tall grass, ferns, mushrooms, rocks, fallen/dead trees
  as a nature system; no wild animals.
- v5 change: 900 tall-grass + 300 fern + 120 mushroom instances,
  260 rocks, dead/fall trees + stumps in the valley/jungle, boar + fox.

### Feature strip (bottom of image 1)
Smart AI (NPC & Animals) — v5: wildlife AI + 3 new NPC roles.
Dynamic Weather (Day-Night Cycle) — v5: Heavy Rain, Fog, Thunderstorm
added (7 states), puddles + wet roads on rain, fog density in DayNight.
Graphics Settings (Low to Ultra) — v5: Ultra preset + resolution
scale / shadow / view distance / grass density / reflection / AO /
VSync / FPS limit + device-based recommendation in Settings UI.
World Streaming (Load & Unload) — v5: 8x8 chunk grid (64 chunks),
distance-based load/unload of discrete nodes, configurable radius.
Vehicles & Traffic (Cars, Bikes, Bus) — v4 system kept; v5 adds no new
vehicle models (no new GLB could be downloaded this session).
Shops & Interactions (Enter & Buy) — v5: bank interior upgraded,
restaurant/supermarket exteriors added (interiors not added — see
REMAINING-V5.md).
A Realistic Living World — v5: districts + wildlife + weather +
streaming together.

## Image 2 — 6 gameplay panels

### 1. Normal Gameplay
RAKIB hoodie, mission "Go to the Bank — Find the Bank in the city",
872 m, $12,450, health 100, circular minimap, joystick.
- v4: equivalent HUD exists (liquid-glass, mission banner, minimap).
  The hoodie text "RAKIB" is not on the player body (first-person, no
  visible body except third-person placeholder) — unchanged in v5.
  Honest gap, see REMAINING-V5.md.

### 2. Satellite Mini-map
"Collect 3 Packages 0/3", 412 m, minimap shows fields/flowers, player
in a meadow.
- v4-UI: circular SubViewport minimap already renders the real 3D
  world. v5 adds the new zones to the minimap zone list
  (South Town / Suburb / Farmland / Industrial / Hidden Valley) via
  TerrainMath.zones().

### 3. Vehicle Driving
120 KM/H speedometer, "Downtown ↑ / Airport →" sign, red sports car,
Exit button, steering buttons.
- v4-UI: vehicle HUD + speedometer + camera modes exist. v5 adds the
  highway direction signs in-world; no new vehicle model.

### 4. Weapon Mode
Over-shoulder aim, rifle, muzzle flash, 28/120 ammo, enemies ahead.
- v4-UI: 5 weapons with 3D model in hand, aim/fire/reload, ammo HUD.
  Unchanged in v5 (system preserved, not rebuilt).

### 5. ATM & Bank
Blue ATM kiosk, "E — Enter Bank", BANK sign, $6,230.
- v4: ATM + bank + enterable interior. v5: bank exterior/interior
  upgraded (see Panel 3 above); ATM panel unchanged.

### 6. Beautiful World
Aerial city vista, "Rakibul Open World v4 — Explore • Drive • Fight •
Enjoy", helicopter, bridges, river.
- v4: vista existed from the menu camera. v5: the world in the vista
  is fuller (new districts, river, waterfall, more trees/rocks);
  tour shot v5_0 captures it. The title still says v4 in the image;
  the game is now v5.

## What v5 deliberately does NOT copy from the images
- No GTA logo/name/assets (trademark) — city stays "Rakibul City".
- No photorealistic graphics — GL Compatibility renderer, low-poly
  style; AAA visuals are not achievable in one session (see README).
- No "DREAM BIG" billboard with a real person's face — no such asset.
- No tiger — no tiger GLB was available; boar/fox/deer cover wildlife.
- No rickshaw vehicle — no GLB available.
