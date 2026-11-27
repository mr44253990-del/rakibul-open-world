class_name MissionManager
extends Node3D
## GTA-style mission chain (6 missions) on the 2km map. A glowing beacon
## marks the target; the HUD shows the objective and the distance.
## Rewards are paid in $.

signal mission_completed(index: int, reward: int)

const REWARDS: Array[int] = [500, 750, 1000, 1200, 1500, 2000]

var missions: Array[Dictionary] = []
var current: int = 0
var beacon: MeshInstance3D
var beacon_ring: MeshInstance3D
var beacon_light: OmniLight3D
var target_npc: NPC = null
var player: Player = null
var cars: Array[Car] = []
var active_car: Car = null
var done: bool = false
var spin: float = 0.0


func build(p: Player, car_list: Array[Car], delivery_npc: NPC, start_index: int = 0) -> void:
	player = p
	cars = car_list
	target_npc = delivery_npc
	missions = [
		{
			"name": "Mission 1 — Drive to the checkpoint",
			"desc": "Get in the red car nearby (E), then drive to the yellow beacon in the east field.",
			"target": Vector3(750.0, 0.0, 100.0),
			"radius": 12.0,
			"needs_car": true,
		},
		{
			"name": "Mission 2 — Deliver the package to Rahim",
			"desc": "Go to Rahim and press F to hand over the package.",
			"target": Vector3.ZERO, # follows the NPC
			"radius": 4.0,
			"needs_car": false,
			"needs_npc": true,
		},
		{
			"name": "Mission 3 — Go to the lake at night",
			"desc": "At night (20:00-05:00), go to the beacon by the lake.",
			"target": Vector3(-150.0, 0.0, -520.0),
			"radius": 12.0,
			"needs_car": false,
			"needs_night": true,
		},
		{
			"name": "Mission 4 — Find the package in the jungle",
			"desc": "Find the package deep in the jungle (-550, -550).",
			"target": Vector3(-550.0, 0.0, -550.0),
			"radius": 10.0,
			"needs_car": false,
		},
		{
			"name": "Mission 5 — Deliver goods to the fair shop",
			"desc": "Go to the shop on the fair street and press F to deliver.",
			"target": Vector3(300.0, 0.0, -150.0),
			"radius": 8.0,
			"needs_car": false,
			"needs_interact": true,
		},
		{
			"name": "Mission 6 — Climb the mountain peak at night",
			"desc": "At night, climb to the mountain peak (650, -650). Cars cannot climb — go on foot.",
			"target": Vector3(650.0, 0.0, -650.0),
			"radius": 14.0,
			"needs_car": false,
			"needs_night": true,
		},
	]
	# Beacon: glowing pillar + spinning ring + light.
	beacon = MeshInstance3D.new()
	beacon.name = "MissionBeacon"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.6
	cyl.bottom_radius = 1.6
	cyl.height = 30.0
	cyl.radial_segments = 16
	beacon.mesh = cyl
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(1.0, 0.8, 0.1, 0.35)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.emission_enabled = true
	bmat.emission = Color(1.0, 0.75, 0.1)
	bmat.emission_energy_multiplier = 1.6
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beacon.material_override = bmat
	add_child(beacon)
	beacon_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 3.4
	torus.outer_radius = 4.0
	torus.rings = 24
	torus.ring_segments = 12
	beacon_ring.mesh = torus
	beacon_ring.material_override = bmat
	add_child(beacon_ring)
	beacon_light = OmniLight3D.new()
	beacon_light.light_color = Color(1.0, 0.8, 0.15)
	beacon_light.light_energy = 2.0
	beacon_light.omni_range = 25.0
	add_child(beacon_light)
	_start_mission(clampi(start_index, 0, missions.size() - 1))


func _start_mission(index: int) -> void:
	if index >= missions.size():
		done = true
		Game.set_mission("All missions complete! Congratulations! Total earned: $%d" % Game.money)
		beacon.visible = false
		beacon_ring.visible = false
		beacon_light.visible = false
		return
	current = index
	var m: Dictionary = missions[index]
	Game.set_mission("%s\n%s" % [m["name"], m["desc"]])
	Game.show_toast("New mission: %s" % m["name"])


func current_target() -> Vector3:
	if missions.is_empty():
		return Vector3.ZERO
	var m: Dictionary = missions[current]
	if m.get("needs_npc", false) and target_npc:
		return target_npc.global_position
	var t: Vector3 = m["target"]
	t.y = TerrainMath.height_at(t.x, t.z)
	return t


func _process(delta: float) -> void:
	if done or missions.is_empty():
		return
	spin += delta
	beacon_ring.rotation.y = spin * 1.5
	var target := current_target()
	beacon.position = target + Vector3(0, 15.0, 0)
	beacon_ring.position = target + Vector3(0, 0.6, 0)
	beacon_light.position = target + Vector3(0, 3.0, 0)
	# Distance from the player (or the driven car).
	var from: Vector3 = player.global_position
	if active_car and Game.driving:
		from = active_car.global_position
	var dist := Vector3(from.x, 0, from.z).distance_to(Vector3(target.x, 0, target.z))
	Game.mission_distance = dist
	var m: Dictionary = missions[current]
	var radius: float = m["radius"]
	var ok := dist < radius
	if m.get("needs_car", false):
		ok = ok and Game.driving
	if m.get("needs_night", false):
		ok = ok and Game.is_night
	if m.get("needs_npc", false) or m.get("needs_interact", false):
		ok = ok and (Input.is_action_just_pressed("interact") or Game.joy_interact_pressed)
		Game.joy_interact_pressed = false
	if ok:
		_complete_mission()


func _complete_mission() -> void:
	var reward: int = REWARDS[current]
	Game.add_money(reward)
	var s := get_tree().current_scene.get_node_or_null("SoundManager")
	if s:
		s.play_chime()
	Game.show_toast("Mission complete! +$%d" % reward)
	mission_completed.emit(current, reward)
	_start_mission(current + 1)
