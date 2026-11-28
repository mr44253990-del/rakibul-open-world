# ASSETS-V11 — Dense Jungle / Snow / River Asset Pack (2026-11-28)

> Target look: video 2 (dense jungle, snow mountains, rainbow, river, fog,
> golden sun, minimap bottom-left + HUD bottom-right). This file records
> **what was actually downloaded and verified** — no Godot import was run
> in this task (import / self-test is the parent's job). No credentials are
> stored anywhere in this repo or in this file. No GTA logo / name / asset
> is used anywhere.

## Summary

| | |
|---|---|
| **New GLB models downloaded** | **65** (target was >= 40) |
| **Total size** | **4,652,828 bytes (~4.6 MB)** |
| **Largest single file** | 440,652 bytes (`buildings/commercial/commercial_j.glb`) — all files <= 5 MB |
| **Format** | All 65 verified glTF 2.0 binary (`glTF` magic + JSON header parses, `asset.version == "2.0"`); `file` reports "glTF binary model, version 2" |
| **Licence** | All 65 are **CC0 1.0** (Kenney) — no attribution legally required; creator credit given below anyway |
| **Location** | `assets/v11/` (`trees/` 16, `cars/` 15, `buildings/` 8, `props/` 26) |
| **Licence file** | `assets/v11/Kenney-License-CC0.txt` (copied from the Kenney Nature Kit zip) |

Kenney models are vertex-coloured low-poly — no external textures needed,
which keeps the APK impact small (v10 APK was already ~282–284 MB, mostly
old assets; this pack adds only ~4.6 MB raw).

## 1. Sketchfab API — search works, download needs OAuth (401)

Tested 2026-11-28, no token, plain HTTPS GET.

### 1a. Public search — WORKS without a token (HTTP 200)

`GET https://api.sketchfab.com/v3/search?type=models&q=<keyword>`

| Keyword | Results/page | Flagged downloadable | CC-licenced downloadable |
|---|---:|---:|---:|
| palm tree | 24 | 17 | 15 |
| oak tree | 24 | 14 | 14 |
| pine tree | 24 | 15 | 15 |
| sports car | 24 | 11 | 11 |
| sedan | 24 | 14 | 12 |
| truck | 24 | 3 | 3 |
| house | 24 | 6 | 6 |
| rock | 24 | 4 | 4 |
| flower | 24 | 4 | 4 |
| bush | 24 | 20 | 19 |
| **Total** | **240** | **108** | **103** |

The model-detail endpoint is also public: `GET /v3/models/<uid>` returns
HTTP 200 without a token (verified for the palm-tree uid below).

### 1b. Download endpoint — BLOCKED without OAuth (HTTP 401, all 6 tested)

`GET https://api.sketchfab.com/v3/models/<uid>/download` — no token:

| uid | Model | Creator | Licence | Result |
|---|---|---|---|---|
| `95cd1a77789241ee82a960bad5dfe809` | Palm tree | galaxxxy | CC Attribution | **401** |
| `3dc59560f2d24345bdbe65c44636453b` | Oak tree | greg-l | CC Attribution | **401** |
| `e52769d653cd4e52a4acff3041961e65` | Pine tree | sheh5262 | CC Attribution | **401** |
| `62618c3260b142cfb7ef499d75a8d21a` | Real Bush | marblesstudio | CC Attribution | **401** |
| `78f76d386a4341b0b71745bdc50fd5ab` | Oldsmobile Cutlass Supreme Sedan '71 | barbo-autos | CC Attribution | **401** |
| `52772448c62348e0a4951b51758d5587` | Autumn House | zhenyarech | CC Attribution | **401** |

Body in every case: `{"detail":"Authentication credentials were not provided."}`

**Conclusion: 0 models could be downloaded from Sketchfab without an OAuth
token.** Search is only useful as a catalogue. If a Sketchfab OAuth token is
supplied later, these are the best low-poly CC-BY candidates found (lowest
face counts first per keyword — good for mobile / MultiMesh use):

| Keyword | Candidate (uid) | Creator | Licence | Faces |
|---|---|---|---|---|
| palm tree | Stylized Palm Tree `22c3a3d3fb7146cfa22850fa31390e5d` | KrazzyElf | CC Attribution | 376 |
| palm tree | Palm tree `95cd1a77789241ee82a960bad5dfe809` | galaxxxy | CC Attribution | 571 |
| oak tree | TREE_OAK `fd9ec230eae14ad180a6808a585098e1` | RokoSama | CC Attribution | 3808 |
| oak tree | Oak tree `3dc59560f2d24345bdbe65c44636453b` | greg-l | CC Attribution | 7112 |
| pine tree | Handpainted Pine Tree `f4f462de2c864c9a9cf3e5ad645be17c` | zal3wa | CC Attribution | 219 |
| pine tree | Pine Tree `9e1f7c39fd904eb88047e4c23979f363` | dizaynxana.com | CC Attribution | 334 |
| sports car | Low Poly Sports Car `b81cba56aebc412c95789c2f90e9dc4c` | Rysky | CC Attribution | 500 |
| sedan | PSX Sedan Car `90bbcad62e0d480581bf0a191b2f6bd2` | jonniemadeit | CC Attribution | 174 |
| truck | ZOMBIE PICKUP TRUCK `23708528454e43b58e02d78fd427c240` | seangorman | CC Attribution | 9826 |
| house | Dutch House `48186aa36d644ad296f135035d0d9aad` | stokhuis | CC Attribution | 7130 |
| house | Autumn House `52772448c62348e0a4951b51758d5587` | zhenyarech | CC Attribution | 7991 |
| rock | Crystal stone (rock) `1ad829e2f464446fa4945562ab611255` | geneugene | CC Attribution-NonCommercial | 263 |
| rock | Silent Rock `719ae2f6967c4321b56a1211df3e79cd` | cheykh | CC Attribution | 5852 |
| flower | Ramona Flowers `d6b79e1cde324eb69afccaefe4740efb` | yuliuskrisna | CC Attribution | 1862 |
| bush | Bush `7e834bd36441470d94f62145accb18a3` | BaptisteBerard | CC Attribution | 160 |
| bush | Trees and bush Pack LOWPOLY `f2a25ee70df440c9ab03d57aba2dc3f2` | evan4129 | CC Attribution | 212 |

(Viewer links are `https://sketchfab.com/3d-models/none-<uid>` for each uid above.
CC-BY models need creator credit in-game / in this file if ever used.)

## 2. Poly Pizza — 401 without a key (as expected)

`GET https://api.poly.pizza/v1.1/search/tree` with **no** `x-auth-token`
header returns **HTTP 401**: `{"error":"You need an API key to do that dingus"}`.

Per `POLY-PIZZA-TEST.md` the key is **valid** but **not stored in any file**
(it was supplied once by the user for the test only), and the correct header
is `x-auth-token` with base `https://api.poly.pizza/v1.1`. Nothing was
downloaded from Poly Pizza in this task. Existing Poly Pizza assets already
in the project (v7/v8) still cover **mango trees, coconut palms, banana
plants, apple trees and the boat** — see §5.

## 3. Fallback actually used — Kenney (keyless, CC0)

Kenney kit pages (`kenney.nl/assets/<slug>`) expose a signed-download flow:
the page holds `data-download-id` = hex of `assets/<slug>`; with the page's
cookies + `Referer` header, `GET https://kenney.nl/download-link/<hex-id>`
returns HTTP 200 JSON `{"url": "https://kenney.nl/download/<hex-id>/<sig>?expires=..."}`,
and that URL downloads the full kit zip. (Direct call without cookies /
referer returns HTTP 403.) Five kits downloaded 2026-11-28:

| Kit | Zip size | GLB in kit | Used in v11 |
|---|---:|---:|---:|
| Nature Kit (330 assets) | 10,537,521 B | 329 | 21 |
| Car Kit | 4,814,237 B | 50 | 15 |
| City Kit Suburban | 3,038,740 B | 40 | 3 |
| City Kit Commercial | 4,096,974 B | 41 | 5 |
| Furniture Kit | 5,130,729 B | 140 | 5 |
| **Total downloaded** | **27,617,201 B** | **600** | **65 selected** |

Creator: **Kenney** (https://kenney.nl). Licence: **CC0 1.0** for every model.
Kit zips were kept only in the scratch area (`/tmp/v11-probe/`, not in the
repo); only the 65 selected GLBs + the licence text were copied into
`assets/v11/`.

### 3a. Full model list (all verified glTF 2.0)

| File | Source kit | Original name | Size | Meshes | Nodes |
|---|---|---|---:|---:|---:|
| `assets/v11/trees/oak.glb` | Kenney Nature Kit | `tree_oak.glb` | 14.3 KB | 1 | 2 |
| `assets/v11/trees/oak_dark.glb` | Kenney Nature Kit | `tree_oak_dark.glb` | 14.3 KB | 1 | 2 |
| `assets/v11/trees/broadleaf_detailed.glb` | Kenney Nature Kit | `tree_detailed.glb` | 30.7 KB | 1 | 2 |
| `assets/v11/trees/cone.glb` | Kenney Nature Kit | `tree_cone.glb` | 10.7 KB | 1 | 2 |
| `assets/v11/trees/palm.glb` | Kenney Nature Kit | `tree_palm.glb` | 13.3 KB | 1 | 2 |
| `assets/v11/trees/palm_detailed_tall.glb` | Kenney Nature Kit | `tree_palmDetailedTall.glb` | 27.5 KB | 3 | 4 |
| `assets/v11/trees/palm_detailed_short.glb` | Kenney Nature Kit | `tree_palmDetailedShort.glb` | 27.6 KB | 3 | 4 |
| `assets/v11/trees/palm_bend.glb` | Kenney Nature Kit | `tree_palmBend.glb` | 14.5 KB | 1 | 2 |
| `assets/v11/trees/pine_tall_a_detailed.glb` | Kenney Nature Kit | `tree_pineTallA_detailed.glb` | 10.5 KB | 1 | 2 |
| `assets/v11/trees/pine_tall_c_detailed.glb` | Kenney Nature Kit | `tree_pineTallC_detailed.glb` | 11.3 KB | 1 | 2 |
| `assets/v11/trees/pine_default_a.glb` | Kenney Nature Kit | `tree_pineDefaultA.glb` | 16.8 KB | 1 | 2 |
| `assets/v11/trees/pine_round_a.glb` | Kenney Nature Kit | `tree_pineRoundA.glb` | 14.1 KB | 1 | 2 |
| `assets/v11/trees/pine_ground_a.glb` | Kenney Nature Kit | `tree_pineGroundA.glb` | 6.5 KB | 1 | 2 |
| `assets/v11/trees/plateau.glb` | Kenney Nature Kit | `tree_plateau.glb` | 15.9 KB | 1 | 2 |
| `assets/v11/trees/thin.glb` | Kenney Nature Kit | `tree_thin.glb` | 16.8 KB | 1 | 2 |
| `assets/v11/trees/blocks_fall.glb` | Kenney Nature Kit | `tree_blocks_fall.glb` | 17.9 KB | 1 | 2 |
| `assets/v11/cars/sedan.glb` | Kenney Car Kit | `sedan.glb` | 168.2 KB | 5 | 5 |
| `assets/v11/cars/sedan_sports.glb` | Kenney Car Kit | `sedan-sports.glb` | 173.5 KB | 6 | 6 |
| `assets/v11/cars/suv.glb` | Kenney Car Kit | `suv.glb` | 202.7 KB | 6 | 6 |
| `assets/v11/cars/suv_luxury.glb` | Kenney Car Kit | `suv-luxury.glb` | 171.8 KB | 5 | 5 |
| `assets/v11/cars/truck.glb` | Kenney Car Kit | `truck.glb` | 172.2 KB | 5 | 5 |
| `assets/v11/cars/truck_flat.glb` | Kenney Car Kit | `truck-flat.glb` | 202.6 KB | 5 | 5 |
| `assets/v11/cars/hatchback_sports.glb` | Kenney Car Kit | `hatchback-sports.glb` | 193.2 KB | 5 | 5 |
| `assets/v11/cars/taxi.glb` | Kenney Car Kit | `taxi.glb` | 171.5 KB | 5 | 5 |
| `assets/v11/cars/police.glb` | Kenney Car Kit | `police.glb` | 190.8 KB | 6 | 6 |
| `assets/v11/cars/ambulance.glb` | Kenney Car Kit | `ambulance.glb` | 228.1 KB | 7 | 7 |
| `assets/v11/cars/firetruck.glb` | Kenney Car Kit | `firetruck.glb` | 227.0 KB | 6 | 6 |
| `assets/v11/cars/delivery.glb` | Kenney Car Kit | `delivery.glb` | 234.6 KB | 6 | 6 |
| `assets/v11/cars/van.glb` | Kenney Car Kit | `van.glb` | 171.5 KB | 5 | 5 |
| `assets/v11/cars/race.glb` | Kenney Car Kit | `race.glb` | 163.4 KB | 5 | 5 |
| `assets/v11/cars/garbage_truck.glb` | Kenney Car Kit | `garbage-truck.glb` | 261.9 KB | 7 | 7 |
| `assets/v11/buildings/suburban/house_a.glb` | Kenney City Kit Suburban | `building-type-a.glb` | 96.3 KB | 1 | 1 |
| `assets/v11/buildings/suburban/house_b.glb` | Kenney City Kit Suburban | `building-type-b.glb` | 143.3 KB | 1 | 1 |
| `assets/v11/buildings/suburban/house_t.glb` | Kenney City Kit Suburban | `building-type-t.glb` | 163.6 KB | 1 | 1 |
| `assets/v11/buildings/commercial/commercial_a.glb` | Kenney City Kit Commercial | `building-a.glb` | 106.4 KB | 1 | 1 |
| `assets/v11/buildings/commercial/commercial_j.glb` | Kenney City Kit Commercial | `building-j.glb` | 430.3 KB | 1 | 1 |
| `assets/v11/buildings/commercial/skyscraper_a.glb` | Kenney City Kit Commercial | `building-skyscraper-a.glb` | 108.7 KB | 1 | 1 |
| `assets/v11/buildings/commercial/low_detail_a.glb` | Kenney City Kit Commercial | `low-detail-building-a.glb` | 14.0 KB | 1 | 1 |
| `assets/v11/buildings/commercial/low_detail_wide_a.glb` | Kenney City Kit Commercial | `low-detail-building-wide-a.glb` | 12.4 KB | 1 | 1 |
| `assets/v11/props/rock_large_a.glb` | Kenney Nature Kit | `rock_largeA.glb` | 7.4 KB | 1 | 2 |
| `assets/v11/props/rock_tall_a.glb` | Kenney Nature Kit | `rock_tallA.glb` | 11.8 KB | 1 | 2 |
| `assets/v11/props/rock_small_a.glb` | Kenney Nature Kit | `rock_smallA.glb` | 3.0 KB | 1 | 2 |
| `assets/v11/props/stone_large_a.glb` | Kenney Nature Kit | `stone_largeA.glb` | 7.0 KB | 1 | 2 |
| `assets/v11/props/bush_detailed.glb` | Kenney Nature Kit | `plant_bushDetailed.glb` | 9.9 KB | 1 | 2 |
| `assets/v11/props/bush_large.glb` | Kenney Nature Kit | `plant_bushLarge.glb` | 6.3 KB | 1 | 2 |
| `assets/v11/props/flower_red_a.glb` | Kenney Nature Kit | `flower_redA.glb` | 6.9 KB | 1 | 2 |
| `assets/v11/props/flower_yellow_a.glb` | Kenney Nature Kit | `flower_yellowA.glb` | 7.0 KB | 1 | 2 |
| `assets/v11/props/flower_purple_a.glb` | Kenney Nature Kit | `flower_purpleA.glb` | 6.9 KB | 1 | 2 |
| `assets/v11/props/grass_large.glb` | Kenney Nature Kit | `grass_large.glb` | 18.1 KB | 1 | 2 |
| `assets/v11/props/mushroom_red_group.glb` | Kenney Nature Kit | `mushroom_redGroup.glb` | 14.6 KB | 1 | 2 |
| `assets/v11/props/log_large.glb` | Kenney Nature Kit | `log_large.glb` | 7.7 KB | 1 | 2 |
| `assets/v11/props/stump_round_detailed.glb` | Kenney Nature Kit | `stump_roundDetailed.glb` | 8.0 KB | 1 | 2 |
| `assets/v11/props/bridge_wood.glb` | Kenney Nature Kit | `bridge_wood.glb` | 15.3 KB | 1 | 2 |
| `assets/v11/props/cliff_waterfall_rock.glb` | Kenney Nature Kit | `cliff_waterfall_rock.glb` | 4.4 KB | 1 | 2 |
| `assets/v11/props/canoe.glb` | Kenney Nature Kit | `canoe.glb` | 15.4 KB | 1 | 2 |
| `assets/v11/props/lily_large.glb` | Kenney Nature Kit | `lily_large.glb` | 7.9 KB | 1 | 2 |
| `assets/v11/props/hanging_moss.glb` | Kenney Nature Kit | `hanging_moss.glb` | 4.7 KB | 1 | 2 |
| `assets/v11/props/bamboo.glb` | Kenney Nature Kit | `crops_bambooStageB.glb` | 39.2 KB | 1 | 2 |
| `assets/v11/props/campfire_stones.glb` | Kenney Nature Kit | `campfire_stones.glb` | 16.9 KB | 1 | 2 |
| `assets/v11/props/tent_open.glb` | Kenney Nature Kit | `tent_detailedOpen.glb` | 15.0 KB | 1 | 2 |
| `assets/v11/props/bench.glb` | Kenney Furniture Kit | `bench.glb` | 10.5 KB | 1 | 1 |
| `assets/v11/props/potted_plant.glb` | Kenney Furniture Kit | `pottedPlant.glb` | 7.4 KB | 2 | 2 |
| `assets/v11/props/trashcan.glb` | Kenney Furniture Kit | `trashcan.glb` | 6.3 KB | 1 | 1 |
| `assets/v11/props/lamp_floor.glb` | Kenney Furniture Kit | `lampRoundFloor.glb` | 6.4 KB | 1 | 1 |
| `assets/v11/props/table_coffee.glb` | Kenney Furniture Kit | `tableCoffee.glb` | 8.1 KB | 1 | 1 |

### 3b. What each group is for (target-look mapping)

- **Trees (16)** — jungle density: `oak`, `oak_dark`, `broadleaf_detailed`,
  `plateau`, `thin`, `cone` (broadleaf canopy mix); palms for beach/island:
  `palm`, `palm_bend`, `palm_detailed_tall/short`; snow pines:
  `pine_tall_a/c_detailed`, `pine_default_a`, `pine_round_a`,
  `pine_ground_a`; autumn accent: `blocks_fall`.
- **Cars (15)** — `sedan`, `sedan_sports`, `hatchback_sports` and `race`
  (sports/supercar look for the highway), `suv`, `suv_luxury`, `truck`,
  `truck_flat`, `van`, `delivery`, `taxi`, `police`, `ambulance`,
  `firetruck`, `garbage_truck` (traffic + services variety).
- **Buildings (8)** — `house_a/b/t` (suburban houses), `commercial_a/j`,
  `skyscraper_a` (city), `low_detail_a`, `low_detail_wide_a` (cheap
  distant-city LOD fillers).
- **Props (26)** — jungle floor: `bush_detailed`, `bush_large`,
  `flower_red/yellow/purple_a`, `grass_large`, `mushroom_red_group`,
  `log_large`, `stump_round_detailed`, `hanging_moss`, `bamboo`;
  river: `bridge_wood`, `cliff_waterfall_rock`, `canoe`, `lily_large`;
  rocks: `rock_large/tall/small_a`, `stone_large_a`; camp: `campfire_stones`,
  `tent_open`; house interiors / street: `bench`, `potted_plant`,
  `trashcan`, `lamp_floor`, `table_coffee`.

## 4. Poly Haven — unreachable this run (HTTP 522)

`GET https://api.polyhaven.org/api/v1/assets?t=textures&in=snow` returned
**HTTP 522** (Cloudflare origin timeout, body `error code: 522`) on two
attempts, 2026-11-28. No new PBR textures were downloaded. The project
already has Poly Haven / ambientCG textures in `assets/textures/` (grass,
rock, asphalt, aerial grass/leafy grass, dry riverbed rock, coast sand…),
but **no snow texture** — a snow ground texture is still an open gap (see
§5). Retry the Poly Haven API later; no key is needed when it is back.

## 5. Quaternius — site reachable, no direct download

`https://quaternius.com/` returns HTTP 200; 84 pack pages exist, including
`ultimatenature`, `stylizednaturemegakit`, `simplenature`, `stylizedtree`,
`cars`, `buildings`, `farmbuildings` (all CC0). But pack pages expose **no
direct `.zip` link** — the Download button opens a Google Drive folder
(`drive.google.com/drive/folders/1-Kl0L_Jg8awbh0S5T-z3zxh4mVlnxTpa`) /
itch.io widget, which needs a browser session. **Nothing was downloaded
from Quaternius in this task.** A browser task could fetch the Ultimate
Nature pack later if more tree variety is wanted.

## 6. What was NOT obtained, and why

| Wanted | Status | Why / alternative |
|---|---|---|
| Any Sketchfab model | Not downloaded | Download endpoint needs OAuth token — 401 for all 6 tested uids. Search catalogue + candidate uids are in §1 for a later token run. |
| Poly Pizza models (incl. real plane GLB) | Not downloaded | API 401 without key; key is not stored anywhere. Planes stay procedural (see ASSETS-V10.md). |
| Mango / coconut tree (new) | Not in Kenney kits | Covered by existing `assets/poly_pizza_v7/mango/` and `assets/poly_pizza_v8/coconut_tree/` — reuse those, do not re-download. |
| Snow-textured pine / snow ground texture | Not obtained | Kenney trees have no snow variant; Poly Haven API was down (522). Snow look must come from terrain shader / white tint at placement (see PLAN-V11.md). |
| Poly Haven PBR textures (new) | Not downloaded | API 522 twice (see §4). |
| Quaternius nature/cars packs | Not downloaded | Downloads go through Google Drive / itch modal, no scriptable direct link (see §5). |
| Realistic human characters | Not in this pack | Kenney Furniture/ Nature kits have no people; Mixamo was **not** attempted (per task). Existing Poly Pizza `character/` / `person/` models remain the source. |

## 7. Integration notes for the implementer (no code changed here)

- Follow the existing v10 pattern (`scripts/v10_vegetation.gd`): **one merged
  mesh per model, placed via MultiMesh** with scale/rotation/colour
  variation — never one node per tree. Reuse the same tree model in many
  places.
- **Verify scale at import**: Kenney models are small low-poly units; set
  the per-model target height the way v10 does (e.g. palm ~9 m, oak ~7 m,
  pine ~8 m) — heights were NOT measured in this task and Godot was not run.
- Never place trees/grass on roads, in buildings, in water, or on the
  runway/airport flatten zones; keep the v10 `_valid()` clearance checks.
- Kenney cars are single-piece low-poly (wheels are part of the mesh in
  most models) — they suit parked/traffic visuals; the existing drivable-car
  system (`scripts/car.gd`) should keep its own models unless a Kenney car
  is re-rigged.
- `assets/v11/textures/` was created but is **empty** (Poly Haven 522) —
  delete it or fill it when the snow texture is fetched.
- **APK size**: +4.6 MB raw GLB is small vs the v10 APK (~282–284 MB);
  still prune unused old GLBs before the next release build if size matters.
- No `project.godot`, `.gd`, `.tscn` or `.import` file was touched; no git
  commit/push was made. New files are untracked under `assets/v11/`.

## Integration notes (added during v11 integration)

- **Kenney colormap fix:** the City/Car kit GLBs reference a shared palette
  texture `Textures/colormap.png` (relative URI). The first import failed
  with "Resource file not found" because only the `.glb` files had been
  copied. Fixed by extracting each kit's own colormap from the kit zips
  (`/tmp/v11-probe/kenney_*.zip`, `Models/GLB format/Textures/colormap.png`):
  `assets/v11/cars/Textures/colormap.png` (Car Kit),
  `assets/v11/buildings/suburban/Textures/colormap.png` (City Kit Suburban),
  `assets/v11/buildings/commercial/Textures/colormap.png` (City Kit
  Commercial). Buildings were split into `suburban/` and `commercial/`
  subfolders so each kit keeps its own palette (the two palettes differ).
  Trees/props use vertex colours and need no texture. After the fix:
  `godot --headless --import` = 0 errors.
- **Placement:** `_build_v11_assets()` in `scripts/world_builder.gd`
  (seeded rng 1111): 16 tree species x 4 spots (jungle/park/wilderness),
  9 suburban houses, 6 commercial + 1 skyscraper in the city, 4 low-detail
  blocks in the industrial zone, 6 parked Kenney cars, 18 props
  (rocks/bushes/flowers/bench/bridge/canoe/log/mushroom/bamboo...).
  Self-test: `v11_models_placed` = 45 distinct files (>= 40 required).
