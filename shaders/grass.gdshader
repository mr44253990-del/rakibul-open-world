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
// - v11 player bend: GrassSystem pushes the player position into
//   `player_pos` every frame; blades within `player_bend_radius`
//   (3 m) bow away from the player and dip down, strongest at the
//   tip (same UV.y weight as the wind). Wind is untouched — the bend
//   is added after the sway, and far blades (pd >= radius) never see
//   it. Default player_pos is 100 km away, so no bend before the
//   first update.

uniform vec4 base_color : source_color = vec4(0.16, 0.42, 0.10, 1.0);
uniform vec4 tip_color : source_color = vec4(0.55, 0.78, 0.25, 1.0);
uniform float wind_strength = 0.55;
uniform float wind_speed = 1.3;
uniform float gust_strength = 0.35;
uniform vec3 player_pos = vec3(100000.0, 0.0, 100000.0);
uniform float player_bend_radius = 3.0;
uniform float player_bend_strength = 0.38;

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
	// v11: bow away from the player (within ~3 m only). The push is
	// computed in world XZ, then rotated into the blade's local space:
	// MultiMesh instances are yawed + uniformly scaled, so the local
	// push is R^-1 * world_push / horizontal_scale, with cos/sin read
	// from MODEL_MATRIX column 0 (no per-vertex matrix inverse).
	vec2 to_blade = world_pos.xz - player_pos.xz;
	float pd = length(to_blade);
	if (pd < player_bend_radius && pd > 0.001) {
		float fall = 1.0 - pd / player_bend_radius;
		vec2 push_dir = to_blade / pd;
		float push = fall * fall * player_bend_strength * bend;
		float cx = MODEL_MATRIX[0][0];
		float cz = MODEL_MATRIX[0][2];
		float hs = max(length(vec2(cx, cz)), 0.001);
		VERTEX.x += (cx * push_dir.x + cz * push_dir.y) / hs * push;
		VERTEX.z += (-cz * push_dir.x + cx * push_dir.y) / hs * push;
		// Bow down as well as aside (local Y scale is MODEL_MATRIX[1][1]).
		VERTEX.y -= fall * 0.18 * bend / max(MODEL_MATRIX[1][1], 0.2);
	}
}

void fragment() {
	vec3 grad = mix(base_color.rgb, tip_color.rgb, clamp(UV.y, 0.0, 1.0));
	ALBEDO = grad * COLOR.rgb;
	ROUGHNESS = 0.92;
	SPECULAR = 0.08;
}
