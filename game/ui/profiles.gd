extends "res://game/ui/panel.gd"
## Each field edits a draft. Only Apply changes the shared simulation catalog.
const Profile = preload("res://game/simulation/profile.gd")
const CHART = preload("res://assets/chart.png")
const GROUPS := ["Troops", "Vehicles", "Aircraft", "Base", "Sites", "Specialists", "Facilities", "Towns"]
const HEADERS := ["Cost", "Build (s)", "Health", "Damage", "Range", "Cells / s"]
const FIELD_WIDTH := 162
signal leave(page: String)
var options: Dictionary
var draft := {}
var group := 0
var feedback := ""
var dirty := false
var confirm := false
var invalid := ""
var preset := ""
var rows: Array = []
var fields := []


func _ready() -> void:
	for tab in [2, 3, 4, 0, 1]:
		rows.append(C.ITEMS[tab].filter(func(kind): return kind not in C.NATIONAL_UNIT))
	rows[1].append("mcv")
	rows[3].append("hq")
	rows[3].append_array(C.LANDMARKS.values())
	rows.append(C.NATIONAL_UNIT)
	rows.append(C.NATIONAL_BUILDING)
	rows.append(C.GARRISONS.keys())
	load_draft(Profile.current())


func load_draft(data: Dictionary) -> void:
	draft = Profile.expanded(data)
	review()
	rebuild()


func review() -> void:
	confirm = false
	feedback = ""
	invalid = Profile.validate(draft)
	dirty = true
	preset = ""
	if not invalid:
		var changes := Profile.modified(draft)
		dirty = changes != Profile.current()
		for key in Profile.PRESETS:
			if changes == Profile.preset(key):
				preset = key
				break
	queue_redraw()


func rebuild() -> void:
	for edit: LineEdit in fields:
		remove_child(edit)
		edit.queue_free()
	fields.clear()
	var keys := Profile.DEFAULTS.keys()
	for row in rows[group].size():
		var kind: String = rows[group][row]
		for col in keys.size():
			var key: String = keys[col]
			if not draft[key].has(kind):
				continue
			var edit := LineEdit.new()
			edit.position = Vector2(480 + FIELD_WIDTH * col, 325 + 48 * row)
			edit.size = Vector2(FIELD_WIDTH - 12, 39)
			edit.text = str(draft[key][kind])
			edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
			edit.select_all_on_focus = true
			edit.max_length = 9
			edit.add_theme_font_override("font", FONT)
			edit.add_theme_font_size_override("font_size", 22)
			edit.add_theme_color_override("caret_color", TEXT)
			edit.add_theme_color_override("selection_color", LINE.lightened(.12))
			var style := StyleBoxFlat.new()
			style.bg_color = PANEL
			style.set_corner_radius_all(6)
			edit.add_theme_stylebox_override("normal", style)
			var focus := style.duplicate() as StyleBoxFlat
			focus.border_color = GREEN
			focus.set_border_width_all(2)
			edit.add_theme_stylebox_override("focus", focus)
			edit.tooltip_text = (
				"Standard %s   /   Allowed %s to %s"
				% [Profile.DEFAULTS[key][kind], Profile.LIMITS[key][0], Profile.LIMITS[key][1]]
			)
			edit.text_changed.connect(edit_value.bind(edit, key, kind))
			edit.text_submitted.connect(func(_value): edit.release_focus())
			fields.append(edit)
			add_child(edit)
			tint(edit, key, kind)
	queue_redraw()


func tint(edit: LineEdit, key: String, kind: String) -> void:
	var value = draft[key][kind]
	var valid := Profile.validate({key: {kind: value}}).is_empty()
	var ink := RED if not valid else (GREEN if value != Profile.DEFAULTS[key][kind] else TEXT)
	edit.add_theme_color_override("font_color", ink)


func edit_value(value: String, edit: LineEdit, key: String, kind: String) -> void:
	draft[key][kind] = value.to_float() if value.is_valid_float() else value
	tint(edit, key, kind)
	review()


func _draw() -> void:
	regions.clear()
	draw_texture_rect(CHART, Rect2(0, 0, 1600, 900), false)
	draw_rect(Rect2(0, 0, 1600, 900), Color("081319de"))
	box(98, 58, 8, 47, ORANGE)
	label("BALANCE PROFILES", 130, 104, 59, TEXT, true)
	label(
		"ACTIVE    /    " + Profile.label().to_upper(),
		850,
		91,
		23,
		GREEN,
		true,
		395,
		HORIZONTAL_ALIGNMENT_RIGHT
	)
	button("back", "DISCARD & BACK" if confirm else "BACK", 1280, 53, 220, 53)
	for i in Profile.PRESETS.size():
		var key: String = Profile.PRESETS[i]
		button(key, key.capitalize(), 100 + 170 * i, 145, 160, 48, preset == key)
	var info := "Edit base values before country bonuses. LAN uses Standard."
	if preset == "quick":
		info = "Quick shortens build times by 25%, rounded to whole seconds."
	elif preset == "resilient":
		info = "Resilient gives buildings and shelters 25% more health."
	label(info, 641, 176, 22, DIM)
	for i in GROUPS.size():
		button("group" + str(i), GROUPS[i], 100 + 176 * i, 219, 168, 44, i == group)
	surface(Rect2(100, 278, 1400, 49 + rows[group].size() * 48), Color(BG, .98), 12, LINE)
	label(GROUPS[group].to_upper(), 130, 309, 18, GREEN, true)
	for col in HEADERS.size():
		label(
			HEADERS[col],
			480 + FIELD_WIDTH * col,
			309,
			20,
			DIM,
			true,
			FIELD_WIDTH - 12,
			HORIZONTAL_ALIGNMENT_CENTER
		)
	for row in rows[group].size():
		var kind: String = rows[group][row]
		var y: int = 352 + 48 * row
		label(C.NAMES[kind], 131, y, 22, TEXT, true)
		if group in [5, 6]:
			label(C.NATIONS[row][0], 300, y, 18, DIM, false, 150, HORIZONTAL_ALIGNMENT_RIGHT)
		for col in HEADERS.size():
			if not draft[Profile.DEFAULTS.keys()[col]].has(kind):
				label(
					"–",
					480 + FIELD_WIDTH * col,
					y,
					19,
					LINE,
					false,
					FIELD_WIDTH - 12,
					HORIZONTAL_ALIGNMENT_CENTER
				)
	label(
		"Green values differ from Standard. Hover for limits. Use Tab to move between fields.",
		102,
		791,
		20,
		DIM
	)
	var status := "Unsaved changes" if dirty else "Current profile"
	if confirm:
		status = "Leave without saving? Click Discard & Back again."
	elif invalid:
		status = invalid
	elif feedback:
		status = feedback
	label(status, 102, 830, 23, RED if invalid else (GOLD if dirty else GREEN), true)
	button("undo", "UNDO ALL", 990, 777, 186, 60)
	button("apply", "APPLY & SAVE", 1192, 777, 308, 60, not invalid)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		pointer = event.position
		queue_redraw()
		return
	var code := ""
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if get_viewport().gui_get_focus_owner():
			get_viewport().gui_release_focus()
			return
		code = "back"
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		code = hit_test(event.position)
	if not code:
		return
	if mixer:
		mixer.sound("tap")
	if code == "back":
		if not dirty or confirm:
			leave.emit("settings")
		else:
			confirm = true
	elif code in Profile.PRESETS:
		load_draft(Profile.preset(code))
	elif code == "undo":
		load_draft(Profile.current())
	elif not invalid:
		if code == "apply":
			var error := Profile.save_local(draft)
			review()
			feedback = error if error else "Saved for new offline games and simulations."
		elif code.begins_with("group"):
			group = int(code.right(1))
			confirm = false
			rebuild()
	queue_redraw()
