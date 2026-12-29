shader_type spatial;

// Stencilled paint on old steel. Rust from the plate below eats through the letters.
#include "res://addons/hatchery/draw/oxide.gdshaderinc"

uniform vec3 ink : source_color = vec3(0.78, 0.74, 0.63);
// 1 is an age of rust. 0 is a fresh stencil.
uniform float wear = 1.0;
// A trace of its own light keeps a sign legible in an unlit hall.
uniform float glow = 0.07;

varying vec3 site;
varying vec3 face;

void vertex() {
	site = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = abs(normalize(mat3(MODEL_MATRIX) * NORMAL));
}

void fragment() {
	vec2 p = face_plane(site, face);
	float pixel = sqrt(length(dFdx(p)) * length(dFdy(p))) + 0.00001;
	float far = smoothstep(0.035, 0.13, pixel);
	float near = 1.0 - smoothstep(0.004, 0.02, pixel);
	float patch = blotches(p, far) + streaks(p, far) * 0.09;
	float grit = mix(0.5, field(p * 148.0), near);
	// Small chips reach further into the paint than the rust that lifted it.
	float chips = mix(0.5, field(p * 46.0), near);
	float lost = smoothstep(0.60, 0.72, patch + (chips - 0.5) * 0.16) * wear;
	// Only flakes come away whole. A ghost of the letter stays in the rust, so a
	// badly corroded sign can still be read.
	if (lost * (0.35 + chips) > 0.92) {
		discard;
	}
	float faded = 0.62 + 0.3 * field(p * 2.7) + 0.16 * grit;
	float scratch = smoothstep(0.8, 0.95, field(p * vec2(3.0, 90.0))) * near * wear;
	vec3 stained = mix(ink * faded, vec3(0.30, 0.15, 0.08), lost * 0.62);
	ALBEDO = stained * (1.0 - 0.45 * scratch);
	EMISSION = ALBEDO * glow;
	METALLIC = 0.05;
	ROUGHNESS = 0.88;
}
