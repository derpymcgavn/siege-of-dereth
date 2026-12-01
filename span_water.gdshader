shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D dat_ripples : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D reflected_scene : filter_linear, repeat_disable;
uniform sampler2D scene_color : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform bool use_planar = false;
uniform vec3 sun_direction = vec3(0.5, 0.4, -0.6);
varying vec2 river_position;

void vertex() {
	river_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float depth_at(vec2 uv, mat4 inverse_projection) {
	float depth = texture(scene_depth, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	depth = depth * 2.0 - 1.0;
#endif
	vec4 position = inverse_projection * vec4(uv * 2.0 - 1.0, depth, 1.0);
	return -position.z / position.w;
}

void fragment() {
	float range = length(VERTEX);
	float wave_a = dot(river_position, vec2(.39, .81)) + TIME * 1.13;
	float wave_b = dot(river_position, vec2(.67, -.29)) - TIME * .84;
	vec2 grain = texture(dat_ripples, river_position * .043 + vec2(TIME * .026, -TIME * .014)).rg - .5;
	vec2 fine = texture(dat_ripples, river_position.yx * .117 - vec2(TIME * .017, TIME * .019)).gr - .5;
	vec2 ripples = vec2(cos(wave_a + 1.4 * sin(wave_b)), sin(wave_b + 1.8 * sin(wave_a))) * .025;
	ripples += grain * .14 + fine * .07;
	ripples *= 1.0 - smoothstep(125.0, 550.0, range) * .72;
	vec3 normal = normalize(vec3(ripples.x, 1.0, ripples.y));
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 mirror = reflect(-eye, normal);
	float fresnel = .045 + .56 * pow(1.0 - clamp(dot(normal, eye), 0.0, 1.0), 4.2);
	float thickness = clamp(depth_at(SCREEN_UV, INV_PROJECTION_MATRIX) + VERTEX.z, 0.0, 35.0);
	vec2 view_ripple = (VIEW_MATRIX * vec4(ripples.x, 0.0, ripples.y, 0.0)).xy;
	vec2 bend = view_ripple * min(thickness * .022, .18);
	vec2 refracted_uv = clamp(SCREEN_UV + bend, vec2(.001), vec2(.999));
	if (depth_at(refracted_uv, INV_PROJECTION_MATRIX) < -VERTEX.z) {
		refracted_uv = SCREEN_UV;
	}
	vec3 river_bed = texture(scene_color, refracted_uv).rgb;
	vec3 absorption = exp(-thickness * vec3(.64, .31, .19));
	vec3 deep = vec3(.018, .074, .083);
	vec3 transmitted = mix(deep, river_bed * vec3(.65, .79, .84), absorption);
	vec3 reflected = mix(vec3(.39, .47, .49), vec3(.074, .19, .27), clamp(mirror.y, 0.0, 1.0));
	if (use_planar) {
		vec2 reflection_uv = clamp(vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + bend * 1.4, vec2(.001), vec2(.999));
		vec2 blur = 2.0 / vec2(textureSize(reflected_scene, 0));
		vec3 planar = texture(reflected_scene, reflection_uv).rgb * .5;
		planar += texture(reflected_scene, reflection_uv + blur).rgb * .25;
		planar += texture(reflected_scene, reflection_uv - blur).rgb * .25;
		reflected = mix(reflected, planar, .61);
	}
	float glint = pow(max(dot(normalize(mirror), normalize(sun_direction)), 0.0), 72.0);
	float shore = (1.0 - smoothstep(.05, .55, thickness)) * smoothstep(.07, .15, thickness);
	ALBEDO = mix(transmitted, reflected, fresnel) + vec3(1.0, .65, .31) * glint * .54 + shore * .028;
}
