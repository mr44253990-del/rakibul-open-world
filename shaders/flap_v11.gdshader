shader_type spatial;
render_mode unshaded, cull_disabled;

// v11 wing-flap shader for instanced birds and butterflies
// (sky_life_v11.gd). The mesh is built with wings extending along
// local +/-X and the body along local Z; vertices far from the body
// axis flap up/down with a sine wave. Per-instance phase and flap
// speed come from the MultiMesh custom data (INSTANCE_CUSTOM.x = phase,
// INSTANCE_CUSTOM.y = speed multiplier), so every bird/butterfly
// flaps out of sync. Unshaded: at 60-400 m these read as silhouettes,
// and shading would cost more than it shows.

uniform vec4 albedo_color : source_color = vec4(0.2, 0.22, 0.3, 1.0);
uniform float flap_speed = 6.0;
uniform float flap_amp = 0.55;

void vertex() {
	float phase = INSTANCE_CUSTOM.x;
	float spd = INSTANCE_CUSTOM.y;
	if (spd < 0.01) {
		spd = 1.0;
	}
	float w = abs(VERTEX.x);
	float flap = sin(TIME * flap_speed * spd + phase) * flap_amp * w;
	VERTEX.y += flap;
}

void fragment() {
	ALBEDO = albedo_color.rgb;
}
