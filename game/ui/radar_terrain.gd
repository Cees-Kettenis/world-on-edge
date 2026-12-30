extends SubViewport
## Shade one pixel per map cell using the battlefield's existing visibility textures.
const World = preload("res://game/world/battlefield.gd")
const Field = preload("res://game/simulation/field.gd")
var terrain: ImageTexture
var revision := -1


func setup(world: World, bridge: Color) -> void:
	var field := world.sim.field
	size = Vector2i.ONE * field.size
	disable_3d = true
	gui_disable_input = true
	render_target_update_mode = UPDATE_DISABLED
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://game/ui/radar_terrain.gdshader")
	paint.set_shader_parameter("live", world.fog)
	paint.set_shader_parameter("explored", world.explored)
	var earth := Color.hex((World.C.MAPS[field.index].earth << 8) | 255)
	paint.set_shader_parameter("palette", PackedColorArray([earth, Color("3e4243"), Color("154567"), bridge]))
	var chart := TextureRect.new()
	chart.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	chart.material = paint
	terrain = ImageTexture.create_from_image(_tiles(field))
	chart.texture = terrain
	add_child(chart)


func _tiles(field: Field) -> Image:
	revision = field.revision
	return Image.create_from_data(field.size, field.size, false, Image.FORMAT_R8, field.terrain)


func refresh(field: Field) -> void:
	# Building or demolishing a bridge changes the terrain underneath the fog.
	if field.revision != revision:
		terrain.update(_tiles(field))
	render_target_update_mode = UPDATE_ONCE
