extends RefCounted
## Shared by the host and the field preview, one destination per ground unit.
const C = preload("res://game/catalog.gd")
const E = preload("res://game/simulation/entity.gd")


static func slots(field, units: Array[E], centre: Vector2i, facing: Vector2i) -> Dictionary:
	var result := {}
	var used := {}
	var front := Vector2(facing).normalized()
	var across := front.orthogonal()
	var line: Array[E] = []
	for u in units:
		if u.kind not in C.FLYERS:
			line.append(u)
		else:
			result[u.id] = centre
	# Front ranks go to units already furthest forward. Order each rank
	# laterally so approaching a new line doesn't make everyone cross paths.
	var width := mini(8, line.size())
	if not width:
		return result
	line.sort_custom(func(a: E, b: E): return a.pos.dot(front) > b.pos.dot(front))
	for i in range(0, line.size(), width):
		var row := line.slice(i, i + width)
		row.sort_custom(func(a: E, b: E): return a.pos.dot(across) < b.pos.dot(across))
		for j in row.size():
			var lateral := j - (row.size() - 1) * .5
			var offset := across * lateral * 1.6 - front * (i / width) * 2.0
			var requested := centre + Vector2i(offset.round())
			var cell: Vector2i = field.near(
				requested.clamp(Vector2i.ZERO, Vector2i.ONE * (field.size - 1)), used
			)
			if cell.x >= 0:
				used[cell] = true
				result[row[j].id] = cell
	return result
