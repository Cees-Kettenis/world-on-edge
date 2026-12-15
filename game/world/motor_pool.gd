extends "res://game/world/details.gd"
## Procedural miniature vehicles. Reuse geometry across units and rotate parts independently.
const C = preload("res://game/catalog.gd")
const E = preload("res://game/simulation/entity.gd")
const TRACK = Color("272934")
const EDGE = Color("8e907e")
const STEEL = Color("595f60")
const GLASS = Color("233947")


func finish(key: String) -> ArrayMesh:
	surface.index()
	meshes[key] = surface.commit()
	return meshes[key]


func slab(pos: Vector3, w: float, l: float, h: float, c: Color, slope := .85):
	# Two chamfered rings form a sloping hull. Per-face normals keep panels crisp.
	var rim := [
		Vector2(-.68, -1),
		Vector2(.68, -1),
		Vector2(1, -.64),
		Vector2(1, .64),
		Vector2(.68, 1),
		Vector2(-.68, 1),
		Vector2(-1, .64),
		Vector2(-1, -.64)
	]
	for i in 8:
		var a: Vector2 = rim[i] * Vector2(w, l) * .5
		var b: Vector2 = rim[(i + 1) % 8] * Vector2(w, l) * .5
		var lo := Vector3(a.x, 0, a.y)
		var next := Vector3(b.x, 0, b.y)
		var top := lo * slope + Vector3.UP * h
		var other := next * slope + Vector3.UP * h
		surface.set_color(c)
		surface.set_normal((top - lo).cross(next - lo).normalized())
		for point in [lo, top, next, top, other, next]:
			surface.add_vertex(pos + point)
		surface.set_normal(Vector3.UP)
		for point in [Vector3.UP * h, other, top]:
			surface.add_vertex(pos + point)


func part(kind: String, paint: Color, east: bool, turret := false) -> ArrayMesh:
	var key := kind + paint.to_html() + str(east) + str(turret)
	if meshes.has(key):
		return meshes[key]
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	var body := Color("888674") if east else Color("71816d")
	if kind == "sentinel":
		body = Color("6c7b84")
	if kind == "mammoth":
		body = Color("82735c")
	var armour := C.archetype(kind) == "armour"
	if turret:
		slab(Vector3.ZERO, .78, 1.01, .24, body, .69 if east else .81)
		slab(Vector3(0, .23, -.06), .58, .74, .04, body.lightened(.18))
		box(Vector3(0, .125, -.46), Vector3(.62, .16, .23), STEEL)
		box(Vector3(0, .175, -.47), Vector3(.63, .054, .25), paint)
		slab(Vector3(.13, .27, -.13), .24, .26, .046, TRACK)
		slab(Vector3(.13, .31, -.13), .21, .23, .03, EDGE)
		box(Vector3(-.19, .318, .08), Vector3(.14, .12, .18), STEEL)
		box(Vector3(-.19, .34, .179), Vector3(.099, .051, .023), Color("71ceee"))
		box(Vector3(.25, .475, -.32), Vector3(.014, .5, .014), TRACK)
		for i in 2 if kind == "mammoth" else 1:
			var x := 0. if kind != "mammoth" else (-.095 if i == 0 else .095)
			box(Vector3(x, .15, .86), Vector3(.066, .067, 1.18), STEEL)
			for z in [.49, .61, 1.26, 1.425]:
				box(Vector3(x, .15, z), Vector3(.092, .091, .061), TRACK if z > 1.4 else EDGE)
			box(Vector3(x, .15, .51), Vector3(.14, .144, .26), body)
		return finish(key)
	var miner := kind == "miner"
	var length := 1.62 if armour else (1.84 if miner else 1.53)
	slab(Vector3(0, .12, 0), .99, length, .26, body.darkened(.31))
	slab(Vector3(0, .33, 0), 1.03, length, .18, body, .82)
	for sign_x in [-1., 1.]:
		var x: float = sign_x * .444
		if armour:
			box(Vector3(x, .178, 0), Vector3(.25, .31, 1.48), TRACK)
			for i in 7:
				box(Vector3(x * 1.256, .164, -.63 + i * .21), Vector3(.053, .178, .17), STEEL)
				box(Vector3(x * 1.32, .164, -.63 + i * .21), Vector3(.018, .08, .08), EDGE)
			for i in 5:
				box(Vector3(x, .361, -.62 + i * .31), Vector3(.266, .166, .291), body.lightened(.045 * i))
			box(Vector3(x, .44, 0), Vector3(.249, .046, 1.59), body)
		else:
			for z in [-.55, -.18, .51]:
				slab(Vector3(x, .004, z), .235, .34, .32, TRACK, 1.)
				box(Vector3(x * 1.263, .15, z), Vector3(.037, .166, .17), STEEL)
		box(Vector3(x * .93, .418, length * .48), Vector3(.111, .075, .072), Color("ffe6a4"))
		box(Vector3(x, .464, .25), Vector3(.241, .028, .246), paint)
		box(Vector3(x, .318, -length * .48), Vector3(.11, .065, .076), Color("e44931"))
	if armour:
		for i in 7:
			box(Vector3(0, .515, -.69 + i * .044), Vector3(.59, .028, .024), TRACK)
		box(Vector3(0, .507, .544), Vector3(.43, .035, .092), paint)
	else:
		var cab := Color("e3a13c") if miner else body
		var z := .54 if miner else .34
		box(Vector3(0, .51, z), Vector3(.82, .18, .49), cab)
		box(Vector3(0, .68, z), Vector3(.76, .187, .418), GLASS)
		for x in [-.362, 0., .362]:
			box(Vector3(x, .68, z + .208), Vector3(.034, .18, .021), cab)
		box(Vector3(0, .795, z), Vector3(.822, .068, .492), cab)
		box(Vector3(0, .832, z), Vector3(.34, .013, .437), paint)
		if miner:
			for x in [-.452, .452]:
				box(Vector3(x, .586, -.286), Vector3(.088, .277, 1.071), cab)
				for i in 5:
					box(Vector3(x * 1.1, .573, -.732 + i * .22), Vector3(.029, .28, .035), body)
			box(Vector3(0, .591, -.818), Vector3(.94, .254, .053), paint)
		else:
			slab(Vector3(0, .5, -.316), .82, .657, .172, body)
			box(Vector3(0, .677, -.316), Vector3(.49, .04, .32), STEEL)
	return finish(key)


func fit(view: MeshInstance3D, u: E, paint: Color, east: bool):
	view.mesh = part(u.kind, paint, east)
	var module := MeshInstance3D.new()
	module.name = "Assembly"
	if C.archetype(u.kind) == "armour":
		module.mesh = part(u.kind, paint, east, true)
		module.position.y = .5
	else:
		module.mesh = model("rubble")
		module.position = Vector3(0, .53, -.29)
		module.scale = Vector3(.7, 1.45, .84)
	view.add_child(module)
	view.set_meta("solid", true)


func animate(view: MeshInstance3D, u: E, heading: float, time: float, alpha: float):
	var module := view.get_node("Assembly") as MeshInstance3D
	var travel := u.stride - u.pos.distance_to(u.previous) * (1. - alpha)
	var rolling := clampf(u.ground_speed / u.speed, 0., 1.)
	var pitch := (
		sin(travel * 7.) * .021 * rolling
		+ clampf((u.pos.distance_to(u.previous) - u.last_step.length()) * .85, -.07, .07)
	)
	view.rotation = Vector3(pitch, PI * .5 - heading, cos(travel * 3.8) * rolling * .022)
	if u.kind == "miner":
		module.visible = u.cargo > 0 or time * 20 - u.unloaded < 11
		var load_level := (
			clampf(u.cargo / 400., .1, 1.)
			if u.cargo
			else clampf(1. - (time * 20 - u.unloaded) / 11., .01, 1.)
		)
		module.scale.y = load_level * 1.67
		module.rotation.x = 0. if u.cargo else (1. - load_level) * .51
	else:
		var since := time * 20 - u.fired
		var look := lerp_angle(u.last_aim, u.aim, alpha)
		module.rotation.y = heading - look
		module.position = (
			Vector3(0, .5, 0)
			- (
				Vector3(sin(module.rotation.y), 0, cos(module.rotation.y))
				* .072
				* sin(PI * clampf(since / 6., 0., 1.))
			)
		)
