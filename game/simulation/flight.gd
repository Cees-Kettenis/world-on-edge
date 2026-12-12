extends RefCounted
## Aircraft use the same orders as ground units but fly between points directly.
const C = preload("res://game/catalog.gd")
const E = preload("res://game/simulation/entity.gd")
const HZ = 20
const SERVICE_TIME = 5 * HZ
const APPROACH_DISTANCE := 6.5


# Bays stay assigned during sorties so simultaneous returns never share a stand.
static func free_bay(sim, home: E) -> int:
	var used := []
	for plane: E in sim.entities.values():
		if plane.home_id == home.id and plane.hp > 0:
			used.append(plane.bay)
	for i in C.AIRFIELD_BAYS:
		if not used.has(i):
			return i
	return -1


static func stand(home: E, bay: int) -> Vector2:
	return home.pos + Vector2((bay - 1) * C.BAY_OFFSET.x, C.BAY_OFFSET.y)


static func reserve_home(sim, u: E) -> E:
	var home: E = sim.entities.get(u.home_id)
	if not home or home.hp <= 0:
		home = null
		u.bay = -1
		for candidate: E in sim.entities.values():
			if candidate.kind != "airfield" or candidate.side != u.side or candidate.hp <= 0:
				continue
			u.bay = free_bay(sim, candidate)
			if u.bay >= 0:
				home = candidate
				break
	u.home_id = home.id if home else 0
	return home


static func recall(sim, u: E) -> void:
	if u.action == "return" and sim.entities.has(u.home_id):
		return
	var home := reserve_home(sim, u)
	u.stop()
	u.taxi_out = false
	if home:
		var bay_pos := stand(home, u.bay)
		var runway := home.pos + Vector2(0, C.RUNWAY_END.y)
		# Enter from the nearer end unless it would put the approach outside the map.
		var direction := Vector2.LEFT if u.pos.x > runway.x else Vector2.RIGHT
		if runway.x < APPROACH_DISTANCE:
			direction = Vector2.LEFT
		elif runway.x > sim.field.size - 1 - APPROACH_DISTANCE:
			direction = Vector2.RIGHT
		var approach := runway - direction * APPROACH_DISTANCE
		u.route = PackedVector2Array(
			[approach, runway - direction * C.RUNWAY_END.x, Vector2(bay_pos.x, runway.y), bay_pos]
		)
		u.destination = Vector2i(bay_pos.round())
	else:
		var pad := landing_spot(sim, u, u.cell())
		u.destination = pad if pad.x >= 0 else u.cell()
	u.action = "return"


static func taxi(u: E, goal: Vector2, speed: float) -> void:
	var delta := goal - u.pos
	if delta.length_squared() > .0001:
		u.heading = rotate_toward(u.heading, delta.angle(), .36)
	u.bank = move_toward(u.bank, 0, .14)
	u.flight_speed = speed
	u.pos = u.pos.move_toward(goal, speed / HZ)


static func arrive(u: E) -> void:
	var goal := u.route[u.cursor]
	if u.cursor == 1:
		# Finish the bank before committing to the straight final descent.
		var bearing := (goal - u.pos).angle()
		if absf(angle_difference(u.heading, bearing)) > .35:
			u.heading = rotate_toward(u.heading, bearing, .32)
			u.pos += Vector2.from_angle(u.heading) * .056
			return
	taxi(u, goal, 6. if u.cursor == 1 else 4.)
	u.altitude = minf(u.altitude, u.pos.distance_to(goal) * .42)
	if u.pos == goal and u.altitude == 0:
		u.cursor += 1
		if u.cursor == u.route.size():
			u.heading = -PI / 2
			land(u)


static func landing_spot(sim, u: E, dest: Vector2i) -> Vector2i:
	var occupied: Dictionary = {}
	for unit: E in sim.entities.values():
		if unit != u and unit.mobile and not unit.aboard and unit.altitude == 0:
			occupied[unit.cell()] = true
		if unit != u and unit.action == "return":
			occupied[unit.destination] = true
	return sim.field.near(dest, occupied, 12)


static func land(u: E) -> void:
	u.stop()
	u.altitude = 0
	u.flight_speed = 0
	u.bank = 0
	if u.kind == "jet":
		u.action = "service"
		u.timer = SERVICE_TIME


static func runway_busy(u: E, home: E, all: Array) -> bool:
	for other: E in all:
		if other == u or other.home_id != home.id:
			continue
		if other.action == "return" and other.cursor > 0:
			return true
		if other.taxi_out and other.pos.y > home.pos.y + C.BAY_OFFSET.y + .01:
			return true
	return false


static func step(sim, u: E, all: Array) -> void:
	var base = sim.players[u.side]
	var home: E = sim.entities.get(u.home_id)
	if not home and u.kind == "jet" and u.action in ["idle", "service"]:
		if base.has("airfield") and sim.tick % HZ == u.id % HZ and reserve_home(sim, u):
			recall(sim, u)
		return
	if u.action == "service":
		if base.supply >= base.demand:
			u.timer -= 1
			if u.timer <= 0:
				u.rounds = 3
				u.stop()
				sim.notice(u.side, "units/jet_ready", "Jet ready", u.pos)
		return
	if u.action == "idle":
		if u.altitude > 0:
			recall(sim, u)
		return
	if u.action == "return" and u.home_id and not home:
		recall(sim, u)
		return
	if u.taxi_out:
		if home:
			if u.pos.is_equal_approx(stand(home, u.bay)) and runway_busy(u, home, all):
				return
			var end := home.pos + C.RUNWAY_END
			var west := u.destination.x < home.pos.x
			if west:
				end.x = home.pos.x - C.RUNWAY_END.x
			if u.pos.y < end.y:
				# Back out of the stand and align with the runway.
				u.pos.y = move_toward(u.pos.y, end.y, 4. / HZ)
				u.heading = rotate_toward(u.heading, -PI if west else 0., .25)
				return
			taxi(u, end, 7.)
			if u.pos != end:
				return
		u.taxi_out = false
	var inbound := u.action == "return" and home != null
	if inbound and u.cursor > 0:
		arrive(u)
		return
	if u.action == "attack":
		var target: E = sim.entities.get(u.target)
		if target and target.hp > 0 and sim.visible(u.side, target.cell()):
			u.destination = target.cell()
		else:
			u.action = "advance"
			u.target = 0
	var landing := u.action == "return" or (u.kind == "transport" and not u.waypoints)
	# Divert before descending over water or a newly occupied landing site.
	if (
		landing
		and not inbound
		and (not sim.field.is_clear(u.destination) or u.pos.distance_to(u.destination) < .48)
	):
		var pad := landing_spot(sim, u, u.destination)
		if pad.x < 0:
			recall(sim, u)
			return
		u.destination = pad
	var delta := (u.route[0] if inbound else Vector2(u.destination)) - u.pos
	var distance := delta.length()
	if distance < .48:
		if inbound:
			if runway_busy(u, home, all):
				return
			u.cursor = 1
		elif u.waypoints:
			u.destination = u.waypoints.pop_front()
		elif not landing:
			recall(sim, u)
		else:
			u.pos = u.pos.move_toward(Vector2(u.destination), .1)
			u.altitude = move_toward(u.altitude, 0, .19)
			u.bank = move_toward(u.bank, 0, .12)
			if u.altitude <= .01:
				land(u)
		return
	# Bank through the turn, slow down on tight bends and bleed height on approach.
	if u.altitude == 0 and distance > 3.:
		sim.notice(u.side, "flyby", "")
	var turn := angle_difference(u.heading, delta.angle())
	var rate := .15 if u.kind == "jet" else .13
	u.heading = rotate_toward(u.heading, delta.angle(), rate)
	u.bank = move_toward(u.bank, clampf(turn * 1.25, -.62, .62), .095)
	var cruise := 3.35 if u.kind == "jet" else 2.65
	var altitude := minf(cruise, distance * .54 + (1.6 if inbound else 0.)) if landing else cruise
	u.altitude = move_toward(u.altitude, altitude, .16)
	var speed := u.speed * clampf(1. - absf(turn) * .46, .12, 1.)
	if landing:
		speed = minf(speed, 2. + distance * 1.4)
	u.flight_speed = move_toward(u.flight_speed, speed, .65)
	# Clamp the turn radius to the distance remaining to avoid circling a waypoint.
	var step_length := (
		minf(u.flight_speed / HZ, maxf(.035, distance * .08)) if absf(turn) > .22 else u.flight_speed / HZ
	)
	u.pos = (u.pos + Vector2.from_angle(u.heading) * step_length).clamp(
		Vector2.ZERO, Vector2.ONE * (sim.field.size - 1)
	)
	if u.kind == "jet" and u.action != "return" and u.altitude > 1. and u.rounds > 0:
		sim.fire(u, all)
		if u.rounds == 0:
			recall(sim, u)
