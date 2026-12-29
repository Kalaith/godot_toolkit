shader_type spatial;
// The ink line round a figure: the shape grown along its normals, drawn from
// inside, and pushed back from the camera by `sink` so it only shows where
// the figure stands clear of what lies behind it. Where two of the figure's
// own shapes meet (a sleeve entering the tunic), the line sinks under the
// surface and the contours merge into one silhouette.
render_mode unshaded, cull_front, shadows_disabled;

uniform vec4 ink : source_color = vec4(0.165, 0.094, 0.078, 1.0);
uniform float width = 0.011;
uniform float sink = 0.05;

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX + NORMAL * width, 1.0);
	view.xyz += normalize(view.xyz) * sink;
	POSITION = PROJECTION_MATRIX * view;
}

void fragment() {
	ALBEDO = ink.rgb;
}
