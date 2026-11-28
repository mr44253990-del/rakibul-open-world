shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// v11 water: flow direction, shore foam, sun glint and rain ripples.
// The old uniforms (deep/shallow colour, wave speed/scale/height) are
// unchanged, so WorldBuilder's existing set_shader_parameter calls
// keep working. v11 additions (set by scripts/water_v11.gd):
//   flow_dir    — local XZ scroll direction (river: (0,1) along the
//                 channel, lake/sea: (0,0) so waves only drift).
//   sun_dir     — world-space direction TOWARD the sun (view-space
//                 conversion happens in vertex()).
//   sky_tint    — horizon colour from DayNight: the fresnel reflection
//                 now mirrors the real sky instead of a pale wash.
//   foam_mode   — 0 = river banks (UV.x edges), 1 = lake shore (radial
//                 UV ring), 2 = none (sea: the BeachFoam strip owns it).
//   rain_ripple — 0..1, smoothed rain amount: adds high-frequency
//                 ripple to the normals while it rains.

uniform vec4 deep_color : source_color = vec4(0.02, 0.16, 0.28, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.10, 0.45, 0.55, 1.0);
uniform float wave_speed = 0.9;
uniform float wave_scale = 0.35;
uniform float wave_height = 0.18;
uniform vec2 flow_dir = vec2(0.0, 0.0);
uniform float flow_speed = 1.0;
uniform vec3 sun_dir = vec3(0.3, 0.8, 0.4);
uniform vec4 sky_tint : source_color = vec4(0.55, 0.75, 0.9, 1.0);
uniform float sun_glint = 0.6;
uniform int foam_mode = 1;
uniform float foam_strength = 0.5;
uniform float rain_ripple = 0.0;

varying vec3 sun_dir_view;

float wave(vec2 p, float t) {
	return sin(p.x * 0.35 + t * 1.3) * 0.5
		+ sin(p.y * 0.28 - t * 0.9) * 0.35
		+ sin((p.x + p.y) * 0.18 + t * 0.6) * 0.45;
}

void vertex() {
	// Sun direction in view space (NORMAL / VIEW are view-space in
	// fragment(), so the glint dot product must be view-space too).
	sun_dir_view = (VIEW_MATRIX * vec4(normalize(sun_dir), 0.0)).xyz;
	float t = TIME * wave_speed;
	// Scroll the wave field along the flow direction (river current).
	vec2 fp = VERTEX.xz + flow_dir * TIME * flow_speed;
	float h = wave(fp, t);
	VERTEX.y += h * wave_height;
	// Approximate normal from neighbouring wave samples.
	float e = 1.0;
	float hx = wave(fp + vec2(e, 0.0), t);
	float hz = wave(fp + vec2(0.0, e), t);
	vec3 n = normalize(vec3(-(hx - h) * wave_height / e, 1.0, -(hz - h) * wave_height / e));
	// Rain ripples: fine high-frequency chop on top of the swell.
	if (rain_ripple > 0.01) {
		float r = rain_ripple;
		n.x += sin(VERTEX.x * 2.1 + TIME * 7.0) * 0.12 * r
			+ sin(VERTEX.z * 1.7 - TIME * 5.0) * 0.10 * r;
		n.z += sin(VERTEX.z * 2.3 + TIME * 6.0) * 0.12 * r
			+ sin(VERTEX.x * 1.9 - TIME * 4.0) * 0.10 * r;
		n = normalize(n);
	}
	NORMAL = n;
}

void fragment() {
	vec3 view_dir = normalize(VIEW);
	float fresnel = pow(1.0 - clamp(dot(view_dir, NORMAL), 0.0, 1.0), 3.0);
	// v11: reflection mirrors the real sky colour (fresnel), the deep
	// colour stays dominant at steep angles, so river water is rich
	// blue-green instead of a pale wash. Shallow tint is only 25%.
	vec3 col = mix(deep_color.rgb, sky_tint.rgb, fresnel * 0.65);
	col = mix(col, shallow_color.rgb, 0.25);
	// Foam: wave-crest foam plus shore foam by mode.
	float foam_noise = sin(UV.x * 90.0 + TIME * 1.2) * sin(UV.y * 90.0 - TIME * 0.9);
	float foam = smoothstep(0.55, 0.95, foam_noise) * 0.25;
	if (foam_mode == 0) {
		// River banks: foam where UV.x nears the plane edges, animated
		// along the flow (UV.y) so it drifts downstream.
		float bank = smoothstep(0.16, 0.0, min(UV.x, 1.0 - UV.x));
		float lap = 0.5 + 0.5 * sin(UV.y * 120.0 - TIME * 1.8 + UV.x * 30.0);
		foam += bank * lap * foam_strength;
	} else if (foam_mode == 1) {
		// Lake shore: foam ring where the plane meets the terrain
		// (lake radius 200 m vs plane half-size 215 m).
		float r = length(UV - vec2(0.5)) * 2.0;
		float shore = smoothstep(0.78, 0.95, r);
		float lap = 0.5 + 0.5 * sin(UV.x * 140.0 + TIME * 1.1) * sin(UV.y * 140.0 - TIME * 0.9);
		foam += shore * (0.35 + 0.65 * lap) * foam_strength;
	}
	col = mix(col, vec3(0.95, 0.98, 1.0), clamp(foam, 0.0, 0.6));
	// Sun glint: tight warm specular from the real sun direction.
	float glint = pow(clamp(dot(reflect(-view_dir, NORMAL), normalize(sun_dir_view)), 0.0, 1.0), 48.0);
	col += glint * vec3(1.0, 0.9, 0.75) * sun_glint;
	ALBEDO = col;
	ROUGHNESS = 0.22 + rain_ripple * 0.15;
	SPECULAR = 0.6;
	ALPHA = 0.92;
}
