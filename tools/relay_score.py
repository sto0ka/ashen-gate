"""Between Stations. Render both synchronized layers with NumPy, SciPy and FFmpeg."""
import subprocess
from pathlib import Path

import numpy as np
from scipy.signal import butter, sosfilt

SR = 32000
STEP = 5000  # 96 BPM, sixteenths
N = STEP * 16 * 32
rng = np.random.default_rng(703)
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


def key(at, note, pan, level):
    t = seconds(4.2)
    f = 110 * 2**(note/12)
    phase = f*t + .008*sine(4.1*t)
    x = sine(phase) + .42*sine(2.004*phase) + .19*sine(3.016*phase)
    x += .28*sine(5.12*phase)*np.exp(-t*12)
    lay(air, at, level*x*np.exp(-t*1.72)*np.minimum(t*130, 1), pan)


def clank(bus, at, pitch, strength, pan):
    t = seconds(.57)
    shaft = sum(sine(t*pitch*r)*np.exp(-t*(10+5*i))/(1+i)
                for i, r in enumerate([1, 1.41, 2.59, 3.82, 5.13]))
    hit = band(rng.standard_normal(len(t)), 1600, 6300)*np.exp(-t*52)
    lay(bus, at, strength*(shaft + hit), pan)


# E minor, suspended seconds, a missing resolution every fourth phrase.
chords = [(0, 7, 14), (-5, 3, 10), (-8, 0, 7), (-7, 2, 9),
          (0, 7, 15), (3, 10, 14), (-8, 0, 11), (-5, 2, 9)]
for bar in range(32):
    b = bar * 16
    root, third, top = chords[bar//4]
    if bar % 2 == 0:
        t = seconds(7.5)
        swell = np.sin(np.pi*t/7.5)**2
        for j, note in enumerate([root, third, top]):
            phase = 82.407*2**(note/12)*t
            sound = sine(phase + .24*sine(t*.33)) + .5*sine(phase*2.006)
            sound += .16*sine(phase*3.01 + .24*sine(2*t))
            lay(air, b-6, sound*swell*.104, (j-1)*.6)
        hiss = band(rng.standard_normal(len(t)), 450, 1250)
        lay(air, b, hiss*swell*.065, .55*(-1)**(bar//2))
    if bar % 4 == 0:
        for offset, note in [(0, 15), (7, 22), (10, 17), (21, 14), (29, 10)]:
            key(b+offset, note + (0 if bar < 16 else -5), .55*sine(offset*.3), .165)
    if bar % 8 == 6:
        for offset, note in [(1, 7), (9, 14), (12, 15), (23, 3)]:
            key(b+offset, note, -.55, .125)
    for start in (0, 8):
        clank(air, b+start, 138, .076, -.53)
        clank(air, b+start+1.25, 193, .039, .53)
    # A broken kick pattern, played off the rail joints.
    kicks = ([0, 3, 7, 10], [0, 2, 6, 10, 11], [0, 5, 7, 9, 14], [0, 3, 8])[bar % 4]
    for k in kicks:
        t = seconds(.44)
        drum = sine(49*t + 2.1*(1-np.exp(-59*t)))
        lay(pressure, b+k, .72*np.tanh(1.7*drum)*np.exp(-10*t))
    for j in ([4, 12, 13, 15] if bar % 4 == 3 else [4, 12]):
        t = seconds(.38)
        wire = band(rng.standard_normal(len(t)), 940, 8300)
        snare = .5*sine(t*189)*np.exp(-23*t) + wire*np.exp(-14*t)
        lay(pressure, b+j+.055, (.53 if j%4 == 0 else .22)*snare, .13)
    for j in range(0, 16, 2):
        t = seconds(.25)
        hats = band(rng.standard_normal(len(t)), 6000, 13000)
        lay(pressure, b+j, .14*hats*np.exp(-t*(24 if j%4 else 70)), .43*(-1)**(j//2))
    for j, semis, length in [(0,0,3),(3,12,1),(6,0,3),(10,7,2),(13,10 if bar%2 else 12,2)]:
        t = seconds(length*STEP/SR)
        phase = t*41.203*2**((root+semis)/12)
        wave = sine(phase + .23*sine(phase*2)*np.exp(-10*t)) + .26*sine(phase*3.01)
        env = np.minimum(100*t, 1)*np.minimum(48*(t[-1]-t), 1)
        lay(pressure, b+j, .38*np.tanh(2.2*wave)*env)
    if bar % 8 >= 4:
        for j in [2,5,10,14]:
            clank(pressure, b+j, 329.63*2**(root/12), .12, -.52)
    if bar % 8 == 7:
        t = seconds(1.25)
        rush = band(rng.standard_normal(len(t)), 270, 5300)
        lay(pressure, b+8, rush*.26*(t/1.25)**3)

for layer, bus in [('ambient', air), ('combat', pressure)]:
    for delay, gain in [(.04,.1), (.093,.08), (.46875,.26), (.9375,.14)]:
        bus += np.roll(bus[:, ::-1], round(SR*delay), axis=0)*gain
    pcm = .89*np.tanh(bus*(2.04 if layer == 'ambient' else 1.58))
    dest = Path(__file__).resolve().parents[1]/'audio'/f'relay_{layer}.ogg'
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(SR),'-ac','2','-i','-',
                    '-ar','48000','-c:a','libvorbis','-q:a','6',str(dest)],
                   input=pcm.astype('<f4').tobytes(), check=True)
