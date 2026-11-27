class_name WildlifeAI
extends Node3D
## v6 Wildlife AI v2 — herd/group movement, drinking at water, bird
## flock with a shared centre, flee from cars as well as the player.
## Works with the existing Wildlife node: it sets group targets and
## flock centres that Wildlife._process reads (patched in v6).

var wildlife: Wildlife = null
var player: Node3D = null
var cars: Array = []
var flock_centre: Vector2 = Vector2(-550, -450)
var herd_targets: Dictionary = {} # species -> Vector3 target
var drink_count: int = 0
var flee_car_count: int = 0
var _timer: float = 0.0
var _rng := RandomNumberGenerator.new()

func build(p_wildlife: Wildlife, p_player: Node3D, p_cars: Array) -> void:
	wildlife = p_wildlife
	player = p_player
	cars = p_cars
	_rng.seed = 777
	wildlife.flock_centre = flock_centre
	# Herd targets per grazing species.
	for sp in ["Deer", "Boar", "Goat", "Sheep", "Cow"]:
		herd_targets[sp] = _herd_home(sp)

func _herd_home(species: String) -> Vector3:
	for a in wildlife.animals:
		if String(a["name"]) == species:
			var h: Vector2 = a["home"]
			return Vector3(h.x, TerrainMath.height_at(h.x, h.y), h.y)
	return Vector3(-550, 0, -450)

func _process(delta: float) -> void:
	if wildlife == null or player == null:
		return
	_timer -= delta
	# Bird flock centre drifts slowly over the jungle.
	flock_centre += Vector2(sin(Time.get_ticks_msec() / 9000.0), cos(Time.get_ticks_msec() / 11000.0)) * delta * 2.0
	wildlife.flock_centre = flock_centre
	if _timer > 0.0:
		return
	_timer = 4.0
	# Herds: pick a new shared target for each grazing species; all
	# animals of that species wander toward the same point.
	for sp in herd_targets.keys():
		var home: Vector3 = herd_targets[sp]
		var nt := home + Vector3(_rng.randf_range(-50.0, 50.0), 0, _rng.randf_range(-50.0, 50.0))
		nt.y = TerrainMath.height_at(nt.x, nt.z)
		herd_targets[sp] = nt
		for a in wildlife.animals:
			if String(a["name"]) != sp:
				continue
			if String(a["state"]) == "graze" or String(a["state"]) == "walk":
				a["target"] = nt
	# Drink: animals near the lake/river go to the water edge and drink.
	for a in wildlife.animals:
		var node: Node3D = a["node"]
		if node == null or not is_instance_valid(node):
			continue
		var sp := String(a["name"])
		if sp in ["Fish", "Bird", "Chicken"]:
			continue
		var p := Vector2(node.global_position.x, node.global_position.z)
		var near_water := TerrainMath.is_in_water(p.x, p.y) or Vector2(p.x, p.y).distance_to(Vector2(400, -670)) < 60.0
		if near_water and String(a["state"]) == "graze" and _rng.randf() < 0.5:
			a["state"] = "drink"
			a["timer"] = 4.0
			drink_count += 1
	# Flee from cars: a car within 10 m scares ground animals.
	for a in wildlife.animals:
		var node: Node3D = a["node"]
		if node == null or not is_instance_valid(node):
			continue
		if bool(a["flies"]) or String(a["biome"]) == "lake":
			continue
		for car in cars:
			var c := car as Node3D
			if c == null:
				continue
			if node.global_position.distance_to(c.global_position) < 10.0:
				a["state"] = "flee"
				a["timer"] = 2.0
				flee_car_count += 1
				break
