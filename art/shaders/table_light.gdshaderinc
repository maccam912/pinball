// Shared lighting terms for every surface on the table.
// lamp_field holds colored spill from the lamps, painted top-down each frame and
// stored at 1/4 strength. shade_field is static contact occlusion on the wood.
// art is the printed playfield, used for the floor in polished reflections.

uniform sampler2D lamp_field : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D shade_field : filter_linear, repeat_disable, hint_default_white;
uniform sampler2D art : source_color, filter_linear_mipmap, repeat_disable, hint_default_black;

const vec2 TABLE_SIZE = vec2(560.0, 1000.0);
const float LAMP_RANGE = 4.0;

vec2 table_uv(vec3 world) {
	return world.xz / TABLE_SIZE;
}

vec3 lamp_spill(vec3 world) {
	vec3 light = texture(lamp_field, table_uv(world)).rgb * LAMP_RANGE;
	// The bulbs sit at the wood, so tall hardware catches less of their spill.
	return light / (1.0 + max(world.y, 0.0) * 0.016);
}

float table_shade(vec3 world) {
	return texture(shade_field, table_uv(world)).r;
}

// What a polished surface sees when its reflection ray drops to the wood: the
// printed field under the cabinet lights, plus the lamp pools on it.
vec3 floor_reflection(vec3 world, vec3 ray, float blur) {
	float t = -world.y / min(ray.y, -0.001);
	vec3 hit = world + ray * t;
	vec2 uv = table_uv(hit);
	float inside = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	vec3 wood = textureLod(art, uv, blur).rgb * mix(0.35, 1.0, table_shade(hit));
	vec3 lamps = texture(lamp_field, uv).rgb * LAMP_RANGE;
	return (wood * 0.62 + lamps * (wood + 0.12)) * inside;
}
