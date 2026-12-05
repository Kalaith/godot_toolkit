extends RefCounted
## Mesh welding (headless: what is checked is the welded geometry and
## materials, not how it looks).
const MeshWeld = preload("res://addons/hatchery/draw/mesh_weld.gd")
const Expect = preload("res://addons/hatchery/testing/expect.gd")


static func _part(parent: Node3D, at: Vector3, surface: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * 0.2
	node.mesh = mesh
	node.material_override = surface
	node.position = at
	parent.add_child(node)
	return node


## An unindexed one-triangle mesh, as a hand-built SurfaceTool mesh commits.
static func _triangle() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	tool.add_vertex(Vector3.ZERO)
	tool.add_vertex(Vector3(0.0, 0.0, 1.0))
	tool.add_vertex(Vector3(1.0, 0.0, 0.0))
	return tool.commit()


func check_weld_joins_parts_by_material_and_keeps_what_moves():
	var red := StandardMaterial3D.new()
	red.albedo_color = Color.RED
	var glow := StandardMaterial3D.new()
	glow.emission_enabled = true
	var root := Node3D.new()
	var holder := Node3D.new()
	holder.position = Vector3(1.0, 0.0, 0.0)
	root.add_child(holder)
	_part(holder, Vector3(0.0, 2.0, 0.0), red)
	_part(root, Vector3.ZERO, red)
	_part(root, Vector3.ZERO, glow)
	var door := Node3D.new()
	root.add_child(door)
	var door_part: MeshInstance3D = _part(door, Vector3.ZERO, red)
	var hidden: MeshInstance3D = _part(root, Vector3.ZERO, red)
	hidden.visible = false
	var welded: Array[MeshInstance3D] = MeshWeld.weld(root, [door])
	var mesh: ArrayMesh = welded[0].mesh if welded.size() == 1 else null
	var materials: Array = []
	var top: float = 0.0
	if mesh != null:
		for surface in mesh.get_surface_count():
			materials.append(mesh.surface_get_material(surface))
		top = mesh.get_aabb().end.y
	var result: String = Expect.all([
		Expect.equal(welded.size(), 1, "one welded mesh for one shadow setting"),
		Expect.truthy(materials.size() == 2 and materials.has(red) and materials.has(glow), "one surface per material"),
		Expect.near(top, 2.1, 0.001, "parts are posed through their holders"),
		Expect.falsy(is_instance_valid(holder), "the holder left empty is freed"),
		Expect.truthy(door_part.get_parent() == door, "kept subtrees stay as they were"),
		Expect.truthy(hidden.get_parent() == root, "hidden parts are left alone"),
	])
	root.free()
	return result


func check_weld_bakes_plain_colours_into_one_surface():
	var red := StandardMaterial3D.new()
	red.albedo_color = Color.RED
	var blue := StandardMaterial3D.new()
	blue.albedo_color = Color.BLUE
	var root := Node3D.new()
	_part(root, Vector3.ZERO, red)
	_part(root, Vector3(1.0, 0.0, 0.0), blue)
	var shared: Callable = func(material: Material) -> bool: return material == red or material == blue
	var mesh: ArrayMesh = MeshWeld.weld(root, [], shared)[0].mesh
	var baked: StandardMaterial3D = mesh.surface_get_material(0)
	var colours: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var result: String = Expect.all([
		Expect.equal(mesh.get_surface_count(), 1, "colours alike in all else share a surface"),
		Expect.truthy(baked.vertex_color_use_as_albedo and baked.albedo_color == Color.WHITE, "the baked material reads vertex colours"),
		Expect.truthy(colours.has(Color.RED) and colours.has(Color.BLUE), "each part keeps its colour"),
	])
	root.free()
	return result


func check_weld_keeps_unindexed_parts_beside_indexed_ones():
	var surface := StandardMaterial3D.new()
	var root := Node3D.new()
	_part(root, Vector3.ZERO, surface)
	var flat := MeshInstance3D.new()
	flat.mesh = _triangle()
	flat.material_override = surface
	root.add_child(flat)
	var box_triangles: int = (root.get_child(0) as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3
	var mesh: ArrayMesh = MeshWeld.weld(root)[0].mesh
	var triangles: int = mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3
	root.free()
	return Expect.equal(triangles, box_triangles + 1, "the hand-built triangle survives the weld")
