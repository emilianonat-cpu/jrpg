#!/usr/bin/env python3
"""Placeholder art + sounds for the mobile toy (phase 1).

Everything here is a placeholder: flat shapes and synthesized blips, so the
toy can be judged on feel, not looks. A real art pack only has to list the
ids it replaces in its own manifest.json. Run from the mobile/ folder:
    python3 tools/make_toy_art.py
"""
import make_music
import json, math, os, random, struct, wave
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "art", "packs", "placeholder")
SS = 4  # supersampling
INK = (42, 37, 34, 255)
random.seed(7)


def canvas(w, h):
    img = Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def save(img, name, w, h):
    img.resize((w, h), Image.LANCZOS).save(os.path.join(OUT, name))


def poly(d, pts, fill, outline=INK, width=3):
    p = [(x * SS, y * SS) for x, y in pts]
    d.polygon(p, fill=fill)
    if outline:
        d.line(p + [p[0]], fill=outline, width=width * SS, joint="curve")


def ellipse(d, box, fill, outline=INK, width=3):
    d.ellipse([v * SS for v in box], fill=fill, outline=outline, width=width * SS if outline else 0)


def sprites():
    m = {}
    def add(name, w, h, draw, **extra):
        img, d = canvas(w, h)
        draw(d, w, h)
        save(img, name + ".png", w, h)
        e = {"file": name + ".png"}
        e.update(extra)
        m[name] = e

    add("item_shard", 44, 40, lambda d, w, h: poly(d, [(4, 36), (16, 4), (40, 26)], (217, 140, 95, 255)))
    add("item_resin", 34, 46, lambda d, w, h: poly(d, [(17, 3), (30, 28), (24, 41), (10, 41), (4, 28)], (227, 162, 59, 255)))
    add("item_coin", 36, 36, lambda d, w, h: (ellipse(d, (3, 3, 33, 33), (232, 197, 71, 255)), ellipse(d, (11, 11, 25, 25), None, (170, 130, 30, 255), 2)))
    add("item_feather", 30, 64, lambda d, w, h: (poly(d, [(15, 2), (27, 22), (22, 50), (15, 60), (8, 50), (3, 22)], (240, 240, 232, 255), INK, 2), d.line([(15 * SS, 6 * SS), (15 * SS, 62 * SS)], fill=INK, width=2 * SS)))
    add("item_pebble", 46, 34, lambda d, w, h: ellipse(d, (3, 4, 43, 31), (128, 128, 122, 255)))
    add("item_seed", 22, 18, lambda d, w, h: ellipse(d, (3, 3, 19, 15), (107, 74, 44, 255), INK, 2))

    def pot(d, w, h):
        poly(d, [(30, 106), (12, 70), (24, 30), (30, 12), (60, 12), (66, 30), (78, 70), (60, 106)], (217, 140, 95, 255))
        d.line([(34 * SS, 40 * SS), (46 * SS, 58 * SS), (40 * SS, 74 * SS), (56 * SS, 92 * SS)], fill=(242, 201, 76, 255), width=4 * SS, joint="curve")
    add("item_pot", 90, 110, pot, offset=[0, -55])

    add("pool", 320, 44, lambda d, w, h: ellipse(d, (4, 6, 316, 40), (95, 182, 232, 200)), offset=[0, 0])

    def tree(d, w, h):
        poly(d, [(20, h - 2), (44, 0), (136, 0), (160, h - 2)], (138, 106, 79, 255))
        for y in range(80, h - 40, 140):
            d.line([(70 * SS, y * SS), (82 * SS, (y + 60) * SS)], fill=INK, width=2 * SS)
        ellipse(d, (100, h - 330, 116, h - 304), (227, 162, 59, 255), INK, 2)
    add("tree", 180, 1500, tree, offset=[0, -750])

    def pedestal(d, w, h):
        poly(d, [(8, h - 2), (22, 20), (98, 20), (112, h - 2)], (201, 191, 168, 255))
        poly(d, [(14, 22), (14, 8), (106, 8), (106, 22)], (180, 170, 150, 255))
    add("pedestal", 120, 112, pedestal, offset=[0, -56])

    def chest(d, w, h):
        poly(d, [(6, h - 2), (6, 40), (144, 40), (144, h - 2)], (150, 98, 58, 255))
        poly(d, [(6, 40), (14, 10), (136, 10), (144, 40)], (171, 115, 70, 255))
        poly(d, [(66, 52), (84, 52), (84, 72), (66, 72)], (232, 197, 71, 255), INK, 2)
    add("chest", 150, 112, chest, offset=[0, -56])

    def roots(d, w, h):
        # an arch of roots: the gap underneath is what a small slime squeezes through
        gap = 118
        poly(d, [(0, h - 2), (30, 40), (120, 0), (240, 0), (330, 40), (360, h - 2), (300, h - 2), (270, h - gap), (180, h - gap - 30), (90, h - gap), (60, h - 2)], (110, 84, 60, 255))
        for i in range(6):
            x = 60 + i * 48
            d.line([(x * SS, (h - gap - 10) * SS), ((x + random.randint(-20, 20)) * SS, (h - gap + 30 + random.randint(0, 40)) * SS)], fill=(90, 66, 46, 255), width=8 * SS)
    add("roots", 360, 300, roots, offset=[0, -150])

    def blade(d, w, h):
        poly(d, [(2, h - 1), (w // 2, 0), (w - 2, h - 1)], (95, 143, 69, 255), (60, 100, 45, 255), 1)
    add("grass_blade", 26, 300, blade, offset=[0, -150])
    def blade2(d, w, h):
        poly(d, [(2, h - 1), (w // 2, 0), (w - 2, h - 1)], (122, 168, 87, 255), (60, 100, 45, 255), 1)
    add("grass_blade_light", 26, 300, blade2, offset=[0, -150])

    def ground(d, w, h):
        d.rectangle([0, 0, w * SS, h * SS], fill=(143, 176, 108, 255))
        d.line([(0, 2 * SS), (w * SS, 2 * SS)], fill=INK, width=3 * SS)
        for _ in range(40):
            x, y = random.randint(0, w), random.randint(16, h)
            d.ellipse([x * SS, y * SS, (x + 6) * SS, (y + 3) * SS], fill=(125, 158, 92, 255))
    add("ground", 256, 260, ground)

    def hills(d, w, h):
        pts = [(x, 140 - 60 * math.sin(x / w * 2 * math.pi) - 18 * math.sin(x / w * 6 * math.pi)) for x in range(0, w + 1, 8)]
        poly(d, pts + [(w, h), (0, h)], (207, 220, 184, 255), None)
        d.line([(x * SS, y * SS) for x, y in pts], fill=INK, width=2 * SS)
    add("hills", 1024, 420, hills)

    def short_grass(d, w, h):
        for i in range(0, w, 14):
            hh = random.randint(10, 26)
            poly(d, [(i, h - 1), (i + 4, h - hh), (i + 8, h - 1)], (122, 168, 87, 255), None)
    add("short_grass", 256, 30, short_grass)
    return m


def tone(name, f0, f1, dur, kind="sine", vol=0.4, noise=0.0):
    rate = 22050
    n = int(rate * dur)
    frames = bytearray()
    ph = 0.0
    for i in range(n):
        t = i / n
        f = f0 * (f1 / f0) ** t
        ph += 2 * math.pi * f / rate
        s = math.sin(ph) if kind == "sine" else (1.0 if math.sin(ph) > 0 else -1.0) * 0.5
        s += (random.random() * 2 - 1) * noise
        env = min(1.0, i / (rate * 0.005)) * (1 - t) ** 2
        frames += struct.pack("<h", int(max(-1, min(1, s * env * vol)) * 32767))
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate); w.writeframes(bytes(frames))
    return {"file": name + ".wav"}


def chord(name, freqs, dur):
    rate = 22050
    n = int(rate * dur)
    frames = bytearray()
    for i in range(n):
        t = i / rate
        k = min(len(freqs) - 1, int(i / n * len(freqs) * 1.6))
        s = sum(math.sin(2 * math.pi * f * t) for f in freqs[: k + 1]) / len(freqs)
        env = min(1.0, i / (rate * 0.01)) * (1 - i / n) ** 1.5
        frames += struct.pack("<h", int(s * env * 0.5 * 32767))
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate); w.writeframes(bytes(frames))
    return {"file": name + ".wav"}


def bell(name, dur):
    """The electric factory shift bell: a buzzing ring."""
    rate = 22050
    n = int(rate * dur)
    frames = bytearray()
    for i in range(n):
        t = i / rate
        ring = 1.0 if math.sin(2 * math.pi * 1100 * t) > 0 else -1.0
        buzz = 0.5 + 0.5 * (1.0 if math.sin(2 * math.pi * 28 * t) > 0 else 0.0)
        env = min(1.0, i / (rate * 0.01)) * (1.0 if i < n * 0.85 else (n - i) / (n * 0.15))
        frames += struct.pack("<h", int(ring * buzz * env * 0.18 * 32767))
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate); w.writeframes(bytes(frames))
    return {"file": name + ".wav"}


def sounds():
    return {
        "gulp": tone("gulp", 520, 150, 0.16),
        "clink": tone("clink", 1500, 1200, 0.09, "square", 0.25),
        "plop": tone("plop", 200, 460, 0.12),
        "ding": tone("ding", 880, 870, 0.45, vol=0.35),
        "bump": tone("bump", 120, 70, 0.18, noise=0.2),
        "squish": tone("squish", 300, 180, 0.2, noise=0.15, vol=0.3),
        "blip": tone("blip", 660, 700, 0.05, vol=0.18),
        "step": tone("step", 80, 50, 0.16, noise=0.25, vol=0.5),
        "pop": tone("pop", 700, 90, 0.28, vol=0.45),
        "hero_sting": chord("hero_sting", [523, 659, 784, 1046], 0.9),
        "bell": bell("bell", 1.4),
        "plip": tone("plip", 300, 900, 0.14, vol=0.3),
        "fanfare_small": chord("fanfare_small", [784, 988, 1175], 0.5),
    }


def main():
    os.makedirs(OUT, exist_ok=True)
    manifest = {
        "_comment": "PLACEHOLDER pack of the mobile toy, made by tools/make_toy_art.py. The slime body is computed by code (its shape deforms); its colours come from ui.slime_skin here.",
        "sprites": sprites(),
        "ui": {
            "slime_skin": {"color": "#5fb6e8", "outline": "#2a2522", "highlight": "#e2f5ff", "eyes": "#1d2430", "inside_tint": "#bfe6ff", "outline_width": 4},
            "sky": {"color": "#f4efe3"},
            "float_text": {"color": "#2a2522", "outline": "#f4efe3", "size": 34}
        },
        "fonts": {"main": {"file": "atkinson-hyperlegible.woff"}},
        "sounds": {**sounds(), **make_music.entries()},
    }
    with open(os.path.join(OUT, "manifest.json"), "w") as f:
        json.dump(manifest, f, indent=1)
    print("ok", len(manifest["sprites"]), "sprites")


if __name__ == "__main__":
    main()
