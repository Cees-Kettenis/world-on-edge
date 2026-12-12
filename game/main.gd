extends Node
const Mixer = preload("res://game/audio/mixer.gd")
const Menu = preload("res://game/ui/menu.gd")
const Battle = preload("res://game/ui/skirmish.gd")
var audio := Mixer.new()
var screen: Control
var options := {"map": 2, "player": 0, "enemy": 3, "level": 1, "swap": false}


func _ready() -> void:
	get_tree().auto_accept_quit = false
	options.merge(preload("res://game/simulation/skirmish_rules.gd").defaults())
	add_child(audio)
	var prefs := ConfigFile.new()
	if prefs.load("user://setup.cfg") == OK:
		for key in options:
			options[key] = prefs.get_value("setup", key, options[key])
	switch("home")


func switch(page: String) -> void:
	var first := not screen
	if screen:
		remove_child(screen)
		screen.queue_free()
	if page == "play":
		var prefs := ConfigFile.new()
		for key in options:
			prefs.set_value("setup", key, options[key])
		prefs.save("user://setup.cfg")
		var battle := Battle.new()
		battle.leave.connect(switch, CONNECT_DEFERRED)
		screen = battle
	else:
		var menu := Menu.new()
		menu.page = page
		menu.intro = 1.25 if first else 0.0
		menu.launch.connect(switch.bind("play"), CONNECT_DEFERRED)
		screen = menu
	screen.options = options
	screen.mixer = audio
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		shutdown()


func shutdown() -> void:
	if not screen:
		return
	remove_child(screen)
	screen.queue_free()
	screen = null
	audio.shutdown()
	await get_tree().create_timer(.16).timeout
	get_tree().quit()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		var window := get_window()
		window.mode = (
			Window.MODE_WINDOWED if window.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		)
