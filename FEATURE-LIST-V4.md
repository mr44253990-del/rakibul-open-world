# Feature List — v4 ("Rakibul Open World")

Status per feature: **Done** / **Partial** / **Not possible this session**
(with reason). Updated at the end of the v4 session after the self-test
and screenshot review.

## Map & world

| Feature | Status | Notes |
|---|---|---|
| 4 km x 4 km map (4000x4000 m) | Done | TerrainMath SIZE 4000, fog + distant filler |
| Road-clearance placement (no trees/buildings on roads) | Done | Segment-based distance, clearance check in every placement, self-test asserts 0 violations |
| 4-lane city roads (double yellow + lane markings) | Done | Double yellow strips + white dashes on avenues |
| Dirt / snow / desert roads | Done | Kept from v3, extended to the 4 km map |
| Winding mountain road | Done | Polyline road up the peak in road_segments() |
| Bridge over the lake | Done | Deck + pillars + railings, walkable collision |
| Hills / mountains | Done | Peak + second rock ridge |
| Cylinder (round) glass towers | Done | 2 cylinder towers + varied glass towers |
| Beach + sea with waves + foam | Done | East edge, sand, wave shader, foam strip, palms, umbrellas |
| Ferris wheel (rotating cabins, night lights) | Done | Rotates slowly, lights glow at night |
| Swimming | Done | Swim mode in water, slower speed, HUD hint |
| MultiMesh grass everywhere (no empty fields) | Done | ~2500 grass tufts, road-cleared |
| Park (benches, playground, NPCs playing) | Done | Park at (700,700) + beach promenade |
| Dense jungle | Done | Jungle + extra scatter trees |

## HUD / minimap / menus (English, liquid glass)

| Feature | Status | Notes |
|---|---|---|
| Satellite-style minimap (reference look) | Done | Parks, blocks, beach/sea, roads, N, player arrow, mission diamond, zoom +/- |
| All HUD text in English | Done | Mission banner, toasts, buttons, menus, death screen |
| Liquid-glass style on all panels/buttons | Done | One shared translucent style, rounded corners |
| Top-left portrait + time/sun + $ + Health bar | Done | Stylised avatar circle with "R" |
| Mission banner + distance | Done | Top-centre, English |
| Right-side Drive/Pause/Touch/Settings/Camera/Phone | Done | Drive is contextual (see below) |
| Speedometer + FPS display | Done | FPS toggle in Settings |
| Animated loading screen (progress + tips) | Done | Shows on start, then home screen |
| Home screen (Play / Continue / Settings / Quit) | Done | English, cinematic camera behind |
| Settings: Graphics, Sound, Mouse Sens, Day Speed, FPS | Done | Saved in ConfigFile |
| Contextual button (Drive/Swim/Shop/ATM/Enter/Shoot) | Done | Only visible when relevant, correct label/icon |

## Systems

| Feature | Status | Notes |
|---|---|---|
| Bank + ATM (withdraw cash) | Done | Bank building + 3 ATMs, ATM menu, balance/cash move |
| Gun shop (buy gun, ammo HUD, shoot) | Done | $300 gun, 60 ammo, gunshot sound, NPC/police reaction |
| Wanted stars 1→3 + police chase + helicopter | Done | Crime raises stars; police cars chase; heli at 3 stars; stars decay, faster when hidden indoors |
| Enterable houses/shops (5 interiors) | Done | Door → interior room (floor, furniture, light, NPC), exit door returns; hiding decays wanted |
| AI traffic (10 cars, always moving) | Done | 10 AI cars on city/beach/mountain/highway routes |
| NPC activities (walk/sit/play/phone/run/beach) | Done | Park play, beach sunbathing/walking |
| Realistic sounds (engine/horn/brake/gunshot/siren/waves/rain/birds/steps) | Partial | All procedural, no audio files; birds = ambient chirp tone, waves = looped noise — good enough, not recorded audio |
| Missions (6, English) | Done | Same chain as v3, translated |

## Not possible this session

| Feature | Status | Reason |
|---|---|---|
| AAA graphics (ray tracing, real reflections, SSR) | Not possible | GL Compatibility renderer has no SSR/planar reflection; low-poly stylised look is the ceiling |
| Real vehicle physics (suspension, damage model) | Not possible | Arcade CharacterBody cars; VehicleBody3D rework + tuning does not fit this session |
| NPCs boarding the bus / bus interior | Partial | Bus stops and waits, NPCs wait; boarding animation not done |
| Helicopter flyable | Not possible | Heli is ambient + wanted-3 patrol; flyable heli needs a flight model |
| Android APK / Linux export | Not possible this session | User explicitly said: **no Linux export this time**; no Android SDK on this VM |
| Mixamo animations | Not possible | Login failed before, no password; GLB built-in animations + procedural bob used instead |
| Full phone UI / inventory grid | Partial | Inventory panel lists items/money; phone is a toast + context panel, not a full smartphone OS |
| Real recorded audio | Not possible | No licensed recordings bundled; all sounds are procedural |
