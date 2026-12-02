shader_type canvas_item;

uniform sampler2D artwork : filter_linear, repeat_disable;
uniform sampler2D live_model : filter_linear, repeat_disable;
uniform vec3 accent : source_color = vec3(.63, .41, .89);
uniform vec4 aperture = vec4(.105, .12, .895, .535);
uniform vec2 art_size = vec2(1.0);
uniform int frame_layout = 0;
uniform bool miniature_art = false;
uniform bool portrait_cutout = false;
uniform bool live = false;
uniform bool animated = false;
varying vec4 canvas_tint;

void vertex() {
	canvas_tint = COLOR;
}

void fragment() {
	vec4 frame = texture(TEXTURE, UV);
	float low = min(frame.r, min(frame.g, frame.b));
	float high = max(frame.r, max(frame.g, frame.b));
	vec2 p = (UV - aperture.xy) / (aperture.zw - aperture.xy);
	bool in_window = all(greaterThanEqual(p, vec2(0.0))) && all(lessThanEqual(p, vec2(1.0)));
	float matte = frame_layout == 0 ? smoothstep(.90, .985, low) : 1.0 - smoothstep(.015, .12, high);
	if (frame_layout == 2) {
		vec2 corner = abs(p - .5) - vec2(.345, .345);
		float edge_dist = length(max(corner, vec2(0.0))) + min(max(corner.x, corner.y), 0.0) - .153;
		matte = 1.0 - smoothstep(-.008, .003, edge_dist);
	}
	float luma = dot(frame.rgb, vec3(.2126, .7152, .0722));
	float parchment = smoothstep(.58, .82, low);
	vec3 color = mix(vec3(luma), frame.rgb, mix(.78, 1.0, parchment));
	color *= 1.0 - .12 * smoothstep(.53, .95, high) * (1.0 - parchment);
	if (in_window && matte > 0.0) {
		float clock = animated ? TIME : 0.0;
		vec2 q = p - .5;
		float glow = exp(-dot(q * vec2(1.9, 1.45), q * vec2(1.9, 1.45)) * 4.8);
		float fog = sin(p.y * 18.0 + sin(p.x * 5.0 - clock * .51) * 2.0 + clock * .72);
		vec3 stage = mix(vec3(.022, .025, .042), accent * .34, glow * (.65 + fog * .12));
		float stars = pow(max(0.0, sin((p.x + p.y * .7) * 69.0 + clock * .8) * sin(p.y * 83.0 - clock * 1.3)), 24.0);
		stage += accent * stars * glow * .38;
		if (live || portrait_cutout) {
			vec2 relief = animated ? vec2(sin(clock * .91), cos(clock * .72)) * vec2(.015, .009) : vec2(0.0);
			vec4 model = live ? texture(live_model, p) : texture(artwork, p + relief);
			stage = stage * (1.0 - model.a) + model.rgb;
		} else if (miniature_art) {
			vec2 icon_uv = (p - vec2(.5, .5 + sin(clock * 1.8) * .019)) * vec2(2.12, 1.62) + .5;
			vec4 icon = texture(artwork, clamp(icon_uv, vec2(0.0), vec2(1.0)));
			vec2 inset = min(icon_uv, 1.0 - icon_uv);
			stage = mix(stage, icon.rgb, icon.a * step(0.0, min(inset.x, inset.y)));
		} else {
			float window_aspect = (aperture.z - aperture.x) * .715625 / (aperture.w - aperture.y);
			float aspect = art_size.x / max(art_size.y, 1.0);
			vec2 cover = vec2(min(window_aspect / aspect, 1.0), min(aspect / window_aspect, 1.0));
			vec2 crop = q * cover + .5;
			if (animated && frame_layout != 2) crop = (crop - .5) * .955 + .5 + vec2(sin(clock * .8), cos(clock * .67)) * .009;
			vec3 portrait = texture(artwork, crop).rgb;
			stage = portrait * (1.04 - smoothstep(.34, .76, length(q)) * .27) + accent * .036 * glow;
		}
		float lip = min(min(p.x, 1.0 - p.x), min(p.y, 1.0 - p.y));
		stage *= mix(.61 + p.y * .19, 1.0, smoothstep(.002, .067, lip));
		color = mix(color, stage, matte);
	}
	if (animated) {
		vec2 portal_position = vec2(.5, frame_layout == 0 ? .882 : .927);
		vec2 portal = (UV - portal_position) * vec2(14.0, 24.0);
		float pulse = .5 + .5 * sin(TIME * 2.6);
		color += accent * exp(-dot(portal, portal) * 3.2) * pulse * .085;
	}
	vec2 edge = min(UV, 1.0 - UV);
	if (edge.x < .085 || edge.y < .064) {
		if (frame_layout == 0) frame.a *= 1.0 - smoothstep(.91, .985, low);
		else frame.a *= smoothstep(.012, .085, high);
	}
	COLOR = vec4(color, frame.a) * canvas_tint;
}
