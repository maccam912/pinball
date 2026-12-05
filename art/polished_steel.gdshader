shader_type spatial;
render_mode unshaded;

// A polished sphere reflects both the printed field and the bright strips above
// the glass. This tiny environment lookup costs one sample and no screen copy.
uniform sampler2D cabinet : source_color, repeat_enable, filter_linear_mipmap;

void fragment() {
	vec3 reflected = reflect(-VIEW, normalize(NORMAL));
	vec3 world_ray = mat3(INV_VIEW_MATRIX) * reflected;
	vec2 sky_uv = vec2(atan(world_ray.x, world_ray.z) / TAU + 0.5,
			acos(clamp(world_ray.y, -1.0, 1.0)) / PI);
	vec3 reflected_color = textureLod(cabinet, sky_uv, 1.2).rgb;
	float sky = smoothstep(-0.46, -0.15, reflected.y);
	vec3 silver = mix(vec3(0.38, 0.47, 0.49), vec3(1.0, 1.0, 0.97), sky);
	float horizon = 1.0 - smoothstep(0.07, 0.28, abs(reflected.y + 0.42));
	silver = mix(silver, vec3(0.105, 0.15, 0.17), horizon * 0.77);
	silver = mix(silver, reflected_color, 0.10);
	float boxlight = smoothstep(0.70, 0.83, dot(reflected, normalize(vec3(-0.44, 0.52, 0.73))));
	silver = mix(silver, vec3(0.99, 0.985, 0.91), boxlight);
	float bounce = smoothstep(0.90, 0.99, dot(reflected, normalize(vec3(0.68, -0.52, 0.42))));
	silver = mix(silver, vec3(0.97, 0.82, 0.64), bounce * 0.80);
	float edge = pow(1.0 - max(dot(normalize(NORMAL), VIEW), 0.0), 3.2);
	ALBEDO = mix(silver, vec3(0.79, 0.88, 0.90), edge * 0.77);
}
