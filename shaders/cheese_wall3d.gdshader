shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_disabled;
// 奶酪争霸 3D 墙面（第二轮）：tiled = false 是抹灰墙，上浅下深、墙脚压暗、带极轻的颗粒；
// tiled = true 是台面上方的釉面砖背板，横向错缝的长条砖、浅色砖缝、略有光泽。按世界坐标算，合并网格也能用。

uniform vec4 base_color : source_color = vec4(0.99, 0.93, 0.80, 1.0);
uniform bool tiled = false;
uniform vec4 grout_color : source_color = vec4(0.80, 0.84, 0.88, 1.0);
uniform vec2 brick = vec2(0.50, 0.25);
// 补光：主光从左前方来，左侧墙的内表面背光，只剩环境光会发灰发蓝。给墙面一点自身的暖色补光
uniform float fill = 0.32;

varying vec3 wp;
varying vec3 wn;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// 墙面上的二维坐标：侧墙用 z，后墙用 x
	vec2 p = abs(wn.x) > 0.5 ? vec2(wp.z, wp.y) : vec2(wp.x, wp.y);
	vec3 col = base_color.rgb;
	float rough = 0.85;
	float spec = 0.1;
	if (tiled) {
		vec2 q = p / brick;
		float row = floor(q.y);
		q.x += mod(row, 2.0) * 0.5;
		vec2 cell = floor(q);
		vec2 f = fract(q);
		vec2 aa = fwidth(q) * 0.8;
		vec2 gw = vec2(0.035, 0.07);
		vec2 e2 = min(f, 1.0 - f);
		vec2 gm = 1.0 - smoothstep(gw - aa, gw + aa, e2);
		float grout = max(gm.x, gm.y);
		col *= 0.96 + 0.07 * hash(cell);
		// 砖面上沿一道高光、下沿一道暗边，读起来像有厚度的釉面砖
		col *= 1.0 + 0.06 * (1.0 - smoothstep(0.0, 0.25, 1.0 - f.y)) - 0.05 * (1.0 - smoothstep(0.0, 0.2, f.y));
		col = mix(col, grout_color.rgb * 0.9, grout);
		rough = mix(0.32, 0.9, grout);
		spec = mix(0.45, 0.05, grout);
	} else {
		// 抹灰墙：上亮下暗一点，墙脚 0.6 米内再压暗，表面有很轻的颗粒
		col *= 0.92 + 0.08 * smoothstep(0.0, 4.5, wp.y);
		col *= 1.0 - 0.16 * exp(-max(wp.y, 0.0) / 0.45);
		col *= 0.98 + 0.04 * vnoise(p * 6.0);
	}
	ALBEDO = col;
	EMISSION = col * fill * vec3(1.0, 0.96, 0.9);
	ROUGHNESS = rough;
	SPECULAR = spec;
}
