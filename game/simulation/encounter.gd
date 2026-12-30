extends RefCounted
## A pair of runs swaps starting positions. Both sides can fire simultaneously.
## Blue always owns the shelter. Any troops without a seat fight outside.
const Match = preload("res://game/simulation/match.gd")
const C = Match.C
const LIMIT := 90 * Match.HZ
const ROW_OFFSETS := [0, -1, 1, -2, 2]


static func blank(reverse: bool) -> Match:
	# Clear the flat centre of map 1 and let normal elimination rules decide the result.
	var sim := Match.new(1, 0, 0, -1, reverse, {"victory": 2})
	for u in sim.entities.values():
		sim.remove(u)
	return sim


static func run(
	blue: String, blue_count: int, red: String, red_count: int, shelter: String, reverse: bool
) -> Dictionary:
	var sim := blank(reverse)
	var building: Match.E
	for flank in 2:
		var side := 1 - flank if reverse else flank
		var direction := 1 if flank == 0 else -1
		var start := Vector2i(50 - 8 * direction, 50)
		var kind := blue if side == 0 else red
		var count := blue_count if side == 0 else red_count
		var seats := 0
		if side == 0 and count > 0 and kind in C.OCCUPANTS and shelter in C.GARRISONS:
			var size: Vector2i = C.SIZE[shelter]
			var corner := start - size / 2
			if direction < 0 and size.x % 2 == 0:
				corner.x += 1
			building = sim.add(shelter, -1, corner)
			seats = mini(count, C.GARRISONS[shelter])
			start.x -= 2 * direction
		for i in count:
			var slot := maxi(0, i - seats)
			var row := slot / ROW_OFFSETS.size()
			var offset := Vector2i(-direction * row, ROW_OFFSETS[slot % ROW_OFFSETS.size()])
			var unit := sim.add(kind, side, start + offset)
			unit.heading = 0.0 if direction > 0 else PI
			if i < seats:
				unit.action = "garrison"
				Match.Settlements.enter(sim, unit, building)

	var result := fight(sim)
	result.evacuated = building != null and building.passengers.is_empty()
	return result


static func fight(sim: Match) -> Dictionary:
	while sim.winner == -1 and sim.tick < LIMIT:
		if sim.tick % Match.HZ == 0:
			_advance(sim)
		sim.step()

	var left := [0, 0]
	var structures := [0, 0]
	for u in sim.entities.values():
		if u.mobile:
			left[u.side] += 1
		elif u.side >= 0 and not u.garrison:
			structures[u.side] += 1
	return {
		"winner": sim.winner,
		"ticks": sim.tick,
		"blue_left": left[0],
		"red_left": left[1],
		"blue_structures": structures[0],
		"red_structures": structures[1]
	}


# Keep both groups in contact when the front rank dies or a shelter empties.
# Advance orders leave target selection and firing to Match.
static func _advance(sim: Match) -> void:
	var all := sim.entities.values()
	for u: Match.E in all:
		if not u.mobile or u.aboard:
			continue
		var nearest: Match.E
		var distance := INF
		for target: Match.E in all:
			if target.side != 1 - u.side or target.aboard:
				continue
			var d := target.distance(u.pos)
			if d < distance:
				distance = d
				nearest = target
		if not nearest:
			continue
		if (
			sim.tick >= LIMIT / 2
			and nearest.garrison
			and nearest.hp == nearest.max_hp
			and nearest.last_hit >= 0
			and u.action == "advance"
			and u.fired >= 0
			and u.pos.distance_to(nearest.pos) > C.GARRISON_RANGE
		):
			# Give the original assault half the trial before closing the gap
			# against a shelter that has repaired all the damage.
			sim.order(u, "move", nearest.cell())
		elif u.action == "idle":
			sim.order(u, "advance", nearest.cell())
		elif u.destination != nearest.cell():
			sim.travel(u, nearest.cell())


## Equal cost in the standard profile. Preserve the exact rosters and report
## both prices when a playtest profile changes the budget.
const SQUADS := {
	"combined": {"infantry": 6, "armour": 1},
	"mobile": {"scout": 3, "infantry": 2},
	"escort": {"armour": 1, "guard": 2, "infantry": 1},
	"screen": {"infantry": 6, "breaker": 3},
	"column": {"armour": 2},
	"reserve": {"armour": 1, "breaker": 3}
}
const FORTS := {
	"outpost": {"post": 1, "armour": 1, "infantry": 4},
	"bunker": {"bunker": 1, "scout": 2, "infantry": 2},
	"line": {"post": 2, "guard": 2, "infantry": 3}
}


static func roster(key: String) -> Dictionary:
	return SQUADS.get(key, FORTS.get(key, {}))


static func cost(force: Dictionary) -> int:
	var credits := 0
	for kind in force:
		credits += C.COST[kind] * force[kind]
	return credits


static func mixed(
	blue: Dictionary, red: Dictionary, reverse: bool, spread := 0, formation := ROW_OFFSETS
) -> Dictionary:
	var sim := blank(reverse)
	for flank in 2:
		var side := 1 - flank if reverse else flank
		var force := red if side else blue
		var direction := 1 if flank == 0 else -1
		var home := Vector2i(50 - (8 + spread) * direction, 50)
		var index := 0
		var posts := 0
		for kind in force:
			for i in force[kind]:
				if not C.SPEED.has(kind):
					var dy := 0 if force[kind] == 1 else (2 if posts else -2)
					sim.add(kind, side, home + Vector2i(2 * direction, dy))
					posts += 1
					continue
				var slot := Vector2i(
					-direction * (index / ROW_OFFSETS.size()), formation[index % formation.size()]
				)
				var unit := sim.add(kind, side, home + slot)
				unit.heading = 0. if direction > 0 else PI
				index += 1
	var result := fight(sim)
	result.blue_cost = cost(blue)
	result.red_cost = cost(red)
	result.first = "red" if reverse else "blue"
	result.spacing = 16 + spread * 2
	result.formation = formation
	return result
