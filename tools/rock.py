"""Render the instrumental soundtrack offline. Sample sources and layout are in docs/audio.md."""

import argparse
import subprocess
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.ndimage import maximum_filter1d, uniform_filter1d
from scipy.signal import (
    butter,
    firwin2,
    minimum_phase,
    oaconvolve,
    resample_poly,
    sosfilt,
)

SR = 44100
NOTES = ["c", "db", "d", "eb", "e", "f", "gb", "g", "ab", "a", "bb", "b"]


def highpass(x, hz):
    return sosfilt(butter(2, hz, fs=SR, btype="highpass", output="sos"), x, axis=0)


def band(x, lo, hi):
    return sosfilt(butter(2, [lo, hi], fs=SR, btype="bandpass", output="sos"), x, axis=0)


def rms(x):
    return np.sqrt(np.mean(x * x) + 1e-12)


def samples(root):
    """Index the recorded takes by instrument, articulation and pitch."""
    bank = {}
    for voice, directory, attack, velocity in (
        ("bass", "sustain", "", "_ff"),
        ("black", "ord", "twang_", "_f"),
        ("green", "ord", "twang_", "_f"),
        ("backing", "ord", "twang_", "_mf"),
        ("black", "stac", "staccato_", ""),
        ("green", "stac", "staccato_", ""),
    ):
        guitar = "black" if voice == "backing" else voice
        folder = root / "Growlybass" if voice == "bass" else root / "Samples" / guitar
        location = folder / directory
        pitch_map = {}
        for p in sorted(location.glob(f"{attack}*{velocity}_rr?.wav")):
            note = p.stem[len(attack) :].split("_")[0]
            # Both libraries label middle C as c5.
            pitch = NOTES.index(note[:-1]) + int(note[-1]) * 12
            pitch_map.setdefault(pitch, []).append(p)
        if not pitch_map:
            raise FileNotFoundError(location)
        touch = "short" if directory == "stac" else "hard"
        bank[voice, touch] = pitch_map
    for p in sorted((root / "Big Rusty - Audizer Free Drum Kit").glob("*/*.wav")):
        bank[p.stem.removeprefix("Big Rusty - ")] = p
    return bank


@lru_cache(maxsize=320)
def string_sample(path, pitch, voice):
    """Keep the original pick noise. Calibrate the settled pitch against its harmonics."""
    x, rate = sf.read(path, frames=SR * 4)
    assert rate == SR and x.ndim == 1
    onset = np.flatnonzero(abs(x) > abs(x).max() * 0.055)[0]
    x = x[max(0, onset - 90) :]
    nominal = 440 * 2 ** ((pitch - 69) / 12)
    part = x[1100:22050]
    spectrum = abs(np.fft.rfft(part * np.hanning(len(part)), SR))
    # A few hard-picked bass and guitar samples settle slightly sharp.
    ratios = np.linspace(0.972, 1.03, 121)
    scores = np.zeros_like(ratios)
    for h in range(1, 7):
        scores += np.interp(nominal * ratios * h, np.arange(len(spectrum)), spectrum)
    tune = ratios[scores.argmax()]
    if voice == "bass":
        x = highpass(x, 32)
        x += 0.85 * band(x, 45, 158) - 0.22 * band(x, 1350, 7200)
    else:
        x = highpass(x, 62)
        x += 0.54 * band(x, 1400, 3900)
    return (x / rms(x[:5100])).astype("f"), tune


def kick_sample(x):
    # Keep the kick centred, with a low shell resonance and a distinct beater.
    x = x.mean(axis=1)[: SR // 2]
    t = np.arange(len(x)) / SR
    body = band(x, 45, 72) * np.exp(-t * 2)
    shell = band(x, 112, 230) * np.exp(-t * 7)
    beater = band(x, 2100, 5800) * np.exp(-t * 63)
    kick = body / rms(body[:3400]) + 0.41 * shell / rms(shell[:3400])
    kick += 0.5 * beater / rms(beater[:850]) + 0.24 * x / rms(x[:3400])
    return kick[:, None]


def drum_room(x):
    # A short pair of room mics for snare and toms. Keep the dry stick
    # transient intact and compress only the reflected sound.
    t = np.arange(SR // 3) / SR
    ir = np.random.default_rng(24).normal(size=(len(t), 2))
    ir *= (np.exp(-t * 17) * np.clip((t - 0.009) / 0.013, 0, 1))[:, None]
    ir /= np.linalg.norm(ir, axis=0)
    room = oaconvolve(band(x, 135, 7600), ir, axes=0)[: len(x)]
    power = uniform_filter1d(np.mean(room**2, axis=1), SR // 40)
    room *= (np.maximum(power, power.max() * 0.01) ** -0.25)[:, None]
    return x + room * (0.33 * rms(x[:3400]) / rms(room[:4400]))


@lru_cache(maxsize=48)
def drum_sample(path):
    x, rate = sf.read(path, always_2d=True)
    assert rate == 48000
    x = resample_poly(x, 147, 160, axis=0)[: SR * 4]
    x = highpass(x, 34)
    if "Kick" in path.name:
        x = kick_sample(x)
    elif "Snare" in path.name or "Rimshot" in path.name:
        x += 0.65 * band(x, 150, 255) + 1.15 * band(x, 1800, 6400)
        x = drum_room(x)
    elif "Tom" in path.name:
        x += 0.55 * band(x, 80, 190) + 2.5 * band(x, 1700, 4800)
        x = drum_room(x)
        x *= np.exp(-np.arange(len(x))[:, None] * 3.5 / SR)
    x[-1800:] *= np.linspace(1.0, 0.0, 1800)[:, None]
    return (x / rms(x[:3400])).astype("f")


@lru_cache(maxsize=1)
def cabinet():
    # A closed-back cabinet response with a low resonance, a midrange dip,
    # cone breakup peaks and a steep roll-off above the guitar's presence band.
    hz = [
        0,
        50,
        75,
        110,
        145,
        220,
        390,
        570,
        780,
        1130,
        1470,
        1820,
        2500,
        3100,
        3750,
        4400,
        5300,
        6800,
        9200,
        SR / 2,
    ]
    db = [-54, -20, -7, 2, 0, 0, -4, -6, -3, 1, -2, 3, 2, 4, 0, 2, -10, -25, -48, -65]
    # minimum_phase halves the filter length and takes the square root of the response.
    return minimum_phase(firwin2(2049, hz, 10 ** (np.array(db) / 10), fs=SR)).astype("f")


def guitar_amp(x, loop):
    # Process the two players separately, including the previous beat at
    # the loop boundary. Keep the dry pick onset alongside the valve sound.
    if loop:
        x = np.concatenate((x[-SR:], x, x[:SR]))
    x = highpass(x, 68).astype("f")
    bright = x + 1.45 * highpass(x, 740).astype("f")
    up = resample_poly(bright, 2, 1, axis=0)
    # Two smooth gain stages give chords a longer sustain between pick attacks.
    preamp = np.tanh(up * 2.45)
    valve = resample_poly(np.tanh(preamp * 2.15), 1, 2, axis=0)
    # A small amount of crossfeed keeps the two sides together in headphones.
    y = oaconvolve(0.83 * valve + 0.17 * x, cabinet()[:, None], axes=0, mode="full")[: len(x)]
    if loop:
        y = y[SR:-SR]
    return 0.9 * y + 0.24 * y[:, ::-1]


@lru_cache(maxsize=4)
def machine(kind):
    """Short original percussion, with the strikes damped before the next snare."""
    t = np.arange(SR // 2) / SR
    noise = np.random.default_rng(83).standard_normal(len(t))
    if kind == "vent":
        x = band(noise, 540, 5600) * np.minimum(1, t * 35) * np.exp(-t * 10)
    else:
        # A steel plate and a much deeper press ram have inharmonic overtones.
        freq = 313 if kind == "plate" else 106
        x = sum(
            np.sin(2 * np.pi * freq * ratio * t) * np.exp(-t * (9 + ratio * 5)) / ratio**0.6
            for ratio in (1, 1.52, 2.78, 4.16, 6.31, 9.42)
        )
        x += 1.4 * band(noise, 370, 4900) * np.exp(-t * 69)
    x *= np.minimum(1, t * 1800) * np.minimum(1, (0.5 - t) * 16)
    return (x / rms(x[:3400])).astype("f")


@lru_cache(maxsize=16)
def motor(kind, frames):
    """Short mechanical gestures with their release locked to the next beat."""
    t = np.arange(frames) / SR
    u = t / (frames / SR)
    noise = np.random.default_rng(732).standard_normal(frames)
    if kind == "lift":
        # A rising flywheel with an air release leading into the downbeat.
        phase = 2 * np.pi * np.cumsum(62 + 270 * u**2) / SR
        rotor = np.sin(phase) + 0.45 * np.sin(phase * 3) + 0.21 * np.sin(phase * 5)
        x = (rotor + 2.4 * band(noise, 420, 3650)) * u**1.4
    elif kind == "chain":
        # Three teeth pass a ratchet. Each return is quieter.
        contact = np.exp(-18 * ((u * 3) % 1)) * np.exp(-1.6 * u)
        x = (band(noise, 670, 4200) + 0.3 * np.sin(t * 2 * np.pi * 526)) * contact
    else:
        # A clutch disengages and spins down through a sweep of filtered air.
        phase = 2 * np.pi * np.cumsum(43 + 158 * (1 - u) ** 4) / SR
        x = (np.sin(phase) + 0.57 * np.sin(2.03 * phase) + band(noise, 240, 2200)) * (1 - u) ** 2
    x *= np.minimum(1, t * 900) * np.minimum(1, (1 - u) * 20)
    return (x / rms(x)).astype("f")


@lru_cache(maxsize=48)
def keyboard(pitches, frames):
    """A sustained synth chord. Leave the downbeat clear for the guitar and kick."""
    t = np.arange(frames) / SR
    pad = np.zeros((frames, 2))
    for i, pitch in enumerate(pitches):
        frequency = 440 * 2 ** ((pitch - 69) / 12)
        # Slightly detuned oscillators on opposite sides of the stereo field.
        for side in (0, 1):
            phase = 2 * np.pi * frequency * t * (1 + (side - 0.5) * 0.004)
            phase += i * 1.2 + 0.13 * np.sin(2 * np.pi * (0.65 + i * 0.08) * t)
            pad[:, side] += np.sin(phase) + 0.48 * np.sin(2 * phase) + 0.31 * np.sin(3 * phase)
            pad[:, side] += (0.18 * np.sin(4 * phase) + 0.14 * np.sin(5 * phase)) * np.exp(-t * 2)
    envelope = (1 - np.exp(-t / 0.065)) * np.clip((frames / SR - t) / 0.14, 0, 1)
    pad *= envelope[:, None]
    return (pad / rms(pad)).astype("f")


@dataclass(frozen=True)
class Song:
    title: str
    style: str
    tempo: int
    root: int
    form: str
    riff: str
    answer: str
    reprise: tuple
    build: tuple
    chorus: tuple
    pulse: str
    breakdown: str
    melody: tuple
    response: tuple
    voicings: tuple
    works: str = ""
    shuffle: bool = False
    solo: tuple = ()

    @property
    def sections(self):
        # The pickup is the first two bars of the signature riff. All remaining
        # sections use four bars. The opening CC forms one eight-bar chorus.
        return (("A", 2), *((letter, 4) for letter in self.form))


# Each letter is four bars. A plays the riff, R moves it through
# the chord changes, B builds, C is the hook and D is the breakdown. S is a four-bar guitar solo.
# Pitch offsets are in semitones. Durations count subdivisions of one beat.
# m = damped stroke, ! = kick, + = second pedal in combat, . = rest.
# Keep the asset IDs stable for the Godot import files and saved music slots.
SONGS = {
    "brass_horizon": Song(
        "Signal Rush",
        "motor",
        135,
        36,
        "CCARBDRCCABDRACC",
        "0m!:2 0m:2 7:3 0m+:1 0!:2 10:2 7:2 3+:2",
        "0m!:2 0m:2 7:3 0m+:1 0!:2 3:2 5+:2 6:2",
        (0, 0, 3, 0),
        (5, 7, 8, 10),
        (0, 0, 10, 5),
        "0!:3 0m+:1 0m:2 7:2 0!:4 0m:2 7+:2",
        "0!:2 .:2 0m:2 7+:2 0!:4 .:4",
        ("0:3 7:1 10:4 .:2 7:2 5:4", "3:4 0:6 .:6", "2:3 5:1 10:4 .:2 5:2 2:4", "0:4 5:8 .:4"),
        ("10:3 12:1 14:6 10:4 .:2", "12:4 10:2 5:4 0:6"),
        ((0, 3, 7), (3, 7, 12), (2, 5, 10), (5, 8, 12)),
    ),
    "cold_iron": Song(
        "Fault Line",
        "piston",
        130,
        38,
        "CCBARRDCCABRADCC",
        "0!:2 0m:1 0m+:1 3:2 0m:2 0!:3 6+:1 5:2 .:2",
        "0!:2 0m:1 0m+:1 3:2 0m:2 5!:3 3+:1 1:2 .:2",
        (0, 0, 0, 1),
        (1, 3, 6, 5),
        (0, 3, 1, 0),
        "0!:2 0m:1 0m+:1 0:4 0!:2 0m:2 0:4",
        "0!:4 1:2 .:2 0!:2 .:4 0m+:2",
        ("12:4 7:4 3:2 0:4 .:2", "7:8 .:2 3:2 7:4", "8:4 5:4 1:2 5:4 .:2", "3:6 0:8 .:2"),
        ("13:4 8:4 5:2 8:4 .:2", "7:3 5:1 3:4 0:8"),
        ((3, 7, 12), (3, 7, 10), (1, 5, 8), (0, 3, 7)),
    ),
    "riveters": Song(
        "Deadlock",
        "ratchet",
        120,
        35,
        "CCARBADCCRBADCC",
        "0m!:3 0m+:1 0:2 5:2 0m!:2 0m:2 7:3 6+:1",
        "0m!:3 0m+:1 0:2 5:2 0m!:2 0m:2 3:2 1+:2",
        (0, 5, 0, 3),
        (3, 5, 7, 7),
        (0, 5, 0, 8),
        "0!:4 0m:2 0+:2 0!:3 0m+:1 7:2 .:2",
        "0m!:3 .:1 0:2 .:2 0m!:3 .:1 5:2 .:2",
        ("0:6 3:2 7:4 .:4", "5:3 8:1 7:2 5:4 0:6", "0:6 3:2 7:4 .:4", "8:3 7:1 3:4 0:6 .:2"),
        ("7:4 10:4 12:4 .:4", "15:4 12:4 8:6 .:2"),
        ((3, 7, 12), (5, 8, 12), (0, 3, 7), (3, 8, 12)),
        "riveters_works",
    ),
    "overpressure": Song(
        "Holdfast",
        "tread",
        105,
        37,
        "CCABRDCARDBCC",
        "0!:3 0m+:1 0m:2 3:2 0!:2 0m:1 0m+:1 5:3 3:1",
        "0!:3 0m+:1 0m:2 3:2 0!:2 0m:2 10:2 8+:2",
        (0, 0, 5, 0),
        (8, 7, 5, 3),
        (0, 8, 5, 7),
        "0!:3 0m+:1 0m:2 7:2 0!:2 0m:2 0:3 .:1",
        "0!:4 .:2 0m+:2 0!:3 .:3 3:2",
        ("7:3 5:1 3:2 0:6 .:4", "3:3 7:1 8:6 7:2 3:4", "5:3 3:1 0:2 5:6 .:4", "7:4 10:3 7:1 2:6 .:2"),
        ("12:3 10:1 8:2 5:6 .:4", "7:4 5:2 2:2 0:6 .:2"),
        ((0, 3, 7), (3, 8, 12), (5, 8, 12), (2, 7, 10)),
        "overpressure_works",
    ),
    "pressure": Song(
        "Short Circuit",
        "switch",
        136,
        40,
        "CCARDABCCRDBRACC",
        "0m!:2 0:2 .:2 10+:2 0m!:2 0:2 3:2 5+:2",
        "0m!:2 0:2 .:2 7+:2 0m!:2 0:2 6:2 5+:2",
        (0, 0, 3, 5),
        (10, 8, 5, 7),
        (0, 10, 3, 5),
        "0m!:2 0:4 0m+:2 0!:2 0:4 7+:2",
        "0!:2 .:4 7+:2 0!:4 .:4",
        ("0:2 7:4 3:2 .:2 7:4 .:2", "5:2 2:4 5:2 10:6 .:2", "7:2 10:4 7:2 .:2 3:4 .:2", "5:6 8:2 5:6 .:2"),
        ("10:2 12:4 10:2 7:6 .:2", "8:2 7:2 5:4 0:8"),
        ((3, 7, 12), (2, 5, 10), (3, 7, 10), (5, 8, 12)),
        "night_shift",
    ),
    "ironbound": Song(
        "Ironbound",
        "anvil",
        126,
        37,
        "CCARBSCADRBCCASC",
        "0!:3 0m+:1 7:2 0m:2 3!:3 0m:1 5+:2 6:2",
        "0!:3 0m+:1 7:2 0m:2 10!:3 7:1 3+:2 .:2",
        (0, 0, 5, 3),
        (3, 5, 8, 7),
        (0, 8, 10, 7),
        "0!:3 0m:1 0m:2 0+:2 0!:3 0m+:1 7:4",
        "0!:3 .:3 0m+:2 3!:3 .:3 5:2",
        ("7:3 10:1 12:6 7:2 3:4", "8:3 7:1 3:6 .:2 0:4", "5:3 7:1 10:6 5:2 2:4", "3:4 2:3 0:1 7:6 .:2"),
        ("10:3 12:1 14:4 17:4 14:4", "10:3 7:1 2:6 .:2 7:4"),
        ((3, 7, 12), (3, 8, 12), (5, 10, 14), (2, 7, 10)),
        solo=(
            "0:2 3:2 7:2 10:2 12:6 .:2",
            ".:4 15:3 12:1 8:6 7:2",
            "5:2 10:2 14:2 17:2 14:4 10:4",
            "7:6 5:2 2:4 .:4",
        ),
    ),
    "undertow": Song(
        "Undertow",
        "swell",
        108,
        34,
        "CCARDBCSRADBCC",
        "0!:2 0m:2 3:2 0m+:2 0!:1 0m:1 0m+:2 6:2 5:2",
        "0!:2 0m:2 3:2 0m+:2 5!:2 6:2 5:2 1+:2",
        (0, 5, 0, 0),
        (8, 5, 3, 1),
        (0, 5, 8, 1),
        "0!:2 0m:2 0:2 7+:2 0!:2 0m:2 0:2 0m+:2",
        "0!:2 .:4 0m+:2 0!:4 1:2 .:2",
        ("3:2 5:2 6:2 7:6 .:2 10:2", "8:6 5:2 3:4 0:4", "3:2 7:2 8:6 12:2 8:4", "5:6 1:2 0:6 .:2"),
        ("12:4 15:2 12:2 8:4 7:4", "8:2 5:2 1:6 5:2 1:4"),
        ((0, 3, 7), (5, 8, 12), (3, 8, 12), (1, 5, 8)),
        "undertow_works",
        shuffle=True,
        solo=("7:6 6:2 5:2 3:2 0:4", ".:2 5:2 8:4 12:6 .:2", "15:6 12:2 8:6 7:2", "5:2 8:2 13:6 8:2 5:4"),
    ),
    "breakneck": Song(
        "Breakneck",
        "gallop",
        150,
        38,
        "CCABRACCDRSBACCRSCC",
        "0m!:2 0m+:1 0m+:1 5:2 7:2 0m!:2 0m+:1 0m+:1 10:2 7:2",
        "0m!:2 0m+:1 0m+:1 5:2 7:2 3!:3 2:1 0:4",
        (0, 0, 3, 5),
        (5, 7, 8, 10),
        (0, 3, 10, 5),
        "0!:2 0m+:1 0m+:1 0:4 0!:2 0m+:1 0m+:1 7:2 0:2",
        "0!:4 .:2 0m+:2 0!:3 7:1 .:4",
        (
            "12:4 10:2 7:2 3:4 7:2 10:2",
            "15:4 12:2 10:2 7:6 .:2",
            "14:4 12:2 10:2 5:4 7:2 10:2",
            "8:4 7:2 5:2 0:6 .:2",
        ),
        ("5:2 7:2 10:2 12:2 14:4 17:4", "15:2 12:2 8:4 5:6 .:2"),
        ((3, 7, 12), (3, 7, 10), (2, 5, 10), (5, 8, 12)),
        "breakneck_works",
        solo=(
            "7:2 10:2 12:4 15:2 12:2 10:4",
            "7:2 10:2 15:4 19:6 .:2",
            "17:2 14:2 10:2 5:2 2:4 5:4",
            "8:2 7:2 5:2 3:2 5:6 .:2",
        ),
    ),
}


@dataclass(frozen=True)
class DrumPart:
    # Each group is one beat. The hands alternate two bars under the riff.
    # The fill replaces the last two beats on the way into or out of a hook.
    pedal: tuple
    hands: tuple
    time: str
    chorus: str
    break_hands: str
    fill: str
    crash: str


DRUMS = {
    # Signal Rush. Four to the floor, offbeat hats and a marching snare.
    "motor": DrumPart(
        (4, 12),
        (".... S... ...g S...", ".... S..g .... S.ge"),
        "h.H. h.H. h.H. h.H.",
        "h.O. h.H. h.O. h.H.",
        ".... e... .... S.ge",
        "S.ge SgES",
        "Crash",
    ),
    # Fault Line. A single snare on three leaves room for the low toms.
    "piston": DrumPart(
        (10,),
        ("F... ..t. S... T...", "F... .t.. S... ..F."),
        "H... H... H... H...",
        "L... L... L... L...",
        "F... .... S... ..t.",
        "S..t T.F.",
        "China",
    ),
    # Deadlock. A 3+3+2 hi-hat accent against a displaced rimshot.
    "ratchet": DrumPart(
        (3,),
        (".... R..g ...R ....", ".g.. R... .g.. R..."),
        "H..h ..H. H..h ..H.",
        "H.hH .hH. H.hH ..O.",
        ".... c... ...c ....",
        ".g.R ..X.",
        "Stack",
    ),
    # Holdfast. A second pedal pushes into the downbeat. Bell on the hook.
    "tread": DrumPart(
        (6, 10),
        (".... S... .... S...", ".... S... .... S.t."),
        "H.h. H.h. H.h. H.h.",
        "B.r. r.r. B.r. r.r.",
        "T... S... ..F. S...",
        "A.aT .TFF",
        "Crash",
    ),
    # Short Circuit. A fast snare answer in the second bar of each pair.
    "switch": DrumPart(
        (2,),
        (".... E... .... E...", "..E. ..E. ..E. ..E."),
        "H.h. H.h. H.h. H.h.",
        "L.h. L.h. L.h. L.h.",
        ".... .... E... ..g.",
        "..E. AaE.",
        "Sizzle Crash",
    ),
    # The toms echo the long-short hammer strikes against a regular backbeat.
    "anvil": DrumPart(
        (4, 11),
        ("T... S... F... S..g", "T..t S... .... S.F."),
        "H... h.H. H... h.H.",
        "B..r ..r. B..r ..r.",
        "F... ..e. T... ..e.",
        "T..T S.gg",
        "Stack",
    ),
    # The hat skips the middle triplet. Ghost notes answer the snare.
    "swell": DrumPart(
        (6, 14),
        (".... S.g. ..t. S...", ".... S... .gg. S.t."),
        "H.h. H... H.h. H...",
        "r.r. B... r.r. B.r.",
        "T... c... F... c...",
        "Aat. T.F.",
        "Sizzle Crash",
    ),
    # Keep the hands sparse above the paired sixteenths on the kick.
    "gallop": DrumPart(
        (2, 10),
        (".... R... .... S...", ".... S... .... R.e."),
        "h.H. h.H. h.H. h.H.",
        "L... O... L... O...",
        ".... ..T. S... ...g",
        "S.aa T.FF",
        "China",
    ),
}

# Instrument, level, stereo position and recorded velocity.
STROKES = {
    "S": ("Snare", 1.43, 0, "hard"),
    "E": ("Snare Edge", 1.21, -0.07, "hard"),
    "R": ("Rimshot", 1.27, 0, "hard"),
    "c": ("Side Stick", 0.87, -0.08, "medium"),
    "e": ("Snare Edge", 0.64, -0.10, "medium"),
    "g": ("Snare", 0.36, 0, "soft"),
    "A": ("Tom 14", 1.08, -0.32, "hard"),
    "a": ("Tom 15", 0.91, -0.12, "medium"),
    "T": ("Tom 18", 1.07, 0.19, "hard"),
    "t": ("Tom 18", 0.65, 0.19, "medium"),
    "F": ("Floor Tom 22", 1.14, 0.35, "hard"),
    "X": ("Stack", 0.48, -0.35, "hard"),
    "H": ("Closed Hat", 0.33, -0.29, "medium"),
    "h": ("Closed Hat", 0.17, -0.29, "soft"),
    "O": ("Open Hat", 0.26, -0.29, "medium"),
    "L": ("Loose Hat", 0.33, -0.29, "medium"),
    "B": ("Ride Bell", 0.34, 0.35, "medium"),
    "r": ("Ride", 0.23, 0.32, "soft"),
}


@dataclass(frozen=True)
class Backing:
    riff: tuple
    chorus: tuple
    response: tuple


# The guitar between the low riff and the lead. A slash means two strings
# struck together. The riff follows the bass transposition, while each chorus
# line is written relative to the tonic so common notes can ring over changes.
BACKING = {
    "motor": Backing(
        ("7/12:8 12:4 10:2 7:2", "7/12:6 7:2 12/15:6 .:2"),
        (
            "7/12:8 15:2 12:4 10:2",
            "7/15:10 12:2 15:2 19:2",
            "10/17:8 14:4 10:4",
            "8/12:10 12:2 15:2 17:2",
        ),
        ("10/14:8 17:6 14:2", "12/17:6 8:4 7:4 .:2"),
    ),
    "piston": Backing(
        ("7/12:6 .:2 7/12:4 10:4", "7/12:8 15:4 13:2 12:2"),
        (
            "7/12:8 12/15:6 .:2",
            "10/15:8 19:4 15:4",
            "8/13:8 13/17:6 .:2",
            "7/15:6 7/12:8 .:2",
        ),
        ("8/13:8 17:4 13:4", "10:4 7:4 7/12:8"),
    ),
    "ratchet": Backing(
        ("7/12:6 12:4 .:2 7:4", ".:3 7/12:5 15:4 12:4"),
        (
            "7/12:6 15:6 17:2 15:2",
            "8/12:6 17:4 12:6",
            "7/12:6 15:6 12:2 10:2",
            "8/15:6 12:8 .:2",
        ),
        ("7/12:6 15:6 19:4", "12/15:8 8:4 7:4"),
    ),
    "tread": Backing(
        ("7/12:8 7/12:4 8:2 7:2", "7/12:6 15:4 12:6"),
        (
            "7/12:6 12/15:6 19:2 15:2",
            "8/15:8 12:4 15:4",
            "8/12:6 12/17:6 20:2 17:2",
            "10/14:8 7/14:6 .:2",
        ),
        ("12/17:6 8/12:6 15:2 12:2", "10/14:6 7:4 10:2 14:4"),
    ),
    "switch": Backing(
        ("7/12:6 10:2 7/12:6 .:2", ".:2 7/12:6 12:4 15:2 17:2"),
        (
            "7/12:6 15:4 12:6",
            "10/14:6 17:4 14:6",
            "10/15:6 19:4 15:6",
            "12/17:6 20:4 17:4 .:2",
        ),
        ("10/15:6 19:6 17:2 15:2", "8/12:8 17:4 12:4"),
    ),
    "anvil": Backing(
        ("7/12:6 15:2 12:6 10:2", "7/12:8 15:3 12:1 10:4"),
        ("7/12:6 15:6 12:4", "8/15:8 12:2 15:2 20:4", "10/14:6 17:6 14:4", "7/10:8 14:4 10:4"),
        ("10/17:8 14:4 17:4", "7/14:6 10:4 14:2 10:4"),
    ),
    "swell": Backing(
        ("7/12:6 10:2 7/12:4 10:2 7:2", "7/12:8 15:4 12:4"),
        ("7/12:8 15:4 12:2 10:2", "8/12:6 17:6 12:4", "8/15:6 12:4 15:6", "8/13:6 17:2 13:6 .:2"),
        ("12/15:8 20:4 15:4", "8/13:6 17:4 13:2 8:4"),
    ),
    "gallop": Backing(
        ("7/12:4 17:4 7/12:4 10:4", "7/12:4 19:4 15:4 12:4"),
        ("7/12:8 15:4 12:4", "10/15:8 19:4 15:4", "10/14:8 17:4 14:4", "8/12:8 17:4 12:4"),
        ("10/17:8 14:4 17:4", "12/17:8 8:4 12:4"),
    ),
}


def steps(pattern, length):
    tick = 0
    for token in pattern.split():
        note, duration = token.split(":")
        duration = int(duration)
        if note != ".":
            yield tick, note, duration
        tick += duration
    assert tick == length, (pattern, tick)


def phrase(pattern, length):
    for tick, note, duration in steps(pattern, length):
        yield tick, int(note.rstrip("m!+")), duration, note


class Band:
    def __init__(self, bank, song, seed, bars, loop=True):
        self.bank = bank
        self.song = song
        self.step = 15 / song.tempo
        self.bar_length = 16
        self.seed = seed
        self.rng = np.random.default_rng(seed)
        self.loop = loop
        self.mix = np.zeros((round((bars * self.bar_length * self.step + (0 if loop else 3)) * SR), 2), "f")
        self.bass = np.zeros_like(self.mix)
        self.guitars = np.zeros_like(self.mix)
        self.kicks = []
        self.takes = {}

    def timing(self, tick):
        # Long-short eighths. Move all players onto the same triplet grid
        # without changing the tempo, bar boundaries or sample pitch.
        if not self.song.shuffle:
            return tick
        return tick + min(tick % 4, 4 - tick % 4) / 3

    def add(self, beat, x, gain, pan, delay=0.0, *, bus=None):
        dest = self.mix if bus is None else bus
        start = round((self.timing(beat) * self.step + delay) * SR)
        if self.loop:
            start %= len(self.mix)
        elif start < 0:
            start = 0
        y = x if x.ndim == 2 else x[:, None]
        y = y * (gain * np.sqrt([1 - pan, 1 + pan])).astype("f")
        n = min(len(y), len(self.mix) - start)
        dest[start : start + n] += y[:n]
        if n < len(y) and self.loop:
            dest[: len(y) - n] += y[n:]
        return start

    def pick(self, voice, beat, pitch, ticks, volume, pan, muted=False, lead=False, delay=0.0):
        touch = "short" if muted else "hard"
        choices = self.bank[voice, touch]
        root = min(choices, key=lambda p: abs(p - pitch))
        takes = choices[root]
        index = self.takes.get((voice, touch, root), int(self.rng.integers(len(takes))))
        self.takes[voice, touch, root] = (index + 1) % len(takes)
        sample, tuning = string_sample(takes[index], root, voice)
        speed = 2 ** ((pitch - root + self.rng.uniform(-0.031, 0.031)) / 12) / tuning
        duration = ticks * self.step
        if self.song.shuffle:
            duration = (self.timing(beat + ticks) - self.timing(beat)) * self.step
        n = min(round(duration * SR), int((len(sample) - 1) / (speed * 1.13)))
        t = np.arange(n) / SR
        phase = t * speed * SR
        if lead:
            # Bring in a little vibrato after a held note settles.
            semis = 0.16 * np.sin(t * 34) * np.clip((t - 0.16) * 5, 0, 1)
            if ticks >= 5:
                semis -= 1.35 * np.maximum(0, 1 - t / 0.059) ** 2
            if ticks >= 6 and beat % 16 >= 6:
                semis += (
                    1.8
                    * np.clip((t - duration * 0.52) / 0.105, 0, 1)
                    * np.clip((duration - t) / 0.09, 0, 1)
                )
            phase = np.cumsum(speed * 2 ** (semis / 12))
        i = phase.astype(int)
        x = sample[i] + (sample[i + 1] - sample[i]) * (phase - i)
        release = min(0.057 if lead else 0.023, duration * 0.29)
        x *= np.minimum(1.0, t * 1400) * np.minimum(1.0, (n / SR - t) / release)
        if muted:
            x *= np.exp(-t * 5.4)
        if voice == "bass":
            # Reinforce the fingered note with a phase-stable mono synth bass.
            f = 440 * 2 ** ((pitch - 69) / 12)
            wave = np.sin(2 * np.pi * f * t)
            envelope = np.minimum(1, t * 190) * np.clip((n / SR - t) / 0.032, 0, 1)
            x = 0.83 * x + 1.52 * wave * envelope
        if lead or voice == "backing":
            # A separate cabinet lets the lead sustain without modulating the chords.
            amp = resample_poly(np.tanh(resample_poly(x, 2, 1) * 2.1), 1, 2)[:n]
            x = oaconvolve(amp, cabinet())[:n] * np.minimum(1, (n / SR - t) / 0.018)
            if lead:
                self.add(beat + 3, x, volume * 0.135, 0.5, delay)
            else:
                # Keep the body of the strings below the lead's pick attack.
                x = highpass(x, 104)
                x += 0.48 * band(x, 180, 930) - 0.34 * band(x, 2400, 6100)
                self.add(beat, x, volume * 0.21, -0.72, delay + 0.026)
            self.add(beat, x, volume, pan, delay)
            return
        bus = self.bass if voice == "bass" else self.guitars
        self.add(beat, x, volume, pan, delay, bus=bus)

    def chord(self, beat, root, ticks, muted, gain):
        # Two independent performances, including string order and timing.
        for voice, pan in (("black", -1.0), ("green", 1.0)):
            attack = self.rng.uniform(-0.004, 0.005)
            notes = [(0, 1.0), (7, 0.36 if muted else 0.68)]
            if beat % 4 == 2 and not muted:
                notes.reverse()
            for i, (interval, strength) in enumerate(notes):
                self.pick(
                    voice,
                    beat,
                    root + interval,
                    ticks * (0.72 if muted else 0.955),
                    gain * strength,
                    pan,
                    muted,
                    delay=attack + i * 0.003,
                )

    def drum(self, beat, drum, gain, pan=0.0, layer="hard"):
        x = drum_sample(self.bank[f"{drum} ({layer})"])
        # The same stroke must line up through a construction/combat crossfade,
        # even when the drummer adds a second kick pedal between common hits.
        rng = np.random.default_rng([self.seed, round(beat * 960), *drum.encode()])
        timing = rng.uniform(-0.002, 0.003)
        start = self.add(beat, x, gain * rng.uniform(0.93, 1.05), pan, timing)
        if drum == "Kick":
            self.kicks.append(start)

    def blend(self, guitar_gain):
        # Ease the bass down for 80 ms, including across the loop point.
        # Wait until all notes are in place so early and late hits behave alike.
        offsets = np.arange(round(SR * 0.08))
        t = offsets / SR
        gain = 1 - 0.33 * np.minimum(1, t / 0.003) * (1 - t / 0.08) ** 2
        for start in self.kicks:
            indices = start + offsets
            if self.loop:
                indices %= len(self.mix)
            else:
                indices = indices[indices < len(self.mix)]
            self.bass[indices] *= gain[: len(indices), None]
        guitars = guitar_amp(self.guitars, self.loop)
        if self.loop and self.song.style == "motor":
            # The menu riff opens through a narrow radio filter for a single bar.
            n = round(self.bar_length * self.step * SR)
            open_up = np.linspace(0, 1, n, dtype="f")[:, None] ** 3
            narrow = band(guitars[:n].mean(axis=1), 360, 3000)[:, None]
            guitars[:n] = guitars[:n] * open_up + narrow * (1 - open_up)
        return self.mix + self.bass + guitar_gain * guitars

    def drums(self, start, bar, section, combat, kicks, fill=False):
        part = DRUMS[self.song.style]
        # The pedal pattern drops out in the break, leaving the bass accents.
        pedal = () if section == "D" else part.pedal
        for tick in sorted(set(kicks).union(pedal)):
            gain = 2.06 if tick in (0, 8) else 1.58 if tick in pedal else 1.29
            self.drum(start + tick, "Kick", gain)

        hands = part.break_hands if section == "D" else part.hands[bar % 2]
        cymbals = part.chorus if combat and section == "C" else part.time
        if section == "D":
            cymbals = "h... h... h... h..."
        if fill:
            hands = hands.replace(" ", "")[:8] + part.fill
            cymbals = cymbals.replace(" ", "")[:8] + "........"
        if section == "C" and bar == 0:
            self.drum(start, part.crash, 0.56, -0.36)
            cymbals = "." + cymbals[1:]
        for line in (hands, cymbals):
            strokes = line.replace(" ", "")
            assert len(strokes) == self.bar_length
            for tick, stroke in enumerate(strokes):
                if stroke != ".":
                    self.drum(start + tick, *STROKES[stroke])

    def machinery(self, start, bar, section, transition=False):
        # A fixed groove per song. Use the space at phrase ends for longer sweeps.
        accents = {
            "motor": (0, 6, "plate"),
            "piston": (0, 10, "ram"),
            "ratchet": (0, 6, "chain"),
            "tread": (0, 11, "ram"),
            "switch": (2, 14, "plate"),
            "anvil": (0, 11, "plate"),
            "swell": (0, 14, "ram"),
            "gallop": (4, 10, "chain"),
        }
        first, reply, sound = accents[self.song.style]
        if bar % 2 == 0:
            self.add(start + first, machine("ram"), 0.53, -0.17)
        if transition:
            kind = "brake" if section == "C" else "lift"
            self.add(start + 12, motor(kind, round(4 * self.step * SR)), 0.193, 0.24)
        elif section == "D" or bar % 2:
            self.add(start + reply, machine("vent"), 0.21, 0.36)
            self.add(start + 4, motor("chain", round(2 * self.step * SR)), 0.135, -0.35)
        elif sound == "chain":
            self.add(start + reply, motor(sound, round(2 * self.step * SR)), 0.17, 0.37)
        else:
            self.add(start + reply, machine(sound), 0.37, 0.26)

    def rhythm(self, section, bar):
        song = self.song
        if section in "AR":
            answer = bar == 3 or (section == "R" and bar == 1)
            return song.reprise[bar] if section == "R" else 0, song.answer if answer else song.riff
        if section == "B":
            held = "0!:4 0m:2 0m+:2 0!:6 .:2"
            return song.build[bar], song.pulse if bar % 2 else held
        if section == "D":
            return (0, 0, song.build[0], 0)[bar], song.breakdown
        return song.chorus[bar], song.pulse

    def keys(self, start, offsets, gain):
        pitches = tuple(self.song.root + 12 + interval for interval in offsets)
        chord = keyboard(pitches, round(self.bar_length * self.step * SR))
        self.add(start, chord, gain, 0.0)

    def breakdown(self, start, bar, offset):
        # A gated keyboard takes the rhythm for two bars before the guitars return.
        for tick in (0, 3, 6, 8, 12, 14):
            pitch = self.song.root + offset + (19 if tick in (6, 14) else 12)
            t = np.arange(round(self.step * 1.8 * SR)) / SR
            phase = 2 * np.pi * 440 * 2 ** ((pitch - 69) / 12) * t
            pulse = np.sin(phase + 1.7 * np.exp(-25 * t) * np.sin(phase * 2))
            pulse *= np.minimum(1, 600 * t) * (1 - t / (1.8 * self.step)) ** 2
            self.add(start + tick, pulse, 0.52 if tick % 4 == 0 else 0.31, 0.24 if tick < 8 else -0.24)

    def backing(self, start, line, offset, gain):
        # Pick after the other players so this part never changes their takes.
        # A separate seed keeps the part identical when the lead drops out.
        previous_rng = self.rng
        self.rng = np.random.default_rng([self.seed, start, 2])
        for tick, note, span in steps(line, self.bar_length):
            strings = note.split("/")
            attack = self.rng.uniform(0.008, 0.016)
            for i, interval in enumerate(strings):
                self.pick(
                    "backing",
                    start + tick,
                    self.song.root + offset + int(interval),
                    span * 0.99,
                    gain / len(strings) ** 0.5,
                    0.32,
                    delay=attack + 0.006 * i,
                )

        self.rng = previous_rng

    def accompaniment(self, start, section, bar, offset, reprise, combat):
        part = BACKING[self.song.style]
        gain = 0.49 if combat else 0.34
        if section in "CS":
            line = part.response[bar - 2] if reprise and bar >= 2 else part.chorus[bar]
            self.backing(start, line, 0, gain)
        elif section == "B":
            line = "7/12:10 12:4 .:2" if bar % 2 == 0 else "7:4 12:4 12/19:8"
            self.backing(start, line, offset, gain * 0.92)
        elif section in "AR":
            self.backing(start, part.riff[bar % 2], offset, gain * 0.87)
        elif bar == 2:
            self.backing(start, "7/12:8 12:6 .:2", offset, gain * 0.8)

    def hook(self, start, bar, combat, reprise, opening):
        # The keyboard moves once per bar, underneath the lead guitar.
        self.keys(start, self.song.voicings[bar], 0.155 if reprise else 0.13)
        if not combat and not opening and bar >= 2:
            return
        line = self.song.response[bar - 2] if reprise and bar >= 2 else self.song.melody[bar]
        octave = 36 if reprise and not opening and bar == 3 else 24
        self.lead_line(start, line, octave, 0.65 if combat else 0.43)

    def lead_line(self, start, line, octave, gain):
        for tick, pitch, span, _ in phrase(line, self.bar_length):
            self.pick(
                "green",
                start + tick,
                self.song.root + octave + pitch,
                span * 0.96,
                gain,
                -0.08,
                lead=True,
                delay=0.007,
            )

    def play(self, combat):
        sections = self.song.sections
        start = 0
        for n, (section, bars) in enumerate(sections):
            following = sections[(n + 1) % len(sections)][0]
            for bar in range(bars):
                self.rng = np.random.default_rng([self.seed, start])
                self.takes.clear()
                offset, pattern = self.rhythm(section, bar)
                kicks = []
                for tick, pitch, span, note in phrase(pattern, self.bar_length):
                    root = self.song.root + offset + pitch
                    if "!" in note or (combat and "+" in note):
                        kicks.append(tick)
                    self.pick("bass", start + tick, root - 12, span * 0.95, 0.77, 0.0)
                    # Both mixes use the same takes. Pull the guitars back at
                    # the start of the break, then bring them in on the stop.
                    gain = 0.018 if section == "D" and bar < 2 else 0.62
                    self.chord(start + tick, root, span, "m" in note, gain)
                transition = bar == bars - 1 and following != section
                fill = transition and (section == "C" or following == "C")
                self.drums(start, bar, section, combat, kicks, fill)
                self.machinery(start, bar, section, transition)
                reprise = sections[n - 1][0] == "C"
                if section == "C":
                    self.hook(start, bar, combat, reprise, opening=n <= 2)
                elif section == "S":
                    self.lead_line(start, self.song.solo[bar], 24, 0.71 if combat else 0.39)
                elif section == "D" and bar < 2:
                    self.breakdown(start, bar, offset)
                elif section == "D" and bar == 3:
                    self.pick(
                        "black",
                        start + 4,
                        self.song.root + 31,
                        10.4,
                        0.34,
                        0.31,
                        lead=True,
                    )
                self.accompaniment(start, section, bar, offset, reprise, combat)
                start += self.bar_length
        return self.blend(1.27 if combat else 1.02)

    def ending(self, won):
        # Both ending cues quote a riff from the menu, then resolve on one hit.
        for bar, chord in enumerate((0, 8, 10, 12) if won else (0, 6, 1, 0)):
            start = bar * 16
            pattern = "0!:16" if bar == 3 else self.song.pulse
            kicks = []
            for tick, pitch, span, note in phrase(pattern, 16):
                root = self.song.root + chord + pitch
                self.chord(start + tick, root, span, "m" in note, 0.52)
                self.pick("bass", start + tick, root - 12, span * 0.95, 0.68, 0.0)
                if "!" in note or "+" in note:
                    kicks.append(tick)
            if bar < 3:
                self.drums(start, bar, "B" if won else "D", won, kicks, bar == 2)
                self.machinery(start, bar, "B" if won else "D", bar == 2)
                self.pick(
                    "green", start, self.song.root + chord + (19 if won else 12), 12, 0.44, 0.15, lead=True
                )
            else:
                self.drum(start, "Crash", 0.58)
                self.drum(start, "Kick", 1.78)
                self.add(start, machine("ram"), 0.46, 0.0)
                self.keys(start, (4 if won else 3, 7, 12), 0.14)
            line = "7/12:8 12:6 .:2" if won else "7/12:12 .:4"
            self.backing(start, "7/12:16" if bar == 3 else line, chord, 0.39)
        return self.blend(1.1)


def master(mix, name, loop):
    """Short stereo room and linked gain control. Keep clean attacks and peak headroom."""
    for delay, level in ((0.018, 0.092), (0.032, 0.062), (0.049, 0.044), (0.086, 0.032)):
        echo = np.roll(mix[:, ::-1], round(delay * SR), axis=0)
        if not loop:
            echo[: round(delay * SR)] = 0.0
        mix += echo * level
    # Prime the EQ with the previous bar's tail. Cut the loop in the space
    # before the first pick, away from the kick transient and the Ogg boundary.
    if loop:
        mix = np.roll(mix, round(0.026 * SR), axis=0)
        mix = np.concatenate([mix[-SR:], mix])
    mix = highpass(mix, 28).astype("f")
    # A little space for the radio in the guitar midrange.
    mix -= 0.22 * band(mix, 300, 650)
    mix += 0.21 * band(mix, 2150, 5100)
    if loop:
        mix = mix[SR:]
    mode = "wrap" if loop else "nearest"
    power = uniform_filter1d(np.mean(mix**2, axis=1), SR // 6, mode=mode)
    mix *= (np.maximum(power, 0.25) ** -0.21)[:, None]
    mix *= 0.213 / rms(mix)
    peak = maximum_filter1d(abs(mix).max(axis=1), SR // 25, mode=mode)
    gain = uniform_filter1d(np.minimum(1.0, 0.797 / np.maximum(0.001, peak)), SR // 45, mode=mode)
    mix *= gain[:, None]
    if loop:
        # Anchor both ends to the same level across the few samples most
        # vulnerable to codec padding. The tail continues across the seam.
        centre = (mix[0] + mix[-1]) * 0.5
        ramp = np.linspace(0.0, 1.0, 55)[:, None]
        mix[:55] = centre + (mix[:55] - centre) * ramp
        mix[-55:] = centre + (mix[-55:] - centre) * ramp[::-1]
    else:
        mix[-SR:] *= np.linspace(1.0, 0.0, SR)[:, None]
    print(name, round(len(mix) / SR, 2), "s   RMS", round(20 * np.log10(rms(mix)), 2), "dB", flush=True)
    subprocess.run(
        [
            "ffmpeg",
            "-v",
            "error",
            "-y",
            "-f",
            "f32le",
            "-ar",
            str(SR),
            "-ac",
            "2",
            "-i",
            "-",
            "-c:a",
            "libvorbis",
            "-q:a",
            "6",
            f"assets/audio/{name}.ogg",
        ],
        check=True,
        input=mix.astype("<f4").tobytes(),
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("samples", type=Path)
    parser.add_argument("songs", nargs="*")
    args = parser.parse_args()
    bank = samples(args.samples)
    for i, (key, song) in enumerate(SONGS.items()):
        if args.songs and key not in args.songs and song.title not in args.songs:
            continue
        for combat, take in ((True, key), (False, song.works)):
            if take:
                band_mix = Band(bank, song, 770 + i, sum(bars for _, bars in song.sections))
                master(band_mix.play(combat), take, True)
                del band_mix
    if not args.songs or "endings" in args.songs:
        for won, name in ((True, "all_clear"), (False, "blackout")):
            coda = Band(bank, SONGS["brass_horizon" if won else "cold_iron"], 112, 4, False)
            master(coda.ending(won), name, False)


if __name__ == "__main__":
    main()
