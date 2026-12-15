extends RefCounted
## Bake the verges, tree groups and public squares once. Each map has its own seed.
const C = preload("res://game/catalog.gd")
const Field = preload("res://game/simulation/field.gd")


# Blend the two mirrored halves of the winding road through the centre.
static func bend(x: float, n: int) -> float:
	var mid := (n - 1) * .5
	var first := n * .5 - sin((x - 14.) * .175) * 10.
	var last := n * .5 - 1. + sin((n - 1. - x - 14.) * .175) * 10.
	return lerpf(first, last, smoothstep(mid - 1.6, mid + 1.6, x))


# Keep props off the road centre lines painted by the terrain shader.
static func road(field: Field, p: Vector2) -> bool:
	if field.index >= 5:
		return (
			minf(absf(fposmod(p.x + 24., 48.) - 24.), absf(fposmod(p.y + 24., 48.) - 24.)) < 2.
			or (field.tracks >= 0 and absf(p.y - field.tracks) < 1.2)
		)
	var mid := (field.size - 1) * .5
	var d := (p - Vector2.ONE * mid).abs()
	match field.index:
		0:
			return absf(d.y - 25) < 2. or absf(d.x - 15) < 2.
		1:
			return absf(p.y - bend(p.x, field.size)) < 2.5
		2:
			return d.y < 2.5 or absf(d.y - 26.) < 2.
		3:
			return d.y < 2. or absf(d.y - 47.5) < 2. or absf(d.x - 12.) < 2.
		_:
			return absf(fposmod(p.y, 40.) - 20.) < 2.


static func populate(world, field: Field, region: int) -> ImageTexture:
	var mask := Image.create_empty(field.size, field.size, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = field.index + 4180
	for p in field.towns:
		var dest := Vector2i(roundi(p.x / 48.) * 48, roundi(p.y / 48.) * 48)
		if absi(dest.x - p.x) < absi(dest.y - p.y) and dest.x < field.size:
			dest.y = p.y
		else:
			dest.x = p.x
		mask.fill_rect(
			Rect2i(p, dest - p).abs().grow(1).intersection(field.bounds), Color(.46, 0, 0)
		)
		mask.fill_rect(Rect2i(p - Vector2i(5, 3), Vector2i(12, 4)), Color(.69, 0, 0))
	for p in field.landmarks:
		var kind := field.landmarks[p]
		if kind in C.GARRISONS or kind in C.SITES:
			var rect := Rect2i(p, C.SIZE[kind])
			mask.fill_rect(rect.grow(1), Color(1, 0, 0))
			if world.quality.vegetation > 0:
				dress_square(world, field, kind, rect)
			if kind in C.GARRISONS:
				for i in 2:
					var lamp := Vector2(p.x - 1 if i == 0 else rect.end.x, rect.end.y)
					if field.at(Vector2i(lamp)) == Field.LAND and not road(field, lamp):
						world.decorate("lamp", lamp, Vector3.ONE)
				world.decorate("fence", Vector2(p.x - 1, p.y + .4), Vector3.ONE)
				world.decorate("fence", Vector2(p.x + .5, p.y - 1), Vector3.ONE, 4.)
		elif kind in ["ore", "rich"]:
			mask.fill_rect(Rect2i(p, Vector2i.ONE).grow(2), Color(0, 1, 0))
	if region == 0:
		for y in range(1, field.size - 1):
			for x in range(1, field.size - 1):
				var p := Vector2i(x, y)
				if field.at(p) != Field.LAND or road(field, p):
					continue
				if (
					field.at(p + Vector2i.LEFT) != Field.WATER
					and field.at(p + Vector2i.RIGHT) != Field.WATER
				):
					continue
				if rng.randf() < .55:
					world.decorate(
						"boulders" if rng.randf() < .43 else "grass",
						p,
						Vector3.ONE * rng.randf_range(.55, 1.23),
						rng.randf() * TAU
					)
	# Sparse clusters leave large passages readable. Trees clear with foundations.
	for i in roundi([.003, .006, .008][world.quality.vegetation] * field.size * field.size):
		var center := Vector2(
			rng.randf_range(3, field.size - 4), rng.randf_range(3, field.size - 4)
		)
		for j in rng.randi_range(3, 8):
			var point := center + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(.3, 3.4)
			var cell := Vector2i(point.round())
			if (
				field.at(cell) != Field.LAND
				or road(field, point)
				or mask.get_pixelv(cell).r > 0.
				or mask.get_pixelv(cell).g > 0.
			):
				continue
			var home := false
			for base in field.starts:
				if point.distance_squared_to(Vector2(base)) < 121.:
					home = true
					break
			var small := home or j > 3
			var kind: String = ["oak", "scrub", "birch"][region]
			if small:
				kind = "scrub" if j % 3 else "boulders"
			elif rng.randf() < .55:
				kind = ["pine", "boulders", "snowpine"][region]
			var scale := rng.randf_range(.63, 1.1) if not small else rng.randf_range(.27, .68)
			if home:
				scale *= .65
			world.decorate(kind, point, Vector3.ONE * scale, rng.randf() * TAU)
			mask.set_pixelv(cell, Color(0, 0, .35 if small else .95))
	return ImageTexture.create_from_image(mask)


static func dress_square(world, field: Field, kind: String, rect: Rect2i) -> void:
	var a := rect.position
	var b := rect.end
	var props := []
	match kind:
		"warehouse", "workshop":
			props = [["van", b.x, a.y, 4.], ["crate", b.x, a.y + 1, 0.], ["crate", a.x, b.y, 0.]]
		"inn", "hall":
			props = [
				["planter", a.x, b.y, 0.], ["bench", b.x, a.y, 4.], ["saloon", a.x + 1, b.y, 4.]
			]
		"hospital", "airport":
			props = [["van", b.x, a.y, 0.], ["bench", a.x, b.y, 0.], ["lamp", b.x, b.y, 0.]]
		_:
			return
	for prop in props:
		var cell := Vector2i(prop[1], prop[2])
		if field.at(cell) == Field.LAND and not road(field, cell):
			var size := .72 if prop[0] == "crate" else 1.
			world.decorate(prop[0], Vector2(cell), Vector3.ONE * size, prop[3])
