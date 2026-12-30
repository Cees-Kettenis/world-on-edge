extends RefCounted
## Shared by the host and the field preview, one destination per ground unit.
const C = preload("res://game/catalog.gd")
const E = preload("res://game/simulation/entity.gd")
const Field = preload("res://game/simulation/field.gd")


# Walk the same rings as Field.near once for the whole group. Carriers
# can claim water that earlier ground units skipped.
class Destinations:
	var field: Field
	var centre: Vector2i
	var limit: int
	var ring := 0
	var cells: Array[Vector2i] = []
	var cursor := [0, 0]
	var used := {}

	func _init(map: Field, point: Vector2i, count: int) -> void:
		field = map
		centre = point
		limit = maxi(9, ceili(sqrt(count) * 1.5))

	func next(water: bool) -> Vector2i:
		var index := int(water)
		while cursor[index] < cells.size() or ring <= limit:
			if cursor[index] == cells.size():
				for y in range(-ring, ring + 1):
					var step := 1 if absi(y) == ring else 2 * ring
					for x in range(-ring, ring + 1, step):
						cells.append(centre + Vector2i(x, y))
				ring += 1
			var p := cells[cursor[index]]
			cursor[index] += 1
			if not used.has(p) and (field.is_clear(p) or (water and field.at(p) == Field.WATER)):
				used[p] = true
				return p
		return Vector2i(-1, -1)


# A group order lives only during dispatch. Cache the long middle of a path
# between two neighbourhoods. Local legs still use the real collision grid.
class Routes:
	var corridors := {}
	var reused := 0

	func path(field: Field, start: Vector2i, end: Vector2i) -> PackedVector2Array:
		if start.distance_squared_to(end) < 28 * 28:
			return field.route(start, end)
		var key := Vector4i(start.x / 6, start.y / 6, end.x / 6, end.y / 6)
		if not corridors.has(key):
			var route := field.route(start, end)
			if route.size() > 22:
				corridors[key] = route.slice(8, route.size() - 8)
			return route
		var middle: PackedVector2Array = corridors[key]
		var entry := field.route(start, Vector2i(middle[0]))
		var exit_leg := field.route(Vector2i(middle[-1]), end)
		# Adjacent cells can sit on opposite sides of a ridge. Never force
		# that detour or let two groups bypass a closed bridge.
		if not entry or not exit_leg or entry.size() > 15 or exit_leg.size() > 15:
			return field.route(start, end)
		reused += 1
		entry.resize(entry.size() - 1)
		entry.append_array(middle)
		entry.append_array(exit_leg.slice(1))
		return entry


static func rank_for(u: E) -> int:
	if u.armour:
		return 0
	if u.kind in ["medic", "engineer", "miner", "carrier", "mcv", "spotter"]:
		return 2
	return 1


static func bridge_width(field: Field, centre: Vector2i, front: Vector2, width: int) -> int:
	if field.at(centre) != Field.BRIDGE:
		return width
	var across := Vector2i.DOWN if absf(front.x) >= absf(front.y) else Vector2i.RIGHT
	var lanes := 1
	for signum in [-1, 1]:
		for step in range(1, width * 2):
			var cell := centre + across * int(signum) * step
			if field.at(cell) != Field.BRIDGE or not field.is_clear(cell):
				break
			lanes += 1
	return mini(width, maxi(1, floori((lanes - 1) / 1.6) + 1))


static func slots(field: Field, units: Array[E], centre: Vector2i, facing: Vector2i) -> Dictionary:
	var result := {}
	var fallback := Destinations.new(field, centre, units.size())
	var front := Vector2(facing).normalized()
	var across := front.orthogonal()
	var line: Array[E] = []
	for u in units:
		if u.kind not in C.FLYERS:
			line.append(u)
		else:
			result[u.id] = centre
	# Role takes precedence over current position. Break ties by stable ID
	# so the preview and the host produce identical ranks.
	var width := mini(maxi(8, ceili(sqrt(line.size()))), line.size())
	if not width:
		return result
	width = bridge_width(field, centre, front, width)
	line.sort_custom(func(a: E, b: E):
		var diff := rank_for(a) - rank_for(b)
		if diff:
			return diff < 0
		var ahead := (a.pos - b.pos).dot(front)
		return ahead > 0 if ahead else a.id < b.id
	)
	var i := 0
	var depth := 0
	while i < line.size():
		var end := i + 1
		while end < mini(i + width, line.size()) and rank_for(line[end]) == rank_for(line[i]):
			end += 1
		var row := line.slice(i, end)
		row.sort_custom(func(a: E, b: E): return a.pos.dot(across) < b.pos.dot(across))
		for j in row.size():
			var lateral := j - (row.size() - 1) * .5
			var offset := across * lateral * 1.6 - front * depth * 2.0
			var requested := centre + Vector2i(offset.round())
			var water := field.amphibious(row[j].kind)
			var cell := field.near(
				requested.clamp(Vector2i.ZERO, Vector2i.ONE * (field.size - 1)), fallback.used, 9, water
			)
			if cell.x < 0:
				cell = fallback.next(water)
			if cell.x >= 0:
				fallback.used[cell] = true
				result[row[j].id] = cell
		depth += 1
		i = end
	return result
