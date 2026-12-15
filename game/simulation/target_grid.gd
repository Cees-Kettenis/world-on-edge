extends RefCounted
## A candidate can appear in up to four cells. A query reads a single local
## cell in entity order, keeping distance ties stable across cell boundaries.
const E = preload("res://game/simulation/entity.gd")
const REACH := 12.0
const SPAN := REACH * 2.0
var stride: int
var teams := PackedInt32Array()
var candidates := {}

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


func enemies(u: E) -> Array:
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
	return candidates[key]
