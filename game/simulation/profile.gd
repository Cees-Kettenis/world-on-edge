extends RefCounted
## Load a complete set of overrides between matches. No configuration is read
## during simulation, and each set starts with the shipped catalog values.
const C = preload("res://game/catalog.gd")
const LOCAL := "user://balance.override.json"
const PRESETS := ["standard", "quick", "resilient"]
const DEFAULTS := {
	"cost": C.DEFAULT_COST,
	"seconds": C.DEFAULT_SECONDS,
	"health": C.DEFAULT_HEALTH,
	"damage": C.DEFAULT_DAMAGE,
	"range": C.DEFAULT_RANGE,
	"speed": C.DEFAULT_SPEED,
}
# Sight, range checks and movement operate in cells at 20 ticks per second.
const LIMITS := {
	"cost": [1, 9999],
	"seconds": [1, 300],
	"health": [1, 9999],
	"damage": [1, 1000],
	"range": [1.0, 9.0],
	"speed": [0.5, 10.0],
}
static var _label := "Standard"


static func label() -> String:
	return _label


static func preset(key: String) -> Dictionary:
	var changes := {}
	if key == "quick":
		for kind in C.DEFAULT_SECONDS:
			changes[kind] = maxi(1, roundi(C.DEFAULT_SECONDS[kind] * .75))
		return {"seconds": changes}
	if key == "resilient":
		for kind in C.DEFAULT_HEALTH:
			if not C.DEFAULT_SPEED.has(kind):
				changes[kind] = roundi(C.DEFAULT_HEALTH[kind] * 1.25)
		return {"health": changes}
	return {}


static func expanded(changes: Dictionary) -> Dictionary:
	var data := DEFAULTS.duplicate(true)
	for key in changes:
		data[key].merge(changes[key], true)
	return data


static func modified(data: Dictionary) -> Dictionary:
	var changes := {}
	for key in data:
		for kind in data[key]:
			if data[key][kind] != DEFAULTS[key][kind]:
				if not changes.has(key):
					changes[key] = {}
				changes[key][kind] = data[key][kind]
	return changes


static func current() -> Dictionary:
	return modified(
		{
			"cost": C.COST,
			"seconds": C.SECONDS,
			"health": C.HEALTH,
			"damage": C.DAMAGE,
			"range": C.RANGE,
			"speed": C.SPEED
		}
	)


static func validate(data: Dictionary) -> String:
	for key in data:
		if not DEFAULTS.has(key) or not data[key] is Dictionary:
			return "Unknown or malformed balance table '%s'." % str(key)
		var bounds: Array = LIMITS[key]
		for kind in data[key]:
			if not DEFAULTS[key].has(kind):
				return "No %s value for '%s'." % [key, str(kind)]
			var n = data[key][kind]
			if not (n is int or n is float) or not is_finite(n) or n < bounds[0] or n > bounds[1]:
				return "%s %s must be between %s and %s." % [kind, key, bounds[0], bounds[1]]
			if bounds[0] is int and n != floor(n):
				return "%s %s must be a whole number." % [kind, key]
	return ""


static func apply(data: Dictionary) -> String:
	var error := validate(data)
	if error:
		return error
	# JSON numbers are floats. Restore integers for money and tick arithmetic.
	var values := expanded(data)
	for key in data:
		for kind in data[key]:
			if LIMITS[key][0] is int:
				values[key][kind] = int(data[key][kind])
			else:
				values[key][kind] = float(data[key][kind])
	C.COST = values.cost
	C.SECONDS = values.seconds
	C.HEALTH = values.health
	C.DAMAGE = values.damage
	C.RANGE = values.range
	C.SPEED = values.speed
	var changes := modified(values)
	_label = "Custom"
	for key in PRESETS:
		if changes == preset(key):
			_label = key.capitalize()
			break
	return ""


static func reset() -> void:
	apply({})


static func load_profile(name_or_path: String) -> String:
	if name_or_path in PRESETS:
		return apply(preset(name_or_path))
	var file := FileAccess.open(name_or_path, FileAccess.READ)
	if not file:
		return "Could not open the balance profile."
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return "Expected a JSON object with balance tables."
	return apply(json.data)


static func load_local(path := LOCAL) -> String:
	reset()
	return load_profile(path) if FileAccess.file_exists(path) else ""


static func save_local(data: Dictionary, destination := LOCAL) -> String:
	var error := validate(data)
	if error:
		return error
	var path := ProjectSettings.globalize_path(destination)
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not file:
		return "Could not create the balance file."
	file.store_string(JSON.stringify(modified(data), "  ") + "\n")
	file.flush()
	var failed := file.get_error() != OK
	file.close()
	if failed or DirAccess.rename_absolute(path + ".tmp", path) != OK:
		DirAccess.remove_absolute(path + ".tmp")
		return "Could not save the balance file."
	return apply(data)
