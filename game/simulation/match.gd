extends RefCounted
## All player and AI orders enter here. No scene or rendering state is needed.
const C = preload("res://game/catalog.gd")
const Field = preload("res://game/simulation/field.gd")
const E = preload("res://game/simulation/entity.gd")
const Base = preload("res://game/simulation/base.gd")
const Settlements = preload("res://game/simulation/settlements.gd")
const Flight = preload("res://game/simulation/flight.gd")
const Bot = preload("res://game/simulation/bot.gd")
const HZ := 20
signal message(sound: String, caption: String, point: Vector2)
signal hit(source: E, to: Vector2, victim: E)
var enemy_start: Vector2i
var rules := preload("res://game/simulation/skirmish_rules.gd").new()
var field: Field
var players: Array[Base]
var entities: Dictionary[int,E] = {}
var bots := []
var tick := 0
var winner := -1
var serial := 0
var vision := [PackedByteArray(), PackedByteArray()]
var known := [PackedByteArray(), PackedByteArray()]
var last_alert := -500
var traffic := {}
var power_alert := [false, false]


func _init(map: int, player: int, opponent: int, level: int, swap := false, options := {}) -> void:
	field = Field.new(map)
	var a := field.mirror(field.spawn) if swap else field.spawn
	players = [Base.new(0, player, a), Base.new(1, opponent, field.mirror(a))]
	enemy_start = players[1].home
	for p in field.landmarks:
		add(field.landmarks[p], -1, p)
	for side in 2:
		vision[side].resize(field.terrain.size())
		known[side].resize(field.terrain.size())
		add("mcv", side, players[side].home)
	rules.setup(self, options)
	if level >= 0:
		bots.append(Bot.new(1, level))
	update_vision()


func notice(side: int, sound: String, caption: String, point := Vector2(-1, -1)) -> void:
	if side == 0:
		message.emit(sound, caption, point)


func add(kind: String, side: int, cell: Vector2i) -> E:
	serial += 1
	var u := E.new(serial, kind, side, cell)
	entities[u.id] = u
	if not u.mobile and not u.deposit:
		field.block(u.bounds, true)
		if not u.site and not u.garrison:
			u.placed_tick = tick
	return u


func remove(u: E) -> void:
	if not u.mobile and not u.deposit:
		field.block(u.bounds, false)
	if u.garrison:
		unload(u)
	if u.aboard and entities.has(u.aboard):
		var host: E = entities[u.aboard]
		host.passengers.erase(u.id)
		if host.garrison and host.passengers.is_empty():
			host.side = -1
	for passenger in u.passengers:
		entities.erase(passenger)
	entities.erase(u.id)
	if u.side >= 0:
		players[u.side].refresh(entities.values())


func find(side: int, kind: String) -> E:
	for u: E in entities.values():
		if u.kind == kind and u.side == side and u.hp > 0:
			return u
	return null


func visible(side: int, p: Vector2i) -> bool:
	return field.bounds.has_point(p) and vision[side][p.x + p.y * field.size] > 0


func update_vision() -> void:
	for s in 2:
		vision[s].fill(1 if players[s].skywatch_online() else 0)
		if players[s].skywatch_online():
			known[s].fill(1)
	var all := entities.values()
	for u: E in all:
		if u.side < 0 or u.aboard or players[u.side].skywatch_online():
			continue
		var c := u.cell()
		var r := 28 if u.kind == "radar" and players[u.side].radar_online() else int(u.sight)
		var v: PackedByteArray = vision[u.side]
		var k: PackedByteArray = known[u.side]
		for y in range(maxi(c.y - r, 0), mini(c.y + r + 1, field.size)):
			var dx := int(sqrt(r * r - (y - c.y) * (y - c.y)))
			for x in range(maxi(c.x - dx, 0), mini(c.x + dx + 1, field.size)):
				v[y * field.size + x] = 1
				k[y * field.size + x] = 1
	for u: E in all:
		for s in 2:
			if visible(s, u.cell()):
				u.seen[s] = true


func repack(side: int) -> E:
	var hq := find(side, "hq")
	if not hq or not rules.repack:
		return null
	remove(hq)
	var vehicle := add("mcv", side, hq.cell())
	vehicle.hp *= hq.hp / hq.max_hp
	players[side].refresh(entities.values())
	return vehicle


func deploy(side: int) -> bool:
	var u := find(side, "mcv")
	if not u:
		return false
	var p := u.cell() - Vector2i.ONE
	if not can_place(side, "hq", p):
		return false
	remove(u)
	var hq := add("hq", side, p)
	hq.hp *= u.hp / u.max_hp
	players[side].home = hq.cell()
	players[side].refresh(entities.values())
	notice(side, "hq", "HQ online. Build a power plant.", hq.pos)
	return true


func can_place(side: int, kind: String, p: Vector2i, modular := false) -> bool:
	var rect := Rect2i(p, C.SIZE[kind])
	var reach := 10 if kind in C.DEFENCES else 6
	var nearby := kind == "hq"
	for x in range(p.x, rect.end.x):
		for y in range(p.y, rect.end.y):
			var c := Vector2i(x, y)
			if field.at(c) != Field.LAND or not field.is_clear(c) or not visible(side, c):
				return false
	for u: E in entities.values():
		if u.aboard:
			continue
		if u.deposit and u.bounds.grow(1).intersects(rect):
			return false
		if (
			u.mobile
			and u.altitude == 0
			and rect.has_point(u.cell())
			and not (kind == "hq" and u.kind == "mcv" and u.side == side)
		):
			return false
		if u.side != side:
			continue
		if modular:
			if u.kind == "miner" and rect.grow(4).has_point(u.cell()):
				nearby = true
		elif not u.mobile and not u.free_build and not u.site and not u.garrison and u.kind not in C.DEFENCES:
			if u.bounds.grow(reach + 1).intersects(rect):
				nearby = true
	return nearby


func place(side: int, kind: String, p: Vector2i, modular := false) -> bool:
	var b := players[side]
	var tab := C.tab(kind)
	if modular:
		if kind != "refinery" or b.ability != "modular" or b.cooldown or not b.has("barracks"):
			return false
	elif tab < 0 or tab > 1 or b.ready(tab) != kind:
		return false
	if not can_place(side, kind, p, modular):
		return false
	var u := add(kind, side, p)
	u.free_build = modular
	if modular:
		activate(b)
	else:
		b.queues[tab].pop_front()
	b.refresh(entities.values())
	if kind == "refinery" and not modular:
		var miner := spawn(u, "miner")
		if miner:
			work(miner)
		else:
			u.action = "dispatch"
	if kind == "barracks" and b.uses == 0:
		notice(
			side, "online", "Special ability unlocked    /    Press A for " + C.NATIONS[b.nation][2], u.pos
		)
	else:
		notice(side, "place", C.NAMES[kind] + " online", u.pos)
	return true


func set_rally(source: E, point: Vector2i) -> bool:
	if source.kind not in C.PRODUCERS and source.kind != "hq":
		return false
	if not field.bounds.has_point(point):
		return false
	if source.kind == "airport":
		if (
			source.side < 0
			or not known[source.side][point.y * field.size + point.x]
			or not field.is_clear(point)
		):
			return false
		source.rally = point
		return true
	if source.kind != "airfield":
		var door := Vector2i(source.cell().x, source.bounds.end.y)
		if not field.is_clear(point) or field.route(field.near(door, {}, 2), point).is_empty():
			return false
	# Each production queue has one active exit. Setting a flag picks that exit.
	for u: E in entities.values():
		if u.side == source.side and u.kind == source.kind:
			u.rally = Vector2i(-1, -1)
	source.rally = point
	return true


func spawn(source: E, kind: String) -> E:
	if kind in C.PLANES:
		var bay := Flight.free_bay(self, source)
		if bay < 0:
			return null
		var plane := add(kind, source.side, source.cell())
		plane.home_id = source.id
		plane.bay = bay
		plane.pos = Flight.stand(source, bay)
		plane.previous = plane.pos
		plane.heading = -PI / 2
		plane.previous_heading = plane.heading
		if source.rally.x >= 0:
			order(plane, "move", source.rally)
		return plane
	var busy := {}
	for u: E in entities.values():
		if u.mobile and not u.aboard:
			busy[u.cell()] = true
	# Spread new units over connected cells. Never dispatch through a closed wall.
	if source.kind == "airport" and source.rally.x >= 0:
		var landing := field.near(source.rally, busy, 3)
		if landing.x >= 0:
			return add(kind, source.side, landing)
	var door := Vector2i(source.cell().x, source.bounds.end.y)
	var cell := Vector2i(-1, -1)
	for radius in range(5):
		var candidate := field.near(door, busy, radius)
		if candidate.x < 0:
			continue
		if (
			source.distance(Vector2(candidate)) <= 1.5
			or (field.is_clear(door) and field.route(door, candidate).size() in range(1, 8))
		):
			cell = candidate
			break
		busy[candidate] = true
	if cell.x < 0:
		return null
	var unit := add(kind, source.side, cell)
	if source.rally.x >= 0 and source.kind != "airport":
		var dest := source.rally
		if kind not in C.FLYERS:
			# Let a group gather around the flag without piling onto the first arrival.
			for other: E in entities.values():
				if other.side == source.side and other.mobile and other.destination.x >= 0:
					busy[other.destination] = true
			dest = field.near(dest, busy, 5)
			if dest.x < 0 or field.route(cell, dest).is_empty():
				dest = source.rally
		order(unit, "move", dest)
	return unit


func produce(side: int, kind: String) -> bool:
	var producer: E
	for u: E in entities.values():
		if u.side == side and u.kind == C.REQUIRE[kind][0] and u.hp > 0:
			if kind in C.PLANES and Flight.free_bay(self, u) < 0:
				continue
			if not producer or u.rally.x >= 0:
				producer = u
	if not producer:
		return false
	var u := spawn(producer, kind)
	if not u:
		return false
	if kind == "miner" and u.action == "idle":
		work(u)
	notice(side, "units/" + kind + "_ready", C.NAMES[kind] + " ready", u.pos)
	return true


func activate(b: Base) -> void:
	b.cooldown = 120 * HZ
	b.uses += 1
	notice(b.side, "ability", C.NATIONS[b.nation][2] + " active")


func ability(side: int) -> bool:
	var b := players[side]
	var hq := find(side, "hq")
	if not hq or not b.has("barracks") or b.cooldown:
		return false
	match b.ability:
		"works", "reserve":
			var spawned: Array[E] = []
			for i in 2 if b.ability == "works" else 3:
				var unit := spawn(hq, "engineer" if b.ability == "works" else "infantry")
				if not unit:
					for extra in spawned:
						remove(extra)
					return false
				spawned.append(unit)
		"seam":
			if b.bonus > 0:
				return false
			b.bonus = 3
		"grid":
			b.boost = HZ * 60
		"shift":
			if b.queues[3].is_empty():
				return false
			b.boost = HZ * 20
		"service":
			var helped := false
			for unit: E in entities.values():
				if unit.side == side and unit.kind in C.VEHICLES and unit.hp < unit.max_hp:
					unit.hp = minf(unit.max_hp, unit.hp + unit.max_hp * .5)
					helped = true
			if not helped:
				return false
		_:
			return false
	activate(b)
	return true


func sell(side: int, u: E) -> bool:
	if u.side != side or u.mobile or u.site or u.garrison or u.kind == "hq" or not entities.has(u.id):
		return false
	if not u.free_build:
		players[side].cash += int(C.COST[u.kind] / 2)
	remove(u)
	return true


func order(u: E, action: String, p: Vector2i, target := 0) -> void:
	if u.action == "service":
		notice(u.side, "", "Jet waiting for service", u.pos)
		return
	if u.kind == "jet" and u.rounds == 0:
		Flight.recall(self, u)
		return
	if u.kind in C.PLANES and entities.has(u.home_id) and u.altitude == 0:
		var home: E = entities[u.home_id]
		if home.bounds.has_point(u.cell()):
			u.taxi_out = true
	u.stop()
	if u.kind == "miner":
		u.field_id = 0
	u.action = action
	u.target = target
	travel(u, p)


func docked_at(transport: E) -> E:
	if not transport or transport.kind != "transport" or transport.action != "idle":
		return null
	var home: E = entities.get(transport.home_id)
	return home if home and home.bounds.has_point(transport.cell()) else null


func travel(u: E, p: Vector2i) -> void:
	u.destination = p
	u.cursor = 0
	u.path_revision = field.revision
	if u.kind in C.FLYERS:
		u.route = PackedVector2Array([Vector2(p)])
		return
	var end := p
	if u.action in ["capture", "restore", "garrison", "takeover", "bridge"] and entities.has(u.target):
		u.route = field.approach(u.cell(), entities[u.target].bounds, INF)
		if u.route.is_empty():
			notice(u.side, "blocked", "No route to building", u.pos)
			u.stop()
		else:
			u.cursor = 1 if u.route.size() > 1 else 0
		return
	if u.action == "board":
		var home := docked_at(entities.get(u.target))
		if home:
			u.route = field.approach(u.cell(), home.bounds, INF)
			u.cursor = 1 if u.route.size() > 1 else 0
			return
	if not field.is_clear(end):
		var best := INF
		for y in range(-2, 3):
			for x in range(-2, 3):
				var cell := p + Vector2i(x, y)
				var score := Vector2(cell).distance_to(u.pos) + Vector2(x, y).length() * 1.6
				if score < best and field.is_clear(cell):
					best = score
					end = cell
	u.route = field.route(u.cell(), end)
	if u.route.size() > 1:
		u.cursor = 1


func send_group(ids: Array, p: Vector2i, action: String, target: E = null, append := false) -> void:
	var used := {}
	for id in ids:
		var u: E = entities.get(id)
		if not u or u.side != 0 or not u.mobile or u.aboard:
			continue
		var dest := field.near(p, used) if not target and u.kind not in C.FLYERS else p
		if dest.x < 0:
			continue
		used[dest] = true
		var interaction := Settlements.action(u, target)
		if append and u.action in ["move", "advance", "force"] and u.destination.x >= 0:
			u.waypoints.append(dest)
		elif action == "suppress" and C.DAMAGE.has(u.kind):
			order(u, "suppress", p)
		elif action == "force":
			order(u, "force", dest)
		elif action == "escort" and target and target.side == 0 and u != target:
			order(u, "escort", p, target.id)
		elif target and target.deposit and u.kind == "miner":
			u.field_id = target.id
			work(u)
		elif interaction:
			order(u, interaction, p, target.id)
		elif target and target.id == u.home_id and u.kind in C.PLANES:
			if u.action != "service" and not target.bounds.has_point(u.cell()):
				Flight.recall(self, u)
		elif target and target.side == 0 and target.kind == "refinery" and u.kind == "miner":
			work(u, target)
		elif target and target.side == 0 and target.kind in ["carrier", "transport"] and u.kind in C.ITEMS[2]:
			order(u, "board", p, target.id)
		elif target and target.side == 1 and not target.site and C.DAMAGE.has(u.kind) and action != "force":
			order(u, "attack", p, target.id)
		else:
			order(u, action, dest)


func unload(u: E) -> void:
	if u.kind == "transport" and u.action != "idle":
		notice(u.side, "", "Land before unloading", u.pos)
		return
	traffic[u.cell()] = u.id
	for other: E in entities.values():
		if other.mobile and not other.aboard and other.altitude == 0:
			traffic[other.cell()] = other.id
	for id in u.passengers.duplicate():
		var exit := field.near(u.cell(), traffic, field.size if u.garrison else 3)
		if exit.x < 0:
			break
		var passenger: E = entities[id]
		passenger.aboard = 0
		passenger.pos = Vector2(exit)
		passenger.previous = passenger.pos
		u.passengers.erase(id)
		traffic[exit] = id
	if u.garrison and u.passengers.is_empty():
		u.side = -1
		u.repairing = false


func work(u: E, drop_off: E = null) -> void:
	var mine := u.cargo == 0 and not drop_off
	var preferred: E = entities.get(u.field_id) if mine else drop_off
	var chosen: E
	var route := PackedVector2Array()
	var best := INF
	# Ore locations are known to miners. Choosing a field never reveals fog.
	if preferred and preferred.hp > 0 and (preferred.cargo > 0 if mine else preferred.side == u.side):
		route = field.approach(u.cell(), preferred.bounds, INF)
		if not route.is_empty():
			chosen = preferred
	if not chosen:
		if mine:
			u.field_id = 0
		var candidates: Array[E] = []
		for t: E in entities.values():
			if t == preferred or t.hp <= 0:
				continue
			if mine:
				if not t.deposit or t.cargo <= 0:
					continue
			elif t.kind != "refinery" or t.side != u.side:
				continue
			candidates.append(t)
		# A nearby route gives us a tight bound before searching across the map.
		candidates.sort_custom(func(a: E, b: E): return a.distance(u.pos) < b.distance(u.pos))
		for t in candidates:
			var path := field.approach(u.cell(), t.bounds, best)
			if not path.is_empty():
				route = path
				best = Field.path_length(path)
				chosen = t
	var waiting := u.action == "waiting"
	u.stop()
	u.path_revision = field.revision
	if not chosen:
		u.action = "waiting"
		if not waiting:
			notice(u.side, "", "Miner waiting for " + ("reachable ore" if mine else "a refinery"), u.pos)
		return
	u.action = "mine" if mine else "unload"
	u.target = chosen.id
	u.route = route
	u.destination = Vector2i(route[-1])
	u.cursor = 1 if route.size() > 1 else 0


func interact(u: E, t: E) -> void:
	match u.action:
		"mine":
			var limit: int = C.ORE_LOAD[t.kind]
			var amount := mini(10, mini(t.cargo, limit - u.cargo))
			t.cargo -= amount
			u.cargo += amount
			if t.cargo == 0 or u.cargo >= limit:
				work(u)
		"unload":
			if not u.cargo:
				work(u)
				return
			var b := players[u.side]
			var value := u.cargo
			if b.bonus and value >= C.ORE_LOAD.ore:
				b.bonus -= 1
				value += 200
			if b.has("exchange") and b.supply >= b.demand:
				value += value / 4
			b.cash += value
			b.earned += value
			u.cargo = 0
			notice(u.side, "cash", "", t.pos)
			work(u)
		"capture", "garrison", "restore", "takeover", "bridge":
			Settlements.enter(self, u, t)
		"board":
			if t.passengers.size() < 4 and (t.kind != "transport" or t.action == "idle"):
				t.passengers.append(u.id)
				u.aboard = t.id
				notice(
					u.side,
					"air_loaded" if t.kind == "transport" else "loaded",
					C.NAMES[t.kind] + " loaded",
					t.pos
				)
			u.stop()


func start_shot(u: E, aim: Vector2) -> void:
	if u.kind == "jet":
		u.rounds -= 1
		u.cooldown = 6
	else:
		u.cooldown = 34 if u.kind == "armour" else 26
		if u.mobile and u.action != "move":
			u.heading = (aim - u.pos).angle()


func heal(u: E, all: Array) -> void:
	var patient: E
	for unit: E in all:
		if unit.side != u.side or unit.aboard or unit == u or unit.kind not in C.ITEMS[2]:
			continue
		if unit.hp <= 0 or unit.hp >= unit.max_hp or unit.pos.distance_squared_to(u.pos) > 16:
			continue
		if not patient or unit.hp / unit.max_hp < patient.hp / patient.max_hp:
			patient = unit
	if patient:
		patient.hp = minf(patient.hp + 12, patient.max_hp)


func fire(u: E, all: Array) -> bool:
	if u.kind == "skyguard" and players[u.side].supply < players[u.side].demand:
		return false
	if not C.DAMAGE.has(u.kind) or u.action == "force":
		return false
	var victim: E
	var best: float = C.GARRISON_RANGE if u.aboard else C.RANGE[u.kind]
	var explicit: E = entities.get(u.target)
	if u.action == "suppress":
		var aim := Vector2(u.destination)
		if u.pos.distance_to(aim) > best:
			return false
		if u.cooldown > 0:
			return true
		for t: E in all:
			if t.side == 1 - u.side and t.hp > 0 and not t.site and not t.aboard and t.distance(aim) < .8:
				victim = t
				break
		if not victim:
			start_shot(u, aim)
			if visible(0, u.cell()):
				hit.emit(u, aim, null)
			return true
	elif (
		u.action == "attack"
		and explicit
		and explicit.hp > 0
		and explicit.side == 1 - u.side
		and visible(u.side, explicit.cell())
		and explicit.distance(u.pos) <= best
	):
		victim = explicit
	elif u.cooldown == 0 or u.action in ["advance", "attack"]:
		for t: E in all:
			if t.side != 1 - u.side or t.site or t.hp <= 0 or t.aboard or (t.kind == "wall" and victim):
				continue
			if (u.kind == "skyguard" and t.altitude <= 0) or (u.kind == "bunker" and t.altitude > 0):
				continue
			if t.pos.distance_squared_to(u.pos) > 100:
				continue
			var d := t.distance(u.pos)
			if d <= best and visible(u.side, t.cell()):
				victim = t
				if t.kind != "wall":
					best = d
	if not victim:
		return false
	if u.cooldown == 0:
		start_shot(u, victim.pos)
		victim.hp -= u.damage()
		victim.last_hit = tick
		if victim.garrison and victim.hp <= victim.max_hp * C.EVACUATE_AT:
			notice(victim.side, "lost", "Garrison evacuated", victim.pos)
			unload(victim)
		if victim.action in ["capture", "takeover"]:
			victim.timer = 0
		if victim.side == 0 and not victim.mobile and tick - last_alert > 120:
			last_alert = tick
			notice(
				0, "critical" if victim.kind == "hq" else "warning", "Base under attack   [Space]", victim.pos
			)
		if visible(0, victim.cell()):
			hit.emit(u, victim.pos, victim)
		if victim.hp <= 0:
			players[u.side].kills += 1
			if u.mobile and victim.side == 1 - u.side and (victim.mobile or C.DAMAGE.has(victim.kind)):
				u.record_kill(tick)
	return u.action in ["advance", "attack", "suppress"]


func move(u: E) -> void:
	var t: E = entities.get(u.target)
	if u.target and (not t or t.hp <= 0 or t.aboard):
		if u.kind == "miner":
			work(u)
		else:
			u.stop()
		return
	if u.action == "attack" and t and t.side != 1 - u.side:
		u.stop()
		return
	if u.action == "waiting":
		if u.path_revision != field.revision or tick % 40 == u.id % 40:
			work(u)
		return
	if u.action == "unload" and t.side != u.side:
		work(u)
		return
	if u.action == "mine" and t.cargo <= 0:
		work(u)
		return
	if t:
		var dock := docked_at(t) if u.action == "board" else null
		if u.action == "attack" and not visible(u.side, t.cell()):
			u.target = 0
			u.action = "advance"
		elif dock and dock.distance(u.pos) <= 1.55:
			interact(u, t)
			return
		elif t.distance(u.pos) <= (2.1 if u.action == "escort" else 1.55) and u.action != "attack":
			interact(u, t)
			return
		elif t.mobile and tick % 10 == u.id % 10 and t.cell() != u.destination:
			travel(u, t.cell())
	if u.destination.x < 0:
		return
	if u.path_revision != field.revision:
		if u.action in ["mine", "unload"]:
			work(u, t if u.action == "unload" else null)
			return
		travel(u, u.destination)
	if u.cursor >= u.route.size():
		if u.action in ["mine", "unload"]:
			work(u)
		elif t and u.target:
			if tick % 40 == u.id % 40:
				travel(u, t.cell())
		elif u.waypoints:
			travel(u, u.waypoints.pop_front())
		elif u.kind == "miner":
			work(u)
		else:
			u.stop()
		return
	var goal := u.route[u.cursor]
	var speed := u.speed
	if u.kind in C.VEHICLES:
		var turn := absf(angle_difference(u.heading, (goal - u.pos).angle()))
		var desired := speed * clampf(1. - turn * .4, .08, 1.)
		if u.cursor == u.route.size() - 1 and not u.waypoints:
			desired = minf(desired, sqrt(10. * speed * u.pos.distance_to(goal)))
		u.ground_speed = move_toward(u.ground_speed, desired, speed * .24)
		speed = minf(u.ground_speed, desired)
	# Spend the full tick's distance on straight runs instead of pausing at
	# each tile centre. Keep turns on the path accepted by the navigation grid.
	var budget := speed / HZ
	var next := u.pos.move_toward(goal, budget)
	if next == goal:
		u.cursor += 1
		if u.cursor < u.route.size():
			var following := u.route[u.cursor]
			if u.pos.direction_to(goal).dot(goal.direction_to(following)) > .99:
				next = goal.move_toward(following, maxf(0., budget - u.pos.distance_to(goal)))
	if next != u.pos:
		u.heading = rotate_toward(u.heading, (next - u.pos).angle(), .54 if u.kind in C.VEHICLES else 1.1)
		u.stride += u.pos.distance_to(next)
	u.pos = next


func step() -> void:
	if winner != -1:
		return
	tick += 1
	for bot in bots:
		bot.think(self)
	var all := entities.values()
	for b in players:
		b.refresh(all)
		var low := b.supply < b.demand
		if low != power_alert[b.side]:
			power_alert[b.side] = low
			notice(b.side, "low" if low else "restored", "Low power" if low else "Grid restored")
		b.advance(self)
	if tick % 5 == 1:
		update_vision()
	traffic.clear()
	for u: E in all:
		u.last_step = u.pos - u.previous
		u.previous_bank = u.bank
		u.previous = u.pos
		u.previous_heading = u.heading
		u.previous_altitude = u.altitude
		if u.kind == "ore" and tick % (C.ORE_REGROW_SECONDS * HZ) == 0:
			u.cargo = mini(u.cargo + C.ORE_LOAD.ore, C.ORE_RESERVE.ore)
		if u.side < 0 or u.hp <= 0 or u.aboard:
			continue
		if u.drop_tick >= 0:
			if tick - u.drop_tick < 24:
				continue
			u.drop_tick = -1
		if u.kind == "pump":
			var held := tick - u.captured_tick
			if held > 0 and held % Base.OIL_INTERVAL == 0:
				players[u.side].cash += Base.OIL_PAYOUT
				players[u.side].oil_income += Base.OIL_PAYOUT
			continue
		if u.repairing and tick % 4 == 0 and players[u.side].cash >= 2:
			players[u.side].cash -= 2
			u.hp = minf(u.hp + 8, u.max_hp)
			u.repairing = u.hp < u.max_hp
		if u.garrison or u.kind in ["hospital", "airport"]:
			Settlements.update(self, u, all)
			continue
		if u.kind == "medic" and tick % HZ == u.id % HZ:
			heal(u, all)
		if u.kind == "workshop" and tick % 20 == 0:
			for v: E in all:
				if (
					v.side == u.side
					and v.kind in C.VEHICLES
					and v.pos.distance_to(u.pos) < 6
					and tick - v.last_hit >= 100
				):
					v.hp = minf(v.max_hp, v.hp + .03 * v.max_hp)
		if u.action == "dispatch" and tick % 20 == 0:
			var miner := spawn(u, "miner")
			if miner:
				work(miner)
				u.stop()
		u.cooldown = maxi(0, u.cooldown - 1)
		if u.kind in C.PLANES:
			Flight.step(self, u, all)
		elif not fire(u, all) and u.mobile:
			move(u)
		if u.previous == u.pos:
			u.ground_speed = 0.
		if u.mobile and not u.aboard and u.altitude == 0:
			var other: E = entities.get(traffic.get(u.cell(), 0))
			if other and u.pos.distance_to(other.pos) < .58:
				var offset := u.pos - other.pos
				var push := (offset.normalized() if offset.length() > .01 else Vector2.RIGHT) * .065
				if field.is_clear(Vector2i((u.pos + push).round())):
					u.pos += push
				if field.is_clear(Vector2i((other.pos - push).round())):
					other.pos -= push
			traffic[u.cell()] = u.id
	for u: E in all:
		if u.hp <= 0:
			if rules.victory == 0 and u.kind in ["hq", "mcv"]:
				winner = 1 - u.side if winner == -1 else 2
			remove(u)
	rules.update(self)
