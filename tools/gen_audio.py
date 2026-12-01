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
    """Round, soft voices. No inharmonic sparkle partials; slower attack; the highs are rolled off."""
    t = np.arange(int(SR * dur)) / SR
    if kind == "box":     # warm music box: mostly the fundamental, a little second partial
        parts = [(1, 1.0, 2.0), (2, 0.16, 3.2), (3, 0.03, 5.0)]
        attack = 0.018
    elif kind == "felt":  # felt piano: round, with a soft low body
        parts = [(1, 1.0, 1.3), (2, 0.28, 2.0), (3, 0.07, 3.0), (0.5, 0.18, 1.5)]
        attack = 0.014
    else:                 # night: very soft, slow, hollow
        parts = [(1, 1.0, 0.9), (2, 0.10, 1.6)]
        attack = 0.05
    s = sum(a * np.sin(2 * np.pi * f * p * t) * np.exp(-d * t) for p, a, d in parts)
    att = np.minimum(1.0, t / attack) ** 2
    return s * att * vel * 0.5

def pad(freqs, dur, attack, release, amp=0.12):
    freqs = [f / 2 if f > 520 else f for f in freqs]   # warm register, but not so low that phone speakers lose it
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
    cfg = {"day": dict(kind="box" if place == "garden" else "felt", gap=(3.2, 5.5), oct=0, vel=0.6, padamp=0.16, wet=0.5, lp=2000),
           "dusk": dict(kind="felt", gap=(4.0, 6.5), oct=0, vel=0.55, padamp=0.18, wet=0.55, lp=1700),
           "night": dict(kind="bell", gap=(6.0, 9.5), oct=0, vel=0.45, padamp=0.16, wet=0.6, lp=1300)}[tod]
    seg = LEN / len(chords)
    for i, ch in enumerate(chords):
        add(buf, pad([hz(midi(n)) for n in ch], seg + 4.0, 3.5, 4.0, cfg["padamp"]), i * seg - 0.8)
    t = 0.8; last = 3
    while t < LEN - 2.0:
        step = int(np.clip(last + rng.integers(-2, 3), 0, len(scale) - 1))
        if tod == "night":
            step = int(np.clip(step, 0, 5))
        m = midi(scale[step]) + 12 * cfg["oct"]
        add(buf, pluck(hz(m), 3.2, cfg["kind"], cfg["vel"] * rng.uniform(0.7, 1.0)), t)
        last = step
        t += rng.uniform(*cfg["gap"])
    buf = reverb(buf, 3.6, cfg["wet"], 3)
    buf = lowpass(buf, cfg["lp"])
    return norm(buf, {"day": 0.34, "dusk": 0.30, "night": 0.26}[tod])

# ---------------- ambience ----------------
def chirp(base, dur, rng):
    t = np.arange(int(SR * dur)) / SR
    sweep = base * (1 + 0.18 * np.sin(2 * np.pi * rng.uniform(5, 10) * t) * np.exp(-t * 5) + rng.uniform(-0.1, 0.1) * t / dur)
    return np.sin(2 * np.pi * np.cumsum(sweep) / SR) * np.sin(np.pi * t / dur) ** 2 * 0.5

def put(out, sig, start):
    idx = (np.arange(len(sig)) + int(start * SR)) % len(out)
    np.add.at(out, idx, sig)

def breeze(N, L, rng, cutoff, depth):
    b = lowpass(rng.standard_normal(N), cutoff)
    b = highpass(b, 60)
    t = np.arange(N) / SR
    lfo = 1 - depth + depth * (0.5 + 0.5 * np.sin(2 * np.pi * 2 * t / L + 1.0)) * (0.6 + 0.4 * np.sin(2 * np.pi * 3 * t / L))
    return b / np.abs(b).max() * lfo

def ambience(place, tod, L=20.0):
    rng = np.random.default_rng(sum(map(ord, place + tod)) + 7)
    N = int(SR * L); t = np.arange(N) / SR
    if place == "garden":
        out = breeze(N, L, rng, 380, 0.5) * {"day": 0.34, "dusk": 0.36, "night": 0.22}[tod]   # warm, low breeze
        if tod in ("day", "dusk"):
            count = 7 if tod == "day" else 3
            birds = np.zeros(N)
            for _ in range(count):
                start = rng.uniform(0, L); base = rng.uniform(1700, 2700)
                for k in range(rng.integers(1, 3)):
                    put(birds, chirp(base * rng.uniform(0.92, 1.08), rng.uniform(0.12, 0.2), rng) * 0.2, start + k * 0.25)
            out += lowpass(birds, 3200)
        else:
            for voice, f0 in enumerate((3600, 3900, 3300)):   # soft crickets, lowered and rolled off
                rate = 24 + voice * 2
                cyc = round((0.28 + voice * 0.05) * L) / L
                gate = np.clip(np.sin(2 * np.pi * cyc * t + voice * 2.0) * 2.5, 0, 1)
                pulse = lowpass((np.sin(2 * np.pi * rate * t) > 0.3).astype(float), 90)
                out += np.sin(2 * np.pi * f0 * t) * pulse * gate * 0.04
            out = lowpass(out, 3800)
    else:   # bookshop: room tone, a soft fireplace, and rain on the window at night
        out = breeze(N, L, rng, 160, 0.25) * 0.28        # low room tone
        crackle = np.zeros(N)
        rate = {"day": 3.0, "dusk": 5.0, "night": 4.0}[tod]
        for _ in range(int(rate * L)):
            n = int(SR * rng.uniform(0.004, 0.02))
            click = rng.standard_normal(n) * np.exp(-np.arange(n) / n * 5) * rng.uniform(0.05, 0.5) ** 2
            put(crackle, click, rng.uniform(0, L))
        crackle = lowpass(highpass(crackle, 400), 2600)
        glow = lowpass(rng.standard_normal(N), 220) * (0.6 + 0.4 * np.sin(2 * np.pi * 4 * t / L))
        out += crackle / (np.abs(crackle).max() + 1e-9) * 0.35 + glow / np.abs(glow).max() * 0.12
        if tod == "night":
            rain = lowpass(highpass(rng.standard_normal(N), 1400), 5200) * (0.8 + 0.2 * np.sin(2 * np.pi * 3 * t / L))
            out += rain / np.abs(rain).max() * 0.17
    return norm(out, {"day": 0.34, "dusk": 0.32, "night": 0.28}[tod])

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
    return norm(lowpass(x, 3200), {"button": 0.22, "invalid": 0.2}.get(name, 0.36))

if __name__ == "__main__":
    for place in ("garden", "bookshop"):
        for tod in ("day", "dusk", "night"):
            save(f"music_{place}_{tod}", music(place, tod), 2)
    for place in ("garden", "bookshop"):
        for tod in ("day", "dusk", "night"):
            save(f"amb_{place}_{tod}", ambience(place, tod), 2)
    for n in ("button", "select", "place", "invalid", "reveal", "merge", "discover", "restore", "complete"):
        save(f"sfx_{n}", sfx(n), 3)
    print(sorted(os.listdir(OUT)))
