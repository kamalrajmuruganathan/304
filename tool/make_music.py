#!/usr/bin/env python3
"""Musique d'ambiance originale de 304 (boucle de 32 s, sans droits d'auteur).

Bourdon façon tanpura (tonique et quinte, partiels qui « respirent ») et
notes pincées (synthèse Karplus-Strong, timbre proche de la vînâ) sur la
gamme du raga Mohanam (pentatonique : sa ri ga pa dha). Tout est calculé pour
boucler sans couture : les fréquences du bourdon font un nombre entier de
périodes en 32 s, et la queue des notes est repliée sur le début.
Lancer : python3 tool/make_music.py   (demande numpy et ffmpeg)
Sortie : assets/music/ambiance.mp3
"""
import os, subprocess, tempfile, wave
import numpy as np

SR = 22050
LOOP = 32.0
N = int(SR * LOOP)
rng = np.random.default_rng(304)  # toujours la même musique
t = np.arange(N) / SR


def per(f):  # fréquence ajustée : nombre entier de périodes sur la boucle
    return round(f * LOOP) / LOOP


sa = 130.81  # do2 (tonique, « sa »)
out = np.zeros(N)

# --- bourdon (tanpura) : sa, pa (quinte), sa aigu, partiels qui ondulent
for f, a in [(sa, 0.16), (sa * 1.5, 0.10), (sa * 2, 0.08), (sa * 3, 0.03)]:
    for h, ah in [(1, 1.0), (2, 0.35), (3, 0.15), (4, 0.07)]:
        ff = per(f * h)
        lfo = 0.6 + 0.4 * np.sin(2 * np.pi * per(1 / 8 * h) * t + rng.uniform(0, 6.28))
        out += a * ah * lfo * np.sin(2 * np.pi * ff * t + rng.uniform(0, 6.28))

# --- notes pincées (Karplus-Strong) sur le raga Mohanam
ratios = [1, 9 / 8, 5 / 4, 3 / 2, 5 / 3, 2, 9 / 4, 5 / 2]  # sa ri ga pa dha sa' ri' ga'


def pluck(freq, dur, amp):
    n = int(SR * dur)
    p = int(SR / freq)
    buf = rng.uniform(-1, 1, p)
    y = np.empty(n)
    for i in range(n):
        y[i] = buf[i % p]
        buf[i % p] = 0.996 * 0.5 * (buf[i % p] + buf[(i + 1) % p])
    env = np.minimum(1, np.arange(n) / (0.004 * SR))
    return amp * y * env


melody = np.zeros(N + int(SR * 4))
pos, idx = 0.5, 2
while pos < LOOP - 0.3:
    idx = int(np.clip(idx + rng.choice([-2, -1, -1, 0, 1, 1, 2]), 0, len(ratios) - 1))
    f = sa * 2 * ratios[idx]
    s = pluck(f, 3.5, 0.30 if rng.random() < 0.8 else 0.18)
    i = int(pos * SR)
    melody[i:i + len(s)] += s
    pos += rng.choice([0.75, 1.0, 1.0, 1.5, 2.0])
# queue repliée sur le début : la boucle s'enchaîne sans couture
tail = melody[N:]
melody = melody[:N]
melody[:len(tail)] += tail
out += melody

# --- douceur : léger écho, normalisation
d = int(0.31 * SR)
echo = np.roll(out, d) * 0.25
out = out + echo
out = 0.6 * out / np.max(np.abs(out))

os.makedirs('assets/music', exist_ok=True)
with tempfile.TemporaryDirectory() as tmp:
    w = os.path.join(tmp, 'a.wav')
    with wave.open(w, 'wb') as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(SR)
        f.writeframes((out * 32767).astype('<i2').tobytes())
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', w, '-ac', '1',
                    '-b:a', '64k', 'assets/music/ambiance.mp3'], check=True)
print('assets/music/ambiance.mp3', os.path.getsize('assets/music/ambiance.mp3'), 'octets')
