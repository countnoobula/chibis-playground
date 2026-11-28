shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://features/water/shaders/water_caustics.gdshaderinc"
#include "res://features/water/shaders/river_obstacle_foam.gdshaderinc"

uniform vec4 shallow_color : source_color = vec4(0.42, 0.94, 0.88, 1.0);
uniform vec4 deep_color : source_color = vec4(0.04, 0.52, 0.64, 1.0);
uniform vec4 foam_color : source_color = vec4(0.92, 1.0, 0.94, 1.0);
uniform float surface_opacity : hint_range(0.0, 1.0) = 0.34;
uniform float wave_height : hint_range(0.0, 0.04) = 0.008;
uniform float refraction_strength : hint_range(0.0, 0.03) = 0.005;
uniform float shoreline_width : hint_range(0.05, 2.0) = 0.32;
uniform float shore_wave_strength : hint_range(0.0, 1.0) = 0.0;
uniform float shore_wave_scale : hint_range(1.0, 16.0) = 7.0;
uniform float shore_wave_speed : hint_range(0.0, 1.5) = 0.24;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;

varying vec3 local_position;
varying vec3 world_position;

void vertex() {
	local_position = VERTEX;
	float wave_a = sin(VERTEX.x * 1.35 + VERTEX.z * 0.81 + TIME * 0.75);
	float wave_b = sin(VERTEX.z * 2.15 - VERTEX.x * 0.57 - TIME * 0.92);
	VERTEX.y += (wave_a * 0.58 + wave_b * 0.42) * wave_height;
	NORMAL = normalize(vec3(-cos(VERTEX.x * 1.35 + TIME * 0.75) * wave_height * 0.7, 1.0, -cos(VERTEX.z * 2.15 - TIME * 0.92) * wave_height * 0.7));
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float linear_view_depth(float raw_depth, vec2 uv, mat4 inverse_projection) {
	vec4 view_position = inverse_projection * vec4(uv * 2.0 - 1.0, raw_depth, 1.0);
	view_position.xyz /= max(view_position.w, 0.00001);
	return -view_position.z;
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	// The Mobile renderer uses reverse-Z: a cleared sky depth is close to zero.
	float center_raw_depth = texture(depth_texture, SCREEN_UV).r;
	float water_view_depth = -VERTEX.z;
	float thickness = water_depth;
	if (center_raw_depth > 0.00001) {
		thickness = max(linear_view_depth(center_raw_depth, SCREEN_UV, INV_PROJECTION_MATRIX) - water_view_depth, 0.0);
	}
	float depth_weight = smoothstep(0.06, max(water_depth, 0.07), thickness);
	vec2 outline_info = water_outline_info(world_position.xz);
	float outline_distance = outline_info.y;
	float shore_by_geometry = smoothstep(0.0, max(shoreline_width, 0.001), outline_distance);
	float shore_by_depth = smoothstep(0.015, 0.24, thickness);
	float shore_weight = min(shore_by_geometry, shore_by_depth);
	float surface_side_weight = FRONT_FACING ? 1.0 : 0.0;
	float shoreline_wave_activity = 0.0;
	float shoreline_wave_sine = 0.0;
	float shoreline_wave_crest = 0.0;
	vec2 shore_screen_direction = vec2(0.0);
	if (shore_wave_strength > 0.001) {
		float shoreline_edge_band = 1.0 - smoothstep(
			max(shoreline_width * 0.35, 0.06),
			max(shoreline_width * 2.8, 0.32),
			outline_distance
		);
		float shallow_wave_depth = smoothstep(0.025, 0.12, thickness) *
			(1.0 - smoothstep(0.55, 1.15, thickness));
		shoreline_wave_activity = shoreline_edge_band * shallow_wave_depth *
			clamp(outline_info.x, 0.0, 1.0) * surface_side_weight * shore_wave_strength;
		float shoreline_wave_phase = outline_distance * shore_wave_scale +
			TIME * shore_wave_speed * shore_wave_scale +
			0.18 * sin(dot(world_position.xz, vec2(0.71, 0.53)) * shore_wave_scale * 0.45 + TIME * 0.34);
		shoreline_wave_sine = sin(shoreline_wave_phase);
		shoreline_wave_crest = pow(max(shoreline_wave_sine, 0.0), 6.0) * shoreline_wave_activity;
		vec2 shore_distance_gradient = vec2(dFdx(outline_distance), dFdy(outline_distance));
		shore_screen_direction = shore_distance_gradient / max(length(shore_distance_gradient), 0.0001);
		float shoreline_wave_slope = cos(shoreline_wave_phase) * shoreline_wave_activity * 0.03;
		NORMAL = normalize(NORMAL + vec3(shore_screen_direction * shoreline_wave_slope, 0.0));
	}
	float wave = sin(local_position.x * 2.4 + local_position.z * 1.8 + TIME * 0.8) +
		sin(local_position.z * 3.2 - local_position.x * 0.7 - TIME * 0.95);
	float crest = pow(clamp(wave * 0.5, 0.0, 1.0), 7.0);
	vec2 ripple = water_wave_warp(local_position.xz * 2.35, TIME * water_caustic_speed);
	float obstacle_foam = 0.0;
	if (FRONT_FACING && obstacle_foam_strength > 0.001) {
		obstacle_foam = river_obstacle_foam(world_position.xz, thickness, shore_by_geometry, TIME);
	}
	vec3 water_color = mix(shallow_color.rgb, deep_color.rgb, depth_weight * 0.84);
	vec3 screen_center = texture(screen_texture, SCREEN_UV).rgb;
	vec2 shoreline_ripple = shore_screen_direction * shoreline_wave_sine * 0.20 * shoreline_wave_activity;
	vec2 offset = ripple + NORMAL.xy * 0.18 + shoreline_ripple;
	vec2 refracted_uv = clamp(SCREEN_UV + offset * refraction_strength * shore_weight, vec2(0.001), vec2(0.999));
	float refracted_raw_depth = texture(depth_texture, refracted_uv).r;
	bool refracted_behind_water = refracted_raw_depth <= 0.00001;
	if (!refracted_behind_water) {
		float refracted_view_depth = linear_view_depth(refracted_raw_depth, refracted_uv, INV_PROJECTION_MATRIX);
		refracted_behind_water = refracted_view_depth > water_view_depth + 0.025;
	}
	vec3 refracted_color = screen_center;
	if (refracted_behind_water) {
		refracted_color = texture(screen_texture, refracted_uv).rgb;
	}
	vec3 color = mix(water_color, refracted_color * vec3(0.79, 1.02, 1.04), 0.25 * shore_weight);
	color = mix(color, foam_color.rgb, crest * (0.18 + 0.20 * shore_weight));
	color *= 1.0 + shoreline_wave_sine * shoreline_wave_activity * 0.025;
	color = mix(color, foam_color.rgb, shoreline_wave_crest * 0.25);
	color = mix(color, foam_color.rgb, obstacle_foam * 0.51);
	float output_alpha = surface_opacity * mix(0.20, 1.0, shore_weight);
	output_alpha = clamp(output_alpha + shoreline_wave_crest * 0.07 + obstacle_foam * 0.30, 0.0, 1.0);
	float output_roughness = 0.38;
	float output_specular = 0.16;
	vec3 emission = foam_color.rgb * crest * (0.025 + 0.04 * (1.0 - shore_weight));
	emission += foam_color.rgb * shoreline_wave_crest * 0.042;
	emission += foam_color.rgb * obstacle_foam * 0.095;
	if (!FRONT_FACING) {
		float underside_wave = 0.5 + 0.5 * sin(local_position.x * 1.2 + local_position.z * 1.9 + TIME * 0.65);
		float underside_net = water_voronoi_caustic(
			local_position.xz * 2.35 + ripple * 1.55 + vec2(TIME * 0.12, -TIME * 0.09), TIME * 0.42
		);
		float glint = underside_net * (0.64 + 0.36 * underside_wave);
		vec3 warm_glint = water_caustic_color.rgb * (0.035 + 0.28 * glint);
		color = mix(color, deep_color.rgb + foam_color.rgb * (0.035 + 0.13 * underside_wave), 0.32);
		color += warm_glint;
		output_alpha = max(output_alpha, 0.43 * shore_by_geometry);
		output_roughness = 0.78;
		output_specular = 0.035;
		emission += water_caustic_color.rgb * glint * 0.13;
	}
	ALBEDO = color;
	ALPHA = output_alpha;
	ROUGHNESS = output_roughness;
	SPECULAR = output_specular;
	EMISSION = emission;
}



