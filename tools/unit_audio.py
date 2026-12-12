"""Render skirmish movement cues offline. No sampled recordings."""
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt

OUT = Path("assets/audio/motion")
OUT.mkdir(exist_ok=True)
SR = 32000
TAU = np.pi * 2
rng = np.random.default_rng(417)


def noise(t, lo, hi):
    filt = butter(2, (lo, hi), fs=SR, output="sos", btype="bandpass")
    x = sosfilt(filt, rng.normal(size=len(t)))
    return x / np.std(x)


def render(name, x, loop=False):
    x = np.tanh(x)
    if loop:
        # Blend the overrun into the start, preserving the cadence at the seam.
        n = SR // 2
        ramp = np.linspace(0, np.pi / 2, n)
        x[:n] = x[:n] * np.sin(ramp)**2 + x[-n:] * np.cos(ramp)**2
        x = x[:-n]
    else:
        x[:48] *= np.linspace(0, 1, 48)
        x[-360:] *= np.linspace(1, 0, 360)
    x *= min(.86 / max(abs(x)), .19 / np.std(x))
    sf.write(OUT / (name + ".ogg"), x, SR, subtype="VORBIS", compression_level=.64)


# Heel, toe, grit and the separate sound of gear settling on the next step.
for kind, pitch, grit, gear, weight in [
    ("infantry", 102, 2200, 540, .24),
    ("engineer", 118, 1600, 1850, .39),
    ("medic", 142, 3300, 780, .15),
    ("pathfinder", 154, 4900, 360, .10),
    ("guard", 74, 1250, 310, .48),
]:
    t = np.arange(int(SR * .32)) / SR
    for foot in range(2):
        f = pitch * (1 - .074 * foot)
        x = .5 * noise(t, f*.6, f*1.7) * np.exp(-t*39)
        x += .25 * np.sin(TAU*f*t) * np.exp(-t*46)
        x += .18 * noise(t, 470, grit) * np.exp(-t*23)
        x += .17 * noise(t, 130, 650) * np.exp(-((t-.063)/.031)**2)
        for delay in rng.uniform(.01, .155, 10):
            x += .08 * noise(t, 2300, 7400) * np.exp(-((t-delay)/.003)**2)
        for delay, ratio in [(.046, 1), (.088, 1.53)]:
            age = np.maximum(0, t - delay)
            x += weight * np.sin(TAU * gear * ratio * age) * np.exp(-age*34)
        render(f"{kind}_{foot}", x)


t = np.arange(round(SR * 4.5)) / SR
# Diesel pulse rate, running gear cadence, track clank, transmission whine.
for kind, rpm, tread, steel, whine in [
    ("armour", 36, 13, .68, 480),
    ("carrier", 49, 18, .37, 730),
    ("miner", 30, 6, .14, 380),
    ("mcv", 41, 8, .24, 290),
    ("scout", 74, 21, .035, 1100),
]:
    phase = TAU * np.cumsum(rpm * (1 + .019*np.sin(3*t) + .008*np.sin(7*t))) / SR
    x = sum(.32 * np.sin(phase*i + i**2) / i**.6 for i in range(1, 13))
    x += .19 * noise(t, 48, 172) + .06 * noise(t, 170, 900)
    x *= .78 + .22 * np.cos(phase)
    x += .041 * np.sin(phase * whine / rpm)
    x += .06 * noise(t, 600, 3200) * (.7 + .3*np.cos(TAU*tread*t))
    for i in range(int(4.5*tread)):
        start = int(SR*(i + rng.uniform(0, .12))/tread)
        a = t[:min(SR//9, len(x)-start)]
        clack = noise(a, 560, 4800) + np.sin(TAU*a*rng.uniform(490, 650))
        x[start:start+len(a)] += steel * clack * np.exp(-a * 79)
    render(kind, x, True)

for kind, fundamental, pulse, air in [
    ("drone", 145, 41, .045), ("jet", 586, 2, .21), ("transport", 64, 17, .13),
]:
    phase = TAU*fundamental*t + .93*np.sin(5*t)
    x = air * (noise(t, 65, 370) + .53*noise(t, 600, 5900))
    for h in (1, 2, 3, 5):
        x += (.045 if kind == "jet" else .12) * (np.sin(phase*h) + .6*np.sin(phase*h*1.013))/h
    x *= .74 + .26*np.sin(TAU*pulse*t)
    render(kind, x, True)
