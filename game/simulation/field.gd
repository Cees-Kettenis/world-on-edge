extends RefCounted
## Cell centres have integral coordinates. Map, minimap and navigation use this grid.
const C = preload("res://game/catalog.gd")
const LAND := 0
const RIDGE := 1
const WATER := 2
const BRIDGE := 3
var size: int
var bounds: Rect2i
var spawn: Vector2i
var index: int
var terrain := PackedByteArray()
var grid := AStarGrid2D.new()
var landmarks: Dictionary[Vector2i,String] = {}
var revision := 0
var crossings := {}
var open_spans := {}

var starts: Array[Vector2i] = []
var towns: Array[Vector2i] = []
var tracks := -1
var shipyards := {}
var marine: AStarGrid2D


func amphibious(kind: String) -> bool:
	return kind == "carrier" and index in [6, 9, 13]


func marine_route(start: Vector2i, end: Vector2i) -> PackedVector2Array:
	if not marine:
		marine = AStarGrid2D.new()
		marine.region = bounds
		marine.diagonal_mode = grid.diagonal_mode
		marine.default_estimate_heuristic = grid.default_estimate_heuristic
		marine.default_compute_heuristic = grid.default_compute_heuristic
		marine.update()
		for y in size:
			for x in size:
				var cell := Vector2i(x, y)
				if at(cell) != WATER and not is_clear(cell):
					marine.set_point_solid(cell, true)
	if not bounds.has_point(end):
		return PackedVector2Array()
	return marine.get_point_path(start, end)


func _init(id: int, seats := 2) -> void:
	index = id
	size = C.MAPS[id].size
	bounds = Rect2i(0, 0, size, size)
	spawn = Vector2i(15 if size == 100 else 24, size / 2)
	terrain.resize(size * size)
	grid.region = bounds
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	if id >= 5:
		preload("res://game/simulation/regions.gd").generate(self, seats)
		return
	starts.assign([spawn, mirror(spawn)])
	for x in size / 2:
		for y in size:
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
				3:
					var river := 54 + roundi(sin(y * .09) * 4)
					if absi(x - river) <= 5:
						type = BRIDGE if mini(absi(y - 32), mini(absi(y - 80), absi(y - 127))) <= 5 else WATER
					elif Vector2(x - 76, (y - 55) * .6).length() < 6:
						type = RIDGE
				4:
					var cliff := 56 + roundi(sin(y * .09) * 7)
					if absi(x - cliff) < 5 and absi(posmod(y - 20, 40) - 20) < 12:
						type = RIDGE
					elif (
						Vector2((x - 96) * .75, y - 62).length() < 10
						or Vector2(x - 32, (y - 38) * .6).length() < 7
					):
						type = RIDGE
			for cell: Vector2i in [p, mirror(p)]:
				terrain[cell.y * size + cell.x] = type
				grid.set_point_solid(cell, type in [RIDGE, WATER])
	pair(spawn + Vector2i(0, -16), "ore")
	pair(spawn + Vector2i(-3, 10), "pump")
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
		3:
			pair(Vector2i(27, 35), "rich")
			pair(Vector2i(68, 76), "rich")
			pair(Vector2i(79, 24), "workshop")
			pair(Vector2i(39, 109), "substation")
		4:
			pair(Vector2i(41, 57), "rich")
			pair(Vector2i(86, 23), "rich")
			pair(Vector2i(88, 103), "rich")
			pair(Vector2i(71, 138), "workshop")
			pair(Vector2i(39, 147), "substation")

	# Both approaches get the same set of occupied footprints, rotated 180 degrees.
	var first_inn := [
		Vector2i(27, 44), Vector2i(28, 38), Vector2i(23, 37), Vector2i(36, 74), Vector2i(36, 94)
	]
	pair(first_inn[id], "inn")
	match id:
		0:
			pair(Vector2i(37, 19), "warehouse")
			pair(Vector2i(36, 69), "hall")
			pair(Vector2i(28, 29), "hospital")
			pair(Vector2i(22, 76), "airport")
		1:
			pair(Vector2i(40, 46), "warehouse")
			pair(Vector2i(40, 52), "hall")
			pair(Vector2i(33, 29), "hospital")
			pair(Vector2i(29, 69), "airport")
		2:
			pair(Vector2i(41, 53), "warehouse")
			pair(Vector2i(42, 20), "hall")
			pair(Vector2i(20, 27), "hospital")
			pair(Vector2i(17, 72), "airport")
		3:
			pair(Vector2i(42, 84), "warehouse")
			pair(Vector2i(69, 37), "hall")
			pair(Vector2i(72, 86), "hospital")
			pair(Vector2i(34, 134), "airport")
			pair(Vector2i(40, 26), "inn")
			pair(Vector2i(73, 100), "warehouse")
			pair(Vector2i(63, 133), "hall")
		4:
			pair(Vector2i(49, 102), "warehouse")
			pair(Vector2i(71, 64), "hall")
			pair(Vector2i(65, 96), "hospital")
			pair(Vector2i(46, 25), "airport")
			pair(Vector2i(89, 143), "inn")
			pair(Vector2i(70, 162), "warehouse")
			pair(Vector2i(90, 96), "hall")
			pair(Vector2i(95, 23), "inn")

	# Optional shortcuts. Existing bridges stay open throughout a match.
	if id in [0, 3]:
		var depot := Vector2i(40, 40) if id == 0 else Vector2i(41, 56)
		pair(depot, "depot")
		var other := mirror(depot) - Vector2i.ONE
		crossings[depot] = []
		crossings[other] = []
		for y in range(depot.y + 3, depot.y + 7):
			for x in range(depot.x, depot.x + 25):
				var cell := Vector2i(x, y)
				if at(cell) == WATER:
					crossings[depot].append(cell)
					crossings[other].append(mirror(cell))


func mirror(cell: Vector2i) -> Vector2i:
	return Vector2i.ONE * (size - 1) - cell


func pair(cell: Vector2i, kind: String) -> void:
	landmarks[cell] = kind
	var offset: Vector2i = C.SIZE.get(kind, Vector2i.ONE) - Vector2i.ONE
	landmarks[mirror(cell) - offset] = kind


func at(cell: Vector2i) -> int:
	return terrain[cell.y * size + cell.x] if bounds.has_point(cell) else RIDGE


func is_clear(p: Vector2i) -> bool:
	return bounds.has_point(p) and not grid.is_point_solid(p)


func block(rect: Rect2i, solid: bool) -> void:
	grid.fill_solid_region(rect, solid)
	if marine:
		marine.fill_solid_region(rect, solid)
	revision += 1


func near(p: Vector2i, used: Dictionary = {}, max_ring := 9, water := false) -> Vector2i:
	for r in range(max_ring + 1):
		for y in range(-r, r + 1):
			var step := 1 if absi(y) == r else 2 * r
			for x in range(-r, r + 1, step):
				var c := p + Vector2i(x, y)
				if not used.has(c) and (is_clear(c) or (water and at(c) == WATER)):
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
func approach(start: Vector2i, target: Rect2i, limit: float) -> PackedVector2Array:
	var area := target.grow(1)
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
	elif target.size == Vector2i.ONE and _all_clear(area):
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


func rebuild(depot: Vector2i) -> void:
	for p: Vector2i in crossings[depot]:
		terrain[p.y * size + p.x] = BRIDGE
		grid.set_point_solid(p, false)
	open_spans[depot] = crossings[depot]
	crossings.erase(depot)
	revision += 1


func demolish(depot: Vector2i) -> void:
	for p: Vector2i in open_spans[depot]:
		terrain[p.y * size + p.x] = WATER
		grid.set_point_solid(p, true)
	crossings[depot] = open_spans[depot]
	open_spans.erase(depot)
	revision += 1
