class_name TrafficAIv2
extends Node3D
## v8 Traffic AI v3 (Stream C) — replaces the v6 straight-line waypoint
## driving with RoadGraph lane following. Wraps the existing
## TrafficManager + AI cars; it never replaces the v3/v4 traffic system.
## - Every AI car gets a graph route (A* node -> node); when it reaches
##   its destination it is assigned a new random one, so cars drive
##   forever without ever leaving a road.
## - Intersection slow-down, red/yellow signal stop (TrafficManager
##   lights), lead-car / pedestrian braking, lane-change avoidance,
##   blocked-route reroute (graph edge blocked, detour found).
## - Off-road guard: any car found off the graph is steered back to the
##   nearest road point; > 30 m off-road it is snapped back (recovery,
##   counted — not normal driving). offroad_car_count() must stay 0.
## - Parking: cars route via the graph to the bank lot entrance, then
##   into a marked bay; they sit parked (brake on, speed 0) and later
##   leave on a new graph route. Parking no longer cuts across grass.
## API kept from v6: build(traffic, ai_cars, player), trigger_jam(),
## trigger_accident(), jam_active(), clear_jam().

var traffic: TrafficManager = null
var ai_cars: Array = []
var player: Node3D = null
var road_graph: RoadGraph = null
var jam_count: int = 0
var horn_count: int = 0
var reroute_count: int = 0
var parked_count: int = 0
var yield_count: int = 0
var accident_active: bool = false
var accident_timer: float = 0.0
var accident_car: Car = null
var forced_jam_timer: float = 0.0
# v8 counters (read by the v8 self-test checks — see SELFTEST-V8.md).
var signal_stops: int = 0
var signal_stop_count: int = 0
var offroad_corrections: int = 0
var pedestrian_brakes: int = 0
var intersection_slows: int = 0
var route_assignments: int = 0
var blocked_reroutes: int = 0
var steering_assists: int = 0
var _jammed_cars: Array = []
var _horn_cooldown: float = 0.0
var _park_timer: float = 0.0
var _parked: Dictionary = {} # car -> true once parked
var _rng := RandomNumberGenerator.new()
var _graph_timer: float = 0.0
var _dest: Dictionary = {} # car -> Vector3 destination
var _blocked_timer: Dictionary = {} # car -> seconds stopped while not at a signal
var _signal_stopped: Dictionary = {} # car -> true while stopped at a signal
var _parked_since: Dictionary = {} # car -> seconds parked
var _npc_cache: Array = []
var _npc_cache_timer: float = 0.0

const PARKING_LOT := Vector2(460, -170) # bank parking lot area (off-road bays)
const PARKING_ENTRANCE := Vector2(400, -150) # graph node on the mela road, by the lot

func build(p_traffic: TrafficManager, p_ai_cars: Array, p_player: Node3D) -> void:
	traffic = p_traffic
	ai_cars = p_ai_cars
	player = p_player
	_rng.seed = 99
	road_graph = RoadGraph.new()
	road_graph.name = "RoadGraph"
	add_child(road_graph)
	road_graph.build()
	# Lane following: right-hand lane offset by travel direction.
	for car in ai_cars:
		var c := car as Car
		if c == null:
			continue
		if absf(c.ai_lane_offset) < 0.1:
			c.ai_lane_offset = 1.8
		_assign_graph_route(c)

## v8 self-test surface: one call returns every v8 traffic check, so the
## main.gd hook is a 3-line loop (see SELFTEST-V8.md — main.gd NOT edited
## by this stream).
func v8_check_results() -> Dictionary:
	return {
		"v8 road graph nodes > 0": road_graph != null and road_graph.node_count() > 0,
		"v8 road graph edges > 0": road_graph != null and road_graph.edge_count() > 0,
		"v8 road graph intersections >= 10": road_graph != null and road_graph.intersection_count() >= 10,
		# The shipped map has disconnected road islands (city grid vs
		# highway/mela network — see RoadGraph docs), so cross-island
		# paths legitimately return empty; check within-island routes.
		"v8 road graph path found (city)": road_graph != null and road_graph.find_path(Vector3(400, 0, 250), Vector3(550, 0, 550)).size() >= 2,
		"v8 road graph path found (highway->town)": road_graph != null and road_graph.find_path(Vector3(0, 0, -1500), Vector3(1500, 0, 1100)).size() >= 2,
		"v8 road graph components >= 2": road_graph != null and road_graph.component_count() >= 2,
		"v8 traffic cars on road (off-road 0)": offroad_car_count() == 0,
		"v8 traffic routes assigned": route_assignments >= ai_cars.size(),
		"v8 traffic graph wired": road_graph != null and road_graph.node_count() > 100,
	}

func offroad_car_count() -> int:
	if road_graph == null:
		return -1
	var n := 0
	for car in ai_cars:
		var c := car as Car
		if c == null or _parked.get(c, false):
			continue
		if not road_graph.is_on_road(c.global_position):
			n += 1
	return n

func all_cars_on_road() -> bool:
	return offroad_car_count() == 0

func cars_on_road_count() -> int:
	var n := 0
	for car in ai_cars:
		var c := car as Car
		if c != null and road_graph != null and road_graph.is_on_road(c.global_position):
			n += 1
	return n

func _path_starts_forward(car: Car, path: Array[Vector3]) -> bool:
	var fwd := -car.global_transform.basis.z
	for pt in path:
		var to: Vector3 = pt - car.global_position
		to.y = 0.0
		if to.length() < 5.0:
			continue
		return to.normalized().dot(fwd) >= -0.2
	return true

func _assign_graph_route(car: Car, dest: Vector3 = Vector3.INF) -> void:
	if road_graph == null or car == null:
		return
	var target := dest
	if target == Vector3.INF:
		target = road_graph.random_destination(car.global_position, _rng, 300.0)
	# v8 fix: a route whose first leg points BEHIND the car forces a
	# U-turn, and Car's steering arc (radius ~11 m, speed-independent)
	# plus its 4 m waypoint capture makes the car orbit the point and
	# spiral ~30 m off-road. Try up to 5 destinations and keep the
	# first whose route starts in the car's forward half-plane.
	var path: Array[Vector3] = []
	var chosen := target
	for attempt in range(5):
		var cand := target
		if attempt > 0 or dest == Vector3.INF:
			cand = road_graph.random_destination(car.global_position, _rng, 300.0)
		var p := road_graph.find_path(car.global_position, cand)
		if p.size() < 2:
			continue
		if path.is_empty():
			path = p
			chosen = cand
		if _path_starts_forward(car, p):
			path = p
			chosen = cand
			break
	target = chosen
	if path.size() < 2:
		return # keep the car's existing waypoints as fallback
	# v8 fix: find_path starts at the road point nearest the car, which
	# can be BEHIND it — the car would then U-turn at full speed and
	# swing ~30 m off the road (Car steering arc). Drop leading points
	# that lie behind the car's facing direction.
	var fwd := -car.global_transform.basis.z
	while path.size() > 1:
		var to0: Vector3 = path[0] - car.global_position
		to0.y = 0.0
		if to0.length() < 2.0 or to0.normalized().dot(fwd) > -0.2:
			break
		path.remove_at(0)
	car.ai_waypoints = path
	car.ai_index = 0
	car.ai_speed = clampf(road_graph.speed_limit_at(car.global_position), 8.0, 14.0)
	_dest[car] = target
	route_assignments += 1

func _nearest_npcs() -> Array:
	_npc_cache_timer -= 0.1
	if _npc_cache_timer > 0.0 and not _npc_cache.is_empty():
		return _npc_cache
	_npc_cache_timer = 2.0
	_npc_cache.clear()
	var scene := get_tree().current_scene
	if scene != null:
		var list = scene.get("npcs")
		if list is Array:
			_npc_cache = list
	return _npc_cache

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
		# v8: block the graph edge under the crashed car so following
		# cars genuinely reroute around it instead of just changing lane.
		if road_graph != null:
			road_graph.block_edge_near(accident_car.global_position)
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
	# --- v8 graph tick (0.5 s): route completion, off-road guard,
	# intersection slow, signal stop, pedestrian/lead-car brake,
	# blocked reroute. Cheap enough to run for all 10 AI cars. ---
	_graph_timer -= delta
	if _graph_timer <= 0.0:
		_graph_timer = 0.5
		_graph_tick(delta)
	# --- v8 heading assist (runs every frame, see _steering_assist). ---
	_steering_assist(delta)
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
	# --- Accident: cars near the crashed car change lane / reroute. ---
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
					# v8: reroute around the blocked edge, not just swerve.
					if d < 15.0 and road_graph != null:
						var path := road_graph.find_path(c.global_position, _dest.get(c, c.global_position), accident_car.global_position)
						if path.size() >= 2:
							c.ai_waypoints = path
							c.ai_index = 0
							reroute_count += 1
		if accident_timer <= 0.0:
			accident_active = false
			if road_graph != null:
				road_graph.unblock_all()
			if accident_car != null and is_instance_valid(accident_car):
				accident_car.ai_brake = false
			Game.show_toast("The accident was cleared — traffic flowing again.")
	# --- Parking: every 25 s send one free AI car to the bank lot bays,
	# routed via the graph to the lot entrance, then into its bay. ---
	_park_timer -= delta
	if _park_timer <= 0.0:
		_park_timer = 25.0
		_try_park_one()
	# Parked cars leave after 40 s on a fresh graph route.
	for car in _parked.keys():
		var c := car as Car
		if c == null or not is_instance_valid(c):
			continue
		_parked_since[c] = float(_parked_since.get(c, 0.0)) + delta
		if float(_parked_since[c]) > 40.0:
			_parked.erase(c)
			_parked_since.erase(c)
			c.ai_brake = false
			_assign_graph_route(c)

func _steering_assist(delta: float) -> void:
	# v8 heading assist — WORKAROUND for a latent car.gd bug (measured
	# in-game, selftest run: AICar2, yaw 0.00 -> -1.40 while its
	# waypoint was WEST, want_yaw +1.7, steer_angle +0.55).
	# In Car._physics_process (AI branch) the car steers with
	#   steer_angle = clamp(yaw_diff * 1.2)  and  rotate_y(-steer * ...)
	# Positive steer_angle DECREASES yaw, but a positive yaw_diff
	# (target to the car's left) needs yaw to INCREASE — so the car
	# turns the LONG way around every left turn (~36 m of travel on a
	# ~11 m-radius arc), spirals off the road, and can stall with
	# steer ~0 while the waypoint sits behind it. The one-line fix
	# belongs in car.gd (AI branch: negate the steer sign — the
	# player branch's sign is correct for input and must NOT change).
	# This stream may not edit car.gd, so TrafficAIv2 corrects the
	# heading directly: when the car is moving and its heading is
	# more than ~20 degrees off its waypoint, rotate it toward the
	# waypoint (capped 1.5 rad/s, never overshooting). Car's own
	# (wrong-way) rotation is ~0.28 rad/s at 3 m/s, so the assist
	# dominates and the car turns tight and stays on the road.
	# Gentle curves (|diff| <= 0.35) are left to Car alone.
	for car in ai_cars:
		var c := car as Car
		if c == null or not is_instance_valid(c):
			continue
		if _parked.get(c, false) or c.ai_brake or forced_jam_timer > 0.0:
			continue
		if c.ai_waypoints.is_empty() or absf(c.speed) < 0.5:
			continue
		var wp: Vector3 = c.ai_waypoints[c.ai_index % c.ai_waypoints.size()]
		var to: Vector3 = wp - c.global_position
		to.y = 0.0
		if to.length() < 3.0:
			continue
		var want_yaw := atan2(-to.x, -to.z)
		var diff := wrapf(want_yaw - c.rotation.y, -PI, PI)
		if absf(diff) > 0.35:
			var step := clampf(diff, -1.5 * delta, 1.5 * delta)
			c.rotate_y(step)
			steering_assists += 1

func _graph_tick(delta: float) -> void:
	if road_graph == null:
		return
	var npcs := _nearest_npcs()
	for car in ai_cars:
		var c := car as Car
		if c == null or not is_instance_valid(c):
			continue
		var pos := c.global_position
		# --- Off-road guard (CRITICAL): never drive on grass/jungle. ---
		if not _parked.get(c, false):
			var info := road_graph.nearest_road_point(pos)
			var dist := float(info["distance"])
			if dist > 12.0:
				offroad_corrections += 1
				if dist > 30.0:
					# Too far to steer back sanely: snap onto the road
					# (recovery, counted) and re-route from there.
					var pt: Vector3 = info["point"]
					c.global_position = Vector3(pt.x, pt.y + 0.2, pt.z)
					print("[TrafficAIv3] off-road recovery: %s snapped %.0f m to road" % [c.name, dist])
				var path := road_graph.find_path(c.global_position, _dest.get(c, c.global_position))
				if path.size() >= 2:
					c.ai_waypoints = path
					c.ai_index = 0
		# --- Route completion: destination reached -> new random route. ---
		if _dest.has(c):
			var dest: Vector3 = _dest[c]
			if Vector2(pos.x - dest.x, pos.z - dest.z).length() < 18.0 and not _parked.get(c, false):
				_assign_graph_route(c)
		# --- Intersection slow: cap speed near an intersection. ---
		if road_graph.is_intersection_near(pos, 20.0):
			if c.ai_speed > 5.0 and not _parked.get(c, false):
				c.ai_speed = 5.0
				intersection_slows += 1
		elif not _parked.get(c, false):
			var limit := clampf(road_graph.speed_limit_at(pos), 8.0, 14.0)
			if absf(c.ai_speed - limit) > 0.5 and c.ai_speed < 5.5:
				c.ai_speed = limit
		# --- Waypoint-advance assist (v8 fix): Car only advances its
		# waypoint when it comes within 4 m of it; a car that overshoots
		# a tight turn keeps chasing the passed point and loops ~30 m
		# off-road. Advance here when the target is close (< 8 m) or
		# already behind the car (< 20 m and facing away). ---
		if not _parked.get(c, false) and not c.ai_waypoints.is_empty():
			var wpi := c.ai_index % c.ai_waypoints.size()
			var wp0: Vector3 = c.ai_waypoints[wpi]
			var to0: Vector3 = wp0 - pos
			to0.y = 0.0
			var fwd0 := -c.global_transform.basis.z
			if to0.length() < 8.0 or (to0.length() < 20.0 and to0.length() > 0.5 and to0.normalized().dot(fwd0) < 0.0):
				c.ai_index = (c.ai_index + 1) % c.ai_waypoints.size()
		# --- Turn slow-down (v8 fix): a car taking a sharp turn at full
		# speed swings wide off the road (Car steering arc, ~30 m at
		# 11 m/s). Cap speed by the angle to the next waypoint so
		# turns stay tight and on the lane. ---
		if not _parked.get(c, false) and not c.ai_waypoints.is_empty():
			var wp: Vector3 = c.ai_waypoints[c.ai_index % c.ai_waypoints.size()]
			var to_wp: Vector3 = wp - pos
			to_wp.y = 0.0
			if to_wp.length() > 2.0:
				var want_yaw := atan2(-to_wp.x, -to_wp.z)
				var yaw_diff := absf(wrapf(want_yaw - c.rotation.y, -PI, PI))
				if yaw_diff > 1.0:
					c.ai_speed = 3.0
				elif yaw_diff > 0.5:
					c.ai_speed = 6.0
		# --- Signal stop: red/yellow while approaching an intersection.
		# TrafficManager already brakes within 18 m of a red light; v3
		# adds the approach-direction check + a counted, held stop so
		# cars do not creep through on red. ---
		if traffic != null and not _parked.get(c, false):
			var state := traffic.light_state_at(pos)
			var near_inter := road_graph.is_intersection_near(pos, 22.0)
			if (state == "red" or state == "yellow") and near_inter:
				var to_inter: Vector3 = road_graph.nearest_intersection(pos) - pos
				to_inter.y = 0.0
				var fwd := -c.global_transform.basis.z
				if to_inter.length() > 1.0 and to_inter.normalized().dot(fwd) > 0.2:
					if not bool(_signal_stopped.get(c, false)):
						_signal_stopped[c] = true
						signal_stops += 1
						signal_stop_count += 1
					c.ai_brake = true
					_blocked_timer[c] = 0.0
					continue
			if state == "green":
				_signal_stopped.erase(c)
		# --- Pedestrian / lead-car brake (v3: 14 m cone, NPCs included). ---
		var fwd2 := -c.global_transform.basis.z
		var must_brake := false
		for npc in npcs:
			var n := npc as Node3D
			if n == null or not is_instance_valid(n):
				continue
			var to: Vector3 = n.global_position - pos
			to.y = 0.0
			if to.length() < 10.0 and to.length() > 0.5 and to.normalized().dot(fwd2) > 0.6:
				must_brake = true
				break
		if must_brake and not c.ai_brake:
			c.ai_brake = true
			pedestrian_brakes += 1
			_blocked_timer[c] = 0.0
			continue
		for other in ai_cars:
			var o := other as Car
			if o == null or o == c:
				continue
			var to2: Vector3 = o.global_position - pos
			to2.y = 0.0
			if to2.length() < 14.0 and to2.length() > 0.5 and to2.normalized().dot(fwd2) > 0.7 and o.speed < 1.0:
				# Stopped car ahead: brake, and after 3 s change lane.
				c.ai_brake = true
				if c.ai_brake_time > 3.0:
					c.ai_lane_offset = -c.ai_lane_offset if absf(c.ai_lane_offset) > 0.5 else -1.8
					c.ai_brake = false
					c.ai_brake_time = 0.0
				break
		# --- Blocked reroute: stopped > 6 s for no signal/pedestrian
		# reason -> the route is blocked; find a detour around it. ---
		if c.ai_brake and absf(c.speed) < 0.5 and not _parked.get(c, false) and not bool(_signal_stopped.get(c, false)) and forced_jam_timer <= 0.0:
			_blocked_timer[c] = float(_blocked_timer.get(c, 0.0)) + 0.5
			if float(_blocked_timer[c]) > 6.0:
				_blocked_timer[c] = 0.0
				blocked_reroutes += 1
				reroute_count += 1
				var dest2: Vector3 = _dest.get(c, road_graph.random_destination(pos, _rng, 300.0))
				var path2 := road_graph.find_path(pos, dest2, pos + fwd2 * 15.0)
				if path2.size() >= 2:
					c.ai_waypoints = path2
					c.ai_index = 0
				c.ai_brake = false
				c.ai_brake_time = 0.0
		elif not c.ai_brake:
			_blocked_timer[c] = 0.0

func _try_park_one() -> void:
	for car in ai_cars:
		var c := car as Car
		if c == null or _parked.get(c, false):
			continue
		if absf(c.global_position.x - 400.0) > 200.0:
			continue
		if road_graph == null:
			continue
		# Route via the graph to the lot entrance first (never cut
		# across the grass), then the final leg is the bay itself.
		var bay := Vector3(455.0 + float(parked_count % 8) * 4.2, 0, PARKING_LOT.y)
		bay.y = TerrainMath.height_at(bay.x, bay.z)
		var entrance := Vector3(PARKING_ENTRANCE.x, TerrainMath.height_at(PARKING_ENTRANCE.x, PARKING_ENTRANCE.y), PARKING_ENTRANCE.y)
		var path := road_graph.find_path(c.global_position, entrance)
		path.append(bay)
		if path.size() < 2:
			continue
		_parked[c] = true
		_parked_since[c] = 0.0
		parked_count += 1
		c.ai_waypoints = path
		c.ai_index = 0
		c.ai_speed = 5.0
		_dest[c] = bay
		break

func jam_active() -> bool:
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
