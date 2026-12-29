shader_type spatial;

#include "res://addons/hatchery/draw/oxide.gdshaderinc"

// Structural steel, coloured by COLOR. World-scale oxidation and tool marks stay the same size across instanced panels.
// 1 is an age of rust. 0 is steel laid today, with a tread rolled into its floors.
uniform float wear = 1.0;

varying vec3 site;
varying vec3 face;
varying vec3 paint;

void vertex() {
	site = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = abs(normalize(mat3(MODEL_MATRIX) * NORMAL));
	paint = COLOR.rgb;
}

void fragment() {
	vec2 p = face_plane(site, face);
	// Across a chasm the close grain would turn to speckle. Past about thirty
	// metres it gives way to broad stains and the joints between plates.
	float pixel = sqrt(length(dFdx(p)) * length(dFdy(p))) + 0.00001;
	float far = smoothstep(0.035, 0.13, pixel);
	float patch = blotches(p, far);
	float run = streaks(p, far);
	float grit = mix(field(p * 148.0), 0.5, far);
	float oxide = smoothstep(0.56, 0.76, patch + run * 0.09) * wear;
	float scuff = smoothstep(0.73, 0.95, field(p * vec2(2.0, 83.0))) * (1.0 - far);
	vec3 steel = paint * (0.52 + patch * 0.69 + grit * 0.22);
	vec3 rust = vec3(0.37, 0.18, 0.09) * (0.48 + grit * 0.7);
	vec2 cell = vec2(6.0, 4.0);
	vec2 inside = fract(p / cell) * cell;
	vec2 gap = min(inside, cell - inside);
	float joint = (1.0 - smoothstep(0.06, 0.06 + pixel, min(gap.x, gap.y))) * min(1.0, 0.12 / pixel);
	float plate = 1.0 + (grain(floor(p / cell)) - 0.5) * 0.5 * far * (1.0 - smoothstep(1.0, 2.5, pixel));
	ALBEDO = (mix(steel, rust, oxide * 0.86) * plate + scuff * 0.045) * (1.0 - 0.6 * joint * far);
	// Raised lozenges, turned a quarter from one to the next.
	vec2 lug = p / 0.11;
	vec2 slot = fract(lug) - 0.5;
	float turn = mod(floor(lug.x) + floor(lug.y), 2.0) * 2.0 - 1.0;
	vec2 along = vec2(slot.x + slot.y * turn, slot.y - slot.x * turn) * 0.707;
	float shape = length(along * vec2(1.0, 3.4));
	float tread = (1.0 - wear) * step(0.7, face.y) * (1.0 - smoothstep(0.012, 0.04, pixel));
	ALBEDO *= 1.0 + tread * (0.42 * (1.0 - smoothstep(0.3, 0.42, shape)) - 0.3 * smoothstep(0.36, 0.44, shape) * (1.0 - smoothstep(0.5, 0.62, shape)));
	METALLIC = 0.68 - oxide * 0.46;
	ROUGHNESS = 0.38 + oxide * 0.42 + grit * 0.13;
}
