class_name V11Atmosphere
extends Node3D
## v11 atmosphere coordinator — builds every v11 lighting / sky /
## weather / water / life system in one call, so Main only needs:
##
##   var v11 := V11Atmosphere.new()
##   v11.name = "V11Atmosphere"
##   add_child(v11)
##   v11.build(day_night, world, player)
##
## (after day_night.build(world) and world.build(), before or after
## the other managers — order does not matter, each subsystem finds
## its own nodes). Call v11.apply_quality() after apply_settings()
## when the graphics preset changes. Nothing here touches gameplay,
## UI, weapons, vehicles, missions or any v10 system: DayNight,
## WeatherManager, WorldBuilder and Wildlife keep running exactly as
## before, and every v11 script only reads them (or the materials
## WorldBuilder already owns).
##
## No GTA logo / name / asset is used anywhere in v11.

var lighting: LightingV11 = null
var sky: SkyV11 = null
var rainbow: RainbowV11 = null
var water: WaterV11 = null
var wet_road: WetRoadV11 = null
var sky_life: SkyLifeV11 = null
var valley_fog: ValleyFogV11 = null


func build(day_night: DayNight, world: WorldBuilder, player: Node3D) -> void:
	lighting = LightingV11.new()
	lighting.name = "LightingV11"
	add_child(lighting)
	lighting.build(day_night)

	sky = SkyV11.new()
	sky.name = "SkyV11"
	add_child(sky)
	sky.build(day_night)

	rainbow = RainbowV11.new()
	rainbow.name = "RainbowV11"
	add_child(rainbow)
	rainbow.build(day_night)

	water = WaterV11.new()
	water.name = "WaterV11"
	add_child(water)
	water.build(world, day_night)

	wet_road = WetRoadV11.new()
	wet_road.name = "WetRoadV11"
	add_child(wet_road)
	wet_road.build(world)

	sky_life = SkyLifeV11.new()
	sky_life.name = "SkyLifeV11"
	add_child(sky_life)
	sky_life.build(player)

	valley_fog = ValleyFogV11.new()
	valley_fog.name = "ValleyFogV11"
	add_child(valley_fog)
	valley_fog.build(player)

	print("[V11] atmosphere built: lighting + sky + rainbow + water + wet-road + sky-life + valley-fog")


## Forward a preset change to the subsystems that scale with it.
func apply_quality() -> void:
	if lighting:
		lighting.apply_preset_quality()
	if sky:
		sky.apply_quality()
	if sky_life:
		sky_life.apply_quality()


## One-line status for logs / tours.
func status_line() -> String:
	var l := lighting.active_feature_report() if lighting else {}
	return "[V11] renderer=%s sdfgi=%s ssao=%s glow=%s fog=%s wet=%.2f rainbow=%s birds=%s" % [
		String(l.get("renderer", "?")), str(l.get("sdfgi", false)),
		str(l.get("ssao", false)), str(l.get("glow", false)),
		str(l.get("fog", false)),
		wet_road.wetness_now() if wet_road else 0.0,
		str(rainbow.rainbow_visible()) if rainbow else "false",
		str(sky_life.flock_active()) if sky_life else "false",
	]


## v11 self-checks (aggregates every subsystem). Returns
## {"ok": bool, "failures": Array}.
func self_check() -> Dictionary:
	var failures: Array[String] = []
	if not v11_selftest_check():
		failures.append("static v11 checks failed")
	for entry in [
		["lighting", lighting], ["sky", sky], ["rainbow", rainbow],
		["water", water], ["wet_road", wet_road], ["sky_life", sky_life],
		["valley_fog", valley_fog],
	]:
		var node = entry[1]
		if node == null:
			failures.append("v11 subsystem missing: %s" % String(entry[0]))
			continue
		var res: Dictionary = node.self_check()
		if not bool(res.get("ok", false)):
			for f in res.get("failures", []):
				failures.append("%s: %s" % [String(entry[0]), String(f)])
	return {"ok": failures.is_empty(), "failures": failures}


## Static checks (no scene needed): every subsystem's static check.
static func v11_selftest_check() -> bool:
	return LightingV11.v11_selftest_check() \
		and SkyV11.v11_selftest_check() \
		and RainbowV11.v11_selftest_check() \
		and WaterV11.v11_selftest_check() \
		and WetRoadV11.v11_selftest_check() \
		and SkyLifeV11.v11_selftest_check() \
		and ValleyFogV11.v11_selftest_check()
