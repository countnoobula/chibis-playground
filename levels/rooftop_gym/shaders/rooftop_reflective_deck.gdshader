shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#define ROOFTOP_REFLECTIVE_FILM
#include "res://levels/rooftop_gym/shaders/gym_grid_surface.gdshaderinc"
