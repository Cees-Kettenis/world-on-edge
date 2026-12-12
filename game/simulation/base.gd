extends RefCounted
## One player's economy. Tick arithmetic uses half-ticks to preserve low power progress.
const C = preload("res://game/catalog.gd")
const E = preload("res://game/simulation/entity.gd")
const HZ := 20
var side: int
var nation: int
var home: Vector2i
var ability: String
var cash := 4000
var supply := 0
var demand := 0
var counts := {}
var queues := [[], [], [], [], []]
var cooldown := 0
var boost := 0
var bonus := 0
var earned := 0
var oil_income := 0
const OIL_PAYOUT := 50
const OIL_SECONDS := 5
var captured := 0
var kills := 0
var uses := 0
var starved := false


func _init(owner: int, country: int, start: Vector2i) -> void:
	side = owner
	nation = country
	ability = C.NATIONS[nation][4]
	home = start


func has(kind: String) -> bool:
	return counts.get(kind, 0) > 0


func radar_online() -> bool:
	return (has("radar") or has("ops")) and supply >= demand


func refresh(all: Array) -> void:
	counts.clear()
	supply = 100 if ability == "grid" and boost > 0 else 0
	demand = 0
	for u: E in all:
		if u.side != side or u.hp <= 0:
			continue
		counts[u.kind] = counts.get(u.kind, 0) + 1
		if u.kind == "power":
			supply += floori(100 * u.hp / u.max_hp)
		if u.kind == "substation":
			supply += 75
		demand += C.DEMAND.get(u.kind, 0)


func missing(kind: String) -> String:
	for key in C.REQUIRE[kind]:
		if not has(key):
			return C.NAMES[key]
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
	if cooldown > 0:
		cooldown -= 1
		if cooldown == 0:
			sim.notice(side, "online", "Ability ready")
	if boost > 0:
		boost -= 1
		if ability == "grid" and boost == 200:
			sim.notice(side, "grid", "Reserve power ends in 10 seconds")
	if sim.tick % (HZ * OIL_SECONDS) == 0:
		var payout: int = OIL_PAYOUT * counts.get("pump", 0)
		cash += payout
		oil_income += payout
	var waiting := false
	for i in queues.size():
		var tab: int = (sim.tick + i) % queues.size()
		var job := current(tab)
		if not job or job.held or missing(job.kind) != "":
			continue
		if demand > supply and tab == 4:
			continue
		if ready(tab) != "":
			if tab >= 2 and sim.produce(side, job.kind):
				queues[tab].pop_front()
			continue
		var rate := 1 if demand > supply else 2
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
