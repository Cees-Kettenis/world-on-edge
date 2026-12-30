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


func click(p: Vector2, button := MOUSE_BUTTON_LEFT, shift := false):
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.shift_pressed = shift
		ev.pressed = down
		ev.position = p
		app.screen._input(ev)


func key(code: Key, down := true):
	var ev := InputEventKey.new()
	ev.pressed = down
	ev.keycode = code
	app.screen._input(ev)


func frame():
	await process_frame
	await RenderingServer.frame_post_draw


func build(row: int, kind: String, p: Vector2, tab := 0):
	var s = app.screen
	var tile := Vector2(1405 + 122 * (row % 2), 468 + 94 * (row / 2))
	click(tile)
	verify(s.base.current(tab).get("kind", "") == kind, "Queue " + kind)
	if kind == "power" and not s.base.has("power"):
		verify(s.opening_hint().is_empty(), "Do not suggest another building while constructing")
		click(tile, MOUSE_BUTTON_RIGHT)
		verify("resume" in s.opening_hint(), "Show how to resume a held building")
		click(tile)
	for i in 1600:
		s.sim.step()
		if s.base.ready(tab) == kind:
			break
	await frame()
	if kind == "power" and not s.base.has("power"):
		verify("place" in s.opening_hint(), "Keep the placement prompt after the radio message")
	click(tile)
	verify(s.mode == kind, "Ready " + kind)
	var expected: int = s.base.projected_power(kind)
	if kind == "power" and not s.base.has("power"):
		verify(s.power_preview(kind) == "100 power spare", "Preview a new generator")
		if "--capture" in OS.get_cmdline_user_args():
			await frame()
			app.get_viewport().get_texture().get_image().save_png("res://build/placement.png")
	click(s.world.project(p))
	verify(s.mode == "" and s.base.has(kind), "Place " + kind)
	verify(s.base.supply - s.base.demand == expected, "Power projection agrees with placement")
	await frame()


func drag(a: Vector2, b: Vector2, button: MouseButton):
	var event := InputEventMouseButton.new()
	event.position = a
	event.button_index = button
	event.pressed = true
	app.screen._input(event)
	var move := InputEventMouseMotion.new()
	move.position = b
	app.screen._input(move)
	event.position = b
	event.pressed = false
	app.screen._input(event)


func test_rally(s):
	var barracks = s.sim.find(0, "barracks")
	click(s.world.project(barracks.pos))
	await frame()
	verify(s.first() == barracks, "Select barracks")
	var flag := Vector2i(13, 56)
	click(s.world.project(Vector2(flag)))
	await frame()
	verify(s.first() == barracks and barracks.rally == flag, "Left click sets rally without losing selection")
	verify(s.hit_test(Vector2(471, 838)) == "clear_rally", "Rally clear control")
	click(s.map_point(Vector2(22, 49)), MOUSE_BUTTON_RIGHT)
	verify(barracks.rally == flag, "Blocked rally preserves original flag")
	s.base.cash += 500
	key(KEY_E)
	await frame()
	click(Vector2(1527, 468))
	for i in 190:
		s.sim.step()
	var engineer = s.sim.find(0, "engineer")
	verify(engineer and engineer.destination == flag, "Train engineer to flag")
	if engineer:
		for i in 125:
			s.sim.step()
		verify(engineer.cell() == flag, "Engineer arrived at rally point")
	await frame()
	click(Vector2(471, 838))
	verify(barracks.rally.x < 0, "Clear rally point")
	click(s.world.project(s.sim.find(0, "factory").pos))
	verify(s.first().kind == "factory", "Friendly building click still changes selection")
	click(s.world.project(Vector2(23, 53)), MOUSE_BUTTON_RIGHT)
	verify(s.first().rally == Vector2i(23, 53), "Right-click factory rally")
	await frame()
	click(Vector2(471, 838))
	click(s.world.project(s.sim.find(0, "hq").pos))
	await frame()


func test_unit_audio(s):
	var mixer = app.audio
	for kind in s.C.SPEED:
		if kind != "mcv":
			verify(mixer.clip("units/" + kind + "_ready").get_length() > .1, "Production voice " + kind)
		for cue in ["select", "move", "guard", "stop", "attack"]:
			var key: String = mixer.response(kind, cue)
			verify(mixer.captions.has(key) and mixer.clip(key).get_length() > .1, "Unit voice " + key)
		if kind in s.C.ITEMS[2]:
			for foot in 4:
				var sound = mixer.clip("motion/%s_%d" % [kind, foot])
				verify(not sound.loop and sound.get_length() > .1, "Footstep " + kind)
		else:
			verify(mixer.clip("motion/" + kind).loop, "Looping engine " + kind)
	for kind in s.C.DAMAGE:
		for suffix in ["", "_2"]:
			var shot = mixer.clip("fire/" + kind + suffix)
			verify(not shot.loop and shot.get_length() > .1, "Firing sound " + kind + suffix)
	var first_voice = mixer.shots[mixer.next_shot]
	mixer.sound("fire/infantry")
	var second_voice = mixer.shots[mixer.next_shot]
	mixer.sound("fire/infantry")
	verify(first_voice.playing and second_voice.playing, "Firing sounds can overlap")
	verify(first_voice.stream != second_voice.stream, "Successive shots use separate takes")
	verify(mixer.response("engineer", "move") != mixer.response("infantry", "move"), "Engineer has own voice")
	var zoom = s.world.zoom
	var walker = s.sim.add("infantry", 0, Vector2i(16, 48))
	s.sim.order(walker, "move", Vector2i(20, 47))
	s.movement.silence()
	s.world.zoom = .82
	s.sim.step()
	s.movement.update(s.world, s.PLAY, [walker.id], mixer, .05)
	verify(s.movement.last_walker == 0, "No footsteps at default zoom")
	s.world.zoom = 2.
	s.sim.step()
	s.movement.update(s.world, s.PLAY, [walker.id], mixer, .05)
	verify(s.movement.last_walker == walker.id, "Footsteps at close zoom")
	var first_step = s.movement.last_step_tick
	var engineer = s.sim.add("engineer", 0, Vector2i(17, 48))
	s.sim.order(engineer, "move", Vector2i(20, 48))
	s.sim.step()
	s.movement.update(s.world, s.PLAY, [engineer.id], mixer, .05)
	verify(s.movement.last_step_tick == first_step, "Switching troop types cannot stack steps")
	s.sim.remove(walker)
	s.sim.remove(engineer)
	s.world.zoom = zoom
	var moving = s.sim.add("armour", 0, Vector2i(16, 48))
	s.sim.order(moving, "move", Vector2i(20, 47))
	s.sim.step()
	await frame()
	verify(s.movement.engines.has("armour") and s.movement.engines.armour.playing, "Vehicle engine starts")
	moving.stop()
	for i in 10:
		s.sim.step()
		s.movement.update(s.world, s.PLAY, s.selected, mixer, .05)
	verify(not s.movement.engines.armour.playing, "Engine fades out on stop")
	var sounds: Array[String] = []
	var log_cue := func(key: String, _position: Vector2, _height: float, _level: float): sounds.append(key)
	var fx = s.world.effects
	fx.combat_sound.connect(log_cue)
	fx.shot(moving, moving.pos + Vector2(5, 0), null)
	verify(sounds == ["fire/armour"], "Firing cue starts with flash")
	fx.update(s.sim.tick + 1.)
	verify(sounds.size() == 1, "No early impact")
	fx.update(s.sim.tick + 3.)
	fx.update(s.sim.tick + 3.5)
	verify(sounds == ["fire/armour", "heavy"], "One impact on tracer arrival")
	fx.combat_sound.disconnect(log_cue)
	s.sim.remove(moving)


func test_routes(s):
	var scout = s.sim.find(0, "scout")
	click(s.world.project(scout.pos, .4))
	await frame()
	verify(s.first() == scout, "Select moving unit")
	var start: Vector2 = s.world.project(scout.pos, .4)
	drag(start - Vector2(50, 35), start + Vector2(50, 35), MOUSE_BUTTON_LEFT)
	verify(scout.id in s.selected, "Box select")
	click(start)
	click(s.world.project(Vector2(24, 46)), MOUSE_BUTTON_RIGHT)
	verify(s.first() == scout and scout.destination == Vector2i(24, 46), "Right click issues move")
	click(Vector2(440, 326))
	verify(not s.first() and scout.destination == Vector2i(24, 46), "Left click clears without moving")
	click(start)
	var before: Vector2 = s.world.ground(Vector2(440, 380))
	drag(Vector2(440, 380), Vector2(495, 407), MOUSE_BUTTON_MIDDLE)
	verify(before.distance_to(s.world.ground(Vector2(495, 407))) < .01, "Pan tracks pointer one to one")
	key(KEY_H)
	drag(s.map_point(Vector2(40, 40)), s.map_point(Vector2(55, 63)), MOUSE_BUTTON_LEFT)
	verify(s.world.focus.distance_to(Vector2(55, 63)) < 1 and s.first() == scout, "Map drag keeps selection")
	click(s.map_point(Vector2(23, 50)), MOUSE_BUTTON_RIGHT)
	verify(scout.destination == Vector2i(23, 50), "Map right click issues move")
	key(KEY_H)
	await frame()
	click(Vector2(463, 851))
	await frame()
	verify(s.routing, "Visible Route button")
	click(s.world.project(Vector2(23, 47)))
	click(s.map_point(Vector2(20, 45)))
	verify(s.points == [Vector2i(23, 47), Vector2i(20, 45)], "Plot field and map points")
	key(KEY_BACKSPACE)
	verify(s.points.size() == 1, "Undo last waypoint")
	click(s.world.project(Vector2(18, 46)))
	key(KEY_ENTER)
	verify(scout.destination == Vector2i(23, 47) and scout.waypoints.size() == 1, "Commit route")
	click(s.world.project(Vector2(15, 47)), MOUSE_BUTTON_RIGHT, true)
	verify(scout.waypoints.size() == 2, "Append with Shift click")
	for i in 100:
		s.sim.step()
	verify(scout.cell() == Vector2i(15, 47), "Follow all route legs")
	key(KEY_Z)
	click(s.world.project(Vector2(18, 49)))
	click(s.world.project(Vector2(19, 53)))
	key(KEY_Z, false)
	verify(not s.routing and scout.waypoints.size() == 1, "Hold Z and release")
	key(KEY_Z)
	key(KEY_Z, false)
	click(s.world.project(Vector2(14, 44)))
	click(Vector2(450, 350), MOUSE_BUTTON_RIGHT)
	verify(not s.routing and s.points.is_empty() and s.first() == scout, "Cancel route without deselecting")
	click(s.map_point(Vector2(45, 70)), MOUSE_BUTTON_LEFT)
	verify(s.world.focus.distance_to(Vector2(45, 70)) < 1., "Navigate before radar")
	key(KEY_H)
	click(Vector2(386, 371))
	await frame()


func test_flight(s):
	# Isolate production and interaction checks from the economic pacing test above.
	s.base.cash = 7000
	s.sim.bots.clear()
	key(KEY_W)
	await frame()
	await build(2, "radar", Vector2(12.5, 54.5), 1)
	await build(3, "airfield", Vector2(17.5, 56), 1)
	verify(s.base.radar_online(), "Radar online in Sites tab")
	s.refresh_contacts(true)
	var own_dots: int = s.ground_dots.visible_instance_count
	var intruder = s.sim.add("infantry", 1, s.base.home + Vector2i(2, 1))
	s.sim.update_vision()
	s.refresh_contacts(false)
	verify(s.ground_dots.visible_instance_count == own_dots, "Offline radar hides enemy troops")
	s.refresh_contacts(true)
	verify(s.ground_dots.visible_instance_count == own_dots + 1, "Powered radar shows visible troops")
	intruder.aboard = 1
	s.refresh_contacts(true)
	verify(s.ground_dots.visible_instance_count == own_dots, "Passengers stay hidden")
	intruder.aboard = 0
	s.sim.remove(intruder)
	var supply: int = s.base.supply
	s.base.supply = s.base.demand + 10
	verify(s.power_preview("modular") == "5 power short   /   Radar offline", "Warn before losing radar")
	verify(s.power_preview("wall").is_empty(), "No warning for passive walls")
	s.base.supply = supply
	key(KEY_Y)
	await frame()
	click(Vector2(1527, 468))
	for i in 404:
		s.sim.step()
	await frame()
	var jet = s.sim.find(0, "jet")
	verify(jet != null, "Build jet in Air tab")
	if not jet:
		return
	click(s.world.project(jet.pos, .1))
	verify(s.first() == jet, "Select parked jet")
	var enemy = s.sim.add("power", 1, Vector2i(23, 45))
	enemy.hp = 50
	s.sim.update_vision()
	click(s.world.project(enemy.pos), MOUSE_BUTTON_RIGHT)
	verify(jet.action == "attack", "Dispatch jet")
	for i in 70:
		s.sim.step()
		if not s.sim.entities.has(enemy.id):
			break
	await frame()
	verify(not s.sim.entities.has(enemy.id) and s.world.effects.shots.size() > 0, "Air impact and effects")
	key(KEY_D)
	verify(jet.action == "return", "Recall jet")
	for i in 190:
		s.sim.step()
	await frame()
	verify(jet.action == "idle" and jet.rounds == 3, "Ready after servicing")


func test_coverage(s):
	var post = s.sim.add("post", 0, Vector2i(18, 49))
	var bunker = s.sim.add("bunker", 0, Vector2i(20, 51))
	s.sim.update_vision()
	click(s.world.project(post.pos))
	s.pointer = Vector2(400, 530)
	await frame()
	verify(s.range_target() == post, "Selected defence keeps its range")
	s.pointer = s.world.project(bunker.pos)
	await frame()
	verify(s.range_target() == bunker, "Hover previews another defence")
	s.mode = "skyguard"
	await frame()
	verify(s.range_target() == null, "Use placement range instead of selection")
	verify(
		s.C.defence_radius("wall") == 0 and s.C.defence_radius("lookout") == s.C.LOOKOUT_SIGHT,
		"Sight and walls"
	)
	for z in [.5, 2.25]:
		s.world.zoom = z
		s.world.orient()
		var radius: float = s.C.RANGE.post
		var accurate := true
		for point in s.world.ground_ring(post.pos, radius):
			if absf(s.world.ground(point).distance_to(post.pos) - radius) > .002:
				accurate = false
		verify(accurate, "Projected ring follows ground distance")


func test_town(s):
	s.mode = ""
	s.world.zoom = 1.25
	s.world.target_zoom = 1.25
	var inn = s.sim.find(-1, "inn")
	var troop = s.sim.add("guard", 0, inn.cell() + Vector2i(0, 4))
	s.sim.update_vision()
	s.center(inn.pos)
	await frame()
	click(s.world.project(troop.pos, .4))
	click(s.world.project(inn.pos))
	verify(troop.action == "garrison", "Classic click sends troops inside")
	for i in 70:
		s.sim.step()
	await frame()
	verify(not s.world.can_see(troop) and inn.side == 0, "Sheltered units leave selection")
	click(s.world.project(inn.pos))
	verify(s.first() == inn, "Select occupied building")
	key(KEY_D)
	await frame()
	verify(s.first() == troop and inn.side == -1 and s.world.can_see(troop), "Evacuate and reselect troops")
	var depot = s.sim.find(-1, "depot")
	if depot:
		var builder = s.sim.add("engineer", 0, depot.bounds.position - Vector2i.ONE)
		s.sim.send_group([builder.id], depot.cell(), "move", depot)
		s.sim.step()
		await frame()
		verify(not s.world.shortcuts.has(depot.bounds.position), "Render rebuilt bridge")
		s.sim.field.demolish(depot.bounds.position)
		depot.side = -1
		s.sim.step()
		await frame()
		verify(s.world.shortcuts.has(depot.bounds.position), "Remove demolished bridge")
	var airport = s.sim.find(-1, "airport")
	airport.side = 0
	airport.captured_tick = s.sim.tick + 1 - s.Match.Settlements.AIRPORT_INTERVAL
	s.center(airport.pos)
	s.sim.step()
	await frame()
	verify(s.world.uses_western_art(0) != s.world.uses_western_art(1), "Distinct faction art")
	s.sim.players[1].nation = s.sim.players[0].nation
	verify(s.world.uses_western_art(0) != s.world.uses_western_art(1), "Distinct mirror art")


func test_large_maps():
	app.switch("setup")
	await frame()
	for index in range(3, app.screen.C.MAPS.size()):
		click(Vector2(678, 225))
		await frame()
		verify(app.options.map == index, "Next map in setup")
		if index == 3:
			click(Vector2(384, 426))
		click(Vector2(1170, 790))
		await frame()
		await frame()
		var s = app.screen
		var size: int = s.C.MAPS[index].size
		if index == 3:
			await test_town(s)
		if index == 6:
			var slip: Vector2i = s.sim.field.shipyards.values()[0]
			var vessel = s.sim.add("carrier", 0, slip)
			s.center(slip)
			s.sim.step()
			await frame()
			verify(s.world.views[vessel.id].mesh == s.world.life.miniature("gunboat"), "Water model")
			var beach = s.sim.field.near(slip)
			s.sim.send_group([vessel.id], beach, "move")
			for i in 60:
				s.sim.step()
			await frame()
			verify(s.world.views[vessel.id].mesh != s.world.life.miniature("gunboat"), "Land model")
		verify(s.radar.get_width() == size and s.base.home.x > 99, "Large map and swapped start")
		var far := Vector2i(size - 12, size - 13)
		var point: Vector2 = s.map_point(Vector2(far))
		verify(s.map_cell(point) == far, "Minimap coordinates near far edge")
		click(point)
		verify(s.world.focus.distance_to(Vector2(far)) < 2., "Minimap camera beyond original bounds")
		app.switch("setup")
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
	click(Vector2(154, 435))
	await frame()
	verify(app.screen.page == "setup", "Skirmish setup")
	var settings := app.options.duplicate()
	click(Vector2(1025, 110))
	await frame()
	await frame()
	var lab = app.screen
	verify(
		lab.trials.size() == 2 and lab.trials[0].swapped != lab.trials[1].swapped, "Swapped simulator games"
	)
	click(Vector2(865, 90))
	await frame()
	verify(
		lab.trials[0].swapped == lab.trials[1].swapped and lab.trials[1].sim.players[0].ability == "",
		"Ability control"
	)
	click(Vector2(1290, 175))
	verify(lab.trials[1].sim.players[1].ability == "", "Switch disabled team")
	click(Vector2(1074, 90))
	for i in 10:
		await frame()
	verify(lab.results.size() == 8 and lab.results[0].ticks > 0, "Open and garrison results")
	click(Vector2(446, 298))
	verify(lab.units[0] == 1 and lab.results.is_empty(), "Changing unit restarts trials")
	key(KEY_ESCAPE)
	await frame()
	await frame()
	verify(app.screen.page == "setup" and app.options == settings, "Simulator leaves preferences intact")
	click(Vector2(1200, 108))
	await frame()
	click(Vector2(1390, 533))
	verify(app.options.crates == 1, "Enable supply crates")
	click(Vector2(1384, 223))
	verify(app.options.crates == 0, "Reset match rules")
	click(Vector2(1200, 108))
	await frame()
	click(Vector2(1170, 790))
	await frame()
	await frame()
	var s = app.screen
	verify(app.audio.music.playing and app.audio.track == "pressure", "Game music")
	verify(s.first().kind == "mcv", "MCV selected")
	verify(s.bindings.classic, "Classic commands by default")
	var chart: Image = s.radar.get_image()
	var land := Color.hex((App.Battle.C.MAPS[2].earth << 8) | 255)
	verify(chart.get_pixelv(s.base.home).to_rgba32() == land.to_rgba32(), "Radar shows visible terrain")
	verify(
		chart.get_pixelv(s.sim.players[1].home).to_rgba32() == land.darkened(.63).to_rgba32(),
		"Radar shades unscouted terrain"
	)
	click(s.world.project(Vector2(22, 49)))
	verify(s.first().destination == Vector2i(22, 49), "Classic left click moves")
	click(Vector2(450, 350), MOUSE_BUTTON_RIGHT)
	verify(not s.first(), "Classic right click deselects")
	verify("Select" in s.opening_hint(), "Explain how to deploy after deselecting")
	s.selected.append(s.sim.find(0, "mcv").id)
	s.bindings.classic = false
	key(KEY_A)
	verify(not s.base.uses and "barracks" in s.banner, "Show ability lock")
	key(KEY_D)
	await frame()
	verify(s.first().kind == "hq", "Deploy")
	var hq = s.first()
	verify(s.world.effects.assemblies.has(hq.id), "HQ starts assembling on deployment")
	for i in 15:
		s.sim.step()
	await frame()
	var progress: float = s.world.views[hq.id].get_instance_shader_parameter("assembly")
	verify(progress > 0. and progress < 1., "Construction advances with match ticks")
	await build(0, "power", Vector2(11.5, 45.5))
	verify(not s.world.effects.assemblies.has(hq.id), "HQ assembly completes")
	await build(1, "barracks", Vector2(10.5, 50.5))
	verify(s.world.effects.assemblies.has(s.sim.find(0, "barracks").id), "Barracks construction")
	await build(2, "refinery", Vector2(17, 43.5))
	await build(3, "factory", Vector2(21, 49))
	verify(s.base.earned >= 200, "Automatic mining")
	await build(0, "power", Vector2(21.5, 54.5))
	verify(s.ability_status() == "", "Show ready ability")
	key(KEY_A)
	click(Vector2(1385, 335))
	verify(s.base.uses == 1 and "Recharging" in s.ability_status(), "Ability hotkey and cooldown")
	for i in 10:
		s.sim.step()
	verify(s.base.counts.get("infantry", 0) == 3, "Deploy reserve company")
	key(KEY_R)
	await frame()
	click(Vector2(1527, 468))
	for i in 320:
		s.sim.step()
	await frame()
	verify(s.base.has("scout"), "Completed scout")
	click(Vector2(386, 371))
	verify(s.selected.is_empty(), "Deselect")
	await test_routes(s)
	await test_flight(s)
	await test_rally(s)
	await test_unit_audio(s)
	for i in 6:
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
	await test_coverage(app.screen)
	var fresh = app.screen
	fresh.sim.add("power", 0, Vector2i(10, 45))
	fresh.sim.add("hangar", 0, Vector2i(10, 52))
	fresh.sim.step()
	fresh.base.strike_wait = 0
	await frame()
	click(Vector2(1410, 353))
	verify(fresh.mode == "strike", "Target national strike")
	click(fresh.world.project(Vector2(fresh.base.home)))
	await frame()
	verify(fresh.sim.strikes.size() == 1, "Launch national strike")
	for i in 124:
		fresh.sim.step()
	await frame()
	await test_town(app.screen)
	await test_large_maps()
	print("Input test failures ", errors)
	app.remove_child(app.screen)
	app.screen.queue_free()
	app.audio.shutdown()
	await create_timer(.5).timeout
	quit(1 if errors else 0)
