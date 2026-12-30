extends RefCounted
## New battlefields have fixed physical geography. Only starting pads and local resources vary by lobby size.
const C = preload("res://game/catalog.gd")
const LAYOUTS := {
	2: [[.16, .5], [.84, .5]],
	3: [[.16, .25], [.84, .25], [.50, .84]],
	4: [[.16, .18], [.84, .82], [.16, .82], [.84, .18]],
	5: [[.16, .27], [.84, .27], [.25, .82], [.75, .82], [.50, .12]],
	6: [[.14, .19], [.86, .81], [.14, .81], [.86, .19], [.5, .14], [.5, .86]],
	7: [[.18, .25], [.82, .25], [.32, .86], [.68, .86], [.50, .11], [.89, .59], [.11, .59]],
	8: [[.14, .14], [.86, .86], [.14, .86], [.86, .14], [.50, .12], [.50, .88], [.12, .5], [.88, .5]]
}


static func landform(id: int, x: float, y: float) -> int:
	var river := absf(x - .5 + .043 * sin(y * 14.))
	var ridge := absf(y - .5 + .068 * sin(x * 18.))
	var coast := absf(x - .5) + absf(y - .5)
	match id:
		12:
			var radius := Vector2(x - .5, y - .5).length()
			if radius < .115:
				return 2
			if absf(radius - .27) < .035 and minf(absf(x - .5), absf(y - .5)) > .055:
				return 1
		13:
			if minf(river, ridge) < .036 and coast > .095:
				return 2
			if absf(coast - .24) < .02:
				return 1
		5:
			if river < .023 and absf(y - .5) > .07:
				return 2
			if absf(absf(x - .5) - .23) < .023 and ridge < .14:
				return 1
		6:
			if coast < .13 or (absf(x - .5) < .07 and absf(y - .5) > .31):
				return 0
			if absf(x - .5) < .205 + .025 * cos(y * 28.):
				return 2
		7:
			if absf(absf(x - .5) - .19 + .048 * cos(y * 26.)) < .024:
				return 1
			if Vector2((x - .5) * 1.45, absf(y - .5) - .22).length() < .084:
				return 2
		8:
			if absf(absf(y - .5) - .19 + sin(x * 19.) * .08) < .04 and absf(x - .5) > .09:
				return 1
			if coast < .078:
				return 1
		9:
			if absf(absf(x - .5) - .23) < .032 or absf(absf(y - .5) - .18) < .025:
				return 2
		10:
			if river < .034:
				return 2
			if Vector2(absf(x - .5) - .22, y - .5).length() < .094:
				return 1
		11:
			if ridge < .048 or coast > .75:
				return 2
			if absf(absf(y - .5) - .21 + sin(x * 21.) * .056) < .026:
				return 1
	return 0


static func generate(field, count: int) -> void:
	var n: int = field.size
	for a in LAYOUTS[count]:
		field.starts.append(Vector2i(roundi((n - 1) * a[0]), roundi((n - 1) * a[1])))
	field.spawn = field.starts[0]
	field.tracks = n / 2 - 7 if field.index in [5, 8, 9, 10] else -1
	for y in n:
		for x in n:
			var tile := landform(field.index, float(x) / (n - 1), float(y) / (n - 1))
			if not tile:
				continue
			# Continuous road corridors and rail embankments across every district.
			if (
				mini(absi((x + 24) % 48 - 24), absi((y + 24) % 48 - 24)) <= 3
				or (field.tracks > 0 and absi(y - field.tracks) < 2)
			):
				tile = 3 if tile == 2 else 0
			field.terrain[y * n + x] = tile
			if tile in [1, 2]:
				field.grid.set_point_solid(Vector2i(x, y))
	var reserved: Array[Rect2i] = []
	for home: Vector2i in field.starts:
		var sign_y := 1 if home.y < n / 2 else -1
		var area := Rect2i(home - Vector2i(19, 19), Vector2i(39, 39)).intersection(field.bounds)
		reserved.append(area)
		clear(field, area)
		field.landmarks[home + Vector2i(0, 16 * sign_y)] = "ore"
		field.landmarks[home + Vector2i(-3, -11 * sign_y)] = "pump"
	if field.amphibious("carrier"):
		for mirror in [false, true]:
			var row := roundi(n * (.22 if field.index == 9 else .34))
			for x in range(15, n - 15):
				var slip := Vector2i(x, row)
				var yard := slip - Vector2i(4, 1)
				var shore := slip - Vector2i.RIGHT
				var area := Rect2i(yard - Vector2i(3, 3), Vector2i(7, 8))
				if mirror:
					slip = field.mirror(slip)
					shore = field.mirror(shore)
					yard = field.mirror(yard) - Vector2i.ONE
					area.position = Vector2i.ONE * n - area.end
				if field.at(slip) != 2 or field.at(shore) == 2:
					continue
				if reserved.any(func(rect): return rect.intersects(area)):
					continue
				clear(field, area)
				reserved.append(area.grow(2))
				field.landmarks[yard] = "workshop"
				field.shipyards[yard] = slip
				break
	var kinds := ["warehouse", "hall", "inn", "hospital", "airport", "substation", "workshop", "rich"]
	var rng := RandomNumberGenerator.new()
	rng.seed = field.index * 8789
	var density := 32 if field.index == 9 else 44
	for y in range(18, n - 10, density):
		for x in range(18, n - 10, density):
			var at := Vector2i(x + rng.randi_range(-7, 7), y + rng.randi_range(-7, 7))
			if field.at(at) == 2:
				continue
			if add_district(field, at, reserved, kinds[field.towns.size() % kinds.size()]):
				field.towns.append(at)
	# Guarantee access to every kind of public service on compact and island maps.
	for kind in kinds:
		if kind in field.landmarks.values():
			continue
		for attempt in 200:
			var at := Vector2i(rng.randi_range(10, n - 11), rng.randi_range(10, n - 11))
			if add_district(field, at, reserved, kind):
				field.towns.append(at)
				break


static func clear(field, area: Rect2i) -> void:
	field.grid.fill_solid_region(area, false)
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			field.terrain[x + y * field.size] = 0


static func add_district(field, p: Vector2i, used: Array[Rect2i], kind: String) -> bool:
	var block := Rect2i(p - Vector2i(7, 7), Vector2i(16, 16))
	if not field.bounds.encloses(block) or (field.tracks >= 0 and abs(p.y - field.tracks) < 8):
		return false
	for area in used:
		if block.intersects(area):
			return false
	var exit := p
	var road_x := roundi(float(p.x) / 48.) * 48
	var road_y := roundi(float(p.y) / 48.) * 48
	if abs(road_x - p.x) < abs(road_y - p.y) and road_x < field.size:
		exit.x = road_x
	else:
		exit.y = mini(road_y, field.size - 1)
	clear(field, block)
	clear(field, Rect2i(p, exit - p).abs().grow(2).intersection(field.bounds))
	used.append(block)
	field.landmarks[p] = kind
	if kind != "rich":
		field.landmarks[p + Vector2i(-5, -4)] = "inn" if kind != "inn" else "warehouse"
		field.landmarks[p + Vector2i(5, -4)] = "hall" if field.index in [5, 9, 10] else "inn"
	return true
