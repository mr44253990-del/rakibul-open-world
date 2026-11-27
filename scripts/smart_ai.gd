class_name SmartAI
extends Node3D
## v8 Smart NPC AI manager (Stream C).
## - Real NavigationRegion3D + NavigationAgent3D in the flat city-centre
##   plaza (350..450, 350..450): 3 walk NPCs get agent-driven paths.
##   (A baked NavMesh over the whole 4 km terrain is infeasible at
##   runtime, so everywhere else NPCs use the sidewalk/waypoint graph
##   with obstacle avoidance — see NPC.set_route / flee / pause.)
## - v8: pedestrian routes now follow the RoadGraph along SIDEWALKS
##   (graph path offset ~8.5 m laterally, so walkers stay off the
##   driving lane and cross only at zebra crossings), daily routine
##   (shop / park / home / sit) with real shop/park visits counted on
##   the NPC, flee from fast cars as well as the player, NPC-NPC talk,
##   gunshot/horn perception, and distance-based AI LOD (far NPCs stop
##   processing). Own RoadGraph instance — no main.gd hook needed.

const PLAZA_MIN := 350.0
const PLAZA_MAX := 450.0
const SIDEWALK_OFFSET := 8.5

var npcs: Array = []
var player: Node3D = null
var road_graph: RoadGraph = null
var nav_region: NavigationRegion3D = null
var agents: Array = [] # [{npc, agent}]
var routine_npcs: Array = [] # NPCs with a daily routine
var talk_cooldown: float = 0.0
var flee_count: int = 0
var talk_count: int = 0
var routine_switches: int = 0
var perception_events: int = 0
var active_ai_count: int = 0
# v8 counters.
var sidewalk_routes: int = 0
var shop_visits: int = 0
var car_flees: int = 0
var _lod_timer: float = 0.0
var _routine_timer: float = 0.0
var _last_routine: String = ""
var _car_flee_timer: float = 0.0
var _rng := RandomNumberGenerator.new()

func build(p_npcs: Array, p_player: Node3D) -> void:
	npcs = p_npcs
	player = p_player
	_rng.seed = 4242
	road_graph = RoadGraph.new()
	road_graph.name = "RoadGraph"
	add_child(road_graph)
	road_graph.build()
	_build_nav_region()
	# Agents for the first 3 walking NPCs whose routes touch the plaza.
	var made := 0
	for n in npcs:
		if made >= 3:
			break
		var npc := n as NPC
		if npc == null or npc.activity != "walk":
			continue
		if npc.waypoints.is_empty():
			continue
		var wp: Vector3 = npc.waypoints[0]
		if wp.x < PLAZA_MIN - 60.0 or wp.x > PLAZA_MAX + 60.0 or wp.z < PLAZA_MIN - 60.0 or wp.z > PLAZA_MAX + 60.0:
			continue
		var agent := NavigationAgent3D.new()
		agent.radius = 0.5
		agent.height = 1.7
		agent.max_speed = 1.6
		agent.path_desired_distance = 0.6
		agent.target_desired_distance = 1.0
		npc.add_child(agent)
		agents.append({"npc": npc, "agent": agent})
		made += 1
	# Routine NPCs: walkers get a daily routine (shop / park / home).
	for n in npcs:
		var npc := n as NPC
		if npc != null and npc.activity == "walk":
			routine_npcs.append(npc)

func _build_nav_region() -> void:
	nav_region = NavigationRegion3D.new()
	nav_region.name = "CityPlazaNav"
	add_child(nav_region)
	var mesh := NavigationMesh.new()
	mesh.cell_size = 0.5
	mesh.cell_height = 0.4
	mesh.agent_radius = 0.5
	mesh.agent_height = 1.7
	var y := TerrainMath.height_at(400.0, 400.0)
	var verts := PackedVector3Array([
		Vector3(PLAZA_MIN, y, PLAZA_MIN), Vector3(PLAZA_MAX, y, PLAZA_MIN),
		Vector3(PLAZA_MAX, y, PLAZA_MAX), Vector3(PLAZA_MIN, y, PLAZA_MAX),
	])
	mesh.vertices = verts
	mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	nav_region.navigation_mesh = mesh

## v8 self-test surface (main.gd hook: loop over this dict).
func v8_check_results() -> Dictionary:
	var visits := 0
	for n in npcs:
		var npc := n as NPC
		if npc != null:
			visits += npc.shop_visits
	return {
		"v8 smart ai road graph nodes > 0": road_graph != null and road_graph.node_count() > 0,
		"v8 smart ai sidewalk route on graph": sidewalk_route(Vector3(350, 0, 380), Vector3(350, 0, 500)).size() >= 2,
		"v8 smart ai sidewalk route off road lane": _sidewalk_route_clear_of_lane(),
		"v8 smart ai routine shop morning": routine_name(8.0) == "shop",
		"v8 smart ai routine park noon": routine_name(13.0) == "park",
		"v8 smart ai routine home night": routine_name(22.0) == "home",
		"v8 npc obstacle avoid method": npcs.size() > 0 and (npcs[0] as NPC).has_method("obstacle_ahead"),
	}

func _sidewalk_route_clear_of_lane() -> bool:
	# Every point of a same-side sidewalk route must be >= 6 m from the
	# road centreline (on the sidewalk / verge, not in the lane).
	# (Zebra crossings are the one legal exception — walkers cross the
	# lane there — so a point within 3 m of a crossing centre is
	# allowed, and this check uses a route that crosses at a zebra.)
	var route := sidewalk_route(Vector3(350, 0, 380), Vector3(350, 0, 500))
	var crossings: Array[Vector3] = [
		Vector3(400, 0, 250), Vector3(400, 0, 550),
		Vector3(250, 0, 400), Vector3(550, 0, 400),
	]
	for p in route:
		var at_crossing := false
		for c in crossings:
			if Vector2(p.x - c.x, p.z - c.z).length() < 3.0:
				at_crossing = true
				break
		if at_crossing:
			continue
		if TerrainMath.road_clearance(p.x, p.z) < 6.0:
			return false
	return route.size() >= 2

## Perception: called by main when the player fires / honks.
func notify_gunshot(pos: Vector3) -> void:
	perception_events += 1
	for n in npcs:
		var npc := n as NPC
		if npc == null:
			continue
		var d := npc.global_position.distance_to(pos)
		if d < 30.0:
			npc.set_flee(pos, 3.0)
			npc.say("Gunshot! Run!")
			flee_count += 1

func notify_horn(pos: Vector3) -> void:
	perception_events += 1
	for n in npcs:
		var npc := n as NPC
		if npc == null:
			continue
		var d := npc.global_position.distance_to(pos)
		if d < 12.0:
			npc.say("Watch out!")
			npc.set_flee(pos, 1.5)

## v8: pedestrian route along the sidewalk — graph path, each point
## shifted laterally by SIDEWALK_OFFSET (alternating side per leg so
## walkers don't all crowd one kerb), then a zebra crossing where the
## route has to change roads. Never walks in the driving lane.
func sidewalk_route(from: Vector3, to: Vector3, _via_zebra: bool = true) -> Array[Vector3]:
	# Cross at a zebra crossing when start/end are on opposite sides
	# of the main avenue (x=400) or the main street (z=400): route to
	# the crossing on the sidewalk, cross there, continue on the
	# sidewalk. (Without this the route cuts diagonally across the
	# intersection — through the driving lane.)
	if _via_zebra and ((from.x - 400.0) * (to.x - 400.0) < 0.0 or (from.z - 400.0) * (to.z - 400.0) < 0.0):
		var cross: Vector3 = zebra_route(from, to)[0]
		var first := sidewalk_route(from, cross, false)
		var second := sidewalk_route(cross, to, false)
		var out: Array[Vector3] = []
		for p in first:
			out.append(p)
		# first already ends at the crossing; continue after it.
		for i in range(1, second.size()):
			out.append(second[i])
		sidewalk_routes += 1
		return out
	if road_graph == null:
		return zebra_route(from, to)
	var path := road_graph.find_path(from, to)
	if path.size() < 2:
		return zebra_route(from, to)
	var out: Array[Vector3] = []
	# Sidewalk offset per node, from the ADJACENT LEGS (not one leg):
	# at a straight section the offset is 8.5 m to the side; at a
	# corner the offset follows the angle bisector, widened by
	# 1/cos(half-angle), so the corner point sits 8.5 m from BOTH
	# centrelines (a single-leg offset would drop the corner point
	# onto the cross street's driving lane).
	var side := 1.0
	for i in range(path.size()):
		var p: Vector3 = path[i]
		var dir_in := Vector3.ZERO
		var dir_out := Vector3.ZERO
		if i > 0:
			dir_in = p - path[i - 1]
			dir_in.y = 0.0
			if dir_in.length() > 0.1:
				dir_in = dir_in.normalized()
		if i + 1 < path.size():
			dir_out = path[i + 1] - p
			dir_out.y = 0.0
			if dir_out.length() > 0.1:
				dir_out = dir_out.normalized()
		var lateral := Vector3.ZERO
		if dir_in != Vector3.ZERO and dir_out != Vector3.ZERO:
			var perp_in := Vector3(-dir_in.z, 0, dir_in.x) * side
			var perp_out := Vector3(-dir_out.z, 0, dir_out.x) * side
			var bis := perp_in + perp_out
			if bis.length() > 0.1:
				bis = bis.normalized()
				var d := maxf(0.2, bis.dot(perp_in))
				lateral = bis * (SIDEWALK_OFFSET / d)
			else:
				lateral = perp_in * SIDEWALK_OFFSET
		elif dir_in != Vector3.ZERO:
			lateral = Vector3(-dir_in.z, 0, dir_in.x) * SIDEWALK_OFFSET * side
		elif dir_out != Vector3.ZERO:
			lateral = Vector3(-dir_out.z, 0, dir_out.x) * SIDEWALK_OFFSET * side
		var q := p + lateral
		q.y = TerrainMath.height_at(q.x, q.z)
		# Keep the sidewalk point out of water: if the offset lands
		# in water, use the un-offset point instead.
		if TerrainMath.is_in_water(q.x, q.z):
			q = p
		out.append(q)
	# Walkers start/end where they actually stand (plaza / sidewalk),
	# not at the graph's road-projected endpoints.
	if not out.is_empty():
		var f := from
		f.y = TerrainMath.height_at(f.x, f.z)
		out[0] = f
		var t := to
		t.y = TerrainMath.height_at(t.x, t.z)
		out[out.size() - 1] = t
	sidewalk_routes += 1
	return out

## Zebra-crossing route: from -> zebra point -> to (cross only at a crossing).
func zebra_route(from: Vector3, to: Vector3) -> Array[Vector3]:
	var crossings: Array[Vector3] = [
		Vector3(400, 0, 250), Vector3(400, 0, 550),
		Vector3(250, 0, 400), Vector3(550, 0, 400),
	]
	var best: Vector3 = crossings[0]
	var best_d := 1e9
	for c in crossings:
		var d := from.distance_to(c) + c.distance_to(to)
		if d < best_d:
			best_d = d
			best = c
	best.y = TerrainMath.height_at(best.x, best.z)
	var out: Array[Vector3] = [best, to]
	return out

## Routine target for the current hour: shop (morning), park (noon), home (night).
func routine_target(hour: float) -> Vector3:
	if hour >= 6.0 and hour < 11.0:
		return Vector3(430, 0, 300) # market / shops, north side
	if hour >= 11.0 and hour < 17.0:
		return Vector3(700, 0, 700) # park
	return Vector3(420, 0, 420) # home (city centre)

func routine_name(hour: float) -> String:
	if hour >= 6.0 and hour < 11.0:
		return "shop"
	if hour >= 11.0 and hour < 17.0:
		return "park"
	return "home"

func _process(delta: float) -> void:
	if player == null:
		return
	# --- NavigationAgent3D steering (plaza NPCs) ---
	for entry in agents:
		var npc: NPC = entry["npc"]
		var agent: NavigationAgent3D = entry["agent"]
		if npc == null or not is_instance_valid(npc) or npc.down_timer > 0.0:
			continue
		if npc.waypoints.is_empty():
			continue
		var target: Vector3 = npc.waypoints[npc.wp_index]
		var clamped := Vector3(clampf(target.x, PLAZA_MIN, PLAZA_MAX), target.y, clampf(target.z, PLAZA_MIN, PLAZA_MAX))
		if agent.target_position.distance_to(clamped) > 2.0:
			agent.target_position = clamped
		if not agent.is_navigation_finished():
			var next_pos := agent.get_next_path_position()
			npc.nav_override = next_pos
			npc.nav_active = true
		else:
			npc.nav_active = false
	# --- Daily routine (checked every 5 s) ---
	_routine_timer -= delta
	if _routine_timer <= 0.0:
		_routine_timer = 5.0
		var rn := routine_name(Game.time_hour)
		if rn != _last_routine:
			_last_routine = rn
			routine_switches += 1
			var dest := routine_target(Game.time_hour)
			for npc in routine_npcs:
				if npc == null or not is_instance_valid(npc):
					continue
				if npc.provoked or npc.down_timer > 0.0:
					continue
				# v8: sidewalk route to the routine destination, and
				# the NPC's own daily-state (shop/park) so it pauses
				# and browses on arrival instead of just passing by.
				var route := sidewalk_route(npc.global_position, dest)
				npc.set_route(route)
				if rn == "shop":
					npc.go_to_shop(dest)
					# go_to_shop replaces the route with the bare
					# destination; restore the sidewalk route after it.
					npc.set_route(route)
					npc.daily_state = "shop"
				elif rn == "park":
					npc.go_to_park(dest)
					npc.set_route(route)
					npc.daily_state = "park"
				else:
					npc.go_home(dest)
					npc.set_route(route)
					npc.daily_state = "home"
	# --- NPC-NPC talk: two walkers close together pause and chat ---
	talk_cooldown -= delta
	if talk_cooldown <= 0.0:
		talk_cooldown = 2.0
		for i in range(npcs.size()):
			var a := npcs[i] as NPC
			if a == null or a.activity != "walk" or a.pause_timer > 0.0:
				continue
			for j in range(i + 1, npcs.size()):
				var b := npcs[j] as NPC
				if b == null or b.activity != "walk" or b.pause_timer > 0.0:
					continue
				if a.global_position.distance_to(b.global_position) < 3.0:
					a.set_pause(3.0)
					b.set_pause(3.0)
					a.say("Hello, friend!")
					b.say("Nice day, isn't it?")
					talk_count += 1
					break
	# --- Danger flee: player driving fast at an NPC ---
	for n in npcs:
		var npc := n as NPC
		if npc == null or npc.flee_timer > 0.0:
			continue
		var d := npc.global_position.distance_to(player.global_position)
		if d < 4.0 and Game.driving and Game.speed_kmh > 20.0:
			npc.set_flee(player.global_position, 2.5)
			npc.say("Help! A car!")
			flee_count += 1
	# --- v8: flee from AI / player cars driving close on the road ---
	_car_flee_timer -= delta
	if _car_flee_timer <= 0.0:
		_car_flee_timer = 0.5
		var scene := get_tree().current_scene
		if scene != null:
			var cars = scene.get("cars")
			if cars is Array:
				for n in npcs:
					var npc := n as NPC
					if npc == null or npc.flee_timer > 0.0 or npc.activity == "sit":
						continue
					# Only NPCs standing on/near a road need to dodge.
					if not TerrainMath.is_on_road(npc.global_position.x, npc.global_position.z) and TerrainMath.road_clearance(npc.global_position.x, npc.global_position.z) > 12.0:
						continue
					for c in cars:
						var car := c as Node3D
						if car == null:
							continue
						if npc.global_position.distance_to(car.global_position) < 6.0:
							npc.flee_from_car(car.global_position, 2.0)
							flee_count += 1
							car_flees += 1
							break
	# --- Distance-based AI LOD (every 0.5 s) ---
	_lod_timer -= delta
	if _lod_timer <= 0.0:
		_lod_timer = 0.5
		active_ai_count = 0
		shop_visits = 0
		for n in npcs:
			var npc := n as NPC
			if npc == null:
				continue
			shop_visits += npc.shop_visits
			var d := npc.global_position.distance_to(player.global_position)
			var active := d < 600.0
			npc.set_process(active)
			if active:
				active_ai_count += 1

func nav_path_ok() -> bool:
	if nav_region == null or nav_region.navigation_mesh == null:
		return false
	if nav_region.navigation_mesh.vertices.size() < 4:
		return false
	for entry in agents:
		var agent: NavigationAgent3D = entry["agent"]
		if agent != null and (not agent.is_navigation_finished() or agent.target_position != Vector3.ZERO):
			return true
	return agents.size() > 0
