#!/usr/bin/env python3
"""Art pack "prato_pixel": the Meadow made from real pixel-art tiles.

Sources (all CC0, by Kenney, www.kenney.nl), copied into art/sources/kenney/:
  Tiny Town, Tiny Farm, Tiny Dungeon, Pixel Platformer, Emote Pack (pixel).
This script only picks tiles, puts a few together (a pond, a soil bed, the
ground texture, a tall-grass clump, a cracked pot) and writes the manifest.
Everything that moves is animated by code in the game (wind, water, animals).
Things this pack doesn't have fall back to "linea_viva" (manifest "base").

Run from mobile/:  python3 tools/make_pixel_pack.py [path to a Kenney checkout]
"""
import json, os, random, shutil, sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "art", "packs", "prato_pixel")
SRC = os.path.join(HERE, "..", "art", "sources", "kenney")
PACKS = {"tt": "Tiny Town", "tf": "Tiny Farm", "td": "Tiny Dungeon", "pp": "Pixel Platformer"}
K = 5                     # world units per pixel for the Meadow's tiles
INK = (63, 38, 49, 255)   # Kenney's outline colour

manifest = {"base": "linea_viva", "sprites": {}, "ui": {}}


def tile(pack, n):
    return Image.open(os.path.join(SRC, PACKS[pack], "tile_%04d.png" % n)).convert("RGBA")


def emote(name):
    return Image.open(os.path.join(SRC, "Emote Pack", "emote_%s.png" % name)).convert("RGBA")


def save(name, im, scale=K, **extra):
    im.save(os.path.join(OUT, name + ".png"))
    e = {"file": name + ".png", "filter": "nearest", "scale": scale}
    e.update(extra)
    manifest["sprites"][name] = e


def crop_alpha(im):
    bb = im.getbbox()
    return im.crop(bb) if bb else im


def outline(im, color=INK):
    """1 px outline around the opaque part (for pieces cut out of a tile)."""
    w, h = im.size
    out = Image.new("RGBA", (w + 2, h + 2), (0, 0, 0, 0))
    a = im.split()[3]
    for dx, dy in ((0, 1), (2, 1), (1, 0), (1, 2)):
        m = Image.new("RGBA", out.size, (0, 0, 0, 0))
        m.paste(Image.new("RGBA", im.size, color), (dx, dy), a)
        out.alpha_composite(m)
    out.alpha_composite(im, (1, 1))
    return out


def recolor(im, mul):
    px = im.load()
    out = im.copy()
    po = out.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a and (r, g, b) != INK[:3]:
                po[x, y] = (min(255, int(r * mul[0])), min(255, int(g * mul[1])), min(255, int(b * mul[2])), a)
    return out


def copy_sources(kenney):
    """Copy only what we use, with Kenney's licence."""
    for key, folder in PACKS.items():
        os.makedirs(os.path.join(SRC, folder), exist_ok=True)
        src = os.path.join(kenney, "2d", folder, "Tiles")
        for f in os.listdir(src):
            if f.endswith(".png"):
                shutil.copy(os.path.join(src, f), os.path.join(SRC, folder, f))
    os.makedirs(os.path.join(SRC, "Emote Pack"), exist_ok=True)
    em = os.path.join(kenney, "2d", "Emote Pack", "Pixel", "Style 1")
    for f in os.listdir(em):
        shutil.copy(os.path.join(em, f), os.path.join(SRC, "Emote Pack", f))
    bg = os.path.join(kenney, "2d", "Pixel Platformer", "Tiles", "Backgrounds")
    os.makedirs(os.path.join(SRC, "Pixel Platformer", "Backgrounds"), exist_ok=True)
    for f in os.listdir(bg):
        shutil.copy(os.path.join(bg, f), os.path.join(SRC, "Pixel Platformer", "Backgrounds", f))
    shutil.copy(os.path.join(kenney, "LICENSE.txt"), os.path.join(SRC, "LICENSE-kenney.txt"))


# ------------------------------------------------------------ the ground

def ground():
    """A 256x256 px repeating patch of grass tiles (plain, tufts, flowers)."""
    rnd = random.Random(4)
    g = Image.new("RGBA", (256, 256))
    plain, tufts, flowers = tile("tt", 0), tile("tt", 1), tile("tt", 2)
    for y in range(16):
        for x in range(16):
            r = rnd.random()
            g.alpha_composite(plain if r < 0.72 else tufts if r < 0.92 else flowers, (x * 16, y * 16))
    save("ground", g, K, repeat=True)


def side_ground():
    """The side view (day 1, and day 2 before it opens): grass on top of earth."""
    rnd = random.Random(2)
    g = Image.new("RGBA", (18 * 16, 18 * 8))
    tops = [tile("pp", n) for n in (2, 2, 2)]
    dirt = [tile("pp", n) for n in (4, 4, 4, 5)]
    for x in range(16):
        for y in range(1, 8):
            g.alpha_composite(dirt[rnd.randrange(len(dirt))], (x * 18, y * 18 - 2))
        g.alpha_composite(tops[rnd.randrange(3)].crop((0, 0, 18, 16)), (x * 18, 0))
    save("ground_side", g, K, repeat=True)


def hills():
    """Background for the side view: sky, clouds, green hills (Pixel Platformer)."""
    bgdir = os.path.join(SRC, "Pixel Platformer", "Backgrounds")
    b = lambda n: Image.open(os.path.join(bgdir, "tile_%04d.png" % n)).convert("RGBA")
    rnd = random.Random(8)
    w = 24 * 12
    g = Image.new("RGBA", (w, 24 * 4))
    for x in range(12):
        g.alpha_composite(b(0), (x * 24, 0))
        g.alpha_composite(b(rnd.choice((8, 10, 0, 0))), (x * 24, 24))
        g.alpha_composite(b(14 if rnd.random() < 0.6 else 15), (x * 24, 48))
        g.alpha_composite(b(22), (x * 24, 72))
    save("hills", g, K)


def pond():
    """A pond seen from above: Kenney's water tiles inside a soft blob, a darker
    shore and a light grass lip. The game makes it shimmer (a shader)."""
    w, h = 56, 36
    body = Image.new("RGBA", (w, h), tile("pp", 54).getpixel((5, 5)))   # Kenney's water blue
    rnd = random.Random(5)
    bpx = body.load()
    for i in range(14):   # little light ripples, in Kenney's light water colour
        x, y = rnd.randrange(6, w - 9), rnd.randrange(5, h - 5)
        for k in range(rnd.choice((2, 3, 4))):
            bpx[x + k, y] = (76, 229, 253, 255)
    bumps = [rnd.uniform(-0.08, 0.08) for _ in range(12)]
    import math
    def inside(x, y, grow=0.0):
        dx, dy = (x + 0.5 - w / 2) / (w / 2 - 3), (y + 0.5 - h / 2) / (h / 2 - 3)
        a = (math.atan2(dy, dx) + math.pi) / (2 * math.pi) * 12
        i = int(a) % 12
        f = a - int(a)
        r = 1.0 + bumps[i] * (1 - f) + bumps[(i + 1) % 12] * f + grow
        return dx * dx + dy * dy <= r * r
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    op, bp = out.load(), body.load()
    for y in range(h):
        for x in range(w):
            if inside(x, y):
                c = bp[x, y]
                # deeper water in the middle
                if inside(x, y, -0.45):
                    c = (int(c[0] * 0.8), int(c[1] * 0.85), int(c[2] * 0.95), 255)
                op[x, y] = c
            elif inside(x, y, 0.09):
                op[x, y] = (52, 100, 120, 255)      # wet shore
            elif inside(x, y, 0.16):
                op[x, y] = (101, 165, 86, 255)      # grass lip (Kenney's dark grass)
    save("pool", out, K)


# ------------------------------------------------------------ things

# Kenney's grass greens (Tiny Town tiles 0 and 1), plus two deeper shades for the roots
GREENS = [(36, 76, 52, 255), (52, 100, 58, 255), (72, 132, 66, 255), (94, 156, 78, 255), (118, 186, 92, 255), (150, 214, 118, 255)]


def blade_clump(seed, n, tall, wide, warm=False):
    """A clump of grass blades in Kenney's greens: dark at the root, light at the tip,
    each blade curving a little. The game sways and parts every clump on its own."""
    rnd = random.Random(seed)
    im = Image.new("RGBA", (wide, tall), (0, 0, 0, 0))
    px = im.load()
    pal = GREENS if not warm else [(96, 92, 50, 255), (140, 132, 60, 255), (186, 170, 76, 255), (214, 196, 96, 255), (232, 214, 120, 255), (246, 232, 160, 255)]
    for i in range(n):
        h = rnd.randint(int(tall * 0.55), tall)
        x0 = rnd.uniform(1, wide - 2)
        lean = rnd.uniform(-0.5, 0.5) * wide / 2
        for y in range(h):
            t = y / max(1, h - 1)                      # 0 root .. 1 tip
            x = int(round(x0 + lean * t * t))
            c = pal[min(len(pal) - 1, int(t * (len(pal) - 0.01)))]
            yy = tall - 1 - y
            if 0 <= x < wide:
                px[x, yy] = c
                # a wider root
                if t < 0.35 and x + 1 < wide and px[x + 1, yy][3] == 0:
                    px[x + 1, yy] = pal[max(0, int(t * (len(pal) - 0.01)) - 1)]
    return im


def deeper(im):
    """Kenney's town greens are the same green as the grass: darken them a little
    so a tree or a plant stands out on the ground."""
    return recolor(im, (0.74, 0.8, 0.76))


def tree_row(seed, n):
    """The edge of the Meadow: trees side by side, overlapping."""
    rnd = random.Random(seed)
    ts = [deeper(crop_alpha(tile("tt", k))) for k in (4, 5, 16, 28, 4, 5)]
    w = 9 * n + 16
    im = Image.new("RGBA", (w, 22), (0, 0, 0, 0))
    for i in range(n):
        t = ts[rnd.randrange(len(ts))]
        im.alpha_composite(t, (i * 9 + rnd.randint(0, 2), 22 - t.height - rnd.randint(0, 5)))
    return crop_alpha(im)


def things():
    T = K * 2.6               # trees: three or four slimes tall
    save("tree_small", crop_alpha(tile("tt", 5)), T)
    save("tree_pine", deeper(crop_alpha(tile("tt", 4))), T)
    save("tree_autumn", crop_alpha(tile("tt", 27)), T)
    save("tree", deeper(crop_alpha(tile("tt", 16))), T * 1.1)
    save("tree_tall", crop_alpha(tile("tf", 15)), T)
    save("forest", tree_row(3, 9), T)
    # small things on the ground
    save("tuft", blade_clump(1, 5, 9, 7), K * 1.3)
    save("tuft_b", blade_clump(2, 7, 11, 9), K * 1.3)
    save("tuft_dry", blade_clump(3, 5, 9, 7, warm=True), K * 1.3)
    save("sprout_wild", crop_alpha(tile("pp", 124)), K * 0.8)
    save("plant", deeper(crop_alpha(tile("tt", 17))), K)
    save("sunflower", crop_alpha(tile("tf", 83)), K * 1.1)
    save("mushrooms", crop_alpha(tile("tt", 29)), K)
    save("bush", crop_alpha(tile("tf", 39)), K * 1.4)
    save("berry_bush", crop_alpha(tile("tf", 78)), K * 1.3)
    save("stump", crop_alpha(tile("tt", 92)), K * 1.2)
    # flowers cut out of Kenney's flower tile (Tiny Town 2)
    fl = tile("tt", 2)
    fp = fl.load()
    cut = Image.new("RGBA", fl.size, (0, 0, 0, 0))
    cp = cut.load()
    for y in range(16):
        for x in range(16):
            if fp[x, y][:3] != (132, 198, 105):
                cp[x, y] = fp[x, y]
    save("flowers", crop_alpha(cut), K)
    # tall grass: separate clumps, each one its own sprite; a small slime fits behind
    for i in range(4):
        save("grass_blade_%d" % i, blade_clump(10 + i, 9, 16, 9), K)
    save("grass_blade", blade_clump(20, 9, 16, 9), K)
    save("grass_blade_light", blade_clump(21, 8, 15, 9), K)
    save("board", crop_alpha(tile("tt", 57)), K * 1.9)
    save("chest", crop_alpha(tile("td", 89)), K * 1.8)
    save("pedestal", crop_alpha(tile("td", 72)), K * 1.6)
    bed = Image.new("RGBA", (64, 16))
    for k, n in enumerate((48, 49, 50, 51)):
        bed.alpha_composite(tile("tf", n), (k * 16, 0))
    save("bed", crop_alpha(bed), K * 1.1)
    save("sign_home", crop_alpha(tile("tt", 83)), K * 1.9)
    save("barrel", crop_alpha(tile("td", 82)), K * 1.6)
    save("well", crop_alpha(tile("tt", 104)), K * 2.0)
    save("fence", crop_alpha(tile("tt", 45)), K * 1.6)
    # animals that wander about (animated by code)
    save("sheep", crop_alpha(tile("tf", 120)), K * 1.5)
    save("cow", crop_alpha(tile("tf", 121)), K * 1.7)
    save("chicken", crop_alpha(tile("tf", 122)), K * 1.1)
    # a soft pixel shadow
    sh = Image.new("RGBA", (14, 5), (0, 0, 0, 0))
    spx = sh.load()
    for y in range(5):
        for x in range(14):
            dx, dy = (x + 0.5 - 7) / 7, (y + 0.5 - 2.5) / 2.5
            if dx * dx + dy * dy <= 1.0:
                spx[x, y] = (30, 40, 20, 70)
    save("shadow", sh, K)


def items():
    pot = crop_alpha(tile("tt", 130))
    save("item_pot", pot, K * 1.3)
    # shards: pieces cut out of the same pot
    w, h = pot.size
    for name, box in (("item_shard", (0, h // 3, w // 2 + 1, h)),):
        save(name, outline(crop_alpha(pot.crop(box))), K * 1.1)
    save("item_resin", crop_alpha(tile("tt", 93)), K * 0.9)
    save("item_coin", crop_alpha(tile("pp", 151)), K * 0.8)
    save("item_pebble", crop_alpha(tile("tf", 77)), K)
    save("item_seed", crop_alpha(tile("tf", 79)), K)
    save("item_sprout", crop_alpha(tile("tf", 81)), K)
    save("item_mud", crop_alpha(tile("tf", 55)), K)
    save("item_armor", crop_alpha(recolor(tile("tf", 89), (0.75, 0.6, 0.45))), K)
    save("item_mushroom", crop_alpha(recolor(tile("tt", 29), (0.45, 0.75, 1.6))), K)
    save("item_feather", crop_alpha(tile("tf", 40)), K)
    # water: the drop out of the emote bubble
    e = emote("drop")
    px = e.load()
    drop = Image.new("RGBA", e.size, (0, 0, 0, 0))
    dp = drop.load()
    for y in range(e.height):
        for x in range(e.width):
            r, g, b, a = px[x, y]
            if a and b > 150 and r < 120:
                dp[x, y] = (r, g, b, a)
    save("item_water", outline(crop_alpha(drop), (30, 60, 110, 255)), K)


def home_room():
    """Inside the house (the scene 'home'): 240x180 px, drawn at K, floor line at the
    bottom. A wooden wall, a window on the Meadow, a long table, a barrel, a shelf."""
    w, h = 240, 180
    im = Image.new("RGBA", (w, h))
    rnd = random.Random(12)
    wall = [tile("tt", n) for n in (73, 73, 73, 72)]
    for y in range(0, h, 16):
        for x in range(0, w, 16):
            im.alpha_composite(wall[rnd.randrange(len(wall))], (x, y))
    # a darker band low on the wall, and the floor (3/4: you see a strip of it)
    floor = [tile("td", n) for n in (48, 48, 49, 50, 48)]
    for x in range(0, w, 16):
        for y in (148, 164):
            im.alpha_composite(floor[rnd.randrange(len(floor))], (x, y))
    for x in range(w):
        im.putpixel((x, 147), INK)
    # the window: Tiny Town's window, twice as big, with a bit of sky and grass in it
    win = tile("tt", 84).resize((32, 32), Image.NEAREST)
    im.alpha_composite(win, (20, 26))
    # the long table (Tiny Dungeon's table, stretched in the middle)
    t = crop_alpha(tile("td", 72))
    tw, th = t.size
    left, mid, right = t.crop((0, 0, 5, th)), t.crop((5, 0, tw - 5, th)), t.crop((tw - 5, 0, tw, th))
    top = Image.new("RGBA", (96, th))
    top.alpha_composite(left, (0, 0))
    x = 5
    while x < 91:
        top.alpha_composite(mid, (x, 0))
        x += mid.width
    top.alpha_composite(right, (91, 0))
    top = top.resize((96, 28), Image.NEAREST)
    im.alpha_composite(top, (84, 120))
    # things around the room
    for n, pos in ((82, (196, 132)), (63, (212, 116)), (130, (104, 110)), (81, (150, 108))):
        pk = "td" if n in (82, 63) else ("tt" if n == 130 else "tf")
        sp = crop_alpha(tile(pk, n))
        im.alpha_composite(sp, (pos[0], pos[1] + 16 - sp.height))
    save("home_room", im, K)


def emotes():
    for n in ("exclamation", "question", "sleeps", "heart", "music", "drops", "stars", "swirl", "dots3", "laugh", "idea", "anger", "cash"):
        save("emote_" + n, emote(n), K * 0.9)


def main():
    if len(sys.argv) > 1:
        copy_sources(sys.argv[1])
    os.makedirs(OUT, exist_ok=True)
    ground(); side_ground(); hills(); pond(); things(); items(); home_room(); emotes()
    manifest["_comment"] = ("Pixel Meadow made from Kenney's CC0 tiles (art/sources/kenney, see CREDITS.md). "
                            "Built by tools/make_pixel_pack.py; missing ids come from the base pack.")
    manifest["ui"] = {"sky": {"color": "#dff6f5"}}
    with open(os.path.join(OUT, "manifest.json"), "w") as f:
        json.dump(manifest, f, indent=1)
    print("ok", len(manifest["sprites"]), "sprites")


if __name__ == "__main__":
    main()
