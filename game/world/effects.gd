extends Node2D
## Effects follow the match clock, so pausing and changing speed preserve timing.
const E = preload("res://game/simulation/entity.gd")
const C = preload("res://game/catalog.gd")
const BURST = preload("res://assets/art/burst.png")
const VISIBLE := Rect2(-120, -120, 1540, 1140)
signal combat_sound(key: String, pos: Vector2, height: float, level: float)


class Tracer:
	var tick: int
	var origin: Vector2
	var h: float
	var end: Vector2
	var level: float
	var heavy: bool
	var destroyed: bool
	var seed: float
	var time: float
	var duration: float


var scars := []
var shots: Array[Tracer] = []
var pending_impacts := {}
var arrivals: Array[Tracer] = []
var particles := preload("res://game/world/instance_table.gd").new(3)
var particle_revision := -1
var smoke := MultiMesh.new()
var debris := MultiMesh.new()
var dust: Array[MultiMesh] = []
var emissions := []
var particle := QuadMesh.new()
var impacts := MultiMesh.new()
var assemblies := {}
var clock := 0.0
var sample_tick := -1
var world


func _ready() -> void:
	world = get_parent()
	z_index = -1
	particle.size = Vector2.ONE
	prepare_batch(impacts, 18)
	prepare_batch(smoke, 5)
	prepare_batch(debris, 11)
	particles.reserve(1)
	particles.upload()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://game/world/effects.gdshader")
	mat.set_shader_parameter("events", particles.texture)
	mat.set_shader_parameter("sparks", world.quality.effects > 0)
	material = mat


# Each effect has a fixed number of quads. The shader uses UV.x to identify
# the part and INSTANCE_ID to find its event, even while the camera is moving.
func prepare_batch(batch: MultiMesh, parts: int) -> void:
	var vertices := PackedVector2Array()
	var labels := PackedVector2Array()
	var indices := PackedInt32Array()
	for part in parts:
		var offset := vertices.size()
		for corner in [Vector2(-.5, -.5), Vector2(.5, -.5), Vector2(.5, .5), Vector2(-.5, .5)]:
			vertices.append(corner)
			labels.append(Vector2(part, 0))
		for index in [0, 1, 2, 0, 2, 3]:
			indices.append(offset + int(index))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = labels
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	batch.mesh = mesh
	batch.transform_format = MultiMesh.TRANSFORM_2D
	batch.use_custom_data = true
	batch.custom_aabb = AABB(Vector3(-220, -220, -1), Vector3(2040, 1340, 2))


func size_batch(batch: MultiMesh, count: int, tag: float) -> void:
	if batch.instance_count < count:
		batch.instance_count = nearest_po2(count)
		for i in batch.instance_count:
			batch.set_instance_transform_2d(i, Transform2D.IDENTITY)
			batch.set_instance_custom_data(i, Color(0, 0, 0, tag))
	batch.visible_instance_count = count


func upload_particles() -> void:
	particle_revision = world.troops.revision
	particles.reserve(shots.size() + world.effect_sources.size() + scars.size())
	var live := 0
	for event in shots:
		if clock >= event.tick + event.time + event.duration:
			continue
		shots[live] = event
		var i := live * 3
		particles.data[i] = Vector4(event.origin.x, event.origin.y, event.h, event.tick)
		particles.data[i + 1] = Vector4(event.end.x, event.end.y, event.level, event.time)
		particles.data[i + 2] = Vector4(event.seed, event.duration, float(event.heavy), float(event.destroyed))
		live += 1
	shots.resize(live)
	size_batch(impacts, live, -2.)
	var mat := material as ShaderMaterial
	mat.set_shader_parameter("smoke_first", live)
	var burning := 0
	for u: E in world.effect_sources:
		if (u.side < 0 or u.site or u.hp >= u.max_hp * .5 or u.infantry
				or not world.sim.visible(0, u.cell()) or u.aboard):
			continue
		var i := (live + burning) * 3
		var height := u.altitude + (.53 if u.mobile else 1.05)
		particles.data[i] = Vector4(u.pos.x, u.pos.y, height, u.id)
		particles.data[i + 1] = Vector4(15. if u.mobile else 35., float(u.hp < u.max_hp * .33), 0, 0)
		burning += 1
	size_batch(smoke, burning, -3.)
	mat.set_shader_parameter("debris_first", live + burning)
	var marks := 0
	for scar in scars:
		var p: Vector2 = scar[1]
		if world.sim.visible(0, Vector2i(p.round())):
			particles.data[(live + burning + marks) * 3] = Vector4(p.x, p.y, scar[0], scar[2])
			marks += 1
	size_batch(debris, marks, -4.)
	if live + burning + marks > 0:
		particles.upload()


func shot(source: E, target: Vector2, victim: E) -> void:
	if not world.sim.visible(0, source.cell()) and not world.sim.visible(0, Vector2i(target.round())):
		return
	var destroyed := victim != null and victim.hp <= 0
	var height := victim.altitude + (.35 if victim.mobile else .68) if victim else .04
	var travel_time := clampf(source.pos.distance_to(target) * .55, 1.25, 4.0)
	# Damage is instant in the simulation. Keep the model visible until the tracer hits.
	if destroyed:
		if world.views.has(victim.id) or world.troops.hold(victim, world.sim.tick + travel_time):
			pending_impacts[victim.id] = world.sim.tick + travel_time
	var start := source.pos
	var heavy := C.archetype(source.kind) in ["jet", "armour", "post", "skyguard", "bunker"]
	if world.quality.effects and world.sim.visible(0, Vector2i(target.round())) and (heavy or destroyed):
		if destroyed or source.id % 4 == 0:
			if not victim or victim.altitude < .5:
				world.damage.impact(world.sim.tick + travel_time, target, destroyed and victim.vehicle,
					victim.heading if victim else 0., heavy)
			scars.append([world.sim.tick + travel_time, target, 1. if destroyed else .57])
			if scars.size() > 48:
				scars.pop_front()
		if world.life.alarms.is_empty() or world.life.time - world.life.alarms.back()[1] > 4.:
			world.life.alarm(target)
			if world.sim.field.index != 1:
				world.life.dispatch(target)
	var h := source.altitude + (.18 if source.kind == "jet" else (.48 if source.mobile else 1.05))
	var muzzle := start.direction_to(target) * (.56 if heavy else .25)
	if source.aboard:
		h = 1.15 + (source.id % 2) * .34
		muzzle = start.direction_to(target) * .88
	if world.sim.visible(0, source.cell()):
		combat_sound.emit(
			"fire/" + source.kind, start, h, -1.5 if C.archetype(source.kind) == "armour" else -4.
		)
	var event := Tracer.new()
	event.tick = world.sim.tick
	event.origin = start + muzzle
	event.h = h
	event.end = target
	event.level = height
	event.heavy = heavy
	event.destroyed = destroyed
	event.seed = source.id * 3.57 + clock
	event.time = travel_time
	event.duration = 24. if destroyed else (10. if heavy else 5.)
	shots.append(event)
	arrivals.append(event)
	particle_revision = -1


func begin_assembly(u: E, view: MeshInstance3D) -> void:
	var duration := 11 if u.kind == "wall" else 18 + u.bounds.size.x * 5
	if world.sim.tick >= u.placed_tick + duration:
		return
	# Workers are visual children of the site, never selectable game units.
	var crew := []
	if world.quality.animation and u.bounds.size != Vector2i.ONE:
		for i in world.quality.animation:
			var worker := MeshInstance3D.new()
			worker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			worker.scale = Vector3.ONE * .74
			view.add_child(worker)
			crew.append(worker)
	assemblies[u.id] = {
		"crew": crew,
		"side": u.side,
		"view": view,
		"duration": duration,
		"start": u.placed_tick,
		"progress": 0.,
		"bounds": u.bounds,
		"center": u.pos,
		"seed": u.id,
		"exhaust": view.get_node_or_null("Exhaust")
	}


func move_workers(site: Dictionary) -> void:
	var half := Vector2(site.bounds.size) * .5
	for index in site.crew.size():
		var worker: MeshInstance3D = site.crew[index]
		var t := smoothstep(.01 + index * .06, .93, site.progress)
		var stride := t * 1.55 * (half.x if index == 0 else half.y)
		var axis := (
			Vector2(stride - .82 * half.x, half.y + .21)
			if index == 0
			else Vector2(half.x + .21, .82 * half.y - stride)
		)
		worker.position = Vector3(axis.x, .04 + .024 * sin(stride * TAU * 2.), axis.y)
		var frame := floori(stride * 6.) % 6
		if worker.get_meta("frame", -1) != frame:
			worker.mesh = world.art.moving(
				"engineer", world.sim.seats[site.side].color, 1, frame, world.uses_western_art(site.side)
			)
			worker.set_meta("frame", frame)


func update_assemblies() -> void:
	for id in assemblies.keys():
		var site: Dictionary = assemblies[id]
		if not world.sim.entities.has(id):
			assemblies.erase(id)
			continue
		var p := clampf((clock - site.start) / site.duration, 0., 1.)
		site.progress = p
		site.view.set_instance_shader_parameter("assembly", smoothstep(.0, .94, p))
		if site.exhaust:
			site.exhaust.visible = p > .9
		if p >= 1.:
			for worker in site.crew:
				worker.queue_free()
			assemblies.erase(id)
		elif site.view.visible and site.crew:
			move_workers(site)


# Keep each tick's dust together, oldest first. A plume lives for 13 ticks,
# so 14 reusable batches cover the full trail even at fractional frame times.
func emit_dust(points: PackedVector3Array) -> void:
	if not points:
		return
	var cloud: MultiMesh
	if dust.size() < 14:
		cloud = MultiMesh.new()
		cloud.mesh = particle
		cloud.transform_format = MultiMesh.TRANSFORM_2D
		cloud.use_custom_data = true
		cloud.custom_aabb = AABB(Vector3(-120, -120, -1), Vector3(1840, 1140, 2))
	else:
		cloud = dust.pop_front()
		emissions.pop_front()
	if cloud.instance_count < points.size():
		cloud.instance_count = nearest_po2(points.size())
		for i in cloud.instance_count:
			cloud.set_instance_transform_2d(i, Transform2D.IDENTITY)
	for i in points.size():
		var p := points[i]
		cloud.set_instance_custom_data(i, Color(p.x, p.y, clock, p.z))
	cloud.visible_instance_count = points.size()
	dust.append(cloud)
	emissions.append(clock)


func update(now: float) -> void:
	var previous := clock
	clock = now
	if assemblies:
		update_assemblies()
	while scars and clock - scars[0][0] > 480.:
		scars.pop_front()
	# Only pending audio cues require a sub-tick CPU check. The GPU controls
	# the entire visual lifetime, including the tracer crossing its target.
	var waiting := 0
	for event in arrivals:
		var arrival := event.tick + event.time
		if clock < arrival:
			arrivals[waiting] = event
			waiting += 1
		elif previous < arrival and clock - arrival < 4.:
			var key := "impact" if event.destroyed else ("heavy" if event.heavy else "hit")
			combat_sound.emit(key, event.end, event.level, -8. if event.destroyed else -19.)
	arrivals.resize(waiting)
	if particle_revision != world.troops.revision:
		upload_particles()
	if world.quality.effects and int(clock) != sample_tick:
		sample_tick = int(clock)
		var points := PackedVector3Array()
		for unit: E in world.on_screen:
			if not (unit.vehicle or unit.kind == "jet") or unit.pos == unit.previous:
				continue
			if unit.kind == "jet" and unit.altitude > 1.:
				var back := Vector2.from_angle(unit.heading)
				for side in [-1, 1]:
					var p: Vector2 = unit.pos - back * .7 + back.orthogonal() * side * .18
					points.append(Vector3(p.x, p.y, 3. + unit.altitude))
			elif unit.vehicle and (unit.id + sample_tick) % 3 == 0:
				var p := unit.pos - Vector2.from_angle(unit.heading) * .55
				points.append(Vector3(p.x, p.y, 2.))
		emit_dust(points)
	queue_redraw()


func sprite(frame: int, point: Vector2, span: float, colour := Color.WHITE) -> void:
	var size := BURST.get_size() * .25
	var source := Rect2(Vector2(frame % 4, frame / 4) * size, size)
	var extent: Vector2 = Vector2.ONE * span * world.zoom
	draw_texture_rect_region(BURST, Rect2(point - extent * .5, extent), source, colour)


# Temporary braces rise along the two visible edges of the actual footprint.
func draw_assembly(site: Dictionary) -> void:
	var p: float = site.progress
	var bounds: Rect2i = site.bounds
	var front := Vector2(bounds.end) - Vector2.ONE * .5
	var rise := smoothstep(0., .27, p) * (1. - smoothstep(.69, 1., p))
	var height: float = minf(2.4, site.view.mesh.get_aabb().size.y) * rise
	var zoom: float = world.zoom
	var lift := Vector2.UP * height * 23. * zoom
	var beam := Color("343638")
	var paint := Color("ffbf58")
	var single := bounds.size == Vector2i.ONE
	for axis in [Vector2.LEFT, Vector2.UP]:
		var span := bounds.size.x if axis == Vector2.LEFT else bounds.size.y
		for i in span:
			var a: Vector2 = world.project(front + axis * i, .06)
			var b: Vector2 = world.project(front + axis * (i + 1), .06)
			if rise > .03:
				draw_line(a, a + lift, beam, 2.6 * zoom, true)
				draw_line(b, b + lift, beam, 2.6 * zoom, true)
				draw_line(a + lift, b + lift, beam, 3. * zoom, true)
				draw_line(a + lift, b + lift, paint, 1.35 * zoom, true)
				draw_line(a, b + lift, beam, 1.25 * zoom, true)
				draw_line(a + lift, b, beam, 1.25 * zoom, true)
			var dust := fposmod(p * 1.5 + float(site.seed + i) * .39, 1.)
			sprite(
				9,
				a.lerp(b, .5) - Vector2(0, dust * 13 * zoom),
				15. + dust * 22.,
				Color(.88, .78, .63, (1. - dust) * .65 * (1. - p))
			)
		if p > .85 or p < .1 or single:
			continue
		var weld: Vector2 = world.project(front + axis * span * fposmod(p * 1.8, 1.), .08) + lift
		draw_circle(weld, 2. * zoom, Color(1., .97, .82), true, -1, true)
		for i in 6:
			var age := fposmod(clock * .17 + i * .29, 1.)
			var dir := Vector2(sin(i * 3.97 + site.seed) * 8., age * 22. - 3.)
			var spark := weld + dir * age * zoom
			draw_line(spark, spark + dir * .13 * zoom, Color(1., .69, .18, 1. - age), 1.5, true)


func draw_airdrop(u: E) -> void:
	var t := clampf((clock - u.drop_tick) / 24., 0., 1.)
	var p: Vector2 = world.project(u.pos, (1. - t) * 4. + .44)
	var zoom: float = world.zoom
	var top := p + Vector2(3. * sin(t * PI * 2 + u.id), -31.) * zoom
	var tint := Color("87c9ff") if u.side == 0 else Color("ff916e")
	tint.a = 1. - smoothstep(.82, 1., t)
	for i in 5:
		var tip := top + Vector2(8. * (i - 2), 4. if i in [0, 4] else 0.) * zoom
		draw_line(tip, p, Color(.08, .10, .12, tint.a), 1., true)
		if i < 4:
			var a := PI + i * PI * .25
			var canopy := PackedVector2Array([top + Vector2.DOWN * 4. * zoom])
			for j in 6:
				canopy.append(top + Vector2.from_angle(a + j * PI / 20.) * Vector2(17., 12.) * zoom)
			draw_colored_polygon(canopy, tint if i % 2 else Color(1., .95, .82, tint.a))


func _draw() -> void:
	var projection: Transform2D = world.ground_to_screen
	var mat := material as ShaderMaterial
	mat.set_shader_parameter("clock", clock)
	mat.set_shader_parameter("zoom", world.zoom)
	mat.set_shader_parameter("projection_axes", Vector4(projection.x.x, projection.x.y, projection.y.x, projection.y.y))
	mat.set_shader_parameter("projection_origin", projection.origin)
	mat.set_shader_parameter("height_axis", world.height_axis)
	environment()
	for site in assemblies.values():
		if site.view.visible and VISIBLE.has_point(world.project(site.center)):
			draw_assembly(site)
	if emissions and clock - emissions.back() <= 13.:
		for i in dust.size():
			if clock - emissions[i] <= 13.:
				draw_multimesh(dust[i], BURST)
	var animated: bool = world.quality.animation > 0
	for u: E in world.effect_sources:
		if animated and not u.mobile:
			activity(u)
		if u.drop_tick >= 0 and clock - u.drop_tick < 24 and world.can_see(u):
			draw_airdrop(u)
	if smoke.visible_instance_count > 0:
		draw_multimesh(smoke, BURST)
	if impacts.visible_instance_count > 0:
		draw_multimesh(impacts, BURST)


func light_pool(p: Vector2, span: float, color: Color):
	for i in 5:
		draw_circle(p, span * (1. - i * .18), Color(color, color.a * (.042 + i * .035)))
	draw_circle(p, maxf(1., span * .066), color)


func activity(u: E):
	if u.mobile or u.deposit or u.aboard or not world.sim.visible(0, u.cell()):
		return
	var zoom: float = world.zoom
	var p: Vector2 = world.project(u.pos)
	if not VISIBLE.has_point(p):
		return
	var t := clock * .05
	var dark: float = world.life.dusk
	if dark > .04 and u.kind not in ["wall", "post"]:
		var glow := Color(1., .74, .38, dark * .94)
		for direction in [Vector2.RIGHT, Vector2.DOWN]:
			var entrance: Vector2 = world.project(u.pos + direction * u.bounds.size.x * .44, .14)
			light_pool(entrance, 17. * zoom, glow)
	if u.side < 0 or zoom < .69:
		return
	if u.kind in ["radar", "skywatch", "relay"]:
		var centre: Vector2 = world.project(u.pos, 1.6)
		var reach := Vector2(cos(t * 2.4), sin(t * 2.4) * .55) * zoom * 12.
		draw_line(centre, centre + reach, Color(.55, .93, 1., .48), 1.65, true)
		light_pool(centre + reach, 4. * zoom, Color("9ff6fd"))
	if u.kind in ["power", "reserve", "airfield", "factory", "barracks"]:
		var lit := .35 + .65 * pow(maxf(0., cos(t * 3. + u.id)), 4.)
		var beacon: Vector2 = world.project(u.pos, 1.88 if u.kind == "power" else 1.32)
		light_pool(beacon, 6. * zoom, Color(1., .24, .08, lit))
	if u.kind == "airfield" and zoom > .94:
		for i in 5:
			var edge := u.pos + Vector2((float(i) / 4. - .5) * (u.bounds.size.x - .66), u.bounds.size.y * .38)
			light_pool(world.project(edge, .14), 4. * zoom, Color(1., .87, .62, .48 + dark * .39))
	if clock - u.exit_tick < 34. and u.kind in ["factory", "barracks"]:
		var fraction := sin(PI * (clock - u.exit_tick) / 34.)
		var door: Vector2 = world.project(u.pos + Vector2.DOWN * (u.bounds.size.y * .48), .2)
		var edge := Vector2(11, 5) * zoom * fraction
		draw_line(door - edge, door + edge, Color(.99, .76, .36, .74), 2.4 * zoom, true)
		light_pool(door, 13 * zoom * fraction, Color(1., .72, .36, .55))


func environment():
	var dark: float = world.life.dusk
	if dark > .01:
		draw_rect(Rect2(0, 0, 1600, 900), Color(.05, .105, .24, dark * .4))
		if world.life.sunset:
			draw_rect(Rect2(0, 0, 1600, 900), Color(.98, .44, .17, .096))
	if not world.quality.effects:
		return
	var zoom: float = world.zoom
	for location in world.life.flashers:
		light_pool(
			world.project(location, .62),
			7. * zoom,
			Color("f4362a") if int(clock / 4.) % 2 else Color("55bafa")
		)
	for item in world.damage.falling:
		var age: float = (clock - item[1]) / 17.
		var p: Vector2 = world.project(Vector2(item[2].x, item[2].z))
		if VISIBLE.has_point(p):
			for i in 4:
				var drift := Vector2((i - 1.5) * 23., -age * (48. + i * 9.))
				sprite(12 + (int(age * 9.) + i) % 4, p + drift * zoom, 68., Color(1., .8, .57, 1. - age))
				sprite(9, p + (drift + Vector2.UP * 27.) * zoom, 69. + age * 77., Color(.38, .34, .29, .72))
	if debris.visible_instance_count > 0:
		draw_multimesh(debris, BURST)
	# A small flock lifts from a nearby impact and glides apart.
	for alarm in world.life.alarms:
		var age: float = world.life.time - alarm[1]
		if age < 0. or age > 5.:
			continue
		for j in 4:
			var origin: Vector2 = alarm[0] + Vector2.from_angle(float(j) * .43 + alarm[1]) * (2. + age * 3.)
			var p: Vector2 = world.project(origin, .55 + age * 1.63)
			if not VISIBLE.has_point(p):
				continue
			var flap := Vector2(3.6, cos(age * 16. + j) * 2.) * zoom
			var ink := Color(.08, .115, .14, 1. - smoothstep(3.6, 5., age))
			draw_line(p, p + flap, ink, 1.2, true)
			draw_line(p, p + flap * Vector2(-1, 1), ink, 1.2, true)
