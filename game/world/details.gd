extends RefCounted
## Small solid props share a vertex-colour material. Each type is baked once,
## then repeated through the landscape batches or placed on destroyed sites.
const FACES := [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]
const NORMALS := [Vector3.BACK, Vector3.FORWARD, Vector3.UP, Vector3.DOWN, Vector3.RIGHT, Vector3.LEFT]
var meshes := {}
var surface := SurfaceTool.new()
var material := StandardMaterial3D.new()


func _init() -> void:
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = .78
	material.cull_mode = BaseMaterial3D.CULL_DISABLED


func box(at: Vector3, size: Vector3, tint: Color, basis := Basis.IDENTITY) -> void:
	var points := PackedVector3Array()
	for i in 8:
		var corner := Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1) - Vector3.ONE * .5
		points.append(at + basis * (size * corner))
	for i in FACES.size():
		for n in [0, 1, 2, 0, 2, 3]:
			surface.set_color(tint)
			surface.set_normal(basis * -NORMALS[i])
			surface.add_vertex(points[FACES[i][n]])


func model(kind: String) -> ArrayMesh:
	if meshes.has(kind):
		return meshes[kind]
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	if kind == "planter":
		box(Vector3(0, .083, 0), Vector3(1.15, .16, .42), Color("beac91"))
		box(Vector3(0, .167, 0), Vector3(1.05, .035, .35), Color("6c4937"))
		for i in 5:
			box(
				Vector3(-.4 + i * .2, .26, 0),
				Vector3(.24, .16 + .05 * sin(i * 2.), .26),
				Color("657632"),
				Basis(Vector3.UP, i * .59)
			)
			box(
				Vector3(-.4 + i * .2, .345 + .025 * sin(i * 2.), .04),
				Vector3(.13, .054, .13),
				Color("e5813d") if i % 2 else Color("ede1a6")
			)
	elif kind == "bench":
		for x in [-.29, .29]:
			box(Vector3(x, .11, 0), Vector3(.06, .22, .24), Color("475254"))
			box(Vector3(x, .28, -.115), Vector3(.04, .21, .04), Color("475254"))
		for i in 3:
			box(Vector3(0, .23, .085 * (i - 1)), Vector3(.84, .038, .072), Color("a06d44"))
		box(Vector3(0, .35, -.1), Vector3(.84, .1, .036), Color("ae8053"))
	elif kind == "wreck":
		var lean := Basis(Vector3.RIGHT, -.13)
		box(Vector3(0, .12, 0), Vector3(1.4, .18, .77), Color("483931"), lean)
		for side in [-1, 1]:
			box(Vector3(.09 * side, .09, .42 * side), Vector3(1.47, .14, .14), Color("252527"))
		box(Vector3(-.19, .29, .08), Vector3(.58, .19, .55), Color("393330"), Basis(Vector3.UP, -.5))
		box(Vector3(.26, .27, .33), Vector3(.84, .06, .065), Color("242328"), Basis(Vector3.UP, -.5))
		for i in 4:
			box(Vector3(-.47 + .26 * i, .22, -.22), Vector3(.075,.045,.17), Color("8e4929"), lean)
	else:
		debris()
	surface.index()
	meshes[kind] = surface.commit()
	return meshes[kind]


func debris() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 97
	for i in 61:
		var distance := .61 * sqrt(rng.randf())
		var p := Vector2.from_angle(rng.randf() * TAU) * distance
		var beam := i % 7 == 0
		var height := rng.randf_range(.02, .17) * (1. - distance)
		var colour: Color = [Color("645c57"), Color("989185"), Color("6d4c3e"), Color("3a3636")][i % 4]
		var span := Vector3(.048, .04, .38) if beam else Vector3(.13, height, .14)
		var orientation := Basis.from_euler(
			Vector3(rng.randf_range(-.42, .42), i * 2.7, rng.randf_range(-.56, .56))
		)
		box(Vector3(p.x, height * .5, p.y), span, Color("464349") if beam else colour, orientation)
