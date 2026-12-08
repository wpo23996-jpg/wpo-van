shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

// 《灶台乱斗》全模型统一明亮潮玩风着色器 (Supercell / Bright Toy-like Stylized PBR)
// 修复自阴影黑斑：将 ATTENUATION 柔和融进浅蓝紫阴影色，彻底杜绝任何模型凹陷/叶缝发黑
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_tex = true;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.58, 0.66, 0.96, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.98, 0.90, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.22;
uniform float bounce_lift : hint_range(0.0, 0.5) = 0.14;
uniform float rough_val : hint_range(0.1, 1.0) = 0.48;

void fragment() {
	vec3 base = has_tex ? texture(albedo_tex, UV).rgb : vec3(1.0);
	base *= tint_color.rgb;
	ALBEDO = base;
	ROUGHNESS = rough_val;
	METALLIC = 0.02;
	SPECULAR = 0.22;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.8);
	EMISSION = base * bounce_lift + rim_color.rgb * fres * rim_strength;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float wrap = smoothstep(-0.30, 0.60, ndl);
	float lit_f = wrap * mix(0.55, 1.0, ATTENUATION);
	vec3 lit_col = mix(shadow_tint.rgb * 0.72, vec3(1.0), lit_f);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * lit_col * 0.88;
}
