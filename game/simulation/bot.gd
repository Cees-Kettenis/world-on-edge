extends RefCounted
const E = preload("res://game/simulation/entity.gd")
const C = preload("res://game/catalog.gd")
const Base = preload("res://game/simulation/base.gd")
enum Style { BALANCED, DEFENSIVE, AGGRESSIVE, INDUSTRIAL, AIR, TERRITORIAL, ADAPTIVE }
const PERSONALITIES := [
	"Balanced", "Defensive", "Aggressive", "Industrial", "Air superiority", "Territorial", "Adaptive"
]
const PERSONALITY_TIPS := [
	"Mixes development, exploration and attacks.",
	"Fortifies the base and holds troops in reserve.",
	"Trains troops early and sends smaller groups more often.",
	"Adds a refinery and runs a larger vehicle force.",
	"Prioritises the airfield and flies larger groups.",
	"Captures sites and occupies more buildings.",
	"Changes production to counter units it has spotted."
]
var personality := Style.BALANCED:
	set(value):
		personality = value if value in range(PERSONALITIES.size()) else Style.BALANCED
var side: int
var level: int
var next := 0
var push := 0
var phase := 0
var waves := 0
var first_attack := -1
const FIRST_WAVE := [480, 330, 235]
const INTERVAL := [150, 115, 90]
const OPENING_FORCE := [4, 8, 14]
const ARMY_LIMIT := [9, 16, 25]
const PLAN := ["power", "refinery", "barracks", "factory", "power", "ops"]
const EARLY_TROOPS := ["power", "barracks", "refinery", "factory", "power", "ops"]
const INDUSTRY := ["power", "refinery", "barracks", "factory", "power", "refinery", "ops"]
const OFFSETS := [
	Vector2i(-5, -4),
	Vector2i(-2, 5),
	Vector2i(5, 0),
	Vector2i(-1, -6),
	Vector2i(5, 5),
	Vector2i(-6, 4),
	Vector2i(2, -7),
	Vector2i(-7, 0),
	Vector2i(2, 6)
]


# This short-lived snapshot holds only friendly units, public landmarks and
# contacts the player on this side could see. No hidden army counts enter planning.
class Survey:
	var army: Array[E] = []
	var vehicles := 0
	var crew: Array[E] = []
	var jets: Array[E] = []
	var fields: Array[E] = []
	var occupied := 0
	var shelter: E
	var rich: E
	var objective: E
	var threat: E
	var enemy_air := 0
	var enemy_armour := 0
	var enemy_troops := 0


func _init(owner: int, difficulty: int) -> void:
	side = owner
	level = difficulty
	push = FIRST_WAVE[level] * Base.HZ


func corner_for(home: Vector2i, size: int, kind: String, offset: Vector2i) -> Vector2i:
	# Mirroring just the origin shortens one side's ore run by a footprint.
	return home + offset if home.x >= size / 2 else home - offset - C.SIZE[kind] + Vector2i.ONE


func build(sim, b: Base, key: String, index: int) -> void:
	for i in OFFSETS.size():
		var offset: Vector2i = OFFSETS[(i + index) % OFFSETS.size()]
		for shift: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
			if sim.place(side, key, corner_for(b.home, sim.field.size, key, offset + shift)):
				return
	for offset: Vector2i in OFFSETS:
		if sim.place(side, key, corner_for(b.home, sim.field.size, key, offset * 2)):
			return


func survey(sim, b: Base) -> Survey:
	var info := Survey.new()
	var foe: int = sim.rival(side, waves)
	var far: Vector2i = sim.players[foe].home
	var exposed: bool = sim.rules.reveal_survivors(sim.players[foe])
	var reserved := {}
	for u: E in sim.entities.values():
		if u.aboard or u.hp <= 0:
			continue
		if u.side == side:
			if u.garrison:
				info.occupied += 1
			elif u.kind == "jet":
				info.jets.append(u)
			elif u.kind == "engineer":
				info.crew.append(u)
				if u.target:
					reserved[u.target] = true
			elif u.mobile and (C.DAMAGE.has(u.kind) or u.kind == "medic"):
				info.army.append(u)
				if u.kind in C.VEHICLES:
					info.vehicles += 1
				if u.action == "garrison":
					reserved[u.target] = true
			continue
		if sim.allied(side, u.side):
			continue
		var visible: bool = sim.visible(side, u.cell())
		if u.site:
			if u.kind == "depot" and u.side != -1:
				continue  # The completed crossing is public.
			if waves or u.distance(b.home) <= u.distance(far):
				info.fields.append(u)
			continue
		if u.garrison and (not visible or (u.side == -1 and u.hp > u.max_hp * C.EVACUATE_AT)):
			if (
				u.distance(b.home) <= u.distance(far)
				and (not info.shelter or u.distance(b.home) < info.shelter.distance(b.home))
			):
				info.shelter = u
		if u.kind == "rich" and visible and u.cargo > 0:
			if not info.rich or u.distance(b.home) < info.rich.distance(b.home):
				info.rich = u
		if not sim.hostile(side, u.side):
			continue
		if (
			u.side == foe
			and (visible or exposed or (not u.mobile and u.seen[side]))
			and sim.rules.is_objective(u)
		):
			if u.kind in ["hq", "mcv"] or not info.objective:
				info.objective = u
		if not visible:
			continue
		if u.distance(b.home) < 15 and (not info.threat or u.distance(b.home) < info.threat.distance(b.home)):
			info.threat = u
		if u.kind == "jet":
			info.enemy_air += 1
		elif u.kind in C.VEHICLES and u.kind in C.DAMAGE:
			info.enemy_armour += 1
		elif C.is_infantry(u.kind) and u.kind in C.DAMAGE:
			info.enemy_troops += 1
	info.fields = info.fields.filter(func(site: E): return not reserved.has(site.id))
	if info.shelter and reserved.has(info.shelter.id):
		info.shelter = null
	return info


func think(sim) -> void:
	if sim.tick < next:
		return
	next = sim.tick + [8, 4, 2][level] * Base.HZ
	if push > sim.tick:
		next = mini(next, push)
	var b: Base = sim.players[side]
	if b.has("mcv"):
		sim.deploy(side)
		return
	var info := survey(sim, b)
	construct_base(sim, b, info)
	recruit(b, info)
	assign_sites(sim, info)
	var miner: E = sim.find(side, "miner")
	if miner and info.rich and b.counts.get("miner", 0) >= 2:
		miner.field_id = info.rich.id
	if b.cooldown == 0 and b.has("barracks"):
		if b.ability == "modular" and miner:
			for off in OFFSETS:
				if sim.place(side, "refinery", miner.cell() + Vector2i(Vector2(off) * .6), true):
					break
		elif b.ability != "grid" or b.supply - b.demand < 25:
			sim.ability(side)
	dispatch(sim, b, info)
	phase += 1


func construct_base(sim, b: Base, info: Survey) -> void:
	# Resolve finished queues and recover if prerequisites disappeared meanwhile.
	for tab in 2:
		var job := b.current(tab)
		if not job:
			continue
		var kind: String = job.kind
		if b.missing(kind):
			if b.click(kind, true) == "hold":
				b.click(kind, true)
		elif b.ready(tab):
			var index := maxi(0, PLAN.find(kind)) if tab == 0 else (6 if kind == "airfield" else 3)
			build(sim, b, kind, index)
	if not b.current(0):
		var plan := PLAN
		if personality == Style.INDUSTRIAL:
			plan = INDUSTRY
		elif personality in [Style.AGGRESSIVE, Style.TERRITORIAL]:
			plan = EARLY_TROOPS
		var need := {}
		for kind in plan:
			need[kind] = need.get(kind, 0) + 1
			if b.counts.get(kind, 0) < need[kind]:
				b.queue(kind)
				break
		if not b.current(0) and b.has("ops"):
			var special: String = C.NATIONAL_BUILDING[b.nation]
			if b.supply < b.demand:
				b.queue("power")
			elif not b.has(b.landmark) and b.cash >= 700 and not b.missing(b.landmark):
				b.queue("power" if b.supply - b.demand < C.DEMAND.get(b.landmark, 0) else b.landmark)
			elif not b.has(special) and b.cash >= C.COST[special]:
				b.queue("power" if b.supply - b.demand < C.DEMAND.get(special, 0) else special)
	if b.current(1) or not b.has("barracks"):
		return
	if personality == Style.DEFENSIVE and b.counts.get("post", 0) < 2 and b.cash >= 400:
		b.queue("post")
	elif personality == Style.AIR and b.has("factory") and not b.has("airfield") and b.cash > 450:
		b.queue("airfield")
	elif (
		personality == Style.ADAPTIVE
		and info.enemy_air
		and b.has("factory")
		and b.counts.get("skyguard", 0) < 2
		and b.cash >= 550
	):
		b.queue("skyguard")
	elif b.has("ops"):
		if b.landmark == "skywatch" and not b.has("radar") and b.cash > 300:
			b.queue("radar")
		elif not b.has("airfield") and b.cash > 450:
			b.queue("airfield")
		elif b.counts.get("bunker", 0) < (2 if personality == Style.DEFENSIVE else 1) and b.cash > 850:
			b.queue("bunker")
		elif not b.has("skyguard") and b.cash > 900 and b.supply - b.demand >= 15:
			b.queue("skyguard")


func recruit(b: Base, info: Survey) -> void:
	# Free infantry from airports and country abilities must not block the factory.
	var limit := mini(25, ARMY_LIMIT[level] + waves * 4)
	var vehicle_limit := limit / (2 if personality == Style.INDUSTRIAL else 3)
	var crew_limit := 2 if personality == Style.TERRITORIAL else 1
	var mine_limit := 3 if personality == Style.INDUSTRIAL else 2
	var jet_limit := (1 if level == 0 else 2) + int(personality == Style.AIR)
	var want_miner: bool = not b.has("miner") or (b.counts.get("miner", 0) < mine_limit and b.cash > 720)
	var want_engineer: bool = (
		info.fields
		and info.crew.size() < crew_limit
		and (b.captured < 2 or phase % 5 == 0 or personality == Style.TERRITORIAL)
	)
	if b.has("factory") and want_miner and not b.current(3):
		b.queue("miner")
	if b.has("barracks") and want_engineer and not b.current(2) and b.cash > 100:
		b.queue("engineer")
	# Relaxed leaves gaps between batches without interrupting the economy.
	if level == 0 and phase % 4 in [2, 3]:
		return
	if b.has("airfield") and not b.current(4) and info.jets.size() < jet_limit and b.cash >= 350:
		b.queue("jet")
	var unique: String = C.NATIONAL_UNIT[b.nation]
	var can_special: bool = b.cash >= C.COST[unique] and not b.missing(unique) and b.counts.get(unique, 0) < 2
	if b.has("barracks") and not b.current(2) and b.cash > 100:
		if (
			info.army.size() - info.vehicles < limit - vehicle_limit
			and (not b.has("factory") or b.cash > 430)
		):
			var troop: String = ["infantry", "guard", "medic", "infantry", "pathfinder"][b.produced[0] % 5]
			var breakers: int = b.counts.get("breaker", 0)
			if info.enemy_armour > breakers and (personality == Style.ADAPTIVE or not breakers):
				troop = "breaker"
			elif can_special and C.tab(unique) == 2:
				troop = unique
			elif personality == Style.DEFENSIVE and troop == "pathfinder":
				troop = "guard"
			elif personality == Style.AGGRESSIVE and troop == "medic":
				troop = "pathfinder"
			b.queue(troop if b.cash >= C.COST[troop] else "infantry")
	if b.has("factory") and not b.current(3) and info.vehicles < vehicle_limit and b.cash >= 350:
		if can_special and C.tab(unique) == 3:
			b.queue(unique)
		elif personality == Style.AGGRESSIVE and b.produced[1] % 2 == 1:
			b.queue("scout")
		elif personality == Style.ADAPTIVE and info.enemy_troops >= 3:
			b.queue("armour")
		else:
			b.queue("armour" if b.cash > 750 or phase % 3 == 0 else "scout")


func assign_sites(sim, info: Survey) -> void:
	for unit: E in info.crew:
		if unit.action != "idle":
			continue
		var best: E
		var cost := INF
		for site: E in info.fields:
			var score := site.pos.distance_to(unit.pos)
			if personality == Style.TERRITORIAL and site.kind in ["pump", "airport"]:
				score *= .5
			if score < cost:
				best = site
				cost = score
		if best:
			sim.order(unit, "bridge" if best.kind == "depot" else "capture", best.cell(), best.id)
			info.fields.erase(best)


func dispatch(sim, b: Base, info: Survey) -> void:
	var attack: bool = sim.tick >= push and not info.threat
	var goal: Vector2i = info.objective.cell() if info.objective else sim.players[sim.rival(side, waves)].home
	var request: Dictionary = sim.pings.get(sim.seats[side].team, {})
	if request and request.until > sim.tick and request.side != side and not info.threat:
		var sent_help := 0
		for unit: E in info.army:
			if unit.action == "idle" and sent_help < 4:
				sim.order(unit, "advance", request.point)
				sent_help += 1
		return
	var shelter_limit := 3 if personality == Style.TERRITORIAL else 1
	if (
		info.shelter
		and info.occupied < shelter_limit
		and not attack
		and not info.threat
		and info.army.size() >= 3
	):
		for troop: E in info.army:
			if troop.kind in C.OCCUPANTS and troop.action == "idle":
				sim.order(troop, "garrison", info.shelter.cell(), info.shelter.id)
				break
	# Local defence is immediate. Scouts and aircraft share the attack timer.
	var places: int = OPENING_FORCE[level] + waves * 4
	if personality == Style.AGGRESSIVE:
		places = mini(places, 4 + 2 * level + waves * 2)
	elif personality == Style.DEFENSIVE:
		places = mini(places, maxi(1, info.army.size() - 4))
	# After several waves, concentrate on a visible victory objective.
	# Hard repeats serviced sorties between waves. Standard waits until its
	# eighth wave, and Relaxed always keeps aircraft with the ground groups.
	var focus: bool = waves >= 4 and info.objective and sim.visible(side, goal)
	var repeat_sortie := level == 2 or (level == 1 and waves >= 8)
	var sent := 0
	for jet: E in info.jets:
		if jet.action != "idle":
			continue
		if info.threat:
			sim.order(jet, "advance", info.threat.cell())
		elif focus and repeat_sortie and not attack:
			sim.order(jet, "attack", goal, info.objective.id)
		elif attack and sent < places and (waves or level == 2 or not info.army or personality == Style.AIR):
			if focus:
				sim.order(jet, "attack", goal, info.objective.id)
			else:
				sim.order(jet, "advance", goal)
			sent += 1
	for u: E in info.army:
		if u.action == "garrison" and not info.threat:
			continue
		if info.threat and u.pos.distance_to(Vector2(b.home)) < 22:
			sim.order(u, "advance", info.threat.cell())
		elif attack and sent < places:
			if focus and C.DAMAGE.has(u.kind):
				sim.order(u, "attack", goal, info.objective.id)
			else:
				sim.order(u, "advance", goal + Vector2i(u.id % 3 - 1, (u.id / 3) % 3 - 1))
			sent += 1
	if sent > 0:
		if waves == 0:
			first_attack = sim.tick
		waves += 1
		var interval: int = INTERVAL[level]
		if personality == Style.AGGRESSIVE:
			interval = interval * 2 / 3
		elif personality in [Style.INDUSTRIAL, Style.DEFENSIVE]:
			interval += 20
		push = sim.tick + interval * Base.HZ
