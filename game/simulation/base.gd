extends RefCounted
## One player's economy. Tick arithmetic uses half-ticks to preserve low power progress.
const C = preload("res://game/catalog.gd")
const E = preload("res://game/simulation/entity.gd")
const HZ := 20
var side: int
var nation: int
var home: Vector2i
var ability: String
var landmark: String
var cash := C.STARTING_CREDITS
var supply := 0
var demand := 0
var counts := {}
var queues := [[], [], [], [], []]
var cooldown := 0
const STRIKE_TIME := 180 * HZ
var strike_wait := STRIKE_TIME
var boost := 0
var bonus := 0
var earned := 0
var oil_income := 0
const OIL_PAYOUT := 50
const OIL_INTERVAL := 5 * HZ
var captured := 0
var kills := 0
var uses := 0
# Count only completed queue orders. Starting forces, ability grants and
# airport arrivals do not measure how quickly a player produces units.
var produced := [0, 0, 0]
var first_vehicle := -1
var first_base_hit := -1
var starved := false


func _init(owner: int, country: int, start: Vector2i) -> void:
	side = owner
	nation = country
	ability = C.NATIONS[nation][4]
	landmark = C.LANDMARKS[C.NATIONS[nation][1]]
	home = start


func items(tab: int) -> Array:
	var entries: Array = C.ITEMS[tab].duplicate()
	if tab == 0:
		entries.append(landmark)
		entries.append(C.NATIONAL_BUILDING[nation])
	elif tab in [2, 3]:
		for unit in C.NATIONAL_UNIT:
			if unit != C.NATIONAL_UNIT[nation]:
				entries.erase(unit)
	return entries


func has(kind: String) -> bool:
	return counts.get(kind, 0) > 0


func online(kind: String) -> bool:
	return has(kind) and supply >= demand


func skywatch_online() -> bool:
	return online("skywatch")


func radar_online() -> bool:
	return (has("radar") or has("ops") or has("skywatch")) and supply >= demand


const GENERATION := {"power": 100, "thermal": 250, "reserve": 135, "substation": 75}


func projected_power(kind: String) -> int:
	# The new building starts at full health. Existing plants keep their current output.
	return supply - demand + GENERATION.get(kind, 0) - C.DEMAND.get(kind, 0)


func reset_totals() -> void:
	counts.clear()
	supply = 100 if ability == "grid" and boost > 0 else 0
	demand = 0


func count_power(u: E) -> void:
	if u.kind == "power" or u.kind == "thermal":
		supply += floori(GENERATION[u.kind] * u.hp / u.max_hp)
	else:
		supply += GENERATION.get(u.kind, 0)
	demand += C.DEMAND.get(u.kind, 0)


func refresh(all: Array) -> void:
	reset_totals()
	for u: E in all:
		if u.side != side or u.hp <= 0:
			continue
		counts[u.kind] = counts.get(u.kind, 0) + 1
		if not u.mobile:
			count_power(u)


func missing(kind: String) -> String:
	if kind in C.NATIONAL_UNIT and kind != C.NATIONAL_UNIT[nation]:
		return "another country"
	if kind in C.NATIONAL_BUILDING:
		if kind != C.NATIONAL_BUILDING[nation]:
			return "another country"
		if has(kind):
			return "Already built"
	if kind in C.LANDMARKS.values():
		if kind != landmark:
			return "another faction"
		if has(kind):
			return "Already built"
	for key in C.REQUIRE[kind]:
		if not has(key):
			return C.NAMES[key]
	if (
		kind in C.PLANES
		and counts.get("jet", 0) + counts.get("transport", 0) >= counts.airfield * C.AIRFIELD_BAYS
	):
		return "a free bay"
	return ""


func current(tab: int) -> Dictionary:
	return queues[tab][0] if queues[tab].size() else {}


func ready(tab: int) -> String:
	var job := current(tab)
	return job.kind if job and job.progress == job.total else ""


func queue(kind: String) -> bool:
	var tab := C.tab(kind)
	if tab < 0 or missing(kind) != "" or queues[tab].size() >= (1 if tab < 2 else 30):
		return false
	queues[tab].append(
		{"kind": kind, "progress": 0, "total": C.SECONDS[kind] * HZ * 2, "paid": 0, "held": false}
	)
	return true


func click(kind: String, right: bool) -> String:
	var tab := C.tab(kind)
	var line: Array = queues[tab]
	if right:
		for i in range(line.size() - 1, -1, -1):
			var job: Dictionary = line[i]
			if job.kind != kind:
				continue
			if i == 0 and not job.held and ready(tab) == "":
				job.held = true
				return "hold"
			cash += job.paid
			line.remove_at(i)
			return "cancel"
		return ""
	if line and line[0].kind == kind and line[0].held:
		line[0].held = false
		return "build"
	return "build" if queue(kind) else ""


func advance(sim) -> void:
	var facility: String = C.NATIONAL_BUILDING[nation]
	if not has(facility):
		strike_wait = STRIKE_TIME
	elif online(facility) and strike_wait > 0:
		strike_wait -= 1
		if strike_wait == 0:
			sim.notice(side, "online", C.STRIKES[nation][0] + " ready")
	if cooldown > 0:
		cooldown -= 1
		if cooldown > 0 and sim.tick % 2 == 0 and online("market"):
			cooldown -= 1
		if cooldown == 0:
			sim.notice(side, "online", "Ability ready")
	if boost > 0:
		boost -= 1
		if ability == "grid" and boost == 200:
			sim.notice(side, "grid", "Reserve power ends in 10 seconds")
	var waiting := false
	for i in queues.size():
		var tab: int = (sim.tick + i) % queues.size()
		var job := current(tab)
		if not job or job.held or missing(job.kind) != "":
			continue
		var stalled := demand > supply and not has("thermal")
		if stalled and tab == 4:
			continue
		if ready(tab) != "":
			if tab >= 2 and sim.produce(side, job.kind):
				queues[tab].pop_front()
			continue
		var rate := 1 if stalled else 2
		# Half-tick bonuses preserve exact costs and stop on loss of power.
		if tab == 2 and nation == C.Country.CHINA and sim.tick % (5 if not stalled else 10) == 0:
			rate += 1
		if tab == 4 and sim.tick % 2 == 0 and online("hangar"):
			rate += 1
		if tab == 3 and sim.tick % 5 in [0, 3] and online("foundry"):
			rate += 1
		if tab == 3 and boost > 0 and ability == "shift":
			rate *= 2
		var next := mini(job.progress + rate, job.total)
		var cost := int(C.COST[job.kind] * next / job.total)
		if cost - job.paid > cash:
			waiting = true
			continue
		cash -= cost - job.paid
		job.paid = cost
		job.progress = next
		if next == job.total and tab < 2:
			sim.notice(side, "ready", C.NAMES[job.kind] + " ready. Click its portrait to place.")
	if waiting and not starved:
		sim.notice(side, "funds", "Waiting for credits")
	starved = waiting
