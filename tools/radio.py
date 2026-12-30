"""Render the command and field voices offline with Kokoro. See CREDITS.md."""
import json
import re
from pathlib import Path
import sys

import numpy as np
import soundfile as sf
from kokoro_onnx import Kokoro
from scipy.signal import butter, sosfilt

LINES = {
    'af_heart': {
        'welcome': 'Welcome back, Commander.',
        'start': "We're in position. Deploy the construction vehicle.",
        'hq': 'Headquarters established.',
        'build': 'Construction started.',
        'ready': 'Ready to build. Pick a spot.',
        'low': "We're low on power.",
        'restored': 'Power restored.',
        'funds': 'Waiting for funds.',
        'capture': 'Site secured.',
        'lost': 'We have lost a site.',
        'warning': 'Our base is under attack!',
        'critical': 'Headquarters in danger!',
        'victory': 'Area secured. Excellent work, Commander.',
        'defeat': 'Our command post has fallen. Pull everyone back.',
        'ability': 'Confirmed.',
        'online': 'Your special ability is ready.',
        'hold': 'Production paused.',
        'cancel': 'Order cancelled.',
        'blocked': "Can't build there.",
        'miner': 'Miner operational.',
        'unit': 'New unit ready.',
        'grid': 'Reserve power ending in ten seconds.',
        'refinery_hit': 'Our refinery is under attack!',
        'power_hit': 'Power station under attack!',
        'airfield_hit': 'Our airfield is under attack!',
        'air_contact': 'Enemy aircraft detected.',
        'evacuated': 'Garrison evacuated.',
        'reinforce': 'Reinforcements have arrived.',
        'bridge_open': 'Bridge crossing restored.',
        'repair_complete': 'Repairs complete.',
        'occupied': 'Building occupied.',
        'oil': 'Oil pump secured.',
        'built': 'Construction complete.',
        'draw': 'Both sides are standing down.'
    },
    'am_michael': {
        'select1': 'Go ahead.', 'select2': 'What do you need?', 'select3': "We're ready.",
        'move1': 'Rolling out.', 'move2': 'On our way.', 'move3': 'Copy that.',
        'attack1': 'Contact! Moving in.', 'attack2': "We've got this.", 'attack3': 'On it!',
        'stop': 'Holding here.', 'rally': 'Rally point confirmed.',
        'guard': 'Holding this position.'
    }
}
# Mechanical imagery is reserved for routine status lines. Urgent calls stay literal.
LINES["af_heart"].update(
    build2="The crew's on it.", build3="Work order signed.",
    built2="Last rivet's in.", built3="The new site's ready.",
    online2="Special ability standing by.", online3="Special ability charged.",
    funds2="Out of funds. Waiting on a delivery.",
    low2="Grid overloaded. We need more power.",
    restored2="Grid's back up.", restored3="Full power restored.",
    hq2="Headquarters online. Boilers lit.",
    hold2="Work on hold.", cancel2="Work order cancelled.",
    oil2="Oil's flowing.", capture2="Site under our control.",
    warning2="Enemy at our base!", warning3="We're taking fire at the base!",
)
# Separate announcer recordings, with identical gameplay information.
for alliance, actor in [("pact", "bm_fable"), ("independent", "af_sarah")]:
    LINES[actor] = {f"{alliance}/{key}": line for key, line in LINES["af_heart"].items()}
# Use the existing Michael takes for infantry. Each crew gets two selections,
# two moves, a hold response and optional combat calls.
CAST = {
    "breaker": ("am_echo", "Breaker team here.", "You called?",
                "Taking the long way.", "Moving now.", "We'll stay put.", "Ready for this!"),
    "ranger": ("am_liam", "Rangers.", "Eyes open.",
               "On our feet.", "We're moving.", "Staying here.", "Contact!"),
    "sentinel": ("bm_george", "Sentinel here.", "Driver ready.",
                 "Let's roll.", "Moving out.", "Stopping here.", "We see them."),
    "spotter": ("bf_lily", "Spotter here.", "What can I find for you?",
                "I'll take a look.", "On my way.", "Watching from here.", "Movement ahead!"),
    "mammoth": ("am_onyx", "Mammoth crew.", "Engine's warm.",
                "Rolling.", "Clear the road.", "Brakes on.", "We're in it now!"),
    "outrider": ("bm_daniel", "Outriders.", "Route check?",
                 "Right behind you.", "Changing lanes.", "Pulling up.", "Here we go."),
    "warden": ("am_fenrir", "Warden team.", "We're with you.",
               "On the way.", "Stepping out.", "We hold here.", "We've got this."),
    "vaquero": ("am_puck", "Vaquero here.", "All set.",
                "Taking the back roads.", "On the move.", "Parking here.", "Stay sharp!"),
    "engineer": ("bm_george", "Engineer here.", "What needs fixing?",
                 "Bringing my tools.", "I'll head over.", "I'll wait here.", None),
    "medic": ("af_bella", "Medic here.", "Who's hurt?",
              "I'm on my way.", "Coming through!", "I'll stay here.", None),
    "pathfinder": ("bm_daniel", "Pathfinder.", "What can I check for you?",
                   "I'll take a look.", "Moving quietly.", "Watching from here.", "Contact ahead!"),
    "guard": ("am_onyx", "Shield team ready.", "We've got you covered.",
              "Moving up.", "Stay behind us.", "Holding here.", "Shields up!"),
    "mcv": ("bm_george", "Construction crew.", "Where are we setting up?",
            "Packing up.", "Let's find a site.", "Parking here.", None),
    "miner": ("am_eric", "Hauler here.", "How's the ore looking?",
              "Truck's rolling.", "Changing course.", "Brakes on.", None),
    "scout": ("am_puck", "Scout car ready.", "Where to?",
              "On the road.", "Let's go!", "Pulling over.", "I see them!"),
    "armour": ("am_fenrir", "Tank crew ready.", "Driver standing by.",
               "Tracks rolling.", "On the move.", "Full stop.", "We're on it!"),
    "carrier": ("bm_lewis", "Carrier standing by.", "Room on board.",
                "All aboard. Let's go.", "Taking the crew over.", "Stopping here.", "Contact!"),
    "drone": ("af_kore", "Drone link up.", "Camera online.",
              "Scanning ahead.", "Changing course.", "Holding overhead.", None),
    "jet": ("am_echo", "Flight lead here.", "Ready for takeoff.",
            "We're on our way.", "Course set.", "Heading home.", "Going in!"),
    "transport": ("am_liam", "Airlift ready.", "Pilot here.",
                  "Wheels up.", "On approach.", "Returning to base.", None),
}
ATTACK_ALTERNATES = {
    "breaker": "We're on it.",
    "ranger": "Moving to contact.",
    "sentinel": "We have a visual.",
    "spotter": "Eyes on them.",
    "mammoth": "Taking them on.",
    "outrider": "Going in.",
    "warden": "Standing firm.",
    "vaquero": "Time to ride.",
    "pathfinder": "I see them.",
    "guard": "Stay close.",
    "scout": "Contact, straight ahead.",
    "armour": "Understood.",
    "carrier": "Hang on.",
    "jet": "On approach.",
}
READY = {
    "breaker": "Breaker team reporting.",
    "ranger": "Rangers on station.",
    "sentinel": "Sentinel crew ready.",
    "spotter": "Spotter reporting.",
    "mammoth": "Mammoth ready.",
    "outrider": "Outrider on the road.",
    "warden": "Warden team reporting.",
    "vaquero": "Vaquero ready.",
    "infantry": "Infantry reporting.",
    "engineer": "Engineer on site.",
    "medic": "Medic on duty.",
    "pathfinder": "Pathfinder ready.",
    "guard": "Shield team reporting.",
    "miner": "Hauler ready for work.",
    "scout": "Scout car standing by.",
    "armour": "Tank crew reporting.",
    "carrier": "Carrier ready to load.",
    "drone": "Drone online.",
    "jet": "Jet ready for takeoff.",
    "transport": "Airlift standing by.",
}
for unit, line in READY.items():
    actor = "am_michael" if unit == "infantry" else CAST[unit][0]
    LINES.setdefault(actor, {})[f"units/{unit}_ready"] = line

for unit, (actor, *takes) in CAST.items():
    lines = LINES.setdefault(actor, {})
    for cue, line in zip(("select1", "select2", "move1", "move2", "hold", "attack"), takes):
        if line:
            lines[f"units/{unit}_{cue}"] = line
    if unit in ATTACK_ALTERNATES:
        lines[f"units/{unit}_attack2"] = ATTACK_ALTERNATES[unit]
LINES["bm_george"]["claim"] = "I'll take care of that site."
LINES["am_eric"]["mine"] = "Heading to the ore field."
LINES["bm_lewis"]["loaded"] = "Everyone's aboard."
LINES["am_liam"]["air_loaded"] = "Passengers aboard."

# Every new response stays in character, including the context order and
# ready message. Keep these separate from the three strategic announcers.
EXTRA = {
    "breaker": ("Gloves on.", "Make a gap.", "We're through!"),
    "ranger": ("Boots laced.", "Follow my lead.", "Close in!"),
    "sentinel": ("Pressure steady.", "Let the flywheel spin.", "Brace for impact!"),
    "spotter": ("Glass is clear.", "I'll find a vantage point.", "Got eyes on them."),
    "mammoth": ("All six cylinders.", "Let her crawl.", "Give it everything!"),
    "outrider": ("Motor's hot.", "Taking the outside lane.", "Here comes trouble!"),
    "warden": ("Wardens listening.", "Keep in step.", "Stand together!"),
    "vaquero": ("Ready for dust.", "Kicking up dust.", "Hang on tight!"),
    "engineer": ("Spanner in hand.", "I'll follow the pipes.", None),
    "medic": ("Kit's packed.", "Clear a path, please.", None),
    "pathfinder": ("Quiet down. I'm listening.", "Taking the footpath.", "Company ahead!"),
    "guard": ("Right beside you.", "Keep behind me.", "Hold the line!"),
    "mcv": ("Site foreman here.", "Mind the outriggers.", None),
    "miner": ("Winch is good.", "Watch the back end.", None),
    "scout": ("Engine's ticking over.", "Through the side streets.", "Moving in fast!"),
    "armour": ("Oil pressure's good.", "Open the throttle.", "Make it count!"),
    "carrier": ("Doors are open.", "Easy on the corners.", "Everyone down!"),
    "drone": ("Feed is clear.", "Sweeping the district.", None),
    "jet": ("Flight deck, go ahead.", "Climbing out.", "Coming around!"),
    "transport": ("Cargo secure.", "Lifting off.", None),
}
for unit, takes in EXTRA.items():
    for cue, text in zip(("select3", "move3", "attack3"), takes):
        if text:
            LINES[CAST[unit][0]][f"units/{unit}_{cue}"] = text
LINES["am_michael"].update(select4="Loud and clear.", move4="Double time!", attack4="Together now!")
LINES["bm_george"].update(claim2="I'll get the works running.", claim3="Give me a minute with the valves.")
LINES["am_eric"].update(mine2="Time to fill the hopper.", mine3="Back to the dig.")
LINES["bm_lewis"]["loaded2"] = "Doors shut. Good to go."
LINES["am_liam"]["air_loaded2"] = "Cabin secure."
reports = re.findall(r'"report":\s*"([^"]+)"', Path("game/campaign/story.gd").read_text())
assert len(reports) == 6
for i, role in enumerate(("bf_emma", "bf_emma", "bf_emma", "af_jessica", "af_bella", "af_bella")):
    LINES.setdefault(role, {})[f"briefing_{i}"] = reports[i]

# Short field reports use the same crews as the corresponding orders.
for role, event, takes in [
    ("am_michael", "incoming", ["Incoming! Get down!", "Keep your heads down!"]),
    ("am_fenrir", "hull", ["We've lost a track guard!", "Hull's taking a beating!"]),
    ("am_puck", "contact", ["Contact on the road ahead!", "I've got movement up front."]),
    ("bm_george", "span", ["Bridge is open. Come across.", "Deck's secure. Roll them through."]),
    ("af_bella", "wounded", ["I've got wounded here!", "Stretcher team, over here!"]),
]:
    for i, take in enumerate(takes):
        LINES.setdefault(role, {})["units/report_" + event + ("2" if i else "")] = take

captions = {key: line for lines in LINES.values() for key, line in lines.items()}
Path('assets/audio/captions.json').write_text(json.dumps(captions, indent=2)+'\n')

Path("assets/audio/units").mkdir(exist_ok=True)
for folder in ("pact", "independent"):
    (Path("assets/audio") / folder).mkdir(exist_ok=True)
models = Path(sys.argv[1])
voice = Kokoro(str(models / "kokoro-v1.0.onnx"), str(models / "voices-v1.0.bin"))
for role, lines in LINES.items():
    for name, text in lines.items():
        recast = "--recast" in sys.argv and (
            name.startswith(("units/ranger_", "units/engineer_", "units/jet_", "units/scout_", "units/outrider_"))
            or name == "claim"
        )
        path = Path("assets/audio") / (name+".ogg")
        if not recast and "--missing" in sys.argv and path.is_file():
            if "--repair" not in sys.argv:
                continue
            prior, _ = sf.read(path)
            if np.max(abs(prior)) < .95 and np.sqrt(np.mean(prior*prior)) > .106:
                continue
        pace = 1.04 if role == 'af_heart' else 1.01
        if name.startswith("units/"):
            pace = 1.095 if "attack" in name else 1.055
        if name.startswith("briefing_"):
            pace = .985
        x, rate = voice.create(text, voice=role, speed=pace, lang="en-gb" if role.startswith("b") else "en-us")
        # Retain breath, consonants and the original pitch. Strip only sub-bass.
        x = sosfilt(butter(2, 65, fs=rate, output="sos", btype="highpass"), x)
        audible = np.flatnonzero(abs(x) > .003)
        x = x[max(0, audible[0]-960):audible[-1]+2400]
        level = np.sqrt(np.mean(x*x))
        # Round only strong peaks before encoding. Preserve soft consonants.
        x *= .133 / max(level, .001)
        x = np.where(abs(x) < .47, x, np.sign(x)*(.47+.31*np.tanh((abs(x)-.47)/.31)))
        x[:96] *= np.linspace(0, 1, 96)
        x[-240:] *= np.linspace(1, 0, 240)
        print(name, flush=True)
        for attempt in range(4):
            sf.write(path, x, rate, subtype='VORBIS', compression_level=.7)
            decoded, _ = sf.read(path)
            peak = np.max(abs(decoded))
            if peak < .95:
                break
            x *= .88/peak
