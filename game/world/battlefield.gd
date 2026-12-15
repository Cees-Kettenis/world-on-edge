extends Node3D
const C = preload("res://game/catalog.gd")
const E = preload("res://game/simulation/entity.gd")
const Match = preload("res://game/simulation/match.gd")
const Field = preload("res://game/simulation/field.gd")
const Art = preload("res://game/world/art.gd")
const Landscape = preload("res://game/world/landscape.gd")
const GROUND = preload("res://game/world/ground.gdshader")
var quality := {"effects": 1, "shadows": 1, "vegetation": 1, "animation": 1}
var art := Art.new()
var life := preload("res://game/world/life.gd").new()
var atmosphere := preload("res://game/world/atmosphere.gd").new()
var works := preload("res://game/world/works.gd").new()
var details := preload("res://game/world/details.gd").new()
var rubble := []
var wind_materials := {}
var earth_material := ShaderMaterial.new()
var steam_material := ShaderMaterial.new()
var sim: Match
var camera := Camera3D.new()
var focus: Vector2
var zoom := .82
var target_zoom := .82
var anchor := Vector2.ZERO
var views := {}
var on_screen: Array[E] = []
var detail := 1
var unit_circle := PackedVector2Array()

var fog: ImageTexture
var explored: ImageTexture
var last_tick := -1
var rng := RandomNumberGenerator.new()
var batches := {}
var ground_cover := {}
var covered_cells := {}
var effects := preload("res://game/world/effects.gd").new()
var ground_noise := NoiseTexture2D.new()
var pads := {}
var lanes: Node3D
var roads_revision := -1
var shortcuts := {}


func setup(match_state: Match) -> void:
	sim = match_state
	for key in ["effects", "shadows", "vegetation", "animation"]:
		quality[key] = clampi(quality.get(key, 1), 0, 2)
	rng.seed = sim.field.index + 300
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	for i in 96:
		unit_circle.append(Vector2.from_angle(TAU * i / 96.))
	camera.current = true
	camera.far = 300
	focus = Vector2(sim.players[0].home)
	orient()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("17242b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cedffe")
	env.ambient_light_energy = .58
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, -47, 0)
	sun.light_color = Color("ffe6ca")
	sun.light_energy = 1.29
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.ssao_enabled = false
	env.ssao_radius = .76
	env.ssao_intensity = 2.2
	sun.shadow_enabled = quality.shadows == 2
	sun.directional_shadow_max_distance = 160
	sun.shadow_bias = .045
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	steam_material.shader = preload("res://game/world/steam.gdshader")
	steam_material.set_shader_parameter("vapor", ground_noise)
	make_map()
	life.setup(self)
	atmosphere.setup(self, quality.effects, C.MAPS[sim.field.index].region)
	add_child(effects)
	sim.hit.connect(effects.shot)
	sync(1)


func orient() -> void:
	camera.size = 32.0 / zoom
	# Keep border cells in reach without letting the camera drift past the playable land.
	var inset := Vector2.ONE * camera.size * .24
	focus = focus.clamp(inset, Vector2.ONE * (sim.field.size - 1) - inset)
	var center := Vector3(focus.x, 0, focus.y) + Vector3(1, 0, -1).normalized() * (camera.size * 132 / 900)
	camera.position = center + Vector3(60, 59.41, 60)
	camera.look_at(center)


func project(p: Vector2, height := 0.0) -> Vector2:
	return camera.unproject_position(Vector3(p.x, height, p.y))


func ground_ring(origin: Vector2, radius: float) -> PackedVector2Array:
	# The orthographic camera projects the whole ground plane with the same two axes.
	var centre := project(origin)
	var x := project(origin + Vector2.RIGHT * radius) - centre
	var y := project(origin + Vector2.DOWN * radius) - centre
	return Transform2D(x, y, centre) * unit_circle


func ground(p: Vector2) -> Vector2:
	var origin := camera.project_ray_origin(p)
	var ray := camera.project_ray_normal(p)
	var at := origin - ray * (origin.y / ray.y)
	return Vector2(at.x, at.z)


func pan(amount: Vector2) -> void:
	focus += ground(amount) - ground(Vector2.ZERO)
	focus = focus.clamp(Vector2.ZERO, Vector2.ONE * (sim.field.size - 1))
	orient()


func scroll(factor: float, mouse: Vector2) -> void:
	target_zoom = clampf(target_zoom * factor, .50, 2.25)
	anchor = mouse


func update_camera(delta: float) -> void:
	if absf(target_zoom - zoom) < .0001:
		return
	var p := ground(anchor)
	zoom = lerpf(zoom, target_zoom, 1 - exp(-delta * 16))
	orient()
	focus = (focus + p - ground(anchor)).clamp(Vector2.ZERO, Vector2.ONE * (sim.field.size - 1))
	orient()


func uses_western_art(side: int) -> bool:
	if side < 0:
		return false
	if sim.players.size() > 2:
		return C.NATIONS[sim.players[side].nation][1] != "Eastern Pact"
	# Mirror matches still need two distinct sets of silhouettes.
	var west: bool = C.NATIONS[sim.players[0].nation][1] != "Eastern Pact"
	if sim.players[0].nation == 6:
		west = C.NATIONS[sim.players[1].nation][1] != "NATO"
	return west if side == 0 else not west


func model(u: E) -> Mesh:
	return art.get_model(
		u.kind,
		sim.seats[u.side].color if u.side >= 0 else 2,
		cos(u.heading) + sin(u.heading) < 0,
		uses_western_art(u.side)
	)


func bridge_part(kind: String) -> Mesh:
	var mesh := BoxMesh.new()
	var rail := kind == "rail"
	mesh.size = Vector3(1.0, .27, .14) if rail else Vector3(1., .07, 1.)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://game/world/bridge.gdshader")
	mat.set_shader_parameter("railing", rail)
	mat.set_shader_parameter("mid", (sim.field.size - 1) * .5)
	mesh.material = mat
	return mesh


func decorate(kind: String, p: Vector2, size: Vector3, variation := 0.0) -> void:
	if (
		kind in ["grass", "rock", "ridge", "pine", "snowpine", "fence"]
		and sim.field.at(Vector2i(p.round())) == Field.LAND
		and Landscape.road(sim.field, p)
	):
		return
	if quality.vegetation == 0 and kind in ["grass", "scrub"] and size.y < .49:
		return
	var key := "%s:%d:%d" % [kind, floori(p.x / 25), floori(p.y / 25)]
	if not batches.has(key):
		batches[key] = []
	var mirrored := Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(1, 0, 0))
	var basis := mirrored if variation > 3.14 else Basis.IDENTITY
	batches[key].append(
		Transform3D(basis.scaled_local(size), Vector3(p.x, .2 if kind == "rail" else .0, p.y))
	)


func make_map() -> void:
	var index: int = C.MAPS[sim.field.index].region
	var size := sim.field.size
	var mat := earth_material
	mat.shader = GROUND
	mat.set_shader_parameter("clouds", [0., .64, 1.][quality.shadows])
	var noise := FastNoiseLite.new()
	noise.frequency = .12
	var tex := ground_noise
	tex.noise = noise
	tex.seamless = true
	var data := sim.field.terrain.duplicate()
	for i in data.size():
		data[i] *= 85
	mat.set_shader_parameter("noise_map", tex)
	mat.set_shader_parameter("grit", preload("res://assets/art/snow.png"))
	mat.set_shader_parameter(
		"terrain",
		ImageTexture.create_from_image(Image.create_from_data(size, size, false, Image.FORMAT_R8, data))
	)
	mat.set_shader_parameter("earth", Color.hex((C.MAPS[sim.field.index].earth << 8) | 255))
	mat.set_shader_parameter("region", index)
	mat.set_shader_parameter("regional", sim.field.index >= 5)
	mat.set_shader_parameter("rail_line", float(sim.field.tracks))
	mat.set_shader_parameter("districts", Landscape.populate(self, sim.field, index))
	shortcuts = sim.field.crossings.duplicate(true)
	make_plane(mat, size + 172, -.025)
	fog = ImageTexture.create_from_image(
		Image.create_from_data(size, size, false, Image.FORMAT_R8, sim.vision[0])
	)
	explored = ImageTexture.create_from_image(
		Image.create_from_data(size, size, false, Image.FORMAT_R8, sim.known[0])
	)
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
uniform sampler2D fog : filter_linear, repeat_disable;
uniform sampler2D explored : filter_linear, repeat_disable;
void fragment(){
	ALBEDO=vec3(.005,.014,.022);
	ALPHA=1.-mix(mix(.216,.624,texture(explored,UV).r*255.),1.,texture(fog,UV).r*255.);
}"""
	var mist := ShaderMaterial.new()
	mist.shader = sh
	mist.set_shader_parameter("fog", fog)
	mist.set_shader_parameter("explored", explored)
	make_plane(mist, size, .025)
	for x in range(-5, size + 5):
		for y in range(-5, size + 5):
			var pos := Vector2(x, y)
			var cell := Vector2i(x, y)
			match sim.field.at(cell):
				Field.RIDGE:
					if not sim.field.bounds.has_point(cell) and rng.randf() > .035:
						continue
					decorate(
						"ridge" if index != 2 else "rock",
						pos,
						Vector3(1.92, rng.randf_range(.72, 2.64), 1.9),
						rng.randf() * 6
					)
					if index != 1 and rng.randf() > .57:
						decorate(
							"snowpine" if index == 2 else "pine",
							pos + Vector2(rng.randf() - .5, rng.randf() - .5),
							Vector3.ONE * rng.randf_range(.8, 1.8)
						)
				Field.BRIDGE:
					if sim.field.index >= 5:
						continue  # Road and rail causeways are continuous on regional maps.
					decorate("plank", pos, Vector3.ONE)
					if (
						sim.field.at(cell + Vector2i.UP) == Field.WATER
						or sim.field.at(cell + Vector2i.DOWN) == Field.WATER
					):
						decorate("rail", pos, Vector3.ONE)
				Field.LAND:
					var edge := minf(minf(x, size - 1 - x), minf(y, size - 1 - y))
					if edge < 4 and rng.randf() < .22:
						decorate(
							["pine", "ridge", "snowpine"][index], pos, Vector3.ONE * rng.randf_range(.6, 1.75)
						)
					elif rng.randf() < .058:
						decorate(
							"grass",
							pos + Vector2(rng.randf(), rng.randf()),
							Vector3.ONE * rng.randf_range(.17, .55),
							rng.randf() * 6
						)
					if edge < 6 and index != 1 and rng.randf() < .54:
						decorate(
							"pine" if index == 0 else "snowpine",
							pos,
							Vector3.ONE * rng.randf_range(.44, 1.31),
							rng.randf() * 6
						)
					if (
						sim.field.index == 0
						and x in [42, 57]
						and y % 4 == 0
						and abs(y - 50) > 7
						and abs(abs(y - 50) - 25) > 6
					):
						decorate("crate", pos, Vector3.ONE * 1.42)
	# Non-blocking ground cover and broken stone around the edges of clearings.
	for i in roundi(.0095 * size * size):
		var center := Vector2(rng.randf_range(1, size - 1), rng.randf_range(1, size - 1))
		for j in 10:
			var at := center + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(.06, 2.7)
			if sim.field.at(Vector2i(at.round())) == Field.LAND:
				var stone := j % 5 == 0
				var radius := rng.randf_range(.06, .34)
				decorate(
					("rock" if index == 2 else "ridge") if stone else "grass",
					at,
					(
						Vector3(radius, .38 * radius, radius)
						if stone
						else Vector3.ONE * rng.randf_range(.18, .58)
					),
					rng.randf() * TAU
				)
	flush_batches()


func flush_batches() -> void:
	for key: String in batches:
		var batch := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var kind := key.get_slice(":", 0)
		if kind in ["rail", "plank"]:
			mm.mesh = bridge_part(kind)
		elif kind in life.PARKED:
			mm.mesh = life.miniature(kind)
		elif kind in ["bench", "planter"]:
			mm.mesh = details.model(kind)
		else:
			mm.mesh = art.get_model(kind)
		if (
			quality.animation
			and kind in ["grass", "oak", "birch", "pine", "snowpine", "scrub"]
			and not wind_materials.has(kind)
		):
			var leaves := mm.mesh.surface_get_material(0) as ShaderMaterial
			leaves.set_shader_parameter("wind", .065 if kind in ["grass", "scrub"] else .024)
			wind_materials[kind] = leaves
		if kind in ["grass", "scrub", "rock", "ridge", "boulders"]:
			batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mm.instance_count = batches[key].size()
		for i in mm.instance_count:
			var pose: Transform3D = batches[key][i]
			mm.set_instance_transform(i, pose)
			var cell := Vector2i(roundi(pose.origin.x), roundi(pose.origin.z))
			if sim.field.at(cell) == Field.LAND:
				if not ground_cover.has(cell):
					ground_cover[cell] = []
				ground_cover[cell].append([mm, i, pose])
		batch.multimesh = mm
		add_child(batch)
	batches.clear()


func make_plane(mat: Material, size: float, height: float) -> void:
	var ground_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * size
	ground_mesh.mesh = plane
	ground_mesh.material_override = mat
	var mid := (sim.field.size - 1) * .5
	ground_mesh.position = Vector3(mid, height, mid)
	ground_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground_mesh)


func decal(key: String, size: Vector2) -> MeshInstance3D:
	if not pads.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://game/world/footing.gdshader")
		mat.set_shader_parameter("structure", key == "base")
		mat.set_shader_parameter("road", key == "road")
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE
		plane.material = mat
		pads[key] = plane
	var node := MeshInstance3D.new()
	node.mesh = pads[key]
	node.scale = Vector3(size.x, 1, size.y)
	node.position.y = .013
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


# Retain the batched scenery and only move instances under changed footprints.
func clear_foundations() -> void:
	var occupied := {}
	for u: E in sim.entities.values():
		if u.mobile or u.deposit:
			continue
		for x in range(u.bounds.position.x, u.bounds.end.x):
			for y in range(u.bounds.position.y, u.bounds.end.y):
				var cell := Vector2i(x, y)
				if not ground_cover.has(cell):
					continue
				occupied[cell] = true
				if covered_cells.has(cell):
					continue
				for prop in ground_cover[cell]:
					var pose: Transform3D = prop[2]
					pose.origin.y = -8.
					prop[0].set_instance_transform(prop[1], pose)
	for cell in covered_cells:
		if not occupied.has(cell):
			for prop in ground_cover[cell]:
				prop[0].set_instance_transform(prop[1], prop[2])
	covered_cells = occupied
	for site: MeshInstance3D in rubble.duplicate():
		if rebuilt(site.get_meta("footprint")):
			rubble.erase(site)
			site.queue_free()


func connect_yards() -> void:
	if lanes:
		lanes.queue_free()
	lanes = Node3D.new()
	add_child(lanes)
	var yards := []
	for u: E in sim.entities.values():
		if u.side != 0 or u.mobile or u.site or u.garrison or u.kind in C.DEFENCES:
			continue
		var nearest: E
		for other: E in yards:
			if not nearest or other.pos.distance_to(u.pos) < nearest.pos.distance_to(u.pos):
				nearest = other
		yards.append(u)
		if not nearest or nearest.pos.distance_to(u.pos) > 10:
			continue
		var bend := Vector2(u.pos.x, nearest.pos.y)
		for endpoint: Vector2 in [u.pos, nearest.pos]:
			if endpoint.distance_to(bend) < .5:
				continue
			var lane := decal("road", Vector2(1.19, endpoint.distance_to(bend) + .5))
			var middle := (bend + endpoint) * .5
			lane.position = Vector3(middle.x, .001, middle.y)
			if endpoint.x != bend.x:
				lane.rotation.y = PI * .5
			lanes.add_child(lane)


func exhaust(node: Node3D, u: E) -> void:
	var puff := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.72, 2.35)
	quad.material = steam_material
	puff.mesh = quad
	puff.set_instance_shader_parameter("phase", float(u.id) * .731)
	puff.rotation.y = PI * .25
	var outlet: Vector2 = {
		"power": Vector2(-.07, 1.74), "factory": Vector2(-.48, 2.17), "refinery": Vector2(-.62, 2.82)
	}[C.archetype(u.kind)]
	if uses_western_art(u.side):
		outlet = {
			"power": Vector2(-.04, 1.84), "factory": Vector2(-.66, 2.37), "refinery": Vector2(.13, 2.86)
		}[C.archetype(u.kind)]
	puff.position = Vector3(1, 0, -1).normalized() * (outlet.x - .46) + Vector3.UP * (outlet.y + 1.12)
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puff.name = "Exhaust"
	node.add_child(puff)


func create_view(u: E) -> Node3D:
	var node := MeshInstance3D.new()
	if u.deposit:
		var deposit := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = art.get_model("gold" if u.kind == "rich" else "copper")
		mm.instance_count = 26
		for i in mm.instance_count:
			var p := Vector2.from_angle(i * 2.4) * sqrt(float(i) / 26) * 1.67
			mm.set_instance_transform(
				i,
				Transform3D(
					Basis.IDENTITY.scaled_local(Vector3.ONE * (1.13 - p.length() * .38)), Vector3(p.x, 0, p.y)
				)
			)
		deposit.multimesh = mm
		node.add_child(deposit)
	else:
		node.mesh = model(u)
	if u.mobile or u.deposit:
		var span: float = 3.64 if u.deposit else art.UNITS[C.archetype(u.kind)][4] * 1.14
		var shade := decal("unit", Vector2.ONE * span)
		if u.kind in C.FLYERS:
			shade.name = "Shadow"
			shade.top_level = true
		shade.visible = quality.shadows > 0 or u.kind in C.FLYERS
		node.add_child(shade)
	else:
		node.set_meta("footprint", u.bounds)
		node.add_child(decal("base", Vector2(u.bounds.size) * 1.36))
		if u.kind == "airfield":
			var strip := MeshInstance3D.new()
			var plane := PlaneMesh.new()
			plane.size = Vector2(u.bounds.size) - Vector2.ONE * .06
			strip.mesh = plane
			var paint := ShaderMaterial.new()
			paint.shader = preload("res://game/world/airfield.gdshader")
			paint.set_shader_parameter("pad_size", plane.size)
			paint.set_shader_parameter("bay_offset", C.BAY_OFFSET)
			paint.set_shader_parameter("runway_end", C.RUNWAY_END)
			strip.material_override = paint
			strip.position.y = .04
			strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(strip)
		if quality.effects and C.archetype(u.kind) in ["power", "factory", "refinery"]:
			exhaust(node, u)
		if quality.animation and C.archetype(u.kind) in ["power", "refinery", "factory"]:
			works.install(node, u.bounds.size)
		if u.placed_tick >= 0:
			effects.begin_assembly(u, node)
	add_child(node)
	node.set_meta("owner", u.side)

	views[u.id] = node
	return node


# Cubic interpolation keeps velocity continuous at simulation ticks. Limit the
# tangent to this step so a stop or a sharp change of heading cannot overshoot.
func motion(u: E, alpha: float) -> Vector2:
	if not u.mobile or u.pos == u.previous:
		return u.pos
	var step := u.pos - u.previous
	var tangent := (step + u.last_step).limit_length(step.length() * 2.) * .5
	if tangent.dot(step) <= 0.:
		tangent = Vector2.ZERO
	return u.previous + step * alpha + (tangent - step) * (alpha * (1. - alpha) * (1. - alpha))


func update_crossings() -> void:
	for depot in shortcuts.keys():
		if sim.field.crossings.has(depot):
			continue
		for cell: Vector2i in shortcuts[depot]:
			decorate("plank", cell, Vector3.ONE)
			if (
				sim.field.at(cell + Vector2i.UP) == Field.WATER
				or sim.field.at(cell + Vector2i.DOWN) == Field.WATER
			):
				decorate("rail", cell, Vector3.ONE)
		shortcuts.erase(depot)
		flush_batches()


func rebuilt(footprint: Rect2i) -> bool:
	for u: E in sim.entities.values():
		if not u.mobile and not u.deposit and footprint.intersects(u.bounds):
			return true
	return false


func leave_rubble(view: Node3D) -> void:
	if not view.has_meta("footprint") or not view.visible:
		return
	var footprint: Rect2i = view.get_meta("footprint")
	if rebuilt(footprint):
		return
	var site := MeshInstance3D.new()
	site.set_meta("footprint", footprint)
	var span := Vector2(footprint.size)
	site.mesh = details.model("rubble")
	site.position = view.position
	site.scale = Vector3(span.x, minf(3., span.y), span.y)
	site.add_child(decal("unit", Vector2.ONE * 1.6))
	add_child(site)
	rubble.append(site)
	if rubble.size() > [10, 25, 45][quality.effects]:
		rubble.pop_front().queue_free()


func sync(alpha: float) -> void:
	detail = 0 if zoom < .72 else (2 if zoom >= 1.35 else 1)
	on_screen.clear()
	var time := (sim.tick + alpha) / Match.HZ
	earth_material.set_shader_parameter("clock", time)
	steam_material.set_shader_parameter("clock", time)
	life.update(self, time)
	atmosphere.update(self, time)
	for leaves: ShaderMaterial in wind_materials.values():
		leaves.set_shader_parameter("clock", time)
	var stepped := last_tick != sim.tick
	if roads_revision != sim.field.revision:
		roads_revision = sim.field.revision
		update_crossings()
		clear_foundations()
		connect_yards()
	for id in effects.pending_impacts.keys():
		if sim.tick + alpha >= effects.pending_impacts[id] or sim.winner != -1:
			effects.pending_impacts.erase(id)
			if not views.has(id):
				continue
			leave_rubble(views[id])
			views[id].queue_free()
			views.erase(id)
	if last_tick != sim.tick:
		for id in views.keys():
			if not sim.entities.has(id) and not effects.pending_impacts.has(id):
				views[id].queue_free()
				views.erase(id)
		if (sim.tick + 4) / 5 != (last_tick + 4) / 5 or last_tick < 0:
			var n := sim.field.size
			fog.update(Image.create_from_data(n, n, false, Image.FORMAT_R8, sim.vision[0]))
			explored.update(Image.create_from_data(n, n, false, Image.FORMAT_R8, sim.known[0]))
		last_tick = sim.tick
	for u: E in sim.entities.values():
		var offset := u.pos - focus
		var nearby := (
			absf(offset.x - offset.y) < 54. / zoom + 6.
			and absf(offset.x + offset.y) < 41. / zoom + 10. + 2. * u.altitude
		)
		var show_unit := nearby and can_see(u)
		if not show_unit and not views.has(u.id):
			continue
		var view: Node3D = views[u.id] if views.has(u.id) else create_view(u)
		if view.visible != show_unit:
			view.visible = show_unit
		if not show_unit:
			continue
		on_screen.append(u)
		if not u.mobile and view.get_meta("owner") != u.side:
			views[u.id].mesh = model(u)
			view.set_meta("owner", u.side)
		if not u.mobile and not u.deposit and sim.visible(0, u.cell()):
			var stage := 2 if u.hp <= u.max_hp * .33 else (1 if u.hp <= u.max_hp * .66 else 0)
			if view.get_meta("damage", 0) != stage:
				view.set_instance_shader_parameter("damage", stage * .5)
				view.set_meta("damage", stage)
		var p := motion(u, alpha)
		var height := lerpf(u.previous_altitude, u.altitude, alpha)
		view.position = Vector3(p.x, height, p.y)
		if not u.mobile and view.has_meta("drive"):
			works.turn(view, sim.tick - u.placed_tick if u.placed_tick >= 0 else 99., time + u.id, zoom)
		if u.kind in ["skywatch", "thermal", "exchange"]:
			var grid := sim.players[u.side]
			var active := u.kind == "thermal" or grid.demand <= grid.supply
			view.set_instance_shader_parameter(
				"activity", fposmod((sim.tick + alpha) * .014, 1.) if active else -1.
			)
		if u.drop_tick >= 0:
			view.position.y += maxf(0., 1. - (sim.tick + alpha - u.drop_tick) / 24.) * 4.
		if u.mobile:
			if not detail and not stepped and u.previous == u.pos and u.altitude == 0.:
				continue
			var heading := lerp_angle(u.previous_heading, u.heading, alpha)
			if u.kind in C.FLYERS:
				var shade := view.get_node("Shadow") as Node3D
				shade.global_position = Vector3(p.x - height * .19, .012, p.y + height * .13)
			if u.kind in C.PLANES:
				var parked := lerpf(1.52 / art.UNITS[C.archetype(u.kind)][4], 1., smoothstep(.0, 2.4, height))
				view.scale = Vector3(parked, 1, parked)
				view.get_node("Shadow").scale = Vector3.ONE * art.UNITS[C.archetype(u.kind)][4] * parked
				var pitch := clampf((u.altitude - u.previous_altitude) * 1.5, -.24, .24)
				var bank := lerpf(u.previous_bank, u.bank, alpha)
				view.rotation = Vector3(pitch, -PI * .5 - heading, -bank)
			else:
				# Each painted tank frame includes the turret. Follow travel while
				# moving and the interpolated aim when engaging from a standstill.
				if (
					u.previous == u.pos
					and C.archetype(u.kind) == "armour"
					and (u.target != 0 or sim.tick - u.fired <= 42)
				):
					heading = lerp_angle(u.last_aim, u.aim, alpha)
				var facing := posmod(roundi(heading * 4 / PI) + 1, 8)
				var step := -1
				if C.is_infantry(u.kind) and u.previous.distance_squared_to(u.pos) > .0001:
					step = floori((u.stride - p.distance_to(u.pos) + u.id * .13) * 6.0) % 6
				if detail and quality.animation > 0:
					if step >= 0:
						# Transfer weight between planted feet, in phase with the stride clip.
						var phase := (u.stride - p.distance_to(u.pos) + u.id * .13) * TAU
						view.position.y += .022 * (1. - cos(phase * 2.))
						var lean := .025 * sin(phase)
						view.position += Vector3(-sin(heading), 0., cos(heading)) * lean
					elif u.kind in C.VEHICLES and u.pos != u.previous:
						view.position.y += .018 * (.5 + .5 * sin((u.stride - p.distance_to(u.pos)) * 6.4))
					elif C.is_infantry(u.kind):
						view.position.y += .007 * (.5 + .5 * sin((sim.tick + alpha) * .165 + u.id))
					if sim.tick - u.last_hit < 4 and C.is_infantry(u.kind):
						var recoil := .055 * sin(clampf((sim.tick + alpha - u.last_hit) / 4., 0., 1.) * PI)
						view.position -= Vector3(cos(heading), 0., sin(heading)) * recoil
				var pose := facing * 10 + step
				if view.get_meta("pose", -20) != pose:
					views[u.id].mesh = art.moving(
						u.kind, sim.seats[u.side].color, facing, step, uses_western_art(u.side)
					)
					view.set_meta("pose", pose)
					view.transform.basis = (
						Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(1, 0, 0))
						if facing in [3, 4, 5]
						else Basis.IDENTITY
					)
				if detail and C.is_infantry(u.kind) and quality.animation:
					var phase := time * (2.55 + u.id % 5 * .17) + u.id * 1.73
					var crouch := 1. - smoothstep(8., 37., float(sim.tick - u.last_hit)) if step < 0 else 0.
					var shift := .041 * sin(phase * .44) if step < 0 else .034 * cos(u.stride * TAU)
					var basis := (
						Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(1, 0, 0))
						if facing in [3, 4, 5]
						else Basis.IDENTITY
					)
					view.transform.basis = basis.rotated(Vector3(1, 0, 1).normalized(), shift).scaled(
						Vector3(1, 1. - .24 * crouch + .015 * sin(phase), 1)
					)
					if sim.tick - u.fired < 5:
						var kick := (
							Vector2.from_angle(u.heading) * .076 * sin((sim.tick + alpha - u.fired) * PI / 5.)
						)
						view.position -= Vector3(kick.x, 0, kick.y)
		if u.deposit:
			view.scale = Vector3.ONE * (.4 if not u.cargo else 1.0)
	if stepped:
		atmosphere.sample(self, time)
	effects.update(sim.tick + alpha)


func can_see(u: E) -> bool:
	return not u.aboard and (u.side == 0 or sim.visible(0, u.cell()) or (not u.mobile and u.seen[0]))
