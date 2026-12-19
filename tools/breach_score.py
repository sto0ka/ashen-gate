"""Render The Last Watch, a 32-bar siege march. Requires NumPy, SciPy and FFmpeg."""
from pathlib import Path
import subprocess

import numpy as np
from scipy.signal import butter, sosfilt

SR = 32000
STEP = 4800  # Sixteenth notes at 100 BPM
N = STEP * 16 * 32
rng = np.random.default_rng(1010)
watch, siege = (np.zeros((N, 2)) for _ in range(2))


def time(duration):
    return np.arange(round(duration * SR)) / SR


def tone(cycles):
    return np.sin(2 * np.pi * cycles)


def noise(t, low, high):
    filt = butter(2, [low, high], fs=SR, btype='bandpass', output='sos')
    return sosfilt(filt, rng.normal(size=len(t)))


def add(bus, step, voice, pan=0):
    # Ring through the bar line, including the tail of the last bar.
    pos = (round(step * STEP) + np.arange(len(voice))) % N
    bus[pos] += voice[:, None] * np.sqrt([1 - pan, 1 + pan])


def horn(bus, step, note, beats, pan, gain):
    t = time(.6 * beats)
    f = 146.832 * 2**(note / 12)
    phase = f*t + .15*np.exp(-16*t) + .024*tone(4.75*t)
    breath = np.minimum(t/.12, 1) * np.minimum((beats*.6-t)/.21, 1)
    voice = tone(phase) + .56*tone(phase*2) + .27*tone(phase*3) + .12*tone(phase*5)
    add(bus, step, gain*breath*(voice + .55*tone(phase*1.002)), pan)


# A descending fourth answers the watchman's call from across the wall.
for bar in range(32):
    start = bar * 16
    root = [0, 0, -2, -2, -4, -5, -2, 0, 0, 3, -2, -2, -4, -4, -5, -5][bar % 16]
    f = 73.416 * 2**(root / 12)
    t = time(3.6)
    swell = np.sin(np.pi*t/3.6)**1.4
    for side in [-1, 1]:
        bowed = sum(tone(t*f*k*(1+side*.0015) + .025*tone(t*4.1)) / k**1.3 for k in range(1, 9))
        add(watch, start, swell*(.098*bowed + .032*tone(3*f*t) + .06*noise(t, 320, 900)), side*.71)
    if bar % 8 == 0:
        for step, pitch, beats in [(0, 7, 1.4), (6, 10, .7), (10, 7, 1), (16, 2, 2.8)]:
            horn(watch, start+step, pitch, beats, -.33, .105)
    if bar % 8 == 4:
        for step, pitch, beats in [(0, 3, 1.75), (8, 0, 2), (18, -5, 2.8)]:
            horn(watch, start+step, pitch, beats, .51, .082)
    if bar % 4 == 0:
        t = time(6.7)
        bell = sum(tone(t*146.832*r)*np.exp(-t*r*.5)/r for r in [1, 1.49, 2.01, 2.78, 4.16])
        add(watch, start, .13*bell*(1-np.exp(-140*t)), -.47)

    # Three, three, two. The drum answers with a shorter roll before the break.
    for step in ([0, 6, 12] if bar % 8 != 7 else [0, 6, 9, 10, 11, 12]):
        t = time(.84)
        phase = 53*t + 2.8*(1-np.exp(-31*t))
        drum = tone(phase) + .39*tone(phase*1.59) + .23*tone(phase*2.17)
        hit = drum*np.exp(-6*t) + 1.35*noise(t, 420, 3800)*np.exp(-32*t)
        add(siege, start+step, (.34 if step % 3 == 0 else .16)*hit, .16)
    for step in [0, 3, 6, 8, 10, 12, 14]:
        if bar % 8 == 7 and step >= 12:
            continue
        t = time(.32)
        p = t*f*(1.5 if step in (3, 10) else 1)
        bow = np.tanh(1.8*tone(p) + .73*tone(2*p) + .48*tone(3*p))
        add(siege, start+step, .23*bow*np.sin(np.pi*t/.32)**.65, -.21)
    for step in [4, 12]:
        t = time(.4)
        chain = .5*tone(293*t) + .34*tone(711*t) + noise(t, 950, 5800)
        add(siege, start+step, .16*chain*np.exp(-13*t), .6 if step == 4 else -.6)
    if bar % 4 in (1, 2):
        horn(siege, start, root-5, 1.25, .36, .12)
        horn(siege, start+8, root, 1.85, -.36, .105)

for layer, bus in [('ambient', watch), ('combat', siege)]:
    for delay, gain in [(.047, .19), (.086, .15), (.159, .12), (.45, .16), (.9, .095)]:
        bus += np.roll(bus[:, ::-1], round(SR*delay), axis=0)*gain
    pcm = .9*np.tanh(bus*(2.05 if layer == 'ambient' else 1.65))
    dest = Path(__file__).resolve().parents[1]/'audio'/f'breach_{layer}.ogg'
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR),
                    '-ac', '2', '-i', '-', '-ar', '48000', '-c:a', 'libvorbis',
                    '-q:a', '6', str(dest)], input=pcm.astype('<f4').tobytes(), check=True)
