class_name AirportSystem
extends Node3D
## v10 Stream A: main airport + island airport + lighthouse + ferry docks.
## Built as a child node of WorldBuilder (own _process for the rotating
## lighthouse beam and the night lights). All coordinates are world
## coordinates — this node sits at the origin, so child positions are
## global. No GTA assets, no downloads: structures are code-built
## (boxes / cylinders / glass), palms / rocks / parked cars reuse the
## Poly Pizza v7/v8 GLBs already in the repo.
##
## Skill patterns (godot-genre-open-world):
## - HLOD: small detail meshes get visibility_range_end (hlod_visibility
##   _config.gd pattern) so distant detail is culled whole.
## - MultiMesh foliage: island palms + island grass are batched
##   MultiMeshInstance3D (multimesh_foliage_manager.gd pattern).
## - POI density: airport + island pack a POI (terminal / tower / dock /
##   lighthouse) within every 30 s of travel.

# ---- fixed coordinates (mirror TerrainMath) ----
const MAIN_CENTER := Vector2(900.0, 1400.0)
const MAIN_RUNWAY_X0 := 640.0
const MAIN_RUNWAY_X1 := 1160.0
const MAIN_RUNWAY_Z := 1400.0
const MAIN_RUNWAY_W := 40.0
const MAIN_GROUND_Y := 0.4
const ISLAND_CENTER := Vector2(2600.0, -100.0)
const ISLAND_RUNWAY_X0 := 2400.0
const ISLAND_RUNWAY_X1 := 2800.0
const ISLAND_RUNWAY_Z := -100.0
const ISLAND_RUNWAY_W := 40.0
const ISLAND_GROUND_Y := 3.0
const BEACH_DOCK := Vector3(1855.0, -0.5, 300.0)
const ISLAND_DOCK := Vector3(2245.0, -0.5, -100.0)
const LIGHTHOUSE_POS := Vector2(2880.0, -320.0)

var rng := RandomNumberGenerator.new()
var palm_count: int = 0
var island_grass_tufts: int = 0
var edge_light_count: int = 0
var parked_car_count: int = 0
var rock_count: int = 0
var _beam_pivot: Node3D = null
var _beam_spot: SpotLight3D = null
var _night_lights: Array[OmniLight3D] = []
var _night_light_base: Array[float] = []
var _night_mats: Array[StandardMaterial3D] = []
var _night_mat_base: Array[float] = []


func build(_parent: Node3D) -> void:
	rng.seed = 1010
	_build_main_airport()
	_build_island_airport()
	_build_island_palms()
	_build_island_grass()
	_build_lighthouse()
	_build_docks()
	print("[Airport] main runway 520x40 @ (900,1400), island runway 400x40 @ (2600,-100), palms=%d grass=%d cars=%d" % [
		palm_count, island_grass_tufts, parked_car_count])


# ---------------------------------------------------------------- helpers
func _flat(color: Color, rough: float = 0.9) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	return mat


func _glass(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.metallic = 0.85
	mat.roughness = 0.12
	return mat


func _emissive(color: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	return mat


func _box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material, hlod_end: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	if hlod_end > 0.0:
		mi.visibility_range_begin = 0.0
		mi.visibility_range_end = hlod_end
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, node_name: String, top_r: float, bot_r: float, height: float, pos: Vector3, mat: Material, hlod_end: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cyl := CylinderMesh.new()
	cyl.top_radius = top_r
	cyl.bottom_radius = bot_r
	cyl.height = height
	cyl.radial_segments = 12
	mi.mesh = cyl
	mi.material_override = mat
	mi.position = pos
	if hlod_end > 0.0:
		mi.visibility_range_begin = 0.0
		mi.visibility_range_end = hlod_end
	parent.add_child(mi)
	return mi


func _label(parent: Node3D, node_name: String, text: String, pos: Vector3, color: Color, font_size: int, pixel_size: float, flat: bool = false) -> Label3D:
	var l := Label3D.new()
	l.name = node_name
	l.text = text
	l.font_size = font_size
	l.pixel_size = pixel_size
	l.position = pos
	l.modulate = color
	l.outline_size = 16
	l.outline_modulate = Color(0, 0, 0)
	if flat:
		l.rotation.x = -PI * 0.5
	parent.add_child(l)
	return l


func _night_light(parent: Node3D, pos: Vector3, color: Color, energy: float, light_range: float) -> OmniLight3D:
	var omni := OmniLight3D.new()
	omni.position = pos
	omni.light_color = color
	omni.light_energy = 0.0
	omni.omni_range = light_range
	omni.shadow_enabled = false
	parent.add_child(omni)
	_night_lights.append(omni)
	_night_light_base.append(energy)
	return omni


func _night_emissive(mat: StandardMaterial3D, day_energy: float, night_energy: float) -> void:
	# Tracked so _process can raise the glow at night.
	mat.emission_energy_multiplier = day_energy
	_night_mats.append(mat)
	_night_mat_base.append(night_energy)


# ---------------------------------------------------------------- main airport
func _build_main_airport() -> void:
	var root := Node3D.new()
	root.name = "MainAirport"
	add_child(root)
	_build_runway(root, "MainRunway", Vector2(MAIN_RUNWAY_X0, MAIN_RUNWAY_Z),
		MAIN_RUNWAY_X1 - MAIN_RUNWAY_X0, MAIN_RUNWAY_W, MAIN_GROUND_Y, true)
	# Taxiway (south of the runway) + apron (north, in front of terminal).
	_box(root, "Taxiway", Vector3(520.0, 0.14, 12.0),
		Vector3(900.0, MAIN_GROUND_Y + 0.07, 1446.0), _flat(Color(0.22, 0.22, 0.24), 0.95))
	_box(root, "Apron", Vector3(180.0, 0.14, 22.0),
		Vector3(900.0, MAIN_GROUND_Y + 0.07, 1369.0), _flat(Color(0.4, 0.4, 0.42), 0.95))
	_build_terminal(root)
	_build_tower(root, Vector2(1150.0, 1340.0), 28.0, "ControlTower")
	_build_hangar(root)
	_build_parking(root)
	_build_fuel_truck(root)
	_build_windsock(root)


## Shared runway builder (main + island). Slab + white centreline dashes
## + threshold stripes + flat 09/27 numbers + emissive edge lights.
## `lights`: main runway also gets 4 real OmniLights (night only);
## the island runway relies on emissive material alone (perf).
func _build_runway(parent: Node3D, node_name: String, west_end: Vector2, length: float, width: float, ground_y: float, lights: bool) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	parent.add_child(root)
	var cx := west_end.x + length * 0.5
	var cz := west_end.y
	_box(root, "Slab", Vector3(length, 0.24, width),
		Vector3(cx, ground_y + 0.12, cz), _flat(Color(0.16, 0.16, 0.18), 0.95))
	var white := _flat(Color(0.95, 0.95, 0.95), 0.8)
	# Centreline dashes every 24 m.
	var n_dash := int(length / 24.0)
	for i in range(n_dash):
		var dx := -length * 0.5 + 12.0 + float(i) * 24.0
		_box(root, "Dash%d" % i, Vector3(12.0, 0.02, 1.2),
			Vector3(cx + dx, ground_y + 0.26, cz), white, 900.0)
	# Threshold stripes: 6 bars at each end.
	for end in [-1.0, 1.0]:
		for k in range(6):
			var off := (float(k) - 2.5) * 5.0
			_box(root, "Threshold%d_%d" % [int(end), k], Vector3(14.0, 0.02, 2.2),
				Vector3(cx + end * (length * 0.5 - 12.0), ground_y + 0.26, cz + off), white, 900.0)
	# Runway numbers, laid flat on the asphalt: 09 (west, heading east),
	# 27 (east, heading west).
	_label(root, "Num09", "09", Vector3(west_end.x + 32.0, ground_y + 0.3, cz),
		Color(1, 1, 1), 96, 0.09, true)
	_label(root, "Num27", "27", Vector3(west_end.x + length - 32.0, ground_y + 0.3, cz),
		Color(1, 1, 1), 96, 0.09, true)
	# Edge lights: emissive spheres every 40 m on both edges.
	var lamp_mat := _emissive(Color(1.0, 0.9, 0.5), 1.6)
	_night_emissive(lamp_mat, 0.4, 2.5)
	var n_edge := int(length / 40.0)
	for i in range(n_edge + 1):
		var ex := west_end.x + float(i) * 40.0
		for ez in [cz - width * 0.5 + 1.0, cz + width * 0.5 - 1.0]:
			var bulb := MeshInstance3D.new()
			bulb.name = "EdgeLight%d" % edge_light_count
			var sph := SphereMesh.new()
			sph.radius = 0.28
			sph.height = 0.56
			bulb.mesh = sph
			bulb.material_override = lamp_mat
			bulb.position = Vector3(ex, ground_y + 0.4, ez)
			bulb.visibility_range_begin = 0.0
			bulb.visibility_range_end = 600.0
			root.add_child(bulb)
			edge_light_count += 1
	if lights:
		# 4 real lights only (perf budget): quarter points, both edges.
		for qx in [770.0, 900.0, 1030.0]:
			_night_light(root, Vector3(qx, ground_y + 3.0, cz + width * 0.5 + 4.0),
				Color(1.0, 0.85, 0.55), 2.0, 30.0)
		_night_light(root, Vector3(900.0, ground_y + 3.0, cz - width * 0.5 - 4.0),
			Color(1.0, 0.85, 0.55), 2.0, 30.0)
	return root


func _build_terminal(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "Terminal"
	parent.add_child(root)
	var gy := MAIN_GROUND_Y
	var glass := _glass(Color(0.45, 0.65, 0.9))
	# Glass hall + roof + door + interior light.
	_box(root, "Hall", Vector3(70.0, 12.0, 24.0),
		Vector3(900.0, gy + 6.0, 1330.0), glass, 1500.0)
	_box(root, "Roof", Vector3(74.0, 1.0, 28.0),
		Vector3(900.0, gy + 12.5, 1330.0), _flat(Color(0.2, 0.22, 0.28), 0.6))
	_box(root, "Door", Vector3(6.0, 7.0, 0.4),
		Vector3(900.0, gy + 3.5, 1342.2), _flat(Color(0.1, 0.1, 0.12), 0.5))
	var interior := _emissive(Color(1.0, 0.9, 0.6), 0.0)
	_night_emissive(interior, 0.0, 1.8)
	_box(root, "InteriorGlow", Vector3(66.0, 0.4, 20.0),
		Vector3(900.0, gy + 10.5, 1330.0), interior, 400.0)
	_night_light(root, Vector3(900.0, gy + 9.0, 1330.0),
		Color(1.0, 0.9, 0.6), 2.5, 40.0)
	_label(root, "Sign", "RAKIBUL INTERNATIONAL AIRPORT",
		Vector3(900.0, gy + 15.5, 1343.0), Color(0.4, 0.9, 1.0), 64, 0.035)
	# Check-in columns on the apron side (HLOD: hidden far away).
	for cx in [872.0, 900.0, 928.0]:
		_box(root, "Column", Vector3(1.2, 10.0, 1.2),
			Vector3(cx, gy + 5.0, 1343.5), _flat(Color(0.75, 0.75, 0.78), 0.5), 600.0)


func _build_tower(parent: Node3D, pos: Vector2, height: float, node_name: String) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	parent.add_child(root)
	var gy := MAIN_GROUND_Y if node_name == "ControlTower" else ISLAND_GROUND_Y
	_cyl(root, "Shaft", 2.6, 3.4, height,
		Vector3(pos.x, gy + height * 0.5, pos.y), _flat(Color(0.8, 0.8, 0.82), 0.7), 1500.0)
	_cyl(root, "Cab", 5.0, 4.2, 4.0,
		Vector3(pos.x, gy + height + 2.0, pos.y), _glass(Color(0.3, 0.55, 0.85)), 1500.0)
	_cyl(root, "CabRoof", 5.4, 5.4, 0.6,
		Vector3(pos.x, gy + height + 4.3, pos.y), _flat(Color(0.2, 0.2, 0.25), 0.6), 1200.0)
	var ant_mat := _emissive(Color(1.0, 0.2, 0.2), 1.5)
	_night_emissive(ant_mat, 0.6, 2.5)
	_cyl(root, "Antenna", 0.06, 0.06, 5.0,
		Vector3(pos.x, gy + height + 7.0, pos.y), _flat(Color(0.3, 0.3, 0.32), 0.5), 1200.0)
	var tip := MeshInstance3D.new()
	tip.name = "AntennaTip"
	var sph := SphereMesh.new()
	sph.radius = 0.3
	sph.height = 0.6
	tip.mesh = sph
	tip.material_override = ant_mat
	tip.position = Vector3(pos.x, gy + height + 9.6, pos.y)
	tip.visibility_range_begin = 0.0
	tip.visibility_range_end = 1200.0
	root.add_child(tip)
	return root


func _build_hangar(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "Hangar"
	parent.add_child(root)
	var gy := MAIN_GROUND_Y
	_box(root, "Body", Vector3(40.0, 14.0, 30.0),
		Vector3(1210.0, gy + 7.0, 1400.0), _flat(Color(0.55, 0.58, 0.62), 0.7), 1500.0)
	# Curved-look roof: a flattened half-cylinder.
	var roof := MeshInstance3D.new()
	roof.name = "Roof"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 15.0
	cyl.bottom_radius = 15.0
	cyl.height = 40.0
	cyl.radial_segments = 12
	roof.mesh = cyl
	roof.material_override = _flat(Color(0.35, 0.38, 0.42), 0.6)
	roof.rotation.z = PI * 0.5
	roof.scale = Vector3(1, 1, 0.35)
	roof.position = Vector3(1210.0, gy + 14.0, 1400.0)
	roof.visibility_range_begin = 0.0
	roof.visibility_range_end = 1500.0
	root.add_child(roof)
	_box(root, "Door", Vector3(0.4, 10.0, 24.0),
		Vector3(1189.8, gy + 5.0, 1400.0), _flat(Color(0.25, 0.28, 0.32), 0.6))


func _build_parking(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "ParkingLot"
	parent.add_child(root)
	var gy := MAIN_GROUND_Y
	_box(root, "Lot", Vector3(110.0, 0.12, 44.0),
		Vector3(725.0, gy + 0.06, 1470.0), _flat(Color(0.3, 0.3, 0.32), 0.95))
	var white := _flat(Color(0.9, 0.9, 0.9), 0.8)
	for i in range(6):
		_box(root, "Bay%d" % i, Vector3(0.3, 0.02, 8.0),
			Vector3(685.0 + float(i) * 16.0, gy + 0.14, 1470.0), white, 600.0)
	# Parked cars: reuse the existing v7 car GLBs.
	var car_files: Array[String] = [
		"res://assets/poly_pizza_v7/car/car.glb",
		"res://assets/poly_pizza_v7/car/taxi.glb",
		"res://assets/poly_pizza_v7/car/sports_car.glb",
		"res://assets/poly_pizza_v7/car/old_car.glb",
	]
	var spots: Array[Vector2] = [
		Vector2(693.0, 1462.0), Vector2(709.0, 1478.0),
		Vector2(725.0, 1462.0), Vector2(741.0, 1478.0),
	]
	for i in range(car_files.size()):
		var inst := GlbUtil.load_glb(car_files[i])
		if inst == null:
			continue
		var p: Vector2 = spots[i]
		inst.position = Vector3(p.x, TerrainMath.height_at(p.x, p.y), p.y)
		inst.rotation.y = deg_to_rad(180.0 if i % 2 == 0 else 0.0)
		root.add_child(inst)
		GlbUtil.normalize_to_height(inst, 2.0)
		parked_car_count += 1


func _build_fuel_truck(parent: Node3D) -> void:
	# Code-built (no GLB dependency): cab + tank + wheels, parked on
	# the apron next to the terminal.
	var root := Node3D.new()
	root.name = "FuelTruck"
	parent.add_child(root)
	var gy := MAIN_GROUND_Y
	_box(root, "Tank", Vector3(5.5, 2.2, 2.2),
		Vector3(950.0, gy + 1.6, 1368.0), _flat(Color(0.9, 0.9, 0.92), 0.4), 800.0)
	_box(root, "Cab", Vector3(2.0, 2.0, 2.0),
		Vector3(954.0, gy + 1.5, 1368.0), _flat(Color(0.85, 0.2, 0.15), 0.5), 800.0)
	var wheel_mat := _flat(Color(0.1, 0.1, 0.1), 0.9)
	for wx in [947.5, 952.5, 955.0]:
		for wz in [1366.9, 1369.1]:
			_cyl(root, "Wheel", 0.55, 0.55, 0.3,
				Vector3(wx, gy + 0.55, wz), wheel_mat, 600.0)


func _build_windsock(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "Windsock"
	parent.add_child(root)
	var gy := MAIN_GROUND_Y
	_cyl(root, "Pole", 0.09, 0.12, 6.0,
		Vector3(620.0, gy + 3.0, 1440.0), _flat(Color(0.85, 0.85, 0.88), 0.5), 800.0)
	var sock := MeshInstance3D.new()
	sock.name = "Sock"
	var cone := CylinderMesh.new()
	cone.top_radius = 0.25
	cone.bottom_radius = 0.6
	cone.height = 2.2
	cone.radial_segments = 8
	sock.mesh = cone
	sock.material_override = _flat(Color(0.95, 0.45, 0.1), 0.7)
	sock.rotation.z = PI * 0.5 - 0.25
	sock.position = Vector3(621.2, gy + 5.8, 1440.0)
	sock.visibility_range_begin = 0.0
	sock.visibility_range_end = 800.0
	root.add_child(sock)


# ---------------------------------------------------------------- island airport
func _build_island_airport() -> void:
	var root := Node3D.new()
	root.name = "IslandAirport"
	add_child(root)
	_build_runway(root, "IslandRunway", Vector2(ISLAND_RUNWAY_X0, ISLAND_RUNWAY_Z),
		ISLAND_RUNWAY_X1 - ISLAND_RUNWAY_X0, ISLAND_RUNWAY_W, ISLAND_GROUND_Y, false)
	# Terminal hut (wood walls + roof) + small tower.
	var hut := Node3D.new()
	hut.name = "IslandTerminal"
	root.add_child(hut)
	_box(hut, "Walls", Vector3(14.0, 4.5, 9.0),
		Vector3(2600.0, ISLAND_GROUND_Y + 2.25, -165.0), _flat(Color(0.6, 0.45, 0.28), 0.95), 1200.0)
	_box(hut, "Roof", Vector3(16.0, 0.6, 11.0),
		Vector3(2600.0, ISLAND_GROUND_Y + 4.8, -165.0), _flat(Color(0.75, 0.3, 0.2), 0.9), 1200.0)
	_box(hut, "Door", Vector3(2.0, 3.0, 0.3),
		Vector3(2600.0, ISLAND_GROUND_Y + 1.5, -160.4), _flat(Color(0.15, 0.12, 0.1), 0.8), 800.0)
	_label(hut, "Sign", "ISLAND AIRPORT",
		Vector3(2600.0, ISLAND_GROUND_Y + 6.2, -159.5), Color(1, 1, 1), 48, 0.03)
	_build_tower(root, Vector2(2570.0, -165.0), 12.0, "IslandTower")
	# Rocks on the island shore (v7 rock GLBs).
	for path in ["res://assets/poly_pizza_v7/rock/rock.glb", "res://assets/poly_pizza_v7/rock/rocks.glb"]:
		for spot in [Vector2(2280.0, -330.0), Vector2(2920.0, 180.0), Vector2(2450.0, 240.0)]:
			var inst := GlbUtil.load_glb(path)
			if inst == null:
				break
			inst.position = Vector3(spot.x, TerrainMath.height_at(spot.x, spot.y), spot.y)
			inst.rotation.y = rng.randf_range(0.0, TAU)
			root.add_child(inst)
			GlbUtil.normalize_to_height(inst, rng.randf_range(1.5, 3.0))
			rock_count += 1


# ---------------------------------------------------------------- island palms (MultiMesh)
func _build_island_palms() -> void:
	var files: Array[String] = [
		"res://assets/poly_pizza_v7/palm/bismarck_palm_tree.glb",
		"res://assets/poly_pizza_v7/palm/olive_palm_tree.glb",
		"res://assets/poly_pizza_v7/palm/small_palm_trees_3.glb",
		"res://assets/poly_pizza_v8/coconut_tree/coconut_palm_tree.glb",
		"res://assets/poly_pizza_v8/coconut_tree/palm_tree.glb",
	]
	for path in files:
		var inst := GlbUtil.load_glb(path)
		if inst == null:
			continue
		var merged := GlbUtil.merge_scene_meshes(inst)
		inst.queue_free()
		if merged == null:
			continue
		var box := merged.get_aabb()
		var base_scale := 7.0 / maxf(box.size.y, 0.01)
		var count := 14
		var mm := MultiMeshInstance3D.new()
		mm.name = "IslandPalms_" + path.get_file().get_basename()
		mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_colors = true
		m.mesh = merged
		m.instance_count = count
		mm.multimesh = m
		mm.visibility_range_begin = 0.0
		mm.visibility_range_end = 1200.0
		add_child(mm)
		var placed := 0
		var tries := 0
		while placed < count and tries < count * 40:
			tries += 1
			var a := rng.randf_range(0.0, TAU)
			var r := sqrt(rng.randf()) * 290.0
			var x := ISLAND_CENTER.x + cos(a) * r * TerrainMath.ISLAND_STRETCH_X
			var z := ISLAND_CENTER.y + sin(a) * r
			# Keep palms off the runway strip and the terminal hut.
			if x > 2380.0 and x < 2820.0 and z > -140.0 and z < -60.0:
				continue
			if Vector2(x, z).distance_to(Vector2(2600.0, -165.0)) < 20.0:
				continue
			var y := TerrainMath.height_at(x, z)
			if y < 0.4:
				continue
			var s := base_scale * rng.randf_range(0.8, 1.3)
			var rot := rng.randf_range(0.0, TAU)
			var tr := Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(s, s, s)),
				Vector3(x, y - box.position.y * s, z))
			m.set_instance_transform(placed, tr)
			var tint := rng.randf_range(0.9, 1.1)
			m.set_instance_color(placed, Color(tint, tint, tint))
			placed += 1
		if placed < count:
			m.instance_count = placed
		palm_count += placed


# ---------------------------------------------------------------- island grass (small MultiMesh patch)
func _build_island_grass() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for yaw in [0.0, PI * 0.5]:
		var dir := Vector3(cos(yaw), 0.0, sin(yaw))
		var side := Vector3(-sin(yaw), 0.0, cos(yaw))
		var hw := 0.16
		var base := [
			Vector3(-side.x * hw, 0.0, -side.z * hw),
			Vector3(side.x * hw, 0.0, side.z * hw),
			Vector3(-side.x * hw * 0.3, 0.55, -side.z * hw * 0.3),
			Vector3(side.x * hw * 0.3, 0.55, side.z * hw * 0.3),
		]
		var uvs: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]
		for tri in [[0, 1, 2], [1, 3, 2]]:
			for vi in tri:
				st.set_uv(uvs[vi])
				st.add_vertex(base[vi])
	st.generate_normals()
	var blade := st.commit()
	var mat := ShaderMaterial.new()
	var shader := load("res://shaders/grass.gdshader") as Shader
	mat.shader = shader
	mat.set_shader_parameter("base_color", Color(0.16, 0.42, 0.10))
	mat.set_shader_parameter("tip_color", Color(0.55, 0.78, 0.25))
	mat.set_shader_parameter("wind_strength", 0.55)
	mat.set_shader_parameter("wind_speed", 1.3)
	mat.set_shader_parameter("gust_strength", 0.35)
	var count := 800
	var mm := MultiMeshInstance3D.new()
	mm.name = "IslandGrass"
	mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.mesh = blade
	m.instance_count = count
	mm.multimesh = m
	mm.material_override = mat
	mm.visibility_range_begin = 0.0
	mm.visibility_range_end = 900.0
	add_child(mm)
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 30:
		tries += 1
		var a := rng.randf_range(0.0, TAU)
		var r := sqrt(rng.randf()) * 290.0
		var x := ISLAND_CENTER.x + cos(a) * r * TerrainMath.ISLAND_STRETCH_X
		var z := ISLAND_CENTER.y + sin(a) * r
		if x > 2380.0 and x < 2820.0 and z > -140.0 and z < -60.0:
			continue
		var y := TerrainMath.height_at(x, z)
		if y < 0.4:
			continue
		var s := rng.randf_range(0.8, 1.6)
		var rot := rng.randf_range(0.0, TAU)
		var tr := Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(s, s, s)),
			Vector3(x, y - 0.02, z))
		m.set_instance_transform(placed, tr)
		var v := rng.randf_range(0.85, 1.15)
		m.set_instance_color(placed, Color(v, v, v))
		placed += 1
	if placed < count:
		m.instance_count = placed
	island_grass_tufts = placed


# ---------------------------------------------------------------- lighthouse + docks
func _build_lighthouse() -> void:
	var root := Node3D.new()
	root.name = "Lighthouse"
	add_child(root)
	var gy := TerrainMath.height_at(LIGHTHOUSE_POS.x, LIGHTHOUSE_POS.y)
	var white := _flat(Color(0.92, 0.92, 0.9), 0.8)
	var red := _flat(Color(0.85, 0.15, 0.12), 0.8)
	_cyl(root, "TowerLow", 2.0, 2.6, 7.0,
		Vector3(LIGHTHOUSE_POS.x, gy + 3.5, LIGHTHOUSE_POS.y), white, 2000.0)
	_cyl(root, "TowerBand", 2.1, 2.2, 2.0,
		Vector3(LIGHTHOUSE_POS.x, gy + 8.0, LIGHTHOUSE_POS.y), red, 2000.0)
	_cyl(root, "TowerHigh", 1.8, 2.0, 7.0,
		Vector3(LIGHTHOUSE_POS.x, gy + 12.5, LIGHTHOUSE_POS.y), white, 2000.0)
	_cyl(root, "LampRoom", 2.2, 2.2, 2.0,
		Vector3(LIGHTHOUSE_POS.x, gy + 17.0, LIGHTHOUSE_POS.y), _glass(Color(0.9, 0.95, 0.6)), 2000.0)
	_cyl(root, "Cap", 0.4, 2.4, 1.5,
		Vector3(LIGHTHOUSE_POS.x, gy + 18.7, LIGHTHOUSE_POS.y), _flat(Color(0.15, 0.15, 0.18), 0.6), 1500.0)
	# Rotating beam: pivot at the lamp room, emissive bar + SpotLight3D.
	_beam_pivot = Node3D.new()
	_beam_pivot.name = "BeamPivot"
	_beam_pivot.position = Vector3(LIGHTHOUSE_POS.x, gy + 17.0, LIGHTHOUSE_POS.y)
	root.add_child(_beam_pivot)
	var beam_mat := _emissive(Color(1.0, 0.95, 0.6), 0.0)
	_night_emissive(beam_mat, 0.0, 3.0)
	var beam := MeshInstance3D.new()
	beam.name = "Beam"
	var bbox := BoxMesh.new()
	bbox.size = Vector3(60.0, 0.6, 0.6)
	beam.mesh = bbox
	beam.material_override = beam_mat
	beam.position = Vector3(30.0, 0, 0)
	_beam_pivot.add_child(beam)
	_beam_spot = SpotLight3D.new()
	_beam_spot.position = Vector3(0, 0, 0)
	_beam_spot.rotation.y = -PI * 0.5 # SpotLight points -Z; aim it +X.
	_beam_spot.light_color = Color(1.0, 0.95, 0.7)
	_beam_spot.light_energy = 0.0
	_beam_spot.spot_range = 150.0
	_beam_spot.spot_angle = 12.0
	_beam_spot.shadow_enabled = false
	_beam_pivot.add_child(_beam_spot)
	_night_light(root, Vector3(LIGHTHOUSE_POS.x, gy + 17.0, LIGHTHOUSE_POS.y),
		Color(1.0, 0.95, 0.6), 3.0, 60.0)


func _build_docks() -> void:
	var wood := _flat(Color(0.5, 0.38, 0.22), 0.95)
	var docks: Array = [
		["BeachDock", Vector3(1810.0, 0.8, 300.0), 90.0],
		["IslandDock", Vector3(2217.0, 0.8, -100.0), 55.0],
	]
	for dock in docks:
		var dock_name: String = dock[0]
		var centre: Vector3 = dock[1]
		var length: float = dock[2]
		var root := Node3D.new()
		root.name = dock_name
		add_child(root)
		_box(root, "Pier", Vector3(length, 0.5, 4.0), centre, wood, 1200.0)
		# Piles down into the water.
		var n_pile := int(length / 12.0)
		for i in range(n_pile + 1):
			var px := centre.x - length * 0.5 + float(i) * 12.0
			for pz in [centre.z - 1.6, centre.z + 1.6]:
				_cyl(root, "Pile%d" % i, 0.25, 0.25, 5.0,
					Vector3(px, -1.5, pz), _flat(Color(0.3, 0.22, 0.12), 1.0), 800.0)
		_label(root, "Sign", "FERRY PIER",
			Vector3(centre.x, 3.2, centre.z), Color(1, 1, 1), 48, 0.03)


# ---------------------------------------------------------------- per-frame
func _process(delta: float) -> void:
	var night := Game.night_factor
	if _beam_pivot:
		_beam_pivot.rotation.y += delta * 0.5
	if _beam_spot:
		_beam_spot.light_energy = night * 4.0
	for i in range(_night_lights.size()):
		_night_lights[i].light_energy = night * _night_light_base[i]
	for i in range(_night_mats.size()):
		var base: float = _night_mat_base[i]
		_night_mats[i].emission_energy_multiplier = lerpf(
			_night_mats[i].emission_energy_multiplier, night * base + (0.4 if base > 2.0 else 0.0), 0.1)
