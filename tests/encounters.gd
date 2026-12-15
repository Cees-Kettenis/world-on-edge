extends SceneTree
## godot --headless --script tests/encounters.gd
const Encounter = preload("res://game/simulation/encounter.gd")
const C = Encounter.C
const KINDS = preload("res://game/simulation/balance.gd").UNITS
# Equal spending against infantry. Keep each pair small enough for quick trials.
const MATCHED := [
	["infantry", 3, "pathfinder", 2],
	["guard", 2, "infantry", 5],
	["infantry", 10, "scout", 3],
	["infantry", 6, "armour", 1],
	["breaker", 3, "armour", 1],
	["infantry", 6, "breaker", 3]
]
var failures := 0
var runs := 0


func check(ok: bool, context: String) -> void:
	if not ok:
		push_error(context)
		failures += 1


func pair(blue: String, a: int, red: String, b: int, shelter: String) -> Array:
	var results := []
	for reverse in [false, true]:
		var result := Encounter.run(blue, a, red, b, shelter, reverse)
		var context := "%s x%d vs %s x%d %s reverse=%s" % [blue, a, red, b, shelter, reverse]
		check(result.winner in [0, 1, 2] and result.ticks > 0, "Unfinished " + context)
		check(result.blue_left >= 0 and result.blue_left <= a, "Blue count " + context)
		check(result.red_left >= 0 and result.red_left <= b, "Red count " + context)
		check((result.blue_left > 0) == (result.winner == 0), "Blue outcome " + context)
		check((result.red_left > 0) == (result.winner == 1), "Red outcome " + context)
		check(shelter != "" or not result.evacuated, "Open evacuation " + context)
		if shelter and result.winner == 1:
			check(result.evacuated, "Lost without evacuation " + context)
		print(
			",".join(
				[
					blue,
					a,
					red,
					b,
					shelter if shelter else "open",
					"red" if reverse else "blue",
					result.winner,
					result.ticks,
					result.blue_left,
					result.red_left,
					result.evacuated
				]
			)
		)
		results.append(result)
		runs += 1
	return results


func _initialize() -> void:
	print("blue,count_blue,red,count_red,shelter,first,winner,ticks,blue_left,red_left,evacuated")
	for blue in KINDS:
		for red in KINDS:
			var games := pair(blue, 3, red, 3, "")
			if blue == red:
				check(games[0].winner == 2 and games[1].winner == 2, "Simultaneous elimination " + blue)
				check(games[0].ticks == games[1].ticks, "Mirrored duration " + blue)
			if blue in C.OCCUPANTS:
				for shelter in C.GARRISONS:
					var count: int = C.GARRISONS[shelter]
					var siege := pair(blue, count, red, count, shelter)
					if blue == "infantry" and red == "armour":
						for result in siege:
							check(result.evacuated, "Forced evacuation " + shelter)
	for preset in MATCHED:
		var blue: String = preset[0]
		var red: String = preset[2]
		var a: int = preset[1]
		var b: int = preset[3]
		check(C.COST[blue] * a == C.COST[red] * b, "Unequal cost " + str(preset))
		pair(blue, a, red, b, "")
		for shelter in C.GARRISONS:
			if a <= C.GARRISONS.hall:
				pair(blue, a, red, b, shelter)
	var replay := Encounter.run("infantry", 6, "armour", 1, "hall", true)
	check(replay == Encounter.run("infantry", 6, "armour", 1, "hall", true), "Deterministic replay")
	printerr("%d encounters, %d failures" % [runs, failures])
	quit(1 if failures else 0)
