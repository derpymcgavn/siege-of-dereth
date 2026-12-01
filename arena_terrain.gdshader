shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2DArray native_tiles : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D terrain_corners : filter_nearest, repeat_disable;
uniform bool exposed_riverbed = true;
varying vec2 world_ground;
varying float elevation;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_ground = vec2(world.x, -world.z);
	elevation = world.y;
}

vec4 surface_tile(vec2 tile_id, vec2 coord, vec2 coord_dx, vec2 coord_dy, float near_detail, float time) {
	float layer = round(tile_id.r * 255.0);
	float water = tile_id.g;
	vec2 drift = vec2(time * 0.017, time * 0.011) * water;
	vec3 base = textureGrad(native_tiles, vec3(coord / 8.0 + drift, layer), coord_dx / 8.0, coord_dy / 8.0).rgb;
	if (near_detail > 0.01) {
		// Reuse the native tile at a closer scale so the original surface reads at eye level.
		mat2 rotation = mat2(vec2(0.866, 0.5), vec2(-0.5, 0.866));
		vec2 fine_uv = rotation * coord / 2.8 - drift * 1.4;
		vec3 fine = textureGrad(native_tiles, vec3(fine_uv, layer), rotation * coord_dx / 2.8, rotation * coord_dy / 2.8).rgb;
		base = mix(base, fine, near_detail * (0.62 - water * 0.23));
	}
	return vec4(base, water);
}

void fragment() {
	vec2 grid = clamp(UV * 8.0, vec2(0.0), vec2(8.0));
	ivec2 origin = ivec2(min(floor(grid), vec2(7.0)));
	vec2 weight = smoothstep(vec2(0.0), vec2(1.0), grid - vec2(origin));
	vec2 a = texelFetch(terrain_corners, origin, 0).rg;
	vec2 b = texelFetch(terrain_corners, origin + ivec2(1, 0), 0).rg;
	vec2 c = texelFetch(terrain_corners, origin + ivec2(0, 1), 0).rg;
	vec2 d = texelFetch(terrain_corners, origin + ivec2(1, 1), 0).rg;
	float near_detail = 1.0 - smoothstep(12.0, 54.0, length(VERTEX));
	vec2 coord_dx = dFdx(world_ground);
	vec2 coord_dy = dFdy(world_ground);
	vec4 tile = surface_tile(a, world_ground, coord_dx, coord_dy, near_detail, TIME);
	if (b != a || c != a || d != a) {
		vec4 east = b == a ? tile : surface_tile(b, world_ground, coord_dx, coord_dy, near_detail, TIME);
		vec4 north = c == a ? tile : surface_tile(c, world_ground, coord_dx, coord_dy, near_detail, TIME);
		vec4 diagonal = d == a ? tile : surface_tile(d, world_ground, coord_dx, coord_dy, near_detail, TIME);
		tile = mix(mix(tile, east, weight.x), mix(north, diagonal, weight.x), weight.y);
	}
	if (!exposed_riverbed && elevation < 28.10 && tile.a > .42) discard;
	ALBEDO = tile.rgb;
	ROUGHNESS = mix(0.96, 0.53, tile.a);
	SPECULAR = mix(0.08, 0.27, tile.a);
	// Use the native texture's values for fine surface relief without changing elevation.
	float height = dot(tile.rgb, vec3(0.2126, 0.7152, 0.0722)) * mix(0.08, 0.028, tile.a) * near_detail;
	vec3 grad_x = dFdx(VERTEX);
	vec3 grad_y = dFdy(VERTEX);
	vec3 tangent_x = cross(grad_y, NORMAL);
	vec3 tangent_y = cross(NORMAL, grad_x);
	float determinant = dot(grad_x, tangent_x);
	vec3 bump = sign(determinant) * (dFdx(height) * tangent_x + dFdy(height) * tangent_y);
	NORMAL = normalize(max(abs(determinant), 0.000001) * NORMAL - bump);
}
