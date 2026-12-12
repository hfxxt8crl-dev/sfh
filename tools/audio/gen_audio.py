#!/usr/bin/env python3
"""Procedural sound effects + music loops for Banner of Ashes -> assets/sfx/*.wav (22.05 kHz, mono, 16-bit)."""
import sys, os, wave
import numpy as np
SR = 22050
rng = np.random.default_rng(7)

def t_(d): return np.arange(int(SR * d)) / SR
def env(t, k): return np.exp(-t * k)
def lowpass(x, n): return np.convolve(x, np.ones(n) / n, mode="same")
def noise(d): return rng.normal(0, 1, int(SR * d))
def sine(f, d, ph=0): t = t_(d); return np.sin(2 * np.pi * f * t + ph)
def sweep(f0, f1, d): t = t_(d); f = f0 + (f1 - f0) * t / d; return np.sin(2 * np.pi * np.cumsum(f) / SR)
def norm(x, peak=0.8): m = np.max(np.abs(x)) or 1; return x / m * peak
def save(path, x):
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())

def sword():
    t = t_(0.28); hiss = (noise(0.28) - lowpass(noise(0.28), 6)) * env(t, 22)
    ring = (np.sin(2 * np.pi * 2300 * t) + 0.7 * np.sin(2 * np.pi * 3400 * t) + 0.4 * np.sin(2 * np.pi * 5100 * t)) * env(t, 18)
    return norm(0.8 * hiss + 0.5 * ring)
def arrow():
    t = t_(0.3); sw = (noise(0.3) - lowpass(noise(0.3), 10)) * np.sin(np.pi * t / 0.3) ** 2
    return norm(0.6 * sw + 0.5 * sine(190, 0.3) * env(t, 20))
def shot():
    t = t_(0.7); boom = lowpass(noise(0.7), 40) * env(t, 7); thump = sine(62, 0.7) * env(t, 9); crack = noise(0.7) * env(t, 60)
    return norm(1.2 * boom + 0.9 * thump + 0.6 * crack, 0.9)
def mace():
    t = t_(0.3); return norm(sine(110, 0.3) * env(t, 16) + 0.6 * lowpass(noise(0.3), 12) * env(t, 25) + 0.3 * sine(840, 0.3) * env(t, 30))
def pick():
    t = t_(0.2); return norm(sine(980, 0.2) * env(t, 35) + 0.5 * noise(0.2) * env(t, 50))
def death():
    t = t_(0.5); return norm(sweep(320, 70, 0.5) * env(t, 5) + 0.3 * lowpass(noise(0.5), 8) * env(t, 8))
def buy():
    a = sine(880, 0.12) * env(t_(0.12), 14); b = sine(1320, 0.2) * env(t_(0.2), 12); return norm(np.concatenate([a, b]))
def statue_hit():
    t = t_(0.45); return norm(lowpass(noise(0.45), 30) * env(t, 9) + 0.9 * sine(140, 0.45) * env(t, 10) + 0.4 * noise(0.45) * env(t, 70))
def ability():
    t = t_(0.7); return norm(sweep(220, 880, 0.7) * np.sin(np.pi * t / 0.7) + 0.4 * sweep(330, 1320, 0.7) * np.sin(np.pi * t / 0.7))
def arp(freqs, step, tail):
    parts = []
    for i, f in enumerate(freqs):
        d = tail if i == len(freqs) - 1 else step; t = t_(d); parts.append((sine(f, d) + 0.4 * sine(2 * f, d)) * env(t, 4 if i == len(freqs) - 1 else 9))
    return norm(np.concatenate(parts))
def win(): return arp([293.66, 349.23, 440.0, 587.33], 0.16, 0.9)
def lose(): return arp([440.0, 349.23, 293.66, 220.0], 0.22, 1.0)

NOTE = lambda n: 440.0 * 2 ** ((n - 69) / 12)
def music(bpm, bars, density, seed, drums, root=50):                 # D minor pentatonic, loops seamlessly
    r = np.random.default_rng(seed); beat = 60.0 / bpm; total = bars * 4 * beat; tail = 2.0
    buf = np.zeros(int(SR * (total + tail)))
    def add(x, at): i = int(SR * at); buf[i:i + len(x)] += x[: len(buf) - i]
    scale = [0, 3, 5, 7, 10]
    for b in range(bars):
        at = b * 4 * beat; chord = root + [0, 0, -2, -4][b % 4]                              # i - i - bVII - bVI feel
        for iv in (0, 7, 12):
            d = 4 * beat + 1.0; t = t_(d); pad = np.sin(2 * np.pi * NOTE(chord + iv - 12) * t) * (0.5 + 0.5 * np.sin(2 * np.pi * 0.25 * t))
            add(0.12 * pad * np.minimum(1, t / 0.6) * np.minimum(1, (d - t) / 0.8), at)
        step = 0
        for i in range(8):
            if r.random() < density:
                n = root + 12 + scale[r.integers(0, 5)] + (12 if r.random() < 0.2 else 0); d = 1.4; t = t_(d)
                add(0.22 * (np.sin(2 * np.pi * NOTE(n) * t) + 0.35 * np.sin(4 * np.pi * NOTE(n) * t)) * env(t, 3.2), at + i * beat / 2)
        if drums:
            for k in range(4):
                t = t_(0.3); add(0.5 * sweep(110, 45, 0.3) * env(t, 12), at + k * beat)
                if k % 2 == 1: t = t_(0.15); add(0.18 * noise(0.15) * env(t, 28), at + k * beat + beat / 2)
    out = buf[: int(SR * total)].copy(); wrap = buf[int(SR * total):]; out[: len(wrap)] += wrap     # fold the tail for a seamless loop
    return norm(out, 0.55)

if __name__ == "__main__":
    root = sys.argv[1] if len(sys.argv) > 1 else "."; d = f"{root}/assets/sfx"; os.makedirs(d, exist_ok=True)
    for name, x in {"sfx_sword": sword(), "sfx_arrow": arrow(), "sfx_shot": shot(), "sfx_mace": mace(), "sfx_pick": pick(), "sfx_death": death(),
                    "sfx_buy": buy(), "sfx_statue": statue_hit(), "sfx_ability": ability(), "sfx_win": win(), "sfx_lose": lose(),
                    "music_intro": music(58, 12, 0.35, 3, False), "music_battle": music(118, 16, 0.55, 11, True)}.items():
        save(f"{d}/{name}.wav", x)
    print(sorted(os.listdir(d)))
