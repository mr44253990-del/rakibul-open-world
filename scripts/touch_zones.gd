class_name TouchZones
extends Control
## v8 split-screen touch zones.
## Left half  = virtual joystick (movement). Right half = camera drag
## (yaw/pitch). Multitouch: the joystick finger and the camera finger
## are tracked by SEPARATE touch indices, so both work at the same time
## and one touch can never be both. A joystick touch is never taken as
## a camera drag, and vice versa.
## Buttons sit ABOVE this control in the tree, so a touch on a button
## never reaches here and never rotates the camera. The minimap, Quick
## Menu button, context button, mission banner and status panel rects
## are excluded the same way (this control is MOUSE_FILTER_PASS, so an
## excluded touch falls through to the control underneath).
## On foot the drag calls Player.apply_touch_look(); while driving it
## calls Car.apply_look_delta() on the driven car. PC keeps WASD +
## captured-mouse look in player.gd.
## Touch mode Auto/Always/Hide lives in Settings (v7) and is applied by
## the HUD (touch_controls.visible); a hidden control gets no input,
## and hiding this control resets any in-flight touch (see below).

const ZONE_JOYSTICK := 0
const ZONE_CAMERA := 1
const JOYSTICK_FRACTION := 0.5 # left half of the screen
const LOOK_FACTOR := 0.0045 # same base factor as the old LookArea

var hud: HUD = null
var joystick = null # HUD.FloatingJoystick (untyped: inner class)
var joy_index: int = -1
var cam_index: int = -1
var _cam_last: Vector2 = Vector2.ZERO
var _mouse_zone: int = -1 # mouse fallback when touch emulation is off
var _mouse_last: Vector2 = Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
		reset()


## Which zone a screen point belongs to (viewport coordinates).
static func zone_for(pos: Vector2, vp_size: Vector2) -> int:
	return ZONE_JOYSTICK if pos.x < vp_size.x * JOYSTICK_FRACTION else ZONE_CAMERA


static func is_joystick_zone(pos: Vector2, vp_size: Vector2) -> bool:
	return zone_for(pos, vp_size) == ZONE_JOYSTICK


## Release both tracked touches and park the joystick.
func reset() -> void:
	joy_index = -1
	cam_index = -1
	_mouse_zone = -1
	if joystick != null and joystick.has_method("reset"):
		joystick.reset()


func _touch_emulated() -> bool:
	return bool(ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse", false))


## Touches starting on interactive UI must fall through to that UI
## instead of starting a joystick / camera drag. (Buttons are above
## this control already; these are the siblings below it.)
func _excluded(pos: Vector2) -> bool:
	if hud == null:
		return false
	if hud.minimap != null and hud.minimap.visible:
		var m := hud.minimap.get_global_rect().grow_individual(0, 0, 0, 48)
		if m.has_point(pos):
			return true
	if hud.quick_menu_button != null and hud.quick_menu_button.visible:
		if hud.quick_menu_button.get_global_rect().has_point(pos):
			return true
	if hud.context_button != null and hud.context_button.visible:
		if hud.context_button.get_global_rect().has_point(pos):
			return true
	if hud.mission_banner != null and hud.mission_banner.visible:
		if hud.mission_banner.get_global_rect().has_point(pos):
			return true
	if hud.status_panel != null and hud.status_panel.visible:
		if hud.status_panel.get_global_rect().has_point(pos):
			return true
	return false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_on_touch(event)
	elif event is InputEventScreenDrag:
		_on_drag(event)
	elif event is InputEventMouseButton and not _touch_emulated():
		_on_mouse_button(event)
	elif event is InputEventMouseMotion and not _touch_emulated():
		_on_mouse_motion(event)


func _on_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		if _excluded(event.position):
			return
		var vp := get_viewport().get_visible_rect().size
		if zone_for(event.position, vp) == ZONE_JOYSTICK:
			# While driving the joystick is hidden (steer buttons
			# replace it), so a left-half touch must not drive it.
			if joy_index == -1 and joystick != null and joystick.visible:
				if joystick.touch_begin(event.position, event.index):
					joy_index = event.index
		else:
			if cam_index == -1:
				cam_index = event.index
				_cam_last = event.position
	else:
		if event.index == joy_index:
			if joystick != null:
				joystick.touch_end(event.index)
			joy_index = -1
		elif event.index == cam_index:
			cam_index = -1


func _on_drag(event: InputEventScreenDrag) -> void:
	if event.index == joy_index:
		if joystick != null:
			joystick.touch_drag(event.position, event.index)
	elif event.index == cam_index:
		var rel := event.position - _cam_last
		_cam_last = event.position
		_apply_look(rel)


## Mouse fallback (only when touch emulation is off; with emulation on
## the mouse already arrives here as ScreenTouch/ScreenDrag).
func _on_mouse_button(event: InputEventMouseButton) -> void:
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		if _excluded(event.position):
			return
		var vp := get_viewport().get_visible_rect().size
		_mouse_zone = zone_for(event.position, vp)
		_mouse_last = event.position
		if _mouse_zone == ZONE_JOYSTICK:
			if joystick != null and joystick.visible:
				if joystick.touch_begin(event.position, -1):
					joy_index = -1 # mouse joystick has no touch index
				else:
					_mouse_zone = -1
	else:
		if _mouse_zone == ZONE_JOYSTICK and joystick != null:
			joystick.touch_end(-1)
		_mouse_zone = -1


func _on_mouse_motion(event: InputEventMouseMotion) -> void:
	if _mouse_zone == -1:
		return
	if _mouse_zone == ZONE_JOYSTICK:
		if joystick != null:
			joystick.touch_drag(event.position, -1)
	else:
		var rel := event.position - _mouse_last
		_mouse_last = event.position
		_apply_look(rel)


func _apply_look(rel: Vector2) -> void:
	var d := rel * LOOK_FACTOR * Settings.mouse_sensitivity
	if hud == null:
		return
	if Game.driving:
		var car := hud.active_car()
		if car != null:
			car.apply_look_delta(d)
			return
	if hud.player != null:
		hud.player.apply_touch_look(d)


## First screen point in the wanted half that is not on excluded UI
## (scans down from the top edge; used by the self-test so it works
## even in a tiny headless viewport where the minimap covers most of
## the screen).
static func _pick_test_point(z: TouchZones, want_joy: bool) -> Vector2:
	var vs := z.get_viewport().get_visible_rect().size
	if vs.x < 10.0 or vs.y < 10.0:
		vs = Vector2(1280, 720)
	var x := vs.x * (0.16 if want_joy else 0.78)
	var y := 4.0
	while y < vs.y - 4.0:
		var p := Vector2(x, y)
		if not z._excluded(p):
			return p
		y += 8.0
	return Vector2(x, vs.y * 0.5)


## ---- v8 self-test checks (called by the v8 verification driver;
## main.gd's --selftest flow is owned outside this stream, so these
## live here as callable checks instead of edits to main.gd).
## Returns an Array of [label, ok] pairs.
static func selftest_checks(h: HUD) -> Array:
	var out: Array = []
	var z: TouchZones = h.touch_zones if h != null else null
	out.append(["v8 orientation landscape", int(ProjectSettings.get_setting("display/window/handheld/orientation", -1)) == 0])
	var vw := int(ProjectSettings.get_setting("display/window/size/viewport_width", 0))
	var vh := int(ProjectSettings.get_setting("display/window/size/viewport_height", 0))
	out.append(["v8 viewport landscape 1280x720", vw == 1280 and vh == 720])
	out.append(["v8 touch zones node exists", z != null])
	out.append(["v8 joystick zone is left half", zone_for(Vector2(100, 500), Vector2(1280, 720)) == ZONE_JOYSTICK])
	out.append(["v8 camera zone is right half", zone_for(Vector2(1100, 500), Vector2(1280, 720)) == ZONE_CAMERA])
	out.append(["v8 zone boundary no overlap", zone_for(Vector2(639, 360), Vector2(1280, 720)) == ZONE_JOYSTICK and zone_for(Vector2(640, 360), Vector2(1280, 720)) == ZONE_CAMERA])
	out.append(["v8 touch mode preserved", Settings.touch_mode in ["always", "auto", "hide"]])
	out.append(["v8 touch zones below buttons", z != null and h.onfoot_controls != null and z.get_index() < h.onfoot_controls.get_index()])
	if z != null and h.player != null and h.player.active and h.joystick != null and h.joystick.visible:
		# Test points relative to the real viewport size (headless runs
		# have a tiny 64x64 viewport; the game is 1280x720). _on_touch
		# zones by the same viewport size, so these must match it, and
		# they must dodge the excluded UI rects (minimap/status cover
		# most of a 64x64 viewport, so scan down from the top edge).
		var joy_pos := _pick_test_point(z, true)
		var cam_pos := _pick_test_point(z, false)
		var vs := z.get_viewport().get_visible_rect().size
		var cam_drag := Vector2(maxf(cam_pos.x - vs.x * 0.08, 0.0), minf(cam_pos.y + vs.y * 0.10, vs.y - 1.0))
		var yaw0 := h.player.rotation.y
		var joy0 := Game.joy_vector
		# Two simultaneous touches: camera finger (index 5, right half)
		# and joystick finger (index 6, left half).
		var t1 := InputEventScreenTouch.new()
		t1.index = 5
		t1.pressed = true
		t1.position = cam_pos
		z._gui_input(t1)
		var t2 := InputEventScreenTouch.new()
		t2.index = 6
		t2.pressed = true
		t2.position = joy_pos
		z._gui_input(t2)
		out.append(["v8 multitouch tracks both indices", z.cam_index == 5 and z.joy_index == 6])
		out.append(["v8 camera touch is not joystick", not h.joystick.dragging or z.joy_index == 6])
		out.append(["v8 joystick drag starts", h.joystick.dragging and h.joystick.drag_id == 6])
		var d1 := InputEventScreenDrag.new()
		d1.index = 5
		d1.position = cam_drag
		d1.relative = cam_drag - cam_pos
		z._gui_input(d1)
		out.append(["v8 camera drag rotates player", not is_equal_approx(h.player.rotation.y, yaw0)])
		var r1 := InputEventScreenTouch.new()
		r1.index = 5
		r1.pressed = false
		r1.position = cam_drag
		z._gui_input(r1)
		out.append(["v8 releasing camera keeps joystick", z.cam_index == -1 and z.joy_index == 6 and h.joystick.dragging])
		var r2 := InputEventScreenTouch.new()
		r2.index = 6
		r2.pressed = false
		r2.position = joy_pos
		z._gui_input(r2)
		out.append(["v8 releasing joystick resets vector", z.joy_index == -1 and h.joystick.value == Vector2.ZERO and Game.joy_vector == Vector2.ZERO])
		h.player.rotation.y = yaw0
		Game.joy_vector = joy0
	else:
		out.append(["v8 multitouch live test skipped (needs active on-foot player)", false])
	return out
