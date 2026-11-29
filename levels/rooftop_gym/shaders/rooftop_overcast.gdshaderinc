global uniform float rooftop_rain_amount;

vec3 rooftop_overcast(vec3 sky_color, vec3 ray) {
	float brightness = dot(sky_color, vec3(0.2126, 0.7152, 0.0722));
	float high_sky = smoothstep(-0.08, 0.55, ray.y);
	vec3 slate = mix(vec3(0.64, 0.69, 0.76), vec3(0.42, 0.49, 0.60), high_sky);
	return mix(sky_color, slate * (0.02 + 0.69 * brightness), rooftop_rain_amount);
}
