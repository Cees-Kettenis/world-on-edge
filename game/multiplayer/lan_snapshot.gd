extends RefCounted
## Only the host runs the simulation. The guest receives a presentation model
## with local ownership mapped to zero and the host's stable entity IDs intact.
const Match = preload("res://game/simulation/match.gd")
const E = Match.E
const Base = Match.Base
const ACCOUNT := [
	"home",
	"cash",
	"supply",
	"demand",
	"counts",
	"queues",
	"cooldown",
	"strike_wait",
	"boost",
	"bonus",
	"earned",
	"oil_income",
	"captured",
	"kills",
	"uses",
	"produced",
	"first_vehicle",
	"first_base_hit",
	"starved"
]
const SUMMARY := ["earned", "oil_income", "captured", "kills", "uses", "produced"]
const VISIBLE := [
	"hp",
	"max_hp",
	"pos",
	"heading",
	"aim",
	"last_aim",
	"fired",
	"exit_tick",
	"unloaded",
	"altitude",
	"stride",
	"bank",
	"aboard",
	"rank",
	"promoted_tick",
	"last_hit",
	"placed_tick",
	"captured_tick",
	"drop_tick",
	"repairing",
	"cargo"
]
const OWN := [
	"speed",
	"sight",
	"action",
	"target",
	"destination",
	"waypoints",
	"rally",
	"timer",
	"cooldown",
	"rounds",
	"home_id",
	"bay",
	"passengers",
	"combat_kills",
	"free_build",
	"ground_speed",
	"flight_speed"
]


static func _flip(side: int) -> int:
	return 1 - side if side in [0, 1] else side


static func _values(obj: Object, fields: Array) -> Array:
	var values := []
	for key in fields:
		values.append(obj[key])
	return values


static func _restore(obj: Object, fields: Array, values: Array) -> void:
	for i in fields.size():
		obj[fields[i]] = values[i]


static func capture(sim: Match, shots: Array, notices: Array, replies: Array) -> Array:
	var units := []
	var guest := sim.players[1]
	var opponent := sim.players[0]

	for u: E in sim.entities.values():
		var visible := sim.visible(1, u.cell())
		var owner := _flip(u.side)
		var reveal := u.side >= 0 and sim.rules.reveal_survivors(sim.players[u.side])
		if owner > 0 and u.aboard:
			continue
		var public_marker := u.site or u.garrison or u.deposit
		if owner > 0 and not visible:
			if public_marker and not (reveal and sim.rules.is_objective(u)):
				owner = -1
			elif not _on_radar(u, sim, reveal):
				continue
		# The guest sees occupied slots in hostile garrisons, not the occupants' IDs.
		var slots := u.passengers.size() if owner > 0 and u.garrison else 0
		var row := [u.id, u.kind, owner, u.bounds.position, u.seen[1], slots]
		# A radar marker gives only position and type until the guest sees it.
		if owner == 0 or visible or u.deposit:
			row.append(_values(u, VISIBLE))
		elif u.mobile:
			row[3] = u.cell()
		if owner == 0:
			row.append(_values(u, OWN))
		units.append(row)
	var drops := {}
	for tile in sim.rules.drops:
		if sim.visible(1, tile):
			drops[tile] = sim.rules.drops[tile]
	var hq := "hq" if opponent.has("hq") else ("mcv" if opponent.has("mcv") else "")
	return [
		sim.tick,
		sim.result_for(1) if sim.players.size() > 2 and sim.winner != -1 else _flip(sim.winner),
		sim.vision[1],
		sim.known[1],
		drops,
		sim.field.crossings.keys(),
		_values(guest, ACCOUNT),
		_values(opponent, SUMMARY) if sim.winner != -1 else [],
		hq,
		opponent.home if guest.skywatch_online() else sim.field.starts[sim.seats[0].spawn],
		units,
		shots,
		notices,
		replies,
		_extra(sim)
	]


static func _on_radar(u: E, sim: Match, reveal: bool) -> bool:
	if reveal and sim.rules.is_objective(u):
		return true
	var start := sim.field.starts[sim.seats[u.side].spawn]
	return not u.mobile and (u.seen[1] or u.pos.distance_squared_to(start) <= 17. * 17.)


static func _extra(sim: Match) -> Dictionary:
	var extra := {"out": {}, "team": sim.winning_team, "summary": {}, "pings": {}, "exposed": []}
	for i in sim.eliminated:
		extra.out[_flip(i)] = sim.eliminated[i]
	for i in sim.players.size():
		if sim.rules.reveal_survivors(sim.players[i]):
			extra.exposed.append(_flip(i))
		if sim.winner != -1:
			extra.summary[_flip(i)] = _values(sim.players[i], SUMMARY)
	var team: int = sim.seats[1].team
	if sim.pings.has(team):
		extra.pings[team] = sim.pings[team].duplicate()
		extra.pings[team].side = _flip(extra.pings[team].side)
	extra.strikes = sim.strikes.duplicate(true)
	for strike in extra.strikes:
		strike.side = _flip(strike.side)
	return extra


static func restore(sim: Match, frame: Array) -> void:
	var extra: Dictionary = frame[14]
	sim.eliminated = extra.out
	sim.winning_team = extra.team
	sim.pings = extra.pings
	sim.strikes = extra.strikes
	for i in extra.summary:
		_restore(sim.players[i], SUMMARY, extra.summary[i])
	for i in range(2, sim.players.size()):
		sim.players[i].counts = {} if i in extra.exposed else {"hq": 1}
	sim.tick = frame[0]
	sim.winner = frame[1]
	sim.vision[0] = frame[2]
	sim.known[0] = frame[3]
	sim.rules.drops = frame[4]
	for depot in sim.field.open_spans.keys():
		if depot in frame[5]:
			sim.field.demolish(depot)
	for depot in sim.field.crossings.keys():
		if depot not in frame[5]:
			sim.field.rebuild(depot)
	_restore(sim.players[0], ACCOUNT, frame[6])
	if frame[7]:
		_restore(sim.players[1], SUMMARY, frame[7])
	sim.players[1].counts = {frame[8]: 1} if frame[8] else {}
	sim.players[1].home = frame[9]
	var present := {}
	for row in frame[10]:
		present[row[0]] = true
	for id in sim.entities.keys():
		if not present.has(id):
			var gone := sim.entities[id]
			if not gone.mobile and not gone.deposit:
				sim.field.block(gone.bounds, false)
			sim.entities.erase(id)
	for row in frame[10]:
		var id: int = row[0]
		var u: E = sim.entities.get(id)
		if not u:
			u = E.new(id, row[1], row[2], row[3])
			sim.entities[id] = u
			if not u.mobile and not u.deposit:
				sim.field.block(u.bounds, true)
		u.side = row[2]
		u.seen[0] = row[4]
		u.last_step = u.pos - u.previous
		u.previous = u.pos
		u.previous_heading = u.heading
		u.previous_bank = u.bank
		u.previous_altitude = u.altitude
		if row.size() > 6:
			_restore(u, VISIBLE, row[6])
		elif u.mobile:
			u.pos = Vector2(row[3])
		if row.size() > 7:
			_restore(u, OWN, row[7])
		else:
			u.passengers.clear()
			if u.garrison:
				u.passengers.resize(row[5])
		if sim.tick == 0 or u.pos.distance_squared_to(u.previous) > 4.0:
			u.previous = u.pos
			u.last_step = Vector2.ZERO
			u.previous_altitude = u.altitude
			u.previous_heading = u.heading
	# Shots can outlive either actor. Effects only need the last visible pose.
	for shot in frame[11]:
		var source: E = E.new(shot[0], shot[1], shot[2], Vector2i(shot[3]))
		source.pos = shot[3]
		source.altitude = shot[4]
		source.aboard = shot[5]
		var victim: E
		if shot.size() > 7:
			victim = E.new(shot[7], shot[8], shot[9], Vector2i(shot[6]))
			victim.pos = shot[6]
			victim.altitude = shot[10]
			victim.hp = shot[11]
		sim.hit.emit(source, shot[6], victim)
	for note in frame[12]:
		sim.message.emit(note[0], note[1], note[2])


static func shot(source: E, target: Vector2, victim: E) -> Array:
	var data := [
		source.id, source.kind, _flip(source.side), source.pos, source.altitude, source.aboard, target
	]
	if victim:
		data.append_array([victim.id, victim.kind, _flip(victim.side), victim.altitude, victim.hp])
	return data
