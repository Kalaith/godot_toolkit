extends RefCounted
## Collects many small fixed pieces into one coloured mesh, so a detailed machine
## costs one draw:
##
##     var m := BakedModel.new()
##     m.box(Vector3(0, 0.5, 0), Vector3(1, 1, 0.4), Color("4b5157"))
##     m.bolt(Vector3(0.4, 0.9, 0.2), 0.03, Color("858c90"))
##     m.install(self, "Cabinet", finish)
##
## Colours are sRGB going in and linear in the mesh, so a StandardMaterial3D needs
## only vertex_color_use_as_albedo. Alpha is free for the finish to read: `lit`
## sets it to 0, which robot_steel.gdshader draws as a lamp. See sculpt.gd for
## bevelled plates, turned drums and hoses.

const RoundedBox = preload("res://addons/hatchery/draw/rounded_box.gd")

static var _units: Dictionary = {}

var points: PackedVector3Array = []
var normals: PackedVector3Array = []
var colors: PackedColorArray = []
var indices: PackedInt32Array = []


static func lit(color: Color) -> Color:
	return Color(color, 0.0)


func box(at: Vector3, size: Vector3, color: Color, rot: Vector3 = Vector3.ZERO) -> void:
	_box(RoundedBox.points(size), Transform3D(Basis.from_euler(rot), at), color)


## `place` turns, moves and may scale evenly.
func _box(corners: PackedVector3Array, place: Transform3D, color: Color) -> void:
	var first: int = points.size()
	points.append_array(place * corners)
	normals.append_array(Transform3D(place.basis.orthonormalized(), Vector3.ZERO) * RoundedBox.normals)
	_paint(corners.size(), color)
	_join(first, RoundedBox.indices)


func strut(a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var axis: Vector3 = b - a
	var up: Vector3 = Vector3.RIGHT if absf(axis.normalized().y) > 0.95 else Vector3.UP
	var size: Vector3 = Vector3(width, width, axis.length())
	box((a + b) * 0.5, size, color, Basis.looking_at(axis, up).get_euler())


## `taper` is the top radius over the bottom radius.
func cyl(at: Vector3, radius: float, height: float, color: Color, rot: Vector3 = Vector3.ZERO, sides: int = 12, taper: float = 1.0) -> void:
	var id: String = "%d_%d" % [sides, roundi(taper * 100)]
	if not _units.has(id):
		var mesh: CylinderMesh = CylinderMesh.new()
		mesh.bottom_radius = 1.0
		mesh.top_radius = taper
		mesh.height = 1.0
		mesh.radial_segments = sides
		mesh.rings = 1
		_units[id] = mesh.get_mesh_arrays()
	_append(_units[id], Transform3D(Basis.from_euler(rot) * Basis.from_scale(Vector3(radius, height, radius)), at), color)


## A torus around local y; `tube` is the radius of its section.
func ring(at: Vector3, radius: float, tube: float, color: Color, rot: Vector3 = Vector3.ZERO) -> void:
	var ratio: int = clampi(roundi(100.0 * tube / radius), 1, 60)
	var id: String = "ring%d" % ratio
	if not _units.has(id):
		var mesh: TorusMesh = TorusMesh.new()
		mesh.outer_radius = 1.0 + ratio / 100.0
		mesh.inner_radius = 1.0 - ratio / 100.0
		mesh.rings = 40
		mesh.ring_segments = 8
		_units[id] = mesh.get_mesh_arrays()
	_append(_units[id], Transform3D(Basis.from_euler(rot) * Basis.from_scale(Vector3.ONE * radius), at), color)


## A hexagon bolt head facing local +z.
func bolt(at: Vector3, radius: float, color: Color) -> void:
	cyl(at, radius, radius * 0.9, color, Vector3(PI / 2, 0, 0), 6, 0.86)


func _append(unit: Array, place: Transform3D, color: Color) -> void:
	var first: int = points.size()
	points.append_array(place * (unit[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	var turn: Transform3D = Transform3D(place.basis.inverse().transposed(), Vector3.ZERO)
	for normal: Vector3 in turn * (unit[Mesh.ARRAY_NORMAL] as PackedVector3Array):
		normals.append(normal.normalized())
	_paint(points.size() - first, color)
	_join(first, unit[Mesh.ARRAY_INDEX])


func _paint(count: int, color: Color) -> void:
	var paint: Color = color.srgb_to_linear()
	paint.a = color.a
	var tint: PackedColorArray = []
	tint.resize(count)
	tint.fill(paint)
	colors.append_array(tint)


## Adds triangles whose points were counted from `first`.
func _join(first: int, shape: PackedInt32Array) -> void:
	var at: int = indices.size()
	indices.resize(at + shape.size())
	for index: int in shape:
		indices[at] = first + index
		at += 1


func arrays() -> Array:
	var data: Array = []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_INDEX] = indices
	return data


func install(parent: Node3D, label: String, finish: Material) -> MeshInstance3D:
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays())
	var item: MeshInstance3D = MeshInstance3D.new()
	item.name = label
	item.mesh = mesh
	item.material_override = finish
	parent.add_child(item)
	return item
