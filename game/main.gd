extends Node
const Mixer = preload("res://game/audio/mixer.gd")
const Menu = preload("res://game/ui/menu.gd")
const Simulator = preload("res://game/ui/simulator.gd")
const Battle = preload("res://game/ui/skirmish.gd")
const Checkpoint = preload("res://game/simulation/checkpoint.gd")
const Replay = preload("res://game/simulation/replay.gd")
const Profile = preload("res://game/simulation/profile.gd")
const Video = preload("res://game/ui/video.gd")
const PAGES := {
	"profiles": preload("res://game/ui/profiles.gd"),
	"controls": preload("res://game/ui/controls.gd"),
	"simulator": Simulator,
	"campaign": preload("res://game/campaign/briefing.gd"),
	"lan": preload("res://game/multiplayer/lan_screen.gd")
}
var session := preload("res://game/multiplayer/lan_session.gd").new()
var current := ""
var warning := ""
var audio := Mixer.new()
var screen: Control
var options := {
	"map": 2,
	"player": 0,
	"enemy": 3,
	"level": 1,
	"swap": false,
	"personality": 0,
	"seats": [],
	"day_cycle": false
}


func _ready() -> void:
	get_tree().auto_accept_quit = false
	options.merge(preload("res://game/simulation/skirmish_rules.gd").defaults())
	Video.restore()
	warning = Profile.load_local()
	add_child(session)
	session.started.connect(_connected, CONNECT_DEFERRED)
	add_child(audio)
	var prefs := ConfigFile.new()
	if prefs.load("user://setup.cfg") == OK:
		for key in options:
			options[key] = prefs.get_value("setup", key, options[key])
	switch("home")


func _connected(settings: Dictionary) -> void:
	if current == "lan" and session.sim:
		switch("online", settings)


func switch(page: String, online: Dictionary = {}) -> void:
	var first := not screen
	# Restart a restored match with its saved setup, keeping menu preferences intact.
	var restart := page == "play" and current == "continue"
	var settings: Dictionary = screen.options if restart else options
	if screen:
		remove_child(screen)
		screen.queue_free()
	if current in ["lan", "online"] and page != "online":
		session.close()
	var playback: Replay
	var save: Checkpoint
	if page in ["continue", "continue_mission"]:
		save = Checkpoint.new()
		var path := Checkpoint.CAMPAIGN if page == "continue_mission" else Checkpoint.SKIRMISH
		if not save.read(path):
			page = "home"
			warning = "Unable to resume. The save is damaged or from a different version."
			save = null
		else:
			settings = save.settings
			if save.sim.rules is Checkpoint.Objectives:
				page = "mission_%d" % save.sim.rules.index
			else:
				page = "continue"
	elif page in ["lan", "campaign"] or page.begins_with("mission_"):
		Profile.reset()
	elif page == "replay":
		playback = Replay.new()
		if not playback.read() or Profile.apply(playback.balance):
			page = "home"
			warning = "Unable to open this replay. Finish another skirmish to replace it."
		else:
			settings = playback.settings
	elif (
		page != "online" and not restart
		and (current in ["campaign", "replay", "continue", "lan", "online"] or current.begins_with("mission_"))
	):
		warning = Profile.load_local()
	current = "continue" if restart else page
	if page == "play" and not restart:
		var prefs := ConfigFile.new()
		for key in options:
			prefs.set_value("setup", key, options[key])
		prefs.save("user://setup.cfg")
	if page in ["play", "continue", "replay", "online"]:
		var battle := Battle.new()
		if page == "continue":
			battle.checkpoint = save
			battle.recording = Replay.new()
		elif page == "play":
			battle.recording = Replay.new()
			settings = settings.duplicate(true)
			settings.seed = randi()
		elif page == "replay":
			battle.replay = playback
		else:
			battle.session = session
			settings = online
		screen = battle
	elif page.begins_with("mission_"):
		var mission := preload("res://game/campaign/battle.gd").new()
		mission.mission_index = int(page.get_slice("_", 1))
		mission.checkpoint = save
		screen = mission
	elif page in PAGES:
		screen = PAGES[page].new()
		if page == "lan":
			screen.session = session
	else:
		var menu := Menu.new()
		menu.page = page
		menu.warning = warning
		warning = ""
		menu.intro = 1.25 if first else 0.0
		menu.launch.connect(switch.bind("play"), CONNECT_DEFERRED)
		menu.simulate.connect(switch.bind("simulator"), CONNECT_DEFERRED)
		menu.navigate.connect(switch, CONNECT_DEFERRED)
		screen = menu
	if screen.has_signal("leave"):
		screen.connect("leave", switch, CONNECT_DEFERRED)
	screen.options = settings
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
	session.close()
	audio.shutdown()
	await get_tree().create_timer(.16).timeout
	get_tree().quit()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		var window := get_window()
		window.mode = (
			Window.MODE_WINDOWED if window.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		)
