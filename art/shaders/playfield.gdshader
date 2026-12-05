shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Printed birch under a clear coat. The coat is glossy enough to catch the
// cabinet strip lights; lamp pools and contact shade are painted into the wood.

#include "res://art/shaders/table_light.gdshaderinc"

uniform sampler2D print : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float coat_roughness : hint_range(0.0, 1.0) = 0.3;
uniform float coat : hint_range(0.0, 1.0) = 0.2;
uniform float shade_depth : hint_range(0.0, 1.0) = 0.82;

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 15731.743);
}

float peel_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 ink = texture(print, UV).rgb;
	float shade = mix(1.0, table_shade(world_pos), shade_depth);
	ALBEDO = ink * shade;
	// A faint orange peel in the coat keeps reflections from looking like glass.
	// Smooth cells a few units across, so it never sparkles at a distance.
	float peel = peel_noise(world_pos.xz * 0.16);
	ROUGHNESS = clamp(coat_roughness + (peel - 0.5) * 0.03, 0.05, 1.0);
	SPECULAR = coat;
	METALLIC = 0.0;
	vec3 lamps = lamp_spill(world_pos);
	EMISSION = lamps * (ink * 0.9 + 0.06) * shade;
}
