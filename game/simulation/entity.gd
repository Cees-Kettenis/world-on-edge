extends RefCounted
const C = preload("res://game/catalog.gd")
const MAX_QUEUED_ORDERS := 128
var id: int
var kind: String
var side: int
var pos: Vector2
var previous: Vector2
var last_step := Vector2.ZERO
var previous_bank := 0.
var bounds: Rect2i
var hp: float
var max_hp: float
var seen := [false, false, false, false, false, false, false, false]
var mobile: bool
var garrison: bool
var site: bool
var captured_tick := 0
var deposit: bool
var speed: float
var sight: float
var aim := 0.
var last_aim := 0.
var aim_goal := 0.
var fired := -1000
var unloaded := -1000
var exit_tick := -1000
var reversing := false
var heading := 0.0
var previous_heading := 0.0
var altitude := 0.0
var previous_altitude := 0.0
var bank := 0.0
var flight_speed := 0.0
var ground_speed := 0.0
var rounds := 3
var home_id := 0
var bay := -1
var taxi_out := false
var stride := 0.0
var action := "idle"
var target := 0
var destination := Vector2i(-1, -1)
var route := PackedVector2Array()
var cursor := 0
var path_revision := 0
var waypoints: Array[Vector2i] = []
var queued_orders: Array[Dictionary] = []
var final_facing := Vector2i.ZERO
var pace := 0.0
var rally := Vector2i(-1, -1)
var timer := 0
var cooldown := 0
var combat_kills := 0
var rank := 0
var promoted_tick := -1
var last_hit := -1000
var cargo := 0
var field_id := 0
var passengers: Array[int] = []
var aboard := 0
var placed_tick := -1
var drop_tick := -1
var free_build := false
var repairing := false


func _init(number: int, type: String, owner: int, cell: Vector2i) -> void:
	id = number
	kind = type
	side = owner
	site = type in C.SITES or type == "depot"
	garrison = type in C.GARRISONS
	deposit = C.ORE_LOAD.has(type)
	mobile = C.SPEED.has(type)
	var size: Vector2i = C.SIZE.get(kind, Vector2i.ONE)
	bounds = Rect2i(cell, size)
	pos = Vector2(cell) + Vector2(size - Vector2i.ONE) * .5
	previous = pos
	max_hp = C.HEALTH.get(type, 750)
	hp = max_hp
	speed = C.SPEED.get(type, 0)
	sight = 17 if type in ["hq", "mcv", "drone"] else (13 if type == "scout" else 9)
	if type == "lookout":
		sight = C.LOOKOUT_SIGHT
	elif type == "pathfinder":
		sight = 19
	if type == "drone":
		altitude = 1.62
		previous_altitude = altitude
	if deposit:
		cargo = C.ORE_RESERVE[kind]


func cell() -> Vector2i:
	return Vector2i(pos.round())


func damage() -> float:
	return C.DAMAGE[kind] * (1.0 + C.RANKS[rank].bonus / 100.0)


func record_kill(tick: int) -> void:
	combat_kills += 1
	if rank + 1 < C.RANKS.size() and combat_kills >= C.RANKS[rank + 1].kills:
		rank += 1
		promoted_tick = tick


func stop() -> void:
	action = "idle"
	ground_speed = 0.0
	target = 0
	route.clear()
	cursor = 0
	waypoints.clear()
	queued_orders.clear()
	final_facing = Vector2i.ZERO
	pace = 0.
	timer = 0
	destination = Vector2i(-1, -1)


func distance(point: Vector2) -> float:
	if mobile:
		return pos.distance_to(point)
	return point.distance_to(point.clamp(Vector2(bounds.position), Vector2(bounds.end - Vector2i.ONE)))
