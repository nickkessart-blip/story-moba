shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// Стилизованная toon-вода: 3-4 полосы глубины, handpainted блики и пена.
// Без depth-текстуры и отражений — совместимо с GL Compatibility и GT 620M.

uniform vec4 shallow_color : source_color = vec4(0.14, 0.38, 0.38, 0.80);
uniform vec4 deep_color : source_color = vec4(0.03, 0.09, 0.14, 0.94);
uniform vec4 foam_color : source_color = vec4(0.80, 0.88, 0.84, 1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float texture_strength = 0.22;
uniform vec2 uv_tiles = vec2(3.0, 3.0);
uniform float wave_scale = 1.6;
uniform float wave_speed = 0.55;
uniform float bands = 4.0;
uniform float foam_strength = 0.55;
uniform float edge_foam = 1.0;
uniform float alpha_mul = 1.0;

varying vec3 v_world;
varying vec2 v_uv;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_uv = UV;
}

void fragment() {
	vec2 p = v_world.xz * wave_scale;
	float t = TIME * wave_speed;

	// Три несинхронные волны + квантование в 4 полосы.
	float w = sin(p.x * 1.7 + t) * 0.50
		+ sin(p.y * 1.3 - t * 1.3) * 0.30
		+ sin((p.x + p.y) * 0.9 + t * 0.7) * 0.20;
	float k = clamp(w * 0.5 + 0.5, 0.0, 1.0);
	float q = floor(k * bands) / max(bands - 1.0, 1.0);

	vec3 col = mix(deep_color.rgb, shallow_color.rgb, q);

	// Крупные handpainted мазки, медленно плывущие по поверхности.
	if (texture_strength > 0.001) {
		vec3 tex = texture(albedo_tex, v_uv * uv_tiles + vec2(t * 0.015, t * 0.008)).rgb;
		col *= mix(vec3(1.0), tex * 1.55, texture_strength);
	}

	// Пена на гребнях: узкие светлые полосы, а не сплошной шум.
	float crest = smoothstep(0.80, 0.97, k);
	float foam_line = smoothstep(0.88, 0.99, sin((p.x * 0.65 - p.y) * 2.1 + t * 2.0) * 0.5 + 0.5);
	col = mix(col, foam_color.rgb, crest * foam_line * foam_strength);

	// Кромка водоёма: UV-радиус работает и для диска, и для плоскости.
	float r = length(v_uv - 0.5) * 2.0;
	float edge = smoothstep(0.70, 0.98, r) * (0.65 + 0.35 * sin(r * 22.0 - t * 3.0));
	col = mix(col, foam_color.rgb, clamp(edge, 0.0, 1.0) * edge_foam);

	float a = mix(deep_color.a, shallow_color.a, q);
	a = max(a, crest * 0.45);
	a = max(a, edge * 0.85);
	ALBEDO = col;
	ALPHA = clamp(a * alpha_mul, 0.0, 1.0);
}
