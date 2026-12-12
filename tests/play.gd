extends SceneTree
## Run with a graphical display and a disposable user-data directory.
const App = preload("res://game/main.gd")
var app := App.new()
var errors := 0


func _initialize():
	run.call_deferred()


func verify(ok: bool, what: String):
	if not ok:
		errors += 1
		push_error(what)


func click(p: Vector2, button := MOUSE_BUTTON_LEFT):
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = down
		ev.position = p
		app.screen._input(ev)


func key(code: Key):
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.keycode = code
	app.screen._input(ev)


func frame():
	await process_frame
	await RenderingServer.frame_post_draw


func build(row: int, kind: String, p: Vector2):
	var s = app.screen
	var tile := Vector2(1400, 485 + row * 64)
	click(tile)
	verify(s.base.current(0).get("kind", "") == kind, "Queue " + kind)
	for i in 1600:
		s.sim.step()
		if s.base.ready(0) == kind:
			break
	await frame()
	click(tile)
	verify(s.mode == kind, "Ready " + kind)
	click(s.world.project(p))
	verify(s.mode == "" and s.base.has(kind), "Place " + kind)
	await frame()


func run():
	var display := SubViewport.new()
	display.size = Vector2i(1920, 1080)
	display.size_2d_override = Vector2i(1600, 900)
	display.size_2d_override_stretch = true
	display.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(display)
	display.add_child(app)
	app.options.map = 2
	app.options.player = 0
	app.options.enemy = 3
	app.options.level = 1
	app.options.swap = false
	app.screen.intro = 0
	app.screen.queue_redraw()
	await frame()
	verify(app.audio.music.playing and app.audio.track == "cold_iron", "Menu music")
	click(Vector2(154, 576))
	await frame()
	verify(app.screen.page == "setup", "Skirmish setup")
	click(Vector2(1170, 790))
	await frame()
	await frame()
	var s = app.screen
	verify(app.audio.music.playing and app.audio.track == "pressure", "Game music")
	verify(s.first().kind == "mcv", "MCV selected")
	key(KEY_D)
	await frame()
	verify(s.first().kind == "hq", "Deploy")
	await build(0, "power", Vector2(11.5, 45.5))
	await build(1, "barracks", Vector2(10.5, 50.5))
	await build(2, "refinery", Vector2(17, 43.5))
	await build(3, "factory", Vector2(21, 49))
	verify(s.base.earned >= 200, "Automatic mining")
	await build(0, "power", Vector2(21.5, 54.5))
	click(Vector2(1385, 367))
	for i in 10:
		s.sim.step()
	verify(s.base.counts.get("infantry", 0) == 3, "Deploy reserve company")
	key(KEY_R)
	await frame()
	click(Vector2(1396, 551))
	for i in 320:
		s.sim.step()
	await frame()
	verify(s.base.has("scout"), "Completed scout")
	click(Vector2(620, 445), MOUSE_BUTTON_RIGHT)
	verify(s.selected.is_empty(), "Deselect")
	for i in 4:
		click(Vector2(685, 424), MOUSE_BUTTON_WHEEL_UP)
	for i in 25:
		s.world.update_camera(.05)
	verify(s.world.zoom > 1.8, "Zoom at the cursor")
	await frame()
	if "--capture" in OS.get_cmdline_user_args():
		var motion := InputEventMouseMotion.new()
		motion.position = Vector2(1230, 758)
		s._input(motion)
		for i in 220:
			s.sim.step()
		await create_timer(3.3).timeout
		await frame()
		display.get_texture().get_image().save_png("res://build/North-Pass.png")
	key(KEY_ESCAPE)
	await frame()
	var before = s.sim.tick
	await frame()
	verify(before == s.sim.tick and s.paused, "Pause")
	click(Vector2(914, 650))
	await frame()
	click(Vector2(914, 650))
	await frame()
	await frame()
	verify(s.finished and s.sim.winner == 1, "Surrender")
	click(Vector2(790, 586))
	await frame()
	await frame()
	verify(app.screen != s and app.screen.first().kind == "mcv", "Rematch")
	print("Input test failures ", errors)
	app.audio.shutdown()
	await create_timer(.18).timeout
	quit(1 if errors else 0)
