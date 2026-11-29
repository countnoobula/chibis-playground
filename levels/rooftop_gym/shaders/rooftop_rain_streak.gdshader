shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

global uniform float rooftop_rain_amount;
varying float world_height;

void vertex() {
	world_height = MODEL_MATRIX[3].y;
	// Face the camera around the Y axis, while retaining the wind slant.
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 offset = right * (VERTEX.x - VERTEX.y * 0.16) + vec3(0.0, VERTEX.y, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + offset, 1.0);
}

void fragment() {
	float depth_fade = smoothstep(0.55, 2.0, -VERTEX.z) * (1.0 - smoothstep(9.0, 16.0, -VERTEX.z));
	float streak = (1.0 - smoothstep(0.05, 0.52, abs(UV.x - 0.5))) * sin(UV.y * PI);
	ALBEDO = vec3(0.70, 0.83, 0.97);
	ALPHA = streak * depth_fade * rooftop_rain_amount * smoothstep(-0.1, 0.65, world_height) * 0.58;
}
