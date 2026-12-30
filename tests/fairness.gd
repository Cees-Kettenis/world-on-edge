extends SceneTree
## Run with -- --full to compare complete North Pass mirrors.
const Balance = preload("res://game/simulation/balance.gd")
const Match = Balance.Match
const Encounter = preload("res://game/simulation/encounter.gd")
var failures := 0


func check(ok: bool, context: String) -> void:
	if not ok:
		push_error(context)
		failures += 1


func exchange(reverse: bool, extra: bool) -> void:
	var sim := Encounter.blank(reverse)
	# Opponents straddle both boundaries of a target grid cell.
	for i in 2:
		var side := 1 - i if reverse else i
		var point := Vector2i(47, 47) if side == 0 else Vector2i(49, 49)
		sim.add("infantry", side, point).hp = 1
		if extra and side == 0:
			sim.add("infantry", side, point + Vector2i.LEFT)
	sim.step()
	check(sim.players[0].kills == 1 and sim.players[1].kills == 1, "One credit per elimination")
	check(sim.winner == (0 if extra else 2), "Both sides can return fire on a lethal tick")


func ranger_recovery(reverse: bool) -> void:
	var sim := Encounter.blank(reverse)
	var ranger: Match.E
	for i in 2:
		if i == int(reverse):
			ranger = sim.add("ranger", 0, Vector2i(47, 47))
		else:
			sim.add("infantry", 1, Vector2i(49, 49)).hp = 1
	sim.step()
	check(ranger.last_hit == sim.tick and ranger.hp == ranger.max_hp, "Recover after return fire")


func evacuation() -> void:
	# Deliberately register the opposing shooter before the shelter.
	var sim := Encounter.blank(false)
	var visitor := sim.add("infantry", 1, Vector2i(53, 50))
	var inn := sim.add("inn", -1, Vector2i(49, 50))
	var occupant := sim.add("warden", 0, Vector2i(48, 50))
	occupant.action = "garrison"
	Match.Settlements.enter(sim, occupant, inn)
	inn.hp = inn.max_hp * Match.C.EVACUATE_AT + 1
	var expected := visitor.hp - Match.Nations.damage(occupant, visitor)
	sim.step()
	check(occupant.aboard == 0 and inn.side == -1, "Garrison evacuated")
	check(is_equal_approx(visitor.hp, expected), "Evacuation changed a committed shot")


func sortie() -> void:
	var sim := Encounter.blank(false)
	var jet := sim.add("jet", 0, Vector2i(42, 50))
	var nearby := sim.add("infantry", 1, Vector2i(44, 50))
	var target := sim.add("infantry", 1, Vector2i(50, 50))
	sim.update_vision()
	sim.order(jet, "attack", target.cell(), target.id)
	sim.fire(jet, sim.entities.values())
	check(jet.rounds == 3 and nearby.hp == nearby.max_hp, "Jet spent rounds before reaching the target")
	jet.pos = Vector2(45, 50)
	sim.fire(jet, sim.entities.values())
	check(jet.rounds == 2 and target.hp < target.max_hp, "Jet ignored its explicit target")


func play(swap: bool, reverse: bool, ticks: int) -> Array:
	var game := Balance.new({"map": 2, "player": 0, "enemy": 0, "level": 1, "swap": swap}, false)
	if reverse:
		game.sim.bots.reverse()
	game.advance(ticks)
	var m := game.sim
	var state := [m.tick, m.winner if m.winner not in [0, 1] else m.spawn_order.find(m.winner)]
	for side in m.spawn_order:
		state.append([m.players[side].cash, game.stats(side)])
	for u: Match.E in m.entities.values():
		state.append(
			[
				u.id,
				u.kind,
				m.spawn_order.find(u.side),
				u.pos,
				u.hp,
				u.action,
				u.target,
				u.cargo,
				u.cooldown,
				u.passengers
			]
		)
	if ticks == Balance.LIMIT:
		print("swap=", swap, " reverse=", reverse, " ", game.result(), " at ", Balance.clock(m.tick))
		check(m.winner >= 0, "Mirror match must finish")
	return state


func dense_targets() -> void:
	var sim := Encounter.blank(false)
	var units := []
	for i in 120:
		var cell := Vector2i(42 + i % 12, 43 + i / 12)
		units.append(sim.add("infantry", 1, cell))
	var shooter := sim.add("armour", 0, Vector2i(48, 48))
	var grid := Match.TargetGrid.new(sim.field.size, sim.seats)
	grid.rebuild(sim.entities.values())
	for pos in [Vector2(47.99, 48), Vector2(48, 48), Vector2(51, 50.999), Vector2(54, 48)]:
		shooter.pos = pos
		var close := grid.enemies(shooter, 6.5)
		var index := -1
		for target in units:
			if target.pos.distance_to(pos) <= 6.5:
				var next := close.find(target)
				check(next > index, "Keep in-range enemies in registration order at grid boundaries")
				index = next
		check(grid.enemies(shooter, 9.).size() == units.size(), "Long-range weapons use the full list")
	# Neither firing nor advancing is allowed during reload with a target in range.
	shooter.action = "advance"
	shooter.cooldown = 3
	sim.update_vision()
	check(sim.fire(shooter, units) and shooter.cooldown == 3, "Hold position while reloading")


func benchmark() -> void:
	var game := Match.new(2, 0, 3, -1)
	for side in 2:
		for i in 100:
			var p := game.players[side].home + Vector2i(i % 10, i / 10) - Vector2i(5, 5)
			game.add("infantry", side, game.field.near(p))
	for i in 20:
		game.step()
	var start := Time.get_ticks_usec()
	for i in 1500:
		game.step()
	print("200 idle infantry, %.3f ms per simulation tick" % ((Time.get_ticks_usec() - start) / 1500000.0))


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	evacuation()
	sortie()
	dense_targets()
	for reverse in [false, true]:
		exchange(reverse, false)
		exchange(reverse, true)
		ranger_recovery(reverse)
	var ticks := Balance.LIMIT if "--full" in args else 10 * Match.HZ
	var baseline := play(false, false, ticks)
	for swap in [false, true]:
		if swap:
			check(baseline == play(true, false, ticks), "Exchanging team labels changed the match")
		check(baseline == play(swap, true, ticks), "Reversing controller registration changed the match")
	if "--benchmark" in args:
		benchmark()
	print("Combat, controller order and starting positions. Failures ", failures)
	quit(1 if failures else 0)
