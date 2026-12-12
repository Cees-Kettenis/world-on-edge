extends Node2D
## Effects follow the match clock, so pausing and changing speed preserve timing.
const E = preload("res://game/simulation/entity.gd")
const C = preload("res://game/catalog.gd")
const BURST = preload("res://assets/art/burst.png")
const VISIBLE := Rect2(-120, -120, 1540, 1140)
signal combat_sound(key: String, pos: Vector2, height: float, level: float)
var shots := []
var pending_impacts := {}
var trails := []
var assemblies := {}
var clock := 0.0
var sample_tick := -1
var world


func _ready() -> void:
	world = get_parent()
	z_index = -1
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
	void fragment(){
		if (TEXTURE_PIXEL_SIZE.x < .002) {
			vec2 d = fract(UV*4.)*2.-1.;
			COLOR.a *= 1.-smoothstep(.65,.98,length(d));
		}
	}"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	material = mat


func shot(source: E, target: Vector2, victim: E) -> void:
	var destroyed := victim != null and victim.hp <= 0
	var height := victim.altitude + (.35 if victim.mobile else .68) if victim else .04
	var travel_time := clampf(source.pos.distance_to(target) * .55, 1.25, 4.0)
	# Damage is instant in the simulation. Keep the model visible until the tracer hits.
	if destroyed and world.views.has(victim.id):
		pending_impacts[victim.id] = world.sim.tick + travel_time
	var start := source.pos
	var heavy := source.kind in ["jet", "armour", "post", "skyguard", "bunker"]
	var h := source.altitude + (.18 if source.kind == "jet" else (.48 if source.mobile else 1.05))
	var muzzle := start.direction_to(target) * (.56 if heavy else .25)
	if source.aboard:
		h = 1.15 + (source.id % 2) * .34
		muzzle = start.direction_to(target) * .88
	if world.sim.visible(0, source.cell()):
		combat_sound.emit("fire/" + source.kind, start, h, -1.5 if source.kind == "armour" else -4.)
	shots.append(
		{
			"tick": world.sim.tick,
			"origin": start + muzzle,
			"h": h,
			"end": target,
			"level": height,
			"heavy": heavy,
			"destroyed": destroyed,
			"seed": source.id * 3.57 + clock,
			"time": travel_time
		}
	)


func begin_assembly(u: E, view: MeshInstance3D) -> void:
	var duration := 11 if u.kind == "wall" else 18 + u.bounds.size.x * 5
	if world.sim.tick >= u.placed_tick + duration:
		return
	assemblies[u.id] = {
		"view": view,
		"duration": duration,
		"start": u.placed_tick,
		"progress": 0.,
		"bounds": u.bounds,
		"center": u.pos,
		"seed": u.id,
		"exhaust": view.get_node_or_null("Exhaust")
	}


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
			assemblies.erase(id)


func update(now: float) -> void:
	var previous := clock
	clock = now
	if assemblies:
		update_assemblies()
	while shots and clock - shots.front().tick > 32:
		shots.pop_front()
	for event in shots:
		var arrival: float = event.tick + event.time
		if previous < arrival and arrival <= clock and clock - arrival < 4.:
			var key := "impact" if event.destroyed else ("heavy" if event.heavy else "hit")
			combat_sound.emit(key, event.end, event.level, -8. if event.destroyed else -19.)
	while trails and clock - trails.front()[0] > 13:
		trails.pop_front()
	if int(clock) != sample_tick:
		sample_tick = int(clock)
		for unit: E in world.sim.entities.values():
			if not unit.mobile or not world.can_see(unit) or unit.pos == unit.previous:
				continue
			if unit.kind == "jet" and unit.altitude > 1.:
				var back := Vector2.from_angle(unit.heading)
				for side in [-1, 1]:
					trails.append(
						[clock, unit.pos - back * .7 + back.orthogonal() * side * .18, unit.altitude, true]
					)
			elif unit.kind in C.VEHICLES and (unit.id + sample_tick) % 3 == 0:
				trails.append([clock, unit.pos - Vector2.from_angle(unit.heading) * .55, 0., false])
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
	for site in assemblies.values():
		if site.view.visible and VISIBLE.has_point(world.project(site.center)):
			draw_assembly(site)
	for trail in trails:
		var age: float = (clock - trail[0]) / 13.
		var p: Vector2 = world.project(trail[1], trail[2] + age * .24)
		if not VISIBLE.has_point(p):
			continue
		if trail[3]:
			draw_circle(p, world.zoom * (1.4 + age * 4), Color(.8, .9, 1., .44 * (1. - age)), true, -1, true)
		else:
			sprite(9 + int(age * 2), p, 11 + age * 27, Color(.86, .75, .61, .33 * (1. - age)))
	for u: E in world.sim.entities.values():
		if u.drop_tick >= 0 and clock - u.drop_tick < 24 and world.can_see(u):
			draw_airdrop(u)
		if u.side < 0 or u.site or u.hp >= u.max_hp * .5 or u.kind in C.ITEMS[2] or not world.can_see(u):
			continue
		var p: Vector2 = world.project(u.pos, u.altitude + (.53 if u.mobile else 1.05))
		if not VISIBLE.has_point(p):
			continue
		var size := 15. if u.mobile else 35.
		var phase := fposmod(clock + u.id * 5.37, 28.) / 28.
		for i in 3:
			var t := fposmod(phase + i / 3., 1.)
			var drift: Vector2 = Vector2(-.58 * t + sin(u.id + t * 6) * .07, -1.45 * t) * size * world.zoom
			sprite(8 + int(t * 3), p + drift, size * (.57 + t), Color(.46, .45, .46, .72 * (1. - t)))
		if u.hp < u.max_hp * .33:
			var flicker := fposmod(clock * .58 + u.id, 4.)
			var flame := p - Vector2(0, size * .25 * world.zoom)
			sprite(12 + int(flicker), flame, size, Color(1., 1., 1., 1. - fmod(flicker, 1.)))
			sprite(12 + (int(flicker) + 1) % 4, flame, size, Color(1., 1., 1., fmod(flicker, 1.)))
	for event in shots:
		draw_shot(event)


func draw_shot(event: Dictionary) -> void:
	var age: float = clock - event.tick
	var end: Vector2 = world.project(event.end, event.level)
	var start: Vector2 = world.project(event.origin, event.h)
	if not VISIBLE.has_point(end) and not VISIBLE.has_point(start):
		return
	var weight := 1.0 if event.heavy else .6
	var zoom: float = world.zoom
	if age < 2.2:
		sprite(1, start, 41 * weight, Color(1, 1, .85, 1. - age / 2.2))
	if age < event.time:
		var progress: float = age / event.time
		var tip := start.lerp(end, progress)
		var tail := start.lerp(end, maxf(0., progress - .26))
		draw_line(tail, tip, Color(1., .42, .09, .58), 4.2 * weight * zoom, true)
		draw_line(tail, tip, Color(1., .93, .64), 1.6 * zoom, true)
		return
	var impact: float = age - event.time
	var duration := 24.0 if event.destroyed else (10. if event.heavy else 5.)
	if impact >= duration:
		return
	var t := impact / duration
	var size := 82. if event.destroyed else 36. * weight
	var centre := end + Vector2(-.29, -.66) * size * t * t * zoom
	var frame := mini(11, int(1. + t * 11.)) if event.destroyed or event.heavy else (1 if t < .44 else 9)
	var fade := 1. - t * t
	var blend := fmod(t * 11., 1.) if (event.destroyed or event.heavy) and frame < 11 else 0.
	sprite(frame, centre, size, Color(1, 1, 1, fade * (1. - blend)))
	if blend > 0.:
		sprite(frame + 1, centre, size, Color(1, 1, 1, fade * blend))
	if t < .65:
		for i in 13 if event.destroyed else 5:
			var direction := Vector2.from_angle(i * 2.39996 + event.seed)
			var speed: float = .56 + fposmod(event.seed + i * .31, .7)
			var offset := direction * Vector2(1., .58) * t * speed
			offset.y += t * t * 2.1 - t
			var pos := end + offset * size * zoom
			draw_line(pos, pos - direction * size * .07 * zoom, Color(1, .69, .25, 1. - t), 1.55 * zoom, true)
