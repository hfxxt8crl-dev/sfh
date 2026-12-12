"""Compositions for Banner of Ashes. One theme (the banner motif, in maqam Hijaz on D) is re-orchestrated for every moment of the game."""
import numpy as np
from synth import *

HIJAZ = [0, 1, 4, 5, 7, 8, 10]; PHRYG = [0, 1, 3, 5, 7, 8, 10]; MINOR = [0, 2, 3, 5, 7, 8, 10]; MAJOR = [0, 2, 4, 5, 7, 9, 11]
ROOT = 50  # D3
def midi(n, root=ROOT, sc=HIJAZ):
    o, i = divmod(int(n), 7); return root + 12 * o + sc[i]
THEME_A = [(0, 1.5), (1, .5), (2, 1), (3, 1), (4, 3), (3, 1), (2, 1.5), (3, .5), (2, 1), (1, 1), (0, 4)]
THEME_B = [(4, 1.5), (5, .5), (4, 1), (3, 1), (2, 3), (1, 1), (3, 1), (2, 1), (1, 1), (0, 1), (0, 4)]
THEME_C = [(7, 1.5), (8, .5), (7, 1), (5, 1), (4, 2), (5, 1), (4, 1), (2, 1.5), (3, .5), (2, 1), (1, 1), (0, 4)]    # high answer, used in climaxes
rng = np.random.default_rng(11)
def hum(): return rng.uniform(-0.012, 0.012)

# pre-rendered percussion
TAIKO, TAIKO2, TOM1, TOM2, DAF, DAFS, SNARE, CYM, ANV = taiko(1.0), taiko(.65), tom(110), tom(150), daf(), daf(True), snare(), cymbal(), anvil()

def melody(mix, fn, phrase, t0, beat, root=ROOT, sc=HIJAZ, shift=0, gain=0.5, pan=0.0, send=0.3, legato=0.97):
    t = t0
    for deg, b in phrase:
        if deg is not None: mix.add(fn(hz(midi(deg + shift, root, sc)), b * beat * legato), t + hum(), gain * rng.uniform(.9, 1.05), pan, send)
        t += b * beat
    return t
def chord(mix, fn, degs, t, dur, gain=0.3, pan=0.0, send=0.5, root=ROOT, sc=HIJAZ, shift=0):
    for k, d in enumerate(degs): mix.add(fn(hz(midi(d + shift, root, sc)), dur), t, gain / len(degs) ** .5, pan + (k - len(degs) / 2) * 0.12, send)
def drone(mix, t, dur, gain=0.4, root=ROOT - 12):
    mix.add(pad_drone(hz(root), dur), t, gain, 0, .5); mix.add(pad_drone(hz(root + 7), dur), t, gain * .6, 0, .5)
def arp(mix, t0, bars, beat, pattern, fn=oud, gain=0.3, root=ROOT, sc=HIJAZ, shift=0, pan=0.25, send=0.3, step=0.5, chords=None):
    for b in range(bars):
        for k in range(int(4 / step)):
            d = pattern[k % len(pattern)] + (chords[b % len(chords)] if chords else 0)
            mix.add(fn(hz(midi(d + shift, root, sc)), step * beat * 1.8), t0 + (b * 4 + k * step) * beat + hum(), gain * (1.0 if k % 4 == 0 else .72), pan * (1 if k % 2 else -1), send)
def ostinato(mix, t0, bars, beat, pattern, fn=strings_stac, gain=0.3, root=ROOT - 12, sc=HIJAZ, step=0.5, chords=None, pan=0.0, send=0.2):
    arp(mix, t0, bars, beat, pattern, fn, gain, root, sc, 0, pan, send, step, chords)
def drums(mix, t0, bars, beat, level=1, fills=True, pan=0.0):
    """level 1 = heartbeat, 2 = march, 3 = battle, 4 = full assault"""
    for b in range(bars):
        t = t0 + b * 4 * beat
        mix.add(TAIKO, t, .85, 0, .25)
        if level >= 2: mix.add(TAIKO2, t + 2 * beat, .6, 0, .25); mix.add(DAF, t + 1 * beat, .3, -.3, .2); mix.add(DAFS, t + 3 * beat, .3, .3, .2)
        if level >= 3:
            for k in (1.5, 2.5, 3.5): mix.add(TOM1 if k != 2.5 else TOM2, t + k * beat, .32, (-.4 if k == 1.5 else .4), .25)
            mix.add(TAIKO2, t + 3 * beat, .6, 0, .25)
        if level >= 4:
            for k in np.arange(0.5, 4, 1.0): mix.add(SNARE, t + k * beat, .22, .15, .15)
            if b % 4 == 0: mix.add(CYM, t, .35, 0, .5)
        if fills and level >= 3 and b % 4 == 3:
            for k in range(8): mix.add(SNARE, t + (2 + k * 0.25) * beat, .15 + .03 * k, 0, .15)
def finish(mix, name, rt60=2.6, wet=1.0, rms=0.11): return mix.render(rt60, wet, rms)

# ============================== tracks ==============================
def intro():          # 120 s, timed to the 8 scenes of the opening cinematic (beat = 1 s)
    m = Mix(120, loop=False, tail=4); b = 1.0
    drone(m, 0, 26, .5); m.add(choir(hz(62), 11), 1, .22, 0, .7)                                               # 1: the map, mystery
    for t, d in ((3, 0), (5.5, 4), (8, 3)): m.add(oud(hz(midi(d, ROOT + 12)), 2.0), t, .26, -.3, .5)
    m.add(thunder(5), 6, .12, 0, .3)
    chord(m, strings, [0, 4], 10, 15, .32, 0, .6, ROOT)                                                         # 2: Aurian, the banner motif enters
    melody(m, duduk, THEME_A, 10, b, ROOT, HIJAZ, 7, .55, .1, .6); m.add(CYM, 10, .25, 0, .6)
    for k in range(6): m.add(DAF, 10 + k * 2.5, .28, -.2, .3)
    arp(m, 25, 4, b, [0, 2, 4, 7], oud, .22, ROOT + 12, HIJAZ, 0, .3, .4, .5)                                   # 3: golden age, warm
    chord(m, strings, [0, 4, 7], 25, 15, .34, 0, .6, ROOT, HIJAZ, 0); melody(m, duduk, THEME_B, 26, b, ROOT, HIJAZ, 7, .5, .15, .6)
    for k in range(8): m.add(ANV, 40 + k * 1.5, .5 if k % 2 == 0 else .35, -.2 + .05 * k, .3)                   # 4: the forge, tension
    drone(m, 38, 16, .55); chord(m, strings, [0, 1], 40, 12, .3, 0, .5, ROOT - 12)
    for k in range(24): m.add(strings_stac(hz(midi(0, ROOT - 12)), .2), 40 + k * .5, .08 + .004 * k, 0, .2)
    for k in range(6): m.add(TAIKO2, 46 + k * 1.0, .3 + .05 * k, 0, .3)
    m.add(thunder(5), 52, .55, 0, .4); m.add(thunder(5), 57, .45, 0, .4); m.add(thunder(5), 61.5, .5, 0, .4)    # 5: the storm night
    chord(m, strings, [0, 2, 4], 52, 13, .3, 0, .7, ROOT - 12, MINOR); m.add(choir(hz(50), 12), 52, .26, 0, .8)
    for t, d in ((54, 11), (58, 9), (62, 7)): m.add(bell(hz(midi(d, ROOT + 12, MINOR)), 3), t, .22, .4, .8)
    for i, d in enumerate([0, 2, 4, 5, 7, 9]): m.add(brass(hz(midi(d, ROOT, HIJAZ)), 1.4), 66 + i * 2, .4, -.5 + i * .2, .5)        # 6: six banners
    drums(m, 65, 4, 1.0, 2); ostinato(m, 73, 2, 1.0, [0, 0, 4, 0], strings_stac, .3, ROOT - 12, HIJAZ, .5)
    drums(m, 80, 5, 1.0, 4); ostinato(m, 80, 5, 1.0, [0, 0, 4, 0, 0, 3, 0, 4], strings_stac, .38, ROOT - 12, PHRYG, .5)   # 7: the palace burns
    melody(m, brass, THEME_A, 82, 1.0, ROOT, PHRYG, 7, .6, 0, .5); melody(m, brass, THEME_C, 90, .75, ROOT, PHRYG, 0, .55, 0, .5)
    for t in (80, 88, 96): m.add(CYM, t, .5, 0, .6); m.add(choir(hz(50), 3), t, .35, 0, .7)
    m.add(duduk(hz(midi(0, ROOT + 12)), 4), 100.2, .5, 0, .8)                                                    # 8: ashes, hope
    melody(m, duduk, THEME_A, 101, 1.15, ROOT, HIJAZ, 7, .6, 0, .8); m.add(choir(hz(62), 14), 101, .26, 0, .9)
    chord(m, strings, [0, 4], 104, 15, .26, 0, .8, ROOT); m.add(bell(hz(midi(0, ROOT + 24)), 4), 113, .25, 0, .8)
    return finish(m, 'intro', 3.2, 1.1)

def menu():           # 54 s loop, a calm re-statement of the motif
    beat = 60 / 72; bars = 16; m = Mix(bars * 4 * beat, loop=True); drone(m, 0, bars * 4 * beat, .45)
    arp(m, 0, bars, beat, [0, 4, 7, 4, 2, 4, 7, 4], oud, .24, ROOT + 12, HIJAZ, 0, .3, .35, .5, chords=[0, 0, -2, 0])
    melody(m, duduk, THEME_A, 0, beat, ROOT, HIJAZ, 7, .5, .1, .6); melody(m, duduk, THEME_B, 16 * beat, beat, ROOT, HIJAZ, 7, .5, .1, .6)
    chord(m, strings, [0, 4, 7], 32 * beat, 32 * beat, .3, 0, .6, ROOT); melody(m, oud, THEME_A, 32 * beat, beat, ROOT, HIJAZ, 14, .35, -.2, .5)
    melody(m, duduk, THEME_B, 48 * beat, beat, ROOT, HIJAZ, 7, .5, .1, .6); m.add(choir(hz(62), 28 * beat), 36 * beat, .2, 0, .8)
    for b in range(bars): m.add(DAF, b * 4 * beat, .3, -.2, .3); m.add(DAFS, (b * 4 + 2) * beat, .22, .2, .3)
    return finish(m, 'menu', 2.8, 1.0)

def battle(bpm, bars, sc, intensity, seed, choirOn=False):
    beat = 60.0 / bpm; m = Mix(bars * 4 * beat, loop=True)
    drone(m, 0, bars * 4 * beat, .4); drums(m, 0, bars, beat, intensity)
    pat = [0, 0, 4, 0, 0, 3, 0, 4] if intensity < 4 else [0, 0, 0, 4, 0, 0, 3, 4]
    ostinato(m, 0, bars, beat, pat, strings_stac, .34 + .02 * intensity, ROOT - 12, sc, .5, chords=[0, 0, 0, -1] if sc is HIJAZ else [0, 0, -2, -1])
    for b in range(0, bars, 8):                                         # 8-bar sections: theme A, theme B, answer, break
        t = b * 4 * beat
        melody(m, brass, THEME_A, t + 4 * 4 * beat * 0, beat * .5 if False else beat * 0.5, ROOT, sc, 7, .5, 0, .4) if b == 0 else None
    t = 8 * 4 * beat * 0
    melody(m, brass, THEME_A, 4 * beat * 2, beat * 0.5 * 2, ROOT, sc, 7, .52, 0, .4)             # section 1: brass theme
    melody(m, duduk, THEME_B, 4 * beat * 10, beat * 1.0, ROOT, sc, 7, .5, .1, .5)                  # section 2: reed answer
    melody(m, brass, THEME_C, 4 * beat * 18, beat * .5 * 2, ROOT, sc, 0, .5, 0, .4) if bars > 18 else None
    if choirOn:
        for b in range(0, bars, 4): m.add(choir(hz(midi(0 if (b // 4) % 2 == 0 else -2, ROOT, sc)), 4 * 4 * beat * .95), b * 4 * beat, .3, 0, .7)
    for b in range(0, bars, 8): m.add(CYM, b * 4 * beat, .3, 0, .5)
    return finish(m, 'battle', 2.2, .8, .12)

def boss():
    beat = 60 / 140; bars = 24; m = Mix(bars * 4 * beat, loop=True); drone(m, 0, bars * 4 * beat, .55, ROOT - 24)
    drums(m, 0, bars, beat, 4); ostinato(m, 0, bars, beat, [0, 0, 1, 0, 0, 0, 1, 0], brass, .26, ROOT - 24, PHRYG, .5, chords=[0, 0, -1, -2])
    ostinato(m, 0, bars, beat, [0, 0, 4, 0, 0, 3, 0, 4], strings_stac, .34, ROOT - 12, PHRYG, .5)
    melody(m, brass, THEME_A, 8 * beat, beat * .5, ROOT, PHRYG, 7, .55, 0, .4); melody(m, brass, THEME_B, 40 * beat, beat * .5, ROOT, PHRYG, 7, .55, 0, .4)
    for b in range(0, bars, 2): m.add(choir(hz(midi(0, ROOT - 12, PHRYG) + (1 if b % 4 == 2 else 0)), 8 * beat), b * 4 * beat, .3, 0, .8)
    for t in (16, 48, 80): m.add(bell(hz(midi(7, ROOT + 12, PHRYG)), 3), t * beat, .25, .3, .8)
    return finish(m, 'boss', 2.4, .9, .125)

def final():
    beat = 60 / 136; bars = 40; m = Mix(bars * 4 * beat, loop=True); drone(m, 0, bars * 4 * beat, .55, ROOT - 24)
    drums(m, 0, 8, beat, 3); drums(m, 8 * 4 * beat, 32, beat, 4)
    ostinato(m, 0, bars, beat, [0, 0, 4, 0, 0, 3, 0, 4], strings_stac, .36, ROOT - 12, PHRYG, .5, chords=[0, 0, -2, -1])
    melody(m, brass, THEME_A, 4 * beat * 4, beat * .5, ROOT, PHRYG, 7, .55, 0, .4)                          # verse
    melody(m, duduk, THEME_B, 4 * beat * 8, beat * .5, ROOT, PHRYG, 7, .5, .1, .5)
    for k, (ph, sh) in enumerate([(THEME_A, 7), (THEME_B, 7), (THEME_C, 7), (THEME_A, 14)]):              # chorus: brass + strings + choir
        t = 4 * beat * (16 + k * 4); melody(m, brass, ph, t, beat * .5, ROOT, PHRYG, sh, .6, 0, .4); melody(m, strings, ph, t, beat * .5, ROOT, PHRYG, sh, .4, .2, .5)
    for b in range(0, bars, 4): m.add(choir(hz(midi(0 if (b // 4) % 2 == 0 else -2, ROOT, PHRYG)), 15 * beat), b * 4 * beat, .32, 0, .8); m.add(CYM, b * 4 * beat, .4, 0, .5)
    return finish(m, 'final', 2.8, 1.0, .125)

def ending(kind):
    if kind == 'crown':
        beat = 60 / 84; m = Mix(40, False); sc = MAJOR; drone(m, 0, 40, .45)
        for i, d in enumerate([0, 2, 4, 7]): m.add(brass(hz(midi(d, ROOT, sc)), 3.0), 1 + i * 1.5, .45, -.3 + .2 * i, .5)
        melody(m, brass, THEME_A, 8, beat * .85, ROOT, sc, 7, .55, 0, .5); melody(m, strings, THEME_A, 8, beat * .85, ROOT, sc, 7, .4, .2, .5)
        drums(m, 8, 7, beat, 3); chord(m, strings, [0, 2, 4, 7], 24, 14, .4, 0, .7, ROOT, sc); m.add(choir(hz(62), 20), 20, .35, 0, .8)
        for t in (8, 24, 31): m.add(CYM, t, .4, 0, .6)
        return finish(m, kind, 3.2, 1.1)
    if kind == 'covenant':
        beat = 60 / 66; m = Mix(40, False); drone(m, 0, 40, .4)
        arp(m, 0, 9, beat, [0, 2, 4, 2, 7, 4, 2, 0], oud, .26, ROOT + 12, HIJAZ, 0, .3, .4, .5, chords=[0, 0, -2, -1])
        melody(m, duduk, THEME_B, 4, beat * 1.0, ROOT, HIJAZ, 7, .55, .1, .7); m.add(choir(hz(62), 24), 12, .3, 0, .9)
        chord(m, strings, [0, 4, 7], 24, 14, .3, 0, .7, ROOT); m.add(bell(hz(midi(0, ROOT + 24)), 4), 34, .2, 0, .9)
        return finish(m, kind, 3.4, 1.1)
    beat = 60 / 54; m = Mix(40, False); drone(m, 0, 40, .55, ROOT - 24)                                         # ashes
    for t, d in ((2, 7), (6, 6), (10, 4), (15, 3), (21, 1), (28, 0)): m.add(bell(hz(midi(d, ROOT + 12, PHRYG)), 4), t, .26, -.3 + (t % 3) * .3, .9)
    melody(m, duduk, THEME_A, 6, beat * 1.4, ROOT, PHRYG, 7, .5, 0, .9); m.add(choir(hz(50), 28), 4, .3, 0, .9)
    for k in range(10): m.add(TAIKO2, 20 + k * 1.2, .3 - .025 * k, 0, .4)
    return finish(m, kind, 3.8, 1.2)

def jingle(win):
    m = Mix(7, False, 3)
    if win:
        for i, d in enumerate([0, 2, 4, 7, 9]): m.add(brass(hz(midi(d, ROOT + 12, MAJOR)), .5 if i < 4 else 2.6), .18 * i if i < 4 else .8, .5, 0, .4)
        m.add(CYM, 0.8, .45, 0, .6); m.add(TAIKO, .8, .7, 0, .3); m.add(choir(hz(62), 4), .8, .3, 0, .8)
    else:
        for i, d in enumerate([7, 6, 4, 3, 0]): m.add(strings(hz(midi(d, ROOT, MINOR)), 1.6), i * .55, .35, 0, .6)
        m.add(TAIKO, 2.4, .8, 0, .3); m.add(choir(hz(50), 4), 1.5, .3, 0, .8); m.add(bell(hz(midi(0, ROOT + 12, MINOR)), 4), 2.8, .25, 0, .8)
    return finish(m, 'j', 2.6, 1.0, .13)

TRACKS = {
    'intro': intro, 'menu': menu, 'battle1': lambda: battle(116, 24, HIJAZ, 3, 1), 'battle2': lambda: battle(126, 24, PHRYG, 4, 2, True), 'battle3': lambda: battle(134, 24, MINOR, 4, 3, True),
    'boss': boss, 'final': final, 'end_crown': lambda: ending('crown'), 'end_covenant': lambda: ending('covenant'), 'end_ashes': lambda: ending('ashes'),
    'jingle_win': lambda: jingle(True), 'jingle_lose': lambda: jingle(False)}
