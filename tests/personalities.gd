extends SceneTree
## Controlled planning tests and complete openings through the normal Match clock.
const Match = preload("res://game/simulation/match.gd")
const Bot = Match.Bot
const Style = Bot.Style
var failures := 0


func check(ok: bool, context: String) -> void:
	if not ok:
		failures += 1
		push_error(context)


func check_waves() -> void:
	for personality in Bot.PERSONALITIES.size():
		for difficulty in 3:
			var sim := Match.new(2, 0, 3, difficulty, personality % 2 == 0, {"personality": personality})
			var bot: Bot = sim.bots[0]
			check(bot.personality == personality, "Skirmish personality selection")
			sim.deploy(0)
			sim.step()
			var b := sim.players[1]
			var jet := sim.add("jet", 1, b.home)
			for i in 20:
				sim.add("infantry", 1, b.home + Vector2i(i % 4, 4 + i / 4))
			b.refresh(sim.entities.values())
			var launch: int = Bot.FIRST_WAVE[difficulty] * Match.HZ
			sim.tick = launch - 1
			bot.think(sim)
			check(bot.first_attack == -1 and jet.action == "idle", "Raided before announced opening")
			sim.tick = launch
			bot.think(sim)
			var sent := 0
			for unit in sim.entities.values():
				if unit.side == 1 and unit.action == "advance":
					sent += 1
			check(sent > 0 and sent <= Bot.OPENING_FORCE[difficulty], "Opening group limit")
			check(bot.first_attack == launch, "Opening delayed despite idle troops")
			if personality == Style.AGGRESSIVE:
				check(bot.push - launch < Bot.INTERVAL[difficulty] * Match.HZ, "Aggressive pacing")
			if personality == Style.AIR:
				check(jet.action == "advance", "Air personality includes its aircraft")


func check_choices() -> void:
	var sim := Match.new(2, 0, 3, 1)
	var bot: Bot = sim.bots[0]
	var b := sim.players[1]
	sim.deploy(0)
	sim.step()
	sim.add("power", 1, b.home + Vector2i(3, 3))
	sim.add("barracks", 1, b.home + Vector2i(-4, -3))
	sim.add("refinery", 1, b.home + Vector2i(-1, 5))
	sim.add("factory", 1, b.home + Vector2i(5, -4))
	b.refresh(sim.entities.values())
	var jet := sim.add("jet", 0, sim.players[0].home)
	var tank := sim.add("armour", 0, sim.players[0].home)
	bot.personality = Style.ADAPTIVE
	var hidden := bot.survey(sim, b)
	check(not hidden.enemy_armour and not hidden.enemy_air, "Hidden units affected production")
	jet.pos = b.home + Vector2i(5, 0)
	tank.pos = b.home + Vector2i(6, 0)
	var seen := bot.survey(sim, b)
	check(seen.enemy_armour == 1 and seen.enemy_air == 1, "Enemy composition from sight")
	seen.fields.clear()
	bot.construct_base(sim, b, seen)
	bot.recruit(b, seen)
	check(b.current(1).get("kind") == "skyguard", "Adaptive responds to visible aircraft")
	check(b.current(2).get("kind") == "breaker", "Adaptive responds to visible vehicles")

	b.queues[1].clear()
	b.queues[2].clear()
	bot.personality = Style.DEFENSIVE
	bot.construct_base(sim, b, seen)
	check(b.current(1).get("kind") == "post", "Defensive base")
	bot.level = 0
	bot.phase = 2
	bot.recruit(b, seen)
	check(not b.current(2), "Relaxed leaves empty production intervals")
	bot.phase = 4
	bot.recruit(b, seen)
	check(not b.current(2).is_empty(), "Relaxed resumes production")


func check_openings() -> void:
	var sim := Match.new(2, 0, 3, 1)
	var industrial: Bot = sim.bots[0]
	industrial.personality = Style.INDUSTRIAL
	var territorial := Bot.new(0, 1)
	territorial.personality = Style.TERRITORIAL
	sim.bots.append(territorial)
	for i in 150 * Match.HZ:
		sim.step()
	check(sim.players[1].counts.get("refinery", 0) >= 2, "Industrial adds a second refinery")
	check(sim.players[1].counts.get("miner", 0) >= 3, "Industrial invests in miners")
	check(sim.players[0].captured >= 3, "Territorial pursues sites early")
	check(sim.players[0].has("pump"), "Territorial secures an oil pump")
	check(territorial.first_attack == -1 and industrial.first_attack == -1, "No early wave")


func _initialize() -> void:
	check_waves()
	check_choices()
	check_openings()
	print("All AI personalities, difficulty pacing, scouting and economy. Failures ", failures)
	quit(1 if failures else 0)
