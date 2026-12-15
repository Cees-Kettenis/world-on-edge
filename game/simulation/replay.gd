extends RefCounted
## Recreate a completed single-player skirmish from accepted commands.
## Only value types are decoded. The recording never loads scripts or objects.
const Profile = preload("res://game/simulation/profile.gd")
const Commands = preload("res://game/simulation/commands.gd")
const C = preload("res://game/catalog.gd")
const Rules = preload("res://game/simulation/skirmish_rules.gd")
const Bot = preload("res://game/simulation/bot.gd")
const FILE := "user://last-skirmish.woe"
const VERSION := 1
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


func finish(sim, path := FILE) -> bool:
	final_tick = sim.tick
	outcome = sim.winner
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not file:
		return false
	file.store_var([VERSION, settings, balance, final_tick, outcome, orders])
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
	if not data is Array or data.size() != 6 or not data[0] is int or data[0] != VERSION:
		return false
	if not data[1] is Dictionary or not data[2] is Dictionary or not data[5] is Array:
		return false
	if not data[3] is int or not data[4] is int or data[3] < 0 or data[4] not in [0, 1, 2]:
		return false
	var bounds := {"map": C.MAPS.size(), "player": C.NATIONS.size(), "enemy": C.NATIONS.size(), "level": 3}
	for key in bounds:
		if not data[1].get(key) is int or data[1][key] not in range(bounds[key]):
			return false
	if not data[1].get("swap") is bool or not data[1].get("personality", 0) is int:
		return false
	if (
		data[1].get("personality", 0) not in range(Bot.PERSONALITIES.size())
		or not data[1].get("seed", 0) is int
	):
		return false
	for i in Rules.KEYS.size():
		var index = data[1].get(Rules.KEYS[i], Rules.DEFAULTS[i])
		if not index is int or index not in range(Rules.OPTIONS[i].size()):
			return false
	if not data[1].get("seats", []) is Array or not data[1].get("day_cycle", false) is bool:
		return false
	if (
		data[1].get("seats", [])
		and not preload("res://game/simulation/roster.gd").valid(data[1].seats, data[1].map)
	):
		return false
	var previous := 0
	for row in data[5]:
		if not row is Array or row.size() != 2 or not row[0] is int or not row[1] is Dictionary:
			return false
		if row[0] < previous or row[0] > data[3]:
			return false
		previous = row[0]
	settings = data[1]
	balance = data[2]
	final_tick = data[3]
	outcome = data[4]
	orders = data[5]
	cursor = 0
	return Profile.validate(balance).is_empty()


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
