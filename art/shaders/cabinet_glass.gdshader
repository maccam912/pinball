shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_back, shadows_disabled;
// The playfield glass. It only adds faint reflections: a soft wash of the
// backbox glow near the top, two diffuse strip highlights and fine dust.

uniform vec4 backbox : source_color = vec4(1.0, 0.55, 0.32, 1.0);
uniform float strength = 1.0;

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 t = world_pos.xz / vec2(560.0, 1000.0);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float glow = exp(-t.y * 5.5) * 0.05;
	float streak = smoothstep(0.12, 0.0, abs(t.x - 0.18 - t.y * 0.55)) * 0.022;
	streak += smoothstep(0.05, 0.0, abs(t.x - 0.80 + t.y * 0.30)) * 0.012;
	float dust = step(0.9985, hash(floor(world_pos.xz * 1.3))) * 0.05;
	vec3 color = backbox.rgb * glow + vec3(0.75, 0.86, 0.9) * (streak + dust) + vec3(0.5, 0.6, 0.65) * fresnel * 0.08;
	ALBEDO = color * strength;
}
