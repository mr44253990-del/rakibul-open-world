class_name WorldBuilder
extends Node3D
## Builds the whole 2km x 2km open world in code + real GLB assets:
## PBR-textured terrain, asphalt roads, real low-poly houses (Poly Pizza),
## merged-mesh MultiMesh trees, mela/bazaar street, lake, mountain,
## streetlights and Kenney props. Code-box buildings survive ONLY as
## distant filler (see _build_filler_buildings).

const TREE_JUNGLE_COUNT := 900
const TREE_SCATTER_COUNT := 500
const TREE_PALM_COUNT := 60

var rng := RandomNumberGenerator.new()
var street_light_meshes: Array[MeshInstance3D] = []
var street_light_lights: Array[OmniLight3D] = []
var lit_window_mat: StandardMaterial3D = null
var _tex_cache: Dictionary = {}
# v3: roof access + wet-road materials + helicopter.
var roof_zone_pos: Vector3 = Vector3(475, 0, 475)
var roof_top_y: float = 10.0
var road_mats: Array[StandardMaterial3D] = []
var heli: Node3D = null
var _heli_angle: float = 0.0
# v4: road-clearance audit + new landmarks.
var placed_buildings: Array[Vector2] = []
# v7: base Y of GLB/filler buildings, keyed "x,z" — the self-test uses
# this to prove no base sits below the terrain at any corner.
var placed_building_bases: Dictionary = {}
# v7: how many Poly Pizza v7 models were placed (set by _build_v7_assets).
var v7_models_placed: int = 0
# v8: Poly Pizza v8 models (Stream B).
var v8_models_placed: int = 0
var _v8_placed_files: Dictionary = {}
var v8_vegetation: V8Vegetation = null
# v9: dense procedural grass blade system (see scripts/grass_system.gd).
var grass_system: GrassSystem = null
var _grass_player: Node3D = null # v11: cached Player node for the grass bend
# v11: extra jungle trees planted by _build_jungle_dense().
var v11_jungle_trees: int = 0
# v11: Kenney CC0 models placed by _build_v11_assets (trees/cars/buildings/props).
var v11_models_placed: int = 0
var _v11_placed_files: Dictionary = {}
# v10 Stream A: airport + island + lighthouse (see scripts/airport_system.gd).
var airport_system: AirportSystem = null
var v8_trees_placed: int = 0
var v8_buildings_placed: int = 0
# v8: label -> Vector3 screenshot targets (orchard/buildings/mountain/river/park).
var v8_spots: Dictionary = {}
var _v8_tree_spots: Array[Vector2] = []
var _v8_building_spots: Array[Vector2] = []
var placed_trees: Array[Vector2] = []
var ferris_wheel: Node3D = null
var _ferris_angle: float = 0.0
var ferris_lights: Array[StandardMaterial3D] = []
var interactables: Array[Dictionary] = []
var interiors: Array[Dictionary] = []
var bridge_pos: Vector3 = Vector3(-150, 2.5, -700)
var beach_center: Vector2 = TerrainMath.BEACH_CENTER
var heli_alert: bool = false
# v5 counters (self-test reads these).
var v5_district_buildings: int = 0
var v5_farm_props: int = 0
var v5_rocks: int = 0
var v5_bank_upgraded: bool = false
var v5_puddles: Array[MeshInstance3D] = []
# v7: physics + extra vegetation node (self-test reads these).
var v7_physics: V7Physics = null


func build() -> void:
	rng.seed = 777
	_build_terrain()
	_build_roads()
	_build_glb_buildings()
	_build_filler_buildings()
	_build_trees()
	_build_jungle_dense()
	_build_hero_trees()
	_build_mela()
	_build_streetlights()
	_build_water()
	_build_kenney_props()
	_build_glass_towers()
	_build_biome_props()
	_build_bus_stop()
	_build_roof_access()
	_build_helicopter()
	_build_grass()
	_build_beach()
	_build_ferris_wheel()
	_build_park()
	_build_bridge()
	_build_shops()
	_build_cylinder_towers()
	_build_hospital()
	_build_vegetation_extra()
	# v5: districts, farm, river/waterfall, nature, road props, bank upgrade.
	_build_v5_districts()
	_build_v5_farm()
	_build_v5_river()
	_build_v5_nature()
	_build_v5_road_props()
	_build_v5_bank_upgrade()
	_build_v5_mountains()
	# v7: trash physics, falling leaves, extra vegetation.
	v7_physics = V7Physics.new()
	v7_physics.build(self)
	# v7: Poly Pizza models placed by category/zone.
	_build_v7_assets()
	# v8: Poly Pizza v8 world + vegetation (Stream B).
	v8_vegetation = V8Vegetation.new()
	v8_vegetation.build(self)
	_build_v8_assets()
	# v11: Kenney CC0 models (trees/cars/buildings/props) — see ASSETS-V11.md.
	_build_v11_assets()
	# v9: dense grass blade system — the fix for the empty-field look.
	grass_system = GrassSystem.new()
	grass_system.build(self)
	# v10 Stream A: airport + island structures (own node, own _process
	# for the lighthouse beam / night lights).
	airport_system = AirportSystem.new()
	airport_system.name = "AirportSystem"
	add_child(airport_system)
	airport_system.build(self)
	# v10 Stream A: island terrain patch (the main 4 km terrain only
	# spans x -2000..2000, so the island at x 2140..3060 needs its own
	# mesh + collision, sampled from TerrainMath.height_at()).
	_build_island_terrain()


# ---------------------------------------------------------------- textures
func _pbr_material(tex_dir: String, slug: String, uv_scale: Vector2 = Vector2.ONE) -> StandardMaterial3D:
	var key := tex_dir + "/" + slug
	if _tex_cache.has(key):
		return _tex_cache[key]
	var mat := StandardMaterial3D.new()
	var base := "res://assets/textures/" + tex_dir + "/"
	var diff := base + slug + "_diff_1k.jpg"
	var nor := base + slug + "_nor_gl_1k.jpg"
	var rough := base + slug + "_rough_1k.jpg"
	if ResourceLoader.exists(diff):
		mat.albedo_texture = load(diff) as Texture2D
	if ResourceLoader.exists(nor):
		mat.normal_texture = load(nor) as Texture2D
	if ResourceLoader.exists(rough):
		mat.roughness_texture = load(rough) as Texture2D
	mat.roughness = 1.0
	mat.uv1_scale = Vector3(uv_scale.x, uv_scale.y, 1.0)
	_tex_cache[key] = mat
	return mat


func _flat_material(color: Color, rough: float = 0.9) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	return mat


# ---------------------------------------------------------------- terrain
func _build_terrain() -> void:
	var segments := 200
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := TerrainMath.HALF
	var step := TerrainMath.SIZE / float(segments)
	var verts: Array[Vector3] = []
	var colors: Array[Color] = []
	var uvs: Array[Vector2] = []
	for gz in range(segments + 1):
		for gx in range(segments + 1):
			var x := -half + gx * step
			var z := -half + gz * step
			var y := TerrainMath.height_at(x, z)
			verts.append(Vector3(x, y, z))
			colors.append(_ground_tint(x, z, y))
			uvs.append(Vector2(x, z) / 6.0)
	var idx := func(gx: int, gz: int) -> int:
		return gz * (segments + 1) + gx
	for gz in range(segments):
		for gx in range(segments):
			var a: int = idx.call(gx, gz)
			var b: int = idx.call(gx + 1, gz)
			var c: int = idx.call(gx + 1, gz + 1)
			var d: int = idx.call(gx, gz + 1)
			for tri in [[a, b, c], [a, c, d]]:
				for vi in tri:
					st.set_color(colors[vi])
					st.set_uv(uvs[vi])
					st.add_vertex(verts[vi])
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = mesh
	# v9: the old leafy_grass PBR texture is mostly BROWN dry leaves —
	# that is why the whole map read as tan dirt even where the vertex
	# tint was green. The terrain now uses a procedural vivid-green
	# grass texture (blotches + blade streaks + tiny flower dots),
	# generated once and cached — but a green texture multiplied by a
	# sand/snow vertex tint still reads green. So the terrain uses the
	# custom terrain.gdshader, which corrects the hue by the tint:
	# warm tints (R>G) blend toward sand, near-white tints toward snow.
	var terrain_shader := load("res://shaders/terrain.gdshader") as Shader
	var mat := ShaderMaterial.new()
	mat.shader = terrain_shader
	mat.set_shader_parameter("albedo_tex", _grass_terrain_texture())
	mi.material_override = mat
	add_child(mi)
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	var col := CollisionShape3D.new()
	col.shape = mesh.create_trimesh_shape()
	body.add_child(col)
	add_child(body)


# v9: procedural vivid-green grass texture for the terrain. The old
# leafy_grass PBR texture is mostly brown dry leaves, which is why the
# whole map read as tan dirt. Generated once (512x512) and cached:
# green blotches + vertical blade streaks + a few tiny flower dots,
# like the reference grass field. Tile seams stay low-contrast because
# the value range is narrow.
static var _grass_tex: Texture2D = null


static func _grass_terrain_texture() -> Texture2D:
	if _grass_tex != null:
		return _grass_tex
	var size := 512
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var blotch := FastNoiseLite.new()
	blotch.seed = 777
	blotch.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	blotch.frequency = 0.012
	blotch.fractal_octaves = 3
	var streak := FastNoiseLite.new()
	streak.seed = 778
	streak.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	streak.frequency = 0.05
	streak.fractal_octaves = 2
	var rng := RandomNumberGenerator.new()
	rng.seed = 779
	for y in range(size):
		for x in range(size):
			var b := blotch.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			# Fast in x, slow in y = thin vertical blade streaks.
			var s := streak.get_noise_2d(float(x), float(y) * 0.25) * 0.5 + 0.5
			var col := Color(0.16, 0.38, 0.10).lerp(Color(0.38, 0.62, 0.16), b)
			col = col.lerp(Color(0.45, 0.70, 0.22), clampf(s - 0.6, 0.0, 0.4) * 1.5)
			col = col.lerp(Color(0.10, 0.26, 0.07), clampf(0.35 - b, 0.0, 0.35))
			var r := rng.randf()
			if r < 0.012:
				col = Color(0.95, 0.85, 0.25) # tiny yellow flower dot
			elif r < 0.02:
				col = Color(0.95, 0.95, 0.90) # tiny white flower dot
			img.set_pixel(x, y, col)
	_grass_tex = ImageTexture.create_from_image(img)
	return _grass_tex


# v10 Stream A: island terrain patch. The main terrain spans only
# x -2000..2000, so the island (x 2117..3083, z -520..320) gets its own
# SurfaceTool mesh + StaticBody3D collision, sampled from the same
# TerrainMath.height_at() so visuals and physics agree. Patch range
# x 2100..3100 (spec range 2140..3060 extended 40 m west so the full
# elliptical beach rim is meshed — the ellipse reaches x=2117).
func _build_island_terrain() -> void:
	var x0 := 2100.0
	var x1 := 3100.0
	var z0 := -560.0
	var z1 := 360.0
	var step := 20.0
	var nx := int((x1 - x0) / step)
	var nz := int((z1 - z0) / step)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var verts: Array[Vector3] = []
	var colors: Array[Color] = []
	var uvs: Array[Vector2] = []
	for gz in range(nz + 1):
		for gx in range(nx + 1):
			var x := x0 + gx * step
			var z := z0 + gz * step
			var y := TerrainMath.height_at(x, z)
			verts.append(Vector3(x, y, z))
			colors.append(_ground_tint(x, z, y))
			uvs.append(Vector2(x, z) / 6.0)
	var idx := func(gx: int, gz: int) -> int:
		return gz * (nx + 1) + gx
	for gz in range(nz):
		for gx in range(nx):
			var a: int = idx.call(gx, gz)
			var b: int = idx.call(gx + 1, gz)
			var c: int = idx.call(gx + 1, gz + 1)
			var d: int = idx.call(gx, gz + 1)
			for tri in [[a, b, c], [a, c, d]]:
				for vi in tri:
					st.set_color(colors[vi])
					st.set_uv(uvs[vi])
					st.add_vertex(verts[vi])
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "IslandTerrain"
	mi.mesh = mesh
	var terrain_shader := load("res://shaders/terrain.gdshader") as Shader
	var mat := ShaderMaterial.new()
	mat.shader = terrain_shader
	mat.set_shader_parameter("albedo_tex", _grass_terrain_texture())
	mi.material_override = mat
	add_child(mi)
	var body := StaticBody3D.new()
	body.name = "IslandTerrainBody"
	var col := CollisionShape3D.new()
	col.shape = mesh.create_trimesh_shape()
	body.add_child(col)
	add_child(body)
	print("[World] island terrain patch: %d x %d verts" % [nx + 1, nz + 1])


func _ground_tint(x: float, z: float, y: float) -> Color:
	var n := TerrainMath._get_noise()
	var v := n.get_noise_2d(x * 0.15 + 9.0, z * 0.15 - 3.0) * 0.5 + 0.5
	# v9: deeper, mottled grass green (the reference field is vivid green
	# with dark/light blotches, not flat pale yellow-green). v2 is a
	# fine patch noise: dark clover blotches where it is low, sunlit
	# grass where it is high. Terrain vertices are 20 m apart, so this
	# reads as large soft patches, not per-vertex noise.
	var v2 := n.get_noise_2d(x * 0.6 + 31.0, z * 0.6 - 11.0) * 0.5 + 0.5
	var grass := Color(0.48 + v * 0.10, 0.64 + v * 0.08, 0.34 + v * 0.08)
	grass = grass.lerp(Color(0.34, 0.52, 0.24), clampf(0.55 - v2, 0.0, 0.45))
	grass = grass.lerp(Color(0.62, 0.74, 0.42), clampf(v2 - 0.62, 0.0, 0.35))
	# v3 biomes first (they override jungle/city tints at the edges).
	# v10: island check BEFORE is_in_sea — the island sits at x > 1780
	# (sea), but its land is grass and its rim is sand, not sea floor.
	if TerrainMath.is_in_island(x, z):
		if TerrainMath.is_island_beach(x, z):
			return Color(0.9, 0.82, 0.55) # island beach sand
		return grass
	if TerrainMath.is_in_sea(x, z):
		return Color(0.55, 0.5, 0.35) # sea floor sand
	if TerrainMath.is_in_beach(x, z):
		return Color(0.9, 0.82, 0.55) # beach sand
	if TerrainMath.is_in_snow(x, z):
		return Color(0.93, 0.94, 0.97) # snow white
	if TerrainMath.is_in_desert(x, z):
		return Color(0.88 + v * 0.06, 0.74 + v * 0.05, 0.45 + v * 0.04) # sand
	if y < 0.3 and TerrainMath.is_in_lake(x, z):
		return Color(0.85, 0.8, 0.6) # sandy shore
	if y > 15.0:
		return Color(0.55, 0.53, 0.5) # bare rock on the peak
	if TerrainMath.is_in_city(x, z):
		return grass.lerp(Color(0.6, 0.58, 0.54), 0.35) # v9: less grey, keep some lawn green
	if TerrainMath.is_in_village(x, z):
		return grass.lerp(Color(0.72, 0.6, 0.42), 0.45) # dry dirt
	if TerrainMath.is_in_jungle(x, z):
		return grass.lerp(Color(0.55, 0.72, 0.5), 0.35) # darker jungle floor
	if TerrainMath.is_on_road(x, z):
		return Color(0.45, 0.45, 0.45)
	return grass


# ---------------------------------------------------------------- roads
func _build_roads() -> void:
	for seg in TerrainMath.road_segments():
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var w: float = seg[2]
		var center := (a + b) * 0.5
		var length := a.distance_to(b)
		var horizontal := absf(a.y - b.y) < 0.1
		var mat: StandardMaterial3D
		if absf(center.y - TerrainMath.MELA_Z) < 1.0 and length > 100.0:
			mat = _pbr_material("polyhaven_cobblestone_01", "cobblestone_01")
		elif TerrainMath.is_in_desert(center.x, center.y) or TerrainMath.is_in_snow(center.x, center.y):
			# v3 dirt roads: sand in the desert, packed snow in the snow zone.
			if TerrainMath.is_in_desert(center.x, center.y):
				mat = _pbr_material("polyhaven_coast_sand_01", "coast_sand_01")
			else:
				mat = _flat_material(Color(0.92, 0.93, 0.96), 0.95)
		elif TerrainMath.is_in_village(center.x, center.y):
			mat = _pbr_material("polyhaven_dirt", "dirt")
		else:
			mat = _pbr_material("polyhaven_asphalt_01", "asphalt_01")
		var road_mat := mat.duplicate() as StandardMaterial3D
		road_mat.uv1_scale = Vector3(length / 7.0, w / 7.0, 1.0)
		road_mats.append(road_mat)
		var y := TerrainMath.height_at(center.x, center.y) + 0.07
		var road := MeshInstance3D.new()
		var box := BoxMesh.new()
		# v5: diagonal segments (mountain/valley roads) get a rotated box;
		# axis-aligned segments keep the old layout.
		var dx := b.x - a.x
		var dz := b.y - a.y
		var diagonal := absf(dx) > 0.1 and absf(dz) > 0.1
		if diagonal:
			box.size = Vector3(w, 0.14, length)
		else:
			box.size = Vector3(length if horizontal else w, 0.14, w if horizontal else length)
		road.mesh = box
		road.material_override = road_mat
		road.position = Vector3(center.x, y, center.y)
		if diagonal:
			road.rotation.y = atan2(dx, dz)
		add_child(road)
		# v4: double yellow centre lines + white lane dashes on wide
		# 4-lane avenues (like the reference image); single centre line
		# on narrow roads. Skip on the cobble mela street.
		# v5: lane lines only on axis-aligned roads (diagonal roads get none).
		if not diagonal and not (absf(center.y - TerrainMath.MELA_Z) < 1.0 and length > 100.0):
			var yellow := _flat_material(Color(0.95, 0.8, 0.1), 0.8)
			var perp := Vector2(0, 1) if horizontal else Vector2(1, 0)
			if w >= 12.0:
				for off in [-0.7, 0.7]:
					var yl := MeshInstance3D.new()
					var yb := BoxMesh.new()
					yb.size = Vector3(length if horizontal else 0.25, 0.16, 0.25 if horizontal else length)
					yl.mesh = yb
					yl.material_override = yellow
					yl.position = Vector3(center.x + perp.x * off, y + 0.01, center.y + perp.y * off)
					add_child(yl)
				# White lane dashes at +/-3.2 m from the centre.
				var white := _flat_material(Color(0.95, 0.95, 0.95), 0.8)
				var n_dash := int(length / 24.0)
				for di in range(n_dash):
					var along := -length * 0.5 + 12.0 + float(di) * 24.0
					for loff in [-3.2, 3.2]:
						var d := MeshInstance3D.new()
						var db := BoxMesh.new()
						db.size = Vector3(3.0 if horizontal else 0.22, 0.16, 0.22 if horizontal else 3.0)
						d.mesh = db
						d.material_override = white
						var dir2: Vector2 = Vector2(1, 0) if horizontal else Vector2(0, 1)
						var loff_f: float = loff
						var dp: Vector2 = Vector2(center.x, center.y) + dir2 * along + perp * loff_f
						d.position = Vector3(dp.x, y + 0.01, dp.y)
						add_child(d)
			else:
				var line := MeshInstance3D.new()
				var lbox := BoxMesh.new()
				lbox.size = Vector3(length if horizontal else 0.35, 0.16, 0.35 if horizontal else length)
				line.mesh = lbox
				line.material_override = yellow
				line.position = Vector3(center.x, y + 0.01, center.y)
				add_child(line)


## v7: ground height for a building footprint — max of terrain height at
## the centre + 4 corners, minus a small sink-in. Sampling only the centre
## let one corner sink metres underground on a slope (the reported
## "buildings sunk into the ground" bug).
func _ground_height(x: float, z: float, half_w: float, half_d: float) -> float:
	var h := TerrainMath.height_at(x, z)
	for cx in [-half_w, half_w]:
		for cz in [-half_d, half_d]:
			h = maxf(h, TerrainMath.height_at(x + cx, z + cz))
	return h - 0.15


# ---------------------------------------------------------------- real GLB buildings
func _place_glb_building(path: String, pos: Vector3, target_h: float, yaw_deg: float) -> Node3D:
	if not TerrainMath.is_clear_of_road(pos.x, pos.z, 9.0):
		push_warning("Building skipped: too close to a road at " + str(pos))
		return null
	placed_buildings.append(Vector2(pos.x, pos.z))
	placed_building_bases["%s,%s" % [str(pos.x), str(pos.z)]] = _ground_height(pos.x, pos.z, 6.0, 6.0)
	var inst := GlbUtil.load_glb(path)
	if inst == null:
		return null
	var holder := Node3D.new()
	# v7: footprint-aware ground height (GLB houses are ~8-12 m wide).
	holder.position = Vector3(pos.x, _ground_height(pos.x, pos.z, 6.0, 6.0), pos.z)
	holder.rotation.y = deg_to_rad(yaw_deg)
	holder.add_child(inst)
	GlbUtil.normalize_to_height(inst, target_h)
	add_child(holder)
	# Collision from the measured AABB.
	var box := GlbUtil.measure_aabb_collect(inst)
	var body := StaticBody3D.new()
	body.position = holder.position
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(maxf(box.size.x, 1.0), maxf(box.size.y, 1.0), maxf(box.size.z, 1.0))
	col.shape = shape
	col.position = Vector3(box.position.x + box.size.x * 0.5, box.position.y + box.size.y * 0.5, box.position.z + box.size.z * 0.5)
	# Rotate the collision with the holder yaw.
	col.position = Vector3(col.position.x, col.position.y, col.position.z).rotated(Vector3.UP, holder.rotation.y)
	body.add_child(col)
	add_child(body)
	return holder


func _build_glb_buildings() -> void:
	var base := "res://assets/poly-pizza/houses/"
	# City blocks between the grid roads (centres between x/z = 250/400/550).
	var blocks: Array[Vector2] = [
		Vector2(325, 325), Vector2(325, 475), Vector2(325, 625),
		Vector2(475, 325), Vector2(475, 475), Vector2(475, 625),
		Vector2(625, 325), Vector2(625, 475), Vector2(625, 625),
	]
	var city_houses: Array = [
		["House.glb", 7.0], ["Two_story_house.glb", 8.0], ["Large_Town_House.glb", 11.0],
		["Fantasy_House.glb", 7.0], ["house_with_no_glass.glb", 8.0], ["Houses.glb", 12.0],
		["Chalet.glb", 8.0], ["House.glb", 6.5], ["Two_story_house.glb", 8.0],
	]
	for i in range(blocks.size()):
		var b: Vector2 = blocks[i]
		var h: Array = city_houses[i % city_houses.size()]
		var off := Vector2(rng.randf_range(-18.0, 18.0), rng.randf_range(-18.0, 18.0))
		_place_glb_building(base + String(h[0]), Vector3(b.x + off.x, 0, b.y + off.y), float(h[1]), rng.randf_range(0.0, 360.0))
	# Village houses.
	var village_houses: Array = [
		["Hut.glb", 4.0], ["Cabin.glb", 5.0], ["Barn.glb", 6.0], ["Hut.glb", 4.5],
		["Cabin.glb", 5.0], ["Barn.glb", 6.5], ["Hut.glb", 4.0], ["Cabin.glb", 5.5],
	]
	var vc := TerrainMath.VILLAGE_CENTER
	for i in range(village_houses.size()):
		var ang := TAU * float(i) / float(village_houses.size()) + 0.35
		var r := rng.randf_range(55.0, 130.0)
		var p := Vector2(vc.x + cos(ang) * r, vc.y + sin(ang) * r)
		if not TerrainMath.is_clear_of_road(p.x, p.y, 9.0):
			continue
		var h: Array = village_houses[i]
		_place_glb_building(base + String(h[0]), Vector3(p.x, 0, p.y), float(h[1]), rng.randf_range(0.0, 360.0))
	# Two shops at the ends of the mela street.
	_place_glb_building(base + "House.glb", Vector3(-20, 0, -185), 6.0, 180.0)
	_place_glb_building(base + "Chalet.glb", Vector3(620, 0, -185), 7.0, 180.0)


# ---------------------------------------------------------------- filler buildings (far ring only)
# The user disliked code-box houses as the MAIN houses. These remain ONLY
# as distant filler on the outer city ring, textured with real brick/roof
# PBR textures. The main city/village houses are real GLBs (above).
func _build_filler_buildings() -> void:
	var palette: Array[Color] = [
		Color(0.75, 0.6, 0.5), Color(0.6, 0.65, 0.75), Color(0.8, 0.75, 0.6),
		Color(0.55, 0.6, 0.6), Color(0.85, 0.55, 0.45), Color(0.65, 0.55, 0.7),
	]
	var brick := _pbr_material("polyhaven_brick_4", "brick_4")
	var roof := _pbr_material("polyhaven_clay_roof_tiles", "clay_roof_tiles")
	var c := TerrainMath.CITY_CENTER
	for i in range(14):
		var ang := TAU * float(i) / 14.0 + 0.22
		var r := TerrainMath.CITY_RADIUS + 55.0 + rng.randf_range(0.0, 90.0)
		var x := c.x + cos(ang) * r
		var z := c.y + sin(ang) * r
		if not TerrainMath.is_clear_of_road(x, z, 10.0):
			continue
		placed_buildings.append(Vector2(x, z))
		var bw := rng.randf_range(10.0, 16.0)
		var bd := rng.randf_range(10.0, 16.0)
		var bh := rng.randf_range(9.0, 22.0)
		var base_y := _ground_height(x, z, bw * 0.5, bd * 0.5)  # v7: corners, not centre
		placed_building_bases["%s,%s" % [str(x), str(z)]] = base_y
		var body := StaticBody3D.new()
		body.name = "FillerBuilding%d" % i
		body.position = Vector3(x, base_y + bh * 0.5, z)
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(bw, bh, bd)
		mi.mesh = box
		var m := brick.duplicate() as StandardMaterial3D
		m.albedo_color = palette[i % palette.size()]
		m.uv1_scale = Vector3(bw / 4.0, bh / 4.0, 1.0)
		mi.material_override = m
		body.add_child(mi)
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(bw, bh, bd)
		col.shape = shape
		body.add_child(col)
		var roof_mi := MeshInstance3D.new()
		var rbox := BoxMesh.new()
		rbox.size = Vector3(bw + 0.6, 0.5, bd + 0.6)
		roof_mi.mesh = rbox
		var rm := roof.duplicate() as StandardMaterial3D
		rm.uv1_scale = Vector3(bw / 3.0, bd / 3.0, 1.0)
		roof_mi.material_override = rm
		roof_mi.position = Vector3(0, bh * 0.5 + 0.2, 0)
		body.add_child(roof_mi)
		_add_lit_windows(body, bw, bh, bd, i)
		add_child(body)


func _get_lit_window_mat() -> StandardMaterial3D:
	if lit_window_mat == null:
		lit_window_mat = StandardMaterial3D.new()
		lit_window_mat.albedo_color = Color(0.35, 0.28, 0.12)
		lit_window_mat.emission_enabled = true
		lit_window_mat.emission = Color(1.0, 0.85, 0.45)
		lit_window_mat.emission_energy_multiplier = 0.0
	return lit_window_mat


func _add_lit_windows(body: StaticBody3D, bw: float, bh: float, bd: float, seed_value: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value * 977 + 13
	var mat := _get_lit_window_mat()
	var faces: Array = [["z", 1.0, bw], ["z", -1.0, bw], ["x", 1.0, bd], ["x", -1.0, bd]]
	for f in faces:
		var axis: String = f[0]
		var sign: float = f[1]
		var fw: float = f[2]
		for k in range(3):
			var qw := bw * 0.09
			var qh := bh * 0.06
			var along := r.randf_range(-fw * 0.35, fw * 0.35)
			var up := r.randf_range(-bh * 0.35, bh * 0.35)
			var quad := MeshInstance3D.new()
			var qbox := BoxMesh.new()
			qbox.size = Vector3(qw, qh, 0.05)
			quad.mesh = qbox
			quad.material_override = mat
			if axis == "z":
				quad.position = Vector3(along, up, sign * (bd * 0.5 + 0.03))
				quad.rotation.y = 0.0 if sign > 0.0 else PI
			else:
				quad.position = Vector3(sign * (bw * 0.5 + 0.03), up, along)
				quad.rotation.y = PI * 0.5 if sign > 0.0 else -PI * 0.5
			body.add_child(quad)


# ---------------------------------------------------------------- trees (real GLB, merged MultiMesh)
func _merged_tree_mesh(path: String) -> ArrayMesh:
	var inst := GlbUtil.load_glb(path)
	if inst == null:
		return null
	var merged := GlbUtil.merge_scene_meshes(inst)
	inst.queue_free()
	return merged


func _build_trees() -> void:
	var species: Array = [
		["res://assets/poly-pizza/trees/Oak_Tree.glb", TREE_JUNGLE_COUNT + TREE_SCATTER_COUNT, 7.0],
		["res://assets/poly-pizza/trees/Pine.glb", 700, 9.0],
		["res://assets/poly-pizza/trees/Palm_Trees.glb", TREE_PALM_COUNT, 6.0],
	]
	for sp in species:
		var path: String = sp[0]
		var count: int = sp[1]
		var target_h: float = sp[2]
		var merged := _merged_tree_mesh(path)
		if merged == null:
			push_warning("Tree merge failed: " + path)
			continue
		var mesh_box := merged.get_aabb()
		var base_scale := target_h / maxf(mesh_box.size.y, 0.01)
		var mm := MultiMeshInstance3D.new()
		mm.name = "Trees_" + path.get_file().get_basename()
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_colors = true
		m.mesh = merged
		m.instance_count = count
		mm.multimesh = m
		add_child(mm)
		var placed := 0
		var tries := 0
		var is_palm := path.contains("Palm")
		var is_oak := path.contains("Oak")
		while placed < count and tries < count * 30:
			tries += 1
			var x := 0.0
			var z := 0.0
			if is_palm:
				# Palms near the city and mela street, not in the jungle.
				if rng.randf() < 0.6:
					x = rng.randf_range(150.0, 700.0)
					z = rng.randf_range(150.0, 700.0)
				else:
					x = rng.randf_range(-20.0, 620.0)
					z = rng.randf_range(-200.0, -100.0)
			elif is_oak and placed < TREE_JUNGLE_COUNT:
				# Oak: first batch fills the dense jungle.
				var a := rng.randf_range(0.0, TAU)
				var r := sqrt(rng.randf()) * (TerrainMath.JUNGLE_RADIUS - 20.0)
				x = TerrainMath.JUNGLE_CENTER.x + cos(a) * r
				z = TerrainMath.JUNGLE_CENTER.y + sin(a) * r
			else:
				# Scattered everywhere else.
				x = rng.randf_range(-TerrainMath.HALF + 20.0, TerrainMath.HALF - 20.0)
				z = rng.randf_range(-TerrainMath.HALF + 20.0, TerrainMath.HALF - 20.0)
			if TerrainMath.is_in_city(x, z) and not is_palm:
				continue
			if TerrainMath.is_in_beach(x, z) or TerrainMath.is_in_sea(x, z):
				continue
			if TerrainMath.is_in_lake(x, z):
				continue
			if TerrainMath.is_in_desert(x, z) or TerrainMath.is_in_snow(x, z):
				continue # v3: desert has cacti, snow has snow-pines, not oaks
			if not TerrainMath.is_clear_of_road(x, z, 9.0):
				continue
			placed_trees.append(Vector2(x, z))
			if TerrainMath.is_on_mela(x, z):
				continue
			if Vector2(x, z).distance_to(Vector2(0, 0)) < 15.0:
				continue
			if TerrainMath.is_in_village(x, z):
				continue
			var y := TerrainMath.height_at(x, z)
			var s := base_scale * rng.randf_range(0.75, 1.5)
			var rot := rng.randf_range(0.0, TAU)
			var t := Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(s, s, s)),
				Vector3(x, y - mesh_box.position.y * s - (0.45 * s if is_oak else 0.0), z))
			m.set_instance_transform(placed, t)
			var tint := 1.0 + rng.randf_range(-0.12, 0.12)
			m.set_instance_color(placed, Color(tint, tint, tint))
			placed += 1
		if placed < count:
			m.instance_count = placed
		print("[World] trees placed: %s = %d" % [path.get_file(), placed])


# ---------------------------------------------------------------- v11 dense jungle
## Video-2 jungle density: 720 extra trees from the existing v7 GLBs
## (same models reused in many places — no new downloads), planted
## ONLY in the jungle, 65% in a dense core (r < 60% of the jungle
## radius) so the forest reads thick instead of scattered. Same
## merged-MultiMesh pipeline as _build_trees (one draw call per
## species), same 9 m road clearance, every spot recorded in
## placed_trees so the road audit covers them.
func _build_jungle_dense() -> void:
	var species: Array = [
		["res://assets/poly_pizza_v7/tree/trees.glb", 250, 8.0],
		["res://assets/poly_pizza_v7/tree/tree_2.glb", 200, 7.0],
		["res://assets/poly_pizza_v7/tree/tree_3.glb", 150, 7.0],
		["res://assets/poly_pizza_v7/tree/bamboo.glb", 120, 5.0],
	]
	for sp in species:
		var path: String = sp[0]
		var count: int = sp[1]
		var target_h: float = sp[2]
		var merged := _merged_tree_mesh(path)
		if merged == null:
			push_warning("Jungle tree merge failed: " + path)
			continue
		var mesh_box := merged.get_aabb()
		var base_scale := target_h / maxf(mesh_box.size.y, 0.01)
		var mm := MultiMeshInstance3D.new()
		mm.name = "V11Jungle_" + path.get_file().get_basename()
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_colors = true
		m.mesh = merged
		m.instance_count = count
		mm.multimesh = m
		add_child(mm)
		var placed := 0
		var tries := 0
		while placed < count and tries < count * 30:
			tries += 1
			var a := rng.randf_range(0.0, TAU)
			var core := rng.randf() < 0.65
			var r := sqrt(rng.randf()) * (TerrainMath.JUNGLE_RADIUS * (0.6 if core else 1.0) - 20.0)
			var x := TerrainMath.JUNGLE_CENTER.x + cos(a) * r
			var z := TerrainMath.JUNGLE_CENTER.y + sin(a) * r
			if not TerrainMath.is_clear_of_road(x, z, 9.0):
				continue
			if TerrainMath.is_in_water(x, z):
				continue
			placed_trees.append(Vector2(x, z))
			var y := TerrainMath.height_at(x, z)
			var s := base_scale * rng.randf_range(0.75, 1.5)
			var rot := rng.randf_range(0.0, TAU)
			var t := Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(s, s, s)),
				Vector3(x, y - mesh_box.position.y * s, z))
			m.set_instance_transform(placed, t)
			var tint := 1.0 + rng.randf_range(-0.12, 0.12)
			m.set_instance_color(placed, Color(tint, tint, tint))
			placed += 1
		if placed < count:
			m.instance_count = placed
		v11_jungle_trees += placed
		print("[World] v11 jungle trees: %s = %d" % [path.get_file(), placed])


# A few individual hero GLB trees near spawn / city / mela (full detail).
func _build_hero_trees() -> void:
	var defs: Array = [
		["res://assets/poly-pizza/trees/Oak_Tree.glb", Vector3(18, 0, -12), 8.0],
		["res://assets/poly-pizza/trees/Oak_Tree.glb", Vector3(-14, 0, 18), 7.0],
		["res://assets/poly-pizza/trees/Pine.glb", Vector3(24, 0, 14), 9.0],
		["res://assets/poly-pizza/trees/Palm_Trees.glb", Vector3(120, 0, -140), 6.0],
		["res://assets/poly-pizza/trees/Palm_Trees.glb", Vector3(300, 0, -135), 6.0],
		["res://assets/poly-pizza/trees/Palm_Trees.glb", Vector3(520, 0, -135), 6.0],
		["res://assets/poly-pizza/trees/Dead_tree.glb", Vector3(-380, 0, -350), 5.0],
		["res://assets/poly-pizza/trees/Fall_Tree_V1.glb", Vector3(-420, 0, -420), 5.0],
		["res://assets/poly-pizza/trees/Tree_Stump.glb", Vector3(8, 0, 22), 1.2],
		["res://assets/poly-pizza/trees/Tree_stump.glb", Vector3(-480, 0, 380), 1.5],
	]
	for d in defs:
		var inst := GlbUtil.load_glb(String(d[0]))
		if inst == null:
			continue
		var p: Vector3 = d[1]
		inst.position = Vector3(p.x, TerrainMath.height_at(p.x, p.z), p.z)
		inst.rotation.y = rng.randf_range(0.0, TAU)
		add_child(inst)
		GlbUtil.normalize_to_height(inst, float(d[2]))


# ---------------------------------------------------------------- mela / bazaar street
func _build_mela() -> void:
	var z := TerrainMath.MELA_Z
	# Stalls: wood tents alternating along both sides of the street.
	var tent := "res://assets/poly-pizza/props/Wood_Tent_1.glb"
	var frame := "res://assets/poly-pizza/props/Tent_Frame.glb"
	var stall_x := -20.0
	var side := 1.0
	var i := 0
	while stall_x < 620.0:
		var path := tent if i % 3 != 2 else frame
		var inst := GlbUtil.load_glb(path)
		if inst:
			var px := stall_x
			var pz := z + side * 13.0
			inst.position = Vector3(px, TerrainMath.height_at(px, pz), pz)
			inst.rotation.y = deg_to_rad(180.0 if side > 0.0 else 0.0) + rng.randf_range(-0.15, 0.15)
			add_child(inst)
			GlbUtil.normalize_to_height(inst, 3.2 if path == tent else 2.6)
		stall_x += rng.randf_range(55.0, 85.0)
		side = -side
		i += 1
	# Lamps + benches + lanterns along the street.
	var lamp := "res://assets/poly-pizza/props/Lamp.glb"
	var bench := "res://assets/poly-pizza/props/Park_Bench.glb"
	var lantern := "res://assets/poly-pizza/props/Lantern.glb"
	for lx in range(0, 641, 80):
		for lz in [z - 10.0, z + 10.0]:
			var li := GlbUtil.load_glb(lamp)
			if li:
				li.position = Vector3(lx, TerrainMath.height_at(lx, lz), lz)
				add_child(li)
				GlbUtil.normalize_to_height(li, 3.0)
			if lx % 160 == 0:
				var bi := GlbUtil.load_glb(bench)
				if bi:
					bi.position = Vector3(lx + 6, TerrainMath.height_at(lx + 6, lz + 3.0), lz + 3.0)
					bi.rotation.y = deg_to_rad(180.0 if lz < z else 0.0)
					add_child(bi)
					GlbUtil.normalize_to_height(bi, 1.0)
				var la := GlbUtil.load_glb(lantern)
				if la:
					la.position = Vector3(lx - 4, TerrainMath.height_at(lx - 4, lz) + 2.6, lz)
					add_child(la)
					GlbUtil.normalize_to_height(la, 0.5)
	# Colourful banners strung across the street on poles.
	var banner_colors: Array[Color] = [
		Color(0.9, 0.2, 0.25), Color(0.95, 0.75, 0.1), Color(0.15, 0.6, 0.9),
		Color(0.2, 0.8, 0.3), Color(0.8, 0.3, 0.8),
	]
	for bx in range(40, 621, 120):
		var pole_mat := _flat_material(Color(0.3, 0.2, 0.12), 1.0)
		for pz in [z - 8.0, z + 8.0]:
			var pole := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.08
			cyl.bottom_radius = 0.1
			cyl.height = 4.5
			cyl.radial_segments = 6
			pole.mesh = cyl
			pole.material_override = pole_mat
			var py := TerrainMath.height_at(bx, pz)
			pole.position = Vector3(bx, py + 2.25, pz)
			add_child(pole)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = banner_colors[(bx / 120) % banner_colors.size()]
		bmat.emission_enabled = true
		bmat.emission = banner_colors[(bx / 120) % banner_colors.size()]
		bmat.emission_energy_multiplier = 0.25
		var banner := MeshInstance3D.new()
		var bbox := BoxMesh.new()
		bbox.size = Vector3(0.08, 1.1, 16.0) # spans ACROSS the street (north-south)
		banner.mesh = bbox
		banner.material_override = bmat
		banner.position = Vector3(bx, TerrainMath.height_at(bx, z) + 4.1, z)
		add_child(banner)


# ---------------------------------------------------------------- streetlights
func _build_streetlights() -> void:
	var pole_mat := _flat_material(Color(0.2, 0.2, 0.22), 0.6)
	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1.0, 0.9, 0.6)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.85, 0.5)
	lamp_mat.emission_energy_multiplier = 0.0
	var positions: Array[Vector2] = []
	for rx in [250.0, 400.0, 550.0]:
		for rz in [250.0, 400.0, 550.0]:
			positions.append(Vector2(rx + 5.5, rz))
	for mx in range(0, 641, 160):
		positions.append(Vector2(mx, TerrainMath.MELA_Z + 9.0))
	for hx in [-400.0, 0.0, 400.0]:
		positions.append(Vector2(hx + 5.5, 0.0))
	var light_budget := 10
	for i in range(positions.size()):
		var p: Vector2 = positions[i]
		var y := TerrainMath.height_at(p.x, p.y)
		var pole := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.09
		cyl.bottom_radius = 0.12
		cyl.height = 5.0
		cyl.radial_segments = 8
		pole.mesh = cyl
		pole.material_override = pole_mat
		pole.position = Vector3(p.x, y + 2.5, p.y)
		add_child(pole)
		var head := MeshInstance3D.new()
		var hbox := BoxMesh.new()
		hbox.size = Vector3(0.5, 0.25, 1.4)
		head.mesh = hbox
		head.material_override = lamp_mat
		head.position = Vector3(p.x, y + 5.0, p.y)
		add_child(head)
		street_light_meshes.append(head)
		if i < light_budget:
			var omni := OmniLight3D.new()
			omni.position = Vector3(p.x, y + 4.8, p.y)
			omni.light_color = Color(1.0, 0.85, 0.55)
			omni.light_energy = 0.0
			omni.omni_range = 16.0
			omni.shadow_enabled = false
			add_child(omni)
			street_light_lights.append(omni)
	var holder := Node3D.new()
	holder.name = "LampMaterialHolder"
	holder.set_meta("lamp_material", lamp_mat)
	add_child(holder)


func set_night_lights(night: float) -> void:
	if lit_window_mat:
		lit_window_mat.emission_energy_multiplier = night * 1.8
	for h in street_light_meshes:
		var mat := h.material_override as StandardMaterial3D
		if mat:
			mat.emission_energy_multiplier = night * 3.0
	for l in street_light_lights:
		l.light_energy = night * 2.2


# ---------------------------------------------------------------- Kenney props (v1 positions remapped to the new city)
func _build_kenney_props() -> void:
	var base := "res://assets/city-kit-roads/Models/GLB format/"
	var defs: Array = [
		["construction-cone.glb", Vector3(395.0, 0, 340.0), 0.0, 1.0],
		["construction-cone.glb", Vector3(405.0, 0, 340.0), 0.0, 1.0],
		["construction-cone.glb", Vector3(250.0, 0, 395.0), 0.0, 1.0],
		["construction-barrier.glb", Vector3(420.0, 0, 300.0), 90.0, 1.0],
		["construction-barrier.glb", Vector3(420.0, 0, 500.0), 90.0, 1.0],
		["dumpster.glb", Vector3(360.0, 0, 360.0), 45.0, 1.0],
		["dumpster.glb", Vector3(560.0, 0, 560.0), -30.0, 1.0],
		["road-sign-empty.glb", Vector3(245.0, 0, 395.0), 0.0, 1.0],
		["road-sign-empty.glb", Vector3(555.0, 0, 405.0), 180.0, 1.0],
		["electricity-pole.glb", Vector3(240.0, 0, 300.0), 0.0, 1.0],
		["electricity-pole.glb", Vector3(240.0, 0, 500.0), 0.0, 1.0],
		["light-curved.glb", Vector3(545.0, 0, 255.0), 180.0, 1.0],
		["construction-cone.glb", Vector3(100.0, 0, -145.0), 0.0, 1.0],
		["construction-cone.glb", Vector3(500.0, 0, -145.0), 0.0, 1.0],
	]
	for d in defs:
		var path: String = base + String(d[0])
		if not ResourceLoader.exists(path):
			push_warning("Kenney prop missing: " + path)
			continue
		var scene := load(path) as PackedScene
		if scene == null:
			continue
		var inst := scene.instantiate() as Node3D
		var p: Vector3 = d[1]
		inst.position = Vector3(p.x, TerrainMath.height_at(p.x, p.z), p.z)
		inst.rotation.y = deg_to_rad(float(d[2]))
		inst.scale = Vector3.ONE * float(d[3])
		add_child(inst)
		if String(d[0]) == "dumpster.glb":
			var body := StaticBody3D.new()
			body.position = inst.position
			var col := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = Vector3(2.2, 1.4, 1.2)
			col.shape = shape
			col.position = Vector3(0, 0.7, 0)
			body.add_child(col)
			add_child(body)


# ---------------------------------------------------------------- v3: glass towers + skyline + billboard
func _build_glass_towers() -> void:
	# Varied glass skyscrapers along the north edge of the city + a
	# distant skyline ring. Each tower: different height / tint / shape.
	var tints: Array[Color] = [
		Color(0.35, 0.6, 0.85), Color(0.5, 0.75, 0.9), Color(0.65, 0.55, 0.8),
		Color(0.3, 0.5, 0.7), Color(0.8, 0.65, 0.4),
	]
	var spots: Array = [
		[Vector2(300, 180), 34.0, 16.0], [Vector2(420, 170), 52.0, 18.0],
		[Vector2(540, 185), 42.0, 15.0], [Vector2(640, 240), 28.0, 14.0],
		[Vector2(230, 260), 24.0, 13.0], [Vector2(480, 640), 38.0, 16.0],
	]
	for i in range(spots.size()):
		var s: Array = spots[i]
		var p: Vector2 = s[0]
		var h: float = s[1]
		var w: float = s[2]
		var glass := StandardMaterial3D.new()
		glass.albedo_color = tints[i % tints.size()]
		glass.metallic = 0.85
		glass.roughness = 0.12
		var body := StaticBody3D.new()
		body.position = Vector3(p.x, _ground_height(p.x, p.y, w * 0.5, w * 0.5) + h * 0.5, p.y)  # v7
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(w, h, w * (0.8 if i % 2 == 0 else 1.2))
		mi.mesh = box
		mi.material_override = glass
		body.add_child(mi)
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(w, h, w)
		col.shape = shape
		body.add_child(col)
		# Window bands (thin lighter strips) so the glass is not a flat slab.
		var band_mat := StandardMaterial3D.new()
		band_mat.albedo_color = Color(0.85, 0.92, 1.0)
		band_mat.emission_enabled = true
		band_mat.emission = Color(0.7, 0.85, 1.0)
		band_mat.emission_energy_multiplier = 0.35
		for by in [0.25, 0.5, 0.75]:
			var band := MeshInstance3D.new()
			var bbox2 := BoxMesh.new()
			bbox2.size = Vector3(w + 0.15, 0.5, w * (0.8 if i % 2 == 0 else 1.2) + 0.15)
			band.mesh = bbox2
			band.material_override = band_mat
			band.position = Vector3(0, -h * 0.5 + h * by, 0)
			body.add_child(band)
		# Roof cap + lit windows strip.
		var cap := MeshInstance3D.new()
		var cbox := BoxMesh.new()
		cbox.size = Vector3(w + 0.8, 0.6, w + 0.8)
		cap.mesh = cbox
		cap.material_override = _flat_material(Color(0.2, 0.2, 0.25), 0.6)
		cap.position = Vector3(0, h * 0.5 + 0.3, 0)
		body.add_child(cap)
		add_child(body)
	# Distant skyline silhouettes (no collision, far outside the city).
	for i in range(10):
		var ang := TAU * float(i) / 10.0 + 0.4
		var x := TerrainMath.CITY_CENTER.x + cos(ang) * 620.0
		var z := TerrainMath.CITY_CENTER.y + sin(ang) * 620.0
		var h2 := rng.randf_range(45.0, 90.0)
		var sil := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(rng.randf_range(22.0, 34.0), h2, rng.randf_range(22.0, 34.0))
		sil.mesh = sbox
		sil.material_override = _flat_material(Color(0.25, 0.35, 0.5), 0.4)
		sil.position = Vector3(x, TerrainMath.height_at(x, z) + h2 * 0.5, z)
		add_child(sil)
	# Neon billboard "Rakibul City" (pink neon text on a dark board).
	var board := MeshInstance3D.new()
	var bbox := BoxMesh.new()
	bbox.size = Vector3(26.0, 8.0, 0.6)
	board.mesh = bbox
	board.material_override = _flat_material(Color(0.05, 0.02, 0.1), 0.6)
	board.position = Vector3(560, TerrainMath.height_at(560, 120) + 12.0, 120)
	add_child(board)
	var txt := Label3D.new()
	txt.text = "Rakibul City"
	txt.font_size = 128
	txt.pixel_size = 0.05
	txt.position = Vector3(560, TerrainMath.height_at(560, 120) + 12.0, 120.6)
	txt.modulate = Color(1.0, 0.25, 0.75)
	txt.outline_size = 24
	txt.outline_modulate = Color(0.9, 0.1, 0.6)
	add_child(txt)
	# Two poles holding the board.
	for px in [549.0, 571.0]:
		var pole := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.25
		cyl.bottom_radius = 0.3
		cyl.height = 9.0
		pole.mesh = cyl
		pole.material_override = _flat_material(Color(0.15, 0.15, 0.18), 0.7)
		pole.position = Vector3(px, TerrainMath.height_at(px, 120) + 4.5, 120)
		add_child(pole)


# ---------------------------------------------------------------- v3: biome props
func _build_biome_props() -> void:
	# Real GLB cacti in the desert.
	var cactus_path := "res://assets/poly-pizza/v3/Cactus.glb"
	# Hero cacti right by the desert road crossing (for the tour shot).
	for cp in [Vector2(800, 800), Vector2(835, 790), Vector2(790, 840), Vector2(850, 830), Vector2(810, 860)]:
		var hero := GlbUtil.load_glb(cactus_path)
		if hero:
			hero.position = Vector3(cp.x, TerrainMath.height_at(cp.x, cp.y), cp.y)
			add_child(hero)
			GlbUtil.normalize_to_height(hero, 2.6)
	for i in range(36):
		var a := rng.randf_range(0.0, TAU)
		var r := sqrt(rng.randf()) * (TerrainMath.DESERT_RADIUS - 25.0)
		var x := TerrainMath.DESERT_CENTER.x + cos(a) * r
		var z := TerrainMath.DESERT_CENTER.y + sin(a) * r
		if not TerrainMath.is_clear_of_road(x, z, 9.0):
			continue
		placed_trees.append(Vector2(x, z))
		var inst := GlbUtil.load_glb(cactus_path)
		if inst == null:
			break
		inst.position = Vector3(x, TerrainMath.height_at(x, z), z)
		inst.rotation.y = rng.randf_range(0.0, TAU)
		add_child(inst)
		GlbUtil.normalize_to_height(inst, rng.randf_range(1.6, 3.2))
	# Sand dunes: flattened sand-coloured mounds.
	var sand_mat := _flat_material(Color(0.88, 0.74, 0.45), 1.0)
	for i in range(14):
		var a := rng.randf_range(0.0, TAU)
		var r := sqrt(rng.randf()) * (TerrainMath.DESERT_RADIUS - 30.0)
		var x := TerrainMath.DESERT_CENTER.x + cos(a) * r
		var z := TerrainMath.DESERT_CENTER.y + sin(a) * r
		var dune := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = rng.randf_range(8.0, 18.0)
		sph.height = rng.randf_range(3.0, 6.0)
		dune.mesh = sph
		dune.material_override = sand_mat
		dune.position = Vector3(x, TerrainMath.height_at(x, z), z)
		dune.scale = Vector3(1, 0.35, 1)
		add_child(dune)
	# Snow pines: white-tipped cone trees in the snow zone.
	var trunk_mat := _flat_material(Color(0.3, 0.2, 0.12), 1.0)
	var snow_mat := _flat_material(Color(0.92, 0.95, 1.0), 0.9)
	var pine_mat := _flat_material(Color(0.12, 0.35, 0.2), 0.95)
	for i in range(42):
		var a := rng.randf_range(0.0, TAU)
		var r := sqrt(rng.randf()) * (TerrainMath.SNOW_RADIUS - 20.0)
		var x := TerrainMath.SNOW_CENTER.x + cos(a) * r
		var z := TerrainMath.SNOW_CENTER.y + sin(a) * r
		if not TerrainMath.is_clear_of_road(x, z, 9.0):
			continue
		placed_trees.append(Vector2(x, z))
		var y := TerrainMath.height_at(x, z)
		var tree := Node3D.new()
		tree.position = Vector3(x, y, z)
		var trunk := MeshInstance3D.new()
		var tcyl := CylinderMesh.new()
		tcyl.top_radius = 0.15
		tcyl.bottom_radius = 0.22
		tcyl.height = 1.6
		trunk.mesh = tcyl
		trunk.material_override = trunk_mat
		trunk.position = Vector3(0, 0.8, 0)
		tree.add_child(trunk)
		for k in range(3):
			var cone := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.0
			cm.bottom_radius = 1.6 - float(k) * 0.4
			cm.height = 1.8
			cone.mesh = cm
			cone.material_override = snow_mat if k == 0 else pine_mat
			cone.position = Vector3(0, 2.2 + float(k) * 1.1, 0)
			tree.add_child(cone)
		add_child(tree)


# ---------------------------------------------------------------- v3: bus stop + roof access + helicopter
func _build_bus_stop() -> void:
	var p := Vector2(400, 268)
	var y := TerrainMath.height_at(p.x, p.y)
	# Shelter roof on two poles.
	var roof_mat := _flat_material(Color(0.15, 0.4, 0.7), 0.6)
	var roof := MeshInstance3D.new()
	var rbox := BoxMesh.new()
	rbox.size = Vector3(5.0, 0.25, 2.2)
	roof.mesh = rbox
	roof.material_override = roof_mat
	roof.position = Vector3(p.x, y + 2.6, p.y)
	add_child(roof)
	for px in [p.x - 2.2, p.x + 2.2]:
		var pole := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.08
		cyl.bottom_radius = 0.08
		cyl.height = 2.6
		pole.mesh = cyl
		pole.material_override = _flat_material(Color(0.2, 0.2, 0.2), 0.6)
		pole.position = Vector3(px, y + 1.3, p.y)
		add_child(pole)
	var bench := GlbUtil.load_glb("res://assets/poly-pizza/props/Park_Bench.glb")
	if bench:
		bench.position = Vector3(p.x, y, p.y + 0.4)
		add_child(bench)
		GlbUtil.normalize_to_height(bench, 1.0)
	var sign := Label3D.new()
	sign.text = "BUS STOP"
	sign.font_size = 64
	sign.pixel_size = 0.012
	sign.position = Vector3(p.x, y + 3.2, p.y)
	sign.modulate = Color(1, 1, 1)
	sign.outline_size = 12
	add_child(sign)


func _build_roof_access() -> void:
	# Stair/lift zone beside the city building at (475, 475): a small
	# staircase of steps + a glowing pad. Press F near it to go to the roof.
	var base := Vector2(475, 495)
	var y0 := TerrainMath.height_at(base.x, base.y)
	var step_mat := _flat_material(Color(0.5, 0.5, 0.52), 0.9)
	for i in range(8):
		var step := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(2.4, 0.5, 0.9)
		step.mesh = sbox
		step.material_override = step_mat
		step.position = Vector3(base.x, y0 + 0.25 + float(i) * 0.5, base.y - float(i) * 0.9)
		add_child(step)
	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.1, 0.8, 0.9, 0.6)
	pad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pad_mat.emission_enabled = true
	pad_mat.emission = Color(0.1, 0.8, 0.9)
	pad_mat.emission_energy_multiplier = 1.2
	var pad := MeshInstance3D.new()
	var pbox := BoxMesh.new()
	pbox.size = Vector3(2.4, 0.15, 2.4)
	pad.mesh = pbox
	pad.material_override = pad_mat
	pad.position = Vector3(base.x, y0 + 0.15, base.y + 2.0)
	add_child(pad)
	var sign := Label3D.new()
	sign.text = "ROOF — press F"
	sign.font_size = 64
	sign.pixel_size = 0.01
	sign.position = Vector3(base.x, y0 + 2.6, base.y + 2.0)
	sign.modulate = Color(0.4, 1, 1)
	sign.outline_size = 10
	add_child(sign)
	roof_zone_pos = Vector3(base.x, y0, base.y + 2.0)
	roof_top_y = 10.0


func _build_helicopter() -> void:
	# Distant helicopter silhouette circling the city (not flyable).
	heli = Node3D.new()
	heli.name = "Helicopter"
	var body_mat := _flat_material(Color(0.15, 0.15, 0.18), 0.5)
	var body := MeshInstance3D.new()
	var bbox := BoxMesh.new()
	bbox.size = Vector3(2.2, 1.4, 5.0)
	body.mesh = bbox
	body.material_override = body_mat
	heli.add_child(body)
	var rotor_mat := _flat_material(Color(0.3, 0.3, 0.32), 0.5)
	var rotor := MeshInstance3D.new()
	var rbox := BoxMesh.new()
	rbox.size = Vector3(11.0, 0.08, 0.5)
	rotor.mesh = rbox
	rotor.material_override = rotor_mat
	rotor.position = Vector3(0, 0.9, 0)
	rotor.name = "Rotor"
	heli.add_child(rotor)
	heli.position = Vector3(400, 140, 100)
	add_child(heli)



# ---------------------------------------------------------------- v4: grass (MultiMesh, no empty fields)
func _build_grass() -> void:
	var tuft := CylinderMesh.new()
	tuft.top_radius = 0.0
	tuft.bottom_radius = 0.35
	tuft.height = 0.7
	tuft.radial_segments = 5
	var mm := MultiMeshInstance3D.new()
	mm.name = "Grass"
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.mesh = tuft
	var count := 2500
	m.instance_count = count
	mm.multimesh = m
	add_child(mm)
	# v6: wind shader on the grass (falls back to the flat material if
	# the shader fails to load).
	var wind_shader := load("res://shaders/wind.gdshader") as Shader
	if wind_shader:
		var wind_mat := ShaderMaterial.new()
		wind_mat.shader = wind_shader
		wind_mat.set_shader_parameter("albedo", Color(0.3, 0.6, 0.25))
		wind_mat.set_shader_parameter("wind_strength", 0.6)
		mm.material_override = wind_mat
	else:
		var mat := _flat_material(Color(0.3, 0.6, 0.25), 0.95)
		mm.material_override = mat
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 20:
		tries += 1
		var x := rng.randf_range(-1900.0, 1900.0)
		var z := rng.randf_range(-1900.0, 1900.0)
		if TerrainMath.is_in_city(x, z) or TerrainMath.is_in_beach(x, z) or TerrainMath.is_in_sea(x, z):
			continue
		if TerrainMath.is_in_lake(x, z) or TerrainMath.is_in_desert(x, z) or TerrainMath.is_in_snow(x, z):
			continue
		if not TerrainMath.is_clear_of_road(x, z, 8.0):
			continue
		if TerrainMath.is_on_mela(x, z):
			continue
		var y := TerrainMath.height_at(x, z)
		if y > 18.0:
			continue
		var s := rng.randf_range(0.7, 1.6)
		var tr := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s, s)), Vector3(x, y + 0.3 * s, z))
		m.set_instance_transform(placed, tr)
		var tint := rng.randf_range(0.85, 1.15)
		m.set_instance_color(placed, Color(tint, tint, tint))
		placed += 1
	if placed < count:
		m.instance_count = placed
	print("[World] grass tufts placed: %d" % placed)


# ---------------------------------------------------------------- v4: beach (sand, palms, umbrellas, benches)
func _build_beach() -> void:
	var sand_mat := _flat_material(Color(0.9, 0.82, 0.55), 1.0)
	# Promenade strip along the sand.
	var prom := MeshInstance3D.new()
	var pbox := BoxMesh.new()
	pbox.size = Vector3(10.0, 0.3, 1400.0)
	prom.mesh = pbox
	prom.material_override = _flat_material(Color(0.75, 0.72, 0.68), 0.9)
	prom.position = Vector3(1645, TerrainMath.height_at(1645, 0) + 0.15, 0)
	add_child(prom)
	# Palms along the beach.
	for i in range(24):
		var z := -650.0 + float(i) * 56.0 + rng.randf_range(-12.0, 12.0)
		var x := 1700.0 + rng.randf_range(-18.0, 18.0)
		if not TerrainMath.is_clear_of_road(x, z, 9.0):
			continue
		var palm := GlbUtil.load_glb("res://assets/poly-pizza/trees/Palm_Trees.glb")
		if palm:
			palm.position = Vector3(x, TerrainMath.height_at(x, z), z)
			add_child(palm)
			GlbUtil.normalize_to_height(palm, 6.5)
			placed_trees.append(Vector2(x, z))
	# Umbrellas + benches on the sand.
	var umb_colors: Array[Color] = [Color(0.95, 0.3, 0.3), Color(0.2, 0.6, 0.95), Color(0.95, 0.8, 0.15), Color(0.3, 0.85, 0.4)]
	for i in range(10):
		var z := -560.0 + float(i) * 125.0
		var x := 1735.0
		var y := TerrainMath.height_at(x, z)
		var pole := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.06
		cyl.bottom_radius = 0.06
		cyl.height = 2.4
		pole.mesh = cyl
		pole.material_override = _flat_material(Color(0.9, 0.9, 0.9), 0.7)
		pole.position = Vector3(x, y + 1.2, z)
		add_child(pole)
		var canopy := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 2.0
		cone.height = 0.7
		canopy.mesh = cone
		canopy.material_override = _flat_material(umb_colors[i % umb_colors.size()], 0.8)
		canopy.position = Vector3(x, y + 2.6, z)
		add_child(canopy)
		var bench := GlbUtil.load_glb("res://assets/poly-pizza/props/Park_Bench.glb")
		if bench:
			bench.position = Vector3(x - 4.0, TerrainMath.height_at(x - 4.0, z + 3.0), z + 3.0)
			add_child(bench)
			GlbUtil.normalize_to_height(bench, 1.0)


# ---------------------------------------------------------------- v4: ferris wheel
func _build_ferris_wheel() -> void:
	var centre := Vector3(1600.0, TerrainMath.height_at(1600, 500) + 30.0, 500.0)
	var root := Node3D.new()
	root.name = "FerrisWheel"
	root.position = Vector3(1600.0, TerrainMath.height_at(1600, 500), 500.0)
	add_child(root)
	# Two support legs.
	var leg_mat := _flat_material(Color(0.85, 0.85, 0.9), 0.5)
	for sx in [-1.0, 1.0]:
		var leg := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.5
		cyl.bottom_radius = 0.8
		cyl.height = 32.0
		leg.mesh = cyl
		leg.material_override = leg_mat
		leg.position = Vector3(sx * 5.0, 16.0, 0)
		leg.rotation.z = deg_to_rad(-sx * 12.0)
		root.add_child(leg)
	# Rotating wheel (torus rim + spokes + cabins + lights).
	var wheel := Node3D.new()
	wheel.name = "Wheel"
	wheel.position = Vector3(0, 30.0, 0)
	root.add_child(wheel)
	ferris_wheel = wheel
	var rim_mat := _flat_material(Color(0.9, 0.25, 0.6), 0.4)
	var rim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 26.5
	torus.outer_radius = 28.0
	torus.rings = 48
	torus.ring_segments = 8
	rim.mesh = torus
	rim.material_override = rim_mat
	wheel.add_child(rim)
	var rim2 := MeshInstance3D.new()
	rim2.mesh = torus
	rim2.material_override = _flat_material(Color(0.2, 0.6, 0.95), 0.4)
	rim2.scale = Vector3(0.72, 0.72, 0.72)
	wheel.add_child(rim2)
	for i in range(8):
		var ang := TAU * float(i) / 8.0
		var spoke := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(0.4, 54.0, 0.4)
		spoke.mesh = sbox
		spoke.material_override = _flat_material(Color(0.9, 0.9, 0.95), 0.5)
		spoke.rotation.z = ang
		wheel.add_child(spoke)
		# Cabin hanging at the rim (counter-rotates in _process via
		# the wheel's children being kept upright by name lookup).
		var cabin := MeshInstance3D.new()
		var cbox := BoxMesh.new()
		cbox.size = Vector3(3.2, 2.6, 2.6)
		cabin.mesh = cbox
		var cm := StandardMaterial3D.new()
		cm.albedo_color = [Color(0.95, 0.3, 0.3), Color(0.2, 0.6, 0.95), Color(0.95, 0.8, 0.15), Color(0.3, 0.85, 0.4)][i % 4]
		cm.emission_enabled = true
		cm.emission = cm.albedo_color
		cm.emission_energy_multiplier = 0.0
		cabin.material_override = cm
		cabin.name = "Cabin%d" % i
		cabin.position = Vector3(cos(ang) * 27.0, sin(ang) * 27.0, 0)
		cabin.set_meta("angle", ang)
		wheel.add_child(cabin)
		ferris_lights.append(cm)
		# Rim light bulbs.
		var bulb_mat := StandardMaterial3D.new()
		bulb_mat.albedo_color = Color(1, 0.9, 0.4)
		bulb_mat.emission_enabled = true
		bulb_mat.emission = Color(1, 0.85, 0.3)
		bulb_mat.emission_energy_multiplier = 0.0
		var bulb := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.35
		sph.height = 0.7
		bulb.mesh = sph
		bulb.material_override = bulb_mat
		bulb.position = Vector3(cos(ang) * 27.5, sin(ang) * 27.5, 0)
		wheel.add_child(bulb)
		ferris_lights.append(bulb_mat)
	var sign := Label3D.new()
	sign.text = "RAKIBUL CITY WHEEL"
	sign.font_size = 96
	sign.pixel_size = 0.03
	sign.position = Vector3(0, 62.0, 0)
	sign.rotation.y = deg_to_rad(-90.0)
	sign.modulate = Color(1, 0.4, 0.8)
	sign.outline_size = 16
	root.add_child(sign)
	interactables.append({"kind": "ferris", "pos": Vector3(1600, TerrainMath.height_at(1600, 500), 500), "name": "Ferris Wheel"})


# ---------------------------------------------------------------- v4: park + playground
func _build_park() -> void:
	var c := Vector2(700, 700)
	var y := TerrainMath.height_at(c.x, c.y)
	# v9: the old flat lawn slab (90x70 m, pale mint) is REMOVED — it sat
	# 0.3 m above the terrain and buried every grass blade planted on
	# the lawn, so the park read as one flat pale rectangle. The terrain
	# underneath is now vivid green (procedural grass texture) with real
	# grass tufts, benches and trees — a natural rolling lawn.
	# Benches + lamps around the lawn.
	for i in range(6):
		var ang := TAU * float(i) / 6.0
		var bx := c.x + cos(ang) * 38.0
		var bz := c.y + sin(ang) * 28.0
		if not TerrainMath.is_clear_of_road(bx, bz, 8.0):
			continue
		var bench := GlbUtil.load_glb("res://assets/poly-pizza/props/Park_Bench.glb")
		if bench:
			bench.position = Vector3(bx, TerrainMath.height_at(bx, bz), bz)
			bench.rotation.y = -ang + PI * 0.5
			add_child(bench)
			GlbUtil.normalize_to_height(bench, 1.0)
	# Playground: slide + swing frame + climbing bars (code-built).
	var frame_mat := _flat_material(Color(0.9, 0.3, 0.3), 0.6)
	var slide := MeshInstance3D.new()
	var sbox := BoxMesh.new()
	sbox.size = Vector3(1.2, 0.4, 6.0)
	slide.mesh = sbox
	slide.material_override = _flat_material(Color(0.95, 0.8, 0.15), 0.5)
	slide.position = Vector3(c.x - 12, y + 2.2, c.y - 8)
	slide.rotation.x = deg_to_rad(28.0)
	add_child(slide)
	for sx in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var pcyl := CylinderMesh.new()
		pcyl.top_radius = 0.12
		pcyl.bottom_radius = 0.12
		pcyl.height = 3.6
		post.mesh = pcyl
		post.material_override = frame_mat
		post.position = Vector3(c.x + 12 + sx * 1.4, y + 1.8, c.y - 8)
		add_child(post)
	var bar := MeshInstance3D.new()
	var bbox := BoxMesh.new()
	bbox.size = Vector3(3.2, 0.25, 0.25)
	bar.mesh = bbox
	bar.material_override = frame_mat
	bar.position = Vector3(c.x + 12, y + 3.6, c.y - 8)
	add_child(bar)
	# Park trees (road-cleared).
	for i in range(10):
		var ang := TAU * float(i) / 10.0 + 0.3
		var tx := c.x + cos(ang) * 30.0
		var tz := c.y + sin(ang) * 22.0
		if not TerrainMath.is_clear_of_road(tx, tz, 8.0):
			continue
		var tree := GlbUtil.load_glb("res://assets/poly-pizza/trees/Oak_Tree.glb")
		if tree:
			tree.position = Vector3(tx, TerrainMath.height_at(tx, tz), tz)
			add_child(tree)
			GlbUtil.normalize_to_height(tree, 7.0)
			placed_trees.append(Vector2(tx, tz))
	var sign := Label3D.new()
	sign.text = "CITY PARK"
	sign.font_size = 96
	sign.pixel_size = 0.02
	sign.position = Vector3(c.x, y + 5.0, c.y - 34)
	sign.modulate = Color(0.4, 1, 0.5)
	sign.outline_size = 14
	add_child(sign)


# ---------------------------------------------------------------- v4: bridge over the lake
func _build_bridge() -> void:
	var a := Vector2(-350, -700)
	var b := Vector2(50, -700)
	var centre := (a + b) * 0.5
	var length := a.distance_to(b)
	var deck_y := 2.5
	var deck_mat := _pbr_material("polyhaven_asphalt_01", "asphalt_01")
	var deck := MeshInstance3D.new()
	var dbox := BoxMesh.new()
	dbox.size = Vector3(length, 0.5, 10.0)
	deck.mesh = dbox
	deck.material_override = deck_mat
	deck.position = Vector3(centre.x, deck_y, centre.y)
	add_child(deck)
	# Walkable collision for the deck.
	var body := StaticBody3D.new()
	body.position = deck.position
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(length, 0.6, 10.0)
	col.shape = shape
	body.add_child(col)
	add_child(body)
	# Yellow centre line + railings + pillars.
	var yellow := _flat_material(Color(0.95, 0.8, 0.1), 0.8)
	for off in [-0.6, 0.6]:
		var yl := MeshInstance3D.new()
		var yb := BoxMesh.new()
		yb.size = Vector3(length, 0.1, 0.25)
		yl.mesh = yb
		yl.material_override = yellow
		yl.position = Vector3(centre.x, deck_y + 0.3, centre.y + off)
		add_child(yl)
	var rail_mat := _flat_material(Color(0.8, 0.2, 0.2), 0.5)
	for sz in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		var rbox := BoxMesh.new()
		rbox.size = Vector3(length, 1.0, 0.25)
		rail.mesh = rbox
		rail.material_override = rail_mat
		rail.position = Vector3(centre.x, deck_y + 0.8, centre.y + sz * 4.8)
		add_child(rail)
	var pillar_mat := _flat_material(Color(0.6, 0.6, 0.62), 0.9)
	for px in [-300.0, -200.0, -100.0, 0.0]:
		var pillar := MeshInstance3D.new()
		var pcyl := CylinderMesh.new()
		pcyl.top_radius = 1.2
		pcyl.bottom_radius = 1.6
		pcyl.height = 8.0
		pillar.mesh = pcyl
		pillar.material_override = pillar_mat
		pillar.position = Vector3(px, -1.5, -700)
		add_child(pillar)
	var sign := Label3D.new()
	sign.text = "LAKE BRIDGE"
	sign.font_size = 96
	sign.pixel_size = 0.02
	sign.position = Vector3(centre.x, deck_y + 4.5, centre.y)
	sign.rotation.y = deg_to_rad(-90.0)
	sign.modulate = Color(1, 1, 1)
	sign.outline_size = 14
	add_child(sign)


# ---------------------------------------------------------------- v4: shops, bank, ATMs, gun shop, interiors
func _build_shops() -> void:
	# Shop row along the north side of the mela street (z=-185).
	var defs: Array = [
		["Galaxy Mart", Color(0.55, 0.25, 0.9), Vector2(100, -185), "shop"],
		["RAKIB", Color(0.9, 0.6, 0.1), Vector2(250, -185), "shop"],
		["BANK", Color(0.15, 0.4, 0.7), Vector2(400, -185), "bank"],
		["GUN SHOP", Color(0.7, 0.1, 0.1), Vector2(550, -185), "gunshop"],
	]
	for i in range(defs.size()):
		var d: Array = defs[i]
		var p: Vector2 = d[2]
		var y := TerrainMath.height_at(p.x, p.y)
		var body := StaticBody3D.new()
		body.position = Vector3(p.x, y + 3.5, p.y)
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(18.0, 7.0, 10.0)
		mi.mesh = box
		var m := _flat_material(d[1], 0.7)
		mi.material_override = m
		body.add_child(mi)
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(18.0, 7.0, 10.0)
		col.shape = shape
		body.add_child(col)
		# Glass front (south face).
		var glass := MeshInstance3D.new()
		var gbox := BoxMesh.new()
		gbox.size = Vector3(14.0, 3.5, 0.2)
		glass.mesh = gbox
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(0.4, 0.7, 0.9, 0.55)
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.metallic = 0.6
		gm.roughness = 0.15
		glass.material_override = gm
		glass.position = Vector3(0, -1.0, 5.05)
		body.add_child(glass)
		add_child(body)
		placed_buildings.append(p)
		var sign := Label3D.new()
		sign.text = String(d[0])
		sign.font_size = 128
		sign.pixel_size = 0.03
		sign.position = Vector3(p.x, y + 7.6, p.y + 5.2)
		sign.modulate = Color(1, 1, 1)
		sign.outline_size = 18
		add_child(sign)
		var door := Vector3(p.x, y, p.y + 6.5)
		interactables.append({"kind": String(d[3]), "pos": door, "name": String(d[0]), "interior": i})
		_build_interior(i, String(d[0]), d[1])
	# ATMs: at the bank, in the city, at the beach.
	var atm_spots: Array[Vector2] = [Vector2(412, -172), Vector2(390, 240), Vector2(1600, 380)]
	for s in atm_spots:
		var ay := TerrainMath.height_at(s.x, s.y)
		var atm := MeshInstance3D.new()
		var abox := BoxMesh.new()
		abox.size = Vector3(1.4, 2.2, 0.9)
		atm.mesh = abox
		atm.material_override = _flat_material(Color(0.15, 0.35, 0.6), 0.5)
		atm.position = Vector3(s.x, ay + 1.1, s.y)
		add_child(atm)
		var scr := Label3D.new()
		scr.text = "ATM"
		scr.font_size = 96
		scr.pixel_size = 0.008
		scr.position = Vector3(s.x, ay + 1.7, s.y + 0.5)
		scr.modulate = Color(0.4, 1, 0.5)
		scr.outline_size = 10
		add_child(scr)
		interactables.append({"kind": "atm", "pos": Vector3(s.x, ay, s.y), "name": "ATM", "interior": -1})
	# Fifth interior: a house door in the city (enterable home).
	var hp := Vector2(325, 325)
	var hy := TerrainMath.height_at(hp.x, hp.y)
	interactables.append({"kind": "house", "pos": Vector3(hp.x + 8, hy, hp.y + 8), "name": "House", "interior": 4})
	_build_interior(4, "House", Color(0.6, 0.5, 0.4))


func _build_interior(idx: int, label: String, tint: Color) -> void:
	# Interiors live far below the map (y=-40) so they never collide
	# with the outdoor world; the player teleports in/out via doors.
	var ox := -800.0 + float(idx) * 90.0
	var oy := -40.0
	var oz := 0.0
	var room := Node3D.new()
	room.name = "Interior%d" % idx
	room.position = Vector3(ox, oy, oz)
	add_child(room)
	var floor_mat := _pbr_material("polyhaven_dark_wooden_planks", "dark_wooden_planks")
	var floor_mi := MeshInstance3D.new()
	var fbox := BoxMesh.new()
	fbox.size = Vector3(12.0, 0.3, 10.0)
	floor_mi.mesh = fbox
	floor_mi.material_override = floor_mat
	floor_mi.position = Vector3(0, -0.15, 0)
	room.add_child(floor_mi)
	var fbody := StaticBody3D.new()
	var fcol := CollisionShape3D.new()
	var fshape := BoxShape3D.new()
	fshape.size = Vector3(12.0, 0.3, 10.0)
	fcol.shape = fshape
	fbody.add_child(fcol)
	room.add_child(fbody)
	var wall_mat := _flat_material(tint, 0.85)
	for wz in [-5.0, 5.0]:
		var wall := MeshInstance3D.new()
		var wbox := BoxMesh.new()
		wbox.size = Vector3(12.0, 4.0, 0.3)
		wall.mesh = wbox
		wall.material_override = wall_mat
		wall.position = Vector3(0, 2.0, wz)
		room.add_child(wall)
	for wx in [-6.0, 6.0]:
		var wall2 := MeshInstance3D.new()
		var wbox2 := BoxMesh.new()
		wbox2.size = Vector3(0.3, 4.0, 10.0)
		wall2.mesh = wbox2
		wall2.material_override = wall_mat
		wall2.position = Vector3(wx, 2.0, 0)
		room.add_child(wall2)
	# Furniture: table + chairs + shelf + counter.
	var wood := _flat_material(Color(0.45, 0.3, 0.15), 0.9)
	var table := MeshInstance3D.new()
	var tbox := BoxMesh.new()
	tbox.size = Vector3(3.0, 0.15, 1.6)
	table.mesh = tbox
	table.material_override = wood
	table.position = Vector3(-2.0, 0.9, 0)
	room.add_child(table)
	for cx in [-3.2, -0.8]:
		for cz in [-0.9, 0.9]:
			var chair := MeshInstance3D.new()
			var cbox := BoxMesh.new()
			cbox.size = Vector3(0.6, 0.9, 0.6)
			chair.mesh = cbox
			chair.material_override = wood
			chair.position = Vector3(cx, 0.45, cz)
			room.add_child(chair)
	var shelf := MeshInstance3D.new()
	var shbox := BoxMesh.new()
	shbox.size = Vector3(0.8, 2.4, 4.0)
	shelf.mesh = shbox
	shelf.material_override = _flat_material(Color(0.3, 0.3, 0.35), 0.8)
	shelf.position = Vector3(5.4, 1.2, 0)
	room.add_child(shelf)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 3.4, 0)
	lamp.light_color = Color(1.0, 0.9, 0.7)
	lamp.light_energy = 1.6
	lamp.omni_range = 12.0
	room.add_child(lamp)
	var sign := Label3D.new()
	sign.text = label + "  (Exit: press F at the door)"
	sign.font_size = 64
	sign.pixel_size = 0.012
	sign.position = Vector3(0, 3.0, -4.7)
	sign.modulate = Color(1, 1, 1)
	sign.outline_size = 10
	room.add_child(sign)
	# An NPC inside (shopkeeper / resident).
	var keeper := GlbUtil.load_glb("res://assets/poly-pizza/characters/Character.glb")
	if keeper:
		keeper.position = Vector3(3.0, 0, -2.0)
		room.add_child(keeper)
		GlbUtil.normalize_to_height(keeper, 1.75)
	interiors.append({"index": idx, "pos": Vector3(ox, oy, oz), "label": label,
		"exit": Vector3(ox, oy, oz + 4.2), "door": Vector3(ox, oy, oz + 4.2)})


# ---------------------------------------------------------------- v4: cylinder glass towers
func _build_cylinder_towers() -> void:
	var defs: Array = [
		[Vector2(700, 300), 46.0, 9.0, Color(0.4, 0.65, 0.9)],
		[Vector2(260, 640), 58.0, 11.0, Color(0.7, 0.55, 0.85)],
	]
	for d in defs:
		var p: Vector2 = d[0]
		var h: float = d[1]
		var r: float = d[2]
		if not TerrainMath.is_clear_of_road(p.x, p.y, 12.0):
			continue
		var glass := StandardMaterial3D.new()
		glass.albedo_color = d[3]
		glass.metallic = 0.85
		glass.roughness = 0.12
		var body := StaticBody3D.new()
		body.position = Vector3(p.x, _ground_height(p.x, p.y, r, r) + h * 0.5, p.y)  # v7
		var mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = r
		cyl.bottom_radius = r
		cyl.height = h
		cyl.radial_segments = 24
		mi.mesh = cyl
		mi.material_override = glass
		body.add_child(mi)
		var col := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = r
		shape.height = h
		col.shape = shape
		body.add_child(col)
		var ring_mat := StandardMaterial3D.new()
		ring_mat.albedo_color = Color(0.85, 0.92, 1.0)
		ring_mat.emission_enabled = true
		ring_mat.emission = Color(0.7, 0.85, 1.0)
		ring_mat.emission_energy_multiplier = 0.35
		for by in [0.3, 0.55, 0.8]:
			var ring := MeshInstance3D.new()
			var rcyl := CylinderMesh.new()
			rcyl.top_radius = r + 0.12
			rcyl.bottom_radius = r + 0.12
			rcyl.height = 0.5
			rcyl.radial_segments = 24
			ring.mesh = rcyl
			ring.material_override = ring_mat
			ring.position = Vector3(0, -h * 0.5 + h * by, 0)
			body.add_child(ring)
		add_child(body)
		placed_buildings.append(p)


## v4-UI: hospital (heal for $50) — real building + minimap POI.
## Position (620, 620) is clear of every road (70 m from the x=550 / z=550
## city grid roads) and outside the park.
func _build_hospital() -> void:
	var p := Vector2(620, 620)
	var y := TerrainMath.height_at(p.x, p.y)
	var body := StaticBody3D.new()
	body.position = Vector3(p.x, y + 3.0, p.y)
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(20.0, 6.0, 12.0)
	mi.mesh = box
	mi.material_override = _flat_material(Color(0.92, 0.92, 0.95), 0.7)
	body.add_child(mi)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(20.0, 6.0, 12.0)
	col.shape = shape
	body.add_child(col)
	add_child(body)
	placed_buildings.append(p)
	var cross := Label3D.new()
	cross.text = "+ HOSPITAL"
	cross.font_size = 128
	cross.pixel_size = 0.03
	cross.position = Vector3(p.x, y + 7.0, p.y + 6.2)
	cross.modulate = Color(1.0, 0.25, 0.25)
	cross.outline_size = 18
	add_child(cross)
	interactables.append({"kind": "hospital", "pos": Vector3(p.x, y, p.y - 7.0), "name": "Hospital", "interior": -1})


## v4-UI: extra vegetation — flowers, bushes, roadside grass clusters.
## Every placement passes is_clear_of_road() (never on a road, never
## across a road), skips buildings (placed_buildings), water, beach/sea,
## desert/snow and the mela street. MultiMesh = 3 draw calls total.
func _build_vegetation_extra() -> void:
	_add_veg_multimesh("Flowers", 800, 0.25, 0.5,
		[Color(0.9, 0.3, 0.4), Color(0.95, 0.8, 0.2), Color(0.6, 0.4, 0.95), Color(1.0, 0.6, 0.8)])
	_add_veg_multimesh("Bushes", 300, 0.6, 1.3,
		[Color(0.2, 0.5, 0.2), Color(0.25, 0.55, 0.25), Color(0.3, 0.45, 0.2)])
	_add_veg_multimesh("RoadsideGrass", 1200, 0.5, 1.1,
		[Color(0.3, 0.6, 0.25), Color(0.35, 0.65, 0.3), Color(0.25, 0.55, 0.22)])


func _add_veg_multimesh(mesh_name: String, count: int, min_s: float, max_s: float, colors: Array) -> void:
	var mesh: Mesh
	if mesh_name == "Bushes":
		var s := SphereMesh.new()
		s.radius = 0.6
		s.height = 1.0
		s.radial_segments = 8
		s.rings = 4
		mesh = s
	else:
		var c := CylinderMesh.new()
		c.top_radius = 0.0
		c.bottom_radius = 0.3
		c.height = 0.8
		c.radial_segments = 5
		mesh = c
	var mm := MultiMeshInstance3D.new()
	mm.name = mesh_name
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.mesh = mesh
	m.instance_count = count
	mm.multimesh = m
	add_child(mm)
	mm.material_override = _flat_material(Color(0.4, 0.6, 0.3), 0.95)
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 25:
		tries += 1
		var x := rng.randf_range(-1900.0, 1900.0)
		var z := rng.randf_range(-1900.0, 1900.0)
		if TerrainMath.is_in_sea(x, z) or TerrainMath.is_in_lake(x, z):
			continue
		if TerrainMath.is_in_beach(x, z) or TerrainMath.is_in_desert(x, z) or TerrainMath.is_in_snow(x, z):
			continue
		if TerrainMath.is_on_mela(x, z):
			continue
		# Roadside grass may hug the road (7–12 m band); flowers/bushes
		# must stay fully clear (9 m). Nothing ever goes ON a road.
		var clearance := 7.0 if mesh_name == "RoadsideGrass" else 9.0
		if not TerrainMath.is_clear_of_road(x, z, clearance):
			continue
		if mesh_name == "RoadsideGrass" and TerrainMath.road_clearance(x, z) > 14.0:
			continue # roadside only: keep the band near roads
		var near_building := false
		for bp in placed_buildings:
			if Vector2(x, z).distance_to(bp) < 12.0:
				near_building = true
				break
		if near_building:
			continue
		var y := TerrainMath.height_at(x, z)
		if y > 18.0 or y < -0.2:
			continue
		var s := rng.randf_range(min_s, max_s)
		var tr := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * rng.randf_range(0.8, 1.4), s)), Vector3(x, y + 0.3 * s, z))
		m.set_instance_transform(placed, tr)
		var col: Color = colors[rng.randi_range(0, colors.size() - 1)]
		var tint := rng.randf_range(0.85, 1.15)
		m.set_instance_color(placed, Color(col.r * tint, col.g * tint, col.b * tint))
		placed += 1
	if placed < count:
		m.instance_count = placed
	print("[World] %s placed: %d" % [mesh_name, placed])


## ================================================================ v5 =====
# New districts inside the existing 4 km map: South Town (second town),
# suburb houses, industrial zone. Every building passes the road-clearance
# check and gets a collision box + lit windows; nothing floats.
func _v5_building(p: Vector2, w: float, h: float, d: float, color: Color, sign_text: String = "") -> void:
	if not TerrainMath.is_clear_of_road(p.x, p.y, 10.0):
		return
	var y := TerrainMath.height_at(p.x, p.y)
	var body := StaticBody3D.new()
	body.position = Vector3(p.x, y + h * 0.5, p.y)
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(w, h, d)
	mi.mesh = box
	mi.material_override = _flat_material(color, 0.85)
	body.add_child(mi)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(w, h, d)
	col.shape = shape
	body.add_child(col)
	# Roof slab + lit windows.
	var roof := MeshInstance3D.new()
	var rbox := BoxMesh.new()
	rbox.size = Vector3(w + 0.6, 0.3, d + 0.6)
	roof.mesh = rbox
	roof.material_override = _flat_material(color.darkened(0.35), 0.9)
	roof.position = Vector3(0, h * 0.5 + 0.15, 0)
	body.add_child(roof)
	_add_lit_windows(body, w, h, d, int(p.x + p.y))
	add_child(body)
	placed_buildings.append(p)
	v5_district_buildings += 1
	if sign_text != "":
		var sign := Label3D.new()
		sign.text = sign_text
		sign.font_size = 96
		sign.pixel_size = 0.02
		sign.position = Vector3(p.x, y + h + 1.2, p.y + d * 0.5 + 0.3)
		sign.modulate = Color(1, 1, 1)
		sign.outline_size = 14
		add_child(sign)


func _build_v5_districts() -> void:
	# South Town: small-town grid around (1100,1100), clear of its roads.
	var town_defs: Array = [
		[Vector2(1020, 1010), 14.0, 9.0, 12.0, Color(0.75, 0.55, 0.4), "TOWN HALL"],
		[Vector2(1180, 1010), 16.0, 7.0, 11.0, Color(0.5, 0.6, 0.75), "MARKET"],
		[Vector2(1020, 1190), 12.0, 6.0, 10.0, Color(0.7, 0.65, 0.5), ""],
		[Vector2(1180, 1190), 12.0, 8.0, 10.0, Color(0.55, 0.7, 0.55), "HOTEL"],
		[Vector2(1100, 1010), 12.0, 5.0, 10.0, Color(0.8, 0.6, 0.55), ""],
		[Vector2(1100, 1190), 12.0, 6.0, 10.0, Color(0.6, 0.55, 0.7), ""],
	]
	for d in town_defs:
		_v5_building(d[0], d[1], d[2], d[3], d[4], d[5])
	# Suburb: detached houses with gardens around (-200,1100).
	var i := 0
	for hx in [-330.0, -260.0, -140.0, -70.0]:
		for hz in [990.0, 1060.0, 1150.0, 1220.0]:
			if (i % 3) == 2:
				i += 1
				continue # garden gaps: realistic spacing, not a wall of houses
			var p := Vector2(hx, hz)
			var house := GlbUtil.load_glb("res://assets/poly-pizza/houses/House.glb")
			if house and TerrainMath.is_clear_of_road(p.x, p.y, 10.0):
				house.position = Vector3(p.x, TerrainMath.height_at(p.x, p.y), p.y)
				house.rotation.y = rng.randf_range(0.0, TAU)
				add_child(house)
				GlbUtil.normalize_to_height(house, 6.0)
				placed_buildings.append(p)
				v5_district_buildings += 1
			i += 1
	# Industrial zone: warehouse + factory + silos around (1150,-1150).
	_v5_building(Vector2(1030, -1030), 30.0, 9.0, 18.0, Color(0.6, 0.6, 0.62), "WAREHOUSE")
	_v5_building(Vector2(1270, -1030), 24.0, 12.0, 16.0, Color(0.55, 0.5, 0.45), "FACTORY")
	_v5_building(Vector2(1030, -1270), 20.0, 8.0, 14.0, Color(0.5, 0.55, 0.6), "DEPOT")
	for sx in [1250.0, 1285.0]:
		var silo := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 3.0
		cyl.bottom_radius = 3.0
		cyl.height = 16.0
		silo.mesh = cyl
		silo.material_override = _flat_material(Color(0.8, 0.8, 0.82), 0.6)
		silo.position = Vector3(sx, TerrainMath.height_at(sx, -1270.0) + 8.0, -1270.0)
		add_child(silo)
		placed_buildings.append(Vector2(sx, -1270.0))
		v5_district_buildings += 1
	# Commercial strip: restaurant + supermarket near the city ring.
	_v5_building(Vector2(700, 620), 18.0, 7.0, 12.0, Color(0.85, 0.5, 0.3), "RESTAURANT")
	_v5_building(Vector2(620, 700), 22.0, 8.0, 14.0, Color(0.3, 0.55, 0.8), "SUPERMARKET")


func _build_v5_farm() -> void:
	var c := TerrainMath.FARM_CENTER
	# Crop fields: flat coloured plots with crop rows (small cones).
	var plot_cols: Array[Color] = [Color(0.35, 0.65, 0.2), Color(0.85, 0.75, 0.25), Color(0.5, 0.7, 0.25)]
	var pi := 0
	for off in [Vector2(-120, -90), Vector2(60, -90), Vector2(-120, 80), Vector2(60, 80)]:
		var o: Vector2 = off
		var p: Vector2 = c + o
		var plot := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(110.0, 0.3, 70.0)
		plot.mesh = pb
		plot.material_override = _flat_material(plot_cols[pi % 3], 1.0)
		plot.position = Vector3(p.x, TerrainMath.height_at(p.x, p.y) + 0.15, p.y)
		add_child(plot)
		pi += 1
	# Crop rows as one MultiMesh of small cones, clear of the farm roads.
	var mm := MultiMeshInstance3D.new()
	mm.name = "FarmCrops"
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.5
	cone.height = 1.1
	cone.radial_segments = 5
	m.mesh = cone
	m.instance_count = 400
	mm.multimesh = m
	add_child(mm)
	var placed := 0
	var tries := 0
	while placed < 400 and tries < 8000:
		tries += 1
		var x := rng.randf_range(c.x - 190.0, c.x + 190.0)
		var z := rng.randf_range(c.y - 160.0, c.y + 160.0)
		if not TerrainMath.is_in_farm(x, z):
			continue
		if not TerrainMath.is_clear_of_road(x, z, 9.0):
			continue
		var y := TerrainMath.height_at(x, z)
		var s := rng.randf_range(0.7, 1.3)
		m.set_instance_transform(placed, Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s, s)), Vector3(x, y + 0.5 * s, z)))
		m.set_instance_color(placed, plot_cols[placed % 3])
		placed += 1
	m.instance_count = placed
	# Farmhouse (real GLB) + red barn + fences.
	var fh := GlbUtil.load_glb("res://assets/poly-pizza/houses/House.glb")
	if fh:
		fh.position = Vector3(c.x - 40.0, TerrainMath.height_at(c.x - 40.0, c.y + 150.0), c.y + 150.0)
		add_child(fh)
		GlbUtil.normalize_to_height(fh, 6.5)
		placed_buildings.append(Vector2(c.x - 40.0, c.y + 150.0))
		v5_farm_props += 1
	var barn := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(12.0, 7.0, 9.0)
	barn.mesh = bb
	barn.material_override = _flat_material(Color(0.65, 0.15, 0.12), 0.9)
	barn.position = Vector3(c.x + 60.0, TerrainMath.height_at(c.x + 60.0, c.y + 150.0) + 3.5, c.y + 150.0)
	add_child(barn)
	placed_buildings.append(Vector2(c.x + 60.0, c.y + 150.0))
	v5_farm_props += 1
	# Fence ring around the farmhouse yard (thin posts + rails).
	var fence_mat := _flat_material(Color(0.5, 0.35, 0.2), 0.95)
	for k in range(10):
		var fx := c.x - 80.0 + float(k) * 8.0
		var post := MeshInstance3D.new()
		var pb2 := BoxMesh.new()
		pb2.size = Vector3(0.25, 1.2, 0.25)
		post.mesh = pb2
		post.material_override = fence_mat
		post.position = Vector3(fx, TerrainMath.height_at(fx, c.y + 120.0) + 0.6, c.y + 120.0)
		add_child(post)
	v5_farm_props += 1


func _build_v5_river() -> void:
	# River water: two rotated planes following the PEAK->LAKE polyline,
	# sitting in the carved channel (y just above the channel floor).
	var shader := load("res://shaders/water.gdshader") as Shader
	for seg in [[TerrainMath.RIVER_A, TerrainMath.RIVER_B], [TerrainMath.RIVER_B, TerrainMath.RIVER_C]]:
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var center := (a + b) * 0.5
		var length := a.distance_to(b)
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("deep_color", Color(0.02, 0.2, 0.3))
		mat.set_shader_parameter("shallow_color", Color(0.15, 0.5, 0.55))
		mat.set_shader_parameter("wave_speed", 1.2)
		mat.set_shader_parameter("wave_scale", 0.4)
		var water := MeshInstance3D.new()
		water.name = "RiverWater"
		var plane := PlaneMesh.new()
		plane.size = Vector2(24.0, length)
		plane.subdivide_width = 8
		plane.subdivide_depth = 24
		water.mesh = plane
		water.material_override = mat
		water.position = Vector3(center.x, -0.6, center.y)
		water.rotation.y = atan2(b.x - a.x, b.y - a.y)
		add_child(water)
	# Waterfall at the mountain foot: white translucent falling sheet + foam.
	var fall_mat := StandardMaterial3D.new()
	fall_mat.albedo_color = Color(0.9, 0.97, 1.0, 0.75)
	fall_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fall_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var fall := MeshInstance3D.new()
	var fbox := BoxMesh.new()
	fbox.size = Vector3(10.0, 22.0, 0.6)
	fall.mesh = fbox
	fall.material_override = fall_mat
	var fp := Vector2(520.0, -665.0)
	fall.position = Vector3(fp.x, TerrainMath.height_at(fp.x, fp.y) + 6.0, fp.y)
	fall.rotation.y = deg_to_rad(45.0)
	add_child(fall)
	var foam := MeshInstance3D.new()
	var fsph := SphereMesh.new()
	fsph.radius = 6.0
	fsph.height = 3.0
	foam.mesh = fsph
	foam.material_override = fall_mat
	foam.position = Vector3(fp.x, -0.4, fp.y)
	add_child(foam)


func _build_v5_nature() -> void:
	# Rocks/boulders: flattened spheres, MultiMesh, biome-tinted, never
	# on roads, never in water, never inside buildings.
	var mm := MultiMeshInstance3D.new()
	mm.name = "V5Rocks"
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	var sph := SphereMesh.new()
	sph.radius = 1.0
	sph.height = 2.0
	sph.radial_segments = 8
	sph.rings = 4
	m.mesh = sph
	m.instance_count = 260
	mm.multimesh = m
	add_child(mm)
	var placed := 0
	var tries := 0
	while placed < 260 and tries < 8000:
		tries += 1
		var x := rng.randf_range(-1900.0, 1900.0)
		var z := rng.randf_range(-1900.0, 1900.0)
		if TerrainMath.is_in_water(x, z) or TerrainMath.is_in_sea(x, z):
			continue
		if not TerrainMath.is_clear_of_road(x, z, 9.0):
			continue
		var y := TerrainMath.height_at(x, z)
		if y < -0.2:
			continue
		var s := rng.randf_range(0.6, 3.2)
		m.set_instance_transform(placed, Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * 0.7, s)), Vector3(x, y + 0.2 * s, z)))
		var g := rng.randf_range(0.35, 0.6)
		m.set_instance_color(placed, Color(g, g, g * 1.05))
		placed += 1
	m.instance_count = placed
	v5_rocks = placed
	# Mushrooms + stumps + fallen logs in jungle / valley / forest.
	_add_veg_multimesh("V5Mushrooms", 120, 0.3, 0.7, [Color(0.9, 0.25, 0.2), Color(0.95, 0.85, 0.3)])
	_add_veg_multimesh("V5TallGrass", 900, 0.7, 1.6, [Color(0.3, 0.6, 0.22), Color(0.4, 0.68, 0.28)])
	_add_veg_multimesh("V5Ferns", 300, 0.5, 1.0, [Color(0.15, 0.5, 0.25), Color(0.2, 0.55, 0.3)])
	# Extra tree species via the existing merged-GLB pipeline: dead trees
	# in the valley, fall trees in the jungle, stumps near spawn.
	for d in [
		["res://assets/poly-pizza/trees/Dead_tree.glb", Vector3(-1650, 0, -1550), 5.0],
		["res://assets/poly-pizza/trees/Dead_tree.glb", Vector3(-1560, 0, -1640), 4.0],
		["res://assets/poly-pizza/trees/Fall_Tree_V1.glb", Vector3(-600, 0, -600), 5.0],
		["res://assets/poly-pizza/trees/Tree_Stump.glb", Vector3(-1580, 0, -1560), 1.4],
	]:
		var inst := GlbUtil.load_glb(String(d[0]))
		if inst:
			var p: Vector3 = d[1]
			inst.position = Vector3(p.x, TerrainMath.height_at(p.x, p.z), p.z)
			inst.rotation.y = rng.randf_range(0.0, TAU)
			add_child(inst)
			GlbUtil.normalize_to_height(inst, float(d[2]))
			placed_trees.append(Vector2(p.x, p.z))


func _build_v5_road_props() -> void:
	# Roundabout at the city centre intersection (400,400): flat disc +
	# centre island with a palm, clear of the crossing roads' centrelines
	# by construction (it IS the intersection).
	var disc := MeshInstance3D.new()
	var dcyl := CylinderMesh.new()
	dcyl.top_radius = 16.0
	dcyl.bottom_radius = 16.0
	dcyl.height = 0.2
	disc.mesh = dcyl
	disc.material_override = _pbr_material("polyhaven_asphalt_01", "asphalt_01")
	var cy := TerrainMath.height_at(400.0, 400.0) + 0.1
	disc.position = Vector3(400, cy, 400)
	add_child(disc)
	var island := MeshInstance3D.new()
	var icyl := CylinderMesh.new()
	icyl.top_radius = 5.0
	icyl.bottom_radius = 5.0
	icyl.height = 0.6
	island.mesh = icyl
	island.material_override = _flat_material(Color(0.25, 0.55, 0.25), 1.0)
	island.position = Vector3(400, cy + 0.3, 400)
	add_child(island)
	var palm := GlbUtil.load_glb("res://assets/poly-pizza/trees/Palm_Trees.glb")
	if palm:
		palm.position = Vector3(400, cy + 0.3, 400)
		add_child(palm)
		GlbUtil.normalize_to_height(palm, 6.0)
	# Highway direction signs (green boards + posts) on the ring road.
	for s in [
		["South Town  ->", Vector3(1480, 0, 1080), 90.0],
		["Beach  ->", Vector3(1480, 0, -200), 90.0],
		["City Center  ^", Vector3(20, 0, -1480), 0.0],
	]:
		var p: Vector3 = s[1]
		var py := TerrainMath.height_at(p.x, p.z)
		var post := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(0.3, 5.0, 0.3)
		post.mesh = pb
		post.material_override = _flat_material(Color(0.3, 0.3, 0.3), 0.6)
		post.position = Vector3(p.x, py + 2.5, p.z)
		add_child(post)
		var board := Label3D.new()
		board.text = String(s[0])
		board.font_size = 96
		board.pixel_size = 0.035
		board.position = Vector3(p.x, py + 5.4, p.z)
		board.modulate = Color(0.1, 0.5, 0.2)
		board.outline_size = 10
		board.rotation.y = deg_to_rad(float(s[2]))
		add_child(board)
	# Bank parking lot: dark strip + white bay lines beside the bank.
	var lot := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(30.0, 0.12, 12.0)
	lot.mesh = lb
	lot.material_override = _flat_material(Color(0.22, 0.22, 0.24), 0.95)
	lot.position = Vector3(400, TerrainMath.height_at(400.0, -205.0) + 0.06, -205.0)
	add_child(lot)
	var white := _flat_material(Color(0.95, 0.95, 0.95), 0.8)
	for k in range(6):
		var line := MeshInstance3D.new()
		var lnb := BoxMesh.new()
		lnb.size = Vector3(0.25, 0.14, 10.0)
		line.mesh = lnb
		line.material_override = white
		line.position = Vector3(388.0 + float(k) * 5.0, TerrainMath.height_at(400.0, -205.0) + 0.08, -205.0)
		add_child(line)
	# Rain puddles (hidden until rain): reflective discs on city roads.
	var puddle_mat := StandardMaterial3D.new()
	puddle_mat.albedo_color = Color(0.35, 0.5, 0.65, 0.7)
	puddle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puddle_mat.metallic = 0.8
	puddle_mat.roughness = 0.1
	for pp in [Vector2(400, 380), Vector2(420, 420), Vector2(250, 400), Vector2(550, 400)]:
		var pud := MeshInstance3D.new()
		var pcyl := CylinderMesh.new()
		pcyl.top_radius = 3.0
		pcyl.bottom_radius = 3.0
		pcyl.height = 0.05
		pud.mesh = pcyl
		pud.material_override = puddle_mat
		pud.position = Vector3(pp.x, TerrainMath.height_at(pp.x, pp.y) + 0.16, pp.y)
		pud.visible = false
		add_child(pud)
		v5_puddles.append(pud)


func set_puddles(on: bool) -> void:
	for p in v5_puddles:
		p.visible = on


func _build_v5_bank_upgrade() -> void:
	# Exterior: glass canopy over the bank entrance + security cameras +
	# a second ATM at the bank door (bank is at (400,-185)).
	var by := TerrainMath.height_at(400.0, -185.0)
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.5, 0.75, 0.95, 0.45)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.metallic = 0.7
	glass_mat.roughness = 0.1
	var canopy := MeshInstance3D.new()
	var cb := BoxMesh.new()
	cb.size = Vector3(12.0, 0.3, 4.0)
	canopy.mesh = cb
	canopy.material_override = glass_mat
	canopy.position = Vector3(400, by + 5.2, -178.0)
	add_child(canopy)
	for cx in [392.0, 408.0]:
		var cam := MeshInstance3D.new()
		var cb2 := BoxMesh.new()
		cb2.size = Vector3(0.5, 0.3, 0.8)
		cam.mesh = cb2
		cam.material_override = _flat_material(Color(0.15, 0.15, 0.15), 0.5)
		cam.position = Vector3(cx, by + 6.2, -179.0)
		add_child(cam)
	# Interior upgrade: find the BANK interior (index 2) and add a vault
	# room, glass partition, extra counters, waiting chairs, a guard desk
	# and a security camera. Interiors sit at y=-40.
	var room := get_node_or_null("Interior2") as Node3D
	if room:
		var vault := MeshInstance3D.new()
		vault.name = "Vault"
		var vb := BoxMesh.new()
		vb.size = Vector3(3.0, 3.0, 0.4)
		vault.mesh = vb
		vault.material_override = _flat_material(Color(0.4, 0.42, 0.45), 0.4)
		vault.position = Vector3(-4.5, 1.5, -4.6)
		room.add_child(vault)
		var vdoor := Label3D.new()
		vdoor.text = "VAULT"
		vdoor.font_size = 64
		vdoor.pixel_size = 0.012
		vdoor.position = Vector3(-4.5, 2.0, -4.3)
		vdoor.modulate = Color(1, 0.85, 0.3)
		room.add_child(vdoor)
		var partition := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(8.0, 2.2, 0.15)
		partition.mesh = pb
		partition.material_override = glass_mat
		partition.position = Vector3(0, 1.4, -1.0)
		room.add_child(partition)
		var counter := MeshInstance3D.new()
		var ctb := BoxMesh.new()
		ctb.size = Vector3(6.0, 1.1, 1.0)
		counter.mesh = ctb
		counter.material_override = _flat_material(Color(0.25, 0.25, 0.3), 0.6)
		counter.position = Vector3(0, 0.55, -1.8)
		room.add_child(counter)
		for cx2 in [-3.5, -2.3, 3.0]:
			var chair := MeshInstance3D.new()
			var chb := BoxMesh.new()
			chb.size = Vector3(0.6, 0.9, 0.6)
			chair.mesh = chb
			chair.material_override = _flat_material(Color(0.15, 0.35, 0.6), 0.8)
			chair.position = Vector3(cx2, 0.45, 3.0)
			room.add_child(chair)
		var screen := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.9, 0.6, 0.08)
		screen.mesh = sb
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.2, 0.6, 1.0)
		sm.emission_enabled = true
		sm.emission = Color(0.2, 0.6, 1.0)
		sm.emission_energy_multiplier = 1.5
		screen.material_override = sm
		screen.position = Vector3(1.5, 1.5, -1.7)
		room.add_child(screen)
		v5_bank_upgraded = true


func _build_v5_mountains() -> void:
	# Rocky cliffs on the main peak + snow caps on both high peaks.
	var rock_mat := _flat_material(Color(0.45, 0.42, 0.4), 1.0)
	for pv in [Vector2(650, -650), Vector2(-1400, 1400), Vector2(1500, 1500)]:
		var p: Vector2 = pv
		for k in range(6):
			var a := rng.randf_range(0.0, TAU)
			var r := rng.randf_range(40.0, 130.0)
			var x := p.x + cos(a) * r
			var z := p.y + sin(a) * r
			var cliff := MeshInstance3D.new()
			var cb := BoxMesh.new()
			cb.size = Vector3(rng.randf_range(6.0, 14.0), rng.randf_range(8.0, 20.0), rng.randf_range(6.0, 12.0))
			cliff.mesh = cb
			cliff.material_override = rock_mat
			cliff.position = Vector3(x, TerrainMath.height_at(x, z) + 4.0, z)
			cliff.rotation.y = rng.randf_range(0.0, TAU)
			add_child(cliff)
	var snow_mat := _flat_material(Color(0.95, 0.96, 1.0), 0.9)
	for pv2 in [Vector2(650, -650), Vector2(1500, 1500)]:
		var p: Vector2 = pv2
		var cap := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 42.0
		cone.height = 10.0
		cap.mesh = cone
		cap.material_override = snow_mat
		cap.position = Vector3(p.x, TerrainMath.height_at(p.x, p.y) + 8.0, p.y)
		add_child(cap)

# v4 audit: how many recorded tree/building placements sit on a road.
## v7: count buildings whose base sits below the highest terrain point
## under their footprint (i.e. sunk into the ground at some corner).
func building_sink_violations() -> int:
	var bad := 0
	for p in placed_buildings:
		var key := "%s,%s" % [str(p.x), str(p.y)]
		if not placed_building_bases.has(key):
			continue # only GLB/filler buildings are tracked
		var base_y: float = placed_building_bases[key]
		var top := TerrainMath.height_at(p.x, p.y)
		for cx in [-6.0, 6.0]:
			for cz in [-6.0, 6.0]:
				top = maxf(top, TerrainMath.height_at(p.x + cx, p.y + cz))
		if base_y < top - 0.6:
			bad += 1
	return bad


func road_violations() -> int:
	var bad := 0
	for p in placed_buildings:
		if not TerrainMath.is_clear_of_road(p.x, p.y, 6.5):
			bad += 1
	for p in placed_trees:
		if not TerrainMath.is_clear_of_road(p.x, p.y, 6.5):
			bad += 1
	return bad


func set_heli_alert(on: bool) -> void:
	heli_alert = on


func _process(delta: float) -> void:
	# v4: ferris wheel turns slowly; cabins stay upright; lights glow at night.
	if ferris_wheel:
		_ferris_angle += delta * 0.12
		ferris_wheel.rotation.z = -_ferris_angle
		for child in ferris_wheel.get_children():
			if String(child.name).begins_with("Cabin"):
				child.rotation.z = _ferris_angle
		var night := Game.night_factor
		for m in ferris_lights:
			m.emission_energy_multiplier = 0.2 + night * 2.5
	# Helicopter circles the city; rotor spins (faster + lower when wanted).
	if heli:
		_heli_angle += delta * (0.22 if heli_alert else 0.08)
		var h_alt := 95.0 if heli_alert else 135.0
		heli.position = Vector3(
			TerrainMath.CITY_CENTER.x + cos(_heli_angle) * 260.0,
			h_alt + sin(_heli_angle * 2.0) * 8.0,
			TerrainMath.CITY_CENTER.y + sin(_heli_angle) * 260.0)
		heli.rotation.y = -_heli_angle
		var rotor := heli.get_node_or_null("Rotor") as Node3D
		if rotor:
			rotor.rotation.y += delta * 18.0
	# v11: feed the player position to the grass shader every frame so
	# blades bow away from the player within ~3 m (see GrassSystem).
	if grass_system != null:
		if _grass_player == null:
			_grass_player = get_tree().current_scene.get_node_or_null("Player") as Node3D
		if _grass_player != null:
			grass_system.update_player_position(_grass_player.global_position)


func set_wet_roads(wet: bool) -> void:
	# Rain: roads get darker + shinier (fake wet reflection).
	for m in road_mats:
		m.roughness = 0.25 if wet else 0.9
		m.albedo_color = Color(0.75, 0.75, 0.78) if wet else Color(1, 1, 1)
# ---------------------------------------------------------------- water
func _build_water() -> void:
	var shader := load("res://shaders/water.gdshader") as Shader
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("deep_color", Color(0.02, 0.16, 0.28))
	mat.set_shader_parameter("shallow_color", Color(0.1, 0.45, 0.55))
	mat.set_shader_parameter("wave_speed", 0.9)
	mat.set_shader_parameter("wave_scale", 0.35)
	var water := MeshInstance3D.new()
	water.name = "LakeWater"
	var plane := PlaneMesh.new()
	plane.size = Vector2(430.0, 430.0)
	plane.subdivide_width = 48
	plane.subdivide_depth = 48
	water.mesh = plane
	water.material_override = mat
	water.position = Vector3(TerrainMath.LAKE_CENTER.x, TerrainMath.WATER_LEVEL, TerrainMath.LAKE_CENTER.y)
	add_child(water)
	# v4 sea: big animated plane on the east edge + white foam strip
	# where the waves meet the sand.
	var sea_mat := ShaderMaterial.new()
	sea_mat.shader = shader
	sea_mat.set_shader_parameter("deep_color", Color(0.01, 0.2, 0.38))
	sea_mat.set_shader_parameter("shallow_color", Color(0.1, 0.55, 0.65))
	sea_mat.set_shader_parameter("wave_speed", 1.4)
	sea_mat.set_shader_parameter("wave_scale", 0.6)
	var sea := MeshInstance3D.new()
	sea.name = "SeaWater"
	var splane := PlaneMesh.new()
	# v10: widened 560 -> 1700 m and re-centred (1900,0) -> (2400,0) so
	# the sea covers the island (x 2117..3083). Foam strip stays put.
	splane.size = Vector2(1700.0, 4000.0)
	splane.subdivide_width = 48
	splane.subdivide_depth = 96
	sea.mesh = splane
	sea.material_override = sea_mat
	sea.position = Vector3(2400.0, TerrainMath.WATER_LEVEL, 0.0)
	add_child(sea)
	var foam_mat := StandardMaterial3D.new()
	foam_mat.albedo_color = Color(1, 1, 1, 0.55)
	foam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var foam := MeshInstance3D.new()
	var fplane := PlaneMesh.new()
	fplane.size = Vector2(26.0, 4000.0)
	foam.mesh = fplane
	foam.material_override = foam_mat
	foam.position = Vector3(1772.0, TerrainMath.WATER_LEVEL + 0.12, 0.0)
	foam.name = "BeachFoam"
	add_child(foam)


# ------------------------------------------------------------------ v7: Poly Pizza assets
# Scans assets/poly_pizza_v7/<category>/*.glb (downloaded by the v7
# download run) and places each category where it belongs. Missing or
# empty categories are skipped, so a partial download still builds.
# v7_models_placed counts DISTINCT model files placed at least once.
var _v7_placed_files: Dictionary = {}


func _v7_glb_files(category: String) -> Array[String]:
	var dir_path := "res://assets/poly_pizza_v7/" + category
	var files: Array[String] = []
	var d := DirAccess.open(dir_path)
	if d == null:
		return files
	d.list_dir_begin()
	var f := d.get_next()
	while f != "":
		if f.ends_with(".glb"):
			files.append(dir_path + "/" + f)
		f = d.get_next()
	return files


func _v7_spot_in(zone: String, rng: RandomNumberGenerator) -> Vector2:
	for _try in range(80):
		var x := rng.randf_range(-1900.0, 1900.0)
		var z := rng.randf_range(-1900.0, 1900.0)
		var ok := false
		match zone:
			"jungle": ok = TerrainMath.is_in_jungle(x, z)
			"park": ok = Vector2(x, z).distance_to(Vector2(700, 700)) < 45.0
			"city": ok = TerrainMath.is_in_city(x, z)
			"village": ok = TerrainMath.is_in_village(x, z)
			"suburb": ok = TerrainMath.is_in_suburb(x, z)
			"town2": ok = TerrainMath.is_in_town2(x, z)
			"farm": ok = TerrainMath.is_in_farm(x, z)
			"beach": ok = TerrainMath.is_in_beach(x, z)
			"lake": ok = TerrainMath.is_in_lake(x, z)
			"sea": ok = TerrainMath.is_in_sea(x, z)
			"wilderness": ok = TerrainMath.is_in_wilderness(x, z)
			"market": ok = Vector2(x, z).distance_to(Vector2(1135, 1135)) < 60.0
			"valley": ok = TerrainMath.is_in_valley(x, z)
			"anywhere": ok = true
		if ok:
			return Vector2(x, z)
	return Vector2(700, 700)


func _v7_place(path: String, spot: Vector2, target_h: float, yaw_deg: float, clearance: float, collision: bool) -> bool:
	if not TerrainMath.is_clear_of_road(spot.x, spot.y, clearance):
		return false
	var inst := GlbUtil.load_glb(path)
	if inst == null:
		return false
	var holder := Node3D.new()
	holder.name = "V7_" + path.get_file().get_basename()
	holder.position = Vector3(spot.x, _ground_height(spot.x, spot.y, 2.0, 2.0), spot.y)
	holder.rotation.y = deg_to_rad(yaw_deg)
	holder.add_child(inst)
	GlbUtil.normalize_to_height(inst, target_h)
	add_child(holder)
	if collision:
		var box := GlbUtil.measure_aabb_collect(inst)
		var body := StaticBody3D.new()
		body.position = holder.position
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(maxf(box.size.x, 1.0), maxf(box.size.y, 1.0), maxf(box.size.z, 1.0))
		col.shape = shape
		col.position = Vector3(box.position.x + box.size.x * 0.5, box.position.y + box.size.y * 0.5, box.position.z + box.size.z * 0.5).rotated(Vector3.UP, holder.rotation.y)
		body.add_child(col)
		add_child(body)
	if not _v7_placed_files.has(path):
		_v7_placed_files[path] = true
		v7_models_placed += 1
	return true


func _build_v7_assets() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	# Trees: reuse the same few models in many places (jungle/park/wild).
	var tree_files: Array[String] = []
	for cat in ["tree", "pine", "palm"]:
		tree_files.append_array(_v7_glb_files(cat))
	var tree_zones: Array[String] = ["jungle", "jungle", "jungle", "park", "wilderness", "wilderness"]
	for i in range(mini(60, tree_files.size() * 6)):
		if tree_files.is_empty():
			break
		var path: String = tree_files[i % tree_files.size()]
		var spot := _v7_spot_in(tree_zones[i % tree_zones.size()], rng)
		_v7_place(path, spot, rng.randf_range(6.0, 14.0), rng.randf_range(0.0, 360.0), 7.0, false)
	# Houses/buildings: residential + city, footprint ground height.
	var house_files: Array[String] = []
	for cat in ["house", "building"]:
		house_files.append_array(_v7_glb_files(cat))
	for i in range(mini(18, house_files.size() * 2)):
		if house_files.is_empty():
			break
		var path: String = house_files[i % house_files.size()]
		var zone: String = ["village", "suburb", "town2", "city"][i % 4]
		var spot := _v7_spot_in(zone, rng)
		if _place_glb_building(path, Vector3(spot.x, 0, spot.y), rng.randf_range(6.0, 16.0), rng.randf_range(0.0, 360.0)) != null:
			if not _v7_placed_files.has(path):
				_v7_placed_files[path] = true
				v7_models_placed += 1
	# Commercial: shop/bank/hospital/police in the city.
	for cat in ["shop", "bank", "hospital", "police"]:
		for path in _v7_glb_files(cat):
			var spot := _v7_spot_in("city", rng)
			if _place_glb_building(path, Vector3(spot.x, 0, spot.y), 8.0, rng.randf_range(0.0, 360.0)) != null:
				_v7_placed_files[path] = true
				v7_models_placed += 1
	# Small vegetation: grass/flower/bush/rock in fields and wild areas.
	var veg_files: Array[String] = []
	for cat in ["grass", "flower", "bush", "rock"]:
		veg_files.append_array(_v7_glb_files(cat))
	for i in range(mini(40, veg_files.size() * 4)):
		if veg_files.is_empty():
			break
		var path: String = veg_files[i % veg_files.size()]
		var spot := _v7_spot_in(["farm", "wilderness", "valley"][i % 3], rng)
		_v7_place(path, spot, rng.randf_range(0.5, 2.5), rng.randf_range(0.0, 360.0), 7.0, false)
	# Park/beach props: bench, lamp, sign, table, chair, umbrella.
	var prop_files: Array[String] = []
	for cat in ["bench", "lamp", "sign", "table", "chair", "umbrella"]:
		prop_files.append_array(_v7_glb_files(cat))
	for i in range(mini(18, prop_files.size() * 2)):
		if prop_files.is_empty():
			break
		var path: String = prop_files[i % prop_files.size()]
		var spot := _v7_spot_in(["park", "beach", "market"][i % 3], rng)
		_v7_place(path, spot, rng.randf_range(1.0, 3.0), rng.randf_range(0.0, 360.0), 7.0, false)
	# Bicycles/motorcycles parked near the park and roadsides.
	var bike_files: Array[String] = []
	for cat in ["bicycle", "motorcycle"]:
		bike_files.append_array(_v7_glb_files(cat))
	for i in range(mini(8, bike_files.size() * 2)):
		if bike_files.is_empty():
			break
		var path: String = bike_files[i % bike_files.size()]
		var spot := _v7_spot_in(["park", "city"][i % 2], rng)
		_v7_place(path, spot, 1.2, rng.randf_range(0.0, 360.0), 7.0, false)
	# Bins at roadsides (visual; the physics trash is in v7_physics.gd).
	for path in _v7_glb_files("bin"):
		var spot := _v7_spot_in("city", rng)
		_v7_place(path, spot, 1.2, rng.randf_range(0.0, 360.0), 7.5, false)
	for path in _v7_glb_files("trash"):
		var spot := _v7_spot_in("city", rng)
		_v7_place(path, spot, 0.8, rng.randf_range(0.0, 360.0), 7.5, false)
	# Boats on the lake and the sea.
	var boat_files: Array[String] = _v7_glb_files("boat")
	for i in range(mini(4, boat_files.size())):
		var spot := _v7_spot_in(["lake", "sea"][i % 2], rng)
		_v7_place(boat_files[i], spot, 2.5, rng.randf_range(0.0, 360.0), 7.0, false)
	# People/animals as static figures (park, market, village).
	var figure_files: Array[String] = []
	for cat in ["character", "person", "animal", "dog", "cat", "deer"]:
		figure_files.append_array(_v7_glb_files(cat))
	for i in range(mini(12, figure_files.size())):
		var spot := _v7_spot_in(["park", "market", "village"][i % 3], rng)
		_v7_place(figure_files[i], spot, 1.7, rng.randf_range(0.0, 360.0), 7.0, false)
	# Parked vehicles (static props) near city roads.
	var vehicle_files: Array[String] = []
	for cat in ["car", "truck", "bus"]:
		vehicle_files.append_array(_v7_glb_files(cat))
	for i in range(mini(8, vehicle_files.size())):
		var spot := _v7_spot_in("city", rng)
		_v7_place(vehicle_files[i], spot, 2.0, rng.randf_range(0.0, 360.0), 7.0, true)
	# Farm vehicles: tractors in the fields.
	var tractor_files: Array[String] = _v7_glb_files("tractor")
	for i in range(mini(3, tractor_files.size())):
		var spot := _v7_spot_in("farm", rng)
		_v7_place(tractor_files[i], spot, 3.0, rng.randf_range(0.0, 360.0), 7.0, true)
	# Construction crane near the industrial zone (static prop).
	var crane_files: Array[String] = _v7_glb_files("crane")
	for i in range(mini(2, crane_files.size())):
		var spot := _v7_spot_in("anywhere", rng)
		_v7_place(crane_files[i], spot, 12.0, rng.randf_range(0.0, 360.0), 9.0, false)
	# Fountain in the park, lifeguard + surfboards on the beach.
	for path in _v7_glb_files("fountain"):
		_v7_place(path, _v7_spot_in("park", rng), 3.0, 0.0, 7.0, false)
	for path in _v7_glb_files("lifeguard"):
		_v7_place(path, _v7_spot_in("beach", rng), 3.5, rng.randf_range(0.0, 360.0), 7.0, false)
	for path in _v7_glb_files("surfboard"):
		_v7_place(path, _v7_spot_in("beach", rng), 2.0, rng.randf_range(0.0, 360.0), 7.0, false)
	# Market/park extras: food, fruit, apple, mango, fence, bridge, market.
	var extra_files: Array[String] = []
	for cat in ["food", "fruit", "apple", "mango", "fence", "bridge", "market"]:
		extra_files.append_array(_v7_glb_files(cat))
	for i in range(mini(12, extra_files.size() * 2)):
		if extra_files.is_empty():
			break
		var path: String = extra_files[i % extra_files.size()]
		var spot := _v7_spot_in(["market", "park", "farm"][i % 3], rng)
		_v7_place(path, spot, rng.randf_range(0.8, 3.0), rng.randf_range(0.0, 360.0), 7.0, false)
	print("[V7] assets placed: %d distinct Poly Pizza models" % v7_models_placed)


# ---------------------------------------------------------------- v8 (Stream B)
func _v8_glb_files(category: String) -> Array[String]:
	var dir_path := "res://assets/poly_pizza_v8/" + category
	var files: Array[String] = []
	var d := DirAccess.open(dir_path)
	if d == null:
		return files
	d.list_dir_begin()
	var f := d.get_next()
	while f != "":
		if f.ends_with(".glb"):
			files.append(dir_path + "/" + f)
		f = d.get_next()
	return files


func _v8_spot_in(zone: String, rng: RandomNumberGenerator) -> Vector2:
	# Riverbank spots: beside the river polyline, never in the channel.
	if zone == "river":
		var a: Vector2 = TerrainMath.RIVER_A
		var b: Vector2 = TerrainMath.RIVER_B
		if rng.randf() < 0.5:
			a = TerrainMath.RIVER_B
			b = TerrainMath.RIVER_C
		var c := a.lerp(b, rng.randf())
		var dir := (b - a).normalized()
		var perp := Vector2(-dir.y, dir.x)
		var off := rng.randf_range(12.0, 22.0) * (1.0 if rng.randf() < 0.5 else -1.0)
		return c + perp * off
	# Direct disc sampling per zone (rejection sampling over the whole map
	# misses small zones and falls back to the park — a mountain must never
	# land on the park lawn).
	var center := Vector2(700, 700)
	var radius := 45.0
	match zone:
		"jungle": center = TerrainMath.JUNGLE_CENTER; radius = TerrainMath.JUNGLE_RADIUS - 30.0
		"city": center = TerrainMath.CITY_CENTER; radius = TerrainMath.CITY_RADIUS - 20.0
		"village": center = TerrainMath.VILLAGE_CENTER; radius = TerrainMath.VILLAGE_RADIUS - 15.0
		"suburb": center = TerrainMath.SUBURB_CENTER; radius = TerrainMath.SUBURB_RADIUS - 15.0
		"town2": center = TerrainMath.TOWN2_CENTER; radius = TerrainMath.TOWN2_RADIUS - 15.0
		"farm": center = TerrainMath.FARM_CENTER; radius = TerrainMath.FARM_RADIUS - 30.0
		"beach": center = TerrainMath.BEACH_CENTER; radius = TerrainMath.BEACH_RADIUS - 30.0
		"lake": center = TerrainMath.LAKE_CENTER; radius = TerrainMath.LAKE_RADIUS - 20.0
		"valley": center = TerrainMath.VALLEY_CENTER; radius = TerrainMath.VALLEY_RADIUS - 15.0
		"industrial": center = TerrainMath.INDUSTRIAL_CENTER; radius = TerrainMath.INDUSTRIAL_RADIUS - 15.0
		"snow": center = TerrainMath.SNOW_CENTER; radius = TerrainMath.SNOW_RADIUS - 20.0
		"peak": center = Vector2(650, -650); radius = 120.0
		"park": center = Vector2(700, 700); radius = 45.0
		"market": center = Vector2(1135, 1135); radius = 60.0
		"sea":
			return Vector2(rng.randf_range(1800.0, 1950.0), rng.randf_range(-1900.0, 1900.0))
		"anywhere":
			return Vector2(rng.randf_range(-1900.0, 1900.0), rng.randf_range(-1900.0, 1900.0))
		"wilderness":
			for _try in range(200):
				var wx := rng.randf_range(-1900.0, 1900.0)
				var wz := rng.randf_range(-1900.0, 1900.0)
				if TerrainMath.is_in_wilderness(wx, wz):
					return Vector2(wx, wz)
			return Vector2(700, 700)
	var ang := rng.randf_range(0.0, TAU)
	var rr := sqrt(rng.randf()) * radius
	return Vector2(center.x + cos(ang) * rr, center.y + sin(ang) * rr)


## v8 individual placement (trees / props / rocks / logs): road + water
## clearance, terrain-height footing, optional box collision. Fallen logs
## are scaled by length, not height, so they stay lying down.
func _v8_place(path: String, spot: Vector2, target_h: float, yaw_deg: float, clearance: float, collision: bool, by_length: bool = false) -> bool:
	if not TerrainMath.is_clear_of_road(spot.x, spot.y, clearance):
		return false
	if TerrainMath.is_in_water(spot.x, spot.y):
		return false
	var inst := GlbUtil.load_glb(path)
	if inst == null:
		return false
	var holder := Node3D.new()
	holder.name = "V8_" + path.get_file().get_basename()
	holder.position = Vector3(spot.x, _ground_height(spot.x, spot.y, 2.0, 2.0), spot.y)
	holder.rotation.y = deg_to_rad(yaw_deg)
	holder.add_child(inst)
	if by_length:
		GlbUtil.normalize_to_length(inst, target_h)
	else:
		GlbUtil.normalize_to_height(inst, target_h)
	add_child(holder)
	if collision:
		var box := GlbUtil.measure_aabb_collect(inst)
		var body := StaticBody3D.new()
		body.position = holder.position
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(maxf(box.size.x, 1.0), maxf(box.size.y, 1.0), maxf(box.size.z, 1.0))
		col.shape = shape
		col.position = Vector3(box.position.x + box.size.x * 0.5, box.position.y + box.size.y * 0.5, box.position.z + box.size.z * 0.5).rotated(Vector3.UP, holder.rotation.y)
		body.add_child(col)
		add_child(body)
	placed_trees.append(spot)
	_v8_tree_spots.append(spot)
	if not _v8_placed_files.has(path):
		_v8_placed_files[path] = true
		v8_models_placed += 1
	return true


## v8 building placement: reuses _place_glb_building (road check, terrain
## height footing, collision) and records the v8 counters.
func _v8_place_building(path: String, spot: Vector2, target_h: float, yaw_deg: float) -> bool:
	var holder := _place_glb_building(path, Vector3(spot.x, 0, spot.y), target_h, yaw_deg)
	if holder == null:
		return false
	if not _v8_placed_files.has(path):
		_v8_placed_files[path] = true
		v8_models_placed += 1
	v8_buildings_placed += 1
	_v8_building_spots.append(spot)
	return true


## v11: Kenney CC0 models (see ASSETS-V11.md). Same road/water clearance
## + terrain-height footing as v8, but recorded in the v11 counters.
## Kenney GLBs share a palette texture (Textures/colormap.png) that
## lives next to each kit's models — buildings were split into
## suburban/ (City Kit Suburban palette) and commercial/ (City Kit
## Commercial palette) folders so each kit keeps its own colors.
func _v11_place(path: String, spot: Vector2, target_h: float, yaw_deg: float, clearance: float) -> bool:
	if not TerrainMath.is_clear_of_road(spot.x, spot.y, clearance):
		return false
	if TerrainMath.is_in_water(spot.x, spot.y):
		return false
	var inst := GlbUtil.load_glb(path)
	if inst == null:
		return false
	var holder := Node3D.new()
	holder.name = "V11_" + path.get_file().get_basename()
	holder.position = Vector3(spot.x, _ground_height(spot.x, spot.y, 2.0, 2.0), spot.y)
	holder.rotation.y = deg_to_rad(yaw_deg)
	holder.add_child(inst)
	GlbUtil.normalize_to_height(inst, target_h)
	add_child(holder)
	placed_trees.append(spot)
	if not _v11_placed_files.has(path):
		_v11_placed_files[path] = true
		v11_models_placed += 1
	return true


func _v11_place_building(path: String, spot: Vector2, target_h: float, yaw_deg: float) -> bool:
	var holder := _place_glb_building(path, Vector3(spot.x, 0, spot.y), target_h, yaw_deg)
	if holder == null:
		return false
	if not _v11_placed_files.has(path):
		_v11_placed_files[path] = true
		v11_models_placed += 1
	return true


func _build_v11_assets() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1111
	# Trees: 16 Kenney species, 4 spots each — jungle (dense, video-2
	# look), park, wilderness. Target heights match the species.
	var tree_defs: Array = [
		["trees/oak.glb", 7.0], ["trees/oak_dark.glb", 7.0],
		["trees/broadleaf_detailed.glb", 8.0], ["trees/cone.glb", 9.0],
		["trees/palm.glb", 8.0], ["trees/palm_bend.glb", 8.0],
		["trees/palm_detailed_tall.glb", 10.0], ["trees/palm_detailed_short.glb", 6.0],
		["trees/pine_tall_a_detailed.glb", 11.0], ["trees/pine_tall_c_detailed.glb", 10.0],
		["trees/pine_default_a.glb", 9.0], ["trees/pine_round_a.glb", 7.0],
		["trees/pine_ground_a.glb", 5.0], ["trees/thin.glb", 9.0],
		["trees/plateau.glb", 6.0], ["trees/blocks_fall.glb", 4.0],
	]
	var tree_zones: Array[String] = ["jungle", "jungle", "park", "wilderness"]
	for i in range(tree_defs.size()):
		var tpath := "res://assets/v11/" + String(tree_defs[i][0])
		var th: float = tree_defs[i][1]
		for k in range(4):
			var spot := _v8_spot_in(tree_zones[(i + k) % tree_zones.size()], rng)
			_v11_place(tpath, spot, th * rng.randf_range(0.85, 1.25), rng.randf_range(0.0, 360.0), 7.0)
	# Buildings: suburban houses in suburb/village/town2, commercial +
	# skyscraper in the city, low-detail blocks in the industrial zone.
	for b in [["buildings/suburban/house_a.glb", "suburb", 9.0], ["buildings/suburban/house_b.glb", "village", 9.0], ["buildings/suburban/house_t.glb", "town2", 10.0]]:
		for k in range(3):
			_v11_place_building("res://assets/v11/" + String(b[0]), _v8_spot_in(String(b[1]), rng), float(b[2]), rng.randf_range(0.0, 360.0))
	for b in [["buildings/commercial/commercial_a.glb", 14.0], ["buildings/commercial/commercial_j.glb", 18.0], ["buildings/commercial/skyscraper_a.glb", 40.0]]:
		for k in range(2):
			_v11_place_building("res://assets/v11/" + String(b[0]), _v8_spot_in("city", rng), float(b[1]), rng.randf_range(0.0, 360.0))
	for k in range(3):
		_v11_place_building("res://assets/v11/buildings/commercial/low_detail_a.glb", _v8_spot_in("industrial", rng), 8.0, rng.randf_range(0.0, 360.0))
	_v11_place_building("res://assets/v11/buildings/commercial/low_detail_wide_a.glb", _v8_spot_in("industrial", rng), 8.0, rng.randf_range(0.0, 360.0))
	# Parked Kenney cars (visual only — the drivable Car fleet is
	# separate in main.gd): city parking + airport apron.
	var parked_cars: Array[String] = ["cars/sedan.glb", "cars/suv.glb", "cars/taxi.glb", "cars/van.glb", "cars/delivery.glb", "cars/police.glb"]
	for i in range(parked_cars.size()):
		_v11_place("res://assets/v11/" + parked_cars[i], _v8_spot_in("city" if i % 2 == 0 else "industrial", rng), 2.0, rng.randf_range(0.0, 360.0), 7.0)
	# Props: rocks/bushes/flowers/bench/bridge/canoe in park/beach/river/farm.
	var prop_defs: Array = [
		["props/rock_large_a.glb", "wilderness", 2.0], ["props/rock_tall_a.glb", "peak", 3.0],
		["props/rock_small_a.glb", "river", 1.0], ["props/stone_large_a.glb", "valley", 1.5],
		["props/bush_detailed.glb", "jungle", 1.5], ["props/bush_large.glb", "park", 2.0],
		["props/flower_red_a.glb", "farm", 0.8], ["props/flower_yellow_a.glb", "park", 0.8],
		["props/flower_purple_a.glb", "farm", 0.8], ["props/bench.glb", "park", 1.5],
		["props/bridge_wood.glb", "river", 2.0], ["props/canoe.glb", "lake", 2.5],
		["props/log_large.glb", "jungle", 2.0], ["props/mushroom_red_group.glb", "jungle", 1.0],
		["props/stump_round_detailed.glb", "jungle", 1.0], ["props/trashcan.glb", "park", 1.2],
		["props/bamboo.glb", "jungle", 4.0], ["props/hanging_moss.glb", "jungle", 2.0],
	]
	for p in prop_defs:
		_v11_place("res://assets/v11/" + String(p[0]), _v8_spot_in(String(p[1]), rng), float(p[2]), rng.randf_range(0.0, 360.0), 5.0)
	print("[World] v11 Kenney models placed (distinct files): %d" % v11_models_placed)


func _build_v8_assets() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8888
	# 1. Hero fruit trees (full detail, one node each) — farm orchard,
	# jungle edge and park lawn. (The orchard MultiMesh in v8_vegetation
	# reuses the same models many more times.)
	var fruit_files: Array[String] = []
	for cat in ["apple_tree", "fruit_tree", "banana_plant", "coconut_tree"]:
		fruit_files.append_array(_v8_glb_files(cat))
	for i in range(fruit_files.size()):
		for _try in range(8):
			var zone: String = ["farm", "farm", "jungle", "park"][i % 4]
			var spot := _v8_spot_in(zone, rng)
			if _v8_place(fruit_files[i], spot, rng.randf_range(5.0, 11.0), rng.randf_range(0.0, 360.0), 7.0, false):
				v8_trees_placed += 1
				if not v8_spots.has("orchard"):
					v8_spots["orchard"] = Vector3(spot.x, _ground_height(spot.x, spot.y, 2.0, 2.0), spot.y)
				break
	# 2. Flowers / grass / bushes in fields (farm, wilderness, valley, park).
	var veg_files: Array[String] = []
	for cat in ["flower", "grass", "bush"]:
		veg_files.append_array(_v8_glb_files(cat))
	for i in range(veg_files.size() * 4):
		var path: String = veg_files[i % veg_files.size()]
		var zone2: String = ["farm", "wilderness", "valley", "park"][i % 4]
		var spot2 := _v8_spot_in(zone2, rng)
		if _v8_place(path, spot2, rng.randf_range(0.5, 2.0), rng.randf_range(0.0, 360.0), 7.0, false):
			if zone2 == "park" and not v8_spots.has("park"):
				v8_spots["park"] = Vector3(spot2.x, _ground_height(spot2.x, spot2.y, 2.0, 2.0), spot2.y)
	# 3. Rocks on the snow peaks, river banks and in the valley.
	for path in _v8_glb_files("rock"):
		for k in range(4):
			var zone3: String = ["snow", "river", "valley", "peak"][k % 4]
			var spot3 := _v8_spot_in(zone3, rng)
			_v8_place(path, spot3, rng.randf_range(1.0, 3.5), rng.randf_range(0.0, 360.0), 7.0, false)
	# 4. Fallen logs / branches / stumps lying in the jungle (by length).
	for path in _v8_glb_files("fallen_log"):
		for k in range(3):
			var spot4 := _v8_spot_in("jungle", rng)
			_v8_place(path, spot4, rng.randf_range(2.0, 4.5), rng.randf_range(0.0, 360.0), 7.0, false, true)
	# 5. Mountains on the snow peaks and the main peak.
	var mountain_files: Array[String] = _v8_glb_files("mountain")
	for i in range(mountain_files.size()):
		for _try in range(8):
			var zone5: String = ["snow", "peak"][i % 2]
			var spot5 := _v8_spot_in(zone5, rng)
			if _v8_place(mountain_files[i], spot5, rng.randf_range(28.0, 45.0), rng.randf_range(0.0, 360.0), 9.0, false):
				if not v8_spots.has("mountain"):
					v8_spots["mountain"] = Vector3(spot5.x, _ground_height(spot5.x, spot5.y, 2.0, 2.0), spot5.y)
				break
	# 6. Waterfalls at the river fall and mid-river.
	for path in _v8_glb_files("waterfall"):
		for _try in range(8):
			var spot6 := _v8_spot_in("river", rng)
			if _v8_place(path, spot6, rng.randf_range(14.0, 20.0), 45.0, 7.0, false):
				if not v8_spots.has("river"):
					v8_spots["river"] = Vector3(spot6.x, _ground_height(spot6.x, spot6.y, 2.0, 2.0), spot6.y)
				break
	# 7a. Modern houses + villas in suburb / village / South Town.
	var home_files: Array[String] = []
	for cat in ["modern_house", "villa"]:
		home_files.append_array(_v8_glb_files(cat))
	for i in range(home_files.size()):
		for _try in range(8):
			var zone7: String = ["suburb", "village", "town2"][i % 3]
			var spot7 := _v8_spot_in(zone7, rng)
			if _v8_place_building(home_files[i], spot7, rng.randf_range(6.0, 10.0), rng.randf_range(0.0, 360.0)):
				break
	# 7b. Apartments + skyscrapers in the city (glass towers with roofs).
	var tower_files: Array[String] = []
	for cat in ["apartment", "skyscraper"]:
		tower_files.append_array(_v8_glb_files(cat))
	for i in range(tower_files.size()):
		var target := rng.randf_range(12.0, 20.0)
		if tower_files[i].contains("skyscraper") or tower_files[i].contains("radio"):
			target = rng.randf_range(30.0, 45.0)
		for _try in range(10):
			var spot8 := _v8_spot_in("city", rng)
			if _v8_place_building(tower_files[i], spot8, target, rng.randf_range(0.0, 360.0)):
				if not v8_spots.has("buildings"):
					v8_spots["buildings"] = Vector3(spot8.x, _ground_height(spot8.x, spot8.y, 2.0, 2.0), spot8.y)
				break
	# 7c. Restaurants in the city, hotels in the city + on the beach.
	for path in _v8_glb_files("restaurant"):
		for _try in range(8):
			var spot9 := _v8_spot_in("city", rng)
			if _v8_place_building(path, spot9, rng.randf_range(7.0, 10.0), rng.randf_range(0.0, 360.0)):
				break
	for i in range(_v8_glb_files("hotel").size()):
		var hpath: String = _v8_glb_files("hotel")[i]
		for _try in range(8):
			var zone10: String = ["city", "beach"][i % 2]
			var spot10 := _v8_spot_in(zone10, rng)
			if _v8_place_building(hpath, spot10, rng.randf_range(10.0, 16.0), rng.randf_range(0.0, 360.0)):
				break
	# 7d. Factories + warehouses in the industrial zone.
	var ind_files: Array[String] = []
	for cat in ["factory", "warehouse"]:
		ind_files.append_array(_v8_glb_files(cat))
	for i in range(ind_files.size()):
		for _try in range(8):
			var spot11 := _v8_spot_in("industrial", rng)
			if _v8_place_building(ind_files[i], spot11, rng.randf_range(8.0, 12.0), rng.randf_range(0.0, 360.0)):
				break
	# Screenshot fallbacks (zone centres) if a placement failed everywhere.
	if not v8_spots.has("orchard"):
		v8_spots["orchard"] = Vector3(TerrainMath.FARM_CENTER.x, TerrainMath.height_at(TerrainMath.FARM_CENTER.x, TerrainMath.FARM_CENTER.y), TerrainMath.FARM_CENTER.y)
	if not v8_spots.has("park"):
		v8_spots["park"] = Vector3(700, TerrainMath.height_at(700, 700), 700)
	if not v8_spots.has("mountain"):
		v8_spots["mountain"] = Vector3(TerrainMath.SNOW_CENTER.x, TerrainMath.height_at(TerrainMath.SNOW_CENTER.x, TerrainMath.SNOW_CENTER.y), TerrainMath.SNOW_CENTER.y)
	if not v8_spots.has("river"):
		v8_spots["river"] = Vector3(520, TerrainMath.height_at(520, -665), -665)
	if not v8_spots.has("buildings"):
		v8_spots["buildings"] = Vector3(400, TerrainMath.height_at(400, 400), 400)
	print("[V8] assets placed: %d distinct models, %d hero trees, %d buildings, orchard %d, clusters %d" % [v8_models_placed, v8_trees_placed, v8_buildings_placed, v8_vegetation.orchard_count, v8_vegetation.cluster_count])


# v8 audit: how many v8 tree/building placements sit on a road.
func v8_road_violations() -> int:
	var bad := 0
	for p in _v8_tree_spots:
		if not TerrainMath.is_clear_of_road(p.x, p.y, 6.5):
			bad += 1
	for p in _v8_building_spots:
		if not TerrainMath.is_clear_of_road(p.x, p.y, 6.5):
			bad += 1
	if v8_vegetation != null:
		bad += v8_vegetation.orchard_road_violations()
	return bad


# v8 audit: how many v8 buildings sit sunk into the terrain.
func v8_sink_violations() -> int:
	var bad := 0
	for p in _v8_building_spots:
		var key := "%s,%s" % [str(p.x), str(p.y)]
		if not placed_building_bases.has(key):
			continue
		var base_y: float = placed_building_bases[key]
		var top := TerrainMath.height_at(p.x, p.y)
		for cx in [-6.0, 6.0]:
			for cz in [-6.0, 6.0]:
				top = maxf(top, TerrainMath.height_at(p.x + cx, p.y + cz))
		if base_y < top - 0.6:
			bad += 1
	return bad
