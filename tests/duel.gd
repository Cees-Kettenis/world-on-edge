extends SceneTree
const Match = preload("res://game/simulation/match.gd")


func _initialize():
	for map in 3:
		var m := Match.new(map, 0, 3, 1)
		m.bots.append(Match.Bot.new(0, 2))
		for i in 36000:
			m.step()
			if m.winner != -1:
				break
		print("Map ", map, " winner ", m.winner, " after ", m.tick / 20)
		if m.winner == -1:
			quit(1)
			return
	quit()
