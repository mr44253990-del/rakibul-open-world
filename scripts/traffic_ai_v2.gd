class_name TrafficAIv2
extends Node3D
## v6 Traffic AI v2 — lane following, yield at intersections, jam horn,
## accident reroute, parking. Wraps the existing TrafficManager + AI cars;
## it never replaces the v3/v4 traffic system.

var traffic: TrafficManager = null
var ai_cars: Array = []
var player: Node3D = null
var jam_count: int = 0
var horn_count: int = 0
var reroute_count: int = 0
var parked_count: int = 0
var yield_count: int = 0
var accident_active: bool = false
var accident_timer: float = 0.0
var accident_car: Car = null
var forced_jam_timer: float = 0.0
var _jammed_cars: Array = []
var _horn_cooldown: float = 0.0
var _park_timer: float = 0.0
var _parked: Dictionary = {} # car -> true once parked
var _rng := RandomNumberGenerator.new()

const PARKING_LOT := Vector2(460, -170) # bank parking lot area (off-road bays)

func build(p_traffic: TrafficManager, p_ai_cars: Array, p_player: Node3D) -> void:
	traffic = p_traffic
	ai_cars = p_ai_cars
	player = p_player
	_rng.seed = 99
	# Lane following: right-hand lane offset by travel direction.
	for car in ai_cars:
		var c := car as Car
		if c == null:
			continue
		# Offset is applied by Car via ai_lane_offset; set a stable
		# per-car lane (+1.8 m right side) so cars don't all centre-line.
		if absf(c.ai_lane_offset) < 0.1:
			c.ai_lane_offset = 1.8

## Force a traffic jam for the tour / self-test: several cars brake.
## Uses a forced timer because TrafficManager recomputes ai_brake
## every frame — this override runs after it (node order) and holds
## the jam for 8 s.
func trigger_jam() -> void:
	jam_count += 1
	forced_jam_timer = 8.0
	_jammed_cars.clear()
	var n := 0
	for car in ai_cars:
		var c := car as Car
		if c == null or n >= 4:
			continue
		_jammed_cars.append(c)
		# Apply immediately too (the check may run before the next
		# TrafficAIv2._process frame).
		c.ai_brake = true
		c.ai_brake_time = 5.0
		n += 1

func trigger_accident() -> void:
	if accident_active or ai_cars.is_empty():
		return
	accident_active = true
	accident_timer = 20.0
	accident_car = ai_cars[_rng.randi_range(0, ai_cars.size() - 1)] as Car
	if accident_car:
		accident_car.ai_brake = true
		accident_car.ai_brake_time = 0.0
		Game.show_toast("Accident on the road! Traffic is rerouting.")
	reroute_count += 1

func _process(delta: float) -> void:
	_horn_cooldown -= delta
	# --- Forced jam (tour / self-test): hold the jammed cars stopped. ---
	if forced_jam_timer > 0.0:
		forced_jam_timer -= delta
		for car in _jammed_cars:
			var c := car as Car
			if c != null and is_instance_valid(c):
				c.ai_brake = true
				c.ai_brake_time = 5.0
	# --- Yield at intersections: if another car is within 12 m ahead
	# near an intersection centre, brake instead of entering it. ---
	var centres: Array[Vector2] = [Vector2(400, 400), Vector2(250, 250), Vector2(550, 550), Vector2(250, 550), Vector2(550, 250)]
	for car in ai_cars:
		var c := car as Car
		if c == null or c.ai_brake:
			continue
		var near_centre := false
		for ctr in centres:
			if Vector2(c.global_position.x, c.global_position.z).distance_to(ctr) < 18.0:
				near_centre = true
				break
		if not near_centre:
			continue
		var fwd := -c.global_transform.basis.z
		for other in ai_cars:
			var o := other as Car
			if o == null or o == c:
				continue
			var to: Vector3 = o.global_position - c.global_position
			to.y = 0.0
			if to.length() < 12.0 and to.normalized().dot(fwd) > 0.5:
				c.ai_brake = true
				yield_count += 1
				break
	# --- Jam horn: a car braking > 4 s honks (cooldown-gated). ---
	for car in ai_cars:
		var c := car as Car
		if c == null:
			continue
		if c.ai_brake_time > 4.0 and _horn_cooldown <= 0.0:
			_horn_cooldown = 3.0
			horn_count += 1
			jam_count = maxi(jam_count, 1)
			Game.show_toast("Traffic jam! Cars are honking.")
	# --- Accident: cars near the crashed car change lane / skip waypoint. ---
	if accident_active:
		accident_timer -= delta
		if accident_car != null and is_instance_valid(accident_car):
			accident_car.ai_brake = true
			for car in ai_cars:
				var c := car as Car
				if c == null or c == accident_car:
					continue
				var d := c.global_position.distance_to(accident_car.global_position)
				if d < 25.0:
					c.ai_lane_offset = -3.5 if c.ai_lane_offset > 0.0 else 3.5
					c.ai_brake_time = 0.0
		if accident_timer <= 0.0:
			accident_active = false
			if accident_car != null and is_instance_valid(accident_car):
				accident_car.ai_brake = false
			Game.show_toast("The accident was cleared — traffic flowing again.")
	# --- Parking: every 25 s send one free AI car to the bank lot bays. ---
	_park_timer -= delta
	if _park_timer <= 0.0:
		_park_timer = 25.0
		for car in ai_cars:
			var c := car as Car
			if c == null or _parked.get(c, false):
				continue
			# Only park a car that is currently on the city grid.
			if absf(c.global_position.x - 400.0) > 200.0:
				continue
			_parked[c] = true
			parked_count += 1
			var bay := Vector3(PARKING_LOT.x + float(parked_count % 4) * 4.0, 0, PARKING_LOT.y)
			bay.y = TerrainMath.height_at(bay.x, bay.z)
			c.ai_waypoints = [bay]
			c.ai_index = 0
			c.ai_speed = 5.0
			break

func jam_active() -> bool:
	# A real jam = 2+ cars braking, not one car stopping at a light.
	var n := 0
	for car in ai_cars:
		var c := car as Car
		if c != null and c.ai_brake_time > 3.0:
			n += 1
	return n >= 2


## Clear a forced jam (tour shots after the jam scene).
func clear_jam() -> void:
	forced_jam_timer = 0.0
	for car in _jammed_cars:
		var c := car as Car
		if c != null and is_instance_valid(c):
			c.ai_brake = false
			c.ai_brake_time = 0.0
	_jammed_cars.clear()
