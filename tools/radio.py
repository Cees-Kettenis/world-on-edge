"""Render the command and field voices offline with Kokoro. See CREDITS.md."""
import json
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
        'grid': 'Reserve power ending in ten seconds.'
    },
    'am_michael': {
        'select1': 'Go ahead.', 'select2': 'What do you need?', 'select3': "We're ready.",
        'move1': 'Rolling out.', 'move2': 'On our way.', 'move3': 'Copy that.',
        'attack1': 'Contact! Moving in.', 'attack2': "We've got this.", 'attack3': 'On it!',
        'stop': 'Holding here.', 'rally': 'Rally point confirmed.',
        'guard': 'Holding this position.'
    }
}
# Use the existing Michael takes for infantry. Each other crew gets its own
# actor, two selections, two moves, a hold response and optional combat call.
CAST = {
    "engineer": ("bf_emma", "Engineer here.", "What needs fixing?",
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
    "scout": ("af_nova", "Scout car ready.", "Where to?",
              "On the road.", "Let's go!", "Pulling over.", "I see them!"),
    "armour": ("am_fenrir", "Tank crew ready.", "Driver standing by.",
               "Tracks rolling.", "On the move.", "Full stop.", "We're on it!"),
    "carrier": ("bm_lewis", "Carrier standing by.", "Room on board.",
                "All aboard. Let's go.", "Taking the crew over.", "Stopping here.", "Contact!"),
    "drone": ("af_kore", "Drone link up.", "Camera online.",
              "Scanning ahead.", "Changing course.", "Holding overhead.", None),
    "jet": ("bf_alice", "Flight lead here.", "Ready for takeoff.",
            "We're on our way.", "Course set.", "Heading home.", "Going in!"),
    "transport": ("am_liam", "Airlift ready.", "Pilot here.",
                  "Wheels up.", "On approach.", "Returning to base.", None),
}
READY = {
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
LINES["bf_emma"]["claim"] = "I'll take care of that site."
LINES["am_eric"]["mine"] = "Heading to the ore field."
LINES["bm_lewis"]["loaded"] = "Everyone's aboard."
LINES["am_liam"]["air_loaded"] = "Passengers aboard."

captions = {key: line for lines in LINES.values() for key, line in lines.items()}
Path('assets/audio/captions.json').write_text(json.dumps(captions, indent=2)+'\n')

Path("assets/audio/units").mkdir(exist_ok=True)
models = Path(sys.argv[1])
voice = Kokoro(str(models / "kokoro-v1.0.onnx"), str(models / "voices-v1.0.bin"))
for role, lines in LINES.items():
    for name, text in lines.items():
        if "--missing" in sys.argv and (Path("assets/audio") / (name+".ogg")).is_file():
            continue
        pace = 1.04 if role == 'af_heart' else 1.01
        x, rate = voice.create(text, voice=role, speed=pace, lang="en-gb" if role.startswith("b") else "en-us")
        # Retain breath, consonants and the original pitch. Strip only sub-bass.
        x = sosfilt(butter(2, 65, fs=rate, output="sos", btype="highpass"), x)
        audible = np.flatnonzero(abs(x) > .003)
        x = x[max(0, audible[0]-960):audible[-1]+2400]
        level = np.sqrt(np.mean(x*x))
        x *= min(.13 / level, .93 / np.max(abs(x)))
        x[:96] *= np.linspace(0, 1, 96)
        x[-240:] *= np.linspace(1, 0, 240)
        sf.write('assets/audio/'+name+'.ogg', x, rate, subtype='VORBIS', compression_level=.7)
