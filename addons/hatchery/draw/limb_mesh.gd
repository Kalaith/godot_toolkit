extends RefCounted
## Smooth bodies from a skeleton. A chain of joints, each a position and a
## half-width and half-depth, becomes one closed tube: a Catmull-Rom spline
## runs through the joints, elliptical cross-sections ease between their sizes
## and both ends round off into domes, so neighbouring shapes overlap at the
## joints and a bent elbow or knee shows no gap. The joints shape the mesh and
## are never drawn themselves. For a tube rebuilt as it moves see tube_mesh.gd.

## Vertices around each cross-section.
const SEGMENTS: int = 18
## Cross-sections sampled along each span between two joints.
const RINGS_PER_SPAN: int = 6
## Cross-sections in each rounded end, the tip included.
const CAP_RINGS: int = 4
## The thinnest a cross-section may ease to between two joints.
const MIN_SIZE: float = 0.004

## Every tube built so far by its inputs: figures with the same shape share
## their meshes, and each instance takes its own material.
static var _built: Dictionary = {}


## A tube through `points` (in order), each with its (half-width,
## half-depth) in `sizes`. The width lies along `side`, kept square to the
## chain; the depth lies across it. `cap_depth` scales the rounded ends (1.0
## is a half-ellipsoid as deep as the end is thin; 0.0 is a flat cut).
## `square` swells the cross-sections from ellipses (0.0) towards rounded
## squares (1.0), for stone and other blocky shapes.
static func tube(points: PackedVector3Array, sizes: PackedVector2Array, side: Vector3, cap_depth: float = 1.0, square: float = 0.0) -> ArrayMesh:
	var key: int = hash([points, sizes, side, cap_depth, square])
	if not _built.has(key):
		_built[key] = _tube(points, sizes, side, cap_depth, square)
	return _built[key]


static func _tube(points: PackedVector3Array, sizes: PackedVector2Array, side: Vector3, cap_depth: float, square: float) -> ArrayMesh:
	var centres := PackedVector3Array()
	var radii := PackedVector2Array()
	_sample(points, sizes, centres, radii)
	var rings: Array[PackedVector3Array] = []
	var count: int = centres.size()
	var start_frame: Array[Vector3] = _frame(centres, 0, side)
	var end_frame: Array[Vector3] = _frame(centres, count - 1, side)
	var power: float = 2.0 / (2.0 + square * 4.0)
	_cap(rings, centres[0], radii[0], start_frame, -1.0, cap_depth, power)
	for index in count:
		rings.append(_ring(centres[index], radii[index], _frame(centres, index, side), power))
	var end_rings: Array[PackedVector3Array] = []
	_cap(end_rings, centres[count - 1], radii[count - 1], end_frame, 1.0, cap_depth, power)
	end_rings.reverse()
	rings.append_array(end_rings)
	return _stitch(rings)


## Grows every size by `extra` (and its depth by `extra_depth`, or `extra`
## when that is negative): the outline of clothing laid over a body part.
static func clothe(sizes: PackedVector2Array, extra: float, extra_depth: float = -1.0) -> PackedVector2Array:
	var grown := PackedVector2Array()
	var depth: float = extra if extra_depth < 0.0 else extra_depth
	for size in sizes:
		grown.append(size + Vector2(extra, depth))
	return grown


# --- Construction -------------------------------------------------------------

## Samples the spline through the joints, easing the sizes the same way.
static func _sample(points: PackedVector3Array, sizes: PackedVector2Array, centres: PackedVector3Array, radii: PackedVector2Array) -> void:
	var last: int = points.size() - 1
	for span in last:
		var before: Vector3 = points[span - 1] if span > 0 else points[0] * 2.0 - points[1]
		var after: Vector3 = points[span + 2] if span + 2 <= last else points[last] * 2.0 - points[last - 1]
		var size_before: Vector2 = sizes[span - 1] if span > 0 else sizes[0]
		var size_after: Vector2 = sizes[span + 2] if span + 2 <= last else sizes[last]
		for step in RINGS_PER_SPAN:
			var weight: float = float(step) / float(RINGS_PER_SPAN)
			centres.append(points[span].cubic_interpolate(points[span + 1], before, after, weight))
			var size: Vector2 = sizes[span].cubic_interpolate(sizes[span + 1], size_before, size_after, weight)
			radii.append(Vector2(maxf(size.x, MIN_SIZE), maxf(size.y, MIN_SIZE)))
	centres.append(points[last])
	radii.append(sizes[last])


## [along, width direction, depth direction] at sample `index`.
static func _frame(centres: PackedVector3Array, index: int, side: Vector3) -> Array[Vector3]:
	var ahead: Vector3 = centres[mini(index + 1, centres.size() - 1)]
	var behind: Vector3 = centres[maxi(index - 1, 0)]
	var along: Vector3 = (ahead - behind).normalized()
	var across: Vector3 = side - along * side.dot(along)
	if across.length_squared() < 0.0001:
		across = along.cross(Vector3.FORWARD)
	across = across.normalized()
	return [along, across, along.cross(across).normalized()]


## A cross-section: an ellipse when `power` is 1.0, squarer below it.
static func _ring(centre: Vector3, radius: Vector2, frame: Array[Vector3], power: float = 1.0) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for segment in SEGMENTS:
		var angle: float = TAU * float(segment) / float(SEGMENTS)
		var across: float = signf(cos(angle)) * pow(absf(cos(angle)), power)
		var deep: float = signf(sin(angle)) * pow(absf(sin(angle)), power)
		ring.append(centre + frame[1] * across * radius.x + frame[2] * deep * radius.y)
	return ring


## The rounded end beyond `centre`, `direction` -1 before the chain and +1
## after it, appended tip first.
static func _cap(rings: Array[PackedVector3Array], centre: Vector3, radius: Vector2, frame: Array[Vector3], direction: float, depth_scale: float, power: float) -> void:
	var depth: float = minf(radius.x, radius.y) * depth_scale
	for step in CAP_RINGS:
		var angle: float = PI * 0.5 * float(step) / float(CAP_RINGS)
		var shift: Vector3 = frame[0] * direction * depth * pow(cos(angle), power)
		rings.append(_ring(centre + shift, radius * maxf(pow(sin(angle), power), 0.001), frame, power))


## Joins neighbouring rings into faces, sharing each vertex so the normals run
## smooth all the way round.
static func _stitch(rings: Array[PackedVector3Array]) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in rings:
		for vertex in ring:
			tool.add_vertex(vertex)
	for index in rings.size() - 1:
		var here: int = index * SEGMENTS
		var next: int = here + SEGMENTS
		for segment in SEGMENTS:
			var turn: int = (segment + 1) % SEGMENTS
			tool.add_index(here + segment)
			tool.add_index(next + segment)
			tool.add_index(next + turn)
			tool.add_index(here + segment)
			tool.add_index(next + turn)
			tool.add_index(here + turn)
	tool.generate_normals()
	return tool.commit()
