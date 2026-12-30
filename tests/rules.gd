extends SceneTree
const Match = preload("res://game/simulation/match.gd")
const C = preload("res://game/catalog.gd")
var failures := 0


func check(ok: bool, context: String):
	if not ok:
		push_error(context)
		failures += 1


func check_economy():
	var sim := Match.new(0, 0, 3, -1)
	var b := sim.players[0]
	var ore := sim.find(-1, "ore")
	check(b.cash == 7000 and sim.players[1].cash == b.cash, "Equal starting funds")
	check(ore.cargo == 1600 and sim.find(-1, "rich").cargo == 6400, "Full starting deposits")
	ore.cargo = 0
	for i in 79:
		sim.step()
	check(ore.cargo == 0, "No early ore")
	sim.step()
	check(ore.cargo == 400, "One regular load regrows every four seconds")
	for i in 400:
		sim.step()
	check(ore.cargo == 1600, "Regrowth stops at four loads")

	# Keep all three production lines running without oil or a second miner.
	sim.deploy(0)
	var sites := {
		"power": Vector2i(10, 45),
		"barracks": Vector2i(10, 50),
		"refinery": Vector2i(15, 42),
		"factory": Vector2i(19, 48),
	}
	var stalled := false
	for kind in sites:
		check(b.queue(kind), "Queue " + kind)
		for i in C.SECONDS[kind] * Match.HZ:
			sim.step()
			stalled = stalled or b.starved
		check(sim.place(0, kind, sites[kind]), "Place " + kind)
		if kind == "barracks":
			b.queue("engineer")
			for i in 14:
				b.queue("infantry")
	b.queue("ops")
	b.queue("armour")
	b.queue("armour")
	for i in 45 * Match.HZ:
		sim.step()
		stalled = stalled or b.starved
	check(not stalled and b.oil_income == 0, "Opening production stays funded without oil")
	check(b.counts.get("armour", 0) == 2 and b.ready(0) == "ops", "Concurrent production completes")


func check_mining():
	# The rich deposits are outside both starting sight radii.
	for map in C.MAPS.size():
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
	far.cargo = C.ORE_LOAD.rich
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
	# A field may have replenished while the miner was returning to the refinery.
	for deposit in sim.entities.values():
		if deposit.deposit:
			deposit.cargo = 0
	sim.work(miner)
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


func check_bays():
	var sim := Match.new(0, 0, 3, -1)
	sim.deploy(0)
	var home := sim.add("airfield", 0, Vector2i(19, 47))
	sim.add("power", 0, Vector2i(14, 44))
	var planes := []
	var stands := []
	for kind in ["jet", "transport", "jet"]:
		var plane := sim.spawn(home, kind)
		check(plane != null, "Produce aircraft into free bay")
		if not plane:
			return
		check(home.bounds.has_point(plane.cell()) and plane.pos not in stands, "Unique on-site bay")
		stands.append(plane.pos)
		planes.append(plane)
		sim.order(plane, "move", Vector2i(43, 50))
	for i in 54:
		sim.step()
	check(not sim.produce(0, "jet"), "Airborne aircraft keep their bays")
	for plane in planes:
		check(plane.altitude > 0, "Departures share one runway")
		sim.send_group([plane.id], home.cell(), "move", home)
	var off_strip := false
	var simultaneous := false
	for i in 360:
		sim.step()
		var landing := 0
		for plane in planes:
			if plane.action == "return" and plane.cursor > 0:
				landing += 1
			if plane.altitude == 0 and not home.bounds.has_point(plane.cell()):
				off_strip = true
		simultaneous = simultaneous or landing > 1
	check(not off_strip and not simultaneous, "Touch down one at a time on the airfield")
	for i in planes.size():
		check(planes[i].action == "idle" and planes[i].pos == stands[i], "Taxi back to assigned stand")
	var second := sim.add("airfield", 0, Vector2i(19, 55))
	check(sim.produce(0, "jet") and Match.Flight.free_bay(sim, second) == 1, "Use a second airfield")
	sim.remove(planes[1])
	check(Match.Flight.free_bay(sim, home) == 1, "Release the vacated stand")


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
	var crew := sim.add("engineer", 0, Vector2i(plane.cell().x, field.bounds.end.y))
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
	check(
		(
			jet.action == "idle"
			and jet.home_id == replacement.id
			and jet.pos == Match.Flight.stand(replacement, jet.bay)
		),
		"Find replacement airfield"
	)
	sim.remove(radar)
	sim.step()
	check(not b.radar_online(), "Losing radar removes contacts")


func check_pumps():
	for map in C.MAPS.size():
		for swapped in [false, true]:
			var sim := Match.new(map, 0, 3, -1, swapped)
			var pumps := sim.entities.values().filter(func(u): return u.kind == "pump")
			check(pumps.size() == 2 and pumps.all(func(u): return u.side == -1), "Both pumps start neutral")
			for b in sim.players:
				check(
					not b.has("pump") and pumps.any(func(u): return u.pos.distance_to(b.home) < 14),
					"One unclaimed pump near each base"
				)
			for i in 200:
				sim.step()
			var start := C.STARTING_CREDITS
			var a := sim.players[0]
			var b := sim.players[1]
			check(a.cash == start and b.cash == start, "Neutral pumps pay neither player")

			var pump := sim.find(-1, "pump")
			var entrance := pump.bounds.position - Vector2i.ONE
			var engineer := sim.add("engineer", 0, entrance)
			sim.send_group([engineer.id], pump.cell(), "move", pump)
			for i in 79:
				sim.step()
			check(pump.side == -1 and engineer.action == "capture", "Oil needs four seconds of capture")
			sim.step()
			check(pump.side == 0 and not sim.entities.has(engineer.id), "Engineer claims the pump")
			for i in 99:
				sim.step()
			check(a.cash == start and a.oil_income == 0, "Wait five full seconds after capture")
			sim.step()
			check(a.cash == start + 50 and a.oil_income == 50 and b.cash == start, "Only the owner earns oil")
			var rival := sim.add("engineer", 1, entrance)
			sim.order(rival, "capture", pump.cell(), pump.id)
			for i in 179:
				sim.step()
			check(
				pump.side == 1 and a.cash == start + 50 and b.cash == start,
				"Recapture resets the payout timer"
			)
			sim.step()
			check(
				a.cash == start + 50 and b.cash == start + 50 and b.oil_income == 50,
				"Recaptured pump pays new owner"
			)


func check_support():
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


func check_veterancy():
	for side in 2:
		var sim := Match.new(0, 0, 3, -1)
		var unit := sim.add("infantry", side, Vector2i(16, 48))
		var cell := Vector2i(18, 48)
		sim.update_vision()
		sim.order(unit, "suppress", cell)
		sim.step()
		check(unit.combat_kills == 0 and unit.rank == 0, "Empty ground gives no credit")
		for kind in ["wall", "power", "infantry", "bunker", "scout", "guard"]:
			var target := sim.add(kind, 1 - side, cell)
			target.hp = 1
			unit.cooldown = 0
			sim.order(unit, "attack", cell, target.id)
			sim.step()
			check(not sim.entities.has(target.id), "Destroyed " + kind)
			match kind:
				"wall", "power":
					check(unit.combat_kills == 0, "Unarmed buildings give no credit")
				"infantry":
					check(unit.rank == 1 and unit.promoted_tick == sim.tick, "First kill earns Veteran")
				"bunker":
					check(unit.combat_kills == 2 and unit.rank == 1, "Defences count toward Elite")
				"scout", "guard":
					check(unit.rank == 2, "Elite at three kills and capped thereafter")
			unit.stop()
			var probe := sim.add("infantry", 1 - side, cell)
			unit.cooldown = 0
			sim.fire(unit, [probe])
			var expected: float = [14., 16.8, 19.6][unit.rank]
			check(is_equal_approx(probe.max_hp - probe.hp, expected), "Damage follows rank after new orders")
			sim.remove(probe)
		var fresh := sim.add("infantry", side, Vector2i(17, 47))
		check(fresh.rank == 0 and fresh.damage() == 14, "Ranks belong to individuals")
		var bunker := sim.add("bunker", 1 - side, cell)
		sim.update_vision()
		fresh.hp = 1
		sim.fire(bunker, [fresh])
		check(fresh.hp <= 0 and bunker.combat_kills == 0, "Static defences do not level up")
	var battle := Match.new(0, 0, 3, -1)
	var infantry := battle.add("infantry", 0, Vector2i(15, 47))
	var tank := battle.add("armour", 0, Vector2i(15, 48))
	var jet := battle.add("jet", 0, Vector2i(15, 49))
	var enemy := battle.add("scout", 1, Vector2i(17, 48))
	battle.update_vision()
	enemy.hp = 50
	for attacker in [infantry, tank, jet]:
		battle.fire(attacker, [enemy])
	check(infantry.rank == 0 and tank.rank == 1 and jet.rank == 0, "Only the finishing hit earns credit")
	var second := battle.add("guard", 1, enemy.cell())
	second.hp = 50
	battle.fire(jet, [second])
	Match.Flight.land(jet)
	check(jet.rank == 1 and is_equal_approx(jet.damage(), 93.6), "Jet retains promotion on landing")


func check_towns():
	for map in C.MAPS.size():
		var m := Match.new(map, 0, 3, -1)
		var occupied := {}
		for u in m.entities.values():
			for x in range(u.bounds.position.x, u.bounds.end.x):
				for y in range(u.bounds.position.y, u.bounds.end.y):
					var p := Vector2i(x, y)
					check(
						m.field.at(p) == m.Field.LAND and not occupied.has(p),
						"Map %d overlapping landmark %s" % [map, u.kind]
					)
					occupied[p] = true
			if u.garrison or u.site:
				var route := m.field.approach(m.players[0].home, u.bounds, INF)
				check(not route.is_empty(), "Map %d inaccessible %s" % [map, u.kind])
		for kind in C.GARRISONS:
			check(m.find(-1, kind) != null, "Missing civilian " + kind)
		if map in [0, 3]:
			var depot := m.find(-1, "depot")
			var crossing: Array = m.field.crossings[depot.bounds.position]
			var builder := m.add("engineer", 0, depot.bounds.position - Vector2i.ONE)
			m.send_group([builder.id], depot.cell(), "move", depot)
			m.step()
			check(
				depot.side == 0 and not m.entities.has(builder.id) and crossing.size() > 30, "Repair bridge"
			)
			for cell in crossing:
				check(m.field.at(cell) == m.Field.BRIDGE and m.field.is_clear(cell), "Open crossing")
			var tank := m.add("armour", 0, crossing[0])
			var saboteur := m.add("engineer", 1, depot.bounds.position - Vector2i.ONE)
			m.send_group([saboteur.id], depot.cell(), "move", depot, false, 1)
			for tick in 79:
				m.step()
			check(depot.side == 0, "Sabotage needs four seconds")
			m.step()
			check(depot.side == -1 and tank.hp <= 0 and not m.field.is_clear(crossing[0]), "Span destroyed")
			builder = m.add("engineer", 0, depot.bounds.position - Vector2i.ONE)
			m.send_group([builder.id], depot.cell(), "move", depot)
			m.step()
			check(m.field.is_clear(crossing[0]), "Rebuild after sabotage")
	var sim := Match.new(0, 0, 3, -1)
	var inn := sim.find(-1, "inn")
	var squad := []
	for i in 5:
		var unit := sim.add("infantry", 0, inn.bounds.position + Vector2i(i - 1, 4))
		squad.append(unit.id)
	sim.send_group(squad, inn.cell(), "move", inn)
	for i in 100:
		sim.step()
	check(
		inn.passengers.size() == 4 and inn.side == 0 and not sim.sell(0, inn),
		"Garrison capacity and ownership"
	)
	for id in inn.passengers:
		check(sim.entities[id].aboard == inn.id and sim.entities[id].pos == inn.pos, "Occupant sheltered")
	var rival := sim.add("armour", 1, inn.cell() + Vector2i(5, 0))
	sim.update_vision()
	sim.step()
	check(rival.hp < rival.max_hp, "Occupied buildings defend themselves")
	inn.hp = inn.max_hp * C.EVACUATE_AT + 1
	rival.cooldown = 0
	sim.order(rival, "attack", inn.cell(), inn.id)
	sim.fire(rival, sim.entities.values())
	check(inn.side == -1 and inn.passengers.is_empty(), "Evacuate damaged buildings")
	for id in squad:
		check(
			not sim.entities[id].aboard and sim.field.is_clear(sim.entities[id].cell()),
			"Surviving troops leave on open ground"
		)
	var repair := sim.add("engineer", 0, inn.bounds.position - Vector2i.ONE)
	sim.send_group([repair.id], inn.cell(), "move", inn)
	sim.step()
	check(inn.hp == inn.max_hp and not sim.entities.has(repair.id), "Engineer restores vacant building")
	var hospital := sim.find(-1, "hospital")
	hospital.side = 0
	var patient := sim.add("guard", 0, hospital.bounds.position - Vector2i.ONE)
	patient.hp = 10
	for i in 20:
		sim.step()
	check(patient.hp > 10, "Hospital heals nearby troops")
	var airport := sim.find(-1, "airport")
	airport.side = 0
	check(not sim.set_rally(airport, sim.players[1].home), "No drops in unexplored fog")
	var landing := Vector2i(16, 46)
	check(sim.set_rally(airport, landing), "Set drop zone on explored ground")
	airport.captured_tick = sim.tick + 1 - Match.Settlements.AIRPORT_INTERVAL
	sim.step()
	check(
		(
			(
				sim
				. entities
				. values()
				. filter(func(u): return u.drop_tick == sim.tick and u.pos.distance_to(landing) < 2.)
				. size()
			)
			== 3
		),
		"Airport reinforcement squad"
	)
	var plant := sim.add("power", 1, Vector2i(11, 43))
	var engineer := sim.add("engineer", 0, plant.bounds.position - Vector2i.ONE)
	sim.send_group([engineer.id], plant.cell(), "move", plant)
	for i in 80:
		sim.step()
	check(plant.side == 0 and not sim.entities.has(engineer.id), "Engineer takes over enemy power plant")


func check_landmarks():
	for nation in C.NATIONS.size():
		var m := Match.new(0, nation, 3, -1)
		m.deploy(0)
		var b := m.players[0]
		m.add("ops", 0, Vector2i(14, 44))
		m.add("radar", 0, Vector2i(11, 44))
		var plant := m.add("power", 0, Vector2i(12, 49))
		m.add("power", 0, Vector2i(18, 49))
		m.step()
		for kind in C.LANDMARKS.values():
			check((b.missing(kind) == "") == (kind == b.landmark), "Faction landmark locked")
		check(b.queue(b.landmark), "Queue faction landmark")
		for i in C.SECONDS[b.landmark] * 20:
			m.step()
		check(m.place(0, b.landmark, Vector2i(18, 43)) and not b.queue(b.landmark), "One landmark per side")
		m.update_vision()
		var far := m.players[1].home
		check(m.visible(0, far) == (b.landmark == "skywatch"), "Only Skywatch reveals whole map")
		if b.landmark == "skywatch":
			m.remove(plant)
			m.update_vision()
			check(
				not m.visible(0, far) and m.known[0][far.y * m.field.size + far.x],
				"Losing power retains exploration only"
			)
		elif b.landmark == "thermal":
			check(b.supply == 450, "Geothermal supply")
			m.find(0, "thermal").hp = 1
			plant.hp = 1
			m.find(0, "power").hp = 1
			b.queue("power")
			for i in 3:
				m.add("factory", 0, Vector2i(5 + i * 3, 36))
			m.step()
			check(b.demand > b.supply and b.current(0).progress == 2, "Geothermal production backup")
		else:
			var ref := m.add("refinery", 0, Vector2i(19, 54))
			var miner := m.add("miner", 0, ref.bounds.position - Vector2i.ONE)
			miner.cargo = 400
			m.work(miner, ref)
			m.step()
			check(b.earned == 500, "Trade bonus")


func check_match_options():
	var m := Match.new(2, 0, 3, -1, false, {"army": 2, "funds": 3, "crates": 1, "victory": 1})
	check(
		m.players[0].cash == 15000 and m.find(1, "scout") != null and m.rules.drops.size() == 2,
		"Custom opening"
	)
	var drop: Vector2i = m.rules.drops.keys()[0]
	var amount: int = m.rules.drops[drop]
	m.add("scout", 0, drop)
	m.step()
	check(not m.rules.drops.has(drop) and m.players[0].cash == 15000 + amount, "Crate collected once")
	check(m.deploy(0) and m.deploy(1), "Convoys leave room to deploy")
	var hq := m.find(0, "hq")
	hq.hp = hq.max_hp * .5
	var mcv := m.repack(0)
	check(mcv.hp == mcv.max_hp * .5 and m.deploy(0), "Repacking preserves damage")
	var plant := m.add("power", 1, Vector2i(78, 43))
	m.find(1, "hq").hp = 0
	m.step()
	check(m.winner == -1, "Buildings victory continues after HQ loss")
	plant.hp = 0
	m.step()
	check(m.winner == 0, "Last building decides the match")


func _initialize():
	check_towns()
	check_landmarks()
	check_match_options()
	check_veterancy()
	check_rally()
	check_pumps()
	check_support()
	check_bays()
	check_air()
	check_economy()
	check_mining()
	for field in C.MAPS.size():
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
	var start := base.cash
	base.queue("power")
	for i in 120:
		sim.step()
	check(base.cash == start - 200 and base.click("power", true) == "hold", "Partial payment")
	for i in 10:
		sim.step()
	check(base.cash == start - 200 and base.click("power", true) == "cancel" and base.cash == start, "Refund")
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
		C.MAPS.size() * 49,
		" map and country pairs, 7 abilities, production, economy, veterancy, capture and victory. Failures ",
		failures
	)
	quit(1 if failures else 0)
