class_name GrassSystem
extends RefCounted
## v9: the grass system the game was missing.
## Root cause of the "empty field" complaint: v4 planted 2500 cone tufts
## across the whole 4 km map (~1 tuft per 5800 m^2) and v7/v8 added only
## a few hundred small clusters. From any camera the ground read as one
## flat pale texture, because there was nothing standing on it.
##
## v9 replaces that with a real ground-cover system:
## - Procedural tapered grass blades (6 blades per tuft, single quads
##   with a sheared tip so they lean like wind-blown grass) built once
##   as one ArrayMesh and instanced with MultiMesh — never one node per
##   blade. HIGH preset plants ~48,000 tufts.
## - Chunked: the map is split into 8x8 cells of 500 m; each cell is its
##   own MultiMeshInstance3D ("V9GrassChunk_x_z") with its own draw call
##   and visibility_range_end, so distant cells are culled whole and the
##   graphics preset can scale every cell's visible_instance_count.
## - Zone density: meadows / park lawn / farm / jungle undergrowth are
##   dense, wilderness is sparse, roads / water / desert / snow / peaks
##   get nothing. Roadside verges (8-14 m from a road) get a grass band.
##   Per-chunk road segments are pre-filtered, so the road check is
##   cheap even for 48k placements.
## - Zone tint: per-instance COLOR — bright meadow green, dark jungle
##   green, yellow beach dune grass, pale farm grass.
## - Wind: shaders/grass.gdshader bends each blade by UV.y (tip moves,
##   root stays planted) with a ripple + travelling gust phased by world
##   position, so the field moves in waves instead of in lock-step.
## - Ground cover: flat clover/leaf discs between the tufts (the ground
##   must never read as bare pale texture), tiny coloured flower quads,
##   and real Poly Pizza v8 bush/grass-patch GLBs as jungle undergrowth.
## Poly Pizza API key is not stored anywhere in this project (see
## POLY-PIZZA-TEST.md), so v9 downloads no new models — it reuses the
## v8 GLBs already in the repo at much higher counts.

const CHUNK_CELLS := 8
const CELL_SIZE := 500.0
const HIGH_BUDGET := 48000
const FLOWER_COUNT := 4000
const COVER_COUNT := 1500
const UNDERGROWTH_PER_MODEL := 500
const GRID_SAMPLES := 12 # per chunk side for the density grid
const MAX_DENSITY := 0.60 # tufts per m^2 (densest meadow)

# Dense meadow discs: [center Vector2, radius, density].
const MEADOWS: Array = [
	[Vector2(700, 700), 70.0, 0.55], # park lawn
	[Vector2(-1150, 150), 200.0, 0.45], # farm meadow
	[Vector2(0, -1100), 220.0, 0.50],
	[Vector2(-1100, -1100), 200.0, 0.50],
	[Vector2(300, 1300), 200.0, 0.50],
	[Vector2(1300, 300), 200.0, 0.50],
	[Vector2(-300, 1400), 180.0, 0.45],
	[Vector2(1400, -300), 200.0, 0.45],
	[Vector2(-1600, 300), 180.0, 0.45],
	[Vector2(200, -1600), 200.0, 0.50],
	[Vector2(-1800, -200), 180.0, 0.45],
	[Vector2(900, -1400), 180.0, 0.45],
	[Vector2(-550, 390), 120.0, 0.40], # village green (off the ring road)
	[Vector2(-200, 1100), 140.0, 0.40], # suburb lawns
]

# Hero lawns: small discs (r = 32 m) around the places the camera
# actually looks — tour stops and gameplay hotspots — planted at
# reference density (~1 tuft/m^2, blades 0.4-0.95 m). A 200 m meadow
# disc can never be that dense (it would need 60k tufts alone), so the
# budget is spent where it is seen: 10 lawns x 3000 tufts, on top of
# the 48k chunk tufts. [center Vector2, radius]
const HERO_LAWNS: Array = [
	[Vector2(-80, -1100), 32.0], # meadow vista
	[Vector2(700, 700), 32.0], # park lawn
	[Vector2(-550, -450), 32.0], # jungle floor
	[Vector2(-1210, 210), 32.0], # farm meadow
	[Vector2(1600, 300), 32.0], # beach dune grass
	[Vector2(-550, 390), 32.0], # village green
	[Vector2(-1550, -1650), 32.0], # hidden valley
	[Vector2(-260, 1160), 32.0], # suburb lawn
	[Vector2(300, -740), 32.0], # river bank
	[Vector2(200, -1600), 32.0], # mountain meadow
]
const HERO_TUFTS_PER_LAWN := 3000

var total_tufts: int = 0
var hero_lawn_tufts: int = 0
var hero_lawn_nodes: int = 0
var total_flowers: int = 0
var total_cover: int = 0
var undergrowth_count: int = 0
var chunk_count: int = 0
var audit_spots: Array[Vector3] = []
var _rng := RandomNumberGenerator.new()
# v11: player bend — the grass shader bows blades away from the
# player within PLAYER_BEND_RADIUS. All chunks/lawns share ONE
# ShaderMaterial (and the flowers share a second), so one
# set_shader_parameter call per material per frame feeds every blade.
const PLAYER_BEND_RADIUS := 3.0
const PLAYER_BEND_DEFAULT := Vector3(100000.0, 0.0, 100000.0)
var last_player_pos: Vector3 = PLAYER_BEND_DEFAULT
var _grass_mats: Array[ShaderMaterial] = []


func build(parent: Node3D) -> void:
	_rng.seed = 909
	var blade_mesh := _build_blade_mesh()
	var grass_mat := _grass_material()
	_build_hero_lawns(parent, blade_mesh, grass_mat)
	var chunk_weights := _compute_chunk_weights(parent)
	var total_weight := 0.0
	for w in chunk_weights:
		total_weight += w
	for cx in range(CHUNK_CELLS):
		for cz in range(CHUNK_CELLS):
			var w: float = chunk_weights[cx * CHUNK_CELLS + cz]
			if w <= 0.001:
				continue
			var target := int(round(HIGH_BUDGET * w / total_weight))
			if target < 8:
				continue
			_build_chunk(parent, cx, cz, target, blade_mesh, grass_mat)
	_build_flowers(parent)
	_build_ground_cover(parent)
	_build_undergrowth(parent)
	print("[Grass] v9 tufts=%d (hero %d) flowers=%d cover=%d undergrowth=%d chunks=%d" % [
		total_tufts, hero_lawn_tufts, total_flowers, total_cover, undergrowth_count, chunk_count])


## ---- hero lawns ---------------------------------------------------------
## Dense reference-look patches where the camera actually looks. ONE
## MultiMeshInstance3D PER LAWN ("V9HeroGrass_0..9") — never one
## map-spanning node: a MultiMesh's visibility_range_end is measured
## from its AABB centre, so a single node spanning the whole map gets
## culled whole whenever the player is >1000 m from the map centre
## (that bug hid the valley / suburb / mountain / beach lawns in the
## first v9 tour). Per-lawn nodes have 32 m AABBs, so the range cull is
## correct for each lawn.
func _build_hero_lawns(parent: Node3D, blade_mesh: ArrayMesh, grass_mat: ShaderMaterial) -> void:
	var lawn_i := 0
	for lawn in HERO_LAWNS:
		var c: Vector2 = lawn[0]
		var r: float = lawn[1]
		var mm := MultiMeshInstance3D.new()
		mm.name = "V9HeroGrass_%d" % lawn_i
		mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_colors = true
		m.mesh = blade_mesh
		m.instance_count = HERO_TUFTS_PER_LAWN
		mm.multimesh = m
		mm.material_override = grass_mat
		mm.visibility_range_begin = 0.0
		mm.visibility_range_end = Settings.vegetation_distance
		parent.add_child(mm)
		var transforms: Array[Transform3D] = []
		var colors: Array[Color] = []
		var placed_here := 0
		var tries := 0
		while placed_here < HERO_TUFTS_PER_LAWN and tries < HERO_TUFTS_PER_LAWN * 20:
			tries += 1
			var a := _rng.randf_range(0.0, TAU)
			var rr := sqrt(_rng.randf()) * r
			var x := c.x + cos(a) * rr
			var z := c.y + sin(a) * rr
			if not TerrainMath.is_clear_of_road(x, z, 8.0):
				continue
			if TerrainMath.is_in_water(x, z):
				continue
			var y := TerrainMath.height_at(x, z)
			if y < -0.2 or y > 18.0:
				continue
			var zd := _zone_density(x, z, y)
			var tint: Color = zd[1]
			var h := _rng.randf_range(0.4, 0.95)
			var ws := _rng.randf_range(0.9, 1.5)
			var rot := _rng.randf_range(0.0, TAU)
			var basis := Basis(Vector3.UP, rot).scaled(Vector3(ws, h, ws))
			transforms.append(Transform3D(basis, Vector3(x, y - 0.02, z)))
			var v := _rng.randf_range(0.85, 1.15)
			colors.append(Color(tint.r * v, tint.g * v, tint.b * v))
			placed_here += 1
		# Shuffle so a preset density cut thins the lawn uniformly.
		for i in range(transforms.size() - 1, 0, -1):
			var j := _rng.randi_range(0, i)
			var tt := transforms[i]
			transforms[i] = transforms[j]
			transforms[j] = tt
			var cc := colors[i]
			colors[i] = colors[j]
			colors[j] = cc
		for i in range(transforms.size()):
			m.set_instance_transform(i, transforms[i])
			m.set_instance_color(i, colors[i])
		if transforms.size() < m.instance_count:
			m.instance_count = transforms.size()
		hero_lawn_tufts += placed_here
		hero_lawn_nodes += 1
		lawn_i += 1
	total_tufts += hero_lawn_tufts


## ---- blade mesh ------------------------------------------------------
## One tuft = 8 tapered quads (2 tris each = 16 tris), each blade
## offset radially from the tuft centre so one tuft covers ~0.4 m of
## ground instead of a single 0.1 m spike, sheared so its tip leans in
## its yaw direction. UV.y is 0 at the root, 1 at the tip — the shader
## uses it for the sway weight and the colour gradient.
func _build_blade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var brng := RandomNumberGenerator.new()
	brng.seed = 4242
	for i in range(8):
		var yaw := TAU * float(i) / 8.0 + brng.randf_range(-0.25, 0.25)
		var dir := Vector3(cos(yaw), 0.0, sin(yaw))
		var side := Vector3(-sin(yaw), 0.0, cos(yaw))
		var lean := brng.randf_range(0.12, 0.28)
		var spread := brng.randf_range(0.08, 0.20) # radial offset from tuft centre
		var w0 := 0.075 # half-width at the root
		var w1 := 0.008 # half-width at the tip
		var tip := dir * lean
		var centre := dir * spread
		var v := [
			[-side * w0, Vector2(0, 0)],
			[side * w0, Vector2(1, 0)],
			[-side * w1 + tip, Vector2(0, 1)],
			[side * w1 + tip, Vector2(1, 1)],
		]
		var base := [
			Vector3(centre.x + v[0][0].x, 0.0, centre.z + v[0][0].z),
			Vector3(centre.x + v[1][0].x, 0.0, centre.z + v[1][0].z),
			Vector3(centre.x + v[2][0].x, 1.0, centre.z + v[2][0].z),
			Vector3(centre.x + v[3][0].x, 1.0, centre.z + v[3][0].z),
		]
		var uvs: Array[Vector2] = [v[0][1], v[1][1], v[2][1], v[3][1]]
		for tri in [[0, 1, 2], [1, 3, 2]]:
			for vi in tri:
				st.set_uv(uvs[vi])
				st.add_vertex(base[vi])
	st.generate_normals()
	return st.commit()


func _grass_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	var shader := load("res://shaders/grass.gdshader") as Shader
	mat.shader = shader
	mat.set_shader_parameter("base_color", Color(0.16, 0.42, 0.10))
	mat.set_shader_parameter("tip_color", Color(0.55, 0.78, 0.25))
	mat.set_shader_parameter("wind_strength", 0.55)
	mat.set_shader_parameter("wind_speed", 1.3)
	mat.set_shader_parameter("gust_strength", 0.35)
	mat.set_shader_parameter("player_pos", PLAYER_BEND_DEFAULT)
	mat.set_shader_parameter("player_bend_radius", PLAYER_BEND_RADIUS)
	mat.set_shader_parameter("player_bend_strength", 0.38)
	_grass_mats.append(mat)
	return mat


## v11: called every frame (WorldBuilder._process) with the player
## position. Cheap: two shared materials, one uniform each.
func update_player_position(p: Vector3) -> void:
	last_player_pos = p
	for mat in _grass_mats:
		mat.set_shader_parameter("player_pos", p)


func player_bend_ready() -> bool:
	return not _grass_mats.is_empty()


func player_bend_radius() -> float:
	return PLAYER_BEND_RADIUS


## ---- density ----------------------------------------------------------
## Returns [density (tufts/m^2), tint Color] for a point, ignoring roads
## and water (the caller applies those masks). Zero means "no grass".
func _zone_density(x: float, z: float, y: float) -> Array:
	if y > 18.0 or y < -0.2:
		return [0.0, Color.WHITE]
	if TerrainMath.is_in_desert(x, z) or TerrainMath.is_in_snow(x, z):
		return [0.0, Color.WHITE]
	if TerrainMath.is_in_sea(x, z) or TerrainMath.is_in_lake(x, z):
		return [0.0, Color.WHITE]
	var p := Vector2(x, z)
	# Dense meadow discs first (the reference grass-field look).
	for m in MEADOWS:
		var c: Vector2 = m[0]
		var r: float = m[1]
		if p.distance_to(c) < r:
			var tint := Color(1.02, 1.08, 0.85)
			if p.distance_to(TerrainMath.FARM_CENTER) < TerrainMath.FARM_RADIUS:
				tint = Color(1.0, 1.02, 0.78) # pale farm grass
			return [float(m[2]), tint]
	# Beach dune grass: yellow, only on the sand strip, never in the sea.
	if x > 1500.0 and x < TerrainMath.SEA_X and absf(z) < 900.0:
		return [0.15, Color(1.15, 1.05, 0.55)]
	if TerrainMath.is_in_jungle(x, z):
		return [0.45, Color(0.72, 0.92, 0.68)] # dark undergrowth green
	if TerrainMath.is_in_valley(x, z):
		return [0.50, Color(0.85, 1.0, 0.75)]
	if TerrainMath.is_in_farm(x, z):
		return [0.45, Color(1.0, 1.02, 0.78)]
	if TerrainMath.is_in_village(x, z):
		return [0.30, Color(0.98, 1.0, 0.82)]
	if TerrainMath.is_in_suburb(x, z):
		return [0.30, Color(0.95, 1.0, 0.85)]
	if TerrainMath.is_in_town2(x, z):
		return [0.15, Color(0.95, 1.0, 0.85)]
	if TerrainMath.is_in_city(x, z):
		# City core is paved; only the outer ring gets grass verges.
		if p.distance_to(TerrainMath.CITY_CENTER) > TerrainMath.CITY_RADIUS * 0.55:
			return [0.15, Color(0.95, 1.0, 0.85)]
		return [0.0, Color.WHITE]
	if TerrainMath.is_in_river(x, z):
		return [0.30, Color(0.85, 1.0, 0.75)]
	if TerrainMath.is_in_industrial(x, z):
		return [0.05, Color(0.9, 0.95, 0.8)]
	return [0.18, Color(0.9, 1.0, 0.8)] # open wilderness


func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var denom := ab.length_squared()
	if denom < 0.001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / denom, 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Road segments whose bbox touches the chunk (expanded 25 m) — the only
## segments a placement inside this chunk can ever be near.
func _nearby_segments(min_x: float, min_z: float, max_x: float, max_z: float) -> Array:
	var out: Array = []
	for seg in TerrainMath.road_segments():
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var sx0 := minf(a.x, b.x) - 25.0
		var sx1 := maxf(a.x, b.x) + 25.0
		var sz0 := minf(a.y, b.y) - 25.0
		var sz1 := maxf(a.y, b.y) + 25.0
		if sx1 < min_x or sx0 > max_x or sz1 < min_z or sz0 > max_z:
			continue
		out.append(seg)
	return out


func _road_clear(x: float, z: float, segs: Array) -> float:
	var p := Vector2(x, z)
	var d := 99999.0
	for seg in segs:
		d = minf(d, _seg_dist(p, seg[0], seg[1]))
	return d


## Full placement test: zone density + road/water masks. Returns the
## density (0 = rejected) and writes the tint into `tint_out[0]`.
func _placement_density(x: float, z: float, segs: Array, tint_out: Array) -> float:
	var y := TerrainMath.height_at(x, z)
	if y < -0.2 or y > 18.0:
		return 0.0
	if TerrainMath.is_in_water(x, z):
		return 0.0
	var rc := _road_clear(x, z, segs)
	if rc < 8.0:
		return 0.0
	var zd := _zone_density(x, z, y)
	var d: float = zd[0]
	if d <= 0.0:
		return 0.0
	# Roadside verge band: grass hugs the road at 8-14 m, like the
	# reference city street (grass verge between road and pavement).
	if rc < 14.0:
		d = maxf(d, 0.30)
	tint_out[0] = zd[1]
	return d


func _compute_chunk_weights(_parent: Node3D) -> Array[float]:
	var weights: Array[float] = []
	weights.resize(CHUNK_CELLS * CHUNK_CELLS)
	for cx in range(CHUNK_CELLS):
		for cz in range(CHUNK_CELLS):
			var min_x := -TerrainMath.HALF + cx * CELL_SIZE
			var min_z := -TerrainMath.HALF + cz * CELL_SIZE
			var segs := _nearby_segments(min_x, min_z, min_x + CELL_SIZE, min_z + CELL_SIZE)
			var w := 0.0
			for gx in range(GRID_SAMPLES):
				for gz in range(GRID_SAMPLES):
					var x := min_x + (float(gx) + 0.5) / GRID_SAMPLES * CELL_SIZE
					var z := min_z + (float(gz) + 0.5) / GRID_SAMPLES * CELL_SIZE
					var tint_out: Array = [Color.WHITE]
					w += _placement_density(x, z, segs, tint_out)
			weights[cx * CHUNK_CELLS + cz] = w
	return weights


func _build_chunk(parent: Node3D, cx: int, cz: int, target: int, blade_mesh: ArrayMesh, grass_mat: ShaderMaterial) -> void:
	var min_x := -TerrainMath.HALF + cx * CELL_SIZE
	var min_z := -TerrainMath.HALF + cz * CELL_SIZE
	var segs := _nearby_segments(min_x, min_z, min_x + CELL_SIZE, min_z + CELL_SIZE)
	var mm := MultiMeshInstance3D.new()
	mm.name = "V9GrassChunk_%d_%d" % [cx, cz]
	mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.mesh = blade_mesh
	m.instance_count = target
	mm.multimesh = m
	mm.material_override = grass_mat
	mm.visibility_range_begin = 0.0
	mm.visibility_range_end = Settings.vegetation_distance
	parent.add_child(mm)
	# Placement: pick a random grid cell weighted by its density, jitter
	# inside it, then run the full placement test. Order is shuffled
	# afterwards so a preset density cut (visible_instance_count) thins
	# the field uniformly instead of wiping whole areas.
	var grid_w: Array[float] = []
	grid_w.resize(GRID_SAMPLES * GRID_SAMPLES)
	var grid_total := 0.0
	for gx in range(GRID_SAMPLES):
		for gz in range(GRID_SAMPLES):
			var x := min_x + (float(gx) + 0.5) / GRID_SAMPLES * CELL_SIZE
			var z := min_z + (float(gz) + 0.5) / GRID_SAMPLES * CELL_SIZE
			var tint_out: Array = [Color.WHITE]
			var d := _placement_density(x, z, segs, tint_out)
			grid_w[gx * GRID_SAMPLES + gz] = d
			grid_total += d
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var placed := 0
	var tries := 0
	while placed < target and tries < target * 30:
		tries += 1
		if grid_total <= 0.001:
			break
		var pick := _rng.randf() * grid_total
		var gi := 0
		while gi < grid_w.size() - 1 and pick > grid_w[gi]:
			pick -= grid_w[gi]
			gi += 1
		var gx := gi / GRID_SAMPLES
		var gz := gi % GRID_SAMPLES
		var cell := CELL_SIZE / GRID_SAMPLES
		var x := min_x + (float(gx) + _rng.randf()) * cell
		var z := min_z + (float(gz) + _rng.randf()) * cell
		var tint_out: Array = [Color.WHITE]
		var d := _placement_density(x, z, segs, tint_out)
		if d <= 0.0:
			continue
		# Accept with probability d / MAX_DENSITY so dense zones really
		# are denser instead of every accepted cell being uniform.
		if _rng.randf() > d / MAX_DENSITY:
			continue
		var y := TerrainMath.height_at(x, z)
		var h := _rng.randf_range(0.35, 0.85) # blade height in metres
		var ws := _rng.randf_range(0.8, 1.35) # tuft width scale
		var rot := _rng.randf_range(0.0, TAU)
		var basis := Basis(Vector3.UP, rot).scaled(Vector3(ws, h, ws))
		transforms.append(Transform3D(basis, Vector3(x, y - 0.02, z)))
		var tint: Color = tint_out[0]
		var v := _rng.randf_range(0.85, 1.15)
		colors.append(Color(tint.r * v, tint.g * v, tint.b * v))
		if audit_spots.size() < 300:
			audit_spots.append(Vector3(x, y, z))
		placed += 1
	# Shuffle so preset density cuts are uniform across the cell.
	for i in range(transforms.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tt := transforms[i]
		transforms[i] = transforms[j]
		transforms[j] = tt
		var cc := colors[i]
		colors[i] = colors[j]
		colors[j] = cc
	for i in range(transforms.size()):
		m.set_instance_transform(i, transforms[i])
		m.set_instance_color(i, colors[i])
	if placed < target:
		m.instance_count = placed
	total_tufts += placed
	chunk_count += 1


## ---- flowers ----------------------------------------------------------
## Tiny coloured cross-quads (white / yellow / purple / pink) scattered
## through meadows, park, farm and jungle — the reference field is full
## of them. Same wind shader, but base=tip=white so the per-instance
## COLOR is the petal colour itself.
func _build_flowers(parent: Node3D) -> void:
	var mesh := _build_flower_mesh()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/grass.gdshader") as Shader
	mat.set_shader_parameter("base_color", Color(1, 1, 1))
	mat.set_shader_parameter("tip_color", Color(1, 1, 1))
	mat.set_shader_parameter("wind_strength", 0.4)
	mat.set_shader_parameter("wind_speed", 1.1)
	mat.set_shader_parameter("gust_strength", 0.25)
	mat.set_shader_parameter("player_pos", PLAYER_BEND_DEFAULT)
	mat.set_shader_parameter("player_bend_radius", PLAYER_BEND_RADIUS)
	mat.set_shader_parameter("player_bend_strength", 0.38)
	_grass_mats.append(mat)
	var mm := MultiMeshInstance3D.new()
	mm.name = "V9Flowers"
	mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.mesh = mesh
	m.instance_count = FLOWER_COUNT
	mm.multimesh = m
	mm.material_override = mat
	# Map-spanning node: visibility_range_end is measured from the
	# AABB centre, so a range cull would hide ALL flowers whenever the
	# player is far from the map centre. 0.0 = no distance cull.
	mm.visibility_range_begin = 0.0
	mm.visibility_range_end = 0.0
	parent.add_child(mm)
	var petals: Array[Color] = [
		Color(0.95, 0.95, 0.90), Color(0.95, 0.80, 0.20),
		Color(0.60, 0.40, 0.95), Color(1.0, 0.60, 0.80),
		Color(0.50, 0.60, 0.95),
	]
	var placed := 0
	var tries := 0
	while placed < FLOWER_COUNT and tries < FLOWER_COUNT * 40:
		tries += 1
		var x := _rng.randf_range(-1900.0, 1900.0)
		var z := _rng.randf_range(-1900.0, 1900.0)
		var y := TerrainMath.height_at(x, z)
		if y < -0.2 or y > 18.0 or TerrainMath.is_in_water(x, z):
			continue
		if not TerrainMath.is_clear_of_road(x, z, 8.0):
			continue
		var zd := _zone_density(x, z, y)
		if float(zd[0]) < 0.12:
			continue # flowers only where the grass is dense
		var s := _rng.randf_range(0.7, 1.3)
		var rot := _rng.randf_range(0.0, TAU)
		var tr := Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(s, s, s)),
				Vector3(x, y + 0.12 * s, z))
		m.set_instance_transform(placed, tr)
		m.set_instance_color(placed, petals[_rng.randi_range(0, petals.size() - 1)])
		placed += 1
	if placed < FLOWER_COUNT:
		m.instance_count = placed
	total_flowers = placed


func _build_flower_mesh() -> ArrayMesh:
	# Two crossed quads, 0.3 m tall: reads as a flower dot at any
	# distance, costs 4 triangles.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for yaw in [0.0, PI * 0.5]:
		var dir := Vector3(cos(yaw), 0.0, sin(yaw))
		var side := Vector3(-sin(yaw), 0.0, cos(yaw))
		var hw := 0.11
		var base := [
			Vector3(-side.x * hw, 0.0, -side.z * hw),
			Vector3(side.x * hw, 0.0, side.z * hw),
			Vector3(-side.x * hw * 0.4, 0.3, -side.z * hw * 0.4),
			Vector3(side.x * hw * 0.4, 0.3, side.z * hw * 0.4),
		]
		var uvs: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]
		for tri in [[0, 1, 2], [1, 3, 2]]:
			for vi in tri:
				st.set_uv(uvs[vi])
				st.add_vertex(base[vi])
	st.generate_normals()
	return st.commit()


## ---- ground cover ------------------------------------------------------
## Flat clover / leaf discs lying on the ground between the blades: the
## thing that stops the terrain reading as bare pale texture even where
## no blade stands. Dark green with dry-leaf brown patches.
func _build_ground_cover(parent: Node3D) -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.05
	disc.radial_segments = 7
	var mm := MultiMeshInstance3D.new()
	mm.name = "V9GroundCover"
	mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.mesh = disc
	m.instance_count = COVER_COUNT
	mm.multimesh = m
	parent.add_child(mm)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.30, 0.50, 0.20)
	mat.roughness = 1.0
	mm.material_override = mat
	var placed := 0
	var tries := 0
	while placed < COVER_COUNT and tries < COVER_COUNT * 40:
		tries += 1
		var x := _rng.randf_range(-1900.0, 1900.0)
		var z := _rng.randf_range(-1900.0, 1900.0)
		var y := TerrainMath.height_at(x, z)
		if y < -0.2 or y > 18.0 or TerrainMath.is_in_water(x, z):
			continue
		if not TerrainMath.is_clear_of_road(x, z, 8.0):
			continue
		var zd := _zone_density(x, z, y)
		if float(zd[0]) < 0.10:
			continue
		var s := _rng.randf_range(0.8, 3.2)
		var rot := _rng.randf_range(0.0, TAU)
		var tr := Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(s, 1.0, s)),
				Vector3(x, y + 0.02, z))
		m.set_instance_transform(placed, tr)
		# Mostly dark clover green, sometimes a dry brown leaf patch.
		if _rng.randf() < 0.18:
			m.set_instance_color(placed, Color(0.85, 0.65, 0.35))
		else:
			var v := _rng.randf_range(0.7, 1.2)
			m.set_instance_color(placed, Color(0.75 * v, 1.0 * v, 0.65 * v))
		placed += 1
	if placed < COVER_COUNT:
		m.instance_count = placed
	total_cover = placed


## ---- undergrowth --------------------------------------------------------
## Real Poly Pizza v8 bush / grass-patch GLBs, merged and instanced at
## much higher counts than v8 (500 per model) in jungle / valley / farm
## / park — the forest floor in the reference image is full of ferns
## and bushes, not bare dirt between tree trunks.
func _build_undergrowth(parent: Node3D) -> void:
	var files: Array[String] = []
	for cat in ["bush", "grass"]:
		var dir_path: String = "res://assets/poly_pizza_v8/" + cat
		var d := DirAccess.open(dir_path)
		if d == null:
			continue
		d.list_dir_begin()
		var f := d.get_next()
		while f != "":
			if f.ends_with(".glb"):
				files.append(dir_path + "/" + f)
			f = d.get_next()
	for path in files:
		var inst := GlbUtil.load_glb(path)
		if inst == null:
			continue
		var merged := GlbUtil.merge_scene_meshes(inst)
		inst.queue_free()
		if merged == null:
			continue
		var box := merged.get_aabb()
		var target_h := 1.6 if path.contains("bush") else 0.9
		var base_scale := target_h / maxf(box.size.y, 0.01)
		var mm := MultiMeshInstance3D.new()
		mm.name = "V9Undergrowth_" + path.get_file().get_basename()
		mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_colors = true
		m.mesh = merged
		m.instance_count = UNDERGROWTH_PER_MODEL
		mm.multimesh = m
		# Zone-spanning node: no distance cull (see flowers above).
		mm.visibility_range_begin = 0.0
		mm.visibility_range_end = 0.0
		parent.add_child(mm)
		var placed := 0
		var tries := 0
		while placed < UNDERGROWTH_PER_MODEL and tries < UNDERGROWTH_PER_MODEL * 40:
			tries += 1
			var spot := _undergrowth_spot()
			var x := spot.x
			var z := spot.y
			if not TerrainMath.is_clear_of_road(x, z, 9.0):
				continue
			if TerrainMath.is_in_water(x, z):
				continue
			var y := TerrainMath.height_at(x, z)
			if y < -0.2 or y > 18.0:
				continue
			var s := base_scale * _rng.randf_range(0.7, 1.7)
			var rot := _rng.randf_range(0.0, TAU)
			var tr := Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(s, s, s)),
					Vector3(x, y - box.position.y * s, z))
			m.set_instance_transform(placed, tr)
			var tint := _rng.randf_range(0.85, 1.12)
			m.set_instance_color(placed, Color(tint, tint, tint))
			placed += 1
		if placed < UNDERGROWTH_PER_MODEL:
			m.instance_count = placed
		undergrowth_count += placed


func _undergrowth_spot() -> Vector2:
	var pick := _rng.randf()
	var cx := 0.0
	var cz := 0.0
	var r := 0.0
	if pick < 0.45:
		cx = TerrainMath.JUNGLE_CENTER.x
		cz = TerrainMath.JUNGLE_CENTER.y
		r = TerrainMath.JUNGLE_RADIUS - 20.0
	elif pick < 0.65:
		cx = TerrainMath.VALLEY_CENTER.x
		cz = TerrainMath.VALLEY_CENTER.y
		r = TerrainMath.VALLEY_RADIUS - 15.0
	elif pick < 0.85:
		cx = TerrainMath.FARM_CENTER.x
		cz = TerrainMath.FARM_CENTER.y
		r = TerrainMath.FARM_RADIUS - 30.0
	else:
		cx = 700.0
		cz = 700.0
		r = 60.0
	var a := _rng.randf_range(0.0, TAU)
	var rr := sqrt(_rng.randf()) * r
	return Vector2(cx + cos(a) * rr, cz + sin(a) * rr)


## ---- self-test helpers ---------------------------------------------------
func road_violations() -> int:
	var bad := 0
	for sp in audit_spots:
		if not TerrainMath.is_clear_of_road(sp.x, sp.z, 8.0):
			bad += 1
	return bad


func shader_exists() -> bool:
	return ResourceLoader.exists("res://shaders/grass.gdshader")


func total_instances() -> int:
	return total_tufts + total_flowers + total_cover + undergrowth_count
