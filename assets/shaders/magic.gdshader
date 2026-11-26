shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

// Магическая энергия: две встречные волны, квантование в полосы, пульс.
// Для кристаллов, обелисков, порталов, рун и усиления способностей.

uniform vec4 color_a : source_color = vec4(0.30, 0.90, 0.90, 1.0);
uniform vec4 color_b : source_color = vec4(0.95, 0.98, 1.0, 1.0);
uniform vec2 uv_tiles = vec2(2.0, 2.0);
uniform float speed = 0.35;
uniform float bands = 5.0;
uniform float strength = 0.85;
uniform float alpha = 0.8;
uniform float ring = 0.0;      // 0 = заливка, 0..1 = радиус кольца
uniform float ring_width = 0.10;
uniform float pulse = 0.25;

varying vec2 v_uv;
varying vec3 v_world;

void vertex() {
	v_uv = UV;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * speed;
	float a = sin((v_uv.x * uv_tiles.x + t) * 6.28318);
	float b = sin((v_uv.y * uv_tiles.y - t * 0.73) * 6.28318 + a * 1.4);
	float e = clamp(0.5 + 0.5 * (a * 0.6 + b * 0.4), 0.0, 1.0);
	e = floor(e * bands) / max(bands - 1.0, 1.0);

	vec3 col = mix(color_a.rgb, color_b.rgb, e);
	float alive = 0.55 + 0.45 * sin(TIME * (1.0 + pulse) + v_world.x * 0.4 + v_world.z * 0.3);

	float mask = 1.0;
	if (ring > 0.001) {
		float r = length(v_uv - 0.5) * 2.0;
		float lo = ring - ring_width;
		float hi = ring + ring_width;
		mask = smoothstep(lo, ring, r) * (1.0 - smoothstep(ring, hi, r));
	}
	float out_alpha = clamp(alpha * (0.30 + e * 0.70) * alive * mask, 0.0, 1.0);
	ALBEDO = col * strength;
	ALPHA = out_alpha;
}
