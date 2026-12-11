shader_type spatial;
render_mode cull_back;
// 地图果冻件（用户 TRELLIS 做的 jelly_map/*.glb）用的果冻材质（2026-12-12）。
// 不做真半透明（手机上贵、排序会乱），用这几样“假”出果冻感：
//   1. 包裹光照：背光面不死黑，只是更深更饱和的同色（果冻里透出来的光）
//   2. 内部透色：越靠轮廓越亮、越偏浅（光从薄的边缘透过来），正对镜头的厚处颜色更深更浓
//   3. 卡通高光：一块边界清楚的白高光（不是塑料那种大片糊光）
//   4. 边缘光：轮廓一圈淡淡的亮边，把物件从地面里勾出来
// recolor：把贴图按明暗重新上成这张图的果冻色（0 = 用贴图原色）

uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec4 jelly_color : source_color = vec4(1.0, 0.49, 0.69, 1.0);
uniform float recolor = 0.0;
uniform float wrap = 0.30;          // 包裹光照：0 = 普通漫反射
uniform float inner_glow = 0.10;    // 内部透色强度
uniform float edge_light = 0.28;    // 轮廓透光
uniform float spec_size = 0.93;     // 高光大小（越接近 1 越小）
uniform float spec_power = 0.85;
uniform float cut_below = -100.0;   // 世界高度低于它的部分不画（方块自带的底盘沉到地下后丢掉）
varying float world_y;
uniform float kill_white = 0.0;      // 1 = 贴图里画死的白高光换成 kill_white_to（有的贴图高光形状像笑脸）
uniform vec4 kill_white_to : source_color = vec4(0.36, 0.19, 0.12, 1.0);

uniform float breathe = 0.018;   // 果冻待机轻轻起伏（每块相位不同），场景不再是死的

void vertex() {
	vec3 org = MODEL_MATRIX[3].xyz;
	float ph = TIME * 2.2 + org.x * 0.83 + org.z * 1.37;
	float k = sin(ph) * breathe;
	// 只在模型自己的坐标里压扁/拉高（底部不动，保持贴地）
	VERTEX.y *= 1.0 + k;
	VERTEX.xz *= 1.0 - k * 0.5;
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	if (world_y < cut_below) {
		discard;
	}
	vec3 c = texture(tex, UV).rgb;
	float l = dot(c, vec3(0.30, 0.59, 0.11));
	float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
	c = mix(c, kill_white_to.rgb, kill_white * smoothstep(0.14, 0.24, l) * (1.0 - smoothstep(0.20, 0.32, sat)));   // 贴图按线性色读进来：sRGB 0.7 的白约等于线性 0.45
	l = dot(c, vec3(0.30, 0.59, 0.11));
	// 只给果冻本体（贴图里偏粉红的像素）换色；奶油底盘、樱桃梗、白高光不动
	vec3 rc = jelly_color.rgb * clamp(l / 0.62, 0.45, 1.35);
	float jelly_px = smoothstep(0.10, 0.28, c.r - c.g);
	c = mix(c, rc, recolor * jelly_px);
	ALBEDO = c;
	ROUGHNESS = 0.35;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, 2.2);
	// 透色：厚处更浓（饱和），薄边更浅更亮
	vec3 deep = c * c * 1.15;
	vec3 thin = mix(c, vec3(1.0), 0.45);
	EMISSION = mix(deep, thin, rim) * inner_glow + thin * rim * edge_light;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float d = clamp((ndl + wrap) / (1.0 + wrap), 0.0, 1.0);
	// 背光面偏向更饱和的本色，不发灰
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR;
	vec3 h = normalize(LIGHT + VIEW);
	float s = smoothstep(spec_size, spec_size + 0.025, dot(NORMAL, h));
	SPECULAR_LIGHT += s * spec_power * ATTENUATION * LIGHT_COLOR;
}
