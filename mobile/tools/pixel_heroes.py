#!/usr/bin/env python3
"""Pixel-art Heroes (and a plainer pixel Novecento), drawn at 1:1 pixels.

The Heroes are "produced better" than the mobs: real pixel art, 3 shades per
material, light from the top left, a dark outline around the silhouette and
thinner lines where parts overlap, smear frames on the sword swing.

How: every frame is the same small skeleton posed by numbers. Each body part
is rasterised without antialiasing, then shaded by masks (top-left edge =
light, bottom-right edge = shadow), outlined where it covers another part,
and finally the whole silhouette gets a 1 px outline. Faces are placed pixel
by pixel. Still placeholders: hand-made sprites replace them id by id.

Used by make_g1_art.py (same pack, filter "nearest"). Facing left.
"""
import math
import numpy as np
from PIL import Image, ImageDraw

W, H = 80, 64          # one frame
G = H - 2              # ground line
OUT_INK = (26, 16, 32, 255)


def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def ramp(light, mid, dark):
    return [rgb(light), rgb(mid), rgb(dark)]


# ------------------------------------------------------------ raster helpers

def mask_poly(pts):
    m = Image.new("L", (W, H), 0)
    ImageDraw.Draw(m).polygon([(round(x), round(y)) for x, y in pts], fill=255)
    return np.array(m) > 0


def mask_ellipse(cx, cy, rx, ry):
    m = Image.new("L", (W, H), 0)
    ImageDraw.Draw(m).ellipse([round(cx - rx), round(cy - ry), round(cx + rx), round(cy + ry)], fill=255)
    return np.array(m) > 0


def mask_line(a, b, width):
    m = Image.new("L", (W, H), 0)
    ImageDraw.Draw(m).line([(round(a[0]), round(a[1])), (round(b[0]), round(b[1]))], fill=255, width=max(1, round(width)))
    return np.array(m) > 0


def limb(a, b, wa, wb):
    ang = math.atan2(b[1] - a[1], b[0] - a[0]) + math.pi / 2
    dx, dy = math.cos(ang), math.sin(ang)
    return mask_poly([(a[0] + dx * wa, a[1] + dy * wa), (b[0] + dx * wb, b[1] + dy * wb),
                      (b[0] - dx * wb, b[1] - dy * wb), (a[0] - dx * wa, a[1] - dy * wa)]) | mask_ellipse(b[0], b[1], wb * 0.9, wb * 0.9)


def shift(m, dx, dy):
    """out[y, x] = m[y - dy, x - dx] (outside = False)."""
    out = np.zeros_like(m)
    ys = slice(max(dy, 0), H + min(dy, 0))
    xs = slice(max(dx, 0), W + min(dx, 0))
    ys2 = slice(max(-dy, 0), H + min(-dy, 0))
    xs2 = slice(max(-dx, 0), W + min(-dx, 0))
    out[ys, xs] = m[ys2, xs2]
    return out


def ring(m):
    d = m | shift(m, 1, 0) | shift(m, -1, 0) | shift(m, 0, 1) | shift(m, 0, -1)
    return d & ~m


class Canvas:
    def __init__(self):
        self.px = np.zeros((H, W, 4), dtype=np.uint8)

    @property
    def solid(self):
        return self.px[:, :, 3] > 0

    def put(self, m, color):
        self.px[m] = color

    def part(self, m, shades, line=True, shade=True):
        """Shade a part (light top-left, dark bottom-right) and lay it down."""
        if not m.any():
            return
        light, mid, dark = shades
        if line:
            # a thin line where this part covers something already drawn
            r = ring(m) & self.solid
            self.px[r] = tuple(int(c * 0.45) for c in dark[:3]) + (255,)
        self.px[m] = mid
        if shade:
            sh = m & (~shift(m, -1, 0) | ~shift(m, -2, 0) | ~shift(m, 0, -2))
            hl = m & (~shift(m, 1, 0) | ~shift(m, 0, 1)) & ~sh
            self.px[sh] = dark
            self.px[hl] = light

    def dot(self, x, y, color):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < W and 0 <= y < H:
            self.px[y, x] = color

    def outline(self):
        r = ring(self.solid)
        self.px[r] = OUT_INK

    def image(self):
        return Image.fromarray(self.px, "RGBA")


def pt(o, ang, ln):
    return (o[0] + math.cos(ang) * ln, o[1] + math.sin(ang) * ln)


# ------------------------------------------------------------ the figure

def hero(spec, pose):
    c = Canvas()
    cx = 46 + pose.get("dx", 0)
    bob = pose.get("bob", 0)
    lean = pose.get("lean", 0)
    hip = (cx + lean * 0.3, G - 15 + bob)
    neck = (cx + lean, G - 28 + bob)
    head = (neck[0] - 1, neck[1] - 8)
    P = spec

    # cape (behind)
    if P.get("cape"):
        fl = pose.get("cape", 0.5)
        sx = neck[0] + 2
        cape = mask_poly([(sx - 3, neck[1] + 1), (sx + 4, neck[1]), (sx + 8 + fl * 9, G - 6 + bob * 0.5),
                          (sx + 3 + fl * 7, G - 3), (sx - 2 + fl * 2, G - 5)])
        c.part(cape, P["cape"])
        # a fold
        c.put(mask_line((sx + 2, neck[1] + 4), (sx + 4 + fl * 5, G - 6), 1) & cape, P["cape"][2])

    # back arm
    shb = (neck[0] + 3, neck[1] + 3)
    ba = pose.get("back_arm", math.radians(100))
    elb = pt(shb, ba, 6)
    hab = pt(elb, ba + pose.get("back_bend", -0.3), 5)
    c.part(limb(shb, elb, 2, 1.8), dark_ramp(P["sleeve"]))
    c.part(limb(elb, hab, 1.8, 1.5), dark_ramp(P["skin"]))

    # legs (back one darker), boots
    for side, key, kk in (("b", "leg_b", "knee_b"), ("a", "leg_a", "knee_a")):
        foot = (cx + pose.get(key, 0), G - pose.get(kk, 0))
        hp = (hip[0] + (2 if side == "b" else -2), hip[1])
        knee = ((hp[0] + foot[0]) / 2 - 1, (hp[1] + foot[1]) / 2 - pose.get(kk, 0) * 0.3)
        cloth = P["legs"] if side == "a" else dark_ramp(P["legs"])
        boot = P["boot"] if side == "a" else dark_ramp(P["boot"])
        c.part(limb(hp, knee, 2.6, 2.2), cloth)
        c.part(limb(knee, (foot[0], foot[1] - 3), 2.2, 2.2) | mask_poly([(foot[0] + 2, foot[1] - 5), (foot[0] - 5, foot[1] - 2), (foot[0] - 5, foot[1]), (foot[0] + 2, foot[1])]), boot)

    # torso
    t_top, t_bot = neck[1] + 1, hip[1] + 1
    tunic = mask_poly([(neck[0] - 5, t_top + 1), (neck[0] + 5, t_top), (hip[0] + 5, t_bot + 2), (hip[0] - 5, t_bot + 3)])
    c.part(tunic, P["cloth"])
    if P.get("armor"):
        plate = mask_poly([(neck[0] - 5, t_top + 1), (neck[0] + 4, t_top + 1), (hip[0] + 3, t_bot - 3), (hip[0] - 4, t_bot - 2)])
        c.part(plate, P["armor"])
        c.put(mask_line((neck[0] - 5, t_top + 1), (neck[0] + 4, t_top + 1), 1), P["trim"][1])
        c.dot(neck[0] - 3, t_top + 3, rgb("#ffffff"))
        c.dot(neck[0] - 3, t_top + 4, P["armor"][0])
    belt = mask_poly([(hip[0] - 5, t_bot - 2), (hip[0] + 5, t_bot - 3), (hip[0] + 5, t_bot - 1), (hip[0] - 5, t_bot)])
    c.part(belt, P["belt"], shade=False)
    c.put(mask_poly([(hip[0] - 2, t_bot - 3), (hip[0], t_bot - 3), (hip[0], t_bot - 1), (hip[0] - 2, t_bot - 1)]), P["trim"][0])
    if P.get("armor"):
        c.part(mask_ellipse(neck[0] - 6, t_top + 2, 2.6, 2.3), P["armor"])   # pauldron

    # head
    hx, hy = head
    c.part(mask_ellipse(hx, hy, 6.2, 6.6), P["skin"])
    c.part(mask_ellipse(hx + 3, hy + 1, 1.4, 1.8), P["skin"], shade=False)   # ear
    face(c, P, hx, hy, pose)
    hair(c, P, hx, hy)

    # front arm and the thing in the hand
    sh = (neck[0] - 6, neck[1] + 4)
    fa = pose.get("arm", math.radians(110))
    el = pt(sh, fa, 6)
    hand = pt(el, fa + pose.get("bend", 0.5), 5)
    wa = pose.get("weapon_ang", fa + pose.get("bend", 0.5))
    weapon(c, P, hand, wa, pose)
    c.part(limb(sh, el, 2.2, 2), P["sleeve"])
    c.part(limb(el, hand, 2, 1.7), P["skin"])
    c.part(mask_ellipse(hand[0], hand[1], 1.6, 1.6), P["glove"], shade=False)

    if pose.get("smear"):
        smear(c, cx, pose["smear"])
    c.outline()
    if pose.get("glint"):
        glint(c, pose["glint"])
    return c.image()


def dark_ramp(r):
    return [r[1], r[2], tuple(int(v * 0.7) for v in r[2][:3]) + (255,)]


def face(c, P, hx, hy, pose):
    skin_d = P["skin"][2]
    eye = pose.get("eye", "open")
    ex, ey = hx - 3, hy
    if eye == "shut":
        c.dot(ex - 1, ey, OUT_INK); c.dot(ex, ey + 1, OUT_INK); c.dot(ex + 1, ey, OUT_INK)
    else:
        c.dot(ex - 1, ey - 1, OUT_INK); c.dot(ex, ey - 1, OUT_INK)
        c.dot(ex - 1, ey, P["eye"]); c.dot(ex, ey, rgb("#ffffff"))
        c.dot(ex - 1, ey + 1, P["eye"]); c.dot(ex, ey + 1, P["eye"])
    # brow
    b = pose.get("brow", 0)
    c.dot(ex - 2, ey - 2 + (1 if b > 2 else 0), OUT_INK); c.dot(ex - 1, ey - 2, OUT_INK); c.dot(ex, ey - 3 + (1 if b > 2 else 0), OUT_INK)
    # nose and cheek
    c.dot(hx - 6, hy + 1, skin_d)
    c.dot(hx - 1, hy + 2, P.get("blush", P["skin"][1]))
    m = pose.get("mouth", "flat")
    if m == "open":
        c.dot(hx - 4, hy + 3, OUT_INK); c.dot(hx - 3, hy + 3, OUT_INK)
        c.dot(hx - 4, hy + 4, rgb("#a03040")); c.dot(hx - 3, hy + 4, OUT_INK)
    elif m == "smile":
        c.dot(hx - 5, hy + 3, OUT_INK); c.dot(hx - 4, hy + 4, OUT_INK); c.dot(hx - 3, hy + 4, OUT_INK)
    else:
        c.dot(hx - 4, hy + 4, skin_d); c.dot(hx - 3, hy + 4, skin_d)


def hair(c, P, hx, hy):
    st = P["hair_style"]
    if st == "spiky":
        spikes = [(hx - 7, hy - 1), (hx - 10, hy - 6), (hx - 5, hy - 6), (hx - 7, hy - 12), (hx - 1, hy - 8),
                  (hx + 1, hy - 14), (hx + 3, hy - 8), (hx + 9, hy - 11), (hx + 7, hy - 4), (hx + 11, hy - 2),
                  (hx + 7, hy + 1), (hx + 8, hy + 5), (hx + 4, hy + 2), (hx + 2, hy - 3), (hx - 4, hy - 4)]
        c.part(mask_poly(spikes), P["hair"])
        c.put(mask_line((hx - 6, hy - 4), (hx + 5, hy - 5), 1), P["trim"][1])     # headband
        c.dot(hx - 4, hy - 4, P["trim"][0])
        c.dot(hx + 6, hy - 4, P["trim"][2]); c.dot(hx + 7, hy - 3, P["trim"][1])  # band tails
        c.dot(hx + 8, hy - 2, P["trim"][1])
    elif st == "hat":
        c.part(mask_poly([(hx, hy - 4), (hx + 7, hy - 3), (hx + 8, hy + 8), (hx + 3, hy + 7), (hx + 1, hy + 1)]), P["hair"])   # long hair, back
        c.part(mask_poly([(hx - 6, hy - 4), (hx - 1, hy - 5), (hx - 3, hy - 1), (hx - 6, hy - 1)]), P["hair"], shade=False)  # bangs
        c.part(mask_poly([(hx - 11, hy - 4), (hx + 10, hy - 5), (hx + 8, hy - 2), (hx - 9, hy - 1)]), P["hat"])            # brim
        c.part(mask_poly([(hx - 6, hy - 4), (hx + 1, hy - 19), (hx + 5, hy - 21), (hx + 9, hy - 16), (hx + 6, hy - 4)]), P["hat"])
        c.put(mask_line((hx - 6, hy - 5), (hx + 6, hy - 5), 1), P["trim"][1])
        c.dot(hx + 5, hy - 21, P["trim"][0])
    else:  # cap
        c.part(mask_poly([(hx - 5, hy - 2), (hx - 4, hy - 5), (hx + 6, hy - 5), (hx + 7, hy + 3), (hx + 3, hy + 1)]), P["hair"])
        c.part(mask_poly([(hx - 6, hy - 3), (hx - 4, hy - 9), (hx + 5, hy - 9), (hx + 7, hy - 3)]), P["hat"])
        c.part(mask_poly([(hx - 6, hy - 4), (hx - 12, hy - 3), (hx - 6, hy - 2)]), dark_ramp(P["hat"]), shade=False)


def weapon(c, P, hand, wa, pose):
    k = P.get("weapon")
    if k == "sword":
        base = pt(hand, wa, 2)
        tip = pt(hand, wa, 24)
        ang = wa + math.pi / 2
        dx, dy = math.cos(ang) * 1.6, math.sin(ang) * 1.6
        blade = mask_poly([(base[0] + dx, base[1] + dy), (tip[0] + dx, tip[1] + dy), pt(tip, wa, 3), (tip[0] - dx, tip[1] - dy), (base[0] - dx, base[1] - dy)])
        c.part(blade, P["blade"])
        c.put(mask_line(base, tip, 1), P["blade"][0])
        ga, gb = pt(hand, ang, 3.5), pt(hand, ang + math.pi, 3.5)
        c.part(mask_line(ga, gb, 2), P["trim"], shade=False)
        c.put(mask_line(hand, pt(hand, wa + math.pi, 3), 2), P["belt"][1])
        pm = pt(hand, wa + math.pi, 4)
        c.dot(pm[0], pm[1], P["trim"][0])
    elif k == "staff":
        sa = pose.get("staff_ang", wa if wa < 0 else math.radians(-96))
        top = pt(hand, sa, 27)
        bot = pt(hand, sa + math.pi, 12)
        c.part(mask_line(bot, top, 2), P["wood"], shade=False)
        c.part(mask_ellipse(top[0], top[1], 2.8, 2.8), P["orb"])
        c.dot(top[0] - 1, top[1] - 1, rgb("#ffffff"))
    elif k == "bag":
        c.part(mask_ellipse(hand[0], hand[1] + 4, 3.5, 3.8), P["bag"])
        c.dot(hand[0], hand[1] + 1, P["bag"][2])
        c.dot(hand[0] - 1, hand[1] + 4, P["trim"][0])  # a coin peeking out


def smear(c, cx, kind):
    """The white swoosh of a fast swing (pixel-art smear frame)."""
    pts_o, pts_i = [], []
    a0, a1 = (-150, -20) if kind == "high" else (-170, 10)
    for a in range(a0, a1 + 1, 8):
        r = math.radians(a)
        pts_o.append((cx - 14 + math.cos(r) * 26, G - 26 + math.sin(r) * 22))
    for a in range(a1, a0 - 1, -8):
        r = math.radians(a)
        pts_i.append((cx - 14 + math.cos(r) * 21, G - 26 + math.sin(r) * 17))
    m = mask_poly(pts_o + pts_i)
    c.px[m & ~c.solid] = rgb("#ffffff")
    c.px[ring(m) & ~c.solid & ~m] = rgb("#bfe0ff")


def glint(c, at):
    x, y = at
    for d in range(-3, 4):
        c.dot(x + d, y, rgb("#ffffff"))
        c.dot(x, y + d, rgb("#ffffff"))
    c.dot(x, y, rgb("#fff6b0"))


# ------------------------------------------------------------ the cast

BRAND = {
    "skin": ramp("#ffd8b0", "#f0b088", "#c07858"), "hair": ramp("#ffc050", "#f07820", "#a84018"),
    "armor": ramp("#e8f0ff", "#a8b8d8", "#687898"), "trim": ramp("#fff0a0", "#e8b030", "#a06818"),
    "cloth": ramp("#6878e0", "#4048b0", "#282870"), "sleeve": ramp("#6878e0", "#4048b0", "#282870"),
    "legs": ramp("#6878e0", "#4048b0", "#282870"), "boot": ramp("#b07848", "#784828", "#482818"),
    "cape": ramp("#ff6858", "#d02c30", "#801828"), "belt": ramp("#a06838", "#704020", "#402010"),
    "glove": ramp("#b07848", "#784828", "#482818"), "blade": ramp("#ffffff", "#c8d8f0", "#7888a8"),
    "eye": rgb("#2858c8"), "weapon": "sword", "hair_style": "spiky"}
MIRA = {
    "skin": ramp("#e0a880", "#b87850", "#804830"), "hair": ramp("#504070", "#302048", "#180c28"),
    "armor": None, "trim": ramp("#fff0a0", "#e8b030", "#a06818"),
    "cloth": ramp("#a060e0", "#7038b0", "#40207a"), "sleeve": ramp("#a060e0", "#7038b0", "#40207a"),
    "legs": ramp("#6a3a98", "#4a2470", "#2a1240"), "boot": ramp("#806070", "#504050", "#302030"),
    "cape": ramp("#6848b8", "#40288a", "#281858"), "belt": ramp("#e8b030", "#a06818", "#603808"),
    "glove": ramp("#e0a880", "#b87850", "#804830"), "hat": ramp("#9058d0", "#6030a0", "#381868"),
    "wood": ramp("#c08850", "#885028", "#503018"), "orb": ramp("#e8ffff", "#70d8f8", "#2888c8"),
    "eye": rgb("#803818"), "weapon": "staff", "hair_style": "hat"}
TEMP = {
    "skin": ramp("#ffe0c0", "#e8b890", "#b88060"), "hair": ramp("#b08050", "#805030", "#503018"),
    "armor": None, "trim": ramp("#fff0a0", "#e8b030", "#a06818"),
    "cloth": ramp("#88d070", "#50a048", "#2c6830"), "sleeve": ramp("#88d070", "#50a048", "#2c6830"),
    "legs": ramp("#a09080", "#706050", "#403830"), "boot": ramp("#a07850", "#704828", "#402818"),
    "cape": None, "belt": ramp("#a06838", "#704020", "#402010"),
    "glove": ramp("#ffe0c0", "#e8b890", "#b88060"), "hat": ramp("#ff7050", "#d04030", "#882020"),
    "bag": ramp("#e8c890", "#b89050", "#786030"),
    "eye": rgb("#306030"), "weapon": "bag", "hair_style": "cap"}

R = math.radians
POSES = {
    "idle": [dict(bob=0, arm=R(100), bend=-0.9, cape=0.4, leg_a=-3, leg_b=3),
             dict(bob=0, arm=R(101), bend=-0.88, cape=0.5, leg_a=-3, leg_b=3),
             dict(bob=1, arm=R(103), bend=-0.85, cape=0.6, leg_a=-3, leg_b=3),
             dict(bob=1, arm=R(102), bend=-0.88, cape=0.5, leg_a=-3, leg_b=3, eye="shut")],
    "walk": [dict(leg_a=-6, leg_b=5, bob=0, arm=R(80), bend=-0.6, back_arm=R(125), cape=0.8, lean=-1),
             dict(leg_a=-3, leg_b=3, knee_b=2, bob=-1, arm=R(90), bend=-0.65, back_arm=R(110), cape=0.95, lean=-1),
             dict(leg_a=0, leg_b=0, knee_b=4, bob=-1, arm=R(100), bend=-0.7, back_arm=R(95), cape=1.0, lean=-1),
             dict(leg_a=5, leg_b=-6, bob=0, arm=R(115), bend=-0.8, back_arm=R(70), cape=0.8, lean=-1),
             dict(leg_a=3, leg_b=-3, knee_a=2, bob=-1, arm=R(105), bend=-0.75, back_arm=R(85), cape=0.95, lean=-1),
             dict(leg_a=0, leg_b=0, knee_a=4, bob=-1, arm=R(95), bend=-0.7, back_arm=R(100), cape=1.0, lean=-1)],
    "slash": [dict(leg_a=-2, leg_b=5, bob=1, lean=2, arm=R(-40), bend=-0.9, cape=0.3, brow=3),            # anticipation
              dict(leg_a=-3, leg_b=6, bob=0, lean=3, arm=R(-75), bend=-0.7, cape=0.4, brow=3),            # raised
              dict(leg_a=-9, leg_b=6, bob=2, lean=-4, arm=R(200), bend=0.1, cape=1.2, mouth="open", brow=4, smear="high"),  # swing
              dict(leg_a=-10, leg_b=7, bob=3, lean=-5, arm=R(150), bend=0.6, cape=1.4, mouth="open", brow=4),  # impact
              dict(leg_a=-10, leg_b=7, bob=3, lean=-4, arm=R(140), bend=0.8, cape=1.2, brow=3),
              dict(leg_a=-6, leg_b=5, bob=1, lean=-1, arm=R(115), bend=-0.2, cape=0.8)],                 # recover
    "win": [dict(leg_a=-3, leg_b=3, bob=0, arm=R(-80), bend=-0.1, cape=0.7, mouth="smile", eye="shut", back_arm=R(60)),
            dict(leg_a=-3, leg_b=3, bob=-1, arm=R(-82), bend=-0.1, cape=0.9, mouth="smile", eye="shut", back_arm=R(60)),
            dict(leg_a=-3, leg_b=3, bob=-2, arm=R(-84), bend=-0.1, cape=1.0, mouth="smile", eye="shut", back_arm=R(55), glint=True),
            dict(leg_a=-3, leg_b=3, bob=-1, arm=R(-82), bend=-0.1, cape=0.9, mouth="smile", eye="shut", back_arm=R(60))],
}
FPS = {"idle": 4, "walk": 10, "slash": 14, "win": 6}


def frames(spec, pose_name):
    out = []
    for p in POSES[pose_name]:
        p = dict(p)
        if p.get("glint") is True:
            # the sword tip of this pose
            cx = 46
            neck = (cx, G - 28 + p.get("bob", 0))
            sh = (neck[0] - 6, neck[1] + 4)
            el = pt(sh, p["arm"], 6)
            hand = pt(el, p["arm"] + p["bend"], 5)
            if spec.get("weapon") == "sword":
                p["glint"] = pt(hand, p["arm"] + p["bend"], 24)
            elif spec.get("weapon") == "staff":
                p["glint"] = pt(hand, p["arm"] + p["bend"], 27)
            else:
                p["glint"] = None
            if p["glint"] is None:
                p.pop("glint")
        out.append(hero(spec, p))
    return out


# ------------------------------------------------------------ Novecento, plainer

GOB = {"skin": ramp("#b8c890", "#8ca068", "#5c7048"), "cap": ramp("#7890c8", "#4c64a0", "#2c3c68"),
       "shirt": ramp("#d8c098", "#b09870", "#786448"), "trousers": ramp("#8c7058", "#645040", "#403020")}


def goblin(blink=False, talk=False, bob=0):
    """Pixel Novecento: less shading (2 tones), no highlights, chunkier."""
    c = Canvas()
    cx, g = 40, G
    two = lambda r: [r[1], r[1], r[2]]
    for dx in (-4, 4):
        c.part(mask_poly([(cx + dx - 3, g), (cx + dx - 3, g - 8), (cx + dx + 3, g - 8), (cx + dx + 3, g)]), two(GOB["trousers"]))
    c.part(mask_poly([(cx - 9, g - 7), (cx - 8, g - 24 + bob), (cx + 8, g - 24 + bob), (cx + 9, g - 7)]), two(GOB["shirt"]))
    c.put(mask_line((cx - 1, g - 22 + bob), (cx - 1, g - 9), 1), GOB["shirt"][2])          # buttons line
    hy = g - 33 + bob
    for side in (-1, 1):                                                                    # big ears
        c.part(mask_poly([(cx + side * 6, hy - 2), (cx + side * 16, hy - 6), (cx + side * 7, hy + 3)]), two(GOB["skin"]))
    c.part(mask_ellipse(cx, hy, 7.5, 8), two(GOB["skin"]))
    c.part(mask_poly([(cx - 1, hy), (cx - 6, hy + 4), (cx - 1, hy + 5)]), two(GOB["skin"]))  # nose
    c.part(mask_poly([(cx - 8, hy - 5), (cx - 7, hy - 11), (cx + 7, hy - 11), (cx + 8, hy - 5)]), two(GOB["cap"]))
    c.part(mask_poly([(cx - 8, hy - 6), (cx - 14, hy - 5), (cx - 8, hy - 4)]), two(GOB["cap"]), shade=False)
    for ex in (cx - 4, cx + 3):
        if blink:
            c.dot(ex, hy - 1, OUT_INK); c.dot(ex + 1, hy - 1, OUT_INK)
        else:
            c.dot(ex, hy - 2, OUT_INK); c.dot(ex, hy - 1, OUT_INK)
        c.dot(ex - 1, hy - 3, OUT_INK); c.dot(ex + 1, hy - 4 + (1 if ex > cx else 0), OUT_INK)   # tired brows
    if talk:
        c.put(mask_poly([(cx - 3, hy + 5), (cx + 2, hy + 5), (cx + 1, hy + 7), (cx - 2, hy + 7)]), rgb("#5a2830"))
    else:
        c.put(mask_line((cx - 3, hy + 6), (cx + 2, hy + 6), 1), OUT_INK)
    c.outline()
    return c.image()


def goblin_frames():
    return [goblin(), goblin(), goblin(bob=1), goblin(blink=True)]
