shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

uniform vec4 color_cream : source_color = vec4(0.95, 0.89, 0.76, 1.0);
uniform vec4 color_sky   : source_color = vec4(0.56, 0.84, 0.96, 1.0);
uniform vec4 color_grout : source_color = vec4(0.46, 0.58, 0.72, 1.0);
uniform float tile_size = 2.0;
uniform float grout_width = 0.048;
uniform int pattern_mode = 0; // 0=guard(sky+cream lane), 1=cheese(cream+sky accents), 2=soccer(mint/cream checker)

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 tile_uv = world_pos.xz / tile_size;
	vec2 cell = floor(tile_uv);
	vec2 f = fract(tile_uv);
	float checker = mod(cell.x + cell.y, 2.0);
	vec3 base_col = color_cream.rgb;

	if (pattern_mode == 0) {
		// 灶台守卫战 (Ref #5): 柔和浅蓝底砖 + 中央奶油白走道
		bool lane = abs(world_pos.z) < 2.2 || abs(world_pos.x) < 2.2;
		base_col = lane ? mix(color_cream.rgb, color_sky.rgb, checker * 0.14) : mix(color_sky.rgb, color_cream.rgb, checker * 0.16);
	} else if (pattern_mode == 1) {
		// 奶酪争霸 (Ref #4): 暖奶油地砖 + 中央与四角浅蓝点缀砖
		bool blue_accent = (abs(cell.x) <= 1.0 && abs(cell.y) <= 1.0) || (mod(cell.x, 4.0) == 0.0 && mod(cell.y, 3.0) == 0.0);
		base_col = blue_accent ? color_sky.rgb : mix(color_cream.rgb, color_cream.rgb * 0.96, checker);
	} else {
		// 奶酪足球 (Ref #3): 清爽薄荷绿 + 奶油黄标准棋盘格
		base_col = mix(color_cream.rgb, color_sky.rgb, checker);
	}

	float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	float grout_mask = 1.0 - smoothstep(grout_width * 0.5, grout_width, edge);

	ALBEDO = mix(base_col, color_grout.rgb, grout_mask * 0.58);
	ROUGHNESS = 0.80;
	METALLIC = 0.0;
	SPECULAR = 0.14;
}
