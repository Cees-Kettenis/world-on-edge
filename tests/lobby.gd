extends "res://tests/navigation.gd"
## Exercise the actual multi-seat menus, simulation, field and review in a disposable profile.
var display := SubViewport.new()


func capture(tag: String) -> void:
	if "--capture" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
		verify(display.get_texture().get_image().save_png("res://build/lobby-" + tag + ".png") == OK, tag)


func run() -> void:
	display.size = Vector2i(1600, 900)
	display.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(display)
	display.add_child(app)
	app.screen.intro = 0
	await frame()
	capture("home")
	await click("settings")
	await click("song_next")
	verify(app.audio.music.stream == app.audio.clip("riveters"), "Audition a soundtrack")
	await click("sample")
	capture("audio")
	await click("song_prev")
	verify(app.audio.choice == 0, "Restore automatic mix")
	await click("home")
	await click("setup")
	await click("expand")
	verify(app.screen.rows.size() == 5, "Four CPU opponents")
	await click("preset")
	await click("spot:0")
	await click("spot:2")
	await click("color:0")
	await click("more")
	verify(app.screen.rows[0].spawn == 2 and app.screen.rows[0].color == 1, "Keep custom starts and colours")
	await click("less")
	await click("ffa")
	await click("style:2")
	await click("rules")
	await click("day")
	capture("rules")
	await click("rules")
	capture("setup")
	await click("tools")
	verify(app.screen.mode == 5 and app.screen.arena.bots.size() == 5, "Lobby simulation plays every seat")
	await frame()
	capture("sim")
	await click("rotate")
	verify(app.screen.arena.seats[0].spawn == 3, "Simulator rotates only its copy of the starts")
	await click("setup")
	await click("play")
	var s = app.screen
	verify(
		s.sim.players.size() == 5 and s.sim.bots.size() == 4 and s.sim.day_cycle,
		"Five-seat match with lighting"
	)
	await click("deploy")
	verify(s.base.has("hq"), "Deploy HQ")
	verify(s.sim.seats[0].spawn == 2, "Preserve original lobby starts")
	s.world.life.alarm(s.base.home)
	s.world.life.dispatch(s.base.home)
	s.set_process(false)
	for i in 1600:
		s.sim.step()
		if i % 4 == 0:
			s.report.observe(s.sim)
	var home: Vector2i = s.base.home
	for row in [
		["power", 4, 2],
		["airfield", 6, -6],
		["factory", 4, 5],
		["barracks", 0, 5],
		["radar", -4, -3],
		["refinery", -4, 1],
		["skywatch", -8, 4],
		["power", -4, -6],
		["power", -7, -5],
		["power", -10, -5]
	]:
		s.sim.add(row[0], 0, home + Vector2i(row[1], row[2]))
	for i in 12:
		s.sim.add(["armour", "miner", "infantry", "guard"][i % 4], 0, home + Vector2i(-4 + i, -9 + i % 2))
	for i in 60:
		s.sim.step()
	s.center(home)
	s.world.sync(1.)
	s.queue_redraw()
	await frame()
	capture("field")
	for focus in [
		Vector2(home) + Vector2(1, -6),
		Vector2(s.sim.field.towns[0]),
		Vector2(s.sim.field.size * .5, s.sim.field.tracks)
	]:
		if focus.y == s.sim.field.tracks:
			s.sim.tick = 20 * roundi((2 * (s.sim.field.size + 8) - s.sim.field.size * .03 + 4) / 6.2)
		s.sim.vision[0].fill(1)
		s.sim.known[0].fill(1)
		s.world.last_tick = -1
		s.world.zoom = 1.92
		s.center(focus)
		s.world.sync(1.)
		s.queue_redraw()
		await frame()
		capture("close" + str(int(focus.y)))
	for i in range(1, 5):
		s.sim.resolve_teams(i)
	s._process(.05)
	await frame()
	verify(s.finished and s.sim.winner == 0, "Victory")
	await click("report")
	verify(s.report.visible and s.report.frames.size() == 76, "Fifteen seconds of closing action")
	capture("review")
	print("Lobby flow failures ", failures)
	app.audio.shutdown()
	await create_timer(.18).timeout
	quit(1 if failures else 0)
