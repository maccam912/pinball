shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// A polished chrome-steel ball. The cabinet environment supplies the upper
// half of its reflection. The lower half traces down to the actual printed
// field and the lamp pools on it, so the ball carries the table's colors.

#include "res://art/shaders/table_light.gdshaderinc"

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	ALBEDO = vec3(0.9, 0.91, 0.92);
	METALLIC = 1.0;
	ROUGHNESS = 0.07;
	SPECULAR = 0.5;
	vec3 view_dir = normalize(world_pos - CAMERA_POSITION_WORLD);
	vec3 n = normalize(world_normal);
	vec3 ray = reflect(view_dir, n);
	vec3 below = vec3(0.0);
	if (ray.y < 0.0) {
		// Blend out near the horizon, where the side rails and posts would sit.
		float grazing = smoothstep(0.0, 0.22, -ray.y);
		below = floor_reflection(world_pos, ray, 0.6) * grazing * 0.95;
	}
	// The lamps around the ball shine directly on its lower hemisphere.
	vec3 nearby = lamp_spill(vec3(world_pos.x, 0.0, world_pos.z)) * smoothstep(0.3, -0.6, n.y) * 0.35;
	EMISSION = below + nearby;
}
