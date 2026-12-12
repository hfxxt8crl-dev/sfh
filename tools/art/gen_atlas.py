#!/usr/bin/env python3
"""Procedural art generator for Banner of Ashes (ink-silhouette style).
Outputs assets/atlas.png (+ raw RGBA for the desktop preview) and the UV tables for C++ preview and Swift."""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

S = 3                                  # supersampling
CELL, W, H = 128, 1024, 3968
INK = (34, 28, 26, 255); INK2 = (58, 48, 44, 255)
SKIN = (176, 128, 96, 255); METAL = (208, 212, 220, 255); WOOD = (122, 86, 52, 255); GOLD = (232, 200, 80, 255)
TEAM = [(201, 64, 47, 255), (62, 104, 152, 255)]
TEAMD = [(132, 38, 28, 255), (36, 64, 100, 255)]
TYPES = ["miner", "swordsman", "archer", "knight", "musketeer"]

def pol(p, L, a): return (p[0] + L * math.sin(a), p[1] + L * math.cos(a))   # a: 0=down, +=forward(+x), pi=up

class Cv:
    def __init__(s, w=CELL, h=CELL):
        s.w, s.h = w, h; s.im = Image.new("RGBA", (w * S, h * S), (0, 0, 0, 0)); s.d = ImageDraw.Draw(s.im)
    def dot(s, p, r, c): s.d.ellipse([(p[0] - r) * S, (p[1] - r) * S, (p[0] + r) * S, (p[1] + r) * S], fill=c)
    def line(s, a, b, w, c):
        s.d.line([(a[0] * S, a[1] * S), (b[0] * S, b[1] * S)], fill=c, width=max(1, int(w * S))); s.dot(a, w / 2, c); s.dot(b, w / 2, c)
    def chain(s, pts, w, c):
        for i in range(len(pts) - 1): s.line(pts[i], pts[i + 1], w, c)
    def poly(s, pts, c): s.d.polygon([(x * S, y * S) for x, y in pts], fill=c)
    def ell(s, cx, cy, rx, ry, c): s.d.ellipse([(cx - rx) * S, (cy - ry) * S, (cx + rx) * S, (cy + ry) * S], fill=c)
    def out(s): return s.im.resize((s.w, s.h), Image.LANCZOS)

def limb(cv, root, a1, a2, l1, l2, w, c):
    k = pol(root, l1, a1); e = pol(k, l2, a2); cv.chain([root, k, e], w, c); return e

def humanoid(cv, kind, team, frame, pal=None):
    T, TD = pal or (TEAM[team], TEAMD[team])
    walking = frame < 4; p = frame / 4.0; atk = frame - 4 if 4 <= frame <= 6 else None
    bob = 1.6 * abs(math.sin(2 * math.pi * p)) if (walking and frame > 0) else 0
    hip = (62, 78 + bob)
    # legs
    for side in (0, 1):
        if walking:
            ph = p + 0.5 * side; a = 0.55 * math.sin(2 * math.pi * ph) if frame > 0 else (0.18 if side else -0.18)
            bend = 0.8 * max(0.0, math.cos(2 * math.pi * ph)) if frame > 0 else 0.0
        else:
            a = (0.5 if side == 0 else -0.35) if atk is not None else (0.18 if side else -0.18); bend = 0.15
        foot = limb(cv, hip, a, a - bend, 21, 21, 6.5, INK)
        cv.ell(foot[0] + 3, foot[1] + 1, 5.5, 2.8, INK)
    lean = 3 if walking and frame > 0 else (6 if atk == 1 else 2)
    neck = (hip[0] + lean, hip[1] - 28)
    cv.line(hip, neck, 11, INK)
    cv.poly([(hip[0] - 5, hip[1] + 1), (hip[0] + 5, hip[1] + 1), (neck[0] + 5, neck[1] + 6), (neck[0] - 5, neck[1] + 6)], T)    # tabard
    cv.line((hip[0] - 5, hip[1] - 1), (hip[0] + 5, hip[1] - 1), 3, TD)                                                        # belt
    head = (neck[0] + 1, neck[1] - 9)
    cv.dot(head, 8, INK); cv.dot((head[0] + 3, head[1] + 1), 4.2, SKIN)
    sh = (neck[0], neck[1] + 5)
    # ---- per-kind arms / gear ----
    if kind == "miner":
        cv.poly([(head[0] - 8, head[1] - 1), (head[0] + 8, head[1] - 1), (head[0] + 5, head[1] - 9), (head[0] - 5, head[1] - 9)], GOLD)   # hard cap
        if atk is not None or frame == 7:
            seq = [(-2.4, -2.6), (1.4, 1.1), (1.0, 0.8)][atk if atk is not None else 1] if atk is not None else (-2.6, -2.8)
            hand = limb(cv, sh, seq[0], seq[1], 12, 12, 5.5, INK)
            ang = seq[1] + 0.2 if atk != 2 else 1.0
            tip = pol(hand, 26, ang); cv.line(hand, tip, 3.2, WOOD)
            cv.line(pol(tip, 7, ang + 1.57), pol(tip, 7, ang - 1.57), 4, METAL)
        else:
            hand = limb(cv, sh, 0.9, 1.2, 12, 12, 5.5, INK)
            tip = pol((sh[0] - 4, sh[1] - 4), 20, 2.3); cv.line((sh[0] - 4, sh[1] - 2), tip, 3.2, WOOD); cv.line(pol(tip, 7, 3.9), pol(tip, 7, 0.8), 4, METAL)
            cv.dot((sh[0] - 8, sh[1] + 12), 5, WOOD)                                     # ore sack
    elif kind == "swordsman":
        cv.d.pieslice([(head[0] - 9) * S, (head[1] - 10) * S, (head[0] + 9) * S, (head[1] + 6) * S], 180, 360, fill=METAL)             # open helm
        cv.line((head[0] - 8, head[1] - 4), (head[0] - 12, head[1] + 4), 3, T)                                                          # scarf tail
        back = limb(cv, sh, -0.3, 0.3, 11, 11, 5, INK); cv.dot((back[0] + 4, back[1]), 7.5, WOOD); cv.dot((back[0] + 4, back[1]), 3.2, TD)   # buckler
        seq = [(-2.2, -2.6, 2.8), (1.5, 1.7, 1.45), (1.0, 1.3, 1.9)][atk] if atk is not None else (0.9, 1.4, 2.3)
        hand = limb(cv, sh, seq[0], seq[1], 12, 12, 5.5, INK); tip = pol(hand, 30, seq[2]); cv.line(hand, tip, 3.6, METAL)
        cv.line(pol(hand, 4, seq[2] + 1.57), pol(hand, 4, seq[2] - 1.57), 5, WOOD)
        if atk == 1: cv.chain([pol(hand, 16, 2.3), pol(hand, 34, 2.0), pol(hand, 36, 1.2)], 1.6, (255, 255, 255, 150))               # slash arc
    elif kind == "archer":
        cv.poly([(head[0] - 9, head[1] + 1), (head[0] + 9, head[1] + 1), (head[0], head[1] - 13)], T)                                  # hood
        cv.dot((head[0] + 3, head[1] + 2), 4, SKIN)
        cv.poly([(neck[0] - 8, neck[1] + 6), (neck[0] - 18, neck[1] + 8), (neck[0] - 8, neck[1] + 20)], INK2)                          # quiver
        pull = {None: 0.0, 0: 1.0, 1: 0.0, 2: 0.2}[atk]
        fh = limb(cv, sh, 1.45, 1.57, 12, 12, 5, INK)                                                                                   # bow arm
        top, bot = (fh[0] + 2, fh[1] - 24), (fh[0] + 2, fh[1] + 24)
        cv.chain([top, (fh[0] + 9, fh[1] - 12), (fh[0] + 11, fh[1]), (fh[0] + 9, fh[1] + 12), bot], 2.6, WOOD)
        nock = (fh[0] - 13 * pull, fh[1]); cv.chain([top, nock, bot], 1.1, (230, 225, 210, 255))
        limb(cv, sh, 1.2 + pull * 0.6, 1.9 + pull * 0.4, 12, 12, 5, INK)
        if atk == 0: cv.line(nock, (fh[0] + 14, fh[1]), 1.6, WOOD)
        if atk == 1: cv.line((fh[0] + 16, fh[1]), (fh[0] + 36, fh[1]), 1.6, WOOD); cv.line((fh[0] + 36, fh[1]), (fh[0] + 32, fh[1] - 2), 1.6, METAL)
    elif kind == "musketeer":
        cv.ell(head[0], head[1] - 6, 14, 3.2, INK); cv.poly([(head[0] - 7, head[1] - 6), (head[0] + 7, head[1] - 6), (head[0] + 5, head[1] - 14), (head[0] - 5, head[1] - 14)], INK)
        cv.line((head[0] - 5, head[1] - 12), (head[0] - 15, head[1] - 20), 2.4, T)                                                      # plume
        cv.line((hip[0] - 6, hip[1] - 4), (hip[0] + 6, hip[1] - 4), 3, WOOD)                                                           # powder bandolier
        raise_ = {None: 0.0, 0: 0.5, 1: 1.0, 2: 0.3}[atk]
        hand = limb(cv, sh, 1.1 + raise_ * 0.4, 1.5 + raise_ * 0.1, 12, 12, 5, INK)
        stock = (hand[0] - 14, hand[1] + 6 - raise_ * 4); muzz = (hand[0] + 28, hand[1] - 3 - raise_ * 3)
        cv.line(stock, muzz, 3.6, WOOD); cv.line((hand[0] + 4, hand[1] - 2 - raise_ * 2), muzz, 2.2, METAL)
        limb(cv, sh, 0.9, 1.3 + raise_ * 0.3, 11, 11, 5, INK)
        if atk == 1:
            cv.dot((muzz[0] + 6, muzz[1]), 7, (255, 220, 110, 255)); cv.dot((muzz[0] + 5, muzz[1]), 3.5, (255, 255, 255, 255))
            for i, (dx, dy, r) in enumerate([(14, -4, 6), (22, -8, 5), (30, -12, 4)]): cv.dot((muzz[0] + dx, muzz[1] + dy), r, (205, 205, 205, 150))
        if atk == 2: cv.dot((muzz[0] + 6, muzz[1] - 8), 6, (205, 205, 205, 120))
    return dict(hip=hip, neck=neck, head=head, sh=sh, hand=locals().get('hand') or sh)

def knight(cv, team, frame, pal=None):
    T, TD = pal or (TEAM[team], TEAMD[team])
    walking = frame < 4; p = frame / 4.0; atk = frame - 4 if 4 <= frame <= 6 else None
    bob = 2.2 * abs(math.sin(2 * math.pi * p)) if (walking and frame > 0) else 0
    by = 82 + bob
    cv.ell(58, by, 31, 13, INK)                                                                                     # horse body
    cv.poly([(80, by - 8), (90, by - 30), (106, by - 22), (96, by + 2)], INK)                                     # neck
    cv.ell(104, by - 22, 11, 6.5, INK); cv.dot((109, by - 25), 1.6, (230, 230, 230, 255))                          # head + eye
    cv.poly([(94, by - 30), (96, by - 40), (100, by - 28)], INK); cv.chain([(88, by - 28), (82, by - 12)], 3, INK2)  # ear + mane
    cv.chain([(28, by - 4), (16, by + 10), (14, by + 24)], 4, INK)                                                  # tail
    for i, (x, off) in enumerate([(84, 0.0), (76, 0.5), (44, 0.25), (36, 0.75)]):
        a = 0.7 * math.sin(2 * math.pi * (p + off)) if (walking and frame > 0) else (0.12 * (1 if i % 2 else -1))
        k = pol((x, by + 8), 15, a); f = pol(k, 15, a - (0.6 * max(0, math.cos(2 * math.pi * (p + off))) if walking and frame > 0 else 0.1))
        cv.chain([(x, by + 8), k, f], 5, INK)
    cv.poly([(42, by - 12), (74, by - 12), (78, by + 12), (38, by + 12)], T)                                         # barding cloth
    cv.line((40, by - 12), (76, by - 12), 3, TD)
    hip = (56, by - 14); neck = (hip[0] + 3 + (4 if atk == 1 else 0), hip[1] - 27)
    cv.line((hip[0], hip[1] + 2), (hip[0] + 11, hip[1] + 14), 7, INK); cv.line(hip, neck, 12, INK)                  # leg + torso
    cv.poly([(hip[0] - 6, hip[1]), (hip[0] + 6, hip[1]), (neck[0] + 6, neck[1] + 5), (neck[0] - 6, neck[1] + 5)], METAL)  # plate cuirass
    cv.line((hip[0] - 6, hip[1] - 8), (hip[0] + 6, hip[1] - 8), 2, TD)
    head = (neck[0] + 1, neck[1] - 10)
    cv.dot(head, 9, METAL); cv.line((head[0] - 1, head[1] + 1), (head[0] + 8, head[1] + 1), 2.2, INK)               # helm + visor slit
    cv.line((head[0] - 4, head[1] - 8), (head[0] - 16, head[1] - 16), 4, T)                                         # plume
    sh = (neck[0], neck[1] + 5)
    seq = [(-2.5, -2.7, 2.9), (1.6, 1.5, 1.3), (1.0, 1.2, 1.8)][atk] if atk is not None else (0.8, 1.3, 2.0)
    hand = limb(cv, sh, seq[0], seq[1], 12, 12, 6, METAL); tip = pol(hand, 28, seq[2])
    cv.line(hand, tip, 3.4, WOOD); cv.dot(tip, 6, METAL)                                                            # mace
    if atk == 1: cv.chain([pol(hand, 18, 2.4), pol(hand, 34, 2.0), pol(hand, 36, 1.2)], 1.8, (255, 255, 255, 150))
    cv.chain([(sh[0] - 2, sh[1] + 2), (sh[0] - 8, sh[1] + 12)], 5, INK)
    return dict(hip=hip, neck=neck, head=head, sh=sh, hand=hand, tip=tip)

HC = [(232, 200, 80), (110, 150, 84), (236, 236, 242), (232, 134, 52), (64, 172, 140), (60, 172, 196), (142, 72, 172), (34, 26, 44)]
def hero(cv, hid, frame):
    """Dedicated hero art: a base figure (infantry or mounted) plus signature gear. Same art is used for both teams (the game tints the ring)."""
    A = HC[hid] + (255,); AD = tuple(int(c * 0.6) for c in HC[hid]) + (255,)
    if hid == 7: A, AD = (34, 26, 44, 255), (150, 34, 48, 255)
    if hid in (2, 5, 7): i = knight(cv, 0, frame, (A, AD))
    else: i = humanoid(cv, {0: "swordsman", 1: "musketeer", 3: "miner", 4: "swordsman", 6: "musketeer"}[hid], 0, frame, (A, AD))
    hip, neck, head, sh, hand = i["hip"], i["neck"], i["head"], i["sh"], i["hand"]
    atk = frame - 4 if 4 <= frame <= 6 else None
    if hid == 0:                                                                   # Dara: the banner on his back
        wave = 3 * math.sin(frame * 1.3); px = sh[0] - 7
        cv.line((px, sh[1] + 14), (px, sh[1] - 50), 2.4, WOOD)
        cv.poly([(px, sh[1] - 50), (px + 26 + wave, sh[1] - 44), (px + 18, sh[1] - 34), (px + 26 + wave, sh[1] - 24), (px, sh[1] - 22)], TEAM[0])
        cv.line((px + 2, sh[1] - 36), (px + 20, sh[1] - 36), 1.6, (232, 200, 80, 255)); cv.line((head[0] - 8, head[1] - 6), (head[0] + 8, head[1] - 6), 2.2, A)
    elif hid == 1:                                                                 # Rizgar: hooded fur cloak
        cv.poly([(sh[0] - 5, sh[1] - 2), (sh[0] - 20, sh[1] + 26), (sh[0] + 4, sh[1] + 30)], AD); cv.poly([(head[0] - 9, head[1] + 2), (head[0], head[1] - 14), (head[0] + 9, head[1] + 2)], AD)
        cv.dot((head[0] + 3, head[1] + 2), 4, SKIN); cv.line((sh[0] - 12, sh[1] + 20), (sh[0] - 2, sh[1] + 20), 3, A)
    elif hid == 2:                                                                 # Sorana: lance, white cape, tall plume
        tip = i["tip"]; dx, dy = tip[0] - hand[0], tip[1] - hand[1]; end = (hand[0] + dx * 2.4, hand[1] + dy * 2.4)
        cv.line(hand, end, 2.6, WOOD); cv.poly([end, (end[0] - 7 + dy * 0.1, end[1] - 3), (end[0] + 9, end[1] + 1)], METAL)
        cv.poly([(hip[0] - 8, hip[1] - 30), (hip[0] - 34, hip[1] + 6), (hip[0] - 18, hip[1] + 18)], A); cv.line((head[0] - 4, head[1] - 8), (head[0] - 22, head[1] - 24), 6, (190, 40, 40, 255))
    elif hid == 3:                                                                 # Halim: shoulder cannon + smith's apron
        cv.poly([(neck[0] - 7, neck[1] + 6), (neck[0] + 7, neck[1] + 6), (hip[0] + 8, hip[1] + 18), (hip[0] - 8, hip[1] + 18)], A)
        mz = (sh[0] + 28, sh[1] - 9); cv.line((sh[0] - 14, sh[1] - 2), mz, 10, INK2); cv.line((sh[0] + 14, sh[1] - 6), (sh[0] + 17, sh[1] - 7), 12, METAL)
        if atk == 1: cv.dot((mz[0] + 8, mz[1]), 9, (255, 220, 110, 255)); cv.dot((mz[0] + 7, mz[1]), 4.5, (255, 255, 255, 255))
        if atk == 2: cv.dot((mz[0] + 12, mz[1] - 10), 9, (205, 205, 205, 140))
    elif hid == 4:                                                                 # Lin: jade hat, long spear, sash
        cv.poly([(head[0] - 11, head[1] - 3), (head[0] + 11, head[1] - 3), (head[0], head[1] - 20)], A)
        sp = {4: -0.35, 5: 0.0, 6: -0.1}.get(frame - 0, -0.2) if atk is not None else -0.25
        e = (hand[0] + 50, hand[1] + 50 * sp); cv.line((hand[0] - 14, hand[1] - 14 * sp), e, 2.6, WOOD); cv.poly([e, (e[0] - 9, e[1] - 4), (e[0] - 9, e[1] + 4)], METAL)
        cv.line((neck[0] - 6, neck[1] + 8), (hip[0] + 8, hip[1] + 12), 4, A)
    elif hid == 5:                                                                 # Tomris: horse-archer's bow + teal plume
        cv.chain([(hand[0] + 6, hand[1] - 26), (hand[0] + 17, hand[1]), (hand[0] + 6, hand[1] + 26)], 3.4, WOOD); cv.line((hand[0] + 6, hand[1] - 26), (hand[0] + 6, hand[1] + 26), 1, (230, 225, 210, 255))
        cv.line((head[0] - 4, head[1] - 8), (head[0] - 18, head[1] - 20), 5, A); cv.dot((head[0] + 4, head[1] - 9), 3, A)
    elif hid == 6:                                                                 # Evelin: long violet coat, feathered hat
        cv.poly([(neck[0] - 9, neck[1] + 4), (neck[0] + 9, neck[1] + 4), (hip[0] + 15, hip[1] + 36), (hip[0] - 15, hip[1] + 36)], AD)
        for k in range(3): cv.dot((neck[0] + 1, neck[1] + 12 + k * 9), 1.6, GOLD)
        cv.line((head[0] - 5, head[1] - 12), (head[0] - 18, head[1] - 24), 3.4, A)
    elif hid == 7:                                                                 # Black Prince: crown, crimson cape, greatsword
        tip = i["tip"]; cv.poly([(hip[0] - 8, hip[1] - 30), (hip[0] - 36, hip[1] + 8), (hip[0] - 20, hip[1] + 20)], AD)
        for dx in (-6, 0, 6): cv.poly([(head[0] + dx - 3, head[1] - 8), (head[0] + dx + 3, head[1] - 8), (head[0] + dx, head[1] - 18)], GOLD)
        cv.line(hand, (hand[0] + (tip[0] - hand[0]) * 2.0, hand[1] + (tip[1] - hand[1]) * 2.0), 4.4, METAL)

def soft_disc(size, inner, outer, core=(255, 255, 255)):
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32); r = np.hypot(xx - size / 2 + .5, yy - size / 2 + .5) / (size / 2)
    a = np.clip((1 - r) / max(1e-3, 1 - inner), 0, 1) ** 1.2 * (r < 1)
    img = np.zeros((size, size, 4), np.uint8); img[..., 0], img[..., 1], img[..., 2] = core; img[..., 3] = (np.clip(a, 0, 1) * 255).astype(np.uint8)
    core_mask = (r < inner); img[core_mask, 3] = 255; return Image.fromarray(img, "RGBA")

def prop(kind):
    """White silhouettes (the renderer tints them per chapter/layer) and a few baked sprites."""
    W_ = (255, 255, 255, 255)
    if kind == "sun": return soft_disc(128, 0.42, 1.0)
    if kind == "moon":
        im = soft_disc(96, 0.55, 1.0); d = ImageDraw.Draw(im); d.ellipse([20, 6, 90, 76], fill=(0, 0, 0, 0)); return im
    if kind in ("cloud1", "cloud2"):
        w, h = 256, 96; im = Image.new("RGBA", (w * S, h * S), (0, 0, 0, 0)); d = ImageDraw.Draw(im); r = np.random.default_rng(3 if kind == "cloud1" else 8)
        for _ in range(11):
            cx, cy, rx, ry = r.uniform(40, 216), r.uniform(46, 70), r.uniform(26, 52), r.uniform(14, 26)
            d.ellipse([(cx - rx) * S, (cy - ry) * S, (cx + rx) * S, (cy + ry) * S], fill=(255, 255, 255, 120))
        im = im.filter(ImageFilter.GaussianBlur(4 * S)).resize((w, h), Image.LANCZOS); return im
    cv = Cv(*{"pine": (96, 160), "tree": (128, 160), "rock": (64, 48), "tuft": (64, 40), "pole": (32, 128), "castle": (256, 128), "ruin": (96, 128), "tent": (128, 96)}[kind])
    if kind == "pine":
        cv.line((48, 160), (48, 120), 7, W_)
        for i, (w, y) in enumerate([(40, 118), (34, 88), (27, 60), (19, 34)]): cv.poly([(48 - w, y), (48 + w, y), (48, y - 36)], W_)
    elif kind == "tree":
        cv.line((64, 160), (64, 96), 11, W_); cv.line((64, 120), (86, 90), 6, W_); cv.line((64, 112), (42, 84), 6, W_)
        for cx, cy, r in [(64, 60, 38), (36, 78, 26), (94, 78, 26), (64, 90, 24)]: cv.dot((cx, cy), r, W_)
    elif kind == "rock": cv.poly([(2, 46), (10, 20), (28, 6), (46, 14), (60, 34), (62, 46)], W_)
    elif kind == "tuft":
        for dx, h in [(-14, 22), (-8, 32), (-2, 26), (4, 36), (10, 28), (16, 20)]: cv.poly([(32 + dx - 2, 40), (32 + dx + 2, 40), (32 + dx + (dx / 6), 40 - h)], W_)
    elif kind == "pole":
        cv.line((16, 128), (16, 6), 3, W_); cv.poly([(17, 8), (31, 12), (25, 19), (31, 26), (17, 28)], W_)
    elif kind == "castle":
        cv.poly([(0, 128), (0, 70), (256, 70), (256, 128)], W_)
        for x in range(0, 256, 16): cv.poly([(x, 70), (x, 60), (x + 8, 60), (x + 8, 70)], W_)
        for x, h in [(10, 60), (96, 90), (170, 74), (230, 56)]:
            cv.poly([(x, 128), (x, 128 - h), (x + 28, 128 - h), (x + 28, 128)], W_); cv.poly([(x - 4, 128 - h), (x + 32, 128 - h), (x + 14, 128 - h - 24)], W_)
    elif kind == "ruin":
        cv.poly([(4, 128), (4, 50), (20, 38), (28, 56), (40, 30), (56, 60), (70, 44), (70, 128)], W_)
        cv.poly([(76, 128), (76, 84), (92, 78), (92, 128)], W_)
    elif kind == "tent": cv.poly([(4, 96), (64, 6), (124, 96)], W_); cv.line((64, 6), (64, -4), 3, W_)
    return cv.out()


def scene(i):
    """Opening-cinematic illustrations: 512x288 ink-wash scenes (procedural placeholders for hand-painted art)."""
    w, h = 512, 288; im = Image.new("RGBA", (w * S, h * S)); d = ImageDraw.Draw(im)
    def grad(top, bot):
        for y in range(h * S): t = y / (h * S); d.line([(0, y), (w * S, y)], fill=tuple(int(top[k] + (bot[k] - top[k]) * t) for k in range(3)) + (255,))
    def poly(pts, c): d.polygon([(x * S, y * S) for x, y in pts], fill=c)
    def ell(cx, cy, rx, ry, c): d.ellipse([(cx - rx) * S, (cy - ry) * S, (cx + rx) * S, (cy + ry) * S], fill=c)
    def ln(pts, c, wd=1.5): d.line([(x * S, y * S) for x, y in pts], fill=c, width=max(1, int(wd * S)))
    r = np.random.default_rng(i + 40)
    def man(x, y, k, c, arm=None):                                                       # simple standing silhouette
        ell(x, y - 18 * k, 3.2 * k, 3.2 * k, c); ln([(x, y - 15 * k), (x, y - 6 * k)], c, 3 * k); ln([(x, y - 6 * k), (x - 3 * k, y)], c, 2 * k); ln([(x, y - 6 * k), (x + 3 * k, y)], c, 2 * k)
        if arm: ln([(x, y - 13 * k), arm], c, 2 * k)
    INKC = (22, 18, 20, 255)
    if i == 0:
        grad((16, 18, 24), (30, 34, 42))
        poly([(150, 90), (230, 60), (330, 70), (400, 120), (380, 200), (300, 240), (200, 230), (140, 170)], (58, 62, 70, 255))
        for k in range(7):
            x0 = 190 + k * 18; pts = [(x0, 70 + abs(k - 3) * 6)]
            for j in range(1, 9): pts.append((x0 + math.sin(j + k) * 14 + (k - 3) * j * 4, 70 + j * 20))
            ln(pts, (120, 170, 210, 255), 2)
        for rr, a in ((46, 50), (34, 90), (22, 150), (11, 255)): ell(256, 150, rr, rr, (8, 8, 10, a))
    elif i == 1:
        grad((250, 214, 130), (190, 110, 60)); ell(256, 120, 64, 64, (255, 240, 190, 255)); poly([(0, 288), (0, 210), (120, 190), (256, 205), (400, 188), (512, 215), (512, 288)], (60, 34, 24, 255))
        for row in range(3):
            for k in range(14): man(30 + k * 34 + row * 10, 262 + row * 8 - row * 22, 1.0 - row * 0.1, INKC, None)
        man(256, 196, 1.6, INKC, (270, 170)); ln([(270, 170), (270, 130)], (60, 34, 24, 255), 2); poly([(270, 130), (310, 138), (290, 150), (310, 162), (270, 160)], (190, 40, 34, 255))
    elif i == 2:
        grad((255, 226, 150), (230, 160, 80)); ell(400, 90, 40, 40, (255, 248, 210, 255))
        for k, (x, hh, ww) in enumerate([(30, 90, 36), (80, 130, 30), (120, 100, 44), (180, 160, 28), (230, 110, 50), (300, 140, 34), (350, 100, 46), (410, 150, 30), (460, 120, 40)]):
            poly([(x, 230), (x, 230 - hh), (x + ww, 230 - hh), (x + ww, 230)], (120, 74, 40, 255)); ell(x + ww / 2, 230 - hh, ww / 2, ww / 3, (140, 90, 50, 255))
        poly([(0, 230), (512, 230), (512, 288), (0, 288)], (70, 110, 120, 255))
        for sx in (70, 220, 380): poly([(sx, 262), (sx + 50, 262), (sx + 40, 276), (sx + 8, 276)], (60, 34, 24, 255)); poly([(sx + 25, 262), (sx + 25, 222), (sx + 50, 262)], (240, 230, 200, 255))
    elif i == 3:
        grad((60, 58, 56), (28, 26, 26)); poly([(0, 288), (0, 214), (512, 214), (512, 288)], (20, 18, 18, 255)); ell(256, 220, 90, 26, (230, 110, 40, 255)); ell(256, 218, 50, 14, (255, 200, 90, 255))
        poly([(190, 212), (326, 212), (326, 226), (190, 226)], (36, 32, 30, 255)); ln([(200, 204), (300, 190)], (80, 76, 72, 255), 9)
        man(160, 214, 2.2, INKC, (200, 200)); man(350, 214, 2.2, INKC, (310, 196))
        for k in range(6): ell(200 + k * 26 + r.integers(-8, 8), 150 - k * 14, 16 + k * 5, 14 + k * 4, (120, 118, 116, 90))
    elif i == 4:
        grad((12, 16, 34), (26, 30, 52))
        for k in range(8): poly([(40 + k * 62, 40), (54 + k * 62, 40), (54 + k * 62, 250), (40 + k * 62, 250)], (40, 44, 70, 255))
        poly([(0, 250), (512, 250), (512, 288), (0, 288)], (24, 26, 44, 255)); ell(256, 262, 60, 8, (232, 200, 80, 255)); ell(256, 262, 52, 5, (24, 26, 44, 255))
        ell(236, 252, 12, 5, INKC); ell(250, 250, 6, 4, INKC)
        ln([(330, 0), (310, 50), (336, 70), (300, 130), (320, 150)], (255, 255, 255, 255), 3)
        for k in range(60): x = r.integers(0, 512); y = r.integers(0, 288); ln([(x, y), (x - 4, y + 12)], (150, 170, 220, 120), 1)
    elif i == 5:
        grad((70, 40, 52), (190, 110, 80)); poly([(0, 288), (0, 200), (512, 200), (512, 288)], (36, 24, 28, 255))
        for k in range(14): ln([(256 + (k - 7) * 8, 200), (256 + (k - 7) * 40, 288)], (14, 10, 12, 255), 2)
        cols = [(200, 60, 48), (60, 100, 160), (90, 140, 80), (220, 130, 50), (60, 160, 130), (140, 70, 170)]
        for k, c in enumerate(cols):
            x = 50 + k * 80; ln([(x, 200), (x, 110)], (30, 20, 20, 255), 2.4); poly([(x, 110), (x + 34, 118), (x + 22, 130), (x + 34, 142), (x, 140)], c + (255,))
            for m in range(8): ell(x - 20 + m * 6, 198, 2, 3, INKC)
    elif i == 6:
        grad((8, 6, 8), (50, 14, 8)); poly([(120, 288), (120, 90), (160, 70), (256, 40), (352, 70), (392, 90), (392, 288)], (20, 14, 14, 255))
        for k in range(10):
            x = 130 + k * 26; ph = r.integers(30, 80); poly([(x, 120 + k % 3 * 20), (x + 12, 120 + k % 3 * 20 - ph), (x + 24, 120 + k % 3 * 20)], (255, 140 + k % 3 * 30, 30, 235))
        poly([(236, 288), (236, 180), (256, 160), (276, 180), (276, 288)], (255, 190, 80, 255)); man(262, 280, 3.0, INKC, (290, 262)); man(246, 280, 1.6, INKC, (230, 270))
        for k in range(70): ell(r.integers(0, 512), r.integers(0, 288), 1.4, 1.4, (255, 170, 60, 200))
    else:
        grad((236, 190, 150), (120, 112, 110)); ell(256, 190, 36, 36, (255, 230, 190, 255)); poly([(0, 288), (0, 214), (512, 214), (512, 288)], (60, 56, 56, 255))
        man(256, 232, 3.2, INKC, (284, 190)); ln([(284, 190), (284, 120)], (60, 40, 30, 255), 2.4); poly([(284, 120), (330, 130), (312, 144), (330, 158), (284, 154)], (190, 40, 34, 255))
        for k in range(120): ell(r.integers(0, 512), r.integers(0, 288), 1.2, 1.2, (210, 204, 200, 170))
    return im.resize((w, h), Image.LANCZOS)

def statue(team):
    cv = Cv(128, 256); T, TD = TEAM[team], TEAMD[team]; STONE = (120, 116, 112, 255); STONE2 = (84, 80, 78, 255)
    cv.poly([(26, 256), (102, 256), (96, 214), (32, 214)], STONE2); cv.poly([(34, 214), (94, 214), (90, 196), (38, 196)], STONE)
    cv.poly([(50, 196), (78, 196), (84, 120), (44, 120)], STONE); cv.ell(64, 108, 14, 16, STONE)                      # body + head
    cv.poly([(46, 128), (82, 128), (92, 196), (36, 196)], STONE2)                                                    # cloak
    cv.line((88, 70), (88, 200), 4, WOOD); cv.poly([(90, 74), (126, 82), (112, 96), (126, 110), (90, 108)], T)       # pole + banner
    cv.line((90, 100), (110, 98), 2, TD)
    cv.chain([(78, 130), (88, 150)], 8, STONE); cv.ell(64, 96, 6, 2.2, STONE2)
    return cv.out()

def mine():
    cv = Cv(); ROCK = (82, 70, 62, 255); ROCK2 = (110, 94, 80, 255)
    cv.poly([(4, 124), (24, 70), (52, 44), (84, 52), (112, 84), (124, 124)], ROCK); cv.poly([(24, 124), (40, 82), (64, 66), (92, 80), (108, 124)], ROCK2)
    cv.poly([(46, 124), (50, 92), (78, 92), (82, 124)], (24, 18, 16, 255))
    cv.chain([(44, 124), (44, 90), (84, 90), (84, 124)], 4, WOOD)
    for (x, y) in [(20, 112), (96, 106), (108, 118), (30, 100)]: cv.poly([(x, y), (x + 6, y - 4), (x + 10, y + 2), (x + 3, y + 5)], GOLD)
    cv.ell(100, 120, 12, 4, INK2); cv.poly([(90, 104), (112, 104), (108, 118), (94, 118)], WOOD); cv.dot((95, 121), 3, INK); cv.dot((107, 121), 3, INK)
    return cv.out()

def ridge():
    w, h = 640, 200; im = Image.new("RGBA", (w * S, h * S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    pts = [(0, h * S)]
    for x in range(0, w * S + 1, 2):
        t = x / (w * S) * 2 * math.pi
        y = 110 - 42 * math.sin(2 * t + 1) - 26 * math.sin(5 * t + 2) - 12 * math.sin(11 * t) - 6 * math.sin(23 * t + 4)
        pts.append((x, y * S))
    pts.append((w * S, h * S)); d.polygon(pts, fill=(255, 255, 255, 255))
    return im.resize((w, h), Image.LANCZOS)

def build(root):
    atlas = Image.new("RGBA", (W, H), (0, 0, 0, 0)); sprites = {}
    for ti, t in enumerate(TYPES):
        for team in (0, 1):
            for f in range(8):
                cv = Cv()
                if t == "knight": knight(cv, team, f)
                else: humanoid(cv, t, team, f)
                atlas.alpha_composite(cv.out(), (f * CELL, (ti * 2 + team) * CELL))
    for hid in range(8):                                                               # hero rows 10..17
        for f in range(8):
            cv = Cv(); hero(cv, hid, f); atlas.alpha_composite(cv.out(), (f * CELL, (10 + hid) * CELL))
    for i in range(8):                                                                 # intro scenes: 2 columns x 4 rows of 512x288 from y=2304
        atlas.alpha_composite(scene(i), ((i % 2) * 512, 2304 + (i // 2) * 288)); sprites[f"intro{i}"] = ((i % 2) * 512, 2304 + (i // 2) * 288, 512, 288)
    Y = 3456
    sprites["statue0"] = (0, Y, 128, 256); sprites["statue1"] = (128, Y, 128, 256); sprites["mine"] = (256, Y + 128, 128, 128)
    sprites["shadow"] = (384, Y, 128, 32); sprites["glow"] = (512, Y, 128, 32); sprites["ridge"] = (384, Y + 40, 640, 200); sprites["solid"] = (1020, H - 4, 4, 4)
    atlas.alpha_composite(statue(0), (0, Y)); atlas.alpha_composite(statue(1), (128, Y)); atlas.alpha_composite(mine(), (256, Y + 128))
    sh = Image.new("RGBA", (128 * S, 32 * S), (0, 0, 0, 0)); ImageDraw.Draw(sh).ellipse([8 * S, 4 * S, 120 * S, 28 * S], fill=(0, 0, 0, 110))
    gl = Image.new("RGBA", (128 * S, 32 * S), (0, 0, 0, 0)); gd = ImageDraw.Draw(gl); gd.ellipse([4 * S, 2 * S, 124 * S, 30 * S], fill=(255, 255, 255, 230)); gd.ellipse([14 * S, 7 * S, 114 * S, 25 * S], fill=(255, 255, 255, 0))
    atlas.alpha_composite(gl.resize((128, 32), Image.LANCZOS), (512, Y)); atlas.alpha_composite(sh.resize((128, 32), Image.LANCZOS), (384, Y)); atlas.alpha_composite(ridge(), (384, Y + 40))
    atlas.alpha_composite(Image.new("RGBA", (4, 4), (255, 255, 255, 255)), (1020, H - 4))
    Y2 = 3712                                                                          # scenery props (white silhouettes, tinted at draw time)
    layout = {"sun": (0, Y2, 128, 128), "moon": (128, Y2, 96, 96), "cloud1": (224, Y2, 256, 96), "cloud2": (480, Y2, 256, 96), "pine": (736, Y2, 96, 160), "tree": (832, Y2, 128, 160),
              "rock": (960, Y2, 64, 48), "tuft": (960, Y2 + 48, 64, 40), "pole": (960, Y2 + 96, 32, 128), "castle": (0, Y2 + 128, 256, 128), "ruin": (256, Y2 + 128, 96, 128), "tent": (352, Y2 + 128, 128, 96)}
    for k, r in layout.items(): sprites[k] = r; atlas.alpha_composite(prop(k), (r[0], r[1]))
    os.makedirs(f"{root}/assets", exist_ok=True)
    atlas.save(f"{root}/assets/atlas.png"); open(f"{root}/assets/atlas.rgba", "wb").write(atlas.tobytes())
    def uv(r): x, y, w, h = r; return (x / W, y / H, (x + w) / W, (y + h) / H)
    with open(f"{root}/preview/atlas.hpp", "w") as f:
        f.write("// GENERATED by tools/art/gen_atlas.py - do not edit\n#pragma once\nnamespace atlas {\n")
        f.write(f"constexpr int W = {W}, H = {H}, CELL = {CELL};\nstruct R {{ float u0, v0, u1, v1; }};\n")
        f.write("inline R hero(int id, int frame) { float c = (float)CELL; int row = 10 + id; return {frame * c / W, row * c / H, (frame + 1) * c / W, (row + 1) * c / H}; }\n")
        f.write("inline R unit(int type, int team, int frame) { float c = (float)CELL; int row = type * 2 + team; return {frame * c / W, row * c / H, (frame + 1) * c / W, (row + 1) * c / H}; }\n")
        for k, r in sprites.items(): u = uv(r); f.write(f"constexpr R {k} = {{{u[0]:.6f}f, {u[1]:.6f}f, {u[2]:.6f}f, {u[3]:.6f}f}};\n")
        f.write("}\n")
    with open(f"{root}/ios/Atlas.swift", "w") as f:
        f.write("// GENERATED by tools/art/gen_atlas.py - do not edit\nimport Foundation\n\nstruct UVRect { let u0: Float, v0: Float, u1: Float, v1: Float }\n\nenum Atlas {\n")
        f.write(f"    static let width: Float = {W}, height: Float = {H}, cell: Float = {CELL}\n")
        f.write("    static func hero(id: Int, frame: Int) -> UVRect {\n        let row = Float(10 + id), col = Float(frame)\n        return UVRect(u0: col * cell / width, v0: row * cell / height, u1: (col + 1) * cell / width, v1: (row + 1) * cell / height)\n    }\n")
        f.write("    static func unit(type: Int, team: Int, frame: Int) -> UVRect {\n        let row = Float(type * 2 + team), col = Float(frame)\n        return UVRect(u0: col * cell / width, v0: row * cell / height, u1: (col + 1) * cell / width, v1: (row + 1) * cell / height)\n    }\n")
        for k, r in sprites.items(): u = uv(r); f.write(f"    static let {k} = UVRect(u0: {u[0]:.6f}, v0: {u[1]:.6f}, u1: {u[2]:.6f}, v1: {u[3]:.6f})\n")
        f.write("    static let intros: [UVRect] = [" + ", ".join(f"intro{i}" for i in range(8)) + "]\n")
        f.write("}\n")
    return atlas

if __name__ == "__main__":
    root = sys.argv[1] if len(sys.argv) > 1 else "."
    os.makedirs(f"{root}/preview", exist_ok=True); os.makedirs(f"{root}/ios", exist_ok=True)
    a = build(root); print("atlas written", a.size)
