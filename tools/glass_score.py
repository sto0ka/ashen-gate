"""One Face, One Fare. Render both synchronized layers with NumPy, SciPy and FFmpeg."""
import subprocess
from pathlib import Path

import numpy as np
from scipy.signal import butter, sosfilt

SR = 32000
STEP = 4000  # 120 BPM, sixteenths
N = STEP * 16 * 32
rng = np.random.default_rng(909)
air, pressure = (np.zeros((N, 2)) for _ in range(2))


def sine(cycles):
    return np.sin(2 * np.pi * cycles)


def seconds(duration):
    return np.arange(round(duration * SR)) / SR


def band(x, lo, hi):
    return sosfilt(butter(2, [lo, hi], fs=SR, btype='bandpass', output='sos'), x)


def lay(bus, at, sound, pan=0):
    # Delay tails and sustained notes cross the boundary.
    pos = (round(at * STEP) + np.arange(len(sound))) % N
    bus[pos] += sound[:, None] * np.sqrt([1-pan, 1+pan])


# A glass bell routed through a clockwork delay over a side-chained organ.
def bell(f, t):
    return sine(f*t + 1.8*sine(2.01*f*t)*np.exp(-9*t))*np.exp(-3*t)*(1-np.exp(-230*t))


for bar in range(32):
    b = bar*16
    bass, third, fifth, top = [(0,3,7,14),(-4,0,3,10),(-9,-5,-2,7),(-2,2,5,12),
                               (0,3,7,10),(3,7,10,14),(-4,0,3,10),(-5,-1,2,7)][bar//2 % 8]
    chord = np.array([bass, third, fifth, top])
    freq = 110*2**(chord/12)
    t = seconds(2.5)
    swell = np.minimum(t*3, 1)*np.clip((2.5-t)*2, 0, 1)*(1-.48*np.exp(-13*(t%.5)))
    for i, f in enumerate(freq):
        pad = sine(t*f*2+.12*sine(.42*t+i))+.55*sine(t*f*2.009)+.32*sine(t*f*4)
        lay(air, b, .049*pad*swell, .55*(-1)**i)
    t = seconds(1.45)
    for j, i in zip([0, 3, 6, 10, 13], [1, 2, 3, 1, 0] if bar%2 else [0, 1, 2, 3, 2]):
        if bar % 8 == 7 and j > 6:
            break
        lay(air, b+j, .116*bell(freq[i]*4, t), .52*(-1)**i)
    if bar % 8 in (2, 3, 6):
        for j, i in [(1, 2), (5, 3), (12, 1)]:
            lay(air, b+j, .069*bell(freq[i]*8, t), -.4)
    t = seconds(.5)
    for j in [0, 3, 6, 8, 10, 14]:
        p = t*freq[0]*(1 if j in (6, 14) else .5)
        lay(air, b+j, .144*sine(p)*np.exp(-9*t))
        lay(pressure, b+j, .156*np.tanh(2*sine(p)+sine(p*2)+sine(p*3))*np.exp(-8*t))
    for j in [0, 4, 8, 12] if bar%8 != 7 else [0, 4, 10, 11]:
        lay(pressure, b+j, .5*sine(54*t-1.36*np.exp(-34*t))*np.exp(-10*t))
    for j in [4, 12]:
        noise = band(rng.normal(size=len(t)), 900, 6800)
        lay(pressure, b+j, (.23*noise+.16*sine(178*t))*np.exp(-15*t))
    for j in range(2,16,2):
        tick = band(rng.normal(size=len(t)), 6200, 13400)
        lay(pressure,b+j,.12*tick*np.exp(-24*t), .42*(-1)**(j//2))
for layer, bus in [('ambient', air), ('combat', pressure)]:
    for delay, gain in [(.04,.1), (.093,.08), (.375,.24), (.75,.12)]:
        bus += np.roll(bus[:, ::-1], round(SR*delay), axis=0)*gain
    pcm = .89*np.tanh(bus*(2.04 if layer == 'ambient' else 1.58))
    dest = Path(__file__).resolve().parents[1]/'audio'/f'glass_{layer}.ogg'
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(SR),'-ac','2','-i','-',
                    '-ar','48000','-c:a','libvorbis','-q:a','6',str(dest)],
                   input=pcm.astype('<f4').tobytes(), check=True)
