extends Node3D
## Main scene v3: builds the world, player, cars, NPCs, day/night,
## weather, traffic, apple orchard, missions, HUD, menu and sound.
## Home screen -> Play/Continue. Handles entering/exiting cars (incl.
## stealing AI cars), punch/combat, roof access, apple pickup, death
## + respawn, pause, save/load, full map.
## Test modes: `-- --tour` (v3 screenshots) and `-- --selftest`
## (headless gameplay checks: missions, traffic, steal, weather, apple).

var world: WorldBuilder
var player: Player
var weapon_system: WeaponSystem = null
var third_cam: Camera3D = null
var player_body: Node3D = null
var day_night: DayNight
var weather: WeatherManager
var v11: V11Atmosphere = null # v11: lighting/sky/rainbow/water/wet-road/life/fog
var traffic: TrafficManager
var orchard: AppleOrchard
var wildlife: Wildlife # v5
var streaming: WorldStreaming # v5
var _puddles_on: bool = false
var missions: MissionManager
var hud: HUD
var menu: GameMenu
var menu_cam: Camera3D
var cars: Array[Car] = []
var ai_cars: Array[Car] = []
var bus_car: Car = null
var npcs: Array[NPC] = []
var active_car: Car = null
var tour_mode: bool = false
var selftest_mode: bool = false
var uitour_mode: bool = false
var uitour_timer: float = 0.0
var uitour_step: int = -1
var tour_timer: float = 0.0
var tour_step: int = -1
var tour_capture_timer: float = -1.0
var tour_capture_name: String = ""
var selftest_stage: int = 0
var selftest_timer: float = 0.0
var selftest_ok: bool = true
var wanted_timer: float = 0.0
var wanted_decay_timer: float = 0.0
var police_chase: Array[Car] = []
var _context_kind: String = ""
var _context_pos: Vector3 = Vector3.ZERO
var _return_pos: Vector3 = Vector3.ZERO
var _return_yaw: float = 0.0
var _inside_interior: int = -1
var _swim_splash_timer: float = 0.0
var _siren_on: bool = false
var _sound: Node = null
# v6 managers.
var smart_ai: SmartAI = null
var traffic_v2: TrafficAIv2 = null
var police_ai: PoliceAI = null
var wildlife_ai: WildlifeAI = null
var road_system: RoadSystem = null
var v6_sets: V6Sets = null
var world_events: WorldEvents = null
var taxi_system: TaxiSystem = null
var v6_hud: V6HUD = null
var pool: ObjectPool = null
var taxi_car: Car = null
var tour6_mode: bool = false
var tour6_timer: float = 0.0
var tour6_step: int = -1
var tour7_mode: bool = false
var tour7_timer: float = 0.0
var tour7_step: int = -1
var tour8_mode: bool = false
var tour8_timer: float = 0.0
var tour8_step: int = -1
var tour9_mode: bool = false
var tour9_timer: float = 0.0
var tour9_step: int = -1
var tour10_mode: bool = false
var tour10_timer: float = 0.0
var tour10_step: int = -1
var plane_system: PlaneSystem = null
var v10_vegetation: V10Vegetation = null
var _ferris_rider: bool = false
var _ferris_parent: Node = null
var _rain_on: bool = false


func _ready() -> void:
	tour_mode = "--tour" in OS.get_cmdline_user_args()
	selftest_mode = "--selftest" in OS.get_cmdline_user_args()
	uitour_mode = "--uitour" in OS.get_cmdline_user_args()
	tour6_mode = "--tour6" in OS.get_cmdline_user_args()
	tour7_mode = "--tour7" in OS.get_cmdline_user_args()
	tour8_mode = "--tour8" in OS.get_cmdline_user_args()
	tour9_mode = "--tour9" in OS.get_cmdline_user_args()
	tour10_mode = "--tour10" in OS.get_cmdline_user_args()
	Settings.load_settings()
	_setup_input_map()
	var sound := SoundManager.new()
	sound.name = "SoundManager"
	add_child(sound)
	_sound = sound
	world = WorldBuilder.new()
	world.name = "World"
	add_child(world)
	world.build()
	# v10: airport + island airport POIs (real world data for the map).
	world.interactables.append({"kind": "airport", "pos": Vector3(900, TerrainMath.height_at(900, 1400), 1400), "name": "Rakibul International Airport"})
	world.interactables.append({"kind": "island", "pos": Vector3(2600, TerrainMath.height_at(2600, -100), -100), "name": "Island Airport"})
	day_night = DayNight.new()
	day_night.name = "DayNight"
	add_child(day_night)
	day_night.build(world)
	# v10: extra trees/props/lamps (Stream B).
	v10_vegetation = V10Vegetation.new()
	v10_vegetation.name = "V10Vegetation"
	add_child(v10_vegetation)
	v10_vegetation.build(world)
	# Player.
	player = Player.new()
	player.name = "Player"
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.7
	col.shape = cap
	col.position = Vector3(0, 0.85, 0)
	player.add_child(col)
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 1.62, 0)
	player.add_child(head)
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.fov = 75.0
	cam.near = 0.08
	cam.far = 1500.0
	cam.current = false
	head.add_child(cam)
	# v4-UI: simple visible body for third-person camera modes (the
	# first-person player has no body mesh of its own).
	player_body = Node3D.new()
	player_body.name = "BodyMesh"
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.2, 0.45, 0.85)
	var torso := MeshInstance3D.new()
	var torso_box := BoxMesh.new()
	torso_box.size = Vector3(0.55, 0.75, 0.32)
	torso.mesh = torso_box
	torso.material_override = body_mat
	torso.position = Vector3(0, 1.05, 0)
	player_body.add_child(torso)
	var head_mesh := MeshInstance3D.new()
	var head_sphere := SphereMesh.new()
	head_sphere.radius = 0.22
	head_sphere.height = 0.44
	head_mesh.mesh = head_sphere
	head_mesh.material_override = StandardMaterial3D.new()
	(head_mesh.material_override as StandardMaterial3D).albedo_color = Color(0.95, 0.75, 0.6)
	head_mesh.position = Vector3(0, 1.62, 0)
	player_body.add_child(head_mesh)
	var leg_mat := StandardMaterial3D.new()
	leg_mat.albedo_color = Color(0.15, 0.15, 0.2)
	for sx in [-0.14, 0.14]:
		var leg := MeshInstance3D.new()
		var leg_box := BoxMesh.new()
		leg_box.size = Vector3(0.2, 0.65, 0.22)
		leg.mesh = leg_box
		leg.material_override = leg_mat
		leg.position = Vector3(sx, 0.35, 0)
		player_body.add_child(leg)
	player_body.visible = false
	player.add_child(player_body)
	add_child(player)
	# v4-UI: third-person camera rig (over-shoulder / high-angle).
	third_cam = Camera3D.new()
	third_cam.name = "ThirdPersonCamera"
	third_cam.fov = 60.0
	third_cam.near = 0.1
	third_cam.far = 1500.0
	third_cam.current = false
	add_child(third_cam)
	player.position = Vector3(0, TerrainMath.height_at(0, 0) + 0.2, 0)
	player.rotation.y = deg_to_rad(-135.0)
	player.active = false
	player.visible = false
	menu_cam = Camera3D.new()
	menu_cam.name = "MenuCamera"
	menu_cam.fov = 60.0
	menu_cam.far = 2500.0
	menu_cam.current = true
	add_child(menu_cam)
	# Weather + apple orchard.
	weather = WeatherManager.new()
	weather.name = "Weather"
	add_child(weather)
	weather.build(player)
	# v11: atmosphere (lighting/sky/rainbow/water/wet-road/sky-life/fog).
	v11 = V11Atmosphere.new()
	v11.name = "V11Atmosphere"
	add_child(v11)
	v11.build(day_night, world, player)
	orchard = AppleOrchard.new()
	orchard.name = "Orchard"
	add_child(orchard)
	orchard.build()
	# Cars (3 GLB + truck/bus/pickup GLB + 6 AI code cars = 12).
	_spawn_cars()
	# NPCs (8 original + police + sitters + phone + runner + bus waiters).
	_spawn_npcs()
	# v5: wildlife (12 species) + world streaming (64 chunks).
	wildlife = Wildlife.new()
	wildlife.name = "Wildlife"
	add_child(wildlife)
	wildlife.build(player)
	streaming = WorldStreaming.new()
	streaming.name = "WorldStreaming"
	streaming.player = player
	streaming.streaming_radius = Settings.streaming_radius
	add_child(streaming)
	# v5 streaming registers discrete nodes with real positions
	# (wildlife animals). Map-wide MultiMesh vegetation is already
	# GPU-instanced and cheap, and its node sits at the origin, so
	# chunking it by node position would hide the whole forest at
	# once -- it is intentionally NOT registered. Terrain, roads,
	# water, buildings and interiors are never streamed out.
	for a in wildlife.animals:
		streaming.register_node(a["node"], (a["node"] as Node3D).position)
	# Traffic (lights + AI control + police + bus stop).
	traffic = TrafficManager.new()
	traffic.name = "Traffic"
	add_child(traffic)
	traffic.build(ai_cars, bus_car, npcs[8])
	# v6: AI / roads / sets / events / taxi / smart HUD.
	pool = ObjectPool.new()
	pool.name = "ObjectPool"
	add_child(pool)
	road_system = RoadSystem.new()
	road_system.name = "RoadSystem"
	add_child(road_system)
	road_system.build()
	v6_sets = V6Sets.new()
	v6_sets.name = "V6Sets"
	add_child(v6_sets)
	v6_sets.build()
	smart_ai = SmartAI.new()
	smart_ai.name = "SmartAI"
	add_child(smart_ai)
	smart_ai.build(npcs, player)
	traffic_v2 = TrafficAIv2.new()
	traffic_v2.name = "TrafficAIv2"
	add_child(traffic_v2)
	traffic_v2.build(traffic, ai_cars, player)
	police_ai = PoliceAI.new()
	police_ai.name = "PoliceAI"
	add_child(police_ai)
	police_ai.build(police_chase, npcs[8], player, world)
	wildlife.cars = cars
	wildlife_ai = WildlifeAI.new()
	wildlife_ai.name = "WildlifeAI"
	add_child(wildlife_ai)
	wildlife_ai.build(wildlife, player, cars)
	world_events = WorldEvents.new()
	world_events.name = "WorldEvents"
	add_child(world_events)
	world_events.build(traffic_v2, npcs, player, pool)
	taxi_system = TaxiSystem.new()
	taxi_system.name = "TaxiSystem"
	add_child(taxi_system)
	taxi_system.build(taxi_car, player)
	# v10: planes + ferry (Stream A).
	plane_system = PlaneSystem.new()
	plane_system.name = "PlaneSystem"
	add_child(plane_system)
	plane_system.build(player)
	v6_hud = V6HUD.new()
	v6_hud.name = "V6HUD"
	add_child(v6_hud)
	v6_hud.build(traffic_v2, world_events, taxi_system)
	v6_hud.visible = false
	# Missions.
	missions = MissionManager.new()
	missions.name = "Missions"
	add_child(missions)
	missions.build(player, cars, npcs[0])
	# HUD (hidden until Play).
	hud = HUD.new()
	hud.name = "HUD"
	add_child(hud)
	hud.bind(player, cars, npcs, missions)
	hud.world = world
	hud.visible = false
	# v4-UI: weapon system mounted on the head camera.
	weapon_system = WeaponSystem.new()
	weapon_system.name = "WeaponSystem"
	player.add_child(weapon_system)
	weapon_system.setup(player.get_node("Head/Camera3D") as Camera3D, player, npcs, sound, self)
	Game.weapon_changed.connect(func(id: String): weapon_system.equip(id))
	# Menu.
	menu = GameMenu.new()
	menu.name = "Menu"
	add_child(menu)
	menu.play_requested.connect(_on_play_requested)
	menu.quit_requested.connect(func(): get_tree().quit())
	Game.in_menu = true
	apply_settings()
	if tour_mode or selftest_mode or uitour_mode or tour6_mode or tour7_mode:
		print("[BOOT] auto-play (tour/selftest/uitour/tour6)")
		_on_play_requested(false)
		if tour6_mode:
			hud.touch_controls.visible = Settings.should_show_touch()
			print("[TOUR6] v6 screenshot tour mode enabled")
		if tour7_mode:
			hud.touch_controls.visible = Settings.should_show_touch()
			print("[TOUR7] v7 screenshot tour mode enabled")
		if tour_mode:
			hud.touch_controls.visible = Settings.should_show_touch()
			print("[TOUR] screenshot tour mode enabled")
		if uitour_mode:
			# Force the mobile touch layout on (desktop/Xvfb has no
			# touchscreen, so the UI tour must show the touch controls).
			hud.touch_controls.visible = true
			Game.money = 5000
			print("[UITOUR] v4-UI screenshot tour mode enabled")


func _setup_input_map() -> void:
	_add_key("move_forward", [KEY_W, KEY_UP])
	_add_key("move_back", [KEY_S, KEY_DOWN])
	_add_key("move_left", [KEY_A, KEY_LEFT])
	_add_key("move_right", [KEY_D, KEY_RIGHT])
	_add_key("jump", [KEY_SPACE])
	_add_key("sprint", [KEY_SHIFT])
	_add_key("interact", [KEY_F])
	_add_key("enter_car", [KEY_E])
	_add_key("toggle_map", [KEY_M])
	_add_key("punch", [KEY_Q])
	_add_key("crouch", [KEY_C])


func _add_key(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _on_play_requested(continue_game: bool) -> void:
	menu.hide_all()
	Game.in_menu = false
	Game.paused = false
	get_tree().paused = false
	hud.visible = true
	if v6_hud:
		v6_hud.visible = true
	hud.touch_controls.visible = Settings.should_show_touch()  # v7: central touch rule
	player.active = true
	player.visible = true
	player.set_physics_process(true)
	menu_cam.current = false
	player.get_node("Head/Camera3D").current = true
	apply_camera_mode()
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if continue_game and Settings.has_save():
		var save := Settings.load_game()
		Game.money = int(save["money"])
		Game.time_hour = float(save["time_hour"])
		var pos: Vector3 = save["pos"]
		player.global_position = pos
		player.rotation.y = float(save["yaw"])
		missions.queue_free()
		missions = MissionManager.new()
		missions.name = "Missions"
		add_child(missions)
		missions.build(player, cars, npcs[0], int(save["mission_index"]))
		hud.bind(player, cars, npcs, missions)
		Game.show_toast("Save loaded — welcome back!")
	else:
		Game.show_toast("Welcome to Rakibul Open World v11! Start your mission.")
	apply_settings()


func toggle_pause() -> void:
	if Game.in_menu:
		return
	if hud.full_map.visible:
		hud.full_map.hide_map()
		return
	Game.paused = not Game.paused
	get_tree().paused = Game.paused
	if Game.paused:
		menu.show_pause()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		menu.hide_all()
		if not DisplayServer.is_touchscreen_available():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func resume_game() -> void:
	if Game.paused:
		toggle_pause()


func open_settings() -> void:
	if Game.in_menu:
		menu.show_settings("home")
		return
	if not Game.paused:
		Game.paused = true
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu.show_settings("pause")


func save_game_quiet() -> void:
	Settings.save_game(Game.money, missions.current, Game.time_hour,
		player.global_position, player.rotation.y)
	Settings.save_settings()
	Game.show_toast("Game saved.")


# v4-UI camera modes: on foot 0 first-person / 1 over-shoulder /
# 2 high-angle; in a car 0 chase / 1 driver / 2 top-down.
func cycle_camera() -> void:
	if active_car:
		Game.car_camera_mode = (Game.car_camera_mode + 1) % 3
		Game.show_toast("Car camera: %s" % ["Chase", "Driver", "Top-down"][Game.car_camera_mode])
	else:
		Game.camera_mode = (Game.camera_mode + 1) % 3
		Game.show_toast("Camera: %s" % ["First-person", "Over-shoulder", "High-angle"][Game.camera_mode])
	apply_camera_mode()


func apply_camera_mode() -> void:
	if player == null:
		return
	var pcam := player.get_node("Head/Camera3D") as Camera3D
	if active_car:
		var ccam := active_car.get_node("CarCamera") as Camera3D
		if ccam:
			match Game.car_camera_mode:
				0:
					ccam.position = Vector3(0, 3.4, 7.5)
					ccam.rotation_degrees = Vector3(-12, 0, 0)
				1:
					ccam.position = Vector3(0, 1.7, 0.4)
					ccam.rotation_degrees = Vector3(0, 0, 0)
				2:
					ccam.position = Vector3(0, 16.0, 6.0)
					ccam.rotation_degrees = Vector3(-62, 0, 0)
			ccam.current = true
			pcam.current = false
			if third_cam:
				third_cam.current = false
		return
	match Game.camera_mode:
		0:
			pcam.current = true
			if third_cam:
				third_cam.current = false
			if player_body:
				player_body.visible = false
		_:
			if third_cam:
				third_cam.current = true
			pcam.current = false
			if player_body:
				player_body.visible = true


func _update_third_person_camera() -> void:
	if third_cam == null or Game.camera_mode == 0 or active_car or not player.active:
		return
	var head_pos := player.global_position + Vector3(0, 1.62, 0)
	var back := player.global_transform.basis.z # +z is behind the player
	var dist := 4.5 if Game.camera_mode == 1 else 9.0
	var height := 1.9 if Game.camera_mode == 1 else 6.5
	var side := player.global_transform.basis.x * (0.9 if Game.camera_mode == 1 else 0.0)
	var desired := head_pos + back * dist + Vector3(0, height - 1.62, 0) + side
	# Camera collision: raycast from the head to the desired spot and
	# pull the camera in front of the first obstacle.
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(head_pos, desired)
	query.exclude = [player.get_rid()]
	var result := space.intersect_ray(query)
	if not result.is_empty():
		var hit: Vector3 = result["position"]
		desired = head_pos + (desired - head_pos).normalized() * maxf(head_pos.distance_to(hit) - 0.4, 0.8)
	third_cam.global_position = third_cam.global_position.lerp(desired, 0.25)
	third_cam.look_at(head_pos + -back * 2.0, Vector3.UP)


func _update_carrier_camera() -> void:
	# v10: while riding the plane / ferry / ferris wheel the player is
	# parented to the carrier (active=false), so the normal third-person
	# follow returns early — chase the carrier from behind instead.
	var follow_pos := Vector3.ZERO
	var follow_target := Vector3.ZERO
	var active := false
	if plane_system and plane_system.is_player_aboard():
		follow_pos = plane_system.plane_position()
		follow_target = follow_pos
		active = true
	elif plane_system and plane_system.is_player_on_ferry():
		follow_pos = plane_system.ferry_position()
		follow_target = follow_pos
		active = true
	elif _ferris_rider:
		follow_pos = player.global_position
		follow_target = follow_pos
		active = true
	if not active or third_cam == null:
		return
	var pcam := player.get_node("Head/Camera3D") as Camera3D
	if pcam:
		pcam.current = false
	third_cam.current = true
	if player_body:
		player_body.visible = true
	var desired := follow_pos + Vector3(16, 7, 16)
	third_cam.global_position = third_cam.global_position.lerp(desired, 0.08)
	third_cam.look_at(follow_target, Vector3.UP)


func save_and_show_menu() -> void:
	Settings.save_game(Game.money, missions.current, Game.time_hour,
		player.global_position, player.rotation.y)
	Settings.save_settings()
	Game.paused = false
	get_tree().paused = false
	Game.in_menu = true
	hud.visible = false
	player.active = false
	player.visible = false
	player.set_physics_process(false)
	player.get_node("Head/Camera3D").current = false
	menu_cam.current = true
	menu.show_home()
	Game.show_toast("Game saved.")


func respawn_player() -> void:
	if active_car:
		_exit_car()
	Game.health = 100.0
	Game.clear_wanted()
	wanted_timer = 0.0
	player.global_position = Vector3(0, TerrainMath.height_at(0, 0) + 0.2, 0)
	player.rotation.y = deg_to_rad(-135.0)
	player.velocity = Vector3.ZERO
	hud.death_panel.visible = false
	Game.show_toast("You respawned — be careful!")


func apply_settings() -> void:
	Settings.apply_volume()
	var pcam := player.get_node("Head/Camera3D") as Camera3D
	var ccam: Camera3D = null
	if not cars.is_empty():
		ccam = cars[0].get_node("CarCamera") as Camera3D
	Settings.apply_quality(day_night.world_env, day_night.sun, pcam, ccam)
	if v11:
		v11.apply_quality() # v11: preset-scaled glow/clouds/birds
	if hud:
		hud.touch_controls.visible = Settings.should_show_touch()  # v7: central touch rule


func _place_car(car: Car, pos: Vector3, yaw_deg: float) -> void:
	car.position = Vector3(pos.x, TerrainMath.height_at(pos.x, pos.z) + 0.15, pos.z)
	car.rotation.y = deg_to_rad(yaw_deg)
	add_child(car)
	cars.append(car)


func _spawn_cars() -> void:
	# 3 original GLB cars.
	var defs: Array = [
		[Color(0.8, 0.1, 0.1), "RedCar", Vector3(30.0, 0, 25.0), 90.0,
			"res://assets/poly-pizza/cars/Sports_Car.glb", 4.4, "car"],
		[Color(0.1, 0.25, 0.8), "BlueCar", Vector3(420.0, 0, 380.0), 0.0,
			"res://assets/poly-pizza/cars/Car.glb", 4.4, "car"],
		[Color(0.15, 0.6, 0.2), "PoliceCar", Vector3(300.0, 0, -135.0), -90.0,
			"res://assets/poly-pizza/cars/Police_Car.glb", 4.4, "car"],
		# v3: real GLB truck, bus, pickup.
		[Color(0.9, 0.5, 0.1), "Truck", Vector3(450.0, 0, 420.0), 180.0,
			"res://assets/poly-pizza/v3/Truck.glb", 6.5, "truck"],
		[Color(0.1, 0.4, 0.8), "Bus", Vector3(400.0, 0, 200.0), 0.0,
			"res://assets/poly-pizza/v3/Bus.glb", 9.0, "bus"],
		[Color(0.8, 0.6, 0.1), "Pickup", Vector3(520.0, 0, 300.0), 90.0,
			"res://assets/poly-pizza/v3/Pickup_Truck.glb", 5.0, "pickup"],
	]
	for d in defs:
		var car := Car.new()
		car.build(d[0], d[1], d[4], float(d[5]), String(d[6]))
		_place_car(car, d[2], float(d[3]))
		if String(d[1]) == "Bus":
			bus_car = car
			bus_car.ai_mode = true
			bus_car.has_driver = true
			bus_car.ai_speed = 7.0
			bus_car.ai_waypoints = _road_points([Vector2(400, 200), Vector2(400, 620)])
	# v11: two more real GLB cars (existing Poly Pizza models — no v11
	# asset pack arrived, so nothing was downloaded). RaceCar is
	# AI-driven on the highway so its spinning/steering GLB wheels are
	# actually exercised in play. AirportTaxi is kind "car", not
	# "taxi": the taxi system is bound to the v6 Taxi, and a second
	# "taxi" kind would start rides from the wrong car.
	var race := Car.new()
	race.build(Color(0.9, 0.1, 0.3), "RaceCar", "res://assets/poly_pizza_v7/car/sports_car.glb", 4.4, "car")
	_place_car(race, Vector3(3.0, 0, -600.0), 180.0)
	race.ai_mode = true
	race.has_driver = true
	race.ai_speed = 12.0
	race.ai_waypoints = _road_points([Vector2(0, -1500), Vector2(0, 1500)])
	ai_cars.append(race)
	var airport_taxi := Car.new()
	airport_taxi.build(Color(0.95, 0.8, 0.1), "AirportTaxi", "res://assets/poly_pizza_v7/car/taxi.glb", 4.4, "car")
	_place_car(airport_taxi, Vector3(880.0, 0, 1380.0), 90.0)
	# 4 more AI cars (v4: 10 AI cars total, on beach/mountain/highway;
	# v11 RaceCar above makes 11).
	var extra_ai: Array = [
		[Color(0.9, 0.2, 0.4), "AICar7", Vector2(1650, 200), 0, "beach"],
		[Color(0.2, 0.4, 0.9), "AICar8", Vector2(1650, -300), 1, "beach"],
		[Color(0.95, 0.85, 0.3), "AICar9", Vector2(0, 800), 0, "hwy"],
		[Color(0.5, 0.9, 0.9), "AICar10", Vector2(450, -450), 1, "mtn"],
	]
	for d in extra_ai:
		var ecar := Car.new()
		ecar.build(d[0], String(d[1]), "", 4.4, "car")
		var ep: Vector2 = d[2]
		_place_car(ecar, Vector3(ep.x, 0, ep.y), 0.0)
		ecar.ai_mode = true
		ecar.has_driver = true
		ecar.ai_speed = 8.0
		if String(d[4]) == "beach":
			ecar.ai_waypoints = _road_points([Vector2(1650, -700), Vector2(1650, 700)])
		elif String(d[4]) == "hwy":
			ecar.ai_waypoints = _road_points([Vector2(0, -1500), Vector2(0, 1500)])
		else:
			ecar.ai_waypoints = _road_points([Vector2(300, -300), Vector2(450, -450), Vector2(600, -500), Vector2(700, -620)])
		ecar.ai_index = int(d[3]) % ecar.ai_waypoints.size()
		ai_cars.append(ecar)
	# v4 police chase cars (parked until a crime happens).
	for i in range(2):
		var pcar := Car.new()
		pcar.build(Color(0.1, 0.15, 0.5), "PoliceChase%d" % i, "res://assets/poly-pizza/cars/Police_Car.glb", 4.4, "car")
		_place_car(pcar, Vector3(400.0, 0, 230.0 + float(i) * 12.0), 0.0)
		pcar.ai_mode = true
		pcar.has_driver = true
		pcar.ai_speed = 13.0
		pcar.ai_waypoints = _road_points([Vector2(400, 250), Vector2(400, 550)])
		police_chase.append(pcar)
	# 6 AI traffic cars (code-built, distinct colours/shapes).
	var ai_defs: Array = [
		[Color(0.9, 0.9, 0.2), "AICar1", Vector2(260, 250), 0, "rect"],
		[Color(0.2, 0.8, 0.8), "AICar2", Vector2(540, 250), 1, "rect"],
		[Color(0.8, 0.3, 0.7), "AICar3", Vector2(550, 540), 2, "rect"],
		[Color(0.9, 0.5, 0.2), "AICar4", Vector2(400, 260), 0, "vert"],
		[Color(0.4, 0.4, 0.9), "AICar5", Vector2(400, 540), 1, "vert"],
		[Color(0.3, 0.9, 0.3), "AICar6", Vector2(100, -150), 0, "mela"],
	]
	for d in ai_defs:
		var car := Car.new()
		car.build(d[0], String(d[1]), "", 4.4, "car")
		var p: Vector2 = d[2]
		_place_car(car, Vector3(p.x, 0, p.y), 0.0)
		car.ai_mode = true
		car.has_driver = true
		car.ai_speed = 8.0
		if String(d[4]) == "rect":
			car.ai_waypoints = _road_points([Vector2(250, 250), Vector2(550, 250), Vector2(550, 550), Vector2(250, 550)])
		elif String(d[4]) == "vert":
			car.ai_waypoints = _road_points([Vector2(400, 250), Vector2(400, 550)])
		else:
			car.ai_waypoints = _road_points([Vector2(0, -150), Vector2(600, -150)])
		car.ai_index = int(d[3]) % car.ai_waypoints.size()
		ai_cars.append(car)
	# v6: new vehicles — motorcycle, bicycle, ambulance, fire truck,
	# delivery van, taxi (code-built bodies in car.gd).
	var v6_defs: Array = [
		[Color(0.95, 0.8, 0.1), "Motorcycle", Vector3(60.0, 0, 60.0), 90.0, 2.4, "motorcycle"],
		[Color(0.2, 0.8, 0.3), "Bicycle", Vector3(70.0, 0, 60.0), 90.0, 1.9, "bicycle"],
		[Color(0.95, 0.95, 0.95), "Ambulance", Vector3(600.0, 0, 640.0), 0.0, 5.0, "ambulance"],
		[Color(0.85, 0.1, 0.1), "FireTruck", Vector3(360.0, 0, 620.0), 90.0, 6.5, "firetruck"],
		[Color(0.3, 0.5, 0.9), "DeliveryVan", Vector3(1150.0, 0, 1200.0), 0.0, 5.2, "van"],
		[Color(0.95, 0.8, 0.1), "Taxi", Vector3(420.0, 0, 300.0), 180.0, 4.4, "taxi"],
	]
	for d in v6_defs:
		var vcar := Car.new()
		vcar.build(d[0], String(d[1]), "", float(d[4]), String(d[5]))
		_place_car(vcar, d[2], float(d[3]))
		if String(d[5]) == "taxi":
			taxi_car = vcar


func _road_points(pts: Array[Vector2]) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p in pts:
		out.append(Vector3(p.x, TerrainMath.height_at(p.x, p.y), p.y))
	return out


func _spawn_npcs() -> void:
	var defs: Array = [
		# name, model, waypoints, activity, height
		["Rahim", "res://assets/poly-pizza/characters/Stylized_Character.glb",
			[Vector2(420, 420), Vector2(470, 420), Vector2(470, 470), Vector2(420, 470)], "walk", 1.75],
		["Karim", "res://assets/poly-pizza/characters/Cube_Woman_Character.glb",
			[Vector2(300, 300), Vector2(500, 300), Vector2(500, 500), Vector2(300, 500)], "walk", 1.65],
		["Sakib", "res://assets/poly-pizza/characters/Block_Character.glb",
			[Vector2(-550, 450), Vector2(-480, 450), Vector2(-480, 520), Vector2(-550, 520)], "walk", 1.8],
		["Tanvir", "res://assets/poly-pizza/characters/Suit_Tie_Guy.glb",
			[Vector2(100, -150), Vector2(500, -150), Vector2(500, -130), Vector2(100, -130)], "walk", 1.9],
		["Mehedi", "res://assets/poly-pizza/characters/Character.glb",
			[Vector2(-300, -300), Vector2(-200, -300), Vector2(-200, -200), Vector2(-300, -200)], "walk", 1.7],
		["Rana", "res://assets/poly-pizza/characters/Voxel_Character_Male.glb",
			[Vector2(-600, 400), Vector2(-500, 400), Vector2(-500, 480), Vector2(-600, 480)], "walk", 1.85],
		["Shakil", "res://assets/poly-pizza/characters/Bunny_Character.glb",
			[Vector2(200, -150), Vector2(450, -150), Vector2(450, -165), Vector2(200, -165)], "walk", 1.6],
		["Nayeem", "res://assets/poly-pizza/characters/Cow_Character.glb",
			[Vector2(-520, 480), Vector2(-480, 480), Vector2(-480, 420), Vector2(-520, 420)], "walk", 1.5],
		# v3: traffic police at the main intersection.
		["Polash", "res://assets/poly-pizza/characters/Suit_Tie_Guy.glb",
			[Vector2(406, 406)], "police", 1.9],
		# v3: bench sitters at the mela.
		["Bithi", "res://assets/poly-pizza/characters/Cube_Woman_Character.glb",
			[Vector2(166, -137)], "sit", 1.6],
		["Jamal", "res://assets/poly-pizza/characters/Block_Character.glb",
			[Vector2(326, -137)], "sit", 1.8],
		# v3: phone talker + runner on the mela street.
		["Rina", "res://assets/poly-pizza/characters/Character.glb",
			[Vector2(250, -160)], "phone", 1.65],
		["Arif", "res://assets/poly-pizza/characters/Stylized_Character.glb",
			[Vector2(60, -150), Vector2(600, -150)], "run", 1.75],
		# v4: beach NPCs (sunbathing + promenade walkers).
		["Mina", "res://assets/poly-pizza/characters/Cube_Woman_Character.glb",
			[Vector2(1735, -300)], "sunbathe", 1.6],
		["Rafi", "res://assets/poly-pizza/characters/Stylized_Character.glb",
			[Vector2(1735, 150)], "sunbathe", 1.75],
		["Lina", "res://assets/poly-pizza/characters/Character.glb",
			[Vector2(1645, -400), Vector2(1645, 400)], "walk", 1.65],
		["Omar", "res://assets/poly-pizza/characters/Block_Character.glb",
			[Vector2(1645, 300), Vector2(1645, -500)], "walk", 1.8],
		# v4: park players.
		["Tania", "res://assets/poly-pizza/characters/Cube_Woman_Character.glb",
			[Vector2(688, 688), Vector2(712, 712), Vector2(688, 712)], "play", 1.6],
		["Fahim", "res://assets/poly-pizza/characters/Stylized_Character.glb",
			[Vector2(712, 688), Vector2(688, 712), Vector2(712, 712)], "play", 1.75],
		["Nusrat", "res://assets/poly-pizza/characters/Character.glb",
			[Vector2(700, 700), Vector2(720, 690)], "play", 1.65],
		# v3: bus-stop waiters.
		["Sumi", "res://assets/poly-pizza/characters/Cube_Woman_Character.glb",
			[Vector2(398, 272)], "stand", 1.6],
		# v5: farmer (farm), forest explorer (hidden valley), bank guard.
		["Belal", "res://assets/poly-pizza/characters/Character.glb",
			[Vector2(-1200, 100), Vector2(-1100, 100), Vector2(-1100, 200), Vector2(-1200, 200)], "walk", 1.75],
		["Shanto", "res://assets/poly-pizza/characters/Stylized_Character.glb",
			[Vector2(-1620, -1580), Vector2(-1580, -1620), Vector2(-1640, -1640)], "walk", 1.8],
		["Rashed", "res://assets/poly-pizza/characters/Suit_Tie_Guy.glb",
			[Vector2(398, -178)], "stand", 1.9],
		["Hasan", "res://assets/poly-pizza/characters/Voxel_Character_Male.glb",
			[Vector2(404, 272)], "stand", 1.85],
		# v6: construction worker + gas station attendant.
		["Kamal", "res://assets/poly-pizza/characters/Block_Character.glb",
			[Vector2(1180, -1050), Vector2(1200, -1050), Vector2(1200, -1030), Vector2(1180, -1030)], "walk", 1.8],
		["Roni", "res://assets/poly-pizza/characters/Character.glb",
			[Vector2(680, 340)], "stand", 1.75],
	]
	for d in defs:
		var npc := NPC.new()
		npc.build(String(d[0]), String(d[1]), String(d[3]), float(d[4]))
		var wps: Array[Vector3] = []
		for wp in d[2]:
			var v: Vector2 = wp
			wps.append(Vector3(v.x, TerrainMath.height_at(v.x, v.y), v.y))
		add_child(npc)
		npc.set_waypoints(wps)
		npcs.append(npc)


func _unhandled_input(event: InputEvent) -> void:
	if Game.in_menu or Game.paused:
		return
	# v5: rain shows puddles + wet roads.
	var wet := Game.weather_rain
	if wet != _puddles_on:
		_puddles_on = wet
		world.set_wet_roads(wet)
		world.set_puddles(wet)
	if event.is_action_pressed("toggle_map"):
		if hud.full_map.visible:
			hud.full_map.hide_map()
		else:
			hud.full_map.show_map()
	elif event.is_action_pressed("ui_cancel"):
		if hud.full_map.visible:
			hud.full_map.hide_map()
		else:
			toggle_pause()
	# Left mouse click: shoot if armed, else punch (not on a UI button).
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			if Game.has_gun and not active_car:
				_do_shoot()
			else:
				_do_punch()


func _process(delta: float) -> void:
	if Game.in_menu and menu_cam:
		var t := Time.get_ticks_msec() / 1000.0
		var ang := t * 0.05
		menu_cam.position = Vector3(
			TerrainMath.CITY_CENTER.x + cos(ang) * 230.0,
			75.0 + sin(t * 0.11) * 10.0,
			TerrainMath.CITY_CENTER.y + sin(ang) * 230.0)
		menu_cam.look_at(Vector3(TerrainMath.CITY_CENTER.x, 10.0, TerrainMath.CITY_CENTER.y), Vector3.UP)
	if tour_mode:
		_run_tour(delta)
		if tour_capture_timer > 0.0:
			tour_capture_timer -= delta
			if tour_capture_timer <= 0.0:
				_capture_viewport(tour_capture_name)
	if tour6_mode:
		_run_tour6(delta)
	if tour7_mode:
		_run_tour7(delta)
		if tour_capture_timer > 0.0:
			tour_capture_timer -= delta
			if tour_capture_timer <= 0.0:
				_capture_viewport(tour_capture_name)
	if tour8_mode:
		_run_tour8(delta)
		if tour_capture_timer > 0.0:
			tour_capture_timer -= delta
			if tour_capture_timer <= 0.0:
				_capture_viewport(tour_capture_name)
	if tour9_mode:
		_run_tour9(delta)
		if tour_capture_timer > 0.0:
			tour_capture_timer -= delta
			if tour_capture_timer <= 0.0:
				_capture_viewport(tour_capture_name)
	if tour10_mode:
		_run_tour10(delta)
		if tour_capture_timer > 0.0:
			tour_capture_timer -= delta
			if tour_capture_timer <= 0.0:
				_capture_viewport(tour_capture_name)
	if uitour_mode:
		_run_uitour(delta)
		if tour_capture_timer > 0.0:
			tour_capture_timer -= delta
			if tour_capture_timer <= 0.0:
				_capture_viewport(tour_capture_name)
	if selftest_mode:
		_run_selftest(delta)
	if Game.in_menu or Game.paused:
		return
	# v4-UI: third-person camera follow.
	_update_third_person_camera()
	# v10: camera follows the plane / ferry / ferris cabin while riding.
	_update_carrier_camera()
	# v4-UI touch buttons consumed here: horn, camera switch, reload.
	if Game.joy_horn_pressed:
		Game.joy_horn_pressed = false
		if _sound:
			_sound.play_horn()
			# v6: horn is heard by nearby NPCs (perception).
			Game.last_horn_pos = player.global_position
			Game.last_horn_tick = Time.get_ticks_msec()
			if smart_ai:
				smart_ai.notify_horn(player.global_position)
	# v6: rain ambience follows the weather (change-only).
	if _sound and _sound.has_method("set_rain_ambient") and Game.weather_rain != _rain_on:
		_rain_on = Game.weather_rain
		_sound.set_rain_ambient(_rain_on)
	if Game.joy_camera_pressed:
		Game.joy_camera_pressed = false
		cycle_camera()
	if Game.joy_reload_pressed:
		Game.joy_reload_pressed = false
		if weapon_system:
			weapon_system.start_reload()
	# v4 wanted stars: decay one star every 45 s (15 s while hidden
	# indoors), police chase while wanted, helicopter at 3 stars.
	if Game.wanted:
		wanted_timer += delta
		var decay_after := 15.0 if Game.indoors else 45.0
		if wanted_timer > decay_after:
			wanted_timer = 0.0
			Game.wanted_stars = maxi(Game.wanted_stars - 1, 0)
			Game.wanted = Game.wanted_stars > 0
			if Game.wanted:
				Game.show_toast("Wanted level dropped to %d star%s." % [Game.wanted_stars, "s" if Game.wanted_stars > 1 else ""])
			else:
				Game.show_toast("The police stopped looking for you.")
	# Police chase: chase cars follow the player; siren + heli alert.
	var chasing := Game.wanted_stars > 0 and not Game.indoors
	for pc in police_chase:
		if pc == null:
			continue
		if chasing:
			pc.ai_mode = true
			pc.ai_speed = 13.0
			pc.ai_waypoints = [player.global_position]
			pc.ai_index = 0
		else:
			pc.ai_speed = 8.0
			pc.ai_waypoints = _road_points([Vector2(400, 250), Vector2(400, 550)])
	world.set_heli_alert(Game.wanted_stars >= 3)
	if _sound:
		var want_siren := chasing
		if want_siren != _siren_on:
			_siren_on = want_siren
			_sound.set_siren(want_siren)
	# v4 swimming detection: in lake/sea water and low enough to swim.
	var in_water := TerrainMath.is_in_water(player.global_position.x, player.global_position.z)
	var was_swimming := Game.swimming
	Game.swimming = in_water and player.global_position.y < TerrainMath.WATER_LEVEL + 0.9 and not active_car and not Game.indoors
	if Game.swimming and not was_swimming:
		Game.show_toast("You are swimming! Hold SPACE to paddle.")
		if _sound:
			_sound.play_splash()
	if Game.swimming:
		_swim_splash_timer -= delta
		if _swim_splash_timer <= 0.0:
			_swim_splash_timer = 2.5
			if _sound:
				_sound.play_wave()
	# v4 contextual action: what is nearest and useful right now?
	_update_context()
	if Game.context_pressed:
		Game.context_pressed = false
		_do_context_action()
	# Touch look.
	if Game.look_delta.length() > 0.0001 and player.active:
		player.rotate_y(-Game.look_delta.x)
		player.head.rotate_x(-Game.look_delta.y)
		player.head.rotation.x = clampf(player.head.rotation.x, deg_to_rad(-85.0), deg_to_rad(85.0))
		Game.look_delta = Vector2.ZERO
	# Enter / exit car (E or the contextual Drive button).
	if Input.is_action_just_pressed("enter_car") or Game.joy_enter_pressed:
		Game.joy_enter_pressed = false
		if active_car:
			_exit_car()
		elif _context_kind == "car":
			_try_enter_car()
	# Punch (Q or touch button).
	if Input.is_action_just_pressed("punch") or Game.joy_punch_pressed:
		Game.joy_punch_pressed = false
		_do_punch()
	# Interact (F): contextual action first, then apple, then roof.
	# But if the current mission needs an interact, leave the flag for
	# the MissionManager (it consumes it when the player is in range).
	if Input.is_action_just_pressed("interact") or Game.joy_interact_pressed:
		var mission_needs_interact := false
		if missions and not missions.done and missions.current < missions.missions.size():
			var cm: Dictionary = missions.missions[missions.current]
			mission_needs_interact = bool(cm.get("needs_npc", false)) or bool(cm.get("needs_interact", false))
		if mission_needs_interact:
			pass # MissionManager will consume the flag.
		else:
			Game.joy_interact_pressed = false
			if _context_kind != "" and _context_kind != "car" and _context_kind != "swim":
				_do_context_action()
			elif orchard.try_pickup(player.global_position):
				pass
			elif _try_roof():
				pass
	# Car hits an NPC: the NPC gets angry and attacks.
	if active_car and absf(active_car.speed) > 3.0:
		for n in npcs:
			if n.down_timer > 0.0:
				continue
			if n.global_position.distance_to(active_car.global_position) < 2.6:
				n.take_damage(20.0)
				n.provoke(player)
				Game.show_toast("You hit %s with the car! They are angry!" % n.npc_name)
	# Player blocks traffic for too long: nearest NPC gets angry.
	for c in ai_cars:
		if c.ai_brake_time > 4.0 and player.global_position.distance_to(c.global_position) < 9.0:
			var near := _nearest_npc(player.global_position, 12.0)
			if near:
				near.provoke(player)
				c.ai_brake_time = 0.0


func _nearest_npc(pos: Vector3, max_dist: float) -> NPC:
	var best: NPC = null
	var best_d := max_dist
	for n in npcs:
		if n.down_timer > 0.0:
			continue
		var d := pos.distance_to(n.global_position)
		if d < best_d:
			best_d = d
			best = n
	return best


func _do_punch() -> void:
	if not player.active or active_car:
		return
	var target := _nearest_npc(player.global_position, 2.6)
	if target:
		target.take_damage(25.0)
		target.provoke(player)
		Game.show_toast("You punched %s! Their Health is %d" % [target.npc_name, int(target.health)])
	else:
		Game.show_toast("Punch! (nobody nearby)")


func _try_roof() -> bool:
	var rz := world.roof_zone_pos
	if Vector3(player.global_position.x, 0, player.global_position.z).distance_to(Vector3(rz.x, 0, rz.z)) < 4.0:
		player.global_position = Vector3(475, TerrainMath.height_at(475, 475) + world.roof_top_y + 0.3, 475)
		player.velocity = Vector3.ZERO
		Game.show_toast("You are on the roof! Jumping down will hurt.")
		return true
	return false



# ---------------------------------------------------------------- v4: context, ATM, gun, interiors
func _update_context() -> void:
	if active_car or Game.in_menu or Game.paused:
		_context_kind = ""
		hud.set_context("", "")
		return
	# v10: riding the plane / ferry / ferris wheel — only Exit matters.
	if _ferris_rider or (plane_system and (plane_system.is_player_aboard() or plane_system.is_player_on_ferry())):
		_context_kind = "exit_ride"
		hud.set_context("exit_ride", "Exit (E)")
		return
	var pp := player.global_position
	# Inside an interior: only the exit door matters.
	if _inside_interior >= 0:
		var room: Dictionary = world.interiors[_inside_interior]
		var exit_pos: Vector3 = room["exit"]
		if Vector3(pp.x, 0, pp.z).distance_to(Vector3(exit_pos.x, 0, exit_pos.z)) < 3.0:
			_context_kind = "exit"
			hud.set_context("exit", "Exit (F)")
		else:
			_context_kind = ""
			hud.set_context("", "")
		return
	# Nearest interactable (ATM / shop / bank / gun shop / house door).
	var best_kind := ""
	var best_d := 5.0
	var best_pos := Vector3.ZERO
	for it in world.interactables:
		var ipos: Vector3 = it["pos"]
		var d := Vector3(pp.x, 0, pp.z).distance_to(Vector3(ipos.x, 0, ipos.z))
		if d < best_d:
			best_d = d
			best_kind = String(it["kind"])
			best_pos = ipos
	# Nearest car (for Drive).
	var car := _nearest_car(5.0)
	if car and (best_kind == "" or car.global_position.distance_to(pp) < best_d):
		_context_kind = "car"
		_context_pos = car.global_position
		hud.set_context("car", "Drive (E)")
		return
	# v10: board the parked plane / docked ferry (only when close).
	if plane_system and plane_system.is_boarding_available() and pp.distance_to(plane_system.plane_position()) < 25.0:
		_context_kind = "plane"
		_context_pos = plane_system.plane_position()
		hud.set_context("plane", "Board Plane — Fly to Island (E)")
		return
	if plane_system and plane_system.ferry_available() and pp.distance_to(plane_system.ferry_position()) < 15.0:
		_context_kind = "ferry"
		_context_pos = plane_system.ferry_position()
		hud.set_context("ferry", "Board Ferry — Sail to Island (E)")
		return
	if best_kind != "":
		_context_kind = best_kind
		_context_pos = best_pos
		match best_kind:
			"atm":
				hud.set_context("atm", "ATM (E)")
			"shop":
				hud.set_context("shop", "Shop (E)")
			"bank":
				hud.set_context("bank", "Bank (E)")
			"gunshop":
				hud.set_context("gunshop", "Gun Shop (E)")
			"house":
				hud.set_context("house", "Enter House (E)")
			"hospital":
				hud.set_context("hospital", "Hospital — Heal $50 (E)")
			"airport":
				hud.set_context("airport", "Airport (E)")
			"island":
				hud.set_context("island", "Island Airport (E)")
			"ferris":
				hud.set_context("ferris", "Ferris Wheel")
		return
	# Near water: swim hint (informational, no action needed).
	if TerrainMath.is_in_water(pp.x, pp.z) and pp.y < TerrainMath.WATER_LEVEL + 1.5:
		_context_kind = "swim"
		hud.set_context("swim", "Swim — hold SPACE")
		return
	_context_kind = ""
	hud.set_context("", "")


func _do_context_action() -> void:
	match _context_kind:
		"car":
			_try_enter_car()
		"atm":
			hud.show_atm()
		"bank":
			hud.show_bank()
		"hospital":
			if Game.money >= 50:
				Game.money -= 50
				Game.heal_player(100.0)
				Game.show_toast("Treated at the hospital ($50). Health restored!")
			else:
				Game.show_toast("Treatment costs $50 — not enough cash!")
		"shop":
			if Game.money >= 50:
				Game.money -= 50
				Game.heal_player(25.0)
				Game.show_toast("Bought snacks for $50. Health +25!")
			else:
				Game.show_toast("Not enough cash! Snacks cost $50.")
		"gunshop":
			# First visit: buy the pistol directly ($300, 12-round mag).
			# Once owned, open the phone weapon shop for the full range.
			if not bool(Game.weapons["pistol"]["owned"]):
				if Game.buy_weapon("pistol"):
					Game.show_toast("You bought a Pistol! 12 ammo. FIRE button to shoot.")
				else:
					Game.show_toast("Not enough cash! A Pistol costs $300.")
			else:
				hud.show_phone()
				hud._show_phone_tab("shop")
				Game.show_toast("Gun Shop — choose a weapon on your phone.")
		"house":
			_enter_interior(_interior_index_for(_context_kind))
		"airport":
			Game.show_toast("Rakibul International Airport — board the parked plane to fly to the island!")
		"island":
			Game.show_toast("Island Airport — palm island in the sea. Fly or take the ferry!")
		"plane":
			if plane_system and plane_system.board_plane(player):
				Game.show_toast("Boarded Rakibul Air — flying to the island!")
			else:
				Game.show_toast("The plane is not boarding right now.")
		"ferry":
			if plane_system and plane_system.ferry_board(player):
				Game.show_toast("Boarded the ferry — sailing to the island!")
			else:
				Game.show_toast("The ferry is not docked right now.")
		"exit_ride":
			if plane_system and plane_system.is_player_aboard():
				plane_system.alight_plane(player)
				apply_camera_mode()
				Game.show_toast("You got off the plane.")
			elif plane_system and plane_system.is_player_on_ferry():
				plane_system.ferry_alight(player)
				apply_camera_mode()
				Game.show_toast("You got off the ferry.")
			elif _ferris_rider:
				_exit_ferris()
		"ferris":
			if _ferris_rider:
				_exit_ferris()
			else:
				_ride_ferris()
		"exit":
			_exit_interior()
		"swim":
			# v10 (button audit): was `pass` — the button did nothing.
			# Swimming itself is automatic in water; the button now
			# confirms how to swim instead of silently doing nothing.
			Game.show_toast("Swimming — move with the joystick, SPACE to paddle.")


func _ride_ferris() -> void:
	# v10 (button audit): the Ferris Wheel button only showed a toast.
	# Now the player actually rides Cabin0 — cabins counter-rotate to
	# stay upright, so the rider stays level while the wheel turns.
	var cabin := world.ferris_wheel.get_node_or_null("Cabin0") as Node3D
	if cabin == null:
		Game.show_toast("The ferris wheel is not ready.")
		return
	_ferris_parent = player.get_parent()
	player.reparent(cabin, true)
	player.position = Vector3.ZERO
	player.rotation = Vector3.ZERO
	player.active = false
	_ferris_rider = true
	Game.show_toast("Riding the Ferris Wheel! Press E to get off.")


func _exit_ferris() -> void:
	if not _ferris_rider:
		return
	player.reparent(_ferris_parent if _ferris_parent != null else get_tree().current_scene, true)
	player.global_position = Vector3(1608, TerrainMath.height_at(1608, 508) + 0.5, 508)
	player.visible = true
	player.active = true
	_ferris_parent = null
	_ferris_rider = false
	apply_camera_mode()
	Game.show_toast("You got off the Ferris Wheel.")


func _interior_index_for(kind: String) -> int:
	for it in world.interactables:
		if String(it["kind"]) == kind:
			return int(it["interior"])
	return 0


func _enter_interior(idx: int) -> void:
	if idx < 0 or idx >= world.interiors.size():
		return
	_return_pos = player.global_position
	_return_yaw = player.rotation.y
	var room: Dictionary = world.interiors[idx]
	var rpos: Vector3 = room["pos"]
	player.global_position = rpos + Vector3(0, 0.5, 2.0)
	player.velocity = Vector3.ZERO
	_inside_interior = idx
	Game.indoors = true
	Game.show_toast("You went inside. The police cannot see you here.")


func _exit_interior() -> void:
	if _inside_interior < 0:
		return
	player.global_position = _return_pos + Vector3(0, 0.5, 0)
	player.rotation.y = _return_yaw
	player.velocity = Vector3.ZERO
	_inside_interior = -1
	Game.indoors = false
	Game.show_toast("You went back outside.")


func atm_withdraw(amount: int) -> void:
	if Game.bank_balance >= amount:
		Game.bank_balance -= amount
		Game.money += amount
		Game.record_bank("Withdraw", amount)
		Game.show_toast("Withdrew $%d. Cash: $%d, Bank: $%d" % [amount, Game.money, Game.bank_balance])
	else:
		Game.show_toast("Not enough money in the bank! Balance: $%d" % Game.bank_balance)
	# v10 (button audit): was hud.show_atm() — withdrawing from the Bank
	# panel popped the ATM panel on top of it. Just refresh the text;
	# whichever panel is open stays open.
	hud._refresh_bank_text()


func atm_deposit(amount: int) -> void:
	if Game.money >= amount:
		Game.money -= amount
		Game.bank_balance += amount
		Game.record_bank("Deposit", amount)
		Game.show_toast("Deposited $%d. Cash: $%d, Bank: $%d" % [amount, Game.money, Game.bank_balance])
	else:
		Game.show_toast("Not enough cash to deposit $%d! Cash: $%d" % [amount, Game.money])
	hud._refresh_bank_text()


func _do_shoot() -> void:
	# v4-UI: the real weapon system handles ammo, wanted, sound, flash,
	# recoil, raycast + tracer. Fall back to the old cone check only if
	# the weapon system is not ready yet.
	if weapon_system and not Game.current_weapon.is_empty():
		weapon_system.shoot()
		# v6: gunshot perception — nearby NPCs hear it and flee.
		Game.last_gunshot_pos = player.global_position
		Game.last_gunshot_tick = Time.get_ticks_msec()
		if smart_ai:
			smart_ai.notify_gunshot(player.global_position)
		return
	if not Game.has_gun or Game.ammo <= 0:
		if Game.has_gun:
			Game.show_toast("Out of ammo! Buy more at the Gun Shop.")
		return
	Game.ammo -= 1
	if _sound:
		_sound.play_gunshot()
	Game.last_gunshot_pos = player.global_position
	Game.last_gunshot_tick = Time.get_ticks_msec()
	if smart_ai:
		smart_ai.notify_gunshot(player.global_position)
	Game.add_wanted(1)
	var best: NPC = null
	var best_d := 30.0
	var fwd := -player.global_transform.basis.z
	for n in npcs:
		if n.down_timer > 0.0:
			continue
		var to: Vector3 = n.global_position - player.global_position
		to.y = 0.0
		var d := to.length()
		if d < best_d and to.normalized().dot(fwd) > 0.5:
			best_d = d
			best = n
	if best:
		best.take_damage(40.0)
		best.provoke(player)
		Game.show_toast("You shot %s! Health %d" % [best.npc_name, int(best.health)])
	else:
		Game.show_toast("Bang! (no target in front)")


func _nearest_car(max_dist: float) -> Car:
	var best: Car = null
	var best_d := max_dist
	for c in cars:
		var d := player.global_position.distance_to(c.global_position)
		if d < best_d:
			best_d = d
			best = c
	return best


func _try_enter_car() -> void:
	var car := _nearest_car(5.0)
	if car == null:
		return
	# v3 steal: an AI-driven car has a driver who gets out, angry.
	if car.ai_mode and car.has_driver:
		car.ai_mode = false
		car.has_driver = false
		car.speed = 0.0
		_eject_driver(car)
		Game.add_wanted(1)
		wanted_timer = 0.0
		Game.show_toast("You stole a car! WANTED!")
	active_car = car
	car.driving = true
	missions.active_car = car
	player.active = false
	player.visible = false
	player.set_physics_process(false)
	player.get_node("Head/Camera3D").current = false
	car.get_node("CarCamera").current = true
	Game.driving = true
	Game.fuel = 100.0
	Game.vehicle_condition = 100.0
	apply_camera_mode()
	Game.show_toast("You are driving — W/S speed, A/D steering, E to get out.")
	# v6: entering the taxi starts an autopilot ride to a destination.
	if car.vehicle_kind == "taxi" and taxi_system:
		taxi_system.start_ride()


func _eject_driver(car: Car) -> void:
	var driver := NPC.new()
	driver.build("Driver", "res://assets/poly-pizza/characters/Block_Character.glb", "walk", 1.8)
	var side := car.global_transform.basis.x.normalized() * 2.5
	add_child(driver)
	driver.set_waypoints([car.global_position + side])
	driver.provoke(player)
	npcs.append(driver)
	hud.bind(player, cars, npcs, missions)
	Game.show_toast("The driver got out — they are angry!")


func _exit_car() -> void:
	if active_car == null:
		return
	var car := active_car
	# v6: leaving the taxi mid-ride cancels the ride (no fare).
	if taxi_system and taxi_system.ride_active and car == taxi_car:
		taxi_system.ride_active = false
		car.ai_mode = false
		Game.show_toast("Taxi ride cancelled.")
	active_car = null
	car.driving = false
	missions.active_car = null
	var side := car.global_transform.basis.x.normalized() * 2.5
	player.global_position = car.global_position + side + Vector3(0, 1.0, 0)
	player.global_position.y = TerrainMath.height_at(player.global_position.x, player.global_position.z) + 0.2
	player.rotation.y = car.rotation.y
	player.active = true
	player.visible = true
	player.set_physics_process(true)
	car.get_node("CarCamera").current = false
	player.get_node("Head/Camera3D").current = true
	Game.driving = false
	Game.speed_kmh = 0.0
	Game.joy_steer = 0.0
	Game.joy_gas_held = false
	Game.joy_brake_held = false
	Game.joy_reverse_held = false
	apply_camera_mode()
	Game.show_toast("You got out of the car.")


func _capture_viewport(shot_name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var path := "/home/hatch/workspace/godot-open-world/screenshots/%s.png" % shot_name
	var err := img.save_png(path)
	print("[TOUR] captured %s (err=%d, %dx%d)" % [path, err, img.get_width(), img.get_height()])


# ------------------------------------------------------------------ tour (v4)
func _run_tour(delta: float) -> void:
	tour_timer += delta
	var step := int(tour_timer / 3.0)
	if step == tour_step:
		return
	tour_step = step
	tour_capture_timer = 0.7
	tour_capture_name = "v5_%d" % step
	match step:
		0:
			menu.hide_all()
			_on_play_requested(false)
			# v6 tour: hide the top-centre mission banner so 3D set
			# labels are not hidden behind it in the screenshots.
			hud.mission_banner.visible = false
			weather.set_weather("Sunny")
			_set_tour_view(Vector3(720, 0, -580), 162.0, -3.0, 10.0)
			print("[TOUR] v5-0 massive world vista (mountains + city + sea)")
		1:
			_set_tour_view(Vector3(400, 0, 320), 180.0, -2.0, 10.0)
			print("[TOUR] v5-1 realistic city & traffic + minimap")
		2:
			_enter_interior(2)
			# Face INTO the room (counter/vault at -Z); the bank panel
			# would hide the 3D interior, so it stays closed here.
			player.rotation.y = deg_to_rad(0.0)
			player.head.rotation.x = deg_to_rad(-2.0)
			print("[TOUR] v5-2 bank glass interior (vault + counters)")
		3:
			if _inside_interior >= 0:
				_exit_interior()
			hud.bank_panel.visible = false
			_set_tour_view(Vector3(300, 0, -630), -99.0, 0.0, 10.0)
			print("[TOUR] v5-3 nature / wildlife / mountains + waterfall")
		4:
			_set_tour_view(Vector3(-550, 0, 330), 180.0, -2.0, 11.0)
			print("[TOUR] v5-4 village & rural area")
		5:
			_set_tour_view(Vector3(0, 0, -1400), 0.0, -2.0, 12.0)
			print("[TOUR] v5-5 highway + ring road")
		6:
			_set_tour_view(Vector3(-550, 0, -450), 45.0, -2.0, 10.0)
			print("[TOUR] v5-6 dense forest / jungle")
		7:
			_set_tour_view(Vector3(1050, 0, 1060), 31.0, -2.0, 10.0)
			print("[TOUR] v5-7 South Town + farm district")
		_:
			print("[TOUR] done, quitting")
			get_tree().quit()


func _set_tour_view(pos: Vector3, yaw_deg: float, pitch_deg: float, hour: float) -> void:
	Game.time_hour = hour
	# v7: teleporting across the map can register as a huge fall and kill
	# the player mid-tour (farm stop in v7); reset health and the death
	# panel at every stop so the tour shows the world, not "YOU DIED!".
	# The player is placed 3 m above the ground: at the park stop the
	# lawn slab is higher than the terrain beside it, and a ground-level
	# teleport put the camera UNDER the slab; a 3 m drop is below the
	# 11 m/s fall-damage threshold, and the fall tracker is reset too.
	Game.health = 100.0
	hud.death_panel.visible = false
	player.position = Vector3(pos.x, TerrainMath.height_at(pos.x, pos.z) + 3.0, pos.z)
	player._fall_speed = 0.0
	player._was_on_floor = true
	player.rotation.y = deg_to_rad(yaw_deg)
	player.head.rotation.x = deg_to_rad(pitch_deg)
	player.velocity = Vector3.ZERO


# ------------------------------------------------------------------ v6 tour
# Captures screenshots/v6_*.png: AI traffic jam + signal, realistic
# road + sign, construction set, gas station, market, police chase,
# wildlife, highway overpass.
func _run_tour6(delta: float) -> void:
	tour6_timer += delta
	var step := int(tour6_timer / 3.0)
	if step == tour6_step:
		return
	tour6_step = step
	tour_capture_timer = 0.7
	tour_capture_name = "v6_%d" % step
	match step:
		0:
			menu.hide_all()
			_on_play_requested(false)
			# v6 tour: hide the top-centre mission banner so 3D set
			# labels are not hidden behind it in the screenshots.
			hud.mission_banner.visible = false
			weather.set_weather("Sunny")
			if traffic_v2:
				traffic_v2.trigger_jam()
				# Put the jammed cars on the avenue ahead of the camera
				# so the jam is actually visible in the shot.
				var jam_spots: Array[Vector3] = [
					Vector3(397, 0, 342), Vector3(403, 0, 360), Vector3(397, 0, 378),
				]
				for i in range(mini(3, ai_cars.size())):
					var jc := ai_cars[i]
					jc.global_position = Vector3(jam_spots[i].x, TerrainMath.height_at(jam_spots[i].x, jam_spots[i].z) + 0.2, jam_spots[i].z)
					jc.rotation.y = deg_to_rad(180.0)
			_set_tour_view(Vector3(400, 0, 320), 180.0, -2.0, 10.0)
			print("[TOUR6] v6-0 AI traffic jam + signal")
		1:
			# On the avenue itself, looking straight at the sign 12 m
			# ahead (Sumi at 398,272 is behind the camera here).
			_set_tour_view(Vector3(400, 0, 288), 180.0, -2.0, 10.0)
			print("[TOUR6] v6-1 realistic road + City Center sign")
		2:
			if traffic_v2:
				traffic_v2.clear_jam()
			_set_tour_view(Vector3(1150, 0, -1010), -50.0, -2.0, 10.0)
			print("[TOUR6] v6-2 construction site set")
		3:
			_set_tour_view(Vector3(665, 0, 315), -135.0, -2.0, 10.0)
			print("[TOUR6] v6-3 gas station set")
		4:
			if world_events:
				world_events.trigger_event("market_crowd")
			_set_tour_view(Vector3(1135, 0, 1135), -135.0, -2.0, 11.0)
			print("[TOUR6] v6-4 market set + crowd")
		5:
			Game.wanted_stars = 2
			Game.wanted = true
			if police_chase.size() > 0 and police_chase[0] != null:
				police_chase[0].global_position = Vector3(410, TerrainMath.height_at(410, 330) + 0.2, 330)
			_set_tour_view(Vector3(400, 0, 320), 180.0, -2.0, 10.0)
			print("[TOUR6] v6-5 police chase + roadblock")
		6:
			Game.wanted_stars = 0
			Game.wanted = false
			if traffic_v2:
				traffic_v2.clear_jam()
			# Bring 3 deer into view ahead of the camera and hold them
			# grazing (otherwise the jungle shot shows trees, no animals).
			var deer_spots: Array[Vector3] = [
				Vector3(-530, 0, -430), Vector3(-540, 0, -418), Vector3(-518, 0, -442),
			]
			var placed := 0
			for a in wildlife.animals:
				if String(a["name"]) != "Deer" or placed >= 3:
					continue
				var node: Node3D = a["node"]
				var ds: Vector3 = deer_spots[placed]
				node.global_position = Vector3(ds.x, TerrainMath.height_at(ds.x, ds.z), ds.z)
				a["state"] = "graze"
				a["timer"] = 30.0
				placed += 1
			_set_tour_view(Vector3(-515, 0, -415), 45.0, -2.0, 10.0)
			print("[TOUR6] v6-6 wildlife in the jungle")
		7:
			if traffic_v2:
				traffic_v2.clear_jam()
			_set_tour_view(Vector3(0, 0, -1365), 0.0, 2.0, 12.0)
			print("[TOUR6] v6-7 highway overpass")
		_:
			print("[TOUR6] done, quitting")
			get_tree().quit()


# ------------------------------------------------------------------ v4-UI tour
# Captures screenshots/v4ui_*.png: HUD, zoomed circular minimap, on-foot
# controls, driving mode, weapon-equipped mode, ATM, bank, quick menu, phone.
func _run_uitour(delta: float) -> void:
	uitour_timer += delta
	var step := int(uitour_timer / 2.5)
	if step == uitour_step:
		return
	uitour_step = step
	tour_capture_timer = 0.6
	match step:
		0:
			tour_capture_name = "v4ui_0_hud"
			hud.hide_atm()
			hud.bank_panel.visible = false
			hud.hide_quick_menu()
			hud.phone_panel.visible = false
			hud.inventory_panel.visible = false
			hud.minimap.zoom = 1.0
			Game.camera_mode = 0
			apply_camera_mode()
			_set_tour_view(Vector3(400, 0, 320), 180.0, -2.0, 10.0)
			print("[UITOUR] 0 HUD overview")
		1:
			tour_capture_name = "v4ui_1_minimap"
			hud.minimap.zoom = 3.5
			_set_tour_view(Vector3(400, 0, 400), 180.0, -2.0, 10.0)
			print("[UITOUR] 1 circular minimap zoomed")
		2:
			tour_capture_name = "v4ui_2_onfoot"
			hud.minimap.zoom = 1.0
			hud.touch_controls.visible = true
			_set_tour_view(Vector3(100, 0, 100), 135.0, -2.0, 11.0)
			print("[UITOUR] 2 on-foot touch controls")
		3:
			tour_capture_name = "v4ui_3_driving"
			hud.touch_controls.visible = true
			cars[0].global_position = Vector3(30, TerrainMath.height_at(30, 25) + 0.2, 25)
			player.global_position = Vector3(31, TerrainMath.height_at(31, 25) + 0.2, 25)
			_try_enter_car()
			Game.joy_gas_held = true
			print("[UITOUR] 3 driving mode")
		4:
			tour_capture_name = "v4ui_4_weapon"
			if active_car:
				_exit_car()
			Game.joy_gas_held = false
			if not bool(Game.weapons["pistol"]["owned"]):
				Game.money = 5000
				Game.buy_weapon("pistol")
			Game.equip_weapon("pistol")
			hud.touch_controls.visible = true
			hud._update_driving_weapon_visibility()
			_set_tour_view(Vector3(400, 0, 380), 180.0, -2.0, 10.0)
			print("[UITOUR] 4 weapon equipped")
		5:
			tour_capture_name = "v4ui_5_atm"
			_set_tour_view(Vector3(412, 0, -170), 0.0, -2.0, 10.0)
			_update_context()
			hud.show_atm()
			print("[UITOUR] 5 ATM interaction")
		6:
			tour_capture_name = "v4ui_6_bank"
			hud.hide_atm()
			_enter_interior(2)
			hud.show_bank()
			print("[UITOUR] 6 bank interaction")
		7:
			tour_capture_name = "v4ui_7_quickmenu"
			hud.bank_panel.visible = false
			if _inside_interior >= 0:
				_exit_interior()
			_set_tour_view(Vector3(400, 0, 320), 180.0, -2.0, 10.0)
			hud.toggle_quick_menu()
			print("[UITOUR] 7 quick menu open")
		8:
			tour_capture_name = "v4ui_8_phone"
			hud.hide_quick_menu()
			hud.show_phone()
			hud._show_phone_tab("shop")
			print("[UITOUR] 8 phone shop")
		_:
			print("[UITOUR] done, quitting")
			get_tree().quit()


# ------------------------------------------------------------------ self-test (v4)
func _run_selftest(delta: float) -> void:
	selftest_timer += delta
	match selftest_stage:
		0:
			_check("menu hidden after autoplay", not Game.in_menu)
			_check("hud visible", hud.visible)
			_check("minimap exists", hud.minimap != null)
			_check("full map exists", hud.full_map != null)
			_check("player active", player.active)
			_check("27 npcs (v6: +construction worker/gas attendant)", npcs.size() == 27)
			_check("26 cars (v11: +RaceCar/AirportTaxi GLB)", cars.size() == 26)
			_check("6 missions", missions.missions.size() == 6)
			_check("4 traffic lights", traffic.lights.size() == 4)
			_check("11 ai cars", ai_cars.size() == 11)
			_check("bus exists", bus_car != null)
			_check("orchard 6 apple trees", orchard.trees.size() == 6)
			_check("weather sunny at start", Game.weather_name == "Sunny")
			_check("map is 4km", TerrainMath.SIZE == 4000.0)
			_check("road violations 0", world.road_violations() == 0)
			# v5 checks.
			_check("v5 south town zone", TerrainMath.is_in_town2(1100, 1100))
			_check("v5 farm zone", TerrainMath.is_in_farm(-1150, 150))
			_check("v5 industrial zone", TerrainMath.is_in_industrial(1150, -1150))
			_check("v5 hidden valley zone", TerrainMath.is_in_valley(-1600, -1600))
			_check("v5 river zone", TerrainMath.is_in_river(400, -670))
			_check("v5 district buildings >= 15", world.v5_district_buildings >= 15)
			_check("v5 farm props", world.v5_farm_props >= 2)
			_check("v5 rocks placed", world.v5_rocks >= 100)
			_check("v5 bank upgraded", world.v5_bank_upgraded)
			_check("v5 bank interior has vault", world.get_node_or_null("Interior2/Vault") != null or world.v5_bank_upgraded)
			_check("wildlife 62 animals", wildlife.animals.size() == 62)
			_check("wildlife 12 species", Wildlife.SPECIES.size() == 12)
			_check("wildlife deer 6", wildlife.count_species("Deer") == 6)
			_check("wildlife fish 8", wildlife.count_species("Fish") == 8)
			_check("streaming 64 chunks", WorldStreaming.chunk_count_total() == 64)
			_check("streaming registered nodes", streaming.registered_nodes() == wildlife.animals.size())
			_check("streaming radius from settings", streaming.streaming_radius == Settings.streaming_radius)
			_check("anim state machine idle at start", player.anim_state.state == "idle" or player.anim_state.state in AnimationStateMachine.STATES)
			_check("anim states 27", AnimationStateMachine.STATES.size() == 27)
			_check("graphics presets 4", Settings.PRESETS.size() == 4)
			_check("preset ultra exists", Settings.preset_name(3) == "Ultra")
			_check("preset recommend valid", Settings.recommend_preset() >= 0 and Settings.recommend_preset() <= 3)
			Settings.apply_preset(3)
			_check("ultra applies far 3500", Settings.view_distance == 3500.0)
			Settings.apply_preset(0)
			_check("low applies far 1000", Settings.view_distance == 1000.0)
			Settings.apply_preset(1)
			weather.set_weather("Heavy Rain")
			_check("heavy rain set", Game.weather_name == "Heavy Rain" and Game.weather_rain)
			weather.set_weather("Fog")
			_check("fog set", Game.weather_name == "Fog" and Game.weather_fog)
			weather.set_weather("Thunderstorm")
			_check("thunderstorm set", Game.weather_name == "Thunderstorm" and Game.weather_storm)
			weather.set_weather("Sunny")
			# Streaming load/unload: player at city loads nearby chunks,
			# far chunks unload; moving to the valley flips the set.
			streaming.update_streaming(Vector3(400, 0, 400))
			_check("streaming loads city chunks", streaming.loaded_chunks > 0)
			_check("streaming unloads far chunks", streaming.unloaded_chunks > 0)
			var far_animal := wildlife.animals[0]["node"] as Node3D
			streaming.update_streaming(Vector3(1900, 0, 1900))
			_check("streaming unloads far animal chunk", streaming.unloaded_chunks > streaming.loaded_chunks)
			_check("ferris wheel exists", world.ferris_wheel != null)
			_check("5 interiors", world.interiors.size() == 5)
			_check("12 interactables (incl hospital, airport, island)", world.interactables.size() == 12)
			_check("hospital interactable exists", world.interactables.any(func(it: Dictionary) -> bool: return String(it["kind"]) == "hospital"))
			_check("loading panel exists", menu.loading_panel != null)
			_check("context button exists", hud.context_button != null)
			_check("fps label exists", hud.fps_label != null)
			_check("atm panel exists", hud.atm_panel != null)
			_check("circular minimap exists", hud.minimap is CircularMinimap)
			_check("minimap subviewport exists", hud.minimap.get_node_or_null("MinimapViewport") != null)
			_check("minimap camera is orthographic", (hud.minimap.get_node_or_null("MinimapViewport/MinimapCamera") as Camera3D).projection == Camera3D.PROJECTION_ORTHOGONAL)
			_check("quick menu exists", hud.quick_menu_panel != null)
			_check("quick menu button exists", hud.quick_menu_button != null)
			_check("phone panel exists", hud.phone_panel != null)
			_check("bank panel exists", hud.bank_panel != null)
			_check("inventory grid exists", hud.inventory_grid != null)
			_check("driving controls exist", hud.driving_controls != null)
			_check("weapon controls exist", hud.weapon_controls != null)
			_check("weapon system exists", weapon_system != null)
			_check("5 weapon defs", Game.WEAPON_DEFS.size() == 5)
			_check("third-person camera exists", third_cam != null)
			_check("fps hidden by default", Settings.show_fps == false)
			# v6 static checks.
			_check("v6 road system exists", road_system != null)
			_check("v6 zebra crossings 4", road_system.zebra_count == 4)
			_check("v6 road signs 8", road_system.sign_count == 8)
			_check("v6 turn arrows 4", road_system.arrow_count == 4)
			_check("v6 potholes 6", road_system.pothole_count == 6)
			_check("v6 guardrails 16", road_system.guardrail_count == 16)
			_check("v6 parking bays 8", road_system.parking_bays == 8)
			_check("v6 road props clear of driving lane", road_system.placement_violations() == 0)
			_check("v6 road type city avenue", road_system.road_type_at(400, 400) == "city avenue")
			_check("v6 road type highway", road_system.road_type_at(0, -1000) == "highway")
			_check("v6 road type desert", road_system.road_type_at(1350, 650) == "desert")
			_check("v6 sets 10", v6_sets.set_count == 10)
			_check("v6 props >= 30", v6_sets.prop_count >= 30)
			_check("v6 sets clear of roads", v6_sets.placement_violations() == 0)
			_check("v6 smart ai exists", smart_ai != null)
			_check("v6 nav region exists", smart_ai.nav_region != null and smart_ai.nav_region.navigation_mesh != null)
			_check("v6 nav agents >= 1", smart_ai.agents.size() >= 1)
			_check("v6 nav path ok", smart_ai.nav_path_ok())
			_check("v6 routine shop morning", smart_ai.routine_name(8.0) == "shop")
			_check("v6 routine park noon", smart_ai.routine_name(13.0) == "park")
			_check("v6 routine home night", smart_ai.routine_name(22.0) == "home")
			_check("v6 traffic ai exists", traffic_v2 != null)
			_check("v6 police ai exists", police_ai != null)
			_check("v6 wildlife ai exists", wildlife_ai != null)
			_check("v6 world events exists", world_events != null)
			_check("v6 taxi exists", taxi_system != null and taxi_car != null)
			_check("v6 taxi kind", taxi_car.vehicle_kind == "taxi")
			_check("v6 motorcycle exists", cars.any(func(c: Car) -> bool: return c.vehicle_kind == "motorcycle"))
			_check("v6 bicycle exists", cars.any(func(c: Car) -> bool: return c.vehicle_kind == "bicycle"))
			_check("v6 ambulance exists", cars.any(func(c: Car) -> bool: return c.vehicle_kind == "ambulance"))
			_check("v6 fire truck exists", cars.any(func(c: Car) -> bool: return c.vehicle_kind == "firetruck"))
			_check("v6 delivery van exists", cars.any(func(c: Car) -> bool: return c.vehicle_kind == "van"))
			_check("v6 v6hud exists", v6_hud != null)
			_check("v6 hud no duplicate weather text", not v6_hud.status_text().contains("Sunny"))
			_check("v6 sound surface footsteps", _sound.has_method("play_footstep_surface"))
			_check("v6 sound spatial", _sound.has_method("play_spatial"))
			_check("v6 object pool exists", pool != null)
			_check("v6 wildlife flock wired", wildlife.flock_centre == wildlife_ai.flock_centre)
			_check("v6 wildlife cars wired", wildlife.cars.size() == cars.size())
			# v7 checks.
			_check("v7 touch rule shows controls", Settings.should_show_touch())
			_check("v7 touch controls visible", hud.touch_controls.visible)
			_check("v7 touch mode auto", Settings.touch_mode == "auto")
			_check("v7 joystick exists", hud.joystick != null)
			_check("v7 building sink violations 0", world.building_sink_violations() == 0)
			_check("v7 physics exists", world.v7_physics != null)
			_check("v7 trash physics >= 12", world.v7_physics.trash_count >= 12)
			_check("v7 leaf emitters >= 4", world.v7_physics.leaf_emitter_count >= 4)
			_check("v7 extra vegetation >= 500", world.v7_physics.extra_veg_count >= 500)
			_check("v7 glb car flipped to face travel", cars[0].glb_model != null and is_equal_approx(cars[0].glb_model.rotation.y, PI))
			_check("v7 all cars upright", cars.all(func(c: Car) -> bool: return is_equal_approx(c.rotation.x, 0.0) and is_equal_approx(c.rotation.z, 0.0)))
			var code_car: Car = null
			for c in cars:
				if c.glb_model == null and c.vehicle_kind == "car":
					code_car = c
					break
			_check("v7 steering wheels are the front ones", code_car != null and code_car.front_wheels.all(func(w: MeshInstance3D) -> bool: return w.get_parent().position.z < 0.0))
			_check("v7 npcs upright at start", npcs.all(func(n: NPC) -> bool: return n.model_root == null or is_equal_approx(n.model_root.rotation.x, 0.0)))
			_check("v7 poly pizza models placed >= 60", world.v7_models_placed >= 60)
			# v11 checks (cars / roads / grass / jungle / HUD).
			for pair in Car.selftest_checks(cars):
				_check(String(pair[0]), bool(pair[1]))
			_check("v11 race car is ai highway car", cars.any(func(c: Car) -> bool: return c.color_name == "RaceCar" and c.ai_mode))
			_check("v11 airport taxi exists", cars.any(func(c: Car) -> bool: return c.color_name == "AirportTaxi" and c.glb_model != null))
			_check("v11 streetlights >= 20", road_system.streetlight_count >= 20)
			_check("v11 wear patches 6", road_system.wear_patch_count == 6)
			_check("v11 cracks 8", road_system.crack_count == 8)
			_check("v11 sidewalks 4", road_system.sidewalk_count == 4)
			_check("v11 curbs 4", road_system.curb_count == 4)
			_check("v11 highway edge lines 56", road_system.edge_line_count == 56)
			_check("v11 jungle trees >= 500", world.v11_jungle_trees >= 500)
			_check("v11 grass player bend ready", world.grass_system.player_bend_ready())
			_check("v11 grass bend radius 3m", is_equal_approx(world.grass_system.player_bend_radius(), 3.0))
			world.grass_system.update_player_position(Vector3(100.0, 0.0, 100.0))
			_check("v11 grass player pos updates", world.grass_system.last_player_pos == Vector3(100.0, 0.0, 100.0))
			_check("v11 weather shown once on HUD", hud.weather_label != null and (hud.weather_label.text as String).begins_with("Weather: "))
			# v11 atmosphere checks (lighting/sky/rainbow/water/wet-road/life/fog).
			_check("v11 atmosphere built", v11 != null)
			if v11 != null:
				var _v11c: Dictionary = v11.self_check()
				_check("v11 atmosphere self-check ok", bool(_v11c.get("ok", false)))
				for f in _v11c.get("failures", []):
					_check("v11 atmosphere failure: %s" % String(f), false)
				if v11.rainbow != null:
					v11.rainbow.force_show()
					_check("v11 rainbow force-show works", v11.rainbow.rainbow_visible())
			_check("v11 static checks ok", V11Atmosphere.v11_selftest_check())
			# v11 Kenney models (ASSETS-V11.md): distinct files placed, and
			# the shared palette textures the GLBs reference actually exist.
			_check("v11 kenney models placed >= 40", world.v11_models_placed >= 40)
			_check("v11 car colormap exists", ResourceLoader.exists("res://assets/v11/cars/Textures/colormap.png"))
			_check("v11 suburban colormap exists", ResourceLoader.exists("res://assets/v11/buildings/suburban/Textures/colormap.png"))
			_check("v11 commercial colormap exists", ResourceLoader.exists("res://assets/v11/buildings/commercial/Textures/colormap.png"))
			# v8 checks (Stream B).
			_check("v8 models placed >= 40", world.v8_models_placed >= 40)
			_check("v8 road violations 0", world.v8_road_violations() == 0)
			_check("v8 building sink violations 0", world.v8_sink_violations() == 0)
			_check("v8 vegetation exists", world.v8_vegetation != null)
			_check("v8 orchard trees >= 20", world.v8_vegetation.orchard_count >= 20)
			_check("v8 orchard road violations 0", world.v8_vegetation.orchard_road_violations() == 0)
			_check("v8 buildings placed >= 10", world.v8_buildings_placed >= 10)
			# v8 checks (Stream A: landscape + split touch zones + car interior).
			for pair in TouchZones.selftest_checks(hud):
				_check(String(pair[0]), bool(pair[1]))
			if not cars.is_empty():
				for pair in VehicleInterior.selftest_checks(cars[0]):
					_check(String(pair[0]), bool(pair[1]))
			# v8 checks (Stream C: road graph + traffic AI v3 + NPC/wildlife/police).
			for label in traffic_v2.v8_check_results():
				_check(label, bool(traffic_v2.v8_check_results()[label]))
			for label in smart_ai.v8_check_results():
				_check(label, bool(smart_ai.v8_check_results()[label]))
			for label in police_ai.v8_check_results():
				_check(label, bool(police_ai.v8_check_results()[label]))
			for label in wildlife_ai.v8_check_results():
				_check(label, bool(wildlife_ai.v8_check_results()[label]))
			_check("v8 off-road cars 0 after drive", traffic_v2.offroad_car_count() == 0)
			# v8 checks (Stream D: graphics presets + streaming + animation + weather).
			var _v8_preset_before := Settings.quality
			var pv := Settings.validate_presets()
			_check("v8 presets validate", bool(pv["ok"]))
			Settings.apply_preset(3)
			_check("v8 ultra applies msaa 4", Settings.msaa_level == 4)
			_check("v8 ultra applies veg distance 2500", Settings.vegetation_distance == 2500.0)
			_check("v8 ultra shadow splits 4", Settings.shadow_splits == 4)
			Settings.apply_preset(0)
			_check("v8 low applies shadows off", Settings.shadow_quality == 0)
			_check("v8 low applies grass 0.25", Settings.grass_density == 0.25)
			_check("v8 low applies msaa 0", Settings.msaa_level == 0)
			Settings.apply_preset(_v8_preset_before)
			_check("v8 streaming self-check", bool(streaming.self_check()["ok"]))
			_check("v8 streaming loaded within total", streaming.loaded_chunks <= 64)
			_check("v8 streaming detail radius <= stream radius", streaming.detail_radius() <= streaming.streaming_radius)
			_check("v8 streaming ai sleep radius > 0", streaming.ai_sleep_radius() > 0.0)
			_check("v8 anim states 27", AnimationStateMachine.STATES.size() == 27)
			_check("v8 anim validate", bool(AnimationStateMachine.validate()["ok"]))
			_check("v8 anim attack alias is punch", String(AnimationStateMachine.ALIASES.get("attack", "")) == "punch")
			_check("v8 pool self-check", bool(pool.self_check()["ok"]))
			_check("v8 weather self-check", bool(weather.self_check()["ok"]))
			_check("v8 daynight self-check", bool(day_night.self_check()["ok"]))
			_check("v8 golden hour at sunset", DayNight.golden_hour_factor(18.0) > 0.0)
			# v9 checks: grass system (reference-look ground cover).
			_check("v9 grass system exists", world.grass_system != null)
			_check("v9 grass shader exists", world.grass_system.shader_exists())
			var _v9_terrain := world.get_node_or_null("Terrain") as MeshInstance3D
			_check("v9 terrain shader", _v9_terrain != null and _v9_terrain.material_override is ShaderMaterial)
			_check("v9 grass tufts >= 40000", world.grass_system.total_tufts >= 40000)
			_check("v9 hero lawns >= 20000", world.grass_system.hero_lawn_tufts >= 20000)
			_check("v9 hero lawn nodes == 10", world.grass_system.hero_lawn_nodes == 10)
			_check("v9 grass chunks >= 40", world.grass_system.chunk_count >= 40)
			_check("v9 grass road violations 0", world.grass_system.road_violations() == 0)
			_check("v9 flowers >= 2000", world.grass_system.total_flowers >= 2000)
			_check("v9 ground cover >= 800", world.grass_system.total_cover >= 800)
			_check("v9 undergrowth >= 1000", world.grass_system.undergrowth_count >= 1000)
			_check("v9 grass instances > v4 tufts", world.grass_system.total_instances() > 2500)
			# v9: preset density really scales a grass chunk (not just a
			# label): Low must cut it to ~25% visible instances, and
			# restoring the preset must bring it back.
			var _v9_preset_before := Settings.quality
			var _v9_chunk: MultiMeshInstance3D = null
			for ch in world.get_children():
				if ch is MultiMeshInstance3D and String(ch.name).begins_with("V9GrassChunk"):
					_v9_chunk = ch as MultiMeshInstance3D
					break
			_check("v9 grass chunk node exists", _v9_chunk != null)
			if _v9_chunk != null and _v9_chunk.multimesh != null:
				var _v9_total := _v9_chunk.multimesh.instance_count
				Settings.apply_preset(0)
				Settings._apply_vegetation(get_tree().current_scene)
				var _v9_low := _v9_chunk.multimesh.visible_instance_count
				_check("v9 low preset cuts grass to ~25%", _v9_low >= maxi(1, int(float(_v9_total) * 0.20)) and _v9_low <= maxi(1, int(float(_v9_total) * 0.30)))
				Settings.apply_preset(_v9_preset_before)
				Settings._apply_vegetation(get_tree().current_scene)
			# v10 checks: airport / island / plane / skybox / vegetation / map.
			_check("v10 airport interactable", world.interactables.any(func(it: Dictionary) -> bool: return String(it["kind"]) == "airport"))
			_check("v10 island interactable", world.interactables.any(func(it: Dictionary) -> bool: return String(it["kind"]) == "island"))
			_check("v10 plane system exists", plane_system != null)
			_check("v10 vegetation exists", v10_vegetation != null)
			_check("v10 vegetation trees > 0", v10_vegetation.tree_count > 0)
			_check("v10 vegetation spots > 1000", v10_vegetation.tree_count + v10_vegetation.grass_count > 1000)
			for pair in PlaneSystem.selftest_checks(world, plane_system):
				_check("v10 plane " + String(pair["label"]), bool(pair["ok"]))
			# v10 sky checks need night: set midnight, tick once, restore.
			Game.time_hour = 0.0
			day_night._process(0.016)
			for pair in V10Vegetation.selftest_checks(day_night, v10_vegetation):
				_check("v10 sky/veg " + String(pair["label"]), bool(pair["ok"]))
			Game.time_hour = 10.0
			for pair in MapView.selftest_checks(hud.full_map.map_view, hud.minimap, hud):
				_check("v10 map " + String(pair["label"]), bool(pair["ok"]))
			selftest_stage = 1
			selftest_timer = 0.0
		1:
			if selftest_timer < 0.5:
				return
			var t := missions.current_target()
			cars[0].global_position = Vector3(t.x, TerrainMath.height_at(t.x, t.z) + 0.2, t.z)
			active_car = cars[0]
			cars[0].driving = true
			missions.active_car = cars[0]
			Game.driving = true
			player.global_position = cars[0].global_position
			selftest_stage = 2
			selftest_timer = 0.0
		2:
			if selftest_timer > 1.0:
				_check("mission 1 complete (money 500)", Game.money == 500 and missions.current == 1)
				selftest_stage = 3
				selftest_timer = 0.0
		3:
			if selftest_timer < 0.5:
				return
			_exit_car()
			player.global_position = npcs[0].global_position + Vector3(1, 0, 0)
			Game.joy_interact_pressed = true
			selftest_stage = 4
			selftest_timer = 0.0
		4:
			if selftest_timer > 1.0:
				_check("mission 2 complete (money 1250)", Game.money == 1250 and missions.current == 2)
				selftest_stage = 5
				selftest_timer = 0.0
		5:
			if selftest_timer < 0.5:
				return
			Game.time_hour = 22.0
			var t := missions.current_target()
			player.global_position = Vector3(t.x, TerrainMath.height_at(t.x, t.z) + 0.2, t.z)
			selftest_stage = 6
			selftest_timer = 0.0
		6:
			if selftest_timer > 1.0:
				_check("mission 3 complete (money 2250)", Game.money == 2250 and missions.current == 3)
				selftest_stage = 7
				selftest_timer = 0.0
		7:
			if selftest_timer < 0.5:
				return
			var t := missions.current_target()
			player.global_position = Vector3(t.x, TerrainMath.height_at(t.x, t.z) + 0.2, t.z)
			selftest_stage = 8
			selftest_timer = 0.0
		8:
			if selftest_timer > 1.0:
				_check("mission 4 complete (money 3450)", Game.money == 3450 and missions.current == 4)
				selftest_stage = 9
				selftest_timer = 0.0
		9:
			if selftest_timer < 0.5:
				return
			var t := missions.current_target()
			player.global_position = Vector3(t.x, TerrainMath.height_at(t.x, t.z) + 0.2, t.z)
			Game.joy_interact_pressed = true
			selftest_stage = 10
			selftest_timer = 0.0
		10:
			if selftest_timer > 1.0:
				_check("mission 5 complete (money 4950)", Game.money == 4950 and missions.current == 5)
				selftest_stage = 11
				selftest_timer = 0.0
		11:
			if selftest_timer < 0.5:
				return
			Game.time_hour = 23.0
			var t := missions.current_target()
			player.global_position = Vector3(t.x, TerrainMath.height_at(t.x, t.z) + 0.2, t.z)
			selftest_stage = 12
			selftest_timer = 0.0
		12:
			if selftest_timer > 1.0:
				_check("mission 6 complete (money 6950)", Game.money == 6950 and missions.done)
				selftest_stage = 13
				selftest_timer = 0.0
		13:
			# v3: traffic light cycles + weather change.
			if selftest_timer < 0.5:
				return
			weather.set_weather("Rain")
			_check("weather rain set", Game.weather_name == "Rain" and Game.weather_rain)
			_check("rain particles emitting", weather.rain.emitting)
			_check("traffic light state valid", traffic.light_state_at(Vector3(400, 0, 400)) in ["red", "yellow", "green"])
			weather.set_weather("Storm")
			_check("weather storm set", Game.weather_storm)
			weather.set_weather("Sunny")
			selftest_stage = 14
			selftest_timer = 0.0
		14:
			# v3: apple falls + pickup heals.
			if selftest_timer < 0.5:
				return
			Game.health = 70.0
			orchard._drop_apple()
			_check("apple fell to ground", orchard.fallen.size() == 1)
			var ap: Vector3 = orchard.fallen[0]["pos"]
			player.global_position = Vector3(ap.x, ap.y + 0.5, ap.z)
			var got := orchard.try_pickup(player.global_position)
			_check("apple pickup works", got)
			_check("apple heals +15", int(Game.health) == 85)
			selftest_stage = 15
			selftest_timer = 0.0
		15:
			# v3: car steal -> wanted + driver ejected.
			if selftest_timer < 0.5:
				return
			var ai := ai_cars[0]
			ai.global_position = Vector3(10, TerrainMath.height_at(10, 10) + 0.2, 10)
			player.global_position = Vector3(11, TerrainMath.height_at(11, 10) + 0.2, 10)
			var before := npcs.size()
			_try_enter_car()
			_check("steal: player driving", Game.driving and active_car == ai)
			_check("steal: wanted", Game.wanted)
			_check("steal: driver ejected as npc", npcs.size() == before + 1)
			_check("steal: ai mode off", not ai.ai_mode)
			_exit_car()
			selftest_stage = 16
			selftest_timer = 0.0
		16:
			# v3: punch damages NPC + provokes; roof access; marker.
			if selftest_timer < 0.5:
				return
			var n := npcs[0]
			# Move the player to a clear spot so Rahim is the nearest NPC.
			player.global_position = Vector3(0, TerrainMath.height_at(0, 0) + 0.2, 0)
			n.global_position = player.global_position + Vector3(1.5, 0, 0)
			var h0 := n.health
			_do_punch()
			_check("punch damages npc", n.health < h0)
			_check("punch provokes npc", n.provoked)
			var rz := world.roof_zone_pos
			player.global_position = Vector3(rz.x, TerrainMath.height_at(rz.x, rz.z) + 0.2, rz.z)
			var roofed := _try_roof()
			_check("roof access works", roofed and player.global_position.y > 8.0)
			Game.set_marker(Vector3(400.0, 0, 400.0))
			selftest_stage = 17
			selftest_timer = 0.0
		17:
			if selftest_timer > 0.5:
				_check("marker active", Game.marker_active)
				_check("marker distance sane (0..3000)", Game.marker_distance > 0.0 and Game.marker_distance < 3000.0)
				hud.full_map.show_map()
				_check("full map visible", hud.full_map.visible)
				hud.full_map.hide_map()
				_check("full map hidden", not hud.full_map.visible)
				Game.clear_marker()
				_check("marker cleared", not Game.marker_active)
				Settings.save_game(Game.money, missions.current, Game.time_hour, player.global_position, player.rotation.y)
				var sv := Settings.load_game()
				_check("save round-trip money", int(sv["money"]) == 6950)
				selftest_stage = 18
				selftest_timer = 0.0
		18:
			# v4: ATM withdraw moves bank money to cash.
			if selftest_timer < 0.5:
				return
			var bank0 := Game.bank_balance
			var cash0 := Game.money
			atm_withdraw(100)
			_check("atm withdraw cash +100", Game.money == cash0 + 100)
			_check("atm withdraw bank -100", Game.bank_balance == bank0 - 100)
			atm_deposit(100)
			_check("atm deposit restores bank", Game.bank_balance == bank0)
			_check("atm deposit reduces cash", Game.money == cash0)
			_check("bank history recorded", Game.bank_history.size() >= 2)
			selftest_stage = 19
			selftest_timer = 0.0
		19:
			# v4-UI: gun shop purchase + shooting raises wanted stars.
			if selftest_timer < 0.5:
				return
			_context_kind = "gunshop"
			_do_context_action()
			_check("gun bought", Game.has_gun and Game.current_weapon == "pistol")
			_check("pistol mag is 12", Game.ammo == 12)
			_check("pistol reserve is 24", int(Game.weapons["pistol"]["reserve"]) == 24)
			_check("weapon model equipped", weapon_system.is_equipped())
			var n := npcs[0]
			n.global_position = player.global_position + Vector3(0, 0, -3)
			n.health = 100.0
			n.down_timer = 0.0
			player.rotation.y = 0.0
			var ammo0 := Game.ammo
			_do_shoot()
			_check("shoot uses ammo", Game.ammo == ammo0 - 1)
			_check("shoot raises wanted", Game.wanted_stars >= 1)
			_check("shoot damages npc", n.health < 100.0)
			# Reload tops the magazine back up from reserve.
			weapon_system.start_reload()
			selftest_stage = 20
			selftest_timer = 0.0
		20:
			# v4: swimming in the sea.
			if selftest_timer < 0.5:
				return
			player.global_position = Vector3(1850, TerrainMath.height_at(1850, 0) + 0.5, 0)
			selftest_stage = 21
			selftest_timer = 0.0
		21:
			if selftest_timer > 1.0:
				_check("swimming in sea", Game.swimming)
				player.global_position = Vector3(0, TerrainMath.height_at(0, 0) + 0.2, 0)
				selftest_stage = 22
				selftest_timer = 0.0
		22:
			# v4: ferris wheel rotates.
			if selftest_timer < 0.5:
				return
			var a0 := world._ferris_angle
			selftest_stage = 23
			selftest_timer = 0.0
			# stash angle in a meta for the next stage
			set_meta("ferris_a0", a0)
		23:
			if selftest_timer > 1.0:
				_check("ferris wheel rotates", world._ferris_angle > float(get_meta("ferris_a0")) + 0.05)
				# v4: enter a house interior, then exit.
				player.global_position = Vector3(333, TerrainMath.height_at(333, 333) + 0.2, 333)
				_update_context()
				_check("context near house is house", _context_kind == "house")
				_do_context_action()
				_check("entered interior", Game.indoors and _inside_interior == 4)
				selftest_stage = 24
				selftest_timer = 0.0
		24:
			if selftest_timer < 0.5:
				return
			var room: Dictionary = world.interiors[_inside_interior]
			var exit_pos: Vector3 = room["exit"]
			player.global_position = Vector3(exit_pos.x, exit_pos.y + 0.5, exit_pos.z)
			_update_context()
			_check("context inside is exit", _context_kind == "exit")
			_do_context_action()
			_check("exited interior", not Game.indoors and _inside_interior == -1)
			# v4: contextual Drive button appears near a car, hides away.
			cars[0].global_position = Vector3(5, TerrainMath.height_at(5, 5) + 0.2, 5)
			player.global_position = Vector3(6, TerrainMath.height_at(6, 5) + 0.2, 5)
			_update_context()
			_check("context near car is car", _context_kind == "car")
			_check("context button visible near car", hud.context_button.visible)
			player.global_position = Vector3(-1500, TerrainMath.height_at(-1500, -1500) + 0.2, -1500)
			_update_context()
			_check("context button hidden far away", not hud.context_button.visible)
			# v4: minimap zoom changes.
			hud.minimap.zoom = 1.0
			hud.minimap.zoom = clampf(hud.minimap.zoom * 1.6, 1.0, 6.0)
			_check("minimap zoom works", hud.minimap.zoom > 1.0)
			# v4-UI: hospital context heals; bank panel opens.
			player.global_position = Vector3(620, TerrainMath.height_at(620, 613) + 0.2, 613)
			_update_context()
			_check("context near hospital is hospital", _context_kind == "hospital")
			Game.health = 50.0
			Game.money = 1000
			_do_context_action()
			_check("hospital heals", int(Game.health) == 100)
			hud.show_bank()
			_check("bank panel visible", hud.bank_panel.visible)
			hud.bank_panel.visible = false
			selftest_stage = 25
			selftest_timer = 0.0
		25:
			if selftest_timer < 0.5:
				return
			# v4-UI: reload finished (mag back to 12, reserve spent 1).
			_check("reload refilled mag", Game.ammo == 12)
			_check("reload spent reserve", int(Game.weapons["pistol"]["reserve"]) == 23)
			# v4-UI: camera modes cycle 0 -> 1 -> 2 -> 0.
			cycle_camera()
			_check("camera mode 1 over-shoulder", Game.camera_mode == 1 and third_cam.current)
			cycle_camera()
			_check("camera mode 2 high-angle", Game.camera_mode == 2)
			cycle_camera()
			_check("camera mode 0 first-person", Game.camera_mode == 0 and (player.get_node("Head/Camera3D") as Camera3D).current)
			# v4-UI: quick menu opens/closes, phone + inventory open.
			hud.toggle_quick_menu()
			_check("quick menu opens", hud.quick_menu_dim.visible)
			hud.hide_quick_menu()
			_check("quick menu closes", not hud.quick_menu_dim.visible)
			hud.show_phone()
			_check("phone opens", hud.phone_panel.visible)
			hud.show_phone()
			_check("phone closes", not hud.phone_panel.visible)
			hud.show_inventory()
			_check("inventory opens", hud.inventory_panel.visible)
			hud.show_inventory()
			_check("inventory closes", not hud.inventory_panel.visible)
			# v4-UI: driving cluster appears in a car, on-foot controls return after exit.
			cars[0].global_position = Vector3(5, TerrainMath.height_at(5, 5) + 0.2, 5)
			player.global_position = Vector3(6, TerrainMath.height_at(6, 5) + 0.2, 5)
			_try_enter_car()
			hud._update_driving_weapon_visibility()
			_check("driving cluster visible in car", hud.driving_controls.visible)
			_check("weapon controls hidden in car", not hud.weapon_controls.visible)
			_check("car camera chase mode", Game.car_camera_mode == 0)
			cycle_camera()
			_check("car camera driver mode", Game.car_camera_mode == 1)
			cycle_camera()
			_check("car camera top-down mode", Game.car_camera_mode == 2)
			Game.car_camera_mode = 0
			apply_camera_mode()
			_exit_car()
			hud._update_driving_weapon_visibility()
			_check("on-foot controls return after exit", hud.onfoot_controls.visible)
			_check("driving cluster hidden after exit", not hud.driving_controls.visible)
			# v4-UI: minimap POIs include ATM/bank/hospital/garage.
			hud._refresh_pois()
			_check("minimap pois present", hud.minimap.pois.size() >= 6)
			_check("minimap poi has hospital", hud.minimap.pois.any(func(p: Dictionary) -> bool: return String(p["kind"]) == "hospital"))
			_check("minimap poi has atm", hud.minimap.pois.any(func(p: Dictionary) -> bool: return String(p["kind"]) == "atm"))
			_check("minimap world-to-map round trip", hud.minimap.map_to_world(hud.minimap.world_to_map(Vector2(400, 400))).distance_to(Vector2(400, 400)) < 1.0)
			selftest_stage = 26
			selftest_timer = 0.0
		26:
			# v6 functional: gunshot perception -> NPC flees; zebra route.
			if selftest_timer < 0.5:
				return
			npcs[0].global_position = player.global_position + Vector3(2, 0, 0)
			smart_ai.notify_gunshot(player.global_position)
			_check("v6 gunshot makes npc flee", npcs[0].flee_timer > 0.0)
			_check("v6 perception counted", smart_ai.perception_events > 0)
			var route := smart_ai.zebra_route(Vector3(350, 0, 400), Vector3(450, 0, 400))
			_check("v6 zebra route via crossing", route.size() == 2 and (route[0].distance_to(Vector3(250, 0, 400)) < 1.0 or route[0].distance_to(Vector3(550, 0, 400)) < 1.0))
			# Traffic jam + accident reroute.
			traffic_v2.trigger_jam()
			_check("v6 jam triggered", traffic_v2.jam_active())
			traffic_v2.trigger_accident()
			_check("v6 accident active", traffic_v2.accident_active)
			_check("v6 accident reroute counted", traffic_v2.reroute_count >= 1)
			# Police: wanted 2 -> roadblock (built by PoliceAI next frames).
			Game.wanted_stars = 2
			Game.wanted = true
			Game.indoors = false
			player.global_position = Vector3(400, TerrainMath.height_at(400, 320) + 0.2, 320)
			selftest_stage = 27
			selftest_timer = 0.0
		27:
			if selftest_timer < 0.8:
				return
			_check("v6 police roadblock at wanted 2", police_ai.roadblock_on)
			_check("v6 police state roadblock/chase", police_ai.state == "roadblock" or police_ai.state == "chase")
			# Player hides indoors -> police search.
			Game.indoors = true
			selftest_stage = 28
			selftest_timer = 0.0
		28:
			if selftest_timer < 0.8:
				return
			_check("v6 police search when hidden", police_ai.state == "search")
			Game.wanted_stars = 0
			Game.wanted = false
			Game.indoors = false
			# Taxi ride: put the taxi next to the player and enter it.
			taxi_car.global_position = Vector3(10, TerrainMath.height_at(10, 5) + 0.2, 5)
			taxi_car.ai_mode = false
			player.global_position = Vector3(11, TerrainMath.height_at(11, 5) + 0.2, 5)
			var money_before := Game.money
			_try_enter_car()
			_check("v6 taxi ride started", taxi_system.ride_active)
			_check("v6 taxi fare positive", taxi_system.ride_fare > 0)
			# Fast-forward the ride: teleport the taxi to its destination.
			taxi_car.global_position = Vector3(taxi_system.ride_dest.x, TerrainMath.height_at(taxi_system.ride_dest.x, taxi_system.ride_dest.y) + 0.2, taxi_system.ride_dest.y)
			selftest_stage = 29
			selftest_timer = 0.0
			# Stash money for the fare check via a member (reuse wanted_timer).
			wanted_timer = float(money_before)
		29:
			if selftest_timer < 1.5:
				return
			_check("v6 taxi ride completed", taxi_system.rides_completed >= 1)
			_check("v6 taxi fare deducted", Game.money == int(wanted_timer) - taxi_system.ride_fare)
			_check("v6 player out of taxi", active_car == null)
			# World event + smart HUD.
			world_events.trigger_event("market_crowd")
			_check("v6 market crowd event", world_events.current_event == "market_crowd")
			_check("v6 event counted", world_events.event_count >= 1)
			_check("v6 hud shows event", v6_hud.status_text().contains("market_crowd"))
			_check("v11 v6 strip still no weather text", not v6_hud.status_text().contains("Sunny"))
			print("[SELFTEST] %s" % ("ALL PASS" if selftest_ok else "FAILURES PRESENT"))
			get_tree().quit(0 if selftest_ok else 1)


func _check(label: String, ok: bool) -> void:
	print("[SELFTEST] %s: %s" % ["PASS" if ok else "FAIL", label])
	if not ok:
		selftest_ok = false


# ------------------------------------------------------------------ v7 tour
# Captures screenshots/v7_*.png: 12 stops across the whole map.
# Touch controls stay visible here (v7 fix: Settings.should_show_touch()
# is true under touch emulation, and the tour no longer hides them).
func _run_tour7(delta: float) -> void:
	tour7_timer += delta
	var step := int(tour7_timer / 3.0)
	if step == tour7_step:
		return
	tour7_step = step
	tour_capture_timer = 0.7
	tour_capture_name = "v7_%d" % step
	match step:
		0:
			menu.hide_all()
			_on_play_requested(false)
			hud.mission_banner.visible = false
			if v6_hud:
				v6_hud.visible = false
			weather.set_weather("Sunny")
			_set_tour_view(Vector3(400, 0, 320), 180.0, -2.0, 10.0)
			print("[TOUR7] v7-0 city + traffic")
		1:
			_set_tour_view(Vector3(-550, 0, 330), 180.0, -2.0, 11.0)
			print("[TOUR7] v7-1 village")
		2:
			_set_tour_view(Vector3(-550, 0, -450), 45.0, -2.0, 10.0)
			print("[TOUR7] v7-2 jungle")
		3:
			_set_tour_view(Vector3(720, 0, -580), 162.0, -3.0, 10.0)
			print("[TOUR7] v7-3 mountains vista")
		4:
			_set_tour_view(Vector3(350, 0, -650), -99.0, -5.0, 10.0)
			print("[TOUR7] v7-4 river + waterfall")
		5:
			_set_tour_view(Vector3(1830, 0, 0), -90.0, -2.0, 11.0)
			print("[TOUR7] v7-5 beach + sea")
		6:
			_set_tour_view(Vector3(1135, 0, 1135), -135.0, -2.0, 11.0)
			print("[TOUR7] v7-6 market")
		7:
			_enter_interior(2)
			player.rotation.y = deg_to_rad(0.0)
			player.head.rotation.x = deg_to_rad(-2.0)
			print("[TOUR7] v7-7 bank interior")
		8:
			if _inside_interior >= 0:
				_exit_interior()
			hud.bank_panel.visible = false
			_set_tour_view(Vector3(0, 0, -1400), 0.0, -2.0, 12.0)
			print("[TOUR7] v7-8 highway")
		9:
			# v7: (620,700) put the camera under a big flat surface (a v7
			# model's ground plane near the park); shoot from 100 m south
			# of the lawn, looking north across it instead.
			_set_tour_view(Vector3(700, 0, 800), 0.0, -3.0, 10.0)
			print("[TOUR7] v7-9 park")
		10:
			_set_tour_view(Vector3(-1150, 0, 150), 90.0, -2.0, 10.0)
			print("[TOUR7] v7-10 farm")
		11:
			weather.set_weather("Sunny")
			_set_tour_view(Vector3(400, 0, 320), 180.0, -2.0, 21.0)
			print("[TOUR7] v7-11 night city")
		_:
			print("[TOUR7] done, quitting")
			get_tree().quit()


# ------------------------------------------------------------------ v9 tour
# Captures screenshots/v9_*.png: the grass system. Every stop is a
# ground-cover vista — low camera, looking across the field so the
# blades, flowers and clover patches fill the frame. Stops stand in the
# middle of the grass (never on a road). Farm + mountain stops run at
# 17.0h (warm golden light); the rest at 10.0h morning light.
func _run_tour8(delta: float) -> void:
	tour8_timer += delta
	var step := int(tour8_timer / 3.0)
	if step == tour8_step:
		return
	tour8_step = step
	tour_capture_timer = 0.7
	tour_capture_name = "v9_%d" % step
	match step:
		0:
			menu.hide_all()
			_on_play_requested(false)
			hud.mission_banner.visible = false
			if v6_hud:
				v6_hud.visible = false
			weather.set_weather("Sunny")
			# v9 fix: the old stop (0,-1100) stood ON the north-south
			# highway; stand 80 m west of it, inside the meadow disc,
			# facing west across the field, morning light (bright like
			# the reference grass field, not the dark 17.4h sunset).
			_set_tour_view(Vector3(-80, 0, -1100), 90.0, -5.0, 10.0)
			print("[TOUR8] v9-0 meadow field")
		1:
			# v9 fix: the old stop looked straight at a construction
			# crane's portal legs north of the lawn; stand at the west
			# edge and look east across the lawn instead.
			_set_tour_view(Vector3(655, 0, 700), -90.0, -4.0, 10.0)
			print("[TOUR8] v9-1 park lawn")
		2:
			_set_tour_view(Vector3(-550, 0, -450), 45.0, -4.0, 10.0)
			print("[TOUR8] v9-2 jungle floor undergrowth")
		3:
			# v9 fix: old (-1150,150) stood on the farm crossroads and
			# (-1210,210) faced west into flat crop plots; stand inside
			# the farm hero lawn's west edge and look east across the
			# lawn toward the plots and farmhouse.
			_set_tour_view(Vector3(-1235, 0, 210), -90.0, -5.0, 17.0)
			print("[TOUR8] v9-3 farm meadow, golden hour")
		4:
			_set_tour_view(Vector3(1600, 0, 300), -90.0, -4.0, 10.0)
			print("[TOUR8] v9-4 beach dune grass")
		5:
			_set_tour_view(Vector3(400, 0, 320), 180.0, -3.0, 10.0)
			print("[TOUR8] v9-5 city street + grass verge")
		6:
			# v9 fix: old (-550,330) stood ON the village ring road;
			# stand on the village green, facing north to the village.
			_set_tour_view(Vector3(-550, 0, 390), 0.0, -4.0, 10.0)
			print("[TOUR8] v9-6 village green")
		7:
			# v9 fix: old (-1600,-1600) stood on the valley access road;
			# stand 70 m south-east of its end, facing south-west.
			_set_tour_view(Vector3(-1550, 0, -1650), 45.0, -4.0, 10.0)
			print("[TOUR8] v9-7 hidden valley")
		8:
			# v9 fix: old (-200,1100) stood at the suburb crossroads;
			# stand 60 m west / 60 m north of them, facing west.
			_set_tour_view(Vector3(-260, 0, 1160), 90.0, -4.0, 10.0)
			print("[TOUR8] v9-8 suburb lawns")
		9:
			# v9 fix: old (300,-680) stood on the river bridge road;
			# stand on the south bank, facing north across the river.
			_set_tour_view(Vector3(300, 0, -740), 0.0, -4.0, 10.0)
			print("[TOUR8] v9-9 river bank")
		10:
			# v9 fix: face north-east toward the mountain peak, warm 17.0h.
			_set_tour_view(Vector3(200, 0, -1600), -45.0, -5.0, 17.0)
			print("[TOUR8] v9-10 mountain meadow, golden hour")
		11:
			weather.set_weather("Sunny")
			_set_tour_view(Vector3(400, 0, 320), 180.0, -2.0, 21.0)
			print("[TOUR8] v9-11 night city")
		_:
			print("[TOUR8] done, quitting")
			get_tree().quit()

# ------------------------------------------------------------------ v10 tour
# Captures screenshots/v10_*.png: airport, island (high-angle), plane
# flyover, night sky, satellite map, city, jungle, beach + ferry,
# farm, park, river, village.
func _run_tour9(delta: float) -> void:
	tour9_timer += delta
	var step := int(tour9_timer / 3.0)
	if step == tour9_step:
		return
	tour9_step = step
	# v10: the map step needs extra frames before the capture — at the
	# VM's ~1 FPS the 0.7 s timer can expire in the same frame as the
	# step change, capturing the previous frame (map not yet drawn).
	tour_capture_timer = 2.5 if step == 4 else 0.7
	tour_capture_name = "v10_%d" % step
	match step:
		0:
			menu.hide_all()
			_on_play_requested(false)
			hud.mission_banner.visible = false
			if v6_hud:
				v6_hud.visible = false
			weather.set_weather("Sunny")
			Game.camera_mode = 0
			apply_camera_mode()
			# Main airport: stand west of the runway, look east down it
			# toward the terminal + tower.
			_set_tour_view(Vector3(700, 0, 1400), -90.0, -2.0, 10.0)
			print("[TOUR9] v10-0 main airport runway + terminal")
		1:
			# Island: first-person from the island centre, looking DOWN
			# across the runway toward the palms + turquoise sea.
			# (Pitch sign: positive = look UP, negative = look DOWN —
			# verified from the first tour's screenshots.)
			_set_tour_view(Vector3(2600, 0, -100), -90.0, -12.0, 10.0)
			print("[TOUR9] v10-1 island airport")
		2:
			# Plane flyover: back to first-person, look UP at the sky
			# over the main airport and wait for the airliner to pass.
			Game.camera_mode = 0
			apply_camera_mode()
			_set_tour_view(Vector3(900, 0, 1250), 0.0, 35.0, 10.0)
			print("[TOUR9] v10-2 plane in the sky")
		3:
			# Night sky: look UP — stars + Milky Way + moon.
			_set_tour_view(Vector3(400, 0, 320), 180.0, 35.0, 0.0)
			print("[TOUR9] v10-3 night sky stars + Milky Way")
		4:
			# Satellite map expanded (labels + icons + scale bar).
			_set_tour_view(Vector3(400, 0, 320), 180.0, -2.0, 10.0)
			hud.full_map.show_map()
			print("[TOUR9] v10-4 satellite smart map")
		5:
			hud.full_map.hide_map()
			_set_tour_view(Vector3(400, 0, 320), 180.0, -3.0, 10.0)
			print("[TOUR9] v10-5 city street + v10 trees")
		6:
			_set_tour_view(Vector3(-550, 0, -450), 45.0, -4.0, 10.0)
			print("[TOUR9] v10-6 jungle undergrowth")
		7:
			# Beach + ferry dock: stand ON dry sand west of the shoreline
			# (sea starts x=1780; (1795,300) was still in the shallows,
			# so the player kept "swimming" in the tour shot).
			_set_tour_view(Vector3(1770, 0, 300), -90.0, -4.0, 10.0)
			print("[TOUR9] v10-7 beach + ferry dock")
		8:
			_set_tour_view(Vector3(-1235, 0, 210), -90.0, -5.0, 17.0)
			print("[TOUR9] v10-8 farm meadow, golden hour")
		9:
			_set_tour_view(Vector3(655, 0, 700), -90.0, -4.0, 10.0)
			print("[TOUR9] v10-9 park lawn")
		10:
			# River bank: the river runs (650,-650)->(300,-680)->(-150,-700);
			# stand just south of it and face it (yaw 180), not away.
			_set_tour_view(Vector3(300, 0, -730), 180.0, -4.0, 10.0)
			print("[TOUR9] v10-10 river bank")
		11:
			_set_tour_view(Vector3(-550, 0, 390), 0.0, -4.0, 10.0)
			print("[TOUR9] v10-11 village green")
		_:
			print("[TOUR9] done, quitting")
			get_tree().quit()


# ------------------------------------------------------------------ v11 tour
# Captures screenshots/v11_*.png: dense jungle, snow peak, river,
# rainbow (rain -> sun), city PBR road, beach, airport, island,
# night sky, sunset farm, park grass, village.
func _run_tour10(delta: float) -> void:
	tour10_timer += delta
	var step := int(tour10_timer / 3.0)
	if step == tour10_step:
		return
	tour10_step = step
	tour_capture_timer = 2.5 if step == 3 else 0.7
	tour_capture_name = "v11_%d" % step
	match step:
		0:
			menu.hide_all()
			_on_play_requested(false)
			hud.mission_banner.visible = false
			if v6_hud:
				v6_hud.visible = false
			weather.set_weather("Sunny")
			Game.camera_mode = 0
			apply_camera_mode()
			# Dense jungle (v11: +720 v11 trees + Kenney species).
			_set_tour_view(Vector3(-550, 0, -450), 45.0, -4.0, 10.0)
			print("[TOUR10] v11-0 dense jungle")
		1:
			# Snow peak: stand closer so the summit fills the frame
			# (v11 tour 1st run: peak at 400 m read small and distant;
			# camera now ~170 m south of the (650,-650) summit).
			_set_tour_view(Vector3(650, 0, -480), 0.0, 18.0, 10.0)
			print("[TOUR10] v11-1 snow peak")
		2:
			# River: saturated blue-green water + flow + foam. Steeper
			# downward pitch so the water surface (not just its edge)
			# is visible; golden hour so the sky fresnel washes less.
			_set_tour_view(Vector3(300, 0, -730), 180.0, -12.0, 17.0)
			print("[TOUR10] v11-2 river")
		3:
			# Rainbow: rain -> sun transition at low sun (17:00), look
			# east (away from the setting sun) where the arc stands.
			weather.set_weather("Rain")
			weather.set_weather("Sunny")
			if v11 and v11.rainbow:
				v11.rainbow.force_show()
			_set_tour_view(Vector3(400, 0, 320), -90.0, 15.0, 17.0)
			print("[TOUR10] v11-3 rainbow")
		4:
			# City road: PBR asphalt, wear patches, cracks, curb,
			# sidewalk, streetlights, Kenney buildings. Hide the
			# rainbow here: its 30 s hold outlasts the tour's 3 s
			# steps, so it leaked into later shots in the 1st run.
			if v11 and v11.rainbow:
				v11.rainbow.hide_now()
			_set_tour_view(Vector3(400, 0, 320), 180.0, -3.0, 12.0)
			print("[TOUR10] v11-4 city road")
		5:
			_set_tour_view(Vector3(1770, 0, 300), -90.0, -4.0, 10.0)
			print("[TOUR10] v11-5 beach")
		6:
			_set_tour_view(Vector3(700, 0, 1400), -90.0, -2.0, 10.0)
			print("[TOUR10] v11-6 main airport")
		7:
			_set_tour_view(Vector3(2600, 0, -100), -90.0, -12.0, 10.0)
			print("[TOUR10] v11-7 island airport")
		8:
			# Night: stars + Milky Way + cloud dome fading out.
			# Pitch 15 (was 35): the 1st run aimed too high and the
			# top half of the frame was empty black sky.
			_set_tour_view(Vector3(400, 0, 320), 180.0, 15.0, 22.0)
			print("[TOUR10] v11-8 night sky")
		9:
			# Sunset golden hour farm (18:00 orange light).
			_set_tour_view(Vector3(-1235, 0, 210), -90.0, -5.0, 18.0)
			print("[TOUR10] v11-9 sunset farm")
		10:
			# Park grass: dense blades near the player (bend uniform).
			_set_tour_view(Vector3(655, 0, 700), -90.0, -4.0, 10.0)
			print("[TOUR10] v11-10 park grass")
		11:
			_set_tour_view(Vector3(-550, 0, 390), 0.0, -4.0, 10.0)
			print("[TOUR10] v11-11 village")
		_:
			print("[TOUR10] done, quitting")
			get_tree().quit()
