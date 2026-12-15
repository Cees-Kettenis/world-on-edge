extends RefCounted
## A compact tactical replay. A frame holds one XY pair per visible map marker,
## grouped by type, and two team totals. No entities are retained.
const Match = preload("res://game/simulation/match.gd")
const C = Match.C
const INTERVAL := Match.HZ
var terrain := PackedByteArray()
var crossings := -1
var frames: Array[Dictionary] = []


static func strength(unit: Match.E) -> int:
	if not unit.mobile or not C.DAMAGE.has(unit.kind) or unit.hp <= 0:
		return 0
	return roundi(float(C.COST.get(unit.kind, 0)) * unit.hp / unit.max_hp)


func record(sim: Match) -> void:
	if crossings != sim.field.crossings.size():
		crossings = sim.field.crossings.size()
		terrain = sim.field.terrain.duplicate()
	var groups := [
		PackedVector2Array(),
		PackedVector2Array(),
		PackedVector2Array(),
		PackedVector2Array(),
		PackedVector2Array(),
		PackedVector2Array(),
		PackedVector2Array()
	]
	var armies := [0, 0]
	for u: Match.E in sim.entities.values():
		if u.side < 0:
			if u.site:
				groups[6].append(u.pos)
			continue
		armies[u.side] += strength(u)
		if not u.aboard:
			var marker := 2 if u.kind in ["hq", "mcv"] else (0 if u.mobile else 1)
			groups[marker * 2 + u.side].append(u.pos)
	var a := sim.players[0]
	var b := sim.players[1]
	frames.append(
		{
			"tick": sim.tick,
			"terrain": terrain,
			"crossings": crossings,
			"positions": groups,
			"income": [a.earned + a.oil_income, b.earned + b.oil_income],
			"strength": armies
		}
	)
