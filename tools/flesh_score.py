"""The Second Sound. Twelve eight-second breaths, 90 BPM, two aligned stems."""
from pathlib import Path
import subprocess
import numpy as np

SR = 32000
N = SR * 96
choir, ribs = (np.zeros((N, 2)) for _ in range(2))
rng = np.random.default_rng(14014)


def voice(bus, at, key, length, level, pan, kind):
    t = np.arange(round(length * SR)) / SR
    f = 440*2**((key-69)/12)
    p = 2*np.pi*f*t
    if kind == "lung":
        # A slow moving pair of formants gives the pipes an almost human vowel.
        p += .11*np.sin(2*np.pi*4.4*t) + .45*np.sin(1.45*t)
        y = np.zeros_like(t)
        for h in range(1, 13):
            weight = .65/h + .23*np.exp(-((h*f-510)/155)**2)
            y += weight*np.sin(h*p + .3*h)
        y *= (.78-.22*np.cos(2*np.pi*t/8))*np.sin(np.pi*t/length)**.74
    elif kind == "glass":
        y = sum(g*np.sin(r*p)*np.exp(-t*d) for r,g,d in
                [(1,.69,1.4),(2.003,.29,2.6),(3.89,.2,4),(5.14,.11,6)])
    elif kind == "sinew":
        y = np.tanh(1.6*np.sin(p+.6*np.sin(2*p)*np.exp(-7*t)))*np.exp(-3*t)
    elif kind == "reed":
        y = np.sin(p + .18*np.sin(31*t)) + .32*np.sin(2*p+.14*np.sin(62*t))
        y *= np.sin(np.pi*t/length)**1.1
    else:
        y = (np.sin(p-5*np.exp(-38*t))+.19*np.sin(2.1*p))*np.exp(-14*t)
    y *= np.minimum(1,t*460)*np.minimum(1,(length-t)*25)
    data = (level*y)[:,None]*np.sqrt([.5-.5*pan,.5+.5*pan])
    start = round(at*SR) % N
    split = min(len(data),N-start)
    bus[start:start+split] += data[:split]
    bus[:len(data)-split] += data[split:]


for section, bass in enumerate([38,34,31,33,38,41,36,33,34,31,33,38]):
    b = 8*section
    third = 3 if bass in [38,31] else 4
    for offset,delay,pan in [(0,-.85,-.15),(7,.2,.37),(12+third,1.6,-.46)]:
        voice(choir,b+delay,bass+offset,9.4,.178 if not offset else .115,pan,"lung")
    # The train whistle's open fifth returns, played backwards in the reply.
    for j, n in enumerate([19,12+third,12,7] if section%2 else [7,12,12+third,19]):
        voice(choir,b+1+j*1.72,bass+12+n,2.9,.071,(-1)**j*.56,"glass")
    if section in (2,3,6,7,9,10):
        voice(choir,b+3.36,bass+24,3.35,.115,.21,"reed")
    for beat in range(12):
        t = b+beat*2/3
        if beat%3==0:
            voice(choir,t,34,.53,.22,0,"heart")
            voice(choir,t+.218,41,.38,.13,-.07,"heart")
        voice(ribs,t,bass+[0,7,12,7,0,12+third][beat%6],.66,.22,-.28,"sinew")
        voice(ribs,t+.33,47 if beat%3 else 33,.35,.24,.12,"heart")
        if beat in (2,5,8,9,11):
            voice(ribs,t+.18,bass+31,.72,.13,.52,"glass")
    voice(ribs,b+4,bass+19,3.9,.11,-.36,"reed")

for layer,bus in [('ambient',choir),('combat',ribs)]:
    dry = bus.copy()
    for delay in rng.uniform(.04,2.8,26):
        bus += .135*np.exp(-delay*1.28)*np.roll(dry[:,::-1],round(delay*SR),axis=0)
    path = Path(__file__).resolve().parents[1]/'audio'/f'flesh_{layer}.ogg'
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(SR),'-ac','2','-i','-',
                    '-ar','48000','-c:a','libvorbis','-q:a','6',str(path)],
                   input=(.85*np.tanh(1.85*bus)).astype('<f4').tobytes(),check=True)
