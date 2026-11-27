# STREAM-C-V8 — Road navigation + traffic AI + NPC / animal AI

Stream C (Phase 4 + 9). Branch `v8-roads`. Files owned by this stream
only: `scripts/road_graph.gd` (new), `scripts/traffic_ai_v2.gd`,
`scripts/smart_ai.gd`, `scripts/wildlife_ai.gd`, `scripts/npc.gd`,
`scripts/police_ai.gd`, plus `SELFTEST-V8.md` (main.gd hook text) and
this file. `main.gd` / `world_builder.gd` / `car.gd` were NOT edited.

## Road graph — `scripts/road_graph.gd` (new)

Built from `TerrainMath.road_segments()`: nodes = intersections +
subdivided waypoints (~75 m); directed edges = one lane direction each
(both directions exist). T-junctions and mid-segment crossings share
one node (segments are split at endpoints lying on them and at proper
crossings) — without this the graph was disconnected islands.
A* pathfinding, nearest-node / nearest-road-point / nearest-edge /
nearest-intersection queries, per-edge speed limits (highway 22 m/s,
city avenue 13.9, city street 11, dirt 8), edge blocking for detours.

Measured (headless probe + in-game): **512 nodes, 1036 directed
edges, 30 intersections, 9 components**. The 9 components are real:
the shipped map's city grid does NOT connect to the highway/mela
network in `TerrainMath.road_segments()` (no segment joins them), and
South Town hangs off the ring road. Routes therefore stay inside one
component; `random_destination()` only samples the caller's own
component — a cross-island route correctly returns empty instead of
driving across grass. (Joining the islands needs a new road segment
in `TerrainMath` — out of scope for this stream.)

## Traffic AI v3 — `scripts/traffic_ai_v2.gd`

- Every AI car gets an A* graph route at build; on arrival it gets a
  new random in-component destination, so cars drive forever on roads.
- Intersection slow-down (5 m/s within 20 m), red/yellow signal stop
  (approach-direction check + counted held stop, using the existing
  `TrafficManager` lights), lead-car (14 m) and pedestrian (10 m, NPCs
  included) braking, lane-change avoidance, blocked-route reroute
  (graph edge blocked at the accident, detour found).
- Off-road guard: > 12 m from the road the car is steered back to the
  nearest road point; > 30 m it is snapped back (recovery, counted).
- Parking: routed via the graph to the lot entrance, then into a
  marked bay (8 bays at x = 455 + i·4.2, z = −170); parked 40 s, then
  leaves on a new graph route. Parking no longer cuts across grass.
- Forward-start route selection (up to 5 destinations tried, first
  whose route starts in the car's forward half-plane), waypoint
  advance assist (passed/close waypoints), turn slow-down.

### The car.gd steering bug (found by this stream, NOT fixed here)

In-game measurement (selftest run, AICar2): yaw 0.00 → −1.40 while its
waypoint was WEST (want_yaw +1.7, steer_angle +0.55). In
`Car._physics_process` (AI branch) the car steers with
`steer_angle = clamp(yaw_diff * 1.2)` and `rotate_y(-steer * ...)`:
positive steer DECREASES yaw, but a positive yaw_diff needs yaw to
INCREASE — so the car turns the LONG way around every left turn
(~36 m of travel on an ~11 m-radius arc), spirals ~30 m off-road,
and can stall with steer ~0 while the waypoint sits behind it.
Before the workaround: **31 off-road recoveries per selftest run**.
The one-line fix belongs in `car.gd` (AI branch only — the player
branch's sign is correct for input): negate the steer sign there
(e.g. `clampf(-yaw_diff * 1.2, ...)`). This stream may not edit
`car.gd`, so `TrafficAIv2._steering_assist()` corrects the heading
directly (rotates toward the waypoint, capped 1.5 rad/s, only when
|yaw diff| > 0.35 and the car is moving and not braking/parked).
After the workaround: **0 off-road recoveries per selftest run**;
trajectory log (410 samples, 10 AI cars): max distance-to-road
15.9 m (3 brief samples, one car, self-corrected), all others ≤ 11.1 m.

## NPC AI — `scripts/smart_ai.gd`, `scripts/npc.gd`

- Sidewalk routes: graph path offset 8.5 m laterally, corner points
  widened along the angle bisector so they sit 8.5 m from BOTH
  centrelines; routes that must cross the avenue/street go via a
  zebra crossing (route = sidewalk → crossing → sidewalk). Verified:
  every point of the test route is ≥ 8.5 m from any centreline
  except the crossing point itself.
- NPC: `obstacle_ahead()` sidestep (car/player in a 2.2 m cone),
  `flee_from_car()`, daily-activity destinations `go_to_shop()` /
  `go_to_park()` / `go_home()` — the NPC pauses and browses/rests on
  arrival (`shop_visits` counted). SmartAI routine now uses sidewalk
  routes + those daily states, and NPCs flee from nearby cars on
  roads (`car_flees`), not just the player.
- Kept: plaza NavMesh agents (3), NPC-NPC talk, gunshot/horn
  perception, distance LOD (NPCs > 600 m stop processing).

## Police AI — `scripts/police_ai.gd`

Chase cars re-route on the graph to the player every 2 s
(`chase_route_to()`), search routes on the graph to the last known
position, roadblocks snap to the nearest graph intersection ahead of
the player (so the blockade sits ON a road). Kept: flashing lights,
siren, helicopter flag, arrest/fine, patrol/search/roadblock states.

## Wildlife AI — `scripts/wildlife_ai.gd`

Eat (graze) / drink / sleep cycles with counters, herd leaders (each
species follows one leader's target + per-animal offsets), escape
steering toward home (never into water or onto a road — target is
set; see limit below), distance LOD tiers: near < 150 m every tick,
mid 150–400 m every 4th tick, far > 400 m every 8th tick
(`lod_skipped` counted). Bird flock centre drift kept.

## Tests

- `godot --headless --import` in a clean worktree (main + Stream C
  files only): **0 SCRIPT ERROR, 0 ERROR** (one pre-existing LOD
  warning about a non-finite normal in a mesh — not from this stream).
  Note: in the shared working tree the import currently also reports
  errors from other streams' in-progress files (day_night / weather /
  settings / world_streaming, mid-edit at the time) — not Stream C's.
- Headless graph probe: ALL PASS (512/1036/30, city + highway paths,
  all path points on-road, speeds, avoid-centre path).
- Existing selftest (`-- --selftest`, clean worktree): **212 PASS,
  ALL PASS, 0 FAIL** — no regression. Off-road recoveries: 31 → 5 →
  4 → **0** across the fix iterations (see car.gd note above).
- v8 checks (`v8_check_results()` on all four managers, run live in
  the Xvfb driver): **22/22 PASS at steady state**. One transient
  FAIL: the off-road check taken ~4 frames after the driver
  teleported 3 jam cars onto the avenue (cars still correcting);
  the same check at the end of the run is PASS (offroad=0).
  Live counters at end of driver run: offroad=0, on_road=10/10,
  routes=10, **signal_stops=1** (a car actually held at red/yellow),
  offroad_corrections=0, reroutes=0, parked=0, steering_assists=96;
  smart: sidewalk_routes=37, car_flees=1, active_ai=3 (LOD);
  wildlife: eat=1, lod far=62, skipped=182.

## Screenshots (Xvfb, 1280x720)

- `screenshots/v8_traffic_0.png` — busy avenue, 3 cars ahead, "JAM
  AHEAD!" + honking toast, SPEED 50 sign.
- `screenshots/v8_traffic_1.png` — main intersection from the south,
  cross roads, cars in the distance, pedestrian on the right.
- `screenshots/v8_traffic_2.png` — jungle road, 3 deer on/near the
  road, trees and grass.
- `screenshots/v8_traffic_3.png` — beach promenade road stretching
  north, sea on the right horizon.

## main.gd hook — what is needed

**Nothing for function.** Each manager creates its own `RoadGraph`
in `build()`, and the existing `main.gd` calls are unchanged.
Only the self-test checks need pasting: see `SELFTEST-V8.md`
(3-line loops over `v8_check_results()` in stage 0 + a live
off-road/signal check in stage 26/27). Do NOT add
`traffic_v2.set_npcs(npcs)` — that method does not exist; NPCs are
discovered via `current_scene.get("npcs")`.

## What was NOT done / honest limits

- `car.gd` steering-sign bug is worked around, not fixed (file not
  owned by this stream). The assist is in `TrafficAIv2`; the proper
  fix is the one-line sign change in `car.gd`'s AI branch.
- The map's 9 road components are NOT joined (needs a `TerrainMath`
  road segment — not this stream's file). Cars never cross between
  islands, which is correct but means no city → highway through-route.
- Wildlife escape steering sets a home-blended target, but
  `Wildlife._process` (not owned by this stream) recomputes the flee
  direction from the player every frame, so the home-blend only
  applies between its ticks; fleeing animals can still run toward a
  road briefly before the next WildlifeAI tick re-targets them.
- NPC shop visits: `shop_visits=0` in the short driver run (routine
  switches every 5 s but NPCs need minutes of game time to walk to
  a shop and arrive); the mechanism (route + pause + count) is
  implemented and unit-checked via `v8_check_results`, not observed
  live end-to-end.
- Parking: only 1 car parks per 25 s cycle; a parked car sits in its
  bay with brake on. Bus is not managed by TrafficAIv2 (it belongs
  to `TrafficManager`, unchanged).
- No Linux export, no Mixamo, no GTA logo/name (per task).
- Screenshots are llvmpipe software rendering (~1 FPS), as in v7.
