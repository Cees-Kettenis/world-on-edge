extends "res://game/ui/panel.gd"
const Story = preload("res://game/campaign/story.gd")
const Field = preload("res://game/simulation/field.gd")
const CHART = preload("res://assets/chart.png")
signal leave(page: String)
var options: Dictionary
var completed := Story.completed()
var index := mini(completed, Story.MISSIONS.size() - 1)
var terrain: ImageTexture
var points: Array[Vector2] = []


func _ready() -> void:
	mixer.score("cold_iron")
	select(index)
	mixer.radio.finished.connect(queue_redraw)


func select(number: int) -> void:
	if number < 0 or number > completed or number >= Story.MISSIONS.size():
		return
	index = number
	mixer.briefing(index)
	var op: Dictionary = Story.MISSIONS[index]
	var field := Field.new(op.map)
	var image := Image.create(field.size, field.size, false, Image.FORMAT_RGBA8)
	var colours := [Color("284553"), Color("53646d"), Color("102d40"), Color("709ba4")]
	for y in field.size:
		for x in field.size:
			image.set_pixel(x, y, colours[field.at(Vector2i(x, y))])
	terrain = ImageTexture.create_from_image(image)
	var home := field.mirror(field.spawn) if op.swap else field.spawn
	points = [Vector2(home)]
	for kind in Story.ROUTES[index]:
		var nearest := Vector2.INF
		for p in field.landmarks:
			if field.landmarks[p] == kind and Vector2(p).distance_to(home) < nearest.distance_to(home):
				nearest = p
		points.append(nearest)
	for i in points.size():
		points[i] = Vector2(1110, 286) + points[i] * (338.0 / field.size)
	queue_redraw()


func _exit_tree():
	mixer.radio.stop()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		pointer = event.position
		queue_redraw()
		return
	var code := ""
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				code = "home"
			KEY_ENTER:
				code = "launch"
			KEY_UP:
				select(index - 1)
			KEY_DOWN:
				select(index + 1)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		code = hit_test(event.position)
	if code:
		mixer.sound("tap")
		match code:
			"home":
				leave.emit("home")
			"listen":
				if mixer.radio.playing:
					mixer.radio.stop()
				else:
					mixer.briefing(index)
				queue_redraw()
			"launch":
				leave.emit("mission_%d" % index)
			_:
				select(int(code))


func _draw() -> void:
	regions.clear()
	draw_texture_rect(CHART, Rect2(0, 0, 1600, 900), false)
	draw_rect(Rect2(0, 0, 1600, 900), Color("060f1bd9"))
	var op: Dictionary = Story.MISSIONS[index]
	box(91, 72, 8, 58, ORANGE)
	label("DOUBLE SOLD", 120, 127, 67, TEXT, true)
	label(
		"CAMPAIGN    /    %d OF %d COMPLETE" % [completed, Story.MISSIONS.size()], 532, 117, 21, GREEN, true
	)
	button("home", "BACK", 1350, 77, 154, 52)
	label("01    /    PORT KESTREL", 94, 211, 20, DIM, true)
	for i in Story.MISSIONS.size():
		if i == 3:
			label("02    /    THE BORDER", 94, 593, 20, DIM, true)
		var row: Dictionary = Story.MISSIONS[i]
		var area := Rect2(91, 232 + i * 110 + (52 if i >= 3 else 0), 398, 96)
		var active := i == index
		var enabled := i <= completed
		var hot := enabled and area.has_point(pointer)
		surface(
			area,
			Color("173745") if active else PANEL if hot else Color(BG, .95),
			11,
			GREEN if active else LINE
		)
		var x := area.position.x + 22
		var y := area.position.y
		label("%02d" % (i + 1), x, y + 55, 28, GREEN if active else DIM, true)
		label(row.name, x + 52, y + 40, 26, TEXT if enabled else DIM, true)
		label(C.NATIONS[row.player][0], x + 52, y + 68, 19, DIM)
		if not enabled:
			label("LOCKED", x + 294, y + 54, 17, DIM, true)
		else:
			region(area, str(i))
			if i < completed:
				draw_polyline(
					PackedVector2Array(
						[Vector2(x + 320, y + 48), Vector2(x + 326, y + 55), Vector2(x + 340, y + 39)]
					),
					GREEN,
					3,
					true
				)
	surface(Rect2(523, 184, 981, 531), Color(BG, .98), 16, LINE, true)
	label("MISSION %02d     /     %s LOCAL" % [index + 1, op.time], 563, 238, 20, GOLD, true)
	label(op.name, 560, 311, 57, TEXT, true)
	label(C.NATIONS[op.player][0] + "    /    " + op.place, 563, 351, 23, DIM)
	button("listen", "Stop" if mixer.radio.playing else "Listen", 938, 379, 122, 41)
	label(op.speaker, 563, 410, 22, GREEN, true)
	draw_multiline_string(FONT, Vector2(563, 445), op.report, HORIZONTAL_ALIGNMENT_LEFT, 506, 22, 5, TEXT)
	for i in op.brief.size():
		var y: int = 581 + i * 42
		draw_circle(Vector2(575, y - 7), 11, PANEL)
		label(str(i + 1), 564, y - 1, 16, GREEN, true, 22, HORIZONTAL_ALIGNMENT_CENTER)
		label(op.brief[i], 600, y, 21)
	label("AREA OF OPERATIONS", 1110, 251, 20, DIM, true)
	var area := Rect2(1110, 286, 338, 338)
	draw_texture_rect(terrain, area, false)
	for n in range(1, 10):
		var t := n * 33.8
		box(1110 + t, 286, 1, 338, Color(DIM, .17))
		box(1110, 286 + t, 338, 1, Color(DIM, .17))
	for i in range(1, points.size()):
		draw_dashed_line(points[0] if index == 2 else points[i - 1], points[i], Color(TEXT, .75), 2, 5)
	for i in points.size():
		var ink := GREEN if i == 0 else GOLD
		draw_circle(points[i], 13, INK)
		draw_circle(points[i], 10, ink)
		label(
			"H" if i == 0 else str(i),
			points[i].x - 10,
			points[i].y + 6,
			16,
			INK,
			true,
			20,
			HORIZONTAL_ALIGNMENT_CENTER
		)
	draw_rect(area, LINE, false, 1)
	label("H   Headquarters", 1110, 661, 19, GREEN)
	label("Sites", 1378, 661, 19, GOLD, true, 70, HORIZONTAL_ALIGNMENT_RIGHT)
	label("TIME LIMIT    /    %d MINUTES" % op.minutes, 529, 786, 23, TEXT, true)
	label("Keep your command vehicle or HQ intact.", 529, 817, 19, DIM)
	button(
		"launch",
		"REPLAY MISSION    >" if index < completed else "BEGIN MISSION    >",
		1108,
		752,
		396,
		79,
		true
	)
