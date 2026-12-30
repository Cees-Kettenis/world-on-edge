extends Node
## Offline soundtrack. Each pair shares metre, key changes and identical sample counts.
# Preserve the existing Godot resource IDs and saved selection order.
const SONGS := [
	["riveters", "riveters_works"],
	["overpressure", "overpressure_works"],
	["pressure", "night_shift"],
	["undertow", "undertow_works"],
	["breakneck", "breakneck_works"]
]
const TITLES := ["Auto mix", "Deadlock", "Holdfast", "Short Circuit", "Undertow", "Breakneck"]
const MENU := ["brass_horizon", "ironbound", "cold_iron"]
# Keep the original opening songs on Port Kestrel, Copper Basin and North Pass.
const OPENERS := [2, 0, 1, 3, 4]
const MECHANISMS := {"tap": "latch", "place": "foundations", "cash": "hopper"}
var choice := 0
var song := 0
var last_position := 0.
const C = preload("res://game/catalog.gd")
const AMBIENCE := ["river", "basin", "pass"]
const ANNOUNCERS := {"NATO": "", "Eastern Pact": "pact/", "Independent": "independent/"}
const URGENT := ["warning", "refinery_hit", "airfield_hit", "power_hit", "air_contact", "low", "evacuated"]
const REPEAT_MS := {
	"ack": 650,
	"produced": 2800,
	"warning": 8500,
	"critical": 6500,
	"air_contact": 24000,
	"build": 3800,
	"funds": 16000,
	"blocked": 2300,
	"low": 8000,
	"occupied": 4500,
	"built": 1800,
	"online": 5000
}
var music := AudioStreamPlayer.new()
var calm := AudioStreamPlayer.new()
var environment := AudioStreamPlayer.new()
var radio := AudioStreamPlayer.new()
var effects: Array[AudioStreamPlayer] = []
var shots: Array[AudioStreamPlayer] = []
var next_shot := 0
var combat_time := 0.0
var pressure := 0.
var next_report := 0
var far_buses: Array[StringName] = []
var volumes := {"Music": .54, "Radio": .84, "Effects": .57}
var clips := {}
var pending := ""
var pending_rank := -1
var pending_until := 0
var last_take := {}
var priority := 0
var captions: Dictionary = JSON.parse_string(
	FileAccess.get_file_as_string("res://assets/audio/captions.json")
)
var subtitle := ""
var track := ""
var duck := 0.0
var announcer := ""
var intensity := 0.0
var tension := 0.0
var aircraft_present := false
var last_spoken := {}
var pan_buses: Array[StringName] = []


func _ready() -> void:
	var config := ConfigFile.new()
	if config.load("user://mix.cfg") == OK:
		choice = clampi(int(config.get_value("music", "choice", 0)), 0, SONGS.size())
		for key in volumes:
			volumes[key] = config.get_value("volume", key, volumes[key])
	for stream in [music, calm, radio, environment]:
		add_child(stream)
	for pool in [effects, shots]:
		for i in 8:
			var fx := AudioStreamPlayer.new()
			add_child(fx)
			pool.append(fx)
	# Reuse panners across all effects and engines. Never allocate buses per unit.
	if DisplayServer.get_name() != "headless":
		for i in range(-3, 4):
			if i == 0:
				pan_buses.append(&"Master")
				continue
			var index := AudioServer.bus_count
			AudioServer.add_bus()
			var bus := StringName("Field_%s_%d" % [get_instance_id(), i])
			AudioServer.set_bus_name(index, bus)
			var effect := AudioEffectPanner.new()
			effect.pan = i * .23
			AudioServer.add_bus_effect(index, effect)
			pan_buses.append(bus)
		for direction in [-1, 0, 1]:
			var index := AudioServer.bus_count
			var bus := StringName("Distance_%s_%d" % [get_instance_id(), direction])
			AudioServer.add_bus()
			AudioServer.set_bus_name(index, bus)
			AudioServer.set_bus_send(index, pan_buses[3 + direction * 3])
			var filter := AudioEffectLowPassFilter.new()
			filter.cutoff_hz = 1150.
			AudioServer.add_bus_effect(index, filter)
			far_buses.append(bus)


func _exit_tree() -> void:
	for bus in far_buses + pan_buses:
		var index := AudioServer.get_bus_index(bus)
		if index > 0:
			AudioServer.remove_bus(index)
	pan_buses.clear()


func set_volume(key: String, value: float) -> void:
	volumes[key] = clampf(value, 0, 1)
	save_mix()


func save_mix():
	var config := ConfigFile.new()
	config.set_value("music", "choice", choice)
	for id in volumes:
		config.set_value("volume", id, volumes[id])
	config.save("user://mix.cfg")


func clip(key: String) -> AudioStream:
	# Related vehicles share engine and discharge recordings. Their crews
	# have separate voices. Keep the variant suffix on steps and shots.
	if key.begins_with("motion/") or key.begins_with("fire/"):
		var kind := key.get_slice("/", 1).get_slice("_", 0)
		key = key.replace("/" + kind, "/" + C.archetype(kind))
	if not clips.has(key):
		clips[key] = load("res://assets/audio/" + key + ".ogg")
	return clips[key]


func _start(player: AudioStreamPlayer, key: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	player.stream = clip(key)
	player.volume_db = -80
	player.play()


func play_pair():
	# Resolve both resources before starting either stream to avoid disk-load skew.
	var pair: Array = SONGS[song]
	clip(pair[0])
	clip(pair[1])
	_start(music, pair[0])
	_start(calm, pair[1])


func rotation_gain(position: float, length: float) -> float:
	# Different songs have different keys and tempos. Let the last chord
	# fade, then start the next song on its own downbeat.
	var remaining := length - position
	if remaining <= .025 or position + 1. < last_position:
		if track == "pressure":
			song = (song + 1) % SONGS.size()
			play_pair()
		else:
			song = (song + 1) % MENU.size()
			_start(music, MENU[song])
		last_position = 0.
		return 1.
	last_position = position
	return smoothstep(.025, .55, remaining)


func choose_song(direction: int):
	choice = posmod(choice + direction, TITLES.size())
	save_mix()
	score("preview" if choice else "cold_iron")


func score(key: String) -> void:
	if track == key and key not in ["pressure", "preview"]:
		return
	for player: AudioStreamPlayer in effects + shots + [radio, music, calm, environment]:
		player.stop()
	pending = ""
	subtitle = ""
	priority = 0
	track = key
	last_position = 0.
	last_spoken.clear()
	tension = 0.
	intensity = 0.
	duck = 0.
	combat_time = 0.
	pressure = 0.
	next_report = 0
	aircraft_present = false
	if key == "cold_iron":
		announcer = ""
		song = 0
		_start(music, MENU[0])
	elif key == "pressure":
		play_pair()
	elif key == "preview":
		_start(music, SONGS[choice - 1][0])
	else:
		_start(music, key)


func begin_match(sim) -> void:
	announcer = ANNOUNCERS[C.NATIONS[sim.players[0].nation][1]]
	song = choice - 1 if choice else OPENERS[sim.field.index % OPENERS.size()]
	score("pressure")
	_start(environment, AMBIENCE[C.MAPS[sim.field.index].region])


func end_match(winner: int) -> void:
	score("all_clear" if winner == 0 else "blackout")
	say(["victory", "defeat", "draw"][winner], 5)


func notice_key(key: String, caption: String, point: Vector2, sim) -> String:
	match key:
		"ready":
			return "built"
		"loaded":
			if caption.ends_with(" occupied"):
				return "occupied"
		"restored":
			if caption == "Bridge open":
				return "bridge_open"
			if caption.ends_with(" repaired"):
				return "repair_complete"
		"lost":
			if caption == "Garrison evacuated":
				return "evacuated"
		"capture":
			if caption.begins_with(C.NAMES.pump):
				return "oil"
		"units/infantry_ready":
			if caption == "Airport reinforcements":
				return "reinforce"
		"warning":
			for u in sim.entities.values():
				if u.side == 0 and u.pos == point and u.kind in ["power", "airfield", "refinery"]:
					return u.kind + "_hit"
	return key


func observe(sim) -> void:
	# A sighting must be live. Do not infer movement through fog from a
	# minimap marker, a hidden opposing base or an aircraft on its stand.
	if track != "pressure":
		return
	var aircraft := false
	var report := ""
	var medic := false
	var wounded := false
	for u in sim.entities.values():
		if u.side == 0 and not u.aboard and u.hp > 0.:
			if u.kind == "medic":
				medic = true
			if u.kind == "scout" and sim.tick - u.fired < 5:
				report = "contact"
			if sim.tick - u.last_hit < 6:
				if u.armour and u.hp < u.max_hp * .42:
					report = "hull"
				elif u.infantry:
					wounded = true
					if report.is_empty():
						report = "incoming"
		if u.side == 0 and u.last_hit >= 0 and sim.tick - u.last_hit < 6:
			tension = 12.
		elif sim.hostile(0, u.side) and u.kind in C.PLANES and u.altitude > 0.2 and sim.visible(0, u.cell()):
			aircraft = true
	if aircraft and not aircraft_present:
		say("air_contact", 3)
	aircraft_present = aircraft
	if report and sim.tick >= next_report and not radio.playing and not pending:
		if wounded and medic and report == "incoming":
			report = "wounded"
		say("units/report_" + report, 1)
		next_report = sim.tick + 18 * 20


func _process(delta: float) -> void:
	combat_time = maxf(0., combat_time - delta)
	tension = maxf(0., tension - delta)
	# Both versions keep the rhythm section. Bring in the busier parts
	# quickly and let them recede more gradually between waves.
	pressure = maxf(0., pressure - delta * .11)
	# Short exchanges bring up the rhythm. Overlapping volleys keep the full
	# arrangement audible for longer, with a gentle tail after the last shot.
	var mix := 1. if tension >= 9. else maxf(pressure, smoothstep(0., 9., tension))
	intensity = move_toward(intensity, mix, delta * (.75 + .75 * pressure if mix > intensity else .22))
	var target := -3.0 if combat_time > 0 else 0.0
	if radio.playing:
		target = -9.0
	duck = move_toward(duck, target, delta * (180 if target < duck else 12))
	var master := float(volumes.Music) * db_to_linear(-4 + duck)
	if music.playing and (track == "cold_iron" or (track == "pressure" and choice == 0)):
		master *= rotation_gain(music.get_playback_position(), music.stream.get_length())
	var active := intensity if track == "pressure" else 1.
	# Shared takes line up in both arrangements. A linear fade keeps them steady.
	music.volume_linear = master * active
	calm.volume_linear = master * (1. - active)
	environment.volume_linear = (
		float(volumes.Effects) * (.16 - .10 * intensity) * (.46 if radio.playing else 1.)
	)
	radio.volume_linear = volumes.Radio
	if not radio.playing:
		subtitle = ""
		if pending:
			var line := pending
			pending = ""
			if Time.get_ticks_msec() < pending_until:
				say(line, pending_rank)


func field_bus(point: Vector2, area: Rect2) -> StringName:
	if pan_buses.is_empty():
		return &"Master"
	var x := clampf((point.x - area.position.x) / area.size.x, 0., 1.)
	return pan_buses[roundi(x * 6.)]


func distant(point: Vector2, area: Rect2, distance: float) -> void:
	if not far_buses or distance > 36. or volumes.Effects <= 0:
		return
	var direction := clampi(roundi((point.x - area.get_center().x) * 3. / area.size.x), -1, 1)
	sound("heavy", -17. - distance * .43, far_buses[direction + 1])


func spatial(key: String, point: Vector2, area: Rect2, level: float) -> void:
	if not area.has_point(point):
		return
	var distance := point.distance_to(area.get_center()) * 2. / area.size.length()
	sound(key, level - 5. * distance, field_bus(point, area))


func sound(key: String, level := -9.0, bus: StringName = &"Master") -> void:
	if key in MECHANISMS:
		key = MECHANISMS[key]
		if key == "latch":
			level -= 5.
	if key.begins_with("fire/"):
		tension = 12.
		pressure = minf(1., pressure + .08)
	if DisplayServer.get_name() == "headless" or volumes.Effects <= 0:
		return
	if key.begins_with("fire/"):
		# Keep each attack audible even when all the footstep and impact voices are busy.
		var player := shots[next_shot]
		next_shot = (next_shot + 1) % shots.size()
		var alternate: bool = last_take.get(key, false)
		last_take[key] = not alternate
		player.bus = bus
		player.stream = clip(key + ("_2" if alternate else ""))
		player.volume_db = linear_to_db(volumes.Effects) + level
		player.pitch_scale = randf_range(.985, 1.015)
		player.play()
		combat_time = .72
		return
	for player in effects:
		if not player.playing:
			player.bus = bus
			player.stream = clip(key)
			player.volume_db = linear_to_db(maxf(volumes.Effects, .0001)) + level
			player.pitch_scale = randf_range(.92, 1.08)
			player.play()
			break


func response(kind: String, order: String) -> String:
	var key := order
	if order not in ["mine", "claim", "rally"] and kind != "infantry":
		if order in ["guard", "stop"]:
			order = "hold"
		var prefix := "units/" + kind + "_"
		if order == "attack" and not captions.has(prefix + "attack"):
			order = "move"
		key = prefix + order
	return alternate_line(key)


func alternate_line(key: String) -> String:
	var original := captions.has(key)
	if original and not captions.has(key + "2"):
		return key
	var count := 4 if captions.has(key + "4") else (3 if captions.has(key + "3") else 2)
	var take: int = (last_take.get(key, randi_range(0, count - 1)) % count) + 1
	last_take[key] = take
	return key if original and take == 1 else key + str(take)


func say(key: String, rank := 1) -> void:
	if DisplayServer.get_name() == "headless" or not captions.has(key):
		return
	if key in URGENT:
		rank = maxi(rank, 3)
	elif key == "critical":
		rank = maxi(rank, 4)
	var now := Time.get_ticks_msec()
	var group := key
	if key.ends_with("_hit"):
		group = "warning"
	elif rank == 0:
		group = "ack"
	elif key.ends_with("_ready"):
		group = "produced"
	if now - last_spoken.get(group, -30000) < REPEAT_MS.get(group, 1100):
		return
	if radio.playing and rank <= priority:
		# Coalesce acknowledgements and keep a single pending warning.
		if (rank == 0 or rank >= 3) and (not pending or rank >= pending_rank):
			pending = key
			pending_rank = rank
			pending_until = now + (950 if rank == 0 else 2300)
		return
	pending = ""
	priority = rank
	last_spoken[group] = now
	if captions.has(announcer + key):
		key = announcer + key
	if captions.has(key + "2") and rank > 0:
		key = alternate_line(key)
	subtitle = captions[key]
	radio.stream = clip(key)
	radio.play()


func briefing(index: int):
	radio.stop()
	pending = ""
	var key := "briefing_" + str(index)
	last_spoken.erase(key)
	say(key, 3)


func shutdown() -> void:
	pending = ""
	for player: AudioStreamPlayer in effects + shots + [radio, music, calm, environment]:
		player.stop()
		player.stream = null
	clips.clear()
