class_name WorldEvents
extends Node3D
## v6 dynamic world events — road accident, market crowd, park game,
## umbrellas in rain (NPC umbrellas already exist; this manager makes
## the crowd/game/accident actually happen on a timer). Smoke uses
## GPUParticles3D; pooled cone/barrier props come from ObjectPool.

var traffic_v2: TrafficAIv2 = null
var npcs: Array = []
var player: Node3D = null
var pool: ObjectPool = null
var current_event: String = "none"
var event_timer: float = 25.0
var event_count: int = 0
var _event_age: float = 0.0
var accident_smoke: GPUParticles3D = null
var _rng := RandomNumberGenerator.new()

func build(p_traffic: TrafficAIv2, p_npcs: Array, p_player: Node3D, p_pool: ObjectPool) -> void:
	traffic_v2 = p_traffic
	npcs = p_npcs
	player = p_player
	pool = p_pool
	_rng.seed = 31337
	accident_smoke = GPUParticles3D.new()
	accident_smoke.name = "AccidentSmoke"
	accident_smoke.amount = 60
	accident_smoke.lifetime = 2.5
	accident_smoke.emitting = false
	accident_smoke.visibility_aabb = AABB(Vector3(-15, -5, -15), Vector3(30, 30, 30))
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0, 1, 0)
	mat.spread = 25.0
	mat.initial_velocity_min = 1.5
	mat.initial_velocity_max = 3.5
	mat.gravity = Vector3(0, 1.5, 0)
	mat.scale_min = 0.8
	mat.scale_max = 1.6
	accident_smoke.process_material = mat
	var draw_mat := StandardMaterial3D.new()
	draw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	draw_mat.albedo_color = Color(0.25, 0.25, 0.25, 0.6)
	draw_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var quad := QuadMesh.new()
	quad.size = Vector2(1.2, 1.2)
	quad.material = draw_mat
	accident_smoke.draw_pass_1 = quad
	add_child(accident_smoke)

func trigger_event(kind: String) -> void:
	current_event = kind
	_event_age = 0.0
	event_count += 1
	match kind:
		"accident":
			if traffic_v2:
				traffic_v2.trigger_accident()
				var car := traffic_v2.accident_car
				if car != null and is_instance_valid(car):
					accident_smoke.global_position = car.global_position + Vector3(0, 1.5, 0)
					accident_smoke.emitting = true
			Game.show_toast("World event: road accident on the avenue!")
		"market_crowd":
			# Nearby NPCs gather at the market and chat.
			var gathered := 0
			for n in npcs:
				var npc := n as NPC
				if npc == null or npc.activity != "walk":
					continue
				if npc.global_position.distance_to(Vector3(430, 0, 300)) < 150.0:
					npc.set_route([Vector3(430, TerrainMath.height_at(430, 300), 300)])
					npc.set_pause(6.0)
					npc.say("The market is busy today!")
					gathered += 1
					if gathered >= 3:
						break
			Game.show_toast("World event: crowd at the market!")
		"park_game":
			for n in npcs:
				var npc := n as NPC
				if npc != null and npc.activity == "play":
					npc.set_pause(0.0)
					npc.say("Let's play!")
			Game.show_toast("World event: children playing in the park!")
		"rain_umbrellas":
			Game.show_toast("Rain started — people opened their umbrellas!")

func _process(delta: float) -> void:
	if traffic_v2 != null and not traffic_v2.accident_active and accident_smoke.emitting:
		accident_smoke.emitting = false
	# An event banner is news for ~8 s, then it stops being "current".
	if current_event != "none":
		_event_age += delta
		if _event_age > 8.0:
			current_event = "none"
	event_timer -= delta
	if event_timer > 0.0:
		return
	event_timer = 45.0
	var kinds: Array[String] = ["accident", "market_crowd", "park_game"]
	# Rain event only makes sense when it actually rains.
	if Game.weather_rain:
		kinds.append("rain_umbrellas")
	trigger_event(kinds[_rng.randi_range(0, kinds.size() - 1)])
