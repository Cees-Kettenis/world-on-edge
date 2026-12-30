extends RefCounted
## The campaign ledger is separate from the player's skirmish setup.
const SAVE := "user://double-sold.cfg"
const ROUTES := [
	["hospital"],
	["warehouse", "depot"],
	["depot", "airport"],
	["pump", "warehouse"],
	["pump", "substation", "hospital"],
	["depot", "airport"]
]
const MISSIONS := [
	{
		"name": "Night shift",
		"place": "Port Kestrel",
		"time": "21:40",
		"map": 0,
		"player": 1,
		"enemy": 3,
		"swap": false,
		"minutes": 6,
		"speaker": "Marta Voss   /   Bridge control",
		"report":
		"The hospital is down to its last battery. I have two generators on the quay and nobody to sign for them. Can you get them to the ward?",
		"brief":
		[
			"Deploy the HQ. Build a power plant and barracks.",
			"Send an engineer to claim the hospital.",
			"Park both generator carriers beside the hospital."
		],
		"ending":
		"The ward lights come on. A second dispatcher calls about those same two generators. He has a receipt."
	},
	{
		"name": "The other receipt",
		"place": "East customs yard",
		"time": "20:40",
		"map": 0,
		"player": 3,
		"enemy": 1,
		"swap": true,
		"minutes": 7,
		"speaker": "Marta Voss   /   One hour earlier",
		"report":
		"I can see your payment, Captain. Move the shipment through customs. Bring the carrier across to the west bank so I can check the seals myself.",
		"brief":
		[
			"Garrison the customs warehouse with infantry.",
			"Drive the carrier there for its inspection.",
			"Reopen the bridge and reach the west quay."
		],
		"ending":
		"Marta reads the serial number aloud. It matches the hospital release order, right down to the damaged seal."
	},
	{
		"name": "Last sailing",
		"place": "Port Kestrel",
		"time": "23:10",
		"map": 0,
		"player": 2,
		"enemy": 3,
		"swap": false,
		"minutes": 8,
		"speaker": "Marta Voss   /   Bridge control",
		"report":
		"The dock crew is still on the far bank. I have one generator left. Give it to bridge control for the short crossing or light the airport for an evacuation flight.",
		"brief":
		[
			"Send an engineer to the bridge depot or airport.",
			"Take the rescue carrier to the stranded crew.",
			"Return the crew to the chosen exit."
		],
		"ending":
		"Both crews are accounted for. The duplicate shipping order points to another consignment, already on a train."
	},
	{
		"name": "The red seal",
		"place": "Mesa Norte rail yard",
		"time": "14:05",
		"map": 1,
		"player": 0,
		"enemy": 6,
		"swap": false,
		"minutes": 8,
		"speaker": "June Bell   /   Customs office",
		"report":
		"There's a hold on the freight train. The crew needs a minute to inspect the records. Mexico paid for this cargo too, and the heat just took out their water supply.",
		"brief":
		[
			"Capture the oil pump to power the yard.",
			"Garrison the freight warehouse with infantry.",
			"Keep both for 60 uninterrupted seconds."
		],
		"ending":
		"The manifest confirms the sale. Customs lifts the hold. The relief train pulls away with its seals intact."
	},
	{
		"name": "Waterline",
		"place": "Las Dos Aguas",
		"time": "18:30",
		"map": 3,
		"player": 6,
		"enemy": 0,
		"swap": true,
		"minutes": 10,
		"speaker": "Inés Luna   /   Municipal water district",
		"report":
		"We've unloaded the pumps, but the backup grid cannot carry the whole city. Restore the three links. I'll keep the valves closed until the pressure settles.",
		"brief":
		[
			"Secure your oil pump and the local substation.",
			"Send an engineer to the island hospital.",
			"Keep all three sites for 90 seconds."
		],
		"ending":
		"Water reaches the hill district at dusk. Two crews on opposite sides of a river read the same pressure gauge, and this time the numbers agree."
	},
	{
		"name": "Cut the line",
		"place": "Las Dos Aguas",
		"time": "19:15",
		"map": 3,
		"player": 6,
		"enemy": 0,
		"swap": true,
		"minutes": 7,
		"speaker": "Inés Luna   /   Dispatch",
		"report":
		"A convoy is coming to seize the pumps. The drivers have the same forged orders. Drop the shortcut, then get the original paperwork out by air.",
		"brief":
		[
			"Send an engineer to the enemy bridge depot.",
			"Keep the engineer safe for four seconds.",
			"Capture the airport and hold it for a minute."
		],
		"ending":
		"The control tower reads the original order over the convoy channel. One by one the drivers turn back."
	}
]


static func settings(index: int) -> Dictionary:
	var story: Dictionary = MISSIONS[index]
	return {
		"map": story.map,
		"player": story.player,
		"enemy": story.enemy,
		"swap": story.swap,
		"level": -1,
		"campaign": true,
		"funds": 2,
		"army": 0 if index == 0 else 2,
		"victory": 0,
		"crates": 0,
		"repack": 0
	}


static func completed(path := SAVE) -> int:
	var profile := ConfigFile.new()
	if profile.load(path) != OK:
		return 0
	return clampi(int(profile.get_value("campaign", "completed", 0)), 0, MISSIONS.size())


static func record(index: int, path := SAVE) -> Error:
	var previous := completed(path)
	if index < 0:
		return ERR_INVALID_PARAMETER
	if index < previous:
		return OK
	if index != previous or index >= MISSIONS.size():
		return ERR_INVALID_PARAMETER
	var profile := ConfigFile.new()
	profile.set_value("campaign", "completed", index + 1)
	return profile.save(path)
