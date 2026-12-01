shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 tint : source_color = vec4(1.0);
uniform float age = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float rippled = r + sin(atan(p.y, p.x) * 13.0 + age * 6.0) * .018;
	float rim = exp(-pow((rippled - .82) * 27.0, 2.0));
	float wake = exp(-pow((rippled - .73) * 11.0, 2.0)) * .22;
	ALBEDO = tint.rgb * 2.0;
	ALPHA = (rim + wake) * (1.0 - age) * .84;
}
