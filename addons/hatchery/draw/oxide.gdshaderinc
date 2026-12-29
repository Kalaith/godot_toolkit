// Rust in world space, so paint and the steel beneath it wear in the same places.
float grain(vec2 p) {
	vec3 seed = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	seed += dot(seed, seed.yzx + 33.33);
	return fract((seed.x + seed.y) * seed.z);
}

float field(vec2 p) {
	vec2 cell = floor(p);
	vec2 weight = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(grain(cell), grain(cell + vec2(1.0, 0.0)), weight.x),
		mix(grain(cell + vec2(0.0, 1.0)), grain(cell + vec2(1.0)), weight.x), weight.y);
}

// The world plane a face lies in.
vec2 face_plane(vec3 site, vec3 face) {
	return face.y > 0.7 ? site.xz : (face.z > face.x ? site.xy : site.zy);
}

// Blotches of corrosion. `far` fades the close grain out before it speckles.
float blotches(vec2 p, float far) {
	float patch = mix(field(p * 1.8) * 0.48 + field(p * 7.5) * 0.29 + field(p * 32.0) * 0.23, 0.5, far * 0.85);
	float stain = field(p * 0.11) * 0.55 + field(p * 0.43) * 0.45;
	return patch + far * (stain - 0.5) * 0.75;
}

// Streaks where water once ran down the plate.
float streaks(vec2 p, float far) {
	return mix(field(p * vec2(31.0, 1.9)), 0.5, far);
}
