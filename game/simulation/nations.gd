extends RefCounted
## National starting traits attach to the unit once. Powered facilities are
## checked by the owner each tick, so a power cut immediately ends their bonus.
const C = preload("res://game/catalog.gd")
const E = preload("res://game/simulation/entity.gd")
const SCOUT_SIGHT := {"ranger": 15, "spotter": 22, "outrider": 13, "vaquero": 15}

# Each row lists the matchups that differ from base damage. Civilian
# buildings count as structures, including when a squad is inside one.
const VERSUS := {
	"infantry": {"armour": .40, "scout": .65},
	"pathfinder": {"armour": .35, "scout": .65},
	"guard": {"foot": 1.15, "armour": .55},
	"breaker": {"foot": .3, "armour": 1.85, "scout": 1.2, "structure": .6},
	"scout": {"foot": 1.4, "armour": .5, "structure": .65},
	"armour": {"scout": 1.25},
	"sentinel": {"armour": 1.3, "scout": 1.25},
	"mammoth": {"structure": 1.3},
	"vaquero": {"scout": 1.45, "armour": .55, "structure": .65},
}


static func setup(unit: E, nation: int) -> void:
	unit.sight = SCOUT_SIGHT.get(unit.kind, unit.sight)
	match nation:
		C.Country.USA:
			if unit.kind in C.FLYERS:
				unit.speed *= 1.10
		C.Country.GERMANY:
			if C.archetype(unit.kind) == "armour":
				unit.max_hp *= 1.10
		C.Country.UK:
			if unit.kind in ["scout", "drone"]:
				unit.sight += 3
		C.Country.RUSSIA:
			if unit.kind in ["factory", "refinery"]:
				unit.max_hp *= 1.15
		C.Country.NORTH_KOREA:
			if unit.kind in C.DEFENCES:
				unit.max_hp *= 1.20
		C.Country.MEXICO:
			if unit.kind in ["engineer", "miner"]:
				unit.speed *= 1.15
	unit.hp = unit.max_hp


static func category(target: E) -> String:
	if not target.mobile:
		return "structure"
	if C.is_infantry(target.kind):
		return "foot"
	if target.kind == "carrier":
		return "armour"
	return C.archetype(target.kind)


static func damage(attacker: E, target: E) -> float:
	var amount := attacker.damage()
	if target.altitude > 0:
		return amount if attacker.kind in ["skyguard", "jet"] else amount * .4
	if attacker.kind == "warden" and attacker.aboard:
		amount *= 1.25
	var key := attacker.kind if VERSUS.has(attacker.kind) else C.archetype(attacker.kind)
	if VERSUS.has(key):
		amount *= VERSUS[key].get(category(target), 1.)
	return amount
