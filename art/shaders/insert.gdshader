shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// A clear-coated playfield insert over a bulb. Unlit it reads as deep colored
// plastic. Lit, the bulb throws a hot center and the cut facets catch light.

uniform vec4 color : source_color = vec4(1.0, 0.7, 0.3, 1.0);
uniform float level : hint_range(0.0, 1.0) = 0.0;
uniform float energy = 3.2;
uniform float idle = 0.07;
uniform float facets = 14.0;

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float bulb = exp(-r * r * 2.4);
	float cut = 0.88 + 0.12 * sin(atan(c.y, c.x) * facets) * smoothstep(0.25, 0.95, r);
	float rim = smoothstep(0.78, 1.0, r);
	vec3 tint = color.rgb;
	ALBEDO = tint * 0.16 * (1.0 - rim * 0.5);
	ROUGHNESS = 0.1;
	SPECULAR = 0.65;
	vec3 hot = mix(tint, vec3(1.0, 0.96, 0.86), bulb * bulb * 0.55);
	float light = idle + level * energy;
	EMISSION = hot * light * (0.42 + 0.58 * bulb) * cut * (1.0 - rim * 0.35);
}
