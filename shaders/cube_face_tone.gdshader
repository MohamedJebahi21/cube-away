shader_type spatial;
// Camera-relative three-tone cube faces: the face toward the upper left reads
// brightest, the others step down. Unshaded, so it looks the same on every GPU.
// The rounded cube mesh is wound clockwise, so its outside is the back face:
// cull the inside and undo Godot's back-face normal flip.
render_mode unshaded, cull_front;

uniform vec3 key_direction = vec3(-0.35, 1.0, 0.25);
uniform vec4 lit_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 shade_color : source_color = vec4(0.76, 0.79, 0.87, 1.0);

void fragment() {
	vec3 outward = FRONT_FACING ? NORMAL : -NORMAL;
	float facing = dot(normalize(outward), normalize(key_direction)) * 0.5 + 0.5;
	ALBEDO = mix(shade_color.rgb, lit_color.rgb, smoothstep(0.2, 0.95, facing));
}
