shader_type spatial;
// 守卫战 3D 版的石板路：按世界坐标铺错缝石板，路面怎么拐弯花纹都连续
uniform vec4 stone_a : source_color = vec4(0.97, 0.86, 0.62, 1.0);
uniform vec4 stone_b : source_color = vec4(1.0, 0.94, 0.78, 1.0);
uniform vec4 gap : source_color = vec4(0.72, 0.58, 0.40, 1.0);
uniform float stone_size = 0.64;
varying vec3 wp;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wp.xz / stone_size;
	uv.x += mod(floor(uv.y), 2.0) * 0.5;
	vec2 id = floor(uv);
	vec2 f = fract(uv);
	float e = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	float g = 1.0 - smoothstep(0.03, 0.07, e);
	float lip = smoothstep(0.07, 0.11, e) - smoothstep(0.11, 0.20, e);
	vec3 c = mix(stone_a.rgb, stone_b.rgb, hash(id));
	ALBEDO = mix(c, gap.rgb, g * 0.8) + vec3(0.04) * lip;
	ROUGHNESS = 0.85;
}
