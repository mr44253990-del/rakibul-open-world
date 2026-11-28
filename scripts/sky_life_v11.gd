class_name SkyLifeV11
extends Node3D
## v11 sky life — a V-formation bird flock + butterflies near flowers.
##
## Birds are ONE MultiMeshInstance3D (13 max, preset-scaled) flying a
## slow circle over jungle -> lake -> valley; wings flap in the vertex
## shader (shaders/flap_v11.gdshader, per-instance phase via
## MultiMesh custom data), so there is no per-bird node and no wing
## animation code per frame — only one transform per bird per frame.
## Butterflies are one small MultiMesh per flower cluster (park, farm,
## jungle clearing), wandering erratically 1-2 m above the ground.
## LOD gates: the flock only updates within 450 m of the camera and
## hides at night / in storms; butterflies only update within 120 m
## and hide at night / in rain. The existing Wildlife birds (a loose
## circle flock with node-per-bird wings) are untouched — this is a
## second, cinematic V flock, not a replacement.

const FLOCK_CENTER := Vector2(-800.0, -800.0)
const FLOCK_RADIUS := 550.0
const FLOCK_ALTITUDE := 70.0
const FLOCK_SPEED := 0.018 # rad/s around the loop
const FLOCK_LOD := 450.0 # m: stop updating the flock beyond this
const BUTTERFLY_LOD := 120.0 # m: stop updating butterflies beyond this
const BUTTERFLY_SPOTS: Array = [
	# [centre, wing colour] — park, farm, jungle clearing.
	[Vector2(700.0, 700.0), Color(1.0, 0.6, 0.1)],
	[Vector2(-1150.0, 150.0), Color(1.0, 0.9, 0.2)],
	[Vector2(-600.0, -600.0), Color(0.95, 0.95, 0.95)],
]

var player: Node3D = null
var _birds: MultiMeshInstance3D = null
var _bird_mm: MultiMesh = null
var _bird_count: int = 9
var _flock_angle: float = 0.0
var _butterflies: Array[MultiMeshInstance3D] = []
var _butterfly_mm: Array[MultiMesh] = []
var _butterfly_home: Array[Vector3] = []
var _butterfly_count: int = 6
var _time: float = 0.0
var _rng := RandomNumberGenerator.new()


func build(p_player: Node3D) -> void:
	player = p_player
	_rng.seed = 1107
	_build_birds()
	_build_butterflies()
	apply_quality()
	print("[V11 SkyLife] V-flock (%d birds) + %d butterfly clusters" % [_bird_count, _butterflies.size()])


## Preset scaling: fewer birds/butterflies on Low.
func apply_quality() -> void:
	_bird_count = [7, 9, 13, 13][clampi(Settings.quality, 0, 3)]
	_butterfly_count = [4, 6, 8, 10][clampi(Settings.quality, 0, 3)]
	if _bird_mm:
		_bird_mm.visible_instance_count = _bird_count
	for mm in _butterfly_mm:
		mm.visible_instance_count = _butterfly_count


## V-formation slot for bird i: leader (0,0), then pairs stepping
## back and out. Pure function, testable.
static func v_slot(i: int) -> Vector2:
	if i == 0:
		return Vector2.ZERO
	var row := float((i + 1) / 2)
	var side := -1.0 if i % 2 == 1 else 1.0
	return Vector2(side * row * 3.5, row * 4.5)


func _build_birds() -> void:
	var mesh := _build_bird_mesh()
	var shader := load("res://shaders/flap_v11.gdshader") as Shader
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("albedo_color", Color(0.16, 0.18, 0.26))
	mat.set_shader_parameter("flap_speed", 6.0)
	mat.set_shader_parameter("flap_amp", 0.55)
	_bird_mm = MultiMesh.new()
	_bird_mm.transform_format = MultiMesh.TRANSFORM_3D
	_bird_mm.use_custom_data = true
	_bird_mm.mesh = mesh
	_bird_mm.instance_count = 13
	for i in range(13):
		_bird_mm.set_instance_custom_data(i, Color(
			_rng.randf_range(0.0, TAU), _rng.randf_range(0.85, 1.2), 0.0, 0.0))
	_birds = MultiMeshInstance3D.new()
	_birds.name = "BirdFlockV11"
	_birds.multimesh = _bird_mm
	_birds.material_override = mat
	_birds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_birds.visibility_range_end = 500.0
	add_child(_birds)


## One bird: body strip along +Z (nose at +Z), two wing quads along
## +/-X. Wing vertices (|x| > 0.3) are what the flap shader lifts.
static func _build_bird_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Body: flat quad strip, nose +Z.
	_tri(st, Vector3(-0.12, 0, 0.7), Vector3(0.12, 0, 0.7), Vector3(0.12, 0, -0.7))
	_tri(st, Vector3(-0.12, 0, 0.7), Vector3(0.12, 0, -0.7), Vector3(-0.12, 0, -0.7))
	# Wings: quads from the body out to +/-1.1 m (2.2 m span).
	for sx: float in [-1.0, 1.0]:
		var x0 := 0.12 * sx
		var x1 := 1.1 * sx
		_tri(st, Vector3(x0, 0, 0.25), Vector3(x1, 0, 0.15), Vector3(x1, 0, -0.25))
		_tri(st, Vector3(x0, 0, 0.25), Vector3(x1, 0, -0.25), Vector3(x0, 0, -0.25))
	return st.commit()


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.set_normal(Vector3.UP)
	st.add_vertex(a)
	st.set_normal(Vector3.UP)
	st.add_vertex(b)
	st.set_normal(Vector3.UP)
	st.add_vertex(c)


func _build_butterflies() -> void:
	var shader := load("res://shaders/flap_v11.gdshader") as Shader
	for spot in BUTTERFLY_SPOTS:
		var centre: Vector2 = spot[0]
		var wing_col: Color = spot[1]
		var mesh := _build_butterfly_mesh()
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("albedo_color", wing_col)
		mat.set_shader_parameter("flap_speed", 16.0)
		mat.set_shader_parameter("flap_amp", 0.8)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = 10
		for i in range(10):
			mm.set_instance_custom_data(i, Color(
				_rng.randf_range(0.0, TAU), _rng.randf_range(0.8, 1.3), 0.0, 0.0))
		var mi := MultiMeshInstance3D.new()
		mi.name = "ButterfliesV11"
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 90.0
		var gy := TerrainMath.height_at(centre.x, centre.y)
		mi.global_position = Vector3(centre.x, gy + 1.5, centre.y)
		add_child(mi)
		_butterflies.append(mi)
		_butterfly_mm.append(mm)
		_butterfly_home.append(Vector3(centre.x, gy + 1.5, centre.y))


## One butterfly: two small wing quads (0.35 m span), body is a dot.
static func _build_butterfly_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sx: float in [-1.0, 1.0]:
		var x0 := 0.02 * sx
		var x1 := 0.18 * sx
		_tri(st, Vector3(x0, 0, 0.1), Vector3(x1, 0, 0.08), Vector3(x1, 0, -0.1))
		_tri(st, Vector3(x0, 0, 0.1), Vector3(x1, 0, -0.1), Vector3(x0, 0, -0.1))
	return st.commit()


func _process(delta: float) -> void:
	if player == null:
		return
	_time += delta
	var cam := get_viewport().get_camera_3d()
	var cam_pos := cam.global_position if cam else player.global_position
	_update_flock(delta, cam_pos)
	_update_butterflies(cam_pos)


func _update_flock(delta: float, cam_pos: Vector3) -> void:
	if _birds == null or _bird_mm == null:
		return
	_flock_angle += delta * FLOCK_SPEED
	var leader := Vector3(
		FLOCK_CENTER.x + cos(_flock_angle) * FLOCK_RADIUS,
		FLOCK_ALTITUDE + sin(_flock_angle * 2.3) * 12.0,
		FLOCK_CENTER.y + sin(_flock_angle) * FLOCK_RADIUS)
	var heading := Vector3(-sin(_flock_angle), 0.0, cos(_flock_angle))
	var right := Vector3(-heading.z, 0.0, heading.x)
	var active := leader.distance_to(cam_pos) < FLOCK_LOD \
		and Game.night_factor < 0.7 and not Game.weather_storm
	_birds.visible = active
	if not active:
		return
	_birds.global_position = leader
	var yaw := atan2(heading.x, heading.z)
	for i in range(_bird_count):
		var slot := v_slot(i)
		var off := right * slot.x + heading * (-slot.y)
		var bob := sin(_time * 2.0 + float(i) * 1.7) * 0.6
		var pos := off + Vector3(0.0, bob, 0.0)
		_bird_mm.set_instance_transform(i,
			Transform3D(Basis(Vector3.UP, yaw), pos))


func _update_butterflies(cam_pos: Vector3) -> void:
	var active := Game.night_factor < 0.7 and not Game.weather_rain
	for ci in range(_butterflies.size()):
		var mi := _butterflies[ci]
		var home: Vector3 = _butterfly_home[ci]
		var near := home.distance_to(cam_pos) < BUTTERFLY_LOD
		mi.visible = active and near
		if not mi.visible:
			continue
		var mm := _butterfly_mm[ci]
		for i in range(_butterfly_count):
			# Erratic wander: two sines at different rates per axis.
			var px := sin(_time * 0.7 + float(i) * 2.1 + float(ci) * 5.0) * 4.0
			var pz := cos(_time * 0.5 + float(i) * 1.3 + float(ci) * 3.0) * 4.0
			var py := sin(_time * 1.3 + float(i) * 2.7) * 0.8
			var pos := Vector3(px, py, pz)
			var yaw := atan2(cos(_time * 0.7 + float(i)), -sin(_time * 0.7 + float(i)))
			mm.set_instance_transform(i,
				Transform3D(Basis(Vector3.UP, yaw), pos))


## Queries for the self-test / reports.
func bird_count_now() -> int:
	return _bird_count


func flock_active() -> bool:
	return _birds != null and _birds.visible


## v11 self-checks. Returns {"ok": bool, "failures": Array}.
func self_check() -> Dictionary:
	var failures: Array[String] = []
	if not v11_selftest_check():
		failures.append("static v11 checks failed")
	if _birds == null or _bird_mm == null:
		failures.append("bird flock missing")
	if _butterflies.size() != BUTTERFLY_SPOTS.size():
		failures.append("butterfly clusters != %d" % BUTTERFLY_SPOTS.size())
	return {"ok": failures.is_empty(), "failures": failures}


## Static checks (no scene needed): V shape is symmetric and steps
## back; flap shader + bird mesh build cleanly.
static func v11_selftest_check() -> bool:
	var shader := load("res://shaders/flap_v11.gdshader") as Shader
	if shader == null:
		return false
	if v_slot(0) != Vector2.ZERO:
		return false
	# Pairs must mirror: bird 1 left, bird 2 right, same row back.
	var s1 := v_slot(1)
	var s2 := v_slot(2)
	if not (s1.x < 0.0 and s2.x > 0.0 and is_equal_approx(s1.y, s2.y)):
		return false
	# Rows must step further back: row 2 behind row 1.
	if not (v_slot(3).y > s1.y):
		return false
	var mesh := _build_bird_mesh()
	if mesh.get_surface_count() < 1:
		return false
	var bmesh := _build_butterfly_mesh()
	if bmesh.get_surface_count() < 1:
		return false
	return true
