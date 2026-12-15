extends SceneTree
## No rendering or writes to user preferences needed.
const Match = preload("res://game/simulation/match.gd")
const Bindings = preload("res://game/ui/bindings.gd")
var errors := 0


func check(ok: bool, reason: String) -> void:
	if not ok:
		errors += 1
		push_error(reason)


func test_formation() -> void:
	var sim := Match.new(0, 0, 3, -1)
	var a := sim.add("infantry", 0, Vector2i(11, 38))
	var b := sim.add("scout", 0, Vector2i(11, 39))
	var c := sim.add("guard", 0, Vector2i(11, 40))
	var enemy := sim.add("infantry", 1, Vector2i(86, 39))
	var squad := [a.id, b.id, c.id, enemy.id]
	sim.send_group(squad, Vector2i(20, 40), "move", null, false, 0, Vector2i.DOWN)
	check(enemy.action == "idle", "Cannot move enemy troops")
	check(b.pace == c.speed and a.pace == c.speed, "Match pace of slowest group member")
	check(
		a.destination != b.destination and b.destination != c.destination and a.destination != c.destination,
		"Unique formation slots"
	)
	sim.send_group(squad, Vector2i(80, 38), "move", null, false, 1)
	check(enemy.destination == Vector2i(80, 38), "Player two owns their group")
	for i in 260:
		sim.step()
	for u in [a, b, c]:
		check(
			u.action == "idle" and u.cell().y == 40 and absf(angle_difference(u.heading, PI / 2)) < .01,
			"Formation and facing at rest"
		)
		check(u.pace == 0, "A finished formation no longer limits speed")


func test_queued_orders() -> void:
	var sim := Match.new(1, 0, 3, -1)
	var inn := sim.find(-1, "inn")
	var start := inn.cell() + Vector2i(0, 6)
	var unit := sim.add("infantry", 0, start)
	sim.send_group([unit.id], start + Vector2i(3, 0), "move")
	sim.send_group([unit.id], inn.cell(), "move", inn, true)
	check(unit.action == "move" and unit.waypoints == [inn.cell()], "Queue garrison after move")
	for i in 230:
		sim.step()
	check(unit.aboard == inn.id and unit.queued_orders.is_empty(), "Enter building at end of route")
	var engineer := sim.add("engineer", 0, Vector2i(11, 53))
	var pump := sim.find(-1, "pump")
	sim.send_group([engineer.id], Vector2i(8, 54), "move")
	sim.send_group([engineer.id], pump.cell(), "move", pump, true)
	for i in 260:
		sim.step()
	check(pump.side == 0, "Engineer acts only after waypoint")
	var second := sim.add("infantry", 0, Vector2i(16, 53))
	var victim := sim.add("infantry", 1, Vector2i(19, 53))
	sim.update_vision()
	sim.send_group([second.id], victim.cell(), "move", victim)
	sim.send_group([second.id], Vector2i(16, 58), "move", null, true)
	check(
		second.action == "attack" and second.queued_orders.size() == 1, "Queue a move after targeting a unit"
	)
	sim.remove(victim)
	for i in 110:
		sim.step()
	check(second.cell() == Vector2i(16, 58), "Continue after lost target")
	sim.send_group([second.id], Vector2i(15, 56), "move")
	sim.send_group([second.id], inn.cell(), "move", inn, true)
	sim.send_group([second.id], Vector2i(16, 54), "move")
	check(
		second.waypoints.is_empty() and second.queued_orders.is_empty(),
		"A direct order clears the entire queue"
	)


func _initialize() -> void:
	var settings := Bindings.new()
	settings.reset()
	check(
		(
			settings.assign(KEY_Q, KEY_G)
			and settings.resolve(KEY_Q) == KEY_G
			and settings.resolve(KEY_G) == KEY_Q
		),
		"Rebinding swaps conflicts"
	)
	check(
		(
			settings.assign(KEY_G, KEY_B)
			and settings.resolve(KEY_Q) == KEY_NONE
			and settings.name_for(KEY_G) == "B"
		),
		"Rebinding frees old key"
	)
	check(not settings.assign(KEY_Q, KEY_1), "Keep control groups reserved")
	test_formation()
	test_queued_orders()
	print("Controls test failures ", errors)
	quit(1 if errors else 0)
