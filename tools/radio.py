"""Render short public domain Piper voices. See CREDITS.md for model names."""
from pathlib import Path
import sys
import json
import numpy as np
import soundfile as sf
from piper_tts import PiperVoice, SynthesisConfig
from scipy.signal import butter, sosfilt, resample_poly

LINES = {
    'cori': {
        'welcome': 'Command online. Welcome back.',
        'start': 'We have control. Deploy the construction vehicle.',
        'hq': 'Headquarters established.',
        'build': 'Construction started.',
        'ready': 'Structure ready for placement.',
        'low': 'Power deficit. Production slowed.',
        'restored': 'Power restored.',
        'funds': 'Waiting for funds.',
        'capture': 'Site secured.',
        'lost': 'We have lost a site.',
        'warning': 'Our base is under attack!',
        'critical': 'Headquarters in danger!',
        'victory': 'Area secured. Excellent work, Commander.',
        'defeat': 'Our command post has fallen. Pull everyone back.',
        'ability': 'Support is on the way.',
        'online': 'Special ability available.',
        'hold': 'Production paused.',
        'cancel': 'Order cancelled.',
        'blocked': "Can't build there.",
        'miner': 'Miner operational.',
        'unit': 'New unit ready.',
        'grid': 'Reserve power ending in ten seconds.'
    },
    'bryce': {
        'select1': 'On station.', 'select2': 'Standing by.', 'select3': 'Ready for orders.',
        'move1': 'Rolling out.', 'move2': 'On our way.', 'move3': 'Copy that.',
        'attack1': 'Contact! Moving in.', 'attack2': "We've got this.", 'attack3': 'On it!',
        'engineer': 'Engineer reporting.', 'mine': "Heading to the ore field.",
        'claim': 'Taking the site.', 'stop': 'Holding here.', 'rally': 'Rally point confirmed.',
        'loaded': 'All aboard.', 'guard': 'Holding this position.'
    }
}
captions = {key: line for lines in LINES.values() for key, line in lines.items()}
Path('assets/audio/captions.json').write_text(json.dumps(captions, indent=2)+'\n')
rng = np.random.default_rng(121)
for role, lines in LINES.items():
    model = PiperVoice.load(Path(sys.argv[1]) / (role + '.onnx'))
    config = SynthesisConfig(length_scale=.94 if role=='cori' else .9, noise_scale=.47)
    for name, text in lines.items():
        x = np.concatenate([part.audio_float_array for part in model.synthesize(text, config)])
        rate = model.config.sample_rate
        active = np.where(abs(x) > .015)[0]
        x = x[max(0, active[0]-800):active[-1]+2000]
        x = resample_poly(x, 100, 94 if role=='cori' else 89)
        x = np.tanh(x * 3.8)
        band = (135,6200) if role=='cori' else (260,3650)
        x = sosfilt(butter(3, band, fs=rate, output='sos', btype='bandpass'), x)
        x = .65*np.tanh(1.7*x)
        if role=='bryce':
            x = np.pad(x, (660,1200))
            x += rng.normal(0,.075,len(x)) * np.exp(-np.arange(len(x))/400)
            x += rng.normal(0,.04,len(x)) * np.exp(-np.arange(len(x))[::-1]/500)
        x[:100] *= np.linspace(0,1,100)
        x[-200:] *= np.linspace(1,0,200)
        sf.write('assets/audio/'+name+'.ogg', x, rate, subtype='VORBIS')
