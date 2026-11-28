# IMAGE ANALYSIS — v10 (Stream B: স্কাইবক্স + ভেজিটেশন/প্রপ পলিশ)

তারিখ: 2026-11-28 | ভিত্তি: `screenshots/v9_0.png` – `v9_11.png` (১২টি) + `reference-images/` (৭টি টার্গেট লুক)
আগের v9 সাফল্য: কাছের ঘাস এখন ঘন ও ভালো (v9_0, v9_2) — সমস্যা মূলত মাঝারি/দূরের দূরত্ব, আকাশ, আর রাত।

## টার্গেট লুক (reference-images থেকে)
- **grass-field**: ঘাসের উচ্চতা/রঙে ভ্যারিয়েশন + সাদা/বেগুনি wildflower + clover প্যাচ + গোল ছাতার মতো গাছ।
- **forest**: ঘন জঙ্গল — নানা প্রজাতির গাছ, ফার্ন/ঝোপ, মাটিতে পড়া ডাল, গভীর ছায়া।
- **city-street**: রাস্তার ধারে পাম সারি, planter, street lamp, golden-hour মেঘ, দোকানপাটের উষ্ণ আলো।
- **beach**: বালিতে dune grass, রঙিন ছাতা + চেয়ার, promenade-এ lamp + bench + পাম।
- **night-sky**: ঘন তারা + diagonal Milky Way ব্যান্ড (বেগুনি-নীল) + বড় crater-ওয়ালা চাঁদ + শহরের উষ্ণ আলো।
- **satellite-map / airport-island**: দ্বীপ/উপকূলের আকৃতি, রাস্তা-ঘাস-বালির স্পষ্ট zonation।

## ছবি ধরে সমস্যা (১২টি ছবি, মোট ২৭টি সমস্যা)

### v9_0 — hero lawn, 10:04 AM
1. কাছের ঘাস ভালো, কিন্তু horizon পুরো ফাঁকা — একটানা সমতল সবুজ, মাঝদূরত্বে একটাও গাছ/ঝোপ নেই।
2. আকাশ ফ্যাকাশে সমতল নীল, একটাও মেঘ নেই।
3. দূরে ২টি সাদা blob (পাথর?) — কী বোঝা যায় না।
- **ফিক্স:** মাঝদূরত্বে গাছের ক্লাস্টার + gap grass patch; মেঘ ১২ → ২০।

### v9_1 — city park
4. বাদামি বিল্ডিং: সমতল facade, সাদা সমতল ছাদ, জানালা শুধু সাদা আয়তক্ষেত্র — অবাস্তব।
5. ছাদের ওপর বিশাল ধূসর statue-এর পা ভাসছে — স্কেল/প্লেসমেন্ট ভুল দেখায়।
6. গাছ সব একই flat-top আকৃতি, পুনরাবৃত্তি স্পষ্ট; পার্কে bench/lamp চোখে পড়ে না।
7. "CITY PARK" ভাসমান টেক্সট।
- **ফিক্স (v10 scope):** পার্কে নানা প্রজাতির গাছ + bench + lamp + planter; বিল্ডিং/statue এই stream-এর বাইরে (নোট)।

### v9_2 — jungle/forest
8. সব গাছ একই flat-top ছাতা আকৃতি — প্রজাতির ভ্যারিয়েশন নেই।
9. ঘাস একই উচ্চতা/একই রঙ — reference forest-এর মতো undergrowth নেই।
10. আকাশ সম্পূর্ণ খালি।
- **ফিক্স:** oak/pine/palm/coconut মিক্স + jungle undergrowth (bush/grass patch) + মেঘ।

### v9_3 — golden hour, 5:03 PM
11. ঘাস ধুয়ে যাওয়া ফ্যাকাশে lime-হলুদ — golden hour-এও রঙের গভীরতা নেই।
12. মেঘ মাত্র ৩টি ছোট সাদা blob।
13. গোলাপি গাছ অবাস্তব রঙ; দূরের horizon ফাঁকা।
- **ফিক্স:** দিনের আকাশ richer gradient + sunset horizon glow + মেঘে warm tint; গাছের রঙ ভ্যারিয়েশন স্বাভাবিক সীমায়।

### v9_4 — beach
14. বালির strip সম্পূর্ণ ফাঁকা — dune grass, ছাতা, কিছুই নেই; মাত্র ১টি বাড়ি + ১টি পাম।
15. রাস্তার দুই ধার খালি (verge নেই)।
- **ফিক্স:** beach dune grass + ৬টি ছাতা + promenade পাম সারি + road verge grass।

### v9_5 — city avenue (রাস্তার ভিউ)
16. বিল্ডিংগুলো সমতল ধূসর বাক্স, কোনো detail নেই।
17. রাস্তার verge খালি সবুজ strip — streetlight/planter/গাছ নেই (reference city-street-এর বিপরীত)।
18. আকাশ খালি; গাড়ি বাক্সের মতো (scope-এর বাইরে)।
- **ফিক্স:** avenue/promenade-এ পাম + street lamp (emissive + OmniLight) + verge grass।

### v9_6 — farmland
19. বিশাল সমতল সবুজ মাঠ, মাঝে শুধু ১টি দূরের বাড়ি।
20. ডান ধারের কাঠের কাঠামো অসমাপ্ত দেখায় (scope-এর বাইরে)।
- **ফিক্স:** farm-এর ফাঁকা জায়গায় gap grass + ফলের গাছের বাইরে oak/rock ক্লাস্টার।

### v9_7 — rocky field
21. ফ্যাকাশে ধূসর পাথরের blob ছড়ানো, ঘাস একরকম, একটাও গাছ নেই।
- **ফিক্স:** পাথরে scale/রঙ ভ্যারিয়েশন + আশেপাশে bush + দূরে গাছ।

### v9_8 — open field
22. একটিমাত্র কমলা ছাদের বাড়ি, horizon পুরো খালি, ঘাস পুনরাবৃত্তিমূলক।
- **ফিক্স:** gap grass patch + মাঝদূরত্বে গাছের ক্লাস্টার।

### v9_9 — hill
23. পাহাড়ে মাত্র ২-৩টি গাছ, বাকি পুরো ঢাল খালি।
- **ফিক্স:** hill/mountain ঢালে pine/oak ক্লাস্টার + rock।

### v9_10 — golden hour, 5:04 PM
24. ঘাস ফ্যাকাশে হলুদ-সবুজ, আকাশ pink gradient কিন্তু সমতল, মেঘ শূন্য, সাদা blob পাথর।
- **ফিক্স:** v9_3-এর মতো — richer sky + মেঘ + গাছ।

### v9_11 — রাত, 9:03 PM (সবচেয়ে দুর্বল)
25. তারা কম ও খুব ছোট, আকাশ একদম কালো — Milky Way নেই, চাঁদ দেখাই যায় না।
26. রাস্তা গাঢ় নীল, বিল্ডিং কালো বাক্স, রাস্তায় একটাও আলোর glow নেই।
27. Minimap ফ্যাকাশে (HUD scope — এই stream-এর বাইরে)।
- **ফিক্স:** তারা ৯০০ → ৩০০০ (রঙিন, brightness ভ্যারিয়েশন), Milky Way ব্যান্ড, বড় crater-চাঁদ, shooting star, street lamp glow।

## v10 Stream B-তে যা করা হলো (ফিক্স-তালিকা)
| # | ফিক্স | কোথায় |
|---|-------|--------|
| F1 | তারা ৩০০০, 2048×1024 texture, সাদা/নীলাভ/হলুদাভ + brightness ভ্যারিয়েশন | `scripts/day_night.gd` |
| F2 | Milky Way ব্যান্ড (diagonal purple-blue + dense star cluster), রাতে fade-in | `scripts/day_night.gd` |
| F3 | চাঁদ বড় (quad 120 m) + procedural crater texture | `scripts/day_night.gd` |
| F4 | Shooting star — রাতে ৯–২৮ সেকেন্ড পরপর আকাশ জুড়ে streak | `scripts/day_night.gd` |
| F5 | দিনের আকাশ richer gradient + মেঘ ১২ → ২০, ভিন্ন size/height, golden-hour warm tint | `scripts/day_night.gd` |
| F6 | Sunset horizon glow (উষ্ণ horizon + sky energy boost) | `scripts/day_night.gd` |
| F7 | Avenue/promenade/South Town-এ পাম সারি (Poly Pizza GLB reuse, scale/rotation/color ভ্যারিয়েশন) | `scripts/v10_vegetation.gd` |
| F8 | GrassSystem zone-এর বাইরে ফাঁকা জায়গায় ছোট MultiMesh grass patch | `scripts/v10_vegetation.gd` |
| F9 | রাস্তার পাশে grass verge (road segment ধরে offset) | `scripts/v10_vegetation.gd` |
| F10 | পার্কে গাছ + planter + bench + lamp | `scripts/v10_vegetation.gd` |
| F11 | সৈকতে dune grass + ৬টি ছাতা + promenade পাম | `scripts/v10_vegetation.gd` |
| F12 | Jungle undergrowth + hill/mountain গাছ + rock ক্লাস্টার | `scripts/v10_vegetation.gd` |
| F13 | রাতের আলো: emissive lamp bulb + সীমিত ৮টি OmniLight (night_factor-এ জ্বলে/নেভে) | `scripts/v10_vegetation.gd` |
| F14 | সব placement: `TerrainMath.is_clear_of_road` + পানিতে নয় + terrain height sampling | `scripts/v10_vegetation.gd` |

## এই stream-এর বাইরে (অন্য stream / পরে)
- বিল্ডিং facade/roof detail, ভাসমান statue-পা, "CITY PARK" টেক্সট, গাড়ির মডেল, minimap রঙ — v10 Stream B-এর scope নয়।
- রাতের আকাশের টার্গেট (night-sky reference) AAA মানের নয় — low-poly স্টাইলের মধ্যেই উন্নতি, কারণ প্রোজেক্ট low-poly।
