extends RefCounted
## Gathers hard details (horns, plates, claws, eyes, bolts, tubes) into one
## skinned surface, to go with a SkinMesher body or alone. Each shape belongs to
## one bone; `pair` also adds its mirror image on the other side. `mirror` is bone
## -> the bone on the other side; empty when nothing is ever paired.
## COLOR is the colour (sRGB) with the glow in alpha. Drawn without culling,
## so the winding does not matter.
## UV is how far along a horn, in root thicknesses, and how ridged it is there;
## a `finish` of WET instead for eyes, gums and teeth, which shine.
const WET: float = -1.0

var points: PackedVector3Array = []
var normals: PackedVector3Array = []
var colours: PackedColorArray = []
var bones: PackedInt32Array = []
var weights: PackedFloat32Array = []
var indices: PackedInt32Array = []
var details: PackedVector2Array = []
var mirror: PackedInt32Array = []
## Given to everything that has no ridges, until it is changed.
var finish: float = 0.0


func _init(mirror_bones: PackedInt32Array = []) -> void:
	mirror = mirror_bones


func is_empty() -> bool:
	return indices.is_empty()


func _vertex(at: Vector3, normal: Vector3, colour: Color, bone: int, detail: Vector2 = Vector2.ZERO) -> int:
	points.append(at)
	normals.append(normal)
	colours.append(colour)
	details.append(detail if detail != Vector2.ZERO else Vector2(0, finish))
	bones.append_array([bone, 0, 0, 0])
	weights.append_array([1.0, 0.0, 0.0, 0.0])
	return points.size() - 1


func triangle(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color, bone: int, pair: bool, away: Vector3) -> void:
	var normal: Vector3 = (b - a).cross(c - a).normalized()
	if normal.dot(away) < 0.0:
		normal = -normal
	for side in range(2 if pair else 1):
		var flip := Vector3(-1 if side == 1 else 1, 1, 1)
		var on: int = mirror[bone] if side == 1 else bone
		indices.append_array([_vertex(a * flip, normal * flip, ca, on),
			_vertex(b * flip, normal * flip, cb, on), _vertex(c * flip, normal * flip, cc, on)])


## A tapering, bending round (or flattened) shape through `path`.
func tube(path: PackedVector3Array, radii: PackedFloat32Array, root: Color, tip: Color, bone: int, pair: bool, sides: int = 9, flat_way: Vector3 = Vector3.ZERO, flat: float = 1.0, ridges: float = 0.0) -> void:
	for side in range(2 if pair else 1):
		var flip := Vector3(-1 if side == 1 else 1, 1, 1)
		var on: int = mirror[bone] if side == 1 else bone
		var start: int = points.size()
		var along: float = 0.0
		for i in range(path.size()):
			along += path[i].distance_to(path[maxi(i - 1, 0)]) / maxf(radii[0], 0.001)
			var way: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
			var across: Vector3 = flat_way if flat_way != Vector3.ZERO else (Vector3.RIGHT if absf(way.x) < 0.8 else Vector3.UP)
			across = (across - way * across.dot(way)).normalized()
			var other: Vector3 = way.cross(across)
			var colour: Color = root.lerp(tip, float(i) / (path.size() - 1))
			for j in range(sides):
				var angle: float = TAU * j / sides
				var out: Vector3 = across * cos(angle) * flat + other * sin(angle)
				var normal: Vector3 = (across * cos(angle) + other * sin(angle) * flat).normalized()
				_vertex((path[i] + out * radii[i]) * flip, normal * flip, colour, on, Vector2(along, ridges * (1.0 - float(i) / (path.size() - 1))))
		for i in range(path.size() - 1):
			for j in range(sides):
				var a: int = start + i * sides + j
				var b: int = start + i * sides + (j + 1) % sides
				indices.append_array([a, b, a + sides, b, b + sides, a + sides])


## A horn or claw from `at` toward `way`, bending toward `bend`.
func horn(at: Vector3, way: Vector3, length: float, radius: float, bend: Vector3, root: Color, tip: Color, bone: int, pair: bool, sides: int = 9, ridges: float = 1.0) -> void:
	var path: PackedVector3Array = []
	var radii: PackedFloat32Array = []
	for i in range(8):
		var t: float = i / 7.0
		path.append(at - way * radius * 0.6 + way * length * t + bend * length * t * t)
		radii.append(radius * maxf(pow(1.0 - t, 0.75), 0.03))
	tube(path, radii, root, tip, bone, pair, sides, Vector3.ZERO, 1.0, ridges)


## A sharp faceted crystal.
func crystal(at: Vector3, way: Vector3, length: float, radius: float, root: Color, tip: Color, bone: int, pair: bool) -> void:
	var across: Vector3 = way.cross(Vector3.RIGHT if absf(way.x) < 0.7 else Vector3.FORWARD).normalized()
	var other: Vector3 = way.cross(across)
	var low: Vector3 = at - way * radius
	var high: Vector3 = at + way * length * 0.72
	var end: Vector3 = at + way * length
	for j in range(6):
		var a: Vector3 = across * cos(TAU * j / 6) + other * sin(TAU * j / 6)
		var b: Vector3 = across * cos(TAU * (j + 1) / 6) + other * sin(TAU * (j + 1) / 6)
		var mid: Color = root.lerp(tip, 0.6)
		triangle(low + a * radius * 0.8, low + b * radius * 0.8, high + a * radius, root, root, mid, bone, pair, a + b)
		triangle(low + b * radius * 0.8, high + b * radius, high + a * radius, root, mid, mid, bone, pair, a + b)
		triangle(high + a * radius, high + b * radius, end, mid, mid, tip, bone, pair, a + b)


## A flat plate from an outline ([x along, y out] pairs), thick in the middle
## and sharp at the edge.
func plate(at: Vector3, along: Vector3, out: Vector3, outline: Array, size: float, thick: float, middle: Color, edge: Color, bone: int, pair: bool) -> void:
	var side: Vector3 = along.cross(out).normalized()
	var centre: Vector3 = at + out * size * 0.36
	for face: float in [1.0, -1.0]:
		var peak: Vector3 = centre + side * thick * face
		for i in range(outline.size()):
			var a: Array = outline[i]
			var b: Array = outline[(i + 1) % outline.size()]
			var pa: Vector3 = at + (along * a[0] + out * a[1]) * size
			var pb: Vector3 = at + (along * b[0] + out * b[1]) * size
			triangle(peak, pa, pb, middle, middle.lerp(edge, clampf(a[1], 0.0, 1.0)), middle.lerp(edge, clampf(b[1], 0.0, 1.0)), bone, pair, side * face)


func ball(at: Vector3, radius: Vector3, colour: Color, bone: int, pair: bool) -> void:
	for side in range(2 if pair else 1):
		var flip := Vector3(-1 if side == 1 else 1, 1, 1)
		var on: int = mirror[bone] if side == 1 else bone
		var start: int = points.size()
		for i in range(9):
			for j in range(12):
				var out := Vector3(sin(PI * i / 8) * cos(TAU * j / 12), cos(PI * i / 8), sin(PI * i / 8) * sin(TAU * j / 12))
				_vertex((at + out * radius) * flip, (out / radius).normalized() * flip, colour, on)
		for i in range(8):
			for j in range(12):
				var a: int = start + i * 12 + j
				var b: int = start + i * 12 + (j + 1) % 12
				indices.append_array([a, b, a + 12, b, b + 12, a + 12])


## Half a hollow ball around `pole`, or a little more: an eyelid.
func cap(at: Vector3, radius: float, pole: Vector3, spread: float, top: Color, rim: Color, bone: int, pair: bool) -> void:
	var across: Vector3 = pole.cross(Vector3.RIGHT if absf(pole.x) < 0.7 else Vector3.UP).normalized()
	var other: Vector3 = pole.cross(across)
	var rows: Array[PackedVector3Array] = []
	var paint: Array[PackedColorArray] = []
	for i in range(6):
		var row: PackedVector3Array = []
		var colours_here: PackedColorArray = []
		for j in range(13):
			var angle: float = spread * i / 5.0
			# Thicker at the rim, so that it reads as a lid.
			row.append(at + (pole * cos(angle) + (across * cos(TAU * j / 12) + other * sin(TAU * j / 12)) * sin(angle)) * radius * (1.0 if i < 5 else 1.05))
			colours_here.append(top.lerp(rim, float(i == 5)))
		rows.append(row)
		paint.append(colours_here)
	sheet(rows, paint, bone, pair)


## A smooth surface through rows of as many points each.
func sheet(rows: Array[PackedVector3Array], paint: Array[PackedColorArray], bone: int, pair: bool) -> void:
	var wide: int = rows[0].size()
	for side in range(2 if pair else 1):
		var flip := Vector3(-1 if side == 1 else 1, 1, 1)
		var on: int = mirror[bone] if side == 1 else bone
		var start: int = points.size()
		for i in range(rows.size()):
			for j in range(wide):
				var down: Vector3 = rows[mini(i + 1, rows.size() - 1)][j] - rows[maxi(i - 1, 0)][j]
				var over: Vector3 = rows[i][mini(j + 1, wide - 1)] - rows[i][maxi(j - 1, 0)]
				var normal: Vector3 = down.cross(over)
				normal = normal.normalized() if normal.length_squared() > 1e-12 else Vector3.UP
				_vertex(rows[i][j] * flip, normal * flip, paint[i][j], on)
		for i in range(rows.size() - 1):
			for j in range(wide - 1):
				var a: int = start + i * wide + j
				indices.append_array([a, a + 1, a + wide, a + 1, a + wide + 1, a + wide])


## Adds everything on the bones in `onto` (bone -> [left bone, right bone])
## again, moved from around `from` to around `to`, on both sides.
func repeat(onto: Dictionary, from: Vector3, to: Vector3, size: float, first: int = 0, last: int = -1) -> void:
	var end: int = points.size() if last < 0 else last
	var faces: int = indices.size()
	for side in range(2):
		var flip := Vector3(-1 if side == 1 else 1, 1, 1)
		var moved: Dictionary = {}
		for i in range(first, end):
			if onto.has(bones[i * 4]):
				moved[i] = _vertex((to + (points[i] - from) * size) * flip, normals[i] * flip, colours[i], onto[bones[i * 4]][side], details[i])
		for i in range(0, faces, 3):
			if moved.has(indices[i]) and moved.has(indices[i + 1]) and moved.has(indices[i + 2]):
				indices.append_array([moved[indices[i]], moved[indices[i + 1]], moved[indices[i + 2]]])


func arrays() -> Array:
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = points
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_COLOR] = colours
	out[Mesh.ARRAY_TEX_UV] = details
	out[Mesh.ARRAY_BONES] = bones
	out[Mesh.ARRAY_WEIGHTS] = weights
	out[Mesh.ARRAY_INDEX] = indices
	return out
