extends SceneTree
const Match = preload("res://game/simulation/match.gd")
const R = Match.Roster
const Commands = preload("res://game/simulation/commands.gd")
var failed := 0


func check(ok: bool, reason: String):
	if not ok:
		failed += 1
		push_error(reason)


func _initialize():
	# Compare clipped discs at each edge and interior against the cell rule.
	var blank := PackedByteArray()
	blank.resize(32 * 32)
	var mask = Match.Sight.new(32, blank)
	for centre in [Vector2i.ZERO, Vector2i(16, 16), Vector2i(31, 0), Vector2i(31, 31), Vector2i(0, 31)]:
		mask.clear(false)
		mask.mark(centre, 9)
		var pixels: PackedByteArray = mask.live.get_data()
		for i in pixels.size():
			check(
				pixels[i] == int(centre.distance_squared_to(Vector2i(i % 32, i / 32)) <= 81), "Clipped vision"
			)
	for map in range(5, Match.C.MAPS.size()):
		for count in range(2, Match.C.MAPS[map].seats + 1):
			var rows := []
			for i in count:
				rows.append(R.seat(i, i % 7))
			var sim := Match.new(map, 0, 1, 1, false, {"seats": rows})
			check(sim.bots.size() == count - 1, "Bots")
			for b in sim.players:
				check(sim.deploy(b.side), "Deploy %s / %d" % [map, count])
				check(
					not (
						sim
						. field
						. route(b.home + Vector2i(2, 0), sim.players[0].home + Vector2i(2, 0))
						. is_empty()
					),
					"Isolated %d / %d / %d" % [map, count, b.side]
				)
			for i in 3:
				sim.step()
	var rows := []
	for i in 6:
		var row := R.seat(i, i, 1, i)
		row.team = i % 2
		rows.append(row)
	var sim := Match.new(5, 0, 1, 1, false, {"seats": rows})
	sim.deploy(0)
	for i in 1850:
		sim.step()
	for b in sim.players:
		if b.side > 0:
			check(b.has("barracks") and b.has("refinery"), "Opening %d" % b.side)
	check(
		sim.visible(0, sim.players[2].home) and not sim.visible(0, sim.players[3].home), "Shared team vision"
	)
	var p := sim.players[0].home + Vector2i(3, 3)
	var a := sim.add("armour", 0, p)
	var ally := sim.add("infantry", 2, p + Vector2i.RIGHT)
	var foe := sim.add("infantry", 5, p + Vector2i.DOWN)
	sim.fire(a, [ally, foe])
	check(ally.hp == ally.max_hp and foe.hp < foe.max_hp, "Target selection")
	check(Commands.apply(sim, 0, {"op": "ping", "point": p}), "Ping")
	check(not Commands.apply(sim, 0, {"op": "sell", "id": sim.find(2, "barracks").id}), "Allied ownership")
	for i in [0, 2]:
		sim.find(i, "hq").hp = 0
		sim.step()
		check(sim.winner == -1 and i in sim.eliminated, "Continue spectating")
	sim.find(4, "hq").hp = 0
	sim.step()
	check(sim.winner == 1 and sim.winning_team == 1, "Victory")
	print("Team test failures ", failed)
	quit(int(failed > 0))
