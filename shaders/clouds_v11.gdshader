shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;

// v11 procedural cloud dome — layered FBM clouds on a sky sphere, NOT
// billboards. The dome is transparent where there are no clouds, so the
// ProceduralSkyMaterial gradient, the v10 stars and the Milky Way all
// show through untouched. At night the clouds fade to almost nothing
// (night_factor) so the night sky stays exactly as v10 built it.
// The dome follows the camera (sky_v11.gd) and renders after the stars
// (render_priority 10) so clouds correctly occlude stars and the moon.

uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float night_factor = 0.0; // 0 = day, 1 = deep night
uniform float sunset_factor = 0.0; // 0..1 golden-hour strength
uniform float cloud_coverage = 0.55; // 0..1, preset + weather driven
uniform float cloud_opacity = 0.9;
uniform vec3 sunset_tint : source_color = vec3(1.0, 0.55, 0.25);
uniform vec2 wind_dir = vec2(1.0, 0.15);
uniform float wind_speed = 0.008;
uniform float time_sec = 0.0;

varying vec3 dir;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.3, 9.1);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	// Sphere mesh is centred on the camera: local VERTEX is the sky
	// direction for this fragment.
	dir = VERTEX;
}

void fragment() {
	vec3 d = normalize(dir);
	if (d.y < 0.015) {
		discard;
	}
	// Planar projection: clouds look like a layer above, not a sphere
	// painted on the dome. The +0.28 keeps the zenith from stretching.
	vec2 cuv = d.xz / (d.y + 0.28);
	vec2 drift = wind_dir * time_sec * wind_speed;
	// Two layers: low cumulus puffs + high wispy cirrus.
	float low = fbm(cuv * 0.55 + drift);
	float high = fbm(cuv * 1.4 + drift * 1.7 + vec2(31.7, 11.3));
	float cover = clamp(cloud_coverage, 0.0, 0.95);
	float a_low = smoothstep(cover, cover + 0.18, low);
	float a_high = smoothstep(0.62, 0.85, high) * 0.45;
	float a = clamp(a_low + a_high, 0.0, 1.0);
	// Clouds dissolve into distance haze near the horizon.
	a *= smoothstep(0.015, 0.18, d.y);
	// Night: almost invisible, so stars / Milky Way stay visible.
	a *= (1.0 - night_factor * 0.92);
	a *= cloud_opacity;

	// Colour: bright white tops, grey underneath (thicker = darker),
	// warm orange near the sun at golden hour, faint moonlit blue at night.
	vec2 dxz = d.xz;
	dxz /= max(length(dxz), 0.001);
	vec3 sun_h = vec3(sun_dir.x, 0.0, sun_dir.z);
	sun_h /= max(length(sun_h), 0.001);
	float sun_side = max(dot(dxz, sun_h.xz), 0.0);
	float sunset_amt = sunset_factor * pow(sun_side, 2.0) * (1.0 - d.y);
	vec3 col = mix(vec3(1.0), vec3(0.72, 0.78, 0.9), (1.0 - low) * 0.35);
	col = mix(col, sunset_tint, clamp(sunset_amt, 0.0, 1.0) * 0.85);
	col *= 1.0 - night_factor * 0.85;
	col = mix(col, vec3(0.12, 0.14, 0.22), night_factor * 0.8);

	ALBEDO = col;
	ALPHA = a;
}
