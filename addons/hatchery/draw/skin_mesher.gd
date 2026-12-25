extends RefCounted
## Sculpts one continuous skin over blended shapes (surface nets on a grid,
## worked out in blocks so empty space costs nothing) and weights every vertex to
## the bones it lies over, so a body of many parts is one smooth mesh. Safe to
## run on a worker thread: it makes arrays, no nodes.
##
##     var mesher := SkinMesher.new(shapes, bones, 0.04)
##     while not mesher.step():    # a millisecond or so each; or mesher.build()
##         pass
##     mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesher.arrays())
##
## `shapes` is a SkinShapes (or one extending it) and `bones` the bone each shape
## belongs to. Give `mirror` (bone -> the bone on the other side) for a body that
## is the same on both sides: only x >= 0 is then described and computed, and the
## rest is its mirror image. Without it the whole body is sculpted as described.
##
## Paint is the game's: extend this and override `_paint` (and `_reserve`, for
## how weights are shared). Unless told otherwise the vertices carry
##   UV, UV2.x  rest position, so markings stay put when the body moves
##   COLOR.b    openness: 1 in the open, less in creases
const SkinShapes = preload("res://addons/hatchery/draw/skin_shapes.gd")
const BLOCK: int = 6
## Blocks near the skin are worked out in smaller ones, so less of the space
## around it is computed.
const PART: int = 3
const FAR: float = 10.0
## Shapes further than this behind the nearest one do not move the skin.
const HOLD: float = 0.15
const CORNERS: Array[Vector3] = [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(0, 1, 1), Vector3(1, 1, 1)]
## The 12 edges of a cell as corner pairs; corner bits are x, y, z.
const EDGES: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 0, 2, 1, 3, 4, 6, 5, 7, 0, 4, 1, 5, 2, 6, 3, 7]
## Which corners are inside (as bits) -> the edges the skin crosses.
static var _crossed: Array[PackedInt32Array] = _list_crossed()


## Part of the grid the skin may pass through, and the shapes that make it.
class Part:
	var corner: Vector3i
	var shapes: SkinShapes


var cell: float
var _size := Vector3i.ZERO
var _origin := Vector3.ZERO
var _stride_y: int
var _stride_z: int
var _field: PackedFloat32Array = []
var _all: SkinShapes
var _mirrored: bool
var _mirror_bones: PackedInt32Array = []
var _parts: Array[Part] = []
## What `step` does next, and how far that has got.
var _stage: Callable = _measure
var _at: int = 0
var _bone: PackedInt32Array = []
## Grid cell -> its vertex, or -1.
var _slots: PackedInt32Array = []
var _cells: PackedInt32Array = []
var _points: PackedVector3Array = []
var _normals: PackedVector3Array = []
var _uv: PackedVector2Array = []
var _uv2: PackedVector2Array = []
var _colours: PackedColorArray = []
var _bones: PackedInt32Array = []
var _weights: PackedFloat32Array = []
var _indices: PackedInt32Array = []


func _init(shapes: SkinShapes, bones: PackedInt32Array, cell_size: float, mirror: PackedInt32Array = []) -> void:
	_all = shapes
	_bone = bones
	cell = cell_size
	_mirror_bones = mirror
	_mirrored = not mirror.is_empty()


static func _list_crossed() -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []
	for mask in range(256):
		var edges: PackedInt32Array = []
		for e in range(0, 24, 2):
			if (mask >> EDGES[e]) & 1 != (mask >> EDGES[e + 1]) & 1:
				edges.append_array([EDGES[e], EDGES[e + 1]])
		out.append(edges)
	return out


## The arrays of one ArrayMesh surface.
func build() -> Array:
	while not step():
		pass
	return arrays()


## A small piece of the work, a millisecond or so. True once it is finished.
func step() -> bool:
	if _stage.is_valid():
		_stage.call()
	return not _stage.is_valid()


func _next(stage: Callable) -> void:
	_stage = stage
	_at = 0


func _measure() -> void:
	var low: Vector3 = _all.low - Vector3.ONE * cell * 3.0
	var high: Vector3 = _all.high + Vector3.ONE * cell * 3.0
	# A mirrored body's samples sit half a cell off the mirror plane, starting on
	# its far side.
	_origin = Vector3(-cell * 0.5 if _mirrored else low.x, low.y, low.z)
	for axis in range(3):
		_size[axis] = (int((high[axis] - _origin[axis]) / cell) / BLOCK + 1) * BLOCK + 1
	_stride_y = _size.x
	_stride_z = _size.x * _size.y
	_field.resize(_size.x * _size.y * _size.z)
	_field.fill(FAR)
	_slots.resize(_field.size())
	_slots.fill(-1)
	_next(_fill_field)


func _fill_field() -> void:
	var blocks: Vector3i = (_size - Vector3i.ONE) / BLOCK
	if _at >= blocks.x * blocks.y * blocks.z:
		_next(_surface)
		return
	var corner: Vector3i = Vector3i(_at % blocks.x, _at / blocks.x % blocks.y, _at / (blocks.x * blocks.y)) * BLOCK
	_at += 1
	var block: SkinShapes = _shaping(corner, BLOCK, _all)
	if block == null:
		return
	for z in range(0, BLOCK, PART):
		for y in range(0, BLOCK, PART):
			for x in range(0, BLOCK, PART):
				var part := Part.new()
				part.corner = corner + Vector3i(x, y, z)
				part.shapes = _shaping(part.corner, PART, block)
				if part.shapes != null:
					part.shapes.fill(_field, part.corner, PART, Vector2i(_stride_y, _stride_z), _origin, cell, FAR, _mirrored)
					_parts.append(part)


## The shapes that make the skin in a block, or null when it is all inside
## (then filled in here) or all outside.
func _shaping(corner: Vector3i, side: int, among: SkinShapes) -> SkinShapes:
	var half: float = (side + 1) * cell * 0.5 * sqrt(3.0)
	var gaps: PackedFloat32Array = among.distances(_origin + (Vector3(corner) + Vector3.ONE * side * 0.5) * cell)
	var nearest: float = INF
	var blend: float = HOLD
	for i in range(gaps.size()):
		nearest = minf(nearest, gaps[i])
		blend = maxf(blend, among.blend[i])
	if nearest > half + blend * 0.5:
		return null
	if nearest < -half - cell:
		_fill_solid(corner, side)
		return null
	var reach: float = minf(nearest + 2.0 * half, half) + blend
	var out: SkinShapes = among.empty()
	for i in range(gaps.size()):
		if gaps[i] < reach:
			out.take(among, i)
	return out


func _fill_solid(corner: Vector3i, side: int) -> void:
	for z in range(side):
		for y in range(side):
			var index: int = corner.x + _stride_y * (corner.y + y) + _stride_z * (corner.z + z)
			for x in range(side):
				_field[index + x] = -FAR


## The vertices of one part: one in every cell the skin passes through.
func _surface() -> void:
	if _at >= _parts.size():
		_next(_join)
		return
	var part: Part = _parts[_at]
	_at += 1
	var c: Vector3i = part.corner
	for z in range(c.z, c.z + PART):
		for y in range(c.y, c.y + PART):
			for x in range(c.x, c.x + PART):
				var base: int = x + _stride_y * y + _stride_z * z
				var v0: float = _field[base]
				var v1: float = _field[base + 1]
				var v2: float = _field[base + _stride_y]
				var v3: float = _field[base + _stride_y + 1]
				var v4: float = _field[base + _stride_z]
				var v5: float = _field[base + _stride_z + 1]
				var v6: float = _field[base + _stride_z + _stride_y]
				var v7: float = _field[base + _stride_z + _stride_y + 1]
				var mask: int = int(v0 < 0.0) | int(v1 < 0.0) << 1 | int(v2 < 0.0) << 2 | int(v3 < 0.0) << 3 | int(v4 < 0.0) << 4 | int(v5 < 0.0) << 5 | int(v6 < 0.0) << 6 | int(v7 < 0.0) << 7
				if mask == 0 or mask == 255:
					continue
				var v: Array[float] = [v0, v1, v2, v3, v4, v5, v6, v7]
				var edges: PackedInt32Array = _crossed[mask]
				var sum := Vector3.ZERO
				for e in range(0, edges.size(), 2):
					var i: int = edges[e]
					var j: int = edges[e + 1]
					sum += CORNERS[i].lerp(CORNERS[j], v[i] / (v[i] - v[j]))
				# The field's slope, blended across the cell, is the normal.
				var u: Vector3 = sum / (edges.size() / 2)
				var w: Vector3 = Vector3.ONE - u
				var normal := Vector3(
					((v1 - v0) * w.y + (v3 - v2) * u.y) * w.z + ((v5 - v4) * w.y + (v7 - v6) * u.y) * u.z,
					((v2 - v0) * w.x + (v3 - v1) * u.x) * w.z + ((v6 - v4) * w.x + (v7 - v5) * u.x) * u.z,
					((v4 - v0) * w.x + (v5 - v1) * u.x) * w.y + ((v6 - v2) * w.x + (v7 - v3) * u.x) * u.y)
				var point: Vector3 = _origin + (Vector3(x, y, z) + u) * cell
				# The first cells straddle the mirror plane: sit on it.
				if x == 0 and _mirrored:
					point.x = 0.0
					normal.x = 0.0
				normal = normal.normalized()
				_slots[base] = _points.size()
				_cells.append(base)
				_points.append(point)
				_normals.append(normal)
				_dress(point, normal, part.shapes)


## Skin weights and paint for one vertex.
func _dress(point: Vector3, normal: Vector3, shapes: SkinShapes) -> void:
	var gaps: PackedFloat32Array = shapes.distances(point)
	var nearest: float = INF
	for gap in gaps:
		nearest = minf(nearest, gap)
	var near: PackedInt32Array = []
	var shares: PackedFloat32Array = []
	var held: PackedInt32Array = []
	var pull: PackedFloat32Array = []
	var total: float = 0.0
	for i in range(gaps.size()):
		if gaps[i] - nearest > HOLD:
			continue
		var weight: float = exp((nearest - gaps[i]) * 26.0)
		var shape: int = shapes.index[i]
		var bone: int = _bone[shape]
		var place: int = held.find(bone)
		if place == -1:
			held.append(bone)
			pull.append(weight)
		else:
			pull[place] += weight
		near.append(shape)
		shares.append(weight)
		total += weight
	_reserve(point, normal, held, pull)
	# A vertex can follow four bones: let go of the weakest.
	var kept: float = total
	while held.size() > 4:
		var weakest: int = 0
		for i in range(1, pull.size()):
			if pull[i] < pull[weakest]:
				weakest = i
		kept -= pull[weakest]
		held.remove_at(weakest)
		pull.remove_at(weakest)
	for i in range(4):
		var used: bool = i < held.size()
		_bones.append(held[i] if used else 0)
		_weights.append(pull[i] / kept if used else 0.0)
	_paint(point, normal, near, shares, total)


## Override to share a vertex between its bones differently: `held` are the
## bones, `pull` how much each has of it. The sum of `pull` must stay the same.
func _reserve(_point: Vector3, _normal: Vector3, _held: PackedInt32Array, _pull: PackedFloat32Array) -> void:
	pass


## Override to paint a vertex: append one entry each to `_uv`, `_uv2` and
## `_colours`. `near` are the shapes it lies over, `shares` how much of it each
## has and `total` their sum.
func _paint(point: Vector3, normal: Vector3, _near: PackedInt32Array, _shares: PackedFloat32Array, _total: float) -> void:
	_uv.append(Vector2(point.x, point.y))
	_uv2.append(Vector2(point.z, 0.0))
	_colours.append(Color(1, 1, _openness(point, normal), 1))


## 1 in the open, less in creases: the field a little way off the skin.
func _openness(point: Vector3, normal: Vector3) -> float:
	var total: float = 0.0
	for step_out: float in [0.1, 0.24]:
		var at: Vector3 = (point + normal * step_out - _origin) / cell
		if _mirrored:
			at.x = absf(at.x - 0.5) + 0.5
		var on: Vector3i = Vector3i(at.round()).clamp(Vector3i.ZERO, _size - Vector3i.ONE)
		total += clampf(_field[on.x + _stride_y * on.y + _stride_z * on.z] / step_out, 0.0, 1.0)
	return total * 0.5


## Joins the vertices up, some at a time.
func _join() -> void:
	var count: int = _points.size()
	for n in range(_at, mini(_at + 200, count)):
		var base: int = _cells[n]
		var inside: bool = _field[base] < 0.0
		var in_first: bool = base % _stride_y == 0
		# Each crossed grid edge joins the four cells around it.
		if not in_first and inside != (_field[base + 1] < 0.0):
			_quad(_slots[base], _slots[base - _stride_y], _slots[base - _stride_y - _stride_z], _slots[base - _stride_z], inside, count)
		if in_first:
			continue
		if inside != (_field[base + _stride_y] < 0.0):
			_quad(_slots[base], _slots[base - _stride_z], _slots[base - _stride_z - 1], _slots[base - 1], inside, count)
		if inside != (_field[base + _stride_z] < 0.0):
			_quad(_slots[base], _slots[base - 1], _slots[base - 1 - _stride_y], _slots[base - _stride_y], inside, count)
	_at += 200
	if _at >= count:
		if _mirrored:
			_mirror()
		_next(Callable())


## One quad, and its mirror image on a mirrored body, facing out of it.
func _quad(a: int, b: int, c: int, d: int, inside_first: bool, count: int) -> void:
	if a < 0 or b < 0 or c < 0 or d < 0:
		return
	if not _mirrored:
		_indices.append_array([a, c, b, a, d, c] if inside_first else [a, b, c, a, c, d])
	elif not inside_first:
		_indices.append_array([a, b, c, a, c, d, a + count, c + count, b + count, a + count, d + count, c + count])
	else:
		_indices.append_array([a, c, b, a, d, c, a + count, b + count, c + count, a + count, c + count, d + count])


## Adds the other half of every vertex list: same order, other side.
func _mirror() -> void:
	var flip := Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)
	_points.append_array(flip * _points)
	_normals.append_array(flip * _normals)
	_uv.append_array(Transform2D(Vector2(-1, 0), Vector2(0, 1), Vector2.ZERO) * _uv)
	_uv2.append_array(_uv2.duplicate())
	_colours.append_array(_colours.duplicate())
	_weights.append_array(_weights.duplicate())
	for i in range(_bones.size()):
		_bones.append(_mirror_bones[_bones[i]])


func arrays() -> Array:
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = _points
	out[Mesh.ARRAY_NORMAL] = _normals
	out[Mesh.ARRAY_TEX_UV] = _uv
	out[Mesh.ARRAY_TEX_UV2] = _uv2
	out[Mesh.ARRAY_COLOR] = _colours
	out[Mesh.ARRAY_BONES] = _bones
	out[Mesh.ARRAY_WEIGHTS] = _weights
	out[Mesh.ARRAY_INDEX] = _indices
	return out
