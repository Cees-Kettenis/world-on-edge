extends "res://game/ui/panel.gd"
const Rules = preload("res://game/simulation/skirmish_rules.gd")
const Balance = preload("res://game/simulation/balance.gd")
const Video = preload("res://game/ui/video.gd")
const Profile = preload("res://game/simulation/profile.gd")
const Checkpoint = preload("res://game/simulation/checkpoint.gd")
const Replay = preload("res://game/simulation/replay.gd")
const Bindings = preload("res://game/ui/bindings.gd")
const Bot = Balance.Match.Bot
signal navigate(page: String)
signal simulate
var warning := ""
var replay_available := false
var home_items := []
var ability_key := Bindings.new().name_for(KEY_A)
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
const R = preload("res://game/simulation/roster.gd")
var rows: Array
var panorama: Node3D
var brass_time := 0.
var chart: ImageTexture
var notice := ""
var picked := -1
var details := -1
const MAP := Rect2(170, 270, 460, 460)


func _ready() -> void:
	rows = R.rows_for(options)
	if page == "home":
		show_panorama()
	replay_available = FileAccess.file_exists(Replay.FILE)
	if FileAccess.file_exists(Checkpoint.SKIRMISH):
		home_items.append(["continue", "Resume skirmish"])
	if FileAccess.file_exists(Checkpoint.CAMPAIGN):
		home_items.append(["continue_mission", "Resume mission"])
	home_items.append_array([
		["setup", "Skirmish"], ["campaign", "Campaign"], ["lan", "Multiplayer"],
		["replay", "Last replay"], ["settings", "Settings"], ["exit", "Quit"]
	])
	options.personality = clampi(options.get("personality", 0), 0, Bot.PERSONALITIES.size() - 1)
	mixer.score("cold_iron")
	if intro > 0:
		mixer.say("welcome")


func show_panorama():
	if DisplayServer.get_name() == "headless" or panorama:
		return
	panorama = preload("res://game/ui/command_view.gd").new()
	add_child(panorama)


func _process(delta: float) -> void:
	if page == "home":
		brass_time += delta
		queue_redraw()
	if intro > 0:
		intro = maxf(0, intro - delta)
		queue_redraw()


func _draw() -> void:
	regions.clear()
	tip = ""
	if page == "home" and panorama:
		draw_texture_rect(panorama.shade, Rect2(0, 0, 1600, 900), false)
	else:
		draw_texture_rect(CHART, Rect2(0, 0, 1600, 900), false)
	if page == "home":
		draw_home()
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


func wheel(centre: Vector2, radius: float, angle: float, teeth: int, shade: Color):
	draw_set_transform(centre, angle)
	for i in teeth:
		var direction := Vector2.from_angle(i * TAU / teeth)
		draw_line(
			direction * radius * .83, direction * radius, shade, radius * 2. * sin(PI / teeth) * .46, true
		)
	draw_arc(Vector2.ZERO, radius * .81, 0., TAU, 96, shade, radius * .135, true)
	draw_arc(Vector2.ZERO, radius * .665, 0., TAU, 96, shade, 1.4, true)
	for i in 6:
		var direction := Vector2.from_angle(i * TAU / 6.)
		draw_line(direction * radius * .17, direction * radius * .68, shade, radius * .065, true)
	draw_circle(Vector2.ZERO, radius * .18, shade, true, -1., true)
	draw_set_transform(Vector2.ZERO)


func draw_home() -> void:
	var copper := Color("e69750")
	# An offset pair of engraved wheels sits under the navigation.
	wheel(Vector2(-56, 848), 304., brass_time * .047, 48, Color(copper, .068))
	wheel(Vector2(306, 662), 152., -brass_time * .094, 24, Color(copper, .047))
	var hub := Vector2(145, 104)
	wheel(hub, 44., -brass_time * .3, 16, copper)
	draw_circle(hub, 26., INK, true, -1, true)
	for i in 3:
		var x := hub.x - 12 + i * 12
		draw_colored_polygon(
			PackedVector2Array([Vector2(x, 95), Vector2(x + 9, 95), Vector2(x, 113), Vector2(x - 9, 113)]),
			Color("ffd299")
		)
	for i in 3:
		var start := Vector2(199., 94. + i * 9.)
		draw_line(start, start + Vector2(139 - i * 33, 0), Color(copper, .85 - i * .2), 4., true)
	label("WORLD", 94, 249, 138, Color("672f1f"), true)
	label("ON EDGE", 94, 346, 138, Color("672f1f"), true)
	label("WORLD", 91, 246, 138, Color("fff0ce"), true)
	label("ON EDGE", 91, 343, 138, Color("fff0ce"), true)
	draw_line(Vector2(101, 373), Vector2(450, 373), Color(copper, .55), 2., true)
	for x in [101, 450]:
		draw_circle(Vector2(x, 373), 3., copper, true, -1, true)
	var pitch := mini(67, 426 / home_items.size())
	var replay_hover := false
	for i in home_items.size():
		var code: String = home_items[i][0]
		var title: String = home_items[i][1]
		var r := Rect2(100, 407 + i * pitch, 350, mini(55, pitch - 5))
		var enabled := code != "replay" or replay_available
		if code == "replay":
			replay_hover = r.has_point(pointer)
		var hot := enabled and r.has_point(pointer)
		if hot or i == 0:
			surface(r, copper.lightened(.1 if hot else 0.) if i == 0 else Color("324559bc"), 5)
			label("›", 410, r.get_center().y + 11, 34, INK if i == 0 else TEXT, true)
		label(
			title, 121, r.get_center().y + 10, 29, INK if i == 0 else (TEXT if enabled else Color("707e8d")), true
		)
		if enabled:
			region(r, code)
	if warning:
		label(warning, 100, 855, 20, GOLD)
	elif not replay_available and replay_hover:
		label("Finish a skirmish to unlock replays", 100, 855, 20, DIM)


func draw_settings() -> void:
	button("controls", "CONTROLS", 645, 88, 185, 50)
	button("profiles", "BALANCE PROFILES", 848, 88, 263, 50)
	button("balance", "SIMULATOR", 1129, 88, 207, 50)
	surface(Rect2(100, 190, 644, 540), Color(BG, .96), 17, LINE, true)
	label("AUDIO MIX", 136, 249, 32, ORANGE, true)
	sliders(136, 290, 572)
	label("Skirmish music", 136, 530, 23, TEXT, true)
	button("song_prev", "‹", 346, 497, 51, 46)
	button("song", Mixer.TITLES[mixer.choice], 405, 497, 232, 46, mixer.choice > 0)
	button("song_next", "›", 645, 497, 51, 46)
	label(
		(
			"Rotates through %d songs" % Mixer.SONGS.size()
			if not mixer.choice
			else "Previewing combat mix    /    Loops in game"
		),
		136,
		571,
		19,
		DIM
	)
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
	label("GRAPHICS", 810, 249, 32, ORANGE, true)
	var keys := ["effects", "shadows", "vegetation", "animation", "hud"]
	for row in keys.size():
		var key: String = keys[row]
		var y := 284 + row * 74
		var hud := key == "hud"
		label("HUD scale" if hud else key.capitalize(), 810, y + 32, 24, TEXT, true)
		var choices := ["80%", "90%", "100%"] if hud else ["Low", "Medium", "High"]
		var current: int = Video.hud if hud else Video.quality[key]
		for index in 3:
			button(
				"video_%s_%d" % [key, index], choices[index], 1036 + 144 * index, y, 136, 49, current == index
			)
	box(810, 659, 650, 1, LINE)
	label("Skirmish balance    /    " + Profile.label(), 810, 697, 21, GREEN, true)
	if warning:
		label(warning, 103, 807, 21, GOLD, true, 1380)


func bake_map() -> void:
	preview = Field.new(options.map, rows.size())
	var n := preview.size
	var noise := FastNoiseLite.new()
	noise.frequency = .082
	noise.seed = 1043 + options.map
	var pixels := PackedInt32Array()
	var land := Color.hex((C.MAPS[options.map].earth << 8) | 255)
	for y in n:
		for x in n:
			var at := Vector2i(x, y)
			var tile := preview.at(at)
			var light := (
				.31
				+ .18 * noise.get_noise_2d(x, y)
				+ .09 * noise.get_noise_2d(x * 3., y * 3.)
				+ .064 * sin(x * .08 + y * .17)
			)
			var color := land.darkened(light)
			if tile == 1:
				color = Color("3a4953") if preview.at(at + Vector2i.UP) == 1 else Color("8f9c97")
			if tile == 2:
				color = Color("23546b")
			if tile == 3:
				color = Color("e4c68d")
			if (x % 48 == 0 or y % 48 == 0) and tile == 0 and options.map >= 5:
				color = color.lerp(TEXT, .27)
			if y == preview.tracks:
				color = INK
			pixels.append(color.to_abgr32())
	chart = ImageTexture.create_from_image(
		Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, pixels.to_byte_array())
	)


func flag(id: int, x: int, y: int):
	var paper := Color("ebece2")
	var red := Color("cd3d46")
	var blue := Color("214778")
	box(x, y, 32, 20, red)
	match id:
		0:
			for j in 5:
				box(x, y + j * 4 + 2, 32, 2, paper)
			box(x, y, 15, 11, blue)
			for j in 6:
				box(x + 3 + 4 * (j % 3), y + 3 + (j / 3) * 4, 1.5, 1.5, paper)
		1:
			box(x, y, 32, 7, INK)
			box(x, y + 13, 32, 7, GOLD)
		2:
			box(x, y, 32, 20, blue)
			for d in [1, -1]:
				draw_line(Vector2(x, y + (10 - 10 * d)), Vector2(x + 32, y + 10 + 10 * d), paper, 3.)
			box(x, y + 6, 32, 8, paper)
			box(x + 12, y, 8, 20, paper)
			box(x, y + 8, 32, 4, red)
			box(x + 14, y, 4, 20, red)
		3:
			box(x, y, 32, 7, paper)
			box(x, y + 7, 32, 6, blue)
		4:
			draw_circle(Vector2(x + 7, y + 6), 3, GOLD)
			for j in 4:
				draw_circle(Vector2(x + 11 + sin(j) * 3, y + 2 + j * 3), .8, GOLD)
		5:
			for j in [0, 15]:
				box(x, y + j, 32, 5, paper)
				box(x, y + (0 if j == 0 else 16), 32, 4, blue)
			draw_circle(Vector2(x + 9, y + 10), 4, paper)
			draw_circle(Vector2(x + 9, y + 10), 2, red)
		6:
			box(x, y, 11, 20, Color("26855e"))
			box(x + 11, y, 10, 20, paper)
			draw_circle(Vector2(x + 16, y + 10), 2, Color("8b6333"))


func draw_setup() -> void:
	if not preview or preview.index != options.map or preview.starts.size() != rows.size():
		bake_map()
	var item: Dictionary = C.MAPS[options.map]
	var capacity: int = item.get("seats", 2)
	surface(Rect2(99, 182, 617, 644), Color(BG, .96), 14, LINE)
	label(item.name, 130, 239, 38, TEXT, true)
	button("left", "‹", 568, 201, 55, 46)
	button("right", "›", 638, 201, 55, 46)
	draw_texture_rect(chart, MAP, false)
	draw_rect(MAP, Color(TEXT, .28), false, 1.)
	region(MAP, "swap")
	for p in preview.landmarks:
		var k: String = preview.landmarks[p]
		var pos := MAP.position + (Vector2(p) + Vector2(.5, .5)) * MAP.size / preview.size
		if k in ["ore", "rich", "pump"]:
			draw_circle(pos, 4 if k != "pump" else 3, GOLD if k != "pump" else INK)
		elif k in C.GARRISONS:
			box(pos.x - 1, pos.y - 1, 3, 3, Color(TEXT, .6))
		else:
			draw_circle(pos, 3, TEXT)
	for i in rows.size():
		var seat: Dictionary = rows[i]
		var pos := (
			MAP.position + (Vector2(preview.starts[seat.spawn]) + Vector2.ONE * .5) * MAP.size / preview.size
		)
		draw_circle(pos, 16, INK)
		draw_circle(pos, 13, R.COLORS[seat.color])
		label(str(i + 1), pos.x - 12, pos.y + 6, 20, TEXT, true, 24, HORIZONTAL_ALIGNMENT_CENTER)
		if picked == i:
			draw_arc(pos, 19, 0, TAU, 24, TEXT, 2, true)
		region(Rect2(pos - Vector2.ONE * 18, Vector2.ONE * 36), "spot:" + str(i))
	label(
		"%d × %d     /     %d players" % [item["size"], item["size"], capacity],
		120,
		768,
		22,
		GREEN,
		true,
		569,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	label(
		"Select another marker to swap starts" if picked >= 0 else item.summary,
		120,
		801,
		19,
		DIM,
		false,
		569,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	button("rules", "PLAYERS" if show_rules else "MATCH RULES", 1129, 88, 207, 50, show_rules)
	button("tools", "TOOLS", 938, 88, 158, 50)
	surface(Rect2(747, 182, 755, 548), Color(BG, .96), 14, LINE)
	button("random", "Randomise", 748, 752, 222, 73)
	button("play", "START SKIRMISH    ›", 990, 752, 512, 73, true)
	if show_rules:
		draw_rules()
		button(
			"day",
			"Day cycle   " + ("On" if options.day_cycle else "Off"),
			1055,
			202,
			247,
			43,
			options.day_cycle
		)
		return
	label("PLAYERS", 775, 230, 25, TEXT, true)
	button("preset", "Teams", 949, 199, 125, 43)
	button("ffa", "Free for all", 1087, 199, 145, 43)
	button("less", "−", 1292, 199, 46, 43)
	label(str(rows.size()), 1351, 229, 24, TEXT, true, 41, HORIZONTAL_ALIGNMENT_CENTER)
	button("more", "+", 1403, 199, 46, 43)
	for i in 4:
		label(["COUNTRY", "TEAM", "DIFFICULTY", "STYLE"][i], [828, 1058, 1140, 1300][i], 280, 17, DIM, true)
	details = -1
	for i in rows.size():
		var y := 294 + i * 50
		var r: Dictionary = rows[i]
		var n: int = r.nation
		var tint: Color = R.COLORS[r.color]
		var hot := Rect2(766, y, 709, 46).has_point(pointer)
		if hot or i == 0:
			surface(Rect2(765, y, 714, 46), Color(tint, .135), 6)
		draw_circle(Vector2(791, y + 23), 14, tint)
		label(str(i + 1), 774, y + 29, 18, TEXT, true, 34, HORIZONTAL_ALIGNMENT_CENTER)
		region(Rect2(769, y, 46, 46), "color:" + str(i), "Change colour")
		flag(n, 828, y + 13)
		label(C.NATIONS[n][0], 871, y + 30, 21, TEXT, true)
		region(Rect2(816, y, 224, 46), "nation:" + str(i))
		if Rect2(816, y, 224, 46).has_point(pointer):
			details = i
		button("team:" + str(i), R.LETTERS[r.team], 1052, y + 4, 54, 38)
		if i:
			button(
				"level:" + str(i),
				C.DIFFICULTY[r.level],
				1125,
				y + 4,
				136,
				38,
				false,
				"First wave from " + Balance.clock(Bot.FIRST_WAVE[r.level] * 20)
			)
			button(
				"style:" + str(i),
				Bot.PERSONALITIES[r.style],
				1273,
				y + 4,
				192,
				38,
				false,
				Bot.PERSONALITY_TIPS[r.style]
			)
		else:
			label("You", 1141, y + 30, 20, GREEN, true)
	if rows.size() < capacity:
		button("add", "+  Add computer", 774, 302 + rows.size() * 50, 243, 39)
	elif capacity == 2:
		button("expand", "More players   ›   Iron Curtain", 772, 435, 369, 49)
	if details >= 0:
		var n: int = rows[details].nation
		var row: Array = C.NATIONS[n]
		surface(Rect2(131, 528, 545, 188), Color(INK, .98), 9, LINE, true)
		label(row[0] + "    /    " + row[1], 150, 568, 24, TEXT, true)
		label(row[2] + "    [" + ability_key + "]", 150, 599, 21, ORANGE, true)
		label(row[3], 150, 627, 18, TEXT)
		label(C.PASSIVE[n], 150, 656, 18, GREEN)
		label(
			(
				C.NAMES[C.NATIONAL_UNIT[n]]
				+ "   /   "
				+ C.NAMES[C.NATIONAL_BUILDING[n]]
				+ "   /   "
				+ C.NAMES[C.LANDMARKS[row[1]]]
			),
			150,
			689,
			19,
			DIM
		)
	if warning or notice or tip:
		label(warning if warning else (tip if tip else notice), 770, 719, 18, GOLD)
	elif rows.size() < 7:
		label("Click to change    /    Right-click to cycle back", 773, 700, 19, DIM)


func resize_lobby(count: int):
	var limit: int = C.MAPS[options.map].get("seats", 2)
	count = clampi(count, 2, limit)
	while rows.size() > count:
		rows.pop_back()
	while rows.size() < count:
		var i := rows.size()
		var seat := R.seat(i, (i + 2) % 7, options.level, i % 7)
		seat.color = -1
		rows.append(seat)
	for key in ["color", "spawn"]:
		var available := range(8 if key == "color" else count)
		for row in rows:
			available.erase(row[key])
		for row in rows:
			if row[key] < 0 or (key == "spawn" and row[key] >= count):
				row[key] = available.pop_front()
	picked = -1


func edit_lobby(code: String, direction: int):
	notice = ""
	if code.contains(":"):
		var k := code.get_slice(":", 0)
		var i := int(code.get_slice(":", 1))
		if k == "spot":
			if picked < 0:
				picked = i
			else:
				R.exchange(rows, picked, i, "spawn")
				picked = -1
		elif k == "color":
			var next := posmod(rows[i].color + direction, 8)
			for j in rows.size():
				if rows[j].color == next:
					rows[j].color = rows[i].color
			rows[i].color = next
		elif k in ["team", "nation", "level", "style"]:
			var limits := {"team": rows.size(), "nation": 7, "level": 3, "style": 7}
			rows[i][k] = posmod(rows[i][k] + direction, limits[k])
	elif code in ["left", "right", "expand"]:
		options.map = (
			5 if code == "expand" else posmod(options.map + (1 if code == "right" else -1), C.MAPS.size())
		)
		resize_lobby(5 if code == "expand" else rows.size())
	elif code in ["add", "more", "less"]:
		if code != "less" and rows.size() >= C.MAPS[options.map].get("seats", 2):
			if rows.size() == 8:
				notice = "Eight players maximum"
			else:
				options.map = 7 if rows.size() >= 6 else 5
		resize_lobby(rows.size() + (-1 if code == "less" else 1))
	elif code in ["preset", "ffa"]:
		for i in rows.size():
			rows[i].team = i if code == "ffa" else i % 2
	elif code == "random":
		for seat in rows:
			seat.nation = randi() % 7
			seat.style = randi() % 7
	elif code == "swap":
		R.exchange(rows, 0, 1, "spawn")
	elif code == "day":
		options.day_cycle = not options.day_cycle
	else:
		return false
	R.commit(options, rows)
	if not R.valid(rows, options.map):
		notice = "Assign at least two different teams."
	queue_redraw()
	return true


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
			if page == "home":
				code = home_items[0][0]
	elif (
		event is InputEventMouseButton
		and event.pressed
		and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]
	):
		pointer = event.position
		if event.button_index == MOUSE_BUTTON_LEFT and adjust(pointer):
			return
		code = hit_test(pointer)
	else:
		return
	if intro > .05:
		intro = 0
		queue_redraw()
		return
	var backwards: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT
	if backwards and not code.contains(":"):
		return
	if code:
		mixer.sound("tap")
	if page == "setup" and edit_lobby(code, -1 if backwards else 1):
		return
	if page == "setup" and code == "home" and not R.valid(rows, options.map):
		rows[1].team = (rows[0].team + 1) % rows.size()
		R.commit(options, rows)
	if code.begins_with("video_"):
		var key := code.get_slice("_", 1)
		var value := int(code.get_slice("_", 2))
		if key == "hud":
			Video.hud = value
		else:
			Video.quality[key] = value
		if Video.save() != OK:
			warning = "Could not save display settings."
		queue_redraw()
		return
	if code.begins_with("rule_"):
		var parts := code.split("_")
		options[Rules.KEYS[int(parts[1])]] = int(parts[2])
		queue_redraw()
		return
	match code:
		"campaign", "lan", "replay", "controls", "profiles", "continue", "continue_mission":
			navigate.emit(code)
		"tools", "balance":
			if not R.valid(rows, options.map):
				notice = "Assign at least two teams."
			else:
				simulate.emit()
		"rules":
			show_rules = not show_rules
		"defaults":
			options.merge(Rules.defaults(), true)
			options.day_cycle = false
		"exit":
			get_parent().shutdown()
		"setup", "home", "settings":
			if mixer.track == "preview":
				mixer.score("cold_iron")
			page = code
			if page == "home":
				show_panorama()
			elif panorama:
				panorama.queue_free()
				panorama = null
			show_rules = false
		"song_prev", "song", "song_next":
			mixer.choose_song(-1 if code == "song_prev" else 1)
		"sample":
			mixer.radio.stop()
			mixer.say(RADIO_TESTS[preview_index], 3)
			preview_index = (preview_index + 1) % RADIO_TESTS.size()
		"play":
			if R.valid(rows, options.map):
				R.commit(options, rows)
				launch.emit()
			else:
				notice = "Assign at least two different teams."
	queue_redraw()
