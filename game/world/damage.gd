extends RefCounted
## Cosmetic only. Damage never blocks a route or reveals an unseen kill.
const Field = preload("res://game/simulation/field.gd")
const Landscape = preload("res://game/world/landscape.gd")
var wrecks: MultiMesh
var craters: MultiMesh
var pending := []
var remains := {}
var pits := {}
var falling := []
var revision := -1
var fog_tick := -1


func setup(world) -> void:
	var level: int = world.quality.effects
	if not level:
		return
	var size: int = world.sim.field.size
	var area := AABB(Vector3(-2, -1, -2), Vector3(size + 4, 8, size + 4))
	wrecks = world.atmosphere.batch(world, world.details.model("wreck"), 64 * level, area)
	wrecks.visible_instance_count = 0
	var ground := PlaneMesh.new()
	ground.size = Vector2.ONE
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://game/world/impact.gdshader")
	ground.material = paint
	craters = world.atmosphere.batch(world, ground, 192 * level, area)
	craters.visible_instance_count = 0


func impact(at: float, point: Vector2, wreck: bool, heading: float, heavy: bool) -> void:
	if craters:
		pending.append([at, point, wreck, heading, heavy])


func collapse(view: MeshInstance3D, clock: float) -> void:
	if not craters or not view.has_meta("footprint") or not view.visible:
		view.queue_free()
		return
	for child in view.get_children():
		if child is Node3D:
			child.hide()
	falling.append([view, clock, view.position])


func update(world, now: float) -> void:
	if not craters:
		return
	for i in range(falling.size() - 1, -1, -1):
		var item: Array = falling[i]
		var view: MeshInstance3D = item[0]
		var t: float = clampf((now - item[1]) / 17., 0., 1.)
		if t >= 1. or world.sim.winner != -1 or not world.sim.visible(0, Vector2i(view.position.round().x, view.position.round().z)):
			view.queue_free()
			falling.remove_at(i)
			continue
		view.rotation.z = -.19 * t * t
		view.scale.y = 1. - .92 * t * t
		view.position = item[2] + Vector3(.08 * sin(21. * t), -.19 * t, 0.)
	var field: Field = world.sim.field
	var changed: bool = revision != field.revision or fog_tick != (world.sim.tick + 4) / 5
	revision = field.revision
	fog_tick = (world.sim.tick + 4) / 5
	for i in range(pending.size() - 1, -1, -1):
		var event: Array = pending[i]
		if now < event[0]:
			continue
		pending.remove_at(i)
		var p: Vector2 = event[1]
		var cell := Vector2i(p.round())
		if not field.is_clear(cell) or not world.sim.visible(0, cell):
			continue
		if event[2]:
			remains[cell] = Transform3D(Basis(Vector3.UP, -event[3]), Vector3(p.x, .026, p.y))
		var road := Landscape.road(field, p) or field.at(cell) == Field.BRIDGE
		var scale := (2.4 if road else 1.8) if event[4] else 1.1
		var pose := Transform3D(Basis.from_scale(Vector3(scale, 1, scale)), Vector3(p.x, .028, p.y))
		pits[cell] = [pose, Color(float(road), fposmod(p.x * 13. + p.y, TAU), 0., 0.)]
		changed = true
	if changed:
		upload(world, remains, wrecks)
		upload(world, pits, craters)


func upload(world, records: Dictionary, batch: MultiMesh) -> void:
	var count := 0
	var drop := records.size() - batch.instance_count
	for cell: Vector2i in records.keys():
		if drop > 0 or not world.sim.field.is_clear(cell):
			records.erase(cell)
			drop -= 1
			continue
		if not world.sim.visible(0, cell):
			continue
		if batch == craters:
			batch.set_instance_transform(count, records[cell][0])
			batch.set_instance_custom_data(count, records[cell][1])
		else:
			batch.set_instance_transform(count, records[cell])
		count += 1
	batch.visible_instance_count = count
