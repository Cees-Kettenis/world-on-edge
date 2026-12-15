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


func _initialize() -> void:
	var kinds := C.NATIONAL_BUILDING + C.LANDMARKS.values() + ["mcv", "hq"]
	for tab in C.ITEMS:
		kinds.append_array(tab)
	for western in [false, true]:
		for kind in kinds:
			check_portrait(kind, western)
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
