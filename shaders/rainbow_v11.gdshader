shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;

// v11 rainbow arc — a vertical quad whose shader draws 7 concentric
// colour bands around a centre below the horizon, so the arc reads as
// a half-circle in the sky. Semi-transparent, fades in/out through
// the `strength` uniform (rainbow_v11.gd drives it only on a
// rain -> sun transition). Depth testing stays on, so terrain and
// buildings correctly hide the feet of the arc.

uniform float strength = 0.0; // 0..1 master fade
uniform float aspect = 1.652; // quad width / height (760 x 460)
uniform float centre_y = 0.25; // arc centre, in UV space (below horizon)
uniform float radius_inner = 0.45; // inner (violet) edge, UV units
uniform float radius_outer = 0.73; // outer (red) edge, UV units
uniform float max_alpha = 0.5;

vec3 rainbow_color(float t) {
	// t: 0 = outer red, 1 = inner violet. Chained mixes walk the
	// spectrum without needing an array uniform.
	vec3 c = vec3(1.0, 0.05, 0.15);
	c = mix(c, vec3(1.0, 0.5, 0.0), smoothstep(0.10, 0.18, t));
	c = mix(c, vec3(1.0, 0.9, 0.0), smoothstep(0.24, 0.32, t));
	c = mix(c, vec3(0.1, 0.8, 0.2), smoothstep(0.38, 0.46, t));
	c = mix(c, vec3(0.1, 0.45, 1.0), smoothstep(0.52, 0.60, t));
	c = mix(c, vec3(0.35, 0.15, 0.85), smoothstep(0.66, 0.74, t));
	c = mix(c, vec3(0.65, 0.15, 1.0), smoothstep(0.80, 0.88, t));
	return c;
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * aspect, UV.y - centre_y);
	float r = length(p);
	float band_t = (r - radius_inner) / (radius_outer - radius_inner);
	float in_band = step(0.0, band_t) * (1.0 - step(1.0, band_t));
	// Soft band edges.
	float edge = smoothstep(0.0, 0.06, band_t) * (1.0 - smoothstep(0.94, 1.0, band_t));
	// Feet of the arc fade out as they approach the horizon (bottom).
	float feet = smoothstep(-0.25, 0.05, p.y);
	float a = in_band * edge * feet * max_alpha * strength;
	ALBEDO = rainbow_color(clamp(band_t, 0.0, 1.0));
	ALPHA = a;
}
