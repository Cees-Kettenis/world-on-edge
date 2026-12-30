extends RefCounted
## Map buildings use the same orders and navigation as production buildings.
const C = preload("res://game/catalog.gd")
const E = preload("res://game/simulation/entity.gd")
const AIRPORT_INTERVAL := 90 * 20


static func action(u: E, t: E, sim = null) -> String:
	if not t or t.mobile or t.deposit:
		return ""
	if sim and t.side != u.side and sim.allied(u.side, t.side):
		return "restore" if u.kind == "engineer" and not t.site and t.hp < t.max_hp else ""
	if u.kind == "engineer":
		if t.kind == "depot":
			if t.side == -1:
				return "bridge"
			return "demolish" if u.side != t.side else ""
		if t.site and t.side != u.side:
			return "capture"
		if t.garrison and t.side in [-1, u.side] and t.hp < t.max_hp:
			return "restore"
		if not t.site and t.side == u.side and t.hp < t.max_hp:
			return "restore"
		if (
			t.side >= 0
			and t.side != u.side
			and t.kind in ["power", "barracks", "refinery", "factory", "radar", "ops"]
		):
			return "takeover"
	if t.garrison and t.side in [-1, u.side] and u.kind in C.OCCUPANTS:
		return "garrison"
	return ""


static func enter(sim, u: E, t: E) -> void:
	if action(u, t, sim) != u.action:
		u.stop()
		return
	match u.action:
		"garrison":
			u.stop()
			if t.hp <= t.max_hp * C.EVACUATE_AT:
				sim.notice(u.side, "", "Send an engineer to repair the building", t.pos)
				return
			if t.passengers.size() >= C.GARRISONS[t.kind]:
				sim.notice(u.side, "", "Garrison full", t.pos)
				return
			t.passengers.append(u.id)
			t.side = u.side
			u.aboard = t.id
			u.pos = t.pos
			u.previous = u.pos
			sim.notice(u.side, "loaded", C.NAMES[t.kind] + " occupied", t.pos)
			return
		"restore":
			t.hp = t.max_hp
			t.repairing = false
			sim.notice(u.side, "restored", C.NAMES[t.kind] + " repaired", t.pos)
		"demolish":
			u.timer += 1
			if u.timer == 1:
				sim.notice(t.side, "lost", "Bridge under sabotage", t.pos)
			if u.timer < 80:
				return
			var depot := t.bounds.position
			sim.field.demolish(depot)
			for unit: E in sim.entities.values():
				if unit.mobile and not unit.aboard and unit.altitude == 0 and unit.cell() in sim.field.crossings[depot]:
					unit.hp = 0
			sim.notice(t.side, "lost", "Bridge destroyed", t.pos)
			sim.notice(u.side, "capture", "Bridge destroyed", t.pos)
			t.side = -1
		"bridge":
			sim.field.rebuild(t.bounds.position)
			t.side = u.side
			sim.notice(u.side, "restored", "Bridge open", t.pos)
		"capture", "takeover":
			u.timer += 1
			if u.timer < 80:
				return
			var old := t.side
			t.side = u.side
			t.repairing = false
			t.rally = Vector2i(-1, -1)
			t.captured_tick = sim.tick
			t.action = "idle"
			sim.players[u.side].captured += 1
			sim.notice(old, "lost", C.NAMES[t.kind] + " lost", t.pos)
			sim.notice(u.side, "capture", C.NAMES[t.kind] + " captured", t.pos)
	u.hp = 0


static func update(sim, u: E, all: Array) -> void:
	if u.garrison:
		for id in u.passengers:
			var occupant: E = sim.entities[id]
			if occupant.kind == "warden" and sim.tick % 20 == 0:
				u.hp = minf(u.max_hp, u.hp + 5.)
			occupant.cooldown = maxi(0, occupant.cooldown - 1)
			if not occupant.cooldown:
				sim.fire(occupant, all)
	elif u.kind == "hospital" and sim.tick % 20 == 0:
		for patient: E in all:
			if (
				sim.allied(u.side, patient.side)
				and patient.kind in C.ITEMS[2]
				and not patient.aboard
				and patient.hp > 0
				and u.distance(patient.pos) <= 6
			):
				patient.hp = minf(patient.max_hp, patient.hp + 18)
	elif u.kind == "airport":
		var age: int = sim.tick - u.captured_tick
		if age > 0 and age % AIRPORT_INTERVAL == 0:
			var landed := 0
			var where := u.pos
			for i in 3:
				var troop: E = sim.spawn(u, "infantry")
				if troop:
					troop.drop_tick = sim.tick
					where = troop.pos
					landed += 1
			if landed:
				sim.notice(u.side, "units/infantry_ready", "Airport reinforcements", where)
