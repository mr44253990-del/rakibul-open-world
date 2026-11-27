class_name SmartAI
extends Node3D
## v6 Smart NPC AI manager.
## - Real NavigationRegion3D + NavigationAgent3D in the flat city-centre
##   plaza (350..450, 350..450): 3 walk NPCs get agent-driven paths.
##   (A baked NavMesh over the whole 4 km terrain is infeasible at
##   runtime, so everywhere else NPCs use the sidewalk/waypoint graph
##   with obstacle avoidance — see NPC.set_route / flee / pause.)
## - Daily routine from the game clock, shop visits, NPC-NPC talk,
##   flee from danger, react to gunshots/horns (perception), and
##   distance-based AI LOD (far NPCs stop processing).

const PLAZA_MIN := 350.0
const PLAZA_MAX := 450.0

var npcs: Array = []
var player: Node3D = null
var nav_region: NavigationRegion3D = null
var agents: Array = [] # [{npc, agent}]
var routine_npcs: Array = [] # NPCs with a daily routine
var talk_cooldown: float = 0.0
var flee_count: int = 0
var talk_count: int = 0
var routine_switches: int = 0
var perception_events: int = 0
var active_ai_count: int = 0
var _lod_timer: float = 0.0
var _routine_timer: float = 0.0
var _last_routine: String = ""
var _rng := RandomNumberGenerator.new()

func build(p_npcs: Array, p_player: Node3D) -> void:
	npcs = p_npcs
	player = p_player
	_rng.seed = 4242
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
			# Step aside from the road.
			npc.set_flee(pos, 1.5)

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
			# Only re-route NPCs that are currently walking and idle-ish:
			# give them a zebra-routed path to the routine destination,
			# then back to their home waypoint loop afterwards is handled
			# by NPC (route ends, normal waypoints resume).
			for npc in routine_npcs:
				if npc == null or not is_instance_valid(npc):
					continue
				if npc.provoked or npc.down_timer > 0.0:
					continue
				var route := zebra_route(npc.global_position, dest)
				npc.set_route(route)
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
	# --- Distance-based AI LOD (every 0.5 s) ---
	_lod_timer -= delta
	if _lod_timer <= 0.0:
		_lod_timer = 0.5
		active_ai_count = 0
		for n in npcs:
			var npc := n as NPC
			if npc == null:
				continue
			var d := npc.global_position.distance_to(player.global_position)
			var active := d < 600.0
			npc.set_process(active)
			if active:
				active_ai_count += 1

func nav_path_ok() -> bool:
	# At least one agent has a computed (non-finished / reachable) path,
	# or the region exists with a valid polygon.
	if nav_region == null or nav_region.navigation_mesh == null:
		return false
	if nav_region.navigation_mesh.vertices.size() < 4:
		return false
	for entry in agents:
		var agent: NavigationAgent3D = entry["agent"]
		if agent != null and (not agent.is_navigation_finished() or agent.target_position != Vector3.ZERO):
			return true
	return agents.size() > 0
