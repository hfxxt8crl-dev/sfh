#!/usr/bin/env python3
"""Sound effects, abilities, UI and ambience -> assets/sfx/*.wav (44.1 kHz mono 16-bit). Every combat sound has several variants so battles never repeat one sample."""
import sys, os, wave
import numpy as np
sys.path.insert(0, os.path.dirname(__file__)); from synth import *

def rv(x, rt60=0.9, wet=0.35, seed=1):
    r = np.random.default_rng(seed); n = int(rt60 * SR); k = np.arange(n) / SR; ir = lp(r.normal(0, 1, n), 4) * np.exp(-k * 6.9 / rt60) * np.minimum(1, k / 0.004)
    size = 1 << int(np.ceil(np.log2(len(x) + n))); w = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir / np.sqrt((ir ** 2).sum()), size), size)[: len(x) + n // 2]
    y = np.concatenate([x, np.zeros(len(w) - len(x))]) + wet * w; return y
def norm(x, peak=0.85): m = np.abs(x).max() or 1; return x / m * peak
def save(path, x):
    x = np.tanh(np.asarray(x) * 1.05) / 1.05
    with wave.open(path, "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
def R(seed): return np.random.default_rng(seed)

def stack(*parts):                       # sum arrays of different lengths, each given as (array, start_seconds, gain)
    n = max(int(st * SR) + len(a) for a, st, g in parts); y = np.zeros(n)
    for a, st, g in parts: y[int(st * SR): int(st * SR) + len(a)] += a * g
    return y
def sword(v):
    r = R(10 + v); f = 1900 + 380 * v + r.uniform(-120, 120); t = tarr(.42)
    ring = sum(a * np.sin(2 * np.pi * f * p * t) * np.exp(-t * k) for p, a, k in ((1, 1, 14), (1.5, .6, 18), (2.4, .45, 24), (3.7, .3, 32)))
    scrape = hp(nz(len(t), r), 5) * np.exp(-t * 30) * np.minimum(1, t / .003) * .8; thump = np.sin(2 * np.pi * (140 + 20 * v) * t) * np.exp(-t * 35) * .6
    return rv(norm(ring * .55 + scrape + thump), .5, .18, v)
def bow(v):
    r = R(20 + v); t = tarr(.5); twang = np.sin(2 * np.pi * (170 + 25 * v) * t * (1 + .02 * np.exp(-t * 20))) * np.exp(-t * 16) * .8
    whoosh = hp(lp(nz(len(t), r), 3), 60) * np.sin(np.pi * np.minimum(1, t / .5)) ** 2 * .45
    return rv(norm(twang + whoosh), .6, .15, v)
def arrow_hit(v):
    r = R(30 + v); t = tarr(.25); return rv(norm(np.sin(2 * np.pi * (230 + 40 * v) * t) * np.exp(-t * 40) + lp(nz(len(t), r), 8) * np.exp(-t * 55) * .8), .35, .1, v)
def mace(v):
    r = R(40 + v); t = tarr(.6); thud = np.sin(2 * np.pi * (85 + 12 * v) * t * (1 + .3 * np.exp(-t * 30))) * np.exp(-t * 11); clank = sum(a * np.sin(2 * np.pi * (700 + 90 * v) * p * t) * np.exp(-t * k) for p, a, k in ((1, 1, 30), (2.3, .6, 40), (3.3, .4, 55)))
    return rv(norm(thud * 1.2 + clank * .35 + lp(nz(len(t), r), 10) * np.exp(-t * 45) * .6), .7, .25, v)
def musket(v):
    r = R(50 + v); t = tarr(1.3); crack = hp(nz(len(t), r), 3) * np.exp(-t * 120) * .9; boom = lp(nz(len(t), r), 70) * np.exp(-t * 8); thump = np.sin(2 * np.pi * (58 + 6 * v) * t) * np.exp(-t * 9)
    return rv(norm(crack + boom * 1.2 + thump * 1.0), 1.4, .5, v)
def cannon():
    r = R(60); t = tarr(2.2); boom = lp(nz(len(t), r), 160) * np.exp(-t * 3.6); thump = np.sin(2 * np.pi * 42 * t * (1 + .5 * np.exp(-t * 6))) * np.exp(-t * 4.5)
    return rv(norm(boom * 1.4 + thump * 1.3 + hp(nz(len(t), r), 3) * np.exp(-t * 60) * .7, .95), 2.2, .6, 3)
def pick(v):
    r = R(70 + v); t = tarr(.28); return rv(norm(np.sin(2 * np.pi * (1050 + 160 * v) * t) * np.exp(-t * 28) + .6 * hp(nz(len(t), r), 4) * np.exp(-t * 60) + np.sin(2 * np.pi * 120 * t) * np.exp(-t * 30) * .5), .4, .12, v)
def death(v):
    r = R(80 + v); t = tarr(.9); fall = lp(nz(len(t), r), 30) * np.exp(-t * 7) * np.minimum(1, t / .05); thud = np.sin(2 * np.pi * (70 - 8 * v) * t) * np.exp(-t * 14) * (t > .08)
    clatter = sum(np.roll(hp(nz(len(t), r), 4) * np.exp(-t * 40), int(SR * d)) * (0.5 - .1 * i) for i, d in enumerate((0.0, .09, .17, .28)))
    return rv(norm(fall * .8 + thud * 1.2 + clatter * .4), .8, .22, v)
def coin(v):
    t1, t2 = tarr(.1), tarr(.32); a = np.sin(2 * np.pi * (1320 + 110 * v) * t1) * np.exp(-t1 * 22); b = np.sin(2 * np.pi * (1760 + 150 * v) * t2) * np.exp(-t2 * 10) + .3 * np.sin(2 * np.pi * 3520 * t2) * np.exp(-t2 * 16)
    return rv(norm(np.concatenate([a, b])), .5, .2, v)
def statue(v):
    r = R(90 + v); t = tarr(.7); return rv(norm(lp(nz(len(t), r), 22) * np.exp(-t * 7) + np.sin(2 * np.pi * (110 - 14 * v) * t) * np.exp(-t * 9) + hp(nz(len(t), r), 4) * np.exp(-t * 70) * .5), 1.0, .3, v)
def collapse():
    r = R(95); t = tarr(3.6); rumble = lp(nz(len(t), r), 90) * (.5 + .5 * np.sin(2 * np.pi * 7 * t)) * np.exp(-t * .9) * np.minimum(1, t / .2)
    debris = sum(np.roll(hp(nz(len(t), R(i)), 4) * np.exp(-t * 18), int(SR * d)) * .3 for i, d in enumerate((.1, .4, .9, 1.4, 2.0), 1))
    return rv(norm(rumble * 1.4 + debris + np.sin(2 * np.pi * 38 * t) * np.exp(-t * 1.2)), 2.6, .6, 4)
def horn(f=146.8, d=1.8):
    return rv(norm(brass(f, d) + .5 * brass(f * 1.5, d)), 1.6, .4, 5)
def whoosh(d=.6, up=True):
    r = R(1); t = tarr(d); b = nz(len(t), r); y = hp(lp(b, 4), 40) * np.sin(np.pi * t / d) ** 1.5; return rv(norm(y), .7, .2, 2)
# ---- ability stingers, one per hero ----
def ability(h):
    if h == 0:   # Dara: raised banner - a rising brass call and a drum hit
        return norm(rv(stack((brass(hz(55), .5), 0, .6), (brass(hz(62), 1.4), .45, .7), (brass(hz(66), 1.2), .6, .4), (taiko(.9), .45, .8)), 1.4, .35, 6))
    if h == 1:   # Rizgar: a single crack and a long echo
        t = tarr(2.0); r = R(7); return norm(rv(hp(nz(len(t), r), 2) * np.exp(-t * 90) + lp(nz(len(t), r), 50) * np.exp(-t * 10) * .8 + np.sin(2 * np.pi * 70 * t) * np.exp(-t * 12), 2.4, .8, 7))
    if h == 2:   # Sorana: charge - galloping hooves under a rising roar
        r = R(8); hoof = lp(nz(int(.25 * SR), r), 20) * np.exp(-tarr(.25) * 30)[: int(.25 * SR)]
        return norm(rv(stack(*[(hoof, .09 * k, .3 + .05 * k) for k in range(14)], (whoosh(1.4), 0, .6), (horn(120, 1.2), .1, .35)), 1.0, .3, 8))
    if h == 3:   # Halim: portable cannon
        return cannon()
    if h == 4:   # Lin: shield wall - metallic chords
        t = tarr(1.4); y = sum(a * np.sin(2 * np.pi * f * p * t) * np.exp(-t * k) for f in (330, 495) for p, a, k in ((1, 1, 4), (2.76, .5, 7), (5.4, .3, 12))); return norm(rv(y + lp(nz(len(t), R(9)), 12) * np.exp(-t * 30), 1.3, .4, 9))
    t = tarr(1.1); return norm(rv(stack((whoosh(1.1), 0, 1.0), (np.sin(2 * np.pi * 620 * t * (1 + t * .8)) * np.exp(-t * 3), 0, .25)), .9, .25, 10))   # Tomris: whirlwind
# ---- UI ----
def ui_tap():
    t = tarr(.09); return norm(np.sin(2 * np.pi * 880 * t) * np.exp(-t * 55) + .4 * np.sin(2 * np.pi * 1760 * t) * np.exp(-t * 70), .6)
def ui_back():
    t = tarr(.12); return norm(np.sin(2 * np.pi * 520 * t) * np.exp(-t * 40) + .3 * np.sin(2 * np.pi * 260 * t) * np.exp(-t * 30), .6)
def ui_confirm():
    t = tarr(.45); y = bell(hz(74), .6)[: len(t)] + .6 * bell(hz(81), .6)[: len(t)]; return norm(rv(y, .6, .2, 11), .7)
def ui_error():
    t = tarr(.3); return norm(np.sign(np.sin(2 * np.pi * 140 * t)) * np.exp(-t * 12) * .5 + np.sin(2 * np.pi * 110 * t) * np.exp(-t * 14), .55)
# ---- ambience loops (seamless by cross-fading the ends) ----
def loopify(x, xf=1.5):
    n = int(xf * SR); head, tail = x[:n].copy(), x[-n:].copy(); body = x[n:-n].copy(); w = np.linspace(0, 1, n)
    mid = tail * (1 - w) + head * w; return np.concatenate([mid, body])[: len(x) - n]
def rain(d=14):
    r = R(100); x = nz(int((d + 3) * SR), r); y = hp(lp(x, 2), 30) * .6 + lp(x, 12) * .5
    drops = np.zeros(len(x)); idx = r.integers(0, len(x) - 400, int(d * 70)); 
    for i in idx: drops[i:i + 200] += hp(nz(200, r), 3) * np.exp(-np.arange(200) / 30.) * r.uniform(.2, .7)
    return norm(loopify(y + drops * .5, 1.5), .55)
def wind(d=16):
    r = R(101); t = np.arange(int((d + 3) * SR)) / SR; x = lp(nz(len(t), r), 90) * (.6 + .4 * np.sin(2 * np.pi * .13 * t) * np.sin(2 * np.pi * .071 * t + 1)) + lp(nz(len(t), r), 20) * .25
    return norm(loopify(x, 1.5), .5)
def crowd(d=16):
    r = R(102); t = np.arange(int((d + 3) * SR)) / SR; base = lp(nz(len(t), r), 8) * (.5 + .5 * np.sin(2 * np.pi * .21 * t) ** 2)
    shouts = np.zeros(len(t))
    for _ in range(int(d * 1.2)):
        i = int(r.uniform(0, len(t) - SR)); L = int(r.uniform(.25, .7) * SR); tt = np.arange(L) / SR; f0 = r.uniform(110, 190)
        v = sum(np.sin(2 * np.pi * f0 * h * tt * (1 + .1 * np.sin(8 * tt))) * g for h, g in ((1, 1), (2, .5), (3, .6), (4, .3), (7, .15))) * np.sin(np.pi * tt / tt[-1]) ** 2; shouts[i:i + L] += v * r.uniform(.15, .4)
    clank = np.zeros(len(t))
    for _ in range(int(d * 2)): i = int(r.uniform(0, len(t) - SR)); s = sword(int(r.integers(0, 3)))[: SR // 2]; clank[i:i + len(s)] += s * r.uniform(.1, .35)
    return norm(loopify(base * .5 + shouts * .5 + clank * .6, 1.5), .5)
def fire(d=12):
    r = R(103); t = np.arange(int((d + 3) * SR)) / SR; x = lp(nz(len(t), r), 30) * .5 + hp(lp(nz(len(t), r), 2), 100) * .15; cr = np.zeros(len(t))
    for i in r.integers(0, len(t) - 400, int(d * 40)): cr[i:i + 300] += hp(nz(300, r), 3) * np.exp(-np.arange(300) / 40.) * r.uniform(.2, 1.0)
    return norm(loopify(x + cr * .6, 1.5), .5)

if __name__ == "__main__":
    root = sys.argv[1] if len(sys.argv) > 1 else "."; d = f"{root}/assets/sfx"; os.makedirs(d, exist_ok=True)
    out = {}
    for v in range(3): out[f"sword_{v}"] = sword(v); out[f"death_{v}"] = death(v)
    for v in range(2): out.update({f"bow_{v}": bow(v), f"arrowhit_{v}": arrow_hit(v), f"mace_{v}": mace(v), f"musket_{v}": musket(v), f"pick_{v}": pick(v), f"coin_{v}": coin(v), f"statue_{v}": statue(v)})
    out.update(cannon=cannon(), collapse=collapse(), horn=horn(), spawn=horn(196, .9), ui_tap=ui_tap(), ui_back=ui_back(), ui_confirm=ui_confirm(), ui_error=ui_error(),
               thunder_0=rv(norm(thunder(5)), 2.0, .5, 1), thunder_1=rv(norm(thunder(6)), 2.0, .5, 2), amb_rain=rain(), amb_wind=wind(), amb_crowd=crowd(), amb_fire=fire())
    for h in range(6): out[f"ability_{h}"] = ability(h)
    for k, x in out.items(): save(f"{d}/{k}.wav", norm(x, .85) if not k.startswith("amb_") else x)
    print(len(out), "files", sum(os.path.getsize(f"{d}/{f}") for f in os.listdir(d)) // 1024, "KB")
