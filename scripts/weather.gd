class_name WeatherManager
extends Node3D
## v3 weather cycle: sunny / cloudy / rain / storm. Rain uses
## GPUParticles3D following the player; sky/fog dimming is applied
## through Game.weather_* flags read by DayNight. Cycle can be forced
## (tests / tour) via set_weather().

const WEATHERS: Array[String] = ["Sunny", "Cloudy", "Rain", "Heavy Rain", "Fog", "Thunderstorm", "Storm"]
const CYCLE_SECONDS := 75.0

var current: String = "Sunny"
var timer: float = 0.0
var rain: GPUParticles3D = null
var follow_target: Node3D = null
var test_mode: bool = false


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
	set_weather("Sunny")


func set_weather(w: String) -> void:
	current = w
	Game.weather_name = w
	Game.weather_rain = w == "Rain" or w == "Storm" or w == "Heavy Rain" or w == "Thunderstorm"
	Game.weather_storm = w == "Storm" or w == "Thunderstorm"
	Game.weather_fog = w == "Fog"
	if rain:
		rain.emitting = Game.weather_rain
		rain.amount = 2400 if w == "Heavy Rain" or w == "Thunderstorm" else 1200
	timer = 0.0
	print("[Weather] now: " + w)


func _process(delta: float) -> void:
	if follow_target and rain:
		rain.global_position = follow_target.global_position + Vector3(0, 18, 0)
	if test_mode:
		return
	timer += delta
	if timer >= CYCLE_SECONDS:
		var i := WEATHERS.find(current)
		set_weather(WEATHERS[(i + 1) % WEATHERS.size()])
		Game.show_toast("Weather changed: " + current)
