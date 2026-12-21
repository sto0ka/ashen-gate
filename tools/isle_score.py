"""A Reed in Two Hands. Eight 12-second phrases, stereo loops at 80 BPM."""
from pathlib import Path
import subprocess
import numpy as np

rate = 32000
beat = .75
rng = np.random.default_rng(1818)
shore = np.zeros((96*rate, 2), dtype=np.float32)
steel = np.zeros_like(shore)


def play(bus, kind, start, note, beats, level, pan):
    t = np.arange(round(rate*beats*beat))/rate
    w = 2*np.pi*440*2**((note-69)/12)
    phase = w*t
    if kind == 'reed':
        # Approach from below, then let the breath settle into vibrato.
        p = phase + .009*w*np.exp(-t*11) + .31*np.sin(31*t)*np.minimum(1, t*3)
        air = np.convolve(rng.normal(size=len(t)), np.ones(9)/9, mode='same')
        sound = np.sin(p) + .23*np.sin(2*p) + .06*np.sin(3*p) + .19*air
        attack, decay = .08, .36
    elif kind == 'silk':
        sound = sum(np.sin(phase*h*(1+.00012*h*h))*np.exp(-h*t*.54)/h**.72 for h in range(1,10))
        attack, decay = .002, 2.6
    elif kind == 'drum':
        p = phase + 12*(1-np.exp(-32*t))
        sound = np.sin(p)+.29*np.sin(1.53*p)+.32*rng.normal(size=len(t))*np.exp(-35*t)
        attack, decay = .002, 6
    else:
        sound = np.sin(phase)+.6*np.sin(phase*1.003)+.3*np.sin(phase*2)
        attack, decay = .73, .9
    q = t/(beat*beats)
    env = level*(1-np.exp(-t/attack))*np.exp(-decay*q)*np.minimum(1,5*(1-q))
    ix = (round(start*beat*rate)+np.arange(len(t))) % len(bus)
    bus[ix] += (sound*env)[:,None]*np.sqrt([1-pan,1+pan])


for i, root in enumerate([38, 41, 43, 38, 34, 43, 45, 38]):
    s = i*16
    play(shore,'bow',s-.5,root,20,.096,-.25)
    play(shore,'bow',s+1,root+7,17,.05,.31)
    answer = [(69,72,69,65,62), (65,67,72,74,72), (67,69,74,72,67), (65,62,60,57,62)][i%4]
    for j, n in enumerate(answer):
        if i not in (0,4) or j > 1:
            play(shore,'reed',s+[1,3.5,4,7,10.5][j],n,[2.4,.5,2.6,2.3,4.8][j],.102,.32)
        play(shore,'silk',s+[0,2.5,6,9.5,12][j],n-12,5,.135,-.55)
    for k in range(6):
        play(shore,'silk',s+13+k*.33,answer[k%5],2,.038,.63)
    for k in [0,1.5,3,4,6,6.5,7.5,8,10,10.75,11,12,13.5,14,15.5]:
        heavy = k%4==0
        play(steel,'drum',s+k,35 if heavy else 48,2 if heavy else 1,.34 if heavy else .16,0 if heavy else rng.uniform(-.55,.55))
        play(steel,'silk',s+k,root+([0,12,7,19][int(k*2)%4]),2,.12,-.23)
    for j in range(4):
        play(steel,'drum',s+14+j*.25,55,1,.05+j*.028,.57)
for name, bus in [('ambient',shore),('combat',steel)]:
    dry = bus.copy()
    for i,delay in enumerate([.063,.115,.185,.274,.41,.58,.8,1.25,1.66,2.5]):
        bus += .19*np.exp(-delay*.75)*np.roll(dry[:,::-1] if i%2 else dry,round(rate*delay),axis=0)
    dest = Path(__file__).resolve().parents[1]/'audio'/f'isle_{name}.ogg'
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(rate),'-ac','2','-i','-',
                    '-ar','48000','-c:a','libvorbis','-q:a','6',str(dest)],
                   input=(.84*np.tanh(bus*1.65)).astype('<f4').tobytes(),check=True)
