extends RefCounted
## Seat order is stable for saved games. Spawn and colour can be exchanged independently.
const C = preload("res://game/catalog.gd")
const COLORS := [
	Color("397aff"),
	Color("f33b23"),
	Color("ffc137"),
	Color("29c796"),
	Color("af75ff"),
	Color("f47da8"),
	Color("56cfeb"),
	Color("ed8136")
]
const LETTERS := "ABCDEFGH"


static func seat(i: int, nation: int, level := 1, style := 0) -> Dictionary:
	return {"nation": nation, "team": i, "color": i, "spawn": i, "level": level, "style": style}


static func valid(rows, map: int) -> bool:
	if not rows is Array or rows.size() < 2 or rows.size() > C.MAPS[map].get("seats", 2):
		return false
	var used := {}
	var starts := {}
	var teams := {}
	var limits := {
		"nation": C.NATIONS.size(), "team": 8, "color": 8, "spawn": rows.size(), "level": 3, "style": 7
	}
	for row in rows:
		if not row is Dictionary or row.size() != limits.size():
			return false
		for k in limits:
			if not row.get(k) is int or row[k] < 0 or row[k] >= limits[k]:
				return false
		if used.has(row.color) or starts.has(row.spawn):
			return false
		used[row.color] = true
		starts[row.spawn] = true
		teams[row.team] = true
	return teams.size() > 1


static func rows_for(options: Dictionary) -> Array:
	if valid(options.get("seats"), options.map):
		return options.seats.duplicate(true)
	var rows := [
		seat(0, options.player), seat(1, options.enemy, maxi(options.level, 0), options.get("personality", 0))
	]
	if options.swap:
		exchange(rows, 0, 1, "spawn")
	return rows


static func exchange(rows: Array, a: int, b: int, key: String) -> void:
	var old = rows[a][key]
	rows[a][key] = rows[b][key]
	rows[b][key] = old


static func commit(options: Dictionary, rows: Array) -> void:
	options.seats = rows.duplicate(true)
	options.player = rows[0].nation
	options.enemy = rows[1].nation
	options.level = rows[1].level
	options.personality = rows[1].style
	options.swap = rows[0].spawn == 1
