"""The Fourth Interval. A 96-second duet for water glass and a lost field drum."""
from pathlib import Path
import subprocess
import numpy as np

rate = 32000
rng = np.random.default_rng(1601)
bed = np.zeros((rate*96, 2), dtype=np.float32)
march = np.zeros_like(bed)


def strike(bus, start, note, length, level, pan, kind):
    t = np.arange(round(rate*length))/rate
    f = 440*2**((note-69)/12)
    phase = 2*np.pi*f*t + .08*np.sin(11*t)
    if kind == 'drum':
        wave = np.sin(phase + 18*(1-np.exp(-42*t))) + rng.normal(0,.24,len(t))*np.exp(-24*t)
        attack = .002
    elif kind == 'reed':
        wave = np.sin(phase) + .42*np.sin(phase*1.004) + .17*np.sin(3*phase)
        attack = .7
    else:
        wave = np.sin(phase) + .34*np.sin(phase*2.71)*np.exp(-2*t) + .22*np.sin(phase*4.05)
        attack = .009
    env = level*(1-np.exp(-t/attack))*np.exp(-5*t/length)*np.minimum(1,(length-t)*30)
    ix = (round(start*rate)+np.arange(len(t))) % len(bus)
    bus[ix] += (wave*env)[:,None]*np.sqrt([1-pan,1+pan])


for bar, base in enumerate([38,34,41,36,38,31,34,33]):
    now = bar*12
    for n, offset in enumerate([0,7,14]):
        strike(bed,now+n*.36,base+offset,20,.15,-.6+n*.5,'reed')
    for beat, note in zip([0,2,3,8,11,12],[26,33,29,38,33,31]):
        strike(bed,now+beat*.75,base+note,5,.115,rng.uniform(-.75,.75),'bowl')
    for beat in [0,3,5,8,10,13,14.5]:
        strike(march,now+beat*.75,base-(5 if beat in [0,8] else 0),1.6,.29,0,'drum')
        strike(march,now+beat*.75+.375,base+19,.65,.09,.45,'bowl')

for name, bus in [('ambient',bed),('combat',march)]:
    dry = bus.copy()
    for delay in [.31,.76,1.125,1.98,2.25,4.5]:
        bus += .24*np.exp(-delay*.6)*np.roll(dry[:,::-1],round(rate*delay),axis=0)
    dest = Path(__file__).resolve().parents[1]/'audio'/f'expedition_{name}.ogg'
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(rate),'-ac','2','-i','-',
                    '-ar','48000','-c:a','libvorbis','-q:a','6',str(dest)],
                   input=(.84*np.tanh(bus*1.8)).astype('<f4').tobytes(),check=True)
