class_name NPC
extends Node3D
## Pedestrian using a REAL low-poly GLB character (Poly Pizza).
## If the GLB has walk/idle animations they are played via AnimationPlayer;
## otherwise the model bobs/sways procedurally. Walks a loop of waypoints.

const WALK_SPEED := 1.6

var waypoints: Array[Vector3] = []
var wp_index: int = 0
var wait_timer: float = 0.0
var walk_phase: float = 0.0
var moving: bool = false
var npc_name: String = "NPC"
# v3: health, activity, speech bubble, umbrella, combat.
var health: float = 100.0
var activity: String = "walk" # walk / sit / stand / phone / run / police
var max_health: float = 100.0
var provoked: bool = false
var attack_cooldown: float = 0.0
var chase_target: Node3D = null
var down_timer: float = 0.0
var bubble: Label3D = null
var bubble_timer: float = 0.0
var health_bar: Sprite3D = null
var umbrella: Node3D = null
var _sidestep_timer: float = 0.0
# v8 Stream C: obstacle avoidance + daily activity state.
var obstacle_avoids: int = 0
var shop_visits: int = 0
var daily_state: String = "walk" # walk / shop / park / home / sit
var _avoid_timer: float = 0.0
var _avoid_dir: Vector3 = Vector3.ZERO
var _shop_timer: float = 0.0
# v6: pause (talk), flee, nav-agent override.
var pause_timer: float = 0.0
var flee_timer: float = 0.0
var flee_from: Vector3 = Vector3.ZERO
var nav_override: Vector3 = Vector3.INF
var nav_active: bool = false
var _lines: Array[String] = ["Hello!", "Nice weather today!", "Rakibul City is beautiful!", "Watch out!", "Heading to the market!", "How are you?"]

var model_root: Node3D = null
var anim_player: AnimationPlayer = null
var walk_anim: String = ""
var idle_anim: String = ""
var _bob_base_y: float = 0.0


# model_path: res:// path to the GLB. Falls back to the old code-built
# low-poly body if the GLB cannot be loaded.
func build(display_name: String, model_path: String, p_activity: String = "walk", height: float = 1.75) -> void:
	npc_name = display_name
	name = display_name
	activity = p_activity
	var inst := GlbUtil.load_glb(model_path)
	if inst:
		model_root = inst
		add_child(model_root)
		GlbUtil.normalize_to_height(model_root, height)
		anim_player = GlbUtil.find_anim_player(model_root)
		if anim_player:
			walk_anim = GlbUtil.pick_animation(anim_player, ["Walk", "Run"])
			idle_anim = GlbUtil.pick_animation(anim_player, ["Idle", "Iddle"])
			if idle_anim != "":
				anim_player.play(idle_anim)
		_bob_base_y = model_root.position.y
	else:
		_build_code_body(display_name)
	# Name label (billboard sprite with text).
	var label := Label3D.new()
	label.text = display_name
	label.font_size = 64
	label.pixel_size = 0.008
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, 2.05, 0)
	label.outline_size = 12
	label.modulate = Color(1, 1, 1, 0.9)
	add_child(label)
	# Speech bubble (hidden until the player comes close).
	bubble = Label3D.new()
	bubble.text = ""
	bubble.font_size = 48
	bubble.pixel_size = 0.007
	bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble.position = Vector3(0, 2.45, 0)
	bubble.outline_size = 10
	bubble.modulate = Color(1, 0.95, 0.6, 1)
	bubble.visible = false
	add_child(bubble)
	# Health bar above the head (a small quad whose scale shrinks).
	health_bar = Sprite3D.new()
	health_bar.pixel_size = 0.01
	health_bar.position = Vector3(0, 2.25, 0)
	health_bar.modulate = Color(0.3, 1, 0.3)
	health_bar.visible = false
	var tex := ImageTexture.create_from_image(_bar_image())
	health_bar.texture = tex
	add_child(health_bar)
	# Umbrella (real GLB), shown only when it rains.
	umbrella = GlbUtil.load_glb("res://assets/poly-pizza/v3/Umbrella.glb")
	if umbrella:
		umbrella.position = Vector3(0.35, 1.25, 0)
		umbrella.visible = false
		add_child(umbrella)
		GlbUtil.normalize_to_height(umbrella, 0.9)
	# Sitting NPCs sit lower and never walk.
	if activity == "sit" and model_root:
		model_root.position.y = _bob_base_y - 0.55
	if activity == "run":
		pass # speed handled in _process


func _bar_image() -> Image:
	var img := Image.create(32, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 1))
	return img


func take_damage(amount: float) -> void:
	if down_timer > 0.0:
		return
	health = maxf(0.0, health - amount)
	provoked = true
	if health_bar:
		health_bar.visible = true
		health_bar.scale = Vector3(maxf(health / max_health, 0.05), 1, 1)
	if health <= 0.0:
		down_timer = 8.0
		if model_root:
			# v7: lie on the BACK (face up) so a knocked-down NPC reads as
			# "down", not face-planted / upside-down.
			model_root.rotation.x = deg_to_rad(-80.0)
		say("Ouch! I give up...")


func say(text: String) -> void:
	if bubble:
		bubble.text = text
		bubble.visible = true
		bubble_timer = 3.0


func provoke(by: Node3D) -> void:
	provoked = true
	chase_target = by
	say("Hey! Why are you hitting me?!")


func set_activity(a: String) -> void:
	activity = a


func _build_code_body(display_name: String) -> void:
	# Fallback only — used when a GLB file is missing.
	var shirt_mat := StandardMaterial3D.new()
	shirt_mat.albedo_color = Color(0.4, 0.5, 0.8)
	var pants_mat := StandardMaterial3D.new()
	pants_mat.albedo_color = Color(0.3, 0.3, 0.3)
	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.7, 0.5, 0.35)
	model_root = Node3D.new()
	add_child(model_root)
	var torso := MeshInstance3D.new()
	var tbox := BoxMesh.new()
	tbox.size = Vector3(0.55, 0.65, 0.3)
	torso.mesh = tbox
	torso.material_override = shirt_mat
	torso.position = Vector3(0, 1.05, 0)
	model_root.add_child(torso)
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.22
	sphere.height = 0.44
	head.mesh = sphere
	head.material_override = skin_mat
	head.position = Vector3(0, 1.62, 0)
	model_root.add_child(head)


func set_waypoints(points: Array[Vector3]) -> void:
	waypoints = points
	wp_index = 0
	if not waypoints.is_empty():
		position = waypoints[0]
		position.y = TerrainMath.height_at(position.x, position.z)


## v6: set a route WITHOUT teleporting (unlike set_waypoints, which
## snaps the NPC to the first point). Used by SmartAI routines/events.
func set_route(points: Array[Vector3]) -> void:
	if points.is_empty():
		return
	waypoints = points
	wp_index = 0


## v6: flee away from `from_pos` for `seconds`.
func set_flee(from_pos: Vector3, seconds: float) -> void:
	flee_from = from_pos
	flee_timer = seconds


## v6: pause in place (talking / shopping / waiting) for `seconds`.
func set_pause(seconds: float) -> void:
	pause_timer = seconds

## v8: flee from an approaching car (not just the player on foot).
func flee_from_car(car_pos: Vector3, seconds: float = 2.5) -> void:
	if flee_timer > 0.0:
		return
	set_flee(car_pos, seconds)
	say("Watch out! A car!")

## v8: daily-activity destinations. SmartAI calls these on the routine
## clock; the NPC walks there on its waypoint route, pauses (shops /
## rests), then resumes its normal loop. Returns false if busy/down.
func go_to_shop(shop_pos: Vector3) -> bool:
	if down_timer > 0.0 or provoked:
		return false
	daily_state = "shop"
	_shop_timer = 6.0
	set_route([shop_pos])
	return true

func go_to_park(park_pos: Vector3) -> bool:
	if down_timer > 0.0 or provoked:
		return false
	daily_state = "park"
	_shop_timer = 8.0
	set_route([park_pos])
	return true

func go_home(home_pos: Vector3) -> bool:
	if down_timer > 0.0 or provoked:
		return false
	daily_state = "home"
	set_route([home_pos])
	return true

## v8: obstacle ahead? Checks cars + the player in a 2.2 m cone in
## front of the NPC. Returns a sidestep direction (or ZERO).
func obstacle_ahead() -> Vector3:
	var fwd := -global_transform.basis.z
	var scene := get_tree().current_scene
	if scene == null:
		return Vector3.ZERO
	var candidates: Array[Node3D] = []
	var pl := scene.get_node_or_null("Player") as Node3D
	if pl:
		candidates.append(pl)
	var cars = scene.get("cars")
	if cars is Array:
		for c in cars:
			if c is Node3D:
				candidates.append(c)
	for other in candidates:
		var to: Vector3 = other.global_position - global_position
		to.y = 0.0
		if to.length() < 2.2 and to.length() > 0.3 and to.normalized().dot(fwd) > 0.5:
			# Sidestep to the side away from the obstacle.
			var side := global_transform.basis.x
			var away := side if to.normalized().dot(side) < 0.0 else -side
			return away
	return Vector3.ZERO


func _process(delta: float) -> void:
	if bubble_timer > 0.0:
		bubble_timer -= delta
		if bubble_timer <= 0.0 and bubble:
			bubble.visible = false
	# Umbrella opens in the rain.
	if umbrella:
		umbrella.visible = Game.weather_rain and down_timer <= 0.0 and activity != "sit"
	# Knocked down: lie still, then get up with full health.
	if down_timer > 0.0:
		down_timer -= delta
		if down_timer <= 0.0:
			health = max_health
			provoked = false
			chase_target = null
			if model_root:
				model_root.rotation.x = 0.0
			if health_bar:
				health_bar.visible = false
		return
	# v6: flee from danger (runs before the provoked-chase branch).
	if flee_timer > 0.0:
		flee_timer -= delta
		var away := global_position - flee_from
		away.y = 0.0
		if away.length() > 0.1:
			position += away.normalized() * 3.2 * delta
			position.y = TerrainMath.height_at(position.x, position.z)
			rotation.y = lerp_angle(rotation.y, atan2(-away.normalized().x, -away.normalized().z), delta * 8.0)
			_animate_walk(delta, true)
		return
	# v6: paused (talking / shopping / waiting at a routine stop).
	if pause_timer > 0.0:
		pause_timer -= delta
		_idle_animate(delta)
		return
	# v6: NavigationAgent3D override — steer toward the agent's next
	# path position instead of the raw waypoint.
	if nav_active and nav_override != Vector3.INF:
		var nto := nav_override - global_position
		nto.y = 0.0
		if nto.length() > 0.8:
			var ndir := nto.normalized()
			position += ndir * WALK_SPEED * delta
			position.y = TerrainMath.height_at(position.x, position.z)
			rotation.y = lerp_angle(rotation.y, atan2(-ndir.x, -ndir.z), delta * 6.0)
			_animate_walk(delta, true)
		else:
			nav_active = false
			_idle_animate(delta)
		return
	# Provoked: chase the player and punch (damage with cooldown).
	if provoked and chase_target:
		var to := chase_target.global_position - global_position
		to.y = 0.0
		var dist := to.length()
		if dist > 25.0:
			provoked = false
			chase_target = null
		elif dist > 1.6:
			moving = true
			position += to.normalized() * 3.4 * delta
			position.y = TerrainMath.height_at(position.x, position.z)
			rotation.y = lerp_angle(rotation.y, atan2(-to.normalized().x, -to.normalized().z), delta * 8.0)
			_animate_walk(delta, true)
		else:
			moving = false
			attack_cooldown -= delta
			# Punch animation: lean forward.
			if model_root:
				model_root.rotation.x = sin(Time.get_ticks_msec() / 120.0) * 0.25
			if attack_cooldown <= 0.0:
				attack_cooldown = 1.2
				Game.damage_player(8.0)
				Game.show_toast("%s punched you! Health %d" % [npc_name, int(Game.health)])
		return
	if waypoints.is_empty():
		_idle_animate(delta)
		return
	# Police: stand at the intersection and wave an arm (procedural).
	if activity == "police":
		if model_root:
			model_root.rotation.y = sin(Time.get_ticks_msec() / 500.0) * 0.5
			model_root.position.y = _bob_base_y + sin(Time.get_ticks_msec() / 400.0) * 0.03
		_idle_animate(delta)
		return
	# Sit / stand / phone / sunbathe: stay put (phone = slight head bob).
	if activity == "sit" or activity == "stand" or activity == "phone" or activity == "sunbathe":
		_idle_animate(delta)
		return
	# Play (park): hop between waypoints with a happy bounce.
	if activity == "play":
		if waypoints.is_empty():
			_idle_animate(delta)
			return
		var pt: Vector3 = waypoints[wp_index]
		var pto := pt - position
		pto.y = 0.0
		if pto.length() < 1.0:
			wp_index = (wp_index + 1) % waypoints.size()
			wait_timer = randf_range(1.0, 3.0)
		elif wait_timer <= 0.0:
			var pdir := pto.normalized()
			position += pdir * WALK_SPEED * 1.8 * delta
			position.y = TerrainMath.height_at(position.x, position.z) + absf(sin(Time.get_ticks_msec() / 180.0)) * 0.25
			rotation.y = lerp_angle(rotation.y, atan2(-pdir.x, -pdir.z), delta * 6.0)
			_animate_walk(delta, true)
		else:
			wait_timer -= delta
			_idle_animate(delta)
		return
	moving = false
	var speed := WALK_SPEED * (2.6 if activity == "run" else 1.0)
	if wait_timer > 0.0:
		wait_timer -= delta
	else:
		var target: Vector3 = waypoints[wp_index]
		var to := target - position
		to.y = 0.0
		var dist := to.length()
		if dist < 1.2:
			wp_index = (wp_index + 1) % waypoints.size()
			wait_timer = randf_range(2.0, 6.0)
		else:
			moving = true
			var dir := to.normalized()
			# v8: obstacle avoidance — a car / player right in front
			# makes the NPC sidestep instead of walking through them.
			if _avoid_timer > 0.0:
				_avoid_timer -= delta
				position += _avoid_dir * speed * 0.9 * delta
			else:
				var dodge := obstacle_ahead()
				if dodge != Vector3.ZERO:
					_avoid_dir = dodge
					_avoid_timer = 0.8
					obstacle_avoids += 1
					say("Excuse me!")
			# v8: arrived at a shop/park routine destination -> pause
			# there (browse / rest), count the visit, resume the loop.
			if (daily_state == "shop" or daily_state == "park") and _shop_timer > 0.0 and dist < 3.0:
				_shop_timer = 0.0
				shop_visits += 1
				set_pause(5.0)
				say("Browsing the shops..." if daily_state == "shop" else "Nice day in the park!")
				daily_state = "walk"
			position += dir * speed * delta
			position.y = TerrainMath.height_at(position.x, position.z)
			var target_yaw := atan2(-dir.x, -dir.z)
			rotation.y = lerp_angle(rotation.y, target_yaw, delta * 6.0)
			# Sidestep: if the player stands right in front, dodge aside.
			var pl := get_tree().current_scene.get_node_or_null("Player") as Node3D
			if pl and _sidestep_timer <= 0.0:
				var pto := pl.global_position - global_position
				pto.y = 0.0
				if pto.length() < 1.4 and pto.normalized().dot(-global_transform.basis.z) > 0.5:
					position += global_transform.basis.x * 1.2
					_sidestep_timer = 2.0
					say(_lines[randi() % _lines.size()])
			_sidestep_timer = maxf(0.0, _sidestep_timer - delta)
			# Greet the player when close.
			if pl and bubble and not bubble.visible:
				var pd := pl.global_position.distance_to(global_position)
				if pd < 3.5:
					say(_lines[randi() % _lines.size()])
	_animate_walk(delta, moving)


func _idle_animate(delta: float) -> void:
	var sit_offset := -0.55 if activity == "sit" else 0.0
	if anim_player and idle_anim != "" and anim_player.current_animation != idle_anim:
		anim_player.play(idle_anim)
	elif model_root and not anim_player:
		model_root.position.y = _bob_base_y + sit_offset + sin(Time.get_ticks_msec() / 600.0) * 0.015
		if activity == "phone" and model_root:
			model_root.rotation.z = sin(Time.get_ticks_msec() / 300.0) * 0.06


func _animate_walk(delta: float, is_moving: bool) -> void:
	if anim_player:
		var want := walk_anim if is_moving else idle_anim
		if want != "" and anim_player.current_animation != want:
			anim_player.play(want)
	elif model_root:
		if is_moving:
			walk_phase += delta * WALK_SPEED * 4.2
			model_root.position.y = _bob_base_y + absf(sin(walk_phase)) * 0.06
			model_root.rotation.z = sin(walk_phase) * 0.04
		else:
			model_root.position.y = _bob_base_y + sin(Time.get_ticks_msec() / 600.0) * 0.015
			model_root.rotation.z = lerpf(model_root.rotation.z, 0.0, delta * 6.0)
