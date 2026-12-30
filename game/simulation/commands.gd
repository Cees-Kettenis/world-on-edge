extends RefCounted
## A single human order path for local matches, LAN requests and recordings.
## The caller supplies the player, never the payload.
const C = preload("res://game/catalog.gd")
const E = preload("res://game/simulation/entity.gd")
const GROUP_LIMIT := 1024
const Flight = preload("res://game/simulation/flight.gd")


static func apply(sim, side: int, command: Dictionary) -> bool:
	if (
		sim.winner != -1
		or side < 0
		or side >= sim.players.size()
		or side in sim.eliminated
		or not command.get("op") is String
	):
		return false
	var base = sim.players[side]
	var op: String = command.op
	match op:
		"ping":
			return command.get("point") is Vector2i and sim.ping(side, command.point)
		"surrender":
			if sim.players.size() > 2:
				sim.resolve_teams(side)
			else:
				sim.winner = 1 - side
			return true
		"deploy":
			return sim.deploy(side)
		"repack":
			return sim.repack(side) != null
		"strike":
			return command.get("point") is Vector2i and sim.launch_strike(side, command.point)
		"ability":
			return sim.ability(side)
		"job":
			if not command.get("kind") is String or not command.get("right", false) is bool:
				return false
			if C.tab(command.kind) < 0 or not C.COST.has(command.kind):
				return false
			return not base.click(command.kind, command.get("right", false)).is_empty()
		"place":
			return place(sim, side, command)
		"group", "stance":
			return group(sim, side, command)
	if not command.get("id") is int:
		return false
	var u: E = sim.entities.get(command.id)
	if not u or u.side != side or u.hp <= 0 or u.aboard:
		return false
	match op:
		"unload":
			if not (u.garrison or u.kind in ["carrier", "transport"]):
				return false
			sim.unload(u)
			return true
		"sell":
			return sim.sell(side, u)
		"repair":
			if u.mobile or u.site or u.hp >= u.max_hp:
				return false
			u.repairing = not u.repairing
			return true
		"rally":
			if not command.get("point") is Vector2i:
				return false
			if command.point == Vector2i(-1, -1) and (u.kind in C.PRODUCERS or u.kind == "hq"):
				u.rally = command.point
				return true
			return sim.set_rally(u, command.point)
	return false


static func place(sim, side: int, command: Dictionary) -> bool:
	if not command.get("tiles") is Array or not command.get("kind") is String:
		return false
	var tiles: Array = command.tiles
	var kind: String = command.kind
	if not command.get("modular", false) is bool or C.tab(kind) not in [0, 1]:
		return false
	if tiles.is_empty() or tiles.size() > (sim.field.size if kind == "wall" else 1):
		return false
	var extra: int = (tiles.size() - 1) * C.COST.wall
	var modular: bool = command.get("modular", false)
	if extra > sim.players[side].cash or (modular and kind != "refinery"):
		return false
	var direction := Vector2i.ZERO
	for i in tiles.size():
		if not tiles[i] is Vector2i or not sim.field.bounds.has_point(tiles[i]):
			return false
		if i == 1:
			direction = tiles[1] - tiles[0]
			if direction.length_squared() != 1:
				return false
		if tiles[i] != tiles[0] + i * direction or not sim.can_place(side, kind, tiles[i], modular):
			return false
	if not sim.place(side, kind, tiles[0], modular):
		return false
	for cell in tiles.slice(1):
		sim.add("wall", side, cell)
	sim.players[side].cash -= extra
	return true


static func group(sim, side: int, command: Dictionary) -> bool:
	if not command.get("ids") is Array or not command.get("action") is String:
		return false
	var ids: Array = command.ids
	if not ids or ids.size() > GROUP_LIMIT:
		return false
	var valid := {}
	for id in ids:
		if not id is int:
			return false
		var u: E = sim.entities.get(id)
		if u and u.side == side and u.mobile and u.hp > 0 and not u.aboard:
			valid[id] = u
	if not valid:
		return false
	var action: String = command.action
	if command.op == "stance":
		if action not in ["stop", "guard", "scatter", "recall"]:
			return false
		for u: E in valid.values():
			if u.kind in C.PLANES:
				if u.action not in ["idle", "service"] and (action != "recall" or u.kind == "jet"):
					Flight.recall(sim, u)
			elif action != "recall":
				u.stop()
				if action == "scatter":
					var angle: float = (sim.tick + u.id * 137) * PI / 180.
					var cell: Vector2i = sim.field.near(
						u.cell() + Vector2i((Vector2.from_angle(angle) * 3).round())
					)
					if cell.x >= 0:
						sim.order(u, "move", cell)
		return true
	if action not in ["move", "advance", "suppress", "force", "escort"]:
		return false
	if not command.get("point") is Vector2i or not sim.field.bounds.has_point(command.point):
		return false
	if not command.get("target", 0) is int or not command.get("append", false) is bool:
		return false
	if not command.get("facing", Vector2i.ZERO) is Vector2i:
		return false
	var target: E = sim.entities.get(command.get("target", 0))
	if command.get("target", 0) and (not target or target.aboard or target.hp <= 0):
		return false
	if target and sim.hostile(side, target.side) and not sim.visible(side, target.cell()):
		if target.mobile or not target.seen[side]:
			return false
	sim.send_group(
		valid.keys(),
		command.point,
		action,
		target,
		command.get("append", false),
		side,
		command.get("facing", Vector2i.ZERO)
	)
	return true
