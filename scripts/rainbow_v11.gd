class_name RainbowV11
extends Node3D
## v11 rainbow — a shader arc (shaders/rainbow_v11.gdshader) on a
## vertical quad placed opposite the sun. It appears ONLY on a
## rain -> sun transition: when WeatherManager switches away from rain
## while the sun is up (and low enough for a bow), the arc fades in,
## holds ~28 s, then fades out. Semi-transparent 7-colour gradient,
## depth-tested so terrain hides the feet of the arc.
## force_show() exists for tours / the self-test.

const ARC_SIZE := Vector2(760.0, 460.0)
const ARC_DISTANCE := 700.0
const ARC_HEIGHT := 130.0
const FADE_IN_SECONDS := 2.0
const HOLD_SECONDS := 28.0
const FADE_OUT_SECONDS := 5.0

var day_night: DayNight = null
var arc: MeshInstance3D = null
var mat: ShaderMaterial = null
var strength: float = 0.0 # 0..1, what the shader actually shows
var _state: int = 0 # 0 hidden, 1 fading in, 2 holding, 3 fading out
var _timer: float = 0.0
var _was_raining: bool = false
var _last_flat_dir: Vector3 = Vector3(0, 0, 1)
var _hold_override: float = -1.0


func build(dn: DayNight) -> void:
	day_night = dn
	var shader := load("res://shaders/rainbow_v11.gdshader") as Shader
	mat = ShaderMaterial.new()
	mat.shader = shader
	# After the stars (0) but before the cloud dome (10): clouds drift
	# in front of the bow, as they should.
	mat.render_priority = 5
	mat.set_shader_parameter("aspect", ARC_SIZE.x / ARC_SIZE.y)
	mat.set_shader_parameter("strength", 0.0)
	var quad := QuadMesh.new()
	quad.size = ARC_SIZE
	arc = MeshInstance3D.new()
	arc.name = "RainbowV11"
	arc.mesh = quad
	arc.material_override = mat
	arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arc.visible = false
	add_child(arc)
	_was_raining = Game.weather_rain
	print("[V11 Rainbow] arc built (shows only after rain)")


## Tour / self-test hook: show the bow for `seconds` regardless of weather.
func force_show(seconds: float = 30.0) -> void:
	_state = 1
	_timer = 0.0
	# Hold time is capped by the forced duration.
	_hold_override = maxf(seconds - FADE_IN_SECONDS - FADE_OUT_SECONDS, 1.0)


## Hide immediately (tour: the rainbow stop is 30 s long but the tour
## moves on after ~24 s, so without this the bow leaked into later
## shots — seen in the first v11 tour, v11_9 and v11_11).
func hide_now() -> void:
	_state = 0
	_timer = 0.0
	strength = 0.0
	_hold_override = -1.0
	if mat:
		mat.set_shader_parameter("strength", 0.0)
	if arc:
		arc.visible = false


func _process(delta: float) -> void:
	# Detect the rain -> sun transition (polling Game flags, so no
	# wiring into WeatherManager is needed).
	var raining := Game.weather_rain
	if raining:
		_was_raining = true
	elif _was_raining:
		_was_raining = false
		_try_start()
	match _state:
		1:
			_timer += delta
			strength = clampf(_timer / FADE_IN_SECONDS, 0.0, 1.0)
			if _timer >= FADE_IN_SECONDS:
				_state = 2
				_timer = 0.0
		2:
			var hold := HOLD_SECONDS if _hold_override < 0.0 else _hold_override
			_timer += delta
			strength = 1.0
			if _timer >= hold:
				_state = 3
				_timer = 0.0
				_hold_override = -1.0
		3:
			_timer += delta
			strength = clampf(1.0 - _timer / FADE_OUT_SECONDS, 0.0, 1.0)
			if _timer >= FADE_OUT_SECONDS:
				_state = 0
				strength = 0.0
	if mat:
		mat.set_shader_parameter("strength", strength)
	if arc:
		arc.visible = strength > 0.01
		if arc.visible:
			_update_position()


## Start the bow if the sun is in the right place: up, but low
## enough that a bow can form (elevation < ~0.75), and the sky is
## clearing (Sunny / Cloudy, not still raining).
func _try_start() -> void:
	if _state != 0:
		return
	var elevation := sin((Game.time_hour - 6.0) / 12.0 * PI)
	if elevation < 0.05 or elevation > 0.75:
		return
	if Game.weather_name != "Sunny" and Game.weather_name != "Cloudy":
		return
	_state = 1
	_timer = 0.0


func _update_position() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or arc == null:
		return
	# Anti-solar direction: opposite the sun, on the horizontal plane.
	if day_night and day_night.sun:
		var sd: Vector3 = day_night.sun.global_transform.basis.z
		var flat := Vector3(-sd.x, 0.0, -sd.z)
		if flat.length() > 0.05:
			_last_flat_dir = flat.normalized()
	var pos: Vector3 = cam.global_position + _last_flat_dir * ARC_DISTANCE
	pos.y = cam.global_position.y + ARC_HEIGHT
	arc.global_position = pos
	# Face the camera (shader is cull-disabled, so exact facing is not
	# critical — this just keeps the arc square to the viewer).
	arc.rotation.y = atan2(cam.global_position.x - pos.x, cam.global_position.z - pos.z)


## Queries for the self-test / tours.
func rainbow_visible() -> bool:
	return _state != 0


func rainbow_strength() -> float:
	return strength


## v11 self-checks. Returns {"ok": bool, "failures": Array}.
func self_check() -> Dictionary:
	var failures: Array[String] = []
	if not v11_selftest_check():
		failures.append("static v11 checks failed")
	if arc == null or mat == null:
		failures.append("rainbow arc missing")
	# force_show must actually light the arc.
	force_show(6.0)
	if _state == 0:
		failures.append("force_show did not start the bow")
	return {"ok": failures.is_empty(), "failures": failures}


## Static checks (no scene needed): shader loads, timing sane.
static func v11_selftest_check() -> bool:
	var shader := load("res://shaders/rainbow_v11.gdshader") as Shader
	if shader == null:
		return false
	if HOLD_SECONDS <= 0.0 or FADE_IN_SECONDS <= 0.0 or FADE_OUT_SECONDS <= 0.0:
		return false
	if ARC_DISTANCE <= 0.0 or ARC_SIZE.x <= ARC_SIZE.y:
		return false # arc must be wider than tall, far from the camera
	return true
