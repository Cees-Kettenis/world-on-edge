extends "res://game/ui/panel.gd"
const Match = preload("res://game/simulation/match.gd")
const E = preload("res://game/simulation/entity.gd")
const Base = preload("res://game/simulation/base.gd")
const Field = preload("res://game/simulation/field.gd")
const World = preload("res://game/world/battlefield.gd")
const PLAY := Rect2(0, 0, 1336, 900)
const RADAR := Rect2(1364, 85, 208, 208)
signal leave(where: String)
var sim: Match
var world := World.new()
var movement := preload("res://game/audio/movement.gd").new()
var base: Base
var options: Dictionary
var selected := []
var groups := {}
var bookmarks := {}
var last_key := 0
var last_time := 0
var points: Array[Vector2i] = []
var routing := false
var z_held := false
var follow := false
var tab := 0
var mode := ""
var hovering: E
var left := false
var dragging := false
var panning := false
var map_drag := false
var scroll_velocity := Vector2.ZERO
var start := Vector2.ZERO
var previous := Vector2.ZERO
var paused := false
var finished := false
var confirm := ""
var elapsed := 0.0
var banner := ""
var banner_until := 0
var last_event := Vector2.ZERO
var marker := Vector2.ZERO
var marker_until := 0
var speed := 1
var radar := ImageTexture.new()
var last_map := -10
var show_stats := false
var hover_since := 0
var last_sfx := {}


func _ready() -> void:
	sim = Match.new(options.map, options.player, options.enemy, options.level, options.swap)
	add_child(movement)
	add_child(world)
	world.setup(sim)
	base = sim.players[0]
	selected = [sim.find(0, "mcv").id]
	last_event = Vector2(base.home)
	sim.message.connect(on_notice)
	world.effects.combat_sound.connect(on_combat_sound)
	mixer.score("pressure")
	mixer.say("start", 3)
	refresh_map()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_MOUSE_EXIT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		pointer = Vector2.ZERO
		clear_drag()
		scroll_velocity = Vector2.ZERO


func on_combat_sound(key: String, pos: Vector2, height: float, level: float) -> void:
	if not PLAY.has_point(world.project(pos, height)):
		return
	if sim.tick - last_sfx.get(key, -10) < 3:
		return
	last_sfx[key] = sim.tick
	mixer.sound(key, level)


func on_notice(sound: String, caption: String, point: Vector2) -> void:
	if point.x >= 0 and caption:
		last_event = point
	if caption:
		flash(caption)
	if sound == "hq":
		mixer.say(sound, 4)
	elif sound in ["cash", "place", "flyby"]:
		mixer.sound(sound, -16 if sound == "cash" else -10)
	else:
		mixer.say(sound, 3 if sound in ["warning", "critical", "low"] else 1)


func flash(caption: String) -> void:
	banner = caption
	banner_until = Time.get_ticks_msec() + 2900


func _process(delta: float) -> void:
	if not paused and not finished:
		elapsed += minf(delta, .2) * speed
		while elapsed >= .05 and sim.winner == -1:
			sim.step()
			elapsed -= .05
		if sim.winner != -1:
			finished = true
		if finished and sim.winner != 2:
			mixer.say("victory" if sim.winner == 0 else "defeat", 5)
		world.sync(clampf(elapsed * 20, 0, 1))
		world.update_camera(delta)
		update_selection()
		move_camera(delta)
		var next_hover := at(pointer) if PLAY.has_point(pointer) else null
		if next_hover != hovering:
			hover_since = Time.get_ticks_msec()
			hovering = next_hover
		if sim.tick - last_map >= 5:
			refresh_map()
	if paused or finished:
		if movement.last_tick >= 0:
			movement.silence()
	else:
		movement.update(world, PLAY, selected, mixer, delta)
	queue_redraw()


func move_camera(delta: float) -> void:
	if not get_window().has_focus() or dragging or panning or map_drag or left:
		scroll_velocity = Vector2.ZERO
		return
	var direction := Vector2(
		int(Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_key_pressed(KEY_LEFT)),
		int(Input.is_key_pressed(KEY_DOWN)) - int(Input.is_key_pressed(KEY_UP))
	)
	# Only the actual window edges scroll. Crossing into the sidebar is safe.
	if pointer != Vector2.ZERO and Rect2(0, 0, 1600, 900).has_point(pointer):
		direction.x += clampf((pointer.x - 1587) / 12., 0., 1.) - clampf((12. - pointer.x) / 12., 0., 1.)
		if pointer.x < PLAY.end.x:
			direction.y += clampf((pointer.y - 887) / 12., 0., 1.) - clampf((12. - pointer.y) / 12., 0., 1.)
	var dt := minf(delta, .05)
	if direction:
		follow = false
		scroll_velocity = scroll_velocity.move_toward(direction.limit_length() * 780., dt * 6000.)
	else:
		scroll_velocity = Vector2.ZERO
	if scroll_velocity:
		world.pan(scroll_velocity * dt)
	elif follow and first():
		center(first().previous.lerp(first().pos, clampf(elapsed * 20., 0., 1.)))


func update_selection() -> void:
	for id in selected.duplicate():
		var u: E = sim.entities.get(id)
		if not u or u.aboard or u.side != 0:
			selected.erase(id)
	if routing and not selected:
		cancel_route()


func first() -> E:
	return sim.entities.get(selected.front()) if selected else null


func reply(order: String) -> void:
	var unit := first()
	if unit and unit.mobile:
		mixer.say(mixer.response(unit.kind, order), 0)


func center(p: Vector2) -> void:
	world.focus = p.clamp(Vector2.ZERO, Vector2.ONE * 99)
	world.orient()


func at(p: Vector2) -> E:
	var ground := world.ground(p)
	var best := INF
	var pick: E
	for u: E in sim.entities.values():
		if not world.can_see(u):
			continue
		if u.mobile:
			var d := world.project(u.pos, u.altitude + (.1 if u.kind in C.FLYERS else .42)).distance_to(p)
			if d < maxf(14, world.zoom * 19) and d < best:
				pick = u
				best = d
		elif best > 100:
			if u.deposit:
				if ground.distance_to(u.pos) < 1.8:
					pick = u
			elif (
				u.bounds.has_point(Vector2i(ground.round()))
				or u.bounds.has_point(Vector2i(world.ground(p + Vector2(0, 22 * world.zoom)).round()))
			):
				pick = u
	return pick


func cancel_route() -> void:
	points.clear()
	routing = false
	z_held = false


func start_route() -> void:
	if first() and first().mobile:
		mode = ""
		routing = true
	else:
		flash("Select a mobile unit first")


func commit_route() -> void:
	if points and selected:
		for i in points.size():
			sim.send_group(selected, points[i], "move", null, i > 0)
		reply("move")
		flash("Route confirmed   /   %d waypoints" % points.size())
	cancel_route()


func plot(p: Vector2i) -> void:
	if not Field.BOUNDS.has_point(p) or not first():
		return
	if not sim.field.is_clear(p) and first().kind not in C.FLYERS:
		p = sim.field.near(p, {}, 2)
		if p.x < 0:
			mixer.say("blocked")
			return
	if points.is_empty() or points.back() != p:
		points.append(p)
		mixer.sound("tap", -13)


func draw_route() -> void:
	var unit := first()
	if not unit or not unit.mobile:
		return
	var path: Array[Vector2i] = []
	if routing:
		path.assign(points)
	elif unit.destination.x >= 0 and unit.action in ["move", "advance", "force", "return"]:
		path.append(unit.destination)
		path.append_array(unit.waypoints)
	var prev := world.project(unit.pos)
	for i in path.size():
		var pos := world.project(Vector2(path[i]))
		draw_dashed_line(prev, pos, Color(GREEN, .9), 2, 8, true, true)
		draw_circle(pos, 12, INK)
		draw_arc(pos, 11, 0, TAU, 24, GREEN, 1.5, true)
		label(str(i + 1), pos.x - 13, pos.y + 6, 17, TEXT, true, 26, HORIZONTAL_ALIGNMENT_CENTER)
		prev = pos
	if routing and PLAY.has_point(pointer):
		draw_dashed_line(prev, pointer, Color(GREEN, .55), 1.5, 7)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		if not event.pressed:
			if event.keycode == KEY_Z and z_held:
				z_held = false
				if routing and points and not paused and not finished:
					commit_route()
			return
		if not paused and not finished:
			if event.keycode == KEY_Z:
				if routing:
					commit_route()
				else:
					start_route()
					z_held = routing
				return
			if routing and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_BACKSPACE, KEY_ESCAPE]:
				match event.keycode:
					KEY_BACKSPACE:
						if points:
							points.pop_back()
					KEY_ESCAPE:
						cancel_route()
					_:
						commit_route()
				return
		if event.keycode == KEY_ESCAPE and not finished:
			paused = not paused
			confirm = ""
			clear_drag()
			return
		if not paused and not finished:
			hotkey(event)
	elif event is InputEventMouseMotion:
		pointer = event.position
		if paused or finished:
			if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
				adjust(pointer)
			return
		if map_drag:
			center(map_cell(pointer))
			return
		if left and pointer.distance_to(start) > 5:
			dragging = true
		if panning:
			world.pan(previous - pointer)
			follow = false
		previous = pointer
	elif event is InputEventMouseButton:
		pointer = event.position
		if event.pressed:
			if adjust(pointer):
				return
			var code := hit_test(pointer)
			if code:
				click_ui(code, event.button_index, event.shift_pressed)
				return
			if paused or finished or not PLAY.has_point(pointer):
				return
			if event.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				start = pointer
				previous = pointer
			match event.button_index:
				MOUSE_BUTTON_WHEEL_UP:
					world.scroll(1.17, pointer)
				MOUSE_BUTTON_WHEEL_DOWN:
					world.scroll(1 / 1.17, pointer)
				MOUSE_BUTTON_LEFT:
					left = true
				MOUSE_BUTTON_MIDDLE:
					world.target_zoom = world.zoom
					panning = true
				MOUSE_BUTTON_RIGHT:
					if routing:
						cancel_route()
					elif mode:
						mode = ""
					else:
						give_order(event)
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			panning = false
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if left and not paused and not finished and PLAY.has_point(pointer) and not hit_test(pointer):
				field_click(event)
			clear_drag()


func clear_drag() -> void:
	map_drag = false
	left = false
	panning = false
	dragging = false


func hotkey(event: InputEventKey) -> void:
	var key := event.keycode
	var double := key == last_key and Time.get_ticks_msec() - last_time < 370
	last_key = key
	last_time = Time.get_ticks_msec()
	if routing and key in [KEY_S, KEY_G, KEY_X, KEY_D, KEY_T, KEY_P, KEY_L, KEY_K]:
		cancel_route()
	if key in [KEY_Q, KEY_W, KEY_E, KEY_R, KEY_Y]:
		tab = [KEY_Q, KEY_W, KEY_E, KEY_R, KEY_Y].find(key)
		mode = ""
	elif key >= KEY_1 and key <= KEY_9:
		if event.ctrl_pressed:
			groups[key] = selected.duplicate()
			flash("Group " + OS.get_keycode_string(key) + " assigned")
		elif groups.has(key):
			cancel_route()
			selected = groups[key].duplicate()
			update_selection()
			if double and selected:
				center(first().pos)
	elif key >= KEY_F1 and key <= KEY_F4:
		if event.ctrl_pressed:
			bookmarks[key] = world.focus
		elif bookmarks.has(key):
			center(bookmarks[key])
	elif key in [KEY_P, KEY_T]:
		var kind := first().kind if first() else ""
		selected.clear()
		for u: E in sim.entities.values():
			if (
				u.side == 0
				and u.mobile
				and not u.aboard
				and (key == KEY_P or (kind == u.kind and (double or PLAY.has_point(world.project(u.pos)))))
			):
				selected.append(u.id)
	else:
		match key:
			KEY_H:
				follow = false
				center(Vector2(base.home))
			KEY_SPACE:
				follow = false
				center(last_event)
			KEY_F:
				follow = not follow
			KEY_K:
				mode = "repair"
			KEY_L:
				mode = "sell"
			KEY_A:
				use_ability()
			KEY_D:
				deploy()
			KEY_F10:
				show_stats = not show_stats
			KEY_G, KEY_S, KEY_X:
				for id in selected:
					var u: E = sim.entities[id]
					if u.mobile:
						if u.kind in C.PLANES:
							if u.action not in ["idle", "service"]:
								Match.Flight.recall(sim, u)
							continue
						u.stop()
						if key == KEY_X:
							sim.order(
								u,
								"move",
								sim.field.near(u.cell() + Vector2i(randi_range(-3, 3), randi_range(-3, 3)))
							)
				reply("move" if key == KEY_X else ("guard" if key == KEY_G else "stop"))


func deploy() -> void:
	if not first():
		return
	if first().kind == "mcv":
		if sim.deploy(0):
			selected = [sim.find(0, "hq").id]
			mode = ""
			tab = 0
		else:
			flash("Move to clear ground before deploying")
	elif first().kind == "jet":
		for id in selected:
			var plane: E = sim.entities.get(id)
			if plane and plane.kind == "jet" and plane.action not in ["idle", "service"]:
				Match.Flight.recall(sim, plane)
	elif first().kind in ["carrier", "transport"]:
		sim.unload(first())


func map_cell(where: Vector2) -> Vector2i:
	return Vector2i((where - RADAR.position) / RADAR.size * Field.SIZE).clamp(
		Vector2i.ZERO, Vector2i.ONE * (Field.SIZE - 1)
	)


func click_ui(code: String, mouse: int, shift := false) -> void:
	var right := mouse == MOUSE_BUTTON_RIGHT
	if code == "map" and mouse in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		var cell := map_cell(pointer)
		if routing:
			if right:
				cancel_route()
			else:
				plot(cell)
		elif not right:
			follow = false
			map_drag = true
			center(cell)
		elif mode:
			mode = ""
		elif first() and first().mobile:
			sim.send_group(selected, cell, "move", null, shift)
			reply("move")
		elif first() and first().kind in ["barracks", "factory", "airfield", "hq"]:
			rally_at(cell)
		return
	if mouse != MOUSE_BUTTON_LEFT and not (right and code.begins_with("job:")):
		return
	mixer.sound("tap", -16)
	if code.begins_with("tab"):
		tab = int(code.right(1))
		mode = ""
	elif code.begins_with("job:"):
		var kind := code.substr(4)
		mode = ""
		if not right and base.ready(tab) == kind and tab < 2:
			cancel_route()
			mode = kind
		elif base.missing(kind) and not right:
			flash("Requires " + base.missing(kind))
		else:
			var response := base.click(kind, right)
			if response:
				mixer.say(response)
	else:
		match code:
			"route":
				if routing:
					commit_route()
				else:
					start_route()
			"clear_rally":
				if first():
					first().rally = Vector2i(-1, -1)
					flash("Rally point cleared")
			"undo":
				if points:
					points.pop_back()
			"repair", "sell":
				cancel_route()
				mode = "" if mode == code else code
			"deploy":
				deploy()
			"ability":
				use_ability()
			"speed":
				speed = 1 if speed == 3 else speed + 1
			"pause", "resume":
				paused = not paused
				confirm = ""
			"quit", "restart":
				if confirm != code:
					confirm = code
				elif code == "quit":
					sim.winner = 1
					paused = false
				else:
					leave.emit("play")
			"play", "setup", "home":
				leave.emit(code)


func ability_status() -> String:
	if not base.has("barracks"):
		return "Build barracks to unlock"
	if base.boost:
		return "Active for %ds" % ceili(base.boost / 20.)
	if base.bonus:
		return "%d bonus loads left" % base.bonus
	if base.cooldown:
		return "Recharging   %ds" % ceili(base.cooldown / 20.)
	if base.ability == "shift" and (not base.has("factory") or not base.current(3) or base.current(3).held):
		return "Start vehicle production"
	if base.ability == "modular" and not base.has("miner"):
		return "Requires an ore miner"
	if base.ability == "service":
		for u: E in sim.entities.values():
			if u.side == 0 and u.kind in C.VEHICLES and u.hp < u.max_hp:
				return ""
		return "Needs a damaged vehicle"
	return ""


func use_ability() -> void:
	var reason := ability_status()
	if reason:
		flash(reason)
		return
	cancel_route()
	mode = ""
	if base.ability == "modular":
		mode = "modular"
		var miner := sim.find(0, "miner")
		if miner:
			follow = false
			center(miner.pos)
	elif not sim.ability(0):
		flash("Clear space at headquarters")


func placing() -> bool:
	return mode == "modular" or C.SIZE.has(mode)


func footprint(point: Vector2) -> Vector2i:
	var kind := "refinery" if mode == "modular" else mode
	return Vector2i((world.ground(point) - (Vector2(C.SIZE[kind]) - Vector2.ONE) * .5).round())


func wall_cells() -> Array[Vector2i]:
	var a := footprint(start)
	var offset := footprint(pointer) - a
	var step := (
		Vector2i(signi(offset.x), 0) if abs(offset.x) > abs(offset.y) else Vector2i(0, signi(offset.y))
	)
	var cells: Array[Vector2i] = []
	for index in range(1 + maxi(absi(offset.x), absi(offset.y))):
		cells.append(a + step * index)
	return cells


func rally_at(cell: Vector2i) -> void:
	if sim.set_rally(first(), cell):
		mixer.say("rally", 0)
		flash(C.NAMES[first().kind] + " rally point set")
	else:
		flash("Choose reachable ground for the rally point")


func field_click(event: InputEventMouseButton) -> void:
	var target := at(pointer)
	if routing:
		plot(Vector2i(world.ground(pointer).round()))
		return
	if placing():
		var modular := mode == "modular"
		var kind := "refinery" if modular else mode
		var tiles: Array = wall_cells() if mode == "wall" and dragging else [footprint(pointer)]
		var extra: int = (tiles.size() - 1) * C.COST[kind]
		if extra > base.cash:
			flash("Need " + str(extra) + " for extra wall segments")
			return
		for cell in tiles:
			if not sim.can_place(0, kind, cell, modular):
				mixer.say("blocked")
				flash("Choose clear ground in build range")
				return
		if sim.place(0, kind, tiles[0], modular):
			for cell in tiles.slice(1):
				sim.add("wall", 0, cell)
			base.cash -= extra
			mode = ""
		return
	if mode in ["sell", "repair"]:
		if target and target.side == 0 and not target.mobile and not target.site:
			if mode == "sell":
				if not sim.sell(0, target):
					flash("Cannot sell headquarters")
				update_selection()
			elif target.hp < target.max_hp:
				target.repairing = not target.repairing
		return
	if dragging:
		if not event.shift_pressed:
			selected.clear()
		var r := Rect2(start, pointer - start).abs()
		for u: E in sim.entities.values():
			if (
				u.mobile
				and u.side == 0
				and not u.aboard
				and not u.id in selected
				and r.has_point(world.project(u.pos, u.altitude + .4))
			):
				selected.append(u.id)
		if selected:
			reply("select")
		return
	if not target and first() and first().kind in C.PRODUCERS and not event.shift_pressed:
		rally_at(Vector2i(world.ground(pointer).round()))
		return
	if not target or target.side != 0:
		if not event.shift_pressed:
			selected.clear()
			follow = false
		return
	if event.shift_pressed and target.mobile and first() and first().mobile:
		if target.id in selected:
			selected.erase(target.id)
		else:
			selected.append(target.id)
	else:
		selected = [target.id]
	if target.mobile and target.id in selected:
		mixer.say(mixer.response(target.kind, "select"), 0)


func give_order(event: InputEventMouseButton) -> void:
	if not first():
		return
	var target := at(pointer)
	var p := target.cell() if target else Vector2i(world.ground(pointer).round())
	var action := "move"
	if event.ctrl_pressed and event.alt_pressed:
		action = "escort"
	elif event.ctrl_pressed and event.shift_pressed:
		action = "advance"
	elif event.ctrl_pressed:
		action = "suppress"
	elif event.alt_pressed:
		action = "force"
	if not Field.BOUNDS.has_point(p):
		return
	if target == first() and selected.size() == 1:
		return
	if first().kind in ["barracks", "factory", "hq", "airfield"]:
		rally_at(p)
		return
	if not first().mobile:
		return
	if action != "suppress" and not target and not sim.field.is_clear(p) and first().kind not in C.FLYERS:
		flash("Route blocked")
		return
	var voice := "attack" if action == "suppress" else "move"
	if target:
		if target.deposit and first().kind == "miner":
			voice = "mine"
		elif target.site and first().kind == "engineer":
			voice = "claim"
		elif target.side == 1 and not target.site:
			voice = "attack"
		p = target.cell()
	sim.send_group(selected, p, action, target, event.shift_pressed and action == "move" and not target)
	reply(voice)
	marker = Vector2(p)
	marker_until = Time.get_ticks_msec() + 550


func refresh_map() -> void:
	last_map = sim.tick
	var img := Image.create_empty(100, 100, false, Image.FORMAT_RGB8)
	var palette := [Color.hex((C.MAPS[options.map][3] << 8) | 255), Color("3e4243"), Color("154567"), DIM]
	for y in 100:
		for x in 100:
			var index := y * 100 + x
			var paint: Color = palette[sim.field.terrain[index]]
			img.set_pixel(
				x, y, paint.darkened(0 if sim.vision[0][index] else (.42 if sim.known[0][index] else .63))
			)
	if radar.get_width():
		radar.update(img)
	else:
		radar = ImageTexture.create_from_image(img)


func diamond(cell: Vector2i, color: Color) -> void:
	var pts := PackedVector2Array()
	for corner in [Vector2(-.5, -.5), Vector2(.5, -.5), Vector2(.5, .5), Vector2(-.5, .5)]:
		pts.append(world.project(Vector2(cell) + corner))
	draw_colored_polygon(pts, Color(color, .38))
	pts.append(pts[0])
	draw_polyline(pts, color, 1.6, true)


func draw_rally(producer: E) -> void:
	var flag := world.project(Vector2(producer.rally))
	var origin := world.project(producer.pos)
	draw_dashed_line(origin, flag, INK, 4, 8, true, true)
	draw_dashed_line(origin, flag, GREEN, 2, 8, true, true)
	draw_set_transform(flag, 0, Vector2(1, .56))
	draw_arc(Vector2.ZERO, 14, 0, TAU, 32, INK, 5, true)
	draw_arc(Vector2.ZERO, 14, 0, TAU, 32, GREEN, 2, true)
	draw_set_transform(Vector2.ZERO)
	var top := flag + Vector2(0, -39)
	draw_line(flag, top, INK, 5, true)
	draw_line(flag, top, TEXT, 2, true)
	var wave := sin((sim.tick + elapsed * 20.) * .22) * 2.
	var cloth := PackedVector2Array([top, top + Vector2(23, wave + 6), top + Vector2(0, 14), top])
	draw_colored_polygon(cloth, GREEN)
	draw_polyline(cloth, INK, 1.8, true)


func draw_rank(u: E, point: Vector2) -> void:
	var top := point - Vector2(0, 31 * world.zoom + 5 * u.rank + 4)
	var color := GOLD if u.rank == C.RANKS.size() - 1 else TEXT
	for i in u.rank:
		var p := top + Vector2(0, i * 5)
		var stripe := PackedVector2Array([p + Vector2(-6, 3), p, p + Vector2(6, 3)])
		draw_polyline(stripe, INK, 5, true)
		draw_polyline(stripe, color, 2.5, true)
	var age := (sim.tick - u.promoted_tick) / float(Match.HZ)
	if u.side == 0 and age < 1.5:
		var fade := clampf((1.5 - age) * 2., 0., 1.)
		var title := "%s  +%d%%" % [C.RANKS[u.rank].name, C.RANKS[u.rank].bonus]
		var y := top.y - 13 - age * 18
		box(top.x - 57, y - 18, 114, 24, Color(INK, .9 * fade))
		label(title, top.x - 57, y, 17, Color(color, fade), true, 114, HORIZONTAL_ALIGNMENT_CENTER)


func draw_field() -> void:
	for u: E in sim.entities.values():
		if not world.can_see(u):
			continue
		var point := world.project(u.pos, u.altitude + .03)
		if not PLAY.grow(120).has_point(point):
			continue
		if u.rank > 0:
			draw_rank(u, point)
		var focus := u.id in selected
		if u.mobile and not focus and u.side >= 0:
			draw_line(point + Vector2(-4, 2), point + Vector2(4, 2), GREEN if u.side == 0 else RED, 2.5)
		if focus or u == hovering:
			var radius := (.53 if u.mobile else u.bounds.size.x * .68) * 34 * world.zoom
			draw_set_transform(point, 0, Vector2(1, .58))
			draw_arc(
				Vector2.ZERO,
				radius,
				0,
				TAU,
				38,
				GREEN if focus else (RED if u.side == 1 else TEXT),
				2.1,
				true
			)
			draw_set_transform(Vector2.ZERO)
		if u.kind == "pump" and u.side == 0:
			var held := sim.tick - u.captured_tick
			if held >= Base.OIL_INTERVAL and held % Base.OIL_INTERVAL < 24:
				var t := (held % Base.OIL_INTERVAL) / 24.
				label(
					"+%d" % Base.OIL_PAYOUT,
					point.x - 16,
					point.y - 69 - t * 23,
					22,
					Color(GOLD, 1. - t * t),
					true
				)
		if u.site or (u.deposit and u == hovering):
			var txt: String = C.NAMES[u.kind] if not u.deposit else str(u.cargo) + " credits"
			surface(Rect2(point.x - 54, point.y - 60, 108, 24), Color(INK, .88), 10)
			label(
				txt,
				point.x - 54,
				point.y - 42,
				17,
				TEXT if u.side < 0 else (GREEN if u.side == 0 else RED),
				true,
				108,
				HORIZONTAL_ALIGNMENT_CENTER
			)
		elif not u.deposit and (focus or u == hovering or u.hp < u.max_hp):
			var y := point.y - (31 if u.mobile else 51) * world.zoom
			box(point.x - 23, y, 46, 6, INK)
			box(point.x - 22, y + 1, 44 * u.hp / u.max_hp, 4, GREEN if u.side == 0 else RED)
			if u.action == "capture" or u.repairing:
				label(
					"+" if u.repairing else str(int(100 * u.timer / 80)) + "%",
					point.x - 17,
					y - 5,
					18,
					GREEN,
					true
				)
	if marker_until > Time.get_ticks_msec():
		draw_arc(
			world.project(marker), 7 + (marker_until - Time.get_ticks_msec()) * .035, 0, TAU, 30, GREEN, 2
		)
	draw_route()
	if first() and first().rally.x >= 0 and not placing():
		draw_rally(first())
	if placing() and PLAY.has_point(pointer):
		var kind := "refinery" if mode == "modular" else mode
		var cells: Array = wall_cells() if mode == "wall" and dragging else [footprint(pointer)]
		var size: Vector2i = C.SIZE[kind]
		for p in cells:
			var valid := sim.can_place(0, kind, p, mode == "modular")
			for x in size.x:
				for y in size.y:
					diamond(p + Vector2i(x, y), GREEN if valid else RED)
		if cells.size() > 1:
			tip = str(cells.size()) + " segments    +" + str((cells.size() - 1) * 50) + " credits"
	elif dragging and left:
		draw_rect(Rect2(start, pointer - start).abs(), Color(GREEN, .15))
		draw_rect(Rect2(start, pointer - start).abs(), GREEN, false, 1.5)
	elif hovering and PLAY.has_point(pointer) and Time.get_ticks_msec() - hover_since > 370:
		tip = C.NAMES[hovering.kind] + "    " + C.TIPS.get(hovering.kind, "")
		if first() and first().kind == "engineer" and hovering.site and hovering.side != 0:
			tip = "Right-click to capture    /    " + tip
		elif hovering.kind == "pump" and hovering.side != 0:
			tip = "Capture with an engineer    /    " + tip
		elif first() and hovering.side == 1 and not hovering.site:
			tip = "Right-click to attack    /    " + tip
	if first():
		var u := first()
		var text: String = (
			C.NAMES[u.kind] if selected.size() == 1 else str(selected.size()) + " units selected"
		)
		var sub: String = C.TIPS.get(u.kind, "")
		if selected.size() > 1:
			sub = "Right-click to order   /   Ctrl + number to save"
		elif u.kind == "engineer":
			sub = "Right-click a public site to capture it"
		elif u.kind == "miner":
			sub = "%s    /    %d credits" % [u.action.capitalize(), u.cargo]
		elif u.kind in C.PRODUCERS:
			sub = "Left-click ground to " + ("move" if u.rally.x >= 0 else "set") + " the rally flag"
		elif u.kind == "jet":
			sub = "%s   /   %d charges   /   D recall" % [u.action.capitalize(), u.rounds]
			if u.action == "service":
				sub = "Servicing   %ds" % ceili(u.timer / 20.)
				if not base.has("airfield"):
					sub = "Build an airfield to resume service"
				elif base.supply < base.demand:
					sub = "Restore power to resume service"
		elif u.kind in ["carrier", "transport"]:
			sub = "%d / 4 aboard    /    D to unload" % u.passengers.size()
		var show_rank := selected.size() == 1 and u.mobile and C.DAMAGE.has(u.kind)
		var card := Rect2(20, 803, 390, 76)
		if show_rank:
			card = card.grow_side(SIDE_TOP, 23)
		surface(card, Color(INK, .96), 14, LINE, true)
		region(card, "selection", "Right-click on the field to give orders" if u.mobile else "")
		portrait(u.kind, Vector2(64, card.get_center().y), 61)
		label(text, 108, card.position.y + 32, 23, TEXT, true)
		if show_rank:
			var rank: Dictionary = C.RANKS[u.rank]
			var status: String = rank.name
			if u.rank > 0:
				status += "   +%d%% damage" % rank.bonus
			label(status, 108, 836, 17, GOLD if u.rank else DIM, true)
			var progress := "%d kills" % u.combat_kills
			if u.rank + 1 < C.RANKS.size():
				var next: Dictionary = C.RANKS[u.rank + 1]
				progress = "%d/%d to %s" % [u.combat_kills, next.kills, next.name]
			label(progress, 108, 836, 16, DIM, false, 279, HORIZONTAL_ALIGNMENT_RIGHT)
		label(sub, 108, 859, 16, DIM)
		if selected.size() == 1:
			box(108, 868, 279 * (u.hp / u.max_hp), 2, GREEN)
		if u.mobile:
			button(
				"route",
				"GO   Enter" if routing else "Z   Route",
				418,
				830,
				116,
				47,
				routing,
				"Choose waypoints on the map or terrain. Enter to send."
			)
			if routing:
				button("undo", "Undo", 542, 830, 80, 47)
		if u.rally.x >= 0:
			button("clear_rally", "Clear rally", 420, 820, 130, 44)
		if u.kind == "mcv":
			button("deploy", "D   Deploy", 542, 830, 115, 47, true)


func map_point(p: Vector2) -> Vector2:
	return RADAR.position + (p.clamp(Vector2.ZERO, Vector2.ONE * 99) + Vector2.ONE * .5) * RADAR.size / 100.


func draw_radar() -> void:
	var active := base.radar_online()
	surface(RADAR.grow(5), BG, 7, LINE)
	draw_texture_rect(radar, RADAR, false)
	if active:
		var scan := fmod((sim.tick + elapsed * 20) / 100., 1.) * RADAR.size.y
		for i in 10:
			var y := RADAR.position.y + fposmod(scan - i * 2, RADAR.size.y)
			box(RADAR.position.x, y, RADAR.size.x, 2, Color(GREEN, .19 - i * .018))
	for u: E in sim.entities.values():
		if (
			u.aboard
			or (u.side != 0 and not u.site and not u.deposit and (not active or not world.can_see(u)))
		):
			continue
		var pos := map_point(u.pos)
		var color := (
			ORANGE
			if u.deposit
			else (
				TEXT if u.side < 0 or (u.site and not world.can_see(u)) else (GREEN if u.side == 0 else RED)
			)
		)
		if u.kind in C.FLYERS:
			draw_colored_polygon(
				PackedVector2Array([pos + Vector2(0, -4), pos + Vector2(4, 3), pos + Vector2(-4, 3)]), color
			)
		elif u.mobile or u.deposit:
			draw_circle(pos, 2.5 if u.mobile else 3.5, color)
		else:
			draw_rect(Rect2(pos - Vector2.ONE * 3, Vector2.ONE * 6), color)
		if u.id in selected:
			draw_arc(pos, 5, 0, TAU, 16, TEXT, 1.1)
	var corners := PackedVector2Array()
	for p in [Vector2.ZERO, Vector2(1336, 0), Vector2(1336, 900), Vector2(0, 900), Vector2.ZERO]:
		corners.append(map_point(world.ground(p)))
	draw_polyline(corners, TEXT, 1.35, true)
	if first() and first().rally.x >= 0:
		var flag := map_point(Vector2(first().rally))
		draw_line(map_point(first().pos), flag, GREEN, 1.5, true)
		draw_circle(flag, 4, INK)
		draw_circle(flag, 2.6, GREEN)
	if first() and first().mobile:
		var prev := map_point(first().pos)
		var route := points.duplicate() if routing else first().waypoints.duplicate()
		if not routing and first().destination.x >= 0:
			route.push_front(first().destination)
		for waypoint in route:
			var to := map_point(Vector2(waypoint))
			draw_line(prev, to, GREEN, 1.4, true)
			draw_circle(to, 2, TEXT)
			prev = to
	var status := (
		"RADAR LIVE"
		if active
		else ("LOW POWER" if base.has("radar") or base.has("ops") else "MAP   /   W  RADAR")
	)
	surface(Rect2(1369, 90, 106 if active else 143, 21), Color(INK, .94), 7)
	draw_circle(Vector2(1379, 100), 3, GREEN if active else DIM)
	label(status, 1388, 106, 15, GREEN if active else DIM, true)
	region(RADAR, "map", "Left-drag to navigate    /    Right-click to move")


func draw_sidebar() -> void:
	surface(Rect2(1337, 10, 253, 880), Color("0b1421f7"), 17, Color("475568"), true)
	var power := GREEN if base.supply >= base.demand else RED
	draw_arc(Vector2(1361, 36), 8, 0, TAU, 24, GOLD, 2, true)
	draw_circle(Vector2(1361, 36), 3, GOLD)
	label(str(base.cash), 1376, 45, 29, TEXT, true)
	label("Oil +%d / 5s" % (base.counts.get("pump", 0) * Base.OIL_PAYOUT), 1354, 66, 16, GOLD)
	var bolt := PackedVector2Array(
		[
			Vector2(1492, 27),
			Vector2(1483, 39),
			Vector2(1489, 39),
			Vector2(1487, 46),
			Vector2(1497, 34),
			Vector2(1491, 34)
		]
	)
	draw_colored_polygon(bolt, power)
	label("%d / %d" % [base.demand, base.supply], 1499, 43, 17, TEXT, true, 77, HORIZONTAL_ALIGNMENT_RIGHT)
	box(1484, 56, 92, 4, LINE)
	box(1484, 56, 92 * minf(1., float(base.demand) / maxi(base.supply, 1)), 4, power)
	region(Rect2(1478, 20, 101, 50), "power_info", "Power used / available")
	region(
		Rect2(1348, 19, 130, 54),
		"cash_info",
		"Capture oil pumps with engineers for 50 credits every 5 seconds each"
	)
	draw_radar()
	draw_ability()
	draw_tabs()
	for i in C.ITEMS[tab].size():
		draw_job(C.ITEMS[tab][i], i)
	box(1354, 795, 218, 1, LINE)
	button("repair", "K   Repair", 1349, 805, 110, 34, mode == "repair")
	button("sell", "L   Sell", 1467, 805, 110, 34, mode == "sell")
	button("pause", "Esc   Pause", 1349, 846, 110, 32)
	button("speed", str(speed) + "x   Speed", 1467, 846, 110, 32)


func draw_ability() -> void:
	var nation: Array = C.NATIONS[base.nation]
	var status := ability_status()
	var ready := status.is_empty()
	var r := Rect2(1349, 307, 229, 79)
	var over := r.has_point(pointer)
	var accent := GREEN if ready else DIM
	surface(r, Color("163d3c") if ready else PANEL, 11, accent if over or ready else LINE)
	label("SPECIAL ABILITY", 1361, 326, 14, accent, true)
	label(nation[2], 1361, 351, 22, TEXT, true)
	label("Click or press A to activate" if ready else status, 1361, 373, 16, accent)
	surface(Rect2(1537, 320, 29, 29), accent if ready else BG, 7, accent)
	label("A", 1537, 341, 19, INK if ready else accent, true, 29, HORIZONTAL_ALIGNMENT_CENTER)
	if base.cooldown:
		box(1361, 381, 204 * (1. - base.cooldown / (120. * Match.HZ)), 2, GREEN)
	region(r, "ability", nation[3])


func draw_tabs() -> void:
	for i in C.TABS.size():
		var x := 1346 + i * 47
		var r := Rect2(x, 395, 46, 48)
		var active := i == tab
		var ink := GREEN if active else (TEXT if r.has_point(pointer) else DIM)
		if active or r.has_point(pointer):
			surface(r, Color("183439") if active else PANEL, 8)
		label(C.TABS[i].left(1), x, 413, 15, ink, true, 46, HORIZONTAL_ALIGNMENT_CENTER)
		label(C.TABS[i].substr(2), x, 434, 17, ink, true, 46, HORIZONTAL_ALIGNMENT_CENTER)
		if active:
			box(x + 10, 443, 26, 2, GREEN)
		if base.current(i):
			draw_circle(Vector2(x + 36, 408), 3, GREEN if base.ready(i) else GOLD)
		region(r, "tab" + str(i))


func portrait(kind: String, centre: Vector2, span: float, locked := false) -> void:
	var western := world.uses_western_art(0)
	var clip := world.art.bounds(kind, western)
	var source := Rect2(clip[0], clip[1], clip[2] - clip[0], clip[3] - clip[1])
	var fitted := source.size * (span / maxf(source.size.x, source.size.y))
	draw_texture_rect_region(
		world.art.sheet(kind, western),
		Rect2(centre - fitted * .5, fitted),
		source,
		Color(.64, .7, .76) if locked else Color.WHITE
	)


func draw_job(kind: String, index: int) -> void:
	var r := Rect2(1346, 451 + index * 49, 235, 48)
	var y := r.position.y
	var missing := base.missing(kind)
	var job := base.current(tab)
	var active: bool = job and job.kind == kind
	var count := 0
	for q in base.queues[tab]:
		if q.kind == kind:
			count += 1
	if active or r.has_point(pointer):
		surface(r, Color("1a353d") if active else PANEL, 8)
	elif index:
		box(1356, y, 214, 1, Color("253447"))
	var hint: String = C.TIPS.get(kind, "")
	var sub := str(C.SECONDS[kind]) + " sec"
	if active:
		var fill: float = float(job.progress) / job.total
		box(1397, y + 45, 172 * fill, 2, GREEN)
		sub = (
			"Held"
			if job.held
			else ("Ready to place" if fill == 1 and tab < 2 else str(int(100 * fill)) + "%")
		)
		hint = "Right-click to hold or cancel"
	if missing:
		sub = "Needs " + missing
	elif tab == 4 and base.demand > base.supply:
		sub = "Restore power"
	if count > 1:
		sub += "   x" + str(count)
	portrait(kind, Vector2(1371, y + 24), 39, not missing.is_empty())
	label(C.NAMES[kind], 1397, y + 21, 17, DIM if missing else TEXT, true)
	label(sub, 1397, y + 39, 15, GREEN if active else DIM)
	label(
		str(C.COST[kind]),
		1531,
		y + 22,
		17,
		GOLD if not missing else DIM,
		true,
		40,
		HORIZONTAL_ALIGNMENT_RIGHT
	)
	region(r, "job:" + kind, hint)


func draw_dialog() -> void:
	draw_rect(Rect2(0, 0, 1600, 900), Color("040c12b8"))
	regions.clear()
	surface(Rect2(492, 171, 616, 558), INK, 18, LINE, true)
	var title := "PAUSED"
	if finished:
		title = ["VICTORY", "DEFEAT", "DRAW"][sim.winner]
	label(title, 536, 261, 66, TEXT, true)
	label(C.MAPS[options.map][0] + "    /    " + clock_text(), 540, 302, 23, DIM)
	if finished:
		for side in 2:
			var b := sim.players[side]
			var y := 374 + side * 104
			label(
				C.NATIONS[b.nation][0] + ("   /   AI" if side else "   /   YOU"),
				540,
				y,
				25,
				RED if side else GREEN,
				true
			)
			label(
				(
					"%d mined   %d oil   %d captures   %d destroyed"
					% [b.earned, b.oil_income, b.captured, b.kills]
				),
				540,
				y + 35,
				22
			)
		button("play", "REMATCH", 540, 560, 520, 56, true)
		button("setup", "CHANGE SETUP", 540, 632, 250, 50)
		button("home", "MENU", 810, 632, 250, 50)
	else:
		sliders(540, 348, 520)
		label(
			"A   Special ability     /     D   Deploy     /     S   Stop     /     H   Home",
			540,
			522,
			19,
			DIM
		)
		button("resume", "RESUME", 540, 560, 520, 56, true)
		button("restart", "CONFIRM RESTART" if confirm == "restart" else "RESTART", 540, 632, 250, 50)
		button("quit", "CONFIRM" if confirm == "quit" else "SURRENDER", 810, 632, 250, 50)


func clock_text() -> String:
	return "%02d:%02d" % [sim.tick / 1200, (sim.tick / 20) % 60]


func _draw() -> void:
	regions.clear()
	tip = ""
	draw_field()
	draw_sidebar()
	surface(Rect2(20, 20, 251, 43), Color(INK, .93), 14, LINE, true)
	draw_circle(Vector2(39, 41), 4, GREEN)
	label(C.MAPS[options.map][0].to_upper(), 53, 49, 21, TEXT, true)
	label(clock_text(), 205, 48, 20, DIM)
	if show_stats:
		box(20, 72, 316, 38, INK)
		label(
			"%d FPS   /   %d entities" % [Engine.get_frames_per_second(), sim.entities.size()],
			36,
			98,
			22,
			GREEN
		)
	var info := ""
	if routing:
		info = "Plot route   /   Click to add   /   Enter to send   /   Right click to cancel"
	elif mode == "modular":
		info = "Place the free refinery within four cells of a miner"
	elif mode:
		info = (
			("Place " + C.NAMES.get(mode, "") if placing() else mode.capitalize())
			+ "    /    Right click to cancel"
		)
	elif Time.get_ticks_msec() < banner_until:
		info = banner
	elif base.has("mcv"):
		info = "Deploy your construction vehicle   [D]"
	elif not base.has("power"):
		info = "Build and place a power plant   [Q]"
	elif not base.has("refinery"):
		info = "Build an ore refinery to start mining"
	elif not base.has("barracks"):
		info = "Build barracks to train troops"
	if info:
		var width := FONT.get_string_size(info, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 40
		surface(Rect2(772 - width * .5, 21, width, 44), Color(INK, .93), 14, LINE, true)
		label(info, 772 - width * .5, 51, 22, TEXT, false, width, HORIZONTAL_ALIGNMENT_CENTER)
	if mixer.subtitle and not paused and not finished:
		var width := FONT.get_string_size(mixer.subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 36
		surface(Rect2(912 - width * .5, 832, width, 40), Color(INK, .9), 14)
		label(mixer.subtitle, 912 - width * .5, 859, 21, TEXT, false, width, HORIZONTAL_ALIGNMENT_CENTER)
	if tip and not dragging and not paused and not finished:
		var width := FONT.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 30
		var x := clampf(pointer.x + 15, 5, 1292 - width)
		var y := clampf(pointer.y + 25, 5, 853)
		surface(Rect2(x, y, width, 36), INK, 9, LINE, true)
		label(tip, x + 15, y + 25, 19, TEXT)
	if paused or finished:
		draw_dialog()
