extends "res://game/ui/panel.gd"
const Rules = preload("res://game/simulation/skirmish_rules.gd")
var show_rules := false
const CHART = preload("res://assets/chart.png")
const Field = preload("res://game/simulation/field.gd")
signal launch
var page := "home"
var options: Dictionary
var intro := 0.0
var preview_index := 0
const RADIO_TESTS := [
	"welcome", "units/infantry_ready", "units/engineer_ready", "units/armour_ready", "units/jet_ready"
]
var preview: Field


func _ready() -> void:
	mixer.score("cold_iron")
	if intro > 0:
		mixer.say("welcome")


func _process(delta: float) -> void:
	if intro > 0:
		intro = maxf(0, intro - delta)
		queue_redraw()


func _draw() -> void:
	regions.clear()
	draw_texture_rect(CHART, Rect2(-intro * 24, -intro * 14, 1600 + intro * 48, 900 + intro * 28), false)
	if page == "home":
		for i in 3:
			var x := 104 + i * 32
			draw_colored_polygon(
				PackedVector2Array(
					[Vector2(x, 151), Vector2(x + 24, 151), Vector2(x + 12, 173), Vector2(x - 12, 173)]
				),
				ORANGE
			)
		label("WORLD", 88, 324, 193, TEXT, true)
		label("ON EDGE", 88, 455, 193, TEXT, true)
		for i in 3:
			var y := 540 + i * 82
			var id: String = ["setup", "settings", "exit"][i]
			var r := Rect2(102, y, 399, 65)
			var hot := r.has_point(pointer)
			if i == 0 or hot:
				draw_colored_polygon(
					PackedVector2Array(
						[
							r.position,
							r.position + Vector2(400, 0),
							r.end - Vector2(22, 0),
							r.position + Vector2(0, 65)
						]
					),
					ORANGE.lightened(.15 if hot else 0.0) if i == 0 else PANEL
				)
				draw_polyline(
					PackedVector2Array([Vector2(439, y + 25), Vector2(448, y + 33), Vector2(439, y + 41)]),
					INK if i == 0 else TEXT,
					3,
					true
				)
			label(["SKIRMISH", "SETTINGS", "QUIT"][i], 125, y + 43, 31, INK if i == 0 else TEXT, true)
			region(r, id)
		label("01    /    COLD IRON", 125, 854, 17, DIM)
	else:
		draw_rect(Rect2(0, 0, 1600, 900), Color("081319cb"))
		box(98, 86, 8, 52, ORANGE)
		label("SKIRMISH" if page == "setup" else "SETTINGS", 130, 137, 68, TEXT, true)
		button("home", "BACK", 1354, 88, 148, 50)
		if page == "setup":
			draw_setup()
		else:
			draw_settings()
	if intro > 0:
		draw_rect(Rect2(0, 0, 1600, 900), Color(0.025, .05, .065, minf(1, intro * .69)))


func draw_settings() -> void:
	surface(Rect2(100, 190, 644, 540), Color(BG, .96), 17, LINE, true)
	label("AUDIO MIX", 136, 249, 32, ORANGE, true)
	sliders(136, 290, 572)
	label("COLD IRON     /     PRESSURE", 136, 526, 25, TEXT, true)
	label("Original industrial metal score", 136, 559, 23, DIM)
	label("Radio    /    Command and unit voices", 136, 614, 22)
	button("sample", "TEST RADIO", 136, 643, 204, 48)
	label(
		"Next    /    " + ["Command", "Infantry", "Engineer", "Tank crew", "Pilot"][preview_index],
		363,
		675,
		20,
		DIM
	)
	surface(Rect2(770, 190, 730, 540), Color(BG, .96), 17, LINE, true)
	label("CONTROLS", 810, 249, 32, ORANGE, true)
	var y := 297
	for row in [
		"Left click     /     drag|Select a unit or draw a box",
		"Right click|Move, interact or cancel placement",
		"Middle drag   /   arrows|Pan the camera",
		"A|Activate national ability",
		"Q   W   E   R   Y|Base, sites, troops, vehicles, air",
		"Z   /   Enter|Plot waypoints or send route",
		"Shift + right click|Append waypoint",
		"D   /   S   /   G|Deploy, stop or guard",
		"Ctrl + number|Assign group, number recalls",
		"Ctrl + Shift + right click|Attack move",
		"H   /   Space|Home or latest alert",
		"K   /   L|Repair or sell",
		"Mouse wheel|Zoom at cursor",
		"Esc    /    F11|Pause match or toggle fullscreen"
	]:
		label(row.get_slice("|", 0), 810, y, 22)
		label(row.get_slice("|", 1), 1100, y, 22, DIM)
		y += 31


func draw_setup() -> void:
	surface(Rect2(100, 183, 654, 642), Color(BG, .96), 17, LINE, true)
	if not preview or preview.index != options.map:
		preview = Field.new(options.map)
	var f := preview
	var scale_px := 460.0 / f.size
	label(C.MAPS[f.index].name.to_upper(), 144, 240, 37, TEXT, true)
	label("%d × %d" % [f.size, f.size], 445, 236, 22, GREEN, true, 120, HORIZONTAL_ALIGNMENT_RIGHT)
	button("left", "<", 584, 202, 54, 46)
	button("right", ">", 651, 202, 54, 46)
	var origin := Vector2(196, 270)
	box(196, 270, 460, 460, Color.hex((C.MAPS[f.index].earth << 8) | 255).darkened(.28))
	for y in f.size:
		for x in f.size:
			var terrain := f.at(Vector2i(x, y))
			if terrain:
				draw_rect(
					Rect2(origin + Vector2(x, y) * scale_px, Vector2.ONE * (scale_px + .2)),
					[BG, Color("303e41"), Color("18516b"), DIM][terrain]
				)
	var compact := f.size > 100
	for p in f.landmarks:
		var pt := origin + Vector2(p) * scale_px
		var id: String = f.landmarks[p]
		if id in C.GARRISONS:
			box(pt.x - 3, pt.y - 3, 6, 6, Color("ccdae0"))
		elif id in ["rich", "ore"]:
			draw_circle(pt, 10 if id == "rich" else 7, Color("f8c359"))
		else:
			draw_circle(pt, 10 if compact else 13, TEXT)
			label(
				id[0].to_upper(),
				pt.x - 11,
				pt.y + (5 if compact else 7),
				15 if compact else 20,
				INK,
				true,
				22,
				HORIZONTAL_ALIGNMENT_CENTER
			)
	for i in 2:
		var a := origin + Vector2(f.spawn if (i == 0) != options.swap else f.mirror(f.spawn)) * scale_px
		draw_circle(a, 14 if compact else 21, INK)
		draw_circle(a, 12 if compact else 16, Color("5bb8fe") if i == 0 else RED)
		label(str(i + 1), a.x - 5, a.y + 7, 21, INK, true)
	region(Rect2(origin, Vector2.ONE * 460), "swap")
	label(C.MAPS[f.index].summary, 125, 773, 21, TEXT, false, 604, HORIZONTAL_ALIGNMENT_CENTER)
	label(
		"Click map to swap starts     /     Gold marks ore",
		125,
		803,
		19,
		DIM,
		false,
		604,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	surface(Rect2(780, 183, 720, 549), Color(BG, .96), 17, LINE, true)
	button("rules", "COUNTRIES" if show_rules else "MATCH RULES", 1129, 88, 207, 50, show_rules)
	button("random", "RANDOMISE", 780, 752, 224, 73)
	button("play", "START SKIRMISH   >", 1023, 752, 477, 73, true)
	if show_rules:
		draw_rules()
		return
	for i in 2:
		var key := "enemy" if i else "player"
		var row: Array = C.NATIONS[options[key]]
		var y := 222 + i * 195
		label(
			("02    COMPUTER" if i else "01    YOU") + "     /     " + row[1].to_upper(),
			817,
			y,
			21,
			RED if i else Color("7acbff"),
			true
		)
		label(row[0], 816, y + 53, 44, TEXT, true)
		button(key + "-", "<", 1330, y + 9, 54, 46)
		button(key + "+", ">", 1396, y + 9, 54, 46)
		label(row[2] + "    /    A" if i == 0 else row[2], 817, y + 92, 25, ORANGE, true)
		label(row[3], 817, y + 118, 19, DIM)
		var landmark: String = C.LANDMARKS[row[1]]
		label(C.NAMES[landmark] + "    /    " + C.TIPS[landmark], 817, y + 140, 17, GREEN)
		box(817, y + 147, 636, 1, LINE)
	label("AI LEVEL", 817, 622, 21, DIM, true)
	for i in 3:
		button("level" + str(i), C.DIFFICULTY[i], 817 + i * 214, 644, 205, 50, i == options.level)


func draw_rules() -> void:
	label("MATCH RULES", 817, 235, 28, GREEN, true)
	button("defaults", "Reset", 1350, 202, 105, 43)
	for row in Rules.KEYS.size():
		var key: String = Rules.KEYS[row]
		var y := 265 + row * 82
		var choices: Array = Rules.OPTIONS[row]
		label(Rules.LABELS[row], 817, y + 31, 22, TEXT, true)
		var width := 451. / choices.size()
		for i in choices.size():
			button("rule_%d_%d" % [row, i], choices[i], 1008 + i * width, y, width - 5, 46, options[key] == i)
	var hints := [
		"Destroy the enemy HQ or its construction vehicle.",
		"Clear all enemy buildings and construction vehicles.",
		"Clear all enemy buildings and units."
	]
	label(hints[options.victory] + "   Walls and public sites are exempt.", 817, 691, 17, DIM)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		pointer = event.position
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			adjust(pointer)
		queue_redraw()
		return
	var code := ""
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			code = "home"
		if event.keycode == KEY_ENTER:
			code = "play" if page == "setup" else "setup"
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pointer = event.position
		if adjust(pointer):
			return
		code = hit_test(pointer)
	else:
		return
	if intro > .05:
		intro = 0
		queue_redraw()
		return
	if code:
		mixer.sound("tap")
	if code.begins_with("rule_"):
		var parts := code.split("_")
		options[Rules.KEYS[int(parts[1])]] = int(parts[2])
		queue_redraw()
		return
	match code:
		"rules":
			show_rules = not show_rules
		"defaults":
			options.merge(Rules.defaults(), true)
		"exit":
			get_parent().shutdown()
		"setup", "home", "settings":
			page = code
			show_rules = false
		"sample":
			mixer.radio.stop()
			mixer.say(RADIO_TESTS[preview_index], 3)
			preview_index = (preview_index + 1) % RADIO_TESTS.size()
		"left", "right":
			options.map = posmod(options.map + (1 if code == "right" else -1), C.MAPS.size())
		"swap":
			options.swap = not options.swap
		"random":
			options.map = randi() % C.MAPS.size()
			options.player = randi() % C.NATIONS.size()
			options.enemy = randi() % C.NATIONS.size()
		"play":
			launch.emit()
		_:
			if code.begins_with("level"):
				options.level = int(code.right(1))
			elif code.ends_with("+") or code.ends_with("-"):
				var key := code.left(-1)
				options[key] = posmod(options[key] + (1 if code.ends_with("+") else -1), C.NATIONS.size())
	queue_redraw()
