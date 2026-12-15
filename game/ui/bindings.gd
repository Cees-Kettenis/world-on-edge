extends RefCounted
## Per-device preferences kept independent of match, LAN and replay settings.
const PATH := "user://controls.cfg"
const ACTIONS := {
	KEY_Q: "Base buildings",
	KEY_W: "Sites and defences",
	KEY_E: "Troops",
	KEY_R: "Vehicles",
	KEY_Y: "Aircraft",
	KEY_D: "Deploy / unload",
	KEY_A: "National ability",
	KEY_S: "Stop",
	KEY_G: "Guard",
	KEY_X: "Scatter",
	KEY_T: "Matching units",
	KEY_P: "All units",
	KEY_K: "Repair",
	KEY_L: "Sell",
	KEY_Z: "Route",
	KEY_H: "Home base",
	KEY_SPACE: "Last alert",
	KEY_F: "Follow"
}
var keys := {}
var classic := false
var edge := true
var pan_speed := 100
var acceleration := 100
var zoom_speed := 100


func _init() -> void:
	reset()
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	classic = bool(cfg.get_value("controls", "classic", false))
	edge = bool(cfg.get_value("controls", "edge", true))
	for field in ["pan_speed", "acceleration", "zoom_speed"]:
		set(field, clampi(int(cfg.get_value("camera", field, 100)), 25, 200))
	var loaded := {}
	for action in ACTIONS:
		var key := int(cfg.get_value("keys", str(action), action))
		if not allowed(key) or loaded.has(key):
			return
		loaded[key] = action
	keys = loaded


func reset() -> void:
	classic = false
	edge = true
	pan_speed = 100
	acceleration = 100
	zoom_speed = 100
	keys.clear()
	for action in ACTIONS:
		keys[action] = action


func save() -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("controls", "classic", classic)
	cfg.set_value("controls", "edge", edge)
	for field in ["pan_speed", "acceleration", "zoom_speed"]:
		cfg.set_value("camera", field, get(field))
	for key in keys:
		cfg.set_value("keys", str(keys[key]), key)
	return cfg.save(PATH)


func order_label() -> String:
	return "Left-click" if classic else "Right-click"


func name_for(action: int) -> String:
	var mapped = keys.find_key(action)
	return OS.get_keycode_string(mapped if mapped != null else action)


func allowed(key: int) -> bool:
	return key == KEY_SPACE or (KEY_A <= key and key <= KEY_Z)


func assign(action: int, key: int) -> bool:
	if not allowed(key) or not ACTIONS.has(action):
		return false
	var old = keys.find_key(action)
	if keys.has(key):
		keys[old] = keys[key]
	else:
		keys.erase(old)
	keys[key] = action
	return true


func resolve(key: int) -> int:
	# Numeric groups, camera bookmarks, arrows and system keys stay reserved.
	return keys.get(key, KEY_NONE) if allowed(key) else key
