class_name DayNight
extends Node3D
## Day/night cycle: rotates the sun, lerps the procedural sky, switches
## street/building lights on at night. Adds a moon + moonlight, a star
## sphere (generated star texture, fades in at night) and drifting clouds.
## One full game day = 240 real seconds (x Settings.day_speed).
## v10: 3000 coloured stars (2048x1024 texture), a Milky Way band sphere
## (diagonal purple-blue band + dense star cluster, fades in at night),
## a bigger cratered moon (billboard quad + procedural moon texture),
## shooting stars at night, 20 clouds with golden-hour warm tint, and a
## richer day gradient + sunset horizon glow. All textures are generated
## once in build() — no shader compile or texture work during gameplay.

const DAY_LENGTH := 240.0 # seconds per 24 game hours
const SUNRISE := 6.0
const SUNSET := 18.5
const STAR_COUNT := 3000 # v10: was 900
const CLOUD_COUNT := 20 # v10: was 12
const STAR_TEXTURE_SIZE := 2048 # v10: was 1024 (w); height is half

var sun: DirectionalLight3D
var moon: DirectionalLight3D
var moon_disc: MeshInstance3D
var moon_texture: Texture2D = null # v10: procedural crater texture
var stars: MeshInstance3D
var stars_mat: StandardMaterial3D
var star_count: int = 0 # v10: actual stars painted into the texture
var milky_way: MeshInstance3D = null # v10: band sphere (radius 895)
var milky_way_mat: StandardMaterial3D = null
var shooting_star: MeshInstance3D = null # v10: streak that crosses the sky
var shooting_star_mat: StandardMaterial3D = null
var _shoot_timer: float = 12.0
var _shoot_active: bool = false
var _shoot_t: float = 0.0
var _shoot_from: Vector3 = Vector3.ZERO # offset from camera
var _shoot_vel: Vector3 = Vector3.ZERO # unit direction, sky space
var _rng: RandomNumberGenerator = null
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
	_rng = RandomNumberGenerator.new()
	_rng.seed = 7777
	_build_stars()
	_build_moon_disc()
	_build_shooting_star()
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


## v10: soft radial blob image (C++ blend_rect stamps it later, so the
## per-pixel loop only runs on the small blob, never on the big texture).
## exponent: 2.0 = soft cloud falloff, 0.45 = near-solid disc with soft rim.
func _radial_blob(size: int, color: Color, exponent: float) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var half := size * 0.5
	for y in range(size):
		for x in range(size):
			var d := Vector2(x - half + 0.5, y - half + 0.5).length() / half
			if d >= 1.0:
				continue
			var a := pow(1.0 - d, exponent) * color.a
			img.set_pixel(x, y, Color(color.r, color.g, color.b, a))
	return img


func _star_texture() -> ImageTexture:
	# v10: 2048x1024, 3000 stars — white / blue-ish / yellow-ish, with
	# brightness variation and a few bigger (2-3 px) bright stars.
	var w := STAR_TEXTURE_SIZE
	var h := STAR_TEXTURE_SIZE / 2
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var r := RandomNumberGenerator.new()
	r.seed = 4242
	var tints: Array[Color] = [
		Color(1.0, 1.0, 1.0), Color(0.72, 0.84, 1.0), Color(1.0, 0.88, 0.66),
		Color(0.85, 0.9, 1.0), Color(1.0, 0.95, 0.8),
	]
	for i in range(STAR_COUNT):
		var x := r.randi_range(0, w - 1)
		var y := r.randi_range(0, h - 1)
		var b := r.randf_range(0.35, 1.0)
		var tint: Color = tints[r.randi_range(0, tints.size() - 1)]
		var col := Color(tint.r * b, tint.g * b, tint.b * b, 1.0)
		var roll := r.randf()
		var s := 1 if roll < 0.70 else (2 if roll < 0.93 else 3)
		for dx in range(s):
			for dy in range(s):
				var px := clampi(x + dx, 0, w - 1)
				var py := clampi(y + dy, 0, h - 1)
				img.set_pixel(px, py, col)
		# A few of the brightest stars get a 1 px cross sparkle.
		if s == 3 and r.randf() < 0.5:
			if x > 0:
				img.set_pixel(x - 1, y, col)
			if x + 3 < w:
				img.set_pixel(x + 3, y, col)
			if y > 0:
				img.set_pixel(x + 1, y - 1, col)
			if y + 3 < h:
				img.set_pixel(x + 1, y + 3, col)
	star_count = STAR_COUNT
	return ImageTexture.create_from_image(img)


## v10: Milky Way — a diagonal soft purple-blue band with a dense star
## cluster along it, painted on its own 2048x1024 texture so it can fade
## in at night independently of the plain star sphere.
func _milky_way_texture() -> ImageTexture:
	var w := STAR_TEXTURE_SIZE
	var h := STAR_TEXTURE_SIZE / 2
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	# Band centre line: from upper-left to lower-right (diagonal).
	var band_y_at := func(x: int) -> float:
		return h * 0.30 + (float(x) / float(w)) * h * 0.40
	var blobs: Array[Image] = [
		_radial_blob(192, Color(0.62, 0.55, 0.95, 0.20), 2.0),
		_radial_blob(128, Color(0.45, 0.60, 1.00, 0.16), 2.0),
		_radial_blob(128, Color(0.85, 0.60, 0.90, 0.12), 2.0),
		_radial_blob(96, Color(0.75, 0.70, 1.00, 0.22), 1.6),
	]
	var r := RandomNumberGenerator.new()
	r.seed = 5150
	for i in range(90):
		var blob: Image = blobs[r.randi_range(0, blobs.size() - 1)]
		var x := r.randi_range(0, w - 1)
		var y := int(band_y_at.call(x) + r.randf_range(-110.0, 110.0))
		var bs := blob.get_width()
		img.blend_rect(blob, Rect2i(0, 0, bs, bs), Vector2i(x - bs / 2, y - bs / 2))
	# Dense star cluster hugging the band: 900 tiny bright stars.
	var tints: Array[Color] = [
		Color(1.0, 1.0, 1.0), Color(0.72, 0.84, 1.0), Color(1.0, 0.88, 0.66),
	]
	for i in range(900):
		var x := r.randi_range(0, w - 1)
		var y := int(band_y_at.call(x) + r.randf_range(-130.0, 130.0))
		y = clampi(y, 0, h - 1)
		var b := r.randf_range(0.5, 1.0)
		var tint: Color = tints[r.randi_range(0, tints.size() - 1)]
		var col := Color(tint.r * b, tint.g * b, tint.b * b, 1.0)
		img.set_pixel(x, y, col)
		if r.randf() < 0.3 and x + 1 < w:
			img.set_pixel(x + 1, y, col)
	return ImageTexture.create_from_image(img)


## v10: cratered moon — pale disc with darker blotches (maria + craters).
## Built from radial blobs stamped with blend_rect (fast, C++ side).
func _moon_texture() -> ImageTexture:
	var size := 512
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var disc := _radial_blob(size, Color(0.94, 0.95, 0.99, 1.0), 0.45)
	img.blend_rect(disc, Rect2i(0, 0, size, size), Vector2i.ZERO)
	# Subtle large-scale shading: a slightly darker limb on one side.
	var limb := _radial_blob(256, Color(0.80, 0.82, 0.90, 0.35), 1.4)
	img.blend_rect(limb, Rect2i(0, 0, 256, 256), Vector2i(300, 60))
	var r := RandomNumberGenerator.new()
	r.seed = 20240
	var crater_sizes: Array[int] = [36, 52, 68, 92]
	for i in range(11):
		var cs := crater_sizes[r.randi_range(0, crater_sizes.size() - 1)]
		var dark := 0.55 + r.randf() * 0.15
		var blob := _radial_blob(cs, Color(dark, dark + 0.02, dark + 0.08, 0.55), 1.2)
		# Keep craters inside the disc (centre 256,256, radius ~235).
		var a := r.randf_range(0.0, TAU)
		var rr := sqrt(r.randf()) * 150.0
		var cx := int(256.0 + cos(a) * rr - cs / 2)
		var cy := int(256.0 + sin(a) * rr - cs / 2)
		img.blend_rect(blob, Rect2i(0, 0, cs, cs), Vector2i(cx, cy))
	moon_texture = ImageTexture.create_from_image(img)
	return moon_texture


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
	# v10: Milky Way band on its own slightly smaller sphere so it can
	# fade in at night independently (transparent pass does not write
	# depth, so the 5 m radius gap is only for draw-order stability).
	milky_way_mat = StandardMaterial3D.new()
	milky_way_mat.albedo_texture = _milky_way_texture()
	milky_way_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	milky_way_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	milky_way_mat.albedo_color = Color(1, 1, 1, 0.0)
	milky_way_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	milky_way = MeshInstance3D.new()
	milky_way.name = "MilkyWay"
	var mw_sphere := SphereMesh.new()
	mw_sphere.radius = 895.0
	mw_sphere.height = 1790.0
	mw_sphere.radial_segments = 24
	mw_sphere.rings = 12
	milky_way.mesh = mw_sphere
	milky_way.material_override = milky_way_mat
	milky_way.visible = false
	add_child(milky_way)


func _build_moon_disc() -> void:
	# v10: bigger moon (120 m quad, was a 60 m sphere) + procedural
	# crater texture. Billboard quad so the craters always face the
	# camera — a sphere would show a different UV patch from each angle.
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = _moon_texture()
	mat.albedo_color = Color(1, 1, 1, 0.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	moon_disc = MeshInstance3D.new()
	moon_disc.name = "MoonDisc"
	var quad := QuadMesh.new()
	quad.size = Vector2(120.0, 120.0)
	moon_disc.mesh = quad
	moon_disc.material_override = mat
	moon_disc.position = Vector3(400.0, 500.0, -650.0)
	add_child(moon_disc)


## v10: shooting star — a thin bright box, hidden until a streak starts.
func _build_shooting_star() -> void:
	shooting_star_mat = StandardMaterial3D.new()
	shooting_star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shooting_star_mat.albedo_color = Color(1, 1, 1, 0.0)
	shooting_star_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shooting_star_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	shooting_star = MeshInstance3D.new()
	shooting_star.name = "ShootingStar"
	var streak := BoxMesh.new()
	streak.size = Vector3(0.5, 0.5, 26.0) # length along -Z (look_at axis)
	shooting_star.mesh = streak
	shooting_star.material_override = shooting_star_mat
	shooting_star.visible = false
	add_child(shooting_star)


func _start_shooting_star() -> void:
	# Random start point in the upper sky (offset from the camera), and
	# a mostly-horizontal flight direction with a slight downward tilt.
	var a := _rng.randf_range(0.0, TAU)
	var el := _rng.randf_range(0.30, 1.0)
	_shoot_from = Vector3(cos(a) * cos(el), sin(el), sin(a) * cos(el)) * 820.0
	var b := _rng.randf_range(0.0, TAU)
	_shoot_vel = Vector3(cos(b), -0.15, sin(b)).normalized()
	_shoot_t = 0.0
	_shoot_active = true
	shooting_star.visible = true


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
	for i in range(CLOUD_COUNT):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_texture = tex
		mat.albedo_color = Color(1, 1, 1, 0.75)
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var cloud := MeshInstance3D.new()
		var quad := QuadMesh.new()
		# v10: varied sizes — a few big low clouds, several small high ones.
		var big := r.randf() < 0.3
		var w := r.randf_range(260.0, 380.0) if big else r.randf_range(110.0, 250.0)
		var hgt := r.randf_range(60.0, 110.0) if big else r.randf_range(35.0, 75.0)
		quad.size = Vector2(w, hgt)
		cloud.mesh = quad
		cloud.material_override = mat
		cloud.position = Vector3(r.randf_range(-900.0, 900.0),
				r.randf_range(200.0, 380.0) if big else r.randf_range(260.0, 420.0),
				r.randf_range(-900.0, 900.0))
		cloud.rotation.x = deg_to_rad(90.0) # lie flat, seen from below
		cloud.set_meta("drift", r.randf_range(1.5, 4.0))
		add_child(cloud)
		clouds.append(cloud)


func _process(delta: float) -> void:
	Game.time_hour += (24.0 / DAY_LENGTH) * Settings.day_speed * delta
	if Game.time_hour >= 24.0:
		Game.time_hour -= 24.0
	# Stars + moon + milky way follow the active camera (the sky spheres
	# are centred on the player so they are never clipped by the far
	# plane / map edge).
	var cam := get_viewport().get_camera_3d()
	if cam:
		stars.global_position = cam.global_position
		milky_way.global_position = cam.global_position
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
		moon_mat.albedo_color = Color(1, 1, 1, night * 0.95)
	# Stars fade in at night.
	if stars_mat:
		stars_mat.albedo_color = Color(1, 1, 1, night * 0.95)
	# v10: Milky Way fades in with the night (invisible during the day).
	if milky_way_mat:
		milky_way_mat.albedo_color = Color(1, 1, 1, night * 0.9)
	if milky_way:
		milky_way.visible = night > 0.05
	# v10: shooting star — a 0.9 s streak across the sky, only at night,
	# every 9-28 s (randomised).
	if night > 0.6:
		if _shoot_active:
			_shoot_t += delta / 0.9
			if _shoot_t >= 1.0:
				_shoot_active = false
				shooting_star.visible = false
				_shoot_timer = _rng.randf_range(9.0, 28.0)
			elif cam:
				var base := cam.global_position
				var pos: Vector3 = _shoot_from + _shoot_vel * (_shoot_t * 650.0)
				shooting_star.global_position = base + pos
				shooting_star.look_at(base + pos + _shoot_vel, Vector3.UP)
				shooting_star_mat.albedo_color = Color(1, 1, 1,
						sin(_shoot_t * PI) * 0.9 * night)
		else:
			_shoot_timer -= delta
			if _shoot_timer <= 0.0:
				_start_shooting_star()
	elif shooting_star:
		shooting_star.visible = false
		_shoot_active = false
		_shoot_timer = 12.0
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
			# v10: golden hour warms the clouds (orange-pink tint).
			var cloud_col := Color(1, 1, 1).lerp(Color(1.0, 0.72, 0.45), golden_hour * 0.55)
			cm.albedo_color = Color(cloud_col.r, cloud_col.g, cloud_col.b,
					lerpf(dim, 0.12, night))
	# v3 weather: overcast sky + heavier fog in rain/storm.
	var overcast := 0.0
	if Game.weather_name == "Cloudy":
		overcast = 0.45
	elif Game.weather_rain:
		overcast = 0.7
	# Sky colours. v10: richer day gradient (deeper blue top, brighter
	# horizon) and a purple-tinted night to match the Milky Way.
	var day_top := Color(0.16, 0.42, 0.92)
	var day_horizon := Color(0.55, 0.78, 0.97)
	var night_top := Color(0.02, 0.02, 0.08)
	var night_horizon := Color(0.09, 0.07, 0.18)
	var sunset_top := Color(0.28, 0.18, 0.45)
	var sunset_horizon := Color(1.0, 0.48, 0.16)
	var sunset := 0.0
	if elevation > -0.05 and elevation < 0.35:
		sunset = 1.0 - absf(elevation - 0.15) / 0.2
		sunset = clampf(sunset, 0.0, 1.0)
	sky_mat.sky_top_color = day_top.lerp(night_top, night).lerp(sunset_top, sunset * 0.7).lerp(Color(0.45, 0.48, 0.55), overcast)
	sky_mat.sky_horizon_color = day_horizon.lerp(night_horizon, night).lerp(sunset_horizon, sunset * 0.85).lerp(Color(0.6, 0.62, 0.66), overcast)
	sky_mat.ground_bottom_color = Color(0.4, 0.45, 0.4).lerp(Color(0.02, 0.02, 0.03), night)
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	# v10: sunset horizon glow — the sky gets brighter/warmer at sunset.
	sky_mat.sky_energy_multiplier = 1.0 + sunset * 0.35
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
	if clouds.size() != CLOUD_COUNT:
		failures.append("cloud count != %d (got %d)" % [CLOUD_COUNT, clouds.size()])
	if star_count < 2500:
		failures.append("star count < 2500 (got %d)" % star_count)
	if milky_way == null or milky_way_mat == null:
		failures.append("milky way node missing")
	if moon_texture == null:
		failures.append("moon crater texture missing")
	if shooting_star == null:
		failures.append("shooting star node missing")
	var visible_clouds := 0
	for c in clouds:
		if c.visible:
			visible_clouds += 1
	if visible_clouds <= 0 or visible_clouds > clouds.size():
		failures.append("visible cloud count out of range")
	if sun == null or world_env == null:
		failures.append("sun or world environment missing")
	return {"ok": failures.is_empty(), "failures": failures}
