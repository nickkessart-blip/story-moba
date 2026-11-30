shader_type spatial;
// Вариант cel-шейдера для Blockbench-моделей: рисует обе стороны.
// Меши из Blockbench часто бывают незамкнутыми оболочками; при cull_back
// в игре появляются «дырки». Для задних граней нормаль разворачиваем вручную.
render_mode unshaded, cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_texture = true;
uniform bool triplanar = true;
uniform bool triplanar_object = true;
uniform bool use_vertex_color = true;
uniform vec3 tint : source_color = vec3(1.0);
uniform float tex_scale = 0.2;
uniform vec2 uv_tiles = vec2(1.0);
uniform float texture_strength = 1.0;
// Листва из CC0-паков лежит на карточках: без отсечки видны квадраты.
uniform bool use_alpha_cut = false;
uniform float alpha_cut = 0.35;
uniform vec3 light_dir = vec3(-0.45, 0.85, 0.40);
uniform vec3 light_color : source_color = vec3(1.0, 0.93, 0.78);
uniform vec3 shadow_color : source_color = vec3(0.30, 0.37, 0.46);
uniform vec3 ambient_color : source_color = vec3(0.22, 0.26, 0.30);
uniform vec3 rim_color : source_color = vec3(0.72, 0.88, 1.0);
uniform float rim_strength = 0.18;
uniform float bands = 3.0;
uniform vec3 fog_color : source_color = vec3(0.14, 0.18, 0.22);
uniform float fog_density = 0.0;
uniform vec3 warm_light_pos = vec3(0.0, 1.5, 0.0);
uniform vec3 warm_light_color : source_color = vec3(1.0, 0.62, 0.28);
uniform float warm_light_range = 0.0;
uniform float warm_light_energy = 0.0;
uniform float emissive = 0.0;

varying vec3 v_world;
varying vec3 v_local;
varying vec3 v_normal;
varying vec4 v_color;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_local = VERTEX;
	v_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_color = COLOR;
}

void fragment() {
	vec3 n = normalize(v_normal);
	if (!FRONT_FACING) {
		n = -n;
	}
	vec3 base = vec3(1.0);
	float tex_alpha = 1.0;
	if (use_texture) {
		if (triplanar) {
			vec3 blend = pow(abs(n), vec3(4.0));
			blend /= max(blend.x + blend.y + blend.z, 1e-4);
			vec3 tp = triplanar_object ? v_local : v_world;
			vec3 px = texture(albedo_tex, tp.zy * tex_scale).rgb;
			vec3 py = texture(albedo_tex, tp.xz * tex_scale).rgb;
			vec3 pz = texture(albedo_tex, tp.xy * tex_scale).rgb;
			base = px * blend.x + py * blend.y + pz * blend.z;
		} else {
			vec4 tex = texture(albedo_tex, UV * uv_tiles);
			base = tex.rgb;
			tex_alpha = tex.a;
		}
		base = mix(vec3(1.0), base, texture_strength);
	}
	if (use_alpha_cut && tex_alpha < alpha_cut) {
		discard;
	}
	if (use_vertex_color) {
		base *= v_color.rgb;
	}
	base *= tint;

	float ndl = max(dot(n, normalize(light_dir)), 0.0);
	float q = floor(ndl * bands) / max(bands - 1.0, 1.0);
	q = clamp(q, 0.0, 1.0);
	vec3 shade = mix(shadow_color, light_color, q);
	vec3 color = base * (ambient_color + shade * 0.85);

	vec3 view_dir = normalize(INV_VIEW_MATRIX[3].xyz - v_world);
	float rim = pow(1.0 - max(dot(n, view_dir), 0.0), 3.0);
	color += rim_color * rim * rim_strength;

	if (warm_light_energy > 0.001 && warm_light_range > 0.01) {
		vec3 to_light = warm_light_pos - v_world;
		float dist = length(to_light);
		float falloff = clamp(1.0 - dist / warm_light_range, 0.0, 1.0);
		float nl = max(dot(n, normalize(to_light)), 0.0);
		color += base * warm_light_color * warm_light_energy * falloff * falloff * (0.45 + 0.55 * nl);
	}

	if (emissive > 0.001) {
		vec3 glow = base * (1.0 + 0.55 * emissive);
		color = mix(color, glow, clamp(emissive, 0.0, 1.0));
	}

	if (fog_density > 0.0001) {
		float dist = length(INV_VIEW_MATRIX[3].xyz - v_world);
		float f = 1.0 - exp(-fog_density * dist);
		color = mix(color, fog_color, clamp(f, 0.0, 1.0));
	}
	ALBEDO = color;
}
