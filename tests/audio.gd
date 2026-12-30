extends SceneTree
## With a display and Dummy audio, also verify actual streaming and panning.
const Mixer = preload("res://game/audio/mixer.gd")
const Match = preload("res://game/simulation/match.gd")
const C = Match.C
var mixer := Mixer.new()
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, name: String) -> void:
	if not ok:
		push_error(name)
		failures += 1


func checks() -> void:
	for key in mixer.captions:
		var voice := mixer.clip(key)
		check(voice and voice.get_length() > .1 and not voice.loop, "Voice " + key)
	for i in preload("res://game/campaign/story.gd").MISSIONS.size():
		check(
			(
				mixer.captions["briefing_" + str(i)]
				== preload("res://game/campaign/story.gd").MISSIONS[i].report
			),
			"Spoken briefing matches story"
		)
	check(Mixer.TITLES.size() == Mixer.SONGS.size() + 1, "Every skirmish song has a title")
	for song in Mixer.MENU:
		check(mixer.clip(song).loop and mixer.clip(song).get_length() > 60., "Full menu track " + song)
	for pair in Mixer.SONGS:
		check(mixer.clip(pair[0]).get_length() > 60., "Full skirmish song " + pair[0])
		check(
			absf(mixer.clip(pair[0]).get_length() - mixer.clip(pair[1]).get_length()) < .001,
			"Score timing " + pair[0]
		)
		for recording in pair:
			check(mixer.clip(recording).loop, "Loop " + recording)
	for key in ["latch", "foundations", "hopper", "valve", "dynamo"]:
		check(not mixer.clip(key).loop, "Mechanical one shot " + key)
	for key in ["works", "freight", "pass", "river", "basin"]:
		check(mixer.clip(key).loop, "Loop " + key)
	for key in ["blackout", "all_clear"]:
		check(not mixer.clip(key).loop, "One-shot ending " + key)
	for kind in C.SPEED:
		for cue in ["select", "move", "attack"]:
			var a := mixer.response(kind, cue)
			var b := mixer.response(kind, cue)
			var c := mixer.response(kind, cue)
			check(mixer.captions.has(c) and c not in [a, b], kind + " third " + cue)
			check(
				a != b and mixer.captions.has(a) and mixer.captions.has(b), kind + " " + cue + " variations"
			)
		if C.is_infantry(kind):
			for foot in 4:
				check(not mixer.clip("motion/%s_%d" % [kind, foot]).loop, "Footstep " + kind)
		else:
			check(mixer.clip("motion/" + kind).loop, "Engine " + kind)
	for kind in C.DAMAGE:
		for variant in ["", "_2"]:
			check(mixer.clip("fire/" + kind + variant).get_length() > .1, "Shot " + kind)
	for nation in C.NATIONS.size():
		var sim := Match.new(nation % C.MAPS.size(), nation, 3, -1)
		mixer.begin_match(sim)
		if DisplayServer.get_name() != "headless":
			await create_timer(.07).timeout
		check(mixer.announcer == Mixer.ANNOUNCERS[C.NATIONS[nation][1]], "Alliance announcer")
		check(mixer.captions.has(mixer.announcer + "critical"), "Critical alert")
		if DisplayServer.get_name() != "headless":
			check(
				mixer.environment.stream == mixer.clip(Mixer.AMBIENCE[C.MAPS[sim.field.index].region]),
				"Match ambience"
			)
	for key in ["claim", "mine"]:
		var takes := {}
		for i in 3:
			takes[mixer.response("engineer" if key == "claim" else "miner", key)] = true
		check(takes.size() == 3, "Three context takes")
	var m := Match.new(2, 3, 0, -1)
	mixer.choice = 0
	for map in [3, 4]:
		mixer.begin_match(Match.new(map, 0, 3, -1))
		check(Mixer.TITLES[mixer.song + 1] == ["Undertow", "Breakneck"][map - 3], "Large map opener")
	mixer.begin_match(m)
	check(Mixer.TITLES[mixer.song + 1] == "Holdfast", "North Pass opens with Holdfast in Auto mix")
	var ref := m.add("refinery", 0, Vector2i(20, 50))
	check(mixer.notice_key("warning", "Base under attack", ref.pos, m) == "refinery_hit", "Refinery alert")
	check(mixer.notice_key("restored", "Bridge open", ref.pos, m) == "bridge_open", "Bridge report")
	check(
		mixer.notice_key("units/infantry_ready", "Airport reinforcements", ref.pos, m) == "reinforce",
		"Drop report"
	)
	var plane := m.add("jet", 1, m.players[1].home)
	plane.altitude = 1.
	mixer.observe(m)
	check(not mixer.aircraft_present, "No radio through fog")
	plane.pos = Vector2(m.players[0].home)
	mixer.observe(m)
	check(mixer.aircraft_present, "Enemy air contact")
	if DisplayServer.get_name() == "headless":
		return
	var before := mixer.song
	var length := mixer.music.stream.get_length()
	var tail := mixer.rotation_gain(length - .25, length)
	check(tail > 0. and tail < .5 and mixer.song == before, "Fade the last chord before rotating")
	check(mixer.rotation_gain(length - .01, length) == 1., "Start new downbeat at full gain")
	var next := (before + 1) % Mixer.SONGS.size()
	check(mixer.song == next and mixer.music.stream == mixer.clip(Mixer.SONGS[next][0]), "Next song")
	check(mixer.calm.stream == mixer.clip(Mixer.SONGS[next][1]), "Change both arrangements together")
	for i in range(2, Mixer.SONGS.size() + 1):
		length = mixer.music.stream.get_length()
		mixer.rotation_gain(length - .01, length)
		var pair: Array = Mixer.SONGS[(before + i) % Mixer.SONGS.size()]
		check(
			mixer.music.stream == mixer.clip(pair[0]) and mixer.calm.stream == mixer.clip(pair[1]),
			"Auto mix rotates paired songs"
		)
	check(mixer.music.playing and mixer.calm.playing and mixer.environment.playing, "Parallel arrangements")
	check(mixer.radio.stream == mixer.clip("pact/air_contact"), "Pact radio")
	mixer.say("critical", 4)
	check(mixer.radio.stream == mixer.clip("pact/critical"), "HQ warning priority")
	mixer.say("move1", 0)
	mixer.say("move2", 0)
	check(mixer.pending == "move2", "Latest acknowledgement replaces previous one")
	mixer.radio.stop()
	mixer._process(.1)
	check(mixer.radio.stream == mixer.clip("move2"), "Pending acknowledgement plays")
	mixer.say("critical", 4)
	check(mixer.radio.stream == mixer.clip("move2"), "Same alert cooldown")
	var area := Rect2(0, 0, 1336, 900)
	mixer.distant(Vector2(-100, 450), area, 10.)
	check(mixer.far_buses.size() == 3 and mixer.effects[0].bus == mixer.far_buses[0], "Distant artillery pans left")
	var far := AudioServer.get_bus_index(mixer.far_buses[0])
	check(AudioServer.get_bus_effect(far, 0) is AudioEffectLowPassFilter, "Muffled distant blast")
	mixer.distant(Vector2(1450, 450), area, 40.)
	check(not mixer.effects[1].playing, "Distant artillery cutoff")
	mixer.spatial("fire/armour", Vector2(25, 450), area, -4.)
	mixer.spatial("fire/armour", Vector2(1300, 450), area, -4.)
	check(mixer.shots[0].bus != mixer.shots[1].bus and mixer.shots[0].playing, "Stereo positioning")
	mixer._process(1.5)
	check(mixer.intensity == 1. and mixer.music.volume_linear > mixer.calm.volume_linear, "Combat transition")
	mixer._process(20.)
	check(
		mixer.intensity == 0. and mixer.calm.volume_linear > mixer.music.volume_linear,
		"Return to construction"
	)
	# Compare songs at the same gain after the previous radio line has released.
	mixer.radio.stop()
	mixer._process(1.)
	var at_rest := mixer.calm.volume_linear
	mixer.intensity = .5
	mixer._process(0.)
	check(is_equal_approx(mixer.music.volume_linear, mixer.calm.volume_linear), "Matched levels at halfway")
	check(
		mixer.music.volume_linear + mixer.calm.volume_linear < at_rest * 1.08,
		"No boost from shared instruments"
	)
	for i in Mixer.SONGS.size():
		mixer.choice = i + 1
		mixer.begin_match(m)
		await create_timer(.08).timeout
		mixer._process(.1)
		check(mixer.music.stream == mixer.clip(Mixer.SONGS[i][0]), "Selected combat mix")
		check(mixer.calm.stream == mixer.clip(Mixer.SONGS[i][1]), "Selected construction mix")
		check(
			is_equal_approx(mixer.calm.volume_linear, at_rest), "Equal gain across construction arrangements"
		)
	mixer.radio.stop()
	mixer.pending = ""
	plane.altitude = 0.  # A fresh enemy air contact takes priority over a field report.
	var tank := m.add("armour", 0, m.players[0].home)
	tank.hp = tank.max_hp * .3
	tank.last_hit = m.tick
	mixer.observe(m)
	check(mixer.radio.stream in [mixer.clip("units/report_hull"), mixer.clip("units/report_hull2")], "Hull report")
	mixer.radio.stop()
	mixer.observe(m)
	check(not mixer.radio.playing, "One squad report per cooldown")
	mixer.end_match(0)
	check(
		mixer.track == "all_clear" and not mixer.calm.playing and not mixer.environment.playing,
		"Victory ending"
	)
	mixer.end_match(1)
	check(mixer.track == "blackout" and mixer.radio.stream == mixer.clip("pact/defeat"), "Defeat ending")
	mixer.score("cold_iron")
	check(mixer.announcer == "" and mixer.music.playing, "Return to title")
	length = mixer.music.stream.get_length()
	mixer.rotation_gain(length - .12, length)
	mixer.rotation_gain(.04, length)
	check(mixer.music.stream == mixer.clip(Mixer.MENU[1]), "Rotate menu if playback wrapped between frames")
	for i in range(2, Mixer.MENU.size() + 1):
		length = mixer.music.stream.get_length()
		mixer.rotation_gain(length - .01, length)
		check(mixer.music.stream == mixer.clip(Mixer.MENU[i % Mixer.MENU.size()]), "Full menu rotation")


func run() -> void:
	var buses := AudioServer.bus_count
	root.add_child(mixer)
	mixer.volumes = {"Music": .5, "Radio": .6, "Effects": .5}
	# Keep phase and ducking checks deterministic while the audio driver drains
	# the queue between simulated match changes.
	mixer.set_process(false)
	await checks()
	await create_timer(.15).timeout
	mixer.shutdown()
	root.remove_child(mixer)
	mixer.queue_free()
	await create_timer(.5).timeout
	check(AudioServer.bus_count == buses, "Release field buses")
	print("Audio test failures ", failures)
	quit(1 if failures else 0)
