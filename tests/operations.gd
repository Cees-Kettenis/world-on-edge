extends SceneTree
const Match = preload("res://game/simulation/match.gd")
const C = Match.C
const Commands = preload("res://game/simulation/commands.gd")
var failures := 0


func check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		failures += 1


func waterways() -> void:
	for map in [6, 9, 13]:
		for count in range(2, C.MAPS[map].seats + 1):
			var rows := []
			for i in count:
				rows.append(Match.Roster.seat(i, i % 7))
			var sim := Match.new(map, 0, 1, -1, false, {"seats": rows})
			var field := sim.field
			check(field.shipyards.size() == 2, "Shipyards %d / %d" % [map, count])
			for yard in field.shipyards:
				var slip: Vector2i = field.shipyards[yard]
				check(field.at(slip) == field.WATER, "Launch on water %d / %d" % [map, count])
				check(not field.marine_route(slip, field.near(slip)).is_empty(), "Beach access")
			if count != 2:
				continue
			var yard := sim.find(-1, "workshop")
			yard.side = 0
			sim.tick = 90 * Match.HZ - 1
			sim.step()
			var carrier := sim.find(0, "carrier")
			check(carrier != null, "Shipyard launches a carrier")
			if carrier:
				var beach := carrier.cell() - Vector2i.RIGHT
				sim.send_group([carrier.id], beach, "move")
				for tick in 40:
					sim.step()
				check(carrier.cell() == beach, "Carrier beaches")


func strikes() -> void:
	for nation in 7:
		var sim := Match.new(2, nation, 1, -1)
		var b := sim.players[0]
		var point := b.home + Vector2i(4, 0)
		var cmd := {"op": "strike", "point": point}
		check(not Commands.apply(sim, 0, cmd), "No free strike")
		sim.add("power", 0, b.home - Vector2i(5, 5))
		sim.add(C.NATIONAL_BUILDING[nation], 0, b.home + Vector2i(0, 5))
		b.strike_wait = 1
		sim.step()
		check(not sim.launch_strike(0, sim.players[1].home), "No strike through fog")
		check(Commands.apply(sim, 0, cmd) and not Commands.apply(sim, 0, cmd), "Single launch")
		var enemy := sim.add("armour", 1, point)
		var plant := sim.add("power", 1, point + Vector2i(1, 0))
		var initial := sim.entities.size()
		sim.tick += 6 * Match.HZ - 1
		sim.resolve_strikes(sim.entities.values())
		check(enemy.hp == enemy.max_hp and plant.hp == plant.max_hp, "Six second warning")
		sim.tick += 1
		sim.resolve_strikes(sim.entities.values())
		match nation:
			C.Country.GERMANY:
				check(enemy.cooldown == 300, "EMP")
			C.Country.UK:
				check(plant.hp < plant.max_hp and enemy.hp == enemy.max_hp, "Selective bombing")
			C.Country.NORTH_KOREA, C.Country.MEXICO:
				check(sim.entities.size() == initial + 4, "Reinforcements")
			_:
				check(enemy.hp < enemy.max_hp, "Damage at impact")


func tactics() -> void:
	var sim := Match.new(2, 0, 3, 1)
	var bot: Match.Bot = sim.bots[0]
	var b := sim.players[1]
	var far := sim.players[0].home
	var miner := sim.add("miner", 0, far + Vector2i(3, 0))
	sim.add("power", 0, far + Vector2i(3, 3))
	check(bot.survey(sim, b).miner == null, "Hidden miner")
	sim.add("scout", 1, far + Vector2i(6, 0))
	sim.add("jet", 1, b.home)
	for i in 5:
		sim.add("armour", 1, b.home + Vector2i(i, 3))
	sim.update_vision()
	var info := bot.survey(sim, b)
	check(info.miner == miner, "Scout finds miner")
	var plans := {}
	for seed_value in 60:
		bot.waves = 1
		bot.push = 0
		bot.operation = ""
		sim.rules.rng.seed = seed_value
		for unit in info.army + info.jets:
			unit.stop()
		bot.dispatch(sim, b, info)
		plans[bot.operation] = true
	check(plans.size() == 6, "Six operations available %s" % str(plans))


func crates() -> void:
	var sim := Match.new(2, 0, 1, -1)
	var unit := sim.add("armour", 0, sim.players[0].home + Vector2i(1, 3))
	unit.hp = 1
	sim.rules.collect(sim, unit, sim.rules.Reward.REPAIR)
	sim.rules.collect(sim, unit, sim.rules.Reward.VETERAN)
	sim.rules.collect(sim, unit, sim.rules.Reward.SCOUT)
	check(unit.hp == unit.max_hp and unit.rank == 1 and sim.find(0, "scout") != null, "Crate rewards")


func _initialize() -> void:
	waterways()
	strikes()
	tactics()
	crates()
	print("Operations failures ", failures)
	quit(1 if failures else 0)
