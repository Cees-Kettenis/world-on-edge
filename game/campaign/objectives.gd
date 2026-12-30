extends "res://game/simulation/skirmish_rules.gd"
## Resolve after simulation ticks, so pausing and replaying orders use game time.
const Story = preload("res://game/campaign/story.gd")
const HZ := 20
var index := 0
var end_tick := 0
var carriers: Array[E] = []
var sites := {}
var stage := 0
var route := ""
var held := 0
var next_wave := 0
var waves := 0
var failure := ""
var line := ""
var line_until := 0
var task := ""
var hint := ""
var targets := {}
var escort: E
var crew: Array[E] = []


func begin(sim, scenario: int) -> void:
	index = scenario
	end_tick = Story.MISSIONS[index].minutes * 60 * HZ
	repack = false
	sim.rules = self
	# The opposing base remains a map landmark. Its responses are scripted.
	sim.deploy(1)
	var home: Vector2i = sim.players[0].home
	for u: E in sim.entities.values():
		if u.side == -1 and (u.site or u.garrison):
			if not sites.has(u.kind) or u.distance(home) < sites[u.kind].distance(home):
				sites[u.kind] = u
	# The dispatch map identifies these sites even before scouting a route.
	for kind in Story.ROUTES[index]:
		sites[kind].seen[0] = true
	if index < 3:
		for i in 2 if index == 0 else 1:
			carriers.append(sim.add("carrier", 0, home + Vector2i(i * 2 - 1, -4)))
		escort = carriers[0]
	if index == 5:
		sites.depot.side = 1
		sim.field.rebuild(sites.depot.bounds.position)
	if index in [4, 5]:
		sim.add("engineer", 0, home + Vector2i(1, 4))
		sim.add("engineer", 0, home + Vector2i(-1, 4))
	sim.update_vision()
	refresh(sim)


func change(sim, number: int, text: String) -> void:
	stage = number
	line = text
	line_until = sim.tick + 7 * HZ


func fail(sim, reason: String) -> void:
	failure = reason
	sim.winner = 1


func update(sim) -> void:
	# Neutralising the opposing HQ does not deliver cargo or restore utilities.
	if not sim.players[0].has("hq") and not sim.players[0].has("mcv"):
		fail(sim, "Your command vehicle or headquarters was lost.")
		return
	sim.winner = -1
	for vehicle in carriers:
		if not sim.entities.has(vehicle.id):
			fail(sim, "A marked carrier was lost before completing the delivery.")
			return
	for member in crew:
		if not sim.entities.has(member.id):
			fail(sim, "A member of the harbour crew did not make it back.")
			return
	if sim.tick >= end_tick:
		fail(sim, "The backup supply ran out before the operation was complete.")
		return
	refresh(sim)


func goal(title: String, help: String, locations: Dictionary) -> void:
	task = title
	hint = help
	targets = locations


func refresh(sim) -> void:
	var home := Vector2(sim.players[0].home)
	var b = sim.players[0]
	if b.has("mcv"):
		goal("Deploy your headquarters", "Select the MCV and choose Deploy.", {"HQ": sim.find(0, "mcv").pos})
		return
	match index:
		0:
			if not b.has("power") or not b.has("barracks") or b.supply < b.demand:
				goal("Power the relief station", "Build a power plant and barracks.", {"HQ": home})
			elif sites.hospital.side != 0:
				goal(
					"Open the hospital", "Send an engineer to the hospital.", {"Hospital": sites.hospital.pos}
				)
			else:
				var delivered := 0
				var marks := {"Hospital": sites.hospital.pos}
				for truck in carriers:
					if sites.hospital.distance(truck.pos) <= 5:
						delivered += 1
					else:
						marks["G%d" % (carriers.find(truck) + 1)] = truck.pos
				if delivered == 1 and not stage:
					change(sim, 1, "Marta   /   One wing has power. The next bay is clear.")
				if delivered == 2:
					sim.winner = 0
				goal("Generators   %d / 2" % delivered, "Move both carriers to the hospital.", marks)
		1:
			customs(sim)
		2:
			evacuate(sim)
		3, 4:
			restore(sim)
		5:
			cut_line(sim)


func cut_line(sim) -> void:
	if sites.depot.side == 1:
		goal("Cut the shortcut", "Send an engineer to the enemy depot.", {"Depot": sites.depot.pos})
		return
	var airport: E = sites.airport
	if not stage:
		change(sim, 1, "Inés   /   The convoy has stopped. Get another engineer to the airport.")
	if airport.side != 0:
		held = 0
		goal("Claim the airstrip", "Send an engineer to the airport.", {"Airport": airport.pos})
		return
	if stage == 1:
		change(sim, 2, "Inés   /   A patrol is heading for the tower. Hold them off.")
		var origin := Vector2i(airport.pos.move_toward(sim.players[1].home, 22))
		pressure(sim, origin, airport.pos, 3)
		var cell: Vector2i = sim.field.near(origin + Vector2i(3, 1))
		if cell.x >= 0:
			var engineer: E = sim.add("engineer", 1, cell)
			sim.order(engineer, "capture", airport.cell(), airport.id)
	held += 1
	goal("Hold for %ds" % ceili((60 * HZ - held) / float(HZ)), "Protect the control tower.", {"Airport": airport.pos})
	if held >= 60 * HZ:
		sim.winner = 0


func customs(sim) -> void:
	var yard: E = sites.warehouse
	if not sim.entities.has(yard.id) and stage < 2:
		fail(sim, "The customs warehouse was destroyed before inspection.")
		return
	if stage < 2 and yard.side != 0:
		goal("Open customs", "Send infantry into the warehouse.", {"Customs": yard.pos})
		return
	if stage == 0:
		change(sim, 1, "Marta   /   Bring the carrier alongside. I'll read the seals.")
	if stage == 1:
		goal(
			"Report for inspection",
			"Drive the carrier to customs.",
			{"Customs": yard.pos, "Cargo": escort.pos}
		)
		if yard.distance(escort.pos) > 5:
			return
		change(sim, 2, "Marta   /   Both orders say K-174. Get that cargo across.")
	var depot: E = sites.depot
	if depot.side != 0:
		goal("Reopen the crossing", "Send an engineer to the depot.", {"Depot": depot.pos})
		return
	var quay := Vector2(36, 55)
	if stage == 2:
		pressure(sim, Vector2i(25, 57), quay, 2)
		change(sim, 3, "Marta   /   The west quay is open. Watch the road.")
	goal("Deliver the shipment", "Take the marked carrier to the quay.", {"Quay": quay, "Cargo": escort.pos})
	if escort.pos.distance_to(quay) <= 4:
		sim.winner = 0


func evacuate(sim) -> void:
	var pickup := Vector2(62, 42)
	if not route:
		if sites.depot.side == 0 or sites.airport.side == 0:
			route = "depot" if sites.depot.side == 0 else "airport"
			for offset in [-1, 1]:
				crew.append(sim.add("guard", 0, Vector2i(pickup) + Vector2i(offset, 0)))
			change(sim, 1, "Marta   /   Crew located on the far bank. Bring the empty carrier.")
		else:
			goal(
				"Choose an exit",
				"Send an engineer to either site.",
				{"Bridge": sites.depot.pos, "Airport": sites.airport.pos}
			)
			return
	var aboard := 0
	var waiting := {}
	for i in crew.size():
		var person := crew[i]
		if person.aboard == escort.id:
			aboard += 1
		else:
			waiting["Crew %d" % (i + 1)] = person.pos
			if not person.aboard and person.distance(escort.pos) < 5 and person.action != "board":
				sim.order(person, "board", escort.cell(), escort.id)
	if aboard < 2:
		waiting["Rescue"] = escort.pos
		goal("Pick up crew   %d / 2" % aboard, "Park beside the crew to board.", waiting)
		return
	var exit: Vector2 = Vector2(36, 42) if route == "depot" else sites.airport.pos
	if stage == 1:
		change(sim, 2, "Marta   /   Both are aboard. Get them home.")
		pressure(sim, Vector2i(67, 52), pickup, 3)
	goal(
		"Return to " + ("bridge control" if route == "depot" else "the airport"),
		"Bring the carrier back with both crew.",
		{"Exit": exit, "Rescue": escort.pos}
	)
	if escort.pos.distance_to(exit) <= 5:
		sim.winner = 0


func restore(sim) -> void:
	var yard := index == 3
	if yard and not sim.entities.has(sites.warehouse.id):
		fail(sim, "The freight warehouse was lost with the train records inside.")
		return
	var required := ["pump", "warehouse"] if yard else ["pump", "substation", "hospital"]
	var missing := {}
	var marks := {}
	for kind in required:
		var site: E = sites[kind]
		marks[C.NAMES[kind]] = site.pos
		if site.side != 0:
			missing[C.NAMES[kind]] = site.pos
	if missing:
		held = 0
		goal(
			"Secure the rail yard" if yard else "Restore all three links",
			"Garrison the yard. Claim the pump." if yard else "Use engineers to claim each site.",
			missing
		)
		return
	var duration := 60 if yard else 90
	if not stage:
		change(
			sim,
			1,
			(
				"June   /   Checking the seal. Hold the yard."
				if yard
				else "Inés   /   The lines are filling. Keep them online."
			)
		)
		next_wave = sim.tick + 5 * HZ
	if sim.tick >= next_wave and waves < (2 if yard else 3):
		var target: Vector2 = sites.warehouse.pos if yard else sites.hospital.pos
		var start := Vector2i(62, 41 + waves * 12) if yard else Vector2i(67, 69 + waves * 20)
		pressure(sim, start, target, 3 + waves)
		waves += 1
		next_wave = sim.tick + 26 * HZ
	held += 1
	goal(
		"Hold for %ds" % ceili(float(duration * HZ - held) / HZ),
		"Keep both sites under your control." if yard else "Keep all three sites under control.",
		marks
	)
	if held >= duration * HZ:
		sim.winner = 0


func pressure(sim, origin: Vector2i, target: Vector2, count: int) -> void:
	var busy := {}
	for i in count:
		var p: Vector2i = sim.field.near(origin, busy)
		if p.x < 0:
			break
		busy[p] = true
		var unit: E = sim.add("guard" if i == count - 1 else "infantry", 1, p)
		sim.order(unit, "advance", Vector2i(target))
	if index == 4:
		var cell: Vector2i = sim.field.near(origin, busy)
		if cell.x < 0:
			return
		var engineer: E = sim.add("engineer", 1, cell)
		sim.order(engineer, "capture", sites.hospital.cell(), sites.hospital.id)
