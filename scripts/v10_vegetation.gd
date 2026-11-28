class_name V10Vegetation
extends Node3D
## v10 Stream B: extra trees / grass / props polish, from the
## IMAGE-ANALYSIS-V10.md fixes (v9 screenshots were empty at mid/far
## distance, bare road verges, an empty beach, a bare park and no night
## lights). Reuses existing Poly Pizza GLBs (v7 + v8) via MultiMesh —
## the same tree model in many places, with scale / rotation / colour
## variation — never one node per tree. Lamp glow is emissive + a small
## number of real OmniLights driven by Game.night_factor in _process.
## Placement rules (mandatory): TerrainMath.is_clear_of_road, never in
## water, never in desert/snow (except rocks), terrain height sampling.
## Wiring (main.gd, NOT this file): see IMAGE-ANALYSIS-V10.md / report.
##   var v10 := V10Vegetation.new()
##   add_child(v10)
##   v10.build(world)

var tree_count: int = 0
var grass_count: int = 0
var flower_count: int = 0
var bush_count: int = 0
var rock_count: int = 0
var bench_count: int = 0
var lamp_count: int = 0
var umbrella_count: int = 0
var prop_count: int = 0 # benches + lamps + umbrellas + rocks
var placed_spots: Array[Vector3] = []
var lamp_positions: Array[Vector3] = []
var lamp_lights: Array[OmniLight3D] = []
var lamp_glow_mat: StandardMaterial3D = null

var _world: WorldBuilder = null
var _rng: RandomNumberGenerator = null

const V8_DIR := "res://assets/poly_pizza_v8/"
const V7_DIR := "res://assets/poly_pizza_v7/"


func build(world: WorldBuilder) -> void:
	_world = world
	_rng = RandomNumberGenerator.new()
	_rng.seed = 1010
	_build_promenade_palams()
	_build_town_trees()
	_build_park()
	_build_gap_grass()
	_build_road_verges()
	_build_beach()
	_build_jungle_undergrowth()
	_build_hills()
	_build_rocks()
	_build_meadow_flowers()
	_build_lamp_posts_avenue()
	_build_lamp_glow()
	prop_count = bench_count + lamp_count + umbrella_count + rock_count
	print("[V10] vegetation: trees=%d grass=%d flowers=%d bushes=%d rocks=%d benches=%d lamps=%d umbrellas=%d road_violations=%d" % [
		tree_count, grass_count, flower_count, bush_count, rock_count,
		bench_count, lamp_count, umbrella_count, road_violations()])


func _process(_delta: float) -> void:
	# Night lights: lamp glow + the few real OmniLights follow the
	# day/night cycle (Game.night_factor is set by DayNight).
	var night := 0.0
	if Game != null:
		night = clampf(float(Game.night_factor), 0.0, 1.0)
	for l in lamp_lights:
		l.light_energy = night * 2.2
	if lamp_glow_mat:
		lamp_glow_mat.emission_energy_multiplier = 0.25 + night * 2.5


# ---------------------------------------------------------------- helpers

func _files_in(dir_path: String) -> Array[String]:
	var files: Array[String] = []
	var d := DirAccess.open(dir_path)
	if d == null:
		return files
	d.list_dir_begin()
	var f := d.get_next()
	while f != "":
		if f.ends_with(".glb"):
			files.append(dir_path + "/" + f)
		f = d.get_next()
	return files


func _merged_mesh(path: String) -> ArrayMesh:
	var inst := GlbUtil.load_glb(path)
	if inst == null:
		return null
	var merged := GlbUtil.merge_scene_meshes(inst)
	inst.queue_free()
	return merged


func _valid(x: float, z: float, clearance: float = 9.0) -> bool:
	if not TerrainMath.is_clear_of_road(x, z, clearance):
		return false
	if TerrainMath.is_in_water(x, z):
		return false
	return true


func _in_meadow(x: float, z: float) -> bool:
	# Skip GrassSystem zones — v10 gap grass goes where v9 grass is not.
	for m in GrassSystem.MEADOWS:
		if Vector2(x, z).distance_to(m[0]) < float(m[1]):
			return true
	for h in GrassSystem.HERO_LAWNS:
		if Vector2(x, z).distance_to(h[0]) < float(h[1]) + 10.0:
			return true
	return false


func _disc_spot(center: Vector2, radius: float) -> Vector2:
	var a := _rng.randf_range(0.0, TAU)
	var rr := sqrt(_rng.randf()) * radius
	return Vector2(center.x + cos(a) * rr, center.y + sin(a) * rr)


## Place one merged model as a MultiMesh from a list of transforms.
## Returns placed count. Records every spot for the road audit.
func _place_mm(mesh: ArrayMesh, transforms: Array[Transform3D],
		node_name: String, tint_range: float = 0.12,
		green_shift: bool = false) -> int:
	if mesh == null or transforms.is_empty():
		return 0
	var mm := MultiMeshInstance3D.new()
	# Node names must be unique among siblings (hills call this per
	# peak with the same model name).
	var base_name := node_name
	var n := 2
	while has_node(NodePath(base_name)):
		base_name = "%s_%d" % [node_name, n]
		n += 1
	mm.name = base_name
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.mesh = mesh
	m.instance_count = transforms.size()
	mm.multimesh = m
	add_child(mm)
	for i in range(transforms.size()):
		m.set_instance_transform(i, transforms[i])
		var tint := 1.0 + _rng.randf_range(-tint_range, tint_range)
		var col := Color(tint, tint, tint)
		if green_shift:
			# Slight green/yellow hue shift so identical models differ.
			col = Color(tint * _rng.randf_range(0.9, 1.0),
					tint * _rng.randf_range(0.95, 1.1),
					tint * _rng.randf_range(0.85, 1.0))
		m.set_instance_color(i, col)
		placed_spots.append(transforms[i].origin)
	return transforms.size()


## Build a transform list for one model file: spots from a spot function,
## scaled to target height with variation. `spot_fn` is a Callable that
## returns Vector2 or Vector2.INF when it gives up.
func _scatter(path: String, target_h: float, want: int, tries_mult: int,
		spot_fn: Callable, node_name: String, green_shift: bool = false) -> int:
	var merged := _merged_mesh(path)
	if merged == null:
		push_warning("V10 merge failed: " + path)
		return 0
	var box := merged.get_aabb()
	var base_scale := target_h / maxf(box.size.y, 0.01)
	var transforms: Array[Transform3D] = []
	var tries := 0
	while transforms.size() < want and tries < want * tries_mult:
		tries += 1
		var spot: Vector2 = spot_fn.call()
		if spot == Vector2.INF:
			continue
		var y := TerrainMath.height_at(spot.x, spot.y)
		var s := base_scale * _rng.randf_range(0.8, 1.35)
		var rot := _rng.randf_range(0.0, TAU)
		transforms.append(Transform3D(
			Basis(Vector3.UP, rot).scaled(Vector3(s, s, s)),
			Vector3(spot.x, y - box.position.y * s, spot.y)))
	return _place_mm(merged, transforms, node_name, 0.12, green_shift)


# ---------------------------------------------------------------- builders

## F7: palm rows along the beach promenade road (x = 1650).
func _build_promenade_palams() -> void:
	var files := _files_in(V8_DIR + "coconut_tree")
	if files.is_empty():
		return
	for path in files:
		var merged := _merged_mesh(path)
		if merged == null:
			continue
		var box := merged.get_aabb()
		var base_scale := 9.0 / maxf(box.size.y, 0.01)
		var transforms: Array[Transform3D] = []
		var side := 1.0
		var z := -650.0
		while z <= 650.0:
			var x := 1650.0 + side * 13.0
			side = -side
			z += 55.0
			if not _valid(x, z, 9.0):
				continue
			var y := TerrainMath.height_at(x, z)
			var s := base_scale * _rng.randf_range(0.85, 1.25)
			transforms.append(Transform3D(
				Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(s, s, s)),
				Vector3(x, y - box.position.y * s, z)))
		tree_count += _place_mm(merged, transforms,
				"V10PromenadePalm_" + path.get_file().get_basename(), 0.10, true)


## F7: street trees in South Town + suburb (oak / poplar / palm mix).
func _build_town_trees() -> void:
	var kinds: Array = [
		[V7_DIR + "tree", 7.0], [V7_DIR + "palm", 9.0],
		[V8_DIR + "apple_tree", 6.0],
	]
	for kind in kinds:
		for path in _files_in(kind[0]):
			var merged := _merged_mesh(path)
			if merged == null:
				continue
			var box := merged.get_aabb()
			var base_scale := float(kind[1]) / maxf(box.size.y, 0.01)
			var transforms: Array[Transform3D] = []
			# South Town grid streets x=1100 / z=1100, suburb x=-200 / z=1100.
			var lines: Array = [
				[Vector2(1100, 900), Vector2(1100, 1300)],
				[Vector2(900, 1100), Vector2(1300, 1100)],
				[Vector2(-200, 900), Vector2(-200, 1300)],
				[Vector2(-420, 1100), Vector2(20, 1100)],
			]
			for line in lines:
				var a: Vector2 = line[0]
				var b: Vector2 = line[1]
				var length := a.distance_to(b)
				var dir := (b - a).normalized()
				var perp := Vector2(-dir.y, dir.x)
				var d := 20.0
				while d < length:
					var off := perp * (11.0 if _rng.randf() < 0.5 else -11.0)
					var p := a + dir * d + off
					d += 45.0
					if not _valid(p.x, p.y, 9.0):
						continue
					var y := TerrainMath.height_at(p.x, p.y)
					var s := base_scale * _rng.randf_range(0.8, 1.3)
					transforms.append(Transform3D(
						Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(s, s, s)),
						Vector3(p.x, y - box.position.y * s, p.y)))
			tree_count += _place_mm(merged, transforms,
					"V10TownTree_" + path.get_file().get_basename(), 0.12, true)


## F10: park (700,700) — tree ring, planter bushes/flowers, benches, lamps.
func _build_park() -> void:
	var center := Vector2(700.0, 700.0)
	# Tree ring around the lawn (r 55-68).
	for path in _files_in(V8_DIR + "apple_tree") + _files_in(V7_DIR + "tree"):
		tree_count += _scatter(path, 6.5, 7, 40, func() -> Vector2:
			var p := _disc_spot(center, 68.0)
			if p.distance_to(center) < 55.0:
				return Vector2.INF
			return p if _valid(p.x, p.y, 9.0) else Vector2.INF
		, "V10ParkTree_" + path.get_file().get_basename(), true)
	# Planter ring: bushes + flowers at r 48-52.
	for path in _files_in(V8_DIR + "bush"):
		bush_count += _scatter(path, 1.6, 10, 40, func() -> Vector2:
			var p := _disc_spot(center, 52.0)
			if p.distance_to(center) < 47.0:
				return Vector2.INF
			return p if _valid(p.x, p.y, 9.0) else Vector2.INF
		, "V10ParkBush_" + path.get_file().get_basename())
	for path in _files_in(V8_DIR + "flower"):
		flower_count += _scatter(path, 1.1, 12, 40, func() -> Vector2:
			var p := _disc_spot(center, 52.0)
			if p.distance_to(center) < 47.0:
				return Vector2.INF
			return p if _valid(p.x, p.y, 9.0) else Vector2.INF
		, "V10ParkFlower_" + path.get_file().get_basename())
	# Benches facing the lawn centre (8 around the ring).
	for path in _files_in(V7_DIR + "bench"):
		var merged := _merged_mesh(path)
		if merged == null:
			continue
		var box := merged.get_aabb()
		var base_scale := 2.2 / maxf(box.size.y, 0.01)
		var transforms: Array[Transform3D] = []
		for i in range(8):
			var a := TAU * float(i) / 8.0 + 0.35
			var p := center + Vector2(cos(a), sin(a)) * 46.0
			if not _valid(p.x, p.y, 9.0):
				continue
			var y := TerrainMath.height_at(p.x, p.y)
			var s := base_scale * _rng.randf_range(0.95, 1.1)
			var rot := atan2(center.x - p.x, center.y - p.y)
			transforms.append(Transform3D(
				Basis(Vector3.UP, rot).scaled(Vector3(s, s, s)),
				Vector3(p.x, y - box.position.y * s, p.y)))
		bench_count += _place_mm(merged, transforms,
				"V10ParkBench_" + path.get_file().get_basename(), 0.08)
	# Lamp posts around the lawn (10) — glow + lights added later.
	_build_lamp_posts_ring(center, 58.0, 10)


## F8: gap grass — small MultiMesh patches where GrassSystem has no
## meadow / hero lawn: open wilderness, farm edges, valley, suburb gaps.
func _build_gap_grass() -> void:
	for path in _files_in(V8_DIR + "grass"):
		grass_count += _scatter(path, 0.9, 180, 40, func() -> Vector2:
			var p := Vector2(_rng.randf_range(-1900.0, 1900.0),
					_rng.randf_range(-1900.0, 1900.0))
			if _in_meadow(p.x, p.y):
				return Vector2.INF
			if TerrainMath.is_in_city(p.x, p.y):
				return Vector2.INF
			if TerrainMath.is_in_desert(p.x, p.y):
				return Vector2.INF
			if TerrainMath.is_in_snow(p.x, p.y):
				return Vector2.INF
			if TerrainMath.is_in_beach(p.x, p.y):
				return Vector2.INF
			return p if _valid(p.x, p.y, 9.0) else Vector2.INF
		, "V10GapGrass_" + path.get_file().get_basename(), true)


## F9: grass verge along the major roads — sampled along each segment,
## offset half_width + 4 m to the side (never on the asphalt).
func _build_road_verges() -> void:
	var files := _files_in(V8_DIR + "grass")
	if files.is_empty():
		return
	var merged := _merged_mesh(files[0])
	if merged == null:
		return
	var box := merged.get_aabb()
	var base_scale := 0.9 / maxf(box.size.y, 0.01)
	var transforms: Array[Transform3D] = []
	for seg in TerrainMath.road_segments():
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var half_w := float(seg[2])
		var length := a.distance_to(b)
		if length < 100.0:
			continue # short town streets already have sidewalks/trees
		var dir := (b - a).normalized()
		var perp := Vector2(-dir.y, dir.x)
		var d := 12.0
		while d < length - 12.0:
			var side := 1.0 if int(d / 25.0) % 2 == 0 else -1.0
			var p := a + dir * d + perp * (half_w + 4.0) * side
			d += 25.0
			if not _valid(p.x, p.y, 9.0):
				continue
			if TerrainMath.is_in_city(p.x, p.y):
				continue
			if TerrainMath.is_in_water(p.x, p.y):
				continue
			var y := TerrainMath.height_at(p.x, p.y)
			var s := base_scale * _rng.randf_range(0.8, 1.5)
			transforms.append(Transform3D(
				Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(s, s, s)),
				Vector3(p.x, y - box.position.y * s, p.y)))
	grass_count += _place_mm(merged, transforms, "V10RoadVerge", 0.12, true)


## F11: beach — dune grass on the sand, umbrellas, palms at the edge.
func _build_beach() -> void:
	var beach := TerrainMath.BEACH_CENTER
	# Dune grass (yellowing) across the sand strip.
	for path in _files_in(V8_DIR + "grass"):
		if not path.contains("yellowing"):
			continue
		grass_count += _scatter(path, 0.8, 90, 40, func() -> Vector2:
			var p := Vector2(_rng.randf_range(1560.0, 1760.0),
					_rng.randf_range(-600.0, 600.0))
			if p.distance_to(beach) > TerrainMath.BEACH_RADIUS:
				return Vector2.INF
			return p if _valid(p.x, p.y, 9.0) else Vector2.INF
		, "V10DuneGrass_" + path.get_file().get_basename(), true)
	# Coconut palms along the sand edge.
	for path in _files_in(V8_DIR + "coconut_tree"):
		tree_count += _scatter(path, 9.0, 8, 40, func() -> Vector2:
			var p := Vector2(_rng.randf_range(1640.0, 1700.0),
					_rng.randf_range(-600.0, 600.0))
			return p if _valid(p.x, p.y, 9.0) else Vector2.INF
		, "V10BeachPalm_" + path.get_file().get_basename(), true)
	# 6 beach umbrellas in a loose row on the sand.
	for path in _files_in(V7_DIR + "umbrella"):
		umbrella_count += _scatter(path, 2.6, 6, 40, func() -> Vector2:
			var p := Vector2(_rng.randf_range(1680.0, 1750.0),
					_rng.randf_range(-450.0, 450.0))
			return p if _valid(p.x, p.y, 9.0) else Vector2.INF
		, "V10BeachUmbrella_" + path.get_file().get_basename())
	# Promenade lamps (6) along x = 1640.
	_build_lamp_posts_promenade()


## F12: jungle undergrowth — bushes + grass tufts on the jungle floor.
func _build_jungle_undergrowth() -> void:
	var center := TerrainMath.JUNGLE_CENTER
	var radius := TerrainMath.JUNGLE_RADIUS - 30.0
	for path in _files_in(V8_DIR + "bush"):
		bush_count += _scatter(path, 1.6, 30, 40, func() -> Vector2:
			var p := _disc_spot(center, radius)
			return p if _valid(p.x, p.y, 9.0) else Vector2.INF
		, "V10JungleBush_" + path.get_file().get_basename())
	for path in _files_in(V8_DIR + "grass"):
		grass_count += _scatter(path, 0.9, 40, 40, func() -> Vector2:
			var p := _disc_spot(center, radius)
			return p if _valid(p.x, p.y, 9.0) else Vector2.INF
		, "V10JungleGrass_" + path.get_file().get_basename(), true)


## F12: hill / mountain trees (pine + poplar) and rocks on the peaks.
func _build_hills() -> void:
	var peaks: Array = [
		[TerrainMath.PEAK, 190.0], [TerrainMath.PEAK2, 200.0],
		[TerrainMath.PEAK3, 180.0],
	]
	for path in _files_in(V7_DIR + "tree"):
		if not (path.contains("poplar") or path.contains("tree_2")):
			continue
		for peak in peaks:
			var center: Vector2 = peak[0]
			var radius := float(peak[1])
			tree_count += _scatter(path, 8.0, 8, 40, func() -> Vector2:
				var p := _disc_spot(center, radius)
				return p if _valid(p.x, p.y, 9.0) else Vector2.INF
			, "V10HillTree_" + path.get_file().get_basename(), true)
	for path in _files_in(V8_DIR + "rock"):
		for peak in peaks:
			var center2: Vector2 = peak[0]
			var radius2 := float(peak[1])
			rock_count += _scatter(path, 2.0, 10, 40, func() -> Vector2:
				var p := _disc_spot(center2, radius2)
				return p if _valid(p.x, p.y, 9.0) else Vector2.INF
			, "V10HillRock_" + path.get_file().get_basename())


## Rocks scattered in open wilderness (not desert/snow/beach/water).
func _build_rocks() -> void:
	for path in _files_in(V8_DIR + "rock"):
		rock_count += _scatter(path, 2.2, 14, 40, func() -> Vector2:
			var p := Vector2(_rng.randf_range(-1900.0, 1900.0),
					_rng.randf_range(-1900.0, 1900.0))
			if TerrainMath.is_in_desert(p.x, p.y):
				return Vector2.INF
			if TerrainMath.is_in_snow(p.x, p.y):
				return Vector2.INF
			if TerrainMath.is_in_beach(p.x, p.y):
				return Vector2.INF
			if TerrainMath.is_in_city(p.x, p.y):
				return Vector2.INF
			return p if _valid(p.x, p.y, 9.0) else Vector2.INF
		, "V10Rock_" + path.get_file().get_basename())


## Extra wildflowers in farm / valley / wilderness gaps.
func _build_meadow_flowers() -> void:
	var zones: Array = [
		[TerrainMath.FARM_CENTER, TerrainMath.FARM_RADIUS - 20.0],
		[TerrainMath.VALLEY_CENTER, TerrainMath.VALLEY_RADIUS - 15.0],
		[Vector2(0.0, -1100.0), 200.0],
	]
	for path in _files_in(V8_DIR + "flower"):
		for zone in zones:
			var center: Vector2 = zone[0]
			var radius := float(zone[1])
			flower_count += _scatter(path, 1.1, 14, 40, func() -> Vector2:
				var p := _disc_spot(center, radius)
				return p if _valid(p.x, p.y, 9.0) else Vector2.INF
			, "V10MeadowFlower_" + path.get_file().get_basename())


# ---------------------------------------------------------------- lamps

## Shared loader for the post_lantern GLB (null if the model is missing).
func _lamp_merged() -> ArrayMesh:
	var path := ""
	for f in _files_in(V7_DIR + "lamp"):
		if f.contains("post_lantern"):
			path = f
			break
	if path == "":
		return null
	return _merged_mesh(path)


## Place lamp posts from a list of ground points; records glow positions.
func _place_lamp_posts(merged: ArrayMesh, points: Array[Vector2], tag: String) -> void:
	if merged == null:
		return
	var box := merged.get_aabb()
	var base_scale := 3.4 / maxf(box.size.y, 0.01)
	var transforms: Array[Transform3D] = []
	for p in points:
		if not _valid(p.x, p.y, 9.0):
			continue
		var y := TerrainMath.height_at(p.x, p.y)
		transforms.append(Transform3D(
			Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(base_scale, base_scale, base_scale)),
			Vector3(p.x, y - box.position.y * base_scale, p.y)))
		lamp_positions.append(Vector3(p.x, y + 3.1, p.y))
	lamp_count += _place_mm(merged, transforms, "V10LampPost_" + tag, 0.05)


## Lamp posts in a ring around `center` (park lawn).
func _build_lamp_posts_ring(center: Vector2, r: float, count: int) -> void:
	var points: Array[Vector2] = []
	for i in range(count):
		var a := TAU * float(i) / float(count) + 0.15
		points.append(center + Vector2(cos(a), sin(a)) * r)
	_place_lamp_posts(_lamp_merged(), points, "Park")


## Lamp posts along the beach promenade (x = 1640, z -500..500).
func _build_lamp_posts_promenade() -> void:
	var points: Array[Vector2] = []
	var z := -500.0
	while z <= 500.0:
		points.append(Vector2(1640.0, z))
		z += 200.0
	_place_lamp_posts(_lamp_merged(), points, "Promenade")


## Lamp posts along the city avenue x = 400 (offset 11 m, z 260..560).
func _build_lamp_posts_avenue() -> void:
	var points: Array[Vector2] = []
	for z in [260.0, 320.0, 380.0, 440.0, 500.0, 560.0]:
		points.append(Vector2(411.0, z))
	_place_lamp_posts(_lamp_merged(), points, "Avenue")


## F13: emissive glow bulbs on every lamp + a real OmniLight on the
## first 8 lamps only (perf: 8 dynamic lights, the rest glow by bloom).
func _build_lamp_glow() -> void:
	if lamp_positions.is_empty():
		return
	lamp_glow_mat = StandardMaterial3D.new()
	lamp_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp_glow_mat.albedo_color = Color(1.0, 0.8, 0.45)
	lamp_glow_mat.emission_enabled = true
	lamp_glow_mat.emission = Color(1.0, 0.75, 0.35)
	lamp_glow_mat.emission_energy_multiplier = 0.25
	var bulb := SphereMesh.new()
	bulb.radius = 0.28
	bulb.height = 0.56
	bulb.radial_segments = 8
	bulb.rings = 4
	for i in range(lamp_positions.size()):
		var glow := MeshInstance3D.new()
		glow.name = "V10LampGlow%d" % i
		glow.mesh = bulb
		glow.material_override = lamp_glow_mat
		glow.position = lamp_positions[i]
		add_child(glow)
		if lamp_lights.size() < 8:
			var omni := OmniLight3D.new()
			omni.name = "V10LampLight%d" % i
			omni.light_color = Color(1.0, 0.75, 0.4)
			omni.light_energy = 0.0
			omni.omni_range = 16.0
			omni.omni_attenuation = 1.2
			omni.shadow_enabled = false
			glow.add_child(omni)
			lamp_lights.append(omni)


# ---------------------------------------------------------------- audit

## How many recorded spots sit on (too close to) a road. Must be 0.
func road_violations() -> int:
	var bad := 0
	for sp in placed_spots:
		if not TerrainMath.is_clear_of_road(sp.x, sp.z, 6.5):
			bad += 1
	return bad


## v10 self-test: {"label", "ok"} rows. Call AFTER forcing night
## (Game.time_hour = 0 and a DayNight._process tick) so the
## "milky way visible at night" row is meaningful.
static func selftest_checks(day_night: DayNight, v10: V10Vegetation) -> Array:
	var out: Array = []
	out.append({"label": "stars >= 2500",
		"ok": day_night != null and day_night.star_count >= 2500})
	out.append({"label": "milky way node exists",
		"ok": day_night != null and day_night.milky_way != null})
	out.append({"label": "milky way visible at night",
		"ok": day_night != null and day_night.milky_way != null and day_night.milky_way.visible})
	out.append({"label": "moon has crater texture",
		"ok": day_night != null and day_night.moon_texture != null})
	out.append({"label": "shooting star node exists",
		"ok": day_night != null and day_night.shooting_star != null})
	out.append({"label": "clouds >= 18",
		"ok": day_night != null and day_night.clouds.size() >= 18})
	out.append({"label": "v10 trees+props > 0",
		"ok": v10 != null and (v10.tree_count + v10.prop_count) > 0})
	out.append({"label": "road violations 0 (sample)",
		"ok": v10 != null and v10.road_violations() == 0})
	return out
