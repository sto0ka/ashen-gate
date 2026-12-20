"""Night Mail for the Uncounted. Two phase-locked 32-bar loops, 96 BPM."""
from pathlib import Path
import subprocess
import numpy as np

SR = 32000
BEAT = .625
N = 80 * SR
snow, fire = (np.zeros((N, 2)) for _ in range(2))
rng = np.random.default_rng(1313)


def play(bus, beat, key, beats, gain, pan, instrument):
    t = np.arange(round(beats * BEAT * SR)) / SR
    phase = 2*np.pi*440*2**((key-69)/12)*t
    if instrument == "reed":
        phase += .08*np.sin(31*t)
        wave = sum(np.sin(phase*k)/k**1.55 for k in (1,2,3,5,7))
        wave *= np.sin(np.pi*t/(beats*BEAT))**.68
    elif instrument == "wire":
        wave = sum(np.sin(phase*k)*np.exp(-t*k*1.6)/k for k in (1,2.003,3.01,5.04))
    elif instrument == "rail":
        wave = (.25*rng.normal(size=len(t))+np.sin(phase)+.5*np.sin(phase*2.71))*np.exp(-45*t)
    else:
        wave = np.sin(phase-5*np.exp(-30*t))*np.exp(-10*t)
    wave *= np.minimum(1, 580*t)*np.minimum(1, 16*(beats*BEAT-t))
    start = round(beat*BEAT*SR) % N
    piece = gain*wave[:,None]*np.sqrt([.5-.5*pan,.5+.5*pan])
    first = min(N-start,len(piece))
    bus[start:start+first] += piece[:first]
    bus[:len(piece)-first] += piece[first:]


# The strings repeat the wheel joints. A single concertina answers every other bar.
for bar in range(32):
    b = 4*bar
    section, i = divmod(bar,8)
    root = [40,36,43,38,40,33,36,35][i]
    third = 3 if i in (0,4,5) else 4
    play(snow,b-.6,root,5.4,.26,-.24,"reed")
    play(snow,b,root+7,4,.13,.32,"reed")
    for j, offset in enumerate([12,19,12+third,19,24,19,12+third,19]):
        play(snow,b+j/2,root+offset,.95,.11 if section!=2 else .05,.44,"wire")
        play(fire,b+j/2,root+offset-12,.46,.23,-.28,"reed")
    if i % 2 == 0:
        melody = [[71,74,76,67],[74,71,69,66],[76,79,71,72],[67,66,63,59]][i//2]
        for delay, pitch in zip([0,1.5,2,4.5],melody):
            play(snow,b+delay,pitch-(12 if section==2 else 0),1.9 if delay!=2 else 3,.17,-.32,"reed")
            if section==1:
                play(snow,b+delay+.25,pitch+7,1.3,.08,.6,"wire")
    for j in (0,2):
        for k in (0,.21,1,1.21):
            play(fire,b+j+k,56 if k%1==0 else 81,.3,.22 if k<1 else .11,.6-k,"rail")
        play(fire,b+j,33,.8,.34,0,"drum")
        play(fire,b+j+1.5,40,.5,.15,0,"drum")
for layer,bus in [('ambient',snow),('combat',fire)]:
    dry = bus.copy()
    for delay in rng.uniform(.04,1.8,22):
        bus += .12*np.exp(-delay*1.85)*np.roll(dry[:,::-1],round(delay*SR),axis=0)
    path = Path(__file__).resolve().parents[1]/'audio'/f'iron_{layer}.ogg'
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(SR),'-ac','2','-i','-',
                    '-ar','48000','-c:a','libvorbis','-q:a','6',str(path)],
                   input=(.83*np.tanh(1.65*bus)).astype('<f4').tobytes(),check=True)
