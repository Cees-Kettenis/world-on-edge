extends Control
## Shared 1600 x 900 reference canvas. Regions match the most recent draw.
const C = preload("res://game/catalog.gd")
const Mixer = preload("res://game/audio/mixer.gd")
const FONT = preload("res://assets/fonts/Rajdhani-SemiBold.ttf")
const HEAVY = preload("res://assets/fonts/Rajdhani-Bold.ttf")
const INK := Color("0c1623")
const BG := Color("101e2f")
const PANEL := Color("1c2d42")
const LINE := Color("364960")
const TEXT := Color("f4f8ff")
const DIM := Color("a5b9cf")
const ORANGE := Color("ff7949")
const GREEN := Color("61e3c1")
const RED := Color("ff8074")
const GOLD := Color("f9c879")
var styles := {}
var mixer: Mixer
var regions := []
var pointer := Vector2.ZERO
var tip := ""


func box(x: float, y: float, w: float, h: float, color: Color) -> Rect2:
	var area := Rect2(x, y, w, h)
	draw_rect(area, color)
	return area


# Cache the small palette of shared panel and button styles.
func surface(area: Rect2, color: Color, radius := 10, edge := Color.TRANSPARENT, shadow := false) -> void:
	var key := [color, radius, edge, shadow]
	if not styles.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = color
		style.set_corner_radius_all(radius)
		style.corner_detail = 8
		if edge.a:
			style.border_color = edge
			style.set_border_width_all(1)
		if shadow:
			style.shadow_size = 8
			style.shadow_offset = Vector2(0, 3)
			style.shadow_color = Color(0, 0, 0, .32)
		styles[key] = style
	draw_style_box(styles[key], area)


func label(
	value: String,
	x: float,
	y: float,
	size := 22,
	color := TEXT,
	bold := false,
	width := -1.0,
	align := HORIZONTAL_ALIGNMENT_LEFT
) -> void:
	draw_string(HEAVY if bold else FONT, Vector2(x, y), value, align, width, size, color)


func region(area: Rect2, code: String, hint := "") -> void:
	regions.append([area, code])
	if hint and area.has_point(pointer):
		tip = hint


func button(
	code: String, title: String, x: float, y: float, w: float, h: float, active := false, hint := ""
) -> void:
	var r := Rect2(x, y, w, h)
	var over := r.has_point(pointer)
	surface(
		r,
		GREEN.lightened(.13 if over else 0.) if active else (LINE if over else PANEL),
		9,
		GREEN if over else Color.TRANSPARENT
	)
	label(
		title,
		x,
		y + h * .5 + (6 if h < 40 else 7),
		18 if h < 40 else 21,
		INK if active else TEXT,
		true,
		w,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	region(r, code, hint)


func hit_test(p: Vector2) -> String:
	for i in range(regions.size() - 1, -1, -1):
		if regions[i][0].has_point(p):
			return regions[i][1]
	return ""


func sliders(x: int, y: int, w: int) -> void:
	for name in mixer.volumes:
		var value: float = mixer.volumes[name]
		label(name, x, y + 21)
		var r := box(x + 105, y + 9, w - 186, 8, LINE)
		box(x + 105, y + 9, (w - 186) * value, 8, ORANGE)
		label(str(roundi(value * 100)) + "%", x + w - 64, y + 21, 21)
		region(r.grow(9), "vol:" + name)
		y += 48


func adjust(point: Vector2) -> bool:
	for pair in regions:
		var r: Rect2 = pair[0]
		if pair[1].begins_with("vol:") and r.has_point(point):
			mixer.set_volume(pair[1].substr(4), (point.x - r.position.x - 9) / (r.size.x - 18))
			queue_redraw()
			return true
	return false
