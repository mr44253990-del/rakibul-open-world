extends Node
## Global game state shared by player, HUD, missions, cars and day/night.
## Autoloaded as "Game".

var money: int = 0
var health: float = 100.0
var time_hour: float = 10.0 # 0..24, starts at 10:00
var is_night: bool = false
var night_factor: float = 0.0 # 0 = full day, 1 = full night
var speed_kmh: float = 0.0
var driving: bool = false
var mission_text: String = ""
var mission_distance: float = 0.0
var toast_text: String = ""
var paused: bool = false
var in_menu: bool = true # true while the home screen is shown

# Custom waypoint marker (set from the full map): world position + active.
var marker_active: bool = false
var marker_pos: Vector3 = Vector3.ZERO
var marker_distance: float = 0.0

# Virtual joystick / touch buttons (written by HUD, read by player & car).
var joy_vector: Vector2 = Vector2.ZERO
var joy_jump_held: bool = false
var joy_sprint_held: bool = false
var joy_interact_pressed: bool = false
var joy_enter_pressed: bool = false
var joy_punch_pressed: bool = false
var joy_crouch_held: bool = false
# v3: weather, wanted, apples, roof.
var weather_name: String = "Sunny" # Sunny / Cloudy / Rain / Storm
var weather_rain: bool = false
var weather_storm: bool = false
var weather_fog: bool = false # v5: Fog weather
var wanted: bool = false
var wanted_stars: int = 0 # 0..3
# v6: perception events (set by main when the player fires / honks).
var last_gunshot_pos: Vector3 = Vector3.ZERO
var last_gunshot_tick: int = 0
var last_horn_pos: Vector3 = Vector3.ZERO
var last_horn_tick: int = 0
var bank_balance: int = 500
var has_gun: bool = false
var ammo: int = 0
var swimming: bool = false
var indoors: bool = false
var context_pressed: bool = false
var fps: float = 0.0
var apples_eaten: int = 0
var in_car_text: bool = false
# v4-UI: driving touch inputs (written by HUD, read by Car).
var joy_steer: float = 0.0 # -1 left .. +1 right
var joy_gas_held: bool = false
var joy_brake_held: bool = false
var joy_reverse_held: bool = false
var joy_handbrake_held: bool = false
var joy_horn_pressed: bool = false
var joy_fire_held: bool = false
var joy_aim_held: bool = false
var joy_reload_pressed: bool = false
var joy_camera_pressed: bool = false
# v4-UI: weapon inventory. weapons[id] = {"owned":bool,"mag":int,"reserve":int}
var weapons: Dictionary = {
	"pistol": {"owned": false, "mag": 0, "reserve": 0},
	"smg": {"owned": false, "mag": 0, "reserve": 0},
	"rifle": {"owned": false, "mag": 0, "reserve": 0},
	"shotgun": {"owned": false, "mag": 0, "reserve": 0},
	"sniper": {"owned": false, "mag": 0, "reserve": 0},
}
var current_weapon: String = ""
var bank_history: Array[String] = []
var camera_mode: int = 0 # 0 first-person, 1 over-shoulder, 2 high-angle
var car_camera_mode: int = 0 # 0 chase, 1 driver, 2 top-down
var ui_scale: float = 1.0
var fuel: float = 100.0
var vehicle_condition: float = 100.0
var gear: String = "D"

signal weapon_changed(id: String)
signal inventory_changed()
signal bank_changed()

# Accumulated touch-look delta (written by HUD LookArea, consumed by Main).
var look_delta: Vector2 = Vector2.ZERO

signal toast_changed(text: String)
signal mission_changed(text: String)
signal marker_changed(active: bool, pos: Vector3)


func show_toast(text: String) -> void:
	toast_text = text
	toast_changed.emit(text)


func damage_player(amount: float) -> void:
	health = maxf(0.0, health - amount)


func heal_player(amount: float) -> void:
	health = minf(100.0, health + amount)


func set_mission(text: String) -> void:
	mission_text = text
	mission_changed.emit(text)


func add_money(amount: int) -> void:
	money += amount
	show_toast("+$%d  —  Total: $%d" % [amount, money])


func add_wanted(stars: int) -> void:
	wanted_stars = clampi(wanted_stars + stars, 0, 3)
	wanted = wanted_stars > 0
	if wanted_stars > 0:
		show_toast("WANTED — %d star%s! Police are coming!" % [wanted_stars, "s" if wanted_stars > 1 else ""])


func clear_wanted() -> void:
	wanted_stars = 0
	wanted = false


func set_marker(pos: Vector3) -> void:
	marker_active = true
	marker_pos = pos
	marker_changed.emit(true, pos)
	show_toast("Marker placed")


func clear_marker() -> void:
	marker_active = false
	marker_distance = 0.0
	marker_changed.emit(false, Vector3.ZERO)


const WEAPON_DEFS: Dictionary = {
	"pistol": {"name": "Pistol", "price": 300, "damage": 40.0, "mag_size": 12, "fire_interval": 0.28, "auto": false, "range": 60.0, "spread": 0.012, "pellets": 1},
	"smg": {"name": "SMG", "price": 800, "damage": 22.0, "mag_size": 30, "fire_interval": 0.09, "auto": true, "range": 50.0, "spread": 0.03, "pellets": 1},
	"rifle": {"name": "Assault Rifle", "price": 1500, "damage": 34.0, "mag_size": 30, "fire_interval": 0.11, "auto": true, "range": 90.0, "spread": 0.02, "pellets": 1},
	"shotgun": {"name": "Shotgun", "price": 1200, "damage": 18.0, "mag_size": 6, "fire_interval": 0.85, "auto": false, "range": 30.0, "spread": 0.07, "pellets": 6},
	"sniper": {"name": "Sniper Rifle", "price": 2500, "damage": 95.0, "mag_size": 5, "fire_interval": 1.2, "auto": false, "range": 200.0, "spread": 0.002, "pellets": 1},
}


func weapon_def(id: String) -> Dictionary:
	return WEAPON_DEFS.get(id, {})


func current_weapon_def() -> Dictionary:
	if current_weapon.is_empty():
		return {}
	return WEAPON_DEFS.get(current_weapon, {})


func has_any_weapon() -> bool:
	for id in weapons:
		if bool(weapons[id]["owned"]):
			return true
	return false


func buy_weapon(id: String) -> bool:
	var def: Dictionary = WEAPON_DEFS.get(id, {})
	if def.is_empty() or bool(weapons[id]["owned"]):
		return false
	var price := int(def["price"])
	if money < price:
		return false
	money -= price
	weapons[id]["owned"] = true
	weapons[id]["mag"] = int(def["mag_size"])
	weapons[id]["reserve"] = int(def["mag_size"]) * 2
	has_gun = true
	ammo = int(weapons[id]["mag"])
	if current_weapon.is_empty():
		equip_weapon(id)
	inventory_changed.emit()
	return true


func equip_weapon(id: String) -> bool:
	if id.is_empty():
		current_weapon = ""
		has_gun = false
		ammo = 0
		weapon_changed.emit("")
		return true
	if not bool(weapons.get(id, {}).get("owned", false)):
		return false
	current_weapon = id
	has_gun = true
	ammo = int(weapons[id]["mag"])
	weapon_changed.emit(id)
	return true


func reload_current_weapon() -> bool:
	if current_weapon.is_empty():
		return false
	var w: Dictionary = weapons[current_weapon]
	var def: Dictionary = WEAPON_DEFS[current_weapon]
	var need: int = int(def["mag_size"]) - int(w["mag"])
	if need <= 0 or int(w["reserve"]) <= 0:
		return false
	var take: int = mini(need, int(w["reserve"]))
	w["mag"] = int(w["mag"]) + take
	w["reserve"] = int(w["reserve"]) - take
	ammo = int(w["mag"])
	inventory_changed.emit()
	return true


func record_bank(kind: String, amount: int) -> void:
	bank_history.push_front("%s $%d — Cash $%d / Bank $%d" % [kind, amount, money, bank_balance])
	while bank_history.size() > 8:
		bank_history.pop_back()
	bank_changed.emit()
