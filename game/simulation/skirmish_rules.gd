extends RefCounted
## Match options are saved as indices. Keep the original opening as the default.
const C = preload("res://game/catalog.gd")
const E = preload("res://game/simulation/entity.gd")
const LABELS := ["Starting credits", "Starting units", "Victory", "Supply crates", "Repack HQ"]
const KEYS := ["funds", "army", "victory", "crates", "repack"]
const OPTIONS := [
	["5,000", "7,000", "10,000", "15,000"],
	["MCV", "Patrol", "Convoy"],
	["HQ", "Buildings", "Elimination"],
	["Off", "On"],
	["Off", "On"]
]
const DEFAULTS := [1, 0, 0, 0, 1]
const FUNDS := [5000, C.STARTING_CREDITS, 10000, 15000]
const STARTERS := [
	[], ["infantry", "infantry", "scout"], ["guard", "infantry", "pathfinder", "engineer", "scout", "armour"]
]
var victory := 0
var crates := false
var repack := true
enum Reward { REPAIR = -1, SCOUT = -2, VETERAN = -3 }
var drops := {}
var rng := RandomNumberGenerator.new()


static func defaults() -> Dictionary:
	var settings := {}
	for i in KEYS.size():
		settings[KEYS[i]] = DEFAULTS[i]
	return settings


func setup(sim, options: Dictionary) -> void:
	var rules := defaults()
	for i in KEYS.size():
		var key: String = KEYS[i]
		if options.has(key) and int(options[key]) in range(OPTIONS[i].size()):
			rules[key] = int(options[key])
	victory = rules.victory
	crates = rules.crates == 1
	repack = rules.repack == 1
	rng.seed = int(options.get("seed", 2001 + sim.field.index))
	for side in sim.spawn_order:
		var b = sim.players[side]
		b.cash = FUNDS[rules.funds]
		var direction := 1 if b.home.x < sim.field.size / 2 else -1
		var i := 0
		for kind in STARTERS[rules.army]:
			sim.add(kind, b.side, b.home + Vector2i(3 + i / 3, i % 3 - 1) * direction)
			i += 1
		b.refresh(sim.entities.values())
	if crates:
		supply_drop(sim)


func supply_drop(sim) -> void:
	if drops.size() >= 6:
		return
	for attempt in 50:
		var a := Vector2i(
			rng.randi_range(sim.field.size / 4, sim.field.size / 2 - 1),
			rng.randi_range(10, sim.field.size - 11)
		)
		var b: Vector2i = sim.field.mirror(a)
		if not sim.field.is_clear(a) or not sim.field.is_clear(b) or drops.has(a) or drops.has(b):
			continue
		var value := rng.randi_range(2, 5) * 100
		if sim.tick > 0 and rng.randi_range(0, 3) != 0:
			value = -rng.randi_range(1, 3)
		drops[a] = value
		drops[b] = value
		break


func reveal_survivors(base) -> bool:
	# Both opponents get the same endgame contacts once command is lost.
	return victory != 0 and not base.has("hq") and not base.has("mcv")


func is_objective(u: E) -> bool:
	if u.side < 0 or u.site or u.kind == "wall" or u.aboard:
		return false
	if u.garrison:
		return victory == 2 and not u.passengers.is_empty()
	return u.kind in ["hq", "mcv"] or victory == 2 or (victory == 1 and not u.mobile)


func collect(sim, unit: E, reward: int) -> void:
	var message := ""
	match reward:
		Reward.REPAIR:
			for ally: E in sim.entities.values():
				if ally.side == unit.side and ally.mobile and ally.hp > 0 and ally.hp < ally.max_hp and ally.pos.distance_to(unit.pos) <= 6:
					ally.hp = ally.max_hp
					message = "Field repairs"
		Reward.SCOUT:
			var cell: Vector2i = sim.field.near(unit.cell(), sim.traffic, 3)
			if cell.x >= 0 and sim.field.route(unit.cell(), cell):
				sim.add("scout", unit.side, cell)
				message = "Scout reinforcement"
		Reward.VETERAN:
			if C.DAMAGE.has(unit.kind) and unit.rank + 1 < C.RANKS.size():
				unit.rank += 1
				unit.promoted_tick = sim.tick
				message = "Unit promoted"
	if message.is_empty():
		var amount := reward if reward > 0 else 300
		sim.players[unit.side].cash += amount
		message = "+%d credits" % amount
	sim.notice(unit.side, "cash", "Supply crate   " + message, unit.pos)


func update(sim) -> void:
	if crates and sim.tick % 1200 == 0:
		supply_drop(sim)
	if crates and drops:
		for p in drops.keys():
			if not sim.field.is_clear(p):
				drops.erase(p)
				continue
			var unit: E = sim.entities.get(sim.traffic.get(p, 0))
			if unit and unit.hp > 0 and not unit.aboard and unit.kind not in C.FLYERS:
				collect(sim, unit, drops[p])
				drops.erase(p)
	if victory == 0 or sim.players.size() > 2:
		return
	var remaining := [false, false]
	for u: E in sim.entities.values():
		if not is_objective(u):
			continue
		remaining[u.side] = true
		if remaining[0] and remaining[1]:
			return
	sim.winner = 0 if remaining[0] else (1 if remaining[1] else 2)
