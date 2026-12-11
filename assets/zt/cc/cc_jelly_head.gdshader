// 捏角色的果冻头：和 cc_toon 同一套光照（左上亮、右下暗），按界面画风规范加果冻特征：
// 底边一圈更亮更饱和的透光色、左上一块干净的白高光、边缘透光。不透明（眼睛贴在表面，半透明会排序出错）。
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;
uniform vec4 base : source_color = vec4(0.91, 0.21, 0.31, 1.0);
uniform vec3 light_dir = vec3(0.52, -0.80, -0.24);
uniform float shadow_level = 0.74;
uniform float lit_level = 1.06;
uniform float glow = 0.55;          // 底边透光
uniform float spec = 0.85;          // 白高光
uniform float bottom_y = 0.0;       // 头底边、顶边（模型自己的坐标，挂头时填）
uniform float top_y = 1.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float flash = 0.0;
varying float hy;

void vertex() {
	hy = clamp((VERTEX.y - bottom_y) / max(top_y - bottom_y, 0.001), 0.0, 1.0);
}

void fragment() {
	// 按镜头算光（光永远从画面左上来），和界面画风规范一致：左上亮面、本色、右下暗面、底边透光、左上白高光
	vec3 n = normalize(NORMAL);
	float l = dot(n, normalize(vec3(-0.55, 0.6, 0.6)));
	vec3 dark = base.rgb * vec3(0.58, 0.55, 0.68);
	vec3 lite = clamp(base.rgb * 1.12 + vec3(0.05), 0.0, 1.0);
	vec3 c = mix(dark, base.rgb, smoothstep(-0.55, -0.05, l));
	c = mix(c, lite, smoothstep(0.35, 0.7, l));
	vec3 hot = clamp(base.rgb * 1.4 + vec3(0.08, 0.06, 0.04), 0.0, 1.0);
	// 底边一圈透光
	c = mix(c, hot, glow * smoothstep(0.3, 0.02, hy));
	// 边缘透光（果冻的薄边）
	float fr = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 2.2);
	c = mix(c, hot, fr * 0.5);
	// 左上一块白高光 + 小白点
	float s1 = smoothstep(0.955, 0.975, dot(n, normalize(vec3(-0.5, 0.5, 0.71))));
	float s2 = smoothstep(0.988, 0.994, dot(n, normalize(vec3(-0.25, 0.62, 0.74))));
	c = mix(c, vec3(1.0), max(s1, s2) * spec);
	ALBEDO = mix(c * tint.rgb, vec3(1.0), flash);
}
