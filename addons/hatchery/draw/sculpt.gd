extends "res://addons/hatchery/draw/baked_model.gd"
## Shaped parts for close viewing: bevelled plates and links cut from an outline,
## turned drums, and hoses. Bevels carry their wear in UV.x for robot_steel.
## `frame` moves everything added after it is set. Colour alpha names the surface:
## `lit`, `rubber`, `bare` metal, or paint when left at 1.

const ALONG: Vector3 = Vector3(PI / 2, 0, 0)
const AHEAD: Vector3 = Vector3(-PI / 2, 0, 0)
const ACROSS: Vector3 = Vector3(0, 0, PI / 2)
const RUBBER: float = 0.5
const BARE: float = 0.75

## Unit circles by side count, and how rings of points are joined.
static var _rims: Dictionary[int, PackedVector3Array] = {}
static var _bands: Dictionary[Array, PackedInt32Array] = {}

var frame: Transform3D = Transform3D.IDENTITY
var wear: PackedFloat32Array = []


static func rubber(color: Color) -> Color:
	return Color(color, RUBBER)


static func bare(color: Color) -> Color:
	return Color(color, BARE)


## A plate lying flat: the outline is (x, z), the thickness runs along y.
func plate(outline: PackedVector2Array, thick: float, at: Vector3, color: Color, rot: Vector3 = Vector3.ZERO, bevel: float = 0.003) -> void:
	var lie: Basis = Basis(Vector3.RIGHT, Vector3.BACK, Vector3.UP)
	_extrude(outline, thick, Transform3D(Basis.from_euler(rot) * lie, at), color, bevel)


## A limb seen from the side: the outline is (forward, up), the width runs along x.
func link(outline: PackedVector2Array, width: float, at: Vector3, color: Color, bevel: float = 0.003) -> void:
	_extrude(outline, width, Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), at), color, bevel)


## A short cylinder around local y with worn chamfers.
func drum(at: Vector3, radius: float, height: float, color: Color, rot: Vector3 = Vector3.ZERO, sides: int = 20) -> void:
	var cut: float = minf(0.004, minf(radius, height) * 0.2)
	var half: float = height * 0.5
	lathe([Vector2(0, -half), Vector2(radius - cut, -half), Vector2(radius, cut - half),
		Vector2(radius, half - cut), Vector2(radius - cut, half), Vector2(0, half)], at, color, rot, sides)


## Turn a profile of (radius, height) points around local y. Short steps are bevels.
func lathe(profile: PackedVector2Array, at: Vector3, color: Color, rot: Vector3 = Vector3.ZERO, sides: int = 20) -> void:
	var place: Transform3D = frame * Transform3D(Basis.from_euler(rot), at)
	if not _rims.has(sides):
		var circle: PackedVector3Array = []
		for side: int in sides + 1:
			circle.append(Vector3(cos(TAU * side / sides), 0, sin(TAU * side / sides)))
		_rims[sides] = circle
	var rim: PackedVector3Array = _rims[sides]
	for i: int in profile.size() - 1:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i + 1]
		var out: Vector2 = Vector2(b.y - a.y, a.x - b.x).normalized()
		var first: int = points.size()
		points.append_array(_level(place, a.x, a.y) * rim)
		points.append_array(_level(place, b.x, b.y) * rim)
		var facing: PackedVector3Array = _level(Transform3D(place.basis, Vector3.ZERO), out.x, out.y) * rim
		normals.append_array(facing)
		normals.append_array(facing)
		_finish_band(first, 2, rim.size(), color, 1.0 if a.distance_to(b) < 0.0065 else 0.0)


## Takes the unit circle to a rim of `radius` at `height`.
func _level(place: Transform3D, radius: float, height: float) -> Transform3D:
	return place * Transform3D(Basis.from_scale(Vector3(radius, 1.0, radius)), Vector3.UP * height)


## Paints and joins `rows` rings of `across` points each, wound to face out.
func _finish_band(first: int, rows: int, across: int, color: Color, worn: float) -> void:
	_paint(rows * across, color)
	_wear(rows * across, worn)
	# A ring may be a single point, so both halves of the first face are asked.
	var a: Vector3 = points[first]
	var c: Vector3 = points[first + across + 1]
	var turn: Vector3 = (points[first + across] - a).cross(c - a) + (c - a).cross(points[first + 1] - a)
	var shape: Array = [rows, across, turn.dot(normals[first] + normals[first + 1]) > 0.0]
	if not _bands.has(shape):
		var band: PackedInt32Array = []
		for row: int in rows - 1:
			for side: int in across - 1:
				var p: int = row * across + side
				var q: int = p + across
				band.append_array([p, q + 1, q, p, p + 1, q + 1] if shape[2] else [p, q, q + 1, p, q + 1, p + 1])
		_bands[shape] = band
	_join(first, _bands[shape])


## A round hose through every listed point.
func hose(through: PackedVector3Array, radius: float, color: Color) -> void:
	var path: PackedVector3Array = []
	var last: int = through.size() - 1
	for i: int in last:
		for part: int in 6:
			path.append(through[i].cubic_interpolate(through[i + 1], through[maxi(i - 1, 0)], through[mini(i + 2, last)], part / 6.0))
	path.append(through[last])
	var side: Vector3 = (path[1] - path[0]).cross(Vector3(0.31, 0.83, 0.47)).normalized()
	var first: int = points.size()
	for i: int in path.size():
		var heading: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		side = (side - heading * side.dot(heading)).normalized()
		var up: Vector3 = heading.cross(side)
		for j: int in 9:
			var spoke: Vector3 = side * cos(TAU * j / 8) + up * sin(TAU * j / 8)
			points.append(frame * (path[i] + spoke * radius))
			normals.append(frame.basis * spoke)
	_finish_band(first, path.size(), 9, color, 0.0)


func _extrude(shape: PackedVector2Array, depth: float, place: Transform3D, color: Color, bevel: float) -> void:
	var outline: PackedVector2Array = shape.duplicate()
	var area: float = 0.0
	for i: int in outline.size():
		area += outline[i].cross(outline[(i + 1) % outline.size()])
	if area < 0.0:
		outline.reverse()
	var count: int = outline.size()
	var inner: PackedVector2Array = []
	for i: int in count:
		var a: Vector2 = (outline[i] - outline[(i + count - 1) % count]).normalized()
		var b: Vector2 = (outline[(i + 1) % count] - outline[i]).normalized()
		var lean: Vector2 = Vector2(-a.y, a.x) + Vector2(-b.y, b.x)
		inner.append(outline[i] + lean * bevel / maxf(0.5, lean.length_squared() * 0.5))
	var spot: Transform3D = frame * place
	var half: float = depth * 0.5
	var caps: PackedInt32Array = Geometry2D.triangulate_polygon(inner)
	for end: int in [-1, 1]:
		var out: Vector3 = spot.basis * Vector3(0, 0, end)
		for i: int in range(0, caps.size(), 3):
			_face([_lift(spot, inner[caps[i]], half * end), _lift(spot, inner[caps[i + 1]], half * end),
				_lift(spot, inner[caps[i + 2]], half * end)], [out, out, out], color, 0.0)
	for i: int in count:
		var next: int = (i + 1) % count
		var run: Vector2 = (outline[next] - outline[i]).normalized()
		var away: Vector3 = spot.basis * Vector3(run.y, -run.x, 0)
		var lip: float = half - bevel
		_face([_lift(spot, outline[i], -lip), _lift(spot, outline[next], -lip), _lift(spot, outline[next], lip),
			_lift(spot, outline[i], lip)], [away, away, away, away], color, 0.0)
		for end: int in [-1, 1]:
			var slope: Vector3 = (away + spot.basis * Vector3(0, 0, end)).normalized()
			_face([_lift(spot, outline[i], lip * end), _lift(spot, outline[next], lip * end),
				_lift(spot, inner[next], half * end), _lift(spot, inner[i], half * end)], [slope, slope, slope, slope], color, 1.0)


func _lift(spot: Transform3D, at: Vector2, height: float) -> Vector3:
	return spot * Vector3(at.x, at.y, height)


## Add a convex face. Its winding follows the normals, so mirrored parts stay solid.
func _face(corners: PackedVector3Array, out: PackedVector3Array, color: Color, worn: float) -> void:
	var first: int = points.size()
	var paint: Color = color.srgb_to_linear()
	paint.a = color.a
	points.append_array(corners)
	normals.append_array(out)
	for i: int in corners.size():
		colors.append(paint)
		wear.append(worn)
	for i: int in range(2, corners.size()):
		var turn: Vector3 = (corners[i - 1] - corners[0]).cross(corners[i] - corners[0])
		var flip: int = 1 if turn.dot(out[0] + out[i]) > 0.0 else 0
		indices.append_array([first, first + i - 1 + flip, first + i - flip])


func _box(corners: PackedVector3Array, place: Transform3D, color: Color) -> void:
	super._box(corners, frame * place, color)
	wear.append_array(RoundedBox.wear)


func _append(unit: Array, place: Transform3D, color: Color) -> void:
	super._append(unit, frame * place, color)
	_wear((unit[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), 0.0)


func _wear(count: int, worn: float) -> void:
	var marks: PackedFloat32Array = []
	marks.resize(count)
	marks.fill(worn)
	wear.append_array(marks)


func arrays() -> Array:
	var data: Array = super.arrays()
	var marks: PackedVector2Array = []
	for value: float in wear:
		marks.append(Vector2(value, 0))
	data[Mesh.ARRAY_TEX_UV] = marks
	return data
