// Low-contrast deck seams fade as their spacing becomes smaller on screen.

uniform vec4 base_color : source_color = vec4(0.90, 0.87, 0.84, 1.0);
uniform vec4 line_color : source_color = vec4(0.81, 0.77, 0.76, 1.0);
uniform float grid_scale : hint_range(0.25, 4.0) = 2.0;
uniform float line_width : hint_range(0.005, 0.08) = 0.018;
uniform float roughness_val : hint_range(0.1, 1.0) = 0.85;

#ifdef ROOFTOP_REFLECTIVE_FILM
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform vec4 film_bounds = vec4(1.0, -0.5, 9.0, 12.0);
#endif

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 deck_pos = world_pos.xz;
	vec2 texel = max(fwidth(deck_pos), vec2(0.0001));
	vec2 edge = abs(fract(deck_pos / grid_scale + 0.5) - 0.5) * grid_scale;
	vec2 seam = 1.0 - smoothstep(max(vec2(0.0), line_width - texel), line_width + texel, edge);
	seam *= 1.0 - smoothstep(vec2(0.025), vec2(0.17), texel);
	float top = smoothstep(0.7, 1.0, world_nrm.y);
	ALBEDO = mix(base_color.rgb, line_color.rgb, max(seam.x, seam.y) * top * 0.48);
	ROUGHNESS = roughness_val;
	METALLIC = 0.0;
#ifdef ROOFTOP_REFLECTIVE_FILM
	vec2 box = abs(deck_pos - film_bounds.xy) - film_bounds.zw;
	float inside_film = 1.0 - smoothstep(-1.6, 0.0, max(box.x, box.y));
	float patch = sin(deck_pos.x * 1.10 + deck_pos.y * 0.52)
		* sin(deck_pos.y * 1.84 - deck_pos.x * 0.25);
	float film = wetness * top * inside_film * mix(0.85, 1.0, smoothstep(-0.66, 0.72, patch));
	ALBEDO *= mix(vec3(1.0), vec3(0.55, 0.63, 0.73), film);
	ROUGHNESS = mix(roughness_val, 0.065, film);
	SPECULAR = film * 0.70;
#endif
}
