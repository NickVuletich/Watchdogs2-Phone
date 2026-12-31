#!/usr/bin/env python3
"""Composes the alarm tones of Clock. Every note is made here.

    python3 tools/make_tones.py <work folder>

Writes assets/tones/<id>.caf: loops of 16 to 24 seconds, short enough for an
alert of the system (30 seconds). Needs numpy and macOS afconvert.
"""
import os, subprocess, sys, wave
import numpy as np

SR = 32000
hz = lambda m: 440 * 2 ** ((m - 69) / 12)


class Tape:
    def __init__(s, seconds):
        s.n = int(seconds * SR); s.x = np.zeros(s.n)

    def put(s, at, y, g=1.0):
        """Wraps round, so the end runs into the beginning."""
        i = int(at * SR)
        for k in range(0, len(y), s.n):
            part = y[k:k + s.n]; idx = (i + np.arange(len(part))) % s.n
            np.add.at(s.x, idx, part * g)


def tone(f, dur, parts, decay, attack=.004):
    t = np.arange(int(dur * SR)) / SR
    y = sum(a * np.sin(2 * np.pi * f * k * t) * np.exp(-t * decay * (1 + .5 * (k - 1))) for k, a in parts)
    end = np.minimum(1, (dur - t) / .02)
    return y * np.minimum(1, t / attack) * end


wood = lambda m, d=.7: tone(hz(m), d, ((1, 1), (4, .32), (9.2, .1)), 7)
bell = lambda m, d=3.2: tone(hz(m), d, ((1, 1), (2.01, .5), (2.76, .35), (5.4, .2)), 1.6)
glass = lambda m, d=2.2: tone(hz(m), d, ((1, 1), (3.0, .22), (6.1, .08)), 2.4, .01)


def swell(m, dur):
    t = np.arange(int(dur * SR)) / SR; e = np.sin(np.pi * t / dur) ** 1.6
    return e * sum(np.sin(2 * np.pi * hz(m) * d * t + p) for d, p in ((1, 0), (1.004, 1), (.996, 2), (2.001, .5))) / 4


def first_light():
    s = Tape(24)
    for b, chord in enumerate(((60, 67, 71, 76), (57, 64, 69, 72), (53, 60, 69, 76), (55, 62, 67, 74))):
        for m in chord: s.put(b * 6, swell(m - 12, 7.5), .3)
        for k, m in enumerate((chord[1] + 12, chord[3], chord[2] + 12, chord[3] + 12)): s.put(b * 6 + k * 1.5, glass(m), .26)
    return s


def copper():
    s = Tape(16)
    for bar in range(4):
        for k, m in enumerate((72, 79, 76, 84, 79, 76)):
            s.put(bar * 4 + k * .5, bell(m + (0, 0, -3, -5)[bar]), .3)
    return s


def night_bus():
    s = Tape(16)
    for bar in range(8):
        root = (57, 57, 60, 55)[bar % 4]
        for k, o in enumerate((0, 7, 12, 15, 12, 7, 19, 12)): s.put(bar * 2 + k * .25, wood(root + o + 12), .42)
        s.put(bar * 2, tone(hz(root - 12), 1.6, ((1, 1), (2, .3)), 1.8, .02), .5)
    return s


def kettle():
    s = Tape(16)
    for bar in range(4):
        t = np.arange(int(2.4 * SR)) / SR; f = 620 + 900 * (1 - np.exp(-t * 1.4)) + 14 * np.sin(2 * np.pi * 6 * t)
        s.put(bar * 4, np.sin(2 * np.pi * np.cumsum(f) / SR) * np.minimum(1, t / 1.2) * np.minimum(1, (2.4 - t) / .1), .3)
        for k in range(4): s.put(bar * 4 + 2.6 + k * .28, wood(84 + 2 * k, .4), .4)
    return s


def pager():
    s = Tape(16)
    for r in range(8):
        for k, m in enumerate((88, 88, 91, 88)):
            t = np.arange(int(.09 * SR)) / SR
            s.put(r * 2 + k * .13, np.sign(np.sin(2 * np.pi * hz(m) * t)) * .22 * np.minimum(1, (.09 - t) / .004))
    return s


def harbour():
    s = Tape(20)
    for bar in range(4):
        for m in (41, 48): s.put(bar * 5, swell(m, 3.4), .75)
        for k, m in enumerate((77, 72, 81, 79)): s.put(bar * 5 + 2.2 + k * .6, bell(m), .2)
    return s


work, out = sys.argv[1], os.path.join(os.path.dirname(__file__), "..", "assets", "tones")
os.makedirs(work, exist_ok=True); os.makedirs(out, exist_ok=True)
for f in (first_light, copper, night_bus, kettle, pager, harbour):
    x = f().x; x = np.tanh(x / np.abs(x).max() * 1.25) * .8
    p = os.path.join(work, f.__name__ + ".wav")
    with wave.open(p, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype("<i2").tobytes())
    subprocess.run(["afconvert", "-f", "caff", "-d", "ima4", p, os.path.join(out, f.__name__ + ".caf")], check=True)
