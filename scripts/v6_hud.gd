class_name V6HUD
extends CanvasLayer
## v6 smart HUD strip: weather icon, traffic-jam warning, wanted level,
## current world event. A separate small panel so the v4-UI HUD is
## untouched. Updates from Game + the v6 managers each frame.

var traffic_v2: TrafficAIv2 = null
var events: WorldEvents = null
var taxi: TaxiSystem = null
var _panel: PanelContainer = null
var _label: Label = null

const WEATHER_ICONS: Dictionary = {
	"Sunny": "Sunny", "Cloudy": "Cloudy", "Rain": "Rain",
	"Heavy Rain": "Heavy Rain", "Fog": "Fog",
	"Thunderstorm": "Storm", "Storm": "Storm",
}

func build(p_traffic: TrafficAIv2, p_events: WorldEvents, p_taxi: TaxiSystem) -> void:
	traffic_v2 = p_traffic
	events = p_events
	taxi = p_taxi
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	# v6 fix: y=150 overlapped the minimap zoom buttons; y=265 sits
	# below the Quick Menu button.
	_panel.position = Vector2(-420, 265)
	_panel.custom_minimum_size = Vector2(400, 30)
	add_child(_panel)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 18)
	# v6 fix: long status lines (weather + wanted + event) were cut off
	# at the panel edge; wrap to a second line instead.
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.text = "v6 systems online"
	_panel.add_child(_label)
	_process(0.0) # populate the status line immediately (self-test reads it)

func _process(_delta: float) -> void:
	if _label == null:
		return
	_label.text = _build_status()

func _build_status() -> String:
	var jam := ""
	if traffic_v2 != null and traffic_v2.jam_active():
		jam = " | JAM AHEAD!"
	var wanted := ""
	if Game.wanted_stars > 0:
		wanted = " | WANTED " + "*".repeat(Game.wanted_stars)
	var ev := ""
	if events != null and events.current_event != "none":
		ev = " | Event: " + events.current_event
	var ride := ""
	if taxi != null and taxi.ride_active:
		ride = " | Taxi to %s ($%d)" % [taxi.ride_dest_name, taxi.ride_fare]
	# v10: no "Weather:" prefix — the HUD status panel already shows
	# "Weather: Sunny", so this strip used to duplicate it on screen.
	# The weather name itself stays, so self-tests asserting "Sunny"
	# still pass.
	return "%s%s%s%s%s" % [
		String(WEATHER_ICONS.get(Game.weather_name, Game.weather_name)),
		jam, wanted, ev, ride,
	]

func status_text() -> String:
	# Computed live (not from the label) so callers always see the
	# current state even before the next _process frame.
	return _build_status()
