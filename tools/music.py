#!/usr/bin/env python3
"""Writes and plays the music: one original piece for every style, as game/music/<style>.ogg.
Needs numpy and ffmpeg. Run it after changing a piece:  python3 tools/music.py [style ...]

A tune is written bar by bar: note, colon, length in half beats. "-" is a rest.
Chords are one per bar, two with a slash between them."""
import os, subprocess, sys
import numpy as np

RATE = 44100
NAMES = {"C": 0, "C#": 1, "Db": 1, "D": 2, "Eb": 3, "D#": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9, "Bb": 10, "A#": 10, "B": 11}
KINDS = {"": [0, 4, 7], "m": [0, 3, 7], "7": [0, 4, 7, 10], "M7": [0, 4, 7, 11], "m7": [0, 3, 7, 10], "sus": [0, 5, 7], "9": [0, 4, 10, 14], "m9": [0, 3, 10, 14], "M9": [0, 4, 11, 14]}
rng = np.random.default_rng(7)


def midi(n):
    return 12 * (int(n[-1]) + 1) + NAMES[n[:-1]]


def chord(c):
    r = 2 if len(c) > 1 and c[1] in "#b" else 1
    return NAMES[c[:r]], KINDS[c[r:]]


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def env(n, a, d, s, r, held):
    """Attack, decay to s, and release after `held` seconds."""
    t = np.arange(n) / RATE
    e = np.minimum(t / max(a, 1e-4), 1) * (s + (1 - s) * np.exp(-np.maximum(t - a, 0) / d))
    return e * np.where(t > held, np.exp(-(t - held) / max(r, 1e-3)), 1)


def wave(f, n, partials, vib=0.0, rate=5.2):
    t = np.arange(n) / RATE
    ph = 2 * np.pi * f * t
    if vib:
        ph = ph + vib * f / rate * np.sin(2 * np.pi * rate * t) * np.minimum(t / 0.35, 1) * 0.01
    out = np.zeros(n)
    for k, a in partials:
        if f * k < 15000:
            out += a * np.sin(ph * k)
    return out


SAW = [(k, 1 / k) for k in range(1, 14)]
SOFT = [(k, 1 / k ** 1.7) for k in range(1, 9)]
SQUARE = [(k, 1 / k) for k in range(1, 16, 2)]
THIN = [(k, np.sin(np.pi * k * 0.25) / k) for k in range(1, 16)]


def tone(kind, m, secs, vol=1.0):
    f = hz(m)
    long = {"bell": 1.6, "pluck": 1.0, "harp": 1.8, "piano": 1.6, "epiano": 1.4, "pad": 0.9, "strings": 0.7, "bass": 0.15, "slap": 0.12, "flute": 0.25, "reed": 0.25, "lead": 0.3, "chip": 0.06, "chip2": 0.06, "chipbass": 0.05, "warm": 0.3}[kind]
    n = int((secs + long) * RATE)
    if kind == "bell":
        s = wave(f, n, [(1, 1), (3.01, 0.3), (6.2, 0.1)]) * env(n, 0.002, 0.45, 0.0, 0.5, secs + 1)
    elif kind in ("pluck", "harp"):
        d = 0.32 if kind == "pluck" else 0.7
        t = np.arange(n) / RATE
        s = sum(a * np.sin(2 * np.pi * f * k * t) * np.exp(-t * (1 + 0.55 * k) / d) for k, a in [(1, 1), (2, 0.55), (3, 0.3), (4, 0.18), (5, 0.1), (6, 0.06)] if f * k < 15000) * np.minimum(t / 0.003, 1)
    elif kind == "piano":
        t = np.arange(n) / RATE
        s = sum(a * np.sin(2 * np.pi * f * k * (1 + 0.0004 * k * k) * t) * np.exp(-t * (0.9 + 0.5 * k)) for k, a in [(1, 1), (2, 0.5), (3, 0.28), (4, 0.16), (5, 0.1), (6, 0.05)] if f * k < 15000) * env(n, 0.003, 9, 1, 0.16, secs)
    elif kind == "epiano":
        t = np.arange(n) / RATE
        s = np.sin(2 * np.pi * f * t + 1.1 * np.exp(-t * 3.5) * np.sin(2 * np.pi * f * t) + 0.25 * np.exp(-t * 14) * np.sin(2 * np.pi * f * 7 * t)) * env(n, 0.003, 1.0, 0.15, 0.2, secs)
    elif kind == "pad":
        s = (wave(f * 1.003, n, SOFT) + wave(f * 0.997, n, SOFT)) * 0.5 * env(n, 0.35, 1, 1, 0.3, secs)
    elif kind == "strings":
        s = (wave(f * 1.002, n, [(k, 1 / k ** 1.25) for k in range(1, 12)], 0.5) + wave(f * 0.998, n, SOFT, 0.5, 4.7)) * 0.45 * env(n, 0.16, 1, 1, 0.22, secs)
    elif kind in ("bass", "slap"):
        s = wave(f, n, [(1, 1), (2, 0.45), (3, 0.2 if kind == "bass" else 0.4), (4, 0.06 if kind == "bass" else 0.25)]) * env(n, 0.005, 0.35, 0.45, 0.05, secs * 0.9)
    elif kind == "flute":
        s = (wave(f, n, [(1, 1), (2, 0.22), (3, 0.08)], 0.6) + 0.012 * rng.standard_normal(n)) * env(n, 0.05, 0.6, 0.8, 0.07, secs * 0.95)
    elif kind == "reed":
        s = wave(f, n, [(1, 0.7), (2, 0.55), (3, 0.5), (4, 0.25), (5, 0.16), (6, 0.08)], 0.6) * 0.8 * env(n, 0.05, 0.6, 0.8, 0.07, secs * 0.95)
    elif kind in ("lead", "warm"):
        s = (wave(f * 1.004, n, SAW if kind == "lead" else SOFT, 0.6) + wave(f * 0.996, n, SAW if kind == "lead" else SOFT, 0.6)) * (0.34 if kind == "lead" else 0.5) * env(n, 0.012, 0.5, 0.65, 0.09, secs * 0.92)
    else:
        s = wave(f, n, THIN if kind == "chip2" else SQUARE if kind == "chip" else [(1, 1), (3, 0.11), (5, 0.04)], 0.5 if kind != "chipbass" else 0) * (0.5 if kind != "chipbass" else 0.95) * env(n, 0.003, 0.25, 0.6, 0.02, secs * 0.88)
    return s * vol


def drum(kind):
    n = int(RATE * {"kick": 0.3, "snare": 0.22, "hat": 0.06, "open": 0.2, "clap": 0.2, "shake": 0.08, "tom": 0.35}[kind])
    t = np.arange(n) / RATE
    noise = rng.standard_normal(n)
    high = np.diff(noise, prepend=0)
    return {"kick": lambda: np.sin(2 * np.pi * (48 * t + 5.5 * (1 - np.exp(-t * 32)))) * np.exp(-t * 13),
            "snare": lambda: 0.4 * noise * np.exp(-t * 24) + 0.5 * np.sin(2 * np.pi * 190 * t) * np.exp(-t * 30),
            "hat": lambda: 0.3 * high * np.exp(-t * 90), "open": lambda: 0.25 * high * np.exp(-t * 20),
            "clap": lambda: 0.45 * high * np.exp(-t * 26) * (1 + 0.6 * np.sin(2 * np.pi * 90 * t)),
            "shake": lambda: 0.16 * high * np.sin(np.pi * np.minimum(t / 0.08, 1)),
            "tom": lambda: 0.7 * np.sin(2 * np.pi * (80 * t + 3 * (1 - np.exp(-t * 20)))) * np.exp(-t * 9)}[kind]()


class Song:
    def __init__(self, bpm, beats, bars):
        self.half = 30.0 / bpm               # seconds in half a beat
        self.bar = beats * 2
        self.n = int(round(self.half * self.bar * bars * RATE))
        self.dry = np.zeros((self.n, 2))
        self.wet = np.zeros((self.n, 2))

    def add(self, s, at, vol, pan=0.0, room=0.25):
        """What rings on past the end lands at the beginning, so the piece loops without a seam."""
        i = (int(at * self.half * RATE) + np.arange(len(s))) % self.n
        side = s[:, None] * np.array([np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)]) * vol
        np.add.at(self.dry, i, side)
        np.add.at(self.wet, i, side * room)

    def tune(self, bars, first, kind, vol, pan=0.0, room=0.3, up=0, echo=0.0):
        for b, line in enumerate(bars):
            at = 0.0
            for w in line.split():
                n, d = w.split(":")
                d = float(d)
                if n != "-":
                    s = tone(kind, midi(n) + up, d * self.half)
                    self.add(s, (first + b) * self.bar + at, vol, pan, room)
                    if echo:
                        self.add(s, (first + b) * self.bar + at + 1.5, vol * echo, -pan - 0.4, room)
                at += d
            assert abs(at - self.bar) < 1e-6, "bar %d has %s half beats: %s" % (b + 1, at, line)

    def chords(self, chords, first, how):
        """how(song, start, length, root, notes) plays one chord."""
        for b, c in enumerate(chords):
            parts = c.split("/")
            for k, p in enumerate(parts):
                root, kind = chord(p)
                how(self, (first + b) * self.bar + k * self.bar / len(parts), self.bar / len(parts), root, kind)

    def beat(self, pattern, first, bars, vol, skip=()):
        """pattern: {drum: "x..x"} with sixteen (or twelve) signs to a bar."""
        kit = {k: drum(k) for k in pattern}
        for b in range(bars):
            if b in skip:
                continue
            for k, line in pattern.items():
                for i, ch in enumerate(line):
                    if ch != ".":
                        self.add(kit[k], (first + b) * self.bar + i * self.bar / len(line), vol * (1.0 if ch == "x" else 0.5), {"hat": 0.3, "shake": -0.35, "open": 0.3}.get(k, 0), 0.08)

    def save(self, path, loud=0.11):
        # A small room, folded round like everything else
        out = self.dry.copy()
        n = int(RATE * 1.3)
        for ch in range(2):
            ir = rng.standard_normal(n) * np.exp(-np.arange(n) / RATE * 4.2)
            ir = np.convolve(ir, np.ones(6) / 6, "same")
            ir /= np.sqrt((ir ** 2).sum())
            full = np.zeros(self.n)
            full[:n] = ir
            out[:, ch] += np.fft.irfft(np.fft.rfft(self.wet[:, ch]) * np.fft.rfft(full), self.n)
        out *= loud / np.sqrt((out ** 2).mean())
        out = np.tanh(out * 1.05) / 1.05
        raw = (np.clip(out, -1, 1) * 32000).astype("<i2").tobytes()
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(RATE), "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "2", "-map_metadata", "-1", path], input=raw, check=True)
        print("%s: %.0f s, %d KB, loudest %.2f" % (os.path.basename(path), self.n / RATE, os.path.getsize(path) // 1024, np.abs(out).max()))


def near(notes, root, low):
    """A chord's notes, folded into the octave above `low`."""
    return sorted((root + k - low) % 12 + low for k in notes)


def arp(kind, vol, low, order, step=1.0, pan=-0.25, room=0.3, length=1.0):
    def play(s, at, long, root, notes):
        ns = near(notes, root, low)
        ns = ns + [n + 12 for n in ns]
        for i in range(int(long / step)):
            s.add(tone(kind, ns[order[i % len(order)] % len(ns)], step * s.half * length), at + i * step, vol, pan, room)
    return play


def held(kind, vol, low, pan=0.0, room=0.4, hits=None, length=None):
    def play(s, at, long, root, notes):
        for h in hits or [0]:
            if h < long:
                for i, n in enumerate(near(notes, root, low)):
                    s.add(tone(kind, n, (length or long - h) * s.half), at + h, vol, pan + (i - 1) * 0.15, room)
    return play


def bass(kind, vol, low, hits):
    """hits: (when, interval above the root, length)"""
    def play(s, at, long, root, notes):
        r = (root - low) % 12 + low
        for h, up, d in hits:
            if h < long:
                s.add(tone(kind, r + up, d * s.half), at + h, vol, 0, 0.05)
    return play


def story():
    """A music box waltz."""
    a = ["A5:2 C6:2 F5:2", "G5:4 E5:2", "F5:2 A5:2 D5:2", "C5:6", "D5:2 F5:2 Bb5:2", "A5:3 G5:1 F5:2", "G5:2 A5:1 G5:1 E5:2", "G5:4 -:2",
         "A5:2 C6:2 F5:2", "G5:4 E5:2", "F5:2 A5:2 D6:2", "C6:6", "Bb5:2 A5:2 G5:2", "A5:2 F5:2 D5:2", "G5:3 E5:1 C5:2", "F5:4 -:2"]
    ca = ["F", "C", "Dm", "F", "Bb", "F", "C7", "C", "F", "C", "Dm", "F", "Gm", "Dm", "C7", "F"]
    b = ["D6:4 C6:2", "Bb5:4 F5:2", "C6:4 Bb5:2", "A5:6", "Bb5:4 A5:2", "G5:2 D5:2 G5:2", "A5:2 G5:2 E5:2", "C5:6",
         "D6:4 C6:2", "Bb5:4 D6:2", "C6:2 A5:2 F5:2", "D5:6", "G5:2 Bb5:2 D6:2", "C6:4 A5:2", "G5:3 A5:1 E5:2", "F5:6"]
    cb = ["Bb", "Bb", "F", "F", "Gm", "Gm", "C7", "C", "Bb", "Bb", "F", "Dm", "Gm", "F", "C7", "F"]
    s = Song(112, 3, 48)
    um = bass("pluck", 0.5, 41, [(0, 0, 2)])
    pa = held("pluck", 0.17, 57, -0.25, 0.3, [2, 4], 1)
    for at, tune, ch in [(0, a, ca), (16, b, cb), (32, a, ca)]:
        s.chords(ch, at, um)
        s.chords(ch, at, pa)
    s.chords(cb, 16, held("strings", 0.07, 53, 0, 0.5))
    s.chords(ca, 32, held("strings", 0.06, 53, 0, 0.5))
    s.tune(a, 0, "bell", 0.34, 0.15, 0.45)
    s.tune(b, 16, "flute", 0.3, 0.1, 0.4, -12 + 12)
    s.tune(a, 32, "bell", 0.28, 0.2, 0.45)
    s.tune(a, 32, "flute", 0.2, -0.15, 0.4, -12)
    return s


def retro():
    """Driving home along the bay, 1993."""
    a = ["-:1 E5:1 G5:1 B5:2 A5:1 G5:2", "F#5:3 D5:1 A5:4", "G5:1 F#5:1 D5:2 F#5:1 B4:3", "E5:3 G5:1 B4:4",
         "-:1 E5:1 G5:1 B5:2 C6:1 B5:2", "A5:3 B5:1 F#5:2 A5:2", "G5:2 B5:2 D6:2 B5:2", "D6:4 B5:2 -:2"]
    ca = ["CM9", "D9", "Bm7", "Em9", "CM9", "D9", "GM7", "G7"]
    b = ["E6:3 D6:1 B5:2 G5:2", "C6:3 B5:1 A5:2 F#5:2", "D6:3 B5:1 F#5:2 D5:2", "E5:2 G5:2 B5:4",
         "E5:1 G5:1 C6:2 B5:1 G5:1 E5:2", "F#5:1 A5:1 D6:2 C6:1 A5:1 F#5:2", "B5:2 A5:1 G5:3 D5:2", "G5:6 -:2"]
    cb = ["CM7", "D9", "Bm7", "Em7", "CM9", "D9", "GM9", "GM7"]
    s = Song(106, 4, 32)
    low = bass("slap", 0.5, 31, [(0, 0, 1.4), (1.5, 12, 0.4), (2.5, 0, 0.9), (4, 7, 0.9), (5, 12, 0.5), (6.5, 0, 0.5), (7, 12, 0.5)])
    keys = held("epiano", 0.13, 57, -0.25, 0.3, [0, 3, 6.5], 1.3)
    for at, ch in [(0, ca), (8, cb), (16, ca), (24, cb)]:
        s.chords(ch, at, low)
        s.chords(ch, at, keys)
        s.chords(ch, at, held("pad", 0.035, 62, 0.3, 0.5))
    s.beat({"kick": "x.....x.x..x....", "snare": "....x.......x..o", "hat": "x.xox.xox.xox.xo"}, 0, 32, 0.5)
    s.tune(a, 0, "warm", 0.27, 0.1, 0.3, 0, 0.25)
    s.tune(b, 8, "lead", 0.2, 0.1, 0.3, 0, 0.25)
    s.tune(a, 16, "epiano", 0.34, 0.15, 0.3, 0, 0.3)
    s.tune(b, 24, "lead", 0.2, 0.1, 0.3, 0, 0.25)
    s.tune(b, 24, "warm", 0.12, -0.2, 0.3, -12)
    return s


def modern():
    """A bright morning in a big city."""
    a = ["B5:2 A5:1 B5:1 D6:2 F#5:2", "E5:2 A5:2 C#6:2 B5:2", "A5:2 F#5:1 A5:1 C#6:2 F#5:2", "F#5:2 D5:2 B5:4",
         "B5:2 A5:1 B5:1 D6:2 G5:2", "A5:2 E5:2 A5:1 B5:1 C#6:2", "D6:3 C#6:1 A5:2 F#5:2", "A5:6 -:2"]
    ca = ["G", "A", "F#m7", "Bm", "G", "A", "D", "D"]
    b = ["D6:2 E6:2 F#6:2 D6:2", "E6:3 D6:1 C#6:2 A5:2", "D6:2 B5:2 F#5:2 B5:2", "A5:3 C#6:1 F#5:4",
         "B5:2 D6:2 G6:2 F#6:2", "E6:3 F#6:1 E6:2 C#6:2", "D6:8", "-:4 A5:2 B5:2"]
    cb = ["G", "A", "Bm7", "F#m", "G", "A", "D", "Asus/A"]
    s = Song(126, 4, 32)
    for at, ch in [(0, ca), (8, cb), (16, ca), (24, cb)]:
        s.chords(ch, at, bass("bass", 0.42, 31, [(0, 0, 1.5), (2, 0, 0.8), (3, 12, 0.8), (4, 0, 1.5), (6, 7, 0.8), (7, 12, 0.8)]))
        s.chords(ch, at, arp("pluck", 0.15, 62, [0, 2, 1, 3, 2, 4, 3, 5], 0.5, -0.35, 0.35))
        s.chords(ch, at, held("piano", 0.15, 57, 0.15, 0.3, [0, 3, 6], 1.6))
        s.chords(ch, at, held("pad", 0.035, 55, 0, 0.5))
    beat = {"kick": "x...x...x...x...", "clap": "....x.......x...", "hat": "..x...x...x...x.", "shake": "o.oxo.oxo.oxo.ox"}
    s.beat({"shake": "o.oxo.oxo.oxo.ox", "kick": "x.......x......."}, 0, 8, 0.4)
    s.beat(beat, 8, 24, 0.42, (7,))
    s.tune(a, 0, "piano", 0.42, 0.1, 0.35)
    s.tune(b, 8, "lead", 0.19, 0.1, 0.35, 0, 0.25)
    s.tune(a, 16, "piano", 0.36, 0.1, 0.35, 0, 0.2)
    s.tune(a, 16, "warm", 0.12, -0.2, 0.3, -12)
    s.tune(b, 24, "lead", 0.19, 0.1, 0.35, 0, 0.25)
    s.tune(b, 24, "piano", 0.2, -0.15, 0.35)
    return s


def pixel():
    """Morning outside the town gate, with a lute and a whistle."""
    a = ["A4:2 C5:1 D5:1 E5:3 D5:1", "C5:2 D5:1 C5:1 G4:4", "A4:2 C5:1 D5:1 E5:2 G5:2", "F#5:3 E5:1 D5:4",
         "E5:2 G5:1 E5:1 A5:3 G5:1", "E5:2 D5:1 C5:1 D5:2 G4:2", "C5:2 D5:1 E5:1 D5:2 B4:2", "A4:6 -:2"]
    ca = ["Am", "C/G", "Am", "D", "Am", "C/G", "F/G", "Am"]
    b = ["C6:3 B5:1 A5:2 G5:2", "A5:2 F5:2 C5:2 F5:2", "G5:2 E5:1 G5:1 C6:2 E5:2", "D5:3 E5:1 G5:4",
         "C6:3 B5:1 A5:2 E5:2", "F5:2 A5:1 G5:1 F5:2 C5:2", "D5:1 E5:1 F5:2 E5:2 D5:2", "E5:6 -:2"]
    cb = ["Am", "F", "C", "G", "Am", "F", "Dm/G", "Am/E"]
    s = Song(104, 4, 32)
    for at, ch in [(0, ca), (8, cb), (16, ca), (24, cb)]:
        s.chords(ch, at, arp("pluck", 0.3, 52, [0, 2, 1, 2, 3, 2, 1, 2], 1, -0.3, 0.3))
        s.chords(ch, at, bass("bass", 0.3, 33, [(0, 0, 2.6), (3, 0, 0.8), (4, 7, 2), (6, 0, 1.6)]))
    s.chords(cb, 8, held("strings", 0.055, 55, 0, 0.5))
    s.chords(ca + cb, 16, held("strings", 0.055, 55, 0, 0.5))
    s.beat({"shake": "x.ox..oxx.ox..ox", "tom": "x.....o...x....."}, 8, 24, 0.4)
    s.tune(a, 0, "flute", 0.3, 0.15, 0.45, 12)
    s.tune(b, 8, "flute", 0.27, 0.15, 0.45)
    s.tune(a, 16, "reed", 0.2, 0.15, 0.4)
    s.tune(b, 24, "flute", 0.27, 0.15, 0.45)
    s.tune(b, 24, "harp", 0.16, -0.2, 0.4, -12)
    return s


def sprite():
    """A hero leaves home. Three voices and a drum, as cartridges had it."""
    a = ["C5:1 E5:1 G5:2 G5:1 A5:1 G5:2", "F5:1 E5:1 D5:2 D5:1 E5:1 F5:2", "E5:1 G5:1 C6:2 B5:1 A5:1 G5:2", "A5:2 F5:2 D5:4",
         "C5:1 E5:1 G5:2 G5:1 A5:1 C6:2", "Bb5:1 A5:1 F5:2 D5:2 F5:2", "G5:2 E5:1 F5:1 G5:2 B5:2", "C6:6 -:2"]
    ca = ["C", "G7", "C", "F/G", "C", "Bb", "C/G", "C"]
    b = ["Eb6:3 D6:1 C6:2 Ab5:2", "D6:3 C6:1 Bb5:2 F5:2", "G5:1 C6:1 E6:2 D6:1 C6:1 G5:2", "A5:3 B5:1 C6:4",
         "C6:2 Ab5:1 C6:1 Eb6:2 C6:2", "D6:2 Bb5:1 D6:1 F6:2 D6:2", "E6:2 D6:1 C6:1 D6:2 B5:2", "G5:4 G5:1 A5:1 B5:2"]
    cb = ["Ab", "Bb", "C", "F", "Ab", "Bb", "C/G", "G7"]
    s = Song(132, 4, 32)
    for at, ch in [(0, ca), (8, cb), (16, ca), (24, cb)]:
        s.chords(ch, at, bass("chipbass", 0.46, 36, [(0, 0, 0.9), (1, 0, 0.5), (2, 7, 0.9), (3, 12, 0.5), (4, 0, 0.9), (5, 0, 0.5), (6, 7, 0.9), (7, 12, 0.5)]))
        s.chords(ch, at, arp("chip2", 0.11, 60, [0, 1, 2, 3], 0.5, -0.35, 0.12, 0.8))
    s.beat({"kick": "x.....x.x.......", "snare": "....x.......x.o.", "hat": "x.o.x.o.x.o.x.o."}, 0, 32, 0.4)
    s.tune(a, 0, "chip", 0.24, 0.1, 0.12, 0, 0.3)
    s.tune(b, 8, "chip", 0.22, 0.1, 0.12, 0, 0.3)
    s.tune(a, 16, "chip", 0.24, 0.1, 0.12, 0, 0.3)
    s.tune(a, 16, "chip2", 0.13, -0.25, 0.12, -12)
    s.tune(b, 24, "chip", 0.22, 0.1, 0.12, 0, 0.3)
    s.tune(b, 24, "chip2", 0.13, -0.25, 0.12, -12)
    return s


def hd2d():
    """Lantern light on an old road, for harp and a small orchestra."""
    a = ["A4:2 D5:2 F5:3 E5:1", "D5:2 C5:1 D5:1 A4:4", "Bb4:2 D5:2 G5:3 F5:1", "E5:2 C5:1 D5:1 E5:4",
         "F5:2 A5:2 D6:3 C6:1", "Bb5:2 A5:1 G5:1 F5:2 D5:2", "E5:2 G5:1 F5:1 E5:2 C#5:2", "D5:6 -:2"]
    ca = ["Dm", "F", "Gm", "C", "Dm", "Bb", "A7", "Dm"]
    b = ["A5:3 G5:1 F5:2 C5:2", "G5:3 F5:1 E5:2 C5:2", "F5:3 G5:1 A5:2 D6:2", "C6:2 Bb5:1 A5:1 A5:4",
         "Bb5:3 A5:1 G5:2 D5:2", "A5:3 G5:1 F5:2 D5:2", "G5:2 F5:1 D5:1 E5:2 F5:1 G5:1", "A5:4 C#5:2 E5:2"]
    cb = ["F", "C", "Dm", "F", "Gm", "Dm", "Gm/C", "A7"]
    s = Song(84, 4, 32)
    for at, ch in [(0, ca), (8, cb), (16, ca), (24, cb)]:
        s.chords(ch, at, arp("harp", 0.26, 50, [0, 1, 2, 3, 4, 3, 2, 1], 1, -0.3, 0.45))
    for at, ch in [(8, cb), (16, ca), (24, cb)]:
        s.chords(ch, at, held("strings", 0.085, 53, 0.05, 0.55))
        s.chords(ch, at, bass("strings", 0.14, 38, [(0, 0, 8)]))
    s.beat({"tom": "x...........o..."}, 16, 16, 0.4)
    s.tune(a, 0, "reed", 0.22, 0.15, 0.5)
    s.tune(b, 8, "flute", 0.27, 0.15, 0.5)
    s.tune(a, 16, "strings", 0.3, 0.1, 0.5)
    s.tune(a, 16, "reed", 0.12, -0.2, 0.5, -12)
    s.tune(b, 24, "strings", 0.28, 0.1, 0.5)
    s.tune(b, 24, "flute", 0.16, 0.25, 0.5, 12)
    return s


if __name__ == "__main__":
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "music")
    os.makedirs(here, exist_ok=True)
    for name in sys.argv[1:] or ["story", "retro", "modern", "pixel", "sprite", "hd2d"]:
        globals()[name]().save(os.path.join(here, name + ".ogg"))
