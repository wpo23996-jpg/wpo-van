shader_type spatial;
// 果冻皮（2026-12-12 试做）：叠在角色原材质上的一层（material_overlay），不换模型、不画贴图。
//  - 平时：一点软糖光泽（高光 + 边缘透光）
//  - 血量写在身上：血越少，身体越发白发透、边缘越亮，快没血时一闪一闪
//  - 冷热：被辣椒打中发橙红、被冰沙打中发冰蓝；冻住时整个人罩一层冰
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;

uniform float hp : hint_range(0.0, 1.0) = 1.0;
uniform float heat : hint_range(0.0, 1.0) = 0.0;
uniform float cold : hint_range(0.0, 1.0) = 0.0;
uniform float frozen : hint_range(0.0, 1.0) = 0.0;
uniform float gloss : hint_range(0.0, 1.0) = 1.0;
uniform float melt : hint_range(0.0, 1.0) = 0.0;   // 果冻大乱炖：倒下化成一滩果冻

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float fres = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 2.4);
	// 固定在镜头空间的一盏"高光灯"：左上方，和场景主光方向大致一致
	vec3 l = normalize(vec3(-0.35, 0.75, 0.55));
	float spec = pow(clamp(dot(n, normalize(l + v)), 0.0, 1.0), 48.0);

	vec3 col = vec3(1.0);
	float a = (spec * 0.50 + fres * 0.14) * gloss;

	// 血量：50% 以下开始发白发透，20% 以下一闪一闪
	float low = clamp((0.55 - hp) / 0.55, 0.0, 1.0);
	float pulse = hp < 0.22 ? 0.5 + 0.5 * sin(TIME * 9.0) : 0.0;
	// 第一版整个人洗白太多，像鬼魂（近景逐帧看到）：改成主要是边缘发亮透粉，身体中间只淡淡一层
	vec3 low_col = vec3(1.0, 0.62, 0.80);
	float low_a = low * (0.10 + fres * 0.55) + pulse * 0.10;
	col = mix(col, low_col, clamp(low_a / max(a + low_a, 0.001), 0.0, 1.0));
	a += low_a;

	// 热：橙红，边缘更亮
	vec3 hot_col = vec3(1.0, 0.42, 0.10);
	float hot_a = heat * (0.22 + fres * 0.55);
	col = mix(col, hot_col, clamp(hot_a / max(a + hot_a, 0.001), 0.0, 1.0));
	a += hot_a;

	// 冷：冰蓝；冻住时罩一层几乎不透的冰壳
	vec3 ice_col = mix(vec3(0.52, 0.82, 1.0), vec3(0.86, 0.96, 1.0), fres);
	float ice_a = cold * (0.20 + fres * 0.40) + frozen * (0.50 + fres * 0.35 + spec * 0.4);
	col = mix(col, ice_col, clamp(ice_a / max(a + ice_a, 0.001), 0.0, 1.0));
	a += ice_a;

	// 化成一滩果冻：整个人罩一层半透明的粉果冻，边缘和高光更亮（软糖感）
	vec3 jel_col = mix(vec3(1.0, 0.50, 0.72), vec3(1.0, 0.86, 0.93), fres * 0.6 + spec);
	float jel_a = melt * (0.16 + fres * 0.30 + spec * 0.40);   // 外面还罩一滩果冻（zt_jelly_blob），身上只淡淡一层
	col = mix(col, jel_col, clamp(jel_a / max(a + jel_a, 0.001), 0.0, 1.0));
	a += jel_a;

	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 0.9);
}
