class_name WeaponSystem
extends Node3D
## Real 3D weapon system: 5 code-built weapons (Pistol, SMG, Assault Rifle,
## Shotgun, Sniper), held in the player's hand (mounted on the head camera),
## with aim, fire (raycast + cone fallback), reload, recoil, muzzle flash,
## tracer + impact effects, firing/reload sounds and per-weapon ammo.
## No external weapon assets exist in the repo, so the models are built
## from primitives with distinct silhouettes, colours and sizes.

var camera: Camera3D = null
var player: Player = null
var npcs: Array = []
var sound: Node = null
var main_ref: Node = null

var mount: Node3D
var models: Dictionary = {} # id -> Node3D
var muzzles: Dictionary = {} # id -> Marker3D
var flash_light: OmniLight3D
var flash_quad: MeshInstance3D
var flash_timer: float = 0.0
var fire_timer: float = 0.0
var reload_timer: float = 0.0
var reloading: bool = false
var recoil: float = 0.0
var bob_time: float = 0.0
var tracers: Array = []
var _fire_held_prev: bool = false


func setup(p_camera: Camera3D, p_player: Player, p_npcs: Array, p_sound: Node, p_main: Node) -> void:
	camera = p_camera
	player = p_player
	npcs = p_npcs
	sound = p_sound
	main_ref = p_main
	mount = Node3D.new()
	mount.name = "WeaponMount"
	mount.position = Vector3(0.34, -0.34, -0.62)
	mount.rotation_degrees = Vector3(0, 4, 0)
	camera.add_child(mount)
	_build_all()
	flash_light = OmniLight3D.new()
	flash_light.light_color = Color(1.0, 0.8, 0.35)
	flash_light.light_energy = 0.0
	flash_light.omni_range = 6.0
	mount.add_child(flash_light)
	flash_quad = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.22, 0.22)
	flash_quad.mesh = q
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(1.0, 0.85, 0.4)
	fm.emission_enabled = true
	fm.emission = Color(1.0, 0.75, 0.3)
	fm.emission_energy_multiplier = 4.0
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	flash_quad.material_override = fm
	flash_quad.visible = false
	mount.add_child(flash_quad)
	equip(Game.current_weapon)


func _mat(color: Color, metallic: float = 0.6, rough: float = 0.45) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = rough
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material, rot_x: float = PI * 0.5) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 12
	mi.mesh = c
	mi.material_override = mat
	mi.position = pos
	mi.rotation.x = rot_x
	parent.add_child(mi)
	return mi


func _build_all() -> void:
	var dark := _mat(Color(0.12, 0.12, 0.14))
	var gunmetal := _mat(Color(0.25, 0.26, 0.3))
	var wood := _mat(Color(0.4, 0.26, 0.12), 0.1, 0.7)
	var tan := _mat(Color(0.55, 0.48, 0.32), 0.2, 0.6)
	# --- Pistol: short slide + grip. ---
	var pistol := Node3D.new()
	_box(pistol, Vector3(0.05, 0.06, 0.24), Vector3(0, 0.02, -0.08), gunmetal)
	_box(pistol, Vector3(0.045, 0.12, 0.06), Vector3(0, -0.05, 0.03), dark)
	_box(pistol, Vector3(0.02, 0.02, 0.02), Vector3(0, 0.06, -0.18), _mat(Color(0.9, 0.8, 0.2), 0.8, 0.3))
	models["pistol"] = pistol
	mount.add_child(pistol)
	# --- SMG: compact body + long magazine + stock. ---
	var smg := Node3D.new()
	_box(smg, Vector3(0.06, 0.09, 0.42), Vector3(0, 0.02, -0.12), dark)
	_box(smg, Vector3(0.04, 0.18, 0.05), Vector3(0, -0.08, -0.05), gunmetal)
	_box(smg, Vector3(0.05, 0.07, 0.12), Vector3(0, 0.0, 0.14), wood)
	_cyl(smg, 0.025, 0.2, Vector3(0, 0.02, -0.36), gunmetal)
	_box(smg, Vector3(0.03, 0.03, 0.1), Vector3(0, 0.08, -0.12), tan)
	models["smg"] = smg
	mount.add_child(smg)
	# --- Assault rifle: long barrel, handguard, stock, sight. ---
	var rifle := Node3D.new()
	_box(rifle, Vector3(0.06, 0.09, 0.5), Vector3(0, 0.02, -0.15), gunmetal)
	_box(rifle, Vector3(0.055, 0.07, 0.28), Vector3(0, 0.02, -0.32), wood)
	_cyl(rifle, 0.02, 0.3, Vector3(0, 0.03, -0.55), dark)
	_box(rifle, Vector3(0.04, 0.16, 0.05), Vector3(0, -0.07, -0.08), dark)
	_box(rifle, Vector3(0.05, 0.06, 0.16), Vector3(0, 0.01, 0.16), wood)
	_box(rifle, Vector3(0.02, 0.05, 0.08), Vector3(0, 0.09, -0.1), dark)
	models["rifle"] = rifle
	mount.add_child(rifle)
	# --- Shotgun: thick twin barrels + pump + wooden stock. ---
	var shotgun := Node3D.new()
	_cyl(shotgun, 0.035, 0.55, Vector3(0, 0.04, -0.3), gunmetal)
	_cyl(shotgun, 0.03, 0.5, Vector3(0, -0.02, -0.3), dark)
	_box(shotgun, Vector3(0.06, 0.08, 0.14), Vector3(0, 0.0, -0.12), wood)
	_box(shotgun, Vector3(0.05, 0.09, 0.2), Vector3(0, 0.0, 0.16), wood)
	_box(shotgun, Vector3(0.04, 0.14, 0.05), Vector3(0, -0.06, 0.02), dark)
	models["shotgun"] = shotgun
	mount.add_child(shotgun)
	# --- Sniper: very long barrel, scope, bipod. ---
	var sniper := Node3D.new()
	_cyl(sniper, 0.025, 0.8, Vector3(0, 0.03, -0.45), dark)
	_box(sniper, Vector3(0.06, 0.09, 0.45), Vector3(0, 0.02, -0.1), gunmetal)
	_cyl(sniper, 0.035, 0.16, Vector3(0, 0.1, -0.18), dark, 0.0)
	_box(sniper, Vector3(0.03, 0.03, 0.12), Vector3(0, 0.1, -0.05), gunmetal)
	_box(sniper, Vector3(0.05, 0.08, 0.18), Vector3(0, 0.0, 0.18), wood)
	_box(sniper, Vector3(0.03, 0.12, 0.04), Vector3(0, -0.08, -0.05), dark)
	models["sniper"] = sniper
	mount.add_child(sniper)
	# Muzzle markers (tip of each barrel) + hide all until equipped.
	var tips := {"pistol": Vector3(0, 0.02, -0.22), "smg": Vector3(0, 0.02, -0.46),
		"rifle": Vector3(0, 0.03, -0.72), "shotgun": Vector3(0, 0.04, -0.6),
		"sniper": Vector3(0, 0.03, -0.88)}
	for id in models:
		var mk := Marker3D.new()
		mk.position = tips[id]
		(models[id] as Node3D).add_child(mk)
		muzzles[id] = mk
		(models[id] as Node3D).visible = false


func equip(id: String) -> void:
	for key in models:
		(models[key] as Node3D).visible = (key == id)
	recoil = 0.0
	reloading = false
	reload_timer = 0.0


func is_equipped() -> bool:
	return not Game.current_weapon.is_empty() and bool(models.get(Game.current_weapon, null) != null) and (models[Game.current_weapon] as Node3D).visible


func start_reload() -> void:
	if reloading or Game.current_weapon.is_empty():
		return
	var w: Dictionary = Game.weapons[Game.current_weapon]
	var def: Dictionary = Game.WEAPON_DEFS[Game.current_weapon]
	if int(w["mag"]) >= int(def["mag_size"]) or int(w["reserve"]) <= 0:
		Game.show_toast("No ammo to reload!" if int(w["reserve"]) <= 0 else "Magazine already full.")
		return
	reloading = true
	reload_timer = 1.2
	if sound and sound.has_method("play_reload"):
		sound.play_reload()
	Game.show_toast("Reloading...")


func shoot() -> bool:
	# Returns true if a shot was fired (ammo spent). Called by Main and
	# by the auto-fire loop. Handles ammo, wanted, sound, flash, recoil,
	# raycast hit + cone fallback, tracer and impact.
	if Game.current_weapon.is_empty() or reloading:
		return false
	if fire_timer > 0.0:
		return false
	var w: Dictionary = Game.weapons[Game.current_weapon]
	if int(w["mag"]) <= 0:
		Game.show_toast("Out of ammo! Reload or buy more at the Gun Shop.")
		if sound and sound.has_method("play_empty_click"):
			sound.play_empty_click()
		return false
	var def: Dictionary = Game.WEAPON_DEFS[Game.current_weapon]
	fire_timer = float(def["fire_interval"])
	w["mag"] = int(w["mag"]) - 1
	Game.ammo = int(w["mag"])
	Game.inventory_changed.emit()
	if sound:
		sound.play_gunshot()
	Game.add_wanted(1)
	# Recoil + muzzle flash.
	recoil = 1.0
	flash_timer = 0.06
	flash_light.light_energy = 5.0
	var muzzle: Marker3D = muzzles[Game.current_weapon]
	flash_quad.global_position = muzzle.global_position
	flash_quad.visible = true
	# Fire pellets (shotgun fires 6).
	var any_hit := false
	var hit_point := Vector3.ZERO
	var last_to := Vector3.ZERO
	var pellets: int = int(def["pellets"])
	for i in range(pellets):
		var from := camera.global_position
		var dir := -camera.global_transform.basis.z
		var spread: float = float(def["spread"])
		dir = (dir + camera.global_transform.basis.x * randf_range(-spread, spread)
			+ camera.global_transform.basis.y * randf_range(-spread, spread)).normalized()
		var to := from + dir * float(def["range"])
		last_to = to
		var hit_npc: NPC = null
		var hit_pos := to
		var query := PhysicsRayQueryParameters3D.create(from, to)
		query.exclude = [player.get_rid()]
		query.collision_mask = 0xFFFFFFFF
		var space := camera.get_world_3d().direct_space_state
		var result := space.intersect_ray(query)
		if not result.is_empty():
			hit_pos = result["position"]
			var collider: Object = result["collider"]
			if collider is NPC:
				hit_npc = collider
		if hit_npc == null:
			# Fallback: nearest NPC in a cone in front (NPCs may have no
			# raycast-friendly shape in some builds).
			hit_npc = _cone_target(dir, float(def["range"]))
			if hit_npc:
				hit_pos = hit_npc.global_position + Vector3(0, 1.2, 0)
		if hit_npc:
			hit_npc.take_damage(float(def["damage"]))
			hit_npc.provoke(player)
			any_hit = true
			hit_point = hit_pos
			Game.show_toast("You shot %s! Health %d" % [hit_npc.npc_name, int(hit_npc.health)])
		_spawn_tracer(muzzle.global_position, hit_pos)
	_spawn_impact(hit_point if any_hit else last_to)
	if not any_hit:
		Game.show_toast("Bang! (no target in front)")
	return true


func _cone_target(dir: Vector3, max_range: float) -> NPC:
	var best: NPC = null
	var best_d := max_range
	var fwd := Vector3(dir.x, 0, dir.z).normalized()
	for n in npcs:
		if n == null or n.down_timer > 0.0:
			continue
		var to: Vector3 = n.global_position - player.global_position
		to.y = 0.0
		var d := to.length()
		if d < best_d and d > 0.01 and to.normalized().dot(fwd) > 0.45:
			best_d = d
			best = n
	return best


func _spawn_tracer(from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	if length < 0.5:
		return
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.03, 0.03, length)
	mi.mesh = b
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.9, 0.5)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.85, 0.4)
	m.emission_energy_multiplier = 3.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	get_tree().current_scene.add_child(mi)
	mi.global_position = (from + to) * 0.5
	mi.look_at_from_position(mi.global_position, to, Vector3.UP)
	tracers.append({"node": mi, "t": 0.08})


func _spawn_impact(pos: Vector3) -> void:
	if pos == Vector3.ZERO:
		return
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.12
	s.height = 0.24
	mi.mesh = s
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.8, 0.4, 0.9)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.7, 0.3)
	m.emission_energy_multiplier = 2.0
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	get_tree().current_scene.add_child(mi)
	mi.global_position = pos
	tracers.append({"node": mi, "t": 0.25})


func _process(delta: float) -> void:
	if camera == null:
		return
	fire_timer = maxf(0.0, fire_timer - delta)
	# Reload timer.
	if reloading:
		reload_timer -= delta
		mount.rotation.x = lerpf(mount.rotation.x, -0.6, delta * 8.0)
		if reload_timer <= 0.0:
			reloading = false
			mount.rotation.x = 0.0
			if Game.reload_current_weapon():
				Game.show_toast("Reloaded — %d / %d" % [Game.ammo, int(Game.weapons[Game.current_weapon]["reserve"])])
	else:
		mount.rotation.x = lerpf(mount.rotation.x, 0.0, delta * 8.0)
	# Auto-fire while held (SMG / rifle); semi-auto fires on fresh press.
	var held := Game.joy_fire_held
	var def: Dictionary = Game.current_weapon_def()
	if not Game.current_weapon.is_empty() and not reloading:
		if held and bool(def.get("auto", false)):
			shoot()
		elif held and not _fire_held_prev and not bool(def.get("auto", false)):
			shoot()
	_fire_held_prev = held
	# Aim: narrow FOV + steadier mount.
	var aiming := Game.joy_aim_held
	var target_fov := 52.0 if aiming else (58.0 if Game.camera_mode == 1 else 75.0)
	camera.fov = lerpf(camera.fov, target_fov, delta * 10.0)
	# Recoil recovery + walk bob.
	recoil = lerpf(recoil, 0.0, delta * 9.0)
	bob_time += delta * (6.0 if player and player.velocity.length() > 1.0 else 2.0)
	var bob := sin(bob_time) * 0.012 if player and player.is_on_floor() else 0.0
	mount.position = Vector3(0.34, -0.34 + bob + recoil * 0.02, -0.62 + recoil * 0.09)
	mount.rotation.z = lerpf(mount.rotation.z, deg_to_rad(4.0), delta * 8.0)
	if flash_timer > 0.0:
		flash_timer -= delta
		if flash_timer <= 0.0:
			flash_light.light_energy = 0.0
			flash_quad.visible = false
	# Fade tracers / impact puffs.
	for i in range(tracers.size() - 1, -1, -1):
		var tr: Dictionary = tracers[i]
		tr["t"] = float(tr["t"]) - delta
		if float(tr["t"]) <= 0.0:
			(tr["node"] as Node).queue_free()
			tracers.remove_at(i)
