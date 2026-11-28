class_name SkyV11
extends Node3D
## v11 procedural sky dome — layered FBM clouds (shaders/clouds_v11.gdshader),
## NOT billboards. The dome is a transparent sphere that follows the
## camera; where there are no clouds it shows the existing
## ProceduralSkyMaterial gradient underneath, and at night it fades to
## almost nothing so v10's stars / Milky Way / moon stay exactly as
## they were. Sunset glow near the sun comes from the golden-hour
## factor DayNight already computes. Distance haze is the Environment
## fog (graded by LightingV11), not a second fog here.

const DOME_RADIUS := 880.0 # inside the v10 star sphere (900), outside the moon disc (850)
const DOME_SEGMENTS := 48

var day_night: DayNight = null
var dome: MeshInstance3D = null
var dome_mat: ShaderMaterial = null
var _time: float = 0.0


func build(dn: DayNight) -> void:
	day_night = dn
	var shader := load("res://shaders/clouds_v11.gdshader") as Shader
	dome_mat = ShaderMaterial.new()
	dome_mat.shader = shader
	# Transparent pass, after the stars/moon (priority 0): clouds draw
	# OVER the stars, as real clouds do.
	dome_mat.render_priority = 10
	var sphere := SphereMesh.new()
	sphere.radius = DOME_RADIUS
	sphere.height = DOME_RADIUS * 2.0
	sphere.radial_segments = DOME_SEGMENTS
	sphere.rings = 24
	dome = MeshInstance3D.new()
	dome.name = "CloudDomeV11"
	dome.mesh = sphere
	dome.material_override = dome_mat
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dome)
	apply_quality()
	print("[V11 Sky] cloud dome built (radius %d)" % DOME_RADIUS)


## Preset-driven cloud coverage / opacity. The dome is a single cheap
## draw call, so it stays on even on Low — only the coverage drops.
func apply_quality() -> void:
	if dome_mat == null:
		return
	dome_mat.set_shader_parameter("cloud_coverage", 0.45 + 0.1 * float(Settings.quality))
	dome_mat.set_shader_parameter("cloud_opacity", 0.8 if Settings.quality == 0 else 0.9)


func _process(delta: float) -> void:
	if dome == null or dome_mat == null:
		return
	_time += delta
	# The dome follows the camera (like the v10 star spheres) so it is
	# never clipped by the far plane or the map edge.
	var cam := get_viewport().get_camera_3d()
	if cam:
		dome.global_position = cam.global_position
	dome_mat.set_shader_parameter("time_sec", _time)
	dome_mat.set_shader_parameter("night_factor", Game.night_factor)
	dome_mat.set_shader_parameter("sunset_factor", DayNight.golden_hour_factor(Game.time_hour))
	if day_night and day_night.sun:
		# Direction TOWARD the sun = the light's +Z axis (light
		# travels along -Z).
		var sd: Vector3 = day_night.sun.global_transform.basis.z.normalized()
		dome_mat.set_shader_parameter("sun_dir", sd)
	# Weather thickens the cover: overcast / rain hide the sun.
	var cover := 0.45 + 0.1 * float(Settings.quality)
	if Game.weather_name == "Cloudy":
		cover += 0.15
	elif Game.weather_rain:
		cover += 0.3
	dome_mat.set_shader_parameter("cloud_coverage", clampf(cover, 0.0, 0.95))


## Query for the self-test / reports.
func cloud_coverage_now() -> float:
	if dome_mat == null:
		return 0.0
	return float(dome_mat.get_shader_parameter("cloud_coverage"))


## v11 self-checks. Returns {"ok": bool, "failures": Array}.
func self_check() -> Dictionary:
	var failures: Array[String] = []
	if not v11_selftest_check():
		failures.append("static v11 checks failed")
	if dome == null or dome_mat == null:
		failures.append("cloud dome missing")
	if day_night == null or day_night.stars == null or day_night.milky_way == null:
		failures.append("v10 night sky refs missing (stars/milky way)")
	return {"ok": failures.is_empty(), "failures": failures}


## Static checks (no scene needed): shader loads, constants sane.
static func v11_selftest_check() -> bool:
	var shader := load("res://shaders/clouds_v11.gdshader") as Shader
	if shader == null:
		return false
	if DOME_RADIUS >= 900.0:
		return false # must stay inside the v10 star sphere
	if DOME_RADIUS <= 850.0:
		return false # must stay outside the moon disc distance
	return true
