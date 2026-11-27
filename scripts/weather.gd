class_name WeatherManager
extends Node3D
## v3 weather cycle: sunny / cloudy / rain / storm. Rain uses
## GPUParticles3D following the player; sky/fog dimming is applied
## through Game.weather_* flags read by DayNight. Cycle can be forced
## (tests / tour) via set_weather().
##
## v8 (Phase 7/8): rain no longer snaps on/off — the particle amount
## fades toward its target; particle counts scale with the graphics
## preset (Low = half the rain, Ultra = full + heavier storms);
## thunderstorms build a lightning flash (0..1, decaying) that
## DayNight reads for a sky flash; cloud density follows the preset.

const WEATHERS: Array[String] = ["Sunny", "Cloudy", "Rain", "Heavy Rain", "Fog", "Thunderstorm", "Storm"]
const CYCLE_SECONDS := 75.0
# Base rain particle counts; multiplied by the preset rain scale.
const RAIN_AMOUNT := 1200
const RAIN_AMOUNT_HEAVY := 2400
# Lightning: random flash every 4..9 s during storm weather.
const LIGHTNING_MIN_INTERVAL := 4.0
const LIGHTNING_MAX_INTERVAL := 9.0

var current: String = "Sunny"
var timer: float = 0.0
var rain: GPUParticles3D = null
var follow_target: Node3D = null
var test_mode: bool = false
# v8: rain fades toward its target instead of snapping.
var _target_rain_amount: int = 0
# v8: 0..1 lightning flash, decaying; DayNight reads this.
var lightning_flash: float = 0.0
var _lightning_timer: float = 0.0
var _next_lightning: float = 6.0
# v8: cloud density from the graphics preset (DayNight reads this too).
var cloud_density: float = 0.75


## v8: rain particle scale by preset — Low renders half the rain.
static func rain_scale_for_quality() -> float:
	match Settings.quality:
		0:
			return 0.5
		1:
			return 0.75
		2:
			return 1.0
		_:
			return 1.25


## v8: re-read preset scaling (call after a preset change; build()
## and set_weather() also apply it).
func apply_quality() -> void:
	cloud_density = Settings.cloud_density
	if rain:
		_target_rain_amount = _rain_amount_for(current)
		if not Game.weather_rain:
			_target_rain_amount = 0
			# GPUParticles3D amount must stay >= 1; emitting=false
			# already hides the rain, 1 particle is invisible.
			rain.amount = 1


func _rain_amount_for(w: String) -> int:
	if w == "Heavy Rain" or w == "Thunderstorm":
		return int(float(RAIN_AMOUNT_HEAVY) * rain_scale_for_quality())
	if w == "Rain" or w == "Storm":
		return int(float(RAIN_AMOUNT) * rain_scale_for_quality())
	return 0


func build(target: Node3D) -> void:
	follow_target = target
	rain = GPUParticles3D.new()
	rain.name = "Rain"
	rain.amount = 1200
	rain.lifetime = 0.9
	rain.emitting = false
	rain.visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0.12, -1, 0)
	mat.spread = 4.0
	mat.initial_velocity_min = 28.0
	mat.initial_velocity_max = 36.0
	mat.gravity = Vector3(0, -9.8, 0)
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(35, 1, 35)
	rain.process_material = mat
	var draw_mat := StandardMaterial3D.new()
	draw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	draw_mat.albedo_color = Color(0.65, 0.75, 0.95, 0.55)
	draw_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var quad := QuadMesh.new()
	quad.size = Vector2(0.06, 0.7)
	quad.material = draw_mat
	rain.draw_pass_1 = quad
	add_child(rain)
	apply_quality()
	set_weather("Sunny")


func set_weather(w: String) -> void:
	current = w
	Game.weather_name = w
	Game.weather_rain = w == "Rain" or w == "Storm" or w == "Heavy Rain" or w == "Thunderstorm"
	Game.weather_storm = w == "Storm" or w == "Thunderstorm"
	Game.weather_fog = w == "Fog"
	_target_rain_amount = _rain_amount_for(w)
	if rain:
		# Emitting toggles at once (rain must start/stop with the
		# weather); the *amount* fades in _process instead of popping.
		rain.emitting = Game.weather_rain
		if not Game.weather_rain:
			rain.amount = 1 # >= 1: amount 0 is an engine error
	lightning_flash = 0.0
	_lightning_timer = 0.0
	_next_lightning = randf_range(LIGHTNING_MIN_INTERVAL, LIGHTNING_MAX_INTERVAL)
	timer = 0.0
	print("[Weather] now: " + w)


func _process(delta: float) -> void:
	if follow_target and rain:
		rain.global_position = follow_target.global_position + Vector3(0, 18, 0)
	# v8: fade the rain amount toward its target (no pop on change).
	# Target 0 means "off": fade to the minimum legal amount (1)
	# while emitting=false hides it entirely.
	var fade_target := maxi(1, _target_rain_amount)
	if rain and rain.amount != fade_target:
		var step := int(2400.0 * delta)
		if rain.amount < fade_target:
			rain.amount = mini(fade_target, rain.amount + maxi(step, 60))
		else:
			rain.amount = maxi(fade_target, rain.amount - maxi(step, 60))
	# v8: lightning during storms — flash spikes to 1, decays fast.
	if Game.weather_storm:
		_lightning_timer += delta
		if _lightning_timer >= _next_lightning:
			_lightning_timer = 0.0
			_next_lightning = randf_range(LIGHTNING_MIN_INTERVAL, LIGHTNING_MAX_INTERVAL)
			lightning_flash = 1.0
	if lightning_flash > 0.0:
		lightning_flash = maxf(0.0, lightning_flash - delta * 2.5)
	if test_mode:
		return
	timer += delta
	if timer >= CYCLE_SECONDS:
		var i := WEATHERS.find(current)
		set_weather(WEATHERS[(i + 1) % WEATHERS.size()])
		Game.show_toast("Weather changed: " + current)


## v8: self-checks for the self-test. Restores Sunny afterwards.
func self_check() -> Dictionary:
	var failures: Array[String] = []
	if WEATHERS.size() != 7:
		failures.append("weather count != 7 (got %d)" % WEATHERS.size())
	if rain == null:
		failures.append("rain particles not built")
	var prev := current
	set_weather("Heavy Rain")
	if not (Game.weather_rain and _target_rain_amount >= RAIN_AMOUNT):
		failures.append("heavy rain target amount too low")
	set_weather("Fog")
	if not Game.weather_fog:
		failures.append("fog flag not set")
	set_weather("Thunderstorm")
	if not Game.weather_storm:
		failures.append("thunderstorm flag not set")
	set_weather("Sunny")
	if Game.weather_rain or Game.weather_storm or Game.weather_fog:
		failures.append("sunny did not clear weather flags")
	if current != "Sunny":
		failures.append("self-check did not restore Sunny")
	if prev != "Sunny":
		set_weather(prev)
	return {"ok": failures.is_empty(), "failures": failures}
