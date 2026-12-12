extends SceneTree
const Match = preload("res://game/simulation/match.gd")
var failures := 0


func check(ok: bool, context: String):
	if not ok:
		push_error(context)
		failures += 1


func _initialize():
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
	check(base.cash == 3800 and base.click("power", true) == "hold", "Partial payment")
	for i in 10:
		sim.step()
	check(base.cash == 3800 and base.click("power", true) == "cancel" and base.cash == 4000, "Refund")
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
