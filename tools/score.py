"""Shared audio utilities and legacy interface effects. Music is rendered by rock.py."""
import numpy as np
import subprocess
from scipy.signal import butter, sosfilt

SR = 44100
RNG = np.random.default_rng(41)
TAU = 2*np.pi

def times(seconds):
    return np.arange(round(seconds*SR))/SR

def band(x, lo, hi):
    return sosfilt(butter(3, [lo,hi], fs=SR, btype='bandpass', output='sos'), x)

def noise(t):
    return RNG.normal(size=len(t))

def save(name, x):
    x = np.tanh(x)
    data = (.83*x/max(.01,np.max(abs(x)))).astype('<f4')
    subprocess.run(['ffmpeg','-loglevel','error','-y','-f','f32le','-ar',str(SR),
                    '-ac',str(x.ndim),'-i','-','-c:a','libvorbis','-q:a','5',
                    'assets/audio/'+name+'.ogg'],input=data.tobytes(), check=True)

def drum(kind):
    t = times(1.9)
    n = noise(t)
    if kind=='kick':
        return np.sin(TAU*(53*t-2.1*np.exp(-49*t)))*np.exp(-14*t)+n*.28*np.exp(-245*t)
    if kind=='snare':
        snap = band(n,1000,12500)*np.exp(-14*t)
        shell = np.sin(TAU*(183*t-.77*np.exp(-63*t)))+.45*np.sin(TAU*326*t)
        return .75*snap+.64*shell*np.exp(-23*t)+.17*band(n,300,6200)*np.exp(-6*t)
    if kind=='clank':
        return sum(np.sin(TAU*f*t) for f in [532,885,1241,3079])*np.exp(-9*t)*.28 + n*np.exp(-65*t)*.3
    falloff = {'hat':40,'open':9,'crash':2.9}[kind]
    return band(n, 5100 if kind!='crash' else 2700, 16800)*np.exp(-falloff*t)

def flyby_effect():
    rng = np.random.default_rng(882)
    t = times(2.1)
    flyby = band(rng.normal(size=len(t)),75,1700)
    whine = np.sin(TAU*(545*t-54*t*t))
    save('flyby',(flyby*2.6+whine*.054)*np.sin(np.pi*t/2.1)**3)

if __name__ == "__main__":
    # Keep the drum order stable so the seeded music renders consistently.
    kick, clank, snare = (drum(kind) for kind in ('kick', 'clank', 'snare'))
    flyby_effect()
    save('place',clank[:SR//2])
    for key,f in [('tap',780),('cash',1310),('ping',490)]:
        t=times(.26)
        save(key,(np.sin(TAU*f*t)+.52*np.sin(TAU*f*1.51*t))*np.exp(-t*(60 if key=='tap' else 24)))
