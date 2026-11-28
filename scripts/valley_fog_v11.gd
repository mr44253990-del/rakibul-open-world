class_name ValleyFogV11
extends Node3D
## v11 morning valley fog — soft billboard quads drifting over the
## hidden valley, the river corridor and the lake, strongest at dawn
## (06:00) and gone by late morning. Height fog is the Environment
## fog_height_density graded by LightingV11; these billboards are the
## visible low mist you can see hanging in the valley from a hill.
## Each quad is a generated radial-blob texture (no asset needed),
## unshaded, fog-disabled (so the fog does not fog itself out), and
## hidden when the camera is far away.

const SPOTS: Array = [
	# [centre, width, height, base alpha]
	[Vector2(-1600.0, -1600.0), 150.0, 26.0, 0.16],
	[Vector2(-1500.0, -1650.0), 120.0, 22.0, 0.14],
	[Vector2(-1700.0, -1500.0), 110.0, 20.0, 0.13],
	[Vector2(300.0, -680.0), 130.0, 20.0, 0.13],
	[Vector2(100.0, -690.0), 100.0, 18.0, 0.12],
	[Vector2(520.0, -660.0), 90.0, 18.0, 0.12],
	[Vector2(-150.0, -700.0), 160.0, 24.0, 0.15],
	[Vector2(-250.0, -780.0), 110.0, 20.0, 0.12],
	[Vector2(-550.0, -550.0), 130.0, 22.0, 0.12],
	[Vector2(-650.0, -450.0), 100.0, 18.0, 0.11],
	[Vector2(-1150.0, 150.0), 120.0, 20.0, 0.11],
]
const FOG_LOD := 700.0 # m: hide a quad when the camera is beyond this
const DRIFT_SPEED := 1.2 # m/s

var player: Node3D = null
var _quads: Array[MeshInstance3D] = []
var _mats: Array[StandardMaterial3D] = []
var _home: Array[Vector3] = []
var _base_alpha: Array[float] = []
var _time: float = 0.0


## Morning fog factor: 1.0 at 06:00, 0 by 10:00, a small evening
## trace 17:30-19:30. Pure function, testable.
static func morning_fog_factor(hour: float) -> float:
	if hour >= 4.5 and hour <= 10.0:
		return clampf(1.0 - absf(hour - 6.0) / 4.0, 0.0, 1.0)
	if hour >= 17.5 and hour <= 19.5:
		return 0.3 * (1.0 - (hour - 17.5) / 2.0)
	return 0.0


func build(p_player: Node3D) -> void:
	player = p_player
	var tex := _fog_texture()
	for spot in SPOTS:
		var centre: Vector2 = spot[0]
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_texture = tex
		mat.albedo_color = Color(0.9, 0.93, 1.0, 0.0)
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.disable_fog = true
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		var quad := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(float(spot[1]), float(spot[2]))
		quad.mesh = qm
		quad.material_override = mat
		quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var gy := TerrainMath.height_at(centre.x, centre.y)
		var home := Vector3(centre.x, gy + 6.0, centre.y)
		quad.global_position = home
		quad.visible = false
		add_child(quad)
		_quads.append(quad)
		_mats.append(mat)
		_home.append(home)
		_base_alpha.append(float(spot[3]))
	print("[V11 ValleyFog] %d mist billboards (valley/river/lake)" % _quads.size())


## Soft irregular blob: three overlapping radial gradients stamped
## into one 128x128 texture (pure function of the seed — no asset).
static func _fog_texture() -> ImageTexture:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var r := RandomNumberGenerator.new()
	r.seed = 6060
	for i in range(3):
		var cx := size * 0.5 + r.randf_range(-22.0, 22.0)
		var cy := size * 0.5 + r.randf_range(-10.0, 10.0)
		var rad := r.randf_range(34.0, 52.0)
		for y in range(size):
			for x in range(size):
				var d := Vector2(float(x) - cx, float(y) - cy).length() / rad
				if d < 1.0:
					var a := pow(1.0 - d, 1.8) * 0.6
					var cur := img.get_pixel(x, y)
					img.set_pixel(x, y, Color(1, 1, 1, minf(1.0, cur.a + a)))
	return ImageTexture.create_from_image(img)


func _process(delta: float) -> void:
	if player == null or _quads.is_empty():
		return
	_time += delta
	var cam := get_viewport().get_camera_3d()
	var cam_pos := cam.global_position if cam else player.global_position
	var global_fade := morning_fog_factor(Game.time_hour)
	# Night thins the mist; Fog weather thickens it, rain thins it.
	global_fade *= 1.0 - Game.night_factor * 0.5
	if Game.weather_fog:
		global_fade = minf(1.0, global_fade + 0.55)
	elif Game.weather_rain:
		global_fade *= 0.6
	for i in range(_quads.size()):
		var q := _quads[i]
		var home: Vector3 = _home[i]
		# Slow drift along +X, wrapping near home so the mist never
		# wanders off its valley.
		var drift := fmod(_time * DRIFT_SPEED, 120.0) - 60.0
		q.global_position = home + Vector3(drift, sin(_time * 0.25 + float(i)) * 1.0, 0.0)
		var near := q.global_position.distance_to(cam_pos) < FOG_LOD
		var a := _base_alpha[i] * global_fade
		q.visible = near and a > 0.01
		if q.visible:
			_mats[i].albedo_color = Color(0.9, 0.93, 1.0, a)


## Query for the self-test / reports.
func fog_strength_now() -> float:
	return morning_fog_factor(Game.time_hour)


## v11 self-checks. Returns {"ok": bool, "failures": Array}.
func self_check() -> Dictionary:
	var failures: Array[String] = []
	if not v11_selftest_check():
		failures.append("static v11 checks failed")
	if _quads.size() != SPOTS.size():
		failures.append("fog billboards != %d (got %d)" % [SPOTS.size(), _quads.size()])
	return {"ok": failures.is_empty(), "failures": failures}


## Static checks (no scene needed): dawn peak, noon zero, texture builds.
static func v11_selftest_check() -> bool:
	if morning_fog_factor(6.0) < 0.99:
		return false
	if morning_fog_factor(12.0) != 0.0 or morning_fog_factor(3.0) != 0.0:
		return false
	if morning_fog_factor(10.0) != 0.0:
		return false
	var tex := _fog_texture()
	if tex == null or tex.get_width() != 128:
		return false
	return true
