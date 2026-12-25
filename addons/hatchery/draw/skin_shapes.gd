extends RefCounted
## Round shapes for SkinMesher to sculpt a skin over: tapered capsules laid out
## as flat numbers, each melting into those before it by its own `blend`. A
## `wide` one is squeezed so that it is round here and an oval in the world.
##
##     var shapes: SkinShapes = SkinShapes.of([{"a": Vector3.ZERO, "b": Vector3.UP,
##         "ra": 0.3, "rb": 0.2, "wide": 1.0, "blend": 0.1}])
##
## For shapes of another kind, extend this and override `empty`, `take`,
## `distances`, `blended` and `fill`, and set `low`, `high`, `blend` and `index`.

var a: PackedVector3Array = []
var ab: PackedVector3Array = []
## ab / |ab|^2, so a dot product gives how far along it a point is.
var along: PackedVector3Array = []
var ra: PackedFloat32Array = []
var taper: PackedFloat32Array = []
var narrow: PackedFloat32Array = []
var blend: PackedFloat32Array = []
## Which of the whole body's shapes each one is.
var index: PackedInt32Array = []
## The room the shapes take up; only known for a whole body.
var low := Vector3.INF
var high := -Vector3.INF


## Shapes from dictionaries of {a, b, ra, rb, wide, blend}.
static func of(list: Array[Dictionary]) -> RefCounted:
	var out: RefCounted = load("res://addons/hatchery/draw/skin_shapes.gd").new()
	for shape in list:
		out.add(shape)
	return out


func add(shape: Dictionary) -> void:
	var squeeze := Vector3(1.0 / shape.wide, 1, 1)
	var way: Vector3 = (shape.b - shape.a) * squeeze
	index.append(a.size())
	a.append(shape.a * squeeze)
	ab.append(way)
	along.append(way / maxf(way.length_squared(), 0.000001))
	ra.append(shape.ra)
	taper.append(shape.rb - shape.ra)
	narrow.append(squeeze.x)
	blend.append(shape.blend)
	for end: Array in [[shape.a, shape.ra], [shape.b, shape.rb]]:
		var reach := Vector3(end[1] * shape.wide, end[1], end[1])
		low = low.min(end[0] - reach)
		high = high.max(end[0] + reach)


func size() -> int:
	return index.size()


## A set of the same kind with nothing in it.
func empty() -> RefCounted:
	return get_script().new()


## Copies one shape over from another set.
func take(from: RefCounted, i: int) -> void:
	a.append(from.a[i])
	ab.append(from.ab[i])
	along.append(from.along[i])
	ra.append(from.ra[i])
	taper.append(from.taper[i])
	narrow.append(from.narrow[i])
	blend.append(from.blend[i])
	index.append(from.index[i])


## How far `p` is from each shape alone; negative inside.
func distances(p: Vector3) -> PackedFloat32Array:
	var out: PackedFloat32Array = []
	out.resize(a.size())
	for i in range(a.size()):
		var q: Vector3 = Vector3(p.x * narrow[i], p.y, p.z) - a[i]
		var t: float = clampf(q.dot(along[i]), 0.0, 1.0)
		out[i] = (q - ab[i] * t).length() - ra[i] - taper[i] * t
	return out


## How far `p` is from the skin over all of them; negative inside.
func blended(p: Vector3) -> float:
	var gaps: PackedFloat32Array = distances(p)
	var d: float = 1000.0
	for i in range(gaps.size()):
		var h: float = maxf(blend[i] - absf(d - gaps[i]), 0.0)
		d = minf(d, gaps[i]) - h * h * 0.25 / blend[i]
	return d


## Where the skin is, going from `inside` toward `way`.
func march(inside: Vector3, way: Vector3) -> Vector3:
	var out: Vector3 = way.normalized()
	var t: float = 0.0
	for i in range(28):
		var d: float = blended(inside + out * t)
		if d > -0.004:
			break
		t += maxf(-d * 0.85, 0.006)
	return inside + out * t


## Writes the distance to the skin into a cube of a mesher's grid, `side`
## samples along each edge. `mirrored`: x below 0 counts as above it.
func fill(field: PackedFloat32Array, corner: Vector3i, side: int, strides: Vector2i, origin: Vector3, cell: float, far: float, mirrored: bool) -> void:
	var count: int = a.size()
	for z in range(side):
		for y in range(side):
			var at: int = corner.x + strides.x * (corner.y + y) + strides.y * (corner.z + z)
			for x in range(side):
				var p: Vector3 = origin + Vector3(corner.x + x, corner.y + y, corner.z + z) * cell
				var px: float = absf(p.x) if mirrored else p.x
				var d: float = far
				for i in range(count):
					p.x = px * narrow[i]
					var q: Vector3 = p - a[i]
					var t: float = clampf(q.dot(along[i]), 0.0, 1.0)
					var near: float = (q - ab[i] * t).length() - ra[i] - taper[i] * t
					var h: float = blend[i] - absf(d - near)
					if near < d:
						d = near
					if h > 0.0:
						d -= h * h * 0.25 / blend[i]
				field[at + x] = d
