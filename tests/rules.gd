extends SceneTree
const Match = preload("res://game/simulation/match.gd")
var failures := 0


func check(ok: bool, context: String):
	if not ok:
		push_error(context)
		failures += 1


func check_mining():
	# The rich deposits are outside both starting sight radii.
	for map in 3:
		var sim := Match.new(map, 0, 3, -1)
		for field_unit in sim.entities.values():
			if field_unit.kind == "ore":
				field_unit.cargo = 0
		for side in 2:
			var miner := sim.add("miner", side, sim.players[side].home + Vector2i(0, 2))
			sim.work(miner)
			var target = sim.entities.get(miner.target)
			check(target and target.kind == "rich" and not target.seen[side], "Find unexplored ore")

	var sim := Match.new(0, 0, 3, -1)
	for deposit in sim.entities.values():
		if deposit.deposit:
			deposit.cargo = 0
	var miner := sim.add("miner", 0, Vector2i(15, 40))
	var home := sim.find(-1, "ore")
	var far := sim.add("rich", -1, Vector2i(25, 40))
	home.cargo = 200
	sim.work(miner)
	check(miner.target == home.id, "Prefer the shortest route")
	var barrier := Rect2i(9, 37, 13, 1)
	sim.field.block(barrier, true)
	sim.step()
	check(miner.target == far.id, "Prefer a short route over a long detour to closer ore")
	sim.field.block(barrier, false)
	sim.step()
	check(miner.target == home.id, "Take the shorter route when it reopens")
	sim.send_group([miner.id], far.cell(), "move", far)
	check(miner.target == far.id, "Respect a chosen field")
	far.cargo = 0
	sim.step()
	check(miner.target == home.id, "Switch immediately when another miner takes the last ore")

	# A closed ring cuts off the near field but leaves its own cells open.
	far.cargo = 350
	var gate := Vector2i(15, 36)
	for x in range(-2, 3):
		for y in range(-2, 3):
			if maxi(absi(x), absi(y)) == 2:
				sim.add("wall", 0, home.cell() + Vector2i(x, y))
	sim.step()
	check(miner.target == far.id, "Route around a sealed field")
	far.cargo = 0
	sim.step()
	check(miner.action == "waiting", "Wait when no ore can be reached")
	for wall in sim.entities.values():
		if wall.kind == "wall" and wall.cell() == gate:
			sim.remove(wall)
			break
	sim.step()
	check(miner.target == home.id, "Retry when a wall opens")
	for i in 160:
		sim.step()
		if miner.action == "waiting":
			break
	check(miner.action == "waiting" and miner.cargo == 200, "Hold cargo without a refinery")
	var refinery := sim.add("refinery", 0, Vector2i(14, 41))
	for i in 90:
		sim.step()
		if sim.players[0].earned:
			break
	check(sim.players[0].earned == 200 and miner.cargo == 0, "Deliver once after refinery returns")
	check(miner.action == "waiting", "Wait for depleted deposits to refill")
	for i in 200:
		sim.step()
		if miner.target == home.id:
			break
	check(miner.target == home.id, "Resume after ore regrows")
	miner.stop()
	for i in 45:
		sim.step()
	check(miner.action == "idle", "Respect an explicit stop")
	sim.order(miner, "move", Vector2i(17, 38))
	for i in 50:
		sim.step()
	check(miner.action == "mine", "Resume after a move or rally order")

	var backup := sim.add("refinery", 0, Vector2i(26, 39))
	for y in range(40, 44):
		for x in range(13, 18):
			if not refinery.bounds.has_point(Vector2i(x, y)):
				sim.add("wall", 0, Vector2i(x, y))
	miner.cargo = 100
	sim.work(miner)
	check(miner.target == backup.id, "Skip a refinery with no accessible unloading space")


func check_air():
	var sim := Match.new(0, 0, 3, -1)
	var b := sim.players[0]
	sim.deploy(0)
	check(not b.queue("jet"), "Jets require airfield")
	var radar := sim.add("radar", 0, Vector2i(21, 49))
	var field := sim.add("airfield", 0, Vector2i(23, 53))
	var plant := sim.add("power", 0, Vector2i(18, 44))
	sim.step()
	sim.update_vision()
	check(b.radar_online() and sim.visible(0, Vector2i(42, 49)), "Powered radar extends vision")
	check(b.queue("jet"), "Air queue accepts jet")
	plant.hp = 1
	sim.step()
	sim.update_vision()
	check(not b.radar_online() and not sim.visible(0, Vector2i(42, 49)), "Radar needs power")
	check(b.current(4).progress == 0, "Low power suspends aircraft construction")
	plant.hp = plant.max_hp
	for i in 400:
		sim.step()
	plant.hp = 1
	sim.step()
	check(b.ready(4) == "jet" and not sim.find(0, "jet"), "Completed jets wait for power")
	plant.hp = plant.max_hp
	sim.step()
	var jet := sim.find(0, "jet")
	check(jet and jet.home_id == field.id, "Jet deployed at airfield")
	if not jet:
		return
	var target := sim.add("power", 1, Vector2i(61, 49))
	sim.send_group([jet.id], target.cell(), "advance")
	var crossed := false
	var landed := false
	for i in 380:
		sim.step()
		if sim.field.at(jet.cell()) == sim.Field.WATER and jet.altitude > 1.:
			crossed = true
		if jet.action == "service" and jet.altitude == 0:
			landed = true
	check(crossed and target.hp < target.max_hp, "Jet crosses water and attacks")
	check(landed and jet.action == "idle" and jet.rounds == 3, "Jet returns and completes service")
	check(sim.produce(0, "transport"), "Airfield deploys transport")
	var plane := sim.find(0, "transport")
	var crew := sim.add("engineer", 0, plane.cell() + Vector2i(0, 1))
	sim.send_group([crew.id], plane.cell(), "move", plane)
	sim.step()
	check(crew.aboard == plane.id, "Load airlifter")
	sim.send_group([plane.id], Vector2i(47, 48), "move")
	sim.send_group([plane.id], Vector2i(62, 53), "move", null, true)
	for i in 30:
		sim.step()
	sim.unload(plane)
	check(crew.aboard == plane.id, "Cannot unload in flight")
	for i in 250:
		sim.step()
	check(plane.action == "idle" and plane.cell() == Vector2i(62, 53), "Land after final waypoint")
	sim.unload(plane)
	check(not crew.aboard and crew.cell().x > 55 and sim.field.is_clear(crew.cell()), "Unload across river")
	sim.order(jet, "move", Vector2i(39, 50))
	for i in 20:
		sim.step()
	sim.remove(field)
	Match.Flight.recall(sim, jet)
	for i in 30:
		sim.step()
	check(jet.action == "service", "Stay grounded without home field")
	var replacement := sim.add("airfield", 0, Vector2i(26, 40))
	for i in 260:
		sim.step()
	check(jet.action == "idle" and jet.home_id == replacement.id, "Find replacement airfield")
	sim.remove(radar)
	sim.step()
	check(not b.radar_online(), "Losing radar removes contacts")


func check_support():
	for map in 3:
		for swapped in [false, true]:
			var sim := Match.new(map, 0, 3, -1, swapped)
			var pump := sim.find(0, "pump")
			for b in sim.players:
				check(
					b.counts.get("pump", 0) == 1 and sim.find(b.side, "pump").pos.distance_to(b.home) < 14,
					"One home pump per player"
				)
			var ore := sim.find(-1, "ore")
			ore.cargo = 0
			for i in 99:
				sim.step()
			check(sim.players[0].cash == 4000, "Oil waits five seconds")
			sim.step()
			check(sim.players[0].cash == 4050 and sim.players[1].cash == 4050, "Oil payout")
			var engineer := sim.add("engineer", 1, pump.bounds.position - Vector2i.ONE)
			sim.order(engineer, "capture", pump.cell(), pump.id)
			for i in 99:
				sim.step()
			check(ore.cargo == 0, "No early ore")
			sim.step()
			check(ore.cargo == 200, "Ore regrows in ten seconds")
			check(
				pump.side == 1 and sim.players[0].cash == 4050 and sim.players[1].cash == 4150,
				"Captured pump transfers payout"
			)
	var sim := Match.new(0, 0, 3, -1)
	var base := sim.players[0]
	sim.add("barracks", 0, Vector2i(18, 45))
	sim.add("factory", 0, Vector2i(20, 50))
	sim.step()
	for kind in ["medic", "guard", "pathfinder", "lookout", "bunker", "skyguard"]:
		check(base.queue(kind), "Queue " + kind)
		base.click(kind, true)
		base.click(kind, true)
	var guard := sim.add("guard", 0, Vector2i(15, 44))
	guard.hp = 120
	sim.add("medic", 0, Vector2i(16, 44))
	for i in 20:
		sim.step()
	check(guard.hp == 132, "Medic heals nearby guard")
	var tower := sim.add("skyguard", 0, Vector2i(13, 48))
	var walker := sim.add("infantry", 1, Vector2i(14, 48))
	var drone := sim.add("drone", 1, Vector2i(16, 49))
	sim.step()
	check(drone.hp == drone.max_hp, "Air defence needs power")
	sim.add("power", 0, Vector2i(8, 45))
	sim.step()
	check(
		drone.hp < drone.max_hp and walker.hp == walker.max_hp and tower.cooldown > 0,
		"Air defence selects airborne targets only"
	)
	var bunker := sim.add("bunker", 0, Vector2i(13, 47))
	sim.step()
	check(walker.hp < walker.max_hp and bunker.cooldown > 0, "Bunker covers ground")


func check_rally():
	var sim := Match.new(0, 0, 3, -1)
	var first := sim.add("barracks", 0, Vector2i(10, 46))
	var second := sim.add("barracks", 0, Vector2i(18, 54))
	var flag := Vector2i(19, 60)
	check(sim.set_rally(first, Vector2i(13, 43)), "Set first barracks rally")
	check(sim.set_rally(second, flag) and first.rally.x < 0, "Move production to second barracks")
	check(
		not sim.set_rally(second, Vector2i(49, 49)) and second.rally == flag,
		"Do not replace flag with blocked water"
	)
	check(sim.produce(0, "infantry") and sim.produce(0, "engineer"), "Train two troops")
	var soldier := sim.find(0, "infantry")
	var engineer := sim.find(0, "engineer")
	check(soldier.distance(second.pos) < 3 and soldier.destination == flag, "Spawn at chosen barracks")
	check(
		engineer.destination != flag and engineer.destination.distance_to(flag) < 2, "Reserve separate spaces"
	)
	for i in 100:
		sim.step()
	check(soldier.cell() == flag and engineer.cell().distance_to(flag) < 2, "Troops gather")
	sim.remove(second)
	check(sim.produce(0, "medic") and sim.find(0, "medic").distance(first.pos) < 3, "Fallback after sale")


func _initialize():
	check_rally()
	check_support()
	check_air()
	check_mining()
	for field in 3:
		for a in 7:
			for b in 7:
				var sim := Match.new(field, a, b, -1, (a + b) % 2 == 1)
				check(sim.deploy(0) and sim.deploy(1), "Invalid starting position")
				check(
					(
						(
							sim
							. field
							. route(
								sim.players[0].home + Vector2i(2, 0), sim.players[1].home + Vector2i(2, 0)
							)
							. size()
						)
						> 0
					),
					"No path between bases"
				)
	for country in 7:
		var m := Match.new(0, country, 1, -1)
		var b := m.players[0]
		check(m.deploy(0) and not m.ability(0), "Ability before barracks")
		m.add("barracks", 0, Vector2i(10, 48))
		m.add("factory", 0, Vector2i(11, 52))
		var miner := m.add("miner", 0, Vector2i(15, 42))
		miner.hp = 3
		m.step()
		b.queue("scout")
		if country == 4:
			check(m.place(0, "refinery", Vector2i(16, 42), true), "Modular refinery")
			check(not m.place(0, "refinery", Vector2i(17, 39), true), "Modular cooldown")
		else:
			check(m.ability(0) and not m.ability(0), "Ability cooldown %s" % country)
		m.step()
		check(b.uses == 1 and b.cooldown > 0, "Ability activation")
		match country:
			0:
				check(b.counts.get("infantry") == 3, "Missing reserves")
			1:
				check(b.boost == 399, "Production timer")
			2:
				check(miner.hp == 163, "Vehicle repair")
			3:
				check(b.bonus == 3, "Load bonus")
			4:
				check(b.counts.get("miner") == 1, "Modular grants no extra miner")
			5:
				check(b.supply == 100, "Power reserve")
			6:
				check(b.counts.get("engineer") == 2, "Missing engineers")
	var sim := Match.new(0, 0, 1, -1)
	var base := sim.players[0]
	check(sim.deploy(0) and not base.queue("factory"), "Technology dependency")
	base.queue("power")
	for i in 120:
		sim.step()
	check(base.cash == 3850 and base.click("power", true) == "hold", "Partial payment")
	for i in 10:
		sim.step()
	check(base.cash == 3850 and base.click("power", true) == "cancel" and base.cash == 4050, "Refund")
	base.queue("power")
	for i in 240:
		sim.step()
	check(not sim.place(0, "power", base.home), "Overlapping placement")
	check(sim.place(0, "power", Vector2i(10, 45)), "Power placement")
	base.queue("refinery")
	for i in 500:
		sim.step()
	check(sim.place(0, "refinery", Vector2i(14, 42)), "Refinery placement")
	for i in 260:
		sim.step()
	check(base.earned >= 200, "Home mining")
	var engineer := sim.add("engineer", 0, Vector2i(32, 51))
	var site := sim.find(-1, "substation")
	sim.send_group([engineer.id], site.cell(), "move", site)
	for i in 79:
		sim.step()
	check(site.side == -1, "Early capture")
	sim.step()
	sim.step()
	check(site.side == 0 and not sim.entities.has(engineer.id) and base.supply == 175, "Site ownership")
	sim.find(1, "mcv").hp = 0
	sim.step()
	check(sim.winner == 0, "Elimination")
	print(
		"147 map and country pairs, 7 abilities, production, economy, capture and victory. Failures ",
		failures
	)
	quit(1 if failures else 0)
