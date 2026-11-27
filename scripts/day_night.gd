class_name DayNight
extends Node3D
## Day/night cycle: rotates the sun, lerps the procedural sky, switches
## street/building lights on at night. Adds a moon + moonlight, a star
## sphere (generated star texture, fades in at night) and drifting clouds.
## One full game day = 240 real seconds (x Settings.day_speed).

const DAY_LENGTH := 240.0 # seconds per 24 game hours
const SUNRISE := 6.0
const SUNSET := 18.5

var sun: DirectionalLight3D
var moon: DirectionalLight3D
var moon_disc: MeshInstance3D
var stars: MeshInstance3D
var stars_mat: StandardMaterial3D
var clouds: Array[MeshInstance3D] = []
var world_env: WorldEnvironment
var sky_mat: ProceduralSkyMaterial
var world: WorldBuilder
var hold_lights: bool = false # diagnostic: stop DayNight re-applying lights
var cloud_drift_mult: float = 1.0
# v8: preset-driven atmosphere. fog_factor multiplies fog density,
# cloud_density hides a fraction of the clouds, golden_hour is the
# 0..1 strength of the sunrise/sunset warm window this frame.
var fog_factor: float = 1.0
var cloud_density: float = 0.75
var golden_hour: float = 0.0
var _weather_node: Node = null # cached sibling WeatherManager (may be null)


func build(world_builder: WorldBuilder) -> void:
	world = world_builder
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 260.0
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color(0.65, 0.75, 1.0)
	moon.light_energy = 0.0
	moon.shadow_enabled = false
	moon.rotation = Vector3(deg_to_rad(-50.0), deg_to_rad(140.0), 0.0)
	add_child(moon)
	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.fog_enabled = true
	env.fog_light_color = Color(0.6, 0.7, 0.85)
	env.fog_density = 0.0012
	sky_mat = ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	world_env.environment = env
	add_child(world_env)
	_build_stars()
	_build_moon_disc()
	_build_clouds()
	apply_quality()


## v8: re-read preset atmosphere (fog + cloud density). Called at
## build() and after any preset change via apply_quality().
func apply_quality() -> void:
	fog_factor = Settings.fog_density_factor
	cloud_density = Settings.cloud_density
	_apply_cloud_density()


## v8: show only a preset fraction of the clouds (Low = half the sky).
func _apply_cloud_density() -> void:
	var show := int(ceil(float(clouds.size()) * clampf(cloud_density, 0.0, 1.0)))
	for i in range(clouds.size()):
		clouds[i].visible = i < show


## v8: golden-hour strength for a time of day (pure function, testable):
## 1.0 at sun elevation ~0.15 (just after sunrise / before sunset),
## 0.0 at noon and at night.
static func golden_hour_factor(time_hour: float) -> float:
	var sun_angle := (time_hour - 6.0) / 12.0 * PI
	var elevation := sin(sun_angle)
	if elevation < -0.05 or elevation > 0.35:
		return 0.0
	return clampf(1.0 - absf(elevation - 0.15) / 0.2, 0.0, 1.0)


func _star_texture() -> ImageTexture:
	var size := 1024
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var r := RandomNumberGenerator.new()
	r.seed = 4242
	for i in range(900):
		var x := r.randi_range(0, size - 1)
		var y := r.randi_range(0, size - 1)
		var b := r.randf_range(0.5, 1.0)
		var s := 1 if r.randf() < 0.85 else 2
		for dx in range(s):
			for dy in range(s):
				var px := clampi(x + dx, 0, size - 1)
				var py := clampi(y + dy, 0, size - 1)
				img.set_pixel(px, py, Color(b, b, b, 1.0))
	return ImageTexture.create_from_image(img)


func _build_stars() -> void:
	stars_mat = StandardMaterial3D.new()
	stars_mat.albedo_texture = _star_texture()
	stars_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stars_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stars_mat.albedo_color = Color(1, 1, 1, 0.0)
	stars_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	stars = MeshInstance3D.new()
	stars.name = "Stars"
	var sphere := SphereMesh.new()
	sphere.radius = 900.0
	sphere.height = 1800.0
	sphere.radial_segments = 24
	sphere.rings = 12
	stars.mesh = sphere
	stars.material_override = stars_mat
	# Stars must not be fogged away.
	stars_mat.no_depth_test = false
	add_child(stars)


func _build_moon_disc() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.92, 0.94, 1.0, 0.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	moon_disc = MeshInstance3D.new()
	moon_disc.name = "MoonDisc"
	var sphere := SphereMesh.new()
	sphere.radius = 30.0
	sphere.height = 60.0
	sphere.radial_segments = 16
	sphere.rings = 8
	moon_disc.mesh = sphere
	moon_disc.material_override = mat
	moon_disc.position = Vector3(400.0, 500.0, -650.0)
	add_child(moon_disc)


func _cloud_texture() -> ImageTexture:
	# Soft blobby cloud: several overlapping radial gradients so the
	# edges fade instead of a hard rectangle.
	var w := 256
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var r := RandomNumberGenerator.new()
	r.seed = 777
	for i in range(9):
		var cx := r.randf_range(w * 0.2, w * 0.8)
		var cy := r.randf_range(h * 0.35, h * 0.65)
		var rad := r.randf_range(28.0, 62.0)
		for yy in range(h):
			for xx in range(w):
				var d := Vector2(xx - cx, yy - cy).length() / rad
				if d < 1.0:
					var a := (1.0 - d * d) * 0.55
					var cur := img.get_pixel(xx, yy)
					img.set_pixel(xx, yy, Color(1, 1, 1, minf(1.0, cur.a + a)))
	return ImageTexture.create_from_image(img)


func _build_clouds() -> void:
	var tex := _cloud_texture()
	var r := RandomNumberGenerator.new()
	r.seed = 99
	for i in range(12):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_texture = tex
		mat.albedo_color = Color(1, 1, 1, 0.75)
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var cloud := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(r.randf_range(120.0, 260.0), r.randf_range(40.0, 80.0))
		cloud.mesh = quad
		cloud.material_override = mat
		cloud.position = Vector3(r.randf_range(-900.0, 900.0), r.randf_range(220.0, 320.0), r.randf_range(-900.0, 900.0))
		cloud.rotation.x = deg_to_rad(90.0) # lie flat, seen from below
		cloud.set_meta("drift", r.randf_range(1.5, 4.0))
		add_child(cloud)
		clouds.append(cloud)


func _process(delta: float) -> void:
	Game.time_hour += (24.0 / DAY_LENGTH) * Settings.day_speed * delta
	if Game.time_hour >= 24.0:
		Game.time_hour -= 24.0
	# Stars + moon follow the active camera (the sky sphere is centred on
	# the player so it is never clipped by the far plane / map edge).
	var cam := get_viewport().get_camera_3d()
	if cam:
		stars.global_position = cam.global_position
		moon_disc.global_position = cam.global_position + Vector3(400.0, 500.0, -650.0).normalized() * 850.0
	var t := Game.time_hour
	# Sun elevation: -1 at midnight, +1 at noon.
	var sun_angle := (t - 6.0) / 12.0 * PI
	var elevation := sin(sun_angle)
	var azimuth := cos(sun_angle)
	sun.rotation = Vector3(-elevation * 1.2, azimuth * 0.6, 0.0)
	# Night factor: 0 during day, 1 at deep night.
	var night := 0.0
	if t < SUNRISE or t > SUNSET:
		night = 1.0
	elif t < SUNRISE + 1.5:
		night = 1.0 - (t - SUNRISE) / 1.5
	elif t > SUNSET - 1.5:
		night = (t - (SUNSET - 1.5)) / 1.5
	night = clampf(night, 0.0, 1.0)
	Game.is_night = night > 0.5
	Game.night_factor = night
	# Sun light.
	sun.light_energy = lerpf(0.0, 1.15, clampf(elevation * 2.0 + 0.4, 0.0, 1.0))
	if Game.weather_name == "Cloudy":
		sun.light_energy *= 0.6
	elif Game.weather_rain:
		sun.light_energy *= 0.35
	var sun_col := Color(1.0, 0.95, 0.85)
	# v8: golden hour — warm low sun + warm ambient tint, strength
	# from the shared golden_hour_factor() (also used by self-check).
	golden_hour = golden_hour_factor(t)
	if golden_hour > 0.0:
		sun_col = Color(1.0, 0.95, 0.85).lerp(Color(1.0, 0.5, 0.18), golden_hour)
	sun.light_color = sun_col
	# Moonlight at night.
	moon.light_energy = night * 0.35
	var moon_mat := moon_disc.material_override as StandardMaterial3D
	if moon_mat:
		moon_mat.albedo_color = Color(0.92, 0.94, 1.0, night * 0.95)
	# Stars fade in at night.
	if stars_mat:
		stars_mat.albedo_color = Color(1, 1, 1, night * 0.95)
	# Clouds drift and dim at night (v3: storm = faster + darker).
	cloud_drift_mult = 3.0 if Game.weather_storm else (1.6 if Game.weather_rain else 1.0)
	for c in clouds:
		if not c.visible:
			continue # v8: hidden by preset cloud density
		c.position.x += float(c.get_meta("drift")) * cloud_drift_mult * delta
		if c.position.x > 950.0:
			c.position.x = -950.0
		var cm := c.material_override as StandardMaterial3D
		if cm:
			var dim := 0.5
			if Game.weather_name == "Cloudy":
				dim = 0.32
			elif Game.weather_rain:
				dim = 0.18
			cm.albedo_color = Color(1, 1, 1, lerpf(dim, 0.12, night))
	# v3 weather: overcast sky + heavier fog in rain/storm.
	var overcast := 0.0
	if Game.weather_name == "Cloudy":
		overcast = 0.45
	elif Game.weather_rain:
		overcast = 0.7
	# Sky colours.
	var day_top := Color(0.25, 0.5, 0.85)
	var day_horizon := Color(0.65, 0.8, 0.95)
	var night_top := Color(0.015, 0.02, 0.06)
	var night_horizon := Color(0.06, 0.07, 0.14)
	var sunset_top := Color(0.25, 0.2, 0.45)
	var sunset_horizon := Color(0.95, 0.45, 0.2)
	var sunset := 0.0
	if elevation > -0.05 and elevation < 0.35:
		sunset = 1.0 - absf(elevation - 0.15) / 0.2
		sunset = clampf(sunset, 0.0, 1.0)
	sky_mat.sky_top_color = day_top.lerp(night_top, night).lerp(sunset_top, sunset * 0.7).lerp(Color(0.45, 0.48, 0.55), overcast)
	sky_mat.sky_horizon_color = day_horizon.lerp(night_horizon, night).lerp(sunset_horizon, sunset * 0.8).lerp(Color(0.6, 0.62, 0.66), overcast)
	sky_mat.ground_bottom_color = Color(0.4, 0.45, 0.4).lerp(Color(0.02, 0.02, 0.03), night)
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	sky_mat.sun_angle_max = 30.0
	# Environment ambient + fog.
	var env := world_env.environment
	# v8: lightning flash from the sibling WeatherManager (cached
	# lookup; silently 0 if Weather does not exist yet).
	var flash := 0.0
	if _weather_node == null or not is_instance_valid(_weather_node):
		_weather_node = get_parent().get_node_or_null("Weather") if get_parent() else null
	if _weather_node:
		flash = float(_weather_node.get("lightning_flash"))
	env.ambient_light_energy = lerpf(0.65, 0.12, night) * (1.0 - overcast * 0.45) + flash * 0.45
	# v8: golden hour warms the ambient light, lightning cools it.
	env.ambient_light_color = Color(1, 1, 1).lerp(Color(1.0, 0.72, 0.45), golden_hour * 0.6).lerp(Color(0.75, 0.85, 1.0), flash * 0.7)
	if Settings.quality > 0:
		env.fog_density = (lerpf(0.0008, 0.0018, night) + (0.004 if Game.weather_rain else 0.0) + (0.012 if Game.weather_fog else 0.0)) * fog_factor
	env.fog_light_color = sky_mat.sky_horizon_color
	if world and not hold_lights:
		world.set_night_lights(night)


func formatted_time() -> String:
	var h := int(Game.time_hour)
	var m := int((Game.time_hour - h) * 60.0)
	return "%02d:%02d" % [h, m]


## v8: self-checks for the self-test. Returns {"ok": bool, "failures": Array}.
func self_check() -> Dictionary:
	var failures: Array[String] = []
	if golden_hour_factor(7.0) <= 0.0:
		failures.append("golden hour missing at 07:00 (sunrise)")
	if golden_hour_factor(18.0) <= 0.0:
		failures.append("golden hour missing at 18:00 (sunset)")
	if golden_hour_factor(12.0) != 0.0:
		failures.append("golden hour wrongly active at noon")
	if golden_hour_factor(0.0) != 0.0:
		failures.append("golden hour wrongly active at midnight")
	if fog_factor <= 0.0:
		failures.append("fog factor <= 0")
	if clouds.size() != 12:
		failures.append("cloud count != 12 (got %d)" % clouds.size())
	var visible_clouds := 0
	for c in clouds:
		if c.visible:
			visible_clouds += 1
	if visible_clouds <= 0 or visible_clouds > clouds.size():
		failures.append("visible cloud count out of range")
	if sun == null or world_env == null:
		failures.append("sun or world environment missing")
	return {"ok": failures.is_empty(), "failures": failures}
