extends SceneTree
const Match = preload("res://game/simulation/match.gd")
const E = Match.E
var failed := false


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true


func army() -> Match:
	var game := Match.new(5, 0, 3, -1, false, {"seed": 1056})
	var p := Vector2i.ONE * (game.field.size / 2)
	var used := {}
	for side in 2:
		var dir := 1 if side == 0 else -1
		for i in 210:
			var cell := game.field.near(p + Vector2i(-dir * (1 + i / 20), i % 20 - 10), used, 30)
			used[cell] = true
			var u := game.add(["armour", "infantry", "guard", "scout", "mammoth"][i % 5], side, cell)
			game.order(u, "advance", game.field.near(p + Vector2i(12 * dir, i % 20 - 10)))
	game.update_vision()
	return game


func parity() -> void:
	var serial := army()
	var parallel := army()
	print("Native combat available ", parallel.kernel.native != null)
	if "--require-native" in OS.get_cmdline_user_args() or OS.get_environment("WOE_REQUIRE_NATIVE") == "1":
		check(parallel.kernel.native != null, "Release requires FrontCombat")
	serial.kernel.native = null
	for step in 110:
		if step == 40:
			for game in [serial, parallel]:
				var tank: E = game.find(1, "armour")
				var enemy: E = game.find(0, "guard")
				game.order(tank, "attack", enemy.cell(), enemy.id)
		if step == 85:
			for game in [serial, parallel]:
				game.add("jet", 1, Vector2i.ONE * (game.field.size / 2))
		parallel.kernel.parallel = step % 4 != 0
		serial.step()
		parallel.step()
		check(serial.entities.size() == parallel.entities.size(), "Casualties at tick %s" % step)
		if step % 5 == 0:
			check(serial.vision == parallel.vision and serial.known == parallel.known, "Vision at tick %s" % step)
		for a: E in serial.entities.values():
			var b: E = parallel.entities.get(a.id)
			if (
				not b or b.pos != a.pos or b.hp != a.hp or b.cooldown != a.cooldown or b.aim != a.aim
				or b.seen != a.seen or b.heading != a.heading or b.stride != a.stride
				or b.ground_speed != a.ground_speed or b.cursor != a.cursor
			):
				check(false, "Divergence on tick %s, unit %s. %s / %s" % [step, a.id, a.pos, b.pos if b else null])
				return
	check(serial.players[0].kills + serial.players[1].kills > 0, "Exercise real kills")


func team_sight() -> void:
	var seats := []
	for side in 4:
		var seat := Match.Roster.seat(side, side)
		seat.team = side % 2
		seats.append(seat)
	var reference := Match.new(5, 0, 1, -1, false, {"seats": seats})
	var batched := Match.new(5, 0, 1, -1, false, {"seats": seats})
	reference.kernel.native = null
	var edge := reference.field.size - 1
	var corners := [Vector2i.ZERO, Vector2i(edge, 0), Vector2i(0, edge), Vector2i(edge, edge)]
	for game in [reference, batched]:
		game.players[2].counts.relay = 1
		for i in 160:
			var unit: E = game.add("scout", i % 4, corners[i % 4])
			unit.sight = i % 23 + 1
	for stage in 3:
		for game in [reference, batched]:
			if stage == 1:
				game.players[1].counts.skywatch = 1
			elif stage == 2:
				game.players[1].counts.erase("skywatch")
				for unit: E in game.entities.values():
					if unit.kind == "scout":
						unit.pos = Vector2.ONE * (edge / 2.)
			game.update_vision()
		check(reference.vision == batched.vision, "Clipped team vision, stage %d" % stage)
		check(reference.known == batched.known, "Exploration persists, stage %d" % stage)
		check(batched.vision[0] == batched.vision[2], "Allies share a visibility mask")


func traffic() -> void:
	var game := Match.new(0, 0, 3, -1)
	for i in 128:
		game.add("infantry", 0, Vector2i(10 + i % 16, 25 + i / 16))
	var start := Vector2i(12, 12)
	var lead := game.add("armour", 0, start)
	var following := game.add("scout", 0, start)
	lead.pos.x += .35
	following.pos.x += .48
	var blocked := Rect2i(start + Vector2i.RIGHT, Vector2i.ONE)
	game.field.block(blocked, true)
	game.step()
	check(following.cell() == start, "Collision respects the blocked cell")
	game.field.block(blocked, false)
	game.step()
	check(following.cell() == blocked.position, "Collision sees the reopened cell immediately")
	game.rules.crates = true
	game.rules.drops[following.cell()] = 300
	var cash := game.players[0].cash
	lead.hp = 0
	game.step()
	check(game.players[0].cash == cash + 300, "Large armies can collect supply crates")
	check(not game.players[0].has("armour") and game.players[0].has("scout"), "Recount after casualties")


func coordination() -> void:
	var game := Match.new(0, 0, 3, -1, false, {"seed": 101})
	var field := game.field
	var routes := Match.Formation.Routes.new()
	for y in [24, 25]:
		var start := Vector2i(12, y)
		var end := Vector2i(83, y)
		var path := routes.path(field, start, end)
		check(path.size() > 2 and path[0] == Vector2(start) and path[-1] == Vector2(end), "Route endpoints")
		for i in range(1, path.size()):
			check(field.is_clear(Vector2i(path[i])) and path[i - 1].distance_squared_to(path[i]) <= 2., "Continuous path")
	check(routes.reused == 1, "Reused the long crossing")
	var bridge := Vector2i(50, 25)
	check(Match.Formation.bridge_width(field, bridge, Vector2.RIGHT, 8) == 5, "Narrow ranks at the bridge")
	var tank := game.add("armour", 0, Vector2i(16, 25))
	var medic := game.add("medic", 0, Vector2i(19, 25))
	var rifle := game.add("infantry", 0, Vector2i(18, 25))
	var group: Array[E] = [medic, rifle, tank]
	var slots := Match.Formation.slots(field, group, bridge, Vector2i.RIGHT)
	check(slots[tank.id].x > slots[rifle.id].x and slots[rifle.id].x > slots[medic.id].x, "Support trails armour")
	var bot := Match.Bot.new(0, 1)
	bot.waves = 1
	var info := Match.Bot.Survey.new()
	tank.hp = tank.max_hp * .2
	tank.last_hit = game.tick
	info.repair_bay = game.add("workshop", 0, Vector2i(32, 25))
	check(bot.withdraw(game, game.players[0], info, tank) and tank.action == "move", "Damaged armour withdraws")
	check(tank.destination.distance_squared_to(info.repair_bay.cell()) < 36, "Return to repair facility")
	info.threat = game.add("scout", 1, Vector2i(20, 25))
	check(not bot.withdraw(game, game.players[0], info, tank), "Base defence takes priority")


func _initialize() -> void:
	coordination()
	team_sight()
	traffic()
	parity()
	print("Large battle failures ", int(failed))
	quit(int(failed))
