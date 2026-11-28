class_name HUD
extends CanvasLayer
## v4-UI HUD (redesign): dark glassmorphism, minimal clutter.
## Top-left: avatar + money + health. Top-centre: compact collapsible
## mission pill. Top-right: circular real-3D minimap + ONE Quick Menu
## button under it (no permanent Pause/Map/Phone/Settings/Camera/Touch
## buttons). Bottom-left: virtual joystick. Bottom-centre: ONE context
## button, only when an action is available. Bottom-right: Jump / Sprint /
## Crouch (+ weapon controls when armed). Driving replaces the on-foot
## cluster with steering / gas / brake / reverse / handbrake / horn.
## FPS is hidden unless Settings.show_fps (debug only).

var time_label: Label
var money_label: Label
var health_label: Label
var health_bar: ProgressBar
var weather_label: Label
var wanted_label: Label
var speed_label: Label
var in_car_label: Label
var vehicle_info_label: Label
var mission_title: Label
var mission_desc: Label
var mission_dist: Label
var mission_label: Label
var marker_label: Label
var toast_label: Label
var touch_controls: Control
var touch_zones: TouchZones
var joystick: FloatingJoystick
var status_panel: PanelContainer
var minimap: CircularMinimap
var minimap_zoom_out: Button
var minimap_zoom_in: Button
var full_map: FullMap
var death_panel: PanelContainer
var bengali_font: Font = null
var toast_timer: float = 0.0
var _wet_applied: bool = false
var fps_label: Label
var gun_label: Label
var ammo_label: Label
var swim_label: Label
var context_button: Button
var atm_panel: PanelContainer
var atm_info: Label
var atm_history: Label
var bank_panel: PanelContainer
var bank_info: Label
var bank_history_label: Label
var inventory_panel: PanelContainer
var inventory_text: Label
var inventory_grid: GridContainer
var phone_panel: PanelContainer
var phone_content: VBoxContainer
var phone_tab: String = "shop"
var quick_menu_button: Button
var quick_menu_dim: Control
var quick_menu_panel: PanelContainer
var driving_controls: Control
var weapon_controls: Control
var onfoot_controls: Control
var fire_button: Button
var crosshair: Label
var mission_banner: PanelContainer
var mission_collapsed: bool = false
var ui_root: Control
var _context_kind: String = ""
var _bird_timer: float = 20.0
var _ui_timer: float = 0.0
var _minimap_d: float = 170.0
# v11: health bar gradient (vertical sheen) + glow. The gradient hue
# follows health (green -> amber -> red); the fill is a
# GradientTexture2D in a StyleBoxTexture so the sheen runs top->bottom
# and never depends on the fill width.
var _health_gradient: Gradient = null
var _health_fill_tex: StyleBoxTexture = null
var _health_bucket: int = -1

var player: Player = null
var cars: Array = []
var npcs: Array = []
var missions: MissionManager = null
var world: WorldBuilder = null


class FloatingJoystick:
	extends Control
	var value: Vector2 = Vector2.ZERO
	var dragging: bool = false
	var drag_id: int = -1
	var base_pos: Vector2 = Vector2.ZERO
	var base_radius: float = 80.0
	var knob_radius: float = 34.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var centre := base_pos if dragging else Vector2(150, size.y - 170)
		var ring := Color(0.25, 0.7, 1.0, 0.9)
		draw_circle(centre, base_radius, Color(0.05, 0.1, 0.2, 0.55))
		draw_arc(centre, base_radius, 0, TAU, 48, ring, 3.0)
		draw_arc(centre, base_radius - 6.0, 0, TAU, 48, Color(0.25, 0.7, 1.0, 0.25), 1.5)
		for dir in [Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)]:
			var d: Vector2 = dir
			var tip: Vector2 = centre + d * (base_radius - 12.0)
			var side: Vector2 = Vector2(-d.y, d.x) * 7.0
			draw_colored_polygon(PackedVector2Array([tip, tip - d * 12.0 + side, tip - d * 12.0 - side]), Color(1, 1, 1, 0.75))
		var knob := centre + (value * (base_radius - knob_radius) if dragging else Vector2.ZERO)
		draw_circle(knob, knob_radius, Color(0.85, 0.88, 0.95, 0.85))
		draw_arc(knob, knob_radius, 0, TAU, 32, Color(1, 1, 1, 0.9), 2.0)

	func _update_from_pos(pos: Vector2) -> void:
		var offset := pos - base_pos
		if offset.length() > base_radius - knob_radius:
			offset = offset.normalized() * (base_radius - knob_radius)
		value = offset / (base_radius - knob_radius)
		Game.joy_vector = value
		queue_redraw()

	## v8: input is routed by TouchZones (split-screen zones); the
	## joystick no longer consumes gui input itself, so it must not
	## block the camera-drag area or the minimap underneath it.
	func touch_begin(pos: Vector2, index: int) -> bool:
		if dragging:
			return false
		dragging = true
		drag_id = index
		base_pos = pos
		_update_from_pos(pos)
		return true

	func touch_drag(pos: Vector2, index: int) -> void:
		if dragging and index == drag_id:
			_update_from_pos(pos)

	func touch_end(index: int) -> void:
		if dragging and index == drag_id:
			dragging = false
			drag_id = -1
			value = Vector2.ZERO
			Game.joy_vector = Vector2.ZERO
			queue_redraw()

	func reset() -> void:
		dragging = false
		drag_id = -1
		value = Vector2.ZERO
		Game.joy_vector = Vector2.ZERO
		queue_redraw()


class FullMap:
	extends Control
	var map_view: MapView
	var dist_label: Label
	var zoom: float = 1.0
	var scale_bar: ColorRect
	var scale_label: Label
	var compass_label: Label
	var legend_panel: PanelContainer
	var mission_card: PanelContainer
	var mission_card_title: Label
	var mission_card_dist: Label
	var on_menu_pressed: Callable = Callable() # v10: set by HUD (open Quick Menu)
	var on_visibility_changed: Callable = Callable() # v10: set by HUD (hide minimap etc. while open)
	var _dragging: bool = false
	var _drag_start: Vector2 = Vector2.ZERO
	var _drag_moved: float = 0.0
	var _pan_start: Vector2 = Vector2.ZERO
	var _dim: ColorRect = null

	func _ready() -> void:
		# v10 fix: keep_offsets=false — the default (true) froze the
		# rect at the 0x0 size the Control has when it is created, so
		# the full-screen map stayed (0, 0) forever (seen in tour
		# v10_4: only the title/mission-card fragments showed).
		set_anchors_preset(Control.PRESET_FULL_RECT, false)
		mouse_filter = Control.MOUSE_FILTER_STOP
		visible = false
		var dim := ColorRect.new()
		dim.color = Color(0, 0, 0, 0.75)
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dim.set_anchors_preset(Control.PRESET_FULL_RECT, false)
		add_child(dim)
		_dim = dim
		map_view = MapView.new()
		map_view.show_labels = true
		add_child(map_view)
		var title := Label.new()
		title.text = "MAP — RAKIBUL CITY"
		title.set_anchors_preset(Control.PRESET_CENTER_TOP)
		title.position = Vector2(-250, 10)
		title.size = Vector2(500, 36)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 24)
		add_child(title)
		var subtitle := Label.new()
		subtitle.text = "Tap map to place a marker  •  Drag to pan  •  +/- to zoom"
		subtitle.set_anchors_preset(Control.PRESET_CENTER_TOP)
		subtitle.position = Vector2(-250, 44)
		subtitle.size = Vector2(500, 24)
		subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		subtitle.add_theme_font_size_override("font_size", 15)
		subtitle.add_theme_color_override("font_color", Color(0.8, 0.85, 0.95))
		add_child(subtitle)
		dist_label = Label.new()
		dist_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
		dist_label.position = Vector2(-250, 68)
		dist_label.size = Vector2(500, 30)
		dist_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dist_label.add_theme_font_size_override("font_size", 20)
		dist_label.add_theme_color_override("font_color", Color(1, 0.6, 0.4))
		add_child(dist_label)
		# v10: mission card (top-left) — mission + distance + walk ETA.
		mission_card = PanelContainer.new()
		mission_card.set_anchors_preset(Control.PRESET_TOP_LEFT)
		mission_card.position = Vector2(12, 96)
		mission_card.custom_minimum_size = Vector2(300, 0)
		mission_card.add_theme_stylebox_override("panel", UITheme.panel_style(12, 0.85))
		add_child(mission_card)
		var mv := VBoxContainer.new()
		mv.add_theme_constant_override("separation", 2)
		mission_card.add_child(mv)
		mission_card_title = Label.new()
		mission_card_title.text = "MISSION"
		mission_card_title.add_theme_font_size_override("font_size", 18)
		mission_card_title.add_theme_color_override("font_color", Color(1, 0.85, 0.2))
		mv.add_child(mission_card_title)
		mission_card_dist = Label.new()
		mission_card_dist.text = ""
		mission_card_dist.add_theme_font_size_override("font_size", 16)
		mission_card_dist.add_theme_color_override("font_color", Color(0.7, 0.9, 1.0))
		mv.add_child(mission_card_dist)
		# v10: north compass (top-right, above the side buttons).
		compass_label = Label.new()
		compass_label.text = "N ↑"
		compass_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		compass_label.position = Vector2(-72, 96)
		compass_label.size = Vector2(60, 44)
		compass_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		compass_label.add_theme_font_size_override("font_size", 24)
		compass_label.add_theme_color_override("font_color", Color(1, 1, 1))
		add_child(compass_label)
		# v10: side buttons (reference: Layers / Legend / Quests / Menu).
		_add_side_button("Layers", Vector2(-172, 150), func():
			map_view.show_labels = not map_view.show_labels)
		_add_side_button("Legend", Vector2(-172, 208), func():
			legend_panel.visible = not legend_panel.visible)
		_add_side_button("Quests", Vector2(-172, 266), func():
			mission_card.visible = not mission_card.visible)
		_add_side_button("Menu", Vector2(-172, 324), func():
			hide_map()
			if on_menu_pressed.is_valid():
				on_menu_pressed.call())
		# v10: legend panel (hidden by default; toggled by Legend).
		legend_panel = PanelContainer.new()
		legend_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		legend_panel.position = Vector2(-196, 378)
		legend_panel.custom_minimum_size = Vector2(184, 0)
		legend_panel.add_theme_stylebox_override("panel", UITheme.panel_style(10, 0.88))
		legend_panel.visible = false
		add_child(legend_panel)
		var lv := VBoxContainer.new()
		lv.add_theme_constant_override("separation", 2)
		legend_panel.add_child(lv)
		var lt := Label.new()
		lt.text = "LEGEND"
		lt.add_theme_font_size_override("font_size", 16)
		lt.add_theme_color_override("font_color", Color(1, 0.85, 0.2))
		lv.add_child(lt)
		for k in MapView.labelled_kinds():
			var st := MapView.poi_style(k)
			var row := Label.new()
			row.text = "%s  %s" % [String(st["letter"]), k.capitalize()]
			row.add_theme_font_size_override("font_size", 15)
			lv.add_child(row)
		var extra := Label.new()
		extra.text = "◆  Mission\n●  Marker (red pin)\n▲  YOU\n|  Building height (taller bar = taller building)"
		extra.add_theme_font_size_override("font_size", 15)
		lv.add_child(extra)
		# v10: scale bar (bottom-left; width = 500 m at current zoom).
		scale_label = Label.new()
		scale_label.text = "500 m"
		scale_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		scale_label.position = Vector2(16, -64)
		scale_label.size = Vector2(120, 24)
		scale_label.add_theme_font_size_override("font_size", 16)
		add_child(scale_label)
		scale_bar = ColorRect.new()
		scale_bar.color = Color(1, 1, 1, 0.9)
		scale_bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		scale_bar.position = Vector2(16, -36)
		scale_bar.size = Vector2(100, 6)
		add_child(scale_bar)
		_add_map_button("+", Vector2(-190, -70), func(): zoom = clampf(zoom * 1.5, 1.0, 6.0), 64)
		_add_map_button("-", Vector2(-120, -70), func(): zoom = clampf(zoom / 1.5, 1.0, 6.0), 64)
		_add_map_button("Clear marker", Vector2(-40, -70), func(): Game.clear_marker(), 170)
		_add_map_button("Close (Esc)", Vector2(140, -70), func(): hide_map(), 130)

	func _add_side_button(text: String, pos: Vector2, on_press: Callable) -> void:
		var b := Button.new()
		b.text = text
		b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		b.position = pos
		b.size = Vector2(160, 48)
		UITheme.apply_button(b, 17)
		b.pressed.connect(on_press)
		HUD.press_feedback(b)
		add_child(b)

	func _add_map_button(text: String, pos: Vector2, on_press: Callable, width: float = 110.0) -> void:
		var b := Button.new()
		b.text = text
		b.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		b.position = pos
		b.size = Vector2(width, 52)
		UITheme.apply_button(b, 18)
		b.pressed.connect(on_press)
		HUD.press_feedback(b)
		add_child(b)

	func show_map() -> void:
		visible = true
		zoom = 1.0
		map_view.reset_pan()
		_layout()
		print("[MAPDBG] show_map size=%s vp=%s map_view pos=%s size=%s" % [size, get_viewport_rect().size, map_view.position, map_view.size])
		if on_visibility_changed.is_valid():
			on_visibility_changed.call(true)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	func hide_map() -> void:
		visible = false
		_dragging = false
		if on_visibility_changed.is_valid():
			on_visibility_changed.call(false)
		if not Game.in_menu and not Game.paused and not DisplayServer.is_touchscreen_available():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	func _layout() -> void:
		# v10 fix: never trust the inherited size — force the real
		# viewport size every layout pass (the (0, 0) anchor bug).
		var vp := get_viewport_rect().size
		if size != vp:
			size = vp
		if _dim != null:
			_dim.set_anchors_preset(Control.PRESET_FULL_RECT, false)
		if map_view == null:
			return
		var s := minf(size.x, size.y) - 120.0
		map_view.position = Vector2((size.x - s) * 0.5, 90.0)
		map_view.size = Vector2(s, s)
		map_view.zoom = zoom

	## v10: metres shown per map pixel at the current zoom.
	func _map_scale() -> float:
		return (map_view.size.x * 0.5 / TerrainMath.HALF) * zoom

	## v10: tap = place/move marker; drag = pan (zoomed-in only in
	## effect — at zoom 1 the pan is clamped so the map can't be lost).
	## A press alone never places a marker: only a release that barely
	## moved counts as a tap, so a pan drag never drops a stray marker.
	func _gui_input(event: InputEvent) -> void:
		if not visible:
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_dragging = true
				_drag_start = event.position
				_drag_moved = 0.0
				_pan_start = map_view.pan_offset
			else:
				if _dragging and _drag_moved < 12.0 and map_view.get_global_rect().has_point(event.position):
					var local: Vector2 = event.position - map_view.global_position
					var w := map_view.map_to_world(local)
					Game.set_marker(Vector3(w.x, 0, w.y))
				_dragging = false
		elif event is InputEventScreenTouch:
			if event.pressed:
				_dragging = true
				_drag_start = event.position
				_drag_moved = 0.0
				_pan_start = map_view.pan_offset
			else:
				if _dragging and _drag_moved < 12.0 and map_view.get_global_rect().has_point(event.position):
					var local2: Vector2 = event.position - map_view.global_position
					var w2 := map_view.map_to_world(local2)
					Game.set_marker(Vector3(w2.x, 0, w2.y))
				_dragging = false
		elif event is InputEventMouseMotion and _dragging:
			_drag_moved += event.relative.length()
			# Pan from the total drag offset (not per-event relative).
			var total: Vector2 = event.position - _drag_start
			map_view.pan_offset = (_pan_start - total / maxf(_map_scale(), 0.001)).limit_length(1500.0)
		elif event is InputEventScreenDrag and _dragging:
			_drag_moved += event.relative.length()
			var total2: Vector2 = event.position - _drag_start
			map_view.pan_offset = (_pan_start - total2 / maxf(_map_scale(), 0.001)).limit_length(1500.0)

	## v10: mission card + scale bar, refreshed while the map is open.
	## Walk ETA assumes ~5 km/h on foot (83 m/min).
	func update_mission_card() -> void:
		if mission_card_title == null:
			return
		var head := Game.mission_text.split("\n")[0] if not Game.mission_text.is_empty() else "No active mission"
		mission_card_title.text = head
		if Game.mission_text.is_empty():
			mission_card_dist.text = ""
		else:
			var d := int(Game.mission_distance)
			var eta := int(ceil(d / 83.0))
			mission_card_dist.text = "%d m  •  ETA ~%d min (walk)" % [d, maxi(eta, 1)]

	func _process(_delta: float) -> void:
		if not visible:
			return
		_layout()
		if Game.marker_active:
			dist_label.text = "Marker: %d metres" % int(Game.marker_distance)
		else:
			dist_label.text = "No marker — tap the map"
		if scale_bar != null:
			scale_bar.size.x = clampf(500.0 * _map_scale(), 20.0, map_view.size.x * 0.9)
		update_mission_card()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if ResourceLoader.exists("res://fonts/NotoSansBengali.ttf"):
		bengali_font = load("res://fonts/NotoSansBengali.ttf") as Font
	layer = 10
	ui_root = Control.new()
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ui_root)
	_apply_ui_scale()
	_build_top_left()
	_build_mission_banner()
	_build_minimap()
	_build_speedometer()
	_build_context_button()
	_build_toast_and_crosshair()
	_build_touch_controls()
	_build_driving_controls()
	_build_weapon_controls()
	_build_death_panel()
	_build_atm_panel()
	_build_bank_panel()
	_build_inventory_panel()
	_build_phone_panel()
	_build_quick_menu()
	full_map = FullMap.new()
	full_map.on_menu_pressed = func(): toggle_quick_menu()
	# v10 fix: the circular minimap + its zoom buttons + the Menu button
	# are added to ui_root AFTER full_map, so they rendered ON TOP of
	# the expanded map (tour v10_4). Hide them while the map is open.
	full_map.on_visibility_changed = func(open: bool) -> void:
		if minimap != null:
			minimap.visible = not open
		if minimap_zoom_out != null:
			minimap_zoom_out.visible = not open
		if minimap_zoom_in != null:
			minimap_zoom_in.visible = not open
		if quick_menu_button != null:
			quick_menu_button.visible = not open
	ui_root.add_child(full_map)
	Game.toast_changed.connect(_on_toast)
	Game.mission_changed.connect(_on_mission)
	Game.inventory_changed.connect(_refresh_inventory_text)
	Game.bank_changed.connect(_refresh_bank_text)
	get_viewport().size_changed.connect(_on_viewport_resized)


func _apply_ui_scale() -> void:
	var s := clampf(Settings.ui_scale, 0.8, 1.3)
	var vp := get_viewport().get_visible_rect().size
	ui_root.pivot_offset = vp * 0.5
	ui_root.scale = Vector2(s, s)


func _on_viewport_resized() -> void:
	_apply_ui_scale()
	_layout_minimap()


func _make_label(parent: Control, text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	_apply_font(l, font_size)
	_add_shadow(l)
	parent.add_child(l)
	return l


func _apply_font(l: Control, font_size: int) -> void:
	l.add_theme_font_size_override("font_size", font_size)
	if bengali_font:
		l.add_theme_font_override("font", bengali_font)


func _add_shadow(l: Label) -> void:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)


## v11: display treatment for the time / money readouts (the only
## font in the repo is NotoSansBengali, so there is no separate Latin
## display font to switch to): heavy outline + strong shadow so the
## numbers stay readable over any background.
func _display_label_style(l: Label) -> void:
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)


## v11: press feedback for every HUD button (glass style comes from
## UITheme). Scale 0.93 on press, back to 1.0 on release; the pivot
## is set from the live size at press time so container-laid-out
## buttons animate around their own centre. Static so the FullMap
## inner class can use it too.
static func press_feedback(b: Button) -> void:
	b.button_down.connect(func():
		b.pivot_offset = b.size * 0.5
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(0.93, 0.93), 0.06))
	b.button_up.connect(func():
		var tw2 := b.create_tween()
		tw2.tween_property(b, "scale", Vector2.ONE, 0.09))


func _icon_button(parent: Control, icon: String, caption: String, pos: Vector2, bsize: Vector2, bg: Color, border: Color, font_size: int, on_press: Callable, hold: bool = false, anchor: int = 0) -> Button:
	# anchor: 0 = top-left, 1 = bottom-right, 2 = centre-bottom,
	# 3 = bottom-left. NOTE: position is set BEFORE add_child — in
	# Godot 4, setting `position` on an already-parented control
	# subtracts anchor*parent_size again, so anchored offsets must be
	# set via offset_left/offset_top (see _layout_minimap) or before
	# the control has a parent.
	var b := Button.new()
	match anchor:
		1:
			b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		2:
			b.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		3:
			b.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	b.position = pos
	b.size = bsize
	b.text = ""
	var normal := UITheme.round_style(bg, bsize.x, border, 2)
	var pressed := UITheme.round_style(Color(1, 1, 1, 0.4), bsize.x, border, 2)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", normal)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if not icon.is_empty():
		# Glyph fills exactly the button: default (0,0) anchors, NO
		# FULL_RECT preset — with 0..1 anchors, setting `size` doubles
		# the effective size (anchor span + offset span).
		var g := IconGlyph.new(icon)
		g.position = Vector2(0, -6 if not caption.is_empty() else 0)
		g.size = bsize
		b.add_child(g)
	if not caption.is_empty():
		var cap := Label.new()
		cap.text = caption
		cap.position = Vector2(0, bsize.y - 22)
		cap.size = Vector2(bsize.x, 20)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.add_theme_font_size_override("font_size", font_size)
		cap.add_theme_color_override("font_color", Color(1, 1, 1, 0.95))
		cap.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
		cap.add_theme_constant_override("shadow_offset_x", 1)
		cap.add_theme_constant_override("shadow_offset_y", 1)
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(cap)
	if hold:
		b.button_down.connect(func(): on_press.call(true))
		b.button_up.connect(func(): on_press.call(false))
	else:
		b.pressed.connect(on_press)
	press_feedback(b)
	parent.add_child(b)
	return b


func _text_button(parent: Control, text: String, on_press: Callable, min_size: Vector2 = Vector2(200, 48), font_size: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	UITheme.apply_button(b, font_size)
	b.pressed.connect(on_press)
	press_feedback(b)
	parent.add_child(b)
	return b


# ------------------------------------------------------------------ top-left
func _build_top_left() -> void:
	var avatar := PanelContainer.new()
	avatar.set_anchors_preset(Control.PRESET_TOP_LEFT)
	avatar.position = Vector2(12, 10)
	avatar.custom_minimum_size = Vector2(52, 52)
	var av_style := StyleBoxFlat.new()
	av_style.bg_color = Color(0.25, 0.45, 0.9, 0.9)
	av_style.set_corner_radius_all(26)
	av_style.border_color = Color(1, 1, 1, 0.6)
	av_style.set_border_width_all(2)
	avatar.add_theme_stylebox_override("panel", av_style)
	ui_root.add_child(avatar)
	var av_label := Label.new()
	av_label.text = "R"
	av_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	av_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	av_label.add_theme_font_size_override("font_size", 28)
	av_label.add_theme_color_override("font_color", Color(1, 1, 1))
	avatar.add_child(av_label)
	var status := PanelContainer.new()
	status_panel = status
	status.set_anchors_preset(Control.PRESET_TOP_LEFT)
	status.position = Vector2(72, 10)
	status.custom_minimum_size = Vector2(230, 122)
	status.add_theme_stylebox_override("panel", UITheme.panel_style(12, 0.62))
	ui_root.add_child(status)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 2)
	status.add_child(sv)
	time_label = _make_label(sv, "10:08 AM", 22)
	_display_label_style(time_label)
	money_label = _make_label(sv, "$0", 20)
	_display_label_style(money_label)
	money_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.4))
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 8)
	sv.add_child(hrow)
	health_label = _make_label(hrow, "Health 100", 18)
	health_label.add_theme_color_override("font_color", Color(1.0, 0.5, 0.7))
	health_bar = ProgressBar.new()
	health_bar.min_value = 0
	health_bar.max_value = 100
	health_bar.value = 100
	health_bar.show_percentage = false
	health_bar.custom_minimum_size = Vector2(105, 14)
	health_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var hb_bg := StyleBoxFlat.new()
	hb_bg.bg_color = Color(0, 0, 0, 0.6)
	hb_bg.set_corner_radius_all(7)
	# v11: gradient fill — vertical light->dark sheen whose hue follows
	# health, plus a glow shadow in the same hue. The texture is
	# stretched to the fill rect, so a vertical gradient is invariant
	# to the fill width (a horizontal gradient would show the wrong
	# colour at low health).
	_health_gradient = Gradient.new()
	_health_gradient.set_color(0, Color(0.55, 1.0, 0.6))
	_health_gradient.set_color(1, Color(0.2, 0.9, 0.3))
	var hb_tex := GradientTexture2D.new()
	hb_tex.gradient = _health_gradient
	hb_tex.width = 64
	hb_tex.height = 64
	hb_tex.fill = GradientTexture2D.FILL_LINEAR
	hb_tex.fill_from = Vector2(0.5, 0.0)
	hb_tex.fill_to = Vector2(0.5, 1.0)
	_health_fill_tex = StyleBoxTexture.new()
	_health_fill_tex.texture = hb_tex
	# NOTE: StyleBoxTexture has no shadow_color/shadow_size in Godot
	# 4.3 — assigning them throws and aborts _build_top_left mid-way
	# (weather_label below never gets created, and _process then dies
	# at weather_label.text before updating marker_distance). The glow
	# comes from the gradient's lightened top colour instead.
	health_bar.add_theme_stylebox_override("background", hb_bg)
	health_bar.add_theme_stylebox_override("fill", _health_fill_tex)
	hrow.add_child(health_bar)
	# v6 fix: the weather line used to sit at a fixed y=112, below the
	# 96 px status panel, so it rendered clipped under the panel edge.
	# It now lives inside the status VBox.
	weather_label = _make_label(sv, "Weather: Sunny", 17)
	weather_label.add_theme_color_override("font_color", Color(0.7, 0.9, 1.0))
	# v10 fix: the old code did ui_root.add_child(weather_label) here,
	# which REPARENTED the label out of the status VBox to (0,0) on the
	# root — overlapping the avatar — while the v6 HUD strip also prints
	# "Weather: ..." (see BUTTON-AUDIT-V10.md). One weather label only:
	# this one, inside the status panel.


## v11: health-bar gradient hue + glow. Bucketed per 10 HP so the
## gradient resource is only rewritten when the colour actually
## changes. Green -> amber -> red as health falls; the glow shadow
## follows the same hue.
func _update_health_bar() -> void:
	if _health_gradient == null or _health_fill_tex == null:
		return
	var h := int(Game.health)
	var bucket := h / 10
	if bucket == _health_bucket:
		return
	_health_bucket = bucket
	var col := Color(1.0, 0.25, 0.2).lerp(Color(1.0, 0.8, 0.2), clampf(float(h) / 50.0, 0.0, 1.0))
	col = col.lerp(Color(0.2, 0.9, 0.3), clampf((float(h) - 50.0) / 50.0, 0.0, 1.0))
	_health_gradient.set_color(0, col.lightened(0.35))
	_health_gradient.set_color(1, col.darkened(0.15))
	# (No shadow here: StyleBoxTexture has no shadow_color in 4.3 —
	# see _build_top_left.)


# ------------------------------------------------------------------ mission pill
func _build_mission_banner() -> void:
	mission_banner = PanelContainer.new()
	mission_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	mission_banner.position = Vector2(-180, 10)
	mission_banner.custom_minimum_size = Vector2(360, 84)
	mission_banner.add_theme_stylebox_override("panel", UITheme.panel_style(12, 0.62))
	ui_root.add_child(mission_banner)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 1)
	mission_banner.add_child(bv)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 8)
	bv.add_child(trow)
	mission_title = _make_label(trow, "Mission 1", 20)
	mission_title.add_theme_color_override("font_color", Color(1, 0.85, 0.2))
	mission_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mission_title.clip_text = true
	mission_dist = _make_label(trow, "650 m", 18)
	mission_dist.add_theme_color_override("font_color", Color(1.0, 0.4, 0.8))
	var collapse := Button.new()
	collapse.text = "–"
	collapse.custom_minimum_size = Vector2(44, 44) # v10: was 28 px, below the 44 px touch minimum
	UITheme.apply_button(collapse, 16, Color(1, 1, 1, 0.12), 8)
	press_feedback(collapse)
	collapse.pressed.connect(func():
		mission_collapsed = not mission_collapsed
		mission_desc.visible = not mission_collapsed
		collapse.text = "+" if mission_collapsed else "–")
	trow.add_child(collapse)
	mission_desc = _make_label(bv, "", 16)
	mission_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mission_label = mission_title
	wanted_label = Label.new()
	wanted_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	wanted_label.position = Vector2(-200, 100)
	wanted_label.size = Vector2(400, 32)
	wanted_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(wanted_label, 22)
	_add_shadow(wanted_label)
	wanted_label.add_theme_color_override("font_color", Color(1, 0.25, 0.25))
	wanted_label.text = ""
	ui_root.add_child(wanted_label)
	marker_label = Label.new()
	marker_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	marker_label.position = Vector2(-280, 136)
	marker_label.size = Vector2(560, 28)
	marker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(marker_label, 17)
	marker_label.add_theme_color_override("font_color", Color(1, 0.6, 0.4))
	_add_shadow(marker_label)
	ui_root.add_child(marker_label)


# ------------------------------------------------------------------ minimap + quick menu
func _build_minimap() -> void:
	minimap = CircularMinimap.new()
	minimap.name = "CircularMinimap"
	ui_root.add_child(minimap)
	_layout_minimap()
	# Zoom buttons: small, overlapping the minimap's lower edge.
	# Anchors are set directly (no set_anchors_preset after parenting:
	# that call re-bases the offsets); positions go through offsets in
	# _layout_minimap_buttons().
	var zoom_out := _icon_button(ui_root, "minus", "", Vector2(0, 0), Vector2(48, 48),
		Color(0.05, 0.1, 0.2, 0.8), Color(1, 1, 1, 0.4), 14,
		func(): minimap.zoom = clampf(minimap.zoom / 1.6, 1.0, 6.0))
	zoom_out.anchor_left = 1.0
	zoom_out.anchor_right = 1.0
	var zoom_in := _icon_button(ui_root, "plus", "", Vector2(0, 0), Vector2(48, 48),
		Color(0.05, 0.1, 0.2, 0.8), Color(1, 1, 1, 0.4), 14,
		func(): minimap.zoom = clampf(minimap.zoom * 1.6, 1.0, 6.0))
	zoom_in.anchor_left = 1.0
	zoom_in.anchor_right = 1.0
	zoom_out.name = "MinimapZoomOut"
	zoom_in.name = "MinimapZoomIn"
	minimap_zoom_out = zoom_out
	minimap_zoom_in = zoom_in
	_layout_minimap_buttons(zoom_out, zoom_in)
	# Tap the minimap to open the full map (mouse + touch).
	minimap.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			full_map.show_map()
		elif event is InputEventScreenTouch and event.pressed:
			full_map.show_map())
	# ONE Quick Menu button under the minimap.
	quick_menu_button = Button.new()
	quick_menu_button.text = "☰  Menu"
	quick_menu_button.anchor_left = 1.0
	quick_menu_button.anchor_right = 1.0
	UITheme.apply_button(quick_menu_button, 18, Color(0.07, 0.11, 0.19, 0.78), 12)
	quick_menu_button.pressed.connect(toggle_quick_menu)
	press_feedback(quick_menu_button)
	ui_root.add_child(quick_menu_button)
	_layout_quick_menu_button()


func _layout_minimap() -> void:
	if minimap == null:
		return
	var vp := get_viewport().get_visible_rect().size
	_minimap_d = clampf(minf(vp.x, vp.y) * 0.24, 150.0, 180.0)
	# Anchors + offsets (NOT `position`: on a parented control that
	# double-subtracts anchor*parent_size and pushes the control
	# off-screen left — the v4ui screenshot bug).
	minimap.anchor_left = 1.0
	minimap.anchor_right = 1.0
	minimap.offset_left = -_minimap_d - 12
	minimap.offset_top = 12
	minimap.offset_right = -12
	minimap.offset_bottom = 12 + _minimap_d
	_layout_minimap_buttons(ui_root.get_node_or_null("MinimapZoomOut"), ui_root.get_node_or_null("MinimapZoomIn"))
	_layout_quick_menu_button()


func _layout_minimap_buttons(zoom_out: Control, zoom_in: Control) -> void:
	if zoom_out: # v10: 48 px buttons (was 40 px, below touch minimum)
		zoom_out.offset_left = -_minimap_d - 12
		zoom_out.offset_top = 12 + _minimap_d - 24
		zoom_out.offset_right = -_minimap_d + 36
		zoom_out.offset_bottom = 12 + _minimap_d + 24
	if zoom_in:
		zoom_in.offset_left = -60
		zoom_in.offset_top = 12 + _minimap_d - 24
		zoom_in.offset_right = -12
		zoom_in.offset_bottom = 12 + _minimap_d + 24


func _layout_quick_menu_button() -> void:
	if quick_menu_button == null or minimap == null:
		return
	quick_menu_button.offset_left = -_minimap_d - 12
	quick_menu_button.offset_top = 12 + _minimap_d + 26
	quick_menu_button.offset_right = -12
	quick_menu_button.offset_bottom = 12 + _minimap_d + 70


# ------------------------------------------------------------------ speedometer
func _build_speedometer() -> void:
	in_car_label = Label.new()
	in_car_label.text = "Driving"
	in_car_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	in_car_label.position = Vector2(-640, -146)
	in_car_label.size = Vector2(240, 30)
	in_car_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_apply_font(in_car_label, 20)
	_add_shadow(in_car_label)
	in_car_label.add_theme_color_override("font_color", Color(0.5, 1.0, 0.6))
	in_car_label.visible = false
	ui_root.add_child(in_car_label)
	speed_label = Label.new()
	speed_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	speed_label.position = Vector2(-640, -116)
	speed_label.size = Vector2(240, 44)
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_apply_font(speed_label, 30)
	_add_shadow(speed_label)
	speed_label.visible = false
	ui_root.add_child(speed_label)
	vehicle_info_label = Label.new()
	vehicle_info_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	vehicle_info_label.position = Vector2(-640, -72)
	vehicle_info_label.size = Vector2(240, 28)
	vehicle_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_apply_font(vehicle_info_label, 17)
	_add_shadow(vehicle_info_label)
	vehicle_info_label.add_theme_color_override("font_color", Color(0.8, 0.9, 1.0))
	vehicle_info_label.visible = false
	ui_root.add_child(vehicle_info_label)
	gun_label = Label.new()
	gun_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	gun_label.position = Vector2(-480, -492)
	gun_label.size = Vector2(240, 30)
	gun_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_apply_font(gun_label, 20)
	_add_shadow(gun_label)
	gun_label.add_theme_color_override("font_color", Color(1.0, 0.8, 0.3))
	gun_label.visible = false
	ui_root.add_child(gun_label)
	fps_label = Label.new()
	fps_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	fps_label.position = Vector2(76, 142)
	fps_label.size = Vector2(200, 26)
	_apply_font(fps_label, 16)
	_add_shadow(fps_label)
	fps_label.add_theme_color_override("font_color", Color(0.7, 1.0, 0.7))
	ui_root.add_child(fps_label)
	swim_label = Label.new()
	swim_label.text = "Swimming — hold SPACE to paddle, swim to shore to get out"
	swim_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	swim_label.position = Vector2(-400, -215)
	swim_label.size = Vector2(800, 30)
	swim_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(swim_label, 19)
	_add_shadow(swim_label)
	swim_label.add_theme_color_override("font_color", Color(0.5, 0.85, 1.0))
	swim_label.visible = false
	ui_root.add_child(swim_label)


func _build_context_button() -> void:
	context_button = Button.new()
	context_button.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	context_button.position = Vector2(-140, -118)
	context_button.size = Vector2(280, 58)
	context_button.visible = false
	UITheme.apply_button(context_button, 20, Color(0.1, 0.35, 0.65, 0.85), 16)
	context_button.pressed.connect(func(): Game.context_pressed = true)
	press_feedback(context_button)
	ui_root.add_child(context_button)


func _build_toast_and_crosshair() -> void:
	toast_label = Label.new()
	toast_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast_label.position = Vector2(-220, -185)
	toast_label.size = Vector2(440, 64)
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(toast_label, 22)
	_add_shadow(toast_label)
	toast_label.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
	ui_root.add_child(toast_label)
	crosshair = Label.new()
	crosshair.text = "+"
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.position = Vector2(-12, -18)
	crosshair.size = Vector2(24, 36)
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(crosshair, 26)
	_add_shadow(crosshair)
	crosshair.visible = false
	ui_root.add_child(crosshair)


# ------------------------------------------------------------------ touch controls (on foot)
func _build_touch_controls() -> void:
	touch_controls = Control.new()
	touch_controls.set_anchors_preset(Control.PRESET_FULL_RECT)
	touch_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(touch_controls)
	# v8: split-screen touch router (first child = below the joystick
	# and all buttons, so button touches never reach it).
	touch_zones = TouchZones.new()
	touch_zones.name = "TouchZones"
	touch_zones.hud = self
	touch_controls.add_child(touch_zones)
	joystick = FloatingJoystick.new()
	joystick.set_anchors_preset(Control.PRESET_FULL_RECT)
	touch_controls.add_child(joystick)
	touch_zones.joystick = joystick
	onfoot_controls = Control.new()
	onfoot_controls.set_anchors_preset(Control.PRESET_FULL_RECT)
	onfoot_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_controls.add_child(onfoot_controls)
	var purple := Color(0.6, 0.2, 0.95, 0.55)
	var purple_b := Color(0.75, 0.3, 1.0, 1.0)
	var glass := Color(1, 1, 1, 0.16)
	var glass_b := Color(1, 1, 1, 0.4)
	_icon_button(onfoot_controls, "jump", "JUMP", Vector2(-126, -316), Vector2(116, 116), purple, purple_b, 15,
		func(down: bool): Game.joy_jump_held = down, true, 1)
	_icon_button(onfoot_controls, "sprint", "SPRINT", Vector2(-258, -200), Vector2(76, 76), glass, glass_b, 13,
		func(down: bool): Game.joy_sprint_held = down, true, 1)
	_icon_button(onfoot_controls, "crouch", "CROUCH", Vector2(-126, -190), Vector2(76, 76), glass, glass_b, 12,
		func(down: bool): Game.joy_crouch_held = down, true, 1)
	# PUNCH lives in the on-foot cluster only while unarmed; when armed
	# the same slot becomes the FIRE button (see weapon controls).
	var punch := _icon_button(onfoot_controls, "punch", "PUNCH", Vector2(-258, -330), Vector2(76, 76), glass, glass_b, 13,
		func(down: bool): if down: Game.joy_punch_pressed = true, true, 1)
	punch.name = "PunchButton"
	# v7: central rule — the old formula hid the joystick whenever
	# emulate_touch_from_mouse was on (which is always in this project).
	touch_controls.visible = Settings.should_show_touch()


func _build_driving_controls() -> void:
	driving_controls = Control.new()
	driving_controls.set_anchors_preset(Control.PRESET_FULL_RECT)
	driving_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	driving_controls.visible = false
	touch_controls.add_child(driving_controls)
	var glass := Color(1, 1, 1, 0.16)
	var glass_b := Color(1, 1, 1, 0.4)
	# Steering bottom-left (replaces the joystick while driving).
	# Anchor 3 = bottom-left, so the negative y is measured from the
	# bottom edge (top-left anchor would push them off-screen).
	_icon_button(driving_controls, "steer_left", "LEFT", Vector2(24, -220), Vector2(96, 96), glass, glass_b, 14,
		func(down: bool): Game.joy_steer = -1.0 if down else 0.0, true, 3)
	_icon_button(driving_controls, "steer_right", "RIGHT", Vector2(140, -220), Vector2(96, 96), glass, glass_b, 14,
		func(down: bool): Game.joy_steer = 1.0 if down else 0.0, true, 3)
	# Gas / brake / reverse bottom-right.
	_icon_button(driving_controls, "gas", "GAS", Vector2(-126, -316), Vector2(116, 116), Color(0.15, 0.6, 0.25, 0.6), Color(0.3, 1.0, 0.5, 1.0), 15,
		func(down: bool): Game.joy_gas_held = down, true, 1)
	_icon_button(driving_controls, "brake", "BRAKE", Vector2(-258, -200), Vector2(76, 76), Color(0.7, 0.15, 0.15, 0.6), Color(1.0, 0.4, 0.4, 1.0), 13,
		func(down: bool): Game.joy_brake_held = down, true, 1)
	_icon_button(driving_controls, "gas", "REV", Vector2(-126, -190), Vector2(76, 76), glass, glass_b, 13,
		func(down: bool): Game.joy_reverse_held = down, true, 1)
	var hb := _icon_button(driving_controls, "brake", "PARK", Vector2(-258, -330), Vector2(76, 76), glass, glass_b, 12,
		func(down: bool): Game.joy_handbrake_held = down, true, 1)
	hb.name = "HandbrakeButton"
	# Horn + camera + exit (top of the driving cluster).
	_icon_button(driving_controls, "horn", "HORN", Vector2(-380, -330), Vector2(72, 72), glass, glass_b, 12,
		func(down: bool): if down: Game.joy_horn_pressed = true, true, 1)
	_icon_button(driving_controls, "camera", "CAM", Vector2(-380, -210), Vector2(72, 72), glass, glass_b, 12,
		func(down: bool): if down: Game.joy_camera_pressed = true, true, 1)
	var exit_b := _icon_button(driving_controls, "exit", "EXIT", Vector2(-380, -430), Vector2(72, 72), Color(0.7, 0.2, 0.2, 0.6), Color(1.0, 0.5, 0.5, 1.0), 12,
		func(down: bool): if down: Game.joy_enter_pressed = true, true, 1)
	exit_b.name = "ExitCarButton"


func _build_weapon_controls() -> void:
	weapon_controls = Control.new()
	weapon_controls.set_anchors_preset(Control.PRESET_FULL_RECT)
	weapon_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weapon_controls.visible = false
	touch_controls.add_child(weapon_controls)
	# Big round FIRE (replaces the PUNCH slot while armed).
	fire_button = _icon_button(weapon_controls, "fire", "FIRE", Vector2(-268, -340), Vector2(100, 100), Color(0.75, 0.15, 0.15, 0.65), Color(1.0, 0.45, 0.45, 1.0), 15,
		func(down: bool): Game.joy_fire_held = down, true, 1)
	fire_button.name = "FireButton"
	_icon_button(weapon_controls, "aim", "AIM", Vector2(-392, -336), Vector2(72, 72), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.4), 12,
		func(down: bool): Game.joy_aim_held = down, true, 1)
	_icon_button(weapon_controls, "reload", "RELOAD", Vector2(-392, -212), Vector2(72, 72), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.4), 12,
		func(down: bool): if down: Game.joy_reload_pressed = true, true, 1)
	ammo_label = Label.new()
	ammo_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ammo_label.position = Vector2(-480, -452)
	ammo_label.size = Vector2(240, 30)
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_apply_font(ammo_label, 20)
	_add_shadow(ammo_label)
	ammo_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	weapon_controls.add_child(ammo_label)


func _build_death_panel() -> void:
	death_panel = PanelContainer.new()
	death_panel.set_anchors_preset(Control.PRESET_CENTER)
	death_panel.position = Vector2(-260, -120)
	death_panel.custom_minimum_size = Vector2(520, 240)
	death_panel.add_theme_stylebox_override("panel", UITheme.panel_style(16, 0.92))
	death_panel.visible = false
	ui_root.add_child(death_panel)
	var dv := VBoxContainer.new()
	dv.alignment = BoxContainer.ALIGNMENT_CENTER
	dv.add_theme_constant_override("separation", 16)
	death_panel.add_child(dv)
	var dl := _make_label(dv, "YOU DIED!", 36)
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dl.add_theme_color_override("font_color", Color(1, 0.3, 0.3))
	var ds := _make_label(dv, "Your health ran out. Try again!", 20)
	ds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var rb := Button.new()
	rb.text = "Respawn"
	rb.custom_minimum_size = Vector2(300, 56)
	UITheme.apply_button(rb, 22)
	rb.pressed.connect(func(): get_tree().current_scene.respawn_player())
	press_feedback(rb)
	dv.add_child(rb)


# ------------------------------------------------------------------ ATM / bank
func _build_atm_panel() -> void:
	atm_panel = PanelContainer.new()
	atm_panel.set_anchors_preset(Control.PRESET_CENTER)
	atm_panel.position = Vector2(-210, -210)
	atm_panel.custom_minimum_size = Vector2(420, 460)
	atm_panel.add_theme_stylebox_override("panel", UITheme.panel_style(16, 0.9))
	atm_panel.visible = false
	ui_root.add_child(atm_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	atm_panel.add_child(vb)
	var title := _make_label(vb, "ATM — Rakibul Bank", 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	atm_info = _make_label(vb, "", 20)
	atm_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	atm_history = _make_label(vb, "", 16)
	atm_history.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	atm_history.add_theme_color_override("font_color", Color(0.8, 0.85, 0.95))
	_text_button(vb, "Withdraw $100", func(): get_tree().current_scene.atm_withdraw(100), Vector2(320, 50), 20)
	_text_button(vb, "Withdraw $500", func(): get_tree().current_scene.atm_withdraw(500), Vector2(320, 50), 20)
	_text_button(vb, "Deposit $100", func(): get_tree().current_scene.atm_deposit(100), Vector2(320, 50), 20)
	_text_button(vb, "Deposit $500", func(): get_tree().current_scene.atm_deposit(500), Vector2(320, 50), 20)
	_text_button(vb, "Close", func(): hide_atm(), Vector2(320, 50), 20)


func _build_bank_panel() -> void:
	bank_panel = PanelContainer.new()
	bank_panel.set_anchors_preset(Control.PRESET_CENTER)
	bank_panel.position = Vector2(-210, -210)
	bank_panel.custom_minimum_size = Vector2(420, 480)
	bank_panel.add_theme_stylebox_override("panel", UITheme.panel_style(16, 0.9))
	bank_panel.visible = false
	ui_root.add_child(bank_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	bank_panel.add_child(vb)
	var title := _make_label(vb, "Rakibul Bank — Teller", 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bank_info = _make_label(vb, "", 20)
	bank_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bank_history_label = _make_label(vb, "", 16)
	bank_history_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bank_history_label.add_theme_color_override("font_color", Color(0.8, 0.85, 0.95))
	_text_button(vb, "Withdraw $100", func(): get_tree().current_scene.atm_withdraw(100), Vector2(320, 50), 20)
	_text_button(vb, "Withdraw $500", func(): get_tree().current_scene.atm_withdraw(500), Vector2(320, 50), 20)
	_text_button(vb, "Deposit $100", func(): get_tree().current_scene.atm_deposit(100), Vector2(320, 50), 20)
	_text_button(vb, "Deposit $500", func(): get_tree().current_scene.atm_deposit(500), Vector2(320, 50), 20)
	_text_button(vb, "Close", func(): bank_panel.visible = false, Vector2(320, 50), 20)


func show_atm() -> void:
	_refresh_bank_text()
	atm_panel.visible = true


func hide_atm() -> void:
	atm_panel.visible = false


func show_bank() -> void:
	_refresh_bank_text()
	bank_panel.visible = true


func _refresh_bank_text() -> void:
	var info := "Bank balance: $%d\nCash: $%d" % [Game.bank_balance, Game.money]
	if atm_info:
		atm_info.text = info
	if bank_info:
		bank_info.text = info
	var hist := "Recent transactions:\n" + ("\n".join(PackedStringArray(Game.bank_history)) if not Game.bank_history.is_empty() else "No transactions yet.")
	if atm_history:
		atm_history.text = hist
	if bank_history_label:
		bank_history_label.text = hist


# ------------------------------------------------------------------ inventory
func _build_inventory_panel() -> void:
	inventory_panel = PanelContainer.new()
	inventory_panel.set_anchors_preset(Control.PRESET_CENTER)
	inventory_panel.position = Vector2(-230, -240)
	inventory_panel.custom_minimum_size = Vector2(460, 480)
	inventory_panel.add_theme_stylebox_override("panel", UITheme.panel_style(16, 0.9))
	inventory_panel.visible = false
	ui_root.add_child(inventory_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	inventory_panel.add_child(vb)
	var title := _make_label(vb, "Inventory", 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inventory_text = _make_label(vb, "", 18)
	inventory_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inventory_grid = GridContainer.new()
	inventory_grid.columns = 1
	inventory_grid.add_theme_constant_override("h_separation", 6)
	inventory_grid.add_theme_constant_override("v_separation", 6)
	vb.add_child(inventory_grid)
	_text_button(vb, "Close", func(): inventory_panel.visible = false, Vector2(320, 50), 20)


func show_inventory() -> void:
	_refresh_inventory_text()
	inventory_panel.visible = not inventory_panel.visible


func _refresh_inventory_text() -> void:
	if inventory_text == null:
		return
	inventory_text.text = "Cash: $%d   Bank: $%d\nHealth: %d   Apples eaten: %d" % [
		Game.money, Game.bank_balance, int(Game.health), Game.apples_eaten]
	if inventory_grid == null:
		return
	for child in inventory_grid.get_children():
		child.queue_free()
	for id in Game.WEAPON_DEFS:
		var def: Dictionary = Game.WEAPON_DEFS[id]
		var w: Dictionary = Game.weapons[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		inventory_grid.add_child(row)
		var name_l := Label.new()
		if bool(w["owned"]):
			name_l.text = "%s — %d / %d ammo" % [String(def["name"]), int(w["mag"]), int(w["reserve"])]
		else:
			name_l.text = "%s — $%d (not owned)" % [String(def["name"]), int(def["price"])]
		_apply_font(name_l, 17)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_l)
		var btn := Button.new()
		if Game.current_weapon == id:
			btn.text = "Unequip"
			btn.pressed.connect(func(): Game.equip_weapon(""))
		elif bool(w["owned"]):
			btn.text = "Equip"
			btn.pressed.connect(func(): Game.equip_weapon(id))
		else:
			btn.text = "Buy $%d" % int(def["price"])
			btn.pressed.connect(func():
				if Game.buy_weapon(id):
					Game.show_toast("Bought %s!" % String(def["name"]))
					_refresh_inventory_text()
				else:
					Game.show_toast("Not enough cash for %s ($%d)." % [String(def["name"]), int(def["price"])]))
		UITheme.apply_button(btn, 16, Color(0.1, 0.35, 0.65, 0.85), 10)
		press_feedback(btn)
		btn.custom_minimum_size = Vector2(120, 44)
		row.add_child(btn)


# ------------------------------------------------------------------ phone
func _build_phone_panel() -> void:
	phone_panel = PanelContainer.new()
	phone_panel.set_anchors_preset(Control.PRESET_CENTER)
	phone_panel.position = Vector2(-190, -290)
	phone_panel.custom_minimum_size = Vector2(380, 580)
	phone_panel.add_theme_stylebox_override("panel", UITheme.panel_style(24, 0.92))
	phone_panel.visible = false
	ui_root.add_child(phone_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	phone_panel.add_child(vb)
	var title := _make_label(vb, "Phone", 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	vb.add_child(tabs)
	for t in [["shop", "Shop"], ["bank", "Bank"], ["map", "Map"], ["missions", "Missions"], ["info", "Info"]]:
		var b := Button.new()
		b.text = String(t[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.apply_button(b, 15, Color(0.1, 0.2, 0.35, 0.8), 10)
		press_feedback(b)
		var tab_id := String(t[0])
		b.pressed.connect(func(): _show_phone_tab(tab_id))
		tabs.add_child(b)
	phone_content = VBoxContainer.new()
	phone_content.add_theme_constant_override("separation", 8)
	vb.add_child(phone_content)
	_text_button(vb, "Close", func(): phone_panel.visible = false, Vector2(320, 48), 18)


func show_phone() -> void:
	phone_panel.visible = not phone_panel.visible
	if phone_panel.visible:
		_show_phone_tab(phone_tab)


func _show_phone_tab(tab: String) -> void:
	phone_tab = tab
	for child in phone_content.get_children():
		child.queue_free()
	match tab:
		"shop":
			var l := _make_label(phone_content, "Weapon Shop — tap Buy to purchase", 17)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			for id in Game.WEAPON_DEFS:
				var def: Dictionary = Game.WEAPON_DEFS[id]
				var w: Dictionary = Game.weapons[id]
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 8)
				phone_content.add_child(row)
				var nl := Label.new()
				nl.text = "%s — $%d%s" % [String(def["name"]), int(def["price"]), " (owned)" if bool(w["owned"]) else ""]
				_apply_font(nl, 16)
				nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(nl)
				var b := Button.new()
				if bool(w["owned"]):
					b.text = "Equipped" if Game.current_weapon == id else "Equip"
					b.pressed.connect(func(): Game.equip_weapon("" if Game.current_weapon == id else id))
					var ab := Button.new()
					ab.text = "Ammo $50"
					ab.pressed.connect(func():
						if Game.money >= 50:
							Game.money -= 50
							Game.weapons[id]["reserve"] = int(Game.weapons[id]["reserve"]) + 30
							Game.show_toast("Bought 30 bullets for $50.")
							_show_phone_tab("shop")
						else:
							Game.show_toast("Not enough cash for ammo ($50)."))
					UITheme.apply_button(ab, 15, Color(0.35, 0.3, 0.1, 0.85), 10)
					press_feedback(ab)
					ab.custom_minimum_size = Vector2(90, 40)
					row.add_child(ab)
				else:
					b.text = "Buy"
					b.pressed.connect(func():
						if Game.buy_weapon(id):
							Game.show_toast("Bought %s!" % String(def["name"]))
							_show_phone_tab("shop")
						else:
							Game.show_toast("Not enough cash for %s." % String(def["name"])))
				UITheme.apply_button(b, 15, Color(0.1, 0.35, 0.65, 0.85), 10)
				press_feedback(b)
				b.custom_minimum_size = Vector2(90, 40)
				row.add_child(b)
			var cash := _make_label(phone_content, "Cash: $%d" % Game.money, 17)
			cash.add_theme_color_override("font_color", Color(0.4, 1.0, 0.4))
		"bank":
			_refresh_bank_text()
			_make_label(phone_content, "Bank balance: $%d" % Game.bank_balance, 18)
			_make_label(phone_content, "Cash: $%d" % Game.money, 18)
			var row := HBoxContainer.new()
			phone_content.add_child(row)
			_text_button(row, "- $100", func(): get_tree().current_scene.atm_withdraw(100), Vector2(150, 44), 16)
			_text_button(row, "+ $100", func(): get_tree().current_scene.atm_deposit(100), Vector2(150, 44), 16)
			var hist := _make_label(phone_content, "\n".join(PackedStringArray(Game.bank_history)) if not Game.bank_history.is_empty() else "No transactions yet.", 15)
			hist.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		"map":
			_make_label(phone_content, "Tap below to open the full map.", 17)
			_text_button(phone_content, "Open Full Map", func(): phone_panel.visible = false; full_map.show_map(), Vector2(320, 48), 18)
			_make_label(phone_content, "Mission: %s" % Game.mission_text.replace("\n", " — "), 16)
		"missions":
			var ml := _make_label(phone_content, Game.mission_text, 17)
			ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_make_label(phone_content, "Distance: %d m" % int(Game.mission_distance), 17)
			_make_label(phone_content, "Money earned so far: $%d" % Game.money, 16)
		"info":
			_make_label(phone_content, "Rakibul City — Open World", 18)
			_make_label(phone_content, "Health: %d" % int(Game.health), 17)
			_make_label(phone_content, "Cash: $%d   Bank: $%d" % [Game.money, Game.bank_balance], 17)
			_make_label(phone_content, "Wanted: %d star(s)" % Game.wanted_stars, 17)
			_make_label(phone_content, "Weapon: %s" % (String(Game.WEAPON_DEFS[Game.current_weapon]["name"]) if not Game.current_weapon.is_empty() else "None"), 17)
			_make_label(phone_content, "Time: %s   Weather: %s" % [time_label.text, Game.weather_name], 17)


# ------------------------------------------------------------------ quick menu
func _build_quick_menu() -> void:
	quick_menu_dim = Control.new()
	quick_menu_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	quick_menu_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	quick_menu_dim.visible = false
	ui_root.add_child(quick_menu_dim)
	var dim_bg := ColorRect.new()
	dim_bg.color = Color(0, 0, 0, 0.35)
	dim_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quick_menu_dim.add_child(dim_bg)
	quick_menu_dim.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if not quick_menu_panel.get_global_rect().has_point(event.position):
				hide_quick_menu()
		elif event is InputEventScreenTouch and event.pressed:
			if not quick_menu_panel.get_global_rect().has_point(event.position):
				hide_quick_menu())
	quick_menu_panel = PanelContainer.new()
	quick_menu_panel.anchor_left = 1.0
	quick_menu_panel.anchor_right = 1.0
	quick_menu_panel.offset_left = -252
	quick_menu_panel.offset_top = 12 + _minimap_d + 80
	quick_menu_panel.offset_right = -12
	quick_menu_panel.custom_minimum_size = Vector2(240, 0)
	quick_menu_panel.add_theme_stylebox_override("panel", UITheme.panel_style(14, 0.88))
	quick_menu_dim.add_child(quick_menu_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	quick_menu_panel.add_child(vb)
	var title := _make_label(vb, "Menu", 22)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)
	_text_button(grid, "Resume", func(): hide_quick_menu(); get_tree().current_scene.resume_game(), Vector2(108, 46), 16)
	_text_button(grid, "Pause", func(): hide_quick_menu(); get_tree().current_scene.toggle_pause(), Vector2(108, 46), 16)
	_text_button(grid, "Full Map", func(): hide_quick_menu(); full_map.show_map(), Vector2(108, 46), 16)
	_text_button(grid, "Phone", func(): hide_quick_menu(); show_phone(), Vector2(108, 46), 16)
	_text_button(grid, "Inventory", func(): hide_quick_menu(); show_inventory(), Vector2(108, 46), 16)
	_text_button(grid, "Settings", func(): hide_quick_menu(); get_tree().current_scene.open_settings(), Vector2(108, 46), 16)
	_text_button(grid, "Camera", func(): hide_quick_menu(); get_tree().current_scene.cycle_camera(), Vector2(108, 46), 16)
	_text_button(grid, "Missions", func(): hide_quick_menu(); show_phone(); _show_phone_tab("missions"), Vector2(108, 46), 16)
	_text_button(grid, "Save Game", func(): hide_quick_menu(); get_tree().current_scene.save_game_quiet(), Vector2(108, 46), 16)
	_text_button(grid, "Close", func(): hide_quick_menu(), Vector2(108, 46), 16)


func toggle_quick_menu() -> void:
	if quick_menu_dim.visible:
		hide_quick_menu()
	else:
		quick_menu_dim.visible = true
		quick_menu_panel.offset_left = -252
		quick_menu_panel.offset_top = 12 + _minimap_d + 80
		quick_menu_panel.offset_right = -12


func hide_quick_menu() -> void:
	quick_menu_dim.visible = false


func bind(p: Player, car_list: Array, npc_list: Array, mm: MissionManager) -> void:
	player = p
	cars = car_list
	npcs = npc_list
	missions = mm


## v8: the car currently being driven (if any), for TouchZones.
func active_car() -> Car:
	for c in cars:
		if c is Car and (c as Car).driving:
			return c
	return null


func set_context(kind: String, label: String) -> void:
	_context_kind = kind
	if label.is_empty() or Game.driving:
		context_button.visible = false
	else:
		context_button.visible = true
		context_button.text = label


func context_kind() -> String:
	return _context_kind


func _parse_mission(text: String) -> void:
	# "Mission 1 — Drive to the checkpoint\nGet in the red car..."
	# Banner stays compact: short title, objective in the description.
	var parts := text.split("\n")
	if parts.size() >= 1:
		var head := parts[0]
		var objective := ""
		if " — " in head:
			var bits := head.split(" — ", false, 1)
			head = bits[0]
			objective = bits[1]
		mission_title.text = head
		var desc := objective
		if parts.size() >= 2 and not parts[1].is_empty():
			desc = (desc + " — " + parts[1]) if not desc.is_empty() else parts[1]
		mission_desc.text = desc


func _on_toast(text: String) -> void:
	toast_label.text = text
	toast_timer = 4.0


func _on_mission(text: String) -> void:
	_parse_mission(text)


## v11: building-height tier for the minimap height bar (the map has
## no surveyed heights, so this is a tier by kind: tall civic /
## airport buildings, mid shops / services, low street-level POIs).
static func _poi_height(kind: String) -> int:
	match kind:
		"bank", "hospital", "airport":
			return 3
		"shop", "gunshop", "police", "gas", "garage":
			return 2
	return 1


func _refresh_pois() -> void:
	if minimap == null or world == null:
		return
	var list: Array = []
	for it in world.interactables:
		var kind := String(it["kind"])
		if kind in ["atm", "bank", "shop", "gunshop", "hospital", "police", "gas", "airport", "island"]:
			list.append({"pos": it["pos"], "kind": kind, "label": String(it.get("name", kind)), "height": _poi_height(kind)})
	list.append({"pos": Vector3(30, 0, 25), "kind": "garage", "label": "Garage", "height": 2})
	# v10: airport / island airport (spec coords from the v10 brief).
	# These come from the WORLD when world_builder registers them as
	# interactables (see main.gd wiring note in BUTTON-AUDIT-V10.md);
	# until then the spec coords below are the fallback so the map
	# already shows them. NOTE: island (2600,-100) lies outside the
	# 4 km map (HALF = 2000, sea starts x = 1780) — it only renders at
	# the east map edge / when panned; the world needs a real island
	# airport asset there, or the coord moved inside the map.
	var kinds: Array = []
	for p in list:
		kinds.append(String(p["kind"]))
	if not kinds.has("airport"):
		list.append({"pos": Vector3(900, TerrainMath.height_at(900, 1400), 1400), "kind": "airport", "label": "Airport", "height": 3})
	if not kinds.has("island"):
		list.append({"pos": Vector3(2600, 0, -100), "kind": "island", "label": "Island Airport", "height": 1})
	# v10: park + farm from the same world data the map already draws.
	list.append({"pos": Vector3(330, 0, 330), "kind": "park", "label": "Park", "height": 1})
	list.append({"pos": Vector3(TerrainMath.FARM_CENTER.x, 0, TerrainMath.FARM_CENTER.y), "kind": "farm", "label": "Farm", "height": 1})
	minimap.pois = list


func _process(delta: float) -> void:
	_ui_timer -= delta
	if _ui_timer > 0.0:
		if toast_timer > 0.0:
			toast_timer -= delta
			if toast_timer <= 0.0:
				toast_label.text = ""
		_update_driving_weapon_visibility()
		return
	_ui_timer = 0.2
	var h := int(Game.time_hour)
	var m := int((Game.time_hour - h) * 60.0)
	var ampm := "AM" if h < 12 else "PM"
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	time_label.text = "%d:%02d %s" % [h12, m, ampm]
	money_label.text = "$%d" % Game.money
	health_label.text = "Health %d" % int(Game.health)
	health_bar.value = Game.health
	_update_health_bar()
	weather_label.text = "Weather: " + Game.weather_name
	wanted_label.text = ("WANTED " + "★".repeat(Game.wanted_stars)) if Game.wanted else ""
	if Game.weather_rain and not _wet_applied:
		_wet_applied = true
		var w := get_tree().current_scene.get_node_or_null("World") as WorldBuilder
		if w:
			w.set_wet_roads(true)
	elif not Game.weather_rain and _wet_applied:
		_wet_applied = false
		var w2 := get_tree().current_scene.get_node_or_null("World") as WorldBuilder
		if w2:
			w2.set_wet_roads(false)
	var driving := Game.driving
	in_car_label.visible = driving
	speed_label.visible = driving
	vehicle_info_label.visible = driving
	if driving:
		speed_label.text = "%d km/h" % int(Game.speed_kmh)
		vehicle_info_label.text = "Gear %s   Fuel %d%%   Condition %d%%" % [Game.gear, int(Game.fuel), int(Game.vehicle_condition)]
	var armed := Game.has_any_weapon() and not Game.current_weapon.is_empty()
	# v10: gun_label duplicated ammo_label (same weapon + ammo text,
	# 40 px apart, both visible when armed). ammo_label is the single
	# source now; gun_label stays hidden.
	gun_label.visible = false
	if armed:
		var w: Dictionary = Game.weapons[Game.current_weapon]
		gun_label.text = "%s — %d ammo" % [String(Game.WEAPON_DEFS[Game.current_weapon]["name"]), int(w["mag"])]
		ammo_label.text = "%s  %d / %d" % [String(Game.WEAPON_DEFS[Game.current_weapon]["name"]), int(w["mag"]), int(w["reserve"])]
	crosshair.visible = armed and not driving
	swim_label.visible = Game.swimming
	fps_label.visible = Settings.show_fps
	if Settings.show_fps:
		Game.fps = Engine.get_frames_per_second()
		fps_label.text = "%d FPS" % int(Game.fps)
	_bird_timer -= delta
	if _bird_timer <= 0.0:
		_bird_timer = randf_range(18.0, 40.0)
		if not Game.is_night and not Game.weather_rain:
			var s := get_tree().current_scene.get_node_or_null("SoundManager")
			if s:
				s.play_bird()
	if Game.health <= 0.0 and not death_panel.visible and not Game.in_menu:
		death_panel.visible = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not Game.mission_text.is_empty():
		mission_dist.text = "%d m" % int(Game.mission_distance)
		_parse_mission(Game.mission_text)
	if Game.marker_active and player:
		var from: Vector3 = player.global_position
		if Game.driving and missions and missions.active_car:
			from = missions.active_car.global_position
		Game.marker_distance = Vector3(from.x, 0, from.z).distance_to(Vector3(Game.marker_pos.x, 0, Game.marker_pos.z))
		marker_label.text = "Marker: %d metres" % int(Game.marker_distance)
	else:
		marker_label.text = ""
	if player and minimap:
		minimap.player_pos = player.global_position
		minimap.player_yaw = player.rotation.y
		minimap.npcs = npcs
		minimap.cars = cars
		if missions and not missions.done:
			minimap.mission_target = missions.current_target()
			minimap.mission_active = true
		else:
			minimap.mission_active = false
		if world and minimap.pois.is_empty():
			_refresh_pois()
		full_map.map_view.player_pos = minimap.player_pos
		full_map.map_view.player_yaw = minimap.player_yaw
		full_map.map_view.npcs = npcs
		full_map.map_view.cars = cars
		full_map.map_view.pois = minimap.pois # v10: full map had no POIs synced before
		full_map.map_view.mission_target = minimap.mission_target
		full_map.map_view.mission_active = minimap.mission_active
		full_map.map_view.queue_redraw()
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0:
			toast_label.text = ""
	_update_driving_weapon_visibility()


func _update_driving_weapon_visibility() -> void:
	if driving_controls == null or weapon_controls == null or onfoot_controls == null:
		return
	var driving := Game.driving
	driving_controls.visible = driving
	var armed := Game.has_any_weapon() and not Game.current_weapon.is_empty()
	weapon_controls.visible = armed and not driving
	onfoot_controls.visible = not driving
	var punch := onfoot_controls.get_node_or_null("PunchButton")
	if punch:
		punch.visible = not armed
	joystick.visible = not driving
