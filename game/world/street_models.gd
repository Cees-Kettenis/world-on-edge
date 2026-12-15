extends "res://game/world/details.gd"
## Shared meshes for street traffic and the parked vehicles in town squares.
const PAINT := [Color("973e32"), Color("306875"), Color("b27a37"), Color("52627d")]
const TRIM := Color("c0bdb0")
const RUBBER := Color("1e2025")
const GLASS := Color("223443")
const RED := Color("ac3525")
var walking := ShaderMaterial.new()


func street_mesh(kind: String, variant := 0) -> ArrayMesh:
	var key := kind + str(variant)
	if meshes.has(key):
		return meshes[key]
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind in ["crew", "civilian"]:
		if not walking.shader:
			walking.shader = preload("res://game/world/walk.gdshader")
		surface.set_material(walking)
		pedestrian(kind == "crew", variant)
	else:
		surface.set_material(material)
		car(kind, variant)
	surface.index()
	meshes[key] = surface.commit()
	return meshes[key]


# A series of rounded horizontal sections. Each row specifies the height,
# half width, rear and front distances along the vehicle's local Z axis.
func coachwork(rows: Array, tint: Color, radius: float) -> void:
	var previous := PackedVector3Array()
	for row in rows:
		var rim := PackedVector3Array()
		for i in 16:
			var corner := i / 4
			var angle := (corner + (i % 4) / 3.) * PI * .5
			var x: float = (row[1] - radius) * (1 if corner in [0, 3] else -1)
			var z: float = row[3] - radius if corner < 2 else row[2] + radius
			rim.append(Vector3(x + radius * cos(angle), row[0], z + radius * sin(angle)))
		if previous:
			for i in 16:
				var j := (i + 1) % 16
				var normal := (rim[i] - previous[i]).cross(previous[j] - previous[i]).normalized()
				surface.set_normal(normal)
				# Shade the lower sill and reflect the sky along the top of the glass.
				for v: Vector3 in [previous[i], previous[j], rim[i], rim[i], previous[j], rim[j]]:
					if tint == GLASS:
						var reflection := inverse_lerp(rows.front()[0], rows.back()[0], v.y)
						surface.set_color(tint.lerp(Color("76929e"), reflection * .87))
					else:
						surface.set_color(tint.darkened(.36 * (1. - smoothstep(.11, .28, v.y))))
					surface.add_vertex(v)
		previous = rim
	surface.set_color(tint)
	surface.set_normal(Vector3.UP)
	for i in range(1, 15):
		for j in [0, i, i + 1]:
			surface.add_vertex(previous[j])


# Ellipsoids with smooth normals, also used for the tyre and hub layers.
func oval(center: Vector3, size: Vector3, tint: Color, segments := 8) -> void:
	surface.set_color(tint)
	var prev := PackedVector3Array()
	for j in 7:
		var angle := PI * (j / 6. - .5)
		var ring := PackedVector3Array()
		for i in segments:
			var a := TAU * i / segments
			ring.append(Vector3(sin(angle), cos(angle) * cos(a), cos(angle) * sin(a)))
		if j:
			for i in segments:
				var n := (i + 1) % segments
				for v: Vector3 in [prev[i], ring[i], prev[n], prev[n], ring[i], ring[n]]:
					surface.set_normal((v / size).normalized())
					surface.add_vertex(center + v * size * .5)
		prev = ring


func car(kind: String, variant: int) -> void:
	var van := kind != "saloon"
	var paint: Color = Color("dad5bf") if van else PAINT[variant % PAINT.size()]
	var stripe := RED if kind == "rescue" else Color("347170")
	var height := .30 if van else .255
	var roof := .515 if van else .396
	var hood := .429 if van else .298
	var back := -.55 if van else -.374
	var front := .335 if van else .145
	var rear := -.524 if van else -.25
	coachwork([[.065, .195, -.52, .52], [.116, .239, -.578, .583]], RUBBER, .07)
	coachwork(
		[
			[.109, .231, -.58, .584],
			[.195, .252, -.597, .596],
			[height - .022, .246, -.587, .588],
			[height, .226, -.564, .565]
		],
		paint,
		.066
	)
	coachwork([[height - .006, .23, back, hood], [roof - .023, .201, rear, front]], GLASS, .043)
	coachwork(
		[
			[roof - .026, .204, rear - .01, front + .01],
			[roof - .004, .197, rear, front],
			[roof + .009, .162, rear + .028, front - .03]
		],
		paint,
		.048
	)
	if van:
		coachwork([[height - .01, .239, -.576, .155], [roof - .009, .212, -.541, .15]], paint, .044)
		box(Vector3(0, .378, -.567), Vector3(.344, .118, .028), GLASS)
		box(Vector3(0, .371, -.583), Vector3(.019, .215, .009), paint)
		for i in 4:
			box(
				Vector3(.06 * i - .09, roof + .01, -.17),
				Vector3(.015, .012, .59),
				paint.darkened(.12)
			)
		if kind == "rescue":
			box(Vector3(0, roof + .022, .225), Vector3(.335, .028, .074), RUBBER)
			for side in [-1., 1.]:
				box(
					Vector3(side * .083, roof + .048, .225),
					Vector3(.145, .04, .069),
					Color("e74522") if side > 0 else Color("529ad9")
				)
	# Bright edges around the glass, a dark grille and separate bumpers.
	for side in [-1., 1.]:
		var glass_side := Basis(Vector3.BACK, side * .14)
		box(
			Vector3(side * .216, (height + roof) * .5, .133 if van else -.061),
			Vector3(.019, roof - height, .025),
			paint,
			glass_side
		)
		box(
			Vector3(side * .21, (height + roof) * .5, (front + hood) * .5 - .018),
			Vector3(.02, .224, .023),
			paint,
			Basis(Vector3.RIGHT, -atan2(hood - front, roof - height))
		)
		box(Vector3(side * .241, height + .015, hood - .086), Vector3(.071, .032, .045), RUBBER)
		box(Vector3(side * .247, .179, 0), Vector3(.011, .021, 1.066), TRIM.darkened(.33))
		box(Vector3(side * .246, height - .02, -.094), Vector3(.012, .012, .069), TRIM)
		if van:
			box(Vector3(side * .24, .298, -.22), Vector3(.013, .044, .608), stripe)
			box(Vector3(side * .227, .405, -.201), Vector3(.016, .027, .514), stripe, glass_side)
		else:
			box(Vector3(side * .244, .214, -.054), Vector3(.01, .074, .009), paint.darkened(.45))
		# Trim below the windows and narrow rain gutters along the roof.
		box(
			Vector3(side * .232, height - .005, 0 if not van else .277),
			Vector3(.011, .013, .643 if not van else .22),
			TRIM
		)
		box(
			Vector3(side * .199, roof - .012, (front + rear) * .5),
			Vector3(.014, .013, front - rear - .034),
			paint.lightened(.23)
		)
		for end in [-1., 1.]:
			var axle := Vector3(.232 * side, .098, .374 * end)
			oval(
				Vector3(.243 * side, .11, .374 * end),
				Vector3(.032, .213, .234),
				paint.darkened(.76),
				16
			)
			oval(axle, Vector3(.113, .198, .208), RUBBER, 16)
			oval(
				axle + Vector3.RIGHT * side * .052,
				Vector3(.024, .115, .115),
				TRIM.darkened(.18),
				12
			)
			oval(axle + Vector3.RIGHT * side * .064, Vector3(.013, .068, .068), Color("5c6066"), 12)
		box(Vector3(0, .122, .59 * side), Vector3(.476, .04, .04), TRIM)
		box(Vector3(.167 * side, .211, -.587), Vector3(.103, .063, .023), RED)
		box(Vector3(.176 * side, .211, .59), Vector3(.109, .053, .02), Color("ffe6a3"))
	box(Vector3(0, .199, .596), Vector3(.232, .084, .012), RUBBER)
	for i in 3:
		box(Vector3(0, .173 + i * .025, .604), Vector3(.212, .007, .005), TRIM)
	box(Vector3(0, .167, -.597), Vector3(.119, .038, .009), Color("ddd2a7"))


# UV.x selects left or right. UV.y selects the articulated limb in walk.gdshader.
func pedestrian(crew: bool, variant: int) -> void:
	var jacket: Color = (
		Color("d68029")
		if crew
		else [Color("3c7584"), Color("944737"), Color("827356")][variant % 3]
	)
	var trousers := Color("2e3843") if crew else Color("38343a")
	var skin := Color("cca07a") if variant % 2 == 0 else Color("9a644a")
	var hair := Color("44342b")
	surface.set_uv(Vector2.ZERO)
	oval(Vector3(0, .318, 0), Vector3(.145, .188, .104), jacket)
	oval(Vector3(0, .26, 0), Vector3(.134, .098, .102), jacket.darkened(.2))
	oval(Vector3(0, .405, 0), Vector3(.076, .074, .07), skin)
	oval(Vector3(0, .452, .006), Vector3(.095, .117, .101), skin, 12)
	oval(Vector3(0, .473, -.009), Vector3(.105, .096, .112), hair, 12)
	oval(Vector3(0, .448, .055), Vector3(.02, .025, .019), skin)
	if crew:
		oval(Vector3(0, .493, 0), Vector3(.119, .085, .12), Color("eab535"), 12)
		oval(Vector3(0, .481, .015), Vector3(.135, .02, .159), Color("f5c34c"), 12)
		oval(Vector3(0, .291, 0), Vector3(.145, .029, .111), Color("ffdd8e"))
	else:
		oval(Vector3(0, .382, 0), Vector3(.132, .046, .116), jacket.lightened(.26))
		if variant % 3 == 1:
			oval(Vector3(0, .422, -.052), Vector3(.09, .12, .063), hair)
	for side in [-1., 1.]:
		var x: float = side * .035
		surface.set_uv(Vector2(side, 1))
		oval(Vector3(x, .189, 0), Vector3(.068, .155, .081), trousers)
		surface.set_uv(Vector2(side, 2))
		oval(Vector3(x, .087, 0), Vector3(.054, .136, .062), trousers.lightened(.05))
		surface.set_uv(Vector2(side, 3))
		oval(Vector3(x, .021, .015), Vector3(.056, .042, .093), RUBBER)
		surface.set_uv(Vector2(side, 4))
		oval(Vector3(side * .075, .331, 0), Vector3(.052, .126, .063), jacket)
		oval(Vector3(side * .081, .249, .012), Vector3(.046, .113, .046), jacket.darkened(.09))
		oval(Vector3(side * .081, .198, .027), Vector3(.038, .047, .043), skin)
