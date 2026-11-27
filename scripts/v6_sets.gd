class_name V6Sets
extends Node3D
## v6 new sets / elements — 10 themed sets, 30+ distinct code-built
## props (no GLB downloads were available for these in this session;
## see ASSETS.md). Every prop is placed through _place(), which nudges
## it until TerrainMath.is_clear_of_road() passes, so no set ever
## blocks a road. placement_violations() must be 0.

var prop_count: int = 0
var set_count: int = 0
var _placed: Array[Vector3] = []
var _rng := RandomNumberGenerator.new()

func build() -> void:
	_rng.seed = 606
	_build_construction()
	_build_gas_station()
	_build_market()
	_build_park_playground()
	_build_bus_station()
	_build_hospital_set()
	_build_police_station()
	_build_farm_set()
	_build_beach_set()
	_build_mountain_set()

func _mat(color: Color, rough: float = 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m

func _place(x: float, z: float) -> Vector2:
	# Nudge in +X steps until clear of roads (max 10 tries).
	var px := x
	var pz := z
	for i in range(10):
		if TerrainMath.is_clear_of_road(px, pz, 9.0):
			return Vector2(px, pz)
		px += 20.0
	return Vector2(px, pz)

func _box(size: Vector3, x: float, z: float, mat: Material, y_lift: float = 0.0, yaw: float = 0.0) -> MeshInstance3D:
	var p := _place(x, z)
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = Vector3(p.x, TerrainMath.height_at(p.x, p.y) + size.y * 0.5 + y_lift, p.y)
	mi.rotation.y = yaw
	add_child(mi)
	_placed.append(Vector3(p.x, 0, p.y))
	prop_count += 1
	return mi

func _cyl(r: float, h: float, x: float, z: float, mat: Material, y_lift: float = 0.0) -> MeshInstance3D:
	var p := _place(x, z)
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	mi.mesh = c
	mi.material_override = mat
	mi.position = Vector3(p.x, TerrainMath.height_at(p.x, p.y) + h * 0.5 + y_lift, p.y)
	add_child(mi)
	_placed.append(Vector3(p.x, 0, p.y))
	prop_count += 1
	return mi

func _label(text: String, x: float, z: float, height: float = 4.0) -> void:
	var p := _place(x, z)
	var l := Label3D.new()
	l.text = text
	l.font_size = 96
	l.pixel_size = 0.01
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.outline_size = 12
	l.outline_modulate = Color(0.05, 0.05, 0.05)
	l.position = Vector3(p.x, TerrainMath.height_at(p.x, p.y) + height, p.y)
	add_child(l)
	prop_count += 1

func _build_construction() -> void:
	var yellow := _mat(Color(0.95, 0.75, 0.1))
	var grey := _mat(Color(0.55, 0.55, 0.58))
	var orange := _mat(Color(0.95, 0.45, 0.1))
	var cx := 1180.0
	var cz := -1050.0
	# Tower crane: base + mast + jib + hook cable.
	_box(Vector3(4, 1, 4), cx, cz, grey)
	_box(Vector3(1.2, 18, 1.2), cx, cz, yellow, 1.0)
	_box(Vector3(14, 0.8, 0.8), cx + 5, cz, yellow, 18.0)
	_cyl(0.08, 6.0, cx + 10, cz, _mat(Color(0.2, 0.2, 0.2)), 12.0)
	# Scaffold (two frames + planks).
	_box(Vector3(0.3, 6, 0.3), cx + 12, cz + 6, grey, 0.0)
	_box(Vector3(0.3, 6, 0.3), cx + 18, cz + 6, grey, 0.0)
	_box(Vector3(6.5, 0.3, 2.5), cx + 15, cz + 6, _mat(Color(0.6, 0.45, 0.25)), 5.5)
	# Barriers x4.
	for i in range(4):
		_box(Vector3(2.4, 1.0, 0.2), cx - 8 + float(i) * 3.0, cz + 14, orange, 0.0)
	# Cement mixer (drum on a frame).
	_cyl(1.1, 2.0, cx + 8, cz + 12, _mat(Color(0.85, 0.85, 0.8)), 0.6)
	# Concrete piles x3.
	for i in range(3):
		_cyl(0.5, 1.2, cx - 6 + float(i) * 2.5, cz - 8, grey)
	_label("CONSTRUCTION", cx, cz, 7.0)
	set_count += 1

func _build_gas_station() -> void:
	var red := _mat(Color(0.85, 0.15, 0.15))
	var white := _mat(Color(0.92, 0.92, 0.92))
	var gx := 680.0
	var gz := 330.0
	# Canopy on 4 pillars.
	_box(Vector3(18, 0.8, 12), gx, gz, red, 5.0)
	for sx in [-8.0, 8.0]:
		for sz in [-5.0, 5.0]:
			_box(Vector3(0.5, 5, 0.5), gx + sx, gz + sz, white, 0.0)
	# Fuel pumps x3.
	for i in range(3):
		_box(Vector3(1.0, 1.6, 0.7), gx - 5 + float(i) * 5.0, gz, red, 0.0)
	# Shop kiosk.
	_box(Vector3(6, 3.5, 5), gx + 16, gz + 8, white, 0.0)
	# v6 fix: the label sat behind the canopy roof from the tour
	# camera; at height 7.5 it then overlapped the HUD status panel.
	# Height 4.0 puts it on the forecourt, in front of the pumps.
	_label("GAS STATION", gx, gz - 14, 4.0)
	set_count += 1

func _build_market() -> void:
	var wood := _mat(Color(0.6, 0.45, 0.25))
	var mx := 1150.0
	var mz := 1150.0
	var fruit_cols: Array[Color] = [Color(0.9, 0.3, 0.15), Color(0.95, 0.8, 0.1), Color(0.3, 0.7, 0.2)]
	for i in range(3):
		var sx := mx - 10 + float(i) * 10.0
		# Stall: counter + canopy roof.
		_box(Vector3(5, 1.1, 3), sx, mz, wood, 0.0)
		_box(Vector3(5.5, 0.2, 3.5), sx, mz, _mat(Color(0.9, 0.2, 0.3)), 2.8)
		# Fruit crates x2 per stall.
		for j in range(2):
			_box(Vector3(1.2, 0.5, 1.0), sx - 1.2 + float(j) * 2.4, mz, _mat(fruit_cols[(i + j) % 3]), 1.1)
		# Umbrella over the stall.
		_cyl(0.06, 3.2, sx + 2.5, mz + 1.5, _mat(Color(0.3, 0.3, 0.3)), 0.0)
		_box(Vector3(3.0, 0.15, 3.0), sx + 2.5, mz + 1.5, _mat(Color(0.2, 0.5, 0.9)), 3.2)
	_label("MARKET", mx, mz, 5.0)
	set_count += 1

func _build_park_playground() -> void:
	var px := 730.0
	var pz := 730.0
	var blue := _mat(Color(0.2, 0.45, 0.9))
	var red := _mat(Color(0.85, 0.2, 0.2))
	# Slide: platform + sloped chute (rotated box).
	_box(Vector3(2, 2.2, 2), px, pz, blue, 0.0)
	var chute := _box(Vector3(1.0, 0.25, 4.5), px + 2.5, pz, red, 1.0, 0.0)
	chute.rotation.x = deg_to_rad(28.0)
	# Swings x2: frame + seat.
	for i in range(2):
		var sx := px + 8 + float(i) * 4.0
		_box(Vector3(0.25, 3, 0.25), sx - 1, pz + 8, _mat(Color(0.3, 0.3, 0.3)), 0.0)
		_box(Vector3(0.25, 3, 0.25), sx + 1, pz + 8, _mat(Color(0.3, 0.3, 0.3)), 0.0)
		_box(Vector3(1.6, 0.15, 0.6), sx, pz + 8, _mat(Color(0.9, 0.6, 0.1)), 1.6)
	# Fountain: basin + water disc + centre jet.
	_cyl(3.0, 0.8, px - 8, pz + 6, _mat(Color(0.7, 0.7, 0.72)), 0.0)
	_cyl(2.6, 0.2, px - 8, pz + 6, _mat(Color(0.2, 0.5, 0.85), 0.4), 0.7)
	_cyl(0.3, 1.6, px - 8, pz + 6, _mat(Color(0.85, 0.85, 0.85)), 0.8)
	# Benches x2.
	for i in range(2):
		_box(Vector3(2.2, 0.5, 0.7), px - 4 + float(i) * 6.0, pz - 6, _mat(Color(0.5, 0.35, 0.2)), 0.4)
	_label("PLAYGROUND", px, pz, 5.0)
	set_count += 1

func _build_bus_station() -> void:
	var bx := 430.0
	var bz := 620.0
	var glass := _mat(Color(0.4, 0.7, 0.85), 0.3)
	# Shelter: roof + glass back + bench.
	_box(Vector3(7, 0.3, 3), bx, bz, _mat(Color(0.15, 0.3, 0.6)), 2.8)
	_box(Vector3(7, 2.2, 0.15), bx, bz + 1.4, glass, 0.0)
	_box(Vector3(5, 0.5, 0.8), bx, bz, _mat(Color(0.5, 0.35, 0.2)), 0.4)
	# Timetable sign.
	_box(Vector3(1.2, 1.8, 0.1), bx + 5, bz, _mat(Color(0.95, 0.95, 0.95)), 0.9)
	_label("BUS STATION", bx, bz, 4.5)
	set_count += 1

func _build_hospital_set() -> void:
	var hx := 660.0
	var hz := 660.0
	# Helipad: disc + H marking (two boxes).
	_cyl(6.0, 0.3, hx, hz, _mat(Color(0.3, 0.3, 0.32)), 0.0)
	_box(Vector3(1.0, 0.1, 4.0), hx, hz, _mat(Color(0.95, 0.95, 0.95)), 0.35)
	_box(Vector3(3.0, 0.1, 1.0), hx, hz, _mat(Color(0.95, 0.95, 0.95)), 0.35)
	# Stretcher + medical cross sign.
	_box(Vector3(2.0, 0.8, 0.8), hx - 10, hz + 4, _mat(Color(0.85, 0.85, 0.85)), 0.0)
	_box(Vector3(2.0, 2.0, 0.15), hx - 12, hz - 2, _mat(Color(0.9, 0.1, 0.1)), 2.0)
	_label("HELIPAD", hx, hz, 3.0)
	set_count += 1

func _build_police_station() -> void:
	var px := 330.0
	var pz := 620.0
	# Station block + sign + flag pole + barriers.
	_box(Vector3(14, 5, 10), px, pz, _mat(Color(0.2, 0.3, 0.55)), 0.0)
	_box(Vector3(6, 1.2, 0.2), px, pz - 5.2, _mat(Color(0.95, 0.95, 0.95)), 4.0)
	_cyl(0.08, 7.0, px + 9, pz - 4, _mat(Color(0.8, 0.8, 0.8)), 0.0)
	_box(Vector3(1.8, 1.1, 0.05), px + 9, pz - 4, _mat(Color(0.1, 0.3, 0.8)), 6.2)
	for i in range(2):
		_box(Vector3(2.4, 1.0, 0.2), px - 4 + float(i) * 3.0, pz + 8, _mat(Color(0.95, 0.45, 0.1)), 0.0)
	_label("POLICE STATION", px, pz, 7.0)
	set_count += 1

func _build_farm_set() -> void:
	var fx := -1250.0
	var fz := 250.0
	var red := _mat(Color(0.85, 0.2, 0.15))
	# Tractor: body + cab + big rear wheels.
	_box(Vector3(1.8, 1.0, 3.2), fx, fz, red, 0.5)
	_box(Vector3(1.6, 1.2, 1.4), fx, fz - 0.6, _mat(Color(0.15, 0.15, 0.15)), 1.4)
	_cyl(0.7, 0.4, fx - 1.0, fz + 1.2, _mat(Color(0.1, 0.1, 0.1)), 0.7)
	_cyl(0.7, 0.4, fx + 1.0, fz + 1.2, _mat(Color(0.1, 0.1, 0.1)), 0.7)
	# Hay bales x4.
	for i in range(4):
		_cyl(0.9, 1.4, fx + 6 + float(i % 2) * 2.5, fz - 4 + float(i / 2) * 2.5, _mat(Color(0.85, 0.7, 0.3)), 0.0)
	# Fence posts x6 along the field edge.
	for i in range(6):
		_box(Vector3(0.25, 1.2, 0.25), fx - 8 + float(i) * 2.0, fz + 8, _mat(Color(0.55, 0.4, 0.25)), 0.0)
	_label("FARM", fx, fz, 5.0)
	set_count += 1

func _build_beach_set() -> void:
	var bx := 1750.0
	var bz := 150.0
	# Lifeguard tower: legs + cabin + roof.
	for sx in [-1.2, 1.2]:
		_box(Vector3(0.3, 3.2, 0.3), bx + sx, bz, _mat(Color(0.95, 0.95, 0.95)), 0.0)
	_box(Vector3(3.2, 2.0, 2.6), bx, bz, _mat(Color(0.95, 0.4, 0.1)), 3.2)
	_box(Vector3(3.8, 0.25, 3.2), bx, bz, _mat(Color(0.95, 0.95, 0.95)), 4.4)
	# Beach umbrellas x3 + surfboards x3.
	for i in range(3):
		var ux := bx - 10 + float(i) * 8.0
		_cyl(0.06, 2.4, ux, bz + 10, _mat(Color(0.3, 0.3, 0.3)), 0.0)
		_box(Vector3(2.6, 0.12, 2.6), ux, bz + 10, _mat(Color(0.9, 0.2 + float(i) * 0.2, 0.5)), 2.4)
		var board := _box(Vector3(0.7, 0.12, 2.6), ux, bz - 6, _mat(Color(0.2, 0.7, 0.9)), 0.6)
		board.rotation.x = deg_to_rad(35.0)
	_label("BEACH", bx, bz, 7.0)
	set_count += 1

func _build_mountain_set() -> void:
	var mx := 700.0
	var mz := -700.0
	var grey := _mat(Color(0.5, 0.5, 0.52))
	# Cable-car towers x2 + cabin + viewpoint sign.
	for i in range(2):
		var tx := mx + float(i) * 30.0
		_box(Vector3(1.0, 12, 1.0), tx, mz, grey, 0.0)
		_box(Vector3(4.0, 0.6, 0.6), tx, mz, grey, 11.5)
	_box(Vector3(2.2, 2.0, 2.2), mx + 15, mz, _mat(Color(0.85, 0.2, 0.2)), 9.0)
	_box(Vector3(3.0, 1.6, 0.15), mx + 40, mz + 6, _mat(Color(0.6, 0.45, 0.25)), 1.2)
	_label("VIEWPOINT", mx + 40, mz + 6, 4.0)
	set_count += 1

func placement_violations() -> int:
	var bad := 0
	for p in _placed:
		if not TerrainMath.is_clear_of_road(p.x, p.z, 6.5):
			bad += 1
	return bad
