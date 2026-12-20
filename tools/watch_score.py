"""Nine Windows. Four 24-second patrols in 6/8, two synchronised layers."""
from pathlib import Path
import subprocess
import numpy as np

rate = 32000
length = 96 * rate
rng = np.random.default_rng(451)
windows, boots = [np.zeros((length, 2)) for _ in range(2)]


def play(bus, at, key, seconds, level, pan, kind):
    t = np.arange(round(seconds * rate)) / rate
    pitch = 440 * 2 ** ((key - 69) / 12)
    p = 2 * np.pi * pitch * t
    noise = rng.normal(size=t.size)
    attack, decay = .008, 2.5
    if kind == 'viol':
        attack, decay = .35, .38
        p += .24 * np.sin(30 * t) + .09 * np.sin(7.5 * t)
        sound = sum(np.sin(p * h) / h**1.38 for h in range(1, 10))
        sound += .45 * np.sin(p * 1.006)
    elif kind == 'chime':
        attack, decay = .003, 1.12
        sound = sum(np.sin(p * h) * np.exp(-t * h * .42) / h for h in (1, 2.01, 2.71, 4.16))
    elif kind == 'boot':
        attack, decay = .002, 8
        sound = np.sin(p + 12 * (1 - np.exp(-t * 34))) + .3 * noise * np.exp(-t * 35)
    elif kind == 'brush':
        attack, decay = .004, 18
        sound = np.convolve(noise, [.45, .35, .2], mode='same')
    else:
        attack, decay = .004, 3.8
        sound = np.sin(p) + .56 * np.sin(p * 2.003) + .3 * np.sin(p * 3.015)
    note = level * (1 - np.exp(-t / attack)) * np.exp(-decay * t) * sound
    note *= np.clip((seconds - t) * 8, 0, 1)
    indices = (round(rate * at) + np.arange(len(note))) % length
    bus[indices] += note[:, None] * np.sqrt([1 - pan, 1 + pan])


# A toll on a shutter, an answer from the next street, then a missed reply.
for turn, root in enumerate([38, 34, 31, 33]):
    start = 24 * turn
    for bar, shift in enumerate([0, 7, 0, 3, 0, 7, 5, 7]):
        base = start + bar * 3
        play(windows, base, root, 5.6, .137, -.25, 'viol')
        play(windows, base+.17, root+19, 4.9, .065, .38, 'viol')
        for i, interval in enumerate([12, 19, 22 if turn == 3 else 20, 19, 15, 14]):
            if (bar + i) % 3 == 1:
                play(windows, base+i*.5, root+interval, 1.6, .126, .48, 'pluck')
        if bar in (0, 2, 5, 7):
            play(windows, base, root+24+shift, 4, .126, -.56, 'chime')
            play(windows, base+.75, root+26+shift, 3, .076, .65, 'chime')
        for offset in [0, .75, 1.5, 2, 2.75]:
            play(boots, base+offset, root+shift, .82, .23, -.12, 'pluck')
        for i in range(6):
            play(boots, base+i*.5, 32+i%2, .42, .21 if i%3==0 else .082, .25*(-1)**i, 'boot')
            play(boots, base+i*.5+.25, 0, .18, .075, .45, 'brush')
        if bar >= 6:
            play(boots, base, root+25, 3.6, .087, .1, 'viol')
            for i in range(8):
                play(boots, base+2+i*.125, 0, .24, .052+.016*i, -.46, 'brush')

for name, bus in [('ambient', windows), ('combat', boots)]:
    dry = bus.copy()
    for delay in rng.uniform(.04, 1.9, 20):
        bus += .136 * np.exp(-delay * 1.35) * np.roll(dry[:, ::-1], round(delay*rate), axis=0)
    dest = Path(__file__).resolve().parents[1] / 'audio' / f'watch_{name}.ogg'
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(rate),'-ac','2','-i','-',
                    '-ar','48000','-c:a','libvorbis','-q:a','6',str(dest)],
                   input=(.86*np.tanh(1.85*bus)).astype('<f4').tobytes(), check=True)
