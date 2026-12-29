extends RefCounted
## Models built from primitive meshes: plain lit colours, rounded shapes, and an
## ink line round characters (a shell grown along the normals, see ink.gdshader).
## Every helper adds the part under `root` at `at` and returns it so the caller
## can tilt or scale it. Weld the finished model with mesh_weld.gd, passing
## `is_shared` as its `bake`, or each part stays a draw call of its own.

const INK: Color = Color("#2a1814")
const INK_SHADER: Shader = preload("res://addons/hatchery/draw/ink.gdshader")

static var _inks: Dictionary = {}
static var _materials: Dictionary = {}
## The shared materials, for is_shared.
static var _shared: Dictionary = {}


## A plain lit material; shared between parts of the same colour unless
## `unique` (a part whose colour or glow will change).
static func material(colour: Color, unique: bool = false, ink: float = 0.0) -> StandardMaterial3D:
	var key: String = "%s|%s" % [colour.to_html(), ink]
	if not unique and _materials.has(key):
		return _materials[key]
	var surface := StandardMaterial3D.new()
	surface.albedo_color = colour
	surface.roughness = 0.8
	if colour.a < 1.0:
		surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if ink > 0.0:
		surface.next_pass = ink_material(ink)
	if not unique:
		_materials[key] = surface
		_shared[surface] = true
	return surface


## Whether `surface` is one of the shared plain materials (never changed
## once made), so a weld may bake its colour into vertex colours.
static func is_shared(surface: Material) -> bool:
	return _shared.has(surface)


## A material that glows `colour` (windows, crystals, eyes).
static func glowing(colour: Color, energy: float, alpha: float = 1.0) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = Color(colour, alpha)
	surface.emission_enabled = true
	surface.emission = colour
	surface.emission_energy_multiplier = energy
	surface.roughness = 0.4
	if alpha < 1.0:
		surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return surface


## The ink line, for a material's next_pass; shared by width, sink and colour.
static func ink_material(width: float, sink: float = 0.05, colour: Color = INK) -> ShaderMaterial:
	var key: Array = [width, sink, colour]
	if _inks.has(key):
		return _inks[key]
	var line := ShaderMaterial.new()
	line.shader = INK_SHADER
	line.set_shader_parameter("width", width)
	line.set_shader_parameter("ink", colour)
	line.set_shader_parameter("sink", sink)
	_inks[key] = line
	return line


static func add(root: Node3D, mesh: Mesh, at: Vector3, surface: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = surface
	node.position = at
	root.add_child(node)
	return node


static func box(root: Node3D, at: Vector3, size: Vector3, colour: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return add(root, mesh, at, material(colour))


static func cylinder(root: Node3D, at: Vector3, radius: float, height: float, colour: Color, top: float = -1.0, sides: int = 16) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top < 0.0 else top
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	return add(root, mesh, at, material(colour))


static func sphere(root: Node3D, at: Vector3, radius: float, colour: Color) -> MeshInstance3D:
	return add(root, sphere_mesh(radius), at, material(colour))


static func sphere_mesh(radius: float, segments: int = 20) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = maxi(segments / 2, 4)
	return mesh


## `sides` and `rings` can come down for thin parts seen small (vine stems).
static func capsule_mesh(radius: float, length: float, sides: int = 16, rings: int = 6) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = maxf(length, radius * 2.0)
	mesh.radial_segments = sides
	mesh.rings = rings
	return mesh


static func torus(root: Node3D, at: Vector3, inner: float, outer: float, colour: Color) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 24
	mesh.ring_segments = 10
	return add(root, mesh, at, material(colour))


static func prism(root: Node3D, at: Vector3, size: Vector3, colour: Color) -> MeshInstance3D:
	var mesh := PrismMesh.new()
	mesh.size = size
	return add(root, mesh, at, material(colour))


## A warm point light (candles, lanterns, windows).
static func lamp(root: Node3D, at: Vector3, colour: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = colour
	light.light_energy = energy
	light.omni_range = reach
	light.position = at
	root.add_child(light)
	return light
