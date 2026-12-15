extends SceneTree
## JSON runner for the same fixtures as the in-game simulator.
const Balance = preload("res://game/simulation/balance.gd")
const Tournament = preload("res://game/simulation/tournament.gd")
const Profile = preload("res://game/simulation/profile.gd")
const Encounter = preload("res://game/simulation/encounter.gd")
const Rules = preload("res://game/simulation/skirmish_rules.gd")
const C = Balance.C
const HELP := """godot --headless --no-header --script tools/simulate.gd --
  --mode=skirmish --left=stock --right=tempo --map=2 --level=1 --blue=0 --red=3
  --mode=ability --disable=blue --left=hold --right=stock
  --mode=troops --left=infantry --left-count=6 --right=armour --right-count=1
  --mode=tournament --countries=0,3,6 --level=2 --seed=42 --pairs=1 --crates=1
  --mode=mixed --left=outpost --right=combined --pairs=10 --seed=42
  --balance=quick --personality=2
  --scenario=/path/to/scenario.json  --pairs=1 --seed=42 --crates=1 --trace=1
See docs/simulator.md for the available settings."""
const BOUNDS := {
	"map": [0, 4],
	"level": [0, 2],
	"blue": [0, 6],
	"red": [0, 6],
	"left-count": [1, 12],
	"right-count": [1, 12],
	"pairs": [1, 100],
	"seed": [0, 2147483500],
	"trace": [0, 1],
	"personality": [0, 6],
	"swap": [0, 1]
}


func _initialize() -> void:
	var flags := {}
	for arg in OS.get_cmdline_user_args():
		if arg == "--help":
			print(HELP)
			quit()
			return
		var parts := arg.trim_prefix("--").split("=", true, 1)
		if parts.size() != 2:
			fail("Use --key=value arguments.")
			return
		flags[parts[0]] = parts[1]
	var config := {}
	var saved_profile: Variant = null
	if flags.has("scenario"):
		var path: String = flags.scenario
		flags.erase("scenario")
		var file := FileAccess.open(path, FileAccess.READ)
		var parsed = JSON.parse_string(file.get_as_text()) if file else null
		if not parsed is Dictionary:
			fail("Expected a readable JSON scenario.")
			return
		# A saved report is also a scenario. Its overrides survive edits to the original profile.
		if parsed.get("settings") is Dictionary and parsed.get("profile") is Dictionary:
			config = parsed.settings
			if not flags.has("balance"):
				saved_profile = parsed.profile
		else:
			config = parsed
	config.merge(flags, true)
	var error := validate(config)
	if error:
		fail(error)
		return
	error = Profile.apply(saved_profile) if saved_profile != null else Profile.load_profile(config.balance)
	if error:
		fail(error)
		return
	var report := {"settings": config, "profile": Profile.current()}
	match config.mode:
		"troops":
			report.runs = encounters(config)
		"mixed":
			report.runs = mixed(config)
		"tournament":
			var setup := config.duplicate()
			setup.swap = bool(setup.swap)
			var tournament := Tournament.new(setup, countries(config.countries), pilots(config), config.pairs)
			while not tournament.done():
				tournament.advance(Balance.LIMIT)
			report.runs = tournament.results
			report.table = tournament.table()
		_:
			report.runs = games(config)
	print(JSON.stringify(report, "  "))
	quit()


func fail(reason: String) -> void:
	printerr(reason)
	printerr(HELP)
	quit(1)


func validate(config: Dictionary) -> String:
	config.merge({"mode": "skirmish", "balance": "standard"})
	if not config.balance is String:
		return "Balance must be a preset or path."
	if config.mode not in ["skirmish", "ability", "troops", "mixed", "tournament"]:
		return "Unknown simulation mode."
	var troops: bool = config.mode == "troops"
	var mixed_mode: bool = config.mode == "mixed"
	var keys := ["mode", "left", "right", "balance"]
	if troops:
		keys.append_array(["left-count", "right-count"])
		config.merge({"left": "infantry", "right": "armour", "left-count": 6, "right-count": 1})
	elif mixed_mode:
		keys.append_array(["pairs", "seed"])
		config.merge({"left": "outpost", "right": "combined", "pairs": 1, "seed": 42})
	else:
		keys.append_array(["map", "level", "personality", "seed", "pairs", "swap"])
		if config.mode == "tournament":
			keys.append("countries")
			config.merge({"countries": "0,1,2,3,4,5,6"})
			if not config.countries is String or countries(config.countries).size() < 2:
				return "Choose two or more unique country IDs from 0 to 6."
		else:
			keys.append_array(["blue", "red", "trace"])
			config.merge({"blue": 0, "red": 3, "trace": 0})
		keys.append_array(Rules.KEYS)
		config.merge(Rules.defaults())
		config.merge(
			{"left": "stock", "right": "stock", "map": 2, "level": 1, "personality": 0, "swap": 0, "pairs": 1}
		)
		if config.mode == "ability":
			keys.append("disable")
			config.merge({"disable": "blue"})
			if config.disable not in ["blue", "red"]:
				return "Disable either blue or red."
	for team in ["left", "right"]:
		var choices := Balance.UNITS if troops else ["stock", "hold", "tempo"]
		if mixed_mode:
			choices = Encounter.SQUADS.keys()
			if team == "left":
				choices.append_array(Encounter.FORTS.keys())
		if config[team] not in choices:
			return "Choose " + team + " from " + ", ".join(choices)
	for key in config:
		if key not in keys:
			return "Unexpected option " + key
		var bounds: Array = BOUNDS.get(key, [])
		if key in Rules.KEYS:
			bounds = [0, Rules.OPTIONS[Rules.KEYS.find(key)].size() - 1]
		if not bounds:
			continue
		# Godot parses JSON numbers as floats. Keep integers and reject fractions.
		if config[key] is float and config[key] == floor(config[key]):
			config[key] = int(config[key])
		var value := str(config[key])
		if not value.is_valid_int() or int(value) < bounds[0] or int(value) > bounds[1]:
			return "Invalid %s. Choose %d to %d." % [key, bounds[0], bounds[1]]
		config[key] = int(value)
	if not troops and not mixed_mode:
		config.merge({"seed": 2001 + config.map})
		if config.pairs > 1 and not config.crates:
			return "Enable crates for distinct seeds. Otherwise a single pair covers both starts."
	return ""


func encounters(config: Dictionary) -> Array:
	var runs := []
	var shelters := ["", "inn", "warehouse", "hall"] if config.left in C.OCCUPANTS else [""]
	for shelter in shelters:
		for reverse in [false, true]:
			var r := Encounter.run(
				config.left, config["left-count"], config.right, config["right-count"], shelter, reverse
			)
			r.location = shelter if shelter else "open"
			r.first = "red" if reverse else "blue"
			r.blue_cost = C.COST[config.left] * config["left-count"]
			r.red_cost = C.COST[config.right] * config["right-count"]
			runs.append(r)
	return runs


func countries(value: String) -> Array:
	var ids := []
	for code in value.split(","):
		if not code.is_valid_int() or int(code) not in range(C.NATIONS.size()) or int(code) in ids:
			return []
		ids.append(int(code))
	return ids


func mixed(config: Dictionary) -> Array:
	var runs := []
	var a := Encounter.roster(config.left)
	var b := Encounter.roster(config.right)
	for pair in config.pairs:
		var rng := RandomNumberGenerator.new()
		rng.seed = config.seed + pair
		var spread := rng.randi_range(-2, 3) if config.pairs > 1 else 0
		var formation := Encounter.ROW_OFFSETS.duplicate()
		# A seeded row permutation keeps the two legs of a pair comparable.
		if config.pairs > 1:
			for i in range(formation.size() - 1, 0, -1):
				var index := rng.randi_range(0, i)
				var keep: int = formation[i]
				formation[i] = formation[index]
				formation[index] = keep
		for reverse in [false, true]:
			var result := Encounter.mixed(a, b, reverse, spread, formation)
			result.seed = rng.seed
			runs.append(result)
	return runs


func pilots(config: Dictionary) -> Array:
	return [Balance.STYLES.find(config.left.capitalize()), Balance.STYLES.find(config.right.capitalize())]


func games(config: Dictionary) -> Array:
	var runs := []
	var options := config.duplicate()
	options.player = config.blue
	options.enemy = config.red
	options.swap = bool(config.swap)
	var styles := pilots(config)
	for pair in config.pairs:
		options.seed = config.seed + pair
		for second in [false, true]:
			var disable := -1
			if config.mode == "ability" and second:
				disable = 0 if config.disable == "blue" else 1
			var game := Balance.new(options, second and config.mode == "skirmish", styles, disable)
			var timeline := []
			while not game.done():
				game.advance(60 * Balance.Match.HZ)
				if config.trace and not game.done():
					timeline.append(game.summary())
			var result := game.summary()
			result.seed = options.seed
			result.disabled = [null, "blue", "red"][disable + 1]
			if config.trace:
				result.timeline = timeline
			runs.append(result)
	return runs
