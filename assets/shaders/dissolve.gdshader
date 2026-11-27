shader_type spatial;
render_mode unshaded, cull_back;

// Растворение юнита: пепел + тлеющая кромка. Без alpha-сортировки, через discard.

uniform sampler2D noise_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 ash_color : source_color = vec4(0.42, 0.38, 0.34, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 0.5, 0.2, 1.0);
uniform float dissolve = 0.0;
uniform float noise_scale = 2.4;

varying vec2 v_uv;

void vertex() {
	v_uv = UV;
}

void fragment() {
	float n = texture(noise_tex, v_uv * noise_scale).r;
	float edge = smoothstep(dissolve - 0.10, dissolve + 0.02, n);
	if (n < dissolve) {
		discard;
	}
	vec3 col = ash_color.rgb;
	float glow = (1.0 - edge) * step(0.001, dissolve);
	col = mix(col, edge_color.rgb, clamp(glow * 1.25, 0.0, 1.0));
	ALBEDO = col;
}
