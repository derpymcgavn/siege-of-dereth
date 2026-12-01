shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;

uniform sampler2D sun_visibility : filter_linear, repeat_disable;
uniform sampler2D bounced_light : filter_linear, repeat_disable;

void fragment() {
	float shade = texture(sun_visibility, UV).r;
	vec2 texel = 1.0 / vec2(textureSize(bounced_light, 0));
	vec4 bounce = texture(bounced_light, UV) * .38;
	bounce += texture(bounced_light, UV + vec2(2.2, 0.0) * texel) * .155;
	bounce += texture(bounced_light, UV - vec2(2.2, 0.0) * texel) * .155;
	bounce += texture(bounced_light, UV + vec2(0.0, 2.2) * texel) * .155;
	bounce += texture(bounced_light, UV - vec2(0.0, 2.2) * texel) * .155;
	vec2 edge = smoothstep(vec2(0.0), vec2(0.09), min(UV, 1.0 - UV));
	float bounce_strength = min(.24, bounce.a * .56);
	ALPHA = max(shade * .51, bounce_strength) * edge.x * edge.y;
	ALBEDO = mix(vec3(.025, .032, .043), bounce.rgb, smoothstep(.025, .25, bounce_strength));
}
