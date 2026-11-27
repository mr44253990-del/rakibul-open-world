class_name AppleOrchard
extends Node3D
## v3 apple trees: code-built trunk + canopy + red apples on the tree.
## Every ~18s a ripe apple falls to the ground; walk close and press F
## to pick it up (+15 health). Trees live in the village + snow edge.

const DROP_INTERVAL := 18.0
const PICKUP_RADIUS := 3.0

var trees: Array[Dictionary] = []
var fallen: Array[Dictionary] = []
var drop_timer: float = 0.0
var sway_phase: float = 0.0


func build() -> void:
	var spots: Array[Vector2] = [
		Vector2(-520, 420), Vector2(-580, 480), Vector2(-500, 500),
		Vector2(-640, -640), Vector2(-700, -700), Vector2(-600, -780),
	]
	for s in spots:
		_add_tree(Vector3(s.x, TerrainMath.height_at(s.x, s.y), s.y))


func _add_tree(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.35, 0.22, 0.12)
	trunk_mat.roughness = 1.0
	var trunk := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.18
	cyl.bottom_radius = 0.28
	cyl.height = 2.2
	trunk.mesh = cyl
	trunk.material_override = trunk_mat
	trunk.position = Vector3(0, 1.1, 0)
	root.add_child(trunk)
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.2, 0.55, 0.2)
	leaf_mat.roughness = 0.9
	var canopy := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 1.6
	sph.height = 3.2
	canopy.mesh = sph
	canopy.material_override = leaf_mat
	canopy.position = Vector3(0, 3.0, 0)
	root.add_child(canopy)
	var apple_mat := StandardMaterial3D.new()
	apple_mat.albedo_color = Color(0.85, 0.08, 0.08)
	apple_mat.roughness = 0.35
	var apples: Array[MeshInstance3D] = []
	for i in range(5):
		var a := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.16
		s.height = 0.32
		a.mesh = s
		a.material_override = apple_mat
		var ang := TAU * float(i) / 5.0
		a.position = Vector3(cos(ang) * 1.2, 2.6 + 0.5 * sin(float(i) * 1.7), sin(ang) * 1.2)
		root.add_child(a)
		apples.append(a)
	trees.append({"root": root, "apples": apples, "pos": pos})


func _process(delta: float) -> void:
	sway_phase += delta
	# Storm sway: apple-tree canopies lean in the wind.
	var sway := 0.06 if Game.weather_storm else (0.02 if Game.weather_rain else 0.0)
	for t in trees:
		var r: Node3D = t["root"]
		r.rotation.z = sin(sway_phase * 2.2 + r.position.x * 0.01) * sway
	drop_timer += delta
	if drop_timer >= DROP_INTERVAL:
		drop_timer = 0.0
		_drop_apple()


func _drop_apple() -> void:
	if trees.is_empty():
		return
	var t: Dictionary = trees[randi() % trees.size()]
	var apples: Array = t["apples"]
	if apples.is_empty():
		return
	var a: MeshInstance3D = apples.pop_back()
	a.get_parent().remove_child(a)
	var pos: Vector3 = t["pos"]
	var ground := pos + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))
	ground.y = TerrainMath.height_at(ground.x, ground.z) + 0.18
	a.position = ground
	add_child(a)
	fallen.append({"node": a, "pos": ground})
	print("[Orchard] apple fell (%d on ground)" % fallen.size())


func try_pickup(player_pos: Vector3) -> bool:
	for i in range(fallen.size() - 1, -1, -1):
		var f: Dictionary = fallen[i]
		var p: Vector3 = f["pos"]
		if Vector3(player_pos.x, 0, player_pos.z).distance_to(Vector3(p.x, 0, p.z)) < PICKUP_RADIUS:
			var n: Node = f["node"]
			n.queue_free()
			fallen.remove_at(i)
			Game.heal_player(15.0)
			Game.apples_eaten += 1
			Game.show_toast("You ate an apple! Health +15 (now %d)" % int(Game.health))
			return true
	return false


func nearest_fallen(player_pos: Vector3) -> float:
	var best := 9999.0
	for f in fallen:
		var p: Vector3 = f["pos"]
		best = minf(best, Vector3(player_pos.x, 0, player_pos.z).distance_to(Vector3(p.x, 0, p.z)))
	return best
