class_name TerrainMath
extends RefCounted
## Shared, deterministic terrain height function for the 4km x 4km v4 map.
## Every system (player, cars, NPCs, trees, buildings, minimap) samples the
## same function, so visuals and physics always agree.
## v4: SIZE 4000. Road distance is computed against the actual road
## segments (point-to-segment), so ONE function is the source of truth for
## road clearance everywhere: is_clear_of_road() is the mandatory check
## for every tree / building / prop placement, and the self-test asserts
## zero placements on any road.

const SIZE := 4000.0
const HALF := 2000.0
const WATER_LEVEL := -0.5

# ---- zones (x, z) ----
const CITY_CENTER := Vector2(400.0, 400.0)
const CITY_RADIUS := 280.0
const VILLAGE_CENTER := Vector2(-550.0, 450.0)
const VILLAGE_RADIUS := 180.0
const JUNGLE_CENTER := Vector2(-550.0, -550.0)
const JUNGLE_RADIUS := 400.0
const LAKE_CENTER := Vector2(-150.0, -700.0)
const LAKE_RADIUS := 200.0
const PEAK := Vector2(650.0, -650.0)
const PEAK_HEIGHT := 42.0
const PEAK_SIGMA := 190.0
const PEAK2 := Vector2(-1400.0, 1400.0)
const PEAK2_HEIGHT := 30.0
const PEAK2_SIGMA := 220.0
# v3 biomes: desert (south-east corner) + snow (north-west corner).
# v9: desert centre moved (820,820) -> (1350,650). The old centre put
# the desert disc over the city park (700,700): the old brown texture
# x sand tint rendered dark green so nobody noticed, but the v9 terrain
# shader correctly renders sand tints as sand — and the park turned
# into a desert. The new centre clears the park (652 m), the city,
# Town2 (515 m) and the beach, and sits in open south-east wilderness.
const DESERT_CENTER := Vector2(1350.0, 650.0)
const DESERT_RADIUS := 260.0
const SNOW_CENTER := Vector2(-820.0, -820.0)
const SNOW_RADIUS := 240.0
# v4 beach + sea: east edge of the map.
const BEACH_CENTER := Vector2(1850.0, 0.0)
const BEACH_RADIUS := 320.0
const SEA_X := 1780.0 # x > SEA_X is open sea
# v5 zones: second town, suburb, farm, industrial, hidden valley.
const TOWN2_CENTER := Vector2(1100.0, 1100.0)
const TOWN2_RADIUS := 220.0
const SUBURB_CENTER := Vector2(-200.0, 1100.0)
const SUBURB_RADIUS := 220.0
const FARM_CENTER := Vector2(-1150.0, 150.0)
const FARM_RADIUS := 280.0
const INDUSTRIAL_CENTER := Vector2(1150.0, -1150.0)
const INDUSTRIAL_RADIUS := 240.0
const VALLEY_CENTER := Vector2(-1600.0, -1600.0)
const VALLEY_RADIUS := 180.0
const PEAK3 := Vector2(1500.0, 1500.0) # south-east ridge peak
const PEAK3_HEIGHT := 26.0
const PEAK3_SIGMA := 200.0
# v5 river: mountain peak -> lake (polyline), ~20 m wide channel.
const RIVER_A := Vector2(650.0, -650.0)
const RIVER_B := Vector2(300.0, -680.0)
const RIVER_C := Vector2(-150.0, -700.0) # = LAKE_CENTER
# Mela / bazaar street: z = -150, x from -50 to 650.
const MELA_Z := -150.0
const MELA_X0 := -50.0
const MELA_X1 := 650.0
# v10 Stream A: main airport + island (east sea).
const AIRPORT_CENTER := Vector2(900.0, 1400.0)
const AIRPORT_RADIUS := 340.0
const AIRPORT_HEIGHT := 0.4
const ISLAND_CENTER := Vector2(2600.0, -100.0)
const ISLAND_RADIUS := 420.0
const ISLAND_STRETCH_X := 1.15
# Island runway footprint (flattened to ISLAND_RUNWAY_HEIGHT).
const ISLAND_RUNWAY_RECT := Rect2(2400.0, -120.0, 400.0, 40.0)
const ISLAND_RUNWAY_HEIGHT := 3.0

static var _noise: FastNoiseLite = null


static func _get_noise() -> FastNoiseLite:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 12345
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise.frequency = 0.008
		_noise.fractal_octaves = 4
		_noise.fractal_gain = 0.5
	return _noise


static func height_at(x: float, z: float) -> float:
	var n := _get_noise()
	var h := (n.get_noise_2d(x, z) * 0.5 + 0.5) * 5.0
	h += (n.get_noise_2d(x * 0.23 + 40.0, z * 0.23 - 17.0) * 0.5 + 0.5) * 1.4
	# Flatten inside the city.
	var dc := Vector2(x, z).distance_to(CITY_CENTER)
	var city_mask := clampf((dc - CITY_RADIUS) / 70.0, 0.0, 1.0)
	h = lerpf(0.3, h, city_mask)
	# Flatten the village.
	var dv := Vector2(x, z).distance_to(VILLAGE_CENTER)
	var vil_mask := clampf((dv - VILLAGE_RADIUS) / 60.0, 0.0, 1.0)
	h = lerpf(0.5, h, vil_mask)
	# v3: flatten desert + snow zones, add sand dunes in the desert.
	var dd := Vector2(x, z).distance_to(DESERT_CENTER)
	if dd < DESERT_RADIUS:
		h = lerpf(0.6, h, clampf((dd - DESERT_RADIUS * 0.6) / 80.0, 0.0, 1.0))
		h += (n.get_noise_2d(x * 0.03 + 7.0, z * 0.03 - 2.0) * 0.5 + 0.5) * 2.2
	var ds := Vector2(x, z).distance_to(SNOW_CENTER)
	if ds < SNOW_RADIUS:
		h = lerpf(1.2, h, clampf((ds - SNOW_RADIUS * 0.6) / 80.0, 0.0, 1.0))
	# v5: flatten farm / town2 / suburb / industrial so buildings sit level.
	for c in [FARM_CENTER, TOWN2_CENTER, SUBURB_CENTER, INDUSTRIAL_CENTER]:
		var d2 := Vector2(x, z).distance_to(c)
		var r2 := 240.0 if c == FARM_CENTER else 220.0
		if d2 < r2:
			h = lerpf(0.5, h, clampf((d2 - r2 * 0.6) / 80.0, 0.0, 1.0))
	# v5 river channel: carve a shallow valley along PEAK->LAKE polyline.
	var dr := minf(_seg_dist(Vector2(x, z), RIVER_A, RIVER_B), _seg_dist(Vector2(x, z), RIVER_B, RIVER_C))
	if dr < 60.0:
		h = lerpf(-2.5, h, smoothstep(12.0, 60.0, dr))
	# v5 third peak (south-east ridge) + hidden valley floor flatten.
	var dp3 := Vector2(x, z).distance_to(PEAK3)
	h += PEAK3_HEIGHT * exp(-(dp3 * dp3) / (2.0 * PEAK3_SIGMA * PEAK3_SIGMA))
	var dv3 := Vector2(x, z).distance_to(VALLEY_CENTER)
	if dv3 < VALLEY_RADIUS:
		h = lerpf(2.0, h, clampf((dv3 - VALLEY_RADIUS * 0.5) / 70.0, 0.0, 1.0))
	# v4 beach: flat coastal plain, then the sea floor drops away.
	if x > 1500.0:
		var beach_flat := clampf((x - 1500.0) / 200.0, 0.0, 1.0)
		h = lerpf(h, 0.5, beach_flat)
		h = lerpf(h, -4.5, smoothstep(1720.0, 1900.0, x))
	# Flatten the mela street (a flat strip).
	var mela_d := absf(z - MELA_Z)
	if x > MELA_X0 - 30.0 and x < MELA_X1 + 30.0:
		var mela_mask := clampf((mela_d - 22.0) / 30.0, 0.0, 1.0)
		h = lerpf(0.4, h, mela_mask)
	# Flatten along the main roads.
	h = lerpf(0.3, h, clampf((_dist_to_road(x, z) - 8.0) / 25.0, 0.0, 1.0))
	# Mountain peaks (gaussian bumps).
	var dp := Vector2(x, z).distance_to(PEAK)
	h += PEAK_HEIGHT * exp(-(dp * dp) / (2.0 * PEAK_SIGMA * PEAK_SIGMA))
	var dp2 := Vector2(x, z).distance_to(PEAK2)
	h += PEAK2_HEIGHT * exp(-(dp2 * dp2) / (2.0 * PEAK2_SIGMA * PEAK2_SIGMA))
	# v5: re-carve the river AFTER the peaks, so the channel actually
	# cuts through the mountain (otherwise the peak gaussian buries
	# the river and its water planes under 40 m of rock).
	var dr2 := minf(_seg_dist(Vector2(x, z), RIVER_A, RIVER_B), _seg_dist(Vector2(x, z), RIVER_B, RIVER_C))
	if dr2 < 60.0:
		h = lerpf(-2.5, h, smoothstep(12.0, 60.0, dr2))
	# Lake basin.
	var dl := Vector2(x, z).distance_to(LAKE_CENTER)
	var lake_mask := 1.0 - smoothstep(LAKE_RADIUS * 0.45, LAKE_RADIUS, dl)
	h = lerpf(h, -4.0, lake_mask)
	# v10: flatten the main airport (city-flatten pattern: fully flat
	# inside the radius, 70 m blend outside it).
	var da := Vector2(x, z).distance_to(AIRPORT_CENTER)
	h = lerpf(AIRPORT_HEIGHT, h, clampf((da - AIRPORT_RADIUS) / 70.0, 0.0, 1.0))
	# v10: island override (the beach/sea flatten above would otherwise
	# bury the island, since it sits at x > 1780).
	var di := island_dist(x, z)
	if di < ISLAND_RADIUS:
		var t := clampf(di / ISLAND_RADIUS, 0.0, 1.0)
		var island_h := lerpf(4.5, 0.6, smoothstep(0.0, 1.0, t))
		# Beach factor: 1 on land (inside ~75% of the radius), 0 at the
		# rim, so the island rises out of the -5 m sea floor.
		var beach := 1.0 - smoothstep(0.75, 1.0, t)
		h = lerpf(-5.0, island_h, beach)
	# v10: flatten the island runway strip to a constant height — AFTER
	# the island override, or the island dome (4.5 m at the centre)
	# would leave the runway sloped.
	if ISLAND_RUNWAY_RECT.has_point(Vector2(x, z)):
		h = ISLAND_RUNWAY_HEIGHT
	else:
		var rx := maxf(ISLAND_RUNWAY_RECT.position.x - x, 0.0) + maxf(x - ISLAND_RUNWAY_RECT.end.x, 0.0)
		var rz := maxf(ISLAND_RUNWAY_RECT.position.y - z, 0.0) + maxf(z - ISLAND_RUNWAY_RECT.end.y, 0.0)
		var rd := Vector2(rx, rz).length()
		if rd < 40.0:
			h = lerpf(ISLAND_RUNWAY_HEIGHT, h, clampf(rd / 40.0, 0.0, 1.0))
	return h


## v10: elliptical distance to the island centre (egg-shaped: stretched
## 1.15x on the x axis). 0 at the centre, ISLAND_RADIUS at the rim.
static func island_dist(x: float, z: float) -> float:
	var dx := (x - ISLAND_CENTER.x) / ISLAND_STRETCH_X
	var dz := z - ISLAND_CENTER.y
	return Vector2(dx, dz).length()


static func is_in_island(x: float, z: float) -> bool:
	return island_dist(x, z) < ISLAND_RADIUS


static func is_island_beach(x: float, z: float) -> bool:
	var d := island_dist(x, z)
	return d >= 300.0 and d < ISLAND_RADIUS


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var denom := ab.length_squared()
	if denom < 0.001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / denom, 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _dist_to_road(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var d := 99999.0
	for seg in road_segments():
		d = minf(d, _seg_dist(p, seg[0], seg[1]))
	return d


## v4 road clearance: distance from (x,z) to the nearest road centreline.
static func road_clearance(x: float, z: float) -> float:
	return _dist_to_road(x, z)


## Mandatory placement check: nothing may be placed within `clearance`
## metres of a road centreline (roads are up to ~14 m wide, so 9 m is
## the safe minimum for trees/buildings).
static func is_clear_of_road(x: float, z: float, clearance: float = 9.0) -> bool:
	return _dist_to_road(x, z) >= clearance


static func is_in_city(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(CITY_CENTER) < CITY_RADIUS


static func is_in_village(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(VILLAGE_CENTER) < VILLAGE_RADIUS


static func is_in_jungle(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(JUNGLE_CENTER) < JUNGLE_RADIUS


static func is_in_lake(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(LAKE_CENTER) < LAKE_RADIUS


static func is_in_desert(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(DESERT_CENTER) < DESERT_RADIUS


static func is_in_snow(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(SNOW_CENTER) < SNOW_RADIUS


static func is_in_beach(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(BEACH_CENTER) < BEACH_RADIUS


# ---- v5 zone helpers ----
static func is_in_town2(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(TOWN2_CENTER) < TOWN2_RADIUS

static func is_in_suburb(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(SUBURB_CENTER) < SUBURB_RADIUS

static func is_in_farm(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(FARM_CENTER) < FARM_RADIUS

static func is_in_industrial(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(INDUSTRIAL_CENTER) < INDUSTRIAL_RADIUS

static func is_in_valley(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(VALLEY_CENTER) < VALLEY_RADIUS

static func is_in_river(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	return minf(_seg_dist(p, RIVER_A, RIVER_B), _seg_dist(p, RIVER_B, RIVER_C)) < 16.0

static func is_in_wilderness(x: float, z: float) -> bool:
	# Not city/village/jungle/farm/town/beach/desert/snow: the in-between
	# wild land that v5 fills with scattered trees, rocks and grass.
	return not (is_in_city(x, z) or is_in_village(x, z) or is_in_jungle(x, z)
		or is_in_farm(x, z) or is_in_town2(x, z) or is_in_suburb(x, z)
		or is_in_industrial(x, z) or is_in_beach(x, z) or is_in_desert(x, z)
		or is_in_snow(x, z) or is_in_lake(x, z) or is_in_sea(x, z))


static func is_in_sea(x: float, z: float) -> bool:
	return x > SEA_X


static func is_in_water(x: float, z: float) -> bool:
	return (is_in_lake(x, z) or is_in_sea(x, z)) and height_at(x, z) < WATER_LEVEL + 0.4


static func is_on_dirt_road(x: float, z: float) -> bool:
	# Dirt roads only in desert / snow / village ring.
	return (is_in_desert(x, z) or is_in_snow(x, z) or is_in_village(x, z)) and is_on_road(x, z)


static func is_on_road(x: float, z: float) -> bool:
	return _dist_to_road(x, z) < 6.0


static func is_on_mela(x: float, z: float) -> bool:
	return x > MELA_X0 and x < MELA_X1 and absf(z - MELA_Z) < 22.0


## Road segments for the minimap / full map / clearance: [from, to, width].
static func road_segments() -> Array:
	var segs: Array = [
		# Cross highways across the whole 4 km map.
		[Vector2(0, -1900), Vector2(0, 1900), 9.0],
		[Vector2(-1900, 0), Vector2(1600, 0), 9.0], # ends at the beach promenade, never crosses the sea
		# Outer ring road.
		[Vector2(-1500, -1500), Vector2(1500, -1500), 8.0],
		[Vector2(1500, -1500), Vector2(1500, 1500), 8.0],
		[Vector2(1500, 1500), Vector2(-1500, 1500), 8.0],
		[Vector2(-1500, 1500), Vector2(-1500, -1500), 8.0],
	]
	# City grid (4-lane avenues: x=400 and z=400 are the wide ones).
	for rx in [250.0, 400.0, 550.0]:
		segs.append([Vector2(rx, 120), Vector2(rx, 680), 14.0 if rx == 400.0 else 8.0])
	for rz in [250.0, 400.0, 550.0]:
		segs.append([Vector2(120, rz), Vector2(680, rz), 14.0 if rz == 400.0 else 8.0])
	segs.append([Vector2(MELA_X0, MELA_Z), Vector2(MELA_X1, MELA_Z), 14.0])
	# Village ring road (square ring).
	var v := VILLAGE_CENTER
	var r := 120.0
	segs.append([Vector2(v.x - r, v.y - r), Vector2(v.x + r, v.y - r), 6.0])
	segs.append([Vector2(v.x + r, v.y - r), Vector2(v.x + r, v.y + r), 6.0])
	segs.append([Vector2(v.x + r, v.y + r), Vector2(v.x - r, v.y + r), 6.0])
	segs.append([Vector2(v.x - r, v.y + r), Vector2(v.x - r, v.y - r), 6.0])
	# v3 dirt roads in the desert + snow zones.
	segs.append([Vector2(820, 560), Vector2(820, 1080), 7.0])
	segs.append([Vector2(560, 820), Vector2(1080, 820), 7.0])
	segs.append([Vector2(-820, -1080), Vector2(-820, -580), 7.0])
	segs.append([Vector2(-1080, -820), Vector2(-580, -820), 7.0])
	# v4: beach promenade road (north-south along the sand).
	segs.append([Vector2(1650, -700), Vector2(1650, 700), 9.0])
	segs.append([Vector2(1200, 0), Vector2(1650, 0), 9.0])
	# v4: bridge across the lake (east-west at z=-700).
	segs.append([Vector2(-350, -700), Vector2(50, -700), 8.0])
	# v4: winding mountain road up the peak (polyline).
	var mtn: Array[Vector2] = [
		Vector2(300, -300), Vector2(450, -450), Vector2(600, -500),
		Vector2(700, -620), Vector2(650, -650), Vector2(780, -720),
	]
	for i in range(mtn.size() - 1):
		segs.append([mtn[i], mtn[i + 1], 6.0])
	# v4: road to the second peak (south-west ridge).
	segs.append([Vector2(-900, 900), Vector2(-1400, 1400), 6.0])
	# v4: park + jungle access roads.
	segs.append([Vector2(680, 400), Vector2(1100, 700), 7.0])
	segs.append([Vector2(-300, -300), Vector2(-550, -550), 7.0])
	# v5: second town grid (South Town) + suburb streets.
	segs.append([Vector2(1100, 880), Vector2(1100, 1320), 8.0])
	segs.append([Vector2(880, 1100), Vector2(1320, 1100), 8.0])
	segs.append([Vector2(950, 880), Vector2(950, 1320), 6.0])
	segs.append([Vector2(1250, 880), Vector2(1250, 1320), 6.0])
	segs.append([Vector2(-200, 880), Vector2(-200, 1320), 7.0])
	segs.append([Vector2(-420, 1100), Vector2(20, 1100), 7.0])
	# v5: farm roads (dirt) + industrial roads.
	segs.append([Vector2(-1150, -130), Vector2(-1150, 430), 7.0])
	segs.append([Vector2(-1430, 150), Vector2(-870, 150), 7.0])
	segs.append([Vector2(1150, -1390), Vector2(1150, -910), 8.0])
	segs.append([Vector2(910, -1150), Vector2(1390, -1150), 8.0])
	# v5: hidden-valley access road (dirt) + river bridge (east-west).
	segs.append([Vector2(-1500, -1500), Vector2(-1600, -1600), 6.0])
	segs.append([Vector2(150, -680), Vector2(450, -680), 7.0])
	# v5: highway spur to the second town + industrial spur.
	segs.append([Vector2(1500, 1100), Vector2(1320, 1100), 9.0])
	segs.append([Vector2(1150, -1500), Vector2(1150, -1390), 9.0])
	# v10: airport spur — ring road (z=1500) to the airport (900,1400).
	segs.append([Vector2(900, 1500), Vector2(900, 1400), 8.0])
	return segs


## Zones for the minimap: [center Vector2, radius, color, name].
static func zones() -> Array:
	return [
		[CITY_CENTER, CITY_RADIUS, Color(0.55, 0.55, 0.6, 0.35), "City"],
		[VILLAGE_CENTER, VILLAGE_RADIUS, Color(0.7, 0.6, 0.35, 0.3), "Village"],
		[JUNGLE_CENTER, JUNGLE_RADIUS, Color(0.15, 0.45, 0.15, 0.35), "Jungle"],
		[LAKE_CENTER, LAKE_RADIUS, Color(0.1, 0.4, 0.6, 0.5), "Lake"],
		[PEAK, 190.0, Color(0.5, 0.45, 0.4, 0.35), "Mountain"],
		[DESERT_CENTER, DESERT_RADIUS, Color(0.85, 0.7, 0.4, 0.4), "Desert"],
		[SNOW_CENTER, SNOW_RADIUS, Color(0.92, 0.94, 0.98, 0.45), "Snow"],
		[BEACH_CENTER, BEACH_RADIUS, Color(0.9, 0.82, 0.55, 0.45), "Beach"],
		[TOWN2_CENTER, TOWN2_RADIUS, Color(0.6, 0.55, 0.65, 0.35), "South Town"],
		[SUBURB_CENTER, SUBURB_RADIUS, Color(0.45, 0.6, 0.45, 0.3), "Suburb"],
		[FARM_CENTER, FARM_RADIUS, Color(0.75, 0.65, 0.25, 0.35), "Farmland"],
		[INDUSTRIAL_CENTER, INDUSTRIAL_RADIUS, Color(0.55, 0.5, 0.45, 0.35), "Industrial"],
		[VALLEY_CENTER, VALLEY_RADIUS, Color(0.2, 0.5, 0.3, 0.35), "Hidden Valley"],
	]
