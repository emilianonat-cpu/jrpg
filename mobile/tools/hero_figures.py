"""The Heroes' bodies, drawn with a clean still line (they don't boil).

One parametric figure, posed by numbers: every pose of Brand, Mira and Temp
is the same drawing with different angles. Facing left (toward the mobs).
Used by make_g1_art.py. Still placeholders: hand drawings replace them id by id.
"""
import math

INK = (42, 37, 34, 255)


def _pt(o, ang, ln):
    return (o[0] + math.cos(ang) * ln, o[1] + math.sin(ang) * ln)


def _limb(p, a, b, wa, wb, fill, width=3):
    """A tapered limb from a to b."""
    ang = math.atan2(b[1] - a[1], b[0] - a[0]) + math.pi / 2
    dx, dy = math.cos(ang), math.sin(ang)
    p.poly([(a[0] + dx * wa, a[1] + dy * wa), (b[0] + dx * wb, b[1] + dy * wb),
            (b[0] - dx * wb, b[1] - dy * wb), (a[0] - dx * wa, a[1] - dy * wa)], fill, INK, width)


def shade(c, k=0.78):
    return tuple(int(v * k) for v in c[:3]) + (255,)


def light(c, k=1.18):
    return tuple(min(255, int(v * k)) for v in c[:3]) + (255,)


def figure(p, w, h, spec, pose):
    """spec: colours and kit. pose: leg_a/leg_b (foot x offsets), knee_a/knee_b (lift),
    bob, lean, arm (front arm angle, radians; 0 = pointing left... in screen space),
    back_arm, weapon_ang (relative), cape (flow amount), mouth ('flat'|'open'|'smile'), eye ('open'|'shut')."""
    cx = w * 0.5 + pose.get("dx", 0)
    g = h - 6
    bob = pose.get("bob", 0)
    lean = pose.get("lean", 0)
    hip = (cx + lean * 0.3, g - 82 + bob)
    neck = (cx + lean, g - 150 + bob)
    head = (neck[0] - 2, neck[1] - 26)
    skin, hair, armor, trim, cloth, boot, cape_c = (spec[k] for k in ("skin", "hair", "armor", "trim", "cloth", "boot", "cape"))

    # cape, behind everything
    if cape_c:
        fl = pose.get("cape", 0.5)
        sx = neck[0] + 6
        p.poly([(sx - 8, neck[1] + 4), (sx + 14, neck[1] + 2), (sx + 30 + fl * 40, g - 30 + bob * 0.5),
                (sx + 10 + fl * 30, g - 18), (sx - 6 + fl * 10, g - 26)], cape_c, INK, 3)
        p.line([(sx + 6, neck[1] + 12), (sx + 14 + fl * 22, g - 30)], shade(cape_c), 3)

    # back arm (behind the torso)
    sh_b = (neck[0] + 12, neck[1] + 14)
    ba = pose.get("back_arm", math.radians(100))
    el_b = _pt(sh_b, ba, 28)
    ha_b = _pt(el_b, ba + pose.get("back_bend", -0.3), 26)
    _limb(p, sh_b, el_b, 8, 7, shade(spec.get("sleeve", cloth)))
    _limb(p, el_b, ha_b, 7, 6, shade(skin))

    # legs: back one first, darker
    for side, key, kk, col in (("b", "leg_b", "knee_b", shade(cloth)), ("a", "leg_a", "knee_a", cloth)):
        foot = (cx + pose.get(key, 0), g - pose.get(kk, 0))
        hp = (hip[0] + (6 if side == "b" else -6), hip[1])
        knee = ((hp[0] + foot[0]) / 2 - 6, (hp[1] + foot[1]) / 2 - pose.get(kk, 0) * 0.3)
        _limb(p, hp, knee, 11, 9, col)
        _limb(p, knee, (foot[0], foot[1] - 10), 9, 9, shade(boot, 1.0 if side == "a" else 0.8))
        p.poly([(foot[0] + 6, foot[1] - 18), (foot[0] - 18, foot[1] - 8), (foot[0] - 20, foot[1]), (foot[0] + 10, foot[1]), (foot[0] + 10, foot[1] - 16)],
               shade(boot, 1.0 if side == "a" else 0.8), INK, 3)

    # torso: tunic, then armour plate, belt
    t_top, t_bot = neck[1] + 4, hip[1] + 6
    p.poly([(neck[0] - 20, t_top + 4), (neck[0] + 22, t_top + 2), (hip[0] + 20, t_bot + 10), (hip[0] - 22, t_bot + 12)], cloth, INK, 3)
    if armor:
        p.poly([(neck[0] - 19, t_top + 6), (neck[0] + 18, t_top + 4), (hip[0] + 14, t_bot - 14), (hip[0] - 16, t_bot - 12)], armor, INK, 3)
        p.poly([(neck[0] + 6, t_top + 8), (neck[0] + 16, t_top + 6), (hip[0] + 12, t_bot - 16), (hip[0] + 2, t_bot - 14)], shade(armor), None)
        p.poly([(neck[0] - 12, t_top + 12), (neck[0] - 4, t_top + 12), (neck[0] - 10, t_top + 34)], light(armor, 1.35), None)
        p.line([(neck[0] - 19, t_top + 6), (neck[0] + 18, t_top + 4)], trim, 4, amt=0)
        p.oval(neck[0] - 30, t_top + 10, 12, 11, armor, INK, 3)   # pauldron
        p.line([(neck[0] - 40, t_top + 12), (neck[0] - 20, t_top + 16)], trim, 3, amt=0)
    p.poly([(hip[0] - 20, t_bot - 12), (hip[0] + 18, t_bot - 14), (hip[0] + 18, t_bot - 4), (hip[0] - 20, t_bot - 2)], spec.get("belt", (90, 60, 40, 255)), INK, 2)
    p.poly([(hip[0] - 6, t_bot - 13), (hip[0] + 4, t_bot - 13), (hip[0] + 4, t_bot - 3), (hip[0] - 6, t_bot - 3)], trim, INK, 2)

    # head
    p.poly([(neck[0] - 6, neck[1] + 6), (neck[0] - 6, neck[1] - 8), (neck[0] + 6, neck[1] - 8), (neck[0] + 6, neck[1] + 6)], shade(skin), INK, 2)
    hx, hy = head
    p.oval(hx, hy, 23, 25, skin, INK, 3)
    p.poly([(hx + 6, hy - 18), (hx + 22, hy - 6), (hx + 20, hy + 12), (hx + 8, hy + 22)], shade(skin, 0.88), None)
    p.oval(hx + 12, hy + 2, 6, 8, skin, INK, 2)                          # ear
    # face (looking left)
    if pose.get("eye", "open") == "shut":
        p.line([(hx - 16, hy - 2), (hx - 6, hy)], INK, 3)
    else:
        p.poly([(hx - 17, hy - 6), (hx - 6, hy - 7), (hx - 6, hy + 4), (hx - 16, hy + 4)], (250, 250, 250, 255), INK, 2)
        p.poly([(hx - 15, hy - 5), (hx - 10, hy - 5), (hx - 10, hy + 3), (hx - 15, hy + 3)], spec.get("eye", (40, 90, 160, 255)), None)
        p.poly([(hx - 14, hy - 4), (hx - 12, hy - 4), (hx - 12, hy - 2), (hx - 14, hy - 2)], (255, 255, 255, 255), None)
    p.line([(hx - 19, hy - 12), (hx - 4, hy - 10 + pose.get("brow", 0))], INK, 3)
    m = pose.get("mouth", "flat")
    if m == "open":
        p.poly([(hx - 16, hy + 11), (hx - 6, hy + 10), (hx - 9, hy + 17), (hx - 15, hy + 16)], (120, 40, 40, 255), INK, 2)
    elif m == "smile":
        p.line([(hx - 17, hy + 10), (hx - 11, hy + 14), (hx - 5, hy + 11)], INK, 2)
    else:
        p.line([(hx - 16, hy + 12), (hx - 7, hy + 12)], INK, 2)
    p.line([(hx - 22, hy - 2), (hx - 26, hy + 5), (hx - 21, hy + 6)], INK, 2)   # nose

    # hair
    style = spec.get("hair_style", "spiky")
    if style == "spiky":
        spikes = [(hx - 26, hy - 6), (hx - 34, hy - 26), (hx - 14, hy - 22), (hx - 18, hy - 46), (hx - 2, hy - 28),
                  (hx + 6, hy - 52), (hx + 12, hy - 26), (hx + 30, hy - 40), (hx + 24, hy - 14), (hx + 38, hy - 10),
                  (hx + 22, hy + 6), (hx + 26, hy + 20), (hx + 14, hy + 10), (hx + 10, hy - 12), (hx - 10, hy - 14)]
        p.poly(spikes, hair, INK, 3)
        p.line([(hx - 2, hy - 30), (hx + 8, hy - 44)], light(hair, 1.3), 3)
        p.line([(hx - 20, hy - 15), (hx + 20, hy - 18)], spec["trim"], 4)     # headband
    elif style == "hat":
        p.poly([(hx + 2, hy - 14), (hx + 28, hy - 6), (hx + 32, hy + 36), (hx + 14, hy + 28), (hx + 4, hy + 4)], hair, INK, 3)
        p.poly([(hx - 24, hy - 12), (hx - 4, hy - 14), (hx - 10, hy - 4), (hx - 22, hy - 2)], hair, INK, 2)
        p.poly([(hx - 40, hy - 14), (hx + 40, hy - 16), (hx + 30, hy - 8), (hx - 30, hy - 6)], spec["hat"], INK, 3)
        p.poly([(hx - 22, hy - 14), (hx + 6, hy - 74), (hx + 36, hy - 58), (hx + 22, hy - 14)], spec["hat"], INK, 3)
        p.line([(hx - 20, hy - 18), (hx + 22, hy - 18)], spec["trim"], 4)
    else:  # cap: Temp, the newest
        p.poly([(hx - 22, hy - 4), (hx - 20, hy - 20), (hx + 22, hy - 20), (hx + 24, hy + 10), (hx + 14, hy + 4)], hair, INK, 3)
        p.poly([(hx - 24, hy - 12), (hx - 18, hy - 32), (hx + 20, hy - 32), (hx + 24, hy - 12)], spec["hat"], INK, 3)
        p.poly([(hx - 24, hy - 14), (hx - 46, hy - 10), (hx - 22, hy - 6)], shade(spec["hat"]), INK, 3)

    # front arm with weapon
    sh = (neck[0] - 26, neck[1] + 16)
    fa = pose.get("arm", math.radians(110))
    el = _pt(sh, fa, 30)
    hand = _pt(el, fa + pose.get("bend", 0.5), 28)
    wa = pose.get("weapon_ang", fa + pose.get("bend", 0.5))
    kind = spec.get("weapon")
    if kind == "sword":
        tip = _pt(hand, wa, 120)
        guard_a, guard_b = _pt(hand, wa + math.pi / 2, 14), _pt(hand, wa - math.pi / 2, 14)
        bl = _pt(hand, wa, 12)
        ang = wa + math.pi / 2
        dx, dy = math.cos(ang) * 7, math.sin(ang) * 7
        p.poly([(bl[0] + dx, bl[1] + dy), (tip[0] + dx * 0.6, tip[1] + dy * 0.6), _pt(tip, wa, 16), (tip[0] - dx * 0.6, tip[1] - dy * 0.6), (bl[0] - dx, bl[1] - dy)],
               (226, 232, 240, 255), INK, 3)
        p.line([bl, tip], (170, 180, 200, 255), 2)
        p.line([guard_a, guard_b], spec["trim"], 7)
        p.line([_pt(hand, wa + math.pi, 14), hand], (90, 60, 40, 255), 6)
    elif kind == "staff":
        sa = pose.get("staff_ang", wa if wa < 0 else math.radians(-100))
        top = _pt(hand, sa, 110)
        bot = _pt(hand, sa + math.pi, 60)
        p.line([bot, top], (120, 84, 50, 255), 7)
        p.oval(top[0], top[1], 12, 12, spec.get("orb", (150, 220, 255, 255)), INK, 3)
        p.oval(top[0] - 3, top[1] - 3, 4, 4, (255, 255, 255, 255), None)
    elif kind == "bag":
        p.oval(hand[0], hand[1] + 22, 18, 20, (180, 150, 100, 255), INK, 3)
        p.line([hand, (hand[0], hand[1] + 6)], INK, 3)
    _limb(p, sh, el, 9, 8, spec.get("sleeve", cloth))
    _limb(p, el, hand, 8, 6, skin)
    p.oval(hand[0], hand[1], 7, 7, spec.get("glove", skin), INK, 2)


BRAND = {"skin": (241, 196, 160, 255), "hair": (226, 120, 48, 255), "armor": (150, 168, 196, 255), "trim": (232, 186, 74, 255),
         "cloth": (60, 72, 140, 255), "sleeve": (60, 72, 140, 255), "boot": (88, 58, 40, 255), "cape": (196, 52, 44, 255),
         "glove": (88, 58, 40, 255), "weapon": "sword", "hair_style": "spiky", "eye": (40, 110, 190, 255)}
MIRA = {"skin": (196, 140, 104, 255), "hair": (40, 32, 60, 255), "armor": None, "trim": (232, 186, 74, 255),
        "cloth": (110, 60, 150, 255), "sleeve": (110, 60, 150, 255), "boot": (60, 40, 50, 255), "cape": (70, 40, 110, 255),
        "hat": (80, 46, 120, 255), "weapon": "staff", "hair_style": "hat", "eye": (120, 60, 40, 255)}
TEMP = {"skin": (230, 186, 150, 255), "hair": (110, 80, 50, 255), "armor": None, "trim": (200, 200, 200, 255),
        "cloth": (90, 140, 90, 255), "sleeve": (90, 140, 90, 255), "boot": (90, 70, 50, 255), "cape": None,
        "hat": (200, 80, 60, 255), "weapon": "bag", "hair_style": "cap", "eye": (60, 100, 60, 255)}

R = math.radians
POSES = {
    # idle: two breaths
    "idle": [dict(bob=0, arm=R(100), bend=-0.9, cape=0.4, leg_a=-14, leg_b=12),
             dict(bob=2, arm=R(102), bend=-0.85, cape=0.5, leg_a=-14, leg_b=12)],
    # walk to the left, 4 frames
    "walk": [dict(leg_a=-24, leg_b=20, bob=0, arm=R(80), bend=-0.6, back_arm=R(120), cape=0.8, lean=-4),
             dict(leg_a=-4, leg_b=6, knee_b=14, bob=-3, arm=R(95), bend=-0.7, back_arm=R(100), cape=1.0, lean=-4),
             dict(leg_a=20, leg_b=-22, bob=0, arm=R(110), bend=-0.8, back_arm=R(70), cape=0.8, lean=-4),
             dict(leg_a=6, leg_b=-4, knee_a=14, bob=-3, arm=R(95), bend=-0.7, back_arm=R(100), cape=1.0, lean=-4)],
    # the attack: wind up, swing, follow through
    "slash": [dict(leg_a=-10, leg_b=22, bob=2, lean=8, arm=R(-60), bend=-0.6, cape=0.3, mouth="flat", brow=3),
              dict(leg_a=-40, leg_b=26, bob=8, lean=-16, arm=R(190), bend=0.2, cape=1.2, mouth="open", brow=4),
              dict(leg_a=-44, leg_b=28, bob=10, lean=-18, arm=R(130), bend=0.7, cape=1.4, mouth="flat", brow=4)],
    # victory: sword up, smile, eyes shut
    "win": [dict(leg_a=-12, leg_b=14, bob=-2, arm=R(-80), bend=-0.1, cape=0.7, mouth="smile", eye="shut", back_arm=R(60)),
            dict(leg_a=-12, leg_b=14, bob=-6, arm=R(-84), bend=-0.1, cape=0.9, mouth="smile", eye="shut", back_arm=R(60))],
}
