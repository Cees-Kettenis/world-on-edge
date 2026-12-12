"""Original scores for World on Edge. All instruments are synthesized here."""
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

def guitar(freq, duration, muted):
    # Pick transient, stiff strings, power chord, preamp and speaker cabinet.
    t = times(duration)
    chord = np.zeros_like(t)
    for ratio in (1,1.498,2):
        f = freq*ratio*RNG.uniform(.997,1.003)
        phase = TAU*f*(t-.00049*np.exp(-65*t)) + RNG.uniform(-.16,.16)
        for h in range(1,22):
            chord += np.sin(phase*h*(1+.000009*h*h))*np.sin(h*.55)*np.exp(-t*h*.85)/h
    chord += band(noise(t),800,5300)*.36*np.exp(-83*t)
    env = np.minimum(1,t*800)*np.minimum(1,(duration-t)*80)
    amp = np.tanh(4*band(chord,70,5200)*np.exp(-t*(13 if muted else 1)))
    cab = band(amp,91,4150)+.49*band(amp,700,1470)+.72*band(amp,100,212)
    return cab*env*(np.exp(-t*8) if muted else 1)

def compose(name, bpm, root, sections):
    step = 15/bpm
    total = round(len(sections)*64*step*SR)
    mix = np.zeros((total,2),dtype=np.float32)
    drums = {k:drum(k) for k in ['kick','snare','hat','crash','clank','open']}
    def put(i,x,level,pan=0,delay=0):
        start = round((i*step+delay)*SR)%total
        y = level*x[:,None]*np.array([1-pan,1+pan])
        end = min(start+len(x),total)
        mix[start:end] += y[:end-start]
        if start+len(x)>total:
            mix[:start+len(x)-total] += y[end-start:]
    riffs = {
        'a':[(0,0,2),(3,0,1),(4,0,2),(6,3,3),(10,0,1),(11,0,1),(12,7,2),(14,6,2)],
        'b':[(0,0,3),(4,0,1),(5,0,1),(7,0,2),(9,5,3),(12,3,2),(15,0,1)],
        'c':[(0,0,7),(8,0,2),(10,0,2),(12,7,4)],
        'd':[(0,0,2),(2,0,2),(6,0,2),(8,0,4),(14,1,2)],
        'e':[(0,0,4),(6,7,2),(8,0,3),(12,3,4)]
    }
    for part,section in enumerate(sections):
        for bar in range(4):
            k = 64*part+bar*16
            shift = {'a':[0,0,0,-2],'b':[0,0,3,0],'c':[3,8,0,7],
                     'd':[0,0,-2,0],'e':[0,5,3,8]}[section][bar]
            if k%64==0:
                put(k,drums['crash'],.29,.26)
            for beat in range(0,16,2):
                put(k+beat,drums['open' if beat==14 else 'hat'],.17 if beat%4 else .1,-.38)
            for beat in ([8] if section in 'de' else [4,12]):
                put(k+beat, drums['snare'],.77)
                put(k+beat, drums['snare'],.11,.4,.084)
            if bar==3:
                for beat in [13,14,15]:
                    put(k+beat,drums['snare'],.22+.08*(beat-13),.15)
            if section in 'ad':
                put(k+6,drums['clank'],.26,-.32)
                put(k+11,drums['clank'],.17,.42)
            for beat in ([0,3,6,10,11,14] if section=='a' else [0,2,6,8,11,14]):
                put(k+beat,drums['kick'],1.02)
            for pos,n,length in riffs[section]:
                f = root*2**((shift+n)/12)
                dur = step*length*.97
                t = times(dur)
                bass = np.tanh(2.1*np.sin(TAU*f*.5*t)+.52*np.sin(TAU*f*t))
                put(k+pos,bass*np.minimum(1,(dur-t)*90)*np.minimum(1,t*650),.33)
                if section!='e' or bar>=2:
                    for p in [-.78,.78]:
                        put(k+pos,guitar(f,dur,length<=2 and n==0),.192,p,RNG.uniform(0,.009))
            if section in 'ceb' or part%2:
                for beat,n in zip([0,6,10,12],[12,7,10 if bar!=3 else 8,7]):
                    t=times(7*step)
                    f=root*4*2**((n+shift)/12)
                    lead = np.sin(TAU*f*t+.12*np.sin(34*t)+1.3*np.sin(TAU*f*2*t)*np.exp(-4*t))
                    lead *= np.minimum(1,t*60)*np.exp(-5*t)*np.minimum(1,(7*step-t)*32)
                    put(k+beat,lead,.125,.18)
                    put(k+beat+3,lead,.066,-.53)
    save(name,mix*1.18)

def flyby_effect():
    rng = np.random.default_rng(882)
    t = times(2.1)
    flyby = band(rng.normal(size=len(t)),75,1700)
    whine = np.sin(TAU*(545*t-54*t*t))
    save('flyby',(flyby*2.6+whine*.054)*np.sin(np.pi*t/2.1)**3)

# Keep the drum order stable so the seeded music renders consistently.
kick, clank, snare = (drum(kind) for kind in ('kick', 'clank', 'snare'))
flyby_effect()
save('place',clank[:SR//2])
for key,f in [('tap',780),('cash',1310),('ping',490)]:
    t=times(.26)
    save(key,(np.sin(TAU*f*t)+.52*np.sin(TAU*f*1.51*t))*np.exp(-t*(60 if key=='tap' else 24)))
compose('cold_iron',112,65.406,'aabdcacb')
compose('pressure',128,58.27,'edbdccadebac')
