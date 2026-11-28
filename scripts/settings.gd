class_name Settings
extends RefCounted
## Settings + save game, stored in user:// via ConfigFile.
## Graphics quality, sound volume, mouse sensitivity, day speed,
## touch-control visibility. Applied by Main / DayNight / SoundManager.
##
## v8 graphics presets (Phase 7): every preset field below is a REAL
## runtime lever, not a UI label. apply_preset() applies the global
## levers immediately (VSync, FPS cap, MSAA + resolution scale on the
## root viewport); apply_quality() applies the scene levers (sun shadow
## on/off + split mode + max distance + opacity, glow, fog, reflections,
## camera far, grass/vegetation instance counts + visibility distance,
## texture filtering). Main.apply_settings() already calls
## apply_quality() at boot and when leaving the Settings screen, so a
## preset change in the menu takes effect as soon as the player goes
## Back — no restart needed.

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
# v8 graphics detail fields (per-preset defaults in PRESETS below).
static var texture_quality: int = 1 # 0 low (nearest mipmaps), 1 medium (linear), 2 high (anisotropic)
static var msaa_level: int = 0 # 0 off, 2 = MSAA 2x, 4 = MSAA 4x
static var npc_density: float = 0.75 # 0.5..1.0: fraction of NPCs simulated at full rate (AI sleep distance)
static var object_density: float = 0.75 # 0.5..1.0: detail-prop LOD radius scale
static var vegetation_distance: float = 1000.0 # m: grass/tree MultiMesh visibility range
static var shadow_splits: int = 1 # 0 off, 1 orthogonal, 2 PSSM-2, 4 PSSM-4
static var fog_density_factor: float = 1.0 # 0.7..1.25: DayNight fog multiplier
static var cloud_density: float = 0.75 # 0.5..1.0: fraction of clouds shown
# v8 diagnostics: how many vegetation nodes / materials the last
# apply_quality() actually changed (0 = nothing applied).
static var vegetation_nodes_applied: int = 0
static var texture_materials_applied: int = 0

# v8 presets, index map (v5 indices 0..9 unchanged):
# [0 quality, 1 res_scale, 2 shadows, 3 view_dist, 4 grass, 5 reflection,
#  6 ao, 7 vsync, 8 fps_limit, 9 streaming_radius, 10 texture_quality,
#  11 msaa, 12 npc_density, 13 object_density, 14 vegetation_distance,
#  15 shadow_splits, 16 fog_factor, 17 cloud_density]
const PRESET_FIELDS := 18
const PRESETS: Dictionary = {
	0: [0, 0.6, 0, 1000.0, 0.25, 0, false, true, 30, 400.0, 0, 0, 0.5, 0.5, 600.0, 0, 0.7, 0.5],
	1: [1, 0.8, 1, 1500.0, 0.6, 1, false, true, 60, 600.0, 1, 0, 0.75, 0.75, 1000.0, 1, 1.0, 0.75],
	2: [2, 1.0, 2, 2500.0, 1.0, 1, true, true, 60, 800.0, 2, 2, 1.0, 1.0, 1600.0, 2, 1.1, 1.0],
	3: [3, 1.0, 2, 3500.0, 1.0, 2, true, true, 0, 1000.0, 2, 4, 1.0, 1.0, 2500.0, 4, 1.25, 1.0],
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
	texture_quality = int(p[10])
	msaa_level = int(p[11])
	npc_density = float(p[12])
	object_density = float(p[13])
	vegetation_distance = float(p[14])
	shadow_splits = int(p[15])
	fog_density_factor = float(p[16])
	cloud_density = float(p[17])
	# Global levers take effect immediately (no restart, no scene
	# needed); scene levers follow via apply_quality() at the next
	# apply_settings() call (boot / leaving the Settings screen).
	apply_rendering_now()


## v8: apply the preset levers that need no scene nodes, right now.
## VSync, FPS cap, MSAA + bilinear resolution scale on the root viewport.
## Safe to call headless / before the scene exists (guards everything).
static func apply_rendering_now() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = fps_limit
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		var vp := (loop as SceneTree).root
		if vp and is_instance_valid(vp):
			RenderingServer.viewport_set_msaa_3d(vp.get_viewport_rid(), _msaa_enum(msaa_level))
			if resolution_scale < 0.999:
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
				vp.scaling_3d_scale = resolution_scale
			else:
				vp.scaling_3d_scale = 1.0


static func _msaa_enum(level: int) -> RenderingServer.ViewportMSAA:
	match level:
		2:
			return RenderingServer.VIEWPORT_MSAA_2X
		4:
			return RenderingServer.VIEWPORT_MSAA_4X
		_:
			return RenderingServer.VIEWPORT_MSAA_DISABLED


## v8: AI sleep distance for WorldStreaming, scaled by npc_density.
## Low density = NPCs/AI sleep sooner (cheaper); Ultra = simulate far.
## NOTE: no NPC is ever hidden or removed for density — all 27 NPCs
## are needed by missions. Density only changes *simulation* distance.
static func ai_sleep_distance() -> float:
	return 180.0 + 270.0 * npc_density # 315 / 382 / 450 / 450 m


## v8: detail-prop LOD radius for WorldStreaming, scaled by object_density.
static func detail_radius() -> float:
	return streaming_radius * (0.4 + 0.3 * object_density)


## v8: one-line human summary of what a preset changes (Settings UI /
## reports). Every item here is a lever apply_preset/apply_quality
## actually sets — no label-only entries.
static func describe_preset(q: int = -1) -> String:
	var i := clampi(quality if q < 0 else q, 0, 3)
	var p: Array = PRESETS[i]
	return "%s: res %.0f%%, shadows %s, far %dm, grass %.0f%%, MSAA %dx, tex %d, NPC sim %.0f%%, stream %dm, FPS %s" % [
		PRESET_NAMES[i], float(p[1]) * 100.0,
		"off" if int(p[2]) == 0 else ("low" if int(p[2]) == 1 else "high"),
		int(p[3]), float(p[4]) * 100.0, int(p[11]), int(p[10]),
		float(p[12]) * 100.0, int(p[9]),
		"uncapped" if int(p[8]) == 0 else str(int(p[8]))]


## v8: validate all 4 presets. Returns {"ok": bool, "failures": Array}.
## Used by the self-test (see STREAM-D report for the _check lines).
static func validate_presets() -> Dictionary:
	var failures: Array[String] = []
	if PRESETS.size() != 4:
		failures.append("preset count != 4")
	var prev_far := 0.0
	var prev_res := 0.0
	for q in range(4):
		if not PRESETS.has(q):
			failures.append("preset %d missing" % q)
			continue
		var p: Array = PRESETS[q]
		if p.size() != PRESET_FIELDS:
			failures.append("preset %d has %d fields, want %d" % [q, p.size(), PRESET_FIELDS])
			continue
		if int(p[0]) != q:
			failures.append("preset %d quality field is %d" % [q, int(p[0])])
		if float(p[1]) <= 0.0 or float(p[1]) > 1.0:
			failures.append("preset %d resolution_scale out of range" % q)
		if int(p[2]) < 0 or int(p[2]) > 2:
			failures.append("preset %d shadow_quality out of range" % q)
		if float(p[3]) < prev_far:
			failures.append("preset %d view distance regresses" % q)
		if float(p[1]) < prev_res:
			failures.append("preset %d resolution scale regresses" % q)
		if float(p[4]) <= 0.0 or float(p[4]) > 1.0:
			failures.append("preset %d grass_density out of range" % q)
		if int(p[11]) not in [0, 2, 4]:
			failures.append("preset %d msaa not 0/2/4" % q)
		if int(p[15]) not in [0, 1, 2, 4]:
			failures.append("preset %d shadow_splits not 0/1/2/4" % q)
		if int(p[8]) < 0:
			failures.append("preset %d fps_limit negative" % q)
		if float(p[12]) <= 0.0 or float(p[12]) > 1.0 or float(p[13]) <= 0.0 or float(p[13]) > 1.0:
			failures.append("preset %d density out of range" % q)
		prev_far = float(p[3])
		prev_res = float(p[1])
	# Live check: every preset must apply and change the fields.
	var saved_q := quality
	for q in range(4):
		apply_preset(q)
		if view_distance != float((PRESETS[q] as Array)[3]):
			failures.append("preset %d did not apply view_distance" % q)
		if msaa_level != int((PRESETS[q] as Array)[11]):
			failures.append("preset %d did not apply msaa" % q)
	apply_preset(saved_q)
	return {"ok": failures.is_empty(), "failures": failures}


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
	# v8 detail fields.
	texture_quality = clampi(int(cfg.get_value("graphics", "texture_quality", p[10])), 0, 2)
	msaa_level = int(cfg.get_value("graphics", "msaa_level", p[11]))
	if msaa_level not in [0, 2, 4]:
		msaa_level = 0
	npc_density = clampf(float(cfg.get_value("graphics", "npc_density", p[12])), 0.1, 1.0)
	object_density = clampf(float(cfg.get_value("graphics", "object_density", p[13])), 0.1, 1.0)
	vegetation_distance = float(cfg.get_value("graphics", "vegetation_distance", p[14]))
	shadow_splits = int(cfg.get_value("graphics", "shadow_splits", p[15]))
	if shadow_splits not in [0, 1, 2, 4]:
		shadow_splits = 1
	fog_density_factor = clampf(float(cfg.get_value("graphics", "fog_density_factor", p[16])), 0.3, 2.0)
	cloud_density = clampf(float(cfg.get_value("graphics", "cloud_density", p[17])), 0.1, 1.0)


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
	cfg.set_value("graphics", "texture_quality", texture_quality)
	cfg.set_value("graphics", "msaa_level", msaa_level)
	cfg.set_value("graphics", "npc_density", npc_density)
	cfg.set_value("graphics", "object_density", object_density)
	cfg.set_value("graphics", "vegetation_distance", vegetation_distance)
	cfg.set_value("graphics", "shadow_splits", shadow_splits)
	cfg.set_value("graphics", "fog_density_factor", fog_density_factor)
	cfg.set_value("graphics", "cloud_density", cloud_density)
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


## Apply quality to the world: shadows, glow, fog, camera far, MSAA,
## resolution scale, reflections, grass/vegetation density + distance,
## texture filtering. v5: quality 0..3 (Low/Medium/High/Ultra); shadow
## quality, view distance, VSync and FPS limit are applied from the
## preset fields. v8: every field above is applied here (or in
## apply_rendering_now); nothing is label-only.
static func apply_quality(world_env: WorldEnvironment, sun: DirectionalLight3D, player_cam: Camera3D, car_cam: Camera3D) -> void:
	var env := world_env.environment if world_env else null
	apply_rendering_now()
	# --- shadows: off / orthogonal / PSSM-2 / PSSM-4, distance + opacity.
	if sun:
		if shadow_quality == 0 or shadow_splits == 0:
			sun.shadow_enabled = false
		else:
			sun.shadow_enabled = true
			match shadow_splits:
				2:
					sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
				4:
					sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
				_:
					sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			sun.directional_shadow_max_distance = 260.0 if shadow_quality == 1 else (500.0 if quality == 2 else 800.0)
			sun.shadow_opacity = 0.75 if shadow_quality == 1 else 1.0
	# --- environment: glow, fog (off on Low), reflections, AO.
	if env:
		if quality == 0:
			env.glow_enabled = false
			env.fog_enabled = false
		else:
			env.glow_enabled = true
			env.glow_intensity = 0.35 if quality == 1 else (0.5 if quality == 2 else 0.65)
			env.fog_enabled = true
		# Reflections: off on Low, sky reflections on High/Ultra.
		# (SSR/SSAO are Forward+ only; setting them is harmless in the
		# GL Compatibility renderer used on Android.)
		env.ssr_enabled = reflection_quality >= 2
		env.ssao_enabled = ambient_occlusion and quality >= 2
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if reflection_quality >= 1 else Environment.REFLECTION_SOURCE_DISABLED
	# --- cameras: far plane + MSAA + resolution scale on the player viewport.
	for cam in [player_cam, car_cam]:
		if cam:
			cam.far = view_distance
	if player_cam:
		var vp := player_cam.get_viewport()
		if vp:
			RenderingServer.viewport_set_msaa_3d(vp.get_viewport_rid(), _msaa_enum(msaa_level))
			if resolution_scale < 0.999:
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
				vp.scaling_3d_scale = resolution_scale
			else:
				vp.scaling_3d_scale = 1.0
	# --- vegetation + texture filtering need the scene tree.
	var root: Node = null
	if world_env:
		var tree := world_env.get_tree()
		if tree:
			root = tree.current_scene
	if root:
		_apply_vegetation(root)
		_apply_texture_filter(root)


## v8: grass density + vegetation distance on the world's MultiMesh
## vegetation. MultiMesh.visible_instance_count lives on the MultiMesh
## resource (not the instance node); visibility_range_end lives on the
## GeometryInstance3D. First call records the full instance count in
## node metadata so re-applying a preset never compounds the cut.
static func _apply_vegetation(root: Node) -> void:
	vegetation_nodes_applied = 0
	var veg_names := ["Grass", "Flowers", "Bushes", "RoadsideGrass"]
	for veg_name in veg_names:
		var node := root.find_child(veg_name, true, false) as MultiMeshInstance3D
		if node == null or node.multimesh == null:
			continue
		if not node.has_meta("v8_total_instances"):
			node.set_meta("v8_total_instances", node.multimesh.instance_count)
		var total := int(node.get_meta("v8_total_instances"))
		node.multimesh.visible_instance_count = maxi(1, int(float(total) * grass_density))
		node.visibility_range_end = vegetation_distance
		vegetation_nodes_applied += 1
	# v9: grass system chunks / hero lawns / flowers / ground cover /
	# undergrowth — same density scaling as the older vegetation.
	# Distance cull ONLY on nodes with a small AABB (500 m chunks and
	# 32 m hero lawns). V9Flowers / V9GroundCover / V9Undergrowth are
	# map- or zone-spanning nodes: visibility_range_end is measured
	# from the AABB centre, so a range cull would hide them whole
	# whenever the player is far from the map centre — they get 0.0
	# (no distance cull). (First call records the full instance count
	# in node metadata so re-applying a preset never compounds the cut.)
	for node in _find_multimeshes(root):
		var nm := node.name
		if nm.begins_with("V9"):
			if node.multimesh == null:
				continue
			if not node.has_meta("v9_total_instances"):
				node.set_meta("v9_total_instances", node.multimesh.instance_count)
			var total9 := int(node.get_meta("v9_total_instances"))
			node.multimesh.visible_instance_count = maxi(1, int(float(total9) * grass_density))
			if nm.begins_with("V9GrassChunk") or nm.begins_with("V9HeroGrass"):
				node.visibility_range_end = vegetation_distance
			else:
				node.visibility_range_end = 0.0
			vegetation_nodes_applied += 1
	# Trees: every MultiMeshInstance3D whose name mentions a tree gets
	# the same distance cull (count unchanged — only draw distance).
	for node in _find_multimeshes(root):
		if "tree" in node.name.to_lower() or "palm" in node.name.to_lower():
			node.visibility_range_end = vegetation_distance
			vegetation_nodes_applied += 1


static func _find_multimeshes(root: Node) -> Array[MultiMeshInstance3D]:
	var out: Array[MultiMeshInstance3D] = []
	var stack: Array[Node] = [root]
	var scanned := 0
	while not stack.is_empty() and scanned < 20000:
		var n: Node = stack.pop_back()
		scanned += 1
		if n is MultiMeshInstance3D:
			out.append(n as MultiMeshInstance3D)
		for c in n.get_children():
			stack.append(c)
	return out


## v8: texture filtering per preset. Low = nearest mipmaps (fast,
## crunchy), Medium = linear mipmaps, High/Ultra = anisotropic.
## Only BaseMaterial3D materials are touched; ShaderMaterials (wind
## shader) and materials already at the target filter are skipped.
## Bounded scan (20000 nodes) so a preset switch never stalls.
static func _apply_texture_filter(root: Node) -> void:
	texture_materials_applied = 0
	var target := BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	if texture_quality == 1:
		target = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	elif texture_quality >= 2:
		target = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var stack: Array[Node] = [root]
	var scanned := 0
	var seen: Dictionary = {}
	while not stack.is_empty() and scanned < 20000:
		var n: Node = stack.pop_back()
		scanned += 1
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			for mat in [mi.material_override, mi.get_active_material(0)]:
				if mat is BaseMaterial3D and not seen.has(mat.get_instance_id()):
					seen[mat.get_instance_id()] = true
					var bm := mat as BaseMaterial3D
					if bm.texture_filter != target:
						bm.texture_filter = target
						texture_materials_applied += 1
		for c in n.get_children():
			stack.append(c)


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
