shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(1.0);
uniform sampler2D base_texture : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic;
uniform float normal_strength = 1.0;
uniform float roughness = 0.98;
uniform float specular = 0.5;
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);
uniform vec4 footprint_bounds;
uniform vec2 height_bounds;
uniform vec3 cushion_pose = vec3(0.0);
uniform vec3 sole_left = vec3(0.0);
uniform vec3 sole_right = vec3(0.0);

float sole_pressure(vec2 position, vec3 contact) {
	return (1.0 - smoothstep(0.04, 0.47, distance(position, contact.xy))) * contact.z;
}

void vertex() {
	float activity = abs(cushion_pose.y) + length(cushion_pose.xz) + sole_left.z + sole_right.z;
	if (activity > 0.0001) {
		vec2 footprint = (VERTEX.xz - footprint_bounds.xy) / footprint_bounds.zw;
		float rim = 1.0 - smoothstep(0.65, 1.0, length(footprint));
		float top = smoothstep(0.0, 0.69, (VERTEX.y - height_bounds.x) / height_bounds.y);
		float crown = rim * top;
		float dent = max(sole_pressure(VERTEX.xz, sole_left), sole_pressure(VERTEX.xz, sole_right));
		VERTEX.y -= crown * (cushion_pose.y + 0.32 * dent);
		VERTEX.xz += crown * cushion_pose.xz;
	}
	UV = UV * uv_scale + uv_offset;
}

void fragment() {
	ALBEDO = base_color.rgb * texture(base_texture, UV).rgb;
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = roughness;
	SPECULAR = specular;
}
