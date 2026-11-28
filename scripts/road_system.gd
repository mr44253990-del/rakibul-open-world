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
# v11: PBR wear + cracks + curbs/sidewalks + streetlights.
var wear_patch_count: int = 0
var crack_count: int = 0
var streetlight_count: int = 0
var sidewalk_count: int = 0
var curb_count: int = 0
var edge_line_count: int = 0
var _lamp_mat: StandardMaterial3D = null # v11 streetlight heads (night glow via _process)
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
	_build_wear_and_cracks()
	_build_highway_edge_lines()
	_build_streetlights()


func _process(_delta: float) -> void:
	# v11: streetlight heads glow at night (same factor the world uses).
	if _lamp_mat != null:
		_lamp_mat.emission_energy_multiplier = Game.night_factor * 3.0


## PBR asphalt from the existing Poly Haven set (no new downloads).
## `tint` darkens the albedo for patches/cracks; `uv_scale` repeats
## the 1k texture across the decal so it does not smear.
func _pbr_asphalt(tint: Color, uv_scale: Vector2 = Vector2(2.0, 2.0)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var base := "res://assets/textures/polyhaven_asphalt_01/asphalt_01"
	if ResourceLoader.exists(base + "_diff_1k.jpg"):
		m.albedo_texture = load(base + "_diff_1k.jpg") as Texture2D
	if ResourceLoader.exists(base + "_nor_gl_1k.jpg"):
		m.normal_texture = load(base + "_nor_gl_1k.jpg") as Texture2D
	if ResourceLoader.exists(base + "_rough_1k.jpg"):
		m.roughness_texture = load(base + "_rough_1k.jpg") as Texture2D
	m.albedo_color = tint
	m.roughness = 0.95
	m.uv1_scale = Vector3(uv_scale.x, uv_scale.y, 1.0)
	return m


## v11: darker "fresh asphalt" resurface patches + thin crack strips.
## Patches sit at lift 0.155 — just above the road top (0.14) and
## clear of the zebra/stop markings (different spots, mid-block).
func _build_wear_and_cracks() -> void:
	var patch_mat := _pbr_asphalt(Color(0.72, 0.72, 0.75), Vector2(1.5, 1.5))
	var spots: Array = [
		[Vector2(400, 170), Vector3(7.0, 0.02, 10.0)],
		[Vector2(400, 630), Vector3(7.0, 0.02, 10.0)],
		[Vector2(300, 400), Vector3(10.0, 0.02, 7.0)],
		[Vector2(500, 400), Vector3(10.0, 0.02, 7.0)],
		[Vector2(0, -800), Vector3(7.0, 0.02, 12.0)],
		[Vector2(1650, 300), Vector3(7.0, 0.02, 10.0)],
	]
	for s in spots:
		var c: Vector2 = s[0]
		var size: Vector3 = s[1]
		_box(size, Vector3(c.x, _y(c.x, c.y, 0.155), c.y), patch_mat)
		wear_patch_count += 1
	var crack_mat := _pbr_asphalt(Color(0.32, 0.32, 0.35), Vector2(3.0, 1.0))
	var cracks: Array[Vector2] = [
		Vector2(405, 310), Vector2(395, 465), Vector2(310, 395),
		Vector2(5, -1190), Vector2(1655, 110), Vector2(1105, 995),
		Vector2(250, 300), Vector2(550, 500),
	]
	for c in cracks:
		_box(Vector3(2.6, 0.02, 0.14), Vector3(c.x, _y(c.x, c.y, 0.15), c.y), crack_mat, _rng.randf() * 3.0)
		crack_count += 1


## v11: solid white edge lines on the highway (x=0). Segmented every
## 100 m and height-sampled per segment so the line follows the
## terrain instead of floating/clipping on slopes (one 2.8 km box
## would not). Edge at x=+/-4.0: on the 9 m-wide asphalt, 0.5 m
## inside the edge.
func _build_highway_edge_lines() -> void:
	var white := _flat(Color(0.95, 0.95, 0.95))
	for side in [-4.0, 4.0]:
		for i in range(28):
			var z := -1400.0 + float(i) * 100.0 + 50.0
			_box(Vector3(0.25, 0.02, 100.0), Vector3(side, _y(side, z, 0.15), z), white)
			edge_line_count += 1


## v11: streetlights where the world has none — the highway
## (x=0, z -1400..1400), the beach promenade (x=1650) and South
## Town's main street (x=1100). Poles stand 7.5 m off the centreline
## (off the asphalt, clear of the driving lane) and are registered
## in _solid_props so placement_violations() covers them. No new
## OmniLights (the world already budgets 10): heads glow via the
## shared emissive material in _process.
func _build_streetlights() -> void:
	var pole_mat := _flat(Color(0.2, 0.2, 0.22))
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.albedo_color = Color(1.0, 0.9, 0.6)
	_lamp_mat.emission_enabled = true
	_lamp_mat.emission = Color(1.0, 0.85, 0.5)
	_lamp_mat.emission_energy_multiplier = 0.0
	var spots: Array[Vector2] = []
	for i in range(15):
		var z := -1400.0 + float(i) * 200.0
		if is_equal_approx(z, 0.0):
			continue # (7.5, 0) would stand in the east-west highway
		spots.append(Vector2(7.5 if i % 2 == 0 else -7.5, z))
	for i in range(7):
		var bz := -600.0 + float(i) * 200.0
		if is_equal_approx(bz, 0.0):
			continue # (1642.5, 0) would stand on the beach connector road
		spots.append(Vector2(1650.0 + (7.5 if i % 2 == 0 else -7.5), bz))
	for i in range(4):
		var sz := 920.0 + float(i) * 120.0
		spots.append(Vector2(1100.0 + (7.5 if i % 2 == 0 else -7.5), sz))
	for p in spots:
		var y := TerrainMath.height_at(p.x, p.y)
		var pole := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.09
		cyl.bottom_radius = 0.12
		cyl.height = 5.0
		cyl.radial_segments = 8
		pole.mesh = cyl
		pole.material_override = pole_mat
		pole.position = Vector3(p.x, y + 2.5, p.y)
		add_child(pole)
		var head := MeshInstance3D.new()
		var hb := BoxMesh.new()
		hb.size = Vector3(0.5, 0.25, 1.4)
		head.mesh = hb
		head.material_override = _lamp_mat
		head.position = Vector3(p.x, y + 5.0, p.y)
		add_child(head)
		_solid_props.append(Vector3(p.x, 0, p.y))
		streetlight_count += 1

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
	# Potholes / cracks: dark PBR asphalt decals ON the road surface
	# (v11: was a flat colour; the normal + roughness maps make the
	# worn patch read as broken asphalt instead of a grey box).
	var dark := _pbr_asphalt(Color(0.4, 0.4, 0.42), Vector2(1.0, 1.0))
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
	# The avenue is 14 m wide, so its asphalt edge is at x=393/407;
	# the curb belongs ON that edge. v11 fix: the old code put the
	# curb at the slab centre (sx + 0.0) — the middle of the sidewalk.
	var walk_mat := _flat(Color(0.62, 0.62, 0.6))
	var curb_mat := _flat(Color(0.5, 0.5, 0.5))
	for sx in [390.5, 409.5]:
		_box(Vector3(3.0, 0.12, 560.0), Vector3(sx, _y(sx, 400, 0.12), 400), walk_mat)
		sidewalk_count += 1
		var curb_x := 393.0 if sx < 400.0 else 407.0
		_box(Vector3(0.3, 0.3, 560.0), Vector3(curb_x, _y(curb_x, 400, 0.2), 400), curb_mat)
		curb_count += 1
	# v11: the east-west avenue (z=400) had no sidewalk or curb at all.
	for sz in [390.5, 409.5]:
		_box(Vector3(560.0, 0.12, 3.0), Vector3(400, _y(400, sz, 0.12), sz), walk_mat)
		sidewalk_count += 1
		var curb_z := 393.0 if sz < 400.0 else 407.0
		_box(Vector3(560.0, 0.3, 0.3), Vector3(400, _y(400, curb_z, 0.2), curb_z), curb_mat)
		curb_count += 1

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
