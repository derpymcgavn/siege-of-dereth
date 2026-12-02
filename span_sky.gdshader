shader_type sky;

uniform vec3 sun_direction = vec3(0.8, 0.24, -0.4);
uniform float graveyard_night = 0.0;

float sky_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float sky_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec2 t = f * f * (3.0 - 2.0 * f);
	float low = mix(sky_hash(cell), sky_hash(cell + vec2(1.0, 0.0)), t.x);
	float high = mix(sky_hash(cell + vec2(0.0, 1.0)), sky_hash(cell + 1.0), t.x);
	return mix(low, high, t.y);
}

void sky() {
	float elevation = max(EYEDIR.y, 0.0);
	float halo = max(dot(EYEDIR, normalize(sun_direction)), 0.0);
	vec3 horizon = mix(vec3(.176, .233, .347), vec3(.82, .39, .18), pow(halo, 4.6));
	vec3 air = mix(horizon, vec3(.027, .074, .165), smoothstep(.0, .52, elevation));
	vec2 wind = EYEDIR.xz / max(.17 + elevation, .10);
	float wisp = sky_noise(wind * vec2(4.7, 9.5)) * .58 + sky_noise(wind * vec2(10.5, 19.2)) * .29;
	wisp += sky_noise(wind * vec2(20.0, 32.0)) * .13;
	float cloud = smoothstep(.46, .72, wisp) * smoothstep(.0, .079, elevation) * (1.0 - smoothstep(.58, .95, elevation));
	vec3 silver = mix(vec3(.132, .162, .266), vec3(.91, .48, .27), pow(halo, 8.0));
	COLOR = mix(air, silver, cloud * .68);
	COLOR += vec3(1.0, .42, .12) * pow(halo, 31.0) * .33;
	COLOR += vec3(1.0, .66, .32) * smoothstep(.99974, .99992, halo) * 4.5;
	if (EYEDIR.y < 0.0) COLOR = mix(COLOR, vec3(.052, .098, .143), smoothstep(.0, .47, -EYEDIR.y));
	vec3 night_sky = mix(vec3(.074, .062, .15), vec3(.013, .021, .061), smoothstep(.0, .49, elevation));
	float moon = max(dot(EYEDIR, normalize(vec3(.31, .32, -.83))), 0.0);
	float second_moon = max(dot(EYEDIR, normalize(vec3(.64, .26, -.72))), 0.0);
	night_sky += vec3(.29, .39, .67) * pow(moon, 39.0) * .24;
	night_sky += vec3(.65, .81, 1.0) * smoothstep(.99956, .99978, moon) * .65;
	night_sky += vec3(.85, .68, .91) * smoothstep(.99982, .99994, second_moon) * .43;
	COLOR = mix(COLOR, night_sky, graveyard_night);
}
