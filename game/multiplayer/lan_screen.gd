extends "res://game/ui/panel.gd"
const MatchRoster = preload("res://game/simulation/roster.gd")
const Session = preload("res://game/multiplayer/lan_session.gd")
const Rules = preload("res://game/simulation/skirmish_rules.gd")
const CHART = preload("res://assets/chart.png")
signal leave(page: String)
var session: Session
var options: Dictionary
var hosts := PackedStringArray()
var host_index := 0
var nation := 0
var input := LineEdit.new()


func _ready() -> void:
	hosts = Session.interfaces()
	nation = options.player
	session.changed.connect(queue_redraw)
	input.placeholder_text = "Host IPv4 address"
	input.position = Vector2(841, 373)
	input.size = Vector2(401, 56)
	input.max_length = 15
	input.add_theme_font_override("font", FONT)
	input.add_theme_font_size_override("font_size", 24)
	input.add_theme_color_override("font_color", TEXT)
	input.text_submitted.connect(func(_s): _join())
	add_child(input)


func _join() -> void:
	if input.visible:
		session.join(input.text.strip_edges(), nation)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		pointer = event.position
		queue_redraw()
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_back()
		return
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var code := hit_test(event.position)
	if not code:
		return
	input.release_focus()
	mixer.sound("tap")
	match code:
		"back":
			_back()
		"setup":
			session.close()
			leave.emit("setup")
		"host":
			var choice := options.duplicate()
			choice.player = nation
			session.host(choice, hosts[host_index])
		"address":
			host_index = (host_index + 1) % hosts.size()
		"country-", "country+":
			nation = posmod(nation + (1 if code.ends_with("+") else -1), C.NATIONS.size())
		"join":
			_join()
		"scan":
			session.scan()
		"start":
			session.begin()
		_:
			if code.begins_with("ip:"):
				input.text = code.substr(3)
				_join()
	queue_redraw()


func _back() -> void:
	var idle := session.address.is_empty()
	session.close()
	if idle:
		leave.emit("home")


func _draw() -> void:
	regions.clear()
	draw_texture_rect(CHART, Rect2(0, 0, 1600, 900), false)
	box(0, 0, 1600, 900, Color("081319df"))
	box(98, 86, 8, 52, ORANGE)
	label("LOCAL NETWORK", 130, 137, 64, TEXT, true)
	var waiting := not session.address.is_empty()
	input.visible = not waiting
	button("back", "DISCONNECT" if waiting else "BACK", 1286, 88, 214, 50)
	label("YOUR COUNTRY", 102, 236, 22, GREEN, true)
	label(C.NATIONS[nation][0], 302, 237, 34, TEXT, true)
	if not waiting:
		button("country-", "<", 625, 201, 56, 50)
		button("country+", ">", 694, 201, 56, 50)
	else:
		label(
			("Hosting on " if session.hosting else "Host address   ") + session.address,
			841,
			237,
			27,
			TEXT,
			true
		)
	for x in [100, 803]:
		surface(Rect2(x, 296, 697, 440), Color(BG, .95), 15, LINE, true)
	var settings := session.settings if session.settings else options
	label("HOST GAME", 136, 349, 28, GREEN, true)
	label(C.MAPS[settings.map].name, 136, 417, 38, TEXT, true)
	label(
		(
			"%s credits    /    %s    /    %s victory"
			% [
				Rules.OPTIONS[0][settings.funds],
				Rules.OPTIONS[1][settings.army],
				Rules.OPTIONS[2][settings.victory]
			]
		),
		136,
		463,
		23
	)
	label(
		(
			"Supply crates %s    /    Repack HQ %s"
			% [Rules.OPTIONS[3][settings.crates], Rules.OPTIONS[4][settings.repack]]
		),
		136,
		500,
		22,
		DIM
	)
	var seats: Array = settings.get("seats", [])
	if seats.size() > 2:
		label(
			(
				"Host %s     Guest %s     + %d AI"
				% [MatchRoster.LETTERS[seats[0].team], MatchRoster.LETTERS[seats[1].team], seats.size() - 2]
			),
			136,
			721,
			21,
			GREEN
		)
	if not waiting:
		button("setup", "Teams and rules", 136, 538, 259, 54)
		button("address", "IP   " + hosts[host_index] + "   >", 408, 538, 332, 54)
		button("host", "HOST ON THIS ADDRESS", 136, 628, 604, 64, true)
		label("JOIN GAME", 841, 349, 28, GREEN, true)
		button("join", "CONNECT", 1265, 373, 193, 56, true)
		label("NEARBY HOSTS", 841, 505, 22, DIM, true)
		button("scan", "SEARCH", 1265, 468, 193, 48)
		if session.lobbies.is_empty():
			label("Search for a game on your local network.", 841, 570, 22, DIM)
			label("You can also enter the host’s IP address above.", 841, 602, 22, DIM)
		var i := 0
		for ip in session.lobbies:
			button("ip:" + ip, session.lobbies[ip] + "    /    " + ip, 841, 528 + i * 55, 617, 48)
			i += 1
			if i == 3:
				break
	else:
		label("LOBBY", 841, 349, 28, GREEN, true)
		label("Host", 841, 420, 25, DIM)
		label(C.NATIONS[settings.player][0] if session.settings else "Connecting…", 999, 420, 27, TEXT, true)
		label("Guest", 841, 474, 25, DIM)
		label(C.NATIONS[settings.enemy][0] if session.joined else "Waiting…", 999, 474, 27, TEXT, true)
		if session.hosting and session.joined:
			button("start", "START MATCH", 841, 628, 617, 64, true)
		else:
			label("Both players use the host’s skirmish rules.", 841, 664, 22, DIM)
		label("Match speed stays at 1×. The menu leaves play running.", 136, 664, 22, DIM)
	label(
		(
			session.status
			if session.status
			else "Play on a trusted local network. Both players need the same build."
		),
		102,
		802,
		24,
		TEXT
	)
