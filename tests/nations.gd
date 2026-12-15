extends SceneTree
const Match = preload("res://game/simulation/match.gd")
const Encounter = preload("res://game/simulation/encounter.gd")
const C = Match.C
var failures := 0


func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func check_country(nation: int) -> void:
	var m := Match.new(1, nation, (nation + 1) % C.NATIONS.size(), -1)
	var b := m.players[0]
	var facility: String = C.NATIONAL_BUILDING[nation]
	var recruit: String = C.NATIONAL_UNIT[nation]
	var tab := C.tab(recruit)
	m.deploy(0)
	check(not b.queue(recruit) and not b.queue(facility), "Technology gate " + facility)
	m.add("power", 0, Vector2i(13, 45))
	m.add("power", 0, Vector2i(16, 45))
	m.add("factory", 0, Vector2i(19, 49))
	m.add("barracks", 0, Vector2i(11, 49))
	m.step()
	for i in C.ITEMS.size():
		check(b.items(i).size() <= 8, "Sidebar capacity")
	check("breaker" in b.items(2) and not b.missing("breaker"), "Shared anti-armour infantry")
	check(facility in b.items(0) and b.landmark in b.items(0), "Country and alliance buildings")
	check(recruit in b.items(tab), "Country unit")
	for other in C.NATIONS.size():
		if other != nation:
			check(not b.queue(C.NATIONAL_BUILDING[other]), "Foreign facility locked")
			check(not b.queue(C.NATIONAL_UNIT[other]), "Foreign unit locked")
	for kind in [recruit, facility, "breaker"]:
		check(C.archetype(kind) in C.NAMES and kind in C.TIPS, "Art and hint for " + kind)
	check(b.queue(facility), "Accepted " + facility)
	for tick in C.SECONDS[facility] * Match.HZ:
		m.step()
	check(m.place(0, facility, Vector2i(18, 53)), "Place " + facility)
	check(not b.queue(facility), "One " + facility)
	check(b.queue(recruit), "Train " + recruit)
	for tick in C.SECONDS[recruit] * Match.HZ + 2:
		m.step()
	var unit := m.find(0, recruit)
	check(unit != null, "Produced " + recruit)
	if not unit:
		return
	check(b.cash == C.STARTING_CREDITS - C.COST[recruit] - C.COST[facility], "Exact payment")
	check(b.produced[tab - 2] == 1, "National production report")
	match nation:
		C.Country.USA:
			m.add("airfield", 0, Vector2i(22, 54))
			m.step()
			check(b.queue("drone"), "Queue drone")
			for i in 20:
				m.step()
			check(b.current(4).progress == 50, "Flight school")
			var drone := m.add("drone", 0, b.home)
			check(is_equal_approx(drone.speed, C.SPEED.drone * 1.1), "US airspeed")
		C.Country.GERMANY:
			check(is_equal_approx(unit.hp, C.HEALTH.sentinel * 1.1), "German armour")
			b.queue("scout")
			for i in 20:
				m.step()
			check(b.current(3).progress == 48, "Foundry")
		C.Country.UK:
			var scout := m.add("scout", 0, Vector2i(65, 42))
			check(scout.sight == 16, "UK scout sight")
			var far := scout.cell() + Vector2i(20, 0)
			m.update_vision()
			check(m.visible(0, far), "Signal relay extends vision")
			for u in m.entities.values():
				if u.kind == "power":
					u.hp = 1
			b.refresh(m.entities.values())
			m.update_vision()
			check(not m.visible(0, far), "Relay requires power")
		C.Country.RUSSIA:
			var refinery := m.add("refinery", 0, Vector2i(11, 40))
			check(is_equal_approx(refinery.hp, C.HEALTH.refinery * 1.15), "Russian industry")
			var miner := m.add("miner", 0, Vector2i(10, 40))
			miner.action = "unload"
			miner.cargo = 400
			m.interact(miner, refinery)
			check(b.earned == 440, "Smelter delivery")
		C.Country.CHINA:
			b.queue("infantry")
			for i in 20:
				m.step()
			check(b.current(2).progress == 44, "Chinese training")
			for i in 110:
				m.step()
			var troop := m.find(0, "infantry")
			check(troop.rank == 1 and troop.combat_kills == 0, "Academy trains veterans")
		C.Country.NORTH_KOREA:
			var wall := m.add("wall", 0, Vector2i(14, 41))
			check(is_equal_approx(wall.hp, C.HEALTH.wall * 1.2), "North Korean defence")
			m.find(0, facility).hp = 1
			m.step()
			check(b.supply == 335, "Damaged reserve still supplies 135")
		C.Country.MEXICO:
			var engineer := m.add("engineer", 0, Vector2i(14, 41))
			check(is_equal_approx(engineer.speed, C.SPEED.engineer * 1.15), "Mexican mobility")
			check(m.ability(0), "Public works")
			for i in 20:
				m.step()
			check(b.cooldown == 120 * Match.HZ - 30, "Civic centre recharge")
	var building := m.find(0, facility)
	check(m.sell(0, building) and b.queue(facility), "Can replace sold facility")


func check_counters() -> void:
	for pair in [
		["armour", 1, "infantry", 6],
		["infantry", 6, "breaker", 3],
		["breaker", 3, "armour", 1],
		["scout", 3, "infantry", 10]
	]:
		check(C.COST[pair[0]] * pair[1] == C.COST[pair[2]] * pair[3], "Equal credits")
		for swapped in [false, true]:
			var trial := Encounter.run(pair[0], pair[1], pair[2], pair[3], "", swapped)
			check(trial.winner == 0, "Expected advantage for %s against %s" % [pair[0], pair[2]])


func _initialize() -> void:
	for nation in C.NATIONS.size():
		check_country(nation)
	check_counters()
	print("Seven national rosters, facilities, passives and eight equal-cost encounters. Failures ", failures)
	quit(1 if failures else 0)
