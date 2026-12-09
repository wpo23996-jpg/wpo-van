// 英雄角色着色：贴图里已经有原画的明暗，这里只加一层柔和的主光明暗、顶部补光和轮廓光，
// 不吃场景投影（避免帽子把脸挡黑），颜色贴近原画。所有英雄共用，参数按角色调。
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 light_dir = vec3(0.52, -0.80, -0.24);   // 和战斗场景主光同方向（世界空间）
uniform float shadow_level : hint_range(0.0, 1.0) = 0.80;  // 背光面亮度
uniform float lit_level : hint_range(0.5, 1.5) = 1.04;     // 受光面亮度
uniform float wrap_soft : hint_range(0.0, 1.0) = 0.55;     // 明暗交界的柔和度
uniform vec4 rim_color : source_color = vec4(1.0, 0.95, 0.86, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.22;
uniform float rim_power : hint_range(0.5, 8.0) = 3.0;
uniform float saturation : hint_range(0.0, 2.0) = 0.92;    // 场景后期会再提饱和度，这里先略收
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;          // 受击闪白
// 表情：0 = 用 tex（平时的脸），1 = tex_face1（如眨一只眼），2 = tex_face2（如闭眼）。由 zt_hero_face.gd 切换
uniform int face = 0;
uniform sampler2D tex_face1 : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D tex_face2 : source_color, filter_linear_mipmap, repeat_disable;
void fragment() {
	vec3 c;
	if (face == 1) { c = texture(tex_face1, UV).rgb; }
	else if (face == 2) { c = texture(tex_face2, UV).rgb; }
	else { c = texture(tex, UV).rgb; }
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, saturation);
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float d = dot(nw, -normalize(light_dir));
	float shade = mix(shadow_level, lit_level, smoothstep(-wrap_soft, wrap_soft, d));
	float top = clamp(nw.y, 0.0, 1.0) * 0.06;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power) * rim_strength;
	vec3 col = c * (shade + top) * tint.rgb + rim_color.rgb * rim;
	ALBEDO = mix(col, vec3(1.0), flash);
}
