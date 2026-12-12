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
	{
		"name": "Port Kestrel",
		"size": 100,
		"region": 0,
		"earth": 0x72835e,
		"summary": "Two crossings and a substation on each bank."
	},
	{
		"name": "Copper Basin",
		"size": 100,
		"region": 1,
		"earth": 0xbb8a5b,
		"summary": "The largest ore deposits sit in the open central basin."
	},
	{
		"name": "North Pass",
		"size": 100,
		"region": 2,
		"earth": 0xbeced5,
		"summary": "Three narrow passes lead to a shared workshop."
	},
	{
		"name": "Twin Rivers",
		"size": 160,
		"region": 0,
		"earth": 0x739868,
		"summary": "Six bridges link the banks to a mineral-rich island."
	},
	{
		"name": "Frostline",
		"size": 200,
		"region": 2,
		"earth": 0x9ebed1,
		"summary": "Wide valleys lead around the ridges to two workshops."
	},
]
const DIFFICULTY := ["Relaxed", "Standard", "Hard"]
const TABS := ["Q Base", "W Sites", "E Units", "R Mech", "Y Air"]
const ITEMS := [
	["power", "barracks", "refinery", "factory", "ops"],
	["wall", "post", "radar", "airfield", "bunker", "skyguard", "lookout"],
	["infantry", "engineer", "medic", "pathfinder", "guard"],
	["miner", "scout", "armour", "carrier"],
	["drone", "jet", "transport"]
]
const LANDMARKS := {"NATO": "skywatch", "Eastern Pact": "thermal", "Independent": "exchange"}
const GARRISONS := {"inn": 4, "warehouse": 5, "hall": 6}
const OCCUPANTS := ["infantry", "guard", "pathfinder"]
const GARRISON_RANGE := 6.5
const EVACUATE_AT := .30
const DEFENCES := ["post", "wall", "bunker", "skyguard", "lookout"]
const LOOKOUT_SIGHT := 19
const PRODUCERS := ["barracks", "factory", "airfield", "airport"]
const AIRFIELD_BAYS := 3
# Offsets in ground cells, shared by the apron markings and aircraft movement.
const BAY_OFFSET := Vector2(1.86, .56)
const RUNWAY_END := Vector2(2.45, 1.90)
const PLANES := ["jet", "transport"]
const FLYERS := ["drone", "jet", "transport"]
const NAMES := {
	"skywatch": "Skywatch",
	"thermal": "Geothermal works",
	"exchange": "Trade exchange",
	"inn": "Roadside inn",
	"warehouse": "Warehouse",
	"hall": "Town hall",
	"hospital": "Hospital",
	"airport": "Regional airport",
	"depot": "Bridge depot",
	"medic": "Medic",
	"pathfinder": "Pathfinder",
	"guard": "Shield guard",
	"bunker": "Bunker",
	"skyguard": "Sky guard",
	"lookout": "Watchtower",
	"radar": "Radar station",
	"airfield": "Airfield",
	"jet": "Strike jet",
	"transport": "Airlifter",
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
	"skywatch": ["ops", "radar"],
	"thermal": ["ops"],
	"exchange": ["ops"],
	"medic": ["barracks"],
	"pathfinder": ["barracks"],
	"guard": ["barracks"],
	"bunker": ["barracks"],
	"skyguard": ["factory"],
	"lookout": ["barracks"],
	"radar": ["barracks"],
	"airfield": ["factory"],
	"jet": ["airfield"],
	"transport": ["airfield"],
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
	"drone": ["airfield"],
	"carrier": ["factory", "ops"]
}
const TIPS := {
	"skywatch": "Full map vision while powered  /  65 power",
	"thermal": "250 power  /  Keeps production at full speed",
	"exchange": "25% more ore income  /  25 power",
	"hospital": "Heals nearby troops once captured",
	"airport": "Set a squad drop point every 90 seconds",
	"depot": "Send an engineer to restore the crossing",
	"medic": "Heals a nearby wounded soldier",
	"pathfinder": "Fast scout with long sight",
	"guard": "Durable front line infantry",
	"bunker": "Durable defence against ground units",
	"skyguard": "Airborne targets only  /  15 power",
	"lookout": "Reveals nearby terrain",
	"radar": "Long-range vision and radar contacts  /  20 power",
	"airfield": "Three aircraft bays  /  30 power",
	"jet": "Select a target for a sortie  /  D recalls",
	"transport": "Lands on open ground  /  D unloads four troops",
	"power": "+100 power at full health",
	"barracks": "Train infantry and support troops",
	"refinery": "Includes a miner  /  15 power",
	"factory": "Produces vehicles  /  60 power",
	"ops": "Live radar and carriers  /  50 power",
	"wall": "Drag in a straight line to extend a wall",
	"post": "Guards nearby ground  /  5 power",
	"infantry": "Mobile ground unit",
	"engineer": "Enter a public building to capture it",
	"miner": "Collects ore and returns to a refinery",
	"scout": "Fast ground reconnaissance",
	"armour": "Heavy ground unit",
	"drone": "Airborne vision",
	"carrier": "Carries four troops  /  D unloads",
	"pump": "50 credits every 5 seconds",
	"workshop": "Repairs nearby vehicles",
	"substation": "+75 power",
	"mcv": "Press D to deploy",
	"hq": "Protect this building to stay in the match"
}
const STARTING_CREDITS := 7000
const ORE_LOAD := {"ore": 400, "rich": 800}
const ORE_RESERVE := {"ore": 4 * ORE_LOAD.ore, "rich": 8 * ORE_LOAD.rich}
const ORE_REGROW_SECONDS := 4
const COST := {
	"skywatch": 2100,
	"thermal": 1750,
	"exchange": 1600,
	"medic": 300,
	"pathfinder": 225,
	"guard": 375,
	"bunker": 500,
	"skyguard": 550,
	"lookout": 200,
	"radar": 500,
	"airfield": 1100,
	"jet": 900,
	"transport": 800,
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
	"skywatch": 35,
	"thermal": 30,
	"exchange": 28,
	"medic": 10,
	"pathfinder": 8,
	"guard": 13,
	"bunker": 16,
	"skyguard": 16,
	"lookout": 8,
	"radar": 14,
	"airfield": 26,
	"jet": 20,
	"transport": 18,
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
const DEMAND := {
	"skywatch": 65,
	"exchange": 25,
	"skyguard": 15,
	"radar": 20,
	"airfield": 30,
	"barracks": 20,
	"refinery": 15,
	"factory": 60,
	"ops": 50,
	"post": 5
}
const SIZE := {
	"skywatch": Vector2i(3, 3),
	"thermal": Vector2i(3, 3),
	"exchange": Vector2i(3, 3),
	"inn": Vector2i(2, 2),
	"hall": Vector2i(3, 3),
	"warehouse": Vector2i(3, 3),
	"airport": Vector2i(3, 3),
	"hospital": Vector2i(3, 3),
	"depot": Vector2i(2, 2),
	"bunker": Vector2i.ONE,
	"lookout": Vector2i.ONE,
	"skyguard": Vector2i.ONE,
	"radar": Vector2i(2, 2),
	"airfield": Vector2i(6, 5),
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
const SITES := ["pump", "workshop", "substation", "hospital", "airport"]
const VEHICLES := ["miner", "scout", "armour", "carrier", "mcv"]
const HEALTH := {
	"skywatch": 1050,
	"thermal": 1600,
	"exchange": 1200,
	"inn": 680,
	"hall": 950,
	"warehouse": 820,
	"medic": 85,
	"pathfinder": 80,
	"guard": 245,
	"bunker": 980,
	"skyguard": 480,
	"lookout": 350,
	"radar": 520,
	"airfield": 1050,
	"jet": 245,
	"transport": 330,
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
	"medic": 2.35,
	"pathfinder": 3.1,
	"guard": 1.7,
	"jet": 8.8,
	"transport": 6.0,
	"mcv": 2.3,
	"miner": 3.0,
	"infantry": 2.1,
	"engineer": 2.35,
	"scout": 4.6,
	"armour": 2.0,
	"drone": 5.1,
	"carrier": 2.9
}
const RANKS := [
	{"name": "Rookie", "kills": 0, "bonus": 0},
	{"name": "Veteran", "kills": 1, "bonus": 20},
	{"name": "Elite", "kills": 3, "bonus": 40},
]
const DAMAGE := {
	"pathfinder": 11,
	"guard": 18,
	"bunker": 31,
	"skyguard": 65,
	"jet": 78,
	"infantry": 14,
	"scout": 24,
	"armour": 49,
	"post": 37,
	"carrier": 23
}
const RANGE := {
	"pathfinder": 4.4,
	"guard": 3.8,
	"bunker": 5.6,
	"skyguard": 9.0,
	"jet": 5.8,
	"infantry": 4.1,
	"scout": 5.4,
	"armour": 6.2,
	"post": 7.2,
	"carrier": 5.1
}


static func defence_radius(kind: String) -> float:
	if kind == "lookout":
		return LOOKOUT_SIGHT
	return RANGE.get(kind, 0.) if kind in DEFENCES else 0.


static func tab(kind: String) -> int:
	if kind in LANDMARKS.values():
		return 0
	for i in ITEMS.size():
		if kind in ITEMS[i]:
			return i
	return -1
