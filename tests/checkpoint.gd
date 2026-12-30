extends SceneTree
const Save = preload("res://game/simulation/checkpoint.gd")
const Match = Save.Match
const Story = Save.Objectives.Story
const TEMP := "user://test-live.save"
var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func round_trip(game: Match, options: Dictionary, ticks: int) -> void:
	var camera := {"focus": Vector2(32.2, 78.), "selected": game.entities.keys().slice(0, 3)}
	var orders := [[0, {"op": "deploy"}]] if game.bots else []
	check(Save.write(TEMP, game, options, orders, camera), "Write live match")
	var save := Save.new()
	if not save.read(TEMP):
		check(false, "Load live match")
		return
	check(camera == save.view and orders == save.orders, "Restore camera and command history")
	if game.rules is Save.Objectives:
		var op := save.sim.rules as Save.Objectives
		check(op != null and op.index == game.rules.index, "Retain mission")
		if op.escort:
			check(op.escort == save.sim.entities[op.escort.id], "Reconnect the live escort")
		for u in op.crew:
			check(u == save.sim.entities[u.id], "Reconnect the rescue team")
	for i in ticks:
		game.step()
		save.sim.step()
	check(game.tick == save.sim.tick and game.winner == save.sim.winner, "Continue at the same tick")
	check(game.entities.keys() == save.sim.entities.keys(), "Entity order")
	check(game.field.terrain == save.sim.field.terrain, "Bridge state")
	check(game.known == save.sim.known and game.vision == save.sim.vision, "Exploration and current sight")
	check(game.rules.rng.state == save.sim.rules.rng.state, "Simulation randomness")
	for u in game.entities.values():
		var other = save.sim.entities.get(u.id)
		if not other or Save._values(u, Save.UNIT) != Save._values(other, Save.UNIT):
			check(false, "Diverged unit %d %s" % [u.id, u.kind])
			break
	for i in game.players.size():
		check(Save._values(game.players[i], Save.BASE) == Save._values(save.sim.players[i], Save.BASE), "Economy and queues")
	for i in game.bots.size():
		check(Save._values(game.bots[i], Save.BOT) == Save._values(save.sim.bots[i], Save.BOT), "AI state")


func _initialize() -> void:
	var options := {"map": 5, "level": 1, "player": 0, "enemy": 1, "swap": false, "army": 2, "crates": 1, "seed": 789}
	var rows := []
	for i in 4:
		rows.append(Match.Roster.seat(i, i, 1, i))
		rows[i].team = i % 2
	options.seats = rows
	Save.Profile.load_profile("quick")
	var game := Match.new(5, 0, 1, 1, false, options)
	game.deploy(0)
	game.players[0].queue("power")
	var scout := game.find(0, "guard")
	game.send_group([scout.id], Vector2i(51, 96), "move")
	game.send_group([scout.id], Vector2i(40, 80), "advance", null, true)
	for i in 57:
		game.step()
	game.players[0].click("power", true)
	round_trip(game, options, 300)
	Save.Profile.reset()
	for i in Story.MISSIONS.size():
		var config := Story.settings(i)
		var mission := Match.new(config.map, config.player, config.enemy, -1, config.swap, config)
		var op := Save.Objectives.new()
		op.begin(mission, i)
		mission.deploy(0)
		if i == 2:
			op.sites.depot.side = 0
		for j in 12:
			mission.step()
		round_trip(mission, config, 60)
	var file := FileAccess.open(TEMP, FileAccess.READ_WRITE)
	file.seek_end(-12)
	var byte := file.get_8()
	file.seek_end(-12)
	file.store_8(byte ^ 255)
	file.close()
	check(not Save.new().read(TEMP), "Refuse damaged data")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))
	print("Checkpoint failures ", failures)
	quit(int(failures != 0))
