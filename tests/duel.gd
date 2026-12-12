extends SceneTree
const Match = preload("res://game/simulation/match.gd")


func _initialize():
	for scenario in Match.C.MAPS.size() + 2:
		var mode := maxi(0, scenario - Match.C.MAPS.size() + 1)
		var map := scenario if mode == 0 else 0
		var m := (
			Match.new(map, 0, 3, 1)
			if mode == 0
			else Match.new(map, 3, 0, 1, true, {"army": 2, "funds": 3, "crates": 1, "victory": mode})
		)
		m.bots.append(Match.Bot.new(0, 2))
		for i in 36000:
			m.step()
			if m.winner != -1:
				break
		print("Map ", map, " mode ", mode, " winner ", m.winner, " after ", m.tick / 20)
		if m.winner == -1:
			quit(1)
			return
	quit()
