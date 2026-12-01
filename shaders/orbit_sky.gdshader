shader_type sky;
render_mode use_half_res_pass;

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

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(123.34, 456.21, 789.12));
	p3 += dot(p3, p3.yzx + 45.32);
	return fract((p3.xx + p3.yz) * p3.zy);
}

void sky() {
	vec3 direction = EYEDIR;
	float elevation = direction.y * 0.5 + 0.5;

	// Keep the backdrop continuous in every orbit direction.
	float horizon_blend = smoothstep(0.0, 0.82, elevation);
	vec3 base = mix(nadir_color.rgb, horizon_color.rgb, horizon_blend);
	base = mix(base, zenith_color.rgb, smoothstep(0.42, 1.0, elevation));

	float azimuth = atan(direction.z, direction.x);
	float arc_height = 0.51 + 0.075 * sin(azimuth * 1.7 + 0.8);

	// Direct squared distance replaces costly pow(..., 2.0)
	float d1 = (elevation - arc_height) * 34.0;
	float primary_orbit = exp(-d1 * d1);

	float d2 = (elevation - arc_height - 0.048) * 68.0;
	float secondary_orbit = exp(-d2 * d2);

	float orbit_dash = smoothstep(-0.05, 0.18, sin(azimuth * 9.0 + sin(azimuth * 2.0)));
	base = mix(base, arc_color.rgb, primary_orbit * 0.11 + secondary_orbit * orbit_dash * 0.06);

	// Fast-pathed stars: evaluate only above horizon and in sparse cells
	if (direction.y > 0.02) {
		vec2 sky_uv = vec2(azimuth * 0.15915494 + 0.5, elevation);
		vec2 star_grid = sky_uv * vec2(220.0, 90.0);
		vec2 star_cell = floor(star_grid);
		float star_seed = hash21(star_cell);
		if (star_seed > 0.993) {
			vec2 local = fract(star_grid);
			vec2 star_position = hash22(star_cell);
			float star_distance = length((local - star_position) * vec2(1.0, 0.52));
			float star = (1.0 - smoothstep(0.018, 0.055, star_distance)) * smoothstep(0.993, 0.999, star_seed);
			star *= (0.78 + 0.22 * sin(TIME * 0.7 + star_seed * 48.0)) * smoothstep(0.02, 0.32, direction.y);
			base += star_color.rgb * (star * 0.68);
		}
	}

	float d3 = (elevation - 0.49) * 5.0;
	float soft_halo = exp(-d3 * d3);
	base += arc_color.rgb * soft_halo * 0.025;
	COLOR = base;
}
