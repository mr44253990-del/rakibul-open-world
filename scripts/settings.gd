class_name Settings
extends RefCounted
## Settings + save game, stored in user:// via ConfigFile.
## Graphics quality, sound volume, mouse sensitivity, day speed,
## touch-control visibility. Applied by Main / DayNight / SoundManager.

const SETTINGS_PATH := "user://settings.cfg"
const SAVE_PATH := "user://savegame.cfg"

# 0 = Low, 1 = Medium, 2 = High, 3 = Ultra (v5)
static var quality: int = 1
static var volume: float = 0.8 # 0..1
static var mouse_sensitivity: float = 1.0 # 0.3..2.5 multiplier
static var day_speed: float = 1.0 # 0.25..4 multiplier on the day cycle
static var touch_visible: bool = true
# v7: touch-control mode — "always" / "auto" / "hide". The old rule hid the
# controls whenever emulate_touch_from_mouse was on, and project.godot
# sets emulate_touch_from_mouse=true, so the joystick was ALWAYS hidden.
static var touch_mode: String = "auto"


## v7 central touch-visibility rule (single source of truth).
## "always" -> show; "hide" -> hide; "auto" -> show when a touchscreen
## exists OR touch emulation is on (desktop testing / Android emulator).
## Legacy touch_visible=false forces "hide" for old save files.
static func should_show_touch() -> bool:
	if not touch_visible:
		return false
	if touch_mode == "always":
		return true
	if touch_mode == "hide":
		return false
	var emu := bool(ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse", false))
	return DisplayServer.is_touchscreen_available() or emu
static var show_fps: bool = false # v4-UI: FPS is a debug setting, off by default
static var ui_scale: float = 1.0 # v4-UI: 0.8..1.3
# v5 graphics detail fields (per-preset defaults in PRESETS below).
static var resolution_scale: float = 1.0 # 0.5..1.0
static var shadow_quality: int = 1 # 0 off, 1 low, 2 high
static var view_distance: float = 1500.0
static var grass_density: float = 1.0 # 0.25..1.0
static var reflection_quality: int = 1 # 0 off, 1 low, 2 high
static var ambient_occlusion: bool = false
static var vsync: bool = true
static var fps_limit: int = 60 # 0 = unlimited
static var streaming_radius: float = 600.0 # v5 world streaming radius (m)

# v5 presets: [quality, res_scale, shadows, view_dist, grass, reflection, ao, vsync, fps_limit, streaming_radius]
const PRESETS: Dictionary = {
	0: [0, 0.6, 0, 1000.0, 0.25, 0, false, true, 30, 400.0],
	1: [1, 0.8, 1, 1500.0, 0.6, 1, false, true, 60, 600.0],
	2: [2, 1.0, 2, 2500.0, 1.0, 1, true, true, 60, 800.0],
	3: [3, 1.0, 2, 3500.0, 1.0, 2, true, true, 0, 1000.0],
}
const PRESET_NAMES: Array[String] = ["Low", "Medium", "High", "Ultra"]


static func preset_name(q: int = -1) -> String:
	var i := quality if q < 0 else q
	return PRESET_NAMES[clampi(i, 0, 3)]


static func apply_preset(q: int) -> void:
	quality = clampi(q, 0, 3)
	var p: Array = PRESETS[quality]
	resolution_scale = float(p[1])
	shadow_quality = int(p[2])
	view_distance = float(p[3])
	grass_density = float(p[4])
	reflection_quality = int(p[5])
	ambient_occlusion = bool(p[6])
	vsync = bool(p[7])
	fps_limit = int(p[8])
	streaming_radius = float(p[9])


## v5: suggest a preset from device capability. Heuristic only:
## low physical memory / few cores -> Low, otherwise Medium/High.
## (No GPU query is available in GL Compatibility; Ultra is manual.)
static func recommend_preset() -> int:
	var mem := OS.get_memory_info()
	var total_mb := 0
	if mem.has("physical"):
		total_mb = int(mem["physical"]) / 1048576
	var cores := OS.get_processor_count()
	if total_mb > 0 and total_mb < 4096:
		return 0
	if cores <= 2:
		return 0
	if total_mb >= 16384 and cores >= 8:
		return 2
	return 1


static func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	quality = clampi(int(cfg.get_value("graphics", "quality", 1)), 0, 3)
	volume = float(cfg.get_value("audio", "volume", 0.8))
	mouse_sensitivity = float(cfg.get_value("controls", "mouse_sensitivity", 1.0))
	day_speed = float(cfg.get_value("game", "day_speed", 1.0))
	touch_visible = bool(cfg.get_value("controls", "touch_visible", true))
	touch_mode = String(cfg.get_value("controls", "touch_mode", "auto"))
	if touch_mode not in ["always", "auto", "hide"]:
		touch_mode = "auto"
	show_fps = bool(cfg.get_value("display", "show_fps", false))
	ui_scale = clampf(float(cfg.get_value("display", "ui_scale", 1.0)), 0.8, 1.3)
	# v5 detail fields (fall back to the preset defaults if absent).
	var p: Array = PRESETS[quality]
	resolution_scale = float(cfg.get_value("graphics", "resolution_scale", p[1]))
	shadow_quality = int(cfg.get_value("graphics", "shadow_quality", p[2]))
	view_distance = float(cfg.get_value("graphics", "view_distance", p[3]))
	grass_density = float(cfg.get_value("graphics", "grass_density", p[4]))
	reflection_quality = int(cfg.get_value("graphics", "reflection_quality", p[5]))
	ambient_occlusion = bool(cfg.get_value("graphics", "ambient_occlusion", p[6]))
	vsync = bool(cfg.get_value("display", "vsync", p[7]))
	fps_limit = int(cfg.get_value("display", "fps_limit", p[8]))
	streaming_radius = float(cfg.get_value("graphics", "streaming_radius", p[9]))


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "quality", quality)
	cfg.set_value("graphics", "resolution_scale", resolution_scale)
	cfg.set_value("graphics", "shadow_quality", shadow_quality)
	cfg.set_value("graphics", "view_distance", view_distance)
	cfg.set_value("graphics", "grass_density", grass_density)
	cfg.set_value("graphics", "reflection_quality", reflection_quality)
	cfg.set_value("graphics", "ambient_occlusion", ambient_occlusion)
	cfg.set_value("graphics", "streaming_radius", streaming_radius)
	cfg.set_value("display", "vsync", vsync)
	cfg.set_value("display", "fps_limit", fps_limit)
	cfg.set_value("audio", "volume", volume)
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("game", "day_speed", day_speed)
	cfg.set_value("controls", "touch_visible", touch_visible)
	cfg.set_value("controls", "touch_mode", touch_mode)
	cfg.set_value("display", "show_fps", show_fps)
	cfg.set_value("display", "ui_scale", ui_scale)
	cfg.save(SETTINGS_PATH)


## Apply quality to the world: shadows, glow, fog, camera far, MSAA.
## v5: quality 0..3 (Low/Medium/High/Ultra); shadow quality, view
## distance, VSync and FPS limit are applied from the preset fields.
static func apply_quality(world_env: WorldEnvironment, sun: DirectionalLight3D, player_cam: Camera3D, car_cam: Camera3D) -> void:
	var env := world_env.environment if world_env else null
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = fps_limit
	match quality:
		0: # Low
			if sun: sun.shadow_enabled = false
			if env:
				env.glow_enabled = false
				env.fog_enabled = false
			if player_cam: player_cam.far = view_distance
			if car_cam: car_cam.far = view_distance
			RenderingServer.viewport_set_msaa_3d(
				player_cam.get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_MSAA_DISABLED)
		1: # Medium
			if sun:
				sun.shadow_enabled = true
				sun.directional_shadow_max_distance = 260.0
			if env:
				env.glow_enabled = true
				env.glow_intensity = 0.35
				env.fog_enabled = true
			if player_cam: player_cam.far = view_distance
			if car_cam: car_cam.far = view_distance
			RenderingServer.viewport_set_msaa_3d(
				player_cam.get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_MSAA_DISABLED)
		2: # High
			if sun:
				sun.shadow_enabled = true
				sun.directional_shadow_max_distance = 500.0
			if env:
				env.glow_enabled = true
				env.glow_intensity = 0.5
				env.fog_enabled = true
			if player_cam: player_cam.far = view_distance
			if car_cam: car_cam.far = view_distance
			RenderingServer.viewport_set_msaa_3d(
				player_cam.get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_MSAA_2X)
		_: # Ultra
			if sun:
				sun.shadow_enabled = true
				sun.directional_shadow_max_distance = 800.0
			if env:
				env.glow_enabled = true
				env.glow_intensity = 0.65
				env.fog_enabled = true
			if player_cam: player_cam.far = view_distance
			if car_cam: car_cam.far = view_distance
			RenderingServer.viewport_set_msaa_3d(
				player_cam.get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_MSAA_4X)


static func apply_volume() -> void:
	var db := linear_to_db(maxf(volume, 0.001)) if volume > 0.0 else -80.0
	AudioServer.set_bus_volume_db(0, db)


## ---- save game ----
static func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


static func save_game(money: int, mission_index: int, time_hour: float, pos: Vector3, yaw: float) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "money", money)
	cfg.set_value("game", "mission_index", mission_index)
	cfg.set_value("game", "time_hour", time_hour)
	cfg.set_value("game", "pos_x", pos.x)
	cfg.set_value("game", "pos_y", pos.y)
	cfg.set_value("game", "pos_z", pos.z)
	cfg.set_value("game", "yaw", yaw)
	cfg.save(SAVE_PATH)


static func load_game() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return {}
	return {
		"money": int(cfg.get_value("game", "money", 0)),
		"mission_index": int(cfg.get_value("game", "mission_index", 0)),
		"time_hour": float(cfg.get_value("game", "time_hour", 10.0)),
		"pos": Vector3(float(cfg.get_value("game", "pos_x", 0.0)),
			float(cfg.get_value("game", "pos_y", 0.0)),
			float(cfg.get_value("game", "pos_z", 0.0))),
		"yaw": float(cfg.get_value("game", "yaw", 0.0)),
	}
