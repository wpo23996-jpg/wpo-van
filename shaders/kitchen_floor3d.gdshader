shader_type spatial;
// 守卫战第 1 关 3D 厨房的地面：蓝色地砖和米黄色石砖路画在同一个平面上（齐平），路线由代码传入的路线点实时算出
uniform vec2 pts[24];
uniform int pt_n = 0;
uniform float half_w = 0.98;
varying vec3 wp;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float seg_d(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.0001), 0.0, 1.0);
	return length(pa - ba * h);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float dist = 99.0;
	for (int i = 0; i < pt_n - 1; i++) {
		dist = min(dist, seg_d(wp.xz, pts[i], pts[i + 1]));
	}
	// 蓝色地砖：相邻两块深浅交替，砖缝较深，砖边一圈提亮
	vec2 t = wp.xz / 1.4;
	vec2 id = floor(t);
	vec2 f = fract(t);
	float e = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	vec3 tile = mix(vec3(0.30, 0.60, 0.90), vec3(0.42, 0.70, 0.95), mod(id.x + id.y, 2.0));
	tile *= 0.97 + 0.06 * hash(id);
	float g = 1.0 - smoothstep(0.02, 0.045, e);
	float lip = smoothstep(0.045, 0.09, e) - smoothstep(0.09, 0.17, e);
	vec3 floor_c = mix(tile, vec3(0.18, 0.40, 0.72), g * 0.8) + vec3(0.05) * lip;
	// 石砖路：错缝小石砖，外圈一条深色压边
	vec2 s = wp.xz / 0.62;
	s.x += mod(floor(s.y), 2.0) * 0.5;
	vec2 sf = fract(s);
	float se = min(min(sf.x, 1.0 - sf.x), min(sf.y, 1.0 - sf.y));
	vec3 st = mix(vec3(0.93, 0.70, 0.36), vec3(0.98, 0.80, 0.48), hash(floor(s)));
	st = mix(st, vec3(0.68, 0.46, 0.22), (1.0 - smoothstep(0.03, 0.07, se)) * 0.7);
	float curb = smoothstep(half_w - 0.22, half_w - 0.17, dist);
	st = mix(st, vec3(0.80, 0.46, 0.18), curb);
	float in_path = 1.0 - smoothstep(half_w - 0.02, half_w + 0.02, dist);
	vec3 c = mix(floor_c, st, in_path);
	// 路边一圈窄窄的压暗，读起来像路嵌进地面的接缝
	float seam = (1.0 - smoothstep(half_w, half_w + 0.10, dist)) * (1.0 - in_path);
	c *= 1.0 - 0.30 * seam;
	ALBEDO = c;
	ROUGHNESS = mix(0.42, 0.80, in_path);
}
