extends "res://game/ui/panel.gd"
## This screen only owns disposable simulations. Skirmish preferences stay intact.
const Balance = preload("res://game/simulation/balance.gd")
const Encounter = preload("res://game/simulation/encounter.gd")
const Rules = preload("res://game/simulation/skirmish_rules.gd")
const Tournament = preload("res://game/simulation/tournament.gd")
const Profile = preload("res://game/simulation/profile.gd")
const Viewer = preload("res://game/ui/tactical_replay.gd")
const SEEDS := [1, 5, 25, 100]
const SPREADS := [-2, 0, 3]
const CHART = preload("res://assets/chart.png")
const BLUE := Color("7acbff")
const SHELTERS := ["", "inn", "warehouse", "hall"]
signal leave(page: String)
var options: Dictionary
var trials: Array[Balance] = []
const Match = Balance.Match
var arena: Match
var mode := 0
var targets := []
var rotation_index := 0
var teams_view := preload("res://game/ui/after_action.gd").new()
var pilots := [0, 0]
var units := [0, 4]
var amounts := [6, 1]
var disabled := 0
var results := []
var viewer: Viewer
var cup: Tournament
var paused := false
var countries := 3
var seeds := 0
var exported := ""
var rosters := ["outpost", "combined"]


func _process(_delta: float) -> void:
	if arena:
		if not paused and not teams_view.visible and arena.winner == -1 and arena.tick < Balance.LIMIT:
			var stop := Time.get_ticks_usec() + 8000
			while Time.get_ticks_usec() < stop and arena.winner == -1 and arena.tick < Balance.LIMIT:
				arena.step()
				if arena.tick % 4 == 0 or arena.winner >= 0:
					teams_view.observe(arena)
			queue_redraw()
		return
	if cup:
		if not cup.done() and not paused:
			var until := Time.get_ticks_usec() + 8000
			while Time.get_ticks_usec() < until and not cup.done():
				cup.advance(4)
			queue_redraw()
	elif mode == 4 and results.size() < case_count():
		results.append(
			Encounter.mixed(
				Encounter.roster(rosters[0]),
				Encounter.roster(rosters[1]),
				results.size() % 2 == 1,
				SPREADS[results.size() / 2]
			)
		)
		queue_redraw()
	elif not trials.is_empty() and not (trials[0].done() and trials[1].done()):
		# Keep input responsive even during a long match.
		var until := Time.get_ticks_usec() + 8000
		while Time.get_ticks_usec() < until:
			var game := trials[0]
			if game.done() or (not trials[1].done() and trials[1].sim.tick < game.sim.tick):
				game = trials[1]
			if game.done():
				break
			game.advance(4)
		queue_redraw()
	elif mode == 2 and results.size() < case_count():
		var shelter: String = SHELTERS[results.size() / 2]
		results.append(
			Encounter.run(
				Balance.UNITS[units[0]],
				amounts[0],
				Balance.UNITS[units[1]],
				amounts[1],
				shelter,
				results.size() % 2 == 1
			)
		)
		queue_redraw()


func case_count() -> int:
	if mode == 4:
		return 2 * SPREADS.size()
	return 8 if Balance.UNITS[units[0]] in C.OCCUPANTS else 2


func start() -> void:
	arena = null
	trials.clear()
	results.clear()
	cup = null
	exported = ""
	paused = false
	if mode == 5:
		var plan := options.duplicate(true)
		plan.seats = Match.Roster.rows_for(options)
		for row in plan.seats:
			row.spawn = (row.spawn + rotation_index) % plan.seats.size()
		arena = Match.new(plan.map, plan.player, plan.enemy, -1, plan.swap, plan)
		arena.add_bots(0)
		teams_view.frames.clear()
		teams_view.last_tick = -10
		teams_view.chart = null
		teams_view.observe(arena)
		arena.engagement.connect(track_target)
		targets.clear()
		for side in arena.players.size():
			targets.append({})
	elif mode == 3:
		var ids := []
		for id in [options.player, options.enemy, 0, 3, 6] + range(C.NATIONS.size()):
			if id not in ids and ids.size() < countries:
				ids.append(id)
		var setup := options.duplicate()
		if countries == C.NATIONS.size():
			ids.sort()
		if seeds:
			setup.crates = 1
		cup = Tournament.new(setup, ids, pilots, SEEDS[seeds])
	elif mode in [0, 1]:
		trials.append(Balance.new(options, false, pilots))
		trials.append(Balance.new(options, mode == 0, pilots, disabled if mode == 1 else -1))
		for game in trials:
			game.record()


func track_target(source: Match.E, _where: Vector2, target: Match.E):
	if target and target.side >= 0 and source.side >= 0:
		targets[source.side][target.side] = true


func _ready() -> void:
	teams_view.hide()
	add_child(teams_view)
	if options.get("seats", []).size() > 2:
		mode = 5
	start()


func _input(event: InputEvent) -> void:
	if is_instance_valid(viewer) or teams_view.visible:
		return
	if event is InputEventMouseMotion:
		pointer = event.position
		queue_redraw()
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		leave.emit("setup")
		return
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var code := hit_test(event.position)
	if code.is_empty():
		return
	mixer.sound("tap")
	if code in ["setup", "profiles"]:
		leave.emit(code)
		return
	if code.begins_with("replay"):
		viewer = Viewer.new()
		viewer.game = trials[int(code.right(1))]
		add_child(viewer)
		return
	if code == "rotate":
		rotation_index = (rotation_index + 1) % arena.players.size()
		start()
		queue_redraw()
		return
	if code == "moments":
		teams_view.open_view("income")
		return
	if code == "pause":
		paused = not paused
		queue_redraw()
		return
	if code == "export":
		export_cup()
		queue_redraw()
		return
	if code.begins_with("mode"):
		if mode == int(code.right(1)):
			return
		mode = int(code.right(1))
	elif code == "countries":
		countries = 7 if countries == 3 else 3
	elif code == "seeds":
		seeds = (seeds + 1) % SEEDS.size()
	elif code.begins_with("roster"):
		var side := int(code.substr(6, 1))
		var choices := Encounter.SQUADS.keys()
		if not side:
			choices.append_array(Encounter.FORTS.keys())
		var delta := 1 if code.ends_with("+") else -1
		rosters[side] = choices[posmod(choices.find(rosters[side]) + delta, choices.size())]
	elif code == "ability":
		disabled = 1 - disabled
	elif code.begins_with("pilot"):
		var side := int(code.right(1))
		pilots[side] = (pilots[side] + 1) % Balance.STYLES.size()
	elif code.begins_with("unit") or code.begins_with("size"):
		var side := int(code.substr(4, 1))
		var delta := 1 if code.ends_with("+") else -1
		if code.begins_with("unit"):
			units[side] = posmod(units[side] + delta, Balance.UNITS.size())
		else:
			amounts[side] = clampi(amounts[side] + delta, 1, 12)
	start()
	queue_redraw()


func _draw() -> void:
	regions.clear()
	draw_texture_rect(CHART, Rect2(0, 0, 1600, 900), false)
	draw_rect(Rect2(0, 0, 1600, 900), Color("081319de"))
	box(98, 64, 8, 47, ORANGE)
	label("SIMULATOR", 126, 105, 49, TEXT, true)
	var tabs := ["Duel", "Ability impact", "Troops", "Tournament", "Mixed forces", "Lobby"]
	var order := [5, 0, 3, 1, 2, 4]
	for i in order.size():
		button("mode" + str(order[i]), tabs[order[i]], 397 + i * 150, 62, 142, 52, order[i] == mode)
	button("setup", "BACK TO SETUP", 1300, 62, 200, 52)
	button("profiles", "Balance   /   " + Profile.label(), 1275, 803, 225, 48)
	if arena:
		draw_teams()
	elif mode in [2, 4]:
		draw_encounters()
	elif mode == 3:
		draw_tournament()
	else:
		draw_balance()


func draw_encounters() -> void:
	label(
		"Each test runs twice with starting positions reversed. Both teams can fire simultaneously.",
		102,
		167,
		22,
		DIM
	)
	for i in 2:
		var x := 100 + i * 713
		var kind: String = Balance.UNITS[units[i]]
		var tint := RED if i else BLUE
		surface(Rect2(x, 202, 687, 158), BG, 15, LINE, true)
		if mode == 4:
			draw_roster(i, x, tint)
			continue
		label("RED    /    CHALLENGER" if i else "BLUE    /    GARRISON", x + 27, 246, 22, tint, true)
		label(
			"%d credits" % [amounts[i] * C.COST[kind]],
			x + 400,
			246,
			23,
			GOLD,
			true,
			258,
			HORIZONTAL_ALIGNMENT_RIGHT
		)
		button("unit%d-" % i, "<", x + 27, 275, 50, 53)
		label(C.NAMES[kind], x + 80, 309, 25, TEXT, true, 239, HORIZONTAL_ALIGNMENT_CENTER)
		button("unit%d+" % i, ">", x + 322, 275, 50, 53)
		button("size%d-" % i, "-", x + 452, 275, 50, 53)
		label(str(amounts[i]), x + 505, 309, 27, TEXT, true, 101, HORIZONTAL_ALIGNMENT_CENTER)
		button("size%d+" % i, "+", x + 609, 275, 50, 53)
	surface(Rect2(100, 388, 1400, 380), BG, 16, LINE, true)
	label("STARTING DISTANCE" if mode == 4 else "LOCATION", 130, 434, 20, DIM, true)
	for i in 2:
		label(("RED" if i else "BLUE") + " ON LEFT", 530 + i * 482, 434, 20, RED if i else BLUE, true)
	for i in SPREADS.size() if mode == 4 else 4:
		var key: String = SHELTERS[i]
		var y := 494 + i * 76
		box(130, y - 37, 1338, 1, LINE)
		if mode == 4:
			label("%d cells" % (16 + 2 * SPREADS[i]), 130, y, 24, TEXT, true)
		else:
			label(C.NAMES[key] if key else "Open ground", 130, y, 24, TEXT, true)
		if mode == 2 and i:
			label("%d seats" % C.GARRISONS[key], 332, y, 21, DIM)
		for j in 2:
			var index := i * 2 + j
			var left := 530 + j * 482
			if index >= results.size():
				label("Cannot occupy" if index >= case_count() else "Running…", left, y, 20, DIM)
				continue
			var r: Dictionary = results[index]
			var victor: int = r.winner
			label(
				["Time limit", "Blue wins", "Red wins", "Draw"][victor + 1],
				left,
				y,
				23,
				[DIM, BLUE, RED, TEXT][victor + 1],
				true
			)
			label(
				(
					"%.1fs   /   %d blue, %d red left"
					% [float(r.ticks) / Balance.Match.HZ, r.blue_left, r.red_left]
				),
				left + 116,
				y,
				20,
				TEXT
			)
			if mode == 4 and rosters[0] in Encounter.FORTS:
				label("%d defences left" % r.blue_structures, left + 116, y + 24, 17, GOLD)
			elif r.get("evacuated", false):
				label("Evacuated", left + 116, y + 24, 17, GOLD)
	label(
		(
			"Blue can bring fixed defences. Counts show surviving troops and vehicles. Tests stop at 90 seconds."
			if mode == 4
			else "Eligible troops take shelter. Extra units fight outside. Each test stops at 90 seconds."
		),
		102,
		818,
		21,
		DIM
	)


func draw_balance() -> void:
	button("pilot0", "Blue   /   " + Balance.STYLES[pilots[0]], 100, 148, 218, 48)
	button("pilot1", "Red   /   " + Balance.STYLES[pilots[1]], 330, 148, 218, 48)
	label(
		(
			"%s    /    %s    /    %s victory"
			% [C.MAPS[options.map].name, C.DIFFICULTY[options.level], Rules.OPTIONS[2][options.victory]]
		),
		578,
		179,
		22,
		DIM
	)
	if mode == 1:
		button(
			"ability",
			(
				("Red" if disabled else "Blue")
				+ "   /   "
				+ C.NATIONS[options.enemy if disabled else options.player][2]
			),
			1130,
			148,
			370,
			48
		)
	var rows := [
		"First combat vehicle",
		"First wave sent",
		"First hit on enemy base",
		"Troops trained",
		"Vehicles built",
		"Aircraft built",
		"Ore credits",
		"Oil credits",
		"Sites captured",
		"Abilities used",
		"Enemies destroyed"
	]
	for i in 2:
		var game := trials[i]
		var x := 100 + i * 713
		surface(Rect2(x, 218, 687, 555), Color(BG, .97), 17, LINE, true)
		button("replay" + str(i), "Replay", x + 232, 233, 122, 39)
		var title := "SWAPPED" if i else "ORIGINAL"
		if mode == 1:
			title = "ABILITY OFF" if i else "ABILITY ON"
		label(title, x + 28, 263, 25, TEXT, true)
		label(
			game.result() + "    /    " + Balance.clock(game.sim.tick),
			x + 300,
			263,
			23,
			GREEN if game.done() else DIM,
			true,
			358,
			HORIZONTAL_ALIGNMENT_RIGHT
		)
		box(x + 28, 284, 630, 3, LINE)
		box(x + 28, 284, 630.0 * game.sim.tick / Balance.LIMIT, 3, GREEN)
		for row in rows.size():
			var y := 360 + row * 38
			if row in [3, 6, 8]:
				box(x + 28, y - 25, 630, 1, LINE)
			label(rows[row], x + 28, y, 21, DIM)
		for side in 2:
			var left := x + 276 + side * 197
			var nation: String = C.NATIONS[game.sim.players[side].nation][0]
			var color := RED if side else Color("7acbff")
			label(nation, left, 323, 22, color, true, 178, HORIZONTAL_ALIGNMENT_CENTER)
			if not game.sim.tick:
				continue
			var values := game.stats(side)
			for row in values.size():
				label(
					str(values[row]), left, 360 + row * 38, 22, TEXT, true, 178, HORIZONTAL_ALIGNMENT_CENTER
				)
	var note := "Stock uses the selected AI. Hold protects income. Tempo sends waves from 2:00."
	if mode == 1:
		note = "Same positions. Only the selected ability is disabled in the second game. Landmarks stay available."
	label(note, 102, 815, 21, DIM)
	label(
		"Click a pilot to restart. Games stop at 30:00. Production excludes free units. Replay shows income and army value.",
		102,
		846,
		19,
		DIM
	)


func draw_roster(side: int, x: int, tint: Color) -> void:
	var key: String = rosters[side]
	var roster := Encounter.roster(key)
	var items := []
	for kind in roster:
		items.append("%d %s" % [roster[kind], C.NAMES[kind]])
	button("roster%d-" % side, "<", x + 25, 228, 48, 47)
	label(
		("RED" if side else "BLUE") + "   /   " + key.capitalize(),
		x + 84,
		259,
		24,
		tint,
		true,
		226,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	button("roster%d+" % side, ">", x + 323, 228, 48, 47)
	label(
		"%d credits" % Encounter.cost(roster), x + 390, 259, 23, GOLD, true, 266, HORIZONTAL_ALIGNMENT_RIGHT
	)
	label("     +     ".join(items), x + 27, 325, 23, TEXT)


func export_cup() -> void:
	var path := "user://tournament.json"
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		exported = "Could not write " + path
		return
	var settings := cup.settings.duplicate()
	settings.mode = "tournament"
	settings.erase("player")
	settings.erase("enemy")
	settings.seed = cup.fixtures[0].seed
	settings.swap = int(settings.swap)
	settings.countries = ",".join(cup.standings.map(func(row): return row.id))
	settings.balance = Profile.label().to_lower()
	if settings.balance == "custom":
		settings.balance = Profile.LOCAL
	settings.pairs = SEEDS[seeds]
	settings.left = Balance.STYLES[pilots[0]].to_lower()
	settings.right = Balance.STYLES[pilots[1]].to_lower()
	var report := {
		"settings": settings, "profile": Profile.current(), "table": cup.table(), "runs": cup.results
	}
	exported = (
		(
			"Saved %d games to " % cup.results.size()
			if file.store_string(JSON.stringify(report, "  "))
			else "Could not write "
		)
		+ path
	)


func draw_tournament() -> void:
	button("pilot0", "Blue   /   " + Balance.STYLES[pilots[0]], 100, 148, 218, 48)
	button("pilot1", "Red   /   " + Balance.STYLES[pilots[1]], 330, 148, 218, 48)
	button("countries", "%d countries" % countries, 560, 148, 190, 48)
	button("seeds", "%d seed%s" % [SEEDS[seeds], "s" if seeds else ""], 762, 148, 156, 48)
	if not cup.done():
		button("pause", "Resume" if paused else "Pause", 1145, 148, 156, 48)
	button("export", "Export JSON", 1313, 148, 187, 48)
	surface(Rect2(100, 224, 885, 539), BG, 15, LINE, true)
	for column in [
		["COUNTRY", 130],
		["PLAYED", 348],
		["W", 450],
		["L", 510],
		["DRAW", 568],
		["LIMIT", 653],
		["WIN RATE", 741]
	]:
		label(column[0], column[1], 274, 19, DIM, true)
	var y := 334
	for row in cup.ranking():
		box(130, y - 37, 817, 1, LINE)
		label(row.country, 130, y, 24, TEXT, true)
		var values := [row.played, row.wins, row.losses, row.draws, row.timeouts]
		for i in values.size():
			label(
				str(values[i]),
				[350, 423, 484, 559, 639][i],
				y,
				22,
				TEXT,
				true,
				68,
				HORIZONTAL_ALIGNMENT_CENTER
			)
		box(741, y - 14, 129, 8, LINE)
		box(741, y - 14, 1.29 * row.rate, 8, GREEN)
		label(
			"%.1f%%" % row.rate if row.played else "–",
			877,
			y,
			21,
			GREEN,
			true,
			76,
			HORIZONTAL_ALIGNMENT_RIGHT
		)
		y += 63
	surface(Rect2(1008, 224, 492, 539), BG, 15, LINE, true)
	var total := cup.fixtures.size()
	var n := cup.results.size()
	label("%d / %d   GAMES" % [n, total], 1038, 275, 25, TEXT, true)
	box(1038, 294, 430, 5, LINE)
	box(1038, 294, 430. * n / total, 5, GREEN)
	var now := "Tournament complete"
	if not cup.done():
		var f := cup.fixtures[n]
		now = "%s   vs   %s" % [C.NATIONS[f.blue][0], C.NATIONS[f.red][0]]
	label(now, 1038, 343, 22, TEXT, true)
	label(
		(
			"%s   /   %s   /   %s"
			% [
				C.MAPS[options.map].name,
				C.DIFFICULTY[options.level],
				Balance.Match.Bot.PERSONALITIES[options.get("personality", 0)]
			]
		),
		1038,
		380,
		20,
		DIM
	)
	label("WINS BY START AND TEAM", 1038, 447, 19, DIM, true)
	var wins := cup.side_wins + cup.team_wins
	for i in 4:
		y = 493 + i * 49
		label(["Left", "Right", "Blue", "Red"][i], 1038, y, 23, TEXT)
		box(1120, y - 14, 217, 9, LINE)
		var fraction := float(wins[i]) / maxi(1, n)
		box(1120, y - 14, 217 * fraction, 9, [GOLD, GOLD, BLUE, RED][i])
		label(
			"%d   /   %.1f%%" % [wins[i], 100. * fraction],
			1340,
			y,
			20,
			TEXT,
			true,
			126,
			HORIZONTAL_ALIGNMENT_RIGHT
		)
	label("%d draws     /     %d time limits" % [cup.draws, cup.timeouts], 1038, 712, 21, DIM)
	label(
		"Each pair swaps starting locations. Multiple seeds enable mirrored supply crates. Win rates include all finished games.",
		102,
		815,
		20,
		DIM
	)
	label(
		(
			exported
			if exported
			else "Change a pilot, country count or seed count to restart. Export saves finished games."
		),
		102,
		846,
		19,
		DIM
	)


func draw_teams():
	var finished := arena.winner != -1 or arena.tick >= Balance.LIMIT
	var status := "Running" if not paused else "Paused"
	if finished:
		if arena.winner < 0:
			status = "Time limit"
		elif arena.winner == 2:
			status = "Draw"
		else:
			var team: int = arena.winning_team if arena.players.size() > 2 else arena.seats[arena.winner].team
			status = "Team " + Match.Roster.LETTERS[team] + " wins"
	label(
		C.MAPS[options.map].name + "    /    " + Balance.clock(arena.tick) + "    /    " + status,
		103,
		197,
		31,
		GREEN,
		true
	)
	button("rotate", "Rotate starts  %d/%d" % [rotation_index + 1, arena.players.size()], 895, 158, 204, 49)
	button("moments", "History", 1112, 158, 169, 49)
	if not finished:
		button("pause", "Resume" if paused else "Pause", 1294, 158, 206, 49)
	var columns := [119, 235, 492, 721, 888, 1040, 1192, 1321]
	for i in columns.size():
		label(
			["Team", "Country", "Style", "First wave", "Income", "Units", "Kills", "Opponents hit"][i],
			columns[i],
			259,
			20,
			DIM,
			true
		)
	for i in arena.players.size():
		var row: Dictionary = arena.seats[i]
		var b := arena.players[i]
		var y := 312 + i * 54
		var ai = arena.bots[i]
		var values := [
			Match.Roster.LETTERS[row.team],
			C.NATIONS[b.nation][0],
			Match.Bot.PERSONALITIES[row.style],
			Balance.clock(ai.first_attack) if ai.first_attack >= 0 else "Waiting",
			str(b.earned + b.oil_income),
			str(b.produced[0] + b.produced[1] + b.produced[2]),
			str(b.kills),
			str(targets[i].size())
		]
		surface(Rect2(99, y - 33, 1401, 46), Color(arena.tint(i), .14), 7)
		for j in values.size():
			label(values[j], columns[j], y, 22, arena.tint(i).lightened(.48) if j < 2 else TEXT, true)
		if i in arena.eliminated:
			label("Out", 1423, y, 21, RED, true)
	label("The computer plays your seat. Each row uses its lobby difficulty and style.", 101, 760, 21, DIM)
