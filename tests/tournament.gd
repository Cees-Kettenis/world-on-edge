extends SceneTree
## Verify a full schedule without spending CI time on 42 complete matches.
const Tournament = preload("res://game/simulation/tournament.gd")
const Encounter = preload("res://game/simulation/encounter.gd")
const Balance = Tournament.Balance
const C = Balance.C
var failures := 0


func check(ok: bool, context: String) -> void:
	if not ok:
		push_error(context)
		failures += 1


func _initialize() -> void:
	var options := {
		"map": 2, "player": 0, "enemy": 3, "level": 1, "personality": 2, "swap": true, "crates": 1, "seed": 42
	}
	var ids := range(C.NATIONS.size())
	var league := Tournament.new(options, ids, [0, 0], 2)
	check(league.fixtures.size() == 84, "Two 42-game rounds")
	var matchups := {}
	var blue_games := {}
	for i in league.fixtures.size():
		var game := league.fixtures[i]
		var key := Vector3i(mini(game.blue, game.red), maxi(game.blue, game.red), game.seed)
		matchups[key] = matchups.get(key, 0) + 1
		blue_games[game.blue] = blue_games.get(game.blue, 0) + 1
		check(game.seed == 42 + i / 42, "Consecutive seeds")
		if i % 2:
			var first := league.fixtures[i - 1]
			check(
				game.blue == first.blue and game.red == first.red and game.reverse and not first.reverse,
				"Matched spawns"
			)
	check(matchups.size() == 42 and matchups.values().all(func(n): return n == 2), "All pairings covered")
	for id in ids:
		check(blue_games[id] == 12, "Equal blue games for " + C.NATIONS[id][0])
		check(C.NATIONAL_UNIT[id] in Balance.UNITS, "National combat unit in simulator")
	var cup := Tournament.new(options, [0, 3, 6])
	var outcomes := [0, 1, 2, -1, 1, 1]
	for winner in outcomes:
		cup.advance(1)
		var game := cup.active
		check(game.controllers[0].personality == 2, "Selected AI style")
		check(game.swapped == (cup.results.size() % 2 == 0), "Reversed starting locations")
		game.sim.winner = winner
		if winner == -1:
			game.sim.tick = Balance.LIMIT
		cup.advance(1)
	var table := cup.table()
	check(
		cup.done() and table.games == 6 and table.draws == 1 and table.timeouts == 1,
		"Distinct drawn and unfinished games"
	)
	check(
		table.left_wins == 1 and table.right_wins == 3 and table.blue_wins == 1 and table.red_wins == 3,
		"Team and spawn outcomes"
	)
	for row in table.rankings:
		check(row.played == 4 and row.wins + row.losses + row.draws + row.timeouts == 4, "Table adds up")
		check(row.wins == row.left + row.right and row.rate == 25. * row.wins, "Wins by location")
	var duel := Balance.new(options, false)
	duel.record()
	duel.advance(Balance.Match.HZ)
	var frames := duel.recording.frames
	check(
		frames.size() == 2 and frames[0].tick == 0 and frames[1].tick == Balance.Match.HZ,
		"Recorded once a second"
	)
	check(
		frames[0].positions[4].size() == 1 and frames[0].positions[5].size() == 1,
		"Both opening bases recorded"
	)
	check(
		(
			frames[1].strength[0] == duel.summary().blue.strength
			and frames[1].income[1] == duel.summary().red.income
		),
		"Charts and summary agree"
	)
	for name in Encounter.SQUADS.keys() + Encounter.FORTS.keys():
		var force := Encounter.roster(name)
		check(Encounter.cost(force) == 1800, "Equal credits for " + name)
		if name in Encounter.FORTS:
			for reverse in [false, true]:
				var result := Encounter.mixed(force, Encounter.SQUADS.combined, reverse)
				check(result.winner != -1 and result.ticks > 0, "Finished defence test " + name)
				check(
					(result.blue_left + result.blue_structures > 0) == (result.winner == 0),
					"Defence survivors " + name
				)
	print("Tournament schedule, standings, replays and mixed formations checked. Failures = ", failures)
	quit(1 if failures else 0)
