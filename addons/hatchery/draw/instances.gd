extends RefCounted
## Many copies of one mesh in one draw call: grass, crates, kerbs, windows.
##
##     add_child(Instances.build(tuft, places))
##     add_child(Instances.build(crate, places, colours))
##
## `colours` tints each copy (the mesh's material must use vertex colours as
## albedo) and `custom` reaches a shader as INSTANCE_CUSTOM; leave either empty,
## or give one per place. The copies are culled together, so split a wide field
## into patches. `places` are Transform3Ds, in a typed array or a plain one.


static func build(mesh: Mesh, places: Array, colours: PackedColorArray = [], custom: PackedColorArray = []) -> MultiMeshInstance3D:
	assert(colours.is_empty() or colours.size() == places.size())
	assert(custom.is_empty() or custom.size() == places.size())
	var many := MultiMesh.new()
	# The format can only be set while there are no copies yet.
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = not colours.is_empty()
	many.use_custom_data = not custom.is_empty()
	many.mesh = mesh
	many.instance_count = places.size()
	for index in places.size():
		many.set_instance_transform(index, places[index] as Transform3D)
		if many.use_colors:
			many.set_instance_color(index, colours[index])
		if many.use_custom_data:
			many.set_instance_custom_data(index, custom[index])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	return node
