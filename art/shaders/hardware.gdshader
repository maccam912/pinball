shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Metal, plastic, rubber and lacquered wood on the table. Lamp spill lights the
// part from below. Polished parts also reflect the printed field beneath them.

#include "res://art/shaders/table_light.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
// Printed parts (apron cards) carry their artwork here, mapped by UV.
uniform bool use_map = false;
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.5;
uniform float specular : hint_range(0.0, 1.0) = 0.5;
// Streaks along the swept length (UV.x) for brushed or drawn metal.
uniform float brushed : hint_range(0.0, 1.0) = 0.0;
// How strongly the wood shows in the part's reflections.
uniform float floor_mirror : hint_range(0.0, 1.0) = 0.0;
uniform vec4 emission : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;
uniform float lamp_gain = 1.0;
uniform float contact = 1.0;
// Translucent plastics glow at their edges from the GI bulbs under them.
uniform float edge_glow = 0.0;
// Slingshot rubbers flex by this offset, weighted by vertex color.
uniform vec3 kick = vec3(0.0);

varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	VERTEX += kick * COLOR.r;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 base = albedo.rgb;
	if (use_map) {
		base *= texture(albedo_map, UV).rgb;
	}
	float rough = roughness;
	if (brushed > 0.0) {
		float streak = noise(vec2(UV.x * 0.05, UV.y * 11.0)) * 0.65 + noise(vec2(UV.x * 0.013, UV.y * 37.0)) * 0.35;
		rough = clamp(rough + (streak - 0.5) * 0.24 * brushed, 0.03, 1.0);
		base *= 1.0 + (streak - 0.5) * 0.18 * brushed;
	}
	ALBEDO = base;
	METALLIC = metallic;
	ROUGHNESS = rough;
	SPECULAR = specular;
	float low = 1.0 - smoothstep(0.0, 16.0, world_pos.y);
	float occlusion = 1.0 - 0.42 * contact * low;
	occlusion *= mix(1.0, table_shade(world_pos), 0.5 * low * contact);
	AO = occlusion;
	AO_LIGHT_AFFECT = 0.35;
	vec3 lamps = lamp_spill(world_pos) * lamp_gain;
	vec3 lit_by_lamps = lamps * mix(base * 0.9, base * 0.45 + 0.08, metallic) * (0.65 + 0.35 * abs(world_normal.y));
	vec3 glow = emission.rgb * emission_energy;
	if (edge_glow > 0.0) {
		float rim = 1.0 - abs(dot(NORMAL, VIEW));
		glow += base * lamps * edge_glow * (0.35 + rim * rim);
	}
	if (floor_mirror > 0.0) {
		vec3 view_dir = normalize(world_pos - CAMERA_POSITION_WORLD);
		vec3 ray = reflect(view_dir, normalize(world_normal));
		if (ray.y < 0.0) {
			float fresnel = 0.55 + 0.45 * pow(1.0 - max(dot(-view_dir, world_normal), 0.0), 3.0);
			glow += floor_reflection(world_pos, ray, 2.0 + rough * 6.0) * base * floor_mirror * fresnel;
		}
	}
	EMISSION = glow + lit_by_lamps * occlusion;
}
