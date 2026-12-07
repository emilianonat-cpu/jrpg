#!/usr/bin/env python3
"""Two placeholder music loops, synthesized (no samples, no licences).

- music_heroes: heroic, chiptune march in B-flat, 132 bpm. Square lead,
  square stabs, triangle bass, noise drums. Plays when the Heroes are around.
- music_meadow: almost nothing. A soft plucked ostinato in F, 76 bpm, two
  chords, a few notes on top. Plays when they are not.

Seamless loops: the tail of every note wraps around to the start.
Written into art/packs/placeholder (sounds section, played by the Music node).
Run from mobile/:  python3 tools/make_music.py
"""
import json, math, os, wave
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "art", "packs", "placeholder")
SR = 22050
NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def hz(name):
    """'Bb4', 'F#3', 'C5' -> frequency."""
    n = NOTE[name[0]]
    i = 1
    if name[i] == "b":
        n -= 1; i += 1
    elif name[i] == "#":
        n += 1; i += 1
    octave = int(name[i:])
    midi = 12 * (octave + 1) + n
    return 440.0 * 2 ** ((midi - 69) / 12)


def env(n, a=0.005, d=0.08, s=0.6, r=0.06):
    t = np.arange(n) / SR
    dur = n / SR
    e = np.where(t < a, t / a, np.where(t < a + d, 1 - (1 - s) * (t - a) / d, s))
    rel = np.clip((dur - t) / r, 0, 1)
    return e * rel


def square(f, n, duty=0.5, vib=0.0):
    t = np.arange(n) / SR
    ph = np.cumsum(f * (1 + vib * np.sin(2 * math.pi * 5.5 * t) * np.clip(t * 3 - 0.3, 0, 1)) / SR)
    return np.where((ph % 1.0) < duty, 1.0, -1.0)


def tri(f, n):
    ph = (np.arange(n) * f / SR) % 1.0
    return 4 * np.abs(ph - 0.5) - 1


def pluck(f, n, bright=0.5):
    """Karplus-Strong."""
    p = max(2, int(SR / f))
    buf = np.random.RandomState(int(f)).uniform(-1, 1, p) * bright
    out = np.zeros(n)
    for i in range(n):
        out[i] = buf[i % p]
        buf[i % p] = 0.5 * (buf[i % p] + buf[(i + 1) % p]) * 0.996
    return out


def noise(n, seed):
    return np.random.RandomState(seed).uniform(-1, 1, n)


class Track:
    def __init__(self, bpm, bars, beats=4):
        self.spb = 60.0 / bpm
        self.n = int(round(bars * beats * self.spb * SR))
        self.buf = np.zeros(self.n)

    def add(self, beat, sig, vol):
        start = int(round(beat * self.spb * SR))
        for k in range(len(sig)):
            pass
        idx = (np.arange(len(sig)) + start) % self.n   # wrap: seamless loop
        np.add.at(self.buf, idx, sig * vol)

    def seq(self, notes, start_beat, fn, vol):
        b = start_beat
        for name, beats in notes:
            if name != "-":
                n = int(beats * self.spb * SR)
                self.add(b, fn(hz(name), n), vol)
            b += beats
        return b

    def save(self, name, peak=0.8):
        x = self.buf / (np.max(np.abs(self.buf)) + 1e-9) * peak
        data = (x * 32767).astype(np.int16)
        path = os.path.join(OUT, name + ".wav")
        with wave.open(path, "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
            w.writeframes(data.tobytes())
        return {"file": name + ".wav", "loop": True}


def heroes():
    t = Track(132, 8)
    lead = lambda f, n: square(f, n, 0.25, 0.012) * env(n, d=0.12, s=0.7)
    melody = [("Bb4", 1.5), ("F4", .5), ("Bb4", 1), ("D5", 1),
              ("F5", 2), ("Eb5", 1), ("D5", 1),
              ("C5", 1.5), ("D5", .5), ("Eb5", 1), ("C5", 1),
              ("D5", 3), ("F4", .5), ("A4", .5),
              ("Bb4", 1.5), ("F4", .5), ("Bb4", 1), ("D5", 1),
              ("G5", 2), ("F5", 1), ("Eb5", 1),
              ("D5", 1), ("Eb5", 1), ("C5", 1), ("A4", 1),
              ("Bb4", 3), ("F4", .5), ("A4", .5)]
    t.seq(melody, 0, lead, 0.34)
    # an octave-down echo, quieter, for body
    t.seq([(n[:-1] + str(int(n[-1]) - 1) if n != "-" else n, b) for n, b in melody], 0,
          lambda f, n: square(f, n, 0.5) * env(n, d=0.1, s=0.5), 0.10)
    chords = [["Bb3", "D4", "F4"], ["Eb3", "G3", "Bb3"], ["F3", "A3", "Eb4"], ["Bb3", "D4", "F4"],
              ["Bb3", "D4", "F4"], ["Eb3", "G3", "Bb3"], ["F3", "A3", "C4"], ["Bb3", "D4", "F4"]]
    roots = ["Bb2", "Eb2", "F2", "Bb2", "Bb2", "Eb2", "F2", "Bb2"]
    for bar in range(8):
        b0 = bar * 4
        for off in (0.5, 1.5, 2.5, 3.5):          # stabs on the off-beat: a march
            for nn in chords[bar]:
                n = int(0.22 * t.spb * SR)
                t.add(b0 + off, square(hz(nn), n, 0.5) * env(n, d=0.05, s=0.4, r=0.02), 0.05)
        r = roots[bar]
        octv = r[:-1] + str(int(r[-1]) + 1)
        for k, nn in enumerate([r, r, octv, r, r, r, octv, r]):
            n = int(0.45 * t.spb * SR)
            t.add(b0 + k * 0.5, tri(hz(nn), n) * env(n, d=0.2, s=0.8, r=0.03), 0.30)
        for beat in range(4):                       # kick 1 and 3, snare 2 and 4, hats on 8ths
            if beat % 2 == 0:
                n = int(0.18 * SR)
                f = np.linspace(140, 45, n)
                t.add(b0 + beat, np.sin(2 * math.pi * np.cumsum(f) / SR) * env(n, d=0.15, s=0.0, r=0.01), 0.42)
            else:
                n = int(0.16 * SR)
                t.add(b0 + beat, noise(n, bar * 7 + beat) * env(n, d=0.12, s=0.0, r=0.01), 0.18)
            for h in (0, 0.5):
                n = int(0.04 * SR)
                t.add(b0 + beat + h, noise(n, 99 + bar * 13 + beat) * env(n, a=0.001, d=0.03, s=0.0, r=0.005), 0.05)
    # timpani-ish roll into the loop point
    for k in range(4):
        n = int(0.2 * SR)
        f = np.linspace(110, 80, n)
        t.add(31 + k * 0.25, np.sin(2 * math.pi * np.cumsum(f) / SR) * env(n, d=0.18, s=0.0), 0.12 + k * 0.04)
    return t.save("music_heroes", 0.75)


def meadow():
    t = Track(76, 8)
    pl = lambda f, n: pluck(f, n, 0.6) * env(n, a=0.002, d=0.6, s=0.3, r=0.2)
    arps = {"F": ["F3", "C4", "A4", "C4"], "Dm": ["D3", "A3", "F4", "A3"]}
    for bar in range(8):
        ch = "F" if bar % 2 == 0 else "Dm"
        for k, nn in enumerate(arps[ch] * 2):
            n = int(0.9 * t.spb * SR)
            t.add(bar * 4 + k * 0.5, pl(hz(nn), n), 0.22)
    # a few notes on top, lots of air
    top = [("-", 4), ("A4", 2), ("G4", 2), ("-", 4), ("F4", 3), ("-", 1),
           ("-", 4), ("C5", 2), ("A4", 2), ("-", 4), ("G4", 3), ("-", 1)]
    t.seq(top, 0, lambda f, n: (tri(f, n) * 0.7 + square(f, n, 0.5) * 0.05) * env(n, a=0.03, d=0.3, s=0.5, r=0.3), 0.16)
    return t.save("music_meadow", 0.45)


def entries():
    """Manifest entries, if the files exist (make_toy_art.py merges them)."""
    out = {}
    for name in ("music_heroes", "music_meadow"):
        if os.path.exists(os.path.join(OUT, name + ".wav")):
            out[name] = {"file": name + ".wav", "loop": True}
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    heroes(); meadow()
    mpath = os.path.join(OUT, "manifest.json")
    m = json.load(open(mpath))
    m.setdefault("sounds", {}).update(entries())
    json.dump(m, open(mpath, "w"), indent=1)
    print("ok music")


if __name__ == "__main__":
    main()
