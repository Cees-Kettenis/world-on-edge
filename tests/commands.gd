extends SceneTree
## Regression for human input, shared LAN validation and match playback.
const Match = preload("res://game/simulation/match.gd")
const Commands = preload("res://game/simulation/commands.gd")
const Replay = preload("res://game/simulation/replay.gd")
const TEMP := "user://test-recording.woe"
var failed := false
var record := Replay.new()
var options := {"map": 2, "player": 0, "enemy": 3, "level": 1, "personality": 3, "swap": false, "crates": 1}
var sim: Match


func check(passed: bool, message: String) -> void:
	if not passed:
		failed = true
		push_error(message)


func order(command: Dictionary) -> void:
	check(Commands.apply(sim, 0, command), str(command))
	record.record(sim.tick, command)


func large_formation() -> void:
	var game := Match.new(5, 0, 1, -1)
	var ids := []
	var origin := game.players[0].home
	for i in 1000:
		var p := game.field.near(origin + Vector2i(i % 32 - 16, i / 32 - 16))
		ids.append(game.add("infantry", 0, p).id)
	var command := {"op": "group", "action": "move", "point": origin, "ids": ids}
	check(Commands.apply(game, 0, command), "Accept 1000-unit orders")
	var used := {}
	for id in ids:
		var u := game.entities[id]
		check(u.action == "move" and not u.route.is_empty(), "Ground unit has a route")
		check(not used.has(u.destination), "Distinct destination")
		if used.size() < 64:
			check(u.destination == game.field.near(origin, used), "Preserve existing ring order")
		used[u.destination] = true
	ids.resize(Commands.GROUP_LIMIT + 1)
	check(not Commands.apply(game, 0, command), "Reject oversized orders")


func _initialize() -> void:
	large_formation()
	Replay.Profile.apply({"cost": {"power": 830}})
	record.begin(options)
	sim = Match.new(2, 0, 3, 1, false, options)
	var enemy_id := sim.find(1, "mcv").id
	for bad in [
		{"op": "group", "action": "move", "point": Vector2i(22, 47), "ids": [enemy_id]},
		{"op": "stance", "action": "scatter", "ids": [enemy_id]},
		{"op": "sell", "id": enemy_id},
		{"op": "job", "kind": "unknown"},
		{"op": "job", "kind": "mammoth"},
		{"op": "place", "kind": "power", "tiles": [Vector2i(11, 45)]},
		{"op": "place", "kind": "wall", "tiles": [Vector2i(11, 45), Vector2i(20, 45)]}
	]:
		check(not Commands.apply(sim, 0, bad), "Unexpectedly allowed " + str(bad))
	order({"op": "deploy"})
	order({"op": "job", "kind": "power"})
	for i in 7:
		sim.step()
	order({"op": "job", "kind": "power", "right": true})
	for i in 4:
		sim.step()
	order({"op": "job", "kind": "power"})
	for i in 400:
		sim.step()
	order({"op": "place", "kind": "power", "tiles": [Vector2i(11, 45)]})
	for i in 200:
		sim.step()
	order({"op": "surrender"})
	check(record.finish(sim, TEMP), "Save recording")
	Replay.Profile.reset()
	var replay := Replay.new()
	check(replay.read(TEMP), "Decode recording")
	check(Replay.Profile.apply(replay.balance).is_empty(), "Reload balance")
	var repeat := Match.new(2, 0, 3, 1, false, replay.settings)
	for i in sim.tick + 2:
		check(replay.advance(repeat), "Replicate order at tick %d" % repeat.tick)
		if repeat.winner != -1:
			break
	check(repeat.tick == sim.tick and repeat.winner == 1, "Replay result")
	for side in 2:
		check(repeat.players[side].cash == sim.players[side].cash, "Match receipts")
		check(repeat.players[side].counts == sim.players[side].counts, "Match buildings")
	check(repeat.entities.keys() == sim.entities.keys(), "Same entity IDs")
	var file := FileAccess.open(TEMP, FileAccess.WRITE)
	file.store_var([Replay.VERSION, options, {}, 1, 0, [[9, {}]]])
	file.close()
	check(not replay.read(TEMP), "Reject out-of-range tick")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))
	print("Command and replay failures ", int(failed))
	quit(int(failed))
