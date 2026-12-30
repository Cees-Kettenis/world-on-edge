extends RefCounted
## Fixed-width, full-precision records for vertex shaders. A texture keeps the
## same binding across growth and can be shared by spatial and canvas batches.
const PER_ROW := 128
var texture := ImageTexture.new()
var data := PackedVector4Array()
var stride: int
var rows := 0


func _init(columns: int) -> void:
	stride = columns


func reserve(count: int) -> void:
	if data.is_empty() or count * stride > data.size():
		data.resize(maxi(PER_ROW, nearest_po2(count)) * stride)


func upload() -> void:
	var width := PER_ROW * stride
	var height := data.size() / width
	var image := Image.create_from_data(width, height, false, Image.FORMAT_RGBAF, data.to_byte_array())
	if height != rows:
		texture.set_image(image)
		rows = height
	else:
		texture.update(image)
