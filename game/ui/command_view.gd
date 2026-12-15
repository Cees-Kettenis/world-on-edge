extends Node3D
## Attract scene uses the same vehicles, terrain, flight model and animation as a match.
const World = preload("res://game/world/battlefield.gd")
var field := World.new()
var sim := World.Match.new(0, 0, 3, -1)
var elapsed := 0.
var patrol := []
var jet
var shade := GradientTexture2D.new()


func _ready():
	add_child(field)
	sim.deploy(0)
	sim.deploy(1)
	for row in [
		["power", 10, 43],
		["power", 13, 42],
		["power", 16, 42],
		["power", 20, 42],
		["barracks", 11, 49],
		["radar", 19, 51],
		["factory", 19, 46],
		["refinery", 15, 45],
		["airfield", 23, 46],
		["ops", 22, 53],
		["post", 28, 52],
		["skywatch", 12, 54]
	]:
		sim.add(row[0], 0, Vector2i(row[1], row[2]))
	for i in 2:
		var miner = sim.spawn(sim.find(0, "refinery"), "miner")
		if miner:
			sim.work(miner)
	for i in 9:
		patrol.append(sim.add("armour" if i < 3 else "infantry", 0, Vector2i(11 + i, 53 + i % 2)))
	jet = sim.spawn(sim.find(0, "airfield"), "jet")
	sim.spawn(sim.find(0, "airfield"), "transport")
	for i in 54:
		sim.step()
	field.quality = preload("res://game/ui/video.gd").quality.duplicate()
	field.life.sunset = true
	field.setup(sim)
	field.zoom = 2.04
	field.target_zoom = field.zoom
	shade.gradient = Gradient.new()
	shade.gradient.offsets = PackedFloat32Array([0., .24, .61, 1.])
	shade.gradient.colors = PackedColorArray(
		[Color("050e18ff"), Color("08131dee"), Color("09152544"), Color("15202a17")]
	)
	shade.fill_to = Vector2.RIGHT
	shade.width = 512
	_process(0.)


func _process(delta):
	elapsed += minf(.18, delta)
	while elapsed >= .05:
		sim.step()
		elapsed -= .05
		if sim.tick % 20 == 0:
			for i in patrol.size():
				var unit = patrol[i]
				if unit.action == "idle":
					sim.order(unit, "move", Vector2i(30 if unit.pos.x < 20 else 8, 52 + i % 3))
			if jet.action == "idle":
				sim.order(jet, "move", Vector2i(38, 29))
			elif jet.altitude > 2 and jet.pos.y < 36:
				sim.Flight.recall(sim, jet)
	var t: float = sim.tick * .0025
	field.focus = Vector2(14 + cos(t) * 3.3, 54 + sin(t) * 2)
	field.orient()
	field.sync(elapsed * 20.)
