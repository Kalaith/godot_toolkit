extends RefCounted
## Welds a model built from many small meshes into a few, so it costs a few
## draw calls instead of one per part (under the Compatibility renderer every
## MeshInstance3D is its own draw, and again for each shadow split and each
## next_pass). Every plain MeshInstance3D under `root` is posed into root's
## space and appended to one surface per material, on one MeshInstance3D per
## shadow setting, added under `root`; the originals are freed, and so are
## the plain Node3D holders they leave empty.
##
##     const MeshWeld = preload("res://addons/hatchery/draw/mesh_weld.gd")
##     MeshWeld.weld(model, [door_pivot], Kit.is_shared)
##
## `keep` lists subtrees left exactly as they are (anything that moves,
## turns, hides or is freed on its own after the weld). Only those, and
## `root` itself, may be held by the caller afterwards: other nodes under
## `root` may be gone. A part is left alone when it is hidden (or under a
## hidden node), has children, a skeleton, an overlay material, instance
## transparency, a mirroring (negative) scale or a non-triangle surface.
##
## `bake` (optional, material -> bool) names StandardMaterial3Ds whose albedo
## colour may move into vertex colours: parts in such materials that differ
## only in albedo colour then share one surface and one draw. Only pass
## materials nothing changes later (shared, cached materials; never one whose
## colour or glow is animated): a baked part no longer follows its material.
## Baked materials are shared between welds, one per distinct setting.
##
## Tangents and second UVs are dropped: don't weld normal-mapped surfaces.
## Normals are posed with the inverse transpose, kept at the length the
## part's scale gave them, so shaders that push along NORMAL (ink outlines)
## keep their width.
##
## `merged` only builds the mesh and leaves the parts alone, for a weld that
## must be undone later (figures that change clothes).

static var _baked: Dictionary = {}
static var _signatures: Dictionary = {}


## Welds the parts under `root` (see above). Returns the new
## MeshInstance3Ds: none when fewer than two parts could be welded.
static func weld(root: Node3D, keep: Array = [], bake: Callable = Callable()) -> Array[MeshInstance3D]:
	var parts: Array[Dictionary] = []
	_collect(root, root, Transform3D.IDENTITY, keep, parts)
	var welded: Array[MeshInstance3D] = []
	if parts.size() < 2:
		return welded
	# shadow setting -> group key -> {material, entries}
	var by_shadow: Dictionary = {}
	for part in parts:
		var node: MeshInstance3D = part["node"]
		var groups: Dictionary = by_shadow.get_or_add(node.cast_shadow, {})
		for surface in node.mesh.get_surface_count():
			var material: Material = _material_of(node, surface)
			var colour: Variant = null
			var key: Variant = material
			if bake.is_valid() and _bakeable(material) and bool(bake.call(material)):
				colour = (material as StandardMaterial3D).albedo_color
				key = _signature(material)
				material = _baked_material(material, key)
			var group: Dictionary = groups.get_or_add(key, {"material": material, "entries": []})
			group["entries"].append({"mesh": node.mesh, "surface": surface, "transform": part["transform"], "colour": colour})
	for shadow in by_shadow:
		var mesh := ArrayMesh.new()
		for key in by_shadow[shadow]:
			var group: Dictionary = by_shadow[shadow][key]
			_append_group(mesh, group["entries"])
			mesh.surface_set_material(mesh.get_surface_count() - 1, group["material"])
		var instance := MeshInstance3D.new()
		instance.name = "Welded"
		instance.mesh = mesh
		instance.cast_shadow = shadow
		root.add_child(instance)
		welded.append(instance)
	for part in parts:
		_remove(part["node"], root)
	return welded


## One surface holding every mesh in `parts` (MeshInstance3Ds at any depth under
## `root`), posed in root's space with each part's albedo colour in its
## vertices; null when there is nothing to hold. The parts are not touched, so
## the caller can hide them or set their meshes aside and bring them back.
## Give it a material that uses vertex colours as albedo. UVs are dropped.
static func merged(root: Node3D, parts: Array) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var indices := PackedInt32Array()
	for part: MeshInstance3D in parts:
		if part.mesh == null:
			continue
		var pose: Transform3D = _pose_under(root, part)
		for surface in part.mesh.get_surface_count():
			var material: StandardMaterial3D = _material_of(part, surface) as StandardMaterial3D
			var colour: Color = material.albedo_color if material != null else Color.WHITE
			var posed: Array = _posed_arrays({"mesh": part.mesh, "surface": surface, "transform": pose, "colour": colour})
			var offset: int = vertices.size()
			vertices.append_array(posed[Mesh.ARRAY_VERTEX])
			if posed[Mesh.ARRAY_NORMAL] != null:
				normals.append_array(posed[Mesh.ARRAY_NORMAL])
			while normals.size() < vertices.size():
				normals.append(Vector3.UP)
			colours.append_array(posed[Mesh.ARRAY_COLOR])
			for index in (posed[Mesh.ARRAY_INDEX] as PackedInt32Array):
				indices.append(offset + index)
	if vertices.is_empty():
		return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Where `part` stands in `root`'s space; neither need be in the tree.
static func _pose_under(root: Node3D, part: Node3D) -> Transform3D:
	var pose := Transform3D.IDENTITY
	var walker: Node = part
	while walker != null and walker != root:
		if walker is Node3D:
			pose = (walker as Node3D).transform * pose
		walker = walker.get_parent()
	return pose


## Every weldable part under `node`, with its pose in `root`'s space.
static func _collect(node: Node, root: Node3D, pose: Transform3D, keep: Array, parts: Array[Dictionary]) -> void:
	for child in node.get_children():
		if keep.has(child) or not child is Node3D:
			continue
		var spatial: Node3D = child
		if not spatial.visible:
			continue
		var child_pose: Transform3D = pose * spatial.transform
		if spatial is MeshInstance3D and spatial.get_child_count() == 0:
			if _weldable(spatial, child_pose):
				parts.append({"node": spatial, "transform": child_pose})
			continue
		_collect(spatial, root, child_pose, keep, parts)


static func _weldable(node: MeshInstance3D, pose: Transform3D) -> bool:
	if node.mesh == null or node.material_overlay != null or node.transparency > 0.0:
		return false
	if not node.skeleton.is_empty() or pose.basis.determinant() <= 0.0:
		return false
	# Primitive meshes are always triangles; other kinds are left alone.
	if node.mesh is PrimitiveMesh:
		return true
	if not node.mesh is ArrayMesh:
		return false
	var arrays: ArrayMesh = node.mesh
	for surface in arrays.get_surface_count():
		if arrays.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
			return false
	return true


static func _material_of(node: MeshInstance3D, surface: int) -> Material:
	if node.material_override != null:
		return node.material_override
	var override: Material = node.get_surface_override_material(surface)
	return override if override != null else node.mesh.surface_get_material(surface)


static func _bakeable(material: Material) -> bool:
	if not material is StandardMaterial3D:
		return false
	var standard: StandardMaterial3D = material
	return standard.albedo_texture == null and not standard.vertex_color_use_as_albedo


## Every stored setting of `material` but its albedo colour, as a string:
## materials with the same signature bake into one.
static func _signature(material: Material) -> String:
	if _signatures.has(material):
		return _signatures[material]
	var parts: PackedStringArray = []
	for property in material.get_property_list():
		if not (int(property["usage"]) & PROPERTY_USAGE_STORAGE) or property["name"] == "albedo_color":
			continue
		var value: Variant = material.get(property["name"])
		parts.append("%s=%s" % [property["name"], value.get_instance_id() if value is Object else value])
	var signature: String = "|".join(parts)
	_signatures[material] = signature
	return signature


static func _baked_material(material: Material, signature: String) -> StandardMaterial3D:
	if _baked.has(signature):
		return _baked[signature]
	var baked: StandardMaterial3D = material.duplicate()
	baked.albedo_color = Color.WHITE
	baked.vertex_color_use_as_albedo = true
	baked.vertex_color_is_srgb = true
	_baked[signature] = baked
	return baked


## Appends one surface to `mesh`: every entry posed into place.
static func _append_group(mesh: ArrayMesh, entries: Array) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for entry in entries:
		tool.append_from(_posed(entry), 0, Transform3D.IDENTITY)
	tool.commit(mesh)


## One surface of an entry as an ArrayMesh in root's space.
static func _posed(entry: Dictionary) -> ArrayMesh:
	var posed := ArrayMesh.new()
	posed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _posed_arrays(entry))
	return posed


## The arrays of one surface in root's space, with the entry's colour baked in
## when it has one.
static func _posed_arrays(entry: Dictionary) -> Array:
	var source: Array = (entry["mesh"] as Mesh).surface_get_arrays(int(entry["surface"]))
	var pose: Transform3D = entry["transform"]
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	var vertices: PackedVector3Array = pose * (source[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	if source[Mesh.ARRAY_NORMAL] != null:
		var scale: float = pow(absf(pose.basis.determinant()), 2.0 / 3.0)
		var normals := Transform3D(pose.basis.inverse().transposed() * scale, Vector3.ZERO)
		arrays[Mesh.ARRAY_NORMAL] = normals * (source[Mesh.ARRAY_NORMAL] as PackedVector3Array)
	arrays[Mesh.ARRAY_TEX_UV] = source[Mesh.ARRAY_TEX_UV]
	if entry["colour"] != null:
		var colours := PackedColorArray()
		colours.resize(vertices.size())
		colours.fill(entry["colour"])
		arrays[Mesh.ARRAY_COLOR] = colours
	else:
		arrays[Mesh.ARRAY_COLOR] = source[Mesh.ARRAY_COLOR]
	# Indexed always: a surface tool given indexed and unindexed parts
	# together keeps only the indexed parts' triangles.
	var indices: Variant = source[Mesh.ARRAY_INDEX]
	arrays[Mesh.ARRAY_INDEX] = indices if indices != null else PackedInt32Array(range(vertices.size()))
	return arrays


## Frees a welded part, then each plain holder it leaves empty up to `root`.
static func _remove(node: Node, root: Node3D) -> void:
	var parent: Node = node.get_parent()
	parent.remove_child(node)
	node.free()
	while parent != root and parent.get_child_count() == 0 and parent.get_class() == "Node3D" and parent.get_script() == null:
		var above: Node = parent.get_parent()
		above.remove_child(parent)
		parent.free()
		parent = above
