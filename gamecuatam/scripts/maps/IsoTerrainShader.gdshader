shader_type canvas_item;
// Shader địa hình Isometric 2.5D liền mạch (IsoTerrainShader) — Godot 4.4
// Loại bỏ hoàn toàn lưới ô vuông/hình thoi, pha trộn hữu cơ Cỏ - Đường Đất - Đá Cổ - Suối Chảy - Mạch Linh Thạch.

uniform sampler2D tex_base : source_color, filter_linear, repeat_enable;
uniform sampler2D tex_layer1 : source_color, filter_linear, repeat_enable;
uniform sampler2D tex_layer2 : source_color, filter_linear, repeat_enable;
uniform sampler2D tex_layer3 : source_color, filter_linear, repeat_enable;
uniform sampler2D splat_map : filter_linear, repeat_disable;

uniform vec2 world_size = vec2(3400.0, 3400.0);
uniform float tile_scale = 330.0;
uniform float iso_y_ratio = 1.45;
uniform bool layer2_iso_paved = true;
uniform bool layer3_is_water = false;
uniform bool layer2_glows = false;
uniform float ambient_dapple = 0.08;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 3; i++) {
		v += amp * vnoise(p);
		p *= 2.07;
		amp *= 0.5;
	}
	return v;
}

// Lấy mẫu chống lặp (Stochastic Dual-Patch giữ nguyên chiều mọc của ngọn cỏ)
vec3 sample_seamless_anti_tile(sampler2D tex, vec2 uv, float macro_mask) {
	vec3 c1 = texture(tex, uv).rgb;
	vec3 c2 = texture(tex, uv * vec2(-0.87, 0.87) + vec2(0.37, 0.63)).rgb;
	return mix(c1, c2, smoothstep(0.30, 0.70, macro_mask));
}

void fragment() {
	vec2 world_pos = UV * world_size;
	vec2 iso_uv = vec2(world_pos.x, world_pos.y * iso_y_ratio) / tile_scale;
	// Toạ độ mặt phẳng Isometric 2:1 dành cho gạch đá lát sân (song song với kiến trúc nhà/cổng Isometric)
	vec2 paved_uv = vec2(world_pos.x * 0.52 + world_pos.y * 0.96, -world_pos.x * 0.52 + world_pos.y * 0.96) / (tile_scale * 0.95);

	float macro = fbm(iso_uv * 0.28);
	float edge_noise = (fbm(iso_uv * 2.45) - 0.5);

	vec4 splat = texture(splat_map, UV);

	vec3 c_base = sample_seamless_anti_tile(tex_base, iso_uv, macro);
	vec3 c_l1 = sample_seamless_anti_tile(tex_layer1, iso_uv * 1.05, macro);
	vec2 l2_uv = layer2_iso_paved ? paved_uv : (iso_uv * 0.95);
	vec3 c_l2 = sample_seamless_anti_tile(tex_layer2, l2_uv, macro);

	// 1. Pha trộn Nền (Cỏ / Đá Hang) -> Lớp 1 (Đường Đất / Đá Lát Cổ) với rìa cỏ lấn tự nhiên
	float w1 = clamp(splat.r + edge_noise * 0.26 * smoothstep(0.02, 0.35, splat.r) * (1.0 - smoothstep(0.65, 0.98, splat.r)), 0.0, 1.0);
	w1 = smoothstep(0.22, 0.78, w1);
	vec3 col = mix(c_base, c_l1, w1);

	// 2. Pha trộn Lớp 2 (Sân Đá Cổ / Đá Rêu / Mạch Linh Thạch) theo độ cao phiến đá (Height-Blend)
	float lum2 = dot(c_l2, vec3(0.3333));
	float w2_raw = splat.g + (lum2 - 0.46) * 0.25 + edge_noise * 0.20;
	float w2 = smoothstep(0.34, 0.67, w2_raw) * smoothstep(0.03, 0.18, splat.g);
	if (layer2_glows) {
		float pulse = 0.90 + 0.22 * sin(TIME * 2.4 + world_pos.x * 0.008);
		col = mix(col, c_l2 * pulse, w2);
	} else {
		col = mix(col, c_l2, w2);
	}

	// 3. Pha trộn Lớp 3 (Dòng Suối Chảy Thực Thời hoặc Thảm Cỏ Rừng Sâu)
	if (layer3_is_water) {
		float w3_mask = splat.b + edge_noise * 0.15;
		// Làm ẩm sẫm bờ đất/cỏ ven suối
		float wet_bank = smoothstep(0.20, 0.46, w3_mask) * (1.0 - smoothstep(0.46, 0.62, w3_mask));
		col *= (1.0 - wet_bank * 0.22);

		// Dòng nước trôi mượt 2 lớp gợn sóng
		vec2 w_uv1 = iso_uv * 0.92 + vec2(TIME * 0.030, TIME * 0.013);
		vec2 w_uv2 = iso_uv * vec2(-0.78, 0.78) + vec2(-TIME * 0.016, TIME * 0.020) + vec2(0.29, 0.51);
		vec3 water_col = mix(texture(tex_layer3, w_uv1).rgb, texture(tex_layer3, w_uv2).rgb, 0.45);

		float in_water = smoothstep(0.44, 0.58, w3_mask);
		col = mix(col, water_col, in_water);

		// Bọt sóng trắng mềm phong cách Anime ven bờ suối
		float foam_wave = sin(TIME * 2.6 + world_pos.x * 0.042 + world_pos.y * 0.032) * 0.014;
		float foam = 1.0 - smoothstep(0.0, 0.040, abs(w3_mask - (0.49 + foam_wave)));
		col = mix(col, vec3(0.86, 0.98, 0.96), foam * 0.40 * smoothstep(0.15, 0.40, splat.b));
	} else {
		vec3 c_l3 = sample_seamless_anti_tile(tex_layer3, iso_uv * 0.88, 1.0 - macro);
		float w3 = smoothstep(0.25, 0.75, splat.b + edge_noise * 0.22);
		col = mix(col, c_l3, w3 * 0.58);
	}

	// Ánh nắng/bóng mây dịu nhẹ giúp mặt đất rộng có chiều sâu tự nhiên
	float dapple = fbm(world_pos * 0.0026 + vec2(1.7, 3.1));
	col *= (1.0 - ambient_dapple * 0.5 + dapple * ambient_dapple);

	COLOR = vec4(col, 1.0);
}
