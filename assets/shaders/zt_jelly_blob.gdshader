shader_type spatial;
// 果冻大乱炖：倒下的人罩在一滩半透明果冻里（2026-12-12 试做，不用贴图；正式可换成美术出的果冻水洼模型）
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;

uniform vec3 tint = vec3(1.0, 0.42, 0.66);
uniform float amount : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float fres = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 2.0);
	vec3 l = normalize(vec3(-0.35, 0.75, 0.55));
	float spec = pow(clamp(dot(n, normalize(l + v)), 0.0, 1.0), 60.0);
	float spec2 = pow(clamp(dot(n, normalize(vec3(0.5, 0.3, 0.8) + v)), 0.0, 1.0), 120.0);
	vec3 col = mix(tint, vec3(1.0, 0.80, 0.90), fres * 0.7);
	col = mix(col, vec3(1.0), clamp(spec + spec2 * 0.8, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = clamp((0.36 + fres * 0.45 + spec * 0.8 + spec2 * 0.6) * amount, 0.0, 0.92);
}
