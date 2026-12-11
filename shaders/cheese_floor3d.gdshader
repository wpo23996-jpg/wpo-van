shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
// 奶酪争霸 3D 地面（第二轮）。一块砖正好对应玩法里的一格（2×2），场地内外用不同的砖，边界一眼能看出来。
// 细节都在着色器里算，不加贴图：砖缝（带深浅和抗锯齿）、砖边倒角的受光面和背光面、每块砖轻微的深浅差、
// 细小斑点和大块的旧痕、墙脚和柜脚下的接触暗角。主光来自左前上方，倒角的亮边和暗边按这个方向安排。

uniform vec4 color_cream : source_color = vec4(0.97, 0.85, 0.61, 1.0);
uniform vec4 color_cream2 : source_color = vec4(0.94, 0.80, 0.56, 1.0);
uniform vec4 color_sky : source_color = vec4(0.38, 0.66, 0.93, 1.0);
uniform vec4 color_outer : source_color = vec4(0.86, 0.74, 0.58, 1.0);
uniform vec4 color_grout : source_color = vec4(0.55, 0.50, 0.47, 1.0);
uniform float tile_size = 2.0;
uniform float grout_width = 0.018;
uniform vec2 arena_half = vec2(12.0, 7.0);
uniform vec2 pot_cell = vec2(6.0, 3.0);
uniform float counter_front = -7.15;   // 后排柜台正面
uniform float wall_x = 13.38;          // 侧墙护墙板表面
uniform float side_counter_x = 12.25;  // 两侧柜台正面
uniform vec2 side_counter_z = vec2(-6.95, -2.9);
// 奶酪争霸 3D：蓝砖按目标图分组散布（c3_pattern），一砖对一格
uniform bool c3_pattern = false;
// 蓝砖图案按玩法格（pattern_size 米）决定，砖本身可以更小（tile_size）：一格里铺 2×2 块小砖
uniform float pattern_size = 2.0;
// 大地图：蓝砖条带按原来 12 × 7 的图案平铺到整张图（偏移让原图案仍在正中）
uniform vec2 pattern_offset = vec2(0.0, 0.0);

// 果冻主题：用户出的手绘地面贴图（assets/zt/jelly_map/floor_candy.jpg，一张图 2×2 块砖 = 4 米），
// 场地内用贴图代替算出来的砖面和砖缝；tex_tint 把贴图调成每张图自己的地面色
uniform bool use_tex = false;
uniform sampler2D floor_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tex_tint : source_color = vec4(1.0);
uniform float tex_span = 4.0;
// 照 OvenSmash / 荒野乱斗：地面不是满地方砖，而是一整片连续的地面，只有障碍物周围铺一块块砖
// patch_mask：每格一个像素（白 = 这一格铺砖），由 zt_arena 按障碍物位置生成；没给就满地铺砖
uniform bool use_patch = false;
uniform sampler2D patch_mask : filter_linear;   // 线性采样：砖区边缘和障碍物脚下的压暗都是软过渡
uniform vec2 grid_size = vec2(24.0, 13.0);
uniform sampler2D plain_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float plain_span = 8.0;

varying vec3 wp;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// 第四轮的蓝砖图案：一砖对一格（2 米）。t 是格号（x 0..11，z 0..6），金锅在 (6,3)。
// 和目标图一样：锅下一块十字形蓝砖，其余蓝砖两三块一组散在奶油色地面上
bool c3_blue(vec2 t) {
	// 照目标影片：蓝砖是连成大片的条带（左侧一竖带、中间横带、前排横带），不是零散的小块
	float x = t.x;
	if (t.y == 0.0) return (x == 1.0 || x == 2.0 || x == 8.0);
	if (t.y == 1.0) return (x == 1.0 || x == 2.0 || x == 4.0 || x == 5.0);
	if (t.y == 2.0) return ((x >= 1.0 && x <= 5.0) || x == 9.0);
	if (t.y == 3.0) return ((x >= 1.0 && x <= 6.0) || x == 9.0);
	if (t.y == 4.0) return (x == 1.0 || x == 2.0 || (x >= 6.0 && x <= 8.0));
	if (t.y == 5.0 || t.y == 6.0) return ((x >= 3.0 && x <= 7.0) || x == 9.0 || x == 10.0);
	return false;
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// 砖格与玩法格对齐：列边界在偶数 x，行边界在奇数 z
	vec2 g = vec2((wp.x + arena_half.x) / tile_size, (wp.z + arena_half.y) / tile_size);
	vec2 cell = floor(g);
	vec2 f = fract(g);
	bool inside = abs(wp.x) < arena_half.x && abs(wp.z) < arena_half.y;
	float h = hash(cell + 17.0);
	float checker = mod(cell.x + cell.y, 2.0);

	vec3 base = mix(color_cream.rgb, color_cream2.rgb, checker);
	vec2 dp = abs(cell - pot_cell);
	if (c3_pattern) {
		dp = vec2(9.0);
		vec2 pcell = floor(vec2((wp.x + arena_half.x) / pattern_size, (wp.z + arena_half.y) / pattern_size));
		if (inside && c3_blue(mod(pcell - pattern_offset, vec2(12.0, 7.0)))) {
			base = color_sky.rgb * mix(0.97, 1.03, checker);
		}
	}
	if (inside && dp.x <= 1.0 && dp.y <= 1.0) {
		// 汤锅周围 3×3 的蓝砖，和锅下的光晕呼应
		base = color_sky.rgb * (dp.x + dp.y == 0.0 ? 1.06 : 1.0);
	}
	if (!inside) {
		base = color_outer.rgb * mix(0.96, 1.0, checker);
	}
	// 每块砖的深浅、冷暖差一点点，大面积不再是两种平色
	base *= 0.965 + 0.07 * h;
	base = mix(base, base * vec3(1.03, 1.0, 0.95), hash(cell + 3.1) * 0.5);
	// 细小斑点（釉面上的杂点）和大块旧痕
	float speck = vnoise(wp.xz * 11.0);
	float wear = vnoise(wp.xz * 0.45 + 7.0);
	base *= 0.975 + 0.05 * speck;
	base *= 0.95 + 0.07 * wear;

	// 砖缝：用屏幕导数做抗锯齿，远处不闪
	vec2 aa = fwidth(g) * 0.8;
	vec2 e2 = min(f, 1.0 - f);
	float gw = grout_width;
	vec2 gm = 1.0 - smoothstep(vec2(gw) - aa, vec2(gw) + aa, e2);
	float grout = max(gm.x, gm.y);
	// 倒角：左边和前边（+z）迎光、提亮；右边和后边背光、压暗
	float bw = 0.07;
	float lit = (1.0 - smoothstep(gw, gw + bw, f.x)) + (1.0 - smoothstep(gw, gw + bw, 1.0 - f.y));
	float shade = (1.0 - smoothstep(gw, gw + bw, 1.0 - f.x)) + (1.0 - smoothstep(gw, gw + bw, f.y));
	vec3 col = base * (1.0 + 0.07 * clamp(lit, 0.0, 1.0) - 0.08 * clamp(shade, 0.0, 1.0));
	// 砖缝本身：凹下去的灰泥，靠背光一侧更暗一点
	vec3 gcol = color_grout.rgb * (0.92 + 0.08 * wear);
	col = mix(col, gcol, grout);
	if (use_tex && inside) {
		col = texture(floor_tex, (wp.xz + arena_half) / tex_span).rgb * tex_tint.rgb * (0.96 + 0.06 * wear);
		grout = 0.0;
		if (use_patch) {
			vec2 gc = (wp.xz + arena_half) / tile_size;
			// 砖区边缘：不按整格切成直角，用噪声把边缘抖成不规则的软边（像地面漫过砖块），照 OvenSmash
			vec2 muv = gc / grid_size;
			float jit = vnoise(wp.xz * 0.9) - 0.5 + (vnoise(wp.xz * 2.7 + 3.0) - 0.5) * 0.35;
			vec2 mk = texture(patch_mask, muv).rg;
			float pm = smoothstep(0.30, 0.50, mk.r + jit * 0.45);
			// 连续地面：用户出的一整片地面贴图（jelly_map/floor_plain.jpg），按 plain_span 米平铺
			vec3 plain = texture(plain_tex, (wp.xz + arena_half) / plain_span).rgb * tex_tint.rgb * (0.96 + 0.06 * wear);
			// 砖区边缘一圈压暗一点，像砖嵌在地里的一道浅缝
			float rim = smoothstep(0.30, 0.42, mk.r + jit * 0.45) * (1.0 - smoothstep(0.42, 0.62, mk.r + jit * 0.45));
			col = mix(plain, col * (1.0 - 0.10 * rim), pm);
			// 障碍物脚下压暗（Mobile 没有 SSAO，用格子遮罩假一圈环境光遮蔽）
			float ao = smoothstep(0.22, 0.55, mk.g);
			col *= 1.0 - 0.32 * ao;
		}
	}
	// 场地边界：最外一圈砖缝加宽加深，看得出能走到哪里
	vec2 bd = abs(abs(wp.xz) - arena_half);
	float edge_line = 1.0 - smoothstep(0.05, 0.09, min(abs(wp.x) <= arena_half.x + 0.1 ? bd.y : 9.0, abs(wp.z) <= arena_half.y + 0.1 ? bd.x : 9.0));
	col = mix(col, color_grout.rgb * 0.82, edge_line * 0.85);

	// 接触暗角：后排柜脚、两侧柜脚、侧墙墙脚。只压暗地面颜色，不是一块浮着的黑影
	float ao = 1.0;
	float dz = wp.z - counter_front;
	if (dz > -0.05) {
		ao *= 1.0 - 0.30 * exp(-max(dz, 0.0) / 0.32);
	}
	float ax = abs(wp.x);
	bool by_counter = wp.z > side_counter_z.x && wp.z < side_counter_z.y;
	float face = by_counter ? side_counter_x : wall_x;
	float dx = face - ax;
	if (dx > -0.05) {
		ao *= 1.0 - 0.28 * exp(-max(dx, 0.0) / 0.32);
	}
	col *= ao;

	ALBEDO = col;
	ROUGHNESS = mix(0.68, 0.95, grout);
	SPECULAR = mix(0.16, 0.04, grout);
	METALLIC = 0.0;
	AO = ao;
}
