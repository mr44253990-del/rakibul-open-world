# Image Analysis — v4 (reference: `~/workspace/user/files/1000110516_1_nr34.png`)

Reference: a GTA VI-style third-person city scene. The player drives a blue
sports car (plate "RAKIB") down a wide 4-lane avenue with double yellow
centre lines and white lane markings. Around it: a red sports car, a yellow
taxi, a red bus, a black SUV, a motorbike, green traffic lights, palm trees,
glass skyscrapers, a neon billboard, shops ("Galaxy Mart", "RAKIB"), a
helicopter in the sky, sidewalks, benches and bushes.

## What is in the image (HUD, clockwise from top-left)

- Top-left: player portrait (avatar circle), time `10:08 AM` + sun icon,
  `$0`, `Health 100` + green bar — all inside a dark glass panel.
- Top-centre: mission banner — "Mission 5 — drive to the checkpoint" +
  `413 m` and a direction arrow, with a 2-line description below.
- Top-right: realistic satellite-style minimap — street grid, green parks,
  grey building blocks, blue river/sea, `N` compass, magenta player arrow,
  yellow mission diamond, `-` / `+` zoom buttons below, neon purple border.
- Right side: `Drive / Pause / Touch / Settings / Camera / Phone` buttons
  (dark glass pills, two columns).
- Bottom-right: large purple circular `Jump` button (jumping-person icon),
  `Sprint` / `Crouch` round buttons, and a colourful speedometer `72 km/h`.
- Bottom-left: circular floating joystick with a neon-blue ring and
  direction arrows.
- Bottom-centre: `Inventory / Map / Phone / Menu` bar (dark glass pill).

## What was wrong in v3

1. **Minimap was schematic, not satellite-style**: dark background with
   flat coloured zone circles, thin roads, no building blocks texture, no
   parks/river detail, no zoom buttons. It read as a diagram, not a map.
2. **Rain was barely visible** in screenshots: thin, sparse streaks, no
   splashes, no wet-road reflection (only darker + shinier road material).
3. **Roads had trees/buildings intruding**: placement used a hard-coded
   `is_on_road()` (< 6 m to a few hand-listed roads). Anything not on that
   list (village ring, new dirt roads, mela edges) could be built on, and
   there was no test proving the road was clear.
4. **Empty fields**: large stretches of plain grass between zones — no
   small grass, no park life, no beach, no ferris wheel, nothing to do
   outside the city/village/jungle/lake.
5. **Jump button icon/style**: the round purple button used Bengali text
   ("ঘুষি"/"দৌড়"/"বসা" on the small buttons) and no jumping-person glyph;
   the whole HUD mixed Bengali and English inconsistently.
6. **HUD language**: mission banner, toasts, buttons and menus were in
   Bengali while the reference (and the game's target look) is English.
7. **Buttons always visible**: Drive / Phone / Inventory did nothing or
   showed a toast even when irrelevant; no contextual button appeared only
   near a car, shop, ATM or door.
8. **No loading screen**: the game jumped straight to the home screen.
9. **No economy/crime depth**: no bank/ATM, no gun shop, no wanted stars
   (only a boolean `wanted`), no police chase, no enterable interiors.
10. **No swimming**: the lake was decoration; walking into water just
    sank the player onto the lake bed.

## What v4 changes

- Map 2 km → **4 km x 4 km**; placement uses one segment-based road
  distance function, with a mandatory road-clearance check and a
  self-test asserting **0 trees/buildings on any road**.
- New satellite-style minimap (parks, building blocks, beach/sea, roads
  with outlines, zoom buttons, N compass) and a full English HUD with a
  single consistent **liquid-glass** style on every panel/button.
- Beach + sea (waves + foam shader), ferris wheel, swimming, bridge over
  the lake, winding mountain road, cylinder glass towers, grass
  (MultiMesh), parks, denser jungle.
- Contextual action button (Drive / Swim hint / Shop / ATM / Enter /
  Shoot) that only appears when relevant, with the correct icon.
- Animated loading screen, English home screen, FPS toggle in Settings.
- Bank + ATMs (withdraw cash), gun shop (buy gun, shoot, ammo HUD),
  wanted stars 1→3 with police chase cars + helicopter at 3 stars,
  5 enterable interiors (hiding inside decays wanted faster).
- More AI traffic (10 cars), beach/park NPC activities, realistic
  procedural sounds (engine, horn, gunshot, siren, waves, rain, steps).

## Honest limits (kept from v3)

- No AAA graphics/physics: no ray tracing, no real planar reflections or
  SSR (GL Compatibility renderer), no facial animation, no cutscenes,
  no vehicle-body physics (arcade CharacterBody cars), no Android APK
  (no Android SDK on this VM), no Mixamo (login failed before, no
  password). The game is a stylised low-poly open world in the
  *design language* of the reference image, not a GTA VI clone. The
  GTA VI logo/name is never used (trademark); the city is "Rakibul City".
