extends "res://game/ui/panel.gd"
const Match = preload("res://game/simulation/match.gd")
const E = preload("res://game/simulation/entity.gd")
const Base = preload("res://game/simulation/base.gd")
const World = preload("res://game/world/battlefield.gd")
var PLAY := Rect2(0, 0, 1336, 900)
const RADAR := Rect2(1354, 74, 228, 228)
signal leave(where: String)
const Commands = preload("res://game/simulation/commands.gd")
const Checkpoint = preload("res://game/simulation/checkpoint.gd")
const Replay = preload("res://game/simulation/replay.gd")
var report := preload("res://game/ui/after_action.gd").new()
var session: Node
var checkpoint: Checkpoint
var save_notice := ""
var recording: Replay
var replay: Replay
const Video = preload("res://game/ui/video.gd")
var sidebar := Transform2D.IDENTITY
var selection_transform := Transform2D.IDENTITY
var disconnected := ""
var mismatch := false
var saved := false
var sim: Match
var world := World.new()
var planning := false
var planned: Array[Dictionary] = []
var cinematic := false
var frozen := false
var seeking: Match
var seek_tick := 0
var seek_point := Vector2.ZERO
var prior_cursor := 0
var movement := preload("res://game/audio/movement.gd").new()
var base: Base
var options: Dictionary
var selected := []
var drawn_selection := {}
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
var order_drag := false
var double_click := false
var bindings := preload("res://game/ui/bindings.gd").new()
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
var radar: Texture2D
var marks := preload("res://game/ui/unit_marks.gd").new()
var radar_map := preload("res://game/ui/radar_terrain.gd").new()
var contact_dot := GradientTexture2D.new()
var ground_dots := MultiMesh.new()
var other_contacts: Array[E] = []
var contact_tick := -1
var contact_radar := false
var last_map := -10
var show_stats := false
var hover_since := 0
var last_sfx := {}
var squad_page := 0
var income_second := -1
var income_samples := {}
var hud_sizes := {}


func issue(command: Dictionary) -> bool:
	if replay or finished:
		return false
	if planning:
		if command.op not in ["group", "stance"] or not command.ids or planned.size() >= 128:
			return false
		planned.append(command.duplicate(true))
		return true
	if session and not session.hosting:
		return session.submit(command)
	if not Commands.apply(sim, 0, command):
		return false
	_resolved(command, true)
	if recording:
		recording.record(sim.tick, command)
	if session and sim.winner != -1:
		session.publish()
	return true


func _ready() -> void:
	var factor := .8 + Video.hud * .1
	sidebar = Transform2D(0., Vector2.ONE * factor, 0., Vector2(1600 * (1. - factor), 0))
	selection_transform = Transform2D(0., Vector2.ONE * factor, 0., Vector2(0, 900 * (1. - factor)))
	PLAY.size.x = 1600 - 264 * factor
	world.quality = Video.quality.duplicate()
	if checkpoint:
		sim = checkpoint.sim
	elif session:
		sim = session.sim
		session.received.connect(_received)
		session.resolved.connect(_resolved)
		session.disconnected.connect(_disconnected)
	else:
		sim = Match.new(options.map, options.player, options.enemy, options.level, options.swap, options)
	if recording:
		recording.begin(options)
		sim.hit.connect(record_contact)
	add_child(movement)
	add_child(world)
	report.hide()
	add_child(report)
	report.z_index = 100
	world.setup(sim)
	add_child(marks)
	add_child(radar_map)
	radar_map.setup(world, DIM)
	radar = radar_map.get_texture()
	# Reuse one white disc instead of triangulating a circle for every contact every frame.
	var quad := QuadMesh.new()
	quad.size = Vector2(5, 5)
	ground_dots.mesh = quad
	ground_dots.transform_format = MultiMesh.TRANSFORM_2D
	ground_dots.use_colors = true
	contact_dot.width = 32
	contact_dot.height = 32
	contact_dot.fill = GradientTexture2D.FILL_RADIAL
	contact_dot.fill_from = Vector2(.5, .5)
	contact_dot.fill_to = Vector2(1., .5)
	contact_dot.gradient = Gradient.new()
	contact_dot.gradient.offsets = PackedFloat32Array([.94, 1.])
	contact_dot.gradient.colors = PackedColorArray([Color.WHITE, Color(Color.WHITE, 0.)])
	base = sim.players[0]
	var initial := sim.find(0, "mcv")
	if initial:
		selected = [initial.id]
	last_event = Vector2(base.home)
	sim.message.connect(on_notice)
	world.effects.combat_sound.connect(on_combat_sound)
	mixer.begin_match(sim)
	if checkpoint:
		restore_view()
		checkpoint = null
	elif initial:
		mixer.say("start", 3)
	refresh_map()


func save_match(exit_after: bool) -> void:
	if session or replay or not paused or finished:
		return
	var path := Checkpoint.CAMPAIGN if options.get("campaign", false) else Checkpoint.SKIRMISH
	var action := "save_exit" if exit_after else "save"
	if FileAccess.file_exists(path) and confirm != action:
		confirm = action
		save_notice = "Replace the previous %s save?" % ("mission" if path == Checkpoint.CAMPAIGN else "skirmish")
		return
	confirm = ""
	var camera := {
		"focus": world.focus, "zoom": world.zoom, "selected": selected, "groups": groups,
		"bookmarks": bookmarks, "tab": tab, "speed": speed, "last_event": last_event,
		"income": income_samples, "frames": report.frames, "last_tick": report.last_tick,
		"battles": recording.battles if recording else [], "elapsed": elapsed
	}
	var orders := recording.orders if recording else []
	if not Checkpoint.write(path, sim, options, orders, camera):
		save_notice = "Save failed. Your match is still open."
	elif exit_after:
		leave.emit("home")
	else:
		save_notice = "Saved at " + clock_text() + ". Resume from the main menu."


func restore_view() -> void:
	var state := checkpoint.view
	if recording:
		recording.orders = checkpoint.orders
		recording.battles = state.get("battles", [])
	selected = state.get("selected", [])
	groups = state.get("groups", {})
	bookmarks = state.get("bookmarks", {})
	last_event = state.get("last_event", last_event)
	income_samples = state.get("income", {})
	report.sim = sim
	report.frames = state.get("frames", [])
	report.last_tick = state.get("last_tick", -10)
	tab = clampi(state.get("tab", 0), 0, 4)
	speed = clampi(state.get("speed", 1), 1, 3)
	elapsed = clampf(state.get("elapsed", 0.), 0., .05)
	world.zoom = clampf(state.get("zoom", .82), .5, 2.25)
	world.target_zoom = world.zoom
	center(state.get("focus", Vector2(base.home)))
	world.sync(elapsed * Match.HZ)
	update_selection()
	paused = true
	save_notice = "Match restored. Resume when ready."


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_MOUSE_EXIT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		pointer = Vector2.ZERO
		clear_drag()
		scroll_velocity = Vector2.ZERO


func on_combat_sound(key: String, pos: Vector2, height: float, level: float) -> void:
	var point := world.project(pos, height)
	if not PLAY.has_point(point):
		if key in ["heavy", "impact"] and sim.tick - last_sfx.get("distant", -20) >= 12:
			var edge := point.clamp(PLAY.position, PLAY.end)
			var distance := pos.distance_to(world.ground(edge))
			if distance <= 36. and sim.visible(0, Vector2i(pos.round())):
				mixer.distant(point, PLAY, distance)
				last_sfx.distant = sim.tick
		return
	if sim.tick - last_sfx.get(key, -10) < 3:
		return
	last_sfx[key] = sim.tick
	mixer.spatial(key, point, PLAY, level)


func on_notice(sound: String, caption: String, point: Vector2) -> void:
	sound = mixer.notice_key(sound, caption, point, sim)
	if sound == "bridge_open" and sim.tick >= mixer.next_report:
		sound = "units/report_span"
		mixer.next_report = sim.tick + 12 * Match.HZ
	caption = caption.replace("[Space]", "[" + bindings.name_for(KEY_SPACE) + "]")
	caption = caption.replace("Press A for ", "Press " + bindings.name_for(KEY_A) + " for ")
	if point.x >= 0 and caption:
		last_event = point
	if caption:
		flash(caption)
	if sound in ["hq", "restored", "online", "bridge_open"]:
		mixer.sound("dynamo", -16.)
	elif sound in ["built", "repair_complete", "oil"]:
		mixer.sound("valve", -15.)
	if sound == "hq":
		mixer.say(sound, 4)
	elif sound in ["cash", "place", "flyby"]:
		mixer.sound(sound, -16 if sound == "cash" else -10)
	else:
		mixer.say(sound, 3 if sound in ["warning", "critical", "low"] else 1)


func flash(caption: String) -> void:
	banner = caption
	banner_until = Time.get_ticks_msec() + 2900


func _received() -> void:
	world.invalidate_units()
	contact_tick = -1
	elapsed = 0.
	update_selection()


func _disconnected(reason: String) -> void:
	disconnected = reason


func _resolved(command: Dictionary, accepted: bool) -> void:
	world.invalidate_units()
	contact_tick = -1
	if not accepted:
		flash("Order unavailable")
		return
	match command.op:
		"deploy", "repack":
			var unit := sim.find(0, "hq" if command.op == "deploy" else "mcv")
			if unit:
				selected = [unit.id]
				mode = ""
				tab = 0
				if command.op == "repack":
					flash("Move and press %s to deploy" % bindings.name_for(KEY_D))
		"unload":
			if command.has("ids"):
				selected = command.ids.filter(
					func(id): return sim.entities.has(id) and not sim.entities[id].aboard
				)
		"job":
			var job := base.current(C.tab(command.kind))
			mixer.say(("hold" if job and job.held else "cancel") if command.get("right", false) else "build")


func begin_plan() -> void:
	if session or replay or paused or finished or planning:
		return
	clear_drag()
	cancel_route()
	mode = ""
	planning = true


func finish_plan(execute: bool) -> void:
	if not planning:
		return
	planning = false
	clear_drag()
	cancel_route()
	var accepted := 0
	if execute:
		for order in planned:
			if issue(order):
				accepted += 1
		flash("%d of %d orders issued" % [accepted, planned.size()])
	else:
		flash("Plan cancelled")
	planned.clear()


func draw_plan() -> void:
	var tails := {}
	for i in planned.size():
		var order := planned[i]
		var unit: E = sim.entities.get(order.ids[0])
		if not unit:
			continue
		var start_at: Vector2 = tails.get(unit.id, unit.pos) if order.get("append", false) else unit.pos
		var dest := Vector2(order.get("point", unit.cell()))
		var a := world.project(start_at)
		var b := world.project(dest)
		var color := GOLD if order.action in ["advance", "suppress"] or order.get("target", 0) else GREEN
		if a != b:
			draw_dashed_line(a, b, color, 2., 7.)
		draw_circle(b, 12., INK)
		draw_arc(b, 12., 0, TAU, 24, color, 1.5, true)
		label(str(i + 1), b.x - 15, b.y + 5, 16, color, true, 30, HORIZONTAL_ALIGNMENT_CENTER)
		tails[unit.id] = dest


func record_contact(_source: E, point: Vector2, _victim: E) -> void:
	if sim.visible(0, Vector2i(point.round())):
		recording.bookmark(sim.tick, point)


func set_cinematic(enabled: bool) -> void:
	cinematic = enabled
	PLAY.size.x = 1600. if enabled else 1600. - 264. * sidebar.x.x
	world.cinematic = enabled
	world.orient()
	marks.visible = not enabled
	regions.clear()
	clear_drag()


func jump_battle(direction: int) -> void:
	if not replay or seeking or paused or finished:
		return
	var marks_list := replay.battles
	var index := 0 if direction > 0 else marks_list.size() - 1
	while index >= 0 and index < marks_list.size():
		var event: Array = marks_list[index]
		var landing := maxi(0, event[0] - Match.HZ)
		if (landing - sim.tick) * direction > 3:
			seek_tick = landing
			seek_point = event[1]
			prior_cursor = replay.cursor
			replay.cursor = 0
			seeking = Match.new(options.map, options.player, options.enemy, options.level, options.swap, options)
			clear_drag()
			return
		index += direction
	set_cinematic(false)
	flash("No further recorded battles")


# Restore from the order log in short slices. The visible scene remains intact
# until the new state is ready, so Escape can cancel without undoing any steps.
func advance_seek() -> void:
	var deadline := Time.get_ticks_usec() + 6500
	while seeking.tick < seek_tick and Time.get_ticks_usec() < deadline:
		if not replay.advance(seeking) or seeking.winner != -1:
			replay.cursor = prior_cursor
			seeking = null
			set_cinematic(false)
			flash("Unable to seek in this recording")
			return
	if seeking.tick != seek_tick:
		return
	sim = seeking
	seeking = null
	base = sim.players[0]
	selection_reset()
	var zoom := world.zoom
	var quality := world.quality
	radar_map.free()
	world.free()
	world = World.new()
	world.cinematic = cinematic
	world.quality = quality
	world.zoom = zoom
	world.target_zoom = zoom
	add_child(world)
	move_child(world, marks.get_index())
	world.setup(sim)
	center(seek_point)
	world.sync(0.)
	radar_map = preload("res://game/ui/radar_terrain.gd").new()
	add_child(radar_map)
	radar_map.setup(world, DIM)
	radar = radar_map.get_texture()
	world.effects.combat_sound.connect(on_combat_sound)
	sim.message.connect(on_notice)
	refresh_map()


func selection_reset() -> void:
	selected.clear()
	groups.clear()
	follow = false
	hovering = null
	contact_tick = -1
	last_map = -10
	elapsed = 0.
	income_samples.clear()
	income_second = -1
	last_sfx.clear()
	report.frames.clear()
	report.last_tick = -10
	report.sim = sim
	report.chart = null
	banner = ""
	marker_until = 0
	last_event = seek_point
	movement.silence()


func _process(delta: float) -> void:
	if seeking:
		advance_seek()
		queue_redraw()
		return
	if not finished and (not paused or session) and (planning or frozen):
		world.update_camera(delta)
		move_camera(delta)
		world.sync(clampf(elapsed * Match.HZ, 0., 1.), true)
		hovering = at(pointer) if PLAY.has_point(pointer) else null
		movement.silence()
		queue_redraw()
		return
	if not finished and (not paused or session):
		elapsed += minf(delta, .2) * speed
		if not session or session.hosting:
			while elapsed >= .05 and sim.winner == -1:
				if replay:
					if not replay.advance(sim):
						mismatch = true
						break
				else:
					sim.step()
				if session:
					session.publish()
				elapsed -= .05
		if not options.get("campaign", false) and (not session or session.hosting or sim.winner != -1):
			report.observe(sim)
		if sim.winner != -1 or mismatch:
			finished = true
			if cinematic:
				set_cinematic(false)
			paused = false
			if not mismatch:
				mixer.end_match(sim.winner)
			if recording:
				saved = recording.finish(sim)
		world.sync(clampf(elapsed * 20, 0, 1), true)
		world.update_camera(delta)
		update_selection()
		if not paused:
			move_camera(delta)
		var next_hover := at(pointer) if PLAY.has_point(pointer) else null
		if next_hover != hovering:
			hover_since = Time.get_ticks_msec()
			hovering = next_hover
		if sim.tick - last_map >= 5:
			refresh_map()
			mixer.observe(sim)
	if paused or finished:
		if movement.last_tick >= 0:
			movement.silence()
	else:
		movement.update(world, PLAY, selected, mixer, delta)
	queue_redraw()


func move_camera(delta: float) -> void:
	if not get_window().has_focus() or dragging or panning or map_drag or left or order_drag:
		scroll_velocity = Vector2.ZERO
		return
	var direction := Vector2(
		int(Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_key_pressed(KEY_LEFT)),
		int(Input.is_key_pressed(KEY_DOWN)) - int(Input.is_key_pressed(KEY_UP))
	)
	# Only the actual window edges scroll. Crossing into the sidebar is safe.
	if bindings.edge and pointer != Vector2.ZERO and Rect2(0, 0, 1600, 900).has_point(pointer):
		direction.x += clampf((pointer.x - 1587) / 12., 0., 1.) - clampf((12. - pointer.x) / 12., 0., 1.)
		if pointer.x < PLAY.end.x:
			direction.y += clampf((pointer.y - 887) / 12., 0., 1.) - clampf((12. - pointer.y) / 12., 0., 1.)
	var dt := minf(delta, .05)
	if direction:
		follow = false
		scroll_velocity = scroll_velocity.move_toward(
			direction.limit_length() * 7.8 * bindings.pan_speed, dt * 60. * bindings.acceleration
		)
	else:
		scroll_velocity = scroll_velocity.move_toward(Vector2.ZERO, dt * 95. * bindings.acceleration)
	if scroll_velocity:
		world.pan(scroll_velocity * dt)
	elif follow and first():
		center(world.motion(first(), clampf(elapsed * 20., 0., 1.)))


func update_selection() -> void:
	var keep := 0
	for id in selected:
		var u: E = sim.entities.get(id)
		if u and not u.aboard and u.side == 0:
			selected[keep] = id
			keep += 1
	selected.resize(keep)
	if routing and not selected:
		cancel_route()


func first() -> E:
	return sim.entities.get(selected.front()) if selected else null


func reply(order: String) -> void:
	var unit := first()
	if unit and unit.mobile:
		mixer.say(mixer.response(unit.kind, order), 0)


func center(p: Vector2) -> void:
	world.focus = p.clamp(Vector2.ZERO, Vector2.ONE * (sim.field.size - 1))
	world.orient()


func at(p: Vector2) -> E:
	var ground := world.ground(p)
	var cell := Vector2i(ground.round())
	var upper_cell := Vector2i(world.ground(p + Vector2(0, 22 * world.zoom)).round())
	var alpha := clampf(elapsed * Match.HZ, 0., 1.)
	var radius := maxf(16, world.zoom * 21)
	var best := INF
	var pick: E
	# At minimum zoom the cursor radius covers less than three ground cells.
	# Keep airborne and recently teleported units on the exact projection path.
	for u: E in sim.entities.values():
		if (
			u.mobile and not u.flyer
			and u.pos.distance_squared_to(ground) > 25.
			and u.previous.distance_squared_to(ground) > 25.
		):
			continue
		if not world.can_see(u):
			continue
		if u.garrison and sim.visible(0, u.cell()) and garrison_badge(u).has_point(p):
			return u
		if u.mobile:
			var d := (
				world
				. project(
					world.motion(u, alpha),
					lerpf(u.previous_altitude, u.altitude, alpha) + (.1 if u.kind in C.FLYERS else .42)
				)
				. distance_to(p)
			)
			if d < radius and d < best:
				pick = u
				best = d
		elif best > 100:
			if u.deposit:
				if ground.distance_to(u.pos) < 1.8:
					pick = u
			elif u.bounds.has_point(cell) or u.bounds.has_point(upper_cell):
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
		var sent := 0
		for i in points.size():
			if not send_order(points[i], "move", null, i > 0):
				break
			sent += 1
		if sent:
			reply("move")
			flash("Route confirmed   /   %d waypoints" % sent)
	cancel_route()


func plot(p: Vector2i) -> void:
	if not sim.field.bounds.has_point(p) or not first():
		return
	if points.size() > E.MAX_QUEUED_ORDERS:
		flash("Route full. Confirm with Enter or undo with Backspace.")
		return
	if not can_move(first(), p):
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
	elif unit.destination.x >= 0 and (unit.waypoints or unit.action in ["move", "advance", "force"]):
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
	if report.visible:
		return
	if seeking:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			replay.cursor = prior_cursor
			seeking = null
		return
	if event is InputEventKey and not event.echo:
		event = event.duplicate()
		event.keycode = bindings.resolve(event.keycode)
		if not event.pressed:
			if event.keycode == KEY_Z and z_held:
				z_held = false
				if routing and points and not paused and not finished:
					commit_route()
			return
		if not paused and not finished:
			if replay:
				match event.keycode:
					KEY_F8:
						set_cinematic(not cinematic)
						return
					KEY_BRACKETLEFT, KEY_BRACKETRIGHT:
						jump_battle(1 if event.keycode == KEY_BRACKETRIGHT else -1)
						return
					KEY_MINUS, KEY_EQUAL, KEY_PLUS:
						speed = clampi(speed / 2 if event.keycode == KEY_MINUS else speed * 2, 1, 8)
						return
					KEY_PAUSE:
						frozen = not frozen
						return
					KEY_ESCAPE:
						if cinematic:
							set_cinematic(false)
							return
			elif not session and not routing:
				if event.keycode == KEY_TAB:
					if planning:
						finish_plan(true)
					else:
						begin_plan()
					return
				if planning:
					match event.keycode:
						KEY_ENTER, KEY_KP_ENTER:
							finish_plan(true)
							return
						KEY_ESCAPE:
							finish_plan(false)
							return
						KEY_BACKSPACE:
							planned.pop_back()
							return
						KEY_D, KEY_A, KEY_L, KEY_K:
							return
		if not paused and not finished:
			if event.keycode == KEY_Z and not replay:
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
			if not paused and (mode or order_drag or left or map_drag or panning):
				mode = ""
				clear_drag()
				return
			paused = not paused
			save_notice = ""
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
			if (
				not paused
				and not finished
				and event.alt_pressed
				and (not bindings.classic or code == "map" or not first() or not first().mobile)
				and event.button_index == MOUSE_BUTTON_LEFT
				and (code == "map" or (not code and PLAY.has_point(pointer)))
			):
				var cell := map_cell(pointer) if code == "map" else Vector2i(world.ground(pointer).round())
				issue({"op": "ping", "point": cell})
				return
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
					world.scroll(pow(1.17, bindings.zoom_speed * .01), pointer)
				MOUSE_BUTTON_WHEEL_DOWN:
					world.scroll(pow(1.17, -bindings.zoom_speed * .01), pointer)
				MOUSE_BUTTON_LEFT:
					left = true
					double_click = event.double_click
				MOUSE_BUTTON_MIDDLE:
					world.target_zoom = world.zoom
					panning = true
				MOUSE_BUTTON_RIGHT:
					if routing:
						cancel_route()
					elif mode:
						mode = ""
					else:
						order_drag = true
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if (
				order_drag
				and not paused
				and not finished
				and PLAY.has_point(pointer)
				and not hit_test(pointer)
			):
				if bindings.classic and not drag_vector():
					selected.clear()
					follow = false
				else:
					give_order(event)
			order_drag = false
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			panning = false
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if left and not paused and not finished and PLAY.has_point(pointer) and not hit_test(pointer):
				field_click(event)
			clear_drag()


func drag_vector() -> Vector2i:
	if not order_drag or pointer.distance_to(start) < 10:
		return Vector2i.ZERO
	var delta := world.ground(pointer) - world.ground(start)
	return Vector2i((delta.normalized() * 16.).round())


func draw_order_preview() -> void:
	if paused or finished or not PLAY.has_point(pointer) or hit_test(pointer) or panning or left:
		return
	var facing := drag_vector()
	if facing and first() and first().mobile:
		var group: Array[E] = []
		for id in selected:
			var u: E = sim.entities.get(id)
			if u and u.mobile and not u.aboard:
				group.append(u)
		var anchor := Vector2i(world.ground(start).round())
		var slots := preload("res://game/simulation/formation.gd").slots(sim.field, group, anchor, facing)
		for slot in slots.values():
			var pos := world.project(Vector2(slot))
			draw_circle(pos, 7, INK)
			draw_arc(pos, 6, 0, TAU, 20, GREEN, 2, true)
		var v := start.direction_to(pointer)
		draw_line(start, pointer, INK, 5, true)
		draw_line(start, pointer, GREEN, 2, true)
		for sign in [-1, 1]:
			draw_line(pointer, pointer - v.rotated(sign * .55) * 11, GREEN, 2, true)
		return
	if placing() or routing:
		return
	var cue := ""
	var color := GREEN
	var target := hovering
	var unit := first()
	if mode in ["repair", "sell"]:
		cue = mode.capitalize()
		if not target or target.side != 0 or target.mobile or target.site:
			color = RED
			cue = "Unavailable"
	elif unit and unit.mobile:
		if target:
			if sim.hostile(0, target.side) and not target.site and C.DAMAGE.has(unit.kind):
				cue = "Attack"
				color = RED
			if target.deposit and unit.kind == "miner":
				cue = "Harvest"
			if target.side == 0:
				if target.kind in ["transport", "carrier"] and C.is_infantry(unit.kind):
					cue = "Board"
				elif unit.kind == "miner" and target.kind == "refinery":
					cue = "Unload"
			var task := Match.Settlements.action(unit, target, sim)
			if task:
				color = GREEN
				cue = {"takeover": "Capture", "restore": "Repair", "bridge": "Rebuild", "demolish": "Demolish"}.get(
					task, task.capitalize()
				)
				if (
					task == "garrison"
					and (
						target.hp <= target.max_hp * C.EVACUATE_AT
						or target.passengers.size() >= C.GARRISONS[target.kind]
					)
				):
					cue = "Unavailable"
					color = RED
		elif unit.kind not in C.FLYERS and not can_move(unit, Vector2i(world.ground(pointer).round())):
			color = RED
			cue = "Blocked"
		elif Input.is_key_pressed(KEY_SHIFT):
			cue = "Queue order"
		else:
			var dot := pointer + Vector2(18, 20)
			draw_arc(dot, 5, 0, TAU, 16, INK, 3, true)
			draw_arc(dot, 5, 0, TAU, 16, GREEN, 1.5, true)
	elif unit and unit.kind in C.PRODUCERS and not target:
		cue = "Set rally"
	if cue:
		var width := HEAVY.get_string_size(cue, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 16
		var pos := (pointer + Vector2(18, 16)).min(PLAY.end - Vector2(width + 8, 30))
		surface(Rect2(pos, Vector2(width, 23)), INK, 6)
		label(cue, pos.x + 8, pos.y + 17, 16, color, true)


func clear_drag() -> void:
	map_drag = false
	left = false
	panning = false
	dragging = false
	order_drag = false
	double_click = false


func hotkey(event: InputEventKey) -> void:
	var key := event.keycode
	if replay and key in [KEY_D, KEY_A, KEY_G, KEY_S, KEY_X, KEY_L, KEY_K]:
		return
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
	elif key == KEY_T and first() and first().mobile:
		select_matching(first().kind, false, double)
	elif key == KEY_P:
		selected.clear()
		for u: E in sim.entities.values():
			if u.side == 0 and u.mobile and not u.aboard:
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
				var action := "scatter" if key == KEY_X else ("guard" if key == KEY_G else "stop")
				if issue({"op": "stance", "ids": selected.duplicate(), "action": action}):
					reply("move" if action == "scatter" else action)


func deploy() -> void:
	var unit := first()
	if not unit or replay:
		return
	if unit.kind == "mcv":
		if not issue({"op": "deploy"}):
			flash("Move to clear ground before deploying")
	elif unit.garrison:
		issue({"op": "unload", "id": unit.id, "ids": unit.passengers.duplicate()})
	elif unit.kind == "hq" and sim.rules.repack:
		issue({"op": "repack"})
	elif unit.kind == "jet":
		issue({"op": "stance", "action": "recall", "ids": selected.duplicate()})
	elif unit.kind in ["carrier", "transport"]:
		issue({"op": "unload", "id": unit.id})


func map_cell(where: Vector2) -> Vector2i:
	return Vector2i((sidebar.affine_inverse() * where - RADAR.position) / RADAR.size * sim.field.size).clamp(
		Vector2i.ZERO, Vector2i.ONE * (sim.field.size - 1)
	)


func click_ui(code: String, mouse: int, shift := false) -> void:
	if mouse == MOUSE_BUTTON_LEFT:
		match code:
			"plan":
				begin_plan()
				return
			"execute", "cancel_plan":
				finish_plan(code == "execute")
				return
			"prev_battle", "next_battle":
				jump_battle(1 if code == "next_battle" else -1)
				return
			"freeze":
				frozen = not frozen
				return
			"cinema":
				set_cinematic(true)
				return
	if planning and (code in ["pause", "speed", "deploy", "repair", "sell", "clear_rally", "strike", "ability"] or code.begins_with("job:")):
		return
	if replay and not paused and not finished:
		if (
			code in ["repair", "sell", "deploy", "ability", "strike", "route", "clear_rally"]
			or code.begins_with("job:")
		):
			return
	if mouse == MOUSE_BUTTON_LEFT and hud_action(code, shift):
		return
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
		elif replay:
			return
		elif first() and first().mobile:
			if send_order(cell, "move", null, shift):
				reply("move")
		elif first() and (first().kind in C.PRODUCERS or first().kind == "hq"):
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
			issue({"op": "job", "kind": kind, "right": right})
	else:
		match code:
			"route":
				if routing:
					commit_route()
				else:
					start_route()
			"clear_rally":
				if first() and issue({"op": "rally", "id": first().id, "point": Vector2i(-1, -1)}):
					flash("Rally point cleared")
			"undo":
				if points:
					points.pop_back()
			"repair", "sell":
				cancel_route()
				mode = "" if mode == code else code
			"deploy":
				deploy()
			"strike":
				cancel_route()
				if base.strike_wait or not base.online(C.NATIONAL_BUILDING[base.nation]):
					flash("Keep the national facility powered to charge")
				else:
					mode = "" if mode == "strike" else "strike"
			"ability":
				use_ability()
			"speed":
				if not session:
					speed = (1 if speed >= 8 else speed * 2) if replay else (1 if speed == 3 else speed + 1)
			"pause", "resume":
				paused = not paused
				save_notice = ""
				confirm = ""
			"save", "save_exit":
				save_match(code == "save_exit")
			"quit", "restart":
				save_notice = ""
				if confirm != code:
					confirm = code
				elif code == "quit":
					issue({"op": "surrender"})
					paused = false
				else:
					leave.emit("replay" if replay else "play")
			"report":
				report.open_view("income")
			"play", "setup", "home", "replay", "lan":
				leave.emit(code)


func ability_status() -> String:
	if not base.has("barracks"):
		return "Build barracks to unlock"
	if base.boost:
		return "Active for %ds" % ceili(base.boost / 20.)
	if base.bonus:
		return "%d bonus loads left" % base.bonus
	if base.cooldown:
		return "Recharging   %ds" % ceili(base.cooldown / (30. if base.online("market") else 20.))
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
	elif not issue({"op": "ability"}):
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
	if issue({"op": "rally", "id": first().id, "point": cell}):
		mixer.say("rally", 0)
		flash(C.NAMES[first().kind] + " rally point set")
	else:
		flash(
			(
				"Choose explored open ground"
				if first().kind == "airport"
				else "Choose reachable ground for the rally point"
			)
		)


func select_matching(kind: String, additive: bool, everywhere := false) -> void:
	if not additive or (first() and not first().mobile):
		selected.clear()
	for u: E in sim.entities.values():
		if u.side != 0 or not u.mobile or u.aboard or u.id in selected or u.kind != kind:
			continue
		if everywhere or PLAY.has_point(world.project(u.pos, u.altitude + .4)):
			selected.append(u.id)


func classic_order(target: E, event: InputEventMouseButton) -> bool:
	var unit := first()
	if not bindings.classic or not unit or not unit.mobile:
		return false
	if event.ctrl_pressed or event.alt_pressed or not target or target.side != 0:
		return true
	if double_click or (event.shift_pressed and target.mobile):
		return false
	return (
		Match.Settlements.action(unit, target, sim) != ""
		or (target.kind in ["carrier", "transport"] and C.is_infantry(unit.kind))
		or (unit.kind == "miner" and target.kind == "refinery")
		or (unit.kind in C.PLANES and unit.home_id == target.id)
	)


func send_order(point: Vector2i, action: String, target: E, append: bool, facing := Vector2i.ZERO) -> bool:
	return issue(
		{
			"op": "group",
			"ids": selected.duplicate(),
			"point": point,
			"action": action,
			"target": target.id if target else 0,
			"append": append,
			"facing": facing
		}
	)


func field_click(event: InputEventMouseButton) -> void:
	if mode == "strike":
		var point := Vector2i(world.ground(pointer).round())
		if not sim.visible(0, point):
			flash("Choose a target in sight")
			return
		if issue({"op": "strike", "point": point}):
			mode = ""
		else:
			mode = ""
			flash("Strike unavailable. Check power and charge.")
		return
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
		if issue({"op": "place", "kind": kind, "tiles": tiles, "modular": modular}):
			mode = ""
		return
	if mode in ["sell", "repair"]:
		if target and target.side == 0 and not target.mobile and not target.site:
			if mode == "sell":
				if not issue({"op": "sell", "id": target.id}):
					flash("Cannot sell this building")
				update_selection()
			elif target.hp < target.max_hp:
				issue({"op": "repair", "id": target.id})
		return
	if dragging:
		if not event.shift_pressed or (first() and not first().mobile):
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
	if double_click and target and target.side == 0 and target.mobile:
		select_matching(target.kind, event.shift_pressed)
		reply("select")
		return
	if not replay and classic_order(target, event):
		give_order(event)
		return
	if not replay and not target and first() and first().kind in C.PRODUCERS and not event.shift_pressed:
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


func can_move(unit: E, p: Vector2i) -> bool:
	return unit.kind in C.FLYERS or sim.field.is_clear(p) or (sim.field.amphibious(unit.kind) and sim.field.at(p) == Match.Field.WATER)


func give_order(event: InputEventMouseButton) -> void:
	if replay or not first():
		return
	var facing := drag_vector() if first().mobile else Vector2i.ZERO
	var target := at(pointer) if not facing else null
	var p := target.cell() if target else Vector2i(world.ground(start if facing else pointer).round())
	var action := "move"
	if event.ctrl_pressed and event.alt_pressed:
		action = "escort"
	elif event.ctrl_pressed and event.shift_pressed:
		action = "advance"
	elif event.ctrl_pressed:
		action = "suppress"
	elif event.alt_pressed:
		action = "force"
	if not sim.field.bounds.has_point(p):
		return
	if target == first() and selected.size() == 1:
		return
	if first().kind in C.PRODUCERS or first().kind == "hq":
		rally_at(p)
		return
	if not first().mobile:
		return
	if action != "suppress" and not target and not can_move(first(), p):
		flash("Route blocked")
		return
	if target and target.garrison and not sim.hostile(0, target.side) and action == "move":
		if target.hp <= target.max_hp * C.EVACUATE_AT and first().kind != "engineer":
			flash("Send an engineer to repair this building")
			return
		if first().kind not in C.OCCUPANTS and first().kind != "engineer" and selected.size() == 1:
			flash("Send troops eligible to garrison this structure")
			return
	var voice := "attack" if action == "suppress" else "move"
	if target:
		if target.deposit and first().kind == "miner":
			voice = "mine"
		elif target.site and first().kind == "engineer":
			voice = "claim"
		elif sim.hostile(0, target.side) and not target.site:
			voice = "attack"
		p = target.cell()
	if not send_order(p, action, target, event.shift_pressed and action == "move", facing):
		return
	reply(voice)
	marker = Vector2(p)
	marker_until = Time.get_ticks_msec() + 550


func refresh_map() -> void:
	last_map = sim.tick
	radar_map.refresh(sim.field)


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


func draw_rank(u: E, point: Vector2, promotions: Array[Rect2]) -> void:
	var top := point - Vector2(0, 31 * world.zoom + 5 * u.rank + 4)
	var color := GOLD if u.rank == C.RANKS.size() - 1 else TEXT
	var age := (sim.tick - u.promoted_tick) / float(Match.HZ)
	if u.side == 0 and age < 1.5:
		var fade := clampf((1.5 - age) * 2., 0., 1.)
		var title := "%s  +%d%%" % [C.RANKS[u.rank].name, C.RANKS[u.rank].bonus]
		var y := top.y - 13 - age * 18
		var area := Rect2(top.x - 59, y - 20, 118, 28)
		for other in promotions:
			if area.intersects(other):
				return
		promotions.append(area)
		box(top.x - 57, y - 18, 114, 24, Color(INK, .9 * fade))
		label(title, top.x - 57, y, 17, Color(color, fade), true, 114, HORIZONTAL_ALIGNMENT_CENTER)


func range_target() -> E:
	if placing() or dragging:
		return null
	if hovering and C.defence_radius(hovering.kind) > 0 and sim.visible(0, hovering.cell()):
		return hovering
	var unit := first()
	return unit if unit and C.defence_radius(unit.kind) > 0 else null


func draw_defence_range(kind: String, origin: Vector2, enemy := false, valid := true) -> void:
	var radius := C.defence_radius(kind)
	var ring := world.ground_ring(origin, radius)
	var color := GREEN
	var title := "Range"
	var warning := ""
	if kind == "lookout":
		title = "Sight"
		color = GOLD
	elif kind == "bunker":
		title = "Ground"
	elif kind == "skyguard":
		title = "Air"
		color = Color("77cbff")
		var spare := base.projected_power(kind) if placing() else base.supply - base.demand
		if not enemy and valid and spare < 0:
			warning = "   /   Low power"
			color = GOLD
	if enemy or not valid:
		color = RED
	draw_colored_polygon(ring, Color(color, .075))
	ring.append(ring[0])
	draw_polyline(ring, Color(INK, .8), 4., true)
	draw_polyline(ring, color, 2., true)

	# Keep the readout on the rim, away from the footprint and cursor.
	title += "   %s cells" % String.num(radius, 1).trim_suffix(".0") + warning
	var width := HEAVY.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 26
	var centre := world.project(origin)
	var top := world.project(origin + Vector2.ONE.normalized() * -radius)
	var anchor := top if top.y >= 84 else centre * 2 - top
	if not PLAY.grow(-16).has_point(anchor):
		anchor = centre + Vector2(0, 54)
	if not PLAY.grow(-16).has_point(anchor):
		return
	var x := clampf(anchor.x - width * .5, 4, PLAY.end.x - width - 4)
	surface(Rect2(x, anchor.y - 14, width, 28), Color(INK, .96), 9, color)
	label(title, x, anchor.y + 6, 17, color, true, width, HORIZONTAL_ALIGNMENT_CENTER)


func draw_foundation(u: E, color: Color) -> void:
	# Keep the roof and runway clear by marking only the footprint corners.
	var half := Vector2(u.bounds.size) * .5
	var length := minf(.65, minf(half.x, half.y) * .6)
	for axis in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var corner: Vector2 = u.pos + half * axis
		var bracket := PackedVector2Array(
			[
				world.project(corner - Vector2(axis.x * length, 0)),
				world.project(corner),
				world.project(corner - Vector2(0, axis.y * length))
			]
		)
		draw_polyline(bracket, Color(INK, .7), 4., true)
		draw_polyline(bracket, color, 2., true)


func garrison_badge(u: E) -> Rect2:
	var top := world.project(u.pos, 2.55 if u.kind == "inn" else 3.76)
	return Rect2(top - Vector2(40, 17), Vector2(80, 28))


func strike_ring(point: Vector2, nation: int, color: Color, remaining: int) -> void:
	var radius: float = C.STRIKES[nation][1]
	var ring := world.ground_ring(point, radius)
	var progress := clampf(-remaining / float(Match.HZ), 0., 1.)
	draw_colored_polygon(ring, Color(color, .12 if remaining > 0 else .8 * (1. - progress)))
	ring.append(ring[0])
	draw_polyline(ring, color, 2., true)
	var center := world.project(point)
	if remaining > 0:
		var title := "%s   %ds" % [C.STRIKES[nation][0], ceili(remaining / float(Match.HZ))]
		label(title, center.x - 90, center.y - 20, 19, color, true, 180, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var fade := 1. - progress
		draw_polyline(world.ground_ring(point, maxf(.1, progress * radius)), Color(1, 1, 1, fade), 5.)
		if not Video.quality.effects:
			return
		match nation:
			C.Country.USA:
				var sky := center - Vector2(80, 1200)
				draw_line(sky, center, Color(.3, .85, 1., .5 * fade), 42. * fade + 1.)
				draw_line(sky, center, Color(1, 1, 1, fade), 10. * fade + 1.)
			C.Country.GERMANY:
				for i in 10:
					var bolt := PackedVector2Array([center])
					for j in range(1, 7):
						var angle := TAU * i / 10. + .14 * sin(i + j * 11. + sim.tick)
						bolt.append(world.project(point + Vector2.from_angle(angle) * radius * j / 6.))
					draw_polyline(bolt, Color(.45, .85, 1., fade), 2., true)
			C.Country.NORTH_KOREA, C.Country.MEXICO:
				for i in 12:
					var dust := world.project(point + Vector2.from_angle(i * 2.4) * progress * radius)
					draw_circle(dust, 16. * world.zoom, Color(.83, .69, .48, fade * .6))
			_:
				for i in 18:
					var age := progress * 1.6 - i * .035
					if age <= 0 or age >= 1:
						continue
					var offset := Vector2.from_angle(i * 2.4) * sqrt(i / 18.) * radius
					var blast := world.project(point + offset, age * 1.5)
					var size := (1. - age) * 36. * world.zoom
					draw_circle(blast, size, Color(1., .32, .05, 1. - age))
					draw_circle(blast, size * .62, Color(1., .93, .56, 1. - age))


func draw_field() -> void:
	if mode == "strike" and PLAY.has_point(pointer):
		var aim := world.ground(pointer).round()
		strike_ring(aim, base.nation, GOLD if sim.visible(0, Vector2i(aim)) else RED, 6 * Match.HZ)
	for strike in sim.strikes:
		var color := RED if sim.hostile(0, strike.side) else GOLD
		strike_ring(strike.point, strike.nation, color, strike.impact - sim.tick)
		if sim.tick >= strike.impact and last_sfx.get("strike", -1) < strike.impact:
			last_sfx.strike = strike.impact
			on_combat_sound("heavy", strike.point, 0., -5.)
	var ping: Dictionary = sim.pings.get(sim.seats[0].team, {})
	if ping and ping.until > sim.tick:
		var spot := world.project(ping.point)
		draw_arc(spot, 16 + sim.tick % 30, 0, TAU, 28, GOLD, 2.)
		label("Rally", spot.x - 22, spot.y - 24, 19, GOLD, true)
	for cell in sim.rules.drops:
		if sim.visible(0, cell):
			var at_drop := world.project(cell)
			portrait("crate", at_drop + Vector2.UP * 14 * world.zoom, 33 * world.zoom)
			draw_arc(at_drop, 18 * world.zoom, 0, TAU, 25, GOLD, 1.6, true)
			if at_drop.distance_to(pointer) < 32:
				tip = bindings.order_label() + " to collect supplies"
	var defence := range_target()
	if defence:
		draw_defence_range(defence.kind, defence.pos, sim.hostile(0, defence.side))
	var bounds := PLAY.grow(120)
	marks.sync(world, selected, hovering.id if hovering else -1)
	var promotions: Array[Rect2] = []
	var alpha := world.troops.timing.x
	for u in world.labels:
		var point := world.project(world.motion(u, alpha), lerpf(u.previous_altitude, u.altitude, alpha) + .03)
		if not bounds.has_point(point):
			continue
		var focus := drawn_selection.has(u.id)
		if u.mobile and u.side >= 0:
			# Keep every chevron. Coalesce overlapping promotion captions.
			if u.rank and u.side == 0 and u.promoted_tick >= 0 and sim.tick - u.promoted_tick < 30:
				draw_rank(u, point, promotions)
			if u.action in ["capture", "takeover", "demolish"] and (focus or u == hovering or u.hp < u.max_hp):
				label(str(int(100 * u.timer / 80)) + "%", point.x - 17, point.y - 31 * world.zoom - 5, 18, GREEN, true)
			continue
		if focus or u == hovering:
			var color := GREEN if focus else sim.tint(u.side)
			if not u.mobile and not u.deposit:
				draw_foundation(u, color)
			else:
				var radius := (.53 if u.mobile else .68) * 34 * world.zoom
				draw_set_transform(point, 0, Vector2(1, .58))
				draw_arc(Vector2.ZERO, radius, 0, TAU, 38, color, 2.1, true)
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
		if u.garrison and sim.visible(0, u.cell()):
			var owner := GREEN if u.side == 0 else sim.tint(u.side)
			var count := u.passengers.size()
			var slots: int = C.GARRISONS[u.kind]
			var badge := garrison_badge(u)
			var top := badge.position + Vector2(40, 17)
			var caption := "%d / %d" % [count, slots] if count else "Garrison"
			if u.hp <= u.max_hp * C.EVACUATE_AT:
				caption = "Repair"
				owner = GOLD
			surface(badge, Color(INK, .94), 7, owner)
			label(caption, top.x - 40, top.y + 2, 16, owner, true, 80, HORIZONTAL_ALIGNMENT_CENTER)
			if u.hp < u.max_hp:
				box(top.x - 34, top.y + 5, 68 * u.hp / u.max_hp, 2, owner)
		elif u.site or (u.deposit and u == hovering):
			var txt: String = C.NAMES[u.kind] if not u.deposit else str(u.cargo) + " credits"
			if u.kind == "workshop" and sim.field.shipyards.has(u.bounds.position):
				txt = "Shipyard"
			surface(Rect2(point.x - 54, point.y - 60, 108, 24), Color(INK, .88), 10)
			short_label(
				txt,
				point.x - 54,
				point.y - 42,
				108,
				17,
				TEXT if u.side < 0 else (sim.tint(u.side)),
				HORIZONTAL_ALIGNMENT_CENTER
			)
		elif not u.deposit and (focus or u == hovering or u.hp < u.max_hp):
			var y := point.y - (31 if u.mobile else 51) * world.zoom
			box(point.x - 23, y, 46, 6, INK)
			box(point.x - 22, y + 1, 44 * u.hp / u.max_hp, 4, sim.tint(u.side))
			if u.action in ["capture", "takeover", "demolish"] or u.repairing:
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
			if C.defence_radius(kind) > 0:
				draw_defence_range(kind, Vector2(p) + Vector2(size - Vector2i.ONE) * .5, false, valid)
			for x in size.x:
				for y in size.y:
					diamond(p + Vector2i(x, y), GREEN if valid else RED)
		if cells.size() > 1:
			tip = str(cells.size()) + " segments    +" + str((cells.size() - 1) * C.COST.wall) + " credits"
	elif dragging and left:
		draw_rect(Rect2(start, pointer - start).abs(), Color(GREEN, .15))
		draw_rect(Rect2(start, pointer - start).abs(), GREEN, false, 1.5)
	elif hovering and PLAY.has_point(pointer) and Time.get_ticks_msec() - hover_since > 370:
		tip = C.NAMES[hovering.kind] + "    " + C.TIPS.get(hovering.kind, "")
		if first() and Match.Settlements.action(first(), hovering, sim) == "restore":
			tip = bindings.order_label() + " to repair with an engineer"
		elif first() and Match.Settlements.action(first(), hovering, sim) == "takeover":
			tip = bindings.order_label() + " to capture " + C.NAMES[hovering.kind]
		elif hovering.garrison and not sim.hostile(0, hovering.side):
			tip = (
				C.NAMES[hovering.kind]
				+ "    /    "
				+ bindings.order_label()
				+ " with infantry, guards or pathfinders to enter"
			)
		elif hovering.kind == "workshop" and sim.field.shipyards.has(hovering.bounds.position):
			tip = "Shipyard   /   Capture for an amphibious carrier every 90 seconds"
		elif hovering.kind == "depot":
			if sim.hostile(0, hovering.side):
				tip = "Engineer sabotage takes 4s. Ground units on the span will be lost."
			else:
				tip = "Bridge open" if hovering.side != -1 else "Send an engineer to open a new crossing"
		elif first() and first().kind == "engineer" and hovering.site and hovering.side != 0:
			tip = bindings.order_label() + " to capture    /    " + tip
		elif hovering.kind == "pump" and hovering.side != 0:
			tip = "Capture with an engineer    /    " + tip
		elif first() and sim.hostile(0, hovering.side) and not hovering.site:
			tip = bindings.order_label() + " to attack    /    " + tip
	draw_scaled(draw_selection, selection_transform)
	if tip.is_empty() or order_drag:
		if not replay:
			draw_order_preview()


func draw_scaled(paint: Callable, transform: Transform2D) -> void:
	if transform == Transform2D.IDENTITY:
		paint.call()
		return
	var start_index := regions.size()
	var actual := pointer
	pointer = transform.affine_inverse() * pointer
	draw_set_transform_matrix(transform)
	paint.call()
	draw_set_transform_matrix(Transform2D.IDENTITY)
	pointer = actual
	for i in range(start_index, regions.size()):
		regions[i][0] = transform * (regions[i][0] as Rect2)


# HUD interactions pass through the keyboard handlers so local, LAN and
# campaign controls use exactly the same orders and command validation.
func hud_action(code: String, shift: bool) -> bool:
	if code.begins_with("key:"):
		var event := InputEventKey.new()
		event.keycode = int(code.get_slice(":", 1))
		event.pressed = true
		hotkey(event)
	elif code.begins_with("member:"):
		var id := int(code.get_slice(":", 1))
		if selected.has(id):
			cancel_route()
			if shift:
				selected.erase(id)
			else:
				selected = [id]
				reply("select")
	elif code.begins_with("page:"):
		squad_page = int(code.get_slice(":", 1))
	else:
		return false
	mixer.sound("tap", -16)
	return true


func short_label(
	value: String,
	x: float,
	y: float,
	width: float,
	size: int,
	tint: Color,
	align := HORIZONTAL_ALIGNMENT_LEFT
) -> void:
	# Most labels persist for hundreds of frames. Bound the cache for changing credits and timers.
	var key := [value, width, size]
	if not hud_sizes.has(key):
		while size > 14 and HEAVY.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
			size -= 1
		if hud_sizes.size() >= 512:
			hud_sizes.clear()
		hud_sizes[key] = size
	label(value, x, y, hud_sizes[key], tint, true, width, align)


func draw_health(x: float, y: float, width: float, ratio: float) -> void:
	box(x, y, width, 3, LINE)
	box(x, y, width * clampf(ratio, 0., 1.), 3, GREEN if ratio > .55 else (GOLD if ratio > .25 else RED))


func draw_groups() -> void:
	var x := 20
	for key in range(KEY_1, KEY_9 + 1):
		if not groups.has(key):
			continue
		var member: E
		var count := 0
		var health := 0.
		var total := 0.
		var active := true
		for id in groups[key]:
			var unit: E = sim.entities.get(id)
			if not unit or unit.side != 0 or unit.aboard:
				continue
			if not member:
				member = unit
			if not drawn_selection.has(id):
				active = false
			count += 1
			health += unit.hp
			total += unit.max_hp
		if not member:
			continue
		active = active and count == selected.size()
		var rect := Rect2(x, 731, 96, 45)
		var tint := GREEN if active else DIM
		surface(
			rect,
			Color("12343bfa") if active else Color(INK, .96),
			9,
			GREEN if active or rect.has_point(pointer) else LINE
		)
		label(str(key - KEY_0), x + 10, 757, 19, tint, true)
		portrait(member.kind, Vector2(x + 42, 750), 30)
		label(str(count), x + 59, 757, 19, TEXT, true, 27, HORIZONTAL_ALIGNMENT_RIGHT)
		draw_health(x + 8, 766, 80, health / total)
		region(
			rect,
			"key:" + str(key),
			"Group %d    /    Click to select    /    Double-click to centre" % [key - KEY_0]
		)
		x += 101


func draw_squad() -> void:
	var kinds := {}
	for id in selected:
		var unit: E = sim.entities.get(id)
		if unit:
			kinds[unit.kind] = kinds.get(unit.kind, 0) + 1
	var rows := PackedStringArray()
	for kind in kinds:
		rows.append("%d %s" % [kinds[kind], C.NAMES[kind]])
	var names := "    /    ".join(rows)
	label("%d units" % selected.size(), 38, 815, 24, TEXT, true)
	var pages := ceili(selected.size() / 10.)
	squad_page = clampi(squad_page, 0, pages - 1)
	label(
		"ROSTER   %d / %d" % [squad_page + 1, pages], 230, 814, 16, DIM, true, 160, HORIZONTAL_ALIGNMENT_RIGHT
	)
	short_label("    /    ".join(rows.slice(0, 3)), 38, 842, 353, 19, GREEN)
	if rows.size() > 3:
		var more := "   +%d types" % (rows.size() - 6) if rows.size() > 6 else ""
		short_label("    /    ".join(rows.slice(3, 6)) + more, 38, 865, 353, 17, TEXT)
	else:
		label("Click a portrait to select    /    Shift to remove", 38, 865, 16, DIM)
	region(Rect2(20, 784, 389, 98), "selection", names)
	var x := 668
	if pages > 1:
		button("page:" + str(posmod(squad_page - 1, pages)), "<", x, 784, 32, 98)
		x += 37
	for i in range(squad_page * 10, mini(selected.size(), (squad_page + 1) * 10)):
		var unit: E = sim.entities.get(selected[i])
		if not unit:
			continue
		var r := Rect2(x, 784, 54, 98)
		var over := r.has_point(pointer)
		surface(r, Color(PANEL if over else INK, .97), 9, GREEN if over else LINE)
		portrait(unit.kind, r.get_center() - Vector2(0, 3), 48)
		if unit.rank:
			for j in unit.rank:
				var p := Vector2(x + 27, 791 + j * 6)
				draw_polyline(PackedVector2Array([p + Vector2(-7, 4), p, p + Vector2(7, 4)]), GOLD, 2., true)
		var pct := unit.hp / unit.max_hp
		draw_health(x + 7, 869, 40, pct)
		region(
			r,
			"member:" + str(unit.id),
			"%s   /   %s   /   %d%% health" % [C.NAMES[unit.kind], C.RANKS[unit.rank].name, ceili(pct * 100)]
		)
		x += 58
	if pages > 1:
		button("page:" + str((squad_page + 1) % pages), ">", x, 784, 32, 98)


func draw_order_button(code: String, key: Key, title: String, x: int, y: int, active := false) -> void:
	var r := Rect2(x, y, 118, 46)
	var over := r.has_point(pointer)
	surface(r, GREEN if active else (LINE if over else Color(INK, .96)), 9, GREEN if over else LINE)
	var shortcut := bindings.name_for(key)
	if key == KEY_BACKSPACE:
		shortcut = "Bksp"
	var offset := 51 if shortcut.length() > 1 else 37
	short_label(
		shortcut, x + 5, y + 29, offset - 8, 18, INK if active else GREEN, HORIZONTAL_ALIGNMENT_CENTER
	)
	short_label(title, x + offset, y + 29, 115 - offset, 19, INK if active else TEXT)
	region(r, code if code else "key:" + str(key))


func draw_selection() -> void:
	draw_groups()
	var u := first()
	if not u:
		return
	var card := Rect2(20, 784, 390, 98)
	surface(card, Color(INK, .96), 12, LINE, true)
	if selected.size() > 1:
		draw_squad()
	else:
		squad_page = 0
		draw_unit_card(u, card)
	if u.mobile:
		draw_order_button(
			"route", KEY_ENTER if routing else KEY_Z, "Go" if routing else "Route", 418, 836, routing
		)
		if routing:
			draw_order_button("undo", KEY_BACKSPACE, "Undo", 542, 836)
		elif u.kind in ["mcv", "jet", "transport", "carrier"]:
			var title := "Deploy" if u.kind == "mcv" else ("Recall" if u.kind == "jet" else "Unload")
			draw_order_button("deploy", KEY_D, title, 542, 836, u.kind == "mcv")
		else:
			draw_order_button("", KEY_X, "Scatter", 542, 836)
		draw_order_button("", KEY_S, "Stop", 418, 784)
		if u.kind in C.PLANES or u.kind in ["mcv", "miner"]:
			draw_order_button("", KEY_F, "Follow", 542, 784, follow)
		else:
			draw_order_button("", KEY_G, "Guard", 542, 784)
	if u.rally.x >= 0:
		button("clear_rally", "Clear rally", 420, 820, 130, 44)
	if u.garrison:
		draw_order_button("deploy", KEY_D, "Evacuate", 421, 820, true)
	elif u.kind == "hq" and sim.rules.repack:
		draw_order_button("deploy", KEY_D, "Repack", 565, 820)


func draw_unit_card(u: E, card: Rect2) -> void:
	var sub: String = C.TIPS.get(u.kind, "")
	if u.garrison:
		sub = "%d / %d inside" % [u.passengers.size(), C.GARRISONS[u.kind]]
	elif u.kind == "workshop" and sim.field.shipyards.has(u.bounds.position):
		sub = "Carrier in %ds   /   Vehicle repairs" % (90 - (sim.tick - u.captured_tick) / Match.HZ % 90)
	elif u.kind == "airport":
		var left_ticks := (
			Match.Settlements.AIRPORT_INTERVAL
			- (sim.tick - u.captured_tick) % Match.Settlements.AIRPORT_INTERVAL
		)
		sub = "Drop in %ds   /   Click open ground" % ceili(float(left_ticks) / Match.HZ)
	elif u.kind == "depot":
		sub = "Bridge open"
	elif u.kind == "skywatch":
		sub = "Full map online" if base.skywatch_online() else "Restore power for full vision"
	elif u.kind == "engineer":
		sub = bindings.order_label() + " to repair or capture"
	elif u.kind == "mcv":
		sub = "Press %s to deploy" % bindings.name_for(KEY_D)
	elif u.kind == "miner":
		sub = "%s    /    %d credits" % [u.action.capitalize(), u.cargo]
	elif u.kind == "airfield":
		var used := 0
		for plane: E in sim.entities.values():
			if plane.home_id == u.id:
				used += 1
		sub = "%d / %d bays   /   Left-click to set rally" % [used, C.AIRFIELD_BAYS]
	elif u.kind in C.PRODUCERS:
		sub = "Left-click ground to " + ("move" if u.rally.x >= 0 else "set") + " the rally flag"
	elif u.kind == "jet":
		sub = "%s   /   %d charges" % [u.action.capitalize(), u.rounds]
		if u.action == "service":
			sub = "Servicing   %ds" % ceili(u.timer / 20.)
			if not base.has("airfield"):
				sub = "Build an airfield to resume service"
			elif base.supply < base.demand:
				sub = "Restore power to resume service"
	elif u.kind in ["carrier", "transport"]:
		sub = "%d / 4 aboard" % u.passengers.size()
	var show_rank := u.mobile and C.DAMAGE.has(u.kind)
	region(card, "selection", sub if u.kind == "mcv" else C.TIPS.get(u.kind, ""))
	portrait(u.kind, Vector2(67, 833), 77)
	short_label(C.NAMES[u.kind], 116, 814 if show_rank else 822, 275, 24, TEXT)
	if show_rank:
		var rank: Dictionary = C.RANKS[u.rank]
		var status: String = rank.name
		if u.rank > 0:
			status += "   +%d%% damage" % rank.bonus
		label(status, 116, 836, 17, GOLD if u.rank else DIM, true)
		var progress := "%d kills" % u.combat_kills
		if u.rank + 1 < C.RANKS.size():
			var next: Dictionary = C.RANKS[u.rank + 1]
			progress = "%d/%d to %s" % [u.combat_kills, next.kills, next.name]
		label(progress, 116, 836, 16, DIM, false, 275, HORIZONTAL_ALIGNMENT_RIGHT)
	short_label(sub, 116, 857 if show_rank else 851, 275, 17, DIM)
	draw_health(116, 868, 275, u.hp / u.max_hp)


func map_point(p: Vector2) -> Vector2:
	return sidebar * radar_point(p)


func radar_point(p: Vector2) -> Vector2:
	return (
		RADAR.position
		+ (
			(p.clamp(Vector2.ZERO, Vector2.ONE * (sim.field.size - 1)) + Vector2.ONE * .5)
			* RADAR.size
			/ sim.field.size
		)
	)


# Radar contacts follow simulation positions. Reuse them across render frames
# while the camera, selection and sweep keep updating independently.
func refresh_contacts(active: bool) -> void:
	contact_tick = sim.tick
	contact_radar = active
	other_contacts.clear()
	var count := 0
	var scale_factor := RADAR.size / sim.field.size
	var origin := RADAR.position + scale_factor * .5
	if sim.entities.size() > ground_dots.instance_count:
		ground_dots.instance_count = nearest_po2(sim.entities.size())
	var colors: Array[Color] = []
	var hostile: Array[bool] = []
	var revealed: Array[bool] = []
	for side in sim.players.size():
		colors.append(sim.tint(side))
		hostile.append(sim.hostile(0, side))
		revealed.append(sim.rules.reveal_survivors(sim.players[side]))
	for u: E in sim.entities.values():
		if u.aboard:
			continue
		if not u.mobile or u.flyer or u.side < 0:
			other_contacts.append(u)
			continue
		if hostile[u.side] and not (active and world.can_see(u)):
			if not revealed[u.side] or not sim.rules.is_objective(u):
				continue
		ground_dots.set_instance_transform_2d(count, Transform2D(0., origin + u.pos * scale_factor))
		ground_dots.set_instance_color(count, colors[u.side])
		count += 1
	ground_dots.visible_instance_count = count


func draw_radar() -> void:
	var active := base.radar_online() or 0 in sim.eliminated
	var endgame := false
	for side in range(1, sim.players.size()):
		if (
			sim.hostile(0, side)
			and side not in sim.eliminated
			and sim.rules.reveal_survivors(sim.players[side])
		):
			endgame = true
			break
	surface(RADAR.grow(5), BG, 7, LINE)
	draw_texture_rect(radar, RADAR, false)
	if active:
		var scan := fmod((sim.tick + elapsed * 20) / 100., 1.) * RADAR.size.y
		for i in 10:
			var y := RADAR.position.y + fposmod(scan - i * 2, RADAR.size.y)
			box(RADAR.position.x, y, RADAR.size.x, 2, Color(GREEN, .19 - i * .018))
	# Keep objectives, structures and aircraft visible above ground formations.
	if contact_tick != sim.tick or contact_radar != active:
		refresh_contacts(active)
	if ground_dots.visible_instance_count > 0:
		draw_multimesh(ground_dots, contact_dot)
	for u in other_contacts:
		var contact := (
			sim.hostile(0, u.side)
			and sim.rules.reveal_survivors(sim.players[u.side])
			and sim.rules.is_objective(u)
		)
		if sim.hostile(0, u.side) and not u.site and not u.garrison:
			var near_hq := (
				not u.mobile
				and u.pos.distance_squared_to(sim.field.starts[sim.seats[u.side].spawn]) <= 17. * 17.
			)
			if not contact and not near_hq and (not active or not world.can_see(u)):
				continue
		var pos := radar_point(u.pos)
		var color := (
			ORANGE
			if u.deposit
			else (
				TEXT
				if u.side < 0 or ((u.site or u.garrison) and not sim.visible(0, u.cell()))
				else (sim.tint(u.side))
			)
		)
		if contact:
			color = sim.tint(u.side)
		if u.garrison and not contact and (u.side == -1 or not sim.visible(0, u.cell())):
			draw_rect(Rect2(pos - Vector2.ONE * 2, Vector2.ONE * 4), Color(TEXT, .8), false, 1.)
		elif u.kind == "pump":
			draw_circle(pos, 5, INK)
			draw_circle(pos, 3, GOLD if u.side < 0 else color)
		elif u.kind == "hospital":
			draw_line(pos - Vector2(4, 0), pos + Vector2(4, 0), color, 3.)
			draw_line(pos - Vector2(0, 4), pos + Vector2(0, 4), color, 3.)
		elif u.kind in C.FLYERS:
			draw_colored_polygon(
				PackedVector2Array([pos + Vector2(0, -4), pos + Vector2(4, 3), pos + Vector2(-4, 3)]), color
			)
		elif u.deposit or u.mobile:
			var radius := 3.5 if u.deposit else 2.5
			draw_texture_rect(contact_dot, Rect2(pos - Vector2.ONE * radius, Vector2.ONE * radius * 2), false, color)
		else:
			draw_rect(Rect2(pos - Vector2.ONE * 3, Vector2.ONE * 6), color)
	for id in selected:
		var chosen: E = sim.entities.get(id)
		if chosen and not chosen.aboard:
			draw_arc(radar_point(chosen.pos), 5, 0, TAU, 16, TEXT, 1.1)
	for cell in sim.rules.drops:
		if not sim.visible(0, cell):
			continue
		var supply := radar_point(cell)
		draw_rect(Rect2(supply - Vector2.ONE * 3, Vector2.ONE * 6), GOLD)
	for strike in sim.strikes:
		var tint := RED if sim.hostile(0, strike.side) else GOLD
		draw_arc(radar_point(strike.point), 7 + sim.tick % 12, 0, TAU, 24, tint, 2.)
	var corners := PackedVector2Array()
	for p in [Vector2.ZERO, Vector2(1336, 0), Vector2(1336, 900), Vector2(0, 900), Vector2.ZERO]:
		corners.append(radar_point(world.ground(p)))
	draw_polyline(corners, TEXT, 1.35, true)
	# The start marker is public. Only live vision reveals a relocated HQ.
	var over_marker := false
	for side in range(1, sim.players.size()):
		if side in sim.eliminated or sim.rules.reveal_survivors(sim.players[side]):
			continue
		var home: Vector2i = sim.field.starts[sim.seats[side].spawn]
		if base.skywatch_online():
			var mcv := sim.find(side, "mcv")
			home = mcv.cell() if mcv else sim.players[side].home
		var headquarters := radar_point(home)
		var color := sim.tint(side)
		var diamond_points := PackedVector2Array()
		for corner in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
			diamond_points.append(headquarters + corner * 8.)
		var pulse := fmod((sim.tick + elapsed * Match.HZ) / 48., 1.)
		draw_arc(headquarters, 8. + 7. * pulse, 0, TAU, 32, Color(color, .7 * (1. - pulse)), 1.4, true)
		draw_colored_polygon(diamond_points, INK)
		draw_polyline(diamond_points, color, 2., true)
		draw_circle(headquarters, 3., color)
		if headquarters.distance_to(pointer) < 13:
			over_marker = true
			tip = (
				("Ally   /   " if sim.allied(0, side) else "Opponent   /   ")
				+ C.NATIONS[sim.players[side].nation][0]
			)
	var signal_data: Dictionary = sim.pings.get(sim.seats[0].team, {})
	if signal_data and signal_data.until > sim.tick:
		draw_arc(radar_point(signal_data.point), 8 + sim.tick % 20 * .55, 0, TAU, 25, GOLD, 2.)
	if first() and first().rally.x >= 0:
		var flag := radar_point(Vector2(first().rally))
		draw_line(radar_point(first().pos), flag, GREEN, 1.5, true)
		draw_circle(flag, 4, INK)
		draw_circle(flag, 2.6, GREEN)
	if first() and first().mobile:
		var prev := radar_point(first().pos)
		var route := points.duplicate() if routing else first().waypoints.duplicate()
		if not routing and first().destination.x >= 0:
			route.push_front(first().destination)
		for waypoint in route:
			var to := radar_point(Vector2(waypoint))
			draw_line(prev, to, GREEN, 1.4, true)
			draw_circle(to, 2, TEXT)
			prev = to
	var status := (
		"RADAR LIVE"
		if active
		else (
			"LOW POWER"
			if base.has("radar") or base.has("ops")
			else "MAP   /   %s  RADAR" % bindings.name_for(KEY_W)
		)
	)
	if base.skywatch_online():
		status = "SKYWATCH"
	if endgame:
		status = "SURVIVORS"
	surface(Rect2(1359, 79, 103 if active else 135, 21), Color(INK, .94), 7)
	draw_circle(Vector2(1369, 89), 3, GREEN if active else DIM)
	short_label(status, 1378, 95, 82 if active else 114, 15, GREEN if active else DIM)
	region(
		RADAR,
		"map",
		(
			"Drag to navigate    /    Right-click to move    /    Alt + click to signal allies"
			if not over_marker
			else ""
		)
	)


# Sample cumulative receipts once per game second. A receding 60-second
# window catches interruptions without including sales or refunds.
func income_per_minute() -> int:
	var second := sim.tick / Match.HZ
	var total := base.earned + base.oil_income
	if second < income_second:
		income_samples.clear()
	if second != income_second:
		income_second = second
		income_samples[second] = total
		var stamps := income_samples.keys()
		for i in stamps.size() - 1:
			if stamps[i + 1] > second - 60:
				break
			income_samples.erase(stamps[i])
	var first_sample: int = income_samples.keys().front()
	return maxi(0, total - int(income_samples[first_sample])) if second >= 60 else total


func power_preview(kind: String) -> String:
	var building := "refinery" if kind == "modular" else kind
	if not C.DEMAND.has(building) and not Base.GENERATION.has(building):
		return ""
	var spare := base.projected_power(building)
	if spare >= 0:
		return "%d power spare" % spare
	var warning := "%d power short" % -spare
	if base.radar_online() or building in ["radar", "ops", "skywatch"]:
		warning += "   /   Radar offline"
	return warning


func draw_sidebar() -> void:
	var height := 900. / sidebar.y.y
	box(1336, 0, 264, height, Color("0a1421f9"))
	box(1336, 0, 1, height, LINE)
	var power := GREEN if base.supply >= base.demand else RED
	draw_arc(Vector2(1357, 26), 8, 0, TAU, 24, GOLD, 2, true)
	draw_circle(Vector2(1357, 26), 3, GOLD)
	short_label(str(base.cash), 1374, 35, 91, 30, TEXT)
	short_label("+%d / min" % income_per_minute(), 1349, 56, 122, 18, GOLD)
	box(1478, 14, 1, 43, LINE)
	var bolt := PackedVector2Array(
		[
			Vector2(1498, 17),
			Vector2(1489, 29),
			Vector2(1495, 29),
			Vector2(1493, 38),
			Vector2(1503, 25),
			Vector2(1497, 25)
		]
	)
	draw_colored_polygon(bolt, power)
	short_label("%d / %d" % [base.demand, base.supply], 1507, 34, 81, 19, power, HORIZONTAL_ALIGNMENT_RIGHT)
	if base.supply < base.demand:
		label("LOW POWER", 1489, 55, 16, RED, true, 98, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		box(1491, 47, 96, 5, LINE)
		box(1491, 47, 96 * minf(1., float(base.demand) / maxi(base.supply, 1)), 5, power)
	region(
		Rect2(1480, 4, 116, 58),
		"power_info",
		(
			"Power used / available    •    %d spare" % (base.supply - base.demand)
			if base.supply >= base.demand
			else "Power shortfall    •    Add %d power" % (base.demand - base.supply)
		)
	)
	region(
		Rect2(1344, 4, 130, 58),
		"cash_info",
		(
			"Ore and oil receipts over the last minute    •    Oil +%d every 5s"
			% [base.counts.get("pump", 0) * Base.OIL_PAYOUT]
		)
	)
	draw_radar()
	draw_ability()
	draw_tabs()
	var items := base.items(tab)
	for i in items.size():
		draw_job(items[i], i)
	var bottom := height - 900.
	if bottom >= 90:
		box(1348, 799, 238, 1, LINE)
		short_label(C.NATIONS[base.nation][0], 1348, 833, 235, 24, TEXT)
		short_label(
			C.NAMES[C.NATIONAL_UNIT[base.nation]] + "   /   " + C.NAMES[C.NATIONAL_BUILDING[base.nation]],
			1348,
			863,
			235,
			19,
			GOLD
		)
		if bottom > 150:
			short_label("SITES HELD", 1348, 913, 235, 18, DIM)
			short_label("Oil pumps    " + str(base.counts.get("pump", 0)), 1348, 945, 235, 23, GREEN)
			short_label(
				"Power stations    " + str(base.counts.get("substation", 0)), 1348, 977, 235, 23, GREEN
			)
	box(1348, 799 + bottom, 238, 1, LINE)
	button("repair", bindings.name_for(KEY_K) + "   Repair", 1347, 806 + bottom, 117, 36, mode == "repair")
	button("sell", bindings.name_for(KEY_L) + "   Sell", 1471, 806 + bottom, 117, 36, mode == "sell")
	button("pause", "Esc   Menu" if session else "Esc   Pause", 1347, 850 + bottom, 117, 36)
	if session:
		label("LAN   1x", 1494, 876 + bottom, 20, GREEN, true)
	else:
		button("speed", str(speed) + "x   Speed", 1471, 850 + bottom, 117, 36)


func draw_ability() -> void:
	var nation: Array = C.NATIONS[base.nation]
	var status := ability_status()
	var ready := status.is_empty()
	var r := Rect2(1346, 312, 242, 52)
	var facility: String = C.NATIONAL_BUILDING[base.nation]
	if base.has(facility):
		var power: Array = C.STRIKES[base.nation]
		var charged := not base.strike_wait and base.online(facility)
		var countdown := "Ready" if charged else "%ds" % ceili(base.strike_wait / float(Match.HZ))
		if not base.online(facility):
			countdown = "Low power"
		var ability_rect := Rect2(1346, 312, 242, 25)
		surface(ability_rect, PANEL, 5, GREEN if ready else LINE)
		short_label(bindings.name_for(KEY_A) + "  " + nation[2], 1353, 330, 142, 16, TEXT)
		short_label("Ready" if ready else status, 1498, 330, 85, 15, GREEN if ready else DIM)
		region(ability_rect, "ability", nation[3] + "    " + status)
		var strike_rect := Rect2(1346, 339, 242, 25)
		surface(strike_rect, PANEL, 5, GOLD if charged else LINE)
		short_label(power[0], 1353, 357, 142, 16, GOLD)
		short_label(countdown, 1498, 357, 85, 15, GOLD if charged else DIM)
		region(strike_rect, "strike", power[2] + "   Target visible ground. Six seconds to impact.")
		return
	var accent := GREEN if ready else DIM
	surface(r, Color("143b3c") if ready else PANEL, 9, accent if r.has_point(pointer) or ready else LINE)
	short_label(nation[2], 1358, 334, 176, 21, TEXT)
	short_label("Click to activate" if ready else status, 1358, 353, 177, 16, accent)
	surface(Rect2(1545, 322, 33, 31), accent if ready else BG, 7, accent)
	short_label(
		bindings.name_for(KEY_A), 1545, 344, 33, 20, INK if ready else accent, HORIZONTAL_ALIGNMENT_CENTER
	)
	if base.cooldown:
		box(1356, 360, 221 * (1. - base.cooldown / (120. * Match.HZ)), 2, GREEN)
	region(r, "ability", "%s    •    Passive    %s" % [nation[3], C.PASSIVE[base.nation]])


func job_status(job: Dictionary, line: int) -> String:
	if job.held:
		return "Held"
	if base.missing(job.kind):
		return "Locked"
	if job.progress == job.total:
		return "Ready" if line < 2 else "Waiting"
	if base.demand > base.supply and not base.has("thermal") and line == 4:
		return "Power"
	if base.starved and base.cash < ceili(float(C.COST[job.kind]) * 2 / job.total):
		return "Funds"
	return ""


func draw_tabs() -> void:
	for i in C.TABS.size():
		var x := 1344 + i * 49
		var r := Rect2(x, 370, 48, 48)
		var active := i == tab
		var ink := GREEN if active else (TEXT if r.has_point(pointer) else DIM)
		if active or r.has_point(pointer):
			surface(r, Color("183439") if active else PANEL, 7)
		var job := base.current(i)
		var hint: String = C.TABS[i].substr(2)
		var key: String = bindings.name_for([KEY_Q, KEY_W, KEY_E, KEY_R, KEY_Y][i])
		short_label(key, x + 3, 387, 21 if job else 42, 15, ink, HORIZONTAL_ALIGNMENT_CENTER)
		label(C.TABS[i].substr(2), x, 406, 16, ink, true, 48, HORIZONTAL_ALIGNMENT_CENTER)
		if job:
			var state := job_status(job, i)
			var accent := GOLD if state and state != "Ready" else GREEN
			var fill: float = float(job.progress) / job.total
			box(x + 3, 412, 42, 3, LINE)
			box(x + 3, 412, 42 * fill, 3, accent)
			label(
				"✓" if state == "Ready" else str(base.queues[i].size()),
				x + 23,
				387,
				16,
				accent,
				true,
				20,
				HORIZONTAL_ALIGNMENT_CENTER
			)
			hint = (
				"%s    •    %s    •    %d queued"
				% [C.NAMES[job.kind], state if state else "%d%%" % [fill * 100], base.queues[i].size()]
			)
		elif active:
			box(x + 4, 412, 40, 2, GREEN)
		region(r, "tab" + str(i), hint)


func portrait(kind: String, centre: Vector2, span: float, locked := false) -> void:
	var western := world.uses_western_art(0)
	var clip := world.art.bounds(kind, western)
	if clip.is_empty():
		kind = C.archetype(kind)
		clip = world.art.bounds(kind, western)
	if clip.is_empty():
		return
	var source := Rect2(clip[0], clip[1], clip[2] - clip[0], clip[3] - clip[1])
	var fitted := source.size * (span / maxf(source.size.x, source.size.y))
	draw_texture_rect_region(
		world.art.sheet(kind, western),
		Rect2(centre - fitted * .5, fitted),
		source,
		Color(.66, .71, .79) if locked else Color.WHITE
	)


func draw_job(kind: String, index: int) -> void:
	var x := 1346 + (index % 2) * 122
	var y := 425 + (index / 2) * 94
	var r := Rect2(x, y, 117, 89)
	var missing := base.missing(kind)
	var job := base.current(tab)
	var active: bool = job and job.kind == kind
	var state := job_status(job, tab) if active else ""
	var count := 0
	for q in base.queues[tab]:
		if q.kind == kind:
			count += 1
	var special := kind in [base.landmark, C.NATIONAL_UNIT[base.nation], C.NATIONAL_BUILDING[base.nation]]
	var hover := r.has_point(pointer)
	var tint := GOLD if special else GREEN
	var panel := Color("142131") if missing else Color("21374b")
	if active:
		panel = Color("16423e") if state in ["", "Ready"] else Color("493322")
	var edge := tint if active or hover or mode == kind else (Color("786046") if special else LINE)
	surface(r, panel.lightened(.08) if hover else panel, 8, edge)
	var center_icon := Vector2(x + 34, y + 33)
	var hint: String = C.TIPS.get(kind, "")
	var preview := power_preview(kind)
	if preview:
		hint = "After placement   /   %s    •    " % preview + hint
	if kind == C.NATIONAL_BUILDING[base.nation]:
		hint += "   /   " + C.STRIKES[base.nation][0] + " after 180s"
	if sim.field.amphibious(kind):
		hint = "Crosses open water. Beach it to unload four troops."
	if C.defence_radius(kind) > 0:
		hint += "    •    Range %s" % String.num(C.defence_radius(kind), 1)
	if active:
		var fill: float = float(job.progress) / job.total
		var accent := GREEN if state in ["", "Ready"] else GOLD
		draw_arc(center_icon, 27, -PI / 2, 1.5 * PI, 36, LINE, 2., true)
		if fill > 0.:
			draw_arc(center_icon, 27, -PI / 2, TAU * fill - PI / 2, 36, accent, 2.5, true)
		if state.is_empty():
			var angle := TAU * fill - PI / 2.
			draw_circle(center_icon + Vector2.from_angle(angle) * 27, 2.8, TEXT)
		short_label(
			state if state else "%d%%" % [fill * 100],
			x + 62,
			y + 29,
			49,
			17,
			accent,
			HORIZONTAL_ALIGNMENT_RIGHT
		)
		var sub := (
			"×%d" % count if count > 1 else "%ds" % ceili(float(job.total - job.progress) / (2 * Match.HZ))
		)
		if state == "Ready":
			sub = "Place"
		short_label(sub, x + 63, y + 49, 47, 16, TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
		hint = (
			("Click to place" if state == "Ready" else "Right-click to hold or cancel") + "    •    " + hint
		)
	else:
		short_label(
			str(C.COST[kind]), x + 62, y + 28, 48, 19, DIM if missing else GOLD, HORIZONTAL_ALIGNMENT_RIGHT
		)
		var sub := "×%d" % count if count else "%ds" % C.SECONDS[kind]
		if missing:
			sub = "Built" if missing == "Already built" else "Locked"
		short_label(sub, x + 62, y + 48, 48, 16, GREEN if count else DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	if missing:
		hint = (missing if missing == "Already built" else "Requires " + missing) + "    •    " + hint
	elif not active and job and tab < 2:
		hint = "Complete %s first    •    " % C.NAMES[job.kind] + hint
	if special:
		hint = (
			("Faction landmark" if kind == base.landmark else C.NATIONS[base.nation][0]) + "    •    " + hint
		)
	portrait(kind, center_icon, 48 if active else 59, not missing.is_empty())
	short_label(C.NAMES[kind], x + 4, y + 79, 109, 17, DIM if missing else TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	region(r, "job:" + kind, hint)


func draw_dialog() -> void:
	draw_rect(Rect2(0, 0, 1600, 900), Color("040c12b8"))
	regions.clear()
	surface(Rect2(492, 171, 616, 558), INK, 18, LINE, true)
	var title := "LAN MENU" if session else "PAUSED"
	if finished:
		title = "REPLAY ERROR" if mismatch else ["VICTORY", "DEFEAT", "DRAW"][sim.winner]
	label(title, 536, 261, 66, TEXT, true)
	label(C.MAPS[options.map].name + "    /    " + clock_text(), 540, 302, 23, DIM)
	if finished:
		if disconnected or mismatch or (recording and not saved):
			short_label(
				(
					disconnected
					if disconnected
					else (
						"Recording no longer matches this version"
						if mismatch
						else "Could not save this replay"
					)
				),
				540,
				335,
				520,
				18,
				ORANGE
			)
		if report.frames and not (session and not session.hosting):
			button("report", "Final moments  /  Stats", 813, 272, 259, 42)
		if sim.players.size() > 2:
			for i in sim.players.size():
				var b := sim.players[i]
				var y := 359 + 46 * (i / 2)
				var x := 536 + 268 * (i % 2)
				var role := "You" if i == 0 else ("LAN" if session and i == 1 else "AI " + str(i))
				var name: String = (
					Match.Roster.LETTERS[sim.seats[i].team]
					+ "    "
					+ role
					+ "   /   "
					+ C.NATIONS[b.nation][0]
				)
				short_label(name, x, y, 246, 20, sim.tint(i).lightened(.35))
				short_label(
					"%d earned   /   %d kills" % [b.earned + b.oil_income, b.kills], x, y + 18, 240, 16, DIM
				)
		for side in 2 if sim.players.size() == 2 else 0:
			var b := sim.players[side]
			var y := 366 + side * 96
			var role := ("LAN" if session else "AI") if side else "YOU"
			short_label(C.NATIONS[b.nation][0] + "    /    " + role, 540, y, 510, 24, RED if side else GREEN)
			var values := [
				b.earned, b.oil_income, b.produced[0] + b.produced[1] + b.produced[2], b.captured, b.kills
			]
			for i in 5:
				var x := 540 + i * 106
				label(["ORE", "OIL", "UNITS BUILT", "CAPTURES", "KILLS"][i], x, y + 25, 16, DIM, true)
				short_label(str(values[i]), x, y + 50, 95, 23, TEXT)
		if session:
			button("lan", "RETURN TO LOBBY", 540, 560, 520, 56, true)
		else:
			button(
				"replay" if replay else "play",
				"WATCH AGAIN" if replay else "REMATCH",
				540,
				560,
				283 if saved else 520,
				56,
				true
			)
			if saved:
				button("replay", "WATCH REPLAY", 840, 560, 220, 56)
			button("setup", "CHANGE SETUP", 540, 632, 250, 50)
		button("home", "MENU", 810, 632, 250, 50)
	else:
		sliders(540, 348, 520)
		var help := save_notice
		if session:
			help = "The match continues while this menu is open"
		elif not help:
			help = "%s   Ability     /     %s   Deploy     /     %s   Stop     /     %s   Home" % [
				bindings.name_for(KEY_A), bindings.name_for(KEY_D),
				bindings.name_for(KEY_S), bindings.name_for(KEY_H)
			]
		short_label(help, 540, 522, 520, 19, GOLD if save_notice else DIM)
		if session or replay:
			button("resume", "RESUME", 540, 560, 520, 56, true)
		else:
			button("resume", "RESUME", 540, 560, 161, 56, true)
			button("save", "REPLACE" if confirm == "save" else "SAVE", 713, 560, 140, 56)
			button("save_exit", "REPLACE & EXIT" if confirm == "save_exit" else "SAVE & EXIT", 865, 560, 195, 56)
		if not session:
			button("restart", "CONFIRM RESTART" if confirm == "restart" else "RESTART", 540, 632, 250, 50)
		if 0 in sim.eliminated and not replay:
			button("home", "LEAVE MATCH", 810, 632, 250, 50)
		elif replay:
			button("home", "END REPLAY", 810, 632, 250, 50)
		else:
			button("quit", "CONFIRM" if confirm == "quit" else "SURRENDER", 810, 632, 250, 50)


func clock_text() -> String:
	return "%02d:%02d" % [sim.tick / 1200, (sim.tick / 20) % 60]


func opening_hint() -> String:
	if base.has("mcv"):
		if not first() or first().kind != "mcv":
			return "Select your construction vehicle to deploy"
		return "Deploy your construction vehicle   [%s]" % bindings.name_for(KEY_D)
	var powered := base.has("power") or base.has("thermal")
	if powered and base.has("refinery") and base.has("barracks"):
		return ""
	var job := base.current(0)
	if job:
		# There is only one construction slot. Finish it before suggesting another building.
		var action := "resume" if job.held else "place"
		if job.held or job.progress == job.total:
			return "Click %s in Base [%s] to %s it" % [C.NAMES[job.kind], bindings.name_for(KEY_Q), action]
		return ""
	if not powered:
		return "Build and place a power plant   [%s]" % bindings.name_for(KEY_Q)
	if not base.has("refinery"):
		return "Build an ore refinery to start mining"
	return "Build barracks to train troops"


func _draw() -> void:
	# Index the selection for building labels, orders and the sidebar.
	drawn_selection.clear()
	for id in selected:
		drawn_selection[id] = true
	regions.clear()
	tip = ""
	if seeking:
		surface(Rect2(525, 410, 550, 62), INK, 12, LINE)
		label("Seeking    %d%%     /     Esc to cancel" % (100 * seeking.tick / maxi(1, seek_tick)), 550, 450, 23, TEXT)
		return
	if cinematic and not paused and not finished:
		return
	draw_field()
	if planning:
		draw_plan()
	draw_scaled(draw_sidebar, sidebar)
	surface(Rect2(20, 20, 251, 43), Color(INK, .93), 14, LINE, true)
	draw_circle(Vector2(39, 41), 4, GREEN)
	short_label(C.MAPS[options.map].name.to_upper(), 53, 49, 145, 21, TEXT)
	label(clock_text(), 205, 48, 20, DIM)
	if not session and not replay and not planning and not finished and not paused:
		button("plan", "Tab   Plan", 1195, 23, 117, 36, false, "Freeze the battle and queue squad orders")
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
	if planning:
		surface(Rect2(338, 20, 849, 46), INK, 12, LINE)
		label("PLAN   /   %d orders     Backspace to undo" % planned.size(), 357, 50, 20, GOLD, true)
		button("cancel_plan", "Esc   Cancel", 809, 25, 147, 36)
		button("execute", "Enter   Execute", 965, 25, 211, 36, true)
	elif replay:
		surface(Rect2(331, 20, 887, 46), INK, 12, LINE)
		label("REPLAY    %d:%02d   /   %dx" % [replay.final_tick / 1200, replay.final_tick / 20 % 60, speed], 349, 50, 20, TEXT, true)
		button("prev_battle", "[   Previous", 557, 25, 135, 36)
		button("next_battle", "]   Next battle", 700, 25, 158, 36)
		button("freeze", "Play" if frozen else "Freeze", 866, 25, 112, 36, frozen)
		button("cinema", "F8   Hide HUD", 986, 25, 220, 36, false, "F8 to restore   /   F to follow   /   - and + for speed")
	elif 0 in sim.eliminated:
		info = (
			"Spectating   /   "
			+ ("Allied vision" if sim.has_live_ally(0) else "Full map")
			+ "   /   Esc for menu"
		)
	elif routing:
		info = "Plot route   /   Click to add   /   Enter to send   /   Right click to cancel"
	elif mode == "strike" and Time.get_ticks_msec() < banner_until:
		info = banner
	elif mode == "strike":
		info = "Target visible ground   /   Right click to cancel"
	elif mode == "modular":
		info = "Place the free refinery within four cells of a miner"
	elif mode:
		info = (
			("Place " + C.NAMES.get(mode, "") if placing() else mode.capitalize())
			+ "    /    Right click to cancel"
		)
	elif Time.get_ticks_msec() < banner_until:
		info = banner
	elif not options.get("campaign", false):
		info = opening_hint()
	var info_color := TEXT
	if placing():
		var preview := power_preview(mode)
		if preview:
			info += "    /    " + preview
			if base.projected_power("refinery" if mode == "modular" else mode) < 0:
				info_color = GOLD
	if info:
		var width := FONT.get_string_size(info, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 40
		surface(Rect2(772 - width * .5, 21, width, 44), Color(INK, .93), 14, LINE, true)
		label(info, 772 - width * .5, 51, 22, info_color, false, width, HORIZONTAL_ALIGNMENT_CENTER)
	if (replay or planning) and Time.get_ticks_msec() < banner_until and banner:
		var width := FONT.get_string_size(banner, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 36
		surface(Rect2(772 - width * .5, 76, width, 35), Color(INK, .93), 11, LINE)
		label(banner, 772 - width * .5, 100, 19, TEXT, false, width, HORIZONTAL_ALIGNMENT_CENTER)
	if mixer.subtitle and not paused and not finished:
		var width := FONT.get_string_size(mixer.subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 36
		var y := 683 if selected.size() > 1 or width > 560 else 832
		var x := (667. if y == 683 else 1016.) - width * .5
		surface(Rect2(x, y, width, 40), Color(INK, .9), 14)
		label(mixer.subtitle, x, y + 27, 21, TEXT, false, width, HORIZONTAL_ALIGNMENT_CENTER)
	if tip and not dragging and not paused and not finished:
		var width := minf(1260., FONT.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 30)
		var x := clampf(pointer.x + 15, 5, 1292 - width)
		var y := clampf(pointer.y + 25, 5, 853)
		surface(Rect2(x, y, width, 36), INK, 9, LINE, true)
		label(tip, x + 15, y + 25, 19, TEXT, false, width - 30)
	if paused or finished:
		draw_dialog()
