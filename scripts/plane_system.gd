class_name PlaneSystem
extends Node3D
## v10 Stream A: airliner + island prop shuttle + beach/island ferry.
## No downloads: both planes are procedural low-poly code-built models
## (fuselage / wings / tail / engines / landing gear / windows). The
## Poly Pizza API returns 401 (no key is stored anywhere in this
## project), so no plane GLB could be downloaded — this is honest
## procedural geometry, not a downloaded asset.
##
## Flight loop (fixed path, never over the player): main runway ->
## takeoff -> climb 180-210 m -> cruise ~200 m at ~55 m/s -> descend ->
## island runway -> taxi -> takeoff -> return. Cruise altitude keeps
## the plane clear of every building and mountain (max peak ~42 m).
##
## Skill patterns (godot-genre-open-world):
## - _physics_process() for ALL flight movement (never _process).
## - Far-logic gate (lod_logic_enabler.gd pattern): gear/flap animation
##   and engine-sound updates only run while the player is within
##   1000 m; the flight itself always continues.
## - One shared path-follow helper (_advance_carrier) drives the
##   airliner, the prop plane AND the ferry.
## - Engine drone is a procedural WAV in the SoundManager pattern
##   (_make_loop_saw / _samples_to_wav), distance-attenuated.

const MIX_RATE := 22050
const SOUND_MUTE_DIST := 800.0
const SOUND_NEAR_DIST := 100.0
const FAR_GATE_DIST := 1000.0

# Carrier states (airliner + prop share the vocabulary).
const GROUND_STATES: Array[String] = ["parked", "taxi", "takeoff", "land", "rollout"]

var player_node: Node3D = null
var _airliner: Dictionary = {}
var _prop: Dictionary = {}
var _ferry: Dictionary = {}
var _boarded_player: Node3D = null
var _boarded_parent: Node = null
var _ferry_rider: Node3D = null
var _ferry_rider_parent: Node = null
var _engine_player: AudioStreamPlayer3D = null
var _prop_player: AudioStreamPlayer3D = null
var _flight_time: float = 0.0
var _bob_phase: float = 0.0


func build(p_player: Node3D) -> void:
	player_node = p_player
	_airliner = _build_airliner()
	_prop = _build_prop_plane()
	_ferry = _build_ferry()
	_engine_player = _make_engine_player(_airliner["node"], 1.0)
	_prop_player = _make_engine_player(_prop["node"], 1.35)
	_engine_player.play()
	_prop_player.play()
	print("[Plane] airliner + prop shuttle + ferry ready; cruise 200 m @ 55 m/s")


func set_player(p: Node3D) -> void:
	player_node = p


# ---------------------------------------------------------------- public API (main.gd wiring)
func board_plane(player: Node3D) -> bool:
	if _boarded_player != null or player == null:
		return false
	if not is_boarding_available():
		return false
	_boarded_parent = player.get_parent()
	var seat: Node3D = _airliner["seat"]
	player.reparent(seat, true)
	player.position = Vector3.ZERO
	player.rotation = Vector3.ZERO
	player.visible = false
	if player is Player:
		(player as Player).active = false
	_boarded_player = player
	return true


func alight_plane(player: Node3D) -> void:
	if _boarded_player != player:
		return
	var parent: Node = _boarded_parent if _boarded_parent != null else get_tree().current_scene
	player.reparent(parent, true)
	var p: Vector3 = plane_position()
	player.global_position = Vector3(p.x + 8.0, TerrainMath.height_at(p.x + 8.0, p.z + 8.0) + 0.5, p.z + 8.0)
	player.visible = true
	if player is Player:
		(player as Player).active = true
	_boarded_player = null
	_boarded_parent = null


func is_boarding_available() -> bool:
	if _airliner.is_empty():
		return false
	return String(_airliner["state"]) == "parked"


func is_player_aboard() -> bool:
	return _boarded_player != null


func current_state() -> String:
	if _airliner.is_empty():
		return ""
	return String(_airliner["state"])


func plane_position() -> Vector3:
	if _airliner.is_empty():
		return Vector3.ZERO
	return (_airliner["node"] as Node3D).global_position


func prop_position() -> Vector3:
	if _prop.is_empty():
		return Vector3.ZERO
	return (_prop["node"] as Node3D).global_position


func ferry_available() -> bool:
	if _ferry.is_empty():
		return false
	return String(_ferry["state"]) in ["DOCKED_BEACH", "DOCKED_ISLAND"]


func ferry_state() -> String:
	if _ferry.is_empty():
		return ""
	return String(_ferry["state"])


func ferry_position() -> Vector3:
	if _ferry.is_empty():
		return Vector3.ZERO
	return (_ferry["node"] as Node3D).global_position


func ferry_board(player: Node3D) -> bool:
	if _ferry_rider != null or player == null or _ferry.is_empty():
		return false
	if not ferry_available():
		return false
	var boat: Node3D = _ferry["node"]
	if player.global_position.distance_to(boat.global_position) > 15.0:
		return false
	_ferry_rider_parent = player.get_parent()
	var deck: Node3D = _ferry["deck"]
	player.reparent(deck, true)
	player.position = Vector3.ZERO
	player.rotation = Vector3.ZERO
	player.visible = true # standing on the open deck
	if player is Player:
		(player as Player).active = false
	_ferry_rider = player
	return true


func ferry_alight(player: Node3D) -> void:
	if _ferry_rider != player:
		return
	var parent: Node = _ferry_rider_parent if _ferry_rider_parent != null else get_tree().current_scene
	player.reparent(parent, true)
	var b: Vector3 = ferry_position()
	# Step onto the nearest pier end.
	var dock := Vector3(1855.0, 0.8, 300.0) if b.distance_to(Vector3(1855.0, 0, 300.0)) < b.distance_to(Vector3(2245.0, 0, -100.0)) else Vector3(2245.0, 0.8, -100.0)
	player.global_position = dock + Vector3(0, 0.5, 0)
	player.visible = true
	if player is Player:
		(player as Player).active = true
	_ferry_rider = null
	_ferry_rider_parent = null


func is_player_on_ferry() -> bool:
	return _ferry_rider != null


## Lowest altitude of any airborne (climb/cruise/descend) waypoint.
func cruise_min_altitude() -> float:
	var m := 9999.0
	for c in [_airliner, _prop]:
		if c.is_empty():
			continue
		var air: Array = c["air"]
		var path: Array = c["path"]
		for i in range(path.size()):
			if bool(air[i]):
				m = minf(m, (path[i] as Vector3).y)
	return m


# ---------------------------------------------------------------- per-frame
func _physics_process(delta: float) -> void:
	if _airliner.is_empty():
		return
	_flight_time += delta
	_advance_carrier(_airliner, delta)
	_advance_carrier(_prop, delta)
	_advance_carrier(_ferry, delta)
	# Far-logic gate: gear/flap detail only near the player.
	for c in [_airliner, _prop]:
		var node: Node3D = c["node"]
		if player_node != null and node.global_position.distance_to(player_node.global_position) > FAR_GATE_DIST:
			continue
		var gear: Node3D = c["gear"]
		if gear != null:
			gear.visible = String(c["state"]) in GROUND_STATES
		var flaps: Array = c.get("flaps", [])
		var deployed := String(c["state"]) in ["takeoff", "land"]
		for f in flaps:
			(f as Node3D).rotation.x = lerpf((f as Node3D).rotation.x, 0.5 if deployed else 0.0, clampf(delta * 4.0, 0.0, 1.0))


func _process(delta: float) -> void:
	if _airliner.is_empty():
		return
	_bob_phase += delta
	# Ferry bob (visual only — the holder follows the path).
	var model: Node3D = _ferry.get("model", null)
	if model != null:
		model.position.y = sin(_bob_phase * 1.2) * 0.15
		model.rotation.z = sin(_bob_phase * 0.9) * 0.02
	# Propeller spin (visual only).
	var prop: Node3D = _prop.get("prop", null)
	if prop != null and String(_prop["state"]) != "parked":
		prop.rotation.z += delta * 30.0
	_update_engine_sound()


func _update_engine_sound() -> void:
	if player_node == null:
		return
	_update_one_engine(_engine_player, _airliner["node"], -6.0)
	_update_one_engine(_prop_player, _prop["node"], -10.0)


func _update_one_engine(p: AudioStreamPlayer3D, node: Node3D, base_db: float) -> void:
	if p == null or node == null:
		return
	var d := player_node.global_position.distance_to(node.global_position)
	if d > SOUND_MUTE_DIST:
		if p.playing:
			p.stop()
		return
	if not p.playing:
		p.play()
	# -6 dB at 100 m, -6 dB per doubling of distance.
	p.volume_db = base_db - 20.0 * (log(maxf(d, 10.0) / SOUND_NEAR_DIST) / log(10.0))


# ---------------------------------------------------------------- shared path-follow helper
## One helper drives every carrier: move toward path[wp] at the leg
## speed (ramped), face the travel direction (-Z forward), arrive ->
## adopt the leg state, wait out the dwell, advance to the next leg.
func _advance_carrier(c: Dictionary, delta: float) -> void:
	if c.is_empty():
		return
	if float(c["dwell_left"]) > 0.0:
		c["dwell_left"] = float(c["dwell_left"]) - delta
		return
	var node: Node3D = c["node"]
	var path: Array = c["path"]
	var wp: int = c["wp"]
	var target: Vector3 = path[wp]
	var to: Vector3 = target - node.position
	var dist := to.length()
	var target_speed: float = (c["speeds"] as Array)[wp]
	var leg_state: String = (c["states"] as Array)[wp]
	var accel := 6.0
	if leg_state == "takeoff":
		accel = 12.0
	elif leg_state in ["land", "rollout"]:
		accel = 18.0
	c["speed_now"] = move_toward(float(c["speed_now"]), target_speed, accel * delta)
	if dist < maxf(2.0, float(c["speed_now"]) * delta * 1.5):
		node.position = target
		c["state"] = leg_state
		c["dwell_left"] = float((c["dwells"] as Array)[wp])
		c["wp"] = (wp + 1) % path.size()
		return
	var dir := to / dist
	node.position += dir * float(c["speed_now"]) * delta
	var yaw := atan2(-dir.x, -dir.z)
	var pitch := asin(clampf(dir.y, -1.0, 1.0))
	var new_yaw := lerp_angle(node.rotation.y, yaw, clampf(delta * 2.0, 0.0, 1.0))
	node.rotation = Vector3(pitch, new_yaw, 0.0)


func _new_carrier(node: Node3D, path: Array, speeds: Array, states: Array, air: Array, dwells: Array) -> Dictionary:
	node.position = path[0]
	return {
		"node": node, "path": path, "speeds": speeds, "states": states,
		"air": air, "dwells": dwells, "wp": 1, "dwell_left": float(dwells[0]),
		"state": String(states[0]), "speed_now": 0.0,
		"gear": null, "prop": null, "flaps": [], "seat": null,
		"model": null, "deck": null,
	}


func _g(x: float, z: float) -> float:
	return TerrainMath.height_at(x, z)


# ---------------------------------------------------------------- procedural planes
func _mat(color: Color, rough: float = 0.5, metallic: float = 0.1) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metallic
	return m


func _box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _cyl_z(parent: Node3D, node_name: String, r: float, length: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	# Cylinder along Z (fuselage / engine axis).
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = length
	c.radial_segments = 16
	mi.mesh = c
	mi.material_override = mat
	mi.rotation.x = PI * 0.5
	mi.position = pos
	parent.add_child(mi)
	return mi


func _cone_z(parent: Node3D, node_name: String, r_base: float, length: float, pos: Vector3, mat: Material, nose: bool) -> MeshInstance3D:
	# Tapered nose (point forward, -Z) or tail cone (point back, +Z).
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var c := CylinderMesh.new()
	c.top_radius = 0.05 if nose else r_base
	c.bottom_radius = r_base if nose else 0.05
	c.height = length
	c.radial_segments = 16
	mi.mesh = c
	mi.material_override = mat
	mi.rotation.x = -PI * 0.5 if nose else PI * 0.5
	mi.position = pos
	parent.add_child(mi)
	return mi


func _build_airliner() -> Dictionary:
	var node := Node3D.new()
	node.name = "Airliner"
	add_child(node)
	var white := _mat(Color(0.92, 0.92, 0.94), 0.35, 0.25)
	var blue := _mat(Color(0.1, 0.35, 0.8), 0.4, 0.3)
	var dark := _mat(Color(0.08, 0.1, 0.14), 0.25, 0.6)
	var grey := _mat(Color(0.5, 0.52, 0.55), 0.6, 0.4)
	# Fuselage (~30 m long) + nose + tail cone.
	_cyl_z(node, "Fuselage", 1.8, 24.0, Vector3.ZERO, white)
	_cone_z(node, "Nose", 1.8, 4.0, Vector3(0, 0, -14.0), white, true)
	_cone_z(node, "TailCone", 1.8, 4.0, Vector3(0, 0, 14.0), white, false)
	# Windows: dark stripe + cockpit glass.
	_box(node, "WindowsL", Vector3(0.12, 0.7, 20.0), Vector3(-1.82, 0.6, -1.0), dark)
	_box(node, "WindowsR", Vector3(0.12, 0.7, 20.0), Vector3(1.82, 0.6, -1.0), dark)
	_box(node, "Cockpit", Vector3(2.4, 0.8, 0.4), Vector3(0, 0.9, -15.2), dark)
	_box(node, "StripeL", Vector3(0.12, 0.5, 24.0), Vector3(-1.82, -0.5, 0), blue)
	_box(node, "StripeR", Vector3(0.12, 0.5, 24.0), Vector3(1.82, -0.5, 0), blue)
	# Wings (34 m span) + winglets + tailplane + fin.
	_box(node, "Wing", Vector3(34.0, 0.5, 5.0), Vector3(0, -0.3, 1.0), white)
	_box(node, "WingletL", Vector3(0.3, 1.6, 1.2), Vector3(-17.0, 0.4, 1.0), blue)
	_box(node, "WingletR", Vector3(0.3, 1.6, 1.2), Vector3(17.0, 0.4, 1.0), blue)
	_box(node, "Tailplane", Vector3(11.0, 0.4, 3.0), Vector3(0, 0.8, 12.5), white)
	_box(node, "Fin", Vector3(0.4, 5.0, 4.0), Vector3(0, 2.5, 12.0), blue)
	# Flaps (animate on takeoff / landing).
	var flaps: Array = []
	flaps.append(_box(node, "FlapL", Vector3(13.0, 0.15, 1.4), Vector3(-8.0, -0.35, 3.9), grey))
	flaps.append(_box(node, "FlapR", Vector3(13.0, 0.15, 1.4), Vector3(8.0, -0.35, 3.9), grey))
	# Engines under the wings.
	for sx in [-1.0, 1.0]:
		_cyl_z(node, "Engine", 0.9, 4.5, Vector3(sx * 5.0, -1.6, 0.0), grey)
		_cyl_z(node, "Intake", 0.75, 0.2, Vector3(sx * 5.0, -1.6, -2.3), dark)
	# Landing gear (retracts in flight — visibility gated by state).
	var gear := Node3D.new()
	gear.name = "Gear"
	node.add_child(gear)
	for leg in [Vector3(0, -2.2, -10.0), Vector3(-1.5, -2.2, 2.0), Vector3(1.5, -2.2, 2.0)]:
		var strut := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.12
		cyl.bottom_radius = 0.12
		cyl.height = 1.6
		strut.mesh = cyl
		strut.material_override = grey
		strut.position = Vector3(leg.x, leg.y + 0.8, leg.z)
		gear.add_child(strut)
		var wheel := MeshInstance3D.new()
		var wc := CylinderMesh.new()
		wc.top_radius = 0.45
		wc.bottom_radius = 0.45
		wc.height = 0.3
		wheel.mesh = wc
		wheel.material_override = dark
		wheel.rotation.x = PI * 0.5
		wheel.position = leg
		gear.add_child(wheel)
	# Nav lights: red left, green right, white tail.
	for tip in [[Vector3(-17.0, -0.1, 1.0), Color(1, 0.1, 0.1)], [Vector3(17.0, -0.1, 1.0), Color(0.1, 1, 0.2)], [Vector3(0, 0.5, 16.0), Color(1, 1, 1)]]:
		var bulb := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.18
		sph.height = 0.36
		bulb.mesh = sph
		var bm := StandardMaterial3D.new()
		bm.albedo_color = tip[1]
		bm.emission_enabled = true
		bm.emission = tip[1]
		bm.emission_energy_multiplier = 2.0
		bulb.material_override = bm
		bulb.position = tip[0]
		node.add_child(bulb)
	# Livery text on the fin (both sides).
	for sx in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = "RAKIBUL AIR"
		l.font_size = 64
		l.pixel_size = 0.02
		l.position = Vector3(sx * 0.25, 2.8, 12.0)
		l.rotation.y = PI * 0.5 * sx
		l.modulate = Color(1, 1, 1)
		l.outline_size = 8
		node.add_child(l)
	# Passenger seat (boarding attach point).
	var seat := Node3D.new()
	seat.name = "Seat"
	seat.position = Vector3(0, 0.5, 2.0)
	node.add_child(seat)
	var gm := _g(900.0, 1362.0)
	var gi := _g(2600.0, -170.0)
	var gr := TerrainMath.ISLAND_RUNWAY_HEIGHT # runway strip height (3.0), NOT the park height gi (~4.2)
	var path: Array = [
		Vector3(900.0, gm, 1362.0), Vector3(700.0, gm, 1400.0),
		Vector3(1140.0, gm, 1400.0), Vector3(1500.0, 120.0, 1400.0),
		Vector3(1900.0, 200.0, 900.0), Vector3(2300.0, 210.0, 200.0),
		Vector3(2200.0, 90.0, -100.0), Vector3(2450.0, gr, -100.0),
		Vector3(2740.0, gr, -100.0), Vector3(2600.0, gi, -170.0),
		Vector3(2720.0, gr, -100.0), Vector3(2400.0, gr, -100.0),
		Vector3(2000.0, 150.0, 300.0), Vector3(1700.0, 200.0, 900.0),
		Vector3(1300.0, 120.0, 1350.0), Vector3(1140.0, gm, 1400.0),
		Vector3(700.0, gm, 1400.0),
	]
	var speeds: Array = [8.0, 8.0, 55.0, 45.0, 55.0, 55.0, 45.0, 30.0, 12.0, 8.0, 8.0, 55.0, 45.0, 55.0, 45.0, 30.0, 12.0]
	var states: Array = ["parked", "taxi", "takeoff", "climb", "cruise", "cruise", "descend", "land", "rollout", "parked", "taxi", "takeoff", "climb", "cruise", "descend", "land", "rollout"]
	var air: Array = [false, false, false, true, true, true, true, false, false, false, false, false, true, true, true, false, false]
	var dwells: Array = [20.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 15.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var c := _new_carrier(node, path, speeds, states, air, dwells)
	c["gear"] = gear
	c["flaps"] = flaps
	c["seat"] = seat
	return c


func _build_prop_plane() -> Dictionary:
	var node := Node3D.new()
	node.name = "PropPlane"
	add_child(node)
	var yellow := _mat(Color(0.95, 0.75, 0.1), 0.45, 0.2)
	var white := _mat(Color(0.92, 0.92, 0.94), 0.4, 0.2)
	var dark := _mat(Color(0.08, 0.1, 0.14), 0.25, 0.6)
	var grey := _mat(Color(0.5, 0.52, 0.55), 0.6, 0.4)
	_cyl_z(node, "Fuselage", 0.9, 9.0, Vector3.ZERO, yellow)
	_cone_z(node, "Nose", 0.9, 1.6, Vector3(0, 0, -5.3), yellow, true)
	_cone_z(node, "TailCone", 0.9, 1.6, Vector3(0, 0, 5.3), yellow, false)
	_box(node, "Cockpit", Vector3(1.2, 0.6, 2.0), Vector3(0, 0.7, -1.5), dark)
	_box(node, "Wing", Vector3(14.0, 0.35, 2.2), Vector3(0, 0.2, 0.5), white)
	_box(node, "Tailplane", Vector3(5.0, 0.3, 1.5), Vector3(0, 0.3, 4.5), white)
	_box(node, "Fin", Vector3(0.25, 2.0, 1.6), Vector3(0, 1.0, 4.5), yellow)
	# Propeller (spins around Z).
	var prop := Node3D.new()
	prop.name = "Prop"
	prop.position = Vector3(0, 0, -6.2)
	node.add_child(prop)
	_box(prop, "BladeV", Vector3(0.25, 3.4, 0.1), Vector3.ZERO, dark)
	_box(prop, "BladeH", Vector3(3.4, 0.25, 0.1), Vector3.ZERO, dark)
	var spinner := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.3
	sph.height = 0.6
	spinner.mesh = sph
	spinner.material_override = dark
	prop.add_child(spinner)
	# Fixed gear (small plane flies gear-down).
	var gear := Node3D.new()
	gear.name = "Gear"
	node.add_child(gear)
	for leg in [Vector3(-0.7, -1.1, -1.0), Vector3(0.7, -1.1, -1.0)]:
		var strut := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.08
		cyl.bottom_radius = 0.08
		cyl.height = 0.8
		strut.mesh = cyl
		strut.material_override = grey
		strut.position = Vector3(leg.x, leg.y + 0.4, leg.z)
		gear.add_child(strut)
	var seat := Node3D.new()
	seat.name = "Seat"
	seat.position = Vector3(0, 0.3, 0.5)
	node.add_child(seat)
	var gm := _g(900.0, 1362.0)
	var gi := _g(2600.0, -170.0)
	var gr := TerrainMath.ISLAND_RUNWAY_HEIGHT
	var path: Array = [
		Vector3(2600.0, gi, -170.0), Vector3(2720.0, gr, -100.0),
		Vector3(2400.0, gr, -100.0), Vector3(2000.0, 100.0, 200.0),
		Vector3(1700.0, 120.0, 800.0), Vector3(1300.0, 100.0, 1350.0),
		Vector3(1140.0, gm, 1400.0), Vector3(700.0, gm, 1400.0),
		Vector3(900.0, gm, 1362.0), Vector3(700.0, gm, 1400.0),
		Vector3(1140.0, gm, 1400.0), Vector3(1500.0, 90.0, 1400.0),
		Vector3(1900.0, 120.0, 900.0), Vector3(2200.0, 80.0, -100.0),
		Vector3(2450.0, gr, -100.0), Vector3(2740.0, gr, -100.0),
	]
	var speeds: Array = [8.0, 8.0, 40.0, 35.0, 40.0, 35.0, 25.0, 10.0, 8.0, 8.0, 40.0, 35.0, 40.0, 35.0, 25.0, 10.0]
	var states: Array = ["parked", "taxi", "takeoff", "climb", "cruise", "descend", "land", "rollout", "parked", "taxi", "takeoff", "climb", "cruise", "descend", "land", "rollout"]
	var air: Array = [false, false, false, true, true, true, false, false, false, false, false, true, true, true, false, false]
	var dwells: Array = [12.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 12.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var c := _new_carrier(node, path, speeds, states, air, dwells)
	c["gear"] = gear
	c["prop"] = prop
	c["seat"] = seat
	return c


func _build_ferry() -> Dictionary:
	var node := Node3D.new()
	node.name = "Ferry"
	add_child(node)
	var model: Node3D = GlbUtil.load_glb("res://assets/poly_pizza_v7/boat/boat.glb")
	if model != null:
		node.add_child(model)
		GlbUtil.normalize_to_length(model, 9.0)
	else:
		# Fallback: code-built hull if the GLB is missing.
		_box(node, "Hull", Vector3(3.0, 1.2, 9.0), Vector3(0, 0.6, 0), _mat(Color(0.7, 0.7, 0.75), 0.6))
		_box(node, "Cabin", Vector3(2.0, 1.2, 3.0), Vector3(0, 1.8, 1.0), _mat(Color(0.9, 0.9, 0.92), 0.5))
		model = node
	var deck := Node3D.new()
	deck.name = "Deck"
	deck.position = Vector3(0, 1.2, 0)
	node.add_child(deck)
	var path: Array = [
		Vector3(1855.0, -0.5, 300.0), Vector3(2030.0, -0.5, 100.0),
		Vector3(2245.0, -0.5, -100.0), Vector3(2030.0, -0.5, 100.0),
	]
	var speeds: Array = [12.0, 12.0, 12.0, 12.0]
	var states: Array = ["DOCKED_BEACH", "SAILING_TO_ISLAND", "DOCKED_ISLAND", "SAILING_TO_BEACH"]
	var air: Array = [false, false, false, false]
	var dwells: Array = [12.0, 0.0, 12.0, 0.0]
	var c := _new_carrier(node, path, speeds, states, air, dwells)
	c["model"] = model
	c["deck"] = deck
	return c


# ---------------------------------------------------------------- engine sound (SoundManager pattern)
func _make_engine_player(carrier_node: Node3D, pitch: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = _make_engine_drone()
	p.unit_size = 20.0
	p.max_distance = 900.0
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.pitch_scale = pitch
	p.volume_db = -80.0
	carrier_node.add_child(p)
	return p


func _samples_to_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := clampf(samples[i], -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


func _make_engine_drone() -> AudioStreamWAV:
	# Low saw drone (55 Hz) + a little noise, 2 s loop — same pattern
	# as SoundManager._make_loop_saw, retuned for a jet engine.
	var n := int(MIX_RATE * 2.0)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase := 0.0
	for i in range(n):
		phase += 55.0 / MIX_RATE
		var saw := 2.0 * fmod(phase, 1.0) - 1.0
		var s := saw * 0.30 + sin(TAU * phase * 2.0) * 0.15 + (randf() * 2.0 - 1.0) * 0.10
		var edge := minf(float(i), float(n - i)) / (MIX_RATE * 0.01)
		samples[i] = s * clampf(edge, 0.0, 1.0) * 0.5
	return _samples_to_wav(samples, true)


# ---------------------------------------------------------------- self-test
## Static checks for main.gd's self-test. Returns Array of
## {"label": String, "ok": bool}.
static func selftest_checks(world: WorldBuilder, plane_system: PlaneSystem) -> Array:
	var out: Array = []
	var check := func(label: String, ok: bool) -> void:
		out.append({"label": label, "ok": ok})
	# 1. Main runway flat (height variance < 1 m across the strip).
	var hmin := 9999.0
	var hmax := -9999.0
	for x in range(660, 1141, 20):
		for z in [1390.0, 1400.0, 1410.0]:
			var h := TerrainMath.height_at(float(x), z)
			hmin = minf(hmin, h)
			hmax = maxf(hmax, h)
	check.call("v10 runway flat (variance < 1 m)", hmax - hmin < 1.0)
	# 2. Airport nodes exist.
	var ap: Node = null
	if world != null:
		ap = world.airport_system
	check.call("v10 airport system exists", ap != null)
	if ap != null:
		check.call("v10 terminal exists", ap.get_node_or_null("MainAirport/Terminal") != null)
		check.call("v10 control tower exists", ap.get_node_or_null("MainAirport/ControlTower") != null)
		check.call("v10 main runway node exists", ap.get_node_or_null("MainAirport/MainRunway") != null)
		check.call("v10 island runway node exists", ap.get_node_or_null("IslandAirport/IslandRunway") != null)
		check.call("v10 lighthouse exists", ap.get_node_or_null("Lighthouse") != null)
		check.call("v10 island palms >= 40", (ap as AirportSystem).palm_count >= 40)
	else:
		for label in ["v10 terminal exists", "v10 control tower exists", "v10 main runway node exists", "v10 island runway node exists", "v10 lighthouse exists", "v10 island palms >= 40"]:
			check.call(label, false)
	# 3. Island terrain: centre high, rim beach.
	check.call("v10 island centre height > 2 m", TerrainMath.height_at(2600.0, -100.0) > 2.0)
	if world != null:
		var tint_c := world._ground_tint(2600.0, -100.0, TerrainMath.height_at(2600.0, -100.0))
		var tint_e := world._ground_tint(2985.0, -100.0, TerrainMath.height_at(2985.0, -100.0))
		check.call("v10 island centre tint is grass", tint_c.g > tint_c.r)
		check.call("v10 island edge tint is sand", tint_e.r > tint_e.g)
	else:
		check.call("v10 island centre tint is grass", false)
		check.call("v10 island edge tint is sand", false)
	# 4. Plane exists + state machine running + cruise altitude.
	check.call("v10 plane system exists", plane_system != null)
	if plane_system != null:
		check.call("v10 plane state machine running", plane_system.current_state() != "")
		check.call("v10 plane cruise min altitude > 60 m", plane_system.cruise_min_altitude() > 60.0)
		check.call("v10 ferry exists", plane_system.ferry_state() != "")
	else:
		for label in ["v10 plane state machine running", "v10 plane cruise min altitude > 60 m", "v10 ferry exists"]:
			check.call(label, false)
	# 5. Sea covers the island.
	var sea_ok := false
	if world != null:
		var sea := world.get_node_or_null("SeaWater") as MeshInstance3D
		if sea != null and sea.mesh is PlaneMesh:
			var pm := sea.mesh as PlaneMesh
			sea_ok = pm.size.x >= 1600.0 and sea.position.x - pm.size.x * 0.5 <= 2117.0 and sea.position.x + pm.size.x * 0.5 >= 3083.0
	check.call("v10 sea covers island", sea_ok)
	# 6. No road (other than the airport spur) crosses the main runway.
	var runway := Rect2(640.0, 1380.0, 520.0, 40.0)
	var bad := 0
	for seg in TerrainMath.road_segments():
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		if a == Vector2(900, 1500) and b == Vector2(900, 1400):
			continue # airport spur: ends at the runway by design
		var hit := false
		for i in range(201):
			var p := a.lerp(b, float(i) / 200.0)
			if runway.has_point(p):
				hit = true
				break
		if hit:
			bad += 1
	check.call("v10 no road crosses runway (except spur)", bad == 0)
	return out
