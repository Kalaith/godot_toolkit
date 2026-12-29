extends RefCounted
## Smooth tubes for organic shapes that move (tails, legs, necks, hoses):
## `build` can sweep into the same mesh again each frame. For still limbs with
## a fixed width direction see limb_mesh.gd. Rings are swept along a spine of
## points, each an ellipse with its own two radii, closed by rounded caps: one
## continuous surface instead of beads of primitives, so an ink line runs
## unbroken round it. Rings face along the spine by parallel transport from
## `first_normal`: a ring's x radius lies along that normal, its y across it.

const CAP_RINGS: int = 3


## Catmull-Rom samples through `points`, `steps` per span, ends included.
static func smooth(points: PackedVector3Array, steps: int) -> PackedVector3Array:
	var result := PackedVector3Array()
	var last: int = points.size() - 1
	for span in last:
		var p0: Vector3 = points[maxi(span - 1, 0)]
		var p1: Vector3 = points[span]
		var p2: Vector3 = points[span + 1]
		var p3: Vector3 = points[mini(span + 2, last)]
		for step in steps:
			result.append(p1.cubic_interpolate(p2, p0, p3, float(step) / float(steps)))
	result.append(points[last])
	return result


## The same smoothing for the radii keyed at each point.
static func smooth_radii(radii: PackedVector2Array, steps: int) -> PackedVector2Array:
	var result := PackedVector2Array()
	var last: int = radii.size() - 1
	for span in last:
		var r0: Vector2 = radii[maxi(span - 1, 0)]
		var r1: Vector2 = radii[span]
		var r2: Vector2 = radii[span + 1]
		var r3: Vector2 = radii[mini(span + 2, last)]
		for step in steps:
			result.append(r1.cubic_interpolate(r2, r0, r3, float(step) / float(steps)))
	result.append(radii[last])
	return result


## A tube through key `points` with key `radii`, smoothed `steps` per span.
## Pass `into` to rebuild an existing mesh in place (an animated tube).
static func build(points: PackedVector3Array, radii: PackedVector2Array, first_normal: Vector3, steps: int = 4, sides: int = 12, cap_start: bool = true, cap_end: bool = true, into: ArrayMesh = null) -> ArrayMesh:
	var spine: PackedVector3Array = smooth(points, steps)
	var widths: PackedVector2Array = smooth_radii(radii, steps)
	var result: ArrayMesh = into if into != null else ArrayMesh.new()
	result.clear_surfaces()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays(spine, widths, first_normal, sides, cap_start, cap_end))
	return result


static func arrays(spine: PackedVector3Array, radii: PackedVector2Array, first_normal: Vector3, sides: int, cap_start: bool, cap_end: bool) -> Array:
	var count: int = spine.size()
	var tangents: Array[Vector3] = []
	var normals: Array[Vector3] = []
	var normal: Vector3 = first_normal
	for index in count:
		var tangent: Vector3 = (spine[mini(index + 1, count - 1)] - spine[maxi(index - 1, 0)]).normalized()
		normal = normal - tangent * normal.dot(tangent)
		if normal.length_squared() < 0.0001:
			normal = tangent.cross(Vector3.UP if absf(tangent.y) < 0.9 else Vector3.RIGHT)
		normal = normal.normalized()
		tangents.append(tangent)
		normals.append(normal)
	var vertices := PackedVector3Array()
	var shading := PackedVector3Array()
	var rings: int = 0
	if cap_start:
		var depth: float = (radii[0].x + radii[0].y) * 0.5
		for cap in range(CAP_RINGS, 0, -1):
			var angle: float = PI * 0.5 * float(cap) / float(CAP_RINGS + 1)
			_ring(vertices, shading, spine[0] - tangents[0] * depth * sin(angle), tangents[0], normals[0], radii[0] * cos(angle), cos(angle), -sin(angle), sides)
			rings += 1
	for index in count:
		var before: int = maxi(index - 1, 0)
		var after: int = mini(index + 1, count - 1)
		var run: float = maxf(spine[before].distance_to(spine[after]), 0.0001)
		var slope: float = -((radii[after].x + radii[after].y) - (radii[before].x + radii[before].y)) * 0.5 / run
		_ring(vertices, shading, spine[index], tangents[index], normals[index], radii[index], 1.0, slope, sides)
		rings += 1
	if cap_end:
		var last: int = count - 1
		var depth: float = (radii[last].x + radii[last].y) * 0.5
		for cap in range(1, CAP_RINGS + 1):
			var angle: float = PI * 0.5 * float(cap) / float(CAP_RINGS + 1)
			_ring(vertices, shading, spine[last] + tangents[last] * depth * sin(angle), tangents[last], normals[last], radii[last] * cos(angle), cos(angle), sin(angle), sides)
			rings += 1
	var indices := PackedInt32Array()
	for ring in rings - 1:
		for side in sides:
			var a0: int = ring * sides + side
			var a1: int = ring * sides + (side + 1) % sides
			indices.append_array([a0, a0 + sides, a1, a1, a0 + sides, a1 + sides])
	if cap_start:
		var apex: int = vertices.size()
		vertices.append(spine[0] - tangents[0] * (radii[0].x + radii[0].y) * 0.5)
		shading.append(-tangents[0])
		for side in sides:
			indices.append_array([apex, side, (side + 1) % sides])
	if cap_end:
		var apex: int = vertices.size()
		var last: int = count - 1
		vertices.append(spine[last] + tangents[last] * (radii[last].x + radii[last].y) * 0.5)
		shading.append(tangents[last])
		var final: int = (rings - 1) * sides
		for side in sides:
			indices.append_array([final + side, apex, final + (side + 1) % sides])
	var result: Array = []
	result.resize(Mesh.ARRAY_MAX)
	result[Mesh.ARRAY_VERTEX] = vertices
	result[Mesh.ARRAY_NORMAL] = shading
	result[Mesh.ARRAY_INDEX] = indices
	return result


## One elliptical ring; its normals lean `along` out and `lean` down the spine
## (a taper, or the curve of a cap).
static func _ring(vertices: PackedVector3Array, shading: PackedVector3Array, at: Vector3, tangent: Vector3, normal: Vector3, radius: Vector2, along: float, lean: float, sides: int) -> void:
	var binormal: Vector3 = tangent.cross(normal)
	var rx: float = maxf(radius.x, 0.0001)
	var ry: float = maxf(radius.y, 0.0001)
	for side in sides:
		var angle: float = TAU * float(side) / float(sides)
		vertices.append(at + normal * cos(angle) * radius.x + binormal * sin(angle) * radius.y)
		var out: Vector3 = (normal * cos(angle) / rx + binormal * sin(angle) / ry).normalized()
		shading.append((out * along + tangent * lean).normalized())
