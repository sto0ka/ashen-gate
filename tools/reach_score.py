"""Fields of Static. Render both synchronized layers with NumPy, SciPy and FFmpeg."""
import subprocess
from pathlib import Path

import numpy as np
from scipy.signal import butter, sosfilt

SR = 32000
STEP = 6400  # 75 BPM, sixteenths
N = STEP * 16 * 32
rng = np.random.default_rng(805)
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


def strings(note, t):
    f = 73.416 * 2**(note/12)
    phase = f*t + .023*sine(t*4.2) + .094*sine(.31*t)
    return sum(sine(phase*i)*np.exp(-(.32*i)*t)/(i**.96)
               for i in [1, 2, 3, 5, 6, 8, 11])


# A single bent string over distant reed chords. The urgent layer answers
# the same phrases an octave below, with a heartbeat on the off beat.
for bar in range(32):
    b = bar*16
    low, high = [(0, 7), (-4, 3), (-2, 5), (-5, 4),
                 (0, 5), (-9, 0), (-4, 8), (-5, 2)][bar//4]
    if bar % 2 == 0:
        t = seconds(9)
        for note, pan in [(low, -.28), (high+12, .48)]:
            f = 73.416*2**(note/12)
            bow = sine(t*f + .08*sine(t*.67)) + .56*sine(t*(f+.145)) + .23*sine(t*f*2.001)
            lay(air, b, .096*bow*np.sin(t*np.pi/9)**2, pan)
    if bar % 8 != 7:
        for j, pitch in [(0, low), (5.06, high+12), (11, high+7 if bar%2 else low+12)]:
            t = seconds(4)
            lay(air, b+j, .16*strings(pitch,t)*np.minimum(210*t,1)*np.exp(-1.2*t), -.42+j/14)
    t = seconds(3.2)
    hiss = band(rng.normal(size=len(t)), 360, 2350)
    lay(air, b, .024*hiss*np.sin(np.pi*t/3.2)**2, rng.uniform(-.7,.7))
    lay(pressure, b, .18*np.tanh(2.4*strings(low-12,t))*np.sin(np.pi*t/3.2)**.5)
    for j in [0, 3, 8, 10, 13] if bar%4 == 3 else [0, 3, 8, 11]:
        t = seconds(.8)
        drum = sine(t*49-1.28*np.exp(-39*t))*np.exp(-7*t)
        skin = band(rng.normal(size=len(t)),90,1100)*np.exp(-12*t)
        lay(pressure, b+j, (.46 if j%8 == 0 else .24)*(drum+skin*.7))
    for j in [2,6,9,14]:
        t = seconds(.55)
        tick = band(rng.normal(size=len(t)),2300,7900)*np.exp(-28*t)
        lay(pressure,b+j,.14*tick,.55*(-1)**j)
    if bar%4 == 2:
        t = seconds(3.1)
        lay(air,b+4,.055*sine(t*440+.38*sine(t*3))*np.sin(np.pi*t/3.1)**3,.69)
for layer, bus in [('ambient', air), ('combat', pressure)]:
    for delay, gain in [(.04,.1), (.093,.08), (.6,.26), (1.2,.14)]:
        bus += np.roll(bus[:, ::-1], round(SR*delay), axis=0)*gain
    pcm = .89*np.tanh(bus*(2.04 if layer == 'ambient' else 1.58))
    dest = Path(__file__).resolve().parents[1]/'audio'/f'reach_{layer}.ogg'
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(SR),'-ac','2','-i','-',
                    '-ar','48000','-c:a','libvorbis','-q:a','6',str(dest)],
                   input=pcm.astype('<f4').tobytes(), check=True)
