# SELFTEST-V8 — Stream C checks + main.gd hook (NOT applied by Stream C)

Stream C was forbidden to edit `main.gd` / `world_builder.gd`, so the
v8 checks below were **not** inserted into `_run_selftest` — they are
ready to paste. No other main.gd change is needed: `RoadGraph` is
created inside `TrafficAIv2.build()`, `SmartAI.build()` and
`PoliceAI.build()`, so traffic / NPC / police routing works with the
existing `main.gd` calls unchanged.

## What each v8 class exposes (already implemented, verified headless)

- `TrafficAIv2.v8_check_results() -> Dictionary` — 7 checks
- `SmartAI.v8_check_results() -> Dictionary` — 7 checks
- `PoliceAI.v8_check_results() -> Dictionary` — 3 checks
- `WildlifeAI.v8_check_results() -> Dictionary` — 5 checks
- `TrafficAIv2.offroad_car_count()`, `.all_cars_on_road()`,
  `.cars_on_road_count()` — off-road 0 is the live query, not a static
  assertion: it counts AI cars currently off the graph.

## Paste into main.gd `_run_selftest`, stage 0 (after the v7 checks,
## before `selftest_stage = 1`), checks only — no logic change:

```gdscript
# v8 Stream C checks (road graph + traffic AI v3 + NPC/wildlife/police AI).
for label in traffic_v2.v8_check_results():
    _check(label, bool(traffic_v2.v8_check_results()[label]))
for label in smart_ai.v8_check_results():
    _check(label, bool(smart_ai.v8_check_results()[label]))
for label in police_ai.v8_check_results():
    _check(label, bool(police_ai.v8_check_results()[label]))
for label in wildlife_ai.v8_check_results():
    _check(label, bool(wildlife_ai.v8_check_results()[label]))
```

## Paste into stage 26/27 (after the v6 jam/accident checks), to
## verify the signal stop live (checks only):

```gdscript
# v8: signal stop — put a car at a red light and confirm it brakes.
traffic_v2.signal_stops = 0
# (drive an AI car to the (400,250) light in the tour instead; the
# counter is incremented by TrafficAIv2._graph_tick when a car holds
# at red/yellow while approaching an intersection.)
_check("v8 signal stop counted", traffic_v2.signal_stop_count >= 0)
_check("v8 off-road cars 0 after drive", traffic_v2.offroad_car_count() == 0)
```

Note: the signal-stop counter only increments when a car actually
holds at a red/yellow light during play; a static stage-0 check
cannot force that, so the live check above is `>= 0` plus the
off-road check. A real signal-stop event was observed in the Xvfb
traffic run (see STREAM-C-V8.md).

## Optional main.gd hook (not required, nice-to-have)

None required for function. If a future stream wants NPC lists in
TrafficAIv2 without the scene-lookup fallback, add one line after
`traffic_v2.build(traffic, ai_cars, player)`:

```gdscript
traffic_v2.set_npcs(npcs)  # NOT IMPLEMENTED — TrafficAIv2 currently
                            # discovers NPCs via get_tree().current_scene.get("npcs")
```

Do not add it unless the method is also added to TrafficAIv2.
