shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque;

// Инвертированный hull: тёмный контур вокруг модели. Дешёвый «тушевой» край
// в духе cel-shading; один дополнительный draw call на меш.

uniform vec4 outline_color : source_color = vec4(0.025, 0.035, 0.055, 1.0);
uniform float outline_width = 0.028;

void vertex() {
	VERTEX += NORMAL * outline_width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
