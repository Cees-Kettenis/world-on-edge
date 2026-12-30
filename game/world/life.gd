extends "res://game/world/details.gd"
## Render-only traffic. Routes are derived from terrain and never reserve a cell or use match RNG.
const Field = preload("res://game/simulation/field.gd")
const Landscape = preload("res://game/world/landscape.gd")
const PARKED := ["saloon", "van"]
var street := preload("res://game/world/street_models.gd").new()
var freight := Vector2.INF
var routes := []
var flashers := PackedVector2Array()
var apron_revision := -1
var aprons := []
var responses := []
var actors := []
var alarms := []
var dusk := 0.
var sunset := false
var time := 0.


func miniature(kind: String, variant := 0) -> Mesh:
	if kind in PARKED or kind in ["rescue", "civilian", "crew"]:
		return street.street_mesh(kind, variant)
	if meshes.has(kind):
		return meshes[kind]
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	var ink := Color("263036")
	var gold := Color("e8b650")
	var cab := Color("e6e0ce")
	var red := Color("b24c36")
	match kind:
		"engine", "freight", "tanker":
			box(Vector3(0, .27, 0), Vector3(1.05, .21, 3.43), ink)
			for z in [-1.19, -.84, .84, 1.19]:
				box(Vector3(0, .15, z), Vector3(1.14, .27, .31), Color("363435"))
			if kind == "engine":
				box(Vector3(0, .71, -.32), Vector3(.96, .72, 2.51), red)
				box(Vector3(0, .71, 1.11), Vector3(1.07, .74, 1.09), red)
				box(Vector3(0, 1.13, 1.11), Vector3(.98, .3, .98), ink)
				box(Vector3(0, 1.32, 1.11), Vector3(1.09, .11, 1.16), cab)
				box(Vector3(0, .65, 0), Vector3(1.09, .12, 3.34), gold)
				for z in [-.9, -.3, .3]:
					box(Vector3(0, 1.1, z), Vector3(.7, .11, .33), ink)
			elif kind == "freight":
				box(Vector3(0, .92, 0), Vector3(1., 1.14, 3.12), Color("597884"))
				for i in 12:
					box(Vector3(0, .91, i * .253 - 1.41), Vector3(1.06, .99, .08), Color("73939e"))
			else:
				for i in 5:
					box(
						Vector3(0, .94, 0),
						Vector3(.31, 1.1, 3.14),
						cab,
						Basis(Vector3.BACK, i * PI / 5.)
					)
				box(Vector3(0, 1.54, 0), Vector3(.35, .13, .37), ink)
		"gunboat":
			box(Vector3(0, .13, 0), Vector3(1.18, .34, 2.74), ink)
			box(Vector3(0, .35, 0), Vector3(1.12, .18, 2.65), cab)
			box(Vector3(0, .6, -.45), Vector3(.84, .42, 1.05), ink)
			box(Vector3(0, .85, -.45), Vector3(.9, .12, 1.09), gold)
			box(Vector3(0, 1.15, -.75), Vector3(.06, .64, .06), ink)
			box(Vector3(0, .58, .68), Vector3(.62, .33, .6), ink)
			box(Vector3(0, .61, 1.18), Vector3(.12, .12, .84), ink)
		"boat":
			box(Vector3(0, .13, 0), Vector3(1.21, .32, 3.16), ink)
			box(Vector3(0, .36, 0), Vector3(1.13, .16, 3.07), red)
			box(Vector3(0, .59, -.72), Vector3(1., .38, 1.06), cab)
			box(Vector3(0, .89, -.72), Vector3(.88, .23, .92), ink)
			box(Vector3(0, 1.04, -.72), Vector3(1., .10, 1.06), cab)
			box(Vector3(0, 1.36, -.72), Vector3(.05, .64, .05), ink)
			for z in [.26, 1.]:
				box(Vector3(0, .66, z), Vector3(.88, .43, .65), gold)
	surface.index()
	meshes[kind] = surface.commit()
	return meshes[kind]


func route(kind: String, a: Vector2, b: Vector2, speed: float, phase: float, loop := true):
	routes.append(
		{
			"kind": kind,
			"variant":
			routes.size() % (4 if kind == "saloon" else 3) if kind in ["saloon", "civilian"] else 0,
			"curve": null,
			"a": a,
			"b": b,
			"distance": a.distance_to(b),
			"speed": speed,
			"phase": phase,
			"loop": loop
		}
	)


# Sample by travel distance, so a car keeps its speed and follows the tangent
# even on the steep bends through Copper Basin.
func curved_lane(n: int, sign_dir: float) -> Curve2D:
	var lane := Curve2D.new()
	lane.bake_interval = .25
	for i in range(n * 4 + 1):
		var x := i * .25 if sign_dir > 0. else n - i * .25
		lane.add_point(Vector2(x, Landscape.bend(x, n) - .54 * sign_dir))
	return lane


func setup(world):
	var field: Field = world.sim.field
	var n := field.size
	if not world.quality.animation:
		return
	if field.tracks >= 0:
		for i in 8:
			route(
				"engine" if not i else ("freight" if i % 3 else "tanker"),
				Vector2(-4, field.tracks),
				Vector2(n + 4, field.tracks),
				6.2,
				n * .53 - i * 3.56
			)
	var streets := []
	match field.index:
		0:
			streets = [24.5, 74.5]
		1:
			streets = [50.]
		2:
			streets = [23.5, 49.5, 75.5]
		3:
			streets = [32, 79.5, 127]
		4:
			streets = range(20, n, 40)
		_:
			streets = range(48, n - 2, 48)
	var lanes := {}
	for line in streets:
		for j in range(0, n, 42):
			var axis := Vector2.RIGHT if field.index < 5 or (j / 42) % 2 == 0 else Vector2.DOWN
			var side := axis.orthogonal()
			var sign_dir := 1. if int(j / 42 + line) % 2 else -1.
			var start: Vector2 = (
				side * (line * side.x + line * side.y + .54 * sign_dir)
				+ axis * (0 if sign_dir > 0 else n)
			)
			route(
				"van" if (j / 42 + int(line)) % 3 == 0 else "saloon",
				start,
				start + axis * sign_dir * n,
				3.8 + .3 * sin(line),
				fposmod(j + line * 1.73, n)
			)
			if field.index == 1:
				if not lanes.has(sign_dir):
					lanes[sign_dir] = curved_lane(n, sign_dir)
				routes.back().curve = lanes[sign_dir]
				routes.back().distance = lanes[sign_dir].get_baked_length()
	# Only use long, unbroken water channels. Turn before bridges.
	for x in range(5, n - 2, 14 if field.index >= 5 else 5):
		var start := -1
		for y in n:
			if field.at(Vector2i(x, y)) == Field.WATER and y < n - 1:
				if start < 0:
					start = y
			else:
				if start >= 0 and y - start >= 15:
					route("boat", Vector2(x, start + 2), Vector2(x, y - 2), 1.42, x * .57, false)
				start = -1
	for p in field.landmarks:
		if field.landmarks[p] in ["inn", "hall", "hospital", "warehouse"]:
			var a := Vector2(p) + Vector2(-2, 3.95)
			route("civilian", a, a + Vector2(5.9, 0), .45, p.x * .52 + p.y, false)
	for home in field.starts:
		var a := Vector2(home) + Vector2(-5, 4.6)
		route("crew", a, a + Vector2(8, 0), .52, home.x * .61, false)


func alarm(pos: Vector2):
	alarms.append([pos, time])
	for r in routes:
		if r.kind not in ["crew", "civilian"] or r.has("shelter"):
			continue
		var pose := walk_pose(r, time)
		var p := Vector2(pose.x, pose.y)
		if p.distance_squared_to(pos) < 81.:
			r.origin = p
			r.shelter = r.a if pos.distance_squared_to(r.a) > pos.distance_squared_to(r.b) else r.b
			r.alarm_time = time
	if alarms.size() > 10:
		alarms.pop_front()


func dispatch(pos: Vector2):
	# Find the closest straight road. The van slows to a stop at the nearest point.
	var best := 16.
	var point := Vector2.ZERO
	var axis := Vector2.RIGHT
	for road in routes:
		if road.kind not in PARKED:
			continue
		var p := Geometry2D.get_closest_point_to_segment(pos, road.a, road.b)
		if pos.distance_to(p) < best:
			point = p
			best = pos.distance_to(p)
			axis = road.a.direction_to(road.b)
	if best < 16.:
		route("rescue", point - axis * 25., point, 5., 0., false)
		routes.back().start = time
		responses.append(routes.back())


# Walk each leg, pause and turn in place. Distance along the path drives the feet.
# People caught near a disturbance hurry to one end and wait before returning.
func walk_pose(r: Dictionary, now: float) -> Vector4:
	var walk_time: float = r.distance / r.speed
	var leg := walk_time + .85
	var t := fposmod(now + r.phase / r.speed, 2. * leg)
	var reverse := t >= leg
	if reverse:
		t -= leg
	var start: Vector2 = r.b if reverse else r.a
	var end: Vector2 = r.a if reverse else r.b
	var travel := minf(t * r.speed, r.distance)
	var p := start.move_toward(end, travel)
	var angle := start.direction_to(end).angle() + PI * smoothstep(walk_time + .17, leg - .12, t)
	var pace := smoothstep(0., .13, minf(t, walk_time - t))
	if r.has("shelter"):
		var age: float = now - r.alarm_time
		var distance: float = r.origin.distance_to(r.shelter)
		var away: Vector2 = r.origin.direction_to(r.shelter)
		if age < 10.:
			travel = minf(distance, age * 1.04)
			p = r.origin + away * travel
			angle = away.angle()
			pace = smoothstep(0., .15, distance - travel)
		else:
			# Resume the same route from the shelter, without teleporting.
			var resume: float = 0. if r.shelter == r.a else leg
			r.phase = (resume - r.alarm_time - 10.) * r.speed
			r.erase("shelter")
			return walk_pose(r, now)
	return Vector4(p.x, p.y, angle, pace)


func update(world, now: float):
	time = now
	freight = Vector2.INF
	flashers.clear()
	dusk = (
		.58
		if sunset
		else (smoothstep(.25, .92, .5 - .5 * cos(now * TAU / 480.)) if world.sim.day_cycle else 0.)
	)
	while alarms and now - alarms[0][1] > 12.:
		alarms.pop_front()
	if not world.quality.animation:
		return
	if apron_revision != world.sim.field.revision:
		for r in aprons:
			routes.erase(r)
		aprons.clear()
		apron_revision = world.sim.field.revision
		for u in world.sim.entities.values():
			if u.kind == "airfield":
				var a := Vector2(u.bounds.position) + Vector2(0, u.bounds.size.y - .22)
				route("crew", a, a + Vector2(u.bounds.size.x - 1, 0), .52, u.id * .32, false)
				aprons.append(routes.back())
	while responses and now - responses.front().start > 12.:
		routes.erase(responses.pop_front())
	var radius: float = 48. / world.zoom
	var active := 0
	for r in routes:
		var walking: bool = r.kind in ["civilian", "crew"]
		if walking and world.zoom < .72:
			continue
		var progress: float = fposmod(
			now * r.speed + r.phase, r.distance if r.loop else 2. * r.distance
		)
		var reverse: bool = progress > r.distance
		if reverse:
			progress = 2. * r.distance - progress
		if r.kind == "rescue":
			var elapsed: float = now - r.start
			if elapsed >= 12.:
				continue
			reverse = elapsed > 7.
			progress = minf(elapsed, 12. - elapsed) * r.speed
		var p: Vector2 = r.a.lerp(r.b, minf(1., progress / r.distance))
		var direction: Vector2 = r.a.direction_to(r.b) * (-1 if reverse else 1)
		var pace := 1.
		if walking:
			if p.distance_squared_to(world.focus) > (radius + r.distance) ** 2:
				continue
			var pose := walk_pose(r, now)
			p = Vector2(pose.x, pose.y)
			direction = Vector2.from_angle(pose.z)
			pace = pose.w
		elif r.curve:
			var lane: Curve2D = r.curve
			p = lane.sample_baked(progress)
			direction = lane.sample_baked(maxf(0., progress - .34)).direction_to(
				lane.sample_baked(minf(r.distance, progress + .34))
			)
		if p.distance_squared_to(world.focus) > radius * radius:
			continue
		var cell := Vector2i(p.round())
		if not world.sim.visible(0, cell):
			continue
		if r.kind != "boat" and not world.sim.field.is_clear(cell):
			continue
		if r.kind == "engine":
			freight = p
		elif r.kind == "rescue":
			flashers.append(p)
		if active == actors.size():
			var node := MeshInstance3D.new()
			node.add_child(world.decal("unit", Vector2.ONE))
			world.add_child(node)
			actors.append(node)
		var actor: MeshInstance3D = actors[active]
		active += 1
		actor.visible = true
		var mesh := miniature(r.kind, r.variant)
		if actor.mesh != mesh:
			actor.mesh = mesh
			var shade := actor.get_child(0) as MeshInstance3D
			shade.visible = (
				world.quality.shadows > 0 and (walking or r.kind in PARKED or r.kind == "rescue")
			)
			shade.scale = Vector3(.35, 1., .39) if walking else Vector3(.84, 1., 1.65)
		var height := .05 + .04 * sin(now * 2 + r.phase) if r.kind == "boat" else .0
		if world.sim.field.index < 5 and world.sim.field.at(cell) == Field.BRIDGE:
			height += .036
		actor.position = Vector3(p.x, height, p.y)
		actor.rotation = Vector3(0., atan2(direction.x, direction.y), 0.)
		if walking:
			var along := p.dot(direction)
			actor.set_instance_shader_parameter("stride", fposmod(along / .42, 1.))
			actor.set_instance_shader_parameter("pace", pace)
	for i in range(active, actors.size()):
		actors[i].visible = false
