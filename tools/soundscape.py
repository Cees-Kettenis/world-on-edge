"""Render stereo weather and terrain ambience."""
import numpy as np
from score import SR, TAU, band, noise, save, times


def stamp(mix, start, wave, gain, pan=0):
    """Wrap tails across the seam so the loops have no silent lead-in."""
    i = round(start * SR) % len(mix)
    n = min(len(mix) - i, len(wave))
    signal = wave[:, None] * gain * np.array([1 - pan, 1 + pan])
    mix[i:i+n] += signal[:n]
    if n < len(wave):
        mix[:len(wave)-n] += signal[n:]


def landscape(region):
    # Broad gusts over a stereo bed. Avoid whistles, radio-like beeps and
    # repeated sharp transients that could be mistaken for gameplay alerts.
    length = 30
    t = times(length)
    mix = np.zeros((len(t), 2), np.float32)
    phase = TAU*t/length
    for channel in (0, 1):
        bed = band(noise(t), 85, [500, 650, 310][region])
        bed += .18*band(noise(t), 360, [4200, 2600, 1300][region])
        gust = .77 + .14*np.sin(3*phase+channel) + .12*np.sin(7*phase+.5*channel)
        mix[:, channel] = bed*gust
    rng = np.random.default_rng(124+region)
    for _ in range([36, 19, 7][region]):
        dur = rng.uniform(1.2, 4.5)
        u = times(dur)
        env = np.sin(np.pi*u/dur)**2
        if region == 0:  # river wash
            water = band(noise(u), 780, 9400)
            wave = .067 * water * (1+.25*np.sin(25*u))
        elif region == 1:  # dry brush
            wave = .18*band(noise(u), 1600, 5800)*np.sin(7*u)**4
        else:  # wind rolling over snow
            wave = .33*band(noise(u), 150, 920)
        stamp(mix, rng.uniform(0, length), wave*env, .67, rng.uniform(-.73, .73))
    # The filtered noise is uncorrelated at the loop point. Crossfade it
    # through a little of the preceding signal before writing the file.
    n = SR // 3
    angle = np.linspace(0, np.pi/2, n)[:, None]
    mix[:n] = mix[:n]*np.sin(angle) + mix[-n:]*np.cos(angle)
    save(["river", "basin", "pass"][region], mix[:-n])


if __name__ == "__main__":
    for i in range(3):
        landscape(i)
