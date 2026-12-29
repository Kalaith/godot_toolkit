extends RefCounted
## A box with rounded edges, for plates, cabinets and casings: six matching grids of
## sixteen points. Only the corners' spread depends on the size, so the grid is
## worked out once and each box is a stretch of it.

const POINTS: int = 96

## Which corner of the core each point rounds, as signs on the three axes.
static var corners: PackedVector3Array = []
static var normals: PackedVector3Array = []
static var indices: PackedInt32Array = []
## How bare each point is worn: most where its normal leans between the axes.
static var wear: PackedFloat32Array = []
static var _made: Dictionary[Vector3, PackedVector3Array] = {}


## The points of a box of `size` metres, in the order of `normals`.
static func points(size: Vector3) -> PackedVector3Array:
	if _made.has(size):
		return _made[size]
	if corners.is_empty():
		_work_out()
	var radius: float = minf(0.26, size[size.min_axis_index()] * 0.24)
	var core: Vector3 = size * 0.5 - Vector3.ONE * radius
	var out: PackedVector3Array = []
	out.resize(POINTS)
	for i: int in POINTS:
		out[i] = corners[i] * core + normals[i] * radius
	_made[size] = out
	return out


## The same box as a mesh one unit across, for a node scaled to `size`: the
## rounding comes out even once the scale is applied. Keep one per size.
static func unit_mesh(size: Vector3) -> ArrayMesh:
	var data: Array = []
	data.resize(Mesh.ARRAY_MAX)
	var shrunk: PackedVector3Array = points(size).duplicate()
	var leaning: PackedVector3Array = []
	for i: int in POINTS:
		shrunk[i] /= size
		leaning.append((normals[i] * size).normalized())
	data[Mesh.ARRAY_VERTEX] = shrunk
	data[Mesh.ARRAY_NORMAL] = leaning
	data[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return mesh


static func _work_out() -> void:
	for axis: int in 3:
		var u: int = (axis + 1) % 3
		var v: int = (axis + 2) % 3
		for side: int in [-1, 1]:
			var start: int = corners.size()
			for row: int in 4:
				for col: int in 4:
					var corner: Vector3 = Vector3.ZERO
					corner[axis] = side
					corner[u] = 1.0 if col > 1 else -1.0
					corner[v] = 1.0 if row > 1 else -1.0
					var normal: Vector3 = Vector3.ZERO
					normal[axis] = side
					normal[u] = corner[u] if col in [0, 3] else 0.0
					normal[v] = corner[v] if row in [0, 3] else 0.0
					normal = normal.normalized()
					corners.append(corner)
					normals.append(normal)
					var lean: Vector3 = normal.abs()
					wear.append(clampf((1.0 - lean[lean.max_axis_index()]) * 3.4, 0.0, 1.0))
					if row < 3 and col < 3:
						var a: int = start + row * 4 + col
						var b: int = a + (4 if side > 0 else 1)
						var c: int = a + (1 if side > 0 else 4)
						indices.append_array([a, b, c, c, b, a + 5])
