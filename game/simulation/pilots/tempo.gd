extends "res://game/simulation/bot.gd"
## Rush the local pump, scout the middle for a garrison, then send short ground waves.
const OPENING := ["power", "barracks", "refinery", "factory"]
const SITES := ["pump", "airport", "workshop", "substation"]
var scouted := false


func _init(owner: int, difficulty: int) -> void:
	super(owner, difficulty)
	push = 120 * Base.HZ


func think(sim) -> void:
	if sim.tick < next:
		return
	next = sim.tick + Base.HZ
	var b: Base = sim.players[side]
	if b.has("mcv"):
		sim.deploy(side)
		return
	var center: Vector2i = Vector2i.ONE * (sim.field.size / 2)
	var goal: Vector2i = sim.field.mirror(b.home)
	var ore: E
	var shelter: E
	var sites: Array[E] = []
	var engineers: Array[E] = []
	var troops: Array[E] = []
	var assigned := {}
	for u: E in sim.entities.values():
		if u.side != side and not sim.visible(side, u.cell()):
			continue
		if u.aboard:
			continue
		if u.kind == "ore" and (not ore or u.distance(b.home) < ore.distance(b.home)):
			ore = u
		if u.side != side and u.kind in SITES and u.distance(b.home) <= u.distance(goal):
			sites.append(u)
		if (
			u.garrison
			and u.side in [-1, side]
			and u.hp > u.max_hp * C.EVACUATE_AT
			and u.distance(b.home) <= u.distance(goal)
			and (not shelter or u.distance(center) < shelter.distance(center))
		):
			shelter = u
		if u.side != side:
			continue
		if u.action in ["garrison", "capture"]:
			assigned[u.target] = assigned.get(u.target, 0) + 1
		if u.kind == "engineer":
			engineers.append(u)
		elif u.mobile and C.DAMAGE.has(u.kind):
			troops.append(u)
	_construct(sim, b, ore)
	sites.sort_custom(func(a: E, other: E): return SITES.find(a.kind) < SITES.find(other.kind))
	for engineer in engineers:
		if engineer.action != "idle":
			continue
		for site in sites:
			if not assigned.has(site.id):
				sim.order(engineer, "capture", site.cell(), site.id)
				assigned[site.id] = 1
				break
	if b.has("barracks") and not b.current(2):
		if sites.size() > engineers.size() and engineers.size() < 2:
			b.queue("engineer")
		elif not scouted and not b.has("pathfinder"):
			b.queue("pathfinder")
		elif troops.size() < 22 and b.cash >= C.COST.infantry:
			b.queue("infantry")
	if b.has("factory") and not b.current(3) and troops.size() < 26:
		if not b.has("miner"):
			b.queue("miner")
		elif b.cash >= C.COST.armour:
			b.queue("armour")
	if b.has("barracks") and not b.cooldown:
		_use_ability(sim, b, ore)
	# Count troops on their way in so the next batch can leave with the wave.
	var slots := 0
	if shelter:
		slots = 3 - shelter.passengers.size() - assigned.get(shelter.id, 0)
	var sent := 0
	for troop in troops:
		if troop.action != "idle":
			continue
		if troop.kind == "pathfinder" and not scouted:
			sim.order(troop, "advance", center)
			scouted = true
		elif slots > 0 and troop.kind in C.OCCUPANTS:
			sim.order(troop, "garrison", shelter.cell(), shelter.id)
			slots -= 1
		elif sim.tick >= push:
			sim.order(troop, "advance", goal)
			sent += 1
	if sent:
		if waves == 0:
			first_attack = sim.tick
		waves += 1
		push = sim.tick + 45 * Base.HZ


func _use_ability(sim, b: Base, ore: E) -> void:
	if b.ability != "modular":
		sim.ability(side)
		return
	var miner: E = sim.find(side, "miner")
	if miner and ore and ore.distance(miner.pos) <= 2:
		for offset in OFFSETS:
			if sim.place(side, "refinery", miner.cell() + offset, true):
				break


func _construct(sim, b: Base, ore: E) -> void:
	var item := b.ready(0)
	if item:
		# Extend power towards visible ore to shorten the miner's return trip.
		var direction := 1 if b.home.x < sim.field.size / 2 else -1
		if item == "power":
			sim.place(side, item, b.home + Vector2i(3, -7) * direction)
		elif item == "refinery" and ore:
			sim.place(side, item, ore.cell() + Vector2i(-1, 2 if direction == 1 else -3))
		if b.ready(0):
			build(sim, b, item, PLAN.find(item))
	if not b.current(0):
		for kind in OPENING:
			if not b.has(kind):
				b.queue(kind)
				return
		if b.supply < b.demand:
			b.queue("power")
