extends RefCounted
## Fixed isometric projections. A ground apron meets a vertical silhouette at
## the origin so units can cross the front of the sprite in the depth buffer.
const C = preload("res://game/catalog.gd")
const Roster = preload("res://game/world/roster_art.gd")
const CUTOUT = preload("res://game/world/cutout.gdshader")
const EAST = preload("res://assets/art/east.png")
const TOWN = preload("res://assets/art/town.png")
const LANDMARK = preload("res://assets/art/landmarks.png")
const BUILDINGS = preload("res://assets/art/building.png")
const WEST = preload("res://assets/art/west.png")
const LANDSCAPE = preload("res://assets/art/nature.png")
const MOBILE = preload("res://assets/art/units.png")
const AIR = preload("res://assets/art/air.png")
const SUPPORT = preload("res://assets/art/support.png")
const SUPPORT_TROOPS := ["medic", "pathfinder", "guard"]
const WALK = preload("res://assets/art/walk.png")
const CARS = preload("res://assets/art/cars.png")
const FLEET := {
	"mcv": [[22, 71, 425, 295, 2.02], [486, 16, 678, 310, 1.02], [775, 18, 960, 306, 1.0]],
	"miner": [[16, 366, 417, 617, 1.81], [474, 341, 685, 611, 1.04], [754, 344, 983, 614, 1.08]],
	"scout": [[53, 652, 404, 904, 1.23], [485, 635, 677, 910, .71], [774, 654, 961, 901, .72]],
	"armour": [[14, 955, 431, 1177, 1.88], [470, 933, 692, 1182, 1.08], [749, 934, 980, 1182, 1.06]],
	"carrier": [[16, 1241, 434, 1481, 1.87], [475, 1236, 687, 1491, 1.02], [759, 1232, 973, 1492, 1.01]]
}
const UNITS := {
	"medic": [349, 5, 590, 309, .61],
	"pathfinder": [349, 316, 590, 628, .61],
	"guard": [349, 635, 590, 934, .69],
	"jet": [52, 630, 584, 1241, 2.04],
	"transport": [624, 636, 1252, 1243, 2.57],
	"mcv": [42, 21, 394, 320, 1.83],
	"mcv_back": [43, 326, 410, 614, 1.83],
	"miner": [436, 21, 819, 315, 1.65],
	"miner_back": [439, 322, 822, 610, 1.65],
	"scout": [906, 32, 1202, 321, 1.05],
	"scout_back": [907, 347, 1201, 609, 1.05],
	"armour": [20, 617, 409, 883, 1.56],
	"carrier": [437, 612, 819, 881, 1.62],
	"drone": [870, 631, 1249, 844, 1.05],
	"infantry": [103, 886, 347, 1237, .53],
	"infantry_back": [946, 884, 1112, 1242, .36],
	"engineer": [502, 885, 750, 1244, .56]
}
const TEAM = preload("res://game/simulation/roster.gd").COLORS
# Pixel bounds and world width. The grid footprints remain in the catalog.
const STRUCTURES := {
	"bunker": [0, 981, 319, 1248, 1.57],
	"skyguard": [343, 942, 607, 1248, 1.41],
	"lookout": [675, 937, 893, 1254, 1.19],
	"radar": [651, 3, 1251, 614, 2.94],
	"airfield": [4, 32, 632, 620, 4.81],
	"hq": [5, 50, 422, 389, 4.28],
	"power": [439, 75, 826, 384, 2.89],
	"barracks": [835, 68, 1248, 387, 2.99],
	"refinery": [19, 428, 407, 805, 3.58],
	"factory": [408, 459, 844, 800, 4.32],
	"workshop": [408, 459, 844, 800, 2.88],
	"ops": [844, 412, 1241, 806, 2.92],
	"post": [73, 827, 349, 1202, 1.43],
	"pump": [425, 860, 827, 1216, 2.9],
	"substation": [855, 845, 1232, 1211, 2.9]
}
const WESTERN := {
	"hq": [0, 32, 433, 398, 4.28],
	"power": [435, 57, 833, 398, 2.89],
	"barracks": [834, 49, 1254, 396, 2.99],
	"refinery": [6, 421, 409, 809, 3.58],
	"factory": [410, 440, 846, 807, 4.32],
	"ops": [847, 396, 1254, 814, 2.92],
	"post": [47, 815, 371, 1215, 1.43]
}
# Left, front and right foundation corners, in pixels relative to each atlas crop.
# These are ground contacts, independent of roof height and transparent padding.
const FOUNDATIONS := {
	"hq": [7, 240, 209, 331, 411, 240],
	"power": [9, 220, 186, 302, 376, 216],
	"barracks": [7, 225, 190, 312, 403, 218],
	"refinery": [10, 283, 193, 366, 380, 281],
	"factory": [7, 235, 212, 332, 427, 231],
	"workshop": [7, 235, 212, 332, 427, 231],
	"ops": [7, 293, 193, 382, 386, 297],
	"post": [8, 307, 139, 366, 269, 305],
	"pump": [7, 261, 193, 347, 392, 255],
	"substation": [11, 275, 176, 353, 368, 266],
	"radar": [12, 446, 277, 600, 589, 443],
	"wall": [17, 292, 189, 384, 384, 289],
	# Face the hangar towards the taxiway. The runway itself is real ground geometry.
	"airfield": [535, 275, 228, 504, 8, 360],
}
const WEST_FOUNDATIONS := {
	"hq": [7, 269, 209, 359, 427, 267],
	"power": [4, 247, 189, 330, 393, 239],
	"barracks": [1, 256, 190, 341, 413, 246],
	"refinery": [7, 298, 198, 383, 399, 293],
	"factory": [0, 261, 208, 358, 432, 258],
	"ops": [0, 318, 203, 411, 400, 322],
	"post": [9, 325, 161, 393, 312, 323]
}
# Atlas rectangles and the three visible foundation contacts in atlas pixels.
const EAST_BLOCKS := {
	"hq": [0, 0, 313, 314, 3, 236, 158, 312, 308, 236],
	"power": [314, 0, 625, 313, 318, 235, 470, 312, 621, 235],
	"barracks": [626, 69, 939, 315, 631, 235, 785, 314, 937, 235],
	"refinery": [940, 14, 1254, 314, 946, 235, 1099, 313, 1251, 235],
	"factory": [0, 362, 313, 631, 3, 551, 166, 629, 311, 551],
	"ops": [314, 313, 625, 628, 318, 551, 471, 627, 620, 552],
	"airfield": [626, 364, 939, 630, 629, 551, 784, 627, 937, 552],
	"radar": [956, 318, 1238, 630, 971, 567, 1099, 627, 1229, 565],
	"wall": [49, 703, 267, 907, 55, 848, 156, 901, 258, 843],
	"post": [325, 669, 615, 915, 332, 838, 472, 910, 609, 834],
	"bunker": [635, 733, 931, 916, 645, 834, 787, 909, 922, 834],
	"skyguard": [958, 633, 1233, 916, 969, 841, 1098, 909, 1225, 835],
	"lookout": [47, 927, 267, 1249, 54, 1194, 159, 1246, 259, 1193],
	"hospital": [313, 1002, 625, 1254, 317, 1175, 471, 1251, 623, 1176],
	"airport": [626, 932, 939, 1254, 630, 1176, 788, 1250, 937, 1177],
	"depot": [940, 999, 1254, 1254, 945, 1170, 1097, 1248, 1251, 1168],
}
const CIVIL := {
	"warehouse": [10, 10, 410, 432, 18, 334, 224, 426, 403, 328],
	"hall": [438, 0, 818, 425, 449, 340, 630, 427, 807, 338],
	"inn": [843, 9, 1240, 433, 857, 339, 1034, 430, 1234, 330],
}
const SPECIAL := {
	"skywatch": [3, 6, 499, 476, 6, 320, 249, 467, 491, 321],
	"thermal": [516, 6, 1016, 479, 521, 322, 767, 468, 1012, 321],
	"exchange": [1030, 21, 1535, 481, 1035, 321, 1282, 468, 1527, 322],
	"skywatch_alt": [3, 516, 500, 992, 6, 832, 251, 980, 494, 835],
	"thermal_alt": [516, 512, 1016, 996, 521, 833, 768, 981, 1012, 834],
	"exchange_alt": [1026, 521, 1535, 999, 1031, 830, 1280, 981, 1531, 828],
}
const PROPS := {
	"oak": [7, 437, 415, 828, 2.45],
	"birch": [430, 437, 830, 829, 2.05],
	"scrub": [932, 447, 1235, 682, 1.25],
	"boulders": [7, 902, 417, 1211, 1.37],
	"fence": [428, 892, 826, 1225, 1.66],
	"lamp": [970, 840, 1135, 1248, .69],
}
const SCENERY := {
	"snowpine": [51, 1, 380, 423, 1.79],
	"pine": [414, 3, 814, 423, 2.22],
	"rock": [827, 5, 1254, 412, 1.37],
	"ridge": [2, 435, 416, 812, 1.62],
	"copper": [423, 431, 827, 813, 1.23],
	"gold": [842, 433, 1248, 816, 1.23],
	"grass": [6, 854, 415, 1215, .74],
	"wall": [420, 841, 815, 1238, 1.46],
	"crate": [834, 837, 1244, 1233, 1.47]
}
var library := {}


func block(kind: String, western: bool) -> Array:
	if kind in Roster.NATIONAL:
		return Roster.NATIONAL[kind]
	if kind in SPECIAL:
		var alternate := western if kind == "thermal" else not western
		return SPECIAL[kind + "_alt" if alternate else kind]
	if kind in CIVIL:
		return CIVIL[kind]
	if kind in EAST_BLOCKS and (not western or kind in ["hospital", "airport", "depot"]):
		return EAST_BLOCKS[kind]
	return []


func uses_roster(kind: String, western: bool) -> bool:
	return not western or kind == "breaker" or kind in C.NATIONAL_UNIT


func sheet(kind: String, western: bool) -> Texture2D:
	if kind in Roster.NATIONAL:
		return Roster.BUILDINGS
	if uses_roster(kind, western):
		if kind in Roster.VEHICLES:
			return Roster.SPECIALISTS if kind in C.NATIONAL_UNIT else Roster.MOTOR
		if kind in Roster.TROOPS:
			return Roster.ACADEMY if kind in C.NATIONAL_UNIT else Roster.INFANTRY
		if kind in Roster.AIRCRAFT:
			return Roster.ACADEMY
	if kind in SPECIAL:
		return LANDMARK
	if kind in CIVIL or kind in PROPS:
		return TOWN
	if kind in EAST_BLOCKS and (not western or kind in ["hospital", "airport", "depot"]):
		return EAST
	if kind in SUPPORT_TROOPS or kind in ["bunker", "skyguard", "lookout"]:
		return SUPPORT
	if kind in ["jet", "transport", "radar", "airfield"]:
		return AIR
	if kind in UNITS:
		return MOBILE
	if western and kind in WESTERN:
		return WEST
	return BUILDINGS if kind in STRUCTURES else LANDSCAPE


func bounds(kind: String, western: bool) -> Array:
	if uses_roster(kind, western):
		if kind in Roster.VEHICLES:
			return Roster.VEHICLES[kind][0]
		if kind in Roster.TROOPS:
			return Roster.TROOPS[kind][1]
		if kind in Roster.AIRCRAFT:
			return Roster.AIRCRAFT[kind]
	var clip := block(kind, western)
	if clip:
		return clip
	if kind in PROPS:
		return PROPS[kind]
	if western and kind in WESTERN:
		return WESTERN[kind]
	return STRUCTURES.get(kind, UNITS.get(kind, SCENERY.get(kind, [])))


func get_model(kind: String, side := 2, reverse := false, western := false) -> Mesh:
	if uses_roster(kind, western) and (kind in Roster.VEHICLES or kind in Roster.TROOPS):
		return moving(kind, side, 7 if reverse else 1, -1, western)
	if reverse and UNITS.has(kind + "_back"):
		kind += "_back"
	var key := "%s_%s_%s" % [kind, side, western]
	if library.has(key):
		return library[key]
	var atlas := sheet(kind, western)
	var box := bounds(kind, western)
	var colored := kind in STRUCTURES or kind == "wall" or kind in Roster.NATIONAL
	var apron := .238 if colored else .11
	if kind in UNITS:
		apron = .13
		colored = true
	return cache_mesh(key, kind, atlas, box, side, apron, colored)


func cache_mesh(
	key: String, kind: String, atlas: Texture2D, box: Array, side: int, apron: float, colored: bool
) -> Mesh:
	var mat := ShaderMaterial.new()
	mat.shader = CUTOUT
	mat.set_shader_parameter("atlas", atlas)
	if kind in Roster.PAINT_CEILING:
		mat.set_shader_parameter("paint_ceiling", Roster.PAINT_CEILING[kind])
	if atlas == LANDMARK:
		mat.set_shader_parameter("landmark", 1 if kind == "skywatch" else 2)
	if atlas == TOWN:
		mat.set_shader_parameter("cutoff", .86)
		mat.set_shader_parameter("foliage", kind in ["birch", "scrub", "oak"])
	mat.set_shader_parameter("tint_strength", 1.0 if colored else 0.0)
	mat.set_shader_parameter("team", TEAM[side])
	mat.set_shader_parameter("exposure", 1.31 if colored else 1.0)
	var mesh: ArrayMesh
	if kind in FOUNDATIONS or box.size() == 10:
		mesh = structure(kind, atlas, box, mat)
	elif kind in ["jet", "transport"]:
		mesh = fuselage(atlas, box, mat)
	else:
		mesh = card(atlas, box, apron, mat)
	library[key] = mesh
	return mesh


func structure(kind: String, atlas: Texture2D, box: Array, material: Material) -> ArrayMesh:
	var pixels: Array
	if box.size() == 10:
		for i in range(4, 10):
			pixels.append(box[i] - box[i % 2])
	else:
		pixels = WEST_FOUNDATIONS[kind] if atlas == WEST else FOUNDATIONS[kind]
	var span := Vector2(C.SIZE[kind]) * (.99 if kind == "wall" else .93)
	var centre := Vector3.ZERO
	if kind == "airfield":
		span = Vector2(4.84, 2.24)
		centre = Vector3(-.36, .045, -1.31)
	var corners := [Vector3(-span.x, 0, span.y), Vector3(span.x, 0, span.y), Vector3(span.x, 0, -span.y)]
	# Project the two visible faces from a common corner on the actual cell grid.
	var depth_px: float = 2 * pixels[3] - pixels[1] - pixels[5]
	var rise := (span.x + span.y) * .495 / depth_px
	if kind == "airfield" and atlas == EAST:
		rise *= .58
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	for n in [0, 1, 2, 2, 1, 3, 2, 3, 4, 4, 3, 5]:
		var col: int = n / 2
		var x: float = pixels[2 * col]
		var bottom: float = pixels[2 * col + 1]
		var y := bottom if n % 2 else 0.
		surface.set_uv((Vector2(box[0], box[1]) + Vector2(x, y)) / atlas.get_size())
		# Mark the base of both walls at zero so the paint follows the ground slope.
		var wall_height: float = bottom if kind in Roster.PAINT_CEILING else box[3] - box[1]
		surface.set_uv2(Vector2(x / (box[2] - box[0]), 1. - y / wall_height))
		surface.add_vertex(centre + corners[col] * .5 + Vector3.UP * (.025 + (bottom - y) * rise))
	surface.index()
	return surface.commit()


func card(texture: Texture2D, box: Array, apron: float, material: Material) -> ArrayMesh:
	var width: float = box[4]
	var height: float = width * (box[3] - box[1]) / (box[2] - box[0])
	var foot := minf(height * .4, width * apron)
	var front := Vector3(1, 0, 1).normalized()
	var right := Vector3(1, 0, -1).normalized()
	var offsets := [Vector3.UP * (height - foot) / .819, Vector3.ZERO, front * foot / .5736]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	for n in [0, 1, 2, 2, 1, 3, 2, 3, 4, 4, 3, 5]:
		var row: int = n / 2
		var v: float = [0., 1. - foot / height, 1.][row]
		surface.set_uv(
			Vector2(box[0] if n % 2 == 0 else box[2], lerpf(box[1], box[3], v)) / texture.get_size()
		)
		surface.set_uv2(Vector2(n % 2, 1. - v))
		surface.set_normal(front)
		surface.add_vertex(right * width * (n % 2 - .5) + offsets[row] + Vector3.UP * .045)
	surface.index()
	return surface.commit()


# The static cards and instanced shader use the same atlas bounds and foot anchors.
class Frame:
	var atlas: Texture2D
	var box: Array
	var apron: float

	func _init(sheet: Texture2D, bounds: Array, contact: float) -> void:
		atlas = sheet
		box = bounds
		apron = contact

	func crop() -> Vector4:
		var size := atlas.get_size()
		return Vector4(box[0] / size.x, box[1] / size.y, box[2] / size.x, box[3] / size.y)

	func shape(alternate: bool) -> Vector4:
		var width: float = box[4]
		var height: float = width * (box[3] - box[1]) / (box[2] - box[0])
		return Vector4(width, height, minf(height * .4, width * apron), float(alternate))


func mobile_frame(kind: String, direction: int, frame: int, western: bool) -> Frame:
	var pose := floori(frame * 4. / 6.) if frame >= 0 else 1
	if uses_roster(kind, western):
		if kind in Roster.VEHICLES:
			var view: int = [1, 0, 2, 0, 1, 3, 4, 3][direction]
			return Frame.new(sheet(kind, western), Roster.VEHICLES[kind][view], .14)
		if kind in Roster.TROOPS:
			return Frame.new(sheet(kind, western), Roster.TROOPS[kind][pose], .085)
	var away := direction >= 5
	if kind in FLEET:
		var angle: int = [0, -1, 1, -1, 0, -1, 2, -1][direction]
		if angle >= 0:
			return Frame.new(CARS, FLEET[kind][angle], .14)
	if frame < 0 or kind in FLEET:
		if away and UNITS.has(kind + "_back"):
			kind += "_back"
		return Frame.new(sheet(kind, western), bounds(kind, western), .13)
	if kind in SUPPORT_TROOPS:
		var clip: Array = UNITS[kind].duplicate()
		var offset := roundi((pose - 1) * 313.5)
		clip[0] += offset
		clip[2] += offset
		return Frame.new(SUPPORT, clip, .09)
	var row := 2 if kind == "engineer" else (1 if away else 0)
	var centers: Array = [
		[150, 408, 666, 924, 1187, 1440],
		[153, 409, 666, 910, 1180, 1430],
		[139, 400, 650, 909, 1169, 1429]
	][row]
	var center: int = centers[frame]
	var y: int = [11, 346, 688][row]
	var half := mini(125, 1535 - center)
	return Frame.new(WALK, [center - half, y, center + half, y + 315, half * .0047], .085)


func moving(kind: String, side: int, direction: int, frame: int, western := false) -> Mesh:
	var view := mobile_frame(kind, direction, frame, western)
	# Support troops share a crop between idle and stride 2, with different foot anchors.
	var key := "%s_%s_%s_%s_%s" % [kind, side, view.atlas.resource_path, view.box, view.apron]
	if not library.has(key):
		cache_mesh(key, kind, view.atlas, view.box, side, view.apron, true)
	return library[key]


# The vertex shader indexes eight idle directions, six front strides and six back strides.
func troop_material(kind: String, side: int, western: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://game/world/troop.gdshader")
	var crops := PackedVector4Array()
	var shapes := PackedVector4Array()
	var atlas := mobile_frame(kind, 0, -1, western).atlas
	var alternate := atlas
	for index in 20:
		var facing := index if index < 8 else (1 if index < 14 else 7)
		var frame := (index - 8) % 6 if index >= 8 and C.is_infantry(kind) else -1
		var view := mobile_frame(kind, facing, frame, western)
		if view.atlas != atlas:
			assert(alternate == atlas or alternate == view.atlas)
			alternate = view.atlas
		crops.append(view.crop())
		shapes.append(view.shape(view.atlas != atlas))
	mat.set_shader_parameter("atlas", atlas)
	mat.set_shader_parameter("alternate", alternate)
	mat.set_shader_parameter("team", TEAM[side])
	mat.set_shader_parameter("crops", crops)
	mat.set_shader_parameter("shapes", shapes)
	return mat


# A raised centre section and swept wing surfaces let the airframe pitch and bank in 3D.
func fuselage(atlas: Texture2D, box: Array, material: Material) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	var width: float = box[4]
	var length: float = width * (box[3] - box[1]) / (box[2] - box[0])
	for x in 12:
		for z in 8:
			for offset in [
				Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.DOWN, Vector2.RIGHT, Vector2.ONE
			]:
				var uv := (Vector2(x, z) + Vector2(offset)) / Vector2(12, 8)
				var height := .17 * exp(-pow((uv.x - .5) * 9., 2)) * sin(uv.y * PI)
				surface.set_uv(
					Vector2(lerpf(box[0], box[2], uv.x), lerpf(box[1], box[3], uv.y)) / atlas.get_size()
				)
				surface.set_normal(Vector3.UP)
				surface.add_vertex(Vector3((uv.x - .5) * width, height + .12, (uv.y - .5) * length))
	surface.index()
	return surface.commit()
