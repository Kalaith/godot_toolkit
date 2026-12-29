shader_type spatial;

// Steel plating read from centimetres away, for a Sculpt model. Vertex colour is the
// paint. Its alpha names the surface: 0 lit, 0.5 rubber, 0.75 bare metal, 1 paint.
// UV.x marks bevels, where paint chips first. Wear follows each part's own
// coordinates, so it never slides when the part moves.
uniform float grain = 1.0;
uniform float live = 1.0;

varying vec3 site;

float speck(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float field(vec3 p) {
	vec3 cell = floor(p);
	vec3 w = smoothstep(vec3(0.0), vec3(1.0), fract(p));
	vec2 o = vec2(0.0, 1.0);
	return mix(
		mix(mix(speck(cell), speck(cell + o.yxx), w.x), mix(speck(cell + o.xyx), speck(cell + o.yyx), w.x), w.y),
		mix(mix(speck(cell + o.xxy), speck(cell + o.yxy), w.x), mix(speck(cell + o.xyy), speck(cell + o.yyy), w.x), w.y), w.z);
}

void vertex() {
	site = VERTEX;
}

void fragment() {
	vec3 p = site * grain + 40.0;
	float patch = field(p * 34.0) * 0.5 + field(p * 110.0) * 0.32 + field(p * 320.0) * 0.18;
	float grit = field(p * 900.0);
	float lit = 1.0 - step(0.25, COLOR.a);
	float rubber = step(0.25, COLOR.a) * (1.0 - step(0.62, COLOR.a));
	float bare = step(0.62, COLOR.a) * (1.0 - step(0.88, COLOR.a));
	float coated = step(0.88, COLOR.a);
	float chip = coated * smoothstep(0.42, 0.62, UV.x * 0.62 + (patch - 0.5) * 1.1);
	float oxide = coated * smoothstep(0.62, 0.72, patch) + bare * smoothstep(0.66, 0.82, patch) * 0.55;
	float scratch = coated * smoothstep(0.83, 0.95, field(p * vec3(46.0, 46.0, 1100.0))) * 0.5;
	// Grease settles in broad soft patches.
	float soot = smoothstep(0.35, 0.75, field(p * 17.0 + 9.0));
	vec3 base = COLOR.rgb * (0.8 + patch * 0.3 + grit * 0.12) * mix(1.0, 0.62, soot * (1.0 - bare * 0.5));
	vec3 metal = vec3(0.27, 0.265, 0.25) * (0.75 + grit * 0.45);
	vec3 rust = vec3(0.15, 0.056, 0.022) * (0.6 + grit * 0.8);
	base = mix(base, rust, clamp(oxide, 0.0, 1.0) * 0.85);
	base = mix(base, metal, max(chip * 0.9, scratch * 0.5));
	ALBEDO = mix(base, COLOR.rgb * 0.25, lit);
	METALLIC = (bare * 0.7 + chip * 0.6 + coated * 0.12) * (1.0 - clamp(oxide, 0.0, 1.0));
	ROUGHNESS = clamp(mix(mix(0.62, 0.4, bare), 0.86, max(rubber, clamp(oxide, 0.0, 1.0))) + soot * 0.12 - chip * 0.12, 0.3, 1.0);
	// A trace of fill keeps the hand readable in unlit halls.
	EMISSION = COLOR.rgb * lit * live + base * 0.035 * (1.0 - lit);
}
