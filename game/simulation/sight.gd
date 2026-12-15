extends RefCounted
## Cache integer-radius discs. Masked blits skip per-pixel GDScript work in large armies.
var discs := {}
var live: Image
var explored: Image
var revealed := false


func _init(size: int, chart: PackedByteArray):
	live = Image.create_empty(size, size, false, Image.FORMAT_R8)
	explored = Image.create_from_data(size, size, false, Image.FORMAT_R8, chart)


func clear(full: bool):
	revealed = full
	live.fill(Color8(1, 0, 0) if full else Color.BLACK)
	if full:
		explored.fill(Color8(1, 0, 0))


func mark(cell: Vector2i, r: int):
	if revealed:
		return
	if not discs.has(r):
		var diameter := 2 * r + 1
		var disc := Image.create_empty(diameter, diameter, false, Image.FORMAT_R8)
		disc.fill(Color8(1, 0, 0))
		var mask := Image.create_empty(diameter, diameter, false, Image.FORMAT_LA8)
		mask.fill(Color.TRANSPARENT)
		for y in range(-r, r + 1):
			var dx := int(sqrt(r * r - y * y))
			mask.fill_rect(Rect2i(r - dx, r + y, dx * 2 + 1, 1), Color.WHITE)
		discs[r] = [disc, mask, Rect2i(0, 0, diameter, diameter)]
	var brush: Array = discs[r]
	var corner := cell - Vector2i(r, r)
	live.blit_rect_mask(brush[0], brush[1], brush[2], corner)
	explored.blit_rect_mask(brush[0], brush[1], brush[2], corner)
