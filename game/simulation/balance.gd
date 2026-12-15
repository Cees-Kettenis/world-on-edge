extends RefCounted
## One deterministic AI match. The menu and command-line runner use the same
## two starting positions and the same simulation as interactive skirmishes.
const Match = preload("res://game/simulation/match.gd")
const C = Match.C
const Record = preload("res://game/simulation/match_record.gd")
const LIMIT := 30 * 60 * Match.HZ
const PILOTS := [
	Match.Bot,
	preload("res://game/simulation/pilots/hold.gd"),
	preload("res://game/simulation/pilots/tempo.gd")
]
const STYLES := ["Stock", "Hold", "Tempo"]
const UNITS := ["infantry", "guard", "pathfinder", "scout", "armour", "breaker", "carrier"] + C.NATIONAL_UNIT
const METRICS := [
	"first_vehicle",
	"first_wave",
	"first_base_hit",
	"troops",
	"vehicles",
	"aircraft",
	"ore",
	"oil",
	"captures",
	"abilities",
	"kills"
]
var sim: Match
var controllers: Array[Match.Bot]
var swapped: bool
var recording: Record


func _init(options: Dictionary, reverse: bool, styles := [0, 0], disable := -1) -> void:
	swapped = options.swap != reverse
	var duel: Dictionary = options.duplicate()
	duel.erase("seats")
	sim = Match.new(options.map, options.player, options.enemy, -1, swapped, duel)
	for side in 2:
		if side == disable:
			sim.players[side].ability = ""
		controllers.append(PILOTS[styles[side]].new(side, options.level))
		if styles[side] == 0 and options.has("personality"):
			controllers[side].personality = options.personality
	sim.bots.assign([controllers[1], controllers[0]])


func record() -> void:
	recording = Record.new()
	recording.record(sim)


func done() -> bool:
	return sim.winner != -1 or sim.tick >= LIMIT


func advance(ticks: int) -> void:
	for i in ticks:
		if done():
			break
		sim.step()
		if recording and (sim.tick % Record.INTERVAL == 0 or done()):
			recording.record(sim)


func result() -> String:
	if sim.winner < 0:
		return "Time limit" if done() else ("Running" if sim.tick else "Waiting")
	return ["Blue wins", "Red wins", "Draw"][sim.winner]


static func clock(ticks: int) -> String:
	if ticks < 0:
		return "–"
	return "%d:%02d" % [ticks / (60 * Match.HZ), ticks / Match.HZ % 60]


func stats(side: int) -> Array:
	var b := sim.players[side]
	return [
		clock(b.first_vehicle),
		clock(controllers[side].first_attack),
		clock(b.first_base_hit),
		b.produced[0],
		b.produced[1],
		b.produced[2],
		b.earned,
		b.oil_income,
		b.captured,
		b.uses,
		b.kills
	]


func summary() -> Dictionary:
	var teams := []
	var strength := [0, 0]
	for u in sim.entities.values():
		if u.side >= 0:
			strength[u.side] += Record.strength(u)
	for side in 2:
		var data := {"country": C.NATIONS[sim.players[side].nation][0]}
		var values := stats(side)
		for i in METRICS.size():
			data[METRICS[i]] = null if i < 3 and values[i] == "–" else values[i]
		data.strength = strength[side]
		data.income = data.ore + data.oil
		teams.append(data)
	return {
		"blue_start": "right" if swapped else "left",
		"result": result(),
		"ticks": sim.tick,
		"duration": clock(sim.tick),
		"blue": teams[0],
		"red": teams[1]
	}
