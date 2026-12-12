extends RefCounted
## Shared definitions. Indexes in countries and maps are used only by setup.
const NATIONS := [
	[
		"United States",
		"NATO",
		"Reserve company",
		"Three infantry report to headquarters.",
		"reserve",
		0xb5ad92
	],
	["Germany", "NATO", "Second shift", "Double vehicle production for 20 seconds.", "shift", 0x798890],
	[
		"United Kingdom",
		"NATO",
		"Field service",
		"Restore up to half health to all ground vehicles.",
		"service",
		0x9f7969
	],
	[
		"Russia",
		"Eastern Pact",
		"Deep seam",
		"Earn 200 extra credits on the next three full loads.",
		"seam",
		0xa1968c
	],
	[
		"China",
		"Eastern Pact",
		"Modular refinery",
		"Place a free drop-off within four cells of a miner.",
		"modular",
		0xd3caa7
	],
	[
		"North Korea",
		"Eastern Pact",
		"Reserve grid",
		"Supply 100 additional power for 60 seconds.",
		"grid",
		0x7f886f
	],
	["Mexico", "Independent", "Public works", "Two engineers report to headquarters.", "works", 0xc6956a],
]
const MAPS := [
	["Port Kestrel", "Baltic coast", "Two crossings. Choose between rich ore and an oil pump.", 0x72835e],
	["Copper Basin", "High desert", "The largest ore deposits sit in the open central basin.", 0xbb8a5b],
	["North Pass", "Northern highlands", "Three narrow passes lead to a shared workshop.", 0xbeced5],
]
const DIFFICULTY := ["Relaxed", "Standard", "Hard"]
const TABS := ["Q  Base", "W  Fort", "E  Troops", "R  Garage"]
const ITEMS := [
	["power", "barracks", "refinery", "factory", "ops"],
	["wall", "post"],
	["infantry", "engineer"],
	["miner", "scout", "armour", "drone", "carrier"]
]
const NAMES := {
	"mcv": "Construction vehicle",
	"hq": "Headquarters",
	"power": "Power plant",
	"barracks": "Barracks",
	"refinery": "Ore refinery",
	"factory": "War factory",
	"ops": "Operations centre",
	"wall": "Wall",
	"post": "Defence post",
	"infantry": "Infantry",
	"engineer": "Engineer",
	"miner": "Ore miner",
	"scout": "Scout car",
	"armour": "Armoured vehicle",
	"drone": "Recon drone",
	"carrier": "Heavy carrier",
	"pump": "Oil pump",
	"workshop": "Workshop",
	"substation": "Substation",
	"ore": "Ore field",
	"rich": "Rich ore"
}
const REQUIRE := {
	"power": ["hq"],
	"barracks": ["power"],
	"refinery": ["power"],
	"factory": ["barracks", "refinery"],
	"ops": ["factory"],
	"wall": ["barracks"],
	"post": ["barracks"],
	"infantry": ["barracks"],
	"engineer": ["barracks"],
	"miner": ["factory"],
	"scout": ["factory"],
	"armour": ["factory"],
	"drone": ["factory", "ops"],
	"carrier": ["factory", "ops"]
}
const TIPS := {
	"power": "+100 power at full health",
	"barracks": "Train infantry and engineers",
	"refinery": "Includes a miner  /  15 power",
	"factory": "Produces vehicles  /  60 power",
	"ops": "Live radar, drones and carriers  /  50 power",
	"wall": "Drag in a straight line to extend a wall",
	"post": "Guards nearby ground  /  5 power",
	"infantry": "Mobile ground unit",
	"engineer": "Enter a public building to capture it",
	"miner": "Collects ore and returns to a refinery",
	"scout": "Fast ground reconnaissance",
	"armour": "Heavy ground unit",
	"drone": "Airborne vision",
	"carrier": "Carries four troops  /  D unloads",
	"pump": "+4 credits per second",
	"workshop": "Repairs nearby vehicles",
	"substation": "+75 power",
	"mcv": "Press D or click again to deploy",
	"hq": "Protect this building to stay in the match"
}
const COST := {
	"power": 400,
	"barracks": 500,
	"refinery": 1400,
	"factory": 1000,
	"ops": 1200,
	"wall": 50,
	"post": 300,
	"infantry": 150,
	"engineer": 250,
	"miner": 650,
	"scout": 500,
	"armour": 900,
	"drone": 450,
	"carrier": 1200
}
const SECONDS := {
	"power": 12,
	"barracks": 15,
	"refinery": 25,
	"factory": 28,
	"ops": 32,
	"wall": 3,
	"post": 10,
	"infantry": 6,
	"engineer": 9,
	"miner": 18,
	"scout": 12,
	"armour": 22,
	"drone": 14,
	"carrier": 30
}
const DEMAND := {"barracks": 20, "refinery": 15, "factory": 60, "ops": 50, "post": 5}
const SIZE := {
	"hq": Vector2i(3, 3),
	"factory": Vector2i(3, 3),
	"refinery": Vector2i(3, 2),
	"power": Vector2i(2, 2),
	"ops": Vector2i(2, 2),
	"barracks": Vector2i(2, 2),
	"wall": Vector2i.ONE,
	"post": Vector2i.ONE,
	"workshop": Vector2i(2, 2),
	"substation": Vector2i(2, 2),
	"pump": Vector2i(2, 2)
}
const SITES := ["pump", "workshop", "substation"]
const VEHICLES := ["miner", "scout", "armour", "carrier", "mcv"]
const HEALTH := {
	"hq": 3600,
	"mcv": 1600,
	"wall": 330,
	"post": 420,
	"miner": 320,
	"infantry": 95,
	"engineer": 75,
	"scout": 195,
	"armour": 470,
	"drone": 80,
	"carrier": 630,
	"power": 520,
	"factory": 1100
}
const SPEED := {
	"mcv": 2.3,
	"miner": 2.5,
	"infantry": 2.1,
	"engineer": 2.35,
	"scout": 4.6,
	"armour": 2.0,
	"drone": 5.1,
	"carrier": 2.9
}
const DAMAGE := {"infantry": 14, "scout": 24, "armour": 49, "post": 37, "carrier": 23}
const RANGE := {"infantry": 4.1, "scout": 5.4, "armour": 6.2, "post": 7.2, "carrier": 5.1}


static func tab(kind: String) -> int:
	for i in ITEMS.size():
		if kind in ITEMS[i]:
			return i
	return -1
