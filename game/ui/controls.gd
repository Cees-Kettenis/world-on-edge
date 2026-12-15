extends "res://game/ui/panel.gd"
const Bindings = preload("res://game/ui/bindings.gd")
const CHART = preload("res://assets/chart.png")
const SLIDERS := ["pan_speed", "acceleration", "zoom_speed"]
signal leave(page: String)
var options: Dictionary
var bindings := Bindings.new()
var listening := KEY_NONE
var dragging := ""
var warning := ""


func _draw() -> void:
	regions.clear()
	draw_texture_rect(CHART, Rect2(0, 0, 1600, 900), false)
	draw_rect(Rect2(0, 0, 1600, 900), Color("081319e8"))
	box(98, 64, 8, 47, ORANGE)
	label("CONTROLS", 130, 108, 60, TEXT, true)
	button("reset", "DEFAULTS", 955, 62, 145, 52)
	button("cancel", "CANCEL", 1114, 62, 145, 52)
	button("save", "SAVE & RETURN", 1273, 62, 227, 52, true)
	surface(Rect2(100, 158, 588, 644), BG, 16, LINE, true)
	label("MOUSE & CAMERA", 133, 211, 27, GREEN, true)
	button("modern", "Modern", 133, 238, 252, 49, not bindings.classic)
	button("classic", "Classic RTS", 400, 238, 252, 49, bindings.classic)
	if bindings.classic:
		label("Left-click to select and issue orders.", 133, 321, 21)
		label("Right-click clears selection. Right-drag to form up.", 133, 349, 20, DIM)
	else:
		label("Left-click to select. Right-click to issue orders.", 133, 321, 21)
		label("Right-drag to choose formation and facing.", 133, 349, 20, DIM)
	label("Edge scrolling", 133, 412, 23)
	button("edge", "ON" if bindings.edge else "OFF", 536, 378, 116, 46, bindings.edge)
	for i in SLIDERS.size():
		var y := 472 + 89 * i
		var value := int(bindings.get(SLIDERS[i]))
		label(["Pan speed", "Pan acceleration", "Zoom sensitivity"][i], 133, y, 22, TEXT, true)
		label(str(value) + "%", 526, y, 21, GREEN, true, 126, HORIZONTAL_ALIGNMENT_RIGHT)
		var r := box(134, y + 23, 516, 5, LINE)
		var progress := float(value - 25) / 175
		box(134, y + 23, 516 * progress, 5, GREEN)
		draw_circle(Vector2(134 + 516 * progress, y + 25), 8, TEXT)
		region(r.grow(15), SLIDERS[i])
	label("Middle-drag to pan. Wheel zooms at the pointer.", 133, 738, 20, DIM)
	label("The minimap and sidebar always use modern controls.", 133, 768, 19, DIM)
	surface(Rect2(715, 158, 785, 644), BG, 16, LINE, true)
	label("HOTKEYS", 747, 211, 27, GREEN, true)
	label("Choose a key to rebind", 1085, 210, 19, DIM, false, 377, HORIZONTAL_ALIGNMENT_RIGHT)
	var i := 0
	for action in Bindings.ACTIONS:
		var x := 747 + 373 * (i / 9)
		var y := 236 + 61 * (i % 9)
		label(Bindings.ACTIONS[action], x, y + 30, 21)
		button(
			"key" + str(action),
			"..." if listening == action else bindings.name_for(action),
			x + 239,
			y,
			101,
			45,
			listening == action
		)
		i += 1
	var hint := "Use A–Z or Space. Assigning a used key swaps the two actions. Number keys and F-keys stay reserved."
	if listening:
		hint = "Press a key for " + Bindings.ACTIONS[listening] + " or Escape to cancel."
	label(warning if warning else hint, 103, 851, 21, RED if warning else DIM)


func slide() -> void:
	bindings.set(dragging, clampi(roundi((pointer.x - 134) / 516 * 35) * 5 + 25, 25, 200))
	queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		pointer = event.position
		if dragging:
			slide()
		queue_redraw()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if not listening:
				leave.emit("settings")
			listening = KEY_NONE
			warning = ""
		elif listening:
			if bindings.assign(listening, event.keycode):
				listening = KEY_NONE
				warning = ""
			else:
				warning = "Choose a letter or Space. Escape cancels."
		queue_redraw()
		return
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if not event.pressed:
		dragging = ""
		return
	pointer = event.position
	var id := hit_test(pointer)
	listening = KEY_NONE
	warning = ""
	if id:
		mixer.sound("tap")
	match id:
		"cancel":
			leave.emit("settings")
		"reset":
			bindings.reset()
		"save":
			if bindings.save() == OK:
				leave.emit("settings")
			else:
				warning = "Could not save control settings."
		"classic", "modern":
			bindings.classic = id == "classic"
		"edge":
			bindings.edge = not bindings.edge
		_:
			if id.begins_with("key"):
				listening = int(id.substr(3))
			elif id in SLIDERS:
				dragging = id
				slide()
	queue_redraw()
