shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

uniform vec4 shadow_color : source_color = vec4(0.24, 0.34, 0.68, 1.0);
uniform float shadow_alpha : hint_range(0.0, 1.0) = 0.26;

void fragment() {
	ALBEDO = shadow_color.rgb;
	ALPHA = 0.0;
}

void light() {
	float sh = 1.0 - ATTENUATION;
	DIFFUSE_LIGHT += shadow_color.rgb * sh;
	ALPHA = clamp(max(ALPHA, sh * shadow_alpha), 0.0, shadow_alpha);
}
