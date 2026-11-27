class_name PoliceAI
extends Node3D
## v8 Police AI v3 (Stream C) — wanted-level chase (foot + car),
## roadblock, helicopter support, search when the player hides,
## surrender/arrest, siren + flashing lights. Uses the existing police
## chase cars, the traffic policeman NPC, and the world's helicopter
## alert flag.
## v8: chase cars now route on the RoadGraph (A* to the player's
## position, re-targeted every 2 s) instead of driving straight at
## the player across grass / buildings; roadblocks are placed at the
## nearest graph intersection ahead of the player, so the blockade
## actually sits ON a road; search also routes on the graph to the
## last known position. Own RoadGraph instance — no main.gd hook.

var chase_cars: Array = []
var police_npc: NPC = null
var player: Node3D = null
var world: Node3D = null
var road_graph: RoadGraph = null
var state: String = "patrol" # patrol / chase / search / roadblock / arrest
var roadblock_on: bool = false
var roadblock_nodes: Array = []
var search_timer: float = 0.0
var arrest_timer: float = 0.0
var arrest_count: int = 0
var roadblock_count: int = 0
var search_count: int = 0
var last_known_pos: Vector3 = Vector3.ZERO
# v8 counters.
var graph_chases: int = 0
var graph_searches: int = 0
var _flash_timer: float = 0.0
var _flash_on: bool = false
var _flash_mats: Array = []
var _siren_on: bool = false
var _chase_retarget: float = 0.0
var _search_retarget: float = 0.0

func build(p_chase: Array, p_police: NPC, p_player: Node3D, p_world: Node3D) -> void:
	chase_cars = p_chase
	police_npc = p_police
	player = p_player
	world = p_world
	road_graph = RoadGraph.new()
	road_graph.name = "RoadGraph"
	add_child(road_graph)
	road_graph.build()
	# Flashing light mats on each chase car (red + blue lenses).
	for car in chase_cars:
		var c := car as Car
		if c == null:
			continue
		for col in [Color(1, 0.1, 0.1), Color(0.1, 0.3, 1)]:
			var m := StandardMaterial3D.new()
			m.albedo_color = col
			m.emission_enabled = true
			m.emission = col
			m.emission_energy_multiplier = 0.2
			var lens := MeshInstance3D.new()
			var lb := BoxMesh.new()
			lb.size = Vector3(0.3, 0.12, 0.3)
			lens.mesh = lb
			lens.material_override = m
			lens.position = Vector3(-0.4 if col.r > 0.5 else 0.4, 1.9, 0.0)
			c.add_child(lens)
			_flash_mats.append(m)

## v8 self-test surface (main.gd hook: loop over this dict).
func v8_check_results() -> Dictionary:
	return {
		"v8 police road graph nodes > 0": road_graph != null and road_graph.node_count() > 0,
		"v8 police chase cars exist": chase_cars.size() >= 2,
		"v8 police roadblock method": has_method("_build_roadblock"),
	}

## v8: route a chase car to `dest` on the graph. Returns false if no
## graph path exists (caller keeps the old waypoints).
func chase_route_to(car: Car, dest: Vector3) -> bool:
	if road_graph == null or car == null:
		return false
	var path := road_graph.find_path(car.global_position, dest)
	if path.size() < 2:
		return false
	car.ai_waypoints = path
	car.ai_index = 0
	car.ai_speed = 16.0
	graph_chases += 1
	return true

func _build_roadblock(at: Vector3) -> void:
	_clear_roadblock()
	# v8: snap the blockade onto the nearest graph intersection so it
	# sits across a real road, not in a field / building.
	var spot := at
	if road_graph != null:
		spot = road_graph.nearest_intersection(at)
	spot.y = 0.0
	var bar_mat := StandardMaterial3D.new()
	bar_mat.albedo_color = Color(0.9, 0.3, 0.1)
	for off in [-3.0, 0.0, 3.0]:
		var bar := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(2.6, 1.0, 0.4)
		bar.mesh = bb
		bar.material_override = bar_mat
		bar.position = Vector3(spot.x + off, TerrainMath.height_at(spot.x + off, spot.z) + 0.6, spot.z)
		add_child(bar)
		roadblock_nodes.append(bar)
	var sign := Label3D.new()
	sign.text = "POLICE — STOP"
	sign.font_size = 96
	sign.pixel_size = 0.01
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = Vector3(spot.x, TerrainMath.height_at(spot.x, spot.z) + 2.6, spot.z)
	add_child(sign)
	roadblock_nodes.append(sign)
	roadblock_on = true
	roadblock_count += 1

func _clear_roadblock() -> void:
	for n in roadblock_nodes:
		if is_instance_valid(n):
			n.queue_free()
	roadblock_nodes.clear()
	roadblock_on = false

func _process(delta: float) -> void:
	if player == null:
		return
	var stars := Game.wanted_stars
	var wanted := Game.wanted
	# --- Flashing lights + siren while chasing ---
	var chasing := wanted and stars > 0 and not Game.indoors
	_flash_timer -= delta
	if chasing and _flash_timer <= 0.0:
		_flash_timer = 0.35
		_flash_on = not _flash_on
		for i in range(_flash_mats.size()):
			var m: StandardMaterial3D = _flash_mats[i]
			var on := (_flash_on and i % 2 == 0) or (not _flash_on and i % 2 == 1)
			m.emission_energy_multiplier = 3.0 if on else 0.2
	if not chasing:
		for m in _flash_mats:
			(m as StandardMaterial3D).emission_energy_multiplier = 0.2
	# --- State machine ---
	if wanted and stars >= 2 and not roadblock_on and not Game.indoors:
		# Roadblock at the nearest intersection ahead of the player.
		var ahead := player.global_position + (-player.global_transform.basis.z * 40.0)
		ahead.y = 0
		_build_roadblock(Vector3(ahead.x, 0, ahead.z))
		state = "roadblock"
		Game.show_toast("Police roadblock ahead!")
	elif wanted and stars < 2 and roadblock_on:
		_clear_roadblock()
	if wanted and Game.indoors:
		# Player hidden: police search the last known position.
		if state != "search":
			state = "search"
			search_timer = 8.0
			search_count += 1
			Game.show_toast("Police are searching for you...")
		search_timer -= delta
		# v8: search route on the graph (re-targeted every 2 s as the
		# last-known position is refined), not a straight line.
		_search_retarget -= delta
		if _search_retarget <= 0.0:
			_search_retarget = 2.0
			for car in chase_cars:
				var c := car as Car
				if c == null:
					continue
				if not chase_route_to(c, last_known_pos):
					c.ai_waypoints = [last_known_pos]
					c.ai_index = 0
					c.ai_speed = 8.0
			graph_searches += 1
		if search_timer <= 0.0:
			state = "patrol"
	elif wanted and not Game.indoors:
		last_known_pos = player.global_position
		state = "chase" if not roadblock_on else "roadblock"
		# v8: chase cars re-route on the graph to the player every 2 s.
		_chase_retarget -= delta
		if _chase_retarget <= 0.0:
			_chase_retarget = 2.0
			for car in chase_cars:
				var c := car as Car
				if c == null:
					continue
				chase_route_to(c, player.global_position)
		# Foot chase: the traffic policeman runs at the player when close.
		if police_npc != null and is_instance_valid(police_npc):
			var d := police_npc.global_position.distance_to(player.global_position)
			if d < 30.0 and not police_npc.provoked:
				police_npc.provoke(player)
	else:
		if state != "patrol":
			state = "patrol"
		if roadblock_on:
			_clear_roadblock()
	# Helicopter support at 3 stars (world heli alert already exists;
	# v6 also drops the heli lower via the world's flag).
	if world != null and world.has_method("set_heli_alert"):
		world.set_heli_alert(stars >= 3)
	# --- Arrest: a chase car stays within 4 m of a slow player for 3 s ---
	if chasing:
		var near := false
		for car in chase_cars:
			var c := car as Car
			if c != null and c.global_position.distance_to(player.global_position) < 4.0:
				near = true
				break
		if near and Game.speed_kmh < 5.0 and not Game.driving:
			arrest_timer += delta
			if arrest_timer > 3.0:
				arrest_timer = 0.0
				arrest_count += 1
				var fine := mini(200, Game.money)
				Game.money -= fine
				Game.wanted_stars = 0
				Game.wanted = false
				_clear_roadblock()
				state = "patrol"
				Game.show_toast("Arrested! You paid a $%d fine." % fine)
		else:
			arrest_timer = 0.0
