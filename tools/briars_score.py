"""The Weight of Iron • two synchronous 36-bar loops in 3/4. Requires NumPy and FFmpeg."""
from pathlib import Path
import subprocess
import numpy as np

rate = 32000
beat = 60 / 72
rng = np.random.default_rng(1717)
choir = np.zeros((90*rate, 2), dtype=np.float32)
duel = np.zeros_like(choir)


def voice(bus, start, note, beats, level, pan, kind):
    t = np.arange(round(rate*beats*beat))/rate
    f = 440*2**((note-69)/12)
    w = 2*np.pi*f*t
    phase = w + .13*np.sin(2*np.pi*rng.uniform(4,5)*t)
    if kind == 'skin':
        sound = np.sin(w + 17*(1-np.exp(-32*t))) + .24*rng.normal(size=len(t))*np.exp(-28*t)
        attack, decay = .002, 6
    elif kind == 'bell':
        sound = sum(a*np.sin(w*h)*np.exp(-d*t) for h,a,d in
                    [(1,1,0),(2.008,.45,.12),(2.78,.3,.6),(4.14,.23,.9),(6.85,.12,1)])
        attack, decay = .008, 4
    else:
        # Two desks bow slightly apart. The upper voices open onto a vowel.
        sound = np.sin(phase) + .64*np.sin(phase*1.004) + .25*np.sin(phase*2)
        if kind == 'bow':
            sound += sum(.65*np.sin(phase*k)/k for k in range(3,10))
            attack, decay = .13, 1.5
        else:
            sound += .34*np.sin(3*phase) + .22*np.sin(4*phase)
            attack, decay = .62, .7
    q = t/(beat*beats)
    env = level*(1-np.exp(-t/attack))*np.exp(-decay*q)*np.minimum(1,4*(1-q))
    ix = (round(start*beat*rate)+np.arange(len(t))) % len(bus)
    bus[ix] += (sound*env)[:,None]*np.sqrt([1-pan,1+pan])


for i, root in enumerate([38,34,31,33,38,41,36,34,31,34,33,33]):
    s = i*9
    voice(choir,s,root,11,.105,-.2,'bow')
    voice(choir,s+.25,root+7,10,.07,.48,'bow')
    voice(choir,s,root+12,12,.13,-.5,'bell')
    tune = [(62,65,64),(60,62,57),(58,57,55),(57,61,64)][i%4]
    for j,note in enumerate(tune):
        voice(choir,s+[0,4,6][j],note,5 if j==0 else 3,.075,.35-j*.35,'air')
        if i>=4:
            voice(choir,s+[0,4,6][j]+.35,note+7,3,.036,.65,'air')
    for n in [0,1.5,2.5,3,5,6,7.5,8.5]:
        down = n%3 == 0
        voice(duel,s+n,root if down else 43,1.8,.31 if down else .14,0,'skin')
        voice(duel,s+n,root+(7 if down else 12),1,.11,.28,'bow')
    voice(duel,s+6,root+24,4,.14,-.55,'bell')

for name, bus in [('ambient',choir),('combat',duel)]:
    dry = bus.copy()
    for i,delay in enumerate([.063,.115,.185,.274,.41,.58,.8,1.25,1.66,2.5]):
        bus += .19*np.exp(-delay*.75)*np.roll(dry[:,::-1] if i%2 else dry,round(rate*delay),axis=0)
    dest = Path(__file__).resolve().parents[1]/'audio'/f'briars_{name}.ogg'
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(rate),'-ac','2','-i','-',
                    '-ar','48000','-c:a','libvorbis','-q:a','6',str(dest)],
                   input=(.84*np.tanh(bus*1.65)).astype('<f4').tobytes(),check=True)
