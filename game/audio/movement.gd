extends Node
## Only mix movement inside the visible field. A platoon shares one engine per
## vehicle type. At close zoom, one nearby walker sets the footstep cadence.
const C = preload("res://game/catalog.gd")
const E = preload("res://game/simulation/entity.gd")
var engines: Dictionary[String, AudioStreamPlayer] = {}
var last_tick := -1
var last_step_tick := -10
var last_walker := 0
var last_stride := -1
var levels := {}


func silence() -> void:
	for player in engines.values():
		player.stop()
	levels.clear()
	last_step_tick = -10
	last_walker = 0
	last_stride = -1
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
	var walker: E
	var walker_level := 0.
	var close_up := smoothstep(.90, 1.85, world.zoom)
	var scores := {}
	# Spatialise one representative loop per source type, irrespective of base size.
	if world.life.freight != Vector2.INF:
		machine("freight", world.project(world.life.freight), area, mixer, .19)
	var sources: Array = world.on_screen if world.last_tick == world.sim.tick else world.sim.entities.values()
	for u: E in sources:
		if not u.mobile:
			if u.kind in ["power", "refinery", "factory", "thermal"] and world.sim.visible(0, u.cell()):
				machine("works", world.project(u.pos), area, mixer, .042 + .11 * close_up)
			continue
		if u.previous == u.pos or u.aboard or not world.can_see(u):
			continue
		if u.vehicle and u.ground_speed == 0:
			continue
		if u.infantry and close_up == 0:
			continue
		var point: Vector2 = world.project(u.pos, u.altitude)
		if not area.has_point(point):
			continue
		var distance := (point - area.get_center()).length() / area.size.length() * 2.
		var level := (1. - .62 * distance) * clampf(world.zoom, .5, 1.3)
		if u.id in selected:
			level *= 1.45
		if u.infantry:
			if close_up > 0 and level > walker_level:
				walker = u
				walker_level = level
			continue
		if level <= scores.get(u.kind, 0.):
			continue
		scores[u.kind] = level
		if not engines.has(u.kind):
			var player := AudioStreamPlayer.new()
			player.stream = mixer.clip("motion/" + u.kind)
			player.volume_db = -80
			add_child(player)
			engines[u.kind] = player
		var speed := u.flight_speed if u.kind in C.PLANES else u.ground_speed
		if u.kind == "drone":
			speed = u.speed
		engines[u.kind].bus = mixer.field_bus(point, area)
		engines[u.kind].pitch_scale = .78 + .24 * clampf(speed / u.speed, 0., 1.)
		levels[u.kind] = level * .33
	if not walker or last_tick - last_step_tick < 6:
		return
	var stride := floori(walker.stride * 1.4)
	if walker.id == last_walker and stride == last_stride:
		return
	last_walker = walker.id
	last_stride = stride
	last_step_tick = last_tick
	var gain := walker_level * close_up * .09
	mixer.spatial(
		"motion/%s_%d" % [walker.kind, stride % 4], world.project(walker.pos, 0.), area, linear_to_db(gain)
	)


func machine(key: String, point: Vector2, area: Rect2, mixer, gain: float):
	if not area.has_point(point):
		return
	var level := gain * maxf(0., 1. - point.distance_to(area.get_center()) * 2. / area.size.length())
	if level <= levels.get(key, 0.):
		return
	if not engines.has(key):
		var player := AudioStreamPlayer.new()
		player.stream = mixer.clip(key)
		player.volume_db = -80.
		add_child(player)
		engines[key] = player
	engines[key].bus = mixer.field_bus(point, area)
	levels[key] = level
