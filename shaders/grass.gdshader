shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

// v9 grass blade shader: wind sway + base->tip colour gradient.
// - UV.y is the blade height factor (0 = planted base, 1 = tip), baked
//   into the procedural tuft mesh, so sway is strongest at the tip and
//   zero at the root: blades bend, they never slide across the ground.
// - Sway phase comes from the blade's WORLD position, so neighbouring
//   blades move together in travelling gusts instead of in lock-step,
//   and every MultiMesh instance gets a different phase for free.
// - ALBEDO is a base->tip gradient multiplied by the per-instance
//   COLOR (MultiMesh use_colors), which carries the zone tint:
//   bright meadow green, dark jungle green, yellow beach dune grass.

uniform vec4 base_color : source_color = vec4(0.16, 0.42, 0.10, 1.0);
uniform vec4 tip_color : source_color = vec4(0.55, 0.78, 0.25, 1.0);
uniform float wind_strength = 0.55;
uniform float wind_speed = 1.3;
uniform float gust_strength = 0.35;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp(UV.y, 0.0, 1.0);
	float bend = h * h; // tip moves most, root stays planted
	// Fast ripple (individual blades) + slow travelling gust (whole field).
	float ripple = sin(TIME * wind_speed + world_pos.x * 0.55 + world_pos.z * 0.43);
	float gust = sin(TIME * wind_speed * 0.32 + world_pos.x * 0.045 + world_pos.z * 0.06);
	float sway = (ripple * wind_strength + gust * gust_strength) * 0.16;
	VERTEX.x += sway * bend;
	VERTEX.z += sway * 0.55 * bend;
	// A little vertical bob so the field looks alive, not just tilted.
	VERTEX.y += sin(TIME * wind_speed * 0.8 + world_pos.x * 0.3) * 0.02 * bend;
}

void fragment() {
	vec3 grad = mix(base_color.rgb, tip_color.rgb, clamp(UV.y, 0.0, 1.0));
	ALBEDO = grad * COLOR.rgb;
	ROUGHNESS = 0.92;
	SPECULAR = 0.08;
}
