extends RefCounted
const E = preload("res://game/simulation/entity.gd")
const C = preload("res://game/catalog.gd")
const Base = preload("res://game/simulation/base.gd")
var side: int
var level: int
var next := 0
var push := 0
var phase := 0
const PLAN := ["power", "refinery", "barracks", "factory", "power", "ops"]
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


func _init(owner: int, difficulty: int) -> void:
	side = owner
	level = difficulty
	push = [390, 290, 235][level] * 20


func build(sim, b: Base, key: String, index: int) -> void:
	for i in OFFSETS.size():
		var offset: Vector2i = OFFSETS[(i + index) % OFFSETS.size()]
		if b.home.x < sim.field.size / 2:
			offset = -offset
		for shift: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
			if sim.place(side, key, b.home + offset + shift):
				return
	# Look beyond the initial construction ring once the base fills up.
	for offset: Vector2i in OFFSETS:
		var corner := b.home + offset * 2
		if sim.place(side, key, corner):
			return


func think(sim) -> void:
	if sim.tick < next:
		return
	next = sim.tick + [160, 80, 40][level]
	var b: Base = sim.players[side]
	if b.has("mcv"):
		sim.deploy(side)
		return
	var army := []
	var jets := []
	var crew := []
	var deposits := []
	var threats := []
	var fields := []
	var shelter: E
	var occupied := false
	var objective: E
	for u: E in sim.entities.values():
		if u.garrison:
			if u.side == side:
				occupied = true
			elif (
				u.side == -1
				and u.hp > u.max_hp * C.EVACUATE_AT
				and (not shelter or u.distance(b.home) < shelter.distance(b.home))
			):
				shelter = u
		if u.side == 1 - side and sim.rules.is_objective(u):
			if u.kind in ["hq", "mcv"] or not objective:
				objective = u
		if u.site and u.side != side and (u.kind != "depot" or u.side == -1):
			fields.append(u)
		if u.kind == "rich" and u.cargo > 0 and u.seen[side]:
			deposits.append(u)
		if (
			u.side == 1 - side
			and not u.site
			and not u.aboard
			and sim.visible(side, u.cell())
			and u.pos.distance_to(Vector2(b.home)) < 15
		):
			threats.append(u)
		if u.side != side or u.aboard:
			continue
		if u.kind == "jet":
			jets.append(u)
		elif u.kind == "engineer":
			crew.append(u)
		elif u.mobile and (C.DAMAGE.has(u.kind) or u.kind == "medic"):
			army.append(u)
	var item := b.ready(0)
	if item:
		build(sim, b, item, maxi(0, PLAN.find(item)))
	if not b.current(0):
		var need := {}
		for kind in PLAN:
			need[kind] = need.get(kind, 0) + 1
			if b.counts.get(kind, 0) < need[kind]:
				if b.missing(kind) == "":
					b.queue(kind)
				break
		if b.has("ops") and not b.current(0) and not b.has(b.landmark) and b.cash >= 700:
			if b.supply - b.demand < C.DEMAND.get(b.landmark, 0):
				b.queue("power")
			else:
				b.queue(b.landmark)
	elif b.missing(b.current(0).kind) != "":
		var blocked: String = b.current(0).kind
		if b.click(blocked, true) == "hold":
			b.click(blocked, true)
	if b.ready(1):
		build(sim, b, b.ready(1), 6 if b.ready(1) == "airfield" else 3)
	elif b.has("ops") and not b.current(1):
		if b.landmark == "skywatch" and not b.has("radar") and b.cash > 300:
			b.queue("radar")
		elif not b.has("airfield") and b.cash > 450:
			b.queue("airfield")
		elif not b.has("bunker") and b.cash > 850:
			b.queue("bunker")
		elif not b.has("skyguard") and b.cash > 900 and b.supply - b.demand >= 15:
			b.queue("skyguard")
	if b.has("airfield") and not b.current(4) and jets.size() < 2 and b.cash >= 350:
		b.queue("jet")
	if b.has("barracks") and not b.current(2) and b.cash > 100:
		if fields and crew.is_empty() and (b.captured < 2 or phase % 5 == 0):
			b.queue("engineer")
		elif army.size() < 22 and (not b.has("factory") or b.cash > 430):
			var troop: String = ["infantry", "guard", "medic", "infantry", "pathfinder"][army.size() % 5]
			b.queue(troop if b.cash > 650 else "infantry")
	if b.has("factory") and not b.current(3) and army.size() < 25:
		if not b.has("miner") or (b.counts.get("miner", 0) < 2 and b.cash > 720):
			b.queue("miner")
		elif b.cash >= 350:
			b.queue("armour" if b.cash > 750 or phase % 3 == 0 else "scout")
	for unit: E in crew:
		if unit.action != "idle":
			continue
		var best: E
		for site: E in fields:
			if not best or site.pos.distance_to(unit.pos) < best.pos.distance_to(unit.pos):
				best = site
		if best:
			sim.order(unit, "bridge" if best.kind == "depot" else "capture", best.cell(), best.id)
			fields.erase(best)
	var miner: E = sim.find(side, "miner")
	if miner and deposits and b.counts.get("miner", 0) >= 2:
		miner.field_id = deposits[0].id
	if b.cooldown == 0 and b.has("barracks"):
		if b.ability == "modular" and miner:
			for off in OFFSETS:
				if sim.place(side, "refinery", miner.cell() + Vector2i(Vector2(off) * .6), true):
					break
		elif b.ability != "grid" or b.supply - b.demand < 25:
			sim.ability(side)
	var attack: bool = sim.tick >= push and army.size() >= [4, 4, 3][level]
	var goal: Vector2i = sim.field.mirror(b.home)
	if (
		objective
		and (
			sim.visible(side, objective.cell())
			or (not objective.mobile and objective.seen[side])
			or sim.rules.reveal_survivors(sim.players[1 - side])
		)
	):
		goal = objective.cell()
	if shelter and not occupied and not attack and not threats and army.size() >= 3 and sim.tick < push:
		for troop: E in army:
			if troop.kind in C.OCCUPANTS and troop.action == "idle":
				sim.order(troop, "garrison", shelter.cell(), shelter.id)
				break
	for jet: E in jets:
		if jet.action == "idle":
			sim.order(jet, "advance", threats[0].cell() if threats else goal)
	for u: E in army:
		if u.action == "garrison" and not threats:
			continue
		if threats and u.pos.distance_to(Vector2(b.home)) < 22:
			sim.order(u, "advance", threats[0].cell())
		elif attack or (sim.tick > push and u.action == "idle"):
			sim.order(u, "advance", goal + Vector2i(u.id % 3 - 1, (u.id / 3) % 3 - 1))
		elif u.kind == "scout" and fields and u.action == "idle":
			sim.order(u, "advance", fields[0].cell())
	if attack:
		push = sim.tick + [150, 115, 90][level] * 20
	phase += 1
