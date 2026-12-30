extends RefCounted
## All player and AI orders enter here. No scene or rendering state is needed.
const C = preload("res://game/catalog.gd")
const TargetGrid = preload("res://game/simulation/target_grid.gd")
const Field = preload("res://game/simulation/field.gd")
const E = preload("res://game/simulation/entity.gd")
const Base = preload("res://game/simulation/base.gd")
const Settlements = preload("res://game/simulation/settlements.gd")
const Nations = preload("res://game/simulation/nations.gd")
const Formation = preload("res://game/simulation/formation.gd")
const Flight = preload("res://game/simulation/flight.gd")
const Bot = preload("res://game/simulation/bot.gd")
const HZ := 20
signal message(sound: String, caption: String, point: Vector2)
signal engagement(source: E, to: Vector2, victim: E)
signal hit(source: E, to: Vector2, victim: E)
signal side_notice(side: int, sound: String, caption: String, point: Vector2)
signal side_hit(source: E, to: Vector2, victim: E)
const Roster = preload("res://game/simulation/roster.gd")
var seats := []
var eliminated := {}
var winning_team := -1
var pings := {}
var strikes := []
var history := []
var day_cycle := false
var enemy_start: Vector2i
var rules := preload("res://game/simulation/skirmish_rules.gd").new()
var field: Field
var players: Array[Base]
var entities: Dictionary[int,E] = {}
var bots := []
var tick := 0
var winner := -1
var serial := 0
const Sight = preload("res://game/simulation/sight.gd")
var sight := {}
var vision := [PackedByteArray(), PackedByteArray()]
var known := [PackedByteArray(), PackedByteArray()]
var last_alert := -500
var rival_alert := -500
var spawn_order := [0, 1]
var _right_first := false
var _production_start := 0
var _collecting := false
var _shots: Array[Shot] = []
var _recovering: Array[E] = []
var _moving: Array[E] = []
var _targets: TargetGrid
var kernel := preload("res://game/simulation/combat_kernel.gd").new()
var grid_ready := false
var traffic := {}
var group_routes: Formation.Routes
var power_alert := [false, false]


class Shot:
	var source: E
	var victim: E
	var damage: float
	var field_ranger: bool

	func _init(unit: E, target: E) -> void:
		source = unit
		victim = target
		# Evacuation or landing mid-volley must not change committed damage.
		damage = Nations.damage(unit, target)
		field_ranger = unit.kind == "ranger" and not unit.aboard


func _init(map: int, player: int, opponent: int, level: int, swap := false, options := {}) -> void:
	var setup := {
		"map": map,
		"player": player,
		"enemy": opponent,
		"level": level,
		"swap": swap,
		"personality": options.get("personality", 0),
		"seats": options.get("seats", [])
	}
	seats = Roster.rows_for(setup)
	day_cycle = options.get("day_cycle", false)
	field = Field.new(map, seats.size())
	_targets = TargetGrid.new(field.size, seats)
	spawn_order.clear()
	vision.clear()
	known.clear()
	power_alert.clear()
	var team_first := {}
	for side in seats.size():
		var seat: Dictionary = seats[side]
		players.append(Base.new(side, seat.nation, field.starts[seat.spawn]))
		spawn_order.append(side)
		power_alert.append(false)
		if team_first.has(seat.team):
			vision.append(vision[team_first[seat.team]])
			known.append(known[team_first[seat.team]])
		else:
			team_first[seat.team] = side
			var pixels := PackedByteArray()
			pixels.resize(field.terrain.size())
			vision.append(pixels)
			known.append(pixels.duplicate())
			sight[seat.team] = Sight.new(field.size, pixels)
	spawn_order.sort_custom(func(x, y): return seats[x].spawn < seats[y].spawn)
	enemy_start = players[1].home
	for p in field.landmarks:
		add(field.landmarks[p], -1, p)
	for side in spawn_order:
		add("mcv", side, players[side].home)
	rules.setup(self, options)
	if level >= 0:
		add_bots(1)
	update_vision()


func add_bots(first: int) -> void:
	for i in range(first, seats.size()):
		var ai := Bot.new(i, seats[i].level)
		ai.personality = seats[i].style
		bots.append(ai)


func allied(a: int, b: int) -> bool:
	return a >= 0 and b >= 0 and seats[a].team == seats[b].team


func hostile(a: int, b: int) -> bool:
	return a >= 0 and b >= 0 and seats[a].team != seats[b].team


func tint(side: int) -> Color:
	return Roster.COLORS[seats[side].color] if side >= 0 else Color("cad3db")


func rival(side: int, waves: int) -> int:
	var best := INF
	var chosen := side
	for i in spawn_order:
		if not hostile(side, i) or i in eliminated:
			continue
		# Prefer nearby fronts. Spread opening waves around the map instead of targeting seat 0.
		var weight := players[side].home.distance_to(players[i].home)
		if seats.size() > 2:
			weight *= 1. + .15 * posmod(seats[i].spawn - seats[side].spawn - 1 - waves / 2, seats.size())
		if weight < best:
			best = weight
			chosen = i
	return chosen


func ping(side: int, point: Vector2i) -> bool:
	if not field.bounds.has_point(point):
		return false
	var team: int = seats[side].team
	pings[team] = {"point": point, "side": side, "until": tick + HZ * 12}
	for i in seats.size():
		if allied(i, side):
			notice(i, "", "Rally signal   [Space]", Vector2(point))
	return true


func resolve_teams(forfeit := -1) -> void:
	var alive := {}
	for u: E in entities.values():
		if u.side < 0 or u.side == forfeit or u.side in eliminated:
			continue
		if (rules.victory == 0 and u.kind in ["hq", "mcv"]) or (rules.victory != 0 and rules.is_objective(u)):
			alive[u.side] = true
	var teams := {}
	for i in players.size():
		if i in alive:
			teams[seats[i].team] = true
		elif not eliminated.has(i):
			eliminated[i] = tick
			# Release public sites and remove production, aircraft and passengers together.
			for u: E in entities.values():
				if u.side != i:
					continue
				if u.site or u.garrison:
					u.side = -1
					u.passengers.clear()
				else:
					if not u.deposit and not u.mobile:
						field.block(u.bounds, false)
					entities.erase(u.id)
			players[i].refresh(entities.values())
			notice(0, "", C.NATIONS[players[i].nation][0] + " eliminated")
	if teams.size() <= 1:
		winning_team = teams.keys()[0] if teams else -1
		winner = result_for(0)


func result_for(side: int) -> int:
	return 2 if winning_team < 0 else (0 if seats[side].team == winning_team else 1)


func sample_history() -> void:
	var row := []
	for b in players:
		row.append([b.earned + b.oil_income, b.kills, b.produced[0] + b.produced[1] + b.produced[2]])
	history.append([tick, row])


func notice(side: int, sound: String, caption: String, point := Vector2(-1, -1)) -> void:
	if side == 0:
		message.emit(sound, caption, point)
	elif side == 1:
		side_notice.emit(side, sound, caption, point)


func add(kind: String, side: int, cell: Vector2i) -> E:
	serial += 1
	var u := E.new(serial, kind, side, cell)
	if side >= 0:
		Nations.setup(u, players[side].nation)
	entities[u.id] = u
	if not u.mobile and not u.deposit:
		field.block(u.bounds, true)
		if not u.site and not u.garrison:
			u.placed_tick = tick
	return u


func remove(u: E, refresh := true) -> void:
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
	if refresh and u.side >= 0:
		players[u.side].refresh(entities.values())


func find(side: int, kind: String) -> E:
	for u: E in entities.values():
		if u.kind == kind and u.side == side and u.hp > 0:
			return u
	return null


func visible(side: int, p: Vector2i) -> bool:
	return field.bounds.has_point(p) and vision[side][p.x + p.y * field.size] > 0


func has_live_ally(side: int) -> bool:
	for i in players.size():
		if side != i and allied(i, side) and not eliminated.has(i):
			return true
	return false


func update_vision() -> void:
	var reveal := {}
	var relays := []
	var views: Array[Sight] = []
	var batch := kernel.native != null and entities.size() >= 128
	for s in players.size():
		views.append(sight[seats[s].team])
		relays.append(players[s].online("relay"))
		if players[s].skywatch_online() or (s in eliminated and not has_live_ally(s)):
			reveal[seats[s].team] = true
	for team in sight:
		sight[team].clear(reveal.has(team))
	var all := entities.values()
	for u: E in all:
		if u.side < 0 or u.aboard:
			continue
		var view := views[u.side]
		if view.revealed:
			continue
		var c := u.cell()
		var r := 28 if u.kind == "radar" and players[u.side].radar_online() else int(u.sight)
		if u.mobile and relays[u.side]:
			r += 4
		if batch:
			view.sources.append(Vector3(c.x, c.y, r))
		else:
			view.mark(c, r)
	var first := {}
	for s in players.size():
		var team: int = seats[s].team
		if team in first:
			vision[s] = vision[first[team]]
			known[s] = known[first[team]]
		else:
			var view := views[s]
			if batch:
				view.resolve(kernel.native)
			vision[s] = view.live.get_data()
			known[s] = view.explored.get_data()
			first[team] = s
	var size := field.size
	for u: E in all:
		u.remember_sight(vision, size)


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
	# A new refinery dispatches its miner on the side facing local ore.
	var ore: E
	if source.kind == "refinery" and kind == "miner":
		for deposit: E in entities.values():
			if (
				deposit.deposit
				and deposit.cargo
				and (not ore or source.distance(deposit.pos) < source.distance(ore.pos))
			):
				ore = deposit
		if ore:
			var apron := source.bounds.grow(1)
			var exit := ore.cell().clamp(apron.position, apron.end - Vector2i.ONE)
			if field.is_clear(exit) and not busy.has(exit):
				door = exit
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
	if ore:
		unit.heading = (ore.pos - unit.pos).angle()
		unit.previous_heading = unit.heading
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
	producer.exit_tick = tick
	var b := players[side]
	b.produced[C.tab(kind) - 2] += 1
	if kind in C.OCCUPANTS and b.online("academy"):
		u.rank = 1
	if b.first_vehicle < 0 and kind in C.VEHICLES and kind != "miner":
		b.first_vehicle = tick
	if kind == "miner" and u.action == "idle":
		work(u)
	notice(side, "units/" + kind + "_ready", C.NAMES[kind] + " ready", u.pos)
	return true


func launch_strike(side: int, point: Vector2i) -> bool:
	var b := players[side]
	if b.strike_wait or not b.online(C.NATIONAL_BUILDING[b.nation]) or not visible(side, point):
		return false
	b.strike_wait = Base.STRIKE_TIME
	strikes.append({"nation": b.nation, "side": side, "point": point, "impact": tick + 6 * HZ})
	for listener in players.size():
		notice(listener, "ability", C.STRIKES[b.nation][0] + " inbound in 6s", point)
	return true


func resolve_strikes(all: Array) -> void:
	for strike in strikes:
		if tick != strike.impact:
			continue
		var country: int = strike.nation
		var point: Vector2i = strike.point
		var radius: int = C.STRIKES[country][1]
		if country in [C.Country.NORTH_KOREA, C.Country.MEXICO]:
			var squad := ["infantry", "infantry", "infantry", "breaker"]
			if country == C.Country.MEXICO:
				squad = ["guard", "pathfinder", "guard", "pathfinder"]
			var busy := {}
			for u: E in entities.values():
				if u.mobile and not u.aboard:
					busy[u.cell()] = true
			for kind in squad:
				var landing := field.near(point, busy, radius)
				if landing.x < 0:
					break
				busy[landing] = true
				add(kind, strike.side, landing)
			continue
		for unit: E in all:
			if not hostile(strike.side, unit.side) or unit.site or unit.aboard or unit.hp <= 0 or unit.altitude > 0:
				continue
			var distance := unit.pos.distance_to(point)
			if distance > radius:
				continue
			match country:
				C.Country.GERMANY:
					if unit.kind in C.VEHICLES or unit.kind in C.DEFENCES:
						unit.cooldown = maxi(unit.cooldown, 15 * HZ)
					continue
				C.Country.USA:
					unit.hp -= 760. - 120. * distance
				C.Country.UK:
					if unit.mobile:
						continue
					unit.hp -= 850.
				C.Country.RUSSIA:
					unit.hp -= 450.
				C.Country.CHINA:
					if not unit.mobile:
						continue
					unit.hp -= 260.
			unit.last_hit = tick
			if unit.hp <= 0:
				players[strike.side].kills += 1
			if unit.garrison and unit.passengers and unit.hp <= unit.max_hp * C.EVACUATE_AT:
				unload(unit)
	while strikes and tick > strikes[0].impact + HZ:
		strikes.pop_front()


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
	if u.flyer:
		u.route = PackedVector2Array([Vector2(p)])
		return
	if field.amphibious(u.kind):
		u.route = field.marine_route(u.cell(), field.near(p, {}, 3, true))
		u.cursor = 1 if u.route.size() > 1 else 0
		return
	var end := p
	if u.action in ["capture", "restore", "garrison", "takeover", "bridge", "demolish"] and entities.has(u.target):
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
	if group_routes and not u.target and u.action in ["move", "advance", "force"]:
		u.route = group_routes.path(field, u.cell(), end)
	else:
		u.route = field.route(u.cell(), end)
	if u.route.size() > 1:
		u.cursor = 1


func send_group(
	ids: Array,
	p: Vector2i,
	action: String,
	target: E = null,
	append := false,
	side := 0,
	facing := Vector2i.ZERO
) -> void:
	var units: Array[E] = []
	var pace := INF
	for id in ids:
		var u: E = entities.get(id)
		if not u or u.side != side or not u.mobile or u.aboard:
			continue
		units.append(u)
		if not u.flyer:
			pace = minf(pace, u.speed)
	var formation := {}
	var destinations: Formation.Destinations
	if not target and action != "suppress":
		if facing:
			formation = Formation.slots(field, units, p, facing)
		elif units.size() > 1:
			destinations = Formation.Destinations.new(field, p, units.size())
	if units.size() >= 8 and not target:
		group_routes = Formation.Routes.new()
	for u in units:
		var dest := p
		if facing and not target and action != "suppress":
			dest = formation.get(u.id, Vector2i(-1, -1))
		elif not target and not u.flyer and action != "suppress":
			var water := field.amphibious(u.kind)
			dest = destinations.next(water) if destinations else field.near(p, {}, 9, water)
		if dest.x < 0:
			continue
		var speed := pace if not target and not u.flyer and units.size() > 1 else 0.0
		if append and u.action in ["move", "advance", "force", "attack"] and u.destination.x >= 0:
			if u.waypoints.size() < E.MAX_QUEUED_ORDERS:
				u.waypoints.append(dest)
				u.queued_orders.append(
					{"action": action, "target": target.id if target else 0, "facing": facing, "pace": speed}
				)
			continue
		issue_unit(u, action, dest, target, facing, speed)
	group_routes = null


func issue_unit(u: E, action: String, dest: Vector2i, target: E, facing: Vector2i, pace: float) -> void:
	var interaction := Settlements.action(u, target, self)
	if action == "suppress" and C.DAMAGE.has(u.kind):
		order(u, "suppress", dest)
	elif action == "force":
		order(u, "force", dest)
	elif action == "escort" and target and allied(u.side, target.side) and u != target:
		order(u, "escort", dest, target.id)
	elif target and target.deposit and u.kind == "miner":
		u.field_id = target.id
		work(u)
	elif interaction:
		order(u, interaction, dest, target.id)
	elif target and target.id == u.home_id and u.kind in C.PLANES:
		if u.action != "service" and not target.bounds.has_point(u.cell()):
			Flight.recall(self, u)
	elif target and target.side == u.side and target.kind == "refinery" and u.kind == "miner":
		work(u, target)
	elif (
		target and target.side == u.side and target.kind in ["carrier", "transport"] and C.is_infantry(u.kind)
	):
		order(u, "board", dest, target.id)
	elif target and hostile(u.side, target.side) and not target.site and C.DAMAGE.has(u.kind):
		order(u, "attack", dest, target.id)
	else:
		order(u, action, dest)
	if u.action in ["move", "advance", "force"]:
		u.final_facing = facing
		u.pace = pace


func next_order(u: E) -> void:
	while u.waypoints:
		var p: Vector2i = u.waypoints.pop_front()
		var queued: Dictionary = u.queued_orders.pop_front()
		var target: E = entities.get(queued.target)
		if queued.target:
			if not target or target.hp <= 0 or target.aboard:
				continue
			if target.mobile and target.side != u.side and not visible(u.side, target.cell()):
				target = null
			else:
				p = target.cell()
		# order() cancels the old route. Detach the tail during dispatch.
		var rest := u.waypoints
		var commands := u.queued_orders
		u.waypoints = []
		u.queued_orders = []
		issue_unit(u, queued.action, p, target, queued.facing, queued.pace)
		if u.action == "idle":
			u.waypoints = rest
			u.queued_orders = commands
			continue
		if u.action in ["return", "service"]:
			return
		u.waypoints = rest
		u.queued_orders = commands
		return
	u.stop()


func unload(u: E) -> void:
	if field.amphibious(u.kind) and field.at(u.cell()) == Field.WATER:
		notice(u.side, "", "Beach the carrier before unloading", u.pos)
		return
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
			u.unloaded = tick
			var value := u.cargo
			if b.bonus and value >= C.ORE_LOAD.ore:
				b.bonus -= 1
				value += 200
			if b.online("smelter"):
				value += value / 10
			if b.online("exchange"):
				value += value / 4
			b.cash += value
			b.earned += value
			u.cargo = 0
			notice(u.side, "cash", "", t.pos)
			work(u)
		"capture", "garrison", "restore", "takeover", "bridge", "demolish":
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
	u.fired = tick
	u.aim_goal = (aim - u.pos).angle()
	if u.kind == "outrider":
		u.cooldown = 8 if u.burst_ready else 44
		u.burst_ready = not u.burst_ready
		u.heading = (aim - u.pos).angle()
	elif u.kind == "jet":
		u.rounds -= 1
		u.cooldown = 6
	else:
		u.cooldown = 34 if u.armour else 26
		if u.mobile and u.action != "move" and C.archetype(u.kind) != "armour":
			u.heading = (aim - u.pos).angle()


func heal(u: E, all: Array) -> void:
	var patient: E
	for unit: E in all:
		if not allied(u.side, unit.side) or unit.aboard or unit == u or unit.kind not in C.ITEMS[2]:
			continue
		if unit.hp <= 0 or unit.hp >= unit.max_hp or unit.pos.distance_squared_to(u.pos) > 16:
			continue
		if not patient or unit.hp / unit.max_hp < patient.hp / patient.max_hp:
			patient = unit
	if patient:
		patient.hp = minf(patient.hp + 12, patient.max_hp)


func local_enemies(u: E, all: Array, reach := TargetGrid.REACH) -> Array:
	if not grid_ready:
		_targets.rebuild(all)
		grid_ready = true
	return _targets.enemies(u, reach)


func fire(u: E, all: Array) -> bool:
	var snapshot := all
	if u.kind == "skyguard" and players[u.side].supply < players[u.side].demand:
		return false
	if not C.DAMAGE.has(u.kind) or u.action == "force":
		return false
	var victim: E
	var best: float = C.GARRISON_RANGE if u.aboard else C.RANGE[u.kind]
	var explicit: E = entities.get(u.target) if u.target else null
	if u.action == "suppress":
		var aim := Vector2(u.destination)
		if u.pos.distance_to(aim) > best:
			return false
		if u.cooldown > 0:
			return true
		for t: E in all:
			if hostile(u.side, t.side) and t.hp > 0 and not t.site and not t.aboard and t.distance(aim) < .8:
				victim = t
				break
		if not victim:
			start_shot(u, aim)
			if visible(0, u.cell()):
				hit.emit(u, aim, null)
			if visible(1, u.cell()):
				side_hit.emit(u, aim, null)
			return true
	elif (
		u.action == "attack"
		and explicit
		and explicit.hp > 0
		and hostile(u.side, explicit.side)
		and visible(u.side, explicit.cell())
		and explicit.distance(u.pos) <= best
	):
		victim = explicit
	elif u.kind == "jet" and u.action == "attack" and explicit:
		# A direct flight order reserves the limited sortie for its target.
		return false
	elif u.cooldown == 0 or u.action in ["advance", "attack"]:
		var pick := kernel.FALLBACK
		if _collecting and kernel.picks and not u.aboard and not u.flyer and u.query_index >= 0:
			pick = kernel.picks[u.query_index]
		if pick >= 0:
			victim = all[pick]
		elif pick == kernel.FALLBACK:
			if _collecting:
				all = local_enemies(u, all, best)
			var point := u.pos
			for t: E in all:
				var d := t.pos.distance_to(point)
				if t.mobile and d > best:
					continue
				if (not t.mobile or best >= 10.) and t.pos.distance_squared_to(point) > 100:
					continue
				if (
					not hostile(u.side, t.side)
					or t.site
					or t.hp <= 0
					or t.aboard
					or (t.kind == "wall" and victim)
				):
					continue
				if (u.kind == "skyguard" and t.altitude <= 0) or (u.kind == "bunker" and t.altitude > 0):
					continue
				if not t.mobile:
					d = t.distance(point)
				if d <= best and visible(u.side, t.cell()):
					# During reload, only the decision to hold position matters.
					if u.cooldown > 0:
						return true
					victim = t
					if t.kind != "wall":
						best = d
	if not victim:
		return false
	if u.cooldown == 0:
		start_shot(u, victim.pos)
		var shot := Shot.new(u, victim)
		if victim.marked_until > tick and u.kind != "spotter":
			shot.damage *= 1.2
		if _collecting:
			_shots.append(shot)
			if u.kind == "mammoth":
				for nearby: E in local_enemies(u, snapshot):
					if nearby == victim or nearby.aboard or nearby.site or nearby.altitude > 0:
						continue
					if nearby.pos.distance_squared_to(victim.pos) <= 2.25:
						var splash := Shot.new(u, nearby)
						splash.damage *= .3
						_shots.append(splash)
		else:
			_impact(shot)
			_recover_rangers()
	return u.action in ["advance", "attack", "suppress"]


func _impact(shot: Shot) -> void:
	var u := shot.source
	var victim := shot.victim
	# Several shooters can choose the same victim. Credit one finishing hit.
	if victim.hp <= 0:
		return
	engagement.emit(u, victim.pos, victim)
	victim.hp -= shot.damage
	victim.last_hit = tick
	if not victim.mobile and not victim.garrison and players[u.side].first_base_hit < 0:
		players[u.side].first_base_hit = tick
	if victim.garrison and victim.passengers and victim.hp <= victim.max_hp * C.EVACUATE_AT:
		notice(victim.side, "lost", "Garrison evacuated", victim.pos)
		unload(victim)
	if u.kind == "spotter" and victim.mobile:
		victim.marked_until = tick + 4 * HZ
	if u.kind == "vaquero" and victim.kind == "miner":
		var recovered := mini(victim.cargo, 40)
		victim.cargo -= recovered
		players[u.side].cash += recovered
		players[u.side].earned += recovered
	if victim.action in ["capture", "takeover", "demolish"]:
		victim.timer = 0
	if (
		not victim.mobile
		and victim.side >= 0
		and tick - (last_alert if victim.side == 0 else rival_alert) > 120
	):
		if victim.side == 0:
			last_alert = tick
		else:
			rival_alert = tick
		notice(
			victim.side,
			"critical" if victim.kind == "hq" else "warning",
			"Base under attack   [Space]",
			victim.pos
		)
	if visible(0, victim.cell()):
		hit.emit(u, victim.pos, victim)
	if visible(1, victim.cell()):
		side_hit.emit(u, victim.pos, victim)
	if victim.hp <= 0:
		players[u.side].kills += 1
		if shot.field_ranger:
			_recovering.append(u)
		if u.mobile and hostile(u.side, victim.side) and (victim.mobile or C.DAMAGE.has(victim.kind)):
			u.record_kill(tick)


func _recover_rangers() -> void:
	# Apply the bonus after every committed hit. Shot order must not save
	# the first Ranger in a lethal exchange or revive the second one.
	for ranger in _recovering:
		if ranger.hp > 0:
			ranger.hp = minf(ranger.max_hp, ranger.hp + 20.)
	_recovering.clear()


func move(u: E) -> void:
	var t: E = entities.get(u.target) if u.target else null
	if u.target and (not t or t.hp <= 0 or t.aboard):
		if u.waypoints:
			next_order(u)
		elif u.kind == "miner":
			work(u)
		else:
			u.stop()
		return
	if u.action == "attack" and t and not hostile(u.side, t.side):
		next_order(u)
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
			next_order(u)
		elif u.kind == "miner":
			work(u)
		else:
			if u.final_facing:
				var wanted := Vector2(u.final_facing).angle()
				u.heading = rotate_toward(u.heading, wanted, .42)
				if absf(angle_difference(u.heading, wanted)) > .01:
					return
			u.stop()
		return
	u.follow_route(HZ)


func _plan() -> void:
	# Controllers can be registered in either order. Alternate priority on
	# shared decision ticks, keyed by starting location rather than team.
	if seats.size() > 2:
		for i in spawn_order.size():
			var owner: int = spawn_order[(i + tick / HZ) % spawn_order.size()]
			if owner in eliminated:
				continue
			for bot in bots:
				if bot.side == owner:
					bot.think(self)
		return
	if bots.size() == 2 and tick >= bots[0].next and tick >= bots[1].next:
		var a := 0 if bots[0].side == spawn_order[int(_right_first)] else 1
		_right_first = not _right_first
		bots[a].think(self)
		bots[1 - a].think(self)
	else:
		for bot in bots:
			bot.think(self)


# Count a shared roster once, irrespective of the number of commanders.
# Production only adds new units, outside this tick's starting roster.
func _refresh_bases(all: Array, affected := {}) -> void:
	var rosters := []
	for b in players:
		if (not affected and b.side in eliminated) or (affected and not affected.has(b.side)):
			rosters.append(null)
		else:
			b.reset_totals()
			rosters.append(b.counts)
	for u: E in all:
		if u.count_for(rosters):
			players[u.side].count_power(u)


func _resolve_traffic(all: Array) -> void:
	for u: E in all:
		if not u.mobile or u.hp <= 0 or u.aboard:
			continue
		if u.armour:
			var target: E = entities.get(u.target) if u.target else null
			var tracking := target != null and hostile(u.side, target.side) and visible(u.side, target.cell())
			if tracking:
				u.aim_goal = (target.pos - u.pos).angle()
			u.turn_turret(tick, tracking)
		if u.previous == u.pos:
			u.ground_speed = 0.
		if u.altitude == 0:
			var other: E = entities.get(traffic.get(u.cell(), 0))
			if other and u.pos.distance_to(other.pos) < .58:
				var offset := u.pos - other.pos
				var push := (offset.normalized() if offset.length() > .01 else Vector2.RIGHT) * .065
				if field.is_clear(Vector2i((u.pos + push).round())):
					u.pos += push
				if field.is_clear(Vector2i((other.pos - push).round())):
					other.pos -= push
			traffic[u.cell()] = u.id


func step() -> void:
	if winner != -1:
		return
	tick += 1
	_plan()
	var all := entities.values()
	_refresh_bases(all)
	# Some orders finish together. Alternate which spawn gets the lower
	# entity IDs on these ticks, independent of team and controller order.
	var before := serial
	var first_produced := false
	for i in players.size():
		var b := players[spawn_order[(i + _production_start) % players.size()]]
		if b.side in eliminated:
			continue
		var low := b.supply < b.demand
		if low != power_alert[b.side]:
			power_alert[b.side] = low
			notice(b.side, "low" if low else "restored", "Low power" if low else "Grid restored")
		b.advance(self)
		if i == 0:
			first_produced = serial != before
			before = serial
		elif players.size() == 2 and first_produced and serial != before:
			_production_start = 1 - _production_start
	if players.size() > 2:
		_production_start = (_production_start + 1) % players.size()
	if tick % 5 == 1:
		update_vision()
	traffic.clear()
	kernel.prepare(all, _targets.teams, vision, field.size)
	grid_ready = false
	# Flight.step can move aircraft before the next unit acquires a target.
	if kernel.picks:
		grid_ready = kernel.has_aircraft
	else:
		for plane: E in all:
			if plane.flyer:
				grid_ready = true
				break
	if grid_ready:
		_targets.rebuild(all)
	_collecting = true
	var regrow := tick % (C.ORE_REGROW_SECONDS * HZ) == 0
	var picks := kernel.picks
	for u: E in all:
		if regrow and u.kind == "ore":
			u.cargo = mini(u.cargo + C.ORE_LOAD.ore, C.ORE_RESERVE.ore)
		var decision := u.begin_tick(tick, picks)
		if decision == E.Decision.SKIP:
			continue
		if decision == E.Decision.MOVE:
			_moving.append(u)
			continue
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
		if u.garrison or u.kind == "hospital" or u.kind == "airport":
			Settlements.update(self, u, all)
			continue
		if u.kind == "sentinel" and u.hp < u.max_hp and tick - u.last_hit > 8 * HZ and tick % HZ == 0:
			u.hp = minf(u.max_hp, u.hp + 12.)
		if u.kind == "medic" and tick % HZ == u.id % HZ:
			heal(u, all)
		if u.kind == "workshop" and field.shipyards.has(u.bounds.position):
			var age := tick - u.captured_tick
			if age > 0 and age % (90 * HZ) == 0:
				var slip: Vector2i = field.shipyards[u.bounds.position]
				var busy := {}
				for vessel: E in all:
					if vessel.mobile and not vessel.aboard:
						busy[vessel.cell()] = true
				var berth := field.near(slip, busy, 3, true)
				if berth.x >= 0:
					add("carrier", u.side, berth)
					notice(u.side, "online", "Amphibious carrier launched", berth)
		if u.kind == "workshop" and tick % 20 == 0:
			for v: E in all:
				if (
					allied(v.side, u.side)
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
		if u.flyer and u.kind in C.PLANES:
			Flight.step(self, u, all)
		elif not fire(u, all) and u.mobile:
			_moving.append(u)
	# Everyone chooses against the same ground positions. Both sides can land
	# a last hit on the same tick, including units in civilian shelters.
	_collecting = false
	for shot in _shots:
		_impact(shot)
	_shots.clear()
	_recover_rangers()
	if strikes:
		resolve_strikes(all)
	for u: E in _moving:
		if not u.continue_route(field.revision, HZ):
			move(u)
	_moving.clear()
	# Turrets tracking an explicit target can see a push by an earlier unit.
	# Keep those ticks interleaved in both the portable and native builds.
	# Supply drops and unloads also use the ordered traffic map.
	var batch_pushes := traffic.is_empty() and not rules.crates and kernel.can_batch_pushes()
	if batch_pushes:
		var positions := kernel.positions
		var movers := kernel.movers
		for u: E in all:
			u.finish_motion(tick, positions, movers)
		kernel.separate(field)
	else:
		_resolve_traffic(all)
	# Recount each affected base once after simultaneous casualties.
	var casualties := {}
	for u: E in all:
		if u.hp <= 0:
			if players.size() == 2 and rules.victory == 0 and u.kind in ["hq", "mcv"]:
				winner = 1 - u.side if winner == -1 else 2
			if u.side >= 0:
				casualties[u.side] = true
			remove(u, false)
	if casualties:
		_refresh_bases(entities.values(), casualties)
	rules.update(self)
	if players.size() > 2:
		resolve_teams()
	if tick % 100 == 0 or winner != -1:
		sample_history()
