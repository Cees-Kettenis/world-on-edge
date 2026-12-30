extends RefCounted
## Only value arrays cross the native worker boundary. Indices refer to the
## exact entity order at the start of this tick, including neutral entries.
const E = preload("res://game/simulation/entity.gd")
const Field = preload("res://game/simulation/field.gd")
const FALLBACK := -2
var native = ClassDB.instantiate("FrontCombat") if ClassDB.class_exists("FrontCombat") else null
var parallel := true
var picks := PackedInt32Array()
var has_aircraft := false
var tanks: Array[E] = []
var movers: Array[E] = []
var positions := PackedVector2Array()
var bodies := PackedVector4Array()
var tags := PackedInt32Array()
var ranges := PackedFloat64Array()


func _init() -> void:
	# Older editor builds used a terrain mask for separate(). Use the
	# portable rules until their local extension is rebuilt.
	if native and not native.has_method("visibility"):
		native = null


func prepare(all: Array, teams: PackedInt32Array, vision: Array, size: int) -> void:
	picks.clear()
	tanks.clear()
	has_aircraft = false
	if not native or all.size() < 128:
		return
	bodies.resize(all.size())
	tags.resize(all.size())
	ranges.resize(all.size())
	for i in all.size():
		var u: E = all[i]
		if u.combat_row(i, bodies, tags, ranges, tanks):
			has_aircraft = true
	picks = native.acquire(bodies, ranges, tags, teams, vision, size, parallel)


func can_batch_pushes() -> bool:
	if not picks:
		return false
	for tank in tanks:
		if tank.target:
			return false
	return true


func separate(field: Field) -> void:
	var pushed: PackedVector2Array = native.separate(positions, field.grid, field.size)
	for i in movers.size():
		movers[i].pos = pushed[i]
	movers.clear()
	positions.clear()
