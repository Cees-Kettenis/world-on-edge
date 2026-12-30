extends "res://game/ui/skirmish.gd"
const Story = preload("res://game/campaign/story.gd")
const Objectives = preload("res://game/campaign/objectives.gd")
var mission_index := 0
var operation := Objectives.new()
var save_error := false


func _ready() -> void:
	var config := options.duplicate()
	config.merge(Story.settings(mission_index), true)
	config.seats = []
	config.day_cycle = false
	options = config
	super._ready()
	if sim.rules is Objectives:
		operation = sim.rules
	else:
		operation.begin(sim, mission_index)
	world.update_fog()
	refresh_map()


func _process(delta: float) -> void:
	var was_finished := finished
	super._process(delta)
	if not was_finished and finished and sim.winner == 0:
		save_error = Story.record(mission_index) != OK


func click_ui(code: String, mouse: int, shift := false) -> void:
	if mouse == MOUSE_BUTTON_LEFT:
		if code.begins_with("goal:"):
			var key := code.trim_prefix("goal:")
			if operation.targets.has(key):
				follow = false
				center(operation.targets[key])
			return
		if code == "campaign":
			leave.emit("campaign")
			return
		if code == "next":
			leave.emit("mission_%d" % (mission_index + 1))
			return
		if code == "retry" or (code == "restart" and confirm == "restart"):
			leave.emit("mission_%d" % mission_index)
			return
	super.click_ui(code, mouse, shift)


func _draw() -> void:
	super._draw()
	if finished or paused:
		return
	var remaining := ceili(float(operation.end_tick - sim.tick) / Match.HZ)
	var y := 118 if show_stats else 78
	var title: String = Story.MISSIONS[mission_index].name
	var rect := Rect2(20, y, 347, 132)
	surface(rect, Color(INK, .94), 12, LINE)
	region(rect, "objective")
	label(title.to_upper(), 36, y + 26, 17, GREEN, true)
	label(
		"%d:%02d" % [remaining / 60, remaining % 60],
		268,
		y + 26,
		18,
		RED if remaining < 60 else GOLD,
		true,
		80,
		HORIZONTAL_ALIGNMENT_RIGHT
	)
	label(operation.task, 36, y + 55, 23, TEXT, true)
	var hint := operation.hint
	if base.has("mcv"):
		hint = "Select the MCV and press %s." % bindings.name_for(KEY_D)
	label(hint, 36, y + 78, 18, DIM)
	var x := 34.
	for key: String in operation.targets:
		var p: Vector2 = operation.targets[key]
		var centre := map_point(p)
		draw_circle(centre, 6, INK)
		draw_arc(centre, 5, 0, TAU, 16, GOLD, 2.5, true)
		var screen := world.project(p)
		if PLAY.grow(-50).has_point(screen):
			var badge := Vector2(screen.x, screen.y - 52)
			var span := FONT.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 16
			surface(Rect2(badge.x - span / 2, badge.y - 22, span, 26), INK, 6, GOLD)
			label(key, badge.x - span / 2, badge.y - 3, 16, GOLD, true, span, HORIZONTAL_ALIGNMENT_CENTER)
			draw_colored_polygon(
				PackedVector2Array([badge + Vector2(-5, 8), badge + Vector2(5, 8), badge + Vector2(0, 15)]),
				GOLD
			)
		var width := 314.0 / operation.targets.size()
		button("goal:" + key, key, x, y + 91, width - 4, 30, false, "Centre view on " + key)
		x += width
	if sim.tick < operation.line_until:
		var w := FONT.get_string_size(operation.line, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 36
		surface(Rect2(20, y + 140, w, 40), Color(INK, .95), 9, LINE)
		label(operation.line, 38, y + 167, 20, GOLD)


func draw_dialog() -> void:
	if not finished:
		super.draw_dialog()
		return
	regions.clear()
	draw_rect(Rect2(0, 0, 1600, 900), Color("040c12bc"))
	var op: Dictionary = Story.MISSIONS[mission_index]
	var won := sim.winner == 0
	var last := mission_index == Story.MISSIONS.size() - 1
	var colour := GREEN if won else RED
	surface(Rect2(414, 228, 772, 444), INK, 18, LINE, true)
	label(
		"MISSION %02d    /    %s    /    %s" % [mission_index + 1, op.name.to_upper(), clock_text()],
		459,
		291,
		21,
		colour,
		true
	)
	label(
		("Campaign complete" if last else "Mission complete") if won else "Mission failed",
		457,
		365,
		57,
		TEXT,
		true
	)
	var outcome: String = op.ending if won else operation.failure
	if outcome.is_empty():
		outcome = "You stood down before the operation was complete."
	draw_multiline_string(FONT, Vector2(460, 420), outcome, HORIZONTAL_ALIGNMENT_LEFT, 667, 24, 4, TEXT)
	if save_error:
		label("Progress could not be saved to this profile.", 460, 543, 20, RED)
	elif won and not last:
		label(
			"UP NEXT    /    " + Story.MISSIONS[mission_index + 1].name.to_upper(), 460, 543, 19, GREEN, true
		)
	button("campaign", "MISSION LIST", 460, 576, 308, 56)
	if won and not last:
		button("next", "NEXT MISSION   >", 787, 576, 351, 56, true)
	else:
		button("home" if won else "retry", "MAIN MENU" if won else "RETRY", 787, 576, 351, 56, true)
