extends RefCounted
## Aircraft use the same orders as ground units but fly between points directly.
const E = preload("res://game/simulation/entity.gd")
const HZ = 20
const SERVICE_TIME = 5 * HZ


static func recall(sim, u: E) -> void:
	var home: E = sim.entities.get(u.home_id)
	if not home or home.hp <= 0:
		home = sim.find(u.side, "airfield")
	u.stop()
	u.home_id = home.id if home else 0
	var dest := Vector2i(home.cell().x, home.bounds.end.y) if home else u.cell()
	var pad := landing_spot(sim, u, dest)
	u.destination = pad if pad.x >= 0 else dest
	u.action = "return"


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


static func step(sim, u: E, all: Array) -> void:
	var base = sim.players[u.side]
	var home: E = sim.entities.get(u.home_id)
	if u.action == "service":
		if not home:
			if base.has("airfield"):
				recall(sim, u)
			return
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
	if u.action == "attack":
		var target: E = sim.entities.get(u.target)
		if target and target.hp > 0 and sim.visible(u.side, target.cell()):
			u.destination = target.cell()
		else:
			u.action = "advance"
			u.target = 0
	var landing := u.action == "return" or (u.kind == "transport" and not u.waypoints)
	# Divert before descending over water or a newly occupied landing site.
	if landing and (not sim.field.is_clear(u.destination) or u.pos.distance_to(u.destination) < .48):
		var pad := landing_spot(sim, u, u.destination)
		if pad.x < 0:
			recall(sim, u)
			return
		u.destination = pad
	var delta := Vector2(u.destination) - u.pos
	var distance := delta.length()
	if distance < .48:
		if u.waypoints:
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
	var altitude := minf(cruise, distance * .54) if landing else cruise
	u.altitude = move_toward(u.altitude, altitude, .16)
	var speed := u.speed * clampf(1. - absf(turn) * .46, .12, 1.)
	if landing:
		speed = minf(speed, 2. + distance * 1.4)
	u.flight_speed = move_toward(u.flight_speed, speed, .65)
	# Clamp the turn radius to the distance remaining to avoid circling a waypoint.
	var step_length := (
		minf(u.flight_speed / HZ, maxf(.035, distance * .08)) if absf(turn) > .22 else u.flight_speed / HZ
	)
	u.pos = (u.pos + Vector2.from_angle(u.heading) * step_length).clamp(Vector2.ZERO, Vector2.ONE * 99)
	if u.kind == "jet" and u.action != "return" and u.altitude > 1. and u.rounds > 0:
		sim.fire(u, all)
		if u.rounds == 0:
			recall(sim, u)
