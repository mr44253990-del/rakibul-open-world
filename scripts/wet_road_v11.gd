class_name WetRoadV11
extends Node3D
## v11 wet roads — rain leaves the roads wet AFTER the rain stops.
##
## Hooks into WorldBuilder WITHOUT editing it: it reads
## world.road_mats (the per-segment PBR road materials WorldBuilder
## already owns) and lerps roughness / albedo / specular by a wetness
## value that rises fast in rain (20 s) and dries slowly (180 s).
## It also owns its own puddle decals (reflective dark quads placed
## along TerrainMath.road_segments()) — the v5 puddle cylinders in
## WorldBuilder are untouched. RoadSystem's own crossing/sign
## materials are NOT adjusted (they are created per-call inside
## road_system.gd and not stored anywhere) — see REMAINING-V11.md.
##
## Two ways to drive it: it polls Game.weather_rain itself (works with
## no wiring), and Main can also call notify_rain_started/stopped()
## from the existing rain-change site for an instant response.

const WET_TIME := 20.0 # seconds of rain to reach fully wet
const DRY_TIME := 180.0 # seconds after rain to dry out
const PUDDLE_COUNT := 24
const WET_ROUGHNESS := 0.18
const WET_ALBEDO := Color(0.55, 0.58, 0.66) # darkened asphalt

var world: WorldBuilder = null
var wetness: float = 0.0 # 0 dry .. 1 fully wet
var _dry_rough: Array[float] = []
var _dry_albedo: Array[Color] = []
var _puddles: Array[MeshInstance3D] = []
var _puddle_mat: StandardMaterial3D = null
var _force_target: float = -1.0 # -1 = follow Game.weather_rain


func build(p_world: WorldBuilder) -> void:
	world = p_world
	for m in world.road_mats:
		_dry_rough.append(m.roughness)
		_dry_albedo.append(m.albedo_color)
	_build_puddles()
	print("[V11 WetRoad] tracking %d road materials, %d puddles" % [world.road_mats.size(), _puddles.size()])


func _build_puddles() -> void:
	# Fake sky reflection: metallic + near-zero roughness picks up the
	# sky reflection source when the preset has reflections on.
	_puddle_mat = StandardMaterial3D.new()
	_puddle_mat.albedo_color = Color(0.13, 0.17, 0.23, 0.25)
	_puddle_mat.metallic = 0.9
	_puddle_mat.roughness = 0.06
	_puddle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var rng := RandomNumberGenerator.new()
	rng.seed = 20240
	var segs := TerrainMath.road_segments()
	if segs.is_empty():
		return
	for i in range(PUDDLE_COUNT):
		var seg: Array = segs[rng.randi_range(0, segs.size() - 1)]
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var t := rng.randf()
		var c := a.lerp(b, t)
		var perp := Vector2(-(b.y - a.y), b.x - a.x).normalized()
		var pos := c + perp * rng.randf_range(-2.5, 2.5)
		if TerrainMath.is_in_water(pos.x, pos.y):
			continue
		var pud := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		var s := rng.randf_range(3.0, 7.0)
		plane.size = Vector2(s, s * rng.randf_range(0.6, 1.4))
		pud.mesh = plane
		pud.material_override = _puddle_mat
		# Road box top sits at terrain + 0.14; puddles sit just above.
		pud.position = Vector3(pos.x, TerrainMath.height_at(pos.x, pos.y) + 0.17, pos.y)
		pud.rotation.y = rng.randf_range(0.0, TAU)
		pud.visible = false
		add_child(pud)
		_puddles.append(pud)


## Hook for Main's existing rain-change site (optional — polling
## below already covers it).
func notify_rain_started() -> void:
	_force_target = 1.0


func notify_rain_stopped() -> void:
	_force_target = 0.0


func _process(delta: float) -> void:
	if world == null or world.road_mats.is_empty():
		return
	var raining := Game.weather_rain
	if _force_target >= 0.0:
		raining = _force_target > 0.5
		# The Game flag is authoritative in the long run: once it
		# agrees with the forced target, drop the override.
		if Game.weather_rain == raining:
			_force_target = -1.0
	var rate := (1.0 / WET_TIME) if raining else (1.0 / DRY_TIME)
	wetness = clampf(wetness + (rate if raining else -rate) * delta, 0.0, 1.0)
	_apply()


func _apply() -> void:
	for i in range(world.road_mats.size()):
		var m := world.road_mats[i]
		m.roughness = lerpf(_dry_rough[i], WET_ROUGHNESS, wetness)
		m.albedo_color = _dry_albedo[i].lerp(WET_ALBEDO, wetness)
		m.metallic_specular = lerpf(0.5, 0.85, wetness)
	if _puddle_mat:
		_puddle_mat.albedo_color = Color(0.13, 0.17, 0.23, 0.25 + 0.55 * wetness)
	for p in _puddles:
		p.visible = wetness > 0.25


## Queries for the self-test / reports.
func wetness_now() -> float:
	return wetness


func puddle_count() -> int:
	return _puddles.size()


## v11 self-checks. Returns {"ok": bool, "failures": Array}.
func self_check() -> Dictionary:
	var failures: Array[String] = []
	if not v11_selftest_check():
		failures.append("static v11 checks failed")
	if world == null or world.road_mats.is_empty():
		failures.append("no road materials tracked")
	if _dry_rough.size() != world.road_mats.size():
		failures.append("dry-state cache does not match road materials")
	if _puddles.is_empty():
		failures.append("no puddle decals placed")
	return {"ok": failures.is_empty(), "failures": failures}


## Static checks (no scene needed): timing constants sane.
static func v11_selftest_check() -> bool:
	if WET_TIME <= 0.0 or DRY_TIME <= WET_TIME:
		return false # drying must be much slower than wetting
	if PUDDLE_COUNT <= 0 or WET_ROUGHNESS <= 0.0 or WET_ROUGHNESS >= 0.9:
		return false
	if WET_ALBEDO.r >= 0.9:
		return false # wet asphalt must be darker than dry
	return true
