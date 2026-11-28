shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

// v9 terrain shader: the procedural albedo texture is vivid GREEN grass,
// and the vertex colour (COLOR) is a zone tint. Multiplying them makes
// sand / snow / desert read as dark green, because green * sand-tint
// is still green. This shader corrects the hue by the tint itself:
//   sandness = how much R exceeds G (sand tints are warm: R-G 0.08..0.14,
//   grass is cool: R-G about -0.16) -> blend toward sand colour.
//   white    = R and G both near 1 (snow tint 0.93/0.94) -> blend toward
//   snow white. Beach/desert are untouched by the snow test (G < 0.85).
// The normal map is deliberately skipped: SurfaceTool terrain has no
// tangents, so NORMAL_MAP would be unreliable.

uniform sampler2D albedo_tex : source_color;

// v11: world position + up-facing factor, so snow can be placed by
// height and slope (terrain mesh is at the origin, but MODEL_MATRIX
// keeps this correct for the island patch too).
varying vec3 world_pos;
varying float slope_up;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	slope_up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
}

void fragment() {
	vec3 tex = texture(albedo_tex, UV).rgb;
	vec3 tint = COLOR.rgb;
	vec3 col = tex * tint;

	float sandness = clamp((tint.r - tint.g) * 10.0, 0.0, 1.0);
	vec3 sand = vec3(0.88, 0.74, 0.45);
	col = mix(col, sand, sandness * 0.85);

	float white = smoothstep(0.85, 0.92, tint.r) * smoothstep(0.85, 0.92, tint.g);
	col = mix(col, vec3(0.93, 0.94, 0.97), white * 0.95);

	// v11 height + slope snow: high flat ground gets snow, steep
	// slopes stay bare rock. Snow line 16-24 m: the peaks (PEAK ~47 m,
	// PEAK2 ~35 m, PEAK3 ~31 m) get white summits, the city (0.3 m)
	// and desert dunes (max ~9 m) never do. Sand is excluded through
	// sandness, so beach/desert can never turn white by height.
	float snow_h = smoothstep(16.0, 24.0, world_pos.y);
	float snow_slope = smoothstep(0.45, 0.75, slope_up);
	float snow = snow_h * snow_slope * (1.0 - sandness);
	vec3 snow_col = vec3(0.94, 0.96, 1.0);
	// Faint blue where the snow starts to give way to rock.
	snow_col = mix(snow_col, vec3(0.82, 0.88, 0.97), (1.0 - snow_slope) * 0.4);
	col = mix(col, snow_col, snow * 0.95);

	ALBEDO = col;
	ROUGHNESS = mix(1.0, 0.85, snow);
	SPECULAR = 0.0;
}
