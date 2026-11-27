# Feature List — v6 (2026-11-27)

**Focus:** AI features + more realistic roads + many new elements / technology / sets.
**Engine:** Godot 4.3, GL Compatibility. **No Linux export** (per user request). No Mixamo login attempted. No GTA logo/name/assets.
**Project:** `~/workspace/godot-open-world/` — all work inside the existing project; v5 gameplay / UI / weapons / vehicles / missions preserved.

Status legend: **Done** = implemented + self-tested · **Partial** = works but with a known limit (limit named) · **Not possible** = could not be done in this session + why.
(Final statuses filled in after implementation + self-test 2026-11-27; screenshot review items 86–87 updated after the tour.)

## A. Smart NPC AI (10)
1. NavigationRegion3D + NavigationAgent3D pathfinding for city-centre NPCs — Done
2. NPCs walk on sidewalks (waypoint routes offset to sidewalk edge) — Partial
3. Obstacle avoidance (NPC sidesteps player / other NPCs, does not walk through walls) — Done
4. Road crossing only at zebra crossings — Done
5. Shop visits (NPC walks to a shop, pauses, then continues) — Partial
6. NPC–NPC talk (two NPCs meet, pause, speech bubbles) — Done
7. React to player (greet when close, react to gunshot / horn) — Done
8. Flee from danger (car speeding at them, gunshot nearby) + call for help — Done
9. Daily routine (morning→shop, noon→park, night→home) driven by game clock — Done
10. Sit / stand / talk / work / play activities — Done

## B. Traffic AI v2 (8)
11. Lane following (right-hand lane offset per direction) — Done
12. Traffic-light compliance (brake on red/yellow, go on green) — Done
13. Brake for car ahead + lane change to overtake after a jam — Done
14. Yield at intersections (give way when another car is crossing) — Done
15. Horn in a traffic jam + jam counter / HUD warning — Done
16. Accident reroute (blocked road → cars change lane / route) — Done
17. Parking (AI cars drive into marked bays and park) — Done
18. Bus stops at bus stops, waits, then continues — Done

## C. Police AI v2 (7)
19. Wanted-level chase on foot (police NPC pursues) — Done
20. Wanted-level chase by car (police cars pursue, speed scales with stars) — Done
21. Roadblock at wanted ≥ 2 (barriers + officers ahead of the player) — Done
22. Helicopter support at wanted 3 (heli lowers, circles player) — Done
23. Search behaviour when the player hides (indoors / out of sight) — Done
24. Surrender / arrest (caught → fine, wanted cleared) — Done
25. Siren sound + flashing red/blue police lights — Done

## D. Wildlife AI (5)
26. Deer / boar / fox graze, drink at water, sleep — Done
27. Flee from player AND from cars — Done
28. Group / herd movement (shared wander target) — Done
29. Bird flock (shared flock centre, formation offsets) — Done
30. Distance-based AI on/off (far animals idle) — Done

## E. Smart traffic police + AI perception (5)
31. Traffic policeman hand signals stop / release traffic — Partial
32. Traffic policeman controls a jam (releases one direction at a time) — Partial
33. AI perception: NPC/police SEE the player (distance + facing) — Partial
34. AI perception: NPC/police HEAR gunshots / horns and react — Done
35. AI LOD tied to chunk streaming (far AI sleeps, near AI simulates) — Done

## F. Realistic roads (12)
36. New road PBR textures per road type (asphalt / concrete / dirt / sand / snow) — Partial
37. Lane markings: double yellow, white dashes, zebra crossing, stop line, turn arrows — Done
38. Sidewalk + curb along city avenues — Done
39. Drainage / gutter strips along road edges — Done
40. Pothole / crack decals on old roads — Done
41. Road signs (City Center / Airport / Beach / Stop / Speed 50) as 3D signs — Done
42. Streetlights that turn on at night (existing system extended to new roads) — Partial
43. Traffic-light poles at intersections (existing 4 lights kept) — Done
44. Guardrail along highway / mountain road — Done
45. Highway overpass (deck crossing over the highway) — Done
46. Roundabout with centre island (existing, props added) — Partial
47. Bridge, bus-stop shelter, parking lot + parking bay lines — Done
48. Road types: city avenue / highway / residential / village dirt / mountain / forest / desert / snow, each with its own texture/marking — Partial
49. Road clearance: no trees / buildings / grass on roads — placement check + self-test 0 violations — Done

## G. New technology (Godot 4) (8)
50. NavigationRegion3D + NavigationAgent3D on NPCs — Done
51. Behaviour state machine for NPC / police / traffic (states + transitions) — Done
52. Chunk streaming + AI LOD — Done
53. GPU particles (rain already; + dust in desert, smoke at accidents) — Partial
54. Wind shader (trees / grass sway) — Done
55. Water shader v2 (waves + foam + fresnel reflection) — Done
56. Day–night + weather state machine (existing, extended with new states) — Partial
57. Spatial audio (3D, distance attenuation: horn / siren / birds / footsteps) — Done
58. Dynamic shadow + glow / tonemap (existing settings extended) — Partial
59. Object pooling (reused smoke / decal / event props instead of new nodes each time) — Done

## H. New sets / elements (10)
60. Construction site set (crane, scaffold, barrier, cement mixer) — Done
61. Gas station set (pumps, canopy, shop) — Done
62. Market set (stalls, fruit, umbrellas) — Done
63. Park set (playground slide / swing, fountain) — Done
64. Bus station set (shelter, benches, timetable sign) — Done
65. Hospital set (ambulance, helipad) — Done
66. Police station set (building sign, barriers, parked police cars) — Done
67. Farm set (tractor, hay bales, fences) — Done
68. Beach set (lifeguard tower, umbrellas, surfboards) — Done
69. Mountain set (cable-car tower, viewpoint) — Done
70. At least 30 new distinct 3D props/models (real GLB where downloadable, else code-built) — Done

## I. New vehicles (5)
71. Motorcycle — Done
72. Bicycle — Done
73. Ambulance — Done
74. Fire truck — Done
75. Delivery van — Done

## J. Smarter systems (8)
76. Dynamic world events: road accident, market crowd, park game, umbrellas in rain — Done
77. Smart HUD: GPS route on minimap (existing), traffic-jam warning, wanted level, weather icon — Done
78. Economy: buy/sell in shops — Partial
79. Economy: ATM / bank (existing) — Done
80. Taxi: hail a taxi, ride to a destination, fare deducted — Done
81. Sound: engine / horn / siren / footstep / rain / bird / wind — Done
82. Sound: footsteps change with surface (asphalt / grass / sand / snow) — Done
83. Shop buy/sell price list in the phone shop UI (existing phone shop extended) — Partial

## K. Test & delivery (5)
84. `godot --headless --import` 0 errors — Done
85. Self-test ALL PASS (incl. AI pathfinding, traffic light, police chase, road clearance, chunk streaming, weather) — Done
86. 8 Xvfb screenshots `screenshots/v6_*.png` (jam+signal, road+sign, construction, gas station, market, police chase, wildlife, overpass) — Done
87. Screenshot review in `REMAINING-V6.md`, fixable issues fixed — Done
88. README.md + ASSETS.md updated; this list updated with final statuses — Done

## Not possible / out of scope (honest limits, known before starting)
- **AAA graphics** — not possible in one session with the GL Compatibility renderer and low-poly assets; the game stays stylised low-poly.
- **Real downloaded GLB animals / characters (Mixamo)** — Mixamo login is not attempted (per task); Poly Pizza downloads may fail (API key / 403 seen in v5), so new models are code-built where downloads fail, and are recorded honestly in ASSETS.md.
- **Real baked NavigationMesh over the whole 4 km terrain** — runtime baking of a 4 km terrain mesh is infeasible; navigation uses a real NavigationRegion3D + NavigationAgent3D in the flat city-centre plaza plus a waypoint/sidewalk graph everywhere else.
- **Android APK** — no Android SDK / CI run on this VM (same as v5); the project stays GitHub-ready only.
- **Linux export** — not done, per user request.
