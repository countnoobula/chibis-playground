shader_type sky;
render_mode use_quarter_res_pass, disable_fog;

#include "res://levels/rooftop_gym/shaders/rooftop_clouds.gdshaderinc"
#include "res://levels/rooftop_gym/shaders/rooftop_overcast.gdshaderinc"

void sky() {
	if (AT_CUBEMAP_PASS) {
		COLOR = atmosphere(EYEDIR);
	} else if (AT_QUARTER_RES_PASS) {
		COLOR = rooftop_overcast(render_clouds(EYEDIR, rooftop_cloud_phase), EYEDIR);
	} else {
		COLOR = QUARTER_RES_COLOR.rgb;
	}
}
