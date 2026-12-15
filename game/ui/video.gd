extends RefCounted
## Local display preferences are never sent to other players or stored in replays.
const FILE := "user://display.cfg"
static var quality := {"effects": 1, "shadows": 1, "vegetation": 1, "animation": 1}
static var hud := 2


static func restore() -> void:
	var config := ConfigFile.new()
	if config.load(FILE) != OK:
		return
	for key in quality:
		quality[key] = clampi(int(config.get_value("quality", key, 1)), 0, 2)
	hud = clampi(int(config.get_value("interface", "scale", 2)), 0, 2)


static func save() -> Error:
	var config := ConfigFile.new()
	for key in quality:
		config.set_value("quality", key, quality[key])
	config.set_value("interface", "scale", hud)
	return config.save(FILE)
