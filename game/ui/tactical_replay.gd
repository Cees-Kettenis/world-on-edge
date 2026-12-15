extends "res://game/ui/panel.gd"
## A sampled overview of the same simulation that produces the match report.
const Balance = preload("res://game/simulation/balance.gd")
const BLUE := Color("7acbff")
const SPEED := [1, 5, 15, 30, 60]
const MAP := Rect2(100, 176, 536, 536)
const SCRUB := Rect2(105, 756, 1390, 8)
var game: Balance
var playing := true
var speed := 2
var cursor := 0.0
var dragging := false
var ground := {}


func frames() -> Array[Dictionary]:
	return game.recording.frames


func _process(delta: float) -> void:
	if playing:
		cursor = minf(cursor + delta * SPEED[speed], frames().size() - 1)
		if game.done() and cursor >= frames().size() - 1:
			playing = false
		queue_redraw()


func play() -> void:
	if game.done() and cursor >= frames().size() - 1:
		cursor = 0
	playing = not playing
	queue_redraw()


func seek(x: float) -> void:
	cursor = clampf((x - SCRUB.position.x) / SCRUB.size.x, 0., 1.) * (frames().size() - 1)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		pointer = event.position
		if dragging:
			seek(pointer.x)
		queue_redraw()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			queue_free()
		elif event.keycode == KEY_SPACE:
			play()
		else:
			return
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = false
		if event.pressed:
			match hit_test(event.position):
				"back":
					queue_free()
				"play":
					play()
				"speed":
					speed = (speed + 1) % SPEED.size()
				"seek":
					dragging = true
					playing = false
					seek(event.position.x)
		queue_redraw()
	else:
		return
	get_viewport().set_input_as_handled()


func map_texture(frame: Dictionary) -> Texture2D:
	if not ground.has(frame.crossings):
		var palette := [Color("23394b"), Color("526576"), Color("0a1e32"), Color("998c73")]
		var pixels := PackedInt32Array()
		for tile in frame.terrain:
			pixels.append(palette[tile].to_abgr32())
		var n := game.sim.field.size
		ground[frame.crossings] = ImageTexture.create_from_image(
			Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, pixels.to_byte_array())
		)
	return ground[frame.crossings]


func _draw() -> void:
	regions.clear()
	box(0, 0, 1600, 900, INK)
	var frame := frames()[int(cursor)]
	var progress := cursor / maxi(1, frames().size() - 1)
	label("TACTICAL REPLAY", 100, 98, 52, TEXT, true)
	label(C.MAPS[game.sim.field.index].name + "   /   " + game.result(), 102, 139, 23, DIM)
	for side in 2:
		label(
			C.NATIONS[game.sim.players[side].nation][0], 700 + side * 264, 98, 28, RED if side else BLUE, true
		)
	button("back", "Back to results", 1290, 65, 210, 52)
	draw_texture_rect(map_texture(frame), MAP, false)
	for group in [6, 2, 3, 0, 1, 4, 5]:
		var tint := GOLD if group == 6 else (RED if group % 2 else BLUE)
		for pos: Vector2 in frame.positions[group]:
			var point := MAP.position + (pos + Vector2(.5, .5)) * MAP.size / game.sim.field.size
			if group in [4, 5]:
				draw_arc(point, 10, 0, TAU, 24, TEXT, 2, true)
			if group in [0, 1]:
				draw_circle(point, 2.6, tint, true, -1, true)
			else:
				box(point.x - 4, point.y - 4, 8, 8, tint)
	chart("income", "Income   /   ore and oil", 176, progress)
	chart("strength", "Army value   /   adjusted for health", 456, progress)
	draw_rect(SCRUB, LINE)
	draw_rect(Rect2(SCRUB.position, Vector2(SCRUB.size.x * progress, 8)), GREEN)
	draw_circle(SCRUB.position + Vector2(SCRUB.size.x * progress, 4), 10, GREEN)
	region(SCRUB.grow(15), "seek")
	button("play", "Pause" if playing else "Play", 100, 800, 128, 48)
	button("speed", "%d×" % SPEED[speed], 240, 800, 100, 48)
	label(Balance.clock(frame.tick) + "   /   " + Balance.clock(frames()[-1].tick), 375, 831, 24)
	label(
		"Dots   /   units           Squares   /   buildings           Rings   /   HQ           Gold   /   neutral",
		702,
		831,
		20,
		DIM
	)


func chart(key: String, title: String, top: float, progress: float) -> void:
	surface(Rect2(670, top, 830, 256), BG, 14, LINE)
	label(title, 697, top + 44, 24, TEXT, true)
	var peak := 1
	for snapshot in frames():
		peak = maxi(peak, maxi(snapshot[key][0], snapshot[key][1]))
	var bottom := top + 210
	for i in 3:
		var y := bottom - i * 66
		label(str(roundi(i * peak * .5)), 691, y + 6, 17, DIM, false, 60, HORIZONTAL_ALIGNMENT_RIGHT)
		box(768, y, 702, 1, LINE)
	for side in 2:
		var color := RED if side else BLUE
		label(
			str(frames()[int(cursor)][key][side]),
			1218 + side * 126,
			top + 45,
			26,
			color,
			true,
			126,
			HORIZONTAL_ALIGNMENT_RIGHT
		)
		var path := PackedVector2Array()
		for i in frames().size():
			path.append(
				Vector2(
					768 + 702. * i / maxi(1, frames().size() - 1),
					bottom - 132. * frames()[i][key][side] / peak
				)
			)
		if path.size() >= 2:
			draw_polyline(path, color, 2., true)
	box(768 + progress * 702, top + 71, 2, 146, TEXT)
	label("0:00", 768, bottom + 28, 18, DIM)
	label(Balance.clock(frames()[-1].tick), 1390, bottom + 28, 18, DIM, false, 80, HORIZONTAL_ALIGNMENT_RIGHT)
