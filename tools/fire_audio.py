"""Edit the CC0 recordings listed in CREDITS.md into Godot one-shots."""
from fractions import Fraction
from pathlib import Path
import sys

import numpy as np
import soundfile as sf
from scipy.signal import butter, resample_poly, sosfilt

ROOT = Path(sys.argv[1])
OUT = Path("assets/audio")
(OUT / "fire").mkdir(exist_ok=True)
SR = 48000


def take(file, start_ms, duration, speed=1., channel=0):
    # The two mic channels have different arrival times. Use one per layer.
    with sf.SoundFile(next(ROOT.rglob(file))) as source:
        source.seek(round(start_ms * source.samplerate / 1000))
        data = source.read(round(source.samplerate * duration), always_2d=True)
        rate = Fraction(SR / (source.samplerate * speed)).limit_denominator(500)
    x = resample_poly(data[:, channel], rate.numerator, rate.denominator)
    x = sosfilt(butter(2, 36, fs=SR, btype="highpass", output="sos"), x)
    x[:48] *= np.linspace(0, 1, 48)
    fade = min(len(x) // 3, SR // 4)
    x[-fade:] *= np.linspace(1, 0, fade) ** 2
    return x / np.max(np.abs(x))


def mix(*layers):
    # Each layer is (offset in ms, gain, samples).
    result = np.zeros(max(ms * 48 + len(x) for ms, _, x in layers))
    for ms, gain, x in layers:
        result[ms * 48:ms * 48 + len(x)] += gain * x
    return result


def save(name, x):
    # Match the loudest 50 ms across takes without raising the background hiss.
    windows = x[:len(x) // 2400 * 2400].reshape(-1, 2400)
    rms = np.sqrt(np.max(np.mean(windows**2, axis=1)))
    x = .84 * np.tanh(x * .31 / rms)
    sf.write(OUT / (name + ".ogg"), x, SR, subtype="VORBIS", compression_level=.72)


def render_set(i, suffix):
    def fire(kind, x):
        if kind in ("infantry", "guard", "jet", "scout", "pathfinder"):
            # Bring out the short crack above the guitars.
            x += .75 * sosfilt(butter(1, 1800, fs=SR, btype="highpass", output="sos"), x)
        save("fire/" + kind + suffix, x)

    # Preserve the spacing, reflections and decay of complete bursts.
    fire("infantry", take("C_29P.wav", [1068, 5519][i], .92))
    fire("scout", take("C_34P.wav", [741, 5171][i], 1.05, 1.14, 1))
    fire("carrier", take("C_31P.wav", [335, 4398][i], 1.15, .82))
    fire("bunker", take("C_36P.wav", [628, 4461][i], 1.42, .94))
    fire("jet", take("C_29P.wav", [1068, 5519][i], .62, 1.39, 1))
    fire("pathfinder", take("D_24P.wav", [546, 3907][i], 1.45, 1.04, 1))

    # Use different takes within each group, even for closely spaced hits.
    cracks = [take("C_28P.wav", t, .66) for t in (610, 3256, 6019, 9155)]
    fire("guard", mix((0, 1, cracks[i]), (158, .90, cracks[i + 2])))
    fire("skyguard", mix(*[
        (ms, 1, take("A_42P.wav", [938, 4998][(i + j) % 2], .55, speed, 1))
        for j, (ms, speed) in enumerate([(0, 1.09), (74, 1.04), (145, 1.13)])
    ]))
    fire("post", mix(
        (0, 1, take("B_16P.wav", [604, 5969][i], 1.22, .78)),
        (220, .96, take("B_16P.wav", [5969, 604][i], 1.22, .81)),
    ))

    # Keep the field echo, but pull down the sustained, compressed roar
    # after the initial blast so the next shot still has a clear attack.
    echo = take("cannon.mp3", [149, 6390][i], 2.32, .88)
    t = np.arange(len(echo)) / SR
    echo *= .55 * np.exp(-t * 12) + .45 * np.exp(-t * 1.2)
    fire("armour", mix(
        (0, 1.20, cracks[i + 2]),
        (5, 1, echo),
        (12, 1.05, take("cannon_01.ogg", 83, 1.14, [.54, .58][i])),
    ))


render_set(0, "")
render_set(1, "_2")
save("hit", take("cannon_05.ogg", 41, .32, 1.32))
save("heavy", take("cannon_02.ogg", 1, 1.21, 1.09))
save("impact", mix(
    (0, .86, take("bang_06.ogg", 8, 1.32, .72)),
    (38, 1, take("cannon_04.ogg", 0, .92, .56)),
))
