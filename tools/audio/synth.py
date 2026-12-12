"""Small additive/percussion synth + stereo mixer with convolution reverb (numpy only)."""
import numpy as np
SR = 44100
_rng = np.random.default_rng(2024)

def hz(m): return 440.0 * 2 ** ((m - 69) / 12)
def tarr(d): return np.arange(int(round(d * SR))) / SR
def noise(d, rng=None): return (rng or _rng).normal(0, 1, int(round(d * SR)))
def nz(n, rng=None): return (rng or _rng).normal(0, 1, int(n))
def lp(x, n):                                   # moving-average low-pass (n samples)
    n = max(1, int(n)); c = np.cumsum(np.insert(x, 0, 0.0)); y = (c[n:] - c[:-n]) / n
    return np.concatenate([np.full(n // 2, y[0]), y, np.full(len(x) - len(y) - n // 2, y[-1])])[: len(x)]
def hp(x, n): return x - lp(x, n)
def fade(x, a=0.005, r=0.01):
    n = len(x); na, nr = min(n, int(a * SR)), min(n, int(r * SR)); y = x.copy()
    if na: y[:na] *= np.linspace(0, 1, na)
    if nr: y[-nr:] *= np.linspace(1, 0, nr)
    return y

def adsr(n, a, d, s, r):
    a, d, r = int(a * SR), int(d * SR), int(r * SR); sus = max(0, n - a - d - r)
    e = np.concatenate([np.linspace(0, 1, max(a, 1)), np.linspace(1, s, max(d, 1)), np.full(sus, s), np.linspace(s, 0, max(r, 1))])
    return e[:n] if len(e) >= n else np.pad(e, (0, n - len(e)))

def additive(f, dur, amps, a=0.02, d=0.1, s=0.8, r=0.15, vib=(0.0, 0.0), detunes=(0.0,), decay=0.0, bright_rise=0.0):
    """amps[h-1] = amplitude of harmonic h. decay = extra per-harmonic exponential decay; bright_rise slows the attack of upper harmonics."""
    n = int((dur + r) * SR); t = np.arange(n) / SR; out = np.zeros(n)
    vibr = vib[1] * np.sin(2 * np.pi * vib[0] * t) * np.minimum(1.0, t / 0.5) if vib[1] else 0.0
    for dt in detunes:
        fq = f * 2 ** ((dt + vibr) / 1200.0); ph = 2 * np.pi * np.cumsum(np.broadcast_to(fq, (n,))) / SR
        for h, am in enumerate(amps, 1):
            if f * h > SR * 0.45: break
            g = am * (np.exp(-decay * h * t) if decay else 1.0)
            if bright_rise and h > 2: g = g * np.minimum(1.0, t / (bright_rise * (1 + 0.15 * h)))
            out += g * np.sin(h * ph)
    return out * adsr(n, a, d, s, r) / max(1, len(detunes))

# ---- instruments (mono arrays) ----
def oud(f, dur=1.2):         # plucked string: bright attack, upper harmonics die first
    y = additive(f, dur, [1, .75, .55, .4, .28, .2, .14, .09, .06], a=0.003, d=0.0, s=1.0, r=0.05, decay=2.6)
    return y * np.exp(-np.arange(len(y)) / SR * 2.4)
def duduk(f, dur=2.0):       # reedy: odd harmonics, vibrato, breath
    y = additive(f, dur, [1, .15, .75, .1, .55, .08, .35, .05, .2, .03], a=0.09, d=0.12, s=0.85, r=0.3, vib=(5.4, 14), detunes=(-3, 3))
    br = hp(nz(len(y)), 40) * 0.04 * adsr(len(y), 0.1, 0.1, 0.6, 0.3); return y + lp(br, 3)
def strings(f, dur=3.0):     # ensemble pad
    return additive(f, dur, [1, .5, .33, .25, .2, .16, .13, .11, .09, .07, .06, .05], a=0.35, d=0.2, s=0.85, r=0.6, vib=(4.8, 6), detunes=(-9, -3, 4, 10))
def strings_stac(f, dur=0.25):
    return additive(f, dur, [1, .5, .33, .25, .2, .16, .13, .11], a=0.01, d=0.08, s=0.5, r=0.08, detunes=(-6, 6))
def brass(f, dur=1.0):
    return additive(f, dur, [1, .9, .8, .7, .6, .5, .4, .3, .22, .16, .1], a=0.06, d=0.1, s=0.85, r=0.15, detunes=(-4, 4), bright_rise=0.12)
def choir(f, dur=3.0):       # "ah" formants over detuned voices
    amps = []
    for h in range(1, 28):
        fh = f * h; g = sum(w * np.exp(-((fh - c) / bw) ** 2) for c, bw, w in ((800, 150, 1.0), (1150, 180, .6), (2900, 350, .25)))
        amps.append((0.02 + g) / h ** 0.5)
    return additive(f, dur, amps, a=0.5, d=0.2, s=0.85, r=0.8, vib=(5.0, 9), detunes=(-12, -5, 0, 6, 13))
def bass(f, dur=0.6):
    return (lambda y: y * np.exp(-np.arange(len(y)) / SR * 3.0))(additive(f, dur, [1, .5, .2, .1], a=0.004, d=0.0, s=1.0, r=0.05))
def bell(f, dur=2.5):
    t = tarr(dur); y = sum(a * np.sin(2 * np.pi * f * p * t) * np.exp(-t * k) for p, a, k in ((1, 1, 1.6), (2.76, .5, 2.6), (5.4, .3, 4.0), (8.93, .15, 6.0)))
    return fade(y, 0.002, 0.05)
def pad_drone(f, dur):
    return additive(f, dur, [1, .6, .3, .15], a=1.5, d=0.5, s=0.9, r=1.5, vib=(0.2, 4), detunes=(-6, 0, 6))

def taiko(power=1.0):
    t = tarr(0.9); fq = 52 + 78 * np.exp(-t * 16); body = np.sin(2 * np.pi * np.cumsum(fq) / SR) * np.exp(-t * 5.0)
    return (body + 0.35 * noise(0.9) * np.exp(-t * 90) + 0.25 * lp(noise(0.9), 30) * np.exp(-t * 12)) * power
def tom(f0=110):
    t = tarr(0.5); fq = f0 + 60 * np.exp(-t * 20); return np.sin(2 * np.pi * np.cumsum(fq) / SR) * np.exp(-t * 9) + 0.15 * noise(0.5) * np.exp(-t * 60)
def daf(slap=False):
    t = tarr(0.35)
    if slap: return hp(noise(0.35), 12) * np.exp(-t * 32) * 0.6 + np.sin(2 * np.pi * 380 * t) * np.exp(-t * 24) * 0.4
    return np.sin(2 * np.pi * 150 * t) * np.exp(-t * 14) + 0.2 * lp(noise(0.35), 16) * np.exp(-t * 30)
def snare():
    t = tarr(0.3); return hp(noise(0.3), 8) * np.exp(-t * 20) * 0.7 + np.sin(2 * np.pi * 190 * t) * np.exp(-t * 28) * 0.5
def cymbal(d=2.8):
    t = tarr(d); return hp(noise(d), 4) * np.exp(-t * 1.9) * 0.5
def anvil(f=520):
    t = tarr(1.6); y = sum(a * np.sin(2 * np.pi * f * p * t) * np.exp(-t * k) for p, a, k in ((1, 1, 5), (2.76, .8, 7), (5.4, .5, 11), (8.93, .3, 16), (13.3, .15, 22)))
    return y + 0.4 * hp(noise(1.6), 6) * np.exp(-t * 60)
def thunder(d=4.5):
    t = tarr(d); x = lp(noise(d), 60) * (0.6 + 0.4 * np.sin(2 * np.pi * 3.1 * t + 1)) * np.exp(-t * 0.9) * np.minimum(1, t / 0.15)
    return x / (np.abs(x).max() + 1e-9)

class Mix:
    def __init__(self, dur, loop=False, tail=4.0):
        self.dur, self.loop, self.tail = dur, loop, tail; n = int((dur + tail) * SR) + 1
        self.dry = np.zeros((n, 2)); self.wet = np.zeros((n, 2))
    def add(self, sig, t, gain=1.0, pan=0.0, send=0.2):
        i = int(t * SR); sig = np.asarray(sig, float)
        if i < 0 or i >= len(self.dry): return
        sig = sig[: len(self.dry) - i]; a = (pan + 1) * np.pi / 4; l, r = np.cos(a) * gain, np.sin(a) * gain
        self.dry[i:i + len(sig), 0] += sig * l; self.dry[i:i + len(sig), 1] += sig * r
        if send: self.wet[i:i + len(sig), 0] += sig * l * send; self.wet[i:i + len(sig), 1] += sig * r * send
    def render(self, rt60=2.6, wet=1.0, target_rms=0.11):
        n = len(self.dry); ir_n = int(rt60 * SR); rng = np.random.default_rng(5); k = np.arange(ir_n) / SR
        irs = [rng.normal(0, 1, ir_n) * np.exp(-k * 6.9 / rt60) * np.minimum(1, k / 0.02) for _ in range(2)]
        irs = [lp(ir, 3) for ir in irs]; size = 1 << int(np.ceil(np.log2(n + ir_n)))
        out = self.dry.copy()
        for ch in range(2):
            w = np.fft.irfft(np.fft.rfft(self.wet[:, ch], size) * np.fft.rfft(irs[ch] / np.sqrt((irs[ch] ** 2).sum()), size), size)[:n]
            out[:, ch] += w * 0.9 * wet
        m = int(self.dur * SR)
        if self.loop:                                   # fold the tail back onto the start: seamless loop
            tail = out[m:]; out = out[:m].copy(); out[: len(tail)] += tail[: len(out)]
        else:
            out = out[: m + int(2.5 * SR)]; out[-int(2.0 * SR):] *= np.linspace(1, 0, int(2.0 * SR))[:, None]
        for ch in range(2): out[:, ch] -= out[:, ch].mean()
        rms = np.sqrt((out ** 2).mean()); out = out * (target_rms / (rms + 1e-9)); out = np.tanh(out * 1.15) / 1.15   # gentle limiter
        pk = np.abs(out).max(); return out * (0.89 / pk if pk > 0.89 else 1.0)
