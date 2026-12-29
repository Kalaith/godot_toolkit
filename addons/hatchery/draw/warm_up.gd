extends SubViewport
## Has the graphics driver compile what a 3D game is drawn with, one thing at a
## time behind the title. A browser compiles a shader when it is first drawn, on
## the one thread it has, and all of them at once hold the screen still for
## seconds when play begins.
##
## Which shader is compiled depends on the light that falls on a thing, so extend
## this, light it as the game is lit, and add a step for each material:
##
##     extends "res://addons/hatchery/draw/warm_up.gd"
##     func _init() -> void:
##         super()
##         add_child(MySky.new())
##         for look in LOOKS:
##             later(func() -> void: draw(ball(look)))
##
## Steps run in order, `rest` seconds apart, and may do other slow work too, such
## as loading scripts. It frees itself when done; materials given to `ball` or
## `keep` are held until the game ends, because what was compiled for a
## StandardMaterial3D goes when the last one like it does.

signal finished

## Seconds from one step to the next, so the title still moves between them.
var rest: float = 0.25
var eye := Camera3D.new()

static var _kept: Array = []

var _steps: Array[Callable] = []
var _shown: Node3D = null
var _wait: float = -1.0


func _init() -> void:
	size = Vector2i(16, 16)
	own_world_3d = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	eye.position.z = 3.0
	add_child(eye)


func later(step: Callable) -> void:
	_steps.append(step)


## Holds `thing` (a material, a script) for as long as the game runs.
static func keep(thing: Variant) -> void:
	if not _kept.has(thing):
		_kept.append(thing)


## A box wearing `look`, to be drawn.
static func ball(look: Material, across: float = 1.0) -> MeshInstance3D:
	keep(look)
	var shown := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3.ONE * across
	shown.mesh = box
	shown.material_override = look
	return shown


## Draws `thing` once, in place of the one before it.
func draw(thing: Node3D) -> void:
	if _shown != null:
		_shown.queue_free()
	_shown = thing
	add_child(thing)
	render_target_update_mode = SubViewport.UPDATE_ONCE


func _process(delta: float) -> void:
	if _wait < 0.0:
		_wait = rest * 2.0
	# A frame that stood still is one long delta: rest all the same.
	_wait = maxf(_wait - minf(delta, 0.05), 0.0)
	if _wait > 0.0:
		return
	_wait = rest
	if _steps.is_empty():
		set_process(false)
		finished.emit()
		queue_free()
		return
	(_steps.pop_front() as Callable).call()
