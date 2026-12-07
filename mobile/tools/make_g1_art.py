#!/usr/bin/env python3
"""Art pack "linea_viva" (style G1, chosen by Emiliano on 6 Dec 2026).

Hand-drawn look: thick ink, 3-4 flat colours, paper. The Meadow's lines
"boil": every sprite of the mobs' world is a strip of 3 frames whose
outlines are jittered differently, played at ~8 fps. The Heroes are drawn
with a clean, still line (1 frame): they are "produced better". Ricalchi,
when they come, use the same drawings with boil off.

Still a placeholder in spirit: shapes made by a script so the game can be
judged now; Emiliano's hand drawings replace them id by id later.
Run from the mobile/ folder:  python3 tools/make_g1_art.py
"""
import json, math, os, random, shutil
import hero_figures as HF
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "art", "packs", "linea_viva")
PLACEHOLDER = os.path.join(HERE, "..", "art", "packs", "placeholder")
SS = 3
INK = (42, 37, 34, 255)
PAPER = (244, 239, 227, 255)
FRAMES, FPS = 3, 8
JIT = 1.6  # boil amplitude in pixels

manifest = {"sprites": {}, "backgrounds": {}}


def jitter(pts, seed, amt=JIT):
    rnd = random.Random(seed)
    return [(x + rnd.uniform(-amt, amt), y + rnd.uniform(-amt, amt)) for x, y in pts]


def oval(cx, cy, rx, ry, n=28):
    return [(cx + math.cos(i / n * math.tau) * rx, cy + math.sin(i / n * math.tau) * ry) for i in range(n)]


class Pen:
    """Draws one frame; every shape gets its own jitter for this frame."""

    def __init__(self, d, frame, still):
        self.d, self.f, self.still, self.k = d, frame, still, 0

    def _j(self, pts, amt=JIT):
        self.k += 1
        return pts if self.still else jitter(pts, self.f * 1000 + self.k, amt)

    def poly(self, pts, fill, line=INK, width=3, amt=JIT):
        p = [(x * SS, y * SS) for x, y in self._j(pts, amt)]
        if fill:
            self.d.polygon(p, fill=fill)
        if line:
            self.d.line(p + [p[0]], fill=line, width=int(width * SS), joint="curve")

    def line(self, pts, line=INK, width=3, amt=JIT):
        p = [(x * SS, y * SS) for x, y in self._j(pts, amt)]
        self.d.line(p, fill=line, width=int(width * SS), joint="curve")

    def oval(self, cx, cy, rx, ry, fill, line=INK, width=3):
        self.poly(oval(cx, cy, rx, ry), fill, line, width)


def strip(name, w, h, draw, still=False, section="sprites", **extra):
    n = 1 if still else FRAMES
    sheet = Image.new("RGBA", (w * n, h), (0, 0, 0, 0))
    for f in range(n):
        img = Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))
        draw(Pen(ImageDraw.Draw(img), f, still), w, h)
        sheet.paste(img.resize((w, h), Image.LANCZOS), (w * f, 0))
    sheet.save(os.path.join(OUT, name + ".png"))
    e = {"file": name + ".png"}
    if n > 1:
        e.update({"frames": n, "fps": FPS})
    e.update(extra)
    manifest[section][name] = e


def items():
    strip("item_shard", 46, 42, lambda p, w, h: p.poly([(5, 37), (17, 5), (41, 27)], (217, 140, 95, 255)))
    strip("item_resin", 36, 48, lambda p, w, h: p.poly([(18, 4), (31, 29), (25, 43), (11, 43), (5, 29)], (227, 162, 59, 255)))
    strip("item_coin", 38, 38, lambda p, w, h: (p.oval(19, 19, 15, 15, (232, 197, 71, 255)), p.oval(19, 19, 7, 7, None, (170, 130, 30, 255), 2)))
    strip("item_feather", 32, 66, lambda p, w, h: (p.poly([(16, 3), (28, 23), (23, 51), (16, 61), (9, 51), (4, 23)], (240, 240, 232, 255), INK, 2), p.line([(16, 7), (16, 63)], INK, 2)))
    strip("item_pebble", 48, 36, lambda p, w, h: p.oval(24, 18, 20, 13, (128, 128, 122, 255)))
    strip("item_seed", 24, 20, lambda p, w, h: p.oval(12, 10, 8, 6, (107, 74, 44, 255), INK, 2))

    def pot(p, w, h):
        p.poly([(30, 106), (12, 70), (24, 30), (30, 12), (60, 12), (66, 30), (78, 70), (60, 106)], (217, 140, 95, 255))
        p.line([(34, 40), (46, 58), (40, 74), (56, 92)], (242, 201, 76, 255), 4)
    strip("item_pot", 90, 110, pot)
    strip("item_water", 34, 40, lambda p, w, h: (p.poly([(17, 3), (29, 24), (24, 36), (10, 36), (5, 24)], (95, 182, 232, 220)), p.line([(12, 22), (13, 30)], (230, 245, 255, 255), 2)))
    strip("item_mud", 52, 34, lambda p, w, h: (p.poly([(4, 30), (8, 12), (22, 5), (40, 8), (48, 28)], (110, 82, 56, 255)), p.oval(30, 16, 4, 3, (140, 108, 76, 255), None)))

    def sprout(p, w, h):
        p.line([(w / 2, h - 4), (w / 2 + 2, 16)], (95, 143, 69, 255), 4)
        p.poly([(w / 2, 26), (6, 10), (14, 30)], (122, 168, 87, 255), INK, 2)
        p.poly([(w / 2 + 2, 20), (w - 6, 4), (w - 12, 26)], (122, 168, 87, 255), INK, 2)
        p.oval(w / 2, h - 10, 12, 7, (107, 74, 44, 255), INK, 2)
    strip("item_sprout", 50, 70, sprout)

    def armor(p, w, h):  # a pebble caked in mud: a shell
        p.poly([(6, h - 6), (8, 22), (26, 6), (52, 8), (66, 26), (64, h - 6)], (110, 82, 56, 255))
        p.line([(22, 20), (30, 34), (24, 46)], (80, 60, 40, 255), 2)
        p.line([(46, 18), (42, 32)], (80, 60, 40, 255), 2)
    strip("item_armor", 72, 60, armor)

    def sword(p, w, h):  # Bit's wooden sword
        p.poly([(10, h - 4), (16, h - 30), (22, h - 26), (16, h - 4)], (150, 98, 58, 255), INK, 2)
        p.poly([(2, h - 30), (34, h - 34), (34, h - 26), (2, h - 22)], (150, 98, 58, 255), INK, 2)
        p.poly([(14, h - 34), (19, 4), (24, h - 34)], (210, 170, 120, 255), INK, 2)
    strip("wooden_sword", 36, 110, sword)

    def rag(p, w, h):  # Bit's rag slime toy
        p.poly(oval(w / 2, h - 22, 28, 20)[:15] + [(w / 2 + 28, h - 4), (w / 2 - 28, h - 4)], (186, 205, 220, 255))
        p.line([(w / 2 - 10, h - 30), (w / 2 - 4, h - 26)], INK, 2)
        p.line([(w / 2 + 4, h - 30), (w / 2 + 10, h - 26)], INK, 2)
        for x in range(int(w / 2 - 20), int(w / 2 + 22), 10):
            p.line([(x, h - 14), (x + 4, h - 10)], (120, 120, 120, 255), 1.5)
    strip("rag_slime", 70, 50, rag)

    def apron(p, w, h):
        p.poly([(6, 4), (w - 6, 4), (w - 2, h - 4), (2, h - 4)], (236, 120, 110, 255), INK, 2)
        p.oval(w / 2, h / 2 + 4, 6, 6, (250, 220, 210, 255), INK, 1.5)
    strip("apron", 56, 46, apron)


def world():
    strip("pool", 320, 44, lambda p, w, h: p.oval(160, 23, 156, 17, (95, 182, 232, 210)))

    def tree(p, w, h):
        p.poly([(20, h - 2), (44, 0), (136, 0), (160, h - 2)], (138, 106, 79, 255))
        for y in range(80, h - 40, 140):
            p.line([(70, y), (82, y + 60)], INK, 2)
        p.oval(108, h - 317, 8, 13, (227, 162, 59, 255), INK, 2)
    strip("tree", 180, 1500, tree)

    def pedestal(p, w, h):
        p.poly([(8, h - 2), (22, 20), (98, 20), (112, h - 2)], (201, 191, 168, 255))
        p.poly([(14, 22), (14, 8), (106, 8), (106, 22)], (180, 170, 150, 255))
    strip("pedestal", 120, 112, pedestal)

    def bed(p, w, h):  # a bed of soil with a little stake
        p.poly([(4, h - 4), (12, h - 26), (w - 12, h - 26), (w - 4, h - 4)], (107, 74, 44, 255))
        for x in (30, 60, 90):
            p.line([(x, h - 22), (x + 8, h - 14)], (80, 55, 34, 255), 2)
        p.line([(w - 20, h - 24), (w - 20, h - 70)], (150, 110, 70, 255), 4)
        p.poly([(w - 36, h - 70), (w - 4, h - 70), (w - 4, h - 52), (w - 36, h - 52)], (240, 226, 190, 255), INK, 2)
    strip("bed", 140, 80, bed)

    def chest(p, w, h):
        p.poly([(6, h - 2), (6, 40), (144, 40), (144, h - 2)], (150, 98, 58, 255))
        p.poly([(6, 40), (14, 10), (136, 10), (144, 40)], (171, 115, 70, 255))
        p.poly([(66, 52), (84, 52), (84, 72), (66, 72)], (232, 197, 71, 255), INK, 2)
    strip("chest", 150, 112, chest)

    def board(p, w, h):  # the Board: a post with a cheerful pastel notice
        p.poly([(w / 2 - 8, h - 2), (w / 2 - 8, 120), (w / 2 + 8, 120), (w / 2 + 8, h - 2)], (138, 106, 79, 255))
        p.poly([(10, 10), (w - 10, 10), (w - 10, 130), (10, 130)], (180, 150, 110, 255))
        p.poly([(26, 24), (w - 30, 20), (w - 26, 112), (30, 116)], (255, 236, 244, 255), INK, 2)
        p.oval(w - 44, 40, 10, 10, (255, 214, 92, 255), INK, 2)  # smiley sticker
        for y in (56, 72, 88):
            p.line([(40, y), (w - 56, y + 1)], (200, 150, 170, 255), 3)
    strip("board", 170, 260, board)

    def roots(p, w, h):
        gap = 118
        p.poly([(0, h - 2), (30, 40), (120, 0), (240, 0), (330, 40), (360, h - 2), (300, h - 2), (270, h - gap), (180, h - gap - 30), (90, h - gap), (60, h - 2)], (110, 84, 60, 255))
    strip("roots", 360, 300, roots)

    def blade(color):
        return lambda p, w, h: p.poly([(2, h - 1), (w / 2, 0), (w - 2, h - 1)], color, (60, 100, 45, 255), 1.2)
    strip("grass_blade", 26, 300, blade((95, 143, 69, 255)))
    strip("grass_blade_light", 26, 300, blade((122, 168, 87, 255)))

    def sign_home(p, w, h):
        p.poly([(w / 2 - 6, h - 2), (w / 2 - 6, 40), (w / 2 + 6, 40), (w / 2 + 6, h - 2)], (138, 106, 79, 255))
        p.poly([(8, 8), (w - 30, 8), (w - 6, 30), (w - 30, 52), (8, 52)], (230, 214, 180, 255))
        p.oval(30, 30, 10, 10, (236, 120, 110, 255), INK, 2)  # a little house dot
    strip("sign_home", 120, 150, sign_home)

    # backgrounds: one still image each, the paper and the hills move with the camera
    rnd = random.Random(3)
    g = Image.new("RGBA", (256 * SS, 260 * SS), (143, 176, 108, 255))
    d = ImageDraw.Draw(g)
    for _ in range(40):
        x, y = rnd.randint(0, 256), rnd.randint(16, 260)
        d.ellipse([x * SS, y * SS, (x + 6) * SS, (y + 3) * SS], fill=(125, 158, 92, 255))
    g.resize((256, 260), Image.LANCZOS).save(os.path.join(OUT, "ground.png"))
    manifest["sprites"]["ground"] = {"file": "ground.png"}

    def edge(p, w, h):  # the ink line where the ground starts
        p.line([(0, h / 2), (w, h / 2)], INK, 3, amt=0.8)
    strip("ground_edge", 256, 10, edge)

    def hills(p, w, h):
        pts = [(x, 140 - 60 * math.sin(x / w * math.tau) - 18 * math.sin(x / w * 3 * math.tau)) for x in range(0, w + 1, 16)]
        p.poly(pts + [(w, h), (0, h)], (207, 220, 184, 255), None)
        p.line(pts, INK, 2, amt=1.0)
    strip("hills", 1024, 420, hills, still=True)

    def short_grass(p, w, h):
        r = random.Random(9)
        for i in range(0, w, 14):
            hh = r.randint(10, 26)
            p.poly([(i, h - 1), (i + 4, h - hh), (i + 8, h - 1)], (122, 168, 87, 255), None)
    strip("short_grass", 256, 30, short_grass, still=True)

    def home(p, w, h):  # inside the house: a wall, a window, a table. Case di ringhiera, simple.
        p.poly([(0, 0), (w, 0), (w, h), (0, h)], (226, 205, 170, 255), None)
        p.poly([(0, h - 160), (w, h - 160), (w, h), (0, h)], (170, 130, 92, 255))
        p.poly([(80, 120), (300, 120), (300, 360), (80, 360)], (180, 214, 236, 255))
        p.line([(190, 120), (190, 360)], INK, 3)
        p.line([(80, 240), (300, 240)], INK, 3)
        p.line([(60, 380), (320, 380)], INK, 4)  # sill
        p.poly([(420, h - 300), (900, h - 300), (900, h - 276), (420, h - 276)], (150, 98, 58, 255))  # table top
        for x in (450, 860):
            p.poly([(x, h - 276), (x + 16, h - 276), (x + 16, h - 160), (x, h - 160)], (130, 84, 50, 255))
        p.line([(960, 80), (1040, 140), (1120, 80)], INK, 2)  # a washing line outside the frame
    strip("home_room", 1200, 900, home, section="sprites")


def extras():
    # where a touch asked to go: a quick ink ring on the ground
    strip("tap_mark", 90, 34, lambda p, w, h: p.oval(45, 17, 40, 13, None, INK, 3))
    # what's left of a slime after 999 damage
    strip("slime_drop", 30, 26, lambda p, w, h: p.poly([(15, 3), (25, 16), (21, 23), (9, 23), (5, 16)], (95, 182, 232, 230)))

    def slash(p, w, h):  # Brand's swing: a clean white stroke (Heroes' line, no boil)
        pts = [(w * 0.5 + math.cos(a) * w * 0.42, h * 0.55 + math.sin(a) * h * 0.45) for a in [math.radians(x) for x in range(-150, 31, 10)]]
        inner = [(w * 0.5 + math.cos(a) * w * 0.34, h * 0.55 + math.sin(a) * h * 0.33) for a in [math.radians(x) for x in range(30, -151, -10)]]
        p.poly(pts + inner, (255, 255, 255, 235), INK, 3)
    strip("slash_arc", 240, 220, slash, still=True)

    # for the plane (top-down test): a small tree, a tuft, a shadow
    def tree_small(p, w, h):
        p.poly([(w / 2 - 12, h - 4), (w / 2 - 9, h - 80), (w / 2 + 9, h - 80), (w / 2 + 12, h - 4)], (120, 86, 58, 255))
        p.oval(w / 2, h - 140, 80, 70, (95, 143, 69, 255))
        p.oval(w / 2 - 28, h - 160, 30, 26, (122, 168, 87, 255), None)
    strip("tree_small", 180, 240, tree_small)
    strip("tuft", 40, 28, lambda p, w, h: (p.line([(10, 26), (6, 6)], (95, 143, 69, 255), 3), p.line([(20, 26), (21, 2)], (95, 143, 69, 255), 3), p.line([(30, 26), (35, 8)], (95, 143, 69, 255), 3)))
    strip("shadow", 100, 30, lambda p, w, h: p.oval(50, 15, 46, 12, (42, 37, 34, 60), None), still=True)


def mobs():
    """Novecento, the goblin: older, a foreman's cap, big ears. Drawn plain on purpose."""
    SKIN, CAP, SHIRT = (150, 168, 120, 255), (90, 110, 150, 255), (190, 170, 130, 255)

    def goblin(p, w, h):
        p.poly([(40, h - 4), (36, h - 90), (104, h - 90), (100, h - 4)], SHIRT)            # body
        p.poly([(44, h - 4), (46, h - 30), (62, h - 30), (60, h - 4)], (110, 90, 70, 255), INK, 2)
        p.poly([(80, h - 4), (78, h - 30), (94, h - 30), (96, h - 4)], (110, 90, 70, 255), INK, 2)
        p.poly([(14, h - 160), (40, h - 150), (36, h - 132)], SKIN)                          # ears
        p.poly([(126, h - 160), (100, h - 150), (104, h - 132)], SKIN)
        p.oval(70, h - 130, 38, 40, SKIN)                                                     # head
        p.poly([(70, h - 128), (94, h - 112), (70, h - 106)], (130, 150, 100, 255), INK, 2)  # nose
        p.oval(56, h - 138, 4, 5, INK, None)
        p.oval(84, h - 138, 4, 5, INK, None)
        p.line([(52, h - 150), (62, h - 152)], INK, 2)                                        # tired brows
        p.line([(78, h - 152), (88, h - 150)], INK, 2)
        p.poly([(30, h - 160), (34, h - 182), (106, h - 182), (110, h - 160)], CAP)           # cap
        p.poly([(104, h - 164), (134, h - 160), (106, h - 156)], CAP, INK, 2)
        p.line([(60, h - 96), (80, h - 97)], INK, 2)                                          # mouth
    strip("goblin", 140, 230, goblin)


def anim(name, w, h, spec, poses, fps, **extra):
    """A Hero's animation: several poses, clean line (no boil)."""
    n = len(poses)
    sheet = Image.new("RGBA", (w * n, h), (0, 0, 0, 0))
    for f, pose in enumerate(poses):
        img = Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))
        HF.figure(Pen(ImageDraw.Draw(img), f, True), w, h, spec, pose)
        sheet.paste(img.resize((w, h), Image.LANCZOS), (w * f, 0))
    sheet.save(os.path.join(OUT, name + ".png"))
    e = {"file": name + ".png", "frames": n, "fps": fps, "still": True}
    e.update(extra)
    manifest["sprites"][name] = e


def hero_bodies():
    """Brand, Mira and Temp in full: the prologue and the top-down test."""
    fps = {"idle": 3, "walk": 8, "slash": 10, "win": 4}
    for who, spec in (("brand", HF.BRAND), ("mira", HF.MIRA), ("temp", HF.TEMP)):
        for pose, frames in HF.POSES.items():
            anim("%s_%s" % (who, pose), 360, 380, spec, [dict(f, dx=40) for f in frames], fps[pose])


def heroes():
    """Clean line, one frame: the Heroes don't boil."""
    RED, GOLD, BOOT = (184, 64, 47, 255), (230, 181, 74, 255), (58, 42, 34, 255)

    def leg(p, w, h):
        p.poly([(18, h - 60), (24, 0), (w - 24, 0), (w - 18, h - 60)], RED, INK, 3)
        p.poly([(6, h - 2), (10, h - 70), (w - 18, h - 70), (w - 2, h - 26), (w - 2, h - 2)], BOOT, INK, 3)
        p.poly([(10, h - 76), (w - 16, h - 76), (w - 16, h - 64), (10, h - 64)], GOLD, INK, 2)
    strip("hero_leg", 110, 900, leg, still=True)

    def cape(p, w, h):
        p.poly([(10, 0), (w - 10, 0), (w, h - 40), (w * 0.7, h - 10), (w * 0.4, h - 30), (0, h - 6)], GOLD, INK, 3)
        p.line([(w * 0.3, 10), (w * 0.25, h - 40)], (200, 150, 50, 255), 2)
        p.line([(w * 0.6, 10), (w * 0.65, h - 30)], (200, 150, 50, 255), 2)
    strip("hero_cape", 420, 240, cape, still=True)

    def sword(p, w, h):
        p.poly([(w / 2 - 14, 0), (w / 2 + 14, 0), (w / 2 + 14, h - 140), (w / 2, h - 90), (w / 2 - 14, h - 140)], (226, 232, 240, 255), INK, 3)
        p.poly([(0, 0), (w, 0), (w, 22), (0, 22)], GOLD, INK, 3)
    strip("hero_sword", 90, 700, sword, still=True)


def main():
    os.makedirs(OUT, exist_ok=True)
    items(); world(); mobs(); heroes(); hero_bodies(); extras()
    for f in ("atkinson-hyperlegible.woff", "atkinson-hyperlegible-OFL.txt"):
        shutil.copy(os.path.join(PLACEHOLDER, f), OUT)
    fonts = os.path.join(HERE, "..", "..", "art", "sources", "fonts")
    for f in ("patrick-hand.woff", "patrick-hand-OFL.txt", "vt323.woff", "vt323-OFL.txt"):
        shutil.copy(os.path.join(fonts, f), OUT)
    manifest.update({
        "_comment": "Style G1 'Linea viva', made by tools/make_g1_art.py. Mobs' world boils (3 frames, 8 fps); Heroes are still. Sounds come from the placeholder pack.",
        "ui": {
            "slime_skin": {"color": "#5fb6e8", "outline": "#2a2522", "highlight": "#e2f5ff", "eyes": "#1d2430", "inside_tint": "#bfe6ff", "outline_width": 4, "boil": 1.8, "boil_fps": 8},
            "sky": {"color": "#f4efe3"},
            "float_text": {"color": "#2a2522", "outline": "#f4efe3", "size": 34},
            "bubble": {"bg": "#fffdf6", "border": "#2a2522", "text": "#2a2522", "size": 30, "radius": 18},
            "bubble_slime": {"bg": "#fffdf6", "border": "#2a2522", "text": "#1f3f8f", "size": 34, "radius": 18},
            "hero_menu": {"bg": "#1a2a8a", "border": "#ffffff", "text": "#ffffff", "size": 46, "number": "#ffffff", "number_size": 96},
            "flash": {"color": "#ffffff"},
            "card": {"bg": "#2a2522", "text": "#f4efe3", "size": 40},
        },
        "fonts": {"main": {"file": "atkinson-hyperlegible.woff"}, "slime": {"file": "patrick-hand.woff"}, "heroes": {"file": "vt323.woff"}},
    })
    with open(os.path.join(OUT, "manifest.json"), "w") as f:
        json.dump(manifest, f, indent=1)
    print("ok", len(manifest["sprites"]), "sprites")


if __name__ == "__main__":
    main()
