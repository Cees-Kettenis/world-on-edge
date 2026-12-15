extends SceneTree
## Exercise real loopback transport with disposable simulated game state.
const LAN = preload("res://game/multiplayer/lan_session.gd")
const Rules = preload("res://game/simulation/skirmish_rules.gd")
const Commands = preload("res://game/simulation/commands.gd")
var host := LAN.new()
var guest := LAN.new()
var failures := 0
var accepted := []
var notices := []
var events := []
var disconnects := []


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason + "    /    host " + host.status + "    /    guest " + guest.status)


func wait_until(condition: Callable) -> bool:
	var until := Time.get_ticks_msec() + 3500
	while Time.get_ticks_msec() < until:
		if condition.call():
			return true
		await process_frame
	return false


func connect_pair(discover: bool, mixed := false) -> bool:
	var settings := Rules.defaults()
	settings.merge({"map": 0, "player": 0, "enemy": 2, "swap": false})
	if mixed:
		settings.map = 5
		settings.seats = []
		for i in 5:
			var row := LAN.Match.Roster.seat(i, i)
			row.team = i % 2
			settings.seats.append(row)
	if not host.host(settings, "127.0.0.1"):
		check(false, "Listen on loopback")
		return false
	if discover:
		guest.scan()
		check(await wait_until(func(): return guest.lobbies.has("127.0.0.1")), "Discover the lobby")
	guest.join("127.0.0.1", 3)
	if not await wait_until(func(): return guest.joined and host.joined):
		check(false, "Join lobby")
		return false
	host.begin()
	if not await wait_until(func(): return guest.sim != null):
		check(false, "Start the game")
		return false
	return true


func run() -> void:
	root.add_child(host)
	root.add_child(guest)
	guest.resolved.connect(func(_order, ok): accepted.append(ok))
	host.disconnected.connect(func(detail): disconnects.append(detail))
	check(not guest.join("example.org", 0), "Reject external hostname")
	if await connect_pair(true):
		await play()
	guest.close()
	host.close()
	if await connect_pair(false):
		var match_state := host.sim
		guest.close()
		check(await wait_until(func(): return disconnects.size() > 0), "Notify when the guest leaves")
		check(match_state.winner == 0, "Guest departure resolves the host's game")
	host.close()
	if await connect_pair(false, true):
		check(host.sim.bots.size() == 3 and guest.sim.bots.is_empty(), "Host runs extra bots")
		check(guest.sim.allied(0, 3) and guest.sim.hostile(0, 2), "Mixed teams remapped")
		host.sim.step()
		host.sim.ping(1, Vector2i(63, 62))
		host.publish()
		check(await wait_until(func(): return guest.sim.tick == 1), "Mixed snapshot")
		check(guest.sim.pings.has(1) and guest.sim.pings[1].side == 0, "Guest ping")
		for side in [0, 2, 4]:
			host.sim.resolve_teams(side)
		host.publish()
		check(await wait_until(func(): return guest.sim.winner == 0), "Guest team victory")
		check(host.sim.winner == 1, "Host team defeat")
	guest.close()
	host.close()
	print("LAN discovery, commands, visibility, results and disconnects. Failures ", failures)
	quit(1 if failures else 0)


func play() -> void:
	var a := host.sim
	var b := guest.sim
	check(a.players[1].home == b.players[0].home and b.players[0].nation == 3, "Guest chooses own country")
	check(a.find(1, "mcv").id == b.find(0, "mcv").id, "Remap vehicle IDs before play")
	check(a.bots.is_empty() and b.bots.is_empty(), "No AI in either match")
	b.message.connect(func(key, _text, _pos): notices.append(key))
	b.hit.connect(func(source, point, _victim): events.append([source.id, source.side, point]))
	check(Commands.apply(a, 0, {"op": "deploy"}), "Host can deploy")
	check(guest.submit({"op": "deploy"}), "Guest deploys")
	if not await wait_until(func(): return a.find(1, "hq") != null):
		check(false, "Host applies remote command")
		return
	a.step()
	host.publish()
	if not await wait_until(func(): return accepted.size() == 1):
		check(false, "Acknowledge deployment")
		return
	check(accepted[0] and b.find(0, "hq") != null and b.find(0, "mcv") == null, "Guest sees own deployment")
	check("hq" in notices, "Guest receives deployment notice")
	check(b.find(1, "hq") != null and not b.visible(0, a.players[0].home), "Enemy starting base on radar")
	var hidden := a.add("infantry", 0, a.players[0].home + Vector2i(3, 3))
	var own := a.add("infantry", 1, a.players[1].home + Vector2i(3, 3))
	guest.submit({"op": "stance", "ids": [hidden.id], "action": "stop"})
	guest.submit({"op": "job", "kind": "power", "right": false})
	if not await wait_until(func(): return not a.players[1].current(0).is_empty()):
		check(false, "Guest queues a structure")
		return
	for i in 260:
		a.step()
	host.publish()
	if not await wait_until(func(): return accepted.size() == 3):
		check(false, "Receive build state")
		return
	check(not accepted[1] and accepted[2] and b.players[0].ready(0) == "power", "Only own orders accepted")
	check(
		b.players[0].cash == a.players[1].cash and a.players[0].cash > b.players[0].cash,
		"Independent credits"
	)
	check(not b.entities.has(hidden.id) and b.entities.has(own.id), "Filter unseen enemy units")
	var corner := a.players[1].home + Vector2i(-5, -5)
	var target := own.cell() + Vector2i(3, 0)
	guest.submit({"op": "place", "kind": "power", "tiles": [corner], "modular": false})
	guest.submit(
		{"op": "group", "ids": [own.id], "point": target, "action": "move", "target": 0, "append": false}
	)
	if not await wait_until(func(): return own.destination == target):
		check(false, "Guest moves a squad")
		return
	for i in 20:
		a.step()
	var depot: Vector2i = a.field.crossings.keys()[0]
	a.field.rebuild(depot)
	a.side_hit.emit(own, own.pos, null)
	var shelter := a.add("warehouse", 0, own.cell() + Vector2i(2, 0))
	shelter.passengers.append(hidden.id)
	hidden.aboard = shelter.id
	hidden.pos = shelter.pos
	a.rules.drops = {a.players[0].home: 300, own.cell(): 300}
	host.publish()
	if not await wait_until(func(): return accepted.size() == 5):
		check(false, "Guest receives movement")
		return
	check(
		accepted[3] and b.find(0, "power") != null and not b.field.is_clear(corner),
		"Synchronise building footprints"
	)
	check(b.entities[own.id].pos.is_equal_approx(own.pos), "Synchronise movement")
	check(not b.field.crossings.has(depot), "Synchronise rebuilt bridges")
	check([own.id, 0, own.pos] in events, "Mirror tactical effects")
	check(b.rules.drops == {own.cell(): 300}, "Hide unexplored supply crates")
	check(hidden.id not in b.entities, "Filter occupied troops")
	check(
		b.entities[shelter.id].passengers.size() == 1 and hidden.id not in b.entities[shelter.id].passengers,
		"Show garrison strength without exposing troop IDs"
	)
	guest.submit({"op": "surrender"})
	check(await wait_until(func(): return b.winner != -1), "Guest surrenders")
	check(a.winner == 0 and b.winner == 1, "Mirror winner for guest")
