shader_type canvas_item;

// iOS 26 Liquid Glass 视觉参数：
// 背景模糊 + 边缘透镜折射 + 高光边缘 + 厚度阴影

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;

uniform vec2 panel_size = vec2(600.0, 420.0);
uniform float corner_radius : hint_range(0.0, 160.0) = 34.0;
uniform float blur_lod : hint_range(0.0, 6.0) = 3.0;
uniform vec4 tint : source_color = vec4(0.80, 0.84, 0.93, 1.0);
uniform float tint_strength : hint_range(0.0, 1.0) = 0.16;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.62;
uniform float refract_strength : hint_range(0.0, 0.06) = 0.016;
uniform float brightness : hint_range(0.0, 2.0) = 1.04;
uniform float saturation : hint_range(0.0, 2.0) = 1.12;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform float bezel : hint_range(0.0, 60.0) = 26.0;

float sd_round_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - r;
}

void fragment() {
	vec2 half_size = panel_size * 0.5;
	vec2 p = (UV - 0.5) * panel_size;
	float r = min(corner_radius, min(half_size.x, half_size.y));

	float d = sd_round_box(p, half_size, r);
	float aa = max(fwidth(d), 0.7);
	float mask = 1.0 - smoothstep(-aa, aa, d);

	// SDF 梯度作为边缘法线
	vec2 e = vec2(1.2, 0.0);
	float dx = sd_round_box(p + e.xy, half_size, r) - sd_round_box(p - e.xy, half_size, r);
	float dy = sd_round_box(p + e.yx, half_size, r) - sd_round_box(p - e.yx, half_size, r);
	vec2 n = normalize(vec2(dx, dy) + vec2(1e-5, 1e-5));

	// 越靠近边缘折射越强 —— 玻璃厚度感
	float edge = 1.0 - smoothstep(0.0, bezel, -d);
	vec2 uv_ref = SCREEN_UV + n * refract_strength * edge;

	vec3 bg = textureLod(screen_tex, uv_ref, blur_lod).rgb;
	vec3 bg_soft = textureLod(screen_tex, uv_ref, blur_lod + 1.6).rgb;
	bg = mix(bg, bg_soft, 0.42);

	float l = dot(bg, vec3(0.2126, 0.7152, 0.0722));
	bg = mix(vec3(l), bg, saturation) * brightness;

	vec3 col = mix(bg, tint.rgb, tint_strength);

	// 圆角处的柔和高光
	float rim = smoothstep(2.6, 0.0, abs(d));
	float dir = clamp(dot(n, normalize(vec2(-0.55, -0.84))) * 0.5 + 0.5, 0.0, 1.0);
	col += vec3(1.0) * rim * rim_strength * (0.30 + 0.70 * dir);

	// 斜向镜面反光带（液态玻璃的“流动”光）
	vec2 q = p / max(half_size, vec2(1.0));
	float band = abs(q.x * 0.55 + q.y * 0.95 - 0.62);
	float spec = pow(max(0.0, 1.0 - band * 2.1), 6.0);
	col += vec3(1.0) * spec * 0.10;

	// 内缘压暗，增加厚度
	float inner = smoothstep(0.0, bezel, -d) * 0.06;
	col *= 1.0 - inner;

	COLOR = vec4(col, mask * opacity);
}
