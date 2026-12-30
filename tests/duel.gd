extends SceneTree
const Match = preload("res://game/simulation/match.gd")


func _initialize():
	# Release checks split independent matches between processes. Running
	# this script directly still plays every map and both alternate modes.
	var args := OS.get_cmdline_user_args()
	var first := int(args[0]) if args.size() == 2 else 0
	var stride := int(args[1]) if args.size() == 2 else 1
	for scenario in range(first, Match.C.MAPS.size() + 2, stride):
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
