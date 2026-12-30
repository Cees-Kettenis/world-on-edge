extends RefCounted
## A candidate can appear in up to four cells. A query reads a single local
## cell in entity order, keeping distance ties stable across cell boundaries.
const E = preload("res://game/simulation/entity.gd")
const REACH := 12.0
const SPAN := REACH * 2.0
const SHORT_RANGE := 6.5
var stride: int
var teams := PackedInt32Array()
var candidates := {}
var sectors: Dictionary[Vector3i, Array] = {}
var close_targets: Dictionary[Vector3i, Array] = {}

var cells: Array[Array] = []


func _init(map_size: int, seats: Array) -> void:
	for row in seats:
		teams.append(row.team)
	# Extra cells on the edges let searches straddle cell zero and the far edge.
	stride = ceili(map_size / SPAN) + 2
	for i in stride * stride:
		cells.append([])


func rebuild(all: Array) -> void:
	candidates.clear()
	sectors.clear()
	close_targets.clear()
	for cell in cells:
		cell.clear()
	for u: E in all:
		if u.side < 0 or u.aboard or u.site or u.hp <= 0:
			continue
		var x := floori((u.pos.x + REACH) / SPAN)
		var y := floori((u.pos.y + REACH) / SPAN)
		var index := x + y * stride
		cells[index].append(u)
		cells[index + 1].append(u)
		cells[index + stride].append(u)
		cells[index + stride + 1].append(u)


func enemies(u: E, reach := REACH) -> Array:
	var x := floori(u.pos.x / SPAN) + 1
	var y := floori(u.pos.y / SPAN) + 1
	var index := x + y * stride
	var team := teams[u.side]
	var key := index * 8 + team
	# Build at most one filtered list per team and occupied search cell per tick.
	# Preserve entity order so tied targets resolve identically in replays.
	if not candidates.has(key):
		var targets := []
		for other: E in cells[index]:
			if other.side >= 0 and teams[other.side] != team:
				targets.append(other)
		candidates[key] = targets
	var group: Array = candidates[key]
	if group.size() <= 24 or reach > SHORT_RANGE:
		return group

	# Subdivide crowded cells without reordering candidates or changing ties.
	# Both smaller grids align with the 24-cell parent grid.
	var sector := Vector2i((u.pos / 6.).floor())
	var zone := Vector3i(sector.x, sector.y, team)
	if not sectors.has(zone):
		sectors[zone] = nearby(group, Vector2(sector * 6), 6.)
	group = sectors[zone]
	if group.size() <= 48:
		return group
	var block := Vector2i((u.pos / 3.).floor())
	var local := Vector3i(block.x, block.y, team)
	if not close_targets.has(local):
		close_targets[local] = nearby(group, Vector2(block * 3), 3.)
	return close_targets[local]


func nearby(group: Array, origin: Vector2, width: float) -> Array:
	var targets := []
	# Include the far edge and keep full building footprints. Aircraft can
	# move during target collection, before ground movement starts.
	var area := Rect2(origin, Vector2.ONE * width).grow(SHORT_RANGE + .01)
	for other: E in group:
		if area.has_point(other.pos) or not other.mobile or other.flyer:
			targets.append(other)
	return targets
