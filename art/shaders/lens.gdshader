shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Molded glass jewels, bumper caps and flasher domes. Light scatters through
// the body, strongest where the dome faces the viewer over the bulb.

uniform vec4 color : source_color = vec4(1.0, 0.6, 0.3, 1.0);
uniform float level : hint_range(0.0, 1.0) = 0.0;
uniform float energy = 3.0;
uniform float idle = 0.05;
uniform float clarity : hint_range(0.0, 1.0) = 0.6;
uniform sampler2D decal : source_color, filter_linear_mipmap, hint_default_transparent;
uniform float use_decal = 0.0;

varying float top_face;

void vertex() {
	top_face = smoothstep(0.8, 0.97, NORMAL.y);
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float core = pow(facing, 1.6);
	vec3 tint = color.rgb;
	vec4 print_color = texture(decal, UV);
	float printed = use_decal * print_color.a * top_face;
	ALBEDO = mix(tint * 0.2, print_color.rgb, printed);
	ROUGHNESS = mix(0.1, 0.45, printed);
	SPECULAR = mix(0.4, 0.2, printed);
	float light = idle + level * energy;
	vec3 hot = mix(tint, vec3(1.0, 0.97, 0.9), level * core * core * 0.6);
	vec3 scatter = hot * light * mix(1.0 - clarity * 0.6, 1.0, core);
	EMISSION = mix(scatter, print_color.rgb * light * 0.7, printed);
}
