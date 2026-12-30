extends SceneTree
## Graphical integration test. Use a disposable profile to isolate the settings and last replay.
const App = preload("res://game/main.gd")
var app := App.new()
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func verify(ok: bool, context: String) -> void:
	if not ok:
		failures += 1
		push_error(context)


func frame() -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw


func capture(tag: String) -> void:
	if "--capture" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
		var path := "res://build/flow-" + tag + ".png"
		verify(root.get_texture().get_image().save_png(path) == OK, "Failed to write " + path)


func click(code: String) -> void:
	for pair in app.screen.regions:
		if pair[1] == code:
			var event := InputEventMouseButton.new()
			event.position = pair[0].get_center()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = true
			app.screen._input(event)
			event.pressed = false
			app.screen._input(event)
			await frame()
			return
	verify(false, "Missing control " + code + " in " + app.current)


func run() -> void:
	root.add_child(app)
	app.screen.intro = 0
	await frame()
	capture("home")
	await click("settings")
	await click("controls")
	capture("controls")
	await click("save")
	await click("profiles")
	await click("quick")
	await click("apply")
	verify(App.Profile.label() == "Quick", "Quick preset")
	await click("back")
	await click("video_hud_0")
	await click("home")
	await click("campaign")
	capture("campaign")
	verify(App.Profile.current().is_empty(), "Campaign stock balance")
	await click("launch")
	verify(app.current == "mission_0" and not app.screen.recording, "Launch mission independently")
	capture("mission")
	await click("pause")
	await click("save_exit")
	verify(app.current == "home", "Save and exit mission")
	await click("continue_mission")
	verify(app.current == "mission_0" and app.screen.paused, "Resume mission paused")
	verify(app.screen.operation == app.screen.sim.rules, "Use restored objectives")
	await click("quit")
	await click("quit")
	await click("campaign")
	await click("home")
	verify(App.Profile.label() == "Quick", "Restored profile")
	await click("setup")
	capture("setup")
	await click("tools")
	await click("mode4")
	for i in 12:
		await frame()
	capture("mixed")
	await click("setup")
	for size in 3:
		App.Video.hud = size
		await click("play")
		var s = app.screen
		var point := Vector2i(33, 49)
		verify(s.map_cell(s.map_point(point)) == point, "Radar projection at HUD scale %d" % size)
		await click("deploy")
		await click("job:power")
		verify(s.base.current(0).get("kind", "") == "power", "Production at HUD scale %d" % size)
		await click("pause")
		if size == 0:
			var tick: int = s.sim.tick
			var focus: Vector2 = s.world.focus
			var count: int = s.recording.orders.size()
			capture("save")
			await click("save")
			verify(s.paused and s.save_notice.begins_with("Saved"), "Save without leaving")
			await click("save_exit")
			verify(s.paused and s.confirm == "save_exit", "Confirm before replacing a save")
			await click("save_exit")
			verify(app.current == "home", "Return home without surrender")
			capture("continue")
			await click("continue")
			s = app.screen
			verify(s.paused and s.sim.tick == tick, "Load skirmish paused at exact tick")
			verify(s.world.focus == focus and s.recording.orders.size() == count, "Camera and replay history")
			verify(s.base.current(0).get("kind", "") == "power", "Restored construction")
			verify(App.Profile.label() == "Quick", "Saved profile")
			await click("resume")
			await click("pause")
		await click("quit")
		await click("quit")
		verify(s.finished and s.saved, "Save replay")
		await click("replay")
		s = app.screen
		verify(app.current == "replay" and not s.recording, "Start replay")
		verify(not s.issue({"op": "surrender"}), "Reject new player orders")
		for i in 100:
			if s.finished:
				break
			s._process(.18)
		verify(s.finished and not s.mismatch and s.sim.winner == 1, "Reproduce result")
		await frame()
		capture("replay")
		await click("setup")
	await click("home")
	await click("replay")
	verify(app.current == "replay", "Home replay")
	print("Navigation, profile isolation, HUD and replay failures ", failures)
	app.remove_child(app.screen)
	app.screen.queue_free()
	app.screen = null
	app.audio.shutdown()
	await create_timer(.2).timeout
	quit(int(failures != 0))
