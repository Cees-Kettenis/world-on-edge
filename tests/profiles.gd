extends SceneTree
## Run with godot --headless --script tests/profiles.gd
const Profile = preload("res://game/simulation/profile.gd")
const C = Profile.C
const E = preload("res://game/simulation/entity.gd")
const Base = preload("res://game/simulation/base.gd")
var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _initialize() -> void:
	var path := "user://profile-test-%d.json" % OS.get_process_id()
	var custom := {
		"cost": {"infantry": 123},
		"seconds": {"infantry": 2},
		"health": {"infantry": 119, "hall": 990},
		"damage": {"infantry": 11},
		"range": {"infantry": 3.5},
		"speed": {"infantry": 2.45},
	}
	check(Profile.load_local(path).is_empty() and Profile.current().is_empty(), "Bundled start")
	check(Profile.validate(Profile.DEFAULTS).is_empty(), "Bundled values pass validation")
	for key in Profile.PRESETS:
		check(Profile.load_profile(key).is_empty(), "Load preset " + key)
		check(Profile.label() == key.capitalize(), "Preset name")
		check(Profile.current() == Profile.preset(key), "No values carried over from previous preset")
	check(Profile.save_local(custom, path).is_empty(), "Save scratch profile")
	check(Profile.current() == custom and Profile.label() == "Custom", "Save active values")
	Profile.reset()
	check(C.COST.infantry == C.DEFAULT_COST.infantry and Profile.current().is_empty(), "LAN reset")
	check(Profile.load_local(path).is_empty(), "Read valid file")
	check(Profile.current() == custom and C.COST.infantry is int, "Restore profile and JSON types")
	var base := Base.new(0, 0, Vector2i.ZERO)
	base.counts = {"barracks": 1}
	check(base.queue("infantry") and base.current(2).total == 2 * Base.HZ * 2, "Build time")
	for i in 2 * Base.HZ:
		base.advance({"tick": i})
	check(base.cash == C.STARTING_CREDITS - 123, "Queue charged the new price")
	var unit := E.new(1, "infantry", 0, Vector2i.ZERO)
	check(unit.max_hp == 119 and unit.speed == 2.45 and unit.damage() == 11, "Unit values")
	check(E.new(2, "hall", -1, Vector2i.ZERO).max_hp == 990, "Shelter values")
	for invalid in [
		{"cost": {"infantry": 1}, "damage": {"armour": -1}},
		{"seconds": {"guard": 1.5}},
		{"damage": {"power": 2}},
		{"speed": {"armour": NAN}},
		{"speed": {"armour": "fast"}},
		{"range": {"infantry": 99}},
		{"health": {"hq": false}},
		{"cost": null},
		{"unknown": {}}
	]:
		check(not Profile.save_local(invalid, path).is_empty(), "Reject invalid data")
		check(Profile.current() == custom, "No partial application")
	check(Profile.load_local(path).is_empty() and Profile.current() == custom, "Saved data intact")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("bad-json")
	file.close()
	check(not Profile.load_local(path).is_empty() and Profile.current().is_empty(), "Corrupt local fallback")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Balance presets, file round trip, simulation and invalid edits. Failures ", failures)
	quit(1 if failures else 0)
