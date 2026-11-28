# ASSETS-V9 — visual / ground-cover update (2026-11-28)

## New Poly Pizza downloads: NONE

The Poly Pizza API key is **not stored anywhere** in this project or in
the agent's context (see `POLY-PIZZA-TEST.md`: the key was supplied by
the user once for the validity test and was never written to a file).
The search endpoint returns 401 without it, so v9 could not download
any new models. **If the user sends the key again (or it is stored in
the Secure Vault), the planned downloads are: fern, clover, tall
grass tuft, wildflower, dune grass, palm sapling, moss rock.**

## What v9 uses instead (all already in the repo)

| Asset | Source | Licence | Used as |
|---|---|---|---|
| `assets/poly_pizza_v8/bush/bush.glb`, `bush_2.glb`, `bushes.glb` | Poly Pizza (v8 download) | CC0 / CC-BY 3.0, credited in ASSETS-V8.md | Jungle/valley/farm/park undergrowth, 500 instances each |
| `assets/poly_pizza_v8/grass/grass_green.glb`, `grass_patch.glb`, `grass_yellowing.glb` | Poly Pizza (v8 download) | CC0 / CC-BY 3.0, credited in ASSETS-V8.md | Undergrowth grass patches, 500 instances each |
| `assets/poly_pizza_v8/flower/flower.glb`, `flowers.glb`, `tulip_3.glb` | Poly Pizza (v8 download) | CC0 / CC-BY 3.0, credited in ASSETS-V8.md | Already placed by v8 clusters; v9 adds procedural flowers |

## Procedural assets (new in v9, no download needed)

| Asset | File | Description |
|---|---|---|
| Grass blade tuft mesh | built in `scripts/grass_system.gd` `_build_blade_mesh()` | 8 tapered quads/tuft, radially spread, 16 tris, UV.y = height factor |
| Grass terrain texture | built in `scripts/world_builder.gd` `_grass_terrain_texture()` | Procedural 512×512 vivid-green texture (blotches + blade streaks + flower dots); replaces the brown `leafy_grass` albedo (normal map kept) |
| Terrain shader | `shaders/terrain.gdshader` | Custom spatial shader: samples the green texture × vertex tint, then corrects by tint hue — warm tints (R−G) blend toward sand, near-white tints toward snow. Beach/desert/snow read correctly; grass zones untouched. (Normal map skipped: SurfaceTool terrain has no tangents.) |
| Desert relocation | `scripts/terrain_math.gd` `DESERT_CENTER` | (820,820) → (1350,650): the old disc covered the city park (700,700); the v9 terrain shader exposed it by rendering the park as sand. All desert systems move with `is_in_desert()`. |
| Grass wind shader | `shaders/grass.gdshader` | Ripple + travelling gust, tip-weighted sway, base→tip colour gradient × instance tint |
| Flower cross-quad mesh | `scripts/grass_system.gd` `_build_flower_mesh()` | 2 crossed quads, petal colour from instance COLOR |
| Ground-cover disc mesh | `scripts/grass_system.gd` `_build_ground_cover()` | Flat clover/leaf discs (CylinderMesh), dark green + dry-brown variants |

## Reference images (target look, supplied by the user)

- `reference-images/media-generation-ref-grass-field-0-*.webp` — dense low-poly grass field, wind-bent blades, clover + tiny white/yellow/purple flowers, golden-hour light.
- `reference-images/media-generation-ref-city-street-0-*.webp` — golden-hour city street: glass balconies, neon shop signs, palm trees, grass verges.
- `reference-images/media-generation-ref-forest-0-*.webp` — dense jungle: ferns, fallen logs, undergrowth, god-rays, dirt path.
- `reference-images/media-generation-ref-beach-0-*.webp` — turquoise sea, sand with dune grass, palms, promenade with lamps/benches, umbrellas.

## Counts (HIGH preset, self-test verified)

- Grass blade tufts: 77,995 — 47,995 in 64 chunks (zone-weighted) + 30,000 in 10 hero lawns (3,000 each; was 2,500 cone tufts in v4)
- Flowers: 4,000 procedural + 800 v4-UI + v8 clusters
- Ground-cover discs: 1,500
- Undergrowth GLB instances: ~3,000 (6 models × 500)
