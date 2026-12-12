extends RefCounted
## Fixed isometric projections. A ground apron meets a vertical silhouette at
## the origin so units can cross the front of the sprite in the depth buffer.
const CUTOUT = preload("res://game/world/cutout.gdshader")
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
const TEAM := [Color("397aff"), Color("f33b23"), Color("ffb928")]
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


func sheet(kind: String, western: bool) -> Texture2D:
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
	if western and kind in WESTERN:
		return WESTERN[kind]
	return STRUCTURES.get(kind, UNITS.get(kind, SCENERY.get(kind, [])))


func get_model(kind: String, side := 2, reverse := false, western := false) -> Mesh:
	if reverse and UNITS.has(kind + "_back"):
		kind += "_back"
	var key := "%s_%s_%s" % [kind, side, western]
	if library.has(key):
		return library[key]
	var atlas := sheet(kind, western)
	var box := bounds(kind, western)
	var apron := .238 if kind in STRUCTURES or kind == "wall" else .11
	var colored := kind in STRUCTURES or kind == "wall"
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
	mat.set_shader_parameter("tint_strength", 1.0 if colored else 0.0)
	mat.set_shader_parameter("team", TEAM[side])
	mat.set_shader_parameter("exposure", 1.31 if colored else 1.0)
	var mesh := fuselage(box, mat) if kind in ["jet", "transport"] else card(atlas, box, apron, mat)
	library[key] = mesh
	return mesh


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


# These frames use matching foot anchors so the stride follows distance travelled.
func moving(kind: String, side: int, direction: int, frame: int) -> Mesh:
	var away := direction in [5, 6, 7]
	if kind in FLEET:
		var angle := [0, -1, 1, -1, 0, -1, 2, -1][direction] as int
		if angle < 0:
			return get_model(kind, side, away)
		var key := "%s_%d_view%d" % [kind, side, angle]
		if not library.has(key):
			cache_mesh(key, kind, CARS, FLEET[kind][angle], side, .14, true)
		return library[key]
	if frame < 0:
		return get_model(kind, side, away)
	if kind in SUPPORT_TROOPS:
		var pose := floori(frame * 4. / 6.)
		var key := "%s_%d_%d" % [kind, pose, side]
		if not library.has(key):
			var clip: Array = UNITS[kind].duplicate()
			var offset := roundi((pose - 1) * 313.5)
			clip[0] += offset
			clip[2] += offset
			cache_mesh(key, kind, SUPPORT, clip, side, .09, true)
		return library[key]
	var row := 2 if kind == "engineer" else (1 if away else 0)
	var key := "stride_%d_%d_%d" % [row, frame, side]
	if not library.has(key):
		var centers: Array = [
			[150, 408, 666, 924, 1187, 1440],
			[153, 409, 666, 910, 1180, 1430],
			[139, 400, 650, 909, 1169, 1429]
		][row]
		var center: int = centers[frame]
		var y: int = [11, 346, 688][row]
		var half := mini(125, 1535 - center)
		cache_mesh(
			key, kind, WALK, [center - half, y, center + half, y + 315, half * .0047], side, .085, true
		)
	return library[key]


# A raised centre section and swept wing surfaces let the airframe pitch and bank in 3D.
func fuselage(box: Array, material: Material) -> ArrayMesh:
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
					Vector2(lerpf(box[0], box[2], uv.x), lerpf(box[1], box[3], uv.y)) / AIR.get_size()
				)
				surface.set_normal(Vector3.UP)
				surface.add_vertex(Vector3((uv.x - .5) * width, height + .12, (uv.y - .5) * length))
	surface.index()
	return surface.commit()
