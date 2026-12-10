// 捏角色着色：和英雄着色（hero_toon）同一套明暗、补光、轮廓光，让捏出来的角色和现有英雄、战斗场景是一个画风。
// 多了换色：贴图是 8×4 色块表，dye_mask / hair_mask / skin_mask 标出要换成衣服 / 头发 / 皮肤颜色的格子（每个网格各自量出来，见 cc_meta.json）。
// 换色时保留原来格子里的上下渐变（用原色亮度 ÷ 格子中心亮度），所以换完色仍有原来的明暗层次。
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 light_dir = vec3(0.52, -0.80, -0.24);
uniform float shadow_level : hint_range(0.0, 1.0) = 0.80;
uniform float lit_level : hint_range(0.5, 1.5) = 1.04;
uniform float wrap_soft : hint_range(0.0, 1.0) = 0.55;
uniform vec4 rim_color : source_color = vec4(1.0, 0.95, 0.86, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.22;
uniform float rim_power : hint_range(0.5, 8.0) = 3.0;
uniform float saturation : hint_range(0.0, 2.0) = 0.95;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform int dye_mask = 0;
uniform vec4 dye_color : source_color = vec4(1.0);
uniform int hair_mask = 0;
uniform vec4 hair_color : source_color = vec4(1.0);
uniform int skin_mask = 0;
uniform vec4 skin_color : source_color = vec4(1.0);

float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

vec3 recolor(vec3 c, vec3 ref, vec3 to) {
	float k = lum(c) / max(lum(ref), 0.04);
	return clamp(to * k, 0.0, 1.0);
}

void fragment() {
	vec3 c = texture(tex, UV).rgb;
	vec2 cell = floor(clamp(UV, 0.0, 0.9999) * vec2(8.0, 4.0));
	int ci = int(cell.x) + int(cell.y) * 8;
	vec3 ref = texture(tex, (cell + 0.5) / vec2(8.0, 4.0)).rgb;
	if (((dye_mask >> ci) & 1) == 1) {
		c = recolor(c, ref, dye_color.rgb);
	} else if (((hair_mask >> ci) & 1) == 1) {
		c = recolor(c, ref, hair_color.rgb);
	} else if (((skin_mask >> ci) & 1) == 1) {
		c = recolor(c, ref, skin_color.rgb);
	}
	float l = lum(c);
	c = mix(vec3(l), c, saturation);
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float d = dot(nw, -normalize(light_dir));
	float shade = mix(shadow_level, lit_level, smoothstep(-wrap_soft, wrap_soft, d));
	float top = clamp(nw.y, 0.0, 1.0) * 0.06;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power) * rim_strength;
	vec3 col = c * (shade + top) * tint.rgb + rim_color.rgb * rim;
	ALBEDO = mix(col, vec3(1.0), flash);
}
