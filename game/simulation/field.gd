extends RefCounted
## Cell centres have integral coordinates. Map, minimap and navigation use this grid.
const SIZE := 100
const LAND := 0
const RIDGE := 1
const WATER := 2
const BRIDGE := 3
const START := Vector2i(15, 50)
const BOUNDS := Rect2i(0, 0, SIZE, SIZE)
var index: int
var terrain := PackedByteArray()
var grid := AStarGrid2D.new()
var landmarks: Dictionary[Vector2i,String] = {}
var revision := 0


func _init(id: int) -> void:
	index = id
	terrain.resize(SIZE * SIZE)
	grid.region = BOUNDS
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for x in SIZE / 2:
		for y in SIZE:
			var p := Vector2i(x, y)
			var type := LAND
			match index:
				0:
					if x >= 44:
						type = BRIDGE if (y in range(21, 29) or y in range(71, 79)) else WATER
				1:
					if (
						Vector2(x, y).distance_to(Vector2(36, 0)) < 14
						or Vector2(x, y).distance_to(Vector2(3, 97)) < 24
					):
						type = RIDGE
				2:
					if (
						x >= 26
						and x < 39 + roundi(sin(y * .4) * 2)
						and mini(abs(y - 24), mini(abs(y - 50), abs(y - 76))) > 5
					):
						type = RIDGE
			for cell: Vector2i in [p, mirror(p)]:
				terrain[cell.y * SIZE + cell.x] = type
				grid.set_point_solid(cell, type in [RIDGE, WATER])
	pair(Vector2i(15, 34), "ore")
	pair(Vector2i(12, 60), "pump")
	match id:
		0:
			pair(Vector2i(32, 13), "rich")
			pair(Vector2i(33, 51), "substation")
		1:
			pair(Vector2i(50, 39), "rich")
			landmarks[Vector2i(50, 50)] = "rich"
			pair(Vector2i(49, 19), "workshop")
		2:
			pair(Vector2i(50, 13), "rich")
			pair(Vector2i(49, 33), "substation")
			landmarks[Vector2i(49, 49)] = "workshop"


static func mirror(cell: Vector2i) -> Vector2i:
	return Vector2i(99, 99) - cell


func pair(cell: Vector2i, kind: String) -> void:
	landmarks[cell] = kind
	var offset := Vector2i.ZERO if kind in ["ore", "rich"] else Vector2i.ONE
	landmarks[mirror(cell) - offset] = kind


func at(cell: Vector2i) -> int:
	return terrain[cell.y * SIZE + cell.x] if BOUNDS.has_point(cell) else RIDGE


func is_clear(p: Vector2i) -> bool:
	return BOUNDS.has_point(p) and not grid.is_point_solid(p)


func block(rect: Rect2i, solid: bool) -> void:
	grid.fill_solid_region(rect, solid)
	revision += 1


func near(p: Vector2i, used: Dictionary = {}, max_ring := 9) -> Vector2i:
	for r in range(max_ring + 1):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r:
					continue
				var c := p + Vector2i(x, y)
				if is_clear(c) and not used.has(c):
					return c
	return Vector2i(-1, -1)


func route(start: Vector2i, end: Vector2i) -> PackedVector2Array:
	if not is_clear(start) or not is_clear(end):
		return PackedVector2Array()
	return grid.get_point_path(start, end)


# Cheapest possible travel on open ground, with diagonal movement.
static func octile(start: Vector2i, end: Vector2i) -> float:
	var delta := (start - end).abs()
	return maxi(delta.x, delta.y) + (sqrt(2.0) - 1.0) * mini(delta.x, delta.y)


## A miner can work from any open cell touching the footprint.
func approach(start: Vector2i, bounds: Rect2i, limit: float) -> PackedVector2Array:
	var area := bounds.grow(1)
	var nearest := start.clamp(area.position, area.end - Vector2i.ONE)
	var best := PackedVector2Array()
	var minimum := octile(start, nearest)
	if minimum >= limit:
		return best
	var path := route(start, nearest)
	if not path.is_empty():
		var length := path_length(path)
		if is_equal_approx(length, minimum):
			return path if length < limit else best
		if length < limit:
			best = path
			limit = length
	elif bounds.size == Vector2i.ONE and _all_clear(area):
		# An open patch is connected. One failed search rules out the whole patch.
		return best
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var cell := Vector2i(x, y)
			if cell == nearest or octile(start, cell) >= limit:
				continue
			path = route(start, cell)
			if path.is_empty():
				continue
			var length := path_length(path)
			if length < limit:
				best = path
				limit = length
	return best


func _all_clear(area: Rect2i) -> bool:
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if not is_clear(Vector2i(x, y)):
				return false
	return true


static func path_length(path: PackedVector2Array) -> float:
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	return length
