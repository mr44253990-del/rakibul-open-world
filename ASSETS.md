# অ্যাসেট সোর্স ও লাইসেন্স (v3)

এই গেমের ভিজ্যুয়াল হয় আসল CC0/CC-BY অ্যাসেট, নয়তো কোড দিয়ে তৈরি। কোনো কপিরাইটেড বা পাইরেটেড অ্যাসেট ব্যবহার করা হয়নি। GTA VI-র লোগো/নাম/আর্ট গেমে ব্যবহার করা হয়নি (ট্রেডমার্ক) — শহরের নাম "Rakibul City" নিজের।

## 1. Poly Haven — PBR টেক্সচার — CC0
- **URL:** https://polyhaven.com
- **লাইসেন্স:** CC0 1.0 Universal — https://creativecommons.org/publicdomain/zero/1.0/
- **লোকাল কপি:** `assets/textures/polyhaven_<slug>/` — প্রতিটিতে albedo (diff) + normal (nor_gl) + roughness, 1K JPG
- **ব্যবহৃত টেক্সচার:**
  - `leafy_grass` — টেরেইনের ঘাস — https://polyhaven.com/a/leafy_grass
  - `dirt` — মাটি — https://polyhaven.com/a/dirt
  - `asphalt_01` — রাস্তা — https://polyhaven.com/a/asphalt_01
  - `coast_sand_01` — বালি — https://polyhaven.com/a/coast_sand_01
  - `dry_riverbed_rock` — পাথর — https://polyhaven.com/a/dry_riverbed_rock
  - `dark_wooden_planks` — কাঠ — https://polyhaven.com/a/dark_wooden_planks
  - `brick_4` — ইটের দেয়াল — https://polyhaven.com/a/brick_4
  - `clay_roof_tiles` — ছাদের টালি — https://polyhaven.com/a/clay_roof_tiles
  - `cobblestone_01` — মেলার পাথরের রাস্তা — https://polyhaven.com/a/cobblestone_01
- **কোথায়:** `scripts/world_builder.gd` → `_pbr_material()`

## 2. ambientCG — PBR টেক্সচার — CC0
- **URL:** https://ambientcg.com
- **লাইসেন্স:** CC0 1.0 Universal
- **লোকাল কপি:** `assets/textures/ambientcg_<id>/` (2K JPG zip থেকে এক্সট্রাক্ট করা: Color + NormalGL + Roughness + Displacement)
- **ডাউনলোড করা:** Grass001, Asphalt001, Rock001, Wood049
- **ব্যর্থ:** Dirt001 (সার্ভার সংযোগ ছিন্ন), Sand001 / Brick001 / Roofing001 (ভুল asset ID — 404)। Poly Haven-এর সমতুল্য টেক্সচারই গেমে ব্যবহৃত হয়েছে; ambientCG ফাইলগুলো রিজার্ভ হিসেবে রাখা আছে।
- **কোথায়:** সরাসরি ম্যাটেরিয়ালে ব্যবহৃত হয়নি (Poly Haven-ই যথেষ্ট ছিল) — দেখুন `assets/textures/`।

## 3. Poly Pizza — low-poly GLB মডেল — CC0 / CC-BY 3.0
- **URL:** https://poly.pizza
- **লাইসেন্স:** প্রতিটি মডেলের পাশে লেখা (CC0 1.0 অথবা CC-BY 3.0 — CC-BY মডেল ব্যবহারে ক্রেডিট দিতে হয়, তাই নিচে নির্মাতার নাম দেওয়া আছে)
- **ডাউনলোড পদ্ধতি:** poly.pizza-র পাবলিক সার্চ API (`/api/search/<q>?Page=N`, কী লাগে না) + মডেল পেজের ResourceID → `https://static.poly.pizza/<id>.glb.br`
- **লোকাল কপি:** `assets/poly-pizza/<category>/` (+ `<category>.json` ম্যানিফেস্ট)
- **নোট:** একই নামের মডেল একাধিকবার ডাউনলোড হলে ফাইল ওভাররাইট হয়েছে — যেমন ৩টি আলাদা "House" মডেলের মধ্যে শেষটি (burunduk) `House.glb` হিসেবে আছে; ৪টি "Bench"-এর মধ্যে শেষটি, ২টি "Lamp"-এর মধ্যে শেষটি, ২টি "Tree"-এর মধ্যে শেষটি (Quaternius) আছে। তাই ম্যানিফেস্টে ৪৪টি এন্ট্রি থাকলেও ডিস্কে আলাদা ফাইল ৩৭টি। গেমে ব্যবহৃত ফাইলের তালিকা নিচে।

### বাড়ি — `assets/poly-pizza/houses/` (১০টি আলাদা ফাইল)
- **House** — burunduk — CC-BY 3.0 — https://poly.pizza/m/xa9HeFAahI
- **Barn** — CreativeTrio — CC0 1.0 — https://poly.pizza/m/A6UkPq33aZ
- **Houses** — Quaternius — CC0 1.0 — https://poly.pizza/m/gEjAC1UvVU
- **Chalet** — Poly by Google — CC-BY 3.0 — https://poly.pizza/m/fOFK2hYBrbA
- **Two story house** — Kenney — CC0 1.0 — https://poly.pizza/m/hmXhiLDf8D
- **Fantasy House** — Quaternius — CC0 1.0 — https://poly.pizza/m/dcPho4SUA3
- **Cabin** — Poly by Google — CC-BY 3.0 — https://poly.pizza/m/dTSrDa0oz0a
- **Large Town House** — Quaternius — CC0 1.0 — https://poly.pizza/m/Sl3ZTrWRwn
- **Hut** — Quaternius — CC0 1.0 — https://poly.pizza/m/wxi3kAu5ey
- **house with no glass** — VR XRTIST — CC-BY 3.0 — https://poly.pizza/m/67Oj3JVwnFK
- (আরও দুটি "House" — Pixel CC-BY 3.0 https://poly.pizza/m/fdaqERLQCc ও Quaternius CC0 https://poly.pizza/m/vZ1CLbWmSx — একই ফাইলনামে ওভাররাইট হয়েছে, ডিস্কে নেই)

### গাছ — `assets/poly-pizza/trees/` (৯টি আলাদা ফাইল)
- **Oak Tree** — Esdras Paravizo — CC-BY 3.0 — https://poly.pizza/m/56cDueZB7TR
- **Pine** — Quaternius — CC0 1.0 — https://poly.pizza/m/Zt62gceKXZ
- **Palm Trees** — Quaternius — CC0 1.0 — https://poly.pizza/m/VYslw9DEi6
- **Dead tree** — Poly by Google — CC-BY 3.0 — https://poly.pizza/m/aPFov1IaCWu
- **Fall Tree V1** — Danni Bittman — CC-BY 3.0 — https://poly.pizza/m/0rx_H4qbwBp
- **Tree stump** — Poly by Google — CC-BY 3.0 — https://poly.pizza/m/cnDk3EzC3Gs
- **Tree Stump** — Jarlan Perez — CC-BY 3.0 — https://poly.pizza/m/2ohXf_yaPki
- **Tree** — Quaternius — CC0 1.0 — https://poly.pizza/m/t9KbsfYdXz (konta johanna-র একই নামের মডেল ওভাররাইট হয়েছে)
- **Trees & Rocks** — Sham Al Bdour — CC-BY 3.0 — https://poly.pizza/m/aAIOBNEaD5M (ডাউনলোড করা, গেমে ব্যবহৃত হয়নি — আকার অস্বাভাবিক বড়)

### ক্যারেক্টার — `assets/poly-pizza/characters/` (৮টি)
- **Stylized Character** — Zsky — CC-BY 3.0 — https://poly.pizza/m/tVqkTeQhCO — **Walk/Run/Idle/Jump/Wave অ্যানিমেশনসহ**
- **Cube Woman Character** — Quaternius — CC0 1.0 — https://poly.pizza/m/75ikp7NEDx — **Walk/Run/Idle/Wave অ্যানিমেশনসহ**
- **Block Character** — J-Toastie — CC-BY 3.0 — https://poly.pizza/m/ozSIyRIcIj — **Walk/Jump অ্যানিমেশনসহ**
- **Suit & Tie Guy** — Ian MacGillivray — CC-BY 3.0 — https://poly.pizza/m/cgdjE3cst7f
- **Character** — Cookies_Assets — CC-BY 3.0 — https://poly.pizza/m/alAfUm23MD
- **Voxel Character Male** — Antonio Garcia del Rio — CC-BY 3.0 — https://poly.pizza/m/eFDGg1depFs
- **Bunny Character** — Polygonal Mind — CC0 1.0 — https://poly.pizza/m/7UnugCc3jl — মেলায় মাসকট NPC (Shakil)
- **Cow Character** — Polygonal Mind — CC0 1.0 — https://poly.pizza/m/sWOZA820sH — গ্রামে গরু NPC (Nayeem)

### গাড়ি — `assets/poly-pizza/cars/` (৩টি)
- **Sports Car** — Quaternius — CC0 1.0 — https://poly.pizza/m/1mkmFkAz5v (লাল গাড়ি)
- **Car** — Quaternius — CC0 1.0 — https://poly.pizza/m/Cz6yDaUcM9 (নীল গাড়ি)
- **Police Car** — J-Toastie — CC-BY 3.0 — https://poly.pizza/m/TaH6bzuxoj (মেলার পুলিশ গাড়ি)

### v3 নতুন যান ও প্রপস — `assets/poly-pizza/v3/` (৫টি, এই সেশনে Poly Pizza API থেকে নামানো)
- **Truck** — Quaternius — CC0 1.0 — https://poly.pizza/m/cXw6oiFtZ8 — মালবাহী ট্রাক (GLB)
- **Bus** — Poly by Google — CC-BY 3.0 — https://poly.pizza/m/4CPpvEmrMoF — বড় বাস (GLB)
- **Pickup Truck** — Quaternius — CC0 1.0 — https://poly.pizza/m/qn4grQgHm8 — পিকআপ (GLB)
- **Cactus** — Poly by Google — CC-BY 3.0 — https://poly.pizza/m/9UCcl_W0Xq3 — মরুভূমির ক্যাকটাস (GLB)
- **Umbrella** — Poly by Google — CC-BY 3.0 — https://poly.pizza/m/ez4MoDQFgXz — বৃষ্টিতে NPC-র ছাতা (GLB)
- ডাউনলোড পদ্ধতি: মডেল পেজের preview URL থেকে ResourceID (UUID) নিয়ে `https://static.poly.pizza/<uuid>.glb` — সরাসরি `.glb.br` লিংকে 403 আসে, UUID-সহ `.glb` লিংক কাজ করে।

### মেলার প্রপস — `assets/poly-pizza/props/` (৬টি আলাদা ফাইল)
- **Wood Tent 1** — CircuitZ — CC0 1.0 — https://poly.pizza/m/nYk2EGaBNh (বাজারের স্টল)
- **Tent Frame** — Kenney — CC0 1.0 — https://poly.pizza/m/NBUHcJckRV
- **Lamp** — sirkitree — CC-BY 3.0 — https://poly.pizza/m/5V_1VoXNvgr
- **Lantern** — Kay Lousberg — CC0 1.0 — https://poly.pizza/m/CtHBJ1ufeW
- **Park Bench** — Sammy — CC-BY 3.0 — https://poly.pizza/m/3ytbP2GLb0b
- **Bench** — CMHT Oculus — CC-BY 3.0 — https://poly.pizza/m/5c0XBtFI9C2 (ডাউনলোড করা, গেমে Park Bench-ই ব্যবহৃত)

## 4. Kenney — City Kit (Roads) v2.2 — CC0
- **URL:** https://kenney.nl/assets/city-kit-roads
- **লাইসেন্স:** CC0 1.0 Universal
- **লোকাল কপি:** `assets/city-kit-roads/` (v1 থেকে)
- **ব্যবহৃত মডেল (GLB):** construction-cone, construction-barrier, dumpster, road-sign-empty, electricity-pole, light-curved
- **নোট:** v2-তে kenney.nl থেকে নতুন কিট (city-kit, nature-kit) ডাউনলোডের চেষ্টা করা হয়েছিল, কিন্তু সাইটটি curl-কে Error পেজ দেয় (বট-সুরক্ষা) — সরাসরি zip লিংক পাওয়া যায়নি। তাই নতুন বাড়ি/গাছ Poly Pizza থেকে নেওয়া হয়েছে; Kenney-র পুরনো প্রপস আগের মতোই আছে।

## 5. Quaternius — চেষ্টা করা হয়েছে, সরাসরি নেওয়া হয়নি
- **URL:** https://quaternius.com
- **ফলাফল:** সাইটের প্যাক পেজ থেকে সরাসরি zip লিংক মেলেনি (প্যাকগুলো Gumroad/itch.io হয়ে যায়)। তবে Quaternius-এর অনেক মডেল Poly Pizza-তে CC0 হিসেবে আছে — সেগুলোই ব্যবহার করা হয়েছে (House, Houses, Fantasy House, Large Town House, Hut, Palm Trees, Pine, Cube Woman Character, Car, Sports Car)।

## 6. Mixamo / Adobe — চেষ্টা করা হয়নি (v2, v3)
- **নির্দেশনা অনুযায়ী v2 ও v3-তে একদম চেষ্টা করা হয়নি।** v1-এ (2026-11-27) ইউজারের দেওয়া ডেমো Adobe অ্যাকাউন্ট দিয়ে চেষ্টা করে `invalid_client`-এ ব্যর্থ হয়েছিল; পাসওয়ার্ড কোথাও সেভ নেই, নতুন করে পাসওয়ার্ড চাওয়া হয়নি, লগইন করা হয়নি।
- **বিকল্প:** Poly Pizza-র rigged ক্যারেক্টারের ভেতরের walk/idle/run অ্যানিমেশন ব্যবহার করা হয়েছে (Stylized Character, Cube Woman, Block Character)।

## 7. কোড-জেনারেটেড অ্যাসেট (নিজস্ব, v3-সহ)
- **টেরেইন:** `TerrainMath` (FastNoiseLite) + `SurfaceTool` — 2000×2000 m মেশ, PBR ঘাস টেক্সচার + ভার্টেক্স টিন্ট; v3-তে মরুভূমি/বরফ টিন্ট ও বালির টিলা।
- **v3 কাচের টাওয়ার / স্কাইলাইন / বিলবোর্ড / হেলিকপ্টার / বরফ-পাইন / বাস স্টপ / সিঁড়ি:** কোডে তৈরি (glass material, neon Label3D "Rakibul City")।
- **v3 আপেল গাছ:** কোডে তৈরি (কাণ্ড + পাতা + লাল আপেল)।
- **v3 টায়ারের দাগ, বৃষ্টির কণা (GPUParticles3D), আবহাওয়া:** কোডে তৈরি।
- **Filler বিল্ডিং:** শুধু শহরের দূরের সারিতে কোড-বাক্স (ইট/ছাদ PBR টেক্সচারসহ) — মূল বাড়ি নয়।
- **গাড়ি (fallback):** GLB না পাওয়া গেলে কোড-গাড়ি (বর্তমানে ৩টি গাড়িই GLB)।
- **NPC (fallback):** GLB না পাওয়া গেলে কোড-শরীর (বর্তমানে ৮ জনই GLB)।
- **পানি:** `shaders/water.gdshader` — ঢেউ, Fresnel, স্বচ্ছতা।
- **আকাশ:** ProceduralSkyMaterial + কোডে আঁকা তারা/মেঘের টেক্সচার।
- **সাউন্ড:** `scripts/sound_manager.gd` — procedural AudioStreamWAV (ফুটস্টেপ, ইঞ্জিন লুপ, চাইম)।

## 8. ফন্ট — Noto Sans Bengali (OFL)
- **URL:** https://github.com/googlefonts/noto-fonts/blob/main/hinted/ttf/NotoSansBengali/NotoSansBengali-Regular.ttf
- **লাইসেন্স:** SIL Open Font License 1.1
- **লোকাল কপি:** `fonts/NotoSansBengali.ttf`
- **ব্যবহার:** HUD/মেনুর বাংলা টেক্সট। ল্যাটিন অক্ষরের ($, km/h, DAY) জন্য Godot-এর ডিফল্ট ফন্ট fallback হিসেবে সেট করা আছে।

## 4. v4 additions (this session — code-built, no new downloads)

No new GLB/texture files were downloaded in v4. Everything new is
code-built or reuses existing assets:

- **Beach/sea/ferris wheel/bridge/park/shops/interiors/grass** — built in
  code in `scripts/world_builder.gd` (meshes, Label3D signs, lights).
  Palms/benches reuse existing Poly Pizza GLBs (`Palm_Trees.glb`,
  `Park_Bench.glb`); shop interiors reuse `Character.glb`.
- **Water** — the existing `shaders/water.gdshader` is reused for the sea
  (different colours/wave speed) and the lake; the foam strip is a plain
  translucent plane.
- **Sounds** — all procedural (`scripts/sound_manager.gd`): gunshot,
  siren, horn, splash, waves, birdsong. No recorded audio, no licences
  needed.
- **No GTA VI assets** — no logo, name or art from GTA VI is used
  anywhere (trademark). The city is "Rakibul City".

## 9. v5 additions (2026-11-27)

No new files were downloaded in v5. Everything new is code-built or
reuses existing in-project assets:

- **Districts / farm / river / waterfall / mountains / rocks / grass /
  ferns / mushrooms / roundabout / signs / parking / bank upgrade** —
  built in code in `scripts/world_builder.gd`. Houses reuse
  `assets/poly-pizza/houses/House.glb`; palms reuse `Palm_Trees.glb`.
- **Wildlife** — code-built low-poly animals in `scripts/wildlife.gd`
  (box/cylinder bodies, antlers, wings, tail fins). No animal GLB.
- **Streaming / animation / graphics presets** — code only
  (`scripts/world_streaming.gd`, `scripts/animation_state.gd`,
  `scripts/settings.gd`).

### Download attempts that FAILED (honest record)
- **Poly Pizza API** (`api.poly.pizza/v1.1/search`): needs an API key —
  `{"error":"You need an API key to do that dingus"}`. No key exists.
- **Kenney Nature Kit direct zip**
  (`kenney.nl/media/pages/assets/nature-kit/37ac38a37b-1677698939/kenney_nature-kit.zip`):
  HTTP 403 (donation/session flow — needs a browser).
- **Guessed GitHub release URL** for Kenney assets: 404.
- **Mixamo:** not attempted (per instructions).
- Manual download (browser) for a later session:
  Kenney Nature Kit — https://kenney.nl/assets/nature-kit (CC0, 330+ models);
  Quaternius animated animals — https://quaternius.itch.io/lowpoly-animated-animals (CC0);
  Poly Pizza — https://poly.pizza (CC-BY 3.0, needs account/API for bulk).
  After downloading, place GLBs under `assets/poly-pizza/` (or
  `assets/kenney/`) with a `License.txt` and update this file.

## 10. v6 additions (2026-11-27)

No new files were downloaded in v6 (same download blocks as v5:
Poly Pizza API needs a key, Kenney direct zip is 403, Mixamo not
attempted per instructions). Everything new is code-built or reuses
existing in-project assets:

- **New vehicles** — code-built bodies in `scripts/car.gd`
  (`_build_code_body` kinds: motorcycle, bicycle, ambulance,
  firetruck, van, taxi). No vehicle GLB downloaded.
- **New sets (10 sets, 30+ props)** — all code-built in
  `scripts/v6_sets.gd`: construction (crane, scaffold, barriers,
  cement mixer, piles), gas station (canopy, 3 pumps, shop),
  market (3 stalls, fruit crates, umbrellas), park playground
  (slide, 2 swings, fountain, benches), bus station (shelter,
  timetable), hospital set (helipad, stretcher, cross sign),
  police station (block, sign, flag, barriers), farm set
  (tractor, hay bales, fences), beach set (lifeguard tower,
  umbrellas, surfboards), mountain set (cable-car towers, cabin,
  viewpoint). All placed road-clearance checked (0 violations).
- **Realistic roads** — code-built in `scripts/road_system.gd`:
  zebra crossings, stop lines, turn arrows, 8 road signs,
  guardrails, highway overpass, parking lot + 8 bays, pothole
  decals, gutters, sidewalks + curbs. Road PBR textures are the
  existing Poly Haven asphalt/dirt/sand/snow (see §1); no new
  texture was downloaded.
- **AI systems** — code only: `scripts/smart_ai.gd`
  (NavigationRegion3D + NavigationAgent3D, routines, talk, flee,
  perception, LOD), `scripts/traffic_ai_v2.gd`,
  `scripts/police_ai.gd`, `scripts/wildlife_ai.gd`,
  `scripts/world_events.gd`, `scripts/taxi_system.gd`,
  `scripts/v6_hud.gd`, `scripts/object_pool.gd`.
- **Shaders** — `shaders/wind.gdshader` (new, grass sway, applied
  to the grass MultiMesh); `shaders/water.gdshader` v2 (foam +
  stronger fresnel reflection added).
- **Sounds** — procedural only, in `scripts/sound_manager.gd`
  (surface footsteps, spatial 3D one-shots, rain ambience).
  No audio files.

## v7 — Poly Pizza bulk download (2026-11-27)

- **Source:** Poly Pizza (https://poly.pizza), via the official API search endpoint. Each model was downloaded from the `Download` GLB URL in the search response.
- **Total:** 148 models, 91.09 MB, in `assets/poly_pizza_v7/<category>/<name>.glb` (each file ≤ 5 MB, glTF magic verified).
- **Licences:** CC0 1.0 = 43 models, CC-BY 3.0 = 105 models. CC-BY models require creator credit — the full per-model list (name, Poly Pizza ID with link, licence, creator, category, path, size) is in `ASSETS-V7.md`.
- **Categories (43):** house 8, building 8, tree 8, car 8, character 8, tractor 5, animal 4, person 4, shop 4, truck 4, pine/palm/grass/flower/bush/rock/bicycle/motorcycle/police/dog/cat/bank/hospital/lamp/sign/fence/bridge/boat/fruit/market/bus 3 each, apple/bench/chair/crane/deer/fountain/lifeguard/mango/surfboard/table/trash/umbrella 2 each.
- **Placement:** `scripts/world_builder.gd` → `_build_v7_assets()` — houses in residential areas, shops/bank/hospital in the city, trees in jungle/park/wilderness (same model reused in many places), grass in fields, bicycles in the park, bins at roadsides, benches in the park/beach, boats on the lake/sea, figures in park/market/village. 114 distinct models were placed in the world (the rest were skipped by road clearance or zone retries).
- **Notes:** "All Poly Pizza models" literally cannot be downloaded (thousands of models, GBs, hours) — v7 took the best/needed models per category, target 120+, achieved 148. No API key is stored anywhere in the project.
- **No GTA assets:** no GTA logo, name or art is used anywhere in the game.
