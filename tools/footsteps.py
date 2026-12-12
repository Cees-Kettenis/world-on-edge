"""Edit Corsica_S gravel footsteps for close-up movement. See CREDITS.md."""
from fractions import Fraction
from pathlib import Path
import sys

import numpy as np
import soundfile as sf
from scipy.signal import butter, resample_poly, sosfilt

source = Path(sys.argv[1])
output = Path("assets/audio/motion")
output.mkdir(exist_ok=True)
rate = 32000

# Pick distinct sequences and soften the gravel crunch, especially on heavier steps.
for kind, takes, speed, cutoff, weight in [
    ("infantry", (7, 14, 8, 15), .96, 2400, .88),
    ("engineer", (1, 9, 6, 13), .91, 1900, .85),
    ("medic", (3, 17, 2, 11), 1.04, 2500, .72),
    ("pathfinder", (5, 16, 18, 6), 1.09, 2100, .62),
    ("guard", (10, 12, 4, 9), .81, 1450, 1.),
]:
    for i, take in enumerate(takes):
        file = next(source.rglob(f"Corsica_S-Walking_on_snow_covered_gravel_{take:02}.flac"))
        audio, sr = sf.read(file, always_2d=True)
        ratio = Fraction(rate / (sr * speed)).limit_denominator(500)
        x = resample_poly(audio.mean(axis=1), ratio.numerator, ratio.denominator)
        x = sosfilt(butter(2, (55, cutoff), fs=rate, btype="bandpass", output="sos"), x)
        x = x[:int(.36 * rate)]
        x[:320] *= np.linspace(0, 1, 320)
        x[-4800:] *= np.linspace(1, 0, 4800)**2
        x *= min(.72 / np.max(np.abs(x)), .115 / np.std(x)) * weight
        sf.write(output / f"{kind}_{i}.ogg", x, rate, subtype="VORBIS", compression_level=.64)
