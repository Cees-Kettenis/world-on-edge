extends Node
## Only mix movement inside the visible field. A platoon shares one engine per
## vehicle type, and the closest walker of each type sets the footstep cadence.
const C = preload("res://game/catalog.gd")
const E = preload("res://game/simulation/entity.gd")
var engines: Dictionary[String, AudioStreamPlayer] = {}
var last_tick := -1
var last_steps := {}
var levels := {}


func silence() -> void:
	for player in engines.values():
		player.stop()
	levels.clear()
	last_steps.clear()
	last_tick = -1


func update(world, area: Rect2, selected: Array, mixer, delta: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if last_tick != world.sim.tick:
		last_tick = world.sim.tick
		sample(world, area, selected, mixer)
	var gain: float = (
		mixer.volumes.Effects * (.54 if mixer.radio.playing else 1.) / sqrt(maxi(1, levels.size()))
	)
	for kind in engines:
		var player := engines[kind]
		var target: float = levels.get(kind, 0.) * gain
		player.volume_linear = move_toward(player.volume_linear, target, delta * 1.8)
		if target > 0 and not player.playing:
			player.play()
		elif player.volume_linear <= .0001 and player.playing:
			player.stop()


func sample(world, area: Rect2, selected: Array, mixer) -> void:
	levels.clear()
	var walkers := {}
	var scores := {}
	for u: E in world.sim.entities.values():
		if not u.mobile or u.previous == u.pos or u.aboard or not world.can_see(u):
			continue
		if u.kind in C.VEHICLES and u.ground_speed == 0:
			continue
		var point: Vector2 = world.project(u.pos, u.altitude)
		if not area.has_point(point):
			continue
		var distance := (point - area.get_center()).length() / area.size.length() * 2.
		var level := (1. - .62 * distance) * clampf(world.zoom, .5, 1.3)
		if u.id in selected:
			level *= 1.45
		if level <= scores.get(u.kind, 0.):
			continue
		scores[u.kind] = level
		if u.kind in C.ITEMS[2]:
			walkers[u.kind] = u
			continue
		if not engines.has(u.kind):
			var player := AudioStreamPlayer.new()
			player.stream = mixer.clip("motion/" + u.kind)
			player.volume_db = -80
			add_child(player)
			engines[u.kind] = player
		var speed := u.flight_speed if u.kind in C.PLANES else u.ground_speed
		if u.kind == "drone":
			speed = u.speed
		engines[u.kind].pitch_scale = .78 + .24 * clampf(speed / u.speed, 0., 1.)
		levels[u.kind] = level * .33
	for kind in walkers:
		var u: E = walkers[kind]
		var step := floori((u.stride + u.id * .13) * 2.)
		var prior: Vector2i = last_steps.get(kind, Vector2i(-1, -1))
		if step == prior.x or last_tick - prior.y < 3:
			continue
		last_steps[kind] = Vector2i(step, last_tick)
		var gain: float = scores[kind] * .55 / sqrt(walkers.size())
		mixer.sound("motion/%s_%d" % [kind, step % 2], linear_to_db(gain))
