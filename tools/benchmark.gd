extends SceneTree
## Exercise the real renderer, HUD and both pilots after an automated opening.
## Run in a disposable profile. Enable --capture after -- for full-resolution images.
const App = preload("res://game/main.gd")
const Match = preload("res://game/simulation/match.gd")
var app := App.new()
var display := SubViewport.new()
var stress := "--stress" in OS.get_cmdline_user_args()


func _initialize() -> void:
	run.call_deferred()


func measure(screen, zoom: float, tag: String) -> void:
	screen.world.zoom = zoom
	screen.world.target_zoom = zoom
	var home := Vector2(screen.base.home)
	screen.center(home + Vector2(3, -1))
	for i in 45:
		await RenderingServer.frame_post_draw
	if "--capture" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
		display.get_texture().get_image().save_png("res://build/%s.png" % tag)
	var samples := PackedInt64Array()
	var start := Time.get_ticks_usec()
	var last := start
	var duration := 3000000 if stress else 5000000
	while last - start < duration:
		var phase := (last - start) * TAU / duration
		screen.center(home + Vector2(3, -1) + Vector2.from_angle(phase) * 3.)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples.append(now - last)
		last = now
	samples.sort()
	var fps := samples.size() * 1000000. / (last - start)
	print(
		(
			"%s    %.1f FPS    p95 %.2f ms    p99 %.2f ms    %d entities"
			% [
				tag,
				fps,
				samples[int(samples.size() * .95)] * .001,
				samples[int(samples.size() * .99)] * .001,
				screen.sim.entities.size()
			]
		)
	)


func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("The renderer benchmark needs a graphical display.")
		quit(1)
		return
	display.size = Vector2i(1920, 1080)
	display.size_2d_override = Vector2i(1600, 900)
	display.size_2d_override_stretch = true
	display.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(display)
	display.add_child(app)
	var config := app.options.duplicate()
	config.merge(preload("res://game/simulation/skirmish_rules.gd").defaults(), true)
	config.merge({"map": 2, "swap": false, "level": 1, "player": 0, "enemy": 3, "personality": 0}, true)
	config.seats = []
	if stress:
		config.map = 5
	App.Profile.reset()
	var screen := App.Battle.new()
	screen.options = config
	screen.mixer = app.audio
	app.screen.queue_free()
	app.screen = screen
	app.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.set_process_input(false)
	screen.bindings.edge = false
	print(RenderingServer.get_video_adapter_name(), "    ", display.size, "    ", screen.world.quality)
	if stress:
		await formations(screen)
		app.shutdown()
		return
	screen.sim.bots.append(Match.Bot.new(0, 1))
	for i in 300:
		for j in Match.HZ:
			screen.sim.step()
		if i % 10 == 0:
			await process_frame
	screen.selected.clear()
	for u in screen.sim.entities.values():
		if u.side == 0 and u.mobile and not u.aboard and u.kind != "miner" and screen.selected.size() < 6:
			screen.selected.append(u.id)
	screen.tab = 2
	await measure(screen, .82, "north-pass-normal")
	await measure(screen, 1.85, "north-pass-close")
	app.shutdown()


func formations(screen):
	var sim: Match = screen.sim
	sim.bots.clear()
	sim.deploy(0)
	sim.deploy(1)
	var origin: Vector2i = screen.base.home
	# Moving columns cross the camera in an otherwise peaceful skirmish.
	# The rest of the formation keeps navigating outside the viewport.
	var units := []
	for count in [250, 500, 1000]:
		while units.size() < count:
			var i := units.size()
			var p := origin + Vector2i((i % 36) - 18, (i / 36) - 14)
			if not sim.field.is_clear(p):
				p = sim.field.near(p)
			var unit = sim.add(["armour", "infantry", "guard", "infantry", "scout", "engineer"][i % 6], 0, p)
			units.append(unit)
		for pair in [[.6, "wide"], [.82, "normal"], [1.85, "close"]]:
			for unit in units:
				var dir := 1 if unit.pos.x <= origin.x else -1
				sim.order(unit, "move", origin + Vector2i(dir * 18, roundi(unit.pos.y) - origin.y))
			await measure(screen, pair[0], "iron-%d-%s" % [count, pair[1]])
