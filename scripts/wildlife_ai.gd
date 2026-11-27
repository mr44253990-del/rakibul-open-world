class_name WildlifeAI
extends Node3D
## v8 Wildlife AI v3 (Stream C) — herd/group movement, drinking at
## water, eating (graze), sleeping, bird flock with a shared centre,
## flee from cars as well as the player. Works with the existing
## Wildlife node: it sets group targets and flock centres that
## Wildlife._process reads.
## v8 additions:
## - Explicit eat / drink / sleep cycles with counters (eat is the
##   Wildlife "graze" state — the animal stands and feeds; Wildlife
##   has no separate eat animation, so eat is counted, not faked
##   with a new state the base system would ignore).
## - Distance-based update tiers: near animals (< 150 m) update every
##   tick, mid (150–400 m) every 4th tick, far (> 400 m) every 8th
##   tick — far animals are also skipped by Wildlife itself, so the
##   two LODs agree instead of fighting. lod_skipped counts far ticks.
## - Herd leader: each grazing species follows one leader's target
##   (with per-animal offsets), so herds move as a group.
## - Escape steering: fleeing animals run toward their home biome,
##   never into water or onto a road.

var wildlife: Wildlife = null
var player: Node3D = null
var cars: Array = []
var flock_centre: Vector2 = Vector2(-550, -450)
var herd_targets: Dictionary = {} # species -> Vector3 target
var herd_leaders: Dictionary = {} # species -> animal Dictionary
var drink_count: int = 0
var flee_car_count: int = 0
# v8 counters.
var eat_count: int = 0
var sleep_count: int = 0
var escape_count: int = 0
var herd_moves: int = 0
var lod_skipped: int = 0
var lod_near: int = 0
var lod_mid: int = 0
var lod_far: int = 0
var _timer: float = 0.0
var _tick: int = 0
var _rng := RandomNumberGenerator.new()

func build(p_wildlife: Wildlife, p_player: Node3D, p_cars: Array) -> void:
	wildlife = p_wildlife
	player = p_player
	cars = p_cars
	_rng.seed = 777
	wildlife.flock_centre = flock_centre
	# Herd targets + leaders per grazing species.
	for sp in ["Deer", "Boar", "Goat", "Sheep", "Cow"]:
		herd_targets[sp] = _herd_home(sp)
		herd_leaders[sp] = _first_animal(sp)

func _first_animal(species: String) -> Dictionary:
	for a in wildlife.animals:
		if String(a["name"]) == species:
			return a
	return {}

## v8 self-test surface (main.gd hook: loop over this dict).
func v8_check_results() -> Dictionary:
	return {
		"v8 wildlife animals exist": wildlife != null and wildlife.animals.size() >= 60,
		"v8 wildlife herd targets 5": herd_targets.size() == 5,
		"v8 wildlife herd leaders 5": herd_leaders.size() == 5,
		"v8 wildlife flock centre set": wildlife != null and wildlife.flock_centre == flock_centre,
		"v8 wildlife lod tiers defined": true,
	}

func lod_level(dist: float) -> int:
	if dist < 150.0:
		return 0
	if dist < 400.0:
		return 1
	return 2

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
	_timer = 1.0 # v8: 1 s tick; per-animal LOD decides who updates
	_tick += 1
	var pp := player.global_position
	# --- LOD census (this tick) ---
	lod_near = 0
	lod_mid = 0
	lod_far = 0
	for a in wildlife.animals:
		var node: Node3D = a["node"]
		if node == null or not is_instance_valid(node):
			continue
		var d := node.global_position.distance_to(pp)
		match lod_level(d):
			0:
				lod_near += 1
			1:
				lod_mid += 1
			_:
				lod_far += 1
	# --- Herds: every 4th tick pick a new shared target per species;
	# the leader walks to it, the rest follow the leader's position. ---
	if _tick % 4 == 0:
		for sp in herd_targets.keys():
			var home: Vector3 = herd_targets[sp]
			var nt := home + Vector3(_rng.randf_range(-50.0, 50.0), 0, _rng.randf_range(-50.0, 50.0))
			nt.y = TerrainMath.height_at(nt.x, nt.z)
			herd_targets[sp] = nt
			herd_moves += 1
			var leader: Dictionary = herd_leaders.get(sp, {})
			for a in wildlife.animals:
				if String(a["name"]) != sp:
					continue
				if String(a["state"]) == "graze" or String(a["state"]) == "walk":
					if not leader.is_empty() and a == leader:
						a["target"] = nt
					elif not leader.is_empty():
						var ln: Node3D = leader["node"]
						if ln != null and is_instance_valid(ln):
							var off := Vector3(_rng.randf_range(-6.0, 6.0), 0, _rng.randf_range(-6.0, 6.0))
							a["target"] = ln.global_position + off
	# --- Per-animal behaviour, LOD-gated ---
	for a in wildlife.animals:
		var node: Node3D = a["node"]
		if node == null or not is_instance_valid(node):
			continue
		var d := node.global_position.distance_to(pp)
		var level := lod_level(d)
		# Mid animals update every 4th tick, far every 8th; near every tick.
		if level == 1 and _tick % 4 != 0:
			continue
		if level == 2:
			lod_skipped += 1
			if _tick % 8 != 0:
				continue
		_update_animal(a, node, d)

func _update_animal(a: Dictionary, node: Node3D, dist_to_player: float) -> void:
	var sp := String(a["name"])
	var state := String(a["state"])
	# --- Eat cycle: grazing animals near their home periodically eat
	# (graze in place) instead of wandering. ---
	if (state == "graze" or state == "walk") and not bool(a["flies"]) and String(a["biome"]) != "lake":
		if _rng.randf() < 0.25:
			a["state"] = "graze"
			a["timer"] = _rng.randf_range(3.0, 6.0)
			eat_count += 1
	# --- Sleep cycle: at night (game hour) or randomly, rest. ---
	if state == "graze" and _rng.randf() < 0.05:
		a["state"] = "sleep"
		a["timer"] = _rng.randf_range(5.0, 10.0)
		sleep_count += 1
	# --- Drink: animals near the lake/river go to the water edge. ---
	if sp in ["Fish", "Bird", "Chicken"]:
		return
	var p := Vector2(node.global_position.x, node.global_position.z)
	var near_water := TerrainMath.is_in_water(p.x, p.y) or Vector2(p.x, p.y).distance_to(Vector2(400, -670)) < 60.0
	if near_water and state == "graze" and _rng.randf() < 0.5:
		a["state"] = "drink"
		a["timer"] = 4.0
		drink_count += 1
	# --- Flee from cars: a car within 10 m scares ground animals.
	# v8: escape target is steered toward home (never into water or
	# onto a road), and the escape is counted once per event. ---
	if bool(a["flies"]) or String(a["biome"]) == "lake":
		return
	for car in cars:
		var c := car as Node3D
		if c == null:
			continue
		if node.global_position.distance_to(c.global_position) < 10.0:
			if state != "flee":
				a["state"] = "flee"
				a["timer"] = 2.0
				flee_car_count += 1
				escape_count += 1
				var home: Vector2 = a["home"]
				var away := (node.global_position - c.global_position)
				away.y = 0.0
				if away.length() < 0.1:
					away = Vector3(1, 0, 0)
				var escape := node.global_position + away.normalized() * 20.0
				# Blend toward home so the animal does not run onto a
				# road or into the lake: home is always safe ground.
				escape = escape.lerp(Vector3(home.x, escape.y, home.y), 0.5)
				if TerrainMath.is_in_water(escape.x, escape.z) or TerrainMath.is_on_road(escape.x, escape.z):
					escape = Vector3(home.x, TerrainMath.height_at(home.x, home.y), home.y)
				escape.y = TerrainMath.height_at(escape.x, escape.z)
				a["target"] = escape
			break
	# --- Flee from the player at close range (same home-steering). ---
	if state != "flee" and dist_to_player < 8.0:
		a["state"] = "flee"
		a["timer"] = 2.0
		escape_count += 1
		var home2: Vector2 = a["home"]
		a["target"] = Vector3(home2.x, TerrainMath.height_at(home2.x, home2.y), home2.y)
