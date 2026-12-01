shader_type canvas_item;

void fragment() {
	vec2 p = UV - vec2(0.5);
	float paper = dot(texture(TEXTURE, UV * vec2(2.5, 1.65)).rgb, vec3(.30, .59, .11));
	float fine = texture(TEXTURE, UV.yx * vec2(4.9, 6.3)).g;
	float light = exp(-dot(p * vec2(1.6, 1.85), p * vec2(1.6, 1.85)));
	vec3 stone = mix(vec3(.052, .057, .056), vec3(.128, .131, .115), light);
	stone *= .86 + paper * .22 + fine * .10;
	vec2 line = abs(p);
	float vertical = 1.0 - smoothstep(.0004, .001, abs(line.x - .486));
	float horizontal = 1.0 - smoothstep(.0007, .0015, abs(line.y - .478));
	float rule = max(vertical * step(line.y, 0.478), horizontal * step(line.x, 0.486));
	COLOR = vec4(mix(stone, vec3(.58, .45, .28), rule * .32), 1.0);
}
