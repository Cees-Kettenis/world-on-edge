extends "res://game/world/details.gd"
## Belt drives on the front of an industrial site. One shared mesh per moving part.
const BRASS := Color("d99e4c")
const STEEL := Color("393c3b")
const COPPER := Color("a15b37")


func casting(wheel: bool) -> ArrayMesh:
	if meshes.has(wheel):
		return meshes[wheel]
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	if wheel:
		for i in 24:
			var axis := Basis(Vector3.RIGHT, TAU * i / 24.)
			box(
				axis * Vector3.UP * .405, Vector3(.114, .071, .119), BRASS if i % 2 else Color("ba7f3e"), axis
			)
			if i % 3 == 0:
				box(axis * Vector3.UP * .205, Vector3(.067, .361, .04), COPPER, axis)
				box(axis * Vector3.UP * .427, Vector3(.087, .116, .047), BRASS, axis)
		box(Vector3.ZERO, Vector3(.178, .16, .16), BRASS)
		box(Vector3(.11, .0, .0), Vector3(.054, .091, .091), STEEL)
		box(Vector3(.105, .266, .0), Vector3(.082, .084, .084), Color("f3cc81"))
	else:
		box(Vector3(-.17, .12, 0), Vector3(.49, .22, 1.59), STEEL)
		for sign_z in [-1., 1.]:
			box(Vector3(-.156, .39, sign_z * .65), Vector3(.18, .64, .17), COPPER)
			for y in [.21, .56, .68]:
				box(Vector3(-.156, y, sign_z * .65), Vector3(.24, .074, .22), BRASS)
			box(Vector3(-.3, .73, sign_z * .65), Vector3(.46, .16, .16), COPPER)
		box(Vector3(-.11, .55, 0), Vector3(.19, .16, 1.19), STEEL)
	surface.index()
	meshes[wheel] = surface.commit()
	return meshes[wheel]


func install(view: Node3D, span: Vector2i):
	var frame := MeshInstance3D.new()
	frame.name = "Drive"
	frame.mesh = casting(false)
	frame.position = Vector3(span.x * .48 + .065, .035, -.15)
	view.add_child(frame)
	var wheel := MeshInstance3D.new()
	wheel.position = Vector3(.064, .54, 0)
	wheel.mesh = casting(true)
	frame.add_child(wheel)
	view.set_meta("drive", frame)


func turn(view: Node3D, age: float, seconds: float, zoom: float):
	var frame: MeshInstance3D = view.get_meta("drive")
	frame.visible = age > 36 and zoom > .72
	if frame.visible:
		frame.get_child(0).rotation.x = seconds * 2.3
