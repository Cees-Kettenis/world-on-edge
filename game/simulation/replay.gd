extends RefCounted
## Recreate a completed single-player skirmish from accepted commands.
## Only value types are decoded. The recording never loads scripts or objects.
const Profile = preload("res://game/simulation/profile.gd")
const Commands = preload("res://game/simulation/commands.gd")
const C = preload("res://game/catalog.gd")
const Rules = preload("res://game/simulation/skirmish_rules.gd")
const Bot = preload("res://game/simulation/bot.gd")
const FILE := "user://last-skirmish.woe"
const VERSION := 2
var battles := []
var orders := []
var settings := {}
var balance := {}
var final_tick := 0
var outcome := -1
var cursor := 0


func begin(options: Dictionary) -> void:
	settings = options.duplicate(true)
	balance = Profile.current()


func record(tick: int, command: Dictionary) -> void:
	orders.append([tick, command.duplicate(true)])


# A burst of shots in one location is one stop on the replay timeline.
func bookmark(tick: int, point: Vector2) -> void:
	if battles:
		var last: Array = battles.back()
		if tick - last[0] < 100 or (tick - last[0] < 400 and point.distance_to(last[1]) < 14.):
			return
	battles.append([tick, point])


func finish(sim, path := FILE) -> bool:
	final_tick = sim.tick
	outcome = sim.winner
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not file:
		return false
	file.store_var([VERSION, settings, balance, final_tick, outcome, orders, battles])
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	return (
		ok
		and (
			DirAccess.rename_absolute(
				ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path)
			)
			== OK
		)
	)


func read(path := FILE) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > 32 * 1024 * 1024:
		return false
	var data = file.get_var(false)
	if not data is Array or data.size() not in [6, 7] or not data[0] is int:
		return false
	if data[0] not in [1, VERSION] or data.size() != data[0] + 5:
		return false
	if not data[1] is Dictionary or not data[2] is Dictionary or not data[5] is Array:
		return false
	if not data[3] is int or not data[4] is int or data[3] < 0 or data[4] not in [0, 1, 2]:
		return false
	if not valid_settings(data[1]) or not valid_orders(data[5], data[3]):
		return false
	battles = []
	if data[0] == VERSION:
		if not data[6] is Array:
			return false
		for row in data[6]:
			if not row is Array or row.size() != 2 or not row[0] is int or not row[1] is Vector2:
				return false
			if row[0] < 0 or row[0] > data[3] or not row[1].is_finite() or (battles and row[0] <= battles[-1][0]):
				return false
			battles.append(row)
	settings = data[1]
	balance = data[2]
	final_tick = data[3]
	outcome = data[4]
	orders = data[5]
	cursor = 0
	return Profile.validate(balance).is_empty()


static func valid_settings(options: Dictionary) -> bool:
	var bounds := {"map": C.MAPS.size(), "player": C.NATIONS.size(), "enemy": C.NATIONS.size(), "level": 3}
	for key in bounds:
		if not options.get(key) is int or options[key] not in range(bounds[key]):
			return false
	if not options.get("swap") is bool or not options.get("personality", 0) is int:
		return false
	if (
		options.get("personality", 0) not in range(Bot.PERSONALITIES.size())
		or not options.get("seed", 0) is int
	):
		return false
	for i in Rules.KEYS.size():
		var index = options.get(Rules.KEYS[i], Rules.DEFAULTS[i])
		if not index is int or index not in range(Rules.OPTIONS[i].size()):
			return false
	if not options.get("seats", []) is Array or not options.get("day_cycle", false) is bool:
		return false
	if (
		options.get("seats", [])
		and not preload("res://game/simulation/roster.gd").valid(options.seats, options.map)
	):
		return false
	return true


static func valid_orders(commands: Array, tick: int) -> bool:
	var previous := 0
	for row in commands:
		if not row is Array or row.size() != 2 or not row[0] is int or not row[1] is Dictionary:
			return false
		if row[0] < previous or row[0] > tick:
			return false
		previous = row[0]
	return true


func advance(sim) -> bool:
	while cursor < orders.size() and orders[cursor][0] == sim.tick:
		if not Commands.apply(sim, 0, orders[cursor][1]):
			return false
		cursor += 1
	if sim.tick < final_tick and sim.winner == -1:
		sim.step()
	if sim.winner != -1:
		return sim.tick == final_tick and outcome == sim.winner and cursor == orders.size()
	return sim.tick < final_tick or (cursor < orders.size() and orders[cursor][0] == sim.tick)
