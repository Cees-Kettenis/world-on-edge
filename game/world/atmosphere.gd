extends RefCounted
## Camera-plane weather and ground tyre marks each use one bounded MultiMesh.
const C = preload("res://game/catalog.gd")
const E = preload("res://game/simulation/entity.gd")
var weather: ShaderMaterial
var tyre_paint: ShaderMaterial
var tracks: MultiMesh
var previous := {}
var cursor := 0
var last_mark := -1000.
var region: int


func setup(world, level: int, climate: int) -> void:
	region = climate
	if level == 0:
		return
	weather = ShaderMaterial.new()
	weather.shader = preload("res://game/world/weather.gdshader")
	weather.set_shader_parameter("region", region)
	var quad := QuadMesh.new()
	quad.material = weather
	var count := 600 if level == 1 else 1250
	if region == 1:
		count /= 22
	var particles := batch(world.camera, quad, count, AABB(Vector3(-1, -1, -2), Vector3(2, 2, 1)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 837 + region
	for i in count:
		particles.set_instance_transform(i, Transform3D.IDENTITY)
		particles.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))

	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	tyre_paint = ShaderMaterial.new()
	tyre_paint.shader = preload("res://game/world/tracks.gdshader")
	tyre_paint.set_shader_parameter("region", region)
	plane.material = tyre_paint
	var size: int = world.sim.field.size
	tracks = batch(
		world, plane, 768 if level == 1 else 2048, AABB(Vector3(-1, 0, -1), Vector3(size + 2, 1, size + 2))
	)
	tracks.visible_instance_count = 0


func batch(parent: Node3D, mesh: Mesh, count: int, bounds: AABB) -> MultiMesh:
	var node := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.custom_aabb = bounds
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return mm


func update(world, t: float) -> void:
	if not weather:
		return
	weather.set_shader_parameter("clock", t)
	var focus: Vector2 = world.focus
	var offset := Vector2(focus.x - focus.y, -(focus.x + focus.y)) * .013
	weather.set_shader_parameter("camera_offset", offset)
	# Short fronts break up the rain and snow, with occasional clear intervals.
	var wind := sin(t * .12 + region) * .42 + sin(t * .047 + 1.23) * .27
	weather.set_shader_parameter("intensity", clampf(.52 + wind, .05, 1.))
	tyre_paint.set_shader_parameter("clock", t)
	if tracks.visible_instance_count > 0 and t - last_mark > 10.:
		cursor = 0
		tracks.visible_instance_count = 0


func sample(world, time: float) -> void:
	if not tracks:
		return
	var current := {}
	var radius2: float = pow(world.camera.size * 1.44, 2)
	for unit: E in world.sim.entities.values():
		if (
			unit.kind not in C.VEHICLES
			or unit.pos.distance_squared_to(world.focus) > radius2
			or not world.can_see(unit)
		):
			continue
		var p := unit.pos - Vector2.from_angle(unit.heading) * .25
		var from: Vector2 = previous.get(unit.id, p)
		var delta := p - from
		var length := delta.length()
		if length < .3:
			current[unit.id] = from
			continue
		current[unit.id] = p
		if length > 1.5 or unit.pos == unit.previous:
			continue
		var centre := (p + from) * .5
		var width := .73 if C.archetype(unit.kind) == "scout" else 1.05
		var forward := Vector3(delta.x, 0., delta.y).normalized()
		var basis := Basis(Vector3.UP.cross(forward) * width, Vector3.UP, forward * (length + .02))
		tracks.set_instance_transform(cursor, Transform3D(basis, Vector3(centre.x, .016, centre.y)))
		last_mark = time
		tracks.set_instance_custom_data(cursor, Color(last_mark, unit.stride * 8., 0., 0.))
		cursor = (cursor + 1) % tracks.instance_count
		if tracks.visible_instance_count < tracks.instance_count:
			tracks.visible_instance_count += 1
	previous = current
