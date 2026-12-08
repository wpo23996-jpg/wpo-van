shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

uniform vec4 color_cream : source_color = vec4(0.99, 0.91, 0.76, 1.0);
uniform vec4 color_sky   : source_color = vec4(0.54, 0.86, 0.99, 1.0);
uniform vec4 color_grout : source_color = vec4(0.58, 0.68, 0.80, 1.0);
uniform float tile_size = 2.0;
uniform float grout_width = 0.042;
uniform int pattern_mode = 0;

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
		// 灶台守卫战 (Target #3): 清爽浅蓝主地砖 + 中央奶油白走道
		bool lane = abs(world_pos.z - 2.0) < 2.2 || abs(world_pos.x) < 2.1;
		base_col = lane ? mix(color_cream.rgb, color_sky.rgb, checker * 0.08) : mix(color_sky.rgb, color_sky.rgb * 0.94, checker);
	} else if (pattern_mode == 1) {
		// 奶酪争霸 (Target #2): 暖奶油地砖 + 中心与外围浅蓝点缀砖
		bool blue_accent = (abs(cell.x) <= 1.0 && abs(cell.y) <= 1.0) || (mod(cell.x + 1.0, 4.0) == 0.0 && mod(cell.y + 1.0, 3.0) == 0.0);
		base_col = blue_accent ? color_sky.rgb : mix(color_cream.rgb, color_cream.rgb * 0.96, checker);
	} else if (pattern_mode == 3) {
		// 灶台守卫战 3D 版：整片浅蓝地砖，相邻砖深浅略有差别
		base_col = mix(color_sky.rgb, color_cream.rgb, checker * 0.55);
	} else {
		// 奶酪足球 (Target #1): 清爽薄荷绿 + 奶油黄棋盘格
		base_col = mix(color_cream.rgb, color_sky.rgb, checker);
	}

	float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	float grout_mask = 1.0 - smoothstep(grout_width * 0.5, grout_width, edge);

	ALBEDO = mix(base_col, color_grout.rgb, grout_mask * 0.45);
	if (pattern_mode == 3) {
		// 砖缝更深，砖边一圈提亮，读起来像有倒角的砖
		float bevel = smoothstep(grout_width, grout_width * 3.0, edge) - smoothstep(grout_width * 3.0, grout_width * 5.5, edge);
		ALBEDO = mix(base_col, color_grout.rgb, grout_mask * 0.85) + vec3(0.06) * bevel;
	}
	ROUGHNESS = 0.84;
	METALLIC = 0.0;
	SPECULAR = 0.05;
}
