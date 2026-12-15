extends RefCounted
## Fixtures run one at a time so rendering and terminal runs use the exact same schedule.
const Balance = preload("res://game/simulation/balance.gd")
const C = Balance.C
const Match = Balance.Match
var fixtures: Array[Dictionary] = []
var results: Array[Dictionary] = []
var standings: Array[Dictionary] = []
var side_wins := [0, 0]
var team_wins := [0, 0]
var draws := 0
var timeouts := 0
var active: Balance
var pilots: Array
var settings: Dictionary
var _rows := {}


func _init(options: Dictionary, countries: Array, styles := [0, 0], pairs := 1) -> void:
	settings = options.duplicate()
	pilots = styles.duplicate()
	for id in countries:
		var row := {
			"id": id,
			"country": C.NATIONS[id][0],
			"played": 0,
			"wins": 0,
			"losses": 0,
			"draws": 0,
			"timeouts": 0,
			"left": 0,
			"right": 0,
			"rate": 0.0
		}
		_rows[id] = row
		standings.append(row)
	var initial_seed := int(settings.get("seed", 2001 + settings.map))
	for pair in pairs:
		for i in countries.size():
			for j in range(i + 1, countries.size()):
				# Cycle colours so every country plays equally often on each team in an odd roster.
				var invert := (j - i > countries.size() / 2) != (pair % 2 == 1)
				var blue: int = countries[j if invert else i]
				var red: int = countries[i if invert else j]
				for reverse in [false, true]:
					fixtures.append(
						{"blue": blue, "red": red, "reverse": reverse, "seed": initial_seed + pair}
					)


func done() -> bool:
	return results.size() >= fixtures.size()


func advance(ticks: int) -> void:
	if done():
		return
	var fixture := fixtures[results.size()]
	if active == null:
		var config := settings.duplicate()
		config.player = fixture.blue
		config.enemy = fixture.red
		config.seed = fixture.seed
		active = Balance.new(config, fixture.reverse, pilots)
	active.advance(ticks)
	if not active.done():
		return
	var result := active.summary()
	result.seed = fixture.seed
	results.append(result)
	register(fixture, active.sim.winner, active.swapped)
	active = null


func register(fixture: Dictionary, winner: int, swapped: bool) -> void:
	if winner == -1:
		timeouts += 1
	elif winner == 2:
		draws += 1
	else:
		team_wins[winner] += 1
		side_wins[1 - winner if swapped else winner] += 1
	for team in 2:
		var row: Dictionary = _rows[fixture.red if team else fixture.blue]
		row.played += 1
		if winner == -1:
			row.timeouts += 1
		elif winner == 2:
			row.draws += 1
		elif winner == team:
			row.wins += 1
			row["right" if (team == 0) == swapped else "left"] += 1
		else:
			row.losses += 1
		row.rate = snappedf(100. * row.wins / row.played, .1)


func table() -> Dictionary:
	return {
		"games": results.size(),
		"rankings": ranking(),
		"left_wins": side_wins[0],
		"right_wins": side_wins[1],
		"blue_wins": team_wins[0],
		"red_wins": team_wins[1],
		"draws": draws,
		"timeouts": timeouts
	}


func ranking() -> Array[Dictionary]:
	var rows := standings.duplicate()
	rows.sort_custom(func(a, b): return a.rate > b.rate if a.rate != b.rate else a.id < b.id)
	return rows
