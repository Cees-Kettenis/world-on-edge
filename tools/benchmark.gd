extends SceneTree
## Exercise the real renderer, HUD and both pilots after an automated opening.
## Run in a disposable profile. Enable --capture after -- for full-resolution images.
const App = preload("res://game/main.gd")
const Match = preload("res://game/simulation/match.gd")
var app: App
var display: SubViewport
var simulation_only := "--simulation" in OS.get_cmdline_user_args()
var sustained := simulation_only or "--sustained" in OS.get_cmdline_user_args()
var fixed_ticks := sustained and "--fixed-ticks" in OS.get_cmdline_user_args()
var timings := "--timings" in OS.get_cmdline_user_args()
var origin := Vector2i.ZERO
var replacements := 0
var hits := 0
var next_wave := Match.HZ
var forces := [[], []]
var battle := sustained or "--battle" in OS.get_cmdline_user_args()
var stress := battle or "--stress" in OS.get_cmdline_user_args()


func _initialize() -> void:
	run.call_deferred()


func measure(screen, zoom: float, tag: String) -> void:
	screen.world.zoom = zoom
	screen.world.target_zoom = zoom
	var home := Vector2(origin - Vector2i(3, -1)) if sustained else Vector2(screen.base.home)
	screen.center(home + Vector2(3, -1))
	# Every build starts combat with both armies intact, even if warm-up takes longer.
	if battle:
		screen.set_process(false)
		screen.world.sync(1.)
		screen.refresh_map()
		screen.queue_redraw()
	var viewport := display.get_viewport_rid()
	if timings:
		RenderingServer.viewport_set_measure_render_time(viewport, true)
	for i in 45:
		await RenderingServer.frame_post_draw
	if battle:
		screen.set_process(true)
	if "--capture" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
		display.get_texture().get_image().save_png("res://build/%s.png" % tag)
	var samples := PackedInt64Array()
	var ticks := PackedInt32Array()
	var gpu := PackedFloat32Array()
	var start := Time.get_ticks_usec()
	var last := start
	var duration := 3000000 if stress else 5000000
	if sustained:
		duration = 30000000
	# Fixed work makes before/after comparisons possible on a busy desktop.
	# Keep the normal game clock and use actual wall time for FPS in either mode.
	while (screen.sim.tick < Match.HZ * 30 if fixed_ticks else last - start < duration):
		if fixed_ticks and (screen.sim.winner != -1 or last - start > duration * 3):
			push_error("The benchmark could not complete 600 simulation ticks")
			break
		if sustained and screen.sim.tick >= next_wave:
			resupply(screen.sim)
			next_wave += Match.HZ
		var phase := (last - start) * TAU / duration
		screen.center(home + Vector2(3, -1) + Vector2.from_angle(phase) * 3.)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples.append(now - last)
		if timings:
			ticks.append(screen.sim.tick)
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
		last = now
	if timings:
		RenderingServer.viewport_set_measure_render_time(viewport, false)
		save_timings(tag, samples, ticks, gpu)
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


# Keep file I/O outside the measurement loop. GPU timestamps can trail the
# CPU by several frames, so use the whole sample for GPU percentiles.
func save_timings(tag: String, samples: PackedInt64Array, ticks: PackedInt32Array, gpu: PackedFloat32Array) -> void:
	var path := "user://%s-timings.csv" % tag
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		push_error("Cannot write benchmark timing data to " + path)
		return
	file.store_line("frame_us,tick,viewport_gpu_ms")
	var within := 0
	for i in samples.size():
		within += int(samples[i] * 60 <= 1000000)
		file.store_line("%d,%d,%.4f" % [samples[i], ticks[i], gpu[i]])
	file.close()
	gpu.sort()
	print("GPU p95 %.3f ms    frames within 60 FPS budget %.1f%%    %s" % [
			gpu[int(gpu.size() * .95)], 100. * within / samples.size(), ProjectSettings.globalize_path(path)
	])


func run() -> void:
	if simulation_only:
		measure_simulation()
		return
	if DisplayServer.get_name() == "headless":
		push_error("The renderer benchmark needs a graphical display.")
		quit(1)
		return
	app = App.new()
	display = SubViewport.new()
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
		config.seed = 8959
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
		if battle:
			await engagement(screen)
		else:
			await formations(screen)
		# measure() resumes inside frame_post_draw. Leave the render
		# callback before removing the viewport's scene and GPU resources.
		screen.set_process(false)
		await process_frame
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
	screen.set_process(false)
	await process_frame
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


# Unlike the formation test, this starts two opposing forces in weapons range.
# Let losses stand and report the survivors alongside the measured frame times.
func deploy_armies(sim: Match) -> Array:
	sim.bots.clear()
	sim.deploy(0)
	sim.deploy(1)
	origin = sim.players[0].home + Vector2i(3, -1)
	if sustained:
		origin = sim.field.near(Vector2i.ONE * (sim.field.size / 2), {}, 24)
		sim.add_bots(0)
		for bot in sim.bots:
			bot.push = 5 * Match.HZ
		sim.engagement.connect(count_hit)
	var occupied := {}
	var units := []
	for side in 2:
		var dir := 1 if side == 0 else -1
		for i in 500:
			var point := origin + Vector2i(-dir * (2 + i / 25), i % 25 - 12)
			var cell := sim.field.near(point, occupied, 48)
			if cell.x < 0:
				push_error("Unable to place the full army")
				return []
			occupied[cell] = true
			var u := sim.add(["armour", "infantry", "guard", "scout"][i % 4], side, cell)
			units.append(u)
			forces[side].append(u.id)
			var end := sim.field.near(origin + Vector2i(14 * dir, i % 25 - 12), {}, 24)
			sim.order(u, "advance", end)
	sim.update_vision()
	return units


func report_engagement(sim: Match) -> bool:
	sim.engagement.disconnect(count_hit)
	var alive := 0
	for ids in forces:
		for id in ids:
			alive += int(sim.entities.has(id))
	print("AI commanders ", sim.bots.size(), "    hits ", hits, "    replacements ", replacements,
		"    active troops ", alive, "    ticks ", sim.tick)
	if not hits or not replacements or sim.winner != -1:
		push_error("Sustained engagement ended early or never engaged")
		return false
	return true


# Same orders, bots and reinforcement schedule as the rendered battle.
# Measure Match.step in isolation. Roster replacement is benchmark setup.
func measure_simulation() -> void:
	App.Profile.reset()
	var sim := Match.new(5, 0, 3, 1, false, {"seed": 8959})
	if deploy_armies(sim).size() != 1000:
		quit(1)
		return
	var samples := PackedInt64Array()
	for i in Match.HZ * 30:
		if sim.tick >= next_wave:
			resupply(sim)
			next_wave += Match.HZ
		var start := Time.get_ticks_usec()
		sim.step()
		samples.append(Time.get_ticks_usec() - start)
		if sim.winner != -1:
			break
	if timings:
		var file := FileAccess.open("user://simulation-timings.csv", FileAccess.WRITE)
		if not file:
			push_error("Cannot write simulation timings")
			quit(1)
			return
		file.store_line("tick,step_us")
		for i in samples.size():
			file.store_line("%d,%d" % [i + 1, samples[i]])
		file.close()
	samples.sort()
	var total := 0
	for sample in samples:
		total += sample
	print("Simulation    native ", sim.kernel.native != null, "    mean %.2f ms    p95 %.2f ms    p99 %.2f ms" % [
		total * .001 / samples.size(), samples[int(samples.size() * .95)] * .001,
		samples[int(samples.size() * .99)] * .001])
	quit(int(not report_engagement(sim) or sim.tick != Match.HZ * 30))


func engagement(screen) -> void:
	var sim: Match = screen.sim
	var units := deploy_armies(sim)
	if units.is_empty():
		return
	await measure(screen, .82, "iron-sustained" if sustained else "iron-500-vs-500")
	if sustained:
		report_engagement(sim)
		return
	var survivors := 0
	for u in units:
		if sim.entities.has(u.id):
			survivors += 1
	print("Survivors ", survivors, " of 1000 at tick ", sim.tick)


func count_hit(_source, _point, _victim) -> void:
	hits += 1


# Replace dead troops once per simulated second. Count live roster entries,
# separately from the economy, buildings and anything the AI trains itself.
func resupply(sim: Match) -> void:
	var occupied := {}
	for u in sim.entities.values():
		occupied[u.cell()] = true
	for side in 2:
		var dir := 1 if side == 0 else -1
		for i in forces[side].size():
			if sim.entities.has(forces[side][i]):
				continue
			var lane: int = i % 25 - 12
			var cell := sim.field.near(origin + Vector2i(-dir * 16, lane), occupied, 40)
			var goal := sim.field.near(origin + Vector2i(dir * 14, lane), {}, 24)
			if cell.x < 0 or goal.x < 0:
				continue
			occupied[cell] = true
			var u := sim.add(["armour", "infantry", "guard", "scout"][i % 4], side, cell)
			forces[side][i] = u.id
			sim.order(u, "advance", goal)
			replacements += 1
