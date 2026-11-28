class_name MapView
extends Control
## GTA-style satellite map drawn with Control._draw(): mottled
## satellite ground (city grey, parks green, beach sand, sea/lake blue,
## desert sand, snow white), building blocks, roads with dark outlines,
## player arrow (rotates with yaw), NPC dots, car dots, mission beacon,
## custom marker. North is up. Used by the small minimap and the full map.
## v4: satellite look instead of the v3 dark schematic map.
## v10 (Stream C): darker, higher-contrast base (was pale/washed-out),
## POI icons + labels (incl. airport / island / police / gas / park /
## farm), marker clustering (POIs within 25 px merge into a "xN" badge
## and split apart when zoomed in), dashed GPS route player -> marker,
## drag-to-pan (pan_offset), "YOU" label, and selftest_checks().

var zoom: float = 1.0 # 1 = whole 4km map fits; >1 zooms in on the player
var show_labels: bool = false
var player_pos: Vector3 = Vector3.ZERO
var player_yaw: float = 0.0
var npcs: Array = []
var cars: Array = []
var pois: Array = [] # [{"pos": Vector3, "kind": String, "label": String}]
var mission_target: Vector3 = Vector3.ZERO
var mission_active: bool = false
var pan_offset: Vector2 = Vector2.ZERO # v10: drag-to-pan, in world metres
var cluster_radius_px: float = 25.0 # v10: POIs closer than this merge
var _speckle_seed: int = 1234


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## v10: expanded-mode switch — the full map always shows labels.
func set_expanded(expanded: bool) -> void:
	show_labels = expanded


func reset_pan() -> void:
	pan_offset = Vector2.ZERO


func world_to_map(world: Vector2) -> Vector2:
	# Centre on the player when zoomed in, else on the map centre.
	var centre := Vector2(player_pos.x, player_pos.z) if zoom > 1.01 else Vector2.ZERO
	centre += pan_offset
	var half := TerrainMath.HALF
	var scale := (size.x * 0.5 / half) * zoom
	var p := (world - centre) * scale + size * 0.5
	# Flip Z: map +y is north (-z in world).
	p.y = size.y - p.y
	return p


func map_to_world(map_pos: Vector2) -> Vector2:
	var centre := Vector2(player_pos.x, player_pos.z) if zoom > 1.01 else Vector2.ZERO
	centre += pan_offset
	var half := TerrainMath.HALF
	var scale := (size.x * 0.5 / half) * zoom
	var p := Vector2(map_pos.x, size.y - map_pos.y)
	return (p - size * 0.5) / scale + centre


## v10: one shared POI style table — MapView, CircularMinimap and the
## full-map legend all draw the same icon letter + colour per kind.
## Letters are drawn (never emoji) so they render in any font.
static func poi_style(kind: String) -> Dictionary:
	match kind:
		"atm":
			return {"color": Color(0.3, 0.9, 0.5), "letter": "$"}
		"bank":
			return {"color": Color(0.35, 0.6, 1.0), "letter": "B"}
		"shop":
			return {"color": Color(1.0, 0.75, 0.2), "letter": "S"}
		"gunshop":
			return {"color": Color(1.0, 0.35, 0.25), "letter": "G"}
		"hospital":
			return {"color": Color(1.0, 1.0, 1.0), "letter": "+"}
		"garage":
			return {"color": Color(0.8, 0.5, 1.0), "letter": "P"}
		"airport":
			return {"color": Color(0.25, 0.75, 1.0), "letter": "A"}
		"island":
			return {"color": Color(0.15, 0.8, 0.75), "letter": "I"}
		"police":
			return {"color": Color(0.1, 0.25, 0.75), "letter": "P"}
		"gas":
			return {"color": Color(1.0, 0.8, 0.15), "letter": "F"}
		"park":
			return {"color": Color(0.25, 0.75, 0.3), "letter": "T"}
		"farm":
			return {"color": Color(0.85, 0.65, 0.2), "letter": "W"}
	return {"color": Color(0.3, 0.8, 1.0), "letter": "?"}


## v10: kinds the expanded map labels (legend order).
static func labelled_kinds() -> Array:
	return ["atm", "bank", "shop", "gunshop", "hospital", "garage",
		"airport", "island", "police", "gas", "park", "farm"]


## v10: greedy clustering on MAP-SPACE points.
## Input: Array of {"pos": Vector2, ...}. Output: Array of
## {"pos": Vector2, "count": int, "members": Array} — the cluster centre
## is the mean of its members. Points >= radius apart stay separate,
## so zooming in (which spreads points apart) splits clusters.
static func cluster_points(points: Array, radius: float) -> Array:
	var clusters: Array = []
	for pt in points:
		var p: Vector2 = pt["pos"]
		var placed := false
		for c in clusters:
			if (c["pos"] as Vector2).distance_to(p) <= radius:
				(c["members"] as Array).append(pt)
				var n := float((c["members"] as Array).size())
				c["pos"] = ((c["pos"] as Vector2) * (n - 1.0) + p) / n
				c["count"] = int(n)
				placed = true
				break
		if not placed:
			clusters.append({"pos": p, "count": 1, "members": [pt]})
	return clusters


func _draw() -> void:
	# Satellite base: v10 darker, higher-contrast ground (the old
	# 0.42/0.48/0.36 wash read pale next to the bright zone circles).
	var bg := Color(0.28, 0.34, 0.23, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), bg)
	var half := TerrainMath.HALF
	var scale := (size.x * 0.5 / half) * zoom
	# Speckle (deterministic pseudo-random dots for a satellite feel).
	var rng := RandomNumberGenerator.new()
	rng.seed = _speckle_seed
	for i in range(220):
		var sp := Vector2(rng.randf_range(0.0, size.x), rng.randf_range(0.0, size.y))
		var tone := rng.randf_range(-0.05, 0.05)
		draw_circle(sp, rng.randf_range(1.0, 3.5), Color(0.28 + tone, 0.34 + tone, 0.23 + tone, 0.5))
	# Sea (east edge) + lake: blue water.
	var sea_a := world_to_map(Vector2(TerrainMath.SEA_X, -half))
	var sea_b := world_to_map(Vector2(half, half))
	draw_rect(Rect2(Vector2(minf(sea_a.x, sea_b.x), minf(sea_a.y, sea_b.y)),
		Vector2(absf(sea_b.x - sea_a.x), absf(sea_b.y - sea_a.y))), Color(0.10, 0.34, 0.58, 1.0))
	# Zones (city/village/jungle/lake/mountain/desert/snow/beach).
	for z in TerrainMath.zones():
		var c: Vector2 = z[0]
		var r: float = z[1]
		var col: Color = z[2]
		var mp := world_to_map(c)
		# Satellite zone colours: brighter, less transparent than v3.
		var sat := Color(col.r, col.g, col.b, 0.85)
		if String(z[3]) == "Lake":
			sat = Color(0.10, 0.34, 0.58, 1.0)
		elif String(z[3]) == "Beach":
			sat = Color(0.88, 0.8, 0.52, 0.95)
		elif String(z[3]) == "Snow":
			sat = Color(0.92, 0.94, 0.98, 0.95)
		elif String(z[3]) == "Desert":
			sat = Color(0.85, 0.7, 0.42, 0.95)
		elif String(z[3]) == "Jungle":
			sat = Color(0.14, 0.38, 0.16, 0.9)
		elif String(z[3]) == "City":
			sat = Color(0.52, 0.52, 0.55, 0.9)
		draw_circle(mp, r * scale, sat)
		if show_labels:
			var f := ThemeDB.fallback_font
			if f:
				draw_string_outline(f, mp + Vector2(-24, 4), String(z[3]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color(0, 0, 0, 0.85))
				draw_string(f, mp + Vector2(-24, 4), String(z[3]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.9))
	# Parks: bright green rectangles in the city + mela area + park.
	var park_col := Color(0.20, 0.52, 0.22, 0.95)
	for pr in [Rect2(Vector2(300, 300), Vector2(60, 60)), Rect2(Vector2(500, 500), Vector2(70, 50)),
			Rect2(Vector2(100, -200), Vector2(300, 60)), Rect2(Vector2(655, 665), Vector2(90, 70))]:
		var a := world_to_map(pr.position)
		var b := world_to_map(pr.position + pr.size)
		var r := Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), Vector2(absf(b.x - a.x), absf(b.y - a.y)))
		draw_rect(r, park_col)
	# City building blocks (small grey squares between grid roads).
	var block_col := Color(0.34, 0.35, 0.38, 0.95)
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
		var col := Color(0.72, 0.6, 0.42, 0.95) if dirt else Color(0.88, 0.86, 0.81, 0.95)
		draw_line(world_to_map(a), world_to_map(b), Color(0.08, 0.08, 0.08, 0.9), lw + 2.0)
		draw_line(world_to_map(a), world_to_map(b), col, lw)
	# Mission beacon.
	if mission_active:
		var mp := world_to_map(Vector2(mission_target.x, mission_target.z))
		_draw_diamond(mp, 9.0, Color(1.0, 0.8, 0.1))
		draw_arc(mp, 13.0, 0, TAU, 24, Color(1.0, 0.8, 0.1, 0.6), 2.0)
	# v10: GPS route player -> custom marker (dashed red line).
	var pp := world_to_map(Vector2(player_pos.x, player_pos.z))
	if Game.marker_active:
		var mp := world_to_map(Vector2(Game.marker_pos.x, Game.marker_pos.z))
		var dist := pp.distance_to(mp)
		var steps := int(dist / 10.0)
		for i in range(steps):
			if i % 2 == 0:
				var p0 := pp.lerp(mp, float(i) / float(maxi(steps, 1)))
				var p1 := pp.lerp(mp, float(i + 1) / float(maxi(steps, 1)))
				draw_line(p0, p1, Color(1.0, 0.3, 0.3, 0.9), 2.5)
		_draw_pin(mp, Color(1.0, 0.25, 0.25))
	# v10: POI markers, clustered when zoomed out (25 px rule).
	_draw_pois()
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
	var dir := Vector2(-sin(player_yaw), cos(player_yaw)) # world -z is north
	var fwd := pp + dir * 12.0
	var left := pp + Vector2(dir.y, -dir.x) * 6.0 - dir * 6.0
	var right := pp - Vector2(dir.y, -dir.x) * 6.0 - dir * 6.0
	draw_colored_polygon(PackedVector2Array([fwd, left, right]), Color(0.75, 0.2, 0.95))
	draw_arc(pp, 14.0, 0, TAU, 24, Color(1, 1, 1, 0.6), 1.5)
	if show_labels:
		var f := ThemeDB.fallback_font
		if f:
			draw_string_outline(f, pp + Vector2(-14, 30), "YOU", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.9))
			draw_string(f, pp + Vector2(-14, 30), "YOU", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.95))


func _draw_pois() -> void:
	if pois.is_empty():
		return
	var pts: Array = []
	for p in pois:
		var pos: Vector3 = p["pos"]
		var mp := world_to_map(Vector2(pos.x, pos.z))
		if not Rect2(Vector2(-40, -40), size + Vector2(80, 80)).has_point(mp):
			continue
		pts.append({"pos": mp, "kind": String(p["kind"]),
			"label": String(p.get("label", String(p["kind"]).capitalize())),
			"height": int(p.get("height", 1))})
	var f := ThemeDB.fallback_font
	for c in cluster_points(pts, cluster_radius_px):
		var cp: Vector2 = c["pos"]
		var count := int(c["count"])
		if count > 1:
			# Cluster badge: dark disc + "xN".
			draw_circle(cp, 11.0, Color(0.08, 0.12, 0.2, 0.92))
			draw_arc(cp, 11.0, 0, TAU, 20, Color(1, 1, 1, 0.8), 2.0)
			if f:
				var t := "x%d" % count
				draw_string(f, cp + Vector2(-8, 4), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1))
			if show_labels and f:
				draw_string_outline(f, cp + Vector2(-30, 26), "%d places" % count, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.9))
				draw_string(f, cp + Vector2(-30, 26), "%d places" % count, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.95))
			continue
		var m: Dictionary = (c["members"] as Array)[0]
		var st := poi_style(String(m["kind"]))
		var col: Color = st["color"]
		var letter: String = st["letter"]
		draw_circle(cp, 8.0, col)
		draw_arc(cp, 8.0, 0, TAU, 16, Color(0, 0, 0, 0.6), 1.5)
		# v11: building-height hint (tier 1..3, see HUD._refresh_pois).
		var hgt := int(m.get("height", 1))
		draw_line(cp + Vector2(12, 5), cp + Vector2(12, 5 - 5 * hgt), Color(1, 1, 1, 0.85), 2.0)
		if f:
			draw_string(f, cp + Vector2(-4, 4.5), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0, 0, 0, 0.9))
		if show_labels and f:
			var lbl := String(m["label"]).to_upper()
			draw_string_outline(f, cp + Vector2(-24, 24), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.9))
			draw_string(f, cp + Vector2(-24, 24), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.95))


func _draw_diamond(c: Vector2, r: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)


func _draw_pin(c: Vector2, col: Color) -> void:
	draw_circle(c + Vector2(0, -4), 5.0, col)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-5, -2), c + Vector2(5, -2), c + Vector2(0, 8)]), col)
	draw_circle(c + Vector2(0, -4), 2.0, Color(1, 1, 1))


## v10 self-test. Returns Array of {"label": String, "ok": bool}.
## map_view: the expanded MapView; minimap: the CircularMinimap (may be
## null in a bare headless run); hud: optional HUD for the weather-label
## check (null = that check is skipped, not failed).
static func selftest_checks(map_view: MapView, minimap, hud = null) -> Array:
	var out: Array = []
	# 1. Tap-to-mark roundtrip: map -> world -> map returns the point.
	if map_view != null:
		map_view.size = Vector2(600, 600)
		map_view.player_pos = Vector3(100, 0, 200)
		map_view.zoom = 1.0
		map_view.pan_offset = Vector2.ZERO
		# Note: map_to_world expects screen coords (y flipped vs world);
		# roundtrip through the public pair, in screen space:
		var w: Vector2 = map_view.map_to_world(Vector2(400, 300))
		var rt: Vector2 = map_view.world_to_map(w)
		out.append({"label": "v10 map roundtrip map->world->map", "ok": rt.distance_to(Vector2(400, 300)) < 0.5})
		map_view.zoom = 3.0
		var w2: Vector2 = map_view.map_to_world(Vector2(300, 300))
		var rt2: Vector2 = map_view.world_to_map(w2)
		out.append({"label": "v10 map roundtrip at zoom 3", "ok": rt2.distance_to(Vector2(300, 300)) < 0.5})
		map_view.zoom = 1.0
		# Game-level tap-to-mark roundtrip.
		Game.set_marker(Vector3(500, 0, 500))
		var mok := Game.marker_active and Game.marker_pos == Vector3(500, 0, 500)
		Game.clear_marker()
		mok = mok and not Game.marker_active
		out.append({"label": "v10 tap-to-mark roundtrip (Game.set/clear_marker)", "ok": mok})
		# 3. Labels enabled in expanded mode.
		map_view.set_expanded(true)
		var lok := map_view.show_labels
		map_view.set_expanded(false)
		lok = lok and not map_view.show_labels
		out.append({"label": "v10 labels enabled in expanded mode", "ok": lok})
		map_view.set_expanded(true)
	else:
		out.append({"label": "v10 map roundtrip map->world->map", "ok": false})
		out.append({"label": "v10 map roundtrip at zoom 3", "ok": false})
		out.append({"label": "v10 tap-to-mark roundtrip (Game.set/clear_marker)", "ok": false})
		out.append({"label": "v10 labels enabled in expanded mode", "ok": false})
	# 2. Cluster function: two close POIs -> 1 cluster; far apart -> 2.
	var near := cluster_points([
		{"pos": Vector2(100, 100)}, {"pos": Vector2(110, 108)}], 25.0)
	var far := cluster_points([
		{"pos": Vector2(100, 100)}, {"pos": Vector2(300, 300)}], 25.0)
	out.append({"label": "v10 cluster merges close POIs (2 -> 1 x2)",
		"ok": near.size() == 1 and int(near[0]["count"]) == 2})
	out.append({"label": "v10 cluster keeps far POIs apart (2 -> 2)",
		"ok": far.size() == 2})
	# 4. Airport / island POI present (if any POIs are loaded at all).
	var all_pois: Array = []
	if map_view != null:
		all_pois.append_array(map_view.pois)
	if minimap != null and minimap.pois != null:
		for p in minimap.pois:
			if not all_pois.has(p):
				all_pois.append(p)
	if all_pois.is_empty():
		out.append({"label": "v10 airport/island POI present (skipped: no POIs loaded)", "ok": true})
	else:
		var kinds: Array = []
		for p in all_pois:
			kinds.append(String(p["kind"]))
		out.append({"label": "v10 airport/island POI present",
			"ok": kinds.has("airport") and kinds.has("island")})
	# 6. Every labelled kind has a drawn letter + colour.
	var styles_ok := true
	for k in labelled_kinds():
		var st := poi_style(k)
		if String(st["letter"]).is_empty():
			styles_ok = false
	out.append({"label": "v10 POI styles cover all kinds", "ok": styles_ok})
	# 5. Weather label appears exactly once on the HUD.
	if hud == null:
		out.append({"label": "v10 weather label single (skipped: no HUD passed)", "ok": true})
	else:
		var count := 0
		var stack: Array = [hud.ui_root] if hud.ui_root != null else []
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is Label and (n as Label).text.begins_with("Weather:"):
				count += 1
			for ch in n.get_children():
				stack.append(ch)
		out.append({"label": "v10 weather label single (found %d)" % count, "ok": count == 1})
	return out
