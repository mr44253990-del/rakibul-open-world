shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.02, 0.16, 0.28, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.10, 0.45, 0.55, 1.0);
uniform float wave_speed = 0.9;
uniform float wave_scale = 0.35;
uniform float wave_height = 0.18;

float wave(vec2 p, float t) {
	return sin(p.x * 0.35 + t * 1.3) * 0.5
		+ sin(p.y * 0.28 - t * 0.9) * 0.35
		+ sin((p.x + p.y) * 0.18 + t * 0.6) * 0.45;
}

void vertex() {
	float t = TIME * wave_speed;
	float h = wave(VERTEX.xz, t);
	VERTEX.y += h * wave_height;
	// Approximate normal from neighbouring wave samples.
	float e = 1.0;
	float hx = wave(VERTEX.xz + vec2(e, 0.0), t);
	float hz = wave(VERTEX.xz + vec2(0.0, e), t);
	NORMAL = normalize(vec3(-(hx - h) * wave_height / e, 1.0, -(hz - h) * wave_height / e));
}

void fragment() {
	vec3 view_dir = normalize(VIEW);
	float fresnel = pow(1.0 - clamp(dot(view_dir, NORMAL), 0.0, 1.0), 3.0);
	vec3 col = mix(deep_color.rgb, shallow_color.rgb, fresnel * 0.8 + 0.15);
	// v6: foam — white crest where the wave field peaks (UV-based so
	// it drifts with the waves), plus a stronger fresnel reflection.
	float foam_noise = sin(UV.x * 90.0 + TIME * 1.2) * sin(UV.y * 90.0 - TIME * 0.9);
	float foam = smoothstep(0.55, 0.95, foam_noise) * 0.35;
	col = mix(col, vec3(0.95, 0.98, 1.0), foam);
	// Sparkle from the wave normal (kept subtle so the lake never turns white).
	float sparkle = pow(clamp(dot(reflect(-view_dir, NORMAL), vec3(0.3, 0.8, 0.4)), 0.0, 1.0), 24.0);
	col += sparkle * vec3(0.9, 0.95, 1.0) * 0.25;
	ALBEDO = col;
	ROUGHNESS = 0.25;
	SPECULAR = 0.6;
	ALPHA = 0.92;
}
