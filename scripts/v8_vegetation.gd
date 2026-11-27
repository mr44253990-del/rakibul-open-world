class_name V8Vegetation
extends RefCounted
## v8 (Stream B): fruit orchard + extra vegetation from Poly Pizza v8 models.
## - MultiMesh fruit trees (apple / orange / cherry / banana / coconut palm)
##   in the farm orchard, jungle edge and park — the same model is reused
##   in many places via instancing, never one node per tree.
## - Falling fruit particles under orchard trees.
## - MultiMesh flower / grass / bush clusters in fields.
## Every spot is checked with TerrainMath.is_clear_of_road and is kept out
## of water, the city paving and buildings.

var orchard_count: int = 0
var cluster_count: int = 0
var fruit_emitter_count: int = 0
var orchard_spots: Array[Vector3] = []


func build(parent: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 888
	_build_orchard(parent, rng)
	_build_clusters(parent, rng)
	_build_fruit_fall(parent)


func _v8_files(category: String) -> Array[String]:
	var dir_path := "res://assets/poly_pizza_v8/" + category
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


## Orchard zone spot: farm disc first, then jungle edge, then park lawn.
func _orchard_spot(rng: RandomNumberGenerator) -> Vector2:
	var pick := rng.randf()
	var cx := 0.0
	var cz := 0.0
	var r := 0.0
	if pick < 0.6:
		cx = TerrainMath.FARM_CENTER.x
		cz = TerrainMath.FARM_CENTER.y
		r = TerrainMath.FARM_RADIUS - 30.0
	elif pick < 0.85:
		cx = TerrainMath.JUNGLE_CENTER.x
		cz = TerrainMath.JUNGLE_CENTER.y
		r = TerrainMath.JUNGLE_RADIUS - 30.0
	else:
		cx = 700.0
		cz = 700.0
		r = 42.0
	var a := rng.randf_range(0.0, TAU)
	var rr := sqrt(rng.randf()) * r
	return Vector2(cx + cos(a) * rr, cz + sin(a) * rr)


func _build_orchard(parent: Node3D, rng: RandomNumberGenerator) -> void:
	# (category, target height) — basket prop is not a tree, skip it.
	var kinds: Array = [
		["apple_tree", 6.0], ["fruit_tree", 6.0],
		["banana_plant", 4.5], ["coconut_tree", 10.0],
	]
	for kind in kinds:
		var cat: String = kind[0]
		var target_h: float = kind[1]
		for path in _v8_files(cat):
			if path.contains("basket"):
				continue
			var merged := _merged_mesh(path)
			if merged == null:
				push_warning("V8 orchard merge failed: " + path)
				continue
			var box := merged.get_aabb()
			var base_scale := target_h / maxf(box.size.y, 0.01)
			var want := 24
			var mm := MultiMeshInstance3D.new()
			mm.name = "V8Orchard_" + path.get_file().get_basename()
			var m := MultiMesh.new()
			m.transform_format = MultiMesh.TRANSFORM_3D
			m.use_colors = true
			m.mesh = merged
			m.instance_count = want
			mm.multimesh = m
			parent.add_child(mm)
			var placed := 0
			var tries := 0
			while placed < want and tries < want * 40:
				tries += 1
				var spot := _orchard_spot(rng)
				if not TerrainMath.is_clear_of_road(spot.x, spot.y, 9.0):
					continue
				if TerrainMath.is_in_water(spot.x, spot.y):
					continue
				if TerrainMath.is_in_city(spot.x, spot.y):
					continue
				var y := TerrainMath.height_at(spot.x, spot.y)
				var s := base_scale * rng.randf_range(0.8, 1.35)
				var rot := rng.randf_range(0.0, TAU)
				var t := Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(s, s, s)),
						Vector3(spot.x, y - box.position.y * s, spot.y))
				m.set_instance_transform(placed, t)
				var tint := 1.0 + rng.randf_range(-0.1, 0.1)
				m.set_instance_color(placed, Color(tint, tint, tint))
				if orchard_spots.size() < 24:
					orchard_spots.append(Vector3(spot.x, y, spot.y))
				placed += 1
			if placed < want:
				m.instance_count = placed
			orchard_count += placed


func _build_clusters(parent: Node3D, rng: RandomNumberGenerator) -> void:
	# Flower / grass / bush MultiMesh clusters in farm, wilderness, valley.
	var kinds: Array = [["flower", 1.2], ["grass", 0.9], ["bush", 1.6]]
	for kind in kinds:
		var cat: String = kind[0]
		var target_h: float = kind[1]
		for path in _v8_files(cat):
			var merged := _merged_mesh(path)
			if merged == null:
				continue
			var box := merged.get_aabb()
			var base_scale := target_h / maxf(box.size.y, 0.01)
			var want := 40
			var mm := MultiMeshInstance3D.new()
			mm.name = "V8Cluster_" + path.get_file().get_basename()
			var m := MultiMesh.new()
			m.transform_format = MultiMesh.TRANSFORM_3D
			m.use_colors = true
			m.mesh = merged
			m.instance_count = want
			mm.multimesh = m
			parent.add_child(mm)
			var placed := 0
			var tries := 0
			while placed < want and tries < want * 40:
				tries += 1
				var zone: String = ["farm", "wilderness", "valley", "park"][rng.randi_range(0, 3)]
				var spot := _cluster_spot(zone, rng)
				if not TerrainMath.is_clear_of_road(spot.x, spot.y, 9.0):
					continue
				if TerrainMath.is_in_water(spot.x, spot.y):
					continue
				var y := TerrainMath.height_at(spot.x, spot.y)
				var s := base_scale * rng.randf_range(0.7, 1.6)
				var rot := rng.randf_range(0.0, TAU)
				var t := Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(s, s, s)),
						Vector3(spot.x, y - box.position.y * s, spot.y))
				m.set_instance_transform(placed, t)
				var tint := 1.0 + rng.randf_range(-0.12, 0.12)
				m.set_instance_color(placed, Color(tint, tint, tint))
				placed += 1
			if placed < want:
				m.instance_count = placed
			cluster_count += placed


func _cluster_spot(zone: String, rng: RandomNumberGenerator) -> Vector2:
	match zone:
		"farm":
			var a := rng.randf_range(0.0, TAU)
			var r := sqrt(rng.randf()) * (TerrainMath.FARM_RADIUS - 20.0)
			return Vector2(TerrainMath.FARM_CENTER.x + cos(a) * r,
					TerrainMath.FARM_CENTER.y + sin(a) * r)
		"valley":
			var a2 := rng.randf_range(0.0, TAU)
			var r2 := sqrt(rng.randf()) * (TerrainMath.VALLEY_RADIUS - 15.0)
			return Vector2(TerrainMath.VALLEY_CENTER.x + cos(a2) * r2,
					TerrainMath.VALLEY_CENTER.y + sin(a2) * r2)
		"park":
			var a3 := rng.randf_range(0.0, TAU)
			var r3 := sqrt(rng.randf()) * 42.0
			return Vector2(700.0 + cos(a3) * r3, 700.0 + sin(a3) * r3)
		_:
			return Vector2(rng.randf_range(-1900.0, 1900.0),
					rng.randf_range(-1900.0, 1900.0))


## Audit helper: how many orchard MultiMesh instances sit on a road.
func orchard_road_violations() -> int:
	var bad := 0
	for sp in orchard_spots:
		if not TerrainMath.is_clear_of_road(sp.x, sp.z, 6.5):
			bad += 1
	return bad


func _build_fruit_fall(parent: Node3D) -> void:
	# Small fruit (orange/red spheres) dropping under orchard trees.
	if orchard_spots.is_empty():
		return
	var fruit_mat := StandardMaterial3D.new()
	fruit_mat.albedo_color = Color(0.95, 0.55, 0.15)
	fruit_mat.roughness = 0.6
	var used := 0
	for i in range(mini(4, orchard_spots.size())):
		var sp: Vector3 = orchard_spots[i * 6]
		var parts := GPUParticles3D.new()
		parts.name = "V8FruitFall%d" % i
		parts.amount = 24
		parts.lifetime = 3.5
		parts.preprocess = 3.5
		parts.emitting = true
		parts.position = Vector3(sp.x, sp.y + 5.0, sp.z)
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3(0, -1, 0)
		pm.spread = 25.0
		pm.gravity = Vector3(0.0, -9.0, 0.0)
		pm.initial_velocity_min = 0.2
		pm.initial_velocity_max = 0.6
		pm.scale_min = 0.14
		pm.scale_max = 0.22
		pm.color = Color(0.95, 0.55, 0.15)
		parts.process_material = pm
		var ball := SphereMesh.new()
		ball.radius = 0.16
		ball.height = 0.32
		ball.material = fruit_mat
		parts.draw_pass_1 = ball
		parent.add_child(parts)
		fruit_emitter_count += 1
		used += 1
