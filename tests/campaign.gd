extends SceneTree
## godot --headless --script tests/campaign.gd
const Story = preload("res://game/campaign/story.gd")
const Objectives = preload("res://game/campaign/objectives.gd")
const Match = preload("res://game/simulation/match.gd")
var sim: Match
var op: Objectives
var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func advance(ticks: int) -> void:
	for i in ticks:
		if sim.winner != -1:
			break
		sim.step()


func start(index: int) -> void:
	var s := Story.settings(index)
	sim = Match.new(s.map, s.player, s.enemy, s.level, s.swap, s)
	op = Objectives.new()
	op.begin(sim, index)
	check(sim.bots.is_empty() and sim.find(1, "hq") != null, "Scripted opponent")
	check(sim.deploy(0), "Deploy")
	advance(1)


func interact(kind: String, target: String) -> void:
	var u = sim.find(0, kind)
	var site = op.sites[target]
	check(u != null, kind + " available")
	if u:
		sim.send_group([u.id], site.cell(), "move", site)


func finish() -> void:
	advance(2300)
	print("Mission %d %s   tick %d   %s   %s" % [op.index + 1, op.route, sim.tick, op.task, op.failure])
	check(sim.winner == 0, "Mission %d incomplete" % (op.index + 1))


func relief() -> void:
	start(0)
	var base = sim.players[0]
	check(base.queue("power"), "Power queue")
	advance(260)
	check(sim.place(0, "power", Vector2i(9, 45)), "Power placement")
	check(base.queue("barracks"), "Barracks queue")
	advance(320)
	check(sim.place(0, "barracks", Vector2i(10, 52)), "Barracks placement")
	check(base.queue("engineer"), "Engineer queue")
	advance(200)
	interact("engineer", "hospital")
	sim.send_group([op.carriers[0].id, op.carriers[1].id], op.sites.hospital.cell(), "move")
	finish()


func customs() -> void:
	start(1)
	interact("infantry", "warehouse")
	interact("engineer", "depot")
	sim.send_group([op.escort.id], op.sites.warehouse.cell(), "move")
	advance(700)
	check(op.stage == 3, "Inspection")
	sim.send_group([op.escort.id], Vector2i(36, 55), "move")
	finish()


func rescue(route: String) -> void:
	start(2)
	interact("engineer", route)
	advance(700)
	sim.send_group([op.escort.id], Vector2i(62, 42), "move")
	advance(800)
	check(op.route == route and op.stage == 2, "Boarding via " + route)
	var exit: Vector2i = Vector2i(36, 42) if route == "depot" else op.sites.airport.cell()
	sim.send_group([op.escort.id], exit, "move")
	finish()


func hold() -> void:
	start(3)
	interact("engineer", "pump")
	for kind in ["infantry", "guard", "pathfinder"]:
		interact(kind, "warehouse")
	finish()
	check(op.waves == 2, "Rail yard pressure")
	start(4)
	var required := ["pump", "substation", "hospital"]
	for u in sim.entities.values():
		if u.side == 0 and u.kind == "engineer":
			var site = op.sites[required.pop_front()]
			sim.send_group([u.id], site.cell(), "move", site)
		elif u.side == 0 and u.mobile:
			sim.send_group([u.id], op.sites.hospital.cell(), "move")
	advance(800)
	finish()
	check(op.waves == 3, "Water district pressure")


func cut_line() -> void:
	start(5)
	interact("engineer", "depot")
	advance(1150)
	check(op.sites.depot.side == -1, "Sabotage the shortcut")
	var squad := []
	for unit in sim.entities.values():
		if unit.side == 0 and unit.mobile and unit.kind != "engineer":
			squad.append(unit.id)
	sim.send_group(squad, op.sites.airport.cell(), "advance")
	interact("engineer", "airport")
	advance(4000)
	check(sim.winner == 0, "Defend the airport")


func losses() -> void:
	start(3)
	interact("engineer", "pump")
	interact("infantry", "warehouse")
	advance(245)
	check(op.held > 0, "Hold starts upon securing both sites")
	sim.unload(op.sites.warehouse)
	advance(1)
	check(op.held == 0, "Leaving the warehouse resets the timer")
	sim.remove(op.sites.warehouse)
	advance(1)
	check(sim.winner == 1, "Warehouse loss")
	start(1)
	sim.remove(op.escort)
	advance(1)
	check(sim.winner == 1 and op.failure != "", "Carrier loss")
	start(2)
	sim.tick = op.end_tick - 1
	advance(1)
	check(sim.winner == 1 and op.failure != "", "Time limit")
	start(0)
	sim.remove(sim.find(1, "hq"))
	advance(1)
	check(sim.winner == -1, "HQ elimination bypass")
	sim.remove(sim.find(0, "hq"))
	advance(1)
	check(sim.winner == 1, "HQ loss")


func progress() -> void:
	var path := "user://campaign-test-%s.cfg" % OS.get_process_id()
	check(Story.completed(path) == 0, "Fresh profile")
	check(Story.record(1, path) != OK, "Locked chapter")
	for i in Story.MISSIONS.size():
		check(Story.record(i, path) == OK, "Unlock chapter")
		check(Story.record(0, path) == OK and Story.completed(path) == i + 1, "Replay preserves progress")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _initialize() -> void:
	relief()
	customs()
	rescue("depot")
	rescue("airport")
	hold()
	cut_line()
	losses()
	progress()
	print("Campaign checks failed: ", failures)
	quit(1 if failures else 0)
