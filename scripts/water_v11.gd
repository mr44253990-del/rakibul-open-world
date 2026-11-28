class_name WaterV11
extends Node3D
## v11 water controller — improves the EXISTING water (LakeWater,
## RiverWater, SeaWater built by WorldBuilder with
## shaders/water.gdshader — one node each, so three materials total).
## flow direction (river current), sun direction + sky tint for the
## fresnel reflection, and smoothed rain ripples — and deepens the
## river colours, which read pale/faded before (too much white
## fresnel wash, shallow colour too light).
##
## Reflection truth: real planar reflections and SSR do not exist in
## the GL Compatibility renderer. The v11 look is a fake: fresnel
## reflection of the live sky-horizon colour + a tight sun glint.

var world: WorldBuilder = null
var day_night: DayNight = null
var _mats: Array[ShaderMaterial] = []
var _kinds: Array[String] = []
var _rain_smooth: float = 0.0


func build(p_world: WorldBuilder, dn: DayNight) -> void:
	world = p_world
	day_night = dn
	for kind in ["LakeWater", "RiverWater", "SeaWater"]:
		for n in _find_nodes(world, kind):
			var mi := n as MeshInstance3D
			if mi and mi.material_override is ShaderMaterial:
				var sm := mi.material_override as ShaderMaterial
				_mats.append(sm)
				_kinds.append(kind)
				_configure(sm, kind)
	print("[V11 Water] driving %d water materials (%s)" % [_mats.size(), str(_kinds)])


func _configure(sm: ShaderMaterial, kind: String) -> void:
	match kind:
		"RiverWater":
			# Deep, saturated river blue-green (the pale fix) + a
			# downstream current along the channel (local +Z).
			sm.set_shader_parameter("deep_color", Color(0.02, 0.22, 0.32))
			sm.set_shader_parameter("shallow_color", Color(0.07, 0.42, 0.50))
			sm.set_shader_parameter("flow_dir", Vector2(0.0, 1.0))
			sm.set_shader_parameter("flow_speed", 2.2)
			sm.set_shader_parameter("foam_mode", 0) # banks (UV.x edges)
			sm.set_shader_parameter("foam_strength", 0.7)
			sm.set_shader_parameter("sun_glint", 0.7)
		"LakeWater":
			sm.set_shader_parameter("deep_color", Color(0.02, 0.18, 0.30))
			sm.set_shader_parameter("shallow_color", Color(0.08, 0.45, 0.55))
			sm.set_shader_parameter("flow_dir", Vector2.ZERO)
			sm.set_shader_parameter("flow_speed", 0.4)
			sm.set_shader_parameter("foam_mode", 1) # radial shore ring
			sm.set_shader_parameter("foam_strength", 0.5)
			sm.set_shader_parameter("sun_glint", 0.6)
		"SeaWater":
			sm.set_shader_parameter("deep_color", Color(0.01, 0.20, 0.38))
			sm.set_shader_parameter("shallow_color", Color(0.10, 0.55, 0.65))
			sm.set_shader_parameter("flow_dir", Vector2.ZERO)
			sm.set_shader_parameter("flow_speed", 0.8)
			sm.set_shader_parameter("wave_scale", 0.6)
			sm.set_shader_parameter("foam_mode", 2) # none: BeachFoam owns it
			sm.set_shader_parameter("foam_strength", 0.0)
			sm.set_shader_parameter("sun_glint", 0.8)


func _process(delta: float) -> void:
	if _mats.is_empty():
		return
	_rain_smooth = move_toward(_rain_smooth, 1.0 if Game.weather_rain else 0.0, delta * 0.5)
	var sun_dir := Vector3(0.3, 0.8, 0.4)
	if day_night and day_night.sun:
		sun_dir = day_night.sun.global_transform.basis.z.normalized()
	var sky_tint := Color(0.55, 0.75, 0.9)
	if day_night and day_night.sky_mat:
		sky_tint = day_night.sky_mat.sky_horizon_color
	for sm in _mats:
		sm.set_shader_parameter("sun_dir", sun_dir)
		sm.set_shader_parameter("sky_tint", sky_tint)
		sm.set_shader_parameter("rain_ripple", _rain_smooth)


func _find_nodes(root: Node, node_name: String) -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [root]
	var scanned := 0
	while not stack.is_empty() and scanned < 20000:
		var n: Node = stack.pop_back()
		scanned += 1
		if n.name == node_name:
			out.append(n)
		for c in n.get_children():
			stack.append(c)
	return out


## Queries for the self-test / reports.
func water_material_count() -> int:
	return _mats.size()


func river_shallow_color() -> Color:
	for i in range(_mats.size()):
		if _kinds[i] == "RiverWater":
			return _mats[i].get_shader_parameter("shallow_color") as Color
	return Color(0, 0, 0)


## v11 self-checks. Returns {"ok": bool, "failures": Array}.
func self_check() -> Dictionary:
	var failures: Array[String] = []
	if not v11_selftest_check():
		failures.append("static v11 checks failed")
	if _mats.size() < 3:
		failures.append("water materials < 3 (lake + river + sea), got %d" % _mats.size())
	var rc := river_shallow_color()
	# The pale fix: river shallow must be saturated blue-green, not grey.
	if rc.g < rc.r * 2.0 or rc.b < rc.r * 2.0:
		failures.append("river shallow colour still pale/grey: %s" % str(rc))
	return {"ok": failures.is_empty(), "failures": failures}


## Static checks (no scene needed): water shader loads.
static func v11_selftest_check() -> bool:
	var shader := load("res://shaders/water.gdshader") as Shader
	if shader == null:
		return false
	# Flow + foam uniforms must exist in the shader (set() on a missing
	# shader param is silent — this catches a stale shader instead).
	var mat := ShaderMaterial.new()
	mat.shader = shader
	for param in ["flow_dir", "flow_speed", "sun_dir", "sky_tint",
			"sun_glint", "foam_mode", "foam_strength", "rain_ripple"]:
		if not (param in mat.shader.get_shader_uniform_list().map(func(u): return u["name"])):
			return false
	return true
