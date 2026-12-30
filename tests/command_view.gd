extends SceneTree
## Run in a disposable profile. Exercise the planning and replay input paths.
const App = preload("res://game/main.gd")
var app := App.new()
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	app.screen._input(event)


func frame(tag := "") -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	if tag and "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		check(root.get_texture().get_image().save_png("user://" + tag + ".png") == OK, "Capture " + tag)


func run() -> void:
	root.add_child(app)
	app.switch("play")
	var screen = app.screen
	screen.set_process(false)
	screen.bindings.edge = false
	var unit = screen.sim.find(0, "mcv")
	var initial: int = screen.sim.tick
	key(KEY_TAB)
	check(screen.planning, "Begin planning")
	screen.selected = [unit.id]
	var goal: Vector2i = screen.sim.field.near(unit.cell() + Vector2i(8, 0))
	check(screen.send_order(goal, "move", null, false), "Queue move")
	screen._process(.5)
	check(screen.sim.tick == initial and unit.action == "idle", "Plan freezes clock and movement")
	key(KEY_BACKSPACE)
	check(screen.planned.is_empty(), "Undo order")
	screen.send_order(goal, "move", null, false)
	key(KEY_ESCAPE)
	check(not screen.planning and not screen.recording.orders and unit.action == "idle", "Cancel")
	key(KEY_TAB)
	screen.send_order(goal, "move", null, false)
	screen.send_order(goal + Vector2i(2, 3), "move", null, true)
	await frame("planning")
	key(KEY_ENTER)
	check(screen.recording.orders.size() == 2 and unit.waypoints.size() == 1, "Execute route")
	for row in screen.recording.orders:
		check(row[0] == initial, "Orders share one simulation tick")
	var snapshots := {}
	for i in 240:
		screen.sim.step()
		snapshots[screen.sim.tick] = unit.pos
	screen.recording.bookmark(55, Vector2(goal))
	screen.recording.bookmark(209, Vector2(goal + Vector2i(20, 0)))
	check(screen.issue({"op": "surrender"}), "Finish recording")
	screen._process(0.)
	await frame()
	app.switch("replay")
	screen = app.screen
	screen.set_process(false)
	check(screen.replay and screen.replay.battles.size() == 2, "Read battle timeline")
	key(KEY_TAB)
	check(not screen.planning, "No tactical orders in replay")
	key(KEY_F8)
	check(screen.cinematic and screen.PLAY.size.x == 1600., "Full frame")
	key(KEY_BRACKETRIGHT)
	for i in 300:
		if not screen.seeking:
			break
		screen.advance_seek()
	check(screen.sim.tick == 35 and screen.sim.find(0, "mcv").pos == snapshots[35], "First replay cut")
	await frame("cinema")
	key(KEY_F8)
	key(KEY_BRACKETRIGHT)
	key(KEY_ESCAPE)
	check(not screen.seeking and screen.sim.tick == 35, "Seek cancelled without changing state")
	key(KEY_BRACKETRIGHT)
	while screen.seeking:
		screen.advance_seek()
	check(screen.sim.tick == 189 and screen.sim.find(0, "mcv").pos == snapshots[189], "Second replay cut")
	key(KEY_BRACKETLEFT)
	while screen.seeking:
		screen.advance_seek()
	check(screen.sim.tick == 35, "Rewind to earlier contact")
	key(KEY_EQUAL)
	check(screen.speed == 2, "Playback speed")
	await frame("timeline")
	for i in 220:
		if screen.finished:
			break
		screen._process(.05)
	check(screen.finished and not screen.mismatch, "Replay result after seeking")
	app.switch("play")
	screen = app.screen
	screen.set_process(false)
	var sim = screen.sim
	var home: Vector2i = screen.base.home
	var used := {}
	screen.selected.clear()
	for i in 72:
		var cell: Vector2i = sim.field.near(home + Vector2i(i % 12 - 6, i / 12 - 3), used)
		used[cell] = true
		var troop = sim.add(["armour", "guard", "infantry", "scout"][i % 4], 0, cell)
		troop.rank = i % 3
		if i % 2:
			troop.hp *= .6
		if i < 4:
			screen.selected.append(troop.id)
	screen.world.sync(.5)
	var tank = sim.find(0, "armour")
	var enemy = sim.add("armour", 1, home + Vector2i(3, 3))
	tank.hp = 0
	screen.world.effects.shot(enemy, tank.pos, tank)
	sim.remove(tank)
	screen.update_selection()
	sim.tick += 6
	screen.world.sync(.5)
	check(screen.world.effects.shots.size() > 0, "Visible impact")
	check(screen.world.damage.remains.size() == 1, "Destroyed vehicle leaves a wreck")
	await frame("combat")
	check(screen.world.effects.impacts.visible_instance_count > 0, "GPU weapon burst")
	check(screen.marks.multimesh.visible_instance_count >= 71, "Batched ranks and health")
	check(screen.marks.snapshot == screen.world.troops.state.texture, "Markers use the current world")
	check(screen.marks.flagged.size() == 3, "Only surviving selected units have rings")
	screen.selected.clear()
	screen.queue_redraw()
	await frame()
	check(screen.marks.flagged.is_empty(), "Clear rings without a simulation step")
	sim.field.block(Rect2i(tank.cell(), Vector2i.ONE), true)
	screen.world.sync(.5)
	check(screen.world.damage.remains.is_empty(), "New foundations clear old wrecks")
	screen.session = Node.new()
	screen.begin_plan()
	check(not screen.planning, "No tactical pause on LAN")
	screen.session.free()
	screen.session = null
	app.audio.shutdown()
	app.queue_free()
	await frame()
	await create_timer(.25).timeout
	print("Planning, replay, damage and HUD failures ", failures)
	quit(int(failures > 0))
