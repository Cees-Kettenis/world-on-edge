extends Node
## Audio is pre-rendered. Nothing at runtime contacts a speech or music service.
var music := AudioStreamPlayer.new()
var radio := AudioStreamPlayer.new()
var effects: Array[AudioStreamPlayer] = []
var shots: Array[AudioStreamPlayer] = []
var next_shot := 0
var combat_time := 0.0
var volumes := {"Music": .54, "Radio": .84, "Effects": .57}
var clips := {}
var pending := ""
var pending_until := 0
var last_take := {}
var priority := 0
var captions: Dictionary = JSON.parse_string(
	FileAccess.get_file_as_string("res://assets/audio/captions.json")
)
var subtitle := ""
var track := ""
var duck := 0.0


func _ready() -> void:
	var config := ConfigFile.new()
	if config.load("user://mix.cfg") == OK:
		for key in volumes:
			volumes[key] = config.get_value("volume", key, volumes[key])
	add_child(music)
	add_child(radio)
	for pool in [effects, shots]:
		for i in 8:
			var fx := AudioStreamPlayer.new()
			add_child(fx)
			pool.append(fx)


func set_volume(key: String, value: float) -> void:
	volumes[key] = clampf(value, 0, 1)
	var config := ConfigFile.new()
	for id in volumes:
		config.set_value("volume", id, volumes[id])
	config.save("user://mix.cfg")


func clip(key: String) -> AudioStream:
	if not clips.has(key):
		clips[key] = load("res://assets/audio/" + key + ".ogg")
	return clips[key]


func score(key: String) -> void:
	if track == key:
		return
	radio.stop()
	pending = ""
	subtitle = ""
	track = key
	if DisplayServer.get_name() == "headless":
		return
	music.stream = clip(key)
	music.volume_db = -80
	music.play()


func _process(delta: float) -> void:
	combat_time = maxf(0.0, combat_time - delta)
	var target := -6.0 if combat_time > 0 else 0.0
	if radio.playing:
		target = -9.0
	duck = move_toward(duck, target, delta * (180 if target < duck else 12))
	music.volume_db = linear_to_db(maxf(.0001, volumes.Music)) - 6 + duck
	radio.volume_db = linear_to_db(maxf(.0001, volumes.Radio)) - 2
	if not radio.playing:
		subtitle = ""
		if pending:
			var line := pending
			pending = ""
			if Time.get_ticks_msec() < pending_until:
				say(line, 0)


func sound(key: String, level := -9.0) -> void:
	if DisplayServer.get_name() == "headless" or volumes.Effects <= 0:
		return
	if key.begins_with("fire/"):
		# Keep each attack audible even when all the footstep and impact voices are busy.
		var player := shots[next_shot]
		next_shot = (next_shot + 1) % shots.size()
		var alternate: bool = last_take.get(key, false)
		last_take[key] = not alternate
		player.stream = clip(key + ("_2" if alternate else ""))
		player.volume_db = linear_to_db(volumes.Effects) + level
		player.pitch_scale = randf_range(.985, 1.015)
		player.play()
		combat_time = .72
		return
	for player in effects:
		if not player.playing:
			player.stream = clip(key)
			player.volume_db = linear_to_db(maxf(volumes.Effects, .0001)) + level
			player.pitch_scale = randf_range(.92, 1.08)
			player.play()
			break


func response(kind: String, order: String) -> String:
	if order in ["mine", "claim", "rally"]:
		return order
	if kind != "infantry":
		if order in ["guard", "stop"]:
			order = "hold"
		if order == "attack" and not captions.has("units/" + kind + "_attack"):
			order = "move"
	var key := order if kind == "infantry" else "units/" + kind + "_" + order
	if captions.has(key):
		return key
	var count := 3 if kind == "infantry" else 2
	var take: int = (last_take.get(key, randi_range(0, count - 1)) % count) + 1
	last_take[key] = take
	return key + str(take)


func say(key: String, rank := 1) -> void:
	if DisplayServer.get_name() == "headless" or not key:
		return
	if radio.playing and rank <= priority:
		# Keep only the latest short acknowledgement. Alerts may interrupt it.
		if rank == 0:
			pending = key
			pending_until = Time.get_ticks_msec() + 1150
		return
	pending = ""
	priority = rank
	subtitle = captions.get(key, "")
	radio.stream = clip(key)
	radio.play()


func shutdown() -> void:
	pending = ""
	for player: AudioStreamPlayer in effects + shots + [music, radio]:
		player.stop()
		player.stream = null
	clips.clear()
