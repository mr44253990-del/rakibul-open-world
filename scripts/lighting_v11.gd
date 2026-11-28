class_name LightingV11
extends Node3D
## v11 cinematic lighting grade + preset-driven Environment config.
##
## Renders on top of the existing DayNight cycle (NOT a second clock):
## this node runs with process_priority 10, after DayNight's _process,
## and re-grades the same sun / sky / fog the cycle already set, for
## three hero looks — 06:00 golden hour (warm low sun), 12:00 harsh
## white noon, 18:00 orange sunset. At night it leaves DayNight's
## moon/stars values alone.
##
## GI truth for this project (Godot 4.3, GL Compatibility renderer):
## SDFGI and VoxelGI do NOT run in gl_compatibility (Forward+ only /
## Forward+ + Mobile). SSAO/SSIL/SSR do not run here either. What DOES
## run: sky ambient light, directional shadow maps, glow/bloom and
## exponential + height fog. So v11 uses a "fake GI" instead: a warm
## hemisphere-style ambient lift (sky ambient energy + colour), soft
## shadows via shadow_blur, and glow. If the project ever moves to
## Forward+, renderer_capabilities() already reports the real stack
## and apply_preset_quality() will enable it — nothing else changes.
## See REMAINING-V11.md (parent report) for the UE5 features that have
## no Godot 4.3 equivalent.

const GOLDEN_SUN := Color(1.0, 0.55, 0.25)
const NOON_SUN := Color(1.0, 0.98, 0.92)
const SUNSET_SUN := Color(1.0, 0.45, 0.15)
const NOON_TOP := Color(0.10, 0.35, 0.90)
const NOON_HORIZON := Color(0.60, 0.80, 0.95)
const GOLDEN_TOP := Color(0.30, 0.38, 0.68)
const GOLDEN_HORIZON := Color(1.0, 0.52, 0.18)
const SUNSET_TOP := Color(0.28, 0.18, 0.45)
const SUNSET_HORIZON := Color(1.0, 0.48, 0.16)

var day_night: DayNight = null
var sun: DirectionalLight3D = null
var env: Environment = null
var sky_mat: ProceduralSkyMaterial = null
var renderer_method: String = "gl_compatibility"
var active_features: Dictionary = {}
var _last_quality: int = -1
var _grade_enabled: bool = true


## Renderer capability table (pure function, testable). Keys are the
## Environment properties the preset code would touch.
static func renderer_capabilities(method: String) -> Dictionary:
	var m := method.to_lower()
	if m == "forward_plus":
		return {"sdfgi": true, "voxel_gi": true, "ssao": true,
			"ssil": true, "ssr": true, "glow": true, "volumetric_fog": true}
	if m == "mobile":
		return {"sdfgi": false, "voxel_gi": true, "ssao": true,
			"ssil": false, "ssr": false, "glow": true, "volumetric_fog": false}
	# gl_compatibility (Godot 4.3): no GI / AO / SSR stack at all.
	return {"sdfgi": false, "voxel_gi": false, "ssao": false,
		"ssil": false, "ssr": false, "glow": true, "volumetric_fog": false}


## Warm-sun factor for an hour: 1.0 at 06:00 and 18:00 (sun on the
## horizon), 0.0 at noon and at night. Pure function, testable.
static func warm_factor(hour: float) -> float:
	var elevation := sin((hour - 6.0) / 12.0 * PI)
	if elevation < -0.15:
		return 0.0 # sun well below the horizon (night): no warm light
	if elevation < 0.0:
		# Civil twilight (found in the v11 tour: at 18:03 the sun is
		# just below the horizon but the sky must stay sunset-warm,
		# not snap back to noon blue): warmth fades out only by ~8.6
		# deg below the horizon. Same before sunrise (dawn glow).
		return clampf(1.0 + elevation / 0.15, 0.0, 1.0)
	# elevation == 0 (exactly 06:00 / 18:00) is full warm: the sun
	# sits on the horizon, so 1.0 - 0/0.4 = 1.0.
	return clampf(1.0 - elevation / 0.4, 0.0, 1.0)


## Sun colour for an hour: golden at 06:00, harsh white at 12:00,
## orange at 18:00. Pure function, testable.
static func sun_color_for_hour(hour: float) -> Color:
	var w := warm_factor(hour)
	if hour < 12.0:
		return NOON_SUN.lerp(GOLDEN_SUN, w)
	return NOON_SUN.lerp(SUNSET_SUN, w)


## Morning valley-mist boost for the fog density: 1.0 at 06:00, fading
## to 0 by 10:00, small trace again at dusk. Pure function, testable.
static func morning_haze_factor(hour: float) -> float:
	if hour >= 4.5 and hour <= 10.0:
		return clampf(1.0 - absf(hour - 6.0) / 4.0, 0.0, 1.0)
	if hour >= 17.5 and hour <= 19.5:
		return 0.25 * (1.0 - (hour - 17.5) / 2.0)
	return 0.0


func build(dn: DayNight) -> void:
	day_night = dn
	sun = dn.sun
	env = dn.world_env.environment
	sky_mat = dn.sky_mat
	# Detect the renderer from the project setting (RenderingServer has
	# no get_current_rendering_method() in Godot 4.3's GDScript API).
	renderer_method = String(ProjectSettings.get_setting(
		"rendering/renderer/rendering_method", "gl_compatibility"))
	active_features = renderer_capabilities(renderer_method)
	# Run AFTER DayNight._process so the grade wins over the base cycle.
	process_priority = 10
	apply_preset_quality()
	_last_quality = Settings.quality
	print("[V11 Lighting] renderer=%s features=%s" % [renderer_method, str(active_features)])


## Preset-driven Environment + shadow config. Called at build() and
## whenever Settings.quality changes (detected in _process, so a preset
## change in the menu takes effect without re-wiring Main).
func apply_preset_quality() -> void:
	var q := Settings.quality
	var caps: Dictionary = active_features
	if env == null:
		return
	# Glow: off on Low (Settings.apply_quality agrees), stronger on
	# High/Ultra. Only the glow *amount* is ours — the on/off switch
	# stays consistent with the preset system.
	if q == 0:
		env.glow_enabled = false
	else:
		env.glow_enabled = bool(caps.get("glow", true))
		env.glow_intensity = 0.35 if q == 1 else (0.5 if q == 2 else 0.65)
		env.glow_bloom = 0.1 if q < 3 else 0.15
	# GI: enable only where the renderer actually has it. On
	# gl_compatibility both stay off — the fake-GI ambient lift in
	# _grade() covers the look instead.
	if bool(caps.get("sdfgi", false)):
		env.sdfgi_enabled = q >= 2
	# Volumetric fog is Forward+ only and is not used by v11 (height
	# fog + billboard valley fog cover the look on Compatibility).
	# SSAO/SSR: only where supported; setting them is harmless in
	# Compatibility, but we record the truth in active_features.
	env.ssao_enabled = bool(caps.get("ssao", false)) and Settings.ambient_occlusion and q >= 2
	env.ssr_enabled = bool(caps.get("ssr", false)) and Settings.reflection_quality >= 2
	# Soft shadows: shadow_blur grows with the preset (best effort on
	# Compatibility — the shadow map itself is the same).
	if sun:
		sun.shadow_blur = 0.0 if q == 0 else (0.5 if q == 1 else (1.0 if q == 2 else 1.5))
	# Height fog: a low fog band hugs the valleys (density is graded
	# per-frame in _grade(); this only sets the band height).
	env.fog_height = 6.0
	_last_quality = q


func _process(_delta: float) -> void:
	if Settings.quality != _last_quality:
		apply_preset_quality()
	if not _grade_enabled or day_night == null or env == null:
		return
	_grade()


## The cinematic grade: re-tints sun / sky / fog / ambient after
## DayNight's base pass. Night is left alone (moon + stars rule).
func _grade() -> void:
	var t := Game.time_hour
	var elevation := sin((t - 6.0) / 12.0 * PI)
	if elevation <= -0.1:
		return # night: DayNight's values stand
	var w := warm_factor(t)
	var is_sunset := t >= 12.0
	# --- sun: colour + energy (warm low sun, harsh white noon).
	if sun:
		sun.light_color = sun_color_for_hour(t)
		var base_energy := sun.light_energy
		# Golden hour gets a warm boost; noon stays harsh and bright.
		sun.light_energy = base_energy * (1.0 + w * 0.15)
	# --- sky gradient: warm horizon at golden hour, deep blue at noon.
	if sky_mat:
		var top := NOON_TOP.lerp(GOLDEN_TOP if not is_sunset else SUNSET_TOP, w)
		var horizon := NOON_HORIZON.lerp(GOLDEN_HORIZON if not is_sunset else SUNSET_HORIZON, w)
		# Overcast desaturates the grade toward grey (DayNight already
		# mixes its own overcast; this keeps the v11 tint consistent).
		var overcast := 0.0
		if Game.weather_name == "Cloudy":
			overcast = 0.45
		elif Game.weather_rain:
			overcast = 0.7
		sky_mat.sky_top_color = top.lerp(Color(0.45, 0.48, 0.55), overcast)
		sky_mat.sky_horizon_color = horizon.lerp(Color(0.6, 0.62, 0.66), overcast)
		sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	# --- fog: colour follows the horizon; density gets a morning
	# valley-mist boost and a warm sunset haze. Low preset: fog is
	# off entirely (Settings) — never re-enable it here.
	if env.fog_enabled and Settings.quality > 0:
		env.fog_light_color = sky_mat.sky_horizon_color if sky_mat else env.fog_light_color
		var haze := 1.0 + morning_haze_factor(t) * 0.9 + w * 0.3
		if Game.weather_rain:
			haze *= 1.6
		elif Game.weather_fog:
			haze *= 2.2
		# DayNight sets the base density each frame; multiply it.
		env.fog_density = env.fog_density * haze
		env.fog_height_density = (0.02 * morning_haze_factor(t) + 0.004) * Settings.fog_density_factor
	# --- ambient (fake GI): warm lift at golden hour so shadowed
	# sides are not dead black; cool at noon.
	env.ambient_light_color = Color(1, 1, 1).lerp(
		Color(1.0, 0.72, 0.45) if not is_sunset else Color(1.0, 0.6, 0.35), w * 0.6)
	# --- glow blooms more at golden hour (sun bloom over the jungle).
	if env.glow_enabled:
		env.glow_intensity = (0.35 if Settings.quality == 1 else (0.5 if Settings.quality == 2 else 0.65)) * (1.0 + w * 0.4)


## Query for the self-test / HUD: what is actually running?
func active_feature_report() -> Dictionary:
	return {
		"renderer": renderer_method,
		"sdfgi": bool(active_features.get("sdfgi", false)),
		"voxel_gi": bool(active_features.get("voxel_gi", false)),
		"ssao": bool(active_features.get("ssao", false)),
		"glow": env.glow_enabled if env else false,
		"fog": env.fog_enabled if env else false,
		"shadow_blur": sun.shadow_blur if sun else 0.0,
	}


## v11 self-checks. Returns {"ok": bool, "failures": Array}.
func self_check() -> Dictionary:
	var failures: Array[String] = []
	if not v11_selftest_check():
		failures.append("static v11 checks failed")
	if sun == null or env == null or sky_mat == null:
		failures.append("lighting refs missing (sun/env/sky)")
	if renderer_method.is_empty():
		failures.append("renderer method unknown")
	return {"ok": failures.is_empty(), "failures": failures}


## Static checks (no scene needed): capability truth + hero looks.
static func v11_selftest_check() -> bool:
	var caps := renderer_capabilities("gl_compatibility")
	if bool(caps.get("sdfgi", true)) or bool(caps.get("voxel_gi", true)):
		return false # GI must be reported OFF in Compatibility
	if bool(caps.get("ssao", true)):
		return false # no SSAO in 4.3 Compatibility either
	if not bool(caps.get("glow", false)):
		return false # glow IS available
	var c6 := sun_color_for_hour(6.0)
	if not (c6.r > c6.g and c6.g > c6.b):
		return false # 06:00 must be warm (R > G > B)
	var c12 := sun_color_for_hour(12.0)
	if not (c12.r > 0.95 and c12.g > 0.95 and c12.b > 0.9):
		return false # noon must be near-white
	var c18 := sun_color_for_hour(18.0)
	if not (c18.r > c18.g and c18.g > c18.b and c18.g < 0.6):
		return false # 18:00 must be orange
	# Twilight: just after sunset / before sunrise the sky must stay
	# warm (v11 tour bug: 18:03 was noon-blue). Dawn the same.
	if warm_factor(18.1) < 0.5 or warm_factor(5.9) < 0.5:
		return false
	if warm_factor(12.0) != 0.0 or warm_factor(0.0) != 0.0:
		return false
	if morning_haze_factor(6.0) < 0.99 or morning_haze_factor(12.0) != 0.0:
		return false
	var caps_fp := renderer_capabilities("forward_plus")
	if not bool(caps_fp.get("sdfgi", false)):
		return false # Forward+ really does have SDFGI
	return true
