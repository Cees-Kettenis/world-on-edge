extends RefCounted
## Ground sprites, contact shadows and markers read one snapshot per simulation tick.
## Only fog-visible units enter it. Camera motion and animation need no readback.
const E = preload("res://game/simulation/entity.gd")
const Art = preload("res://game/world/art.gd")
const C = preload("res://game/catalog.gd")
const STRIDE := 5
const Table = preload("res://game/world/instance_table.gd")


class Batch:
	var instances := MultiMesh.new()
	var paint: ShaderMaterial
	var span: float
	var parked_span := 0.
	var members: Array[E] = []
	var held := {}
	var first := -1

	func _init(parent: Node3D, mesh: Mesh, mat: ShaderMaterial, size: float, bounds: AABB) -> void:
		paint = mat
		span = size
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.mesh = mesh
		# Positions come from the vertex shader, so the origin alone is not a valid AABB.
		instances.custom_aabb = bounds
		var node := MultiMeshInstance3D.new()
		node.multimesh = instances
		node.material_override = paint
		if span == 0.:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)

	func draw(start: int, count: int) -> void:
		if count > instances.instance_count:
			instances.instance_count = maxi(8, nearest_po2(count))
			for i in instances.instance_count:
				instances.set_instance_transform(i, Transform3D.IDENTITY)
		if instances.visible_instance_count != count:
			instances.visible_instance_count = count
		if first != start:
			first = start
			paint.set_shader_parameter("first_unit", start)


var state := Table.new(STRIDE)
var slots: Dictionary[int, int] = {}
var groups := {}
var batches: Array[Batch] = []
var shadows: Batch
var card := ArrayMesh.new()
var bounds: AABB
var aircraft: Array[Batch] = []
var air_shadows: Batch
var carriers: Array[E] = []
var count := 0
var revision := 0
var timing := Vector3.ZERO


func setup(world) -> void:
	var size: int = world.sim.field.size
	state.reserve(1)
	state.upload()
	bounds = AABB(Vector3(-5, -2, -5), Vector3(size + 10, 12, size + 10))
	# Two columns and three rows encode the silhouette and its ground apron.
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([
		Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3(1, 1, 0), Vector3(0, 2, 0), Vector3(1, 2, 0)
	])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 2, 1, 3, 2, 3, 4, 4, 3, 5])
	card.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if world.quality.shadows:
		shadows = shadow_batch(world, false)


func shadow_batch(world, flying: bool) -> Batch:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://game/world/troop_shadow.gdshader")
	paint.set_shader_parameter("unit_state", state.texture)
	paint.set_shader_parameter("flying", flying)
	return Batch.new(world, world.pad("unit"), paint, 0., bounds)


func submit(world, u: E) -> void:
	if not groups.has(u.kind):
		groups[u.kind] = {}
	var sides: Dictionary = groups[u.kind]
	var batch: Batch = sides.get(u.side)
	if not batch:
		var art: Art = world.art
		var color: int = world.sim.seats[u.side].color
		var western: bool = world.uses_western_art(u.side)
		var span: float = art.UNITS[C.archetype(u.kind)][4] * 1.14
		var paint: ShaderMaterial
		if u.flyer:
			var mesh := art.get_model(u.kind, color, false, western)
			paint = ShaderMaterial.new()
			paint.shader = preload("res://game/world/aircraft.gdshader")
			paint.set_shader_parameter("team", art.TEAM[color])
			paint.set_shader_parameter("atlas", art.sheet(u.kind, western))
			batch = Batch.new(world, mesh, paint, span, bounds)
			batch.parked_span = art.UNITS[u.kind][4]
			aircraft.append(batch)
			if not air_shadows:
				air_shadows = shadow_batch(world, true)
		else:
			paint = art.troop_material(u.kind, color, western)
			batch = Batch.new(world, card, paint, -span if u.infantry else span, bounds)
			batches.append(batch)
		paint.set_shader_parameter("unit_state", state.texture)
		sides[u.side] = batch
	batch.members.append(u)


# Save only the casualties. A subsequent tick can reuse every slot in the texture.
func hold(u: E, until: float) -> bool:
	if not slots.has(u.id) or u.kind == "carrier":
		return false
	var batch: Batch = groups[u.kind][u.side]
	var offset := slots[u.id] * STRIDE
	var pose := state.data.slice(offset, offset + STRIDE)
	pose[4] = Vector4(timing.x, timing.y, until, 1.)
	batch.held[u.id] = pose
	return true


func write_batches(list: Array[Batch], tick: int, pending: Dictionary) -> void:
	var data := state.data
	for batch in list:
		var start := count
		var span := batch.span
		var parked := batch.parked_span
		for u in batch.members:
			slots[u.id] = count
			u.write_pose(data, count * STRIDE, tick, span, parked)
			count += 1
		batch.members.clear()
		for id in batch.held.keys():
			if not pending.has(id):
				batch.held.erase(id)
				continue
			var pose: PackedVector4Array = batch.held[id]
			for i in STRIDE:
				data[count * STRIDE + i] = pose[i]
			count += 1
		batch.draw(start, count - start)


func upload(tick: int, pending: Dictionary) -> void:
	revision += 1
	slots.clear()
	count = 0
	var capacity := carriers.size() + pending.size()
	for batch in batches:
		capacity += batch.members.size()
	for batch in aircraft:
		capacity += batch.members.size()
	state.reserve(capacity)
	write_batches(batches, tick, pending)
	if shadows:
		shadows.draw(0, count)
	if air_shadows:
		var ground := count
		write_batches(aircraft, tick, pending)
		air_shadows.draw(ground, count - ground)
	# Amphibious carriers change between a boat and a card. Share HUD projection.
	for u in carriers:
		slots[u.id] = count
		u.write_pose(state.data, count * STRIDE, tick, 0., 0.)
		count += 1
	carriers.clear()
	state.upload()


func advance(tick: int, alpha: float, animated: bool) -> void:
	timing = Vector3(alpha, tick + alpha, float(animated))
	for batch in batches:
		if batch.instances.visible_instance_count:
			batch.paint.set_shader_parameter("unit_time", timing)
	if shadows:
		shadows.paint.set_shader_parameter("unit_time", timing)
	if air_shadows:
		for batch in aircraft:
			batch.paint.set_shader_parameter("unit_time", timing)
		air_shadows.paint.set_shader_parameter("unit_time", timing)
