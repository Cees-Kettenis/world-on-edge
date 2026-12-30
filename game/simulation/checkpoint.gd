extends RefCounted
## A live offline match, separate from the last completed replay and campaign progress.
## Only values cross the file boundary. Rebuild live references by stable entity ID.
const Match = preload("res://game/simulation/match.gd")
const Replay = preload("res://game/simulation/replay.gd")
const Profile = Replay.Profile
const Objectives = preload("res://game/campaign/objectives.gd")
const E = Match.E
const SKIRMISH := "user://skirmish.save"
const CAMPAIGN := "user://mission.save"
const VERSION := 1
const LIMIT := 32 * 1024 * 1024

# Field order is part of the save version. Omit derived flags and transient tick buffers.
const MATCH := [
	"tick", "serial", "eliminated", "winning_team", "pings", "strikes", "history", "vision", "known",
	"last_alert", "rival_alert", "_right_first", "_production_start", "traffic", "power_alert",
	"enemy_start"
]
const BASE := [
	"home", "cash", "supply", "demand", "counts", "queues", "cooldown", "strike_wait", "boost",
	"bonus", "earned", "oil_income", "captured", "kills", "uses", "produced", "first_vehicle",
	"first_base_hit", "starved"
]
const UNIT := [
	"id", "kind", "side", "pos", "previous", "last_step", "previous_bank", "bounds", "hp", "max_hp",
	"seen", "captured_tick", "speed", "sight", "aim", "last_aim", "aim_goal", "fired", "unloaded",
	"exit_tick", "reversing", "heading", "previous_heading", "altitude", "previous_altitude", "bank",
	"flight_speed", "ground_speed", "rounds", "home_id", "bay", "taxi_out", "stride", "action",
	"target", "destination", "route", "cursor", "path_revision", "waypoints", "queued_orders",
	"final_facing", "pace", "rally", "timer", "cooldown", "combat_kills", "rank", "marked_until",
	"burst_ready", "promoted_tick", "last_hit", "cargo", "field_id", "passengers", "aboard",
	"placed_tick", "drop_tick", "free_build", "repairing"
]
const BOT := [
	"next", "push", "phase", "waves", "operation", "first_attack"
]
const MISSION := [
	"index", "end_tick", "stage", "route", "held", "next_wave", "waves", "failure", "line",
	"line_until", "task", "hint", "targets"
]

var sim: Match
var settings := {}
var orders := []
var view := {}


static func _values(obj: Object, keys: Array) -> Array:
	var row := []
	for key in keys:
		row.append(obj[key])
	return row


static func _restore(obj: Object, keys: Array, row) -> bool:
	if not row is Array or row.size() != keys.size():
		return false
	for i in keys.size():
		var key: String = keys[i]
		if typeof(row[i]) != typeof(obj[key]):
			return false
		obj[key] = row[i]
	return true


static func _mission(op: Objectives) -> Dictionary:
	var sites := {}
	for kind in op.sites:
		# A destroyed objective can still be referenced by the mission script.
		sites[kind] = _values(op.sites[kind], UNIT)
	return {
		"state": _values(op, MISSION),
		"sites": sites,
		"carriers": op.carriers.map(func(u): return u.id),
		"crew": op.crew.map(func(u): return u.id),
	}


static func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish()


static func write(path: String, game: Match, options: Dictionary, commands: Array, camera: Dictionary) -> bool:
	if game.winner != -1:
		return false
	var data := {
		"version": VERSION,
		"settings": options,
		"balance": Profile.current(),
		"state": _values(game, MATCH),
		"revision": game.field.revision,
		"spans": game.field.open_spans.keys(),
		"players": game.players.map(func(b): return _values(b, BASE)),
		"bots": game.bots.map(func(b): return _values(b, BOT)),
		"units": game.entities.values().map(func(u): return _values(u, UNIT)),
		"drops": game.rules.drops,
		"rng": game.rules.rng.state,
		"mission": _mission(game.rules) if game.rules is Objectives else {},
		"orders": commands,
		"view": camera
	}
	var bytes := var_to_bytes(data)
	if bytes.is_empty() or bytes.size() > LIMIT:
		return false
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		return false
	file.store_buffer(_digest(bytes))
	file.store_buffer(bytes)
	file.flush()
	var ok := file.get_error() == OK and file.get_position() == 32 + bytes.size()
	file.close()
	# Never replace a good save with a partial write.
	if ok:
		var source := ProjectSettings.globalize_path(temp)
		ok = DirAccess.rename_absolute(source, ProjectSettings.globalize_path(path)) == OK
	if not ok:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
	return ok


func read(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() <= 32 or file.get_length() > LIMIT + 32:
		return false
	var digest := file.get_buffer(32)
	var bytes := file.get_buffer(file.get_length() - 32)
	if _digest(bytes) != digest:
		return false
	var data = bytes_to_var(bytes)
	if not data is Dictionary or data.get("version") != VERSION:
		return false
	for key in ["settings", "balance", "view", "mission", "drops"]:
		if not data.get(key) is Dictionary:
			return false
	for key in ["state", "players", "bots", "units", "spans", "orders"]:
		if not data.get(key) is Array:
			return false
	if not data.get("rng") is int or not data.get("revision") is int:
		return false
	settings = data.settings
	if data.mission:
		var state = data.mission.get("state")
		if (
			not state is Array or state.is_empty() or not state[0] is int
			or state[0] not in range(Objectives.Story.MISSIONS.size())
		):
			return false
		# Campaign rules and seats always come from the shipped scenario.
		settings = Objectives.Story.settings(state[0])
		settings.seats = []
		settings.day_cycle = false
		if not data.balance.is_empty():
			return false
	elif settings.get("campaign", false) or not Replay.valid_settings(settings):
		return false
	var previous := Profile.current()
	if Profile.apply(data.balance):
		return false
	if not _restore_match(data):
		Profile.apply(previous)
		sim = null
		return false
	orders = data.orders
	view = data.view
	return true


func _restore_match(data: Dictionary) -> bool:
	sim = Match.new(settings.map, settings.player, settings.enemy, settings.level, settings.swap, settings)
	if not _restore(sim, MATCH, data.state) or sim.tick < 0 or not Replay.valid_orders(data.orders, sim.tick):
		return false
	var count := sim.players.size()
	if data.players.size() != count or data.bots.size() != sim.bots.size():
		return false
	if sim.vision.size() != count or sim.known.size() != count or sim.power_alert.size() != count:
		return false
	for i in count:
		if not _restore(sim.players[i], BASE, data.players[i]) or sim.players[i].queues.size() != 5:
			return false
		for mask in [sim.vision[i], sim.known[i]]:
			if not mask is PackedByteArray or mask.size() != sim.field.terrain.size():
				return false
		# Each team's next visibility update must start with its explored terrain.
		sim.sight[sim.seats[i].team] = Match.Sight.new(sim.field.size, sim.known[i])
	for i in sim.bots.size():
		if not _restore(sim.bots[i], BOT, data.bots[i]):
			return false

	# Discard the generated starting forces. Rebuild both path grids from the saved footprints.
	for u: E in sim.entities.values():
		if not u.mobile and not u.deposit:
			sim.field.block(u.bounds, false)
	sim.entities.clear()
	for depot in data.spans:
		if not sim.field.crossings.has(depot):
			return false
		sim.field.rebuild(depot)
	for row in data.units:
		var u := _unit(row)
		if not u or sim.entities.has(u.id):
			return false
		sim.entities[u.id] = u
		if not u.mobile and not u.deposit:
			sim.field.block(u.bounds, true)
	sim.field.revision = data.revision
	if data.mission and not _restore_mission(data.mission):
		return false
	sim.rules.drops = data.drops
	sim.rules.rng.state = data.rng
	return true


func _unit(row) -> E:
	if (
		not row is Array or row.size() != UNIT.size()
		or not row[0] is int or not row[1] is String or not row[2] is int
	):
		return null
	if row[0] <= 0 or row[0] > sim.serial or row[2] < -1 or row[2] >= sim.players.size():
		return null
	var u := E.new(row[0], row[1], row[2], Vector2i.ZERO)
	if not _restore(u, UNIT, row) or not u.pos.is_finite() or u.seen.size() < sim.players.size():
		return null
	return u


func _restore_mission(data: Dictionary) -> bool:
	var op := Objectives.new()
	if not _restore(op, MISSION, data.state) or not data.get("sites") is Dictionary:
		return false
	op.repack = false
	for kind in data.sites:
		var site := _unit(data.sites[kind])
		if not site:
			return false
		op.sites[kind] = sim.entities.get(site.id, site)
	for key in ["carriers", "crew"]:
		if not data.get(key) is Array:
			return false
		for id in data[key]:
			if not sim.entities.has(id):
				return false
			op[key].append(sim.entities[id])
	if op.carriers:
		op.escort = op.carriers[0]
	sim.rules = op
	return true
