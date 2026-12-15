extends "res://game/ui/panel.gd"
## A short ring buffer gives immediate playback even when a full replay would take minutes to seek.
const Match = preload("res://game/simulation/match.gd")
const R = Match.Roster
var sim: Match
var frames := []
var index := 0.
var mode := "income"
var running := true
var chart: ImageTexture
var last_tick := -10


func observe(game: Match):
	sim = game
	if sim.tick - last_tick < 4 and sim.winner < 0:
		return
	last_tick = sim.tick
	var points := PackedVector2Array()
	var sides := PackedByteArray()
	var marks := PackedByteArray()
	for u in sim.entities.values():
		if u.side < 0 or u.aboard or u.hp <= 0:
			continue
		points.append(u.pos)
		sides.append(u.side)
		marks.append(2 if u.kind in ["hq", "mcv"] else (1 if u.mobile else 0))
	frames.append([sim.tick, points, sides, marks])
	if frames.size() > 76:
		frames.pop_front()


func open_view(show: String):
	mode = show
	index = 0.
	running = true
	if not chart:
		var pixels := PackedInt32Array()
		var palette := [
			Color("243949").to_abgr32(),
			Color("586574").to_abgr32(),
			Color("102636").to_abgr32(),
			Color("909fa0").to_abgr32()
		]
		for tile in sim.field.terrain:
			pixels.append(palette[tile])
		chart = ImageTexture.create_from_image(
			Image.create_from_data(
				sim.field.size, sim.field.size, false, Image.FORMAT_RGBA8, pixels.to_byte_array()
			)
		)
	show()
	queue_redraw()


func _process(delta: float):
	if visible and running and frames.size() > 1:
		index = minf(frames.size() - 1, index + 5 * delta)
		if index >= frames.size() - 1:
			running = false
		queue_redraw()


func _input(ev: InputEvent):
	if not visible:
		return
	if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
		hide()
	elif ev is InputEventMouseButton and ev.pressed:
		match hit_test(ev.position):
			"back":
				hide()
			"play":
				if index >= frames.size() - 1:
					index = 0.
				running = not running
			"seek":
				index = clampf((ev.position.x - 112) / 519., 0, 1) * (frames.size() - 1)
				running = false
			"income", "kills", "units":
				mode = hit_test(ev.position)
		queue_redraw()
	elif ev is InputEventMouseMotion:
		pointer = ev.position
		queue_redraw()
	get_viewport().set_input_as_handled()


func _draw():
	if not sim or not frames:
		return
	regions.clear()
	box(0, 0, 1600, 900, Color("07101bf7"))
	label("AFTER ACTION", 105, 107, 53, TEXT, true)
	button("back", "Back to results", 1278, 61, 222, 50)
	var rect := Rect2(112, 179, 519, 519)
	draw_texture_rect(chart, rect, false)
	var frame: Array = frames[int(index)]
	var stamp: int = frame[0]
	label("Closing moments    /    %02d:%02d" % [stamp / 1200, stamp / 20 % 60], 110, 157, 23, GREEN, true)
	for i in frame[1].size():
		var p: Vector2 = rect.position + frame[1][i] * rect.size / sim.field.size
		var color := sim.tint(frame[2][i]).lightened(.2)
		if frame[3][i] == 1:
			draw_circle(p, 3, color)
		else:
			box(p.x - 4, p.y - 4, 8, 8, color)
		if frame[3][i] == 2:
			draw_arc(p, 10, 0, TAU, 24, TEXT, 2.)
	var seek := box(112, 728, 519, 6, LINE)
	draw_circle(Vector2(112 + 519 * index / maxi(1, frames.size() - 1), 731), 9, GREEN)
	region(seek.grow(12), "seek")
	button("play", "Pause" if running else "Play", 112, 765, 140, 47)
	for i in 3:
		var key: String = ["income", "units", "kills"][i]
		button(key, ["Income", "Units built", "Kills"][i], 677 + 174 * i, 148, 166, 43, mode == key)
	var metric: int = ["income", "kills", "units"].find(mode)
	var peak := 1
	for sample in sim.history:
		for row in sample[1]:
			peak = maxi(peak, row[metric])
	for j in 3:
		var y := 221 + 90 * j
		box(752, y, 736, 1, LINE)
		label(str(roundi(peak * (1. - j * .5))), 651, y + 6, 18, DIM, false, 88, HORIZONTAL_ALIGNMENT_RIGHT)
	for side in sim.players.size():
		var line := PackedVector2Array()
		for sample in sim.history:
			line.append(
				Vector2(
					752 + 736. * sample[0] / maxi(sim.tick, 1), 401 - 180. * sample[1][side][metric] / peak
				)
			)
		var shade := sim.tint(side).lightened(.2)
		if line.size() > 1:
			draw_polyline(line, shade, 2.4, true)
		var b := sim.players[side]
		var y := 501 + side * 40
		draw_circle(Vector2(691, y - 7), 7, shade)
		label(R.LETTERS[sim.seats[side].team] + "    " + C.NATIONS[b.nation][0], 713, y, 22, TEXT, true)
		var values := [
			b.earned + b.oil_income, b.produced[0] + b.produced[1] + b.produced[2], b.kills, b.captured
		]
		for j in 4:
			label(str(values[j]), 952 + j * 136, y, 21, shade, true, 112, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 4:
		label(
			["Income", "Units", "Kills", "Captures"][i],
			952 + i * 136,
			460,
			19,
			DIM,
			true,
			112,
			HORIZONTAL_ALIGNMENT_RIGHT
		)
