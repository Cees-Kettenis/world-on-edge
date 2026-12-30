extends MultiMeshInstance2D
## The 2D batch indexes the same snapshot as the 3D sprites. Only user input
## changes between ticks, so keep selection flags separate from motion data.
const Batches = preload("res://game/world/unit_batches.gd")
var paint := ShaderMaterial.new()
var snapshot: ImageTexture
var revision := -1
var flagged := PackedInt32Array()
var selection := []


func _init() -> void:
	z_index = -1
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.custom_aabb = AABB(Vector3(-220, -220, -1), Vector3(2040, 1340, 2))
	paint.shader = preload("res://game/ui/unit_marks.gdshader")
	material = paint


func sync(world, selected: Array, hovered: int) -> void:
	var units: Batches = world.troops
	if snapshot != units.state.texture:
		snapshot = units.state.texture
		revision = -1
		paint.set_shader_parameter("unit_state", snapshot)
		var palette := PackedColorArray()
		palette.resize(8)
		for side in world.sim.players.size():
			palette[side] = world.sim.tint(side)
		paint.set_shader_parameter("palette", palette)
	if multimesh.instance_count < units.count:
		multimesh.instance_count = nearest_po2(units.count)
		for i in multimesh.instance_count:
			multimesh.set_instance_transform_2d(i, Transform2D.IDENTITY)
			multimesh.set_instance_custom_data(i, Color.TRANSPARENT)
		flagged.clear()
	if revision != units.revision or selected != selection:
		revision = units.revision
		for i in flagged:
			multimesh.set_instance_custom_data(i, Color.TRANSPARENT)
		flagged.clear()
		selection.assign(selected)
		for id in selected:
			var i: int = units.slots.get(id, -1)
			if i >= 0:
				flagged.append(i)
				multimesh.set_instance_custom_data(i, Color.WHITE)
		multimesh.visible_instance_count = units.count
	visible = units.count > 0
	var projection: Transform2D = world.ground_to_screen
	paint.set_shader_parameter("projection_axes", Vector4(projection.x.x, projection.x.y, projection.y.x, projection.y.y))
	paint.set_shader_parameter("projection_origin", projection.origin)
	paint.set_shader_parameter("height_axis", world.height_axis)
	paint.set_shader_parameter("unit_time", units.timing)
	paint.set_shader_parameter("zoom", world.zoom)
	paint.set_shader_parameter("hovered", float(hovered))
