extends SceneTree
## Validate imported sprites and generated geometry without a graphics device.
const Art = preload("res://game/world/art.gd")
const C = preload("res://game/catalog.gd")
var art := Art.new()
var errors := 0


func check(ok: bool, reason: String) -> void:
	if not ok:
		errors += 1
		push_error(reason)


func check_portrait(kind: String, western: bool) -> void:
	var box := art.bounds(kind, western)
	var atlas := art.sheet(kind, western)
	check(not box.is_empty(), "%s has no portrait" % kind)
	if box.is_empty():
		return
	check(
		(
			box[0] >= 0
			and box[1] >= 0
			and box[2] <= atlas.get_width()
			and box[3] <= atlas.get_height()
			and box[0] < box[2]
			and box[1] < box[3]
		),
		"%s portrait outside atlas" % kind
	)
	var mesh := art.get_model(kind, 0, false, western)
	var mat := mesh.surface_get_material(0) as ShaderMaterial
	check(mat.get_shader_parameter("atlas") == atlas, "%s portrait differs from in-world art" % kind)
	if kind in C.ARCHETYPES:
		var base := C.archetype(kind)
		check(
			atlas != art.sheet(base, western) or box != art.bounds(base, western),
			"%s uses generic art" % kind
		)


# Every direction and stride in the GPU table must retain the painted
# crop, scale and foot anchor of the corresponding standalone mesh.
func check_frames(kind: String, western: bool) -> void:
	var mat := art.troop_material(kind, 0, western)
	var crops: PackedVector4Array = mat.get_shader_parameter("crops")
	var shapes: PackedVector4Array = mat.get_shader_parameter("shapes")
	for direction in 8:
		for step in range(-1, 6 if C.is_infantry(kind) else 0):
			var index := direction if step < 0 else (14 if direction >= 5 else 8) + step
			var mesh := art.moving(kind, 0, direction, step, western)
			var source := mesh.surface_get_material(0) as ShaderMaterial
			var shape := shapes[index]
			var sheet := "alternate" if shape.w else "atlas"
			var label := "%s facing %d stride %d" % [kind, direction, step]
			check(source.get_shader_parameter("atlas") == mat.get_shader_parameter(sheet), label + " sheet")
			var uv: PackedVector2Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
			var rect := Rect2(uv[0], Vector2.ZERO)
			for point in uv:
				rect = rect.expand(point)
			var crop := Vector4(rect.position.x, rect.position.y, rect.end.x, rect.end.y)
			check(crop.is_equal_approx(crops[index]), label + " crop")
			var extent := mesh.get_aabb().size
			check(is_equal_approx(extent.y, (shape.y - shape.z) / .819), label + " height")
			check(is_equal_approx(extent.x, (shape.x + shape.z / .5736) / sqrt(2.)), label + " width")


func _initialize() -> void:
	var kinds := C.NATIONAL_BUILDING + C.LANDMARKS.values() + ["mcv", "hq"]
	for tab in C.ITEMS:
		kinds.append_array(tab)
	for western in [false, true]:
		for kind in kinds:
			check_portrait(kind, western)
		for kind in C.VEHICLES + C.ITEMS[2]:
			check_frames(kind, western)
		for side in 2:
			for kind in C.VEHICLES + C.ITEMS[2]:
				var poses := {}
				for facing in 8:
					for frame in range(-1, 6):
						var mesh := art.moving(kind, side, facing, frame, western)
						poses[mesh] = true
						check(
							mesh == art.moving(kind, side, facing, frame, western),
							"%s mesh not cached" % kind
						)
				check(poses.size() >= 4, "%s missing animation" % kind)
	for kind in C.VEHICLES + C.ITEMS[2] + C.ITEMS[4]:
		if kind not in C.ARCHETYPES:
			check(art.sheet(kind, true) != art.sheet(kind, false), "%s lacks faction art" % kind)
	for key in art.library:
		var mesh: Mesh = art.library[key]
		var uv: PackedVector2Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		for point in uv:
			check(
				point.is_finite() and point == point.clamp(Vector2.ZERO, Vector2.ONE), "%s invalid UV" % key
			)
	print("%d portraits, %d meshes, %d errors" % [kinds.size() * 2, art.library.size(), errors])
	quit(1 if errors else 0)
