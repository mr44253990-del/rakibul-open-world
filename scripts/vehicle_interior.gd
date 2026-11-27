class_name VehicleInterior
extends Node3D
## v8 low-poly car interior, attached inside a Car by car.gd.
## Dashboard + steering wheel (torus + spoke, spins with steering) +
## driver / passenger seats + gear stick + rear-view mirror.
## Right-hand drive (driver seat x = +0.55): Bangladesh drives on the
## left. If the car's GLB already has interior meshes (a descendant
## named *seat* / *dash* / *interior* / *steering* / *cockpit* /
## *driver*), only the steering wheel + driver head anchor are added
## so nothing is duplicated (uses_glb_interior).
## Also owns the seated driver figure: a simple code-built mannequin in
## a seated pose, shown only while the car is driven (the first-person
## player rig itself is hidden by Main while driving). In first-person
## interior camera mode the figure's head is hidden so the camera (at
## the head position) does not clip it.
## Two-wheelers (motorcycle / bicycle) have no cabin: has_cabin=false
## and nothing is built.

var has_cabin: bool = false
var uses_glb_interior: bool = false
var cabin_top: float = 1.7 # roof height above the car origin (fitted to GLB)
var driver_head_local: Vector3 = Vector3(0.55, 1.52, 0.35)
var seat_local: Vector3 = Vector3(0.55, 0.55, 0.35)
var driver_figure: Node3D = null
var _driver_head_mesh: MeshInstance3D = null
var _wheel: MeshInstance3D = null # steering wheel mesh (spins)
var _body_len: float = 4.4
var _seat_y: float = 0.55
var _figure_scale: float = 1.0 # seated figure is shrunk to fit low GLB cabins


static func has_glb_interior(glb_model: Node3D) -> bool:
	if glb_model == null:
		return false
	var stack: Array[Node] = [glb_model]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var nm := String(n.name).to_lower()
		for key in ["seat", "dash", "interior", "steering", "cockpit", "driver"]:
			if key in nm:
				return true
		for c in n.get_children():
			stack.append(c)
	return false


## glb_roof: the GLB model's roof height above the car origin (0 for
## code-built cars). Low GLB cabins (sports car ~1.25 m) get a fitted
## interior: lower seat / dashboard / wheel and a shrunk driver figure,
## so nothing pokes through the roof in third-person view.
func build_for(kind: String, body_len: float, glb_interior: bool, glb_roof: float = 0.0) -> void:
	name = "VehicleInterior"
	_body_len = body_len
	uses_glb_interior = glb_interior
	if kind == "motorcycle" or kind == "bicycle":
		has_cabin = false
		return
	has_cabin = true
	var tall := kind == "bus" or kind == "truck" or kind == "van" or kind == "ambulance" or kind == "firetruck"
	var dash_y: float
	var seat_z := 0.35
	if tall:
		cabin_top = 2.3
		_seat_y = 0.62
		_figure_scale = 1.0
		dash_y = 1.25
	elif glb_roof > 0.9:
		# Fitted to the real GLB roof: seat low, figure shrunk so its
		# head top (seat + 1.11 * scale) stays under the roof.
		cabin_top = glb_roof - 0.05
		_seat_y = clampf(cabin_top - 1.02, 0.3, 0.62)
		_figure_scale = clampf((cabin_top - _seat_y - 0.03) / 1.11, 0.55, 1.0)
		dash_y = _seat_y + 0.47
	else:
		cabin_top = 1.7
		_seat_y = 0.55
		_figure_scale = 1.0
		dash_y = 1.02
	var dash_z := -minf(body_len * 0.28, 1.6)
	seat_local = Vector3(0.55, _seat_y, seat_z)
	driver_head_local = Vector3(0.55, _seat_y + 0.92 * _figure_scale + 0.03, seat_z)
	if not glb_interior:
		_build_dashboard(dash_y, dash_z, tall)
		_build_seat(Vector3(0.55, _seat_y, seat_z), true)
		_build_seat(Vector3(-0.55, _seat_y, seat_z), false)
	_build_steering_wheel(dash_y, dash_z)
	_build_gear_stick(_seat_y)
	_build_mirror(dash_y, dash_z)
	_build_driver_figure(_seat_y, seat_z)


## Top of the seated driver figure (head top) in car-local space.
func figure_top_y() -> float:
	return _seat_y + 1.11 * _figure_scale


func _mat(color: Color, rough: float = 0.8, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metallic
	return m


func _box(parent: Node, size: Vector3, pos: Vector3, mat: Material, rot_x: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	mi.rotation.x = rot_x
	parent.add_child(mi)
	return mi


func _build_dashboard(dash_y: float, dash_z: float, tall: bool) -> void:
	var dash := _box(self, Vector3(1.7, 0.32, 0.45), Vector3(0, dash_y, dash_z),
		_mat(Color(0.12, 0.12, 0.14), 0.6))
	dash.name = "Dashboard"
	# Instrument cluster hump in front of the driver.
	var cluster := _box(self, Vector3(0.5, 0.14, 0.2), Vector3(0.55, dash_y + 0.2, dash_z + 0.1),
		_mat(Color(0.05, 0.05, 0.07), 0.4))
	cluster.name = "InstrumentCluster"
	# Glowing dials.
	var dial_mat := _mat(Color(0.2, 0.9, 0.4), 0.3)
	dial_mat.emission_enabled = true
	dial_mat.emission = Color(0.2, 0.9, 0.4)
	dial_mat.emission_energy_multiplier = 0.8
	for dx in [-0.12, 0.12]:
		var dial := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.05
		cyl.bottom_radius = 0.05
		cyl.height = 0.03
		cyl.radial_segments = 12
		dial.mesh = cyl
		dial.material_override = dial_mat
		dial.rotation.x = PI / 2.0
		dial.position = Vector3(0.55 + dx, dash_y + 0.24, dash_z + 0.2)
		add_child(dial)


func _build_seat(pos: Vector3, driver: bool) -> void:
	var root := Node3D.new()
	root.name = "DriverSeat" if driver else "PassengerSeat"
	root.position = pos
	add_child(root)
	var leather := _mat(Color(0.16, 0.14, 0.18), 0.9)
	_box(root, Vector3(0.55, 0.12, 0.5), Vector3(0, 0, 0), leather).name = "SeatBase"
	_box(root, Vector3(0.55, 0.6, 0.12), Vector3(0, 0.32, 0.26), leather, deg_to_rad(-8)).name = "SeatBack"
	_box(root, Vector3(0.5, 0.08, 0.4), Vector3(0, 0.09, -0.02), _mat(Color(0.25, 0.22, 0.28), 0.9)).name = "SeatCushion"


func _build_steering_wheel(dash_y: float, dash_z: float) -> void:
	var pivot := Node3D.new()
	pivot.name = "SteeringWheel"
	pivot.position = Vector3(0.55, dash_y + 0.18, dash_z + 0.28)
	pivot.rotation.x = deg_to_rad(65)
	add_child(pivot)
	# Column from the dashboard to the wheel.
	var col := MeshInstance3D.new()
	var cc := CylinderMesh.new()
	cc.top_radius = 0.04
	cc.bottom_radius = 0.04
	cc.height = 0.35
	cc.radial_segments = 8
	col.mesh = cc
	col.material_override = _mat(Color(0.1, 0.1, 0.1), 0.6)
	col.rotation.x = deg_to_rad(65)
	col.position = Vector3(0.55, dash_y + 0.05, dash_z + 0.12)
	add_child(col)
	_wheel = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.16
	torus.outer_radius = 0.22
	torus.rings = 24
	torus.ring_segments = 12
	_wheel.mesh = torus
	_wheel.material_override = _mat(Color(0.08, 0.08, 0.1), 0.5)
	pivot.add_child(_wheel)
	# Spoke + hub (makes the steering spin visible).
	var spoke := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(0.4, 0.05, 0.04)
	spoke.mesh = sb
	spoke.material_override = _mat(Color(0.08, 0.08, 0.1), 0.5)
	_wheel.add_child(spoke)
	var hub := MeshInstance3D.new()
	var hb := CylinderMesh.new()
	hb.top_radius = 0.06
	hb.bottom_radius = 0.06
	hb.height = 0.06
	hb.radial_segments = 10
	hub.mesh = hb
	hub.material_override = _mat(Color(0.15, 0.15, 0.17), 0.4)
	hub.rotation.x = PI / 2.0
	_wheel.add_child(hub)


func _build_gear_stick(seat_y: float) -> void:
	var stick := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.025
	cyl.bottom_radius = 0.025
	cyl.height = 0.25
	cyl.radial_segments = 8
	stick.mesh = cyl
	stick.material_override = _mat(Color(0.1, 0.1, 0.1), 0.5)
	stick.position = Vector3(0.0, seat_y + 0.1, -0.05)
	add_child(stick)
	var knob := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.05
	sph.height = 0.1
	knob.mesh = sph
	knob.material_override = _mat(Color(0.05, 0.05, 0.05), 0.4)
	knob.position = Vector3(0.0, seat_y + 0.24, -0.05)
	add_child(knob)


func _build_mirror(dash_y: float, dash_z: float) -> void:
	var mirror_y := minf(dash_y + 0.55, cabin_top - 0.06)
	var mirror := _box(self, Vector3(0.34, 0.1, 0.04), Vector3(0, mirror_y, dash_z - 0.15),
		_mat(Color(0.1, 0.1, 0.1), 0.3, 0.6))
	mirror.name = "RearViewMirror"


## Spins the steering wheel with the car's steer angle.
func set_steer(angle: float) -> void:
	if _wheel != null:
		_wheel.rotation.y = -angle * 1.5


## Shows / hides the seated driver figure.
func set_driving(driving: bool) -> void:
	if driver_figure != null:
		driver_figure.visible = driving and has_cabin


## In first-person interior mode the camera sits at the driver head
## position, so the figure's head must not block the view.
func set_first_person(fp: bool) -> void:
	if _driver_head_mesh != null:
		_driver_head_mesh.visible = not fp


func _build_driver_figure(seat_y: float, seat_z: float) -> void:
	driver_figure = Node3D.new()
	driver_figure.name = "DriverFigure"
	driver_figure.position = Vector3(0.55, seat_y, seat_z)
	driver_figure.scale = Vector3.ONE * _figure_scale
	driver_figure.visible = false
	add_child(driver_figure)
	var shirt := _mat(Color(0.2, 0.45, 0.85), 0.85)
	var skin := _mat(Color(0.95, 0.75, 0.6), 0.7)
	var pants := _mat(Color(0.15, 0.15, 0.2), 0.9)
	# Torso (seated, upright).
	_box(driver_figure, Vector3(0.5, 0.6, 0.28), Vector3(0, 0.42, 0.05), shirt).name = "Torso"
	# Head.
	_driver_head_mesh = MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.19
	hs.height = 0.38
	_driver_head_mesh.mesh = hs
	_driver_head_mesh.material_override = skin
	_driver_head_mesh.position = Vector3(0, 0.92, 0.02)
	driver_figure.add_child(_driver_head_mesh)
	# Thighs (horizontal, forward) + shins (vertical, down).
	for sx in [-0.14, 0.14]:
		_box(driver_figure, Vector3(0.18, 0.16, 0.48), Vector3(sx, 0.08, -0.24), pants).name = "Thigh"
		_box(driver_figure, Vector3(0.16, 0.5, 0.16), Vector3(sx, -0.2, -0.46), pants).name = "Shin"
	# Arms reaching forward to the steering wheel.
	for sx in [-0.28, 0.28]:
		var arm := _box(driver_figure, Vector3(0.13, 0.13, 0.55), Vector3(sx, 0.62, -0.3), shirt, deg_to_rad(-35))
		arm.name = "Arm"


## ---- v8 self-test checks (called by the v8 verification driver).
## Returns an Array of [label, ok] pairs.
static func selftest_checks(car: Car) -> Array:
	var out: Array = []
	var iv: VehicleInterior = car.interior if car != null else null
	out.append(["v8 interior node exists", iv != null])
	if iv == null:
		return out
	out.append(["v8 interior has cabin", iv.has_cabin])
	out.append(["v8 interior has dashboard", iv.get_node_or_null("Dashboard") != null or iv.uses_glb_interior])
	out.append(["v8 interior has steering wheel", iv.get_node_or_null("SteeringWheel") != null])
	var wheel := iv.get_node_or_null("SteeringWheel")
	var torus_ok := false
	if wheel != null:
		for c in wheel.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).mesh is TorusMesh:
				torus_ok = true
	out.append(["v8 steering wheel is a torus", torus_ok])
	out.append(["v8 interior has driver seat", iv.get_node_or_null("DriverSeat") != null or iv.uses_glb_interior])
	var h: Vector3 = iv.driver_head_local
	out.append(["v8 driver head inside cabin", absf(h.x) < 0.9 and h.y > 0.8 and h.y < iv.cabin_top and absf(h.z) < car.body_len * 0.5])
	out.append(["v8 driver figure fits under roof", iv.figure_top_y() <= iv.cabin_top + 0.01])
	var wheel_node := iv.get_node_or_null("SteeringWheel") as Node3D
	out.append(["v8 steering wheel under roof", wheel_node == null or wheel_node.position.y + 0.22 <= iv.cabin_top + 0.01])
	out.append(["v8 driver figure hidden when parked", not car.driving and (iv.driver_figure == null or not iv.driver_figure.visible)])
	# Camera modes: drive the car in code, pose the camera per mode,
	# check the camera actually lands where the mode says.
	var mode0 := Game.car_camera_mode
	var driving0 := car.driving
	car.driving = true
	Game.car_camera_mode = 1
	car.update_car_camera(false)
	var cam := car.get_node_or_null("CarCamera") as Camera3D
	var fp_ok := cam != null and cam.position.distance_to(iv.driver_head_local) < 0.05
	out.append(["v8 interior camera mode 1 is first-person", fp_ok])
	Game.car_camera_mode = 0
	car.update_car_camera(false)
	var chase_ok := cam != null and cam.position.distance_to(Vector3(0, 3.4, 7.5)) < 0.6
	out.append(["v8 interior camera mode 0 is third-person chase", chase_ok])
	Game.car_camera_mode = 2
	car.update_car_camera(false)
	var high_ok := cam != null and cam.position.y > 10.0
	out.append(["v8 interior camera mode 2 is high-angle", high_ok])
	# Look offsets: a drag moves the camera yaw, and a mode change resets it.
	Game.car_camera_mode = 1
	car.update_car_camera(false)
	car.apply_look_delta(Vector2(0.4, 0.0))
	car.update_car_camera(false)
	var look_ok := cam != null and not is_equal_approx(cam.rotation.y, 0.0)
	out.append(["v8 in-car camera drag rotates view", look_ok])
	car.update_car_camera(false)
	Game.car_camera_mode = 0
	car.update_car_camera(false)
	var reset_ok := is_equal_approx(car.cam_yaw_offset, 0.0)
	out.append(["v8 camera mode change resets look offset", reset_ok])
	Game.car_camera_mode = mode0
	car.driving = driving0
	iv.set_driving(driving0)
	car.update_car_camera()
	return out
