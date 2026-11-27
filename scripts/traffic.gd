class_name TrafficManager
extends Node3D
## v3 traffic: signal lights at 4 city intersections (red/yellow/green
## cycle), AI cars that brake for obstacles and red lights, a traffic
## policeman waving at the main intersection, and a bus that pauses at
## the bus stop. AI cars are Car instances with ai_mode=true.

const CYCLE := 16.0 # seconds per full green->yellow->red cycle

var lights: Array[Dictionary] = []
var timer: float = 0.0
var ai_cars: Array[Car] = []
var bus: Car = null
var bus_stop_pos: Vector3 = Vector3(400, 0, 268)
var bus_wait_timer: float = 0.0
var police: NPC = null


func build(ai_list: Array[Car], bus_car: Car, police_npc: NPC) -> void:
	ai_cars = ai_list
	bus = bus_car
	police = police_npc
	var spots: Array[Vector2] = [
		Vector2(400, 250), Vector2(400, 550), Vector2(250, 400), Vector2(550, 400),
	]
	for s in spots:
		lights.append(_make_light(Vector3(s.x, TerrainMath.height_at(s.x, s.y), s.y)))


func _make_light(pos: Vector3) -> Dictionary:
	var root := Node3D.new()
	root.position = pos + Vector3(6.5, 0, 6.5)
	add_child(root)
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.15, 0.15, 0.15)
	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.09
	cyl.bottom_radius = 0.11
	cyl.height = 4.2
	pole.mesh = cyl
	pole.material_override = pole_mat
	pole.position = Vector3(0, 2.1, 0)
	root.add_child(pole)
	var box_mat := StandardMaterial3D.new()
	box_mat.albedo_color = Color(0.08, 0.08, 0.08)
	var box := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.5, 1.3, 0.5)
	box.mesh = b
	box.material_override = box_mat
	box.position = Vector3(0, 4.6, 0)
	root.add_child(box)
	var mats: Array[StandardMaterial3D] = []
	var lamps: Array[MeshInstance3D] = []
	var cols: Array[Color] = [Color(1, 0.1, 0.1), Color(1, 0.8, 0.1), Color(0.1, 0.9, 0.2)]
	for i in range(3):
		var m := StandardMaterial3D.new()
		m.albedo_color = cols[i] * 0.35
		m.emission_enabled = true
		m.emission = cols[i]
		m.emission_energy_multiplier = 0.15
		mats.append(m)
		var lamp := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.16
		sp.height = 0.32
		lamp.mesh = sp
		lamp.material_override = m
		lamp.position = Vector3(0, 5.0 - float(i) * 0.4, 0.28)
		root.add_child(lamp)
		lamps.append(lamp)
	return {"root": root, "pos": pos, "mats": mats, "lamps": lamps, "state": "green"}


func light_state_at(pos: Vector3) -> String:
	# State of the nearest light within 18 m, else "green".
	var best := ""
	var best_d := 18.0
	for l in lights:
		var d := Vector3(pos.x, 0, pos.z).distance_to(Vector3((l["pos"] as Vector3).x, 0, (l["pos"] as Vector3).z))
		if d < best_d:
			best_d = d
			best = String(l["state"])
	return best if best != "" else "green"


func _process(delta: float) -> void:
	timer += delta
	var phase := fmod(timer, CYCLE)
	# First half: NS green; second half: EW green (lights alternate).
	var ns_green := phase < CYCLE * 0.5
	var yellow := (phase < 1.5) or (phase > CYCLE * 0.5 and phase < CYCLE * 0.5 + 1.5)
	for i in range(lights.size()):
		var l: Dictionary = lights[i]
		# Alternate intersections so one direction always flows.
		var green := ns_green if i % 2 == 0 else not ns_green
		var state := "green" if green else "red"
		if yellow:
			state = "yellow"
		l["state"] = state
		var mats: Array = l["mats"]
		for k in range(3):
			var want := (state == "red" and k == 0) or (state == "yellow" and k == 1) or (state == "green" and k == 2)
			(mats[k] as StandardMaterial3D).emission_energy_multiplier = 2.5 if want else 0.15
	# AI cars: brake for red lights + obstacles ahead.
	for car in ai_cars:
		if car == null:
			continue
		var brake := false
		if light_state_at(car.global_position) == "red" and car.speed > 0.5:
			brake = true
		# Obstacle ahead: player or another car within 9 m in front.
		var fwd := -car.global_transform.basis.z
		var all_cars: Array = get_tree().current_scene.cars if get_tree().current_scene.has_method("get") else []
		for other in all_cars:
			if other == car or other == null:
				continue
			var to: Vector3 = (other as Node3D).global_position - car.global_position
			to.y = 0
			if to.length() < 9.0 and to.normalized().dot(fwd) > 0.7:
				brake = true
		var pl := get_tree().current_scene.get_node_or_null("Player") as Node3D
		if pl:
			var to: Vector3 = pl.global_position - car.global_position
			to.y = 0
			if to.length() < 8.0 and to.normalized().dot(fwd) > 0.6:
				brake = true
		# Jam: if braking for a long time, shift lane (offset waypoint).
		if brake:
			car.ai_brake_time += delta
			if car.ai_brake_time > 6.0:
				car.ai_lane_offset = 3.5 if car.ai_lane_offset < 1.0 else -3.5
				car.ai_brake_time = 0.0
		else:
			car.ai_brake_time = 0.0
		car.ai_brake = brake
	# Bus pauses at the bus stop.
	if bus:
		var d := Vector3(bus.global_position.x, 0, bus.global_position.z).distance_to(Vector3(bus_stop_pos.x, 0, bus_stop_pos.z))
		if d < 6.0 and bus_wait_timer <= 0.0:
			bus_wait_timer = 5.0
			Game.show_toast("Bus stopped at the bus stop — passengers waiting")
		if bus_wait_timer > 0.0:
			bus_wait_timer -= delta
			bus.ai_brake = true
		else:
			bus.ai_brake = false
	# Policeman waves (arm sway handled in NPC via activity "police").
