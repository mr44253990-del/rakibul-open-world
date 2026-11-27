class_name Car
extends CharacterBody3D
## Simple arcade drivable car (CharacterBody3D, not VehicleBody3D — the
## arcade model is stable on rough terrain and cheap to tune).
## E (enter_car) to get in/out, W/S throttle & brake, A/D steering.
## Headlights turn on automatically at night.

const ENGINE_FORCE := 14.0
const BRAKE_FORCE := 26.0
const MAX_SPEED := 28.0 # m/s ~ 100 km/h
const MAX_REVERSE := 8.0
const STEER_MAX := 0.55 # radians
const DRAG := 0.6

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var speed: float = 0.0
var steer_angle: float = 0.0
var driving: bool = false
var color_name: String = "car"

var wheels: Array[MeshInstance3D] = []
var front_wheels: Array[MeshInstance3D] = []
var headlights: Array[SpotLight3D] = []
var engine_player: AudioStreamPlayer = null
var glb_model: Node3D = null
@onready var cam: Camera3D = $CarCamera
var sound: Node = null
# v3: AI traffic, lights, tire tracks, driver (for stealing).
var ai_mode: bool = false
var ai_waypoints: Array[Vector3] = []
var ai_index: int = 0
var ai_brake: bool = false
var ai_brake_time: float = 0.0
var ai_lane_offset: float = 0.0
var ai_speed: float = 9.0
var has_driver: bool = false
var vehicle_kind: String = "car"
var body_len: float = 4.4
var brake_mat: StandardMaterial3D = null
var reverse_mat: StandardMaterial3D = null
var track_nodes: Array[Node3D] = []
var track_dist: float = 0.0
var _last_track_pos: Vector3 = Vector3.INF
# v8: cabin interior (dashboard / steering wheel / seats / driver
# figure) + in-car camera look offsets (reset on mode change).
var interior: VehicleInterior = null
var cam_yaw_offset: float = 0.0
var cam_pitch_offset: float = 0.0
var _last_car_cam_mode: int = -1
var _player_rid: RID = RID()


## glb_path: real low-poly car model (Poly Pizza). When given, the GLB
## body is used instead of the code-built body/wheels.
func build(body_color: Color, car_name: String, glb_path: String = "", p_body_len: float = 4.4, kind: String = "car") -> void:
	color_name = car_name
	name = car_name
	vehicle_kind = kind
	body_len = p_body_len
	floor_snap_length = 0.5
	floor_max_angle = deg_to_rad(50.0)
	# Collision.
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.2 if kind == "bus" else 2.0, 1.1, body_len)
	col.shape = shape
	col.position = Vector3(0, 0.7, 0)
	add_child(col)
	if glb_path != "":
		glb_model = GlbUtil.load_glb(glb_path)
	if glb_model:
		add_child(glb_model)
		# v7: GLB cars face +Z; physics forward is -Z, so flip to face travel.
		glb_model.rotation.y = PI
		GlbUtil.normalize_to_length(glb_model, body_len)
	else:
		_build_code_body(body_color, kind)
	# Headlights (two spotlights + emissive lenses).
	var lens_mat := StandardMaterial3D.new()
	lens_mat.albedo_color = Color(1.0, 0.95, 0.7)
	lens_mat.emission_enabled = true
	lens_mat.emission = Color(1.0, 0.95, 0.7)
	lens_mat.emission_energy_multiplier = 0.0
	for x in [-0.6, 0.6]:
		var lens := MeshInstance3D.new()
		var lbox := BoxMesh.new()
		lbox.size = Vector3(0.35, 0.18, 0.1)
		lens.mesh = lbox
		lens.material_override = lens_mat
		lens.position = Vector3(x, 0.85, -body_len * 0.5 - 0.02)  # v7: front is -Z
		add_child(lens)
		var spot := SpotLight3D.new()
		spot.position = Vector3(x, 0.85, -body_len * 0.5)  # v7: front is -Z
		spot.rotation_degrees = Vector3(0, 0, 0)
		spot.light_color = Color(1.0, 0.95, 0.75)
		spot.light_energy = 0.0
		spot.spot_range = 30.0
		spot.spot_angle = 32.0
		add_child(spot)
		headlights.append(spot)
	# Brake lights (v3: stored material so they can glow when braking).
	brake_mat = StandardMaterial3D.new()
	brake_mat.albedo_color = Color(0.6, 0.05, 0.05)
	brake_mat.emission_enabled = true
	brake_mat.emission = Color(0.8, 0.05, 0.05)
	brake_mat.emission_energy_multiplier = 0.4
	for x in [-0.6, 0.6]:
		var bl := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.35, 0.15, 0.08)
		bl.mesh = b
		bl.material_override = brake_mat
		bl.position = Vector3(x, 0.85, body_len * 0.5 + 0.02)  # v7: rear is +Z
		add_child(bl)
	# Reverse lights (white, glow when reversing).
	reverse_mat = StandardMaterial3D.new()
	reverse_mat.albedo_color = Color(0.9, 0.9, 0.9)
	reverse_mat.emission_enabled = true
	reverse_mat.emission = Color(1, 1, 1)
	reverse_mat.emission_energy_multiplier = 0.2
	for x in [-0.25, 0.25]:
		var rl := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(0.22, 0.12, 0.08)
		rl.mesh = rb
		rl.material_override = reverse_mat
		rl.position = Vector3(x, 0.62, body_len * 0.5 + 0.02)  # v7: rear is +Z
		add_child(rl)
	# Chase camera.
	var camera := Camera3D.new()
	camera.name = "CarCamera"
	camera.position = Vector3(0, 3.4, 7.5)
	camera.rotation_degrees = Vector3(-12, 0, 0)
	camera.current = false
	add_child(camera)
	# v8: cabin interior (dashboard / steering wheel / seats + seated
	# driver figure). GLB cars that already carry interior meshes keep
	# them; only the steering wheel + head anchor are added then. The
	# interior is fitted to the GLB roof height so nothing pokes out.
	var glb_roof := 0.0
	if glb_model != null:
		glb_roof = GlbUtil.measure_aabb_collect(glb_model).end.y
	interior = VehicleInterior.new()
	add_child(interior)
	interior.build_for(kind, body_len, VehicleInterior.has_glb_interior(glb_model), glb_roof)


func _red_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.1, 0.1)
	m.roughness = 0.5
	return m


func _build_code_body(body_color: Color, kind: String = "car") -> void:
	# Code-built body/cabin/wheels (fallback when no GLB model).
	# v3 kinds have distinct shapes: truck (cab + cargo box), bus
	# (long body + window stripe), pickup (body + open bed).
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = body_color
	body_mat.metallic = 0.55
	body_mat.roughness = 0.35
	var blen := body_len
	if kind == "truck":
		# Cargo box (rear) + cab (front).
		var cargo := MeshInstance3D.new()
		var cbox := BoxMesh.new()
		cbox.size = Vector3(2.0, 1.9, 3.6)
		cargo.mesh = cbox
		var cargo_mat := StandardMaterial3D.new()
		cargo_mat.albedo_color = Color(0.85, 0.85, 0.8)
		cargo_mat.roughness = 0.7
		cargo.material_override = cargo_mat
		cargo.position = Vector3(0, 1.35, 1.2)  # v7: rear
		add_child(cargo)
		var cab := MeshInstance3D.new()
		var cabbox := BoxMesh.new()
		cabbox.size = Vector3(1.9, 1.5, 1.6)
		cab.mesh = cabbox
		cab.material_override = body_mat
		cab.position = Vector3(0, 1.15, -1.9)  # v7: front
		add_child(cab)
		var windshield := MeshInstance3D.new()
		var wbox := BoxMesh.new()
		wbox.size = Vector3(1.7, 0.7, 0.1)
		windshield.mesh = wbox
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.1, 0.14, 0.2)
		glass.metallic = 0.8
		glass.roughness = 0.15
		windshield.material_override = glass
		windshield.position = Vector3(0, 1.45, -2.72)  # v7: front
		add_child(windshield)
	elif kind == "bus":
		var body := MeshInstance3D.new()
		var bbox := BoxMesh.new()
		bbox.size = Vector3(2.2, 2.0, blen)
		body.mesh = bbox
		body.material_override = body_mat
		body.position = Vector3(0, 1.3, 0)
		add_child(body)
		var stripe := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(2.24, 0.7, blen * 0.85)
		stripe.mesh = sbox
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.12, 0.2, 0.28)
		glass.metallic = 0.7
		glass.roughness = 0.2
		stripe.material_override = glass
		stripe.position = Vector3(0, 1.75, 0)
		add_child(stripe)
	elif kind == "pickup":
		var body := MeshInstance3D.new()
		var bbox := BoxMesh.new()
		bbox.size = Vector3(1.9, 0.7, blen)
		body.mesh = bbox
		body.material_override = body_mat
		body.position = Vector3(0, 0.75, 0)
		add_child(body)
		var cab := MeshInstance3D.new()
		var cabbox := BoxMesh.new()
		cabbox.size = Vector3(1.8, 0.7, 1.6)
		cab.mesh = cabbox
		cab.material_override = body_mat
		cab.position = Vector3(0, 1.45, -0.9)  # v7: front
		add_child(cab)
		# Open bed walls (rear).
		for sx in [-0.9, 0.9]:
			var wall := MeshInstance3D.new()
			var wbox := BoxMesh.new()
			wbox.size = Vector3(0.1, 0.5, 1.9)
			wall.mesh = wbox
			wall.material_override = body_mat
			wall.position = Vector3(sx, 1.35, 1.6)  # v7: rear bed
			add_child(wall)
	elif kind == "motorcycle":
		# Narrow two-wheeler: slim body + seat + handlebar.
		var body := MeshInstance3D.new()
		var bbox := BoxMesh.new()
		bbox.size = Vector3(0.7, 0.55, 2.2)
		body.mesh = bbox
		body.material_override = body_mat
		body.position = Vector3(0, 0.75, 0)
		add_child(body)
		var seat := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(0.5, 0.15, 0.7)
		seat.mesh = sbox
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color(0.1, 0.1, 0.1)
		seat.material_override = dark
		seat.position = Vector3(0, 1.1, 0.4)  # v7: seat behind handlebar
		add_child(seat)
		var bar := MeshInstance3D.new()
		var bbox2 := BoxMesh.new()
		bbox2.size = Vector3(0.9, 0.08, 0.08)
		bar.mesh = bbox2
		bar.material_override = dark
		bar.position = Vector3(0, 1.15, -0.95)  # v7: front
		add_child(bar)
	elif kind == "bicycle":
		# Thin frame: top tube + down tube + seat + handlebar.
		var frame_mat := StandardMaterial3D.new()
		frame_mat.albedo_color = body_color
		frame_mat.metallic = 0.4
		frame_mat.roughness = 0.4
		for tube in [Vector3(0.08, 0.08, 1.7), Vector3(0.08, 1.1, 0.08)]:
			var t := MeshInstance3D.new()
			var tb := BoxMesh.new()
			tb.size = tube
			t.mesh = tb
			t.material_override = frame_mat
			t.position = Vector3(0, 0.75, 0)
			add_child(t)
		var seat := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(0.25, 0.08, 0.4)
		seat.mesh = sbox
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color(0.1, 0.1, 0.1)
		seat.material_override = dark
		seat.position = Vector3(0, 1.05, 0.5)  # v7: rear
		add_child(seat)
	elif kind == "ambulance":
		# White van body + red stripe + red cross on the roof.
		var body := MeshInstance3D.new()
		var bbox := BoxMesh.new()
		bbox.size = Vector3(2.0, 1.8, 5.0)
		body.mesh = bbox
		var white := StandardMaterial3D.new()
		white.albedo_color = Color(0.95, 0.95, 0.95)
		white.metallic = 0.3
		white.roughness = 0.4
		body.material_override = white
		body.position = Vector3(0, 1.2, 0)
		add_child(body)
		var stripe := MeshInstance3D.new()
		var stbox := BoxMesh.new()
		stbox.size = Vector3(2.04, 0.4, 5.0)
		stripe.mesh = stbox
		stripe.material_override = _red_mat()
		stripe.position = Vector3(0, 1.0, 0)
		add_child(stripe)
		for cross in [Vector3(1.2, 0.06, 0.35), Vector3(0.35, 0.06, 1.2)]:
			var c := MeshInstance3D.new()
			var cb := BoxMesh.new()
			cb.size = cross
			c.mesh = cb
			c.material_override = _red_mat()
			c.position = Vector3(0, 2.14, 0)
			add_child(c)
	elif kind == "firetruck":
		# Red long body + ladder on the roof + white stripe.
		var body := MeshInstance3D.new()
		var bbox := BoxMesh.new()
		bbox.size = Vector3(2.2, 1.9, 6.5)
		body.mesh = bbox
		body.material_override = body_mat
		body.position = Vector3(0, 1.3, 0)
		add_child(body)
		var ladder := MeshInstance3D.new()
		var lbox := BoxMesh.new()
		lbox.size = Vector3(0.8, 0.25, 6.0)
		ladder.mesh = lbox
		var silver := StandardMaterial3D.new()
		silver.albedo_color = Color(0.8, 0.8, 0.82)
		silver.metallic = 0.7
		silver.roughness = 0.3
		ladder.material_override = silver
		ladder.position = Vector3(0, 2.4, 0)
		add_child(ladder)
	elif kind == "van":
		# Delivery van: tall box body + cab windshield.
		var body := MeshInstance3D.new()
		var bbox := BoxMesh.new()
		bbox.size = Vector3(2.0, 1.9, 5.2)
		body.mesh = bbox
		body.material_override = body_mat
		body.position = Vector3(0, 1.25, 0)
		add_child(body)
		var shield := MeshInstance3D.new()
		var shbox := BoxMesh.new()
		shbox.size = Vector3(1.8, 0.8, 0.1)
		shield.mesh = shbox
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.1, 0.14, 0.2)
		glass.metallic = 0.8
		glass.roughness = 0.15
		shield.material_override = glass
		shield.position = Vector3(0, 1.5, -2.62)  # v7: front
		add_child(shield)
	elif kind == "taxi":
		# Yellow car body + TAXI roof sign.
		var body := MeshInstance3D.new()
		var bbox := BoxMesh.new()
		bbox.size = Vector3(1.9, 0.75, 4.2)
		body.mesh = bbox
		body.material_override = body_mat
		body.position = Vector3(0, 0.75, 0)
		add_child(body)
		var cabin := MeshInstance3D.new()
		var cbox := BoxMesh.new()
		cbox.size = Vector3(1.7, 0.65, 2.1)
		cabin.mesh = cbox
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.1, 0.14, 0.2)
		glass.metallic = 0.8
		glass.roughness = 0.15
		cabin.material_override = glass
		cabin.position = Vector3(0, 1.4, -0.25)
		add_child(cabin)
		var sign := MeshInstance3D.new()
		var signbox := BoxMesh.new()
		signbox.size = Vector3(0.9, 0.25, 0.4)
		sign.mesh = signbox
		sign.material_override = _red_mat()
		sign.position = Vector3(0, 1.9, -0.25)
		add_child(sign)
		var sign_label := Label3D.new()
		sign_label.text = "TAXI"
		sign_label.font_size = 64
		sign_label.pixel_size = 0.008
		sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign_label.position = Vector3(0, 2.3, -0.25)
		add_child(sign_label)
	else:
		var body := MeshInstance3D.new()
		var bbox := BoxMesh.new()
		bbox.size = Vector3(1.9, 0.75, 4.2)
		body.mesh = bbox
		body.material_override = body_mat
		body.position = Vector3(0, 0.75, 0)
		add_child(body)
		# Cabin.
		var cabin := MeshInstance3D.new()
		var cbox := BoxMesh.new()
		cbox.size = Vector3(1.7, 0.65, 2.1)
		cabin.mesh = cbox
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.1, 0.14, 0.2)
		glass.metallic = 0.8
		glass.roughness = 0.15
		cabin.material_override = glass
		cabin.position = Vector3(0, 1.4, -0.25)
		add_child(cabin)
	# Wheels.
	var wheel_mat := StandardMaterial3D.new()
	wheel_mat.albedo_color = Color(0.08, 0.08, 0.08)
	wheel_mat.roughness = 0.95
	var hub_mat := StandardMaterial3D.new()
	hub_mat.albedo_color = Color(0.75, 0.75, 0.78)
	hub_mat.metallic = 0.7
	hub_mat.roughness = 0.3
	# v6: two-wheelers get one centre wheel front + back, not four.
	var wheel_xs: Array[float] = []
	if kind == "motorcycle" or kind == "bicycle":
		wheel_xs.append(0.0)
	else:
		wheel_xs.append(-0.95)
		wheel_xs.append(0.95)
	var wheel_positions: Array[Vector3] = []
	for wx in wheel_xs:
		wheel_positions.append(Vector3(wx, 0.42, body_len * 0.32))
		wheel_positions.append(Vector3(wx, 0.42, -body_len * 0.32))
	for pos in wheel_positions:
		var pivot := Node3D.new()
		pivot.position = pos
		add_child(pivot)
		var wheel := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.42
		cyl.bottom_radius = 0.42
		cyl.height = 0.3
		cyl.radial_segments = 12
		wheel.mesh = cyl
		wheel.material_override = wheel_mat
		wheel.rotation.z = PI / 2.0
		pivot.add_child(wheel)
		var hub := MeshInstance3D.new()
		var hub_cyl := CylinderMesh.new()
		hub_cyl.top_radius = 0.2
		hub_cyl.bottom_radius = 0.2
		hub_cyl.height = 0.32
		hub_cyl.radial_segments = 8
		hub.mesh = hub_cyl
		hub.material_override = hub_mat
		hub.rotation.z = PI / 2.0
		pivot.add_child(hub)
		wheels.append(wheel)
		if pos.z < 0.0:  # v7: front is -Z; steering used to hit the rear wheels
			front_wheels.append(wheel)


func _ready() -> void:
	sound = get_tree().current_scene.get_node_or_null("SoundManager")
	engine_player = AudioStreamPlayer.new()
	engine_player.name = "EnginePlayer"
	if sound:
		engine_player.stream = sound.engine_stream
		engine_player.volume_db = -14.0
	add_child(engine_player)


## v8: touch-drag look while driving (called by TouchZones). Drag
## right looks right, drag up looks up; offsets reset on mode change.
func apply_look_delta(d: Vector2) -> void:
	if not driving:
		return
	cam_yaw_offset = clampf(cam_yaw_offset - d.x, -1.2, 1.2)
	cam_pitch_offset = clampf(cam_pitch_offset - d.y, -0.45, 0.6)


## v8: poses the CarCamera for the current Game.car_camera_mode.
## 0 = third-person chase, 1 = first-person interior (driver's head:
## dashboard + steering wheel visible), 2 = high-angle. Chase and
## high-angle are pulled in front of obstacles (raycast); the interior
## camera sits inside the cabin so it is never clamped. Main sets the
## mode on CAM; this enforces the pose every physics frame while
## driving, so Main's one-shot pose can never drift out of sync.
func update_car_camera(clamp_collision: bool = true) -> void:
	if not driving or cam == null:
		return
	if Game.car_camera_mode != _last_car_cam_mode:
		_last_car_cam_mode = Game.car_camera_mode
		cam_yaw_offset = 0.0
		cam_pitch_offset = 0.0
	var base_pos := Vector3.ZERO
	var base_rot := Vector3.ZERO
	match Game.car_camera_mode:
		0:
			base_pos = Vector3(0, 3.4, 7.5)
			base_rot = Vector3(deg_to_rad(-12), 0, 0)
		1:
			base_pos = interior.driver_head_local if interior != null else Vector3(0, 1.7, 0.4)
			base_rot = Vector3.ZERO
		2:
			base_pos = Vector3(0, 16.0, 6.0)
			base_rot = Vector3(deg_to_rad(-62), 0, 0)
	if clamp_collision and Game.car_camera_mode != 1:
		base_pos = _clamp_cam_position(base_pos)
	cam.position = base_pos
	cam.rotation = Vector3(base_rot.x + cam_pitch_offset, base_rot.y + cam_yaw_offset, 0.0)
	if interior != null:
		interior.set_first_person(Game.car_camera_mode == 1)


## Raycast from the cabin to the desired camera spot; pull the camera
## in front of the first obstacle so it never clips through a building
## or wall. Self + the (hidden) player are excluded.
func _clamp_cam_position(desired_local: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	if space == null:
		return desired_local
	var from_g: Vector3 = global_transform * Vector3(0, 1.5, 0)
	var to_g: Vector3 = global_transform * desired_local
	var query := PhysicsRayQueryParameters3D.create(from_g, to_g)
	var exclude: Array[RID] = [get_rid()]
	if _player_rid.is_valid():
		exclude.append(_player_rid)
	elif get_tree() != null and get_tree().current_scene != null:
		var p := get_tree().current_scene.get_node_or_null("Player")
		if p != null:
			_player_rid = p.get_rid()
			exclude.append(_player_rid)
	query.exclude = exclude
	var result := space.intersect_ray(query)
	if result.is_empty():
		return desired_local
	var hit: Vector3 = result["position"]
	var dir := to_g - from_g
	var dist := minf(maxf(from_g.distance_to(hit) - 0.5, 1.0), dir.length())
	var clamped_g := from_g + dir.normalized() * dist
	return global_transform.affine_inverse() * clamped_g


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = -0.5
	var braking := false
	if ai_mode:
		# --- v3 AI driving: follow waypoints, brake on ai_brake. ---
		if not ai_waypoints.is_empty():
			var target: Vector3 = ai_waypoints[ai_index]
			var side := global_transform.basis.x.normalized() * ai_lane_offset
			target += side
			var to := target - global_position
			to.y = 0.0
			if to.length() < 4.0:
				ai_index = (ai_index + 1) % ai_waypoints.size()
			else:
				var want_yaw := atan2(-to.x, -to.z)
				var yaw_diff := wrapf(want_yaw - rotation.y, -PI, PI)
				steer_angle = lerpf(steer_angle, clampf(yaw_diff * 1.2, -STEER_MAX, STEER_MAX), delta * 5.0)
				if ai_brake:
					braking = true
					speed = move_toward(speed, 0.0, BRAKE_FORCE * delta)
				else:
					speed = move_toward(speed, ai_speed, ENGINE_FORCE * 0.6 * delta)
				if absf(speed) > 0.1:
					# v8 fix (Stream C root cause): yaw_diff > 0 means the car must
					# turn left (yaw increases), so rotate_y must take +steer_angle.
					# The old -steer_angle turned every left turn the long way round.
					rotate_y(steer_angle * clampf(absf(speed) / 6.0, 0.0, 1.0) * delta * signf(speed))
		for w in wheels:
			w.rotate_x(speed * delta / 0.42)
		for w in front_wheels:
			w.get_parent().rotation.y = steer_angle
	elif driving:
		var throttle := Input.get_axis("move_back", "move_forward")
		if absf(Game.joy_vector.y) > 0.05:
			throttle = -Game.joy_vector.y
		# v4-UI touch driving cluster (GAS / BRAKE / REV buttons).
		if Game.joy_gas_held:
			throttle = 1.0
		elif Game.joy_brake_held:
			throttle = -1.0
		elif Game.joy_reverse_held:
			throttle = -0.7
		var steer_input := Input.get_axis("move_left", "move_right")
		if absf(Game.joy_vector.x) > 0.05:
			steer_input = Game.joy_vector.x
		if absf(Game.joy_steer) > 0.05:
			steer_input = Game.joy_steer
		# Handbrake: hard stop + no throttle.
		if Game.joy_handbrake_held:
			braking = true
			speed = move_toward(speed, 0.0, BRAKE_FORCE * 1.6 * delta)
			throttle = 0.0
		# Throttle / brake.
		if throttle > 0.05:
			speed += ENGINE_FORCE * throttle * delta
		elif throttle < -0.05:
			braking = speed > 0.5
			if speed > 0.5:
				speed -= BRAKE_FORCE * delta
			else:
				speed -= ENGINE_FORCE * 0.6 * delta
		else:
			speed = move_toward(speed, 0.0, DRAG * 3.0 * delta)
		speed = clampf(speed, -MAX_REVERSE, MAX_SPEED)
		# Steering (less at high speed).
		var target_steer := steer_input * STEER_MAX * clampf(1.0 - absf(speed) / (MAX_SPEED * 1.4), 0.35, 1.0)
		steer_angle = lerpf(steer_angle, target_steer, delta * 6.0)
		if absf(speed) > 0.1:
			rotate_y(-steer_angle * clampf(absf(speed) / 6.0, 0.0, 1.0) * delta * signf(speed))
		# Wheels.
		for w in wheels:
			w.rotate_x(speed * delta / 0.42)
		for w in front_wheels:
			w.get_parent().rotation.y = -steer_angle
		# Engine sound.
		if engine_player and engine_player.stream:
			if not engine_player.playing:
				engine_player.play()
			engine_player.pitch_scale = 0.7 + absf(speed) / MAX_SPEED * 0.9
			engine_player.volume_db = -16.0 + absf(speed) / MAX_SPEED * 6.0
	else:
		speed = move_toward(speed, 0.0, DRAG * 6.0 * delta)
		if engine_player and engine_player.playing:
			engine_player.stop()
	# v3: brake lights glow while braking; reverse lights while reversing.
	if brake_mat:
		brake_mat.emission_energy_multiplier = 3.0 if braking else 0.4
	if reverse_mat:
		reverse_mat.emission_energy_multiplier = 2.5 if speed < -0.1 else 0.2
	# v3: tire tracks on dirt / sand / wet road (capped, oldest removed).
	if absf(speed) > 3.0 and (driving or ai_mode):
		var on_dirt := TerrainMath.is_on_dirt_road(global_position.x, global_position.z)
		var on_sand := TerrainMath.is_in_desert(global_position.x, global_position.z)
		if on_dirt or on_sand or Game.weather_rain:
			_spawn_track()
	# Headlights at night (only when someone drives, to save light cost).
	var want_light := Game.is_night and (driving or ai_mode)
	for s in headlights:
		s.light_energy = 3.0 if want_light else 0.0
	# Horizontal drive velocity; keep the gravity-applied vertical velocity.
	var hv := -transform.basis.z * speed
	velocity.x = hv.x
	velocity.z = hv.z
	move_and_slide()
	# v8: seated driver figure + steering wheel spin + camera modes.
	if interior != null:
		interior.set_driving(driving)
		if driving:
			interior.set_steer(steer_angle)
			update_car_camera()
	if driving:
		Game.speed_kmh = absf(speed) * 3.6
		Game.gear = "R" if speed < -0.5 else ("N" if absf(speed) < 0.5 else "D")
		if absf(speed) > 1.0:
			Game.fuel = maxf(0.0, Game.fuel - delta * 0.05)
		Game.vehicle_condition = 100.0 # code cars do not take damage yet


func _spawn_track() -> void:
	if _last_track_pos != Vector3.INF and global_position.distance_to(_last_track_pos) < 1.2:
		return
	_last_track_pos = global_position
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.1, 0.08, 0.75)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 1.0
	var scene := get_tree().current_scene
	if scene == null:
		return
	for sx in [-0.85, 0.85]:
		var t := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.35, 0.03, 1.1)
		t.mesh = b
		t.material_override = mat
		scene.add_child(t)
		var side: Vector3 = global_transform.basis.x * float(sx)
		t.global_position = global_position + side + global_transform.basis.z * (body_len * 0.32)
		t.global_position.y = TerrainMath.height_at(t.global_position.x, t.global_position.z) + 0.09
		t.global_rotation.y = rotation.y
		track_nodes.append(t)
	while track_nodes.size() > 100:
		var old: Node = track_nodes.pop_front()
		if old:
			old.queue_free()
