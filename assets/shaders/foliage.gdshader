shader_type spatial;
render_mode cull_disabled;

// Трава и листва: вершинный ветер, градиент от корня к кончику, toon-полоса.
// Один материал на MultiMesh: тысячи травинок — один draw call.

uniform vec4 top_color : source_color = vec4(0.46, 0.62, 0.32, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.16, 0.24, 0.15, 1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_texture = false;
uniform float texture_strength = 0.25;
uniform float alpha_cut = 0.0;
uniform float sway = 0.16;
uniform float sway_speed = 1.5;
uniform float gust = 0.05;
uniform float height_power = 1.7;
uniform float flatten = 0.85;

varying vec3 v_color;
varying float v_height;

void vertex() {
	// UV.y = 0 у корня, 1 у кончика (PlaneMesh/QuadMesh).
	float h = clamp(UV.y, 0.0, 1.0);
	v_height = h;
	v_color = COLOR.rgb;

	float phase = dot(NODE_POSITION_WORLD.xz, vec2(0.73, 0.91));
	float bend = pow(h, height_power);
	float s = sin(TIME * sway_speed + phase) * sway;
	s += sin(TIME * sway_speed * 2.7 + phase * 1.7) * sway * 0.35;
	s += sin(TIME * 0.6 + phase * 0.35) * gust;
	VERTEX.x += s * bend;
	VERTEX.z += s * 0.45 * bend;
	VERTEX.y -= abs(s) * bend * flatten;

	// Лёгкий наклон нормали к небу: трава должна читаться мягко, без острых граней.
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), h * 0.65));
}

void fragment() {
	vec3 col = mix(bottom_color.rgb, top_color.rgb, v_height);
	if (use_texture) {
		vec4 tex = texture(albedo_tex, UV);
		col *= mix(vec3(1.0), tex.rgb * 1.35, texture_strength);
		if (alpha_cut > 0.001) {
			ALPHA = tex.a;
			ALPHA_SCISSOR_THRESHOLD = alpha_cut;
		}
	}
	col *= v_color;

	// Те же 3 жёсткие полосы, что и в cel-шейдере.
	vec3 n = normalize(NORMAL);
	float ndl = max(dot(n, normalize(vec3(-0.45, 0.85, 0.40))), 0.0);
	float q = floor(ndl * 3.0) / 2.0;
	q = clamp(q, 0.0, 1.0);
	vec3 shade = mix(vec3(0.30, 0.37, 0.46), vec3(1.0, 0.93, 0.78), q);
	col *= (vec3(0.22, 0.26, 0.30) + shade * 0.85);

	// Кончики ловят тёплый свет.
	col += top_color.rgb * v_height * 0.08;
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
