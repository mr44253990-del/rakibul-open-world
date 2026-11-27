shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform vec4 albedo : source_color = vec4(0.3, 0.6, 0.25, 1.0);
uniform float wind_strength = 0.6;
uniform float wind_speed = 1.4;

// v6 wind shader: grass tufts sway in the wind. Sway grows with the
// height of the vertex (base stays planted) and with TIME.
void vertex() {
	float sway = sin(TIME * wind_speed + VERTEX.x * 0.8 + VERTEX.z * 0.6)
		* wind_strength * 0.12 * clamp(VERTEX.y, 0.0, 1.0);
	VERTEX.x += sway;
	VERTEX.z += sway * 0.6;
}

void fragment() {
	ALBEDO = albedo.rgb * COLOR.rgb;
	ROUGHNESS = 0.95;
}
