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

void fragment() {
	vec3 tex = texture(albedo_tex, UV).rgb;
	vec3 tint = COLOR.rgb;
	vec3 col = tex * tint;

	float sandness = clamp((tint.r - tint.g) * 10.0, 0.0, 1.0);
	vec3 sand = vec3(0.88, 0.74, 0.45);
	col = mix(col, sand, sandness * 0.85);

	float white = smoothstep(0.85, 0.92, tint.r) * smoothstep(0.85, 0.92, tint.g);
	col = mix(col, vec3(0.93, 0.94, 0.97), white * 0.95);

	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
