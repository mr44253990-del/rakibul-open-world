class_name Player
extends CharacterBody3D
## First-person controller: WASD + mouse look, jump, sprint, head bob,
## footstep sounds. Also feeds the virtual joystick.

const WALK_SPEED := 5.0
const SPRINT_SPEED := 9.0
const ACCEL := 18.0
const JUMP_VELOCITY := 5.2
const MOUSE_SENS := 0.0022
const BOB_FREQ := 9.0
const BOB_AMP := 0.045

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var active: bool = true
var bob_time: float = 0.0
var step_timer: float = 0.0
var crouching: bool = false
var _fall_speed: float = 0.0
var _was_on_floor: bool = true

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
var sound: Node = null
# v5: animation state machine (locomotion states + blend, no sliding).
var anim_state := AnimationStateMachine.new()


func _ready() -> void:
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(50.0)
	# Capture the mouse on desktop; on touch devices the joystick steers.
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	sound = get_tree().current_scene.get_node_or_null("SoundManager")


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	var sens := MOUSE_SENS * Settings.mouse_sensitivity
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		apply_touch_look(Vector2(event.relative.x * sens, event.relative.y * sens))
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if not DisplayServer.is_touchscreen_available():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## v8: touch-look from the split-screen camera zone (TouchZones calls
## this directly; captured-mouse look above uses the same path).
## delta is already scaled by Settings.mouse_sensitivity. Drag right
## looks right, drag up looks up; pitch clamps at +/-85 deg.
func apply_touch_look(delta: Vector2) -> void:
	if not active:
		return
	rotate_y(-delta.x)
	head.rotate_x(-delta.y)
	head.rotation.x = clampf(head.rotation.x, deg_to_rad(-85.0), deg_to_rad(85.0))


func _physics_process(delta: float) -> void:
	if not active:
		velocity = Vector3.ZERO
		return
	# Swimming: in water gravity is weak, you float and paddle slowly.
	if Game.swimming:
		velocity.y = move_toward(velocity.y, -0.4, gravity * 0.4 * delta)
		if (Input.is_action_just_pressed("jump") or Game.joy_jump_held) and velocity.y < 1.0:
			velocity.y = 1.6
			Game.joy_jump_held = false
		_fall_speed = 0.0
	elif not is_on_floor():
		velocity.y -= gravity * delta
		_fall_speed = maxf(_fall_speed, -velocity.y)
	# Fall damage on landing (v3): hard falls hurt.
	if is_on_floor() and not _was_on_floor:
		if _fall_speed > 11.0:
			var dmg := (_fall_speed - 11.0) * 6.0
			Game.damage_player(dmg)
			Game.show_toast("Fell from a height! Health -%d" % int(dmg))
		_fall_speed = 0.0
	_was_on_floor = is_on_floor()
	# Crouch (C / touch button): slower, lower head.
	crouching = Input.is_action_pressed("crouch") or Game.joy_crouch_held
	var head_h := 1.05 if crouching else 1.62
	# Input: keyboard + virtual joystick.
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if Game.joy_vector.length() > 0.05:
		input_dir = Game.joy_vector
	var sprinting := (Input.is_action_pressed("sprint") or Game.joy_sprint_held) and not crouching
	# Full joystick push also sprints (PUBG-style).
	if Game.joy_vector.length() > 0.92:
		sprinting = true
	var speed := SPRINT_SPEED if sprinting else (WALK_SPEED * 0.45 if crouching else WALK_SPEED)
	if Game.swimming:
		speed = 2.6
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	if direction.length() > 0.01:
		velocity.x = move_toward(velocity.x, direction.x * speed, ACCEL * delta)
		velocity.z = move_toward(velocity.z, direction.z * speed, ACCEL * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, ACCEL * delta)
		velocity.z = move_toward(velocity.z, 0.0, ACCEL * delta)
	if not Game.swimming and (Input.is_action_just_pressed("jump") or Game.joy_jump_held) and is_on_floor():
		velocity.y = JUMP_VELOCITY
		Game.joy_jump_held = false
	move_and_slide()
	Game.speed_kmh = Vector2(velocity.x, velocity.z).length() * 3.6
	# v5: feed the animation state machine (drives state + blend only;
	# the first-person view has no visible rig, so no mesh is switched).
	anim_state.update_locomotion(delta, Vector2(velocity.x, velocity.z).length(),
		is_on_floor(), crouching, Game.swimming, Game.driving)
	# Head bob + footsteps while moving on the ground.
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and horizontal_speed > 0.5:
		bob_time += delta * horizontal_speed * 1.4
		var bob := sin(bob_time * BOB_FREQ) * BOB_AMP
		head.position.y = head_h + bob
		camera.rotation.z = sin(bob_time * BOB_FREQ * 0.5) * 0.006
		step_timer -= delta * horizontal_speed
		if step_timer <= 0.0:
			step_timer = 2.6
			if sound:
				# v6: footstep sound follows the surface underfoot.
				var surface := "asphalt"
				if TerrainMath.is_in_water(global_position.x, global_position.z):
					surface = "sand"
				elif TerrainMath.is_in_snow(global_position.x, global_position.z):
					surface = "snow"
				elif TerrainMath.is_in_desert(global_position.x, global_position.z):
					surface = "sand"
				elif not TerrainMath.is_in_city(global_position.x, global_position.z):
					surface = "grass"
				sound.play_footstep_surface(surface)
	else:
		head.position.y = lerpf(head.position.y, head_h, delta * 8.0)
		camera.rotation.z = lerpf(camera.rotation.z, 0.0, delta * 8.0)
