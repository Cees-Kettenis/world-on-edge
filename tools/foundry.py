"""Mechanical interface and field sounds. Run with NumPy, SciPy and FFmpeg."""
import numpy as np

from score import SR, TAU, RNG, band, drum, noise, save, times
from soundscape import stamp


def env(t, attack, release):
    return np.clip(t/attack, 0, 1)*np.clip((t[-1]-t)/release, 0, 1)


def air(seconds, low, high):
    t = times(seconds)
    return band(noise(t), low, high)*env(t, .017, seconds*.73)*np.exp(-1.7*t/seconds)


def strike(note, seconds, damping=5):
    """Inharmonic modes of a struck, slightly loose steel plate."""
    t = times(seconds)
    modes = sum(np.sin(TAU*note*ratio*t)*np.exp(-damping*t*ratio**.39)/ratio**.65
                for ratio in (1., 1.467, 2.74, 4.13, 6.37, 9.297))
    return (modes + band(noise(t), 630, 7400)*np.exp(-67*t))*env(t, .001, .055)


def brass(f, duration):
    """Two slightly detuned reed ranks and a slow rotary pitch drift."""
    t = times(duration)
    swell = env(t, .093, duration*.35)
    x = np.zeros_like(t)
    for detune in (.997, 1.004):
        phase = TAU*f*detune*(t+.00087*np.exp(-27*t)) + .091*np.sin(TAU*4.7*t)
        for i in range(1, 10):
            x += np.sin(i*phase+.15*i)*swell**(1+.27*i)/i**1.17
    return band(np.tanh(x), 83, 2300)


def machines():
    def layer(name, duration, parts):
        x = np.zeros((round(duration*SR), 2))
        for at, wave, gain, pan in parts:
            stamp(x, at, wave, gain, pan)
        save(name, x)
    # Brown low end, brass latch, then the pressure release. No UI sine beeps.
    latch = strike(253, .115, 43.)
    layer("latch", .19, [(0, latch, .59, -.09), (.047, strike(137, .12, 38), .52, .14)])
    layer("foundations", 1.35, [(0, drum("kick")[:SR//2], .78, 0.),
          (.07, strike(96, 1., 5), .48, -.28), (.23, strike(179,.55,7), .19,.32),
          (.32, air(.98, 415, 4760), .69, .29)])
    layer("valve", .87, [(0, latch, .31, -.32), (.06, air(.78, 680, 4500), .94, .22)])
    layer("hopper", .84, [(i*.037, strike(RNG.uniform(82,231),.41,14), .23, RNG.uniform(-.43,.43))
                          for i in range(10)] + [(.13, air(.67,78,1320),.84,.05)])
    layer("dynamo", 1.65, [(0, strike(129,1.,6),.25,-.2), (.04, air(1.52,125,2460),.41,.2),
          (.16, brass(130.81,1.14),.16,-.14),(.46,brass(196,1.1),.15,.14)])
    for name, pace in [('works', .75), ('freight', .34)]:
        parts = []
        for j in range(16):
            parts += [(j*pace, strike(89+j%3*4,.53,14),.145,-.22),
                      ((j+.23)*pace, strike(109,.45,15),.088,.3),
                      ((j+.47)*pace, air(.59,210,2360),.247,.23)]
        parts += [(i*pace, air(4*pace,37,295),.8, .31 if i%2 else -.31) for i in range(0,16,2)]
        layer(name, 16*pace, parts)


if __name__ == '__main__':
    machines()
