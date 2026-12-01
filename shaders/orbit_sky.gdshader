shader_type sky;

uniform vec4 zenith_color : source_color = vec4(0.055, 0.075, 0.105, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.20, 0.31, 0.32, 1.0);
uniform vec4 nadir_color : source_color = vec4(0.035, 0.055, 0.065, 1.0);
uniform vec4 arc_color : source_color = vec4(0.91, 0.64, 0.34, 1.0);
uniform vec4 star_color : source_color = vec4(0.80, 0.87, 0.82, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void sky() {
	vec3 direction = normalize(EYEDIR);
	float elevation = direction.y * 0.5 + 0.5;
	// Keep the backdrop continuous in every orbit direction. The former strong
	// horizon/nadir split read like a floor even though the scene has no floor
	// mesh, especially while the camera was tilted below the board.
	float horizon_blend = smoothstep(0.0, 0.82, elevation);
	vec3 base = mix(nadir_color.rgb, horizon_color.rgb, horizon_blend);
	base = mix(base, zenith_color.rgb, smoothstep(0.42, 1.0, elevation));

	float azimuth = atan(direction.z, direction.x);
	float latitude = asin(clamp(direction.y, -1.0, 1.0));
	float arc_height = 0.51 + 0.075 * sin(azimuth * 1.7 + 0.8);
	float primary_orbit = exp(-pow((elevation - arc_height) * 34.0, 2.0));
	float secondary_orbit = exp(-pow((elevation - arc_height - 0.048) * 68.0, 2.0));
	float orbit_dash = smoothstep(-0.05, 0.18, sin(azimuth * 9.0 + sin(azimuth * 2.0)));
	base = mix(base, arc_color.rgb, primary_orbit * 0.11 + secondary_orbit * orbit_dash * 0.06);

	// Sparse, stable star points: one hash per sky cell keeps this inexpensive.
	vec2 sky_uv = vec2(azimuth / 6.2831853 + 0.5, latitude / 3.1415926 + 0.5);
	vec2 star_grid = sky_uv * vec2(220.0, 90.0);
	vec2 star_cell = floor(star_grid);
	vec2 local = fract(star_grid);
	float star_seed = hash21(star_cell);
	vec2 star_position = vec2(hash21(star_cell + 17.3), hash21(star_cell + 61.7));
	float star_distance = length((local - star_position) * vec2(1.0, 0.52));
	float star = 1.0 - smoothstep(0.018, 0.055, star_distance);
	star *= smoothstep(0.994, 0.999, star_seed) * (0.78 + 0.22 * sin(TIME * 0.7 + star_seed * 48.0));
	star *= smoothstep(0.02, 0.32, direction.y);
	base += star_color.rgb * star * 0.68;

	float soft_halo = exp(-pow((elevation - 0.49) * 5.0, 2.0));
	base += arc_color.rgb * soft_halo * 0.025;
	COLOR = base;
}
