extends RefCounted
const C = preload("res://game/catalog.gd")
const MAX_QUEUED_ORDERS := 128
enum Decision { SKIP, MOVE, ACT }

var combat_flags := 0
var query_index := -1  # Ephemeral row in this tick’s combat snapshot.
var id: int
var kind: String
var side: int
var pos: Vector2
var previous: Vector2
var last_step := Vector2.ZERO
var previous_bank := 0.
var bounds: Rect2i
var hp: float
var max_hp: float
var seen := [false, false, false, false, false, false, false, false]
var mobile: bool
var infantry: bool
var vehicle: bool
var flyer: bool
var armour: bool
var garrison: bool
var site: bool
var captured_tick := 0
var deposit: bool
var speed: float
var sight: float
var aim := 0.
var last_aim := 0.
var aim_goal := 0.
var fired := -1000
var unloaded := -1000
var exit_tick := -1000
var reversing := false
var heading := 0.0
var previous_heading := 0.0
var altitude := 0.0
var previous_altitude := 0.0
var bank := 0.0
var flight_speed := 0.0
var ground_speed := 0.0
var rounds := 3
var home_id := 0
var bay := -1
var taxi_out := false
var stride := 0.0
var action := "idle"
var target := 0
var destination := Vector2i(-1, -1)
var route := PackedVector2Array()
var cursor := 0
var path_revision := 0
var waypoints: Array[Vector2i] = []
var queued_orders: Array[Dictionary] = []
var final_facing := Vector2i.ZERO
var pace := 0.0
var rally := Vector2i(-1, -1)
var timer := 0
var cooldown := 0
var combat_kills := 0
var rank := 0
var marked_until := 0
var burst_ready := true
var promoted_tick := -1
var last_hit := -1000
var cargo := 0
var field_id := 0
var passengers: Array[int] = []
var aboard := 0
var placed_tick := -1
var drop_tick := -1
var free_build := false
var repairing := false


func _init(number: int, type: String, owner: int, cell: Vector2i) -> void:
	id = number
	kind = type
	side = owner
	site = type in C.SITES or type == "depot"
	garrison = type in C.GARRISONS
	deposit = C.ORE_LOAD.has(type)
	mobile = C.SPEED.has(type)
	infantry = C.is_infantry(type)
	vehicle = type in C.VEHICLES
	flyer = type in C.FLYERS
	armour = C.archetype(type) == "armour"
	# Fixed attributes of a target. Altitude, side and reload vary each tick.
	combat_flags = int(type == "wall") | (int(flyer) << 2) | (int(type == "skyguard") << 3) | (int(type == "bunker") << 4)
	var size: Vector2i = C.SIZE.get(kind, Vector2i.ONE)
	bounds = Rect2i(cell, size)
	pos = Vector2(cell) + Vector2(size - Vector2i.ONE) * .5
	previous = pos
	max_hp = C.HEALTH.get(type, 750)
	hp = max_hp
	speed = C.SPEED.get(type, 0)
	sight = 17 if type in ["hq", "mcv", "drone"] else (13 if type == "scout" else 9)
	if type == "lookout":
		sight = C.LOOKOUT_SIGHT
	elif type == "pathfinder":
		sight = 19
	if type == "drone":
		altitude = 1.62
		previous_altitude = altitude
	if deposit:
		cargo = C.ORE_RESERVE[kind]


func cell() -> Vector2i:
	return Vector2i(pos.round())


func remember_sight(vision: Array, size: int) -> void:
	if vision.size() == 2 and seen[0] and seen[1]:
		return
	var c := cell()
	if c.x < 0 or c.y < 0 or c.x >= size or c.y >= size:
		return
	var index := c.x + c.y * size
	for s in vision.size():
		if not seen[s] and vision[s][index] > 0:
			seen[s] = true


func damage() -> float:
	return C.DAMAGE[kind] * (1.0 + C.RANKS[rank].bonus / 100.0)


func record_kill(tick: int) -> void:
	combat_kills += 1
	if rank + 1 < C.RANKS.size() and combat_kills >= C.RANKS[rank + 1].kills:
		rank += 1
		promoted_tick = tick


func stop() -> void:
	action = "idle"
	ground_speed = 0.0
	target = 0
	route.clear()
	cursor = 0
	waypoints.clear()
	queued_orders.clear()
	final_facing = Vector2i.ZERO
	pace = 0.
	timer = 0
	destination = Vector2i(-1, -1)


func distance(point: Vector2) -> float:
	if mobile:
		return pos.distance_to(point)
	return point.distance_to(point.clamp(Vector2(bounds.position), Vector2(bounds.end - Vector2i.ONE)))


# A null slot leaves that base untouched. Only structures affect power.
func count_for(rosters: Array) -> bool:
	if side < 0 or hp <= 0 or rosters[side] == null:
		return false
	var counts: Dictionary = rosters[side]
	counts[kind] = counts.get(kind, 0) + 1
	return not mobile


# Read local fields once per unit. The snapshot includes neutral and inactive
# rows so native target indices keep the original simulation order.
func combat_row(i: int, bodies: PackedVector4Array, tags: PackedInt32Array, ranges: PackedFloat64Array, tanks: Array) -> bool:
	query_index = i
	if armour:
		tanks.append(self)
	if side < 0 or aboard or site or hp <= 0:
		tags[i] = -1
		return flyer
	var extent := Vector2.ZERO if mobile else Vector2(bounds.size - Vector2i.ONE) * .5
	bodies[i] = Vector4(pos.x, pos.y, extent.x, extent.y)
	# Above the three seat bits, see Flags in native/front.cpp. A reloading
	# squad needs a target only to decide whether to stop moving.
	var loading := cooldown > 1
	var flags := combat_flags | (int(altitude > 0.) << 1) | (int(loading) << 5)
	tags[i] = side | (flags << 3)
	ranges[i] = 0. if loading and action != "advance" and action != "attack" else C.RANGE.get(kind, 0.)
	return flyer


# Capture motion in decision order. A transport can unload another unit
# during this pass, so its initial pose cannot be taken from the search rows.
func begin_tick(tick: int, picks: PackedInt32Array) -> Decision:
	last_step = pos - previous
	previous_bank = bank
	previous = pos
	previous_heading = heading
	last_aim = aim
	previous_altitude = altitude
	if side < 0 or hp <= 0 or aboard:
		return Decision.SKIP
	if drop_tick >= 0:
		if tick - drop_tick < 24:
			return Decision.SKIP
		drop_tick = -1
	if picks and mobile and action == "advance" and not flyer and not repairing and kind != "sentinel" and kind != "medic":
		var pick := picks[query_index]
		if pick == -1 or (pick >= 0 and cooldown > 1):
			cooldown = maxi(0, cooldown - 1)
			return Decision.MOVE if pick == -1 else Decision.SKIP
	return Decision.ACT


# Orders that can interact with another unit or change routes stay in Match.
func continue_route(revision: int, hz: int) -> bool:
	if hp <= 0:
		return true
	if target or action == "waiting" or action == "mine" or action == "unload":
		return false
	if destination.x < 0:
		return true
	if path_revision != revision or cursor >= route.size():
		return false
	follow_route(hz)
	return true


func follow_route(hz: int) -> void:
	var goal := route[cursor]
	var travel_speed := minf(speed, pace) if pace > 0 else speed
	if vehicle:
		var toward: float = (goal - pos).angle()
		reversing = (
			pos.distance_to(destination) < 3.4 and absf(angle_difference(heading, toward)) > 2.5
		)
		var turn := absf(angle_difference(heading, toward + (PI if reversing else 0.)))
		var desired := travel_speed * clampf(1. - turn * .4, .08, 1.)
		if reversing:
			desired *= .62
		if cursor == route.size() - 1 and not waypoints:
			desired = minf(desired, sqrt(10. * travel_speed * pos.distance_to(goal)))
		ground_speed = move_toward(ground_speed, desired, travel_speed * .175)
		travel_speed = minf(ground_speed, desired)
	# Spend the full tick's distance on straight runs instead of pausing at
	# each tile centre. Keep turns on the path accepted by the navigation grid.
	var budget := travel_speed / hz
	var next := pos.move_toward(goal, budget)
	if next == goal:
		cursor += 1
		if cursor < route.size():
			var following := route[cursor]
			if pos.direction_to(goal).dot(goal.direction_to(following)) > .99:
				next = goal.move_toward(following, maxf(0., budget - pos.distance_to(goal)))
	if next != pos:
		var look := (next - pos).angle()
		if cursor + 1 < route.size() and next.distance_to(goal) < .65:
			look = lerp_angle(
				look, (route[cursor + 1] - goal).angle(), .48 * (1. - next.distance_to(goal) / .65)
			)
		heading = rotate_toward(
			heading, look + (PI if reversing else 0.), .29 if vehicle else .74
		)
		stride += pos.distance_to(next)
	pos = next


# A batched push never has an explicit turret target. Other orders resolve
# aiming and collisions together in Match, observing earlier displacements.
func finish_motion(tick: int, positions: PackedVector2Array, movers: Array) -> void:
	if not mobile or hp <= 0 or aboard:
		return
	if armour:
		turn_turret(tick)
	if previous == pos:
		ground_speed = 0.
	if altitude == 0:
		positions.append(pos)
		movers.append(self)


func turn_turret(tick: int, tracking := false) -> void:
	if not tracking and tick - fired > 42:
		aim_goal = heading
	aim = rotate_toward(aim, aim_goal, .235)


# Pack both endpoints in one call so the presenter never has to read each
# property separately. Only visible units are asked for their pose.
func write_pose(data: PackedVector4Array, i: int, tick: int, span: float, parked_span: float) -> void:
	var aiming := armour and previous == pos and (target != 0 or tick - fired <= 42)
	data[i] = Vector4(previous.x, previous.y, pos.x, pos.y)
	data[i + 1] = Vector4(last_step.x, last_step.y,
			last_aim if aiming else previous_heading, aim if aiming else heading)
	if flyer:
		# Aircraft use the action columns for bank and the parked wingspan.
		data[i + 2] = Vector4(previous_bank, id, bank, float(kind == "drone"))
		data[i + 3] = Vector4(previous_altitude, altitude, parked_span, span)
	else:
		data[i + 2] = Vector4(stride, id, fired, last_hit)
		data[i + 3] = Vector4(previous_altitude, altitude, drop_tick, span)
	data[i + 4] = Vector4(hp / max_hp, rank, side, 0.)
