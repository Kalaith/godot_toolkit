extends RefCounted
## Routes on a tile grid over the engine's AStarGrid2D, which is
## deterministic: blocked cells in, a list of tiles out. Which cells are
## blocked (walls, props, sea) is the game's; this owns the grid set-up and
## the queries every game wrote around it.
##
##     var paths := GridPaths.new(Rect2i(0, 0, 40, 30), true)
##     paths.block_rect(Rect2i(10, 4, 3, 2))
##     var steps: Array[Vector2i] = paths.route(Vector2i(1, 1), Vector2i(20, 9))
##
## Diagonal moves (when on) never cut a blocked corner.

var astar := AStarGrid2D.new()


## A grid over `region` (in cells). `diagonals` allows eight-way moves with an
## octile estimate; otherwise moves are four-way.
func _init(region: Rect2i = Rect2i(0, 0, 1, 1), diagonals: bool = false, cell_size: Vector2 = Vector2.ONE) -> void:
	astar.region = region
	astar.cell_size = cell_size
	if diagonals:
		astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	else:
		astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.update()


func in_bounds(cell: Vector2i) -> bool:
	return astar.is_in_boundsv(cell)


## True for a blocked cell inside the grid (false outside it).
func blocked(cell: Vector2i) -> bool:
	return astar.is_in_boundsv(cell) and astar.is_point_solid(cell)


func walkable(cell: Vector2i) -> bool:
	return astar.is_in_boundsv(cell) and not astar.is_point_solid(cell)


## Blocks (or frees) `cell`; cells outside the grid are ignored.
func set_blocked(cell: Vector2i, value: bool = true) -> void:
	if astar.is_in_boundsv(cell):
		astar.set_point_solid(cell, value)


## Blocks (or frees) every cell of `rect` that lies inside the grid.
func block_rect(rect: Rect2i, value: bool = true) -> void:
	var inside: Rect2i = rect.intersection(astar.region)
	for y in range(inside.position.y, inside.end.y):
		for x in range(inside.position.x, inside.end.x):
			astar.set_point_solid(Vector2i(x, y), value)


## The tiles to walk from `from` to `to`, not counting `from`. Empty when they
## are the same tile, either is outside the grid, `to` is blocked, or there
## is no way through.
func route(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if from == to or not astar.is_in_boundsv(from) or not walkable(to):
		return result
	for tile in astar.get_id_path(from, to):
		result.append(tile)
	if not result.is_empty():
		result.pop_front()
	return result


## Whether a route exists (or the tiles are the same).
func reachable(from: Vector2i, to: Vector2i) -> bool:
	return from == to or not route(from, to).is_empty()


## Route length in tiles (a diagonal step is about 1.41), 0 for the same tile
## and -1 when there is no route.
func length(from: Vector2i, to: Vector2i) -> float:
	if from == to:
		return 0.0
	var steps: Array[Vector2i] = route(from, to)
	if steps.is_empty():
		return -1.0
	var total: float = 0.0
	var previous: Vector2i = from
	for step in steps:
		total += Vector2(step - previous).length()
		previous = step
	return total


## The walkable cell nearest `cell` (by straight distance), searching square
## rings out to `limit`; `cell` itself when nothing is found.
func nearest_walkable(cell: Vector2i, limit: int = 6) -> Vector2i:
	if walkable(cell):
		return cell
	for ring in range(1, limit + 1):
		var best := Vector2i(-1, -1)
		var best_distance: int = 1 << 30
		for y in range(cell.y - ring, cell.y + ring + 1):
			for x in range(cell.x - ring, cell.x + ring + 1):
				var candidate := Vector2i(x, y)
				if maxi(absi(x - cell.x), absi(y - cell.y)) != ring or not walkable(candidate):
					continue
				var distance_sq: int = (candidate - cell).length_squared()
				if distance_sq < best_distance:
					best = candidate
					best_distance = distance_sq
		if best.x >= 0:
			return best
	return cell
