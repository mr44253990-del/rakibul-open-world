class_name RoadSystem
extends Node3D
## v6 realistic roads — zebra crossings, stop lines, turn arrows,
## road signs, guardrails, highway overpass, parking lot + bay lines,
## pothole/crack decals, drainage gutters, sidewalk + curb.
## All props are placed BESIDE or ON the road surface (markings), never
## in the driving lane as obstacles: placement_violations() counts any
## solid prop within 2.5 m of a road centreline (must be 0).

var zebra_count: int = 0
var sign_count: int = 0
var arrow_count: int = 0
var pothole_count: int = 0
var guardrail_count: int = 0
var parking_bays: int = 0
var _solid_props: Array[Vector3] = [] # solid props (signs, rails, overpass legs)
var _rng := RandomNumberGenerator.new()

func build() -> void:
	_rng.seed = 2026
	_build_zebra_crossings()
	_build_stop_lines_and_arrows()
	_build_signs()
	_build_guardrails()
	_build_overpass()
	_build_parking_lot()
	_build_potholes_and_gutters()
	_build_sidewalks()

func _flat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	return m

func _box(size: Vector3, pos: Vector3, mat: Material, yaw: float = 0.0, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = yaw
	(parent if parent != null else self).add_child(mi)
	return mi

func _y(x: float, z: float, lift: float = 0.16) -> float:
	return TerrainMath.height_at(x, z) + lift

func _build_zebra_crossings() -> void:
	# White stripes across the road at the 4 city intersections.
	var white := _flat(Color(0.95, 0.95, 0.95))
	var spots: Array = [
		[Vector2(400, 250), true], [Vector2(400, 550), true],
		[Vector2(250, 400), false], [Vector2(550, 400), false],
	]
	for s in spots:
		var c: Vector2 = s[0]
		var horizontal: bool = s[1]
		for i in range(6):
			var off := -5.0 + float(i) * 2.0
			var x := c.x + (off if horizontal else 0.0)
			var z := c.y + (0.0 if horizontal else off)
			var size := Vector3(1.1, 0.02, 12.0) if horizontal else Vector3(12.0, 0.02, 1.1)
			_box(size, Vector3(x, _y(x, z, 0.15), z), white)
		zebra_count += 1

func _build_stop_lines_and_arrows() -> void:
	var white := _flat(Color(0.95, 0.95, 0.95))
	# Stop lines just before each zebra crossing.
	for c in [Vector2(400, 242), Vector2(400, 558), Vector2(242, 400), Vector2(558, 400)]:
		var horiz := absf(c.y - 400.0) > 1.0
		_box(Vector3(12.0 if horiz else 0.6, 0.02, 0.6 if horiz else 12.0),
			Vector3(c.x, _y(c.x, c.y, 0.15), c.y), white)
	# Turn arrows (shaft + head) on the two avenues.
	for c in [Vector2(400, 320), Vector2(400, 480), Vector2(320, 400), Vector2(480, 400)]:
		var horiz := absf(c.y - 400.0) > 1.0
		_box(Vector3(0.5 if horiz else 2.5, 0.02, 2.5 if horiz else 0.5),
			Vector3(c.x, _y(c.x, c.y, 0.15), c.y), white)
		_box(Vector3(1.4 if horiz else 0.5, 0.02, 0.5 if horiz else 1.4),
			Vector3(c.x, _y(c.x, c.y, 0.15), c.y), white)
		arrow_count += 1

func _sign(text: String, pos: Vector2, color: Color) -> void:
	var y := TerrainMath.height_at(pos.x, pos.y)
	var pole_mat := _flat(Color(0.2, 0.2, 0.2))
	_box(Vector3(0.12, 3.0, 0.12), Vector3(pos.x, y + 1.5, pos.y), pole_mat)
	var board_mat := _flat(color)
	var board := _box(Vector3(3.8, 1.4, 0.08), Vector3(pos.x, y + 3.2, pos.y), board_mat)
	var label := Label3D.new()
	label.text = text
	# v6 fix: font 96 made "CITY CENTER" ~5 m wide, overflowing the
	# board. Font 56 fits the 3.8 m board.
	label.font_size = 56
	label.pixel_size = 0.009
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	# v6 fix: white text on a white board was invisible. Pick the text
	# colour from the board luminance + a contrasting outline.
	var lum := 0.299 * color.r + 0.587 * color.g + 0.114 * color.b
	label.modulate = Color(0.05, 0.05, 0.05) if lum > 0.6 else Color(1, 1, 1)
	label.outline_size = 12
	label.outline_modulate = Color(1, 1, 1) if lum > 0.6 else Color(0.05, 0.05, 0.05)
	# v6 fix: the label sits at board-local z +0.1, i.e. on the far side
	# of the board for traffic approaching from -Z, so the board hid
	# it (only the text overflowing the board edges showed). Draw the
	# text on top of the board regardless of side.
	label.no_depth_test = true
	label.position = Vector3(0, 0, 0.1)
	board.add_child(label)
	_solid_props.append(Vector3(pos.x, 0, pos.y))
	sign_count += 1

func _build_signs() -> void:
	# Roadside signs (beside the road, ~8 m from the centreline).
	_sign("CITY CENTER", Vector2(408, 300), Color(0.1, 0.35, 0.7))
	_sign("AIRPORT ->", Vector2(392, 500), Color(0.1, 0.35, 0.7))
	_sign("BEACH ->", Vector2(1250, 8), Color(0.1, 0.5, 0.4))
	_sign("STOP", Vector2(408, 242), Color(0.8, 0.1, 0.1))
	_sign("SPEED 50", Vector2(392, 330), Color(0.95, 0.95, 0.95))
	_sign("SOUTH TOWN", Vector2(1108, 1000), Color(0.1, 0.35, 0.7))
	_sign("GAS 500m", Vector2(660, 330), Color(0.1, 0.5, 0.4))
	_sign("HOSPITAL", Vector2(612, 612), Color(0.9, 0.9, 0.9))

func _build_guardrails() -> void:
	var rail_mat := _flat(Color(0.7, 0.7, 0.72))
	# Along the mountain road and the highway (x=0, z -1400..-1000).
	for i in range(10):
		var z := -1400.0 + float(i) * 40.0
		_box(Vector3(0.15, 0.7, 36.0), Vector3(6.5, _y(6.5, z, 0.5), z), rail_mat)
		_solid_props.append(Vector3(6.5, 0, z))
		guardrail_count += 1
	for i in range(6):
		var t := float(i) / 5.0
		var x := lerpf(300.0, 600.0, t)
		var z := lerpf(-300.0, -500.0, t)
		_box(Vector3(0.15, 0.7, 30.0), Vector3(x + 5.0, _y(x + 5.0, z, 0.5), z), rail_mat)
		_solid_props.append(Vector3(x + 5.0, 0, z))
		guardrail_count += 1

func _build_overpass() -> void:
	# Highway overpass: a deck crossing OVER the north-south highway
	# at z=-1400 (deck at y+9), with support legs well off the road.
	var deck_mat := _flat(Color(0.45, 0.45, 0.48))
	var y := TerrainMath.height_at(0.0, -1400.0)
	var deck := _box(Vector3(60.0, 1.2, 10.0), Vector3(0, y + 9.0, -1400), deck_mat)
	# Deck edge lines.
	var white := _flat(Color(0.95, 0.95, 0.95))
	_box(Vector3(60.0, 0.05, 0.3), Vector3(0, 0.65, -3), white, 0.0, deck)
	for sx in [-24.0, 24.0]:
		_box(Vector3(1.0, 9.0, 1.0), Vector3(sx, y + 4.5, -1406), deck_mat)
		_solid_props.append(Vector3(sx, 0, -1406))
	var label := Label3D.new()
	label.text = "OVERPASS"
	label.font_size = 96
	label.pixel_size = 0.01
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, y + 11.5, -1400)
	add_child(label)

func _build_parking_lot() -> void:
	# Bank parking lot: asphalt pad + 8 marked bays (lines only).
	var pad_mat := _flat(Color(0.25, 0.25, 0.27))
	var cx := 470.0
	var cz := -170.0
	_box(Vector3(36.0, 0.1, 20.0), Vector3(cx, _y(cx, cz, 0.1), cz), pad_mat)
	var white := _flat(Color(0.95, 0.95, 0.95))
	for i in range(8):
		var x := cx - 15.0 + float(i) * 4.2
		_box(Vector3(0.15, 0.02, 5.0), Vector3(x, _y(x, cz, 0.18), cz), white)
		parking_bays += 1

func _build_potholes_and_gutters() -> void:
	# Potholes / cracks: dark flat decals ON the road surface.
	var dark := _flat(Color(0.12, 0.12, 0.13))
	var spots: Array[Vector2] = [
		Vector2(400, 300), Vector2(410, 470), Vector2(300, 400),
		Vector2(0, -1200), Vector2(1650, 100), Vector2(1100, 1000),
	]
	for s in spots:
		_box(Vector3(1.6, 0.02, 1.1), Vector3(s.x, _y(s.x, s.y, 0.14), s.y), dark, _rng.randf() * 3.0)
		pothole_count += 1
	# Drainage gutters: dark strips along both edges of the main avenue.
	var gut := _flat(Color(0.18, 0.18, 0.2))
	for sx in [393.0, 407.0]:
		_box(Vector3(0.5, 0.02, 560.0), Vector3(sx, _y(sx, 400, 0.14), 400), gut)

func _build_sidewalks() -> void:
	# Sidewalk slabs + curb along the main avenue (x=400, z 120..680).
	var walk_mat := _flat(Color(0.62, 0.62, 0.6))
	var curb_mat := _flat(Color(0.5, 0.5, 0.5))
	for sx in [390.5, 409.5]:
		_box(Vector3(3.0, 0.12, 560.0), Vector3(sx, _y(sx, 400, 0.12), 400), walk_mat)
		_box(Vector3(0.3, 0.3, 560.0), Vector3(sx + (0.0 if sx < 400.0 else 0.0), _y(sx, 400, 0.2), 400), curb_mat)

func placement_violations() -> int:
	# Solid props must stay out of the driving lane (2.5 m of centreline).
	var bad := 0
	for p in _solid_props:
		if TerrainMath.road_clearance(p.x, p.z) < 2.5:
			bad += 1
	return bad

func road_type_at(x: float, z: float) -> String:
	if TerrainMath.is_in_desert(x, z):
		return "desert"
	if TerrainMath.is_in_snow(x, z):
		return "snow"
	if TerrainMath.is_in_village(x, z):
		return "village dirt"
	if TerrainMath.is_in_city(x, z):
		return "city avenue"
	if absf(x) < 20.0 or absf(z) < 20.0:
		return "highway"
	return "residential"
