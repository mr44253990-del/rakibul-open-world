# BUTTON AUDIT — v10 Stream C (Smart Satellite Map + All Buttons)

Date: 2026-11-28 · Project: `~/workspace/godot-open-world/` (Godot 4.3)
Scope: every HUD button / control in `scripts/hud.gd`, traced to its
consumer (`scripts/main.gd`, `player.gd`, `car.gd`, `weapon_system.gd`,
`game_state.gd`, `touch_zones.gd`). Method: code reading + the existing
`main.gd` self-test evidence + two new headless runs (see §5).
No Android device was available, so no button was tap-tested live on a
phone; "OK" below means the wiring chain exists end-to-end in code and,
where noted, is covered by an existing self-test stage.

## Summary

| | Count |
|---|---|
| Controls audited (rows below) | **77** |
| OK (works; some with a cosmetic note) | 69 |
| **FIXED in this stream (hud.gd)** | **4** |
| Needs `main.gd` / other-stream wiring (not this stream's files) | 4 |
| New in v10 (FullMap side buttons) | 4 (counted inside the 69 OK) |

Fixed here: weather-label reparent bug, gun/ammo duplicate label,
minimap zoom buttons 40 → 48 px, mission collapse button 28 → 44 px.
Still open (see §4): Ferris Wheel ride (toast only), Swim context
button (does nothing), Bank withdraw pops the ATM panel open, Resume
is a no-op when the game isn't paused.

Touch-size rule used: minimum 44 px (48 px preferred) on the shortest
side. Before this stream, 2 controls broke it (zoom 40 px, collapse
28 px); after, none do.

## 1. On-foot touch controls (`_build_touch_controls`, TouchZones)

| # | Control | Should do | Does now | Verdict |
|---|---|---|---|---|
| 1 | Joystick (floating, left half) | Move player, `Game.joy_vector` | Writes `joy_vector`; `player.gd` reads it; v8 multitouch self-test passes (camera + joystick fingers tracked separately) | OK |
| 2 | JUMP (116 px, hold) | Jump while held | `Game.joy_jump_held` → `player.gd` jump, flag cleared on jump | OK |
| 3 | SPRINT (76 px, hold) | Sprint while held | `Game.joy_sprint_held` → `player.gd` sprint (not while crouching) | OK |
| 4 | CROUCH (76 px, hold) | Crouch while held | `Game.joy_crouch_held` → `player.gd` crouching | OK |
| 5 | PUNCH (76 px, tap) | Punch nearest NPC (2.6 m) | `Game.joy_punch_pressed` → `main._do_punch()`; hidden while armed (FIRE takes the slot) | OK |
| 6 | Context button (280×58, bottom-centre, one button only) | Show only the action possible right now; press = do it | Sets `Game.context_pressed` → `main._do_context_action()`; works for Drive / ATM / Bank / Shop / Gun Shop / Enter House / Exit / Hospital. **Dead for two kinds (see §4): "Ferris Wheel" and "Swim".** Label shows keyboard hints ("(E)"/"(F)") even on touch — wrong label on a touch-only button (cosmetic, main.gd owns the label text) | OK, with 2 dead sub-cases → MAIN |

## 2. Weapon controls (`_build_weapon_controls`)

| # | Control | Should do | Does now | Verdict |
|---|---|---|---|---|
| 7 | FIRE (100 px, hold) | Shoot held weapon (auto vs semi-auto) | `Game.joy_fire_held` → `weapon_system.gd` shoot; recoil / muzzle flash / ammo handled there | OK |
| 8 | AIM (72 px, hold) | Aim (narrow FOV) | `Game.joy_aim_held` → FOV 52 while held | OK |
| 9 | RELOAD (72 px, tap) | Reload from reserve | `Game.joy_reload_pressed` → `main` → `weapon_system.start_reload()`; main self-test stage 25 verifies mag refilled 12, reserve spent | OK |
| — | Ammo label | Show `weapon mag / reserve` | `ammo_label` — the single source after the v10 fix | OK |
| — | Gun label (was duplicate) | — | **FIXED:** `gun_label` showed the same weapon + ammo text 40 px above `ammo_label`, both visible when armed. Now `gun_label.visible = false` permanently; `ammo_label` is the only ammo text | FIXED |

## 3. Map controls (minimap + full map)

| # | Control | Should do | Does now | Verdict |
|---|---|---|---|---|
| 10 | Minimap zoom − | Zoom circular minimap out (÷1.6, min 1.0) | Clamps `minimap.zoom`; works | FIXED (size) |
| 11 | Minimap zoom + | Zoom circular minimap in (×1.6, max 6.0) | Clamps `minimap.zoom`; works | FIXED (size) |
| 12 | Minimap tap | Open full map | `minimap.gui_input` → `full_map.show_map()`; TouchZones excludes the minimap rect (+48 px for the zoom buttons) so the tap never becomes a camera drag | OK |
| 13 | Full map + / − (64 px) | Zoom full map (×/÷1.5, 1.0–6.0) | Sets `FullMap.zoom`, applied in `_layout()` | OK |
| 14 | Full map "Clear marker" | Remove custom marker | `Game.clear_marker()`; distance label clears | OK |
| 15 | Full map "Close (Esc)" | Close full map | `hide_map()`; Esc also closes via `main._unhandled_input` (`ui_cancel`). Label says "Esc" — no Esc key exists on touch (cosmetic) | OK |
| 16 | Full map "Layers" (NEW v10) | Toggle POI labels on/off | Toggles `map_view.show_labels`; verified present + wired in headless HUD test | OK |
| 17 | Full map "Legend" (NEW v10) | Show/hide legend panel | Toggles `legend_panel.visible`; legend lists every POI letter + mission/marker/YOU | OK |
| 18 | Full map "Quests" (NEW v10) | Show/hide mission card | Toggles `mission_card.visible` | OK |
| 19 | Full map "Menu" (NEW v10) | Close map, open Quick Menu | `hide_map()` + `on_menu_pressed` → `HUD.toggle_quick_menu()` (wired in `HUD._ready`, verified in headless HUD test) | OK |

Notes: there is **no standalone "Map" button** — the minimap tap (§12),
Quick Menu → "Full Map", and Phone → Map tab are the three ways in.
That matches the v4-UI rule (one Quick Menu button, no permanent
Map button); no new button was added. Tap-to-mark now places the
marker on **release** (a drag pans instead — a pan never drops a stray
marker). Pan is clamped to 1500 m so the map can't be lost. Pinch is
intentionally not supported (only +/− buttons).

## 4. Driving controls (`_build_driving_controls`)

| # | Control | Should do | Does now | Verdict |
|---|---|---|---|---|
| 20 | Steer LEFT (96 px, hold) | Steer left | `Game.joy_steer = -1` → `car.gd` | OK |
| 21 | Steer RIGHT (96 px, hold) | Steer right | `Game.joy_steer = +1` → `car.gd` | OK |
| 22 | GAS (116 px, hold) | Accelerate | `Game.joy_gas_held` → `car.gd` | OK |
| 23 | BRAKE (76 px, hold) | Brake | `Game.joy_brake_held` → `car.gd` | OK |
| 24 | REV (76 px, hold) | Reverse | `Game.joy_reverse_held` → `car.gd`; **wrong icon** — reuses the "gas" glyph, so REV looks identical to GAS (needs a "reverse" glyph in `ui_icons.gd`, not this stream's file) | OK (wrong icon) |
| 25 | PARK / handbrake (76 px, hold) | Handbrake | `Game.joy_handbrake_held` → `car.gd` | OK |
| 26 | HORN (72 px, tap) | Horn + alert nearby NPCs | `Game.joy_horn_pressed` → `main` plays horn, `smart_ai.notify_horn()` | OK |
| 27 | CAM (72 px, tap) | Cycle car camera | `Game.joy_camera_pressed` → `main.cycle_camera()` (chase/driver/top-down) | OK |
| 28 | EXIT (72 px, tap) | Exit the car | `Game.joy_enter_pressed` → `main` exits if `active_car`; same flag as "enter" — correct because main branches on `active_car` | OK |

Driving and on-foot clusters share screen slots (e.g. GAS = JUMP slot)
but are mutually exclusive via `_update_driving_weapon_visibility()`,
so they never overlap on screen at the same time.

## 5. Quick Menu + panels

| # | Control | Should do | Does now | Verdict |
|---|---|---|---|---|
| 29 | Quick Menu button ("☰ Menu") | Open/close Quick Menu | `toggle_quick_menu()`; dim background tap outside the panel closes it | OK |
| 30 | Quick Menu → Resume | Resume a paused game | `current_scene.resume_game()` → only toggles if paused; **pressing it while not paused does nothing visible** | MAIN (minor) |
| 31 | Quick Menu → Pause | Pause / unpause | `current_scene.toggle_pause()`; if the full map is open it closes the map instead of pausing (existing main.gd behaviour — surprising, keep in mind) | OK |
| 32 | Quick Menu → Full Map | Open full map | `full_map.show_map()` | OK |
| 33 | Quick Menu → Phone | Open phone | `show_phone()` | OK |
| 34 | Quick Menu → Inventory | Open inventory | `show_inventory()` | OK |
| 35 | Quick Menu → Settings | Open settings | `current_scene.open_settings()` (home vs pause path in main) | OK |
| 36 | Quick Menu → Camera | Cycle camera | `current_scene.cycle_camera()` | OK |
| 37 | Quick Menu → Missions | Open phone on Missions tab | `show_phone()` + `_show_phone_tab("missions")` | OK |
| 38 | Quick Menu → Save Game | Save quietly | `current_scene.save_game_quiet()` + toast | OK |
| 39 | Quick Menu → Close | Close menu | `hide_quick_menu()` | OK |
| 40 | Mission banner collapse (–/+) | Collapse/expand mission description | Toggles `mission_desc.visible` | FIXED (size 28 → 44 px) |
| 41 | Death panel → Respawn | Respawn player | `current_scene.respawn_player()` (exists, main.gd:484) | OK |
| 42–45 | ATM → Withdraw $100 / $500, Deposit $100 / $500 | Move money bank ↔ cash | `current_scene.atm_withdraw/deposit()`; balance + history update | OK |
| 46 | ATM → Close | Close ATM | `hide_atm()` | OK |
| 47–50 | Bank → Withdraw $100 / $500, Deposit $100 / $500 | Same as ATM, from the bank | Calls the same `atm_withdraw/deposit()` — **side effect: those functions always call `hud.show_atm()`, so withdrawing from the BANK panel pops the ATM panel open on top of it** | MAIN |
| 51 | Bank → Close | Close bank | `bank_panel.visible = false` (inconsistent with ATM's `hide_atm()` call, but works) | OK |
| 52 | Inventory → Close | Close inventory | `inventory_panel.visible = false` | OK |
| 53–57 | Inventory → per-weapon Buy / Equip / Unequip (×5) | Buy ($300–$2500), equip, unequip | `Game.buy_weapon()` / `Game.equip_weapon()`; insufficient cash → toast, no purchase | OK |
| 58–62 | Phone tabs: Shop / Bank / Map / Missions / Info | Switch phone tab | All five tabs render real data (weapons, balances, mission text, wanted, weapon) | OK |
| 63 | Phone → Close | Close phone | `phone_panel.visible = false` | OK |
| 64–68 | Phone Shop → per-weapon Buy / Equip (×5) | Buy/equip from phone | Same `Game.buy_weapon()` / `equip_weapon()` as inventory | OK |
| 69–73 | Phone Shop → Ammo $50 (×5, owned only) | +30 reserve ammo for $50 | Money check + `reserve += 30`, tab refreshes | OK |
| 74–75 | Phone Bank → − $100 / + $100 | Withdraw / deposit $100 | `atm_withdraw/deposit(100)` | OK |
| 76 | Phone Map → Open Full Map | Open full map | Closes phone, `full_map.show_map()` | OK |
| — | Hospital heal (context action, no button) | Heal to 100 for $50 | `main._do_context_action("hospital")`; verified by main self-test (health 50 → 100) | OK |
| — | "Shop" context action (no shop UI) | Open a shop | **No shop UI exists** — pressing it instantly buys snacks for $50 (Health +25). The label "Shop (E)" promises a shop; it is a one-tap $50 purchase | MAIN (label / missing UI) |

## 2. What was fixed in this stream (hud.gd only)

1. **Weather text duplicate — FIXED (hud.gd `_build_top_left`).**
   Root cause found in code: `_make_label(sv, ...)` already adds
   `weather_label` to the status-panel VBox, then the next line did
   `ui_root.add_child(weather_label)` — which **reparented** it out of
   the panel to (0,0) on the root, overlapping the avatar. The stray
   `add_child` line is removed; the label now stays inside the status
   panel. Verified: headless HUD test counts exactly **1** label whose
   text starts with `"Weather:"` under `ui_root`.
   Remaining duplicate **outside this stream**: the v6 HUD strip
   (`scripts/v6_hud.gd`, owned by main.gd) also prints
   `"Weather: Sunny | …"` at top-right (y=265). That is a second
   weather text on screen. Fix belongs to the v6-HUD owner: drop the
   `"Weather: %s"` prefix from `V6HUD._build_status()` (keep jam /
   wanted / event / taxi) — see §6.
2. **Gun/ammo duplicate — FIXED (hud.gd `_process`).** `gun_label`
   ("Pistol — 12 ammo") and `ammo_label` ("Pistol 12 / 24") showed
   the same info 40 px apart, both visible when armed.
   `gun_label` is now permanently hidden; `ammo_label` is the single
   ammo text. Verified in the headless HUD test.
3. **Minimap zoom buttons too small — FIXED.** Were 40×40 px (below
   the 44 px touch minimum); now 48×48 px, layout offsets updated in
   `_layout_minimap_buttons()`. Verified: `MinimapZoomIn.size.y >= 48`.
4. **Mission collapse button too small — FIXED.** Was 28×28 px; now
   44×44 px (`custom_minimum_size`).

## 3. Overlaps found (not fixed — layout / other-stream)

- **Mission banner vs status panel on narrow screens.** Banner is
  360 px centred; status panel is 230 px at top-left. On a 1280 px
  screen they clear each other (banner starts x=460, panel ends
  x=302). On a ≤ ~900 px wide landscape phone they overlap
  (e.g. 720 px: banner x=180–540, panel x=72–302, y overlap 10–94).
  Needs a responsive banner (shrink / move below the panel) — UI
  layout work, not a button fix; flagging it here.
- **Minimap zoom buttons overlap the minimap's lower edge** — by
  design (documented in code), and TouchZones excludes that rect.
  Not a bug.
- **ATM panel popping over the Bank panel** — see row 47–50 / §4.

## 4. Needs main.gd wiring (NOT fixed — outside this stream's files)

These are listed, not fixed, because `main.gd` is explicitly out of
scope for Stream C (parent will do them):

1. **Ferris Wheel context action is decorative.** `hud.set_context(
   "ferris", "Ferris Wheel")` shows a button, but
   `main._do_context_action("ferris")` only shows a toast
   ("The ferris wheel turns all day…"). Either implement a real ride
   (teleport to a cabin / camera orbit) or stop offering the button
   (don't set a context for `"ferris"` in `main._update_context()`).
2. **Swim context button does nothing.** `_update_context()` sets
   kind `"swim"` with label "Swim — hold SPACE", the button appears,
   but `_do_context_action("swim")` is `pass`. Fix: don't show a
   context button for `"swim"` (the `swim_label` hint already explains
   it), or make the press do something (e.g. paddle boost).
3. **Bank withdraw/deposit pops the ATM panel.** `main.atm_withdraw()
   / atm_deposit()` unconditionally call `hud.show_atm()`. Fix: only
   call `show_atm()` when the ATM panel is the one open (or refresh
   the bank panel instead when it is open).
4. **Resume is a no-op when not paused.** `main.resume_game()` only
   acts `if Game.paused`. Either hide/disable Resume when not paused,
   or make it close the menu without pretending to resume.
5. **(Cosmetic, main.gd)** Context labels carry keyboard hints
   ("Drive (E)", "ATM (E)", "Exit (F)") on a touch UI; on touch
   devices show the action word only. Same for "Close (Esc)".
6. **(Cosmetic, other streams)** REV button reuses the GAS glyph
   (`ui_icons.gd` has no "reverse" icon); add one. "Shop" context
   either needs a real shop UI or a truthful label ("Buy snacks $50").

## 5. How this was verified

- `Godot_v4.3-stable_linux.x86_64 --headless --import`: after the
  fix, **no errors in `hud.gd`, `circular_minimap.gd`,
  `minimap.gd`**. (The import still reports errors, but only in
  other streams' in-progress files: `scripts/airport_system.gd`
  `root`/`centre` not declared, `scripts/day_night.gd` `band_y()` —
  not this stream's files, not touched.)
- `MapView.selftest_checks()` headless (temp scene, deleted after):
  **11 checks, 0 failures** — map roundtrip (zoom 1 + zoom 3),
  tap-to-mark roundtrip, labels in expanded mode, cluster merge /
  split, airport/island present, POI styles, pan roundtrip.
- Real-HUD headless test (instantiates `HUD`, deleted after):
  **17 checks, 0 failures** — the 9 map checks above with a real
  HUD (weather label found exactly **1**), plus FullMap mission card
  / legend / scale bar / compass exist, Menu callback wired, zoom
  buttons 48 px, weather label inside the status panel, gun label
  hidden.
- Button "OK" verdicts rest on code tracing + existing `main.gd`
  self-test stages (context near car/hospital, reload, ATM, full-map
  show/hide, minimap zoom). No live Android tap test was possible.

## 6. main.gd wiring instructions (for the parent)

Do **not** edit `hud.gd` for these — they live in `main.gd` /
`world_builder.gd` / `v6_hud.gd`:

1. **POI sources (world → HUD).** `HUD._refresh_pois()` now reads
   `world.interactables` kinds `atm, bank, shop, gunshop, hospital,
   police, gas, airport, island`, plus hardcoded garage (30,25),
   park (330,330), farm (`TerrainMath.FARM_CENTER`). To make the
   airport/island POIs real instead of fallback coords, add in
   `world_builder.gd`:
   `interactables.append({"kind": "airport", "pos": Vector3(900, y, 1400), "name": "Airport", "interior": -1})`
   and an island entry — **but note (2600,-100) is outside the 4 km
   map** (`TerrainMath.HALF = 2000`, sea starts x = 1780): either
   build a real island + airport asset there and extend the map/sea,
   or move the island airport inside the map (e.g. in the sea strip
   near x ≈ 1900) and update the fallback in `hud.gd
   _refresh_pois()`. Same for a real gas station / police station:
   register them as interactables with kinds `"gas"` / `"police"`
   and they will appear on both maps automatically (styles + legend
   already exist). Do **not** add POIs by editing `minimap.gd` /
   `circular_minimap.gd` — they only draw `minimap.pois` /
   `map_view.pois`, which HUD syncs every 0.2 s.
2. **Marker → GPS.** Nothing to wire: `Game.set_marker()` /
   `Game.clear_marker()` already exist; the full map calls them on
   tap, HUD shows the distance, both maps draw the dashed route.
   If a turn-by-turn route is wanted later, it needs the road graph
   (`road_graph.gd`) — out of scope here.
3. **v6 weather duplicate.** In `scripts/v6_hud.gd`,
   `_build_status()`: remove the `"Weather: %s"` prefix (keep jam /
   wanted / event / taxi). The HUD status panel is now the single
   weather display. (Do not remove the HUD label — the self-test
   asserts exactly one `"Weather:"` label under `hud.ui_root`.)
4. **§4 items 1–4** (ferris, swim, bank popup, Resume) as described.
5. **Optional:** expose the minimap's `labels_always` flag in
   Settings (e.g. "Always show POI labels on minimap") — the flag
   exists on `CircularMinimap` (`labels_always`, default false);
   wire `hud.minimap.labels_always = Settings....` in `main.gd`
   `apply_settings()` if wanted. Default off is correct (labels on
   the 170 px minimap would clutter it).
6. **No changes needed** for: `main.gd` map toggle (`toggle_map` /
   `ui_cancel` already open/close the full map), mission distance
   (`Game.mission_distance` feeds the mission card ETA), or the
   self-test driver — `MapView.selftest_checks(map_view, minimap,
   hud)` is static and callable from `main.gd`'s self-test if the
   parent wants it in the suite (pass the real HUD to also check
   the weather label; pass `null` and that one check skips).

## Files changed (this stream only)

- `scripts/hud.gd` — weather reparent fix, gun-label hide, zoom/collapse
  sizes, `_refresh_pois()` additions (airport/island/park/farm,
  police/gas kinds), FullMap expansion (header, scale bar, compass,
  legend, mission card, Layers/Legend/Quests/Menu, drag-to-pan,
  tap-on-release), `full_map.map_view.pois` sync, Menu callback.
- `scripts/minimap.gd` — darker base, `poi_style()` table, clustering,
  POI labels, marker GPS route, `pan_offset`, `set_expanded()`,
  `selftest_checks()`.
- `scripts/circular_minimap.gd` — shader contrast/saturation boost,
  shared POI styles + clustering, marker GPS route, `labels_always`,
  "YOU" label, `selftest_checks()` delegate.
- `BUTTON-AUDIT-V10.md` — this file.
- Not touched: `main.gd`, `world_builder.gd`, `day_night.gd`,
  `v6_hud.gd`, `ui_icons.gd`, `touch_zones.gd` (other streams own
  them; sibling in-progress edits to `world_builder.gd` /
  `day_night.gd` / `terrain_math.gd` were already in the working
  tree when this stream ran).
