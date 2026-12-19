"""The Ink Runs Red. Render original phase-locked stems with NumPy, SciPy and ffmpeg."""
from pathlib import Path
import subprocess
import numpy as np
from scipy.signal import butter, sosfilt

rate = 40000
tick = rate // 10  # sixteenths at 150 bpm
n = 32 * 16 * tick
rng = np.random.default_rng(3011)
air, band = [np.zeros((n, 2)) for _ in range(2)]
sin = lambda x: np.sin(2*np.pi*x)
time = lambda secs: np.arange(round(secs*rate))/rate

def filt(x, hz, kind='lowpass'):
    return sosfilt(butter(2, hz, kind, fs=rate, output='sos'), x, axis=0)

def add(bus, step, x, pan=0):
    # Wrap tails across the loop point.
    k = (round(step*tick) + np.arange(len(x))) % n
    bus[k] += x[:,None]*np.sqrt([1-pan,1+pan])

def metal(bus, step, freq, gain, pan):
    t = time(3.6)
    x = sum(sin(freq*p*t)*np.exp(-t*(1.7+i*.62))/(1+i*.55)
            for i,p in enumerate([1,2.008,2.76,4.06,5.43,6.8,9.24]))
    add(bus, step, x*gain*np.minimum(1,t*450), pan)

def chug(step, note, length, open_chord=False):
    f = 48.999 * 2**(note/12)
    t = time(.1*length)
    env = np.minimum(1,t*1200)*np.clip((t[-1]-t)*65,0,1)
    bass = f*(t+.001*(1-np.exp(-t*55)))
    add(band, step, .38*env*np.tanh(1.9*sin(bass)+.41*sin(2*bass)))
    for side in [-1,1]:
        phase = f*(1+.003*side)*(t+.0019*(1-np.exp(-t*30)))
        x = rng.standard_normal(len(t))*.24*np.exp(-t*189)
        for string,amp in [(1,1),(2,.53),(1.498,.76 if open_chord else .19)]:
            for h in range(1,14):
                x += amp*sin(phase*h*string*(1+h*h*.000012)+rng.uniform(-.04,.04))*np.exp(-t*h*1.8)/h**.86
        drive = np.tanh(filt(x,112,'highpass')*9)
        cab = filt(filt(drive, 4150), 135, 'highpass')
        add(band,step+side*.038,.34*cab*env*np.exp(-t*(.48 if open_chord else 5)),side*.91)

def kick(step):
    t = time(.34)
    body = sin(52*t+2.35*(1-np.exp(-t*66)))
    click = rng.standard_normal(len(t))*np.exp(-t*320)
    add(band,step,.86*np.tanh((body+click)*2.4)*np.exp(-t*12))

def snare(step):
    t = time(.43)
    x = sin(174*t+.42*(1-np.exp(-t*75)))*np.exp(-t*21)
    x += filt(rng.standard_normal(len(t)),[700,9550],'bandpass')*np.exp(-t*12)
    add(band,step,.63*np.tanh(x*1.9))

riffs = [
    [(0,0,1),(2,0,1),(3,0,1),(6,1,2),(9,0,1),(11,0,1),(12,6,3)],
    [(0,0,2),(3,0,1),(5,0,1),(7,0,1),(10,7,2),(12,6,2),(14,3,2)],
    [(0,0,4),(5,0,1),(6,0,1),(8,12,3),(11,10,2),(14,6,2)],
    [(0,1,3),(4,0,1),(6,0,1),(7,0,1),(10,0,1),(11,0,1),(13,3,2)],
]
for bar in range(32):
    b = 16*bar
    root = [0,0,3,1,0,0,6,1][bar//4]
    f = 49*2**(root/12)
    t = time(3.2)
    for side in [-1,1]:
        # Bowed iron drone and the orchard's one-two-one knock.
        phase = t*f*(1+side*.002)
        x = sin(phase)+.52*sin(phase*1.501)+.21*sin(phase*4+.12*sin(t*2.5))
        add(air,b,x*np.sin(np.pi*t/3.2)**2*.16,side*.8)
    if bar%4 == 0:
        for off,pitch in [(0,4),(12,6),(15,6),(28,4)]:
            metal(air,b+off,f*pitch,.15,(-1)**off*.48)
    for j in [0,6,12]:
        metal(air,b+j,98,.067,0)
    riff = riffs[[0,1,0,3,2,1,2,3][bar%8]]
    if 16 <= bar < 24:
        riff = [(0,0,6),(7,0,1),(10,6,3),(14,1,1)]
    if bar%8 == 7:
        riff = riff[:3]
        for j in [9,11,12,13,14,15]:
            snare(b+j)
    for start,key,length in riff:
        kick(b+start)
        chug(b+start,key+root,length,length>=2)
    for j in ([8] if 16<=bar<24 else [4,12]):
        snare(b+j)
    for j in range(0,16,2):
        t = time(.78 if j==0 else .22)
        wash = filt(rng.standard_normal(len(t)),7200,'highpass')
        add(band,b+j,.13*wash*np.exp(-t*(6 if j==0 else 27)),.54 if j%4 else -.36)

for name,mix in [('ambient',air),('combat',band)]:
    for delay,gain in [(.037,.13),(.081,.10),(.3,.085),(.6,.05)]:
        mix += np.roll(mix[:,::-1], round(delay*rate),axis=0)*gain
    pcm = np.tanh(mix*1.42)*.89
    path = Path(__file__).resolve().parents[1]/'audio'/('register_'+name+'.ogg')
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(rate),'-ac','2','-i','-',
                    '-ar','48000','-c:a','libvorbis','-q:a','6',str(path)],input=pcm.astype('<f4').tobytes(),check=True)
