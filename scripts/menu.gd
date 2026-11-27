class_name GameMenu
extends CanvasLayer
## Home screen (Play / Continue / Settings / Quit) with a cinematic
## panning camera behind it, pause menu (Esc), and a settings panel.
## Settings are saved to user://settings.cfg via Settings.

signal play_requested(continue_game: bool)
signal quit_requested

var home_panel: Control
var pause_panel: Control
var settings_panel: Control
var continue_btn: Button
var quality_option: OptionButton
var volume_slider: HSlider
var sens_slider: HSlider
var day_speed_slider: HSlider
var touch_check: CheckBox
var bengali_font: Font = null
var _return_to: String = "home" # where Settings returns: "home" or "pause"
var loading_panel: Control
var loading_bar: ProgressBar
var loading_tip: Label
var loading_progress: float = 0.0
var loading_active: bool = false
var fps_check: CheckBox


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	if ResourceLoader.exists("res://fonts/NotoSansBengali.ttf"):
		bengali_font = load("res://fonts/NotoSansBengali.ttf") as Font
		var fb: Font = ThemeDB.fallback_font
		if fb:
			bengali_font.fallbacks = [fb]
	_build_home()
	_build_pause()
	_build_settings()
	_build_loading()
	if "--tour" in OS.get_cmdline_user_args() or "--selftest" in OS.get_cmdline_user_args():
		loading_active = false
		loading_panel.visible = false
		show_home()
	else:
		show_loading()


func _apply_font(c: Control, font_size: int) -> void:
	if c is Label or c is Button:
		c.add_theme_font_size_override("font_size", font_size)
		if bengali_font:
			c.add_theme_font_override("font", bengali_font)


func _panel_bg() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.1, 0.88)
	sb.set_corner_radius_all(16)
	sb.border_color = Color(1, 0.85, 0.3, 0.6)
	sb.set_border_width_all(2)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 20
	sb.content_margin_bottom = 20
	return sb


func _make_button(text: String, font_size: int = 24) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 56)
	_apply_font(b, font_size)
	return b


func _build_loading() -> void:
	loading_panel = PanelContainer.new()
	loading_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.03, 0.05, 0.1, 0.97)
	loading_panel.add_theme_stylebox_override("panel", bg)
	add_child(loading_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 18)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	loading_panel.add_child(vb)
	var title := Label.new()
	title.text = "RAKIBUL OPEN WORLD"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(title, 44)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	vb.add_child(title)
	var sub := Label.new()
	sub.text = "Loading Rakibul City..."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(sub, 20)
	sub.add_theme_color_override("font_color", Color(0.8, 0.9, 1.0))
	vb.add_child(sub)
	loading_bar = ProgressBar.new()
	loading_bar.min_value = 0
	loading_bar.max_value = 100
	loading_bar.value = 0
	loading_bar.show_percentage = false
	loading_bar.custom_minimum_size = Vector2(420, 22)
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0, 0, 0, 0.7)
	bar_bg.set_corner_radius_all(11)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color(0.6, 0.25, 0.95)
	bar_fill.set_corner_radius_all(11)
	loading_bar.add_theme_stylebox_override("background", bar_bg)
	loading_bar.add_theme_stylebox_override("fill", bar_fill)
	vb.add_child(loading_bar)
	loading_tip = Label.new()
	loading_tip.text = "Tip: Press E near a car to drive it."
	loading_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(loading_tip, 17)
	loading_tip.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	vb.add_child(loading_tip)


func show_loading() -> void:
	home_panel.visible = false
	pause_panel.visible = false
	settings_panel.visible = false
	loading_panel.visible = true
	loading_active = true
	loading_progress = 0.0
	loading_bar.value = 0


func _process(delta: float) -> void:
	if not loading_active:
		return
	loading_progress += delta * 38.0
	loading_bar.value = minf(loading_progress, 100.0)
	var tips: Array[String] = [
		"Tip: Press E near a car to drive it.",
		"Tip: Press F near a shop door to enter.",
		"Tip: Withdraw cash at any ATM.",
		"Tip: Swim at the beach — walk into the sea.",
		"Tip: Committing crimes raises your Wanted stars.",
		"Tip: Hide inside a building to lose the police.",
	]
	loading_tip.text = tips[int(loading_progress / 18.0) % tips.size()]
	if loading_progress >= 100.0:
		loading_active = false
		loading_panel.visible = false
		show_home()


func _build_home() -> void:
	home_panel = PanelContainer.new()
	home_panel.set_anchors_preset(Control.PRESET_CENTER)
	home_panel.position = Vector2(-220, -230)
	home_panel.size = Vector2(440, 460)
	home_panel.add_theme_stylebox_override("panel", _panel_bg())
	add_child(home_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	home_panel.add_child(vb)
	var title := Label.new()
	title.text = "RAKIBUL OPEN WORLD"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(title, 40)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	vb.add_child(title)
	var sub := Label.new()
	sub.text = "4km x 4km — City • Beach • Desert • Snow • Jungle • Lake"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(sub, 18)
	sub.add_theme_color_override("font_color", Color(0.8, 0.9, 1.0))
	vb.add_child(sub)
	var play_btn := _make_button("Play")
	play_btn.pressed.connect(func(): play_requested.emit(false))
	vb.add_child(play_btn)
	continue_btn = _make_button("Continue")
	continue_btn.pressed.connect(func(): play_requested.emit(true))
	vb.add_child(continue_btn)
	var settings_btn := _make_button("Settings")
	settings_btn.pressed.connect(func(): show_settings("home"))
	vb.add_child(settings_btn)
	var quit_btn := _make_button("Quit")
	quit_btn.pressed.connect(func(): quit_requested.emit())
	vb.add_child(quit_btn)
	var hint := Label.new()
	hint.text = "WASD move • Mouse look • E car • F interact • M map • Left click shoot (with gun)"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(hint, 15)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	vb.add_child(hint)


func _build_pause() -> void:
	pause_panel = PanelContainer.new()
	pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	pause_panel.position = Vector2(-200, -190)
	pause_panel.size = Vector2(400, 380)
	pause_panel.add_theme_stylebox_override("panel", _panel_bg())
	add_child(pause_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	pause_panel.add_child(vb)
	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(title, 28)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	vb.add_child(title)
	var resume_btn := _make_button("Resume")
	resume_btn.pressed.connect(func(): get_tree().current_scene.toggle_pause())
	vb.add_child(resume_btn)
	var settings_btn := _make_button("Settings")
	settings_btn.pressed.connect(func(): show_settings("pause"))
	vb.add_child(settings_btn)
	var save_btn := _make_button("Save & go to menu")
	save_btn.pressed.connect(func(): get_tree().current_scene.save_and_show_menu())
	vb.add_child(save_btn)
	var quit_btn := _make_button("Quit game")
	quit_btn.pressed.connect(func(): quit_requested.emit())
	vb.add_child(quit_btn)


func _build_settings() -> void:
	settings_panel = PanelContainer.new()
	settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	settings_panel.position = Vector2(-260, -260)
	settings_panel.size = Vector2(520, 520)
	settings_panel.add_theme_stylebox_override("panel", _panel_bg())
	add_child(settings_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	settings_panel.add_child(vb)
	var title := Label.new()
	title.text = "Settings"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(title, 28)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	vb.add_child(title)
	# Graphics quality.
	var ql := Label.new()
	ql.text = "Graphics quality"
	_apply_font(ql, 20)
	vb.add_child(ql)
	quality_option = OptionButton.new()
	quality_option.add_item("Low — fast, less pretty", 0)
	quality_option.add_item("Medium", 1)
	quality_option.add_item("High — prettiest", 2)
	quality_option.add_item("Ultra — max detail (needs a strong device)", 3)
	quality_option.selected = Settings.quality
	quality_option.item_selected.connect(func(i: int): Settings.apply_preset(i))
	vb.add_child(quality_option)
	# v5: recommended preset hint (device heuristic) + streaming radius.
	var rec := Label.new()
	rec.text = "Recommended for this device: " + Settings.preset_name(Settings.recommend_preset())
	rec.add_theme_color_override("font_color", Color(0.7, 0.9, 0.7))
	vb.add_child(rec)
	var sr := Label.new()
	sr.text = "World streaming radius: %d m (Low 400 / Medium 600 / High 800 / Ultra 1000)" % int(Settings.streaming_radius)
	vb.add_child(sr)
	# Volume.
	var vl := Label.new()
	vl.text = "Sound volume"
	_apply_font(vl, 20)
	vb.add_child(vl)
	volume_slider = HSlider.new()
	volume_slider.min_value = 0.0
	volume_slider.max_value = 1.0
	volume_slider.step = 0.05
	volume_slider.value = Settings.volume
	volume_slider.value_changed.connect(func(v: float): Settings.volume = v; Settings.apply_volume())
	vb.add_child(volume_slider)
	# Mouse sensitivity.
	var sl := Label.new()
	sl.text = "Mouse sensitivity"
	_apply_font(sl, 20)
	vb.add_child(sl)
	sens_slider = HSlider.new()
	sens_slider.min_value = 0.3
	sens_slider.max_value = 2.5
	sens_slider.step = 0.1
	sens_slider.value = Settings.mouse_sensitivity
	sens_slider.value_changed.connect(func(v: float): Settings.mouse_sensitivity = v)
	vb.add_child(sens_slider)
	# Day speed.
	var dl := Label.new()
	dl.text = "Day speed (1 day = 4 min x speed)"
	_apply_font(dl, 20)
	vb.add_child(dl)
	day_speed_slider = HSlider.new()
	day_speed_slider.min_value = 0.25
	day_speed_slider.max_value = 4.0
	day_speed_slider.step = 0.25
	day_speed_slider.value = Settings.day_speed
	day_speed_slider.value_changed.connect(func(v: float): Settings.day_speed = v)
	vb.add_child(day_speed_slider)
	# Touch controls.
	touch_check = CheckBox.new()
	touch_check.text = "Show touch controls (on touch devices)"
	touch_check.button_pressed = Settings.touch_visible
	_apply_font(touch_check, 19)
	touch_check.toggled.connect(func(on: bool): Settings.touch_visible = on)
	vb.add_child(touch_check)
	# v7: touch mode — Always / Auto / Hide (tap to cycle).
	var tm_btn := Button.new()
	tm_btn.text = "Touch controls: " + Settings.touch_mode.capitalize()
	_apply_font(tm_btn, 19)
	tm_btn.pressed.connect(func():
		var modes: Array[String] = ["auto", "always", "hide"]
		var i := modes.find(Settings.touch_mode)
		Settings.touch_mode = modes[(i + 1) % modes.size()]
		tm_btn.text = "Touch controls: " + Settings.touch_mode.capitalize()
		Settings.save_settings()
	)
	vb.add_child(tm_btn)
	fps_check = CheckBox.new()
	fps_check.text = "Show FPS counter"
	fps_check.button_pressed = Settings.show_fps
	_apply_font(fps_check, 19)
	fps_check.toggled.connect(func(on: bool): Settings.show_fps = on)
	vb.add_child(fps_check)
	# UI scale (v4-UI: responsive HUD sizing).
	var ul := Label.new()
	ul.text = "UI scale (HUD size)"
	_apply_font(ul, 20)
	vb.add_child(ul)
	var ui_slider := HSlider.new()
	ui_slider.min_value = 0.8
	ui_slider.max_value = 1.3
	ui_slider.step = 0.05
	ui_slider.value = Settings.ui_scale
	ui_slider.value_changed.connect(func(v: float):
		Settings.ui_scale = v
		var h := get_tree().current_scene.get_node_or_null("HUD") as HUD
		if h:
			h._apply_ui_scale())
	vb.add_child(ui_slider)
	# Back button.
	var back_btn := _make_button("Back")
	back_btn.pressed.connect(func(): _back_from_settings())
	vb.add_child(back_btn)


func _back_from_settings() -> void:
	Settings.save_settings()
	get_tree().current_scene.apply_settings()
	if _return_to == "pause":
		show_pause()
	else:
		show_home()


func show_home() -> void:
	home_panel.visible = true
	pause_panel.visible = false
	settings_panel.visible = false
	if loading_panel:
		loading_panel.visible = false
		loading_active = false
	continue_btn.disabled = not Settings.has_save()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func show_pause() -> void:
	home_panel.visible = false
	pause_panel.visible = true
	settings_panel.visible = false
	if loading_panel:
		loading_panel.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func show_settings(from: String) -> void:
	_return_to = from
	home_panel.visible = false
	pause_panel.visible = false
	settings_panel.visible = true
	if loading_panel:
		loading_panel.visible = false
	# Refresh widgets from current values.
	quality_option.selected = Settings.quality
	volume_slider.value = Settings.volume
	sens_slider.value = Settings.mouse_sensitivity
	day_speed_slider.value = Settings.day_speed
	touch_check.button_pressed = Settings.touch_visible
	if fps_check:
		fps_check.button_pressed = Settings.show_fps


func hide_all() -> void:
	home_panel.visible = false
	pause_panel.visible = false
	settings_panel.visible = false
	if loading_panel:
		loading_panel.visible = false
		loading_active = false
