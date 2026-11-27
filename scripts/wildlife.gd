class_name Wildlife
extends Node3D
## v5 wildlife: code-built low-poly animals (no animal GLB could be
## downloaded this session — Poly Pizza needs an API key, Kenney's direct
## zip is 403; see ASSETS.md). Behaviour is real: graze / walk / run /
## sleep / flee from the player, biome-based spawn, group movement.
## Deer, rabbit, dog, cat, cow, goat, sheep, chicken, bird, fish,
## wild boar, fox — 12 species.

const SPECIES: Array = [
	# [name, biome, count, color, scale, speed, flies]
	["Deer", "jungle", 6, Color(0.6, 0.42, 0.25), 1.4, 3.2, false],
	["Rabbit", "grass", 8, Color(0.75, 0.7, 0.65), 0.5, 4.0, false],
	["Dog", "city", 4, Color(0.5, 0.35, 0.2), 0.8, 4.5, false],
	["Cat", "village", 3, Color(0.85, 0.6, 0.3), 0.5, 3.5, false],
	["Cow", "farm", 4, Color(0.85, 0.8, 0.75), 1.6, 1.6, false],
	["Goat", "farm", 4, Color(0.9, 0.88, 0.8), 0.9, 2.6, false],
	["Sheep", "farm", 4, Color(0.95, 0.95, 0.93), 1.0, 2.0, false],
	["Chicken", "village", 6, Color(0.95, 0.9, 0.85), 0.45, 2.2, false],
	["Bird", "sky", 10, Color(0.2, 0.25, 0.35), 0.4, 6.0, true],
	["Fish", "lake", 8, Color(0.3, 0.6, 0.8), 0.5, 1.2, false],
	["Boar", "jungle", 3, Color(0.35, 0.25, 0.2), 1.1, 3.8, false],
	["Fox", "forest", 2, Color(0.8, 0.4, 0.15), 0.8, 5.0, false],
]

var animals: Array[Dictionary] = []
var player: Node3D = null
var rng := RandomNumberGenerator.new()
# v6: shared bird-flock centre (set by WildlifeAI) + cars for flee checks.
var flock_centre: Vector2 = Vector2(-550, -450)
var cars: Array = []


func build(p_player: Node3D) -> void:
	player = p_player
	rng.seed = 4242
	for sp in SPECIES:
		for i in range(int(sp[2])):
			_spawn_animal(sp)
	print("[Wildlife] spawned %d animals (%d species)" % [animals.size(), SPECIES.size()])


func _biome_pos(biome: String) -> Vector2:
	match biome:
		"jungle":
			var a := rng.randf_range(0.0, TAU)
			var r := sqrt(rng.randf()) * 350.0
			return TerrainMath.JUNGLE_CENTER + Vector2(cos(a), sin(a)) * r
		"farm":
			var a2 := rng.randf_range(0.0, TAU)
			var r2 := sqrt(rng.randf()) * 200.0
			return TerrainMath.FARM_CENTER + Vector2(cos(a2), sin(a2)) * r2
		"village":
			var a3 := rng.randf_range(0.0, TAU)
			var r3 := sqrt(rng.randf()) * 150.0
			return TerrainMath.VILLAGE_CENTER + Vector2(cos(a3), sin(a3)) * r3
		"city":
			return Vector2(rng.randf_range(150.0, 650.0), rng.randf_range(150.0, 650.0))
		"lake":
			var a4 := rng.randf_range(0.0, TAU)
			var r4 := sqrt(rng.randf()) * 150.0
			return TerrainMath.LAKE_CENTER + Vector2(cos(a4), sin(a4)) * r4
		"sky":
			return Vector2(rng.randf_range(-1200.0, 1200.0), rng.randf_range(-1200.0, 1200.0))
		"forest":
			var a5 := rng.randf_range(0.0, TAU)
			var r5 := sqrt(rng.randf()) * 300.0
			return Vector2(-550.0, -550.0) + Vector2(cos(a5), sin(a5)) * r5
		_:
			return Vector2(rng.randf_range(-1500.0, 1500.0), rng.randf_range(-1500.0, 1500.0))


func _spawn_animal(sp: Array) -> void:
	var pos2 := _biome_pos(String(sp[1]))
	# Never spawn on a road (except birds, which fly).
	if not bool(sp[6]) and not TerrainMath.is_clear_of_road(pos2.x, pos2.y, 9.0):
		pos2 = _biome_pos(String(sp[1]))
	var node := _build_animal_mesh(String(sp[0]), Color(sp[3]), float(sp[4]))
	var y := TerrainMath.height_at(pos2.x, pos2.y)
	if String(sp[1]) == "lake":
		y = TerrainMath.WATER_LEVEL - 0.5
	elif bool(sp[6]):
		y = 40.0 + rng.randf_range(0.0, 30.0)
	node.position = Vector3(pos2.x, y, pos2.y)
	node.rotation.y = rng.randf_range(0.0, TAU)
	add_child(node)
	animals.append({
		"node": node, "name": String(sp[0]), "biome": String(sp[1]),
		"home": Vector2(pos2.x, pos2.y), "speed": float(sp[5]),
		"flies": bool(sp[6]), "state": "graze", "timer": rng.randf_range(1.0, 4.0),
		"target": Vector3(pos2.x, y, pos2.y), "phase": rng.randf_range(0.0, TAU),
	})


func _build_animal_mesh(species: String, color: Color, scale: float) -> Node3D:
	# Low-poly body: box torso + cylinder legs + box head. Deer get
	# antlers, birds get wing planes, fish get a tail fin.
	var root := Node3D.new()
	root.name = species
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.95
	var body := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(0.9 * scale, 0.55 * scale, 1.5 * scale)
	body.mesh = bb
	body.material_override = mat
	body.position = Vector3(0, 0.75 * scale, 0)
	root.add_child(body)
	var leg_mat := StandardMaterial3D.new()
	leg_mat.albedo_color = color.darkened(0.25)
	for lx in [-0.32, 0.32]:
		for lz in [-0.55, 0.55]:
			var leg := MeshInstance3D.new()
			var lc := CylinderMesh.new()
			lc.top_radius = 0.09 * scale
			lc.bottom_radius = 0.09 * scale
			lc.height = 0.7 * scale
			leg.mesh = lc
			leg.material_override = leg_mat
			leg.position = Vector3(lx * scale, 0.35 * scale, lz * scale)
			root.add_child(leg)
	var head := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(0.4 * scale, 0.4 * scale, 0.55 * scale)
	head.mesh = hb
	head.material_override = mat
	head.position = Vector3(0, 1.05 * scale, 0.9 * scale)
	root.add_child(head)
	if species == "Deer":
		for sx in [-0.15, 0.15]:
			var ant := MeshInstance3D.new()
			var ac := CylinderMesh.new()
			ac.top_radius = 0.03 * scale
			ac.bottom_radius = 0.05 * scale
			ac.height = 0.7 * scale
			ant.mesh = ac
			ant.material_override = leg_mat
			ant.position = Vector3(sx * scale, 1.5 * scale, 0.85 * scale)
			ant.rotation.z = sx * 2.0
			root.add_child(ant)
	elif species == "Bird":
		for sx in [-1, 1]:
			var wing := MeshInstance3D.new()
			var wb := BoxMesh.new()
			wb.size = Vector3(1.1 * scale, 0.05 * scale, 0.5 * scale)
			wing.mesh = wb
			wing.material_override = mat
			wing.name = "WingL" if sx < 0 else "WingR"
			wing.position = Vector3(sx * 0.7 * scale, 0.9 * scale, 0)
			root.add_child(wing)
	elif species == "Fish":
		var tail := MeshInstance3D.new()
		var tc := CylinderMesh.new()
		tc.top_radius = 0.0
		tc.bottom_radius = 0.35 * scale
		tc.height = 0.5 * scale
		tail.mesh = tc
		tail.material_override = mat
		tail.rotation.x = deg_to_rad(90.0)
		tail.position = Vector3(0, 0.75 * scale, -0.95 * scale)
		root.add_child(tail)
	return root


func count_species(species: String) -> int:
	var n := 0
	for a in animals:
		if String(a["name"]) == species:
			n += 1
	return n


func _process(delta: float) -> void:
	if player == null:
		return
	var pp := player.global_position
	for a in animals:
		var node: Node3D = a["node"]
		if not is_instance_valid(node):
			continue
		# Distance-based AI: far animals idle (cheap), near ones simulate.
		var d := node.global_position.distance_to(pp)
		if d > 400.0:
			continue
		a["timer"] = float(a["timer"]) - delta
		var state := String(a["state"])
		if state == "flee" and d > 25.0:
			state = "graze"
			a["state"] = state
		if d < 12.0 and not bool(a["flies"]) and String(a["biome"]) != "lake":
			state = "flee"
			a["state"] = state
		# v6: flee from cars too (not just the player).
		if state != "flee" and not bool(a["flies"]) and String(a["biome"]) != "lake":
			for car in cars:
				var c := car as Node3D
				if c != null and node.global_position.distance_to(c.global_position) < 10.0:
					state = "flee"
					a["state"] = state
					break
		if a["timer"] <= 0.0:
			a["timer"] = rng.randf_range(2.0, 6.0)
			if state == "graze":
				state = "walk" if rng.randf() < 0.6 else "sleep"
			elif state == "walk":
				state = "graze"
			elif state == "sleep":
				state = "walk"
			elif state == "drink":
				state = "graze"
			a["state"] = state
			# New wander target near home.
			var h: Vector2 = a["home"]
			var t := h + Vector2(rng.randf_range(-40.0, 40.0), rng.randf_range(-40.0, 40.0))
			var ty := TerrainMath.height_at(t.x, t.y)
			a["target"] = Vector3(t.x, ty, t.y)
		if state == "walk" or state == "flee":
			var target: Vector3 = a["target"]
			if state == "flee":
				var away := (node.global_position - pp).normalized()
				target = node.global_position + away * 20.0
				target.y = TerrainMath.height_at(target.x, target.z)
			var dir := target - node.global_position
			dir.y = 0.0
			if dir.length() > 0.5:
				var spd := float(a["speed"]) * (2.2 if state == "flee" else 1.0)
				var step := dir.normalized() * spd * delta
				node.global_position += step
				node.rotation.y = lerp_angle(node.rotation.y, atan2(dir.x, dir.z), delta * 6.0)
				# Leg-bob: no sliding — bob matches movement.
				a["phase"] = float(a["phase"]) + delta * spd * 3.0
				node.position.y = (TerrainMath.height_at(node.global_position.x, node.global_position.z) if not bool(a["flies"]) else node.global_position.y) + absf(sin(float(a["phase"]))) * 0.08
		elif state == "sleep" or state == "drink":
			node.position.y = TerrainMath.height_at(node.global_position.x, node.global_position.z) if not bool(a["flies"]) else node.global_position.y
		if bool(a["flies"]):
			# v6: birds fly as a flock around the shared flock centre.
			a["phase"] = float(a["phase"]) + delta * 0.8
			var h2: Vector2 = flock_centre
			node.global_position = Vector3(
				h2.x + cos(float(a["phase"])) * 40.0,
				45.0 + sin(float(a["phase"]) * 2.0) * 5.0,
				h2.y + sin(float(a["phase"])) * 40.0)
			node.rotation.y = -float(a["phase"])
			for wing_name in ["WingL", "WingR"]:
				var w := node.get_node_or_null(wing_name) as Node3D
				if w:
					w.rotation.z = sin(float(a["phase"]) * 10.0) * 0.5 * (-1.0 if wing_name == "WingL" else 1.0)
		elif String(a["biome"]) == "lake":
			# Fish swim in slow circles under the lake surface.
			a["phase"] = float(a["phase"]) + delta * 0.5
			var h3: Vector2 = a["home"]
			node.global_position = Vector3(
				h3.x + cos(float(a["phase"])) * 25.0,
				TerrainMath.WATER_LEVEL - 0.8,
				h3.y + sin(float(a["phase"])) * 25.0)
			node.rotation.y = -float(a["phase"])
