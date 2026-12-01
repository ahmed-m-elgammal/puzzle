#!/usr/bin/env python3
"""Generates every audio file for Little Lines from scratch (pure maths: sines, noise, filters).
Original work, no samples and no third-party assets. Licence: CC0 1.0 (see docs/AUDIO.md).
Run: python3 tools/gen_audio.py  (needs numpy and ffmpeg). Output: assets/audio/*.ogg"""
import numpy as np, subprocess, os, wave, tempfile
SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
os.makedirs(OUT, exist_ok=True)
def hz(m): return 440.0 * 2 ** ((m - 69) / 12)
NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
def midi(n):  # "C4", "F#3"
    o = int(n[-1]); b = NOTE[n[0]] + (1 if "#" in n else 0) - (1 if "b" in n else 0)
    return 12 * (o + 1) + b

def add(buf, sig, start, wrap=True):
    i = int(start * SR); n = len(buf)
    idx = (np.arange(len(sig)) + i) % n if wrap else None
    np.add.at(buf, idx, sig)

def pluck(f, dur, kind="box", vel=1.0):
    t = np.arange(int(SR * dur)) / SR
    if kind == "box":     # music box: bright bell partials
        parts = [(1, 1.0, 3.0), (2.0, 0.35, 5.0), (2.76, 0.12, 7.0), (4.1, 0.05, 9.0)]
    elif kind == "felt":  # soft felt piano
        parts = [(1, 1.0, 1.6), (2, 0.45, 2.6), (3, 0.18, 3.6), (4, 0.06, 5.0)]
    else:                 # warm, slow bell for night
        parts = [(1, 1.0, 1.0), (2, 0.25, 1.8), (3.01, 0.08, 2.5)]
    s = sum(a * np.sin(2 * np.pi * f * p * t) * np.exp(-d * t) for p, a, d in parts)
    att = np.minimum(1.0, t / 0.006)
    return s * att * vel * 0.5

def pad(freqs, dur, attack, release, amp=0.12):
    t = np.arange(int(SR * dur)) / SR
    env = np.minimum(1.0, t / attack) * np.minimum(1.0, (dur - t) / release)
    env = np.clip(env, 0, 1) ** 1.5
    s = 0
    for f in freqs:
        for det in (-0.003, 0.0, 0.003):
            s = s + np.sin(2 * np.pi * f * (1 + det) * t) + 0.25 * np.sin(2 * np.pi * f * 2 * (1 + det) * t)
    return s * env * amp / len(freqs) / 3

def lowpass(x, cutoff):   # circular, so loops stay seamless
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR)
    X *= 1.0 / (1.0 + (f / cutoff) ** 4)
    return np.fft.irfft(X, len(x))
def highpass(x, cutoff):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR)
    X *= (f / cutoff) ** 2 / (1.0 + (f / cutoff) ** 2)
    return np.fft.irfft(X, len(x))

def reverb(x, rt=2.4, wet=0.35, seed=1):
    rng = np.random.default_rng(seed)
    n = int(SR * rt); ir = rng.standard_normal(n) * np.exp(-np.arange(n) / SR * 3.0)
    ir = lowpass(np.pad(ir, (0, 0)), 3500); ir /= np.sqrt((ir ** 2).sum())
    N = len(x); H = np.fft.rfft(ir, N)
    y = np.fft.irfft(np.fft.rfft(x) * H, N)   # circular convolution: tail wraps around the loop
    return x * (1 - wet * 0.5) + y * wet

def norm(x, peak=0.55, rms=None):
    x = x - x.mean()
    x = x / (np.abs(x).max() + 1e-9) * peak
    return x

def save(name, x, q=3):
    x = np.clip(x, -0.98, 0.98)
    with tempfile.TemporaryDirectory() as d:
        p = os.path.join(d, "a.wav")
        with wave.open(p, "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
            w.writeframes((x * 32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", p, "-c:a", "libvorbis", "-q:a", str(q), os.path.join(OUT, name + ".ogg")], check=True)

# ---------------- music: 32 s loops ----------------
LEN = 32.0
def music(place, tod):
    rng = np.random.default_rng(hash((place, tod)) % 2**32 if False else (sum(map(ord, place + tod))))
    buf = np.zeros(int(SR * LEN))
    if place == "garden":
        scale = ["C4", "D4", "E4", "G4", "A4", "C5", "D5", "E5", "G5"]    # major pentatonic
        chords = [["C3", "G3", "E4"], ["A2", "E3", "C4"], ["F2", "C3", "A3"], ["G2", "D3", "B3"]]
    else:
        scale = ["D4", "E4", "F4", "A4", "B4", "D5", "E5", "F5", "A5"]    # D dorian-ish, cosy and a little wistful
        chords = [["D3", "A3", "F4"], ["G2", "D3", "B3"], ["B2", "F3", "D4"], ["A2", "E3", "C4"]]
    cfg = {"day": dict(kind="box" if place == "garden" else "felt", gap=(1.2, 2.4), oct=0, vel=0.75, padamp=0.10, wet=0.30),
           "dusk": dict(kind="felt", gap=(1.8, 3.2), oct=-1, vel=0.7, padamp=0.14, wet=0.38),
           "night": dict(kind="bell", gap=(3.5, 6.0), oct=-1, vel=0.55, padamp=0.12, wet=0.5)}[tod]
    seg = LEN / len(chords)
    for i, ch in enumerate(chords):
        add(buf, pad([hz(midi(n)) for n in ch], seg + 3.0, 2.5, 3.0, cfg["padamp"]), i * seg - 0.5)
    t = 0.8; last = 3
    while t < LEN - 2.0:
        step = int(np.clip(last + rng.integers(-2, 3), 0, len(scale) - 1))
        if tod == "night":
            step = int(np.clip(step, 0, 5))
        m = midi(scale[step]) + 12 * cfg["oct"]
        add(buf, pluck(hz(m), 3.2, cfg["kind"], cfg["vel"] * rng.uniform(0.7, 1.0)), t)
        last = step
        t += rng.uniform(*cfg["gap"])
    buf = reverb(buf, 2.6, cfg["wet"], 3)
    if tod == "night": buf = lowpass(buf, 2500)
    return norm(buf, {"day": 0.5, "dusk": 0.45, "night": 0.38}[tod])

# ---------------- ambience ----------------
def chirp(base, dur, rng):
    t = np.arange(int(SR * dur)) / SR
    sweep = base * (1 + 0.35 * np.sin(2 * np.pi * rng.uniform(8, 18) * t) * np.exp(-t * 6) + rng.uniform(-0.2, 0.2) * t / dur)
    return np.sin(2 * np.pi * np.cumsum(sweep) / SR) * np.sin(np.pi * t / dur) ** 2 * 0.5

def ambience(tod, L=20.0):
    rng = np.random.default_rng({"day": 11, "dusk": 12, "night": 13}[tod])
    N = int(SR * L); t = np.arange(N) / SR
    breeze = lowpass(rng.standard_normal(N), 500)
    breeze = highpass(breeze, 80)
    lfo = 0.6 + 0.4 * np.sin(2 * np.pi * 3 * t / L + 1.0) * np.sin(2 * np.pi * 5 * t / L)
    out = breeze / np.abs(breeze).max() * lfo * {"day": 0.30, "dusk": 0.34, "night": 0.18}[tod]
    if tod in ("day", "dusk"):
        count = 14 if tod == "day" else 5
        for _ in range(count):
            start = rng.uniform(0, L); base = rng.uniform(2300, 3600)
            for k in range(rng.integers(1, 4)):
                add(out, chirp(base * rng.uniform(0.9, 1.1), rng.uniform(0.08, 0.16), rng), start + k * 0.17) if False else None
                c = chirp(base * rng.uniform(0.9, 1.1), rng.uniform(0.08, 0.16), rng)
                idx = (np.arange(len(c)) + int((start + k * 0.17) * SR)) % N
                np.add.at(out, idx, c * 0.18)
    else:
        for voice, f0 in enumerate((4300, 4700, 3900)):   # crickets: pulse trains in slow bursts
            rate = 28 + voice * 3
            burst_rate = 0.35 + voice * 0.07          # bursts per second
            cyc = round(burst_rate * L) / L          # whole cycles per loop keeps it seamless
            gate = np.clip(np.sin(2 * np.pi * cyc * t + voice * 2.0) * 3, 0, 1)
            pulse = (np.sin(2 * np.pi * rate * t) > 0.2).astype(float)
            pulse = lowpass(pulse, 120)
            out += np.sin(2 * np.pi * f0 * t) * pulse * gate * 0.06
    return norm(out, {"day": 0.5, "dusk": 0.45, "night": 0.4}[tod])

# ---------------- SFX ----------------
def env_note(f, dur, kind="box", vel=1.0): return pluck(f, dur, kind, vel)
def sfx(name):
    def seq(notes, kind="box", dur=0.9, vel=1.0, gap=0.09):
        L = max(dur + len(notes) * gap, 0.3); buf = np.zeros(int(SR * (L + 0.2)))
        for i, m in enumerate(notes):
            n = pluck(hz(m), dur, kind, vel); buf[int(i * gap * SR): int(i * gap * SR) + len(n)] += n[: len(buf) - int(i * gap * SR)]
        return buf
    C5, E5, G5, A5, C6, D5, E6, G4, A4, C4 = 72, 76, 79, 81, 84, 74, 88, 67, 69, 60
    table = {
        "button": lambda: seq([79], "felt", 0.16, 0.5),
        "select": lambda: seq([76], "box", 0.28, 0.55),
        "place": lambda: seq([67], "felt", 0.35, 0.8),
        "invalid": lambda: seq([60], "bell", 0.3, 0.35),
        "reveal": lambda: seq([72, 76], "box", 0.5, 0.6, 0.1),
        "merge": lambda: seq([67, 72, 76], "box", 0.6, 0.65, 0.1),
        "discover": lambda: seq([72, 76, 79, 84], "box", 0.8, 0.6, 0.1),
        "restore": lambda: seq([67, 72, 76, 79, 84], "box", 1.1, 0.65, 0.11),
        "complete": lambda: seq([72, 76, 79, 84, 88], "box", 1.4, 0.7, 0.13),
        "tap": lambda: seq([84], "felt", 0.1, 0.4),
    }
    x = table[name]()
    x = reverb(np.pad(x, (0, int(SR * 0.6))), 0.9, 0.25, 5) if name not in ("button", "tap") else np.pad(x, (0, 200))
    fade = int(SR * 0.02); x[-fade:] *= np.linspace(1, 0, fade)
    return norm(x, {"button": 0.3, "invalid": 0.25}.get(name, 0.5))

if __name__ == "__main__":
    for place in ("garden", "bookshop"):
        for tod in ("day", "dusk", "night"):
            save(f"music_{place}_{tod}", music(place, tod), 2)
    for tod in ("day", "dusk", "night"):
        save(f"amb_{tod}", ambience(tod), 2)
    for n in ("button", "select", "place", "invalid", "reveal", "merge", "discover", "restore", "complete"):
        save(f"sfx_{n}", sfx(n), 3)
    print(sorted(os.listdir(OUT)))
