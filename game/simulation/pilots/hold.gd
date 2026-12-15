extends "res://game/simulation/bot.gd"
## Secure a short ore run and the local pump, then build up behind two posts.
const SQUAD := ["guard", "infantry", "medic", "guard", "infantry"]
const RESERVE := 4


func _init(owner: int, difficulty: int) -> void:
	super(owner, difficulty)
	push = 360 * Base.HZ


func think(sim) -> void:
	if sim.tick < next:
		return
	next = sim.tick + 3 * Base.HZ
	var b: Base = sim.players[side]
	if b.has("mcv"):
		sim.deploy(side)
		return
	var army: Array[E] = []
	var engineers: Array[E] = []
	var sites: Array[E] = []
	var threat: E
	var goal: Vector2i = sim.field.mirror(b.home)
	var direction := 1 if goal.x > b.home.x else -1
	for u: E in sim.entities.values():
		if u.aboard:
			continue
		if u.side == side:
			if u.kind == "engineer":
				engineers.append(u)
			elif u.mobile and (u.kind in C.DAMAGE or u.kind == "medic"):
				army.append(u)
		elif sim.visible(side, u.cell()):
			if u.kind in ["pump", "airport", "hospital", "substation"] and u.distance(b.home) < 30:
				sites.append(u)
			elif u.side == 1 - side and not u.site:
				if u.distance(b.home) < 18 and (not threat or u.distance(b.home) < threat.distance(b.home)):
					threat = u
				if u.kind in ["hq", "mcv"]:
					goal = u.cell()
	construct(sim, b, direction)
	if not b.cooldown and b.has("barracks"):
		if b.ability == "modular":
			var miner: E = sim.find(side, "miner")
			if miner and b.counts.get("refinery", 0) < 2:
				sim.place(side, "refinery", miner.cell() + Vector2i(2, 0) * direction, true)
		elif b.ability != "grid" or b.supply - b.demand < 20:
			sim.ability(side)
	for engineer: E in engineers:
		if sites and engineer.action == "idle":
			var site: E = sites.pop_front()
			sim.order(engineer, "capture", site.cell(), site.id)
	if b.has("factory") and not b.current(3):
		if b.counts.get("miner", 0) < 2:
			b.queue("miner")
		elif army.size() < 26 and b.cash >= 700:
			b.queue("armour")
	if b.has("barracks") and not b.current(2):
		if sites and not engineers and not threat:
			b.queue("engineer")
		elif army.size() < 16 and b.cash > 450:
			b.queue(SQUAD[b.produced[0] % SQUAD.size()])
	# Respond with nearby units only. Let an outbound wave finish its orders.
	var local: Array[E] = []
	for unit: E in army:
		if unit.distance(b.home) <= 21:
			local.append(unit)
	if threat:
		for unit: E in local:
			sim.order(unit, "advance", threat.cell())
		push = maxi(push, sim.tick + 12 * Base.HZ)
	elif sim.tick >= push and local.size() >= (18 if waves == 0 else 12):
		local.sort_custom(func(a: E, c: E): return a.distance(b.home) < c.distance(b.home))
		for i in range(RESERVE, local.size()):
			sim.order(local[i], "advance", goal + Vector2i(i % 3 - 1, i / 3 % 3 - 1))
		if waves == 0:
			first_attack = sim.tick
		waves += 1
		push = sim.tick + 105 * Base.HZ


func construct(sim, b: Base, direction: int) -> void:
	for tab in 2:
		var job := b.current(tab)
		if not job:
			continue
		var kind: String = job.kind
		if b.missing(kind):
			if b.click(kind, true) == "hold":
				b.click(kind, true)
		elif b.ready(tab):
			# Rotate the building footprint as well as its anchor at the other spawn.
			var offset: Vector2i = (
				{
					"power": Vector2i(-5, -6),
					"refinery": Vector2i(-1, -12),
					"post": Vector2i(9, -3 if not b.has("post") else 3),
				}
				. get(kind, Vector2i.ZERO)
			)
			if direction < 0:
				offset = Vector2i.ONE - C.SIZE[kind] - offset
			if not sim.place(side, kind, b.home + offset):
				build(sim, b, kind, maxi(0, PLAN.find(kind)))
	if not b.current(0):
		var need := {}
		for kind in PLAN:
			need[kind] = need.get(kind, 0) + 1
			if b.counts.get(kind, 0) < need[kind]:
				b.queue(kind)
				break
		if b.has("ops") and not b.current(0) and b.cash > 1400 and not b.has(b.landmark):
			b.queue("power" if b.supply - b.demand < C.DEMAND.get(b.landmark, 0) else b.landmark)
	if b.has("barracks") and not b.current(1) and b.cash > 550:
		if b.counts.get("post", 0) < 2 and b.supply - b.demand >= 5:
			b.queue("post")
		elif b.has("ops") and not b.has("radar"):
			b.queue("radar")
		elif b.has("ops") and not b.has("skyguard") and b.supply - b.demand >= 15:
			b.queue("skyguard")
