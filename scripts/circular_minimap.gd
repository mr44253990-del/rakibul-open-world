class_name CircularMinimap
extends Control
## Real circular satellite minimap: a SubViewport + dedicated top-down
## orthographic Camera3D renders the ACTUAL 3D world (roads, terrain,
## buildings, water, trees) into a low-res ViewportTexture, shown through
## a circular shader mask. NOT a drawn picture and NOT a static image.
## A transparent overlay draws the player arrow, mission beacon, GPS
## route, POI markers and the custom marker on top, in map space.
## Performance: 256 px render target (128 px on Low), refreshed at 10 Hz.

var zoom: float = 1.0 # 1 = whole 4 km map; >1 zooms in on the player
var show_labels: bool = false
var labels_always: bool = false # v10: when true, POI labels draw even on the small minimap
var player_pos: Vector3 = Vector3.ZERO
var player_yaw: float = 0.0
var npcs: Array = []
var cars: Array = []
var mission_target: Vector3 = Vector3.ZERO
var mission_active: bool = false
var pois: Array = [] # [{"pos": Vector3, "kind": String, "label": String}]
var render_size: int = 256
var refresh_interval: float = 0.1

var _viewport: SubViewport
var _cam: Camera3D
var _tex_rect: TextureRect
var _overlay: MarkerOverlay
var _refresh_timer: float = 0.0
var _ring: Control


class MarkerOverlay:
	extends Control
	var owner_map: CircularMinimap = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if owner_map == null:
			return
		var m: CircularMinimap = owner_map
		# GPS route: dashed line from player to mission target.
		if m.mission_active:
			var a := m.world_to_map(Vector2(m.player_pos.x, m.player_pos.z))
			var b := m.world_to_map(Vector2(m.mission_target.x, m.mission_target.z))
			var dist := a.distance_to(b)
			var steps := int(dist / 10.0)
			for i in range(steps):
				if i % 2 == 0:
					var p0 := a.lerp(b, float(i) / float(maxi(steps, 1)))
					var p1 := a.lerp(b, float(i + 1) / float(maxi(steps, 1)))
					draw_line(p0, p1, Color(0.3, 0.8, 1.0, 0.9), 2.5)
			_draw_diamond(b, 8.0, Color(1.0, 0.8, 0.1))
			draw_arc(b, 12.0, 0, TAU, 20, Color(1.0, 0.8, 0.1, 0.7), 2.0)
		# v10: GPS route player -> custom marker (dashed red), as well as
		# the mission route above.
		if Game.marker_active:
			var ma := m.world_to_map(Vector2(m.player_pos.x, m.player_pos.z))
			var mb := m.world_to_map(Vector2(Game.marker_pos.x, Game.marker_pos.z))
			var mdist := ma.distance_to(mb)
			var msteps := int(mdist / 10.0)
			for i in range(msteps):
				if i % 2 == 0:
					var mp0 := ma.lerp(mb, float(i) / float(maxi(msteps, 1)))
					var mp1 := ma.lerp(mb, float(i + 1) / float(maxi(msteps, 1)))
					draw_line(mp0, mp1, Color(1.0, 0.3, 0.3, 0.9), 2.5)
		# v10: POI markers (shared styles with MapView), clustered when
		# zoomed out so nearby POIs merge into one "xN" badge.
		var pts: Array = []
		for p in m.pois:
			var pos: Vector3 = p["pos"]
			var mp := m.world_to_map(Vector2(pos.x, pos.z))
			if not Rect2(Vector2(-40, -40), m.size + Vector2(80, 80)).has_point(mp):
				continue
			pts.append({"pos": mp, "kind": String(p["kind"]),
				"label": String(p.get("label", String(p["kind"]).capitalize())),
				"height": int(p.get("height", 1))})
		var show_lab := m.show_labels or m.labels_always
		var f := ThemeDB.fallback_font
		for c in MapView.cluster_points(pts, 25.0):
			var cp: Vector2 = c["pos"]
			var count := int(c["count"])
			if count > 1:
				draw_circle(cp, 10.0, Color(0.08, 0.12, 0.2, 0.92))
				draw_arc(cp, 10.0, 0, TAU, 20, Color(1, 1, 1, 0.8), 2.0)
				if f:
					draw_string(f, cp + Vector2(-7, 4), "x%d" % count, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1))
				continue
			var mm: Dictionary = (c["members"] as Array)[0]
			var st := MapView.poi_style(String(mm["kind"]))
			var col: Color = st["color"]
			var letter: String = st["letter"]
			draw_circle(cp, 7.0, col)
			draw_arc(cp, 7.0, 0, TAU, 16, Color(0, 0, 0, 0.6), 1.5)
			# v11: building-height hint — a short vertical bar beside
			# the marker, taller for taller buildings (tier 1..3 from
			# HUD._refresh_pois; the top-down render shows roofs only,
			# so height is a tier, not a surveyed measurement).
			var hgt := int(mm.get("height", 1))
			draw_line(cp + Vector2(10, 4), cp + Vector2(10, 4 - 4 * hgt), Color(1, 1, 1, 0.85), 2.0)
			if f:
				draw_string(f, cp + Vector2(-3.5, 4.5), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0, 0, 0, 0.9))
			if show_lab and f:
				draw_string_outline(f, cp + Vector2(-22, 22), String(mm["label"]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0, 0, 0, 0.9))
				draw_string(f, cp + Vector2(-22, 22), String(mm["label"]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.95))
		# Custom marker.
		if Game.marker_active:
			var mp := m.world_to_map(Vector2(Game.marker_pos.x, Game.marker_pos.z))
			draw_circle(mp + Vector2(0, -4), 5.0, Color(1.0, 0.25, 0.25))
			draw_colored_polygon(PackedVector2Array([
				mp + Vector2(-5, -2), mp + Vector2(5, -2), mp + Vector2(0, 8)]), Color(1.0, 0.25, 0.25))
		# v11: real-time traffic — moving AI cars are amber dots with a
		# heading tick, visible from zoom > 1.0 (they are the traffic
		# that matters); parked / player cars stay white dots, only
		# when zoomed in past 1.4, otherwise the whole-map view would
		# be a dot cloud.
		if m.zoom > 1.0:
			for c in m.cars:
				if c == null or not (c is Car):
					continue
				var cc := c as Car
				var mp := m.world_to_map(Vector2(cc.global_position.x, cc.global_position.z))
				if cc.ai_mode and absf(cc.speed) > 0.5:
					draw_circle(mp, 4.0, Color(1.0, 0.65, 0.15))
					draw_arc(mp, 4.0, 0, TAU, 16, Color(1, 1, 1, 0.9), 1.5)
					var hd := Vector2(-sin(cc.rotation.y), cos(cc.rotation.y))
					draw_line(mp, mp + hd * 7.0, Color(1.0, 0.65, 0.15), 2.0)
				elif m.zoom > 1.4:
					draw_circle(mp, 3.0, Color(1, 1, 1))
		if m.zoom > 1.4:
			for n in m.npcs:
				if n == null:
					continue
				draw_circle(m.world_to_map(Vector2(n.global_position.x, n.global_position.z)), 2.5, Color(0.3, 1.0, 0.4))
		# Player arrow (magenta, rotates with yaw) — always centred.
		var pp := m.world_to_map(Vector2(m.player_pos.x, m.player_pos.z))
		var dir := Vector2(-sin(m.player_yaw), cos(m.player_yaw))
		var fwd := pp + dir * 11.0
		var left := pp + Vector2(dir.y, -dir.x) * 5.5 - dir * 5.5
		var right := pp - Vector2(dir.y, -dir.x) * 5.5 - dir * 5.5
		draw_colored_polygon(PackedVector2Array([fwd, left, right]), Color(0.75, 0.2, 0.95))
		draw_arc(pp, 13.0, 0, TAU, 20, Color(1, 1, 1, 0.65), 1.5)
		# v10: "YOU" tag under the arrow when labels are on.
		if m.show_labels or m.labels_always:
			var lf := ThemeDB.fallback_font
			if lf:
				draw_string_outline(lf, pp + Vector2(-12, 28), "YOU", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0, 0, 0, 0.9))
				draw_string(lf, pp + Vector2(-12, 28), "YOU", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.95))

	func _draw_diamond(c: Vector2, r: float, col: Color) -> void:
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)


func _ready() -> void:
	# STOP (not IGNORE): tapping the minimap opens the full map, and
	# drags starting on it must not rotate the camera behind it.
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_viewport = SubViewport.new()
	_viewport.name = "MinimapViewport"
	_viewport.size = Vector2i(render_size, render_size)
	_viewport.own_world_3d = false # render the same world, from above
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	_viewport.transparent_bg = false
	_viewport.disable_3d = false
	add_child(_viewport)
	_cam = Camera3D.new()
	_cam.name = "MinimapCamera"
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = 4200.0
	_cam.near = 1.0
	_cam.far = 1200.0
	_cam.current = true
	_cam.rotation_degrees = Vector3(-90, 0, 0)
	_viewport.add_child(_cam)
	_tex_rect = TextureRect.new()
	_tex_rect.name = "MinimapTexture"
	_tex_rect.texture = _viewport.get_texture()
	_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tex_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
void fragment() {
	vec2 uv = UV - vec2(0.5);
	float d = length(uv) * 2.0;
	if (d > 1.0) { discard; }
	vec4 c = texture(TEXTURE, UV);
	// The top-down render is a pale, low-chroma wash (bright aerial
	// grass texture + fog haze), so darken it and boost saturation for
	// a readable satellite look: green grass, grey roads, blue water.
	// v10: stronger than before (0.72 -> 0.60, sat 1.8 -> 2.3) plus a
	// contrast lift, because the minimap still read washed-out.
	c.rgb *= 0.60;
	c.rgb = (c.rgb - vec3(0.5)) * 1.3 + vec3(0.5);
	c.rgb = clamp(c.rgb, vec3(0.0), vec3(1.0));
	float luma = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = mix(vec3(luma), c.rgb, 2.3);
	// Subtle dark ring just inside the edge.
	float ring = smoothstep(0.94, 0.99, d);
	c.rgb = mix(c.rgb, vec3(0.0), ring * 0.35);
	COLOR = c;
}
"""
	var smat := ShaderMaterial.new()
	smat.shader = shader
	_tex_rect.material = smat
	add_child(_tex_rect)
	_overlay = MarkerOverlay.new()
	_overlay.owner_map = self
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)
	_ring = Control.new()
	_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ring)
	_update_camera(true)


func set_render_size(px: int) -> void:
	render_size = px
	if _viewport:
		_viewport.size = Vector2i(px, px)


func ortho_size() -> float:
	return 4200.0 / zoom


func world_to_map(world: Vector2) -> Vector2:
	# Camera always follows the player, so the player is the map centre.
	var centre := Vector2(player_pos.x, player_pos.z)
	var scale := size.x / ortho_size()
	var p := (world - centre) * scale + size * 0.5
	p.y = size.y - p.y
	return p


func map_to_world(map_pos: Vector2) -> Vector2:
	var centre := Vector2(player_pos.x, player_pos.z)
	var scale := size.x / ortho_size()
	var p := Vector2(map_pos.x, size.y - map_pos.y)
	return (p - size * 0.5) / scale + centre


func _update_camera(force: bool = false) -> void:
	if _cam == null:
		return
	_cam.size = ortho_size()
	# Low altitude (150 m): the world's distance fog (density ~0.0008)
	# would wash the ground almost white from 900 m; at 150 m the
	# terrain keeps its colour. Still above every tower (~58 m) and
	# mountain peak (~50 m).
	_cam.position = Vector3(player_pos.x, 150.0, player_pos.z)
	_cam.rotation_degrees = Vector3(-90, 0, 0)
	if force or _refresh_timer <= 0.0:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _process(delta: float) -> void:
	_refresh_timer -= delta
	if _refresh_timer <= 0.0:
		_refresh_timer = refresh_interval
		_update_camera()
		_overlay.queue_redraw()


## v10: same self-test as MapView (shared implementation).
static func selftest_checks(map_view: MapView, minimap, hud = null) -> Array:
	return MapView.selftest_checks(map_view, minimap, hud)
