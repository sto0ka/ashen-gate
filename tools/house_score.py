"""A Waltz for an Empty Stair. Render two locked 40-bar parts with NumPy and FFmpeg."""
from pathlib import Path
import subprocess
import numpy as np

SR = 32000
BEAT = SR * 2 / 3
N = SR * 80
ruin, feast = (np.zeros((N, 2)) for _ in range(2))
rng = np.random.default_rng(12012)


def note(bus, at, key, gain, pan, voice, length):
    t = np.arange(int(length * SR)) / SR
    p = 2*np.pi*440*2**((key-69)/12)*t
    if voice == 'steel':
        # Pair of slightly detuned tongues on the music-box comb.
        v = sum(a*np.sin(p*r)*np.exp(-d*t) for r,a,d in
                [(1,.76,1.55),(1.002,.24,1.25),(2.74,.29,3),(5.43,.12,8)])
    elif voice == 'bow':
        p += .024*np.sin(t*31) + .075*np.sin(t*5)
        v = sum(np.sin(p*k)/k**1.55 for k in range(1,8))
        v *= np.sin(np.pi*t/length)**.8
    elif voice == 'wheel':
        v = (np.sin(p)+.31*np.sin(p*3.1)+rng.normal(0,.52,len(t)))*np.exp(-66*t)
    else:
        v = (.8*np.sin(p)+.31*np.sin(2.004*p)+.17*np.sin(3.012*p))*np.exp(-3*t)
    v *= np.minimum(1,t*450)*np.minimum(1,(length-t)*22)
    if voice == 'back':
        v = v[::-1]
    start = round(at*BEAT)%N
    frame = v[:,None]*gain*np.sqrt([.5-pan*.5,.5+pan*.5])
    cut = min(len(v),N-start)
    bus[start:start+cut] += frame[:cut]
    bus[:len(v)-cut] += frame[cut:]


# Five variations. The same falling minor third sounds before and after the fire.
chords = [(38,57,62,65),(34,53,57,62),(41,57,60,65),(36,55,60,64),
          (31,55,58,62),(38,53,57,62),(34,53,58,62),(33,52,57,61)]
tune = [(81,77,76),(74,None,77),(81,84,None),(79,76,72),
        (74,77,82),(81,None,77),(74,70,74),(76,73,None)]
for bar in range(40):
    b = bar*3
    section,i = divmod(bar,8)
    bass,*triad = chords[i]
    note(ruin,b-.45,bass,.23,-.24,'bow',3.26)
    note(ruin,b+.2,triad[1]-12,.078,.37,'bow',2.6)
    note(feast,b,bass+12,.3,-.33,'pluck',1.4)
    for j in range(3):
        note(ruin,b+j,89 if (bar+j)%2 else 94,.075,(-1)**(bar+j)*.51,'wheel',.13)
        if j:
            for k,n in enumerate(triad):
                note(feast,b+j+k*.022,n,.103,.19,'pluck',1.1)
        pitch = tune[i][j]
        if pitch is not None:
            if j == 0 or section in (1,3):
                note(ruin,b+j,pitch,.13,.32,'steel',2.75)
            note(feast,b+j,pitch-12,.18,-.12,'bow',.85)
        if section in (1,2,3):
            note(feast,b+j+.5,triad[2-j]+12,.095,.56,'steel',1.32)
    if bar%2 and section!=2:
        note(ruin,b+1.5,triad[-1],.14,-.46,'back',1.)
    if section==3:
        note(feast,b+.5,bass+19,.14,.47,'bow',1.58)
for layer, bus in [('ambient',ruin),('combat',feast)]:
    dry = bus.copy()
    for delay in rng.uniform(.031,2.7,32):
        bus += .125*np.exp(-delay*1.55)*np.roll(dry[:,::-1],round(delay*SR),axis=0)
    path = Path(__file__).resolve().parents[1]/'audio'/f'house_{layer}.ogg'
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(SR),'-ac','2','-i','-',
                    '-ar','48000','-c:a','libvorbis','-q:a','6',str(path)],
                   input=(.88*np.tanh(1.8*bus)).astype('<f4').tobytes(),check=True)
