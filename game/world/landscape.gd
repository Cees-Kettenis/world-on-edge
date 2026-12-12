extends RefCounted
## Bake the verges, tree groups and public squares once. Each map has its own seed.
const C = preload("res://game/catalog.gd")
const Field = preload("res://game/simulation/field.gd")


# Keep props off the road centre lines painted by the terrain shader.
static func road(field: Field, p: Vector2) -> bool:
	var mid := (field.size - 1) * .5
	var d := (p - Vector2.ONE * mid).abs()
	match field.index:
		0:
			return absf(d.y - 25) < 2. or absf(d.x - 15) < 2.
		1:
			var mirrored := p if p.x <= mid else Vector2.ONE * (field.size - 1) - p
			return absf(mirrored.y - field.size * .5 + sin((mirrored.x - 14.) * .175) * 10.) < 2.5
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
	for p in field.landmarks:
		var kind := field.landmarks[p]
		if kind in C.GARRISONS or kind in C.SITES:
			var rect := Rect2i(p, C.SIZE[kind])
			mask.fill_rect(rect.grow(1), Color(1, 0, 0))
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
				if field.at(p + Vector2i.LEFT) != Field.WATER and field.at(p + Vector2i.RIGHT) != Field.WATER:
					continue
				if rng.randf() < .55:
					world.decorate(
						"boulders" if rng.randf() < .43 else "grass",
						p,
						Vector3.ONE * rng.randf_range(.55, 1.23),
						rng.randf() * TAU
					)
	# Sparse clusters leave large passages readable. Trees clear with foundations.
	for i in roundi(.006 * field.size * field.size):
		var center := Vector2(rng.randf_range(3, field.size - 4), rng.randf_range(3, field.size - 4))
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
			var base := Vector2(field.spawn if cell.x < field.size / 2 else field.mirror(field.spawn))
			var home := point.distance_to(base) < 11.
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
