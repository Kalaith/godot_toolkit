extends "res://addons/hatchery/testing/check_module.gd"
## Sculpted skins, hard details and background jobs (headless: the geometry, not
## how it looks).
const SkinMesher = preload("res://addons/hatchery/draw/skin_mesher.gd")
const SkinShapes = preload("res://addons/hatchery/draw/skin_shapes.gd")
const HardMesh = preload("res://addons/hatchery/draw/hard_mesh.gd")
const BackgroundJob = preload("res://addons/hatchery/core/background_job.gd")


## Work that finishes on its third step.
class Count:
	var result: int = 0


	func step() -> bool:
		result += 1
		return result == 3


static func _limb(x: float) -> Dictionary:
	return {"a": Vector3(x * 0.3, 1, 0), "b": Vector3(x, 0.2, 0.1), "ra": 0.2, "rb": 0.12, "wide": 1.0, "blend": 0.1}


static func _trunk() -> Dictionary:
	return {"a": Vector3(0, 0.8, 0), "b": Vector3(0, 1.5, 0), "ra": 0.35, "rb": 0.3, "wide": 1.2, "blend": 0.1}


## Edges that do not join exactly two faces, or join them facing opposite ways.
static func _open_edges(indices: PackedInt32Array, points: PackedVector3Array) -> int:
	var places: Dictionary = {}
	var ids: PackedInt32Array = []
	for point in points:
		# The two halves of a mirrored body meet in points of their own.
		var key: Vector3i = Vector3i((point * 100000.0).round())
		if not places.has(key):
			places[key] = places.size()
		ids.append(places[key])
	var balance: Dictionary = {}
	for i in range(0, indices.size(), 3):
		for e in range(3):
			var from: int = ids[indices[i + e]]
			var to: int = ids[indices[i + (e + 1) % 3]]
			var key := Vector2i(mini(from, to), maxi(from, to))
			balance[key] = balance.get(key, 0) + (1 if from < to else -1)
	return balance.values().filter(func(sum: int) -> bool: return sum != 0).size()


func check_skin_is_closed_mirrored_or_whole():
	var half: SkinShapes = SkinShapes.of([_trunk(), _limb(1.0)] as Array[Dictionary])
	var mirrored: Array = SkinMesher.new(half, [0, 1], 0.05, [0, 2, 1]).build()
	var all: SkinShapes = SkinShapes.of([_trunk(), _limb(1.0), _limb(-1.0)] as Array[Dictionary])
	var whole: Array = SkinMesher.new(all, [0, 1, 2], 0.05).build()
	for one: Array in [["mirrored", mirrored], ["whole", whole]]:
		var points: PackedVector3Array = one[1][Mesh.ARRAY_VERTEX]
		_check(one[0] + " skin has a surface", points.size() > 500, str(points.size()))
		_check(one[0] + " skin is closed", _open_edges(one[1][Mesh.ARRAY_INDEX], points) == 0, str(_open_edges(one[1][Mesh.ARRAY_INDEX], points)))
		var off: float = 0.0
		for point in points:
			off = maxf(off, absf(all.blended(point)))
		_check(one[0] + " skin lies on the shapes", off < 0.02, str(off))
	_check("both sides follow their own bones", (mirrored[Mesh.ARRAY_BONES] as PackedInt32Array).has(2) and (mirrored[Mesh.ARRAY_BONES] as PackedInt32Array).has(1))
	return verdict()


func check_unmirrored_sides_can_differ():
	var one_armed: Array = SkinMesher.new(SkinShapes.of([_trunk(), _limb(-1.0)] as Array[Dictionary]), [0, 1], 0.05).build()
	var low: float = INF
	var high: float = -INF
	for point: Vector3 in one_armed[Mesh.ARRAY_VERTEX]:
		low = minf(low, point.x)
		high = maxf(high, point.x)
	_check("an arm on one side only", low < -1.0 and high < 0.6, "%.2f to %.2f" % [low, high])
	return verdict()


func check_hard_details_fill_every_array():
	var mesh := HardMesh.new()
	mesh.ball(Vector3.ZERO, Vector3.ONE * 0.1, Color.RED, 0, false)
	mesh.horn(Vector3.ZERO, Vector3.UP, 0.4, 0.1, Vector3.ZERO, Color.WHITE, Color.WHITE, 1, false)
	var arrays: Array = mesh.arrays()
	var count: int = arrays[Mesh.ARRAY_VERTEX].size()
	_check("one normal, colour and UV each", arrays[Mesh.ARRAY_NORMAL].size() == count and arrays[Mesh.ARRAY_COLOR].size() == count and arrays[Mesh.ARRAY_TEX_UV].size() == count)
	_check("four bones each", arrays[Mesh.ARRAY_BONES].size() == count * 4 and arrays[Mesh.ARRAY_WEIGHTS].size() == count * 4)
	return verdict()


func check_background_job_finishes_with_and_without_threads():
	var before: bool = BackgroundJob.threaded
	for threads: bool in [true, false]:
		BackgroundJob.threaded = threads
		var work := BackgroundJob.new()
		_check("nothing to do yet", not work.is_busy() and not work.poll())
		work.start(Count.new())
		var tries: int = 0
		while not work.poll() and tries < 2000:
			tries += 1
			OS.delay_msec(1)
		_check("finishes (threads: %s)" % threads, work.is_busy() and work.take() == 3)
		_check("ready for the next", not work.is_busy())
	BackgroundJob.threaded = before
	return verdict()
