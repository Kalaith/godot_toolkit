extends RefCounted
## The 3D model builders (headless: geometry and node set-up, not looks).
const BakedModel = preload("res://addons/hatchery/draw/baked_model.gd")
const Instances = preload("res://addons/hatchery/draw/instances.gd")
const LimbMesh = preload("res://addons/hatchery/draw/limb_mesh.gd")
const MeshWeld = preload("res://addons/hatchery/draw/mesh_weld.gd")
const ModelKit = preload("res://addons/hatchery/draw/model_kit.gd")
const ModelStage = preload("res://addons/hatchery/ui/model_stage.gd")
const RoundedBox = preload("res://addons/hatchery/draw/rounded_box.gd")
const Sculpt = preload("res://addons/hatchery/draw/sculpt.gd")
const TubeMesh = preload("res://addons/hatchery/draw/tube_mesh.gd")
const WarmUp = preload("res://addons/hatchery/draw/warm_up.gd")
const Expect = preload("res://addons/hatchery/testing/expect.gd")


## Whether every triangle's front agrees with its corners' normals (Godot's
## front faces wind clockwise).
static func _faces_out(data: Array) -> bool:
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var order: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	for i in range(0, order.size(), 3):
		var a: Vector3 = points[order[i]]
		var front: Vector3 = (points[order[i + 2]] - a).cross(points[order[i + 1]] - a)
		if front.length() > 1e-7 and front.dot(normals[order[i]] + normals[order[i + 1]] + normals[order[i + 2]]) < 0.0:
			return false
	return true


static func _bounds(data: Array) -> AABB:
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var box := AABB(points[0], Vector3.ZERO)
	for point in points:
		box = box.expand(point)
	return box


func check_baked_pieces_share_one_mesh():
	var m := BakedModel.new()
	m.box(Vector3(0, 1, 0), Vector3(2, 1, 0.5), Color.RED)
	m.cyl(Vector3(3, 0, 0), 0.5, 1.0, BakedModel.lit(Color.WHITE))
	var parent := Node3D.new()
	var shown: MeshInstance3D = m.install(parent, "Thing", null)
	var alphas: Array[float] = [m.colors[0].a, m.colors[-1].a]
	var result: String = Expect.all([
		Expect.equal(shown.mesh.get_surface_count(), 1, "one surface"),
		Expect.truthy(_bounds(m.arrays()).is_equal_approx(AABB(Vector3(-1, -0.5, -0.5), Vector3(4.5, 2, 1))), "pieces stand where they were put"),
		Expect.equal(alphas, [1.0, 0.0], "a lit piece is marked by its alpha"),
		Expect.truthy(_faces_out(m.arrays()), "faces point outwards"),
	])
	parent.free()
	return result


func check_sculpted_pieces_face_out_and_carry_wear():
	var m := Sculpt.new()
	m.frame = Transform3D(Basis(Vector3.UP, 0.7), Vector3(0, 1, 0))
	m.plate([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], 0.1, Vector3.ZERO, Color.RED)
	m.drum(Vector3(2, 0, 0), 0.2, 0.3, Color.RED)
	m.hose([Vector3.ZERO, Vector3(0, 0.5, 0), Vector3(0.5, 1, 0)], 0.05, Sculpt.rubber(Color.BLACK))
	m.box(Vector3.ZERO, Vector3.ONE, Color.RED)
	var data: Array = m.arrays()
	return Expect.all([
		Expect.truthy(_faces_out(data), "faces point outwards"),
		Expect.equal((data[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size(), m.points.size(), "every point has its wear"),
		Expect.truthy(m.wear.has(1.0) and m.wear.has(0.0), "bevels are worn and faces are not"),
	])


func check_unit_box_comes_out_even_once_scaled():
	var size := Vector3(4, 1, 0.2)
	var points: PackedVector3Array = RoundedBox.unit_mesh(size).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var off: float = 0.0
	for i in points.size():
		off = maxf(off, (points[i] * size).distance_to(RoundedBox.points(size)[i]))
	return Expect.near(off, 0.0, 0.001, "scaled up it is the rounded box")


func check_tubes_are_closed_and_rebuild_in_place():
	var spine: PackedVector3Array = [Vector3.ZERO, Vector3(0, 1, 0), Vector3(0.5, 2, 0)]
	var radii: PackedVector2Array = [Vector2(0.2, 0.1), Vector2(0.2, 0.1), Vector2(0.1, 0.1)]
	var tube: ArrayMesh = TubeMesh.build(spine, radii, Vector3.RIGHT)
	var again: ArrayMesh = TubeMesh.build(spine, radii, Vector3.RIGHT, 4, 12, true, true, tube)
	var limb: ArrayMesh = LimbMesh.tube(spine, radii, Vector3.RIGHT)
	return Expect.all([
		Expect.truthy(again == tube and tube.get_surface_count() == 1, "the same mesh is swept again"),
		Expect.truthy(_faces_out(tube.surface_get_arrays(0)), "tube faces point outwards"),
		Expect.truthy(_faces_out(limb.surface_get_arrays(0)), "limb faces point outwards"),
		Expect.truthy(LimbMesh.tube(spine, radii, Vector3.RIGHT) == limb, "limbs of one shape share a mesh"),
	])


func check_flat_tubes_are_cheap_and_closed():
	var spine: PackedVector3Array = [Vector3.ZERO, Vector3(0, 1, 0), Vector3(0.5, 2, 0)]
	var radii: PackedVector2Array = [Vector2(0.2, 0.1), Vector2(0.3, 0.1), Vector2(0.1, 0.1)]
	var data: Array = LimbMesh.flat_tube(spine, radii, Vector3.RIGHT, 2, 6).surface_get_arrays(0)
	var straight: Array = LimbMesh.flat_tube([Vector3.ZERO, Vector3.UP], [Vector2(0.2, 0.1), Vector2(0.2, 0.1)], Vector3.RIGHT).surface_get_arrays(0)
	return Expect.all([
		Expect.equal((data[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, 4 * 6 * 2 + 2 * 6, "four bands of six sides and two ends"),
		Expect.truthy(_faces_out(data), "faces point outwards"),
		Expect.near(_bounds(straight).size.y, 1.0, 0.0001, "the ends are cut flat at the joints"),
	])


func check_merging_leaves_the_parts_as_they_were():
	var root := Node3D.new()
	var holder := Node3D.new()
	holder.position = Vector3(0, 2, 0)
	root.add_child(holder)
	var low: MeshInstance3D = ModelKit.box(root, Vector3.ZERO, Vector3.ONE, Color.RED)
	var high: MeshInstance3D = ModelKit.box(holder, Vector3.UP, Vector3.ONE, Color.BLUE)
	var mesh: Mesh = low.mesh
	var merged: ArrayMesh = MeshWeld.merged(root, [low, high])
	var data: Array = merged.surface_get_arrays(0)
	var colours: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var result: String = Expect.all([
		Expect.equal(merged.get_surface_count(), 1, "one surface"),
		Expect.truthy(_bounds(data).is_equal_approx(AABB(Vector3(-0.5, -0.5, -0.5), Vector3(1, 4, 1))), "each part stands where it stood"),
		Expect.truthy(colours.has(Color.RED) and colours.has(Color.BLUE), "each part keeps its colour"),
		Expect.truthy(low.mesh == mesh and high.get_parent() == holder, "the parts are untouched"),
		Expect.truthy(MeshWeld.merged(root, []) == null, "nothing to hold gives nothing"),
	])
	root.free()
	return result


func check_model_kit_parts_weld_into_one_draw():
	var root := Node3D.new()
	ModelKit.box(root, Vector3.ZERO, Vector3.ONE, Color.RED)
	ModelKit.sphere(root, Vector3.UP, 0.4, Color.BLUE)
	var own: StandardMaterial3D = ModelKit.material(Color.RED, true)
	var welded: Array[MeshInstance3D] = MeshWeld.weld(root, [], ModelKit.is_shared)
	var result: String = Expect.all([
		Expect.equal(welded[0].mesh.get_surface_count(), 1, "two colours, one surface"),
		Expect.falsy(ModelKit.is_shared(own), "a unique material is never baked"),
		Expect.truthy(ModelKit.ink_material(0.01) == ModelKit.ink_material(0.01), "ink lines alike are shared"),
		Expect.falsy(ModelKit.ink_material(0.01) == ModelKit.ink_material(0.01, 0.05, Color.RED), "another colour is another ink"),
	])
	root.free()
	return result


func check_instances_take_colours_and_custom_data():
	var places: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D(Basis.IDENTITY, Vector3(1, 2, 3))]
	var untyped: Array = places.duplicate() as Array
	var plain: MultiMeshInstance3D = Instances.build(BoxMesh.new(), Array(untyped, TYPE_NIL, "", null))
	var varied: MultiMeshInstance3D = Instances.build(BoxMesh.new(), places, [Color.RED, Color.BLUE], [Color.BLACK, Color.WHITE])
	var result: String = Expect.all([
		Expect.equal(plain.multimesh.instance_count, 2, "one copy per place"),
		Expect.falsy(plain.multimesh.use_colors or plain.multimesh.use_custom_data, "nothing extra is stored unasked"),
		Expect.truthy(varied.multimesh.use_colors and varied.multimesh.use_custom_data, "colours and custom data are on"),
	])
	plain.free()
	varied.free()
	return result


func check_stage_frames_the_whole_model():
	var stage := ModelStage.new(Vector2(400, 200), 40.0)
	var model := Node3D.new()
	ModelKit.box(model, Vector3(0, 3, 0), Vector3(6, 2, 1), Color.RED)
	stage.show_model(model)
	stage.pivot.rotation.y = 0.6
	stage.frame(Vector3(0.4, 0.3, 1.0), 1.0)
	var seen: Transform3D = stage.camera.transform.affine_inverse() * stage.pivot.transform
	var half := Vector2(tan(deg_to_rad(20.0)) * 2.0, tan(deg_to_rad(20.0)))
	var box: AABB = ModelStage.bounds(stage.pivot)
	var fill: float = 0.0
	for corner in 8:
		var at: Vector3 = seen * box.get_endpoint(corner)
		fill = maxf(fill, maxf(absf(at.x) / -at.z / half.x, absf(at.y) / -at.z / half.y))
	stage.show_model(null)
	var result: String = Expect.all([
		Expect.truthy(box.is_equal_approx(AABB(Vector3(-3, 2, -0.5), Vector3(6, 2, 1))), "bounds reach through holders"),
		Expect.near(fill, 1.0, 0.01, "the model just fills the frame"),
		Expect.equal(stage.pivot.get_child_count(), 0, "the stage is cleared"),
	])
	stage.free()
	return result


func check_warm_up_runs_its_steps_in_order():
	var warm := WarmUp.new()
	warm.rest = 0.05
	var ran: Array[int] = []
	var ended: Array[bool] = []
	warm.finished.connect(func() -> void: ended.append(true))
	for i in 2:
		warm.later(func() -> void:
			ran.append(i)
			warm.draw(WarmUp.ball(StandardMaterial3D.new())))
	warm._process(1.0)
	var early: int = ran.size()
	for i in 3:
		warm._process(1.0)
	return Expect.all([
		Expect.equal(early, 0, "the title gets a moment first, however long the frame"),
		Expect.equal(ran, [0, 1], "each step once, in order"),
		Expect.equal(ended.size(), 1, "it says when it is done"),
	])
