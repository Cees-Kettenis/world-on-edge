extends SceneTree
const Balance = preload("res://game/simulation/balance.gd")
const Match = Balance.Match
const OPTIONS := {"map": 2, "level": 1, "player": 0, "enemy": 0, "swap": false}
var failures := 0


func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func check_waves() -> void:
	for level in 3:
		for swap in [false, true]:
			var m := Match.new(2, 0, 3, level, swap, {"army": 2})
			var bot: Match.Bot = m.bots[0]
			m.deploy(0)
			m.step()
			var home := m.players[1].home
			var jet := m.add("jet", 1, home)
			for i in 16:
				m.add("infantry", 1, home + Vector2i(i % 4, 4 + i / 4))
			m.players[1].refresh(m.entities.values())
			m.tick = bot.push - 1
			bot.think(m)
			check(jet.action == "idle" and m.find(1, "scout").action == "idle", "Early raid")
			m.tick += 1
			bot.think(m)
			var wave := 0
			for unit in m.entities.values():
				if unit.side == 1 and unit.action == "advance":
					wave += 1
			check(wave == Match.Bot.OPENING_FORCE[level], "Unexpected wave size")
			check(bot.first_attack == Match.Bot.FIRST_WAVE[level] * Match.HZ, "Opening timer")
			check((jet.action == "advance") == (level == 2), "Air support follows difficulty")


func _initialize() -> void:
	check_waves()
	var normal := Balance.new(OPTIONS, false)
	var flipped := Balance.new(OPTIONS, true)
	check(normal.sim.players[0].home == flipped.sim.players[1].home, "Swap starting locations")
	normal.advance(120 * Match.HZ)
	var a := normal.sim.players[0]
	var b := normal.sim.players[1]
	check(a.earned > 0 and a.earned == b.earned, "North Pass mirrored ore income at 2:00")
	check(a.produced == b.produced and a.produced[0] > 0, "Mirror production at 2:00")
	check(normal.summary().blue.first_wave == null and a.uses == 1, "Opening report")
	var control := Balance.new(OPTIONS, false, [0, 0], 0)
	control.advance(120 * Match.HZ)
	check(control.sim.players[0].uses == 0 and control.sim.players[1].uses == 1, "Disable one power")
	check(control.sim.players[0].landmark == a.landmark, "Keep faction landmark")
	var custom := Balance.new(OPTIONS, false, [1, 2])
	custom.advance(150 * Match.HZ)
	check(custom.controllers[0].waves == 0 and custom.controllers[1].waves > 0, "Hold and Tempo")
	check(custom.sim.players[0].earned > 0 and custom.sim.players[1].earned > 0, "Pilot economies")
	print("Opening, income, pilots and ability controls. Failures ", failures)
	quit(1 if failures else 0)
