shader_type canvas_item;

// Мягкий cel-фильтр для key art: лёгкая постеризация, холодные тени/тёплые блики,
// бумажное зерно. Текст и иконки не трогаем — только фоновые арты.

uniform float levels = 12.0;
uniform float grain = 0.030;
uniform float posterize_mix = 0.35;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec3 col = c.rgb;
	float lum = max(dot(col, vec3(0.299, 0.587, 0.114)), 0.001);

	// Постеризация только по яркости, чтобы не убить цветовые пятна.
	float q = floor(lum * levels + 0.5) / levels;
	col *= mix(1.0, q / lum, posterize_mix);

	// Холодные тени, тёплые блики — как в cel-шейдере.
	col = mix(col * vec3(0.84, 0.92, 1.05), col * vec3(1.05, 1.0, 0.90),
		smoothstep(0.22, 0.78, lum));

	// Крупное «бумажное» зерно.
	float n = hash(floor(UV * vec2(1280.0, 720.0)));
	col += (n - 0.5) * grain;

	COLOR = vec4(col, c.a);
}
