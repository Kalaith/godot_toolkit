extends SubViewportContainer
## A small 3D stage inside a page: one model on a clear ground under its own
## lights, for shops, bestiaries, portraits and character screens.
##
##     var stage := ModelStage.new(Vector2(420, 300))
##     stage.ambient(Color("8793b5"), 0.7)
##     stage.lamp(Vector3(-0.8, 0.7, 0), Color("ffdcb0"), 1.8)
##     stage.lamp(Vector3(-0.4, 3.8, 0), Color("7aa8ff"), 0.9)
##     stage.turn_rate = 0.8
##     stage.show_model(model)
##     stage.frame()
##
## Without lamps or ambient light the model is black. `room` takes anything else
## (a pedestal); only what is under `pivot` turns and is swapped.

var room := SubViewport.new()
var camera := Camera3D.new()
var pivot := Node3D.new()
## Radians a second the model turns.
var turn_rate: float = 0.0


func _init(across: Vector2 = Vector2.ZERO, fov: float = 32.0) -> void:
	custom_minimum_size = across
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	room.own_world_3d = true
	room.transparent_bg = true
	room.msaa_3d = Viewport.MSAA_4X
	add_child(room)
	camera.fov = fov
	room.add_child(camera)
	room.add_child(pivot)


func _process(delta: float) -> void:
	if turn_rate != 0.0 and is_visible_in_tree():
		pivot.rotation.y += delta * turn_rate


## Light from everywhere. Returns the environment, for a tonemap or glow.
func ambient(colour: Color, energy: float = 1.0) -> Environment:
	var air := Environment.new()
	air.background_mode = Environment.BG_CLEAR_COLOR
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = colour
	air.ambient_light_energy = energy
	camera.environment = air
	return air


## A light from one side: a warm key and a cool rim show a shape best.
func lamp(turned: Vector3, colour: Color = Color.WHITE, energy: float = 1.0) -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.rotation = turned
	light.light_color = colour
	light.light_energy = energy
	room.add_child(light)
	return light


## Puts `model` on the stage in place of what was there; null clears it.
func show_model(model: Node3D) -> void:
	for old in pivot.get_children():
		pivot.remove_child(old)
		old.queue_free()
	if model != null:
		pivot.add_child(model)


func aim(from: Vector3, at: Vector3) -> void:
	camera.look_at_from_position(from, at)


## Aims so that the whole model fits, seen from the side `from` points to.
## `room_left` above 1 leaves space around it. Turn the pivot first, or allow
## for the turn: the fit is for how the model stands now.
func frame(from: Vector3 = Vector3(0.5, 0.35, 1.0), room_left: float = 1.1) -> void:
	var box: AABB = bounds(pivot)
	if not box.has_volume() and not box.has_surface():
		return
	var middle: Vector3 = pivot.transform * box.get_center()
	var side: Vector3 = from.normalized()
	var seen: Basis = Basis.looking_at(-side, Vector3.UP).inverse()
	var shape: Vector2 = size if size.x > 0.0 and size.y > 0.0 else custom_minimum_size
	var tall: float = tan(deg_to_rad(camera.fov * 0.5))
	var wide: float = tall * (shape.x / shape.y if shape.y > 0.0 else 1.0)
	var far: float = 0.0
	for corner in 8:
		var at: Vector3 = seen * (pivot.transform * box.get_endpoint(corner) - middle)
		far = maxf(far, at.z + maxf(absf(at.y) / tall, absf(at.x) / wide) * room_left)
	aim(middle + side * far, middle)


## The box round everything visible under `root`, in root's own space.
static func bounds(root: Node3D) -> AABB:
	var found: Array[AABB] = []
	_measure(root, Transform3D.IDENTITY, found)
	if found.is_empty():
		return AABB()
	var all: AABB = found[0]
	for box in found:
		all = all.merge(box)
	return all


static func _measure(node: Node, pose: Transform3D, found: Array[AABB]) -> void:
	if node is GeometryInstance3D:
		found.append(pose * (node as GeometryInstance3D).get_aabb())
	for child in node.get_children():
		if child is Node3D and (child as Node3D).visible:
			_measure(child, pose * (child as Node3D).transform, found)
