"""Render Air Between the Bells. NumPy, SciPy, FFmpeg. 32 bars of 6/8."""
from pathlib import Path
import subprocess

import numpy as np
from scipy.signal import butter, sosfilt

SR = 32000
BEAT = 16000  # eighth note, two dotted-quarter pulses per bar
N = BEAT * 6 * 32
sea, chase = (np.zeros((N, 2)) for _ in range(2))
rng = np.random.default_rng(11011)
sin = lambda phase: np.sin(2*np.pi*phase)
hz = lambda midi: 440 * 2**((midi-69)/12)
clock = lambda seconds: np.arange(round(SR*seconds))/SR


def place(bus, beat, v, pan=0):
    start = round(beat * BEAT) % N
    stereo = v[:, None] * np.sqrt([.5-pan*.5, .5+pan*.5])
    cut = min(N-start, len(v))
    bus[start:start+cut] += stereo[:cut]
    bus[:len(v)-cut] += stereo[cut:]


def air(t, lo, hi):
    band = butter(2, [lo, hi], btype="bandpass", fs=SR, output="sos")
    return sosfilt(band, rng.normal(size=len(t)))


# Two answering organ stops. Air reaches the remote pipes slightly late.
def pipe(beat, key, length, gain, pan):
    t = clock(length)
    phase = hz(key)*t + .017*sin(4.5*t) + .04*sin(.53*t)
    v = sin(phase) + .19*sin(phase*2.002) + .29*sin(phase*3) + .12*sin(phase*4.997)
    place(sea, beat, gain*(v + .08*air(t,400,1500))*np.sin(np.pi*t/length)**1.5, pan)


def toll(beat, key, gain, pan):
    t = clock(9)
    v = sum(sin(hz(key)*r*t)*np.exp(-(.41+.16*r)*t)/r**.84
            for r in [1,1.008,2.01,2.74,4.13,5.96,7.18])
    place(sea, beat, gain*v*(1-np.exp(-75*t)), pan)


# D dorian. The four-note call slips a beat later with each return.
roots = [38,38,41,36,43,40,34,33,38,45,36,41,43,34,36,38]
thirds = [3,3,4,4,4,3,4,3,3,3,4,4,3,4,4,3]
for i, (root, third) in enumerate(zip(roots, thirds)):
    start = i*12
    for n, interval in enumerate([0, 7, 12+third]):
        pipe(start-1+n*.37, root+interval, 7.8-n*.4, [.155,.085,.064][n], -.5+.5*n)
    if i%4 == 0:
        toll(start, 50, .14, -.4)
        # A distant animal bends down a fifth, then rises to the answer.
        t = clock(7.8)
        pitch = np.interp(t, [0,2.8,4.0,7.8], [145,97,99,153]) + 1.4*sin(2*t)
        p = np.cumsum(pitch)/SR
        place(sea, start+3, .075*(sin(p)+.32*sin(2*p))*np.sin(np.pi*t/7.8)**2,.78)
    if i%2 == 1:
        for n, key in enumerate([[69,65,64,62],[67,64,60,57],[62,69,71,72],[69,65,64,57]][i//4]):
            at = start + [0,2,3,6][n] + i//4
            pipe(at, key, [1.6,1.0,2.3,3.5][n], .095, (-1)**(i//2)*.42)
            if n in (0,3):
                toll(at+.05, key+12, .037, .48)
    # The second layer locks onto the pumps, alternating 3+3 and 2+2+2.
    for step in range(12):
        t = clock(.64)
        phase = hz(root+[0,7,12,7,12,7][step%6])*t
        bow = np.tanh(1.7*sin(phase)+.61*sin(phase*2.002)+.25*sin(phase*3))
        place(chase, start+step, .18*bow*np.sin(np.pi*t/.64)**1.8, .23*(-1)**step)
        if step % (3 if i%4 != 3 else 2) == 0:
            t = clock(1.4)
            p = 49*t + 2.0*(1-np.exp(-20*t))
            v = .46*(sin(p)+.4*sin(p*1.49))*np.exp(-4*t)+.27*air(t,210,1200)*np.exp(-17*t)
            place(chase,start+step,v)
        if step in (2,5,10):
            t = clock(.45)
            place(chase,start+step+.5,.13*(air(t,900,3900)+.3*sin(733*t))*np.exp(-12*t),-.61)

for layer, bus in [('ambient',sea),('combat',chase)]:
    dry = bus.copy()
    for delay in rng.uniform(.046, 2.6, 46):
        bus += .14*np.exp(-delay*1.5)*np.roll(dry[:,::-1], round(delay*SR),axis=0)
    target = Path(__file__).resolve().parents[1]/'audio'/f'cathedral_{layer}.ogg'
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(SR),'-ac','2','-i','-',
                    '-ar','48000','-c:a','libvorbis','-q:a','6',str(target)],
                   input=(.88*np.tanh(1.68*bus)).astype('<f4').tobytes(),check=True)
