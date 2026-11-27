class_name IconGlyph
extends Control
## Drawn (vector) pictogram — no emoji, no text-only buttons.
## icon names: jump, sprint, crouch, punch, fire, aim, reload, steer_left,
## steer_right, gas, brake, horn, camera, exit, menu, phone, map, settings,
## pause, inventory, save, missions, bank, gun, plus, minus, close, swim, drive
var icon: String = "jump"
var color: Color = Color(1, 1, 1, 0.9)
var line_width: float = 3.0


func _init(p_icon: String = "jump") -> void:
	icon = p_icon
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.32
	match icon:
		"jump":
			# Stick figure mid-jump: head, torso leaning, bent legs, arms up.
			draw_circle(c + Vector2(0, -r * 1.05), r * 0.32, color)
			draw_line(c + Vector2(0, -r * 0.7), c + Vector2(r * 0.15, r * 0.1), color, line_width)
			draw_line(c + Vector2(r * 0.15, r * 0.1), c + Vector2(-r * 0.55, r * 0.75), color, line_width)
			draw_line(c + Vector2(r * 0.15, r * 0.1), c + Vector2(r * 0.7, r * 0.55), color, line_width)
			draw_line(c + Vector2(0, -r * 0.7), c + Vector2(-r * 0.55, -r * 1.15), color, line_width)
			draw_line(c + Vector2(0, -r * 0.7), c + Vector2(r * 0.6, -r * 1.05), color, line_width)
			draw_arc(c + Vector2(0, r * 1.15), r * 0.45, PI * 0.15, PI * 0.85, 12, Color(color, 0.7), 2.0)
		"sprint":
			draw_circle(c + Vector2(-r * 0.3, -r * 0.9), r * 0.3, color)
			draw_line(c + Vector2(-r * 0.3, -r * 0.6), c + Vector2(r * 0.3, -r * 0.1), color, line_width)
			draw_line(c + Vector2(r * 0.3, -r * 0.1), c + Vector2(r * 0.95, r * 0.5), color, line_width)
			draw_line(c + Vector2(r * 0.3, -r * 0.1), c + Vector2(-r * 0.5, r * 0.7), color, line_width)
			draw_line(c + Vector2(-r * 0.1, -r * 0.35), c + Vector2(r * 0.8, -r * 0.75), color, line_width)
			draw_line(c + Vector2(-r * 0.1, -r * 0.35), c + Vector2(-r * 0.9, -r * 0.1), color, line_width)
			# Speed lines.
			for i in range(3):
				var y := -r * 0.9 + float(i) * r * 0.45
				draw_line(c + Vector2(-r * 1.3, y), c + Vector2(-r * 0.85, y), Color(color, 0.55), 2.0)
		"crouch":
			draw_circle(c + Vector2(-r * 0.35, -r * 0.55), r * 0.32, color)
			draw_line(c + Vector2(-r * 0.35, -r * 0.2), c + Vector2(r * 0.25, r * 0.1), color, line_width)
			draw_line(c + Vector2(r * 0.25, r * 0.1), c + Vector2(r * 0.85, r * 0.35), color, line_width)
			draw_line(c + Vector2(r * 0.25, r * 0.1), c + Vector2(-r * 0.35, r * 0.55), color, line_width)
			draw_line(c + Vector2(-r * 0.2, -r * 0.05), c + Vector2(r * 0.55, -r * 0.45), color, line_width)
			draw_line(c + Vector2(-r * 1.1, r * 0.85), c + Vector2(r * 1.1, r * 0.85), Color(color, 0.6), 2.0)
		"punch":
			draw_circle(c + Vector2(-r * 0.55, -r * 0.35), r * 0.3, color)
			draw_line(c + Vector2(-r * 0.55, -r * 0.05), c + Vector2(r * 0.1, r * 0.1), color, line_width)
			draw_line(c + Vector2(-r * 0.4, -r * 0.15), c + Vector2(r * 0.95, -r * 0.55), color, line_width)
			draw_circle(c + Vector2(r * 1.05, -r * 0.6), r * 0.28, color)
			draw_line(c + Vector2(r * 0.1, r * 0.1), c + Vector2(r * 0.45, r * 0.7), color, line_width)
			draw_line(c + Vector2(r * 0.1, r * 0.1), c + Vector2(-r * 0.45, r * 0.75), color, line_width)
		"fire", "aim":
			# Crosshair + barrel.
			draw_arc(c, r, 0, TAU, 24, color, line_width)
			draw_line(c + Vector2(-r * 1.35, 0), c + Vector2(-r * 0.55, 0), color, line_width)
			draw_line(c + Vector2(r * 0.55, 0), c + Vector2(r * 1.35, 0), color, line_width)
			draw_line(c + Vector2(0, -r * 1.35), c + Vector2(0, -r * 0.55), color, line_width)
			draw_line(c + Vector2(0, r * 0.55), c + Vector2(0, r * 1.35), color, line_width)
			draw_circle(c, r * 0.14, color)
		"reload":
			draw_arc(c, r * 0.9, -PI * 0.35, PI * 1.15, 24, color, line_width)
			var tip := c + Vector2(cos(-PI * 0.35), sin(-PI * 0.35)) * r * 0.9
			var d := Vector2(cos(-PI * 0.35 + PI * 0.5), sin(-PI * 0.35 + PI * 0.5))
			draw_colored_polygon(PackedVector2Array([tip + d * r * 0.35, tip - d * r * 0.35, tip + Vector2(d.y, -d.x) * r * 0.3]), color)
			draw_circle(c, r * 0.18, color)
		"steer_left", "steer_right":
			var s := 1.0 if icon == "steer_right" else -1.0
			var pts := PackedVector2Array([
				c + Vector2(s * r * 0.9, 0), c + Vector2(-s * r * 0.2, -r * 0.85), c + Vector2(-s * r * 0.2, r * 0.85)])
			draw_colored_polygon(pts, color)
		"gas":
			draw_arc(c + Vector2(0, r * 0.2), r * 0.8, PI, TAU, 16, color, line_width)
			draw_line(c + Vector2(-r * 0.8, r * 0.2), c + Vector2(r * 0.8, r * 0.2), color, line_width)
			draw_line(c + Vector2(0, -r * 0.6), c + Vector2(0, -r * 1.2), color, line_width)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, -r * 1.35), c + Vector2(-r * 0.3, -r * 0.85), c + Vector2(r * 0.3, -r * 0.85)]), color)
		"brake":
			draw_arc(c, r * 0.9, 0, TAU, 24, color, line_width)
			draw_line(c + Vector2(-r * 0.5, -r * 0.5), c + Vector2(r * 0.5, r * 0.5), color, line_width + 1.0)
			draw_line(c + Vector2(r * 0.5, -r * 0.5), c + Vector2(-r * 0.5, r * 0.5), color, line_width + 1.0)
		"horn":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.9, -r * 0.3), c + Vector2(-r * 0.9, r * 0.3),
				c + Vector2(-r * 0.2, r * 0.55), c + Vector2(-r * 0.2, -r * 0.55)]), color)
			draw_arc(c + Vector2(-r * 0.1, 0), r * 0.7, -PI * 0.35, PI * 0.35, 12, color, 2.0)
			draw_arc(c + Vector2(-r * 0.1, 0), r * 1.0, -PI * 0.35, PI * 0.35, 12, Color(color, 0.6), 2.0)
		"camera":
			var rect := Rect2(c - Vector2(r * 0.9, r * 0.6), Vector2(r * 1.8, r * 1.2))
			draw_rect(rect, Color(0, 0, 0, 0), false, line_width)
			draw_circle(c, r * 0.35, color)
			draw_line(c + Vector2(r * 0.9, -r * 0.3), c + Vector2(r * 1.25, -r * 0.6), color, line_width)
			draw_line(c + Vector2(r * 0.9, r * 0.3), c + Vector2(r * 1.25, r * 0.6), color, line_width)
		"menu":
			for i in range(3):
				var y := -r * 0.7 + float(i) * r * 0.7
				draw_line(c + Vector2(-r, y), c + Vector2(r, y), color, line_width)
		"phone":
			var rect := Rect2(c - Vector2(r * 0.55, r * 0.95), Vector2(r * 1.1, r * 1.9))
			draw_rect(rect, Color(0, 0, 0, 0), false, line_width)
			draw_line(c + Vector2(-r * 0.55, -r * 0.55), c + Vector2(r * 0.55, -r * 0.55), color, 2.0)
			draw_circle(c + Vector2(0, r * 0.7), r * 0.12, color)
		"map":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.9, -r * 0.5), c + Vector2(-r * 0.2, -r * 0.85),
				c + Vector2(r * 0.6, -r * 0.4), c + Vector2(r * 0.9, -r * 0.6),
				c + Vector2(r * 0.9, r * 0.6), c + Vector2(r * 0.2, r * 0.85),
				c + Vector2(-r * 0.6, r * 0.4), c + Vector2(-r * 0.9, r * 0.6)]), Color(color, 0.25))
			draw_line(c + Vector2(-r * 0.2, -r * 0.85), c + Vector2(-r * 0.2, r * 0.85), color, 2.0)
			draw_line(c + Vector2(r * 0.6, -r * 0.4), c + Vector2(r * 0.6, r * 0.6), color, 2.0)
			draw_circle(c + Vector2(-r * 0.55, r * 0.1), r * 0.2, Color(0.9, 0.2, 0.4))
		"bank":
			draw_line(c + Vector2(-r, -r * 0.2), c + Vector2(0, -r), color, line_width)
			draw_line(c + Vector2(0, -r), c + Vector2(r, -r * 0.2), color, line_width)
			for i in range(3):
				var x := -r * 0.6 + float(i) * r * 0.6
				draw_line(c + Vector2(x, -r * 0.1), c + Vector2(x, r * 0.7), color, line_width)
			draw_line(c + Vector2(-r, r * 0.8), c + Vector2(r, r * 0.8), color, line_width)
		"gun":
			draw_line(c + Vector2(-r, -r * 0.2), c + Vector2(r * 0.7, -r * 0.2), color, line_width + 1.0)
			draw_line(c + Vector2(-r * 0.2, -r * 0.2), c + Vector2(-r * 0.35, r * 0.8), color, line_width + 1.0)
			draw_line(c + Vector2(r * 0.7, -r * 0.2), c + Vector2(r * 0.7, r * 0.15), color, line_width)
		"drive":
			var body := Rect2(c - Vector2(r * 0.95, r * 0.25), Vector2(r * 1.9, r * 0.55))
			draw_rect(body, color, true)
			draw_circle(c + Vector2(-r * 0.55, r * 0.45), r * 0.28, color)
			draw_circle(c + Vector2(r * 0.55, r * 0.45), r * 0.28, color)
			draw_rect(Rect2(c + Vector2(-r * 0.45, -r * 0.65), Vector2(r * 0.9, r * 0.45)), color, true)
		"exit":
			draw_line(c + Vector2(-r * 0.3, -r * 0.8), c + Vector2(-r * 0.3, r * 0.8), color, line_width)
			draw_line(c + Vector2(r * 0.9, 0), c + Vector2(r * 0.1, -r * 0.6), color, line_width)
			draw_line(c + Vector2(r * 0.9, 0), c + Vector2(r * 0.1, r * 0.6), color, line_width)
			draw_line(c + Vector2(-r * 0.3, 0), c + Vector2(r * 0.9, 0), color, line_width)
		"plus":
			draw_line(c + Vector2(-r * 0.8, 0), c + Vector2(r * 0.8, 0), color, line_width)
			draw_line(c + Vector2(0, -r * 0.8), c + Vector2(0, r * 0.8), color, line_width)
		"minus":
			draw_line(c + Vector2(-r * 0.8, 0), c + Vector2(r * 0.8, 0), color, line_width)
		"close":
			draw_line(c + Vector2(-r * 0.6, -r * 0.6), c + Vector2(r * 0.6, r * 0.6), color, line_width)
			draw_line(c + Vector2(r * 0.6, -r * 0.6), c + Vector2(-r * 0.6, r * 0.6), color, line_width)
		"pause":
			draw_line(c + Vector2(-r * 0.35, -r * 0.8), c + Vector2(-r * 0.35, r * 0.8), color, line_width + 1.0)
			draw_line(c + Vector2(r * 0.35, -r * 0.8), c + Vector2(r * 0.35, r * 0.8), color, line_width + 1.0)
		"save":
			draw_rect(Rect2(c - Vector2(r * 0.7, r * 0.7), Vector2(r * 1.4, r * 1.4)), Color(0, 0, 0, 0), false, line_width)
			draw_line(c + Vector2(-r * 0.7, -r * 0.2), c + Vector2(r * 0.7, -r * 0.2), color, 2.0)
			draw_circle(c + Vector2(0, r * 0.25), r * 0.25, color)
		"settings":
			draw_arc(c, r * 0.55, 0, TAU, 20, color, line_width)
			for i in range(6):
				var a := TAU * float(i) / 6.0
				var d := Vector2(cos(a), sin(a))
				draw_line(c + d * r * 0.7, c + d * r * 1.0, color, line_width)
		"missions":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, -r), c + Vector2(r * 0.85, -r * 0.25), c + Vector2(r * 0.5, r * 0.85),
				c + Vector2(-r * 0.5, r * 0.85), c + Vector2(-r * 0.85, -r * 0.25)]), Color(color, 0.3))
			draw_arc(c, r * 0.9, 0, TAU, 20, color, 2.0)
		"inventory":
			draw_rect(Rect2(c - Vector2(r, r * 0.75), Vector2(r * 2.0, r * 1.5)), Color(0, 0, 0, 0), false, line_width)
			draw_line(c + Vector2(0, -r * 0.75), c + Vector2(0, r * 0.75), color, 2.0)
			draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), color, 2.0)
		"swim":
			for i in range(2):
				var y := -r * 0.3 + float(i) * r * 0.6
				draw_arc(c + Vector2(-r * 0.5, y), r * 0.35, 0, PI, 10, color, 2.0)
				draw_arc(c + Vector2(r * 0.3, y), r * 0.35, 0, PI, 10, color, 2.0)
		_:
			draw_arc(c, r, 0, TAU, 20, color, line_width)
