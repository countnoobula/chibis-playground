shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform float wetness : hint_range(0.0, 1.0);
uniform bool roof_only = false;
uniform vec3 reflection_tint = vec3(0.47, 0.61, 0.76);

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 normal = normalize(NORMAL);
	vec3 view = normalize(VIEW);
	vec3 reflected = normalize((INV_VIEW_MATRIX * vec4(reflect(-view, normal), 0.0)).xyz);
	float world_up = (INV_VIEW_MATRIX * vec4(normal, 0.0)).y;
	if (roof_only && world_up < -0.05) {
		discard;
	}
	float upward = clamp((world_up + 0.16) / 1.16, 0.0, 1.0);
	float film = mix(0.42, 1.0, upward);
	float fresnel = 1.0 - clamp(dot(normal, view), 0.0, 1.0);
	fresnel *= fresnel;
	float horizon = 1.0 - smoothstep(0.0, 0.46, abs(reflected.y - 0.11));
	float bands = sin(world_position.x * 2.3 + world_position.z * 1.8)
		* sin(world_position.x * 1.1 - world_position.z * 4.7);
	float patch = smoothstep(-0.50, 0.72, bands);
	ALBEDO = reflection_tint * (0.68 + 0.32 * horizon);
	ALPHA = wetness * film * (0.055 + horizon * 0.15 + fresnel * 0.34) * mix(0.65, 1.0, patch);
}
