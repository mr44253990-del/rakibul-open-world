class_name MapView
extends Control
## GTA-style satellite map drawn with Control._draw(): mottled
## satellite ground (city grey, parks green, beach sand, sea/lake blue,
## desert sand, snow white), building blocks, roads with dark outlines,
## player arrow (rotates with yaw), NPC dots, car dots, mission beacon,
## custom marker. North is up. Used by the small minimap and the full map.
## v4: satellite look instead of the v3 dark schematic map.

var zoom: float = 1.0 # 1 = whole 4km map fits; >1 zooms in on the player
var show_labels: bool = false
var player_pos: Vector3 = Vector3.ZERO
var player_yaw: float = 0.0
var npcs: Array = []
var cars: Array = []
var mission_target: Vector3 = Vector3.ZERO
var mission_active: bool = false
var _speckle_seed: int = 1234


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func world_to_map(world: Vector2) -> Vector2:
	# Centre on the player when zoomed in, else on the map centre.
	var centre := Vector2(player_pos.x, player_pos.z) if zoom > 1.01 else Vector2.ZERO
	var half := TerrainMath.HALF
	var scale := (size.x * 0.5 / half) * zoom
	var p := (world - centre) * scale + size * 0.5
	# Flip Z: map +y is north (-z in world).
	p.y = size.y - p.y
	return p


func map_to_world(map_pos: Vector2) -> Vector2:
	var centre := Vector2(player_pos.x, player_pos.z) if zoom > 1.01 else Vector2.ZERO
	var half := TerrainMath.HALF
	var scale := (size.x * 0.5 / half) * zoom
	var p := Vector2(map_pos.x, size.y - map_pos.y)
	return (p - size * 0.5) / scale + centre


func _draw() -> void:
	# Satellite base: mottled green-grey ground.
	var bg := Color(0.42, 0.48, 0.36, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), bg)
	var half := TerrainMath.HALF
	var scale := (size.x * 0.5 / half) * zoom
	# Speckle (deterministic pseudo-random dots for a satellite feel).
	var rng := RandomNumberGenerator.new()
	rng.seed = _speckle_seed
	for i in range(220):
		var sp := Vector2(rng.randf_range(0.0, size.x), rng.randf_range(0.0, size.y))
		var tone := rng.randf_range(-0.06, 0.06)
		draw_circle(sp, rng.randf_range(1.0, 3.5), Color(0.42 + tone, 0.48 + tone, 0.36 + tone, 0.5))
	# Sea (east edge) + lake: blue water.
	var sea_a := world_to_map(Vector2(TerrainMath.SEA_X, -half))
	var sea_b := world_to_map(Vector2(half, half))
	draw_rect(Rect2(Vector2(minf(sea_a.x, sea_b.x), minf(sea_a.y, sea_b.y)),
		Vector2(absf(sea_b.x - sea_a.x), absf(sea_b.y - sea_a.y))), Color(0.12, 0.38, 0.62, 1.0))
	# Zones (city/village/jungle/lake/mountain/desert/snow/beach).
	for z in TerrainMath.zones():
		var c: Vector2 = z[0]
		var r: float = z[1]
		var col: Color = z[2]
		var mp := world_to_map(c)
		# Satellite zone colours: brighter, less transparent than v3.
		var sat := Color(col.r, col.g, col.b, 0.85)
		if String(z[3]) == "Lake":
			sat = Color(0.12, 0.38, 0.62, 1.0)
		elif String(z[3]) == "Beach":
			sat = Color(0.88, 0.8, 0.52, 0.95)
		elif String(z[3]) == "Snow":
			sat = Color(0.92, 0.94, 0.98, 0.95)
		elif String(z[3]) == "Desert":
			sat = Color(0.85, 0.7, 0.42, 0.95)
		elif String(z[3]) == "Jungle":
			sat = Color(0.16, 0.42, 0.18, 0.9)
		elif String(z[3]) == "City":
			sat = Color(0.58, 0.58, 0.6, 0.9)
		draw_circle(mp, r * scale, sat)
		if show_labels:
			var f := ThemeDB.fallback_font
			if f:
				draw_string(f, mp + Vector2(-24, 4), String(z[3]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.9))
	# Parks: bright green rectangles in the city + mela area + park.
	var park_col := Color(0.22, 0.55, 0.24, 0.95)
	for pr in [Rect2(Vector2(300, 300), Vector2(60, 60)), Rect2(Vector2(500, 500), Vector2(70, 50)),
			Rect2(Vector2(100, -200), Vector2(300, 60)), Rect2(Vector2(655, 665), Vector2(90, 70))]:
		var a := world_to_map(pr.position)
		var b := world_to_map(pr.position + pr.size)
		var r := Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), Vector2(absf(b.x - a.x), absf(b.y - a.y)))
		draw_rect(r, park_col)
	# City building blocks (small grey squares between grid roads).
	var block_col := Color(0.38, 0.39, 0.42, 0.95)
	for bx in [325.0, 475.0, 625.0]:
		for bz in [325.0, 475.0, 625.0]:
			var mp := world_to_map(Vector2(bx, bz))
			var s := 34.0 * scale
			draw_rect(Rect2(mp - Vector2(s, s) * 0.5, Vector2(s, s)), block_col)
	# Roads: dark outline, then light centre (reads like a real map).
	for seg in TerrainMath.road_segments():
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var w: float = seg[2]
		var lw := maxf(2.0, w * scale * 1.3)
		var dirt := TerrainMath.is_on_dirt_road((a.x + b.x) * 0.5, (a.y + b.y) * 0.5)
		var col := Color(0.72, 0.6, 0.42, 0.95) if dirt else Color(0.85, 0.83, 0.78, 0.95)
		draw_line(world_to_map(a), world_to_map(b), Color(0.1, 0.1, 0.1, 0.9), lw + 2.0)
		draw_line(world_to_map(a), world_to_map(b), col, lw)
	# Mission beacon.
	if mission_active:
		var mp := world_to_map(Vector2(mission_target.x, mission_target.z))
		_draw_diamond(mp, 9.0, Color(1.0, 0.8, 0.1))
		draw_arc(mp, 13.0, 0, TAU, 24, Color(1.0, 0.8, 0.1, 0.6), 2.0)
	# Custom marker.
	if Game.marker_active:
		var mp := world_to_map(Vector2(Game.marker_pos.x, Game.marker_pos.z))
		_draw_pin(mp, Color(1.0, 0.25, 0.25))
	# Cars (white circles with blue centre).
	for c in cars:
		if c == null:
			continue
		var mp := world_to_map(Vector2(c.global_position.x, c.global_position.z))
		draw_circle(mp, 4.5, Color(1, 1, 1))
		draw_circle(mp, 2.5, Color(0.3, 0.6, 1.0))
	# NPCs (green dots).
	for n in npcs:
		if n == null:
			continue
		var mp := world_to_map(Vector2(n.global_position.x, n.global_position.z))
		draw_circle(mp, 3.0, Color(0.3, 1.0, 0.4))
	# Player arrow (magenta/purple like the reference, white outline).
	var pp := world_to_map(Vector2(player_pos.x, player_pos.z))
	var dir := Vector2(-sin(player_yaw), cos(player_yaw)) # world -z is north
	var fwd := pp + dir * 12.0
	var left := pp + Vector2(dir.y, -dir.x) * 6.0 - dir * 6.0
	var right := pp - Vector2(dir.y, -dir.x) * 6.0 - dir * 6.0
	draw_colored_polygon(PackedVector2Array([fwd, left, right]), Color(0.75, 0.2, 0.95))
	draw_arc(pp, 14.0, 0, TAU, 24, Color(1, 1, 1, 0.6), 1.5)


func _draw_diamond(c: Vector2, r: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)


func _draw_pin(c: Vector2, col: Color) -> void:
	draw_circle(c + Vector2(0, -4), 5.0, col)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-5, -2), c + Vector2(5, -2), c + Vector2(0, 8)]), col)
	draw_circle(c + Vector2(0, -4), 2.0, Color(1, 1, 1))
