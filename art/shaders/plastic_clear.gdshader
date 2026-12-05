shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;
// Smoked clear polycarbonate for the ramp. Faces seen edge-on look thicker and
// brighter, as light runs along the sheet to its rolled edges.

#include "res://art/shaders/table_light.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.45, 0.78, 0.8, 0.3);
uniform float edge_light = 0.7;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float facing = abs(dot(NORMAL, VIEW));
	float edge = pow(1.0 - facing, 2.5);
	ALBEDO = tint.rgb * 0.6;
	ROUGHNESS = 0.04;
	SPECULAR = 0.6;
	METALLIC = 0.0;
	vec3 lamps = lamp_spill(world_pos);
	EMISSION = (lamps * 0.35 + vec3(0.04, 0.07, 0.075)) * tint.rgb + tint.rgb * edge * edge_light * (0.25 + lamps * 0.4);
	ALPHA = clamp(tint.a + edge * 0.55, 0.0, 0.92);
}
