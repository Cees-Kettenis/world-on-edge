extends "res://game/ui/panel.gd"
const Match = preload("res://game/simulation/match.gd")
const E = preload("res://game/simulation/entity.gd")
const Base = preload("res://game/simulation/base.gd")
const Field = preload("res://game/simulation/field.gd")
const World = preload("res://game/world/battlefield.gd")
const PLAY := Rect2(0, 0, 1300, 900)
const RADAR := Rect2(1341, 105, 218, 218)
signal leave(where: String)
var sim: Match
var world := World.new()
var base: Base
var options: Dictionary
var selected := []
var groups := {}
var bookmarks := {}
var last_key := 0
var last_time := 0
var points := []
var follow := false
var tab := 0
var mode := ""
var hovering: E
var left := false
var dragging := false
var panning := false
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
var last_sfx := -1


func _ready() -> void:
	sim = Match.new(options.map, options.player, options.enemy, options.level, options.swap)
	add_child(world)
	world.setup(sim)
	base = sim.players[0]
	selected = [sim.find(0, "mcv").id]
	last_event = Vector2(base.home)
	sim.message.connect(on_notice)
	sim.hit.connect(on_hit)
	mixer.score("pressure")
	mixer.say("start", 3)
	refresh_map()


func on_hit(_a: Vector2, b: Vector2, death: bool) -> void:
	if PLAY.has_point(world.project(b)) and last_sfx != sim.tick:
		last_sfx = sim.tick
		mixer.sound("impact" if death else "hit", -6 if death else -16)


func on_notice(sound: String, caption: String, point: Vector2) -> void:
	if point.x >= 0 and caption:
		last_event = point
	if caption:
		flash(caption)
	if sound == "hq":
		mixer.say(sound, 4)
	elif sound in ["cash", "place"]:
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
		if follow and selected:
			center(first().pos)
		if (
			not dragging
			and not panning
			and PLAY.has_point(pointer)
			and pointer != Vector2.ZERO
			and get_window().has_focus()
		):
			var edge := Vector2(
				int(pointer.x > 1296) - int(pointer.x < 4), int(pointer.y > 896) - int(pointer.y < 4)
			)
			if edge:
				world.pan(edge * delta * 800)
				follow = false
		var next_hover := at(pointer) if PLAY.has_point(pointer) else null
		if next_hover != hovering:
			hover_since = Time.get_ticks_msec()
			hovering = next_hover
		if sim.tick - last_map >= 5:
			refresh_map()
	queue_redraw()


func update_selection() -> void:
	for id in selected.duplicate():
		var u: E = sim.entities.get(id)
		if not u or u.aboard or u.side != 0:
			selected.erase(id)


func first() -> E:
	return sim.entities.get(selected.front()) if selected else null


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
			var d := world.project(u.pos, 1.72 if u.kind == "drone" else .42).distance_to(p)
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


func _input(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		if not event.pressed:
			if event.keycode == KEY_Z and not paused and points:
				sim.send_group(selected, points[0], "move")
				for p in points.slice(1):
					sim.send_group(selected, p, "move", null, true)
				points.clear()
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
		if (left or panning) and pointer.distance_to(start) > 5:
			dragging = true
		if panning and dragging:
			world.pan((previous - pointer) * 1.25)
			follow = false
		previous = pointer
	elif event is InputEventMouseButton:
		pointer = event.position
		if event.pressed:
			if adjust(pointer):
				return
			var code := hit_test(pointer)
			if code:
				click_ui(code, event.button_index)
				return
			if paused or finished or not PLAY.has_point(pointer):
				return
			start = pointer
			previous = pointer
			match event.button_index:
				MOUSE_BUTTON_WHEEL_UP:
					world.scroll(1.17, pointer)
				MOUSE_BUTTON_WHEEL_DOWN:
					world.scroll(1 / 1.17, pointer)
				MOUSE_BUTTON_LEFT:
					left = true
				MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
					panning = true
		elif event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			if not paused and not finished and PLAY.has_point(pointer):
				if panning and not dragging and event.button_index == MOUSE_BUTTON_RIGHT:
					if mode:
						mode = ""
					else:
						selected.clear()
						points.clear()
						follow = false
				elif left and event.button_index == MOUSE_BUTTON_LEFT:
					field_click(event)
			clear_drag()


func clear_drag() -> void:
	left = false
	panning = false
	dragging = false


func hotkey(event: InputEventKey) -> void:
	var key := event.keycode
	var double := key == last_key and Time.get_ticks_msec() - last_time < 370
	last_key = key
	last_time = Time.get_ticks_msec()
	if key in [KEY_Q, KEY_W, KEY_E, KEY_R]:
		tab = [KEY_Q, KEY_W, KEY_E, KEY_R].find(key)
		mode = ""
	elif key >= KEY_1 and key <= KEY_9:
		if event.ctrl_pressed:
			groups[key] = selected.duplicate()
			flash("Group " + OS.get_keycode_string(key) + " assigned")
		elif groups.has(key):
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
			KEY_D:
				deploy()
			KEY_F10:
				show_stats = not show_stats
			KEY_G, KEY_S, KEY_X:
				for id in selected:
					var u: E = sim.entities[id]
					if u.mobile:
						u.stop()
						if key == KEY_X:
							sim.order(
								u,
								"move",
								sim.field.near(u.cell() + Vector2i(randi_range(-3, 3), randi_range(-3, 3)))
							)
				mixer.say("guard" if key == KEY_G else "stop", 0)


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
	elif first().kind == "carrier":
		sim.unload(first())


func click_ui(code: String, mouse: int) -> void:
	var right := mouse == MOUSE_BUTTON_RIGHT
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
			mode = kind
		elif base.missing(kind) and not right:
			flash("Requires " + base.missing(kind))
		else:
			var response := base.click(kind, right)
			if response:
				mixer.say(response)
	elif code == "map" and base.has("ops") and base.supply >= base.demand:
		var cell := Vector2i((pointer - RADAR.position) / RADAR.size * 100)
		if first() and first().mobile:
			sim.send_group(selected, cell, "move")
		else:
			center(Vector2(cell))
	else:
		match code:
			"repair", "sell":
				mode = "" if mode == code else code
			"deploy":
				deploy()
			"ability":
				if base.cooldown or not base.has("barracks"):
					flash("Wait for ability recharge" if base.cooldown else "Requires barracks")
				elif base.ability == "modular":
					mode = "modular"
				elif not sim.ability(0):
					flash("No eligible target or orders")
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


func field_click(event: InputEventMouseButton) -> void:
	var target := at(pointer)
	var p := Vector2i(world.ground(pointer).round())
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
				and r.has_point(world.project(u.pos, .4))
			):
				selected.append(u.id)
		if selected:
			mixer.say("select", 0)
		return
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
	if target and target.side == 0 and action == "move":
		if first() == target and target.kind in ["mcv", "carrier"]:
			deploy()
			return
		var entering := (
			first()
			and (
				(first().kind == "miner" and target.kind == "refinery")
				or (first().kind in C.ITEMS[2] and target.kind == "carrier")
			)
		)
		if not entering:
			if event.shift_pressed and target.mobile:
				if target.id in selected:
					selected.erase(target.id)
				else:
					selected.append(target.id)
			else:
				selected = [target.id]
			if target.mobile:
				mixer.say("engineer" if target.kind == "engineer" else "select", 0)
			return
	if not first():
		return
	if first().kind in ["barracks", "factory", "hq"]:
		first().rally = p
		mixer.say("rally", 0)
		return
	if not first().mobile:
		return
	if Input.is_key_pressed(KEY_Z):
		points.append(p)
		return
	if action != "suppress" and not target and not sim.field.is_clear(p) and first().kind != "drone":
		flash("Route blocked")
		return
	var voice := "attack" if action == "suppress" else "move"
	if target:
		if target.deposit:
			voice = "mine"
		elif target.site:
			voice = "claim"
		elif target.side == 1:
			voice = "attack"
		p = target.cell()
	sim.send_group(selected, p, action, target)
	mixer.say(voice, 0)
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
				x, y, paint.darkened(0 if sim.vision[0][index] else (.54 if sim.known[0][index] else .82))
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


func draw_field() -> void:
	for u: E in sim.entities.values():
		if not world.can_see(u):
			continue
		var point := world.project(u.pos, 1.58 if u.kind == "drone" else .03)
		if not PLAY.grow(120).has_point(point):
			continue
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
		if (focus or placing()) and u.rally.x >= 0:
			draw_dashed_line(point, world.project(Vector2(u.rally)), GREEN, 2, 7)
		if u.site or (u.deposit and u == hovering):
			var txt: String = C.NAMES[u.kind] if not u.deposit else str(u.cargo) + " credits"
			box(point.x - 54, point.y - 60, 108, 24, INK)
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
	for entry in world.fx:
		var opacity: float = 1.0 - (sim.tick - entry[0]) / 7.0
		var end := world.project(entry[2], .42)
		draw_line(world.project(entry[1], .61), end, Color(1, .84, .35, opacity), 2, true)
		draw_circle(end, (23 if entry[3] else 8) * (1.18 - opacity), Color(1, .41, .15, opacity))
	if marker_until > Time.get_ticks_msec():
		draw_arc(
			world.project(marker), 7 + (marker_until - Time.get_ticks_msec()) * .035, 0, TAU, 30, GREEN, 2
		)
	for i in points.size():
		var pt := world.project(Vector2(points[i]))
		draw_circle(pt, 5, GREEN)
		if i:
			draw_dashed_line(world.project(Vector2(points[i - 1])), pt, GREEN, 2)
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
			tip = "Capture    /    " + tip
		elif first() and hovering.side == 1 and not hovering.site:
			tip = "Attack    /    " + tip
	if first():
		var u := first()
		var text: String = (
			C.NAMES[u.kind] if selected.size() == 1 else str(selected.size()) + " units selected"
		)
		var sub: String = C.TIPS.get(u.kind, "")
		if selected.size() > 1:
			sub = "Ctrl + number   /   Save group"
		elif u.kind == "miner":
			sub = "%s    /    %d credits" % [u.action.capitalize(), u.cargo]
		elif u.kind in ["barracks", "factory"]:
			sub = "Click terrain to set rally point"
		elif u.kind == "carrier":
			sub = "%d / 4 aboard    /    D to unload" % u.passengers.size()
		box(22, 797, 384, 80, Color(INK, .94))
		box(22, 797, 4, 80, GREEN)
		label(text, 42, 830, 26, TEXT, true)
		label(sub, 42, 858, 18, DIM)
		if u.kind == "mcv":
			button("deploy", "D   DEPLOY", 278, 810, 115, 38, true)


func draw_radar() -> void:
	var active := base.has("ops") and base.demand <= base.supply
	box(1320, 96, 260, 236, BG)
	if active:
		draw_texture_rect(radar, RADAR, false)
		for u: E in sim.entities.values():
			if world.can_see(u):
				var color := (
					ORANGE if u.deposit else (TEXT if u.side < 0 else (GREEN if u.side == 0 else RED))
				)
				draw_circle(RADAR.position + u.pos * 2.18, 2.2 if u.mobile else 3.6, color)
		var corners := PackedVector2Array()
		for p in [Vector2.ZERO, Vector2(1300, 0), Vector2(1300, 900), Vector2(0, 900), Vector2.ZERO]:
			corners.append(RADAR.position + world.ground(p).clamp(Vector2.ZERO, Vector2.ONE * 100) * 2.18)
		draw_polyline(corners, TEXT, 1.1, true)
		region(RADAR, "map")
	else:
		var c := Vector2(1450, 195)
		for radius in [26, 48, 72]:
			draw_arc(c, radius, 0, TAU, 72, LINE, 1.6, true)
		draw_line(c - Vector2(93, 0), c + Vector2(93, 0), LINE, 1)
		draw_line(c - Vector2(0, 87), c + Vector2(0, 87), LINE, 1)
		draw_arc(c, 71, -1.8, -.5, 32, DIM, 2, true)
		draw_line(c, c + Vector2(63, -34), DIM, 2)
		label("RADAR OFFLINE", 1320, 295, 20, TEXT, true, 260, HORIZONTAL_ALIGNMENT_CENTER)
		label(
			"Restore power" if base.has("ops") else "Build operations centre",
			1320,
			317,
			18,
			DIM,
			false,
			260,
			HORIZONTAL_ALIGNMENT_CENTER
		)


func draw_sidebar() -> void:
	box(1300, 0, 300, 900, INK)
	box(1300, 0, 2, 900, LINE)
	label("CREDITS", 1320, 26, 17, DIM, true)
	label("%d" % base.cash, 1318, 69, 49, TEXT, true)
	var paint := GREEN if base.supply >= base.demand else RED
	label("POWER", 1480, 26, 17, DIM, true)
	label("%d / %d" % [base.demand, base.supply], 1480, 64, 25, paint, true)
	box(1320, 80, 260, 4, LINE)
	box(1320, 80, 260 * minf(1, float(base.demand) / maxi(1, base.supply)), 4, paint)
	draw_radar()
	var nation: Array = C.NATIONS[base.nation]
	var status := "READY" if base.has("barracks") else "LOCKED"
	if base.cooldown:
		status = str(ceili(base.cooldown / 20.0)) + "s"
	if base.boost:
		status = "%ds left" % ceili(base.boost / 20.0)
	if base.bonus:
		status = str(base.bonus) + " loads"
	var r := box(1320, 344, 260, 50, PANEL)
	label(nation[2], 1330, 376, 21, TEXT, true)
	label(status, 1488, 376, 18, GREEN if status == "READY" else DIM, true, 80, HORIZONTAL_ALIGNMENT_RIGHT)
	region(r, "ability", nation[3])
	for i in 4:
		var x := 1311 + i * 70
		var t := box(x, 407, 68, 40, ORANGE if i == tab else PANEL)
		label(C.TABS[i], x, 433, 16, INK if i == tab else TEXT, true, 68, HORIZONTAL_ALIGNMENT_CENTER)
		region(t, "tab" + str(i))
		if base.current(i):
			box(x, 447, 68, 4, GREEN if base.ready(i) else DIM)
	for i in C.ITEMS[tab].size():
		var kind: String = C.ITEMS[tab][i]
		var y: float = 462 + i * 64
		var missing := base.missing(kind)
		var job := base.current(tab)
		var active: bool = job and job.kind == kind
		var count := 0
		for q in base.queues[tab]:
			if q.kind == kind:
				count += 1
		r = Rect2(1316, y, 268, 59)
		draw_rect(r, LINE if r.has_point(pointer) else (PANEL if not missing else BG))
		var hint: String = C.TIPS.get(kind, "")
		var sub := str(C.SECONDS[kind]) + " sec"
		if active:
			var fill: float = float(job.progress) / job.total
			box(1316, y + 55, 268 * fill, 4, GREEN)
			sub = (
				"Held"
				if job.held
				else ("READY   /   Place" if fill == 1 and tab < 2 else str(int(100 * fill)) + "%")
			)
			hint = "Right click to hold or cancel"
		if missing:
			sub = "Requires " + missing
		if count > 1:
			sub += "     x" + str(count)
		var art := world.art
		var western := world.uses_western_art(0)
		var sheet := art.sheet(kind, western)
		var clip := art.bounds(kind, western)
		var source := Rect2(clip[0], clip[1], clip[2] - clip[0], clip[3] - clip[1])
		var fitted := source.size * minf(53 / source.size.x, 46 / source.size.y)
		var frame := Rect2(Vector2(1348, y + 29) - fitted * .5, fitted)
		draw_texture_rect_region(sheet, frame, source, Color(.58, .6, .62) if missing else Color.WHITE)
		label(C.NAMES[kind], 1381, y + 24, 19, DIM if missing else TEXT, true)
		label(sub, 1381, y + 45, 16, GREEN if active else DIM)
		label(
			str(C.COST[kind]),
			1501,
			y + 34,
			21,
			ORANGE if not missing else DIM,
			true,
			69,
			HORIZONTAL_ALIGNMENT_RIGHT
		)
		region(r, "job:" + kind, hint)
	button("repair", "K   Repair", 1316, 793, 130, 40, mode == "repair")
	button("sell", "L   Sell", 1454, 793, 130, 40, mode == "sell")
	button("pause", "Esc   Pause", 1316, 843, 130, 42)
	button("speed", str(speed) + "x   Speed", 1454, 843, 130, 42)


func draw_dialog() -> void:
	draw_rect(Rect2(0, 0, 1600, 900), Color("040c12b8"))
	regions.clear()
	box(492, 171, 616, 558, INK)
	box(492, 171, 616, 5, ORANGE)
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
				"%d mined     %d captures     %d destroyed" % [b.earned, b.captured, b.kills], 540, y + 35, 22
			)
		button("play", "REMATCH", 540, 560, 520, 56, true)
		button("setup", "CHANGE SETUP", 540, 632, 250, 50)
		button("home", "MENU", 810, 632, 250, 50)
	else:
		sliders(540, 348, 520)
		label("D   Deploy     /     S   Stop     /     H   Home     /     Space   Alert", 540, 522, 19, DIM)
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
	box(20, 20, 316, 48, Color(INK, .93))
	label(C.MAPS[options.map][0].to_upper(), 35, 52, 24, TEXT, true)
	label(clock_text(), 247, 51, 22, DIM)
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
	if mode:
		info = (
			("Place " + C.NAMES.get(mode, "modular refinery") if placing() else mode.capitalize())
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
		box(772 - width * .5, 21, width, 44, Color(INK, .95))
		label(info, 772 - width * .5, 51, 22, TEXT, false, width, HORIZONTAL_ALIGNMENT_CENTER)
	if mixer.subtitle and not paused and not finished:
		var width := FONT.get_string_size(mixer.subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 36
		box(830 - width * .5, 832, width, 40, Color(INK, .9))
		label(mixer.subtitle, 830 - width * .5, 859, 21, TEXT, false, width, HORIZONTAL_ALIGNMENT_CENTER)
	if tip and not dragging and not paused and not finished:
		var width := FONT.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 30
		var x := clampf(pointer.x + 15, 5, 1292 - width)
		var y := clampf(pointer.y + 25, 5, 853)
		box(x, y, width, 36, INK)
		label(tip, x + 15, y + 25, 19, TEXT)
	if paused or finished:
		draw_dialog()
