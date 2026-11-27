class_name TaxiSystem
extends Node3D
## v6 taxi — enter the yellow taxi and it autopilots you to a
## destination; the fare (distance-based) is deducted on arrival.
## Destinations are real map places; the ride uses the car's existing
## AI waypoint driving, so it follows roads instead of teleporting
## (the player is only teleported out at the destination, like
## exiting any car).

const DESTINATIONS: Array = [
	["City Center", Vector2(400, 400)],
	["Beach", Vector2(1650, 0)],
	["South Town", Vector2(1100, 1100)],
	["Hospital", Vector2(620, 620)],
	["Airport Road", Vector2(0, -1400)],
]

var taxi_car: Car = null
var player: Node3D = null
var ride_active: bool = false
var ride_dest_name: String = ""
var ride_dest: Vector2 = Vector2.ZERO
var ride_fare: int = 0
var rides_completed: int = 0
var _arrive_timer: float = 0.0

func build(p_taxi: Car, p_player: Node3D) -> void:
	taxi_car = p_taxi
	player = p_player

func nearest_destination(from: Vector2) -> Array:
	var best: Array = DESTINATIONS[0]
	var best_d := 1e9
	for d in DESTINATIONS:
		var dd := from.distance_to(d[1] as Vector2)
		if dd > 50.0 and dd < best_d:
			best_d = dd
			best = d
	return best

func start_ride() -> void:
	if taxi_car == null or ride_active:
		return
	var dest: Array = nearest_destination(Vector2(taxi_car.global_position.x, taxi_car.global_position.z))
	ride_dest_name = String(dest[0])
	ride_dest = dest[1] as Vector2
	var dist := Vector2(taxi_car.global_position.x, taxi_car.global_position.z).distance_to(ride_dest)
	ride_fare = 20 + int(dist / 10.0)
	ride_active = true
	_arrive_timer = 0.0
	taxi_car.ai_mode = true
	taxi_car.has_driver = true
	taxi_car.ai_speed = 11.0
	taxi_car.ai_waypoints = [Vector3(ride_dest.x, TerrainMath.height_at(ride_dest.x, ride_dest.y), ride_dest.y)]
	taxi_car.ai_index = 0
	Game.show_toast("Taxi ride to %s — fare $%d" % [ride_dest_name, ride_fare])

func _process(delta: float) -> void:
	if not ride_active or taxi_car == null:
		return
	var d := Vector2(taxi_car.global_position.x, taxi_car.global_position.z).distance_to(ride_dest)
	if d < 8.0:
		_arrive_timer += delta
		if _arrive_timer > 1.0:
			ride_active = false
			rides_completed += 1
			Game.money = maxi(0, Game.money - ride_fare)
			Game.show_toast("Taxi arrived at %s. Fare $%d paid." % [ride_dest_name, ride_fare])
			taxi_car.ai_mode = false
			# Hand the exit back to main (player gets out of the taxi).
			var scene := get_tree().current_scene
			if scene != null and scene.has_method("_exit_car"):
				scene._exit_car()
