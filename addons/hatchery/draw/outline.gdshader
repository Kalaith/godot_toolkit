shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// An ink outline: set it as the `next_pass` of a smooth mesh's material. The mesh
// is drawn again, inside out and a little bigger.
uniform float width = 0.012;
uniform vec3 ink : source_color = vec3(0.03, 0.025, 0.05);

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = ink;
}
