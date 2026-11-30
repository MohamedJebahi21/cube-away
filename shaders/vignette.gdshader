shader_type canvas_item;
// Screen-space vignette behind the HUD. Two smoothsteps, no textures and no
// extra passes: cheap enough for the Mobile renderer on a phone.

uniform vec4 tint : source_color = vec4(0.02, 0.028, 0.055, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.5;
uniform float inner_radius : hint_range(0.0, 1.0) = 0.34;
uniform float outer_radius : hint_range(0.0, 1.5) = 0.82;

void fragment() {
	vec2 offset = SCREEN_UV - vec2(0.5);
	offset.x *= 1.05;
	float distance_from_center = length(offset);
	float weight = smoothstep(inner_radius, outer_radius, distance_from_center);
	COLOR = vec4(tint.rgb, weight * strength);
}
