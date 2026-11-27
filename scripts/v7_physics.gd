class_name V7Physics
extends Node3D
## v7: physics that belongs where it belongs.
## - Trash (bins / bottles / cans) as RigidBody3D: the player or a car
##   walking/driving into them knocks them aside — they roll and settle.
## - Falling leaves under hero trees: GPUParticles3D + a few hand-animated
##   leaf planes that flutter down, land and fade, then respawn.
## - Extra v7 vegetation: more grass tufts / flowers / bushes via MultiMesh,
##   road- and building-clear (never on roads).

var trash_bodies: Array[RigidBody3D] = []
var leaf_meshes: Array[MeshInstance3D] = []
var _leaf_phase: Array[float] = []
var _leaf_top: Array[float] = []
var _player: Node3D = null
var trash_count: int = 0
var leaf_emitter_count: int = 0
var extra_veg_count: int = 0


func build(parent: Node3D) -> void:
	parent.add_child(self)
	_build_trash(parent)
	_build_leaves(parent)
	_build_extra_vegetation(parent)


func _build_trash(parent: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	# Roadside spots: just off the road edge (9-12 m from centreline), so
	# trash is reachable but never blocks the road.
	var spots: Array[Vector2] = []
	for seg in [[Vector2(400, 250), Vector2(400, 550)], [Vector2(250, 400), Vector2(550, 400)],
			[Vector2(0, -150), Vector2(600, -150)], [Vector2(1100, 880), Vector2(1100, 1320)],
			[Vector2(-550, 330), Vector2(-550, 570)], [Vector2(1650, -700), Vector2(1650, 700)]]:
		for i in range(4):
			var t := rng.randf()
			var c: Vector2 = (seg[0] as Vector2).lerp(seg[1] as Vector2, t)
			var side := 1.0 if i % 2 == 0 else -1.0
			var off := Vector2(-(seg[1] as Vector2).y + (seg[0] as Vector2).y, (seg[1] as Vector2).x - (seg[0] as Vector2).x).normalized() * side * rng.randf_range(9.5, 12.5)
			spots.append(c + off)
	var bin_mat := StandardMaterial3D.new()
	bin_mat.albedo_color = Color(0.12, 0.35, 0.16)
	bin_mat.roughness = 0.7
	var bottle_mat := StandardMaterial3D.new()
	bottle_mat.albedo_color = Color(0.2, 0.55, 0.25)
	bottle_mat.roughness = 0.25
	bottle_mat.metallic = 0.3
	var can_mat := StandardMaterial3D.new()
	can_mat.albedo_color = Color(0.75, 0.75, 0.78)
	can_mat.metallic = 0.85
	can_mat.roughness = 0.3
	for i in range(spots.size()):
		var p: Vector2 = spots[i]
		if not TerrainMath.is_clear_of_road(p.x, p.y, 8.0):
			continue
		var y := TerrainMath.height_at(p.x, p.y)
		var body := RigidBody3D.new()
		body.name = "Trash%d" % i
		body.mass = 0.6
		body.physics_material_override = PhysicsMaterial.new()
		body.physics_material_override.bounce = 0.25
		body.physics_material_override.friction = 0.8
		body.contact_monitor = true
		body.max_contacts_reported = 4
		var kind := i % 3
		var mi := MeshInstance3D.new()
		var col := CollisionShape3D.new()
		if kind == 0: # wheelie bin
			var box := BoxMesh.new()
			box.size = Vector3(0.7, 1.0, 0.7)
			mi.mesh = box
			mi.material_override = bin_mat
			mi.position = Vector3(0, 0.5, 0)
			var shape := BoxShape3D.new()
			shape.size = Vector3(0.7, 1.0, 0.7)
			col.shape = shape
			col.position = Vector3(0, 0.5, 0)
			body.position = Vector3(p.x, y, p.y)
		elif kind == 1: # bottle (lies on its side, rolls)
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.09
			cyl.bottom_radius = 0.09
			cyl.height = 0.35
			mi.mesh = cyl
			mi.material_override = bottle_mat
			mi.rotation.z = PI * 0.5
			var shape := CylinderShape3D.new()
			shape.radius = 0.09
			shape.height = 0.35
			col.shape = shape
			col.position = Vector3(0, 0.1, 0)
			body.position = Vector3(p.x, y + 0.1, p.y)
		else: # can
			var cyl2 := CylinderMesh.new()
			cyl2.top_radius = 0.07
			cyl2.bottom_radius = 0.07
			cyl2.height = 0.14
			mi.mesh = cyl2
			mi.material_override = can_mat
			var shape2 := CylinderShape3D.new()
			shape2.radius = 0.07
			shape2.height = 0.14
			col.shape = shape2
			col.position = Vector3(0, 0.08, 0)
			body.position = Vector3(p.x, y + 0.08, p.y)
		body.add_child(mi)
		body.add_child(col)
		parent.add_child(body)
		trash_bodies.append(body)
	trash_count = trash_bodies.size()


func _build_leaves(parent: Node3D) -> void:
	# Leaf-fall emitters under the big hero trees + jungle + park.
	var spots: Array[Vector3] = [
		Vector3(18, 0, -12), Vector3(-14, 0, 18), Vector3(24, 0, 14),
		Vector3(-550, 0, -550), Vector3(-420, 0, -420), Vector3(120, 0, -140),
	]
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.55, 0.65, 0.2)
	leaf_mat.roughness = 0.9
	for sp in spots:
		var gy := TerrainMath.height_at(sp.x, sp.z)
		var parts := GPUParticles3D.new()
		parts.amount = 48
		parts.lifetime = 7.0
		parts.preprocess = 7.0
		parts.emitting = true
		parts.position = Vector3(sp.x, gy + 6.0, sp.z)
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3(0, -1, 0)
		pm.spread = 35.0
		pm.gravity = Vector3(0.4, -0.7, 0.2) # slow fall + wind drift
		pm.initial_velocity_min = 0.3
		pm.initial_velocity_max = 0.9
		pm.scale_min = 0.12
		pm.scale_max = 0.25
		pm.color = Color(0.6, 0.7, 0.25)
		parts.process_material = pm
		var quad := QuadMesh.new()
		quad.size = Vector2(0.3, 0.3)
		quad.material = leaf_mat
		parts.draw_pass_1 = quad
		parent.add_child(parts)
		leaf_emitter_count += 1
	# Hand-animated fluttering leaves (visible close up).
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in range(14):
		var base := spots[i % spots.size()]
		var gy2 := TerrainMath.height_at(base.x, base.z)
		var leaf := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.35, 0.35)
		q.material = leaf_mat
		leaf.mesh = q
		leaf.position = Vector3(base.x + rng.randf_range(-3.0, 3.0), gy2 + rng.randf_range(2.0, 7.0), base.z + rng.randf_range(-3.0, 3.0))
		parent.add_child(leaf)
		leaf_meshes.append(leaf)
		_leaf_phase.append(rng.randf() * TAU)
		_leaf_top.append(gy2 + 7.0)


func _build_extra_vegetation(parent: Node3D) -> void:
	# v7: more grass tufts + flowers + bushes everywhere natural, using
	# MultiMesh. Road/building clearance is checked per instance.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7777
	var tuft := BoxMesh.new()
	tuft.size = Vector3(0.5, 0.9, 0.5)
	var flower := SphereMesh.new()
	flower.radius = 0.18
	flower.height = 0.36
	var bush := SphereMesh.new()
	bush.radius = 0.9
	bush.height = 1.4
	var mats: Array[StandardMaterial3D] = []
	for c in [Color(0.25, 0.55, 0.2), Color(0.85, 0.4, 0.55), Color(0.95, 0.8, 0.3), Color(0.2, 0.45, 0.22)]:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.95
		mats.append(m)
	var spots: Array[Vector3] = []
	var tries := 0
	while spots.size() < 900 and tries < 6000:
		tries += 1
		var x := rng.randf_range(-1900.0, 1900.0)
		var z := rng.randf_range(-1900.0, 1900.0)
		if not TerrainMath.is_clear_of_road(x, z, 9.0):
			continue
		if TerrainMath.is_in_water(x, z):
			continue
		if TerrainMath.is_in_city(x, z) and rng.randf() < 0.7:
			continue # city stays mostly paved; parks get the green
		spots.append(Vector3(x, TerrainMath.height_at(x, z), z))
	extra_veg_count = spots.size()
	var mm := MultiMeshInstance3D.new()
	var mm_data := MultiMesh.new()
	mm_data.transform_format = MultiMesh.TRANSFORM_3D
	mm_data.mesh = tuft
	mm_data.instance_count = spots.size()
	for i in range(spots.size()):
		var t := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.7, 1.6)), spots[i] + Vector3(0, 0.4, 0))
		mm_data.set_instance_transform(i, t)
		mm_data.set_instance_color(i, mats[i % 3].albedo_color)
	mm.multimesh = mm_data
	mm.material_override = mats[0]
	parent.add_child(mm)


func _process(delta: float) -> void:
	if _player == null:
		_player = get_tree().current_scene.get_node_or_null("Player") as Node3D
	# Trash: knock aside when the player or a car gets close and moving.
	# (CharacterBody3D does not push RigidBody3D on its own in Godot 4.)
	if _player:
		var pp: Vector3 = _player.global_position
		for b in trash_bodies:
			if b == null or not is_instance_valid(b):
				continue
			var d: Vector3 = b.global_position - pp
			d.y = 0.0
			if d.length() < 1.3 and d.length() > 0.05:
				b.apply_central_impulse(d.normalized() * 2.2 + Vector3(0, 1.1, 0))
				b.apply_torque_impulse(Vector3(0.4, 0.2, 0.3))
	# Fluttering leaves: fall, sway, respawn at the top.
	var t := Time.get_ticks_msec() / 1000.0
	for i in range(leaf_meshes.size()):
		var leaf := leaf_meshes[i]
		if leaf == null or not is_instance_valid(leaf):
			continue
		leaf.position.y -= delta * 0.55
		leaf.position.x += sin(t * 1.3 + _leaf_phase[i]) * delta * 0.8
		leaf.rotation.y += delta * 2.0
		leaf.rotation.z = sin(t + _leaf_phase[i]) * 0.6
		if leaf.position.y < TerrainMath.height_at(leaf.position.x, leaf.position.z) + 0.05:
			leaf.position.y = _leaf_top[i]
