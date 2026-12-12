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
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform bool use_tex = false;     // 有贴图：浅色（不鲜艳）的地方换成 base 色，鲜艳的（樱桃）保留原色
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
	if (use_tex) {
		vec3 t = texture(tex, UV).rgb;
		float mxc = max(t.r, max(t.g, t.b));
		float sat = (mxc - min(t.r, min(t.g, t.b))) / max(mxc, 0.001);
		// 浅色果冻：用贴图的明暗乘上果冻色（保留棱和果粒的明暗）；鲜艳部分照原贴图上光
		float keep = smoothstep(0.45, 0.65, sat) * smoothstep(0.64, 0.69, hy);   // 只有顶上的樱桃保留原色
		float lumt = dot(t, vec3(0.299, 0.587, 0.114));
		vec3 jel = c * clamp(0.93 + (lumt - 0.7) * 0.3, 0.84, 1.04);   // 贴图明暗只留一点，免得烤进去的果粒变成一块糊斑
		vec3 orig = t * mix(0.75, 1.08, smoothstep(-0.5, 0.5, l));
		orig = mix(orig, vec3(1.0), max(s1, s2) * spec * 0.6);
		c = mix(jel, orig, keep);
	}
	ALBEDO = mix(c * tint.rgb, vec3(1.0), flash);
}
