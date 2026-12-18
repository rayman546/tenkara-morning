#!/usr/bin/env python3
"""sfx-synth: generate the game's placeholder sound effects and ambience beds procedurally (numpy only, deterministic).
  tools/sfx-synth.py [outdir] [--only name,name]     default outdir: game/assets/audio/; --only restricts which sounds are written
Writes 16-bit mono 44.1 kHz WAVs and prints one JSON line per file (name, seconds, peak, rms). Placeholders: Topher may replace
any of them with recorded or downloaded sounds of the same name later; the game only cares about the file names."""
import json, os, sys, wave
import numpy as np

SR = 44100
rng = np.random.default_rng(7)


def band(x, lo, hi):
    """Brick-wall band-pass via FFT (fine for noise beds)."""
    f = np.fft.rfft(x); fr = np.fft.rfftfreq(len(x), 1 / SR)
    f[(fr < lo) | (fr > hi)] = 0
    return np.fft.irfft(f, len(x))


def tilt(x, db_per_oct):
    """Spectral tilt (pink/brown-ish colouring)."""
    f = np.fft.rfft(x); fr = np.fft.rfftfreq(len(x), 1 / SR); fr[0] = 1
    f *= (fr / 1000.0) ** (db_per_oct / 6.02)
    return np.fft.irfft(f, len(x))


def env(n, a, d, curve=4.0):
    t = np.arange(n) / SR
    e = np.minimum(1, t / max(a, 1e-4)) * np.exp(-curve * np.maximum(0, t - a) / max(d, 1e-4))
    return e


def norm(x, peak=0.8):
    m = np.max(np.abs(x)) or 1
    return x / m * peak


def smooth_noise(n, rate_hz):
    """Slow random modulation, 0..1."""
    k = max(2, int(n / SR * rate_hz) + 2)
    pts = rng.random(k)
    return np.interp(np.linspace(0, k - 1, n), np.arange(k), pts)


def seamless(x, fade_s=1.5):
    """Crossfade the tail into the head so the file loops without a click."""
    n = int(fade_s * SR); head, body, tail = x[:n], x[n:-n], x[-n:]
    w = np.linspace(0, 1, n)
    return np.concatenate([tail * (1 - w) + head * w, body])


def droplets(n, per_s, lo, hi, dur=(0.01, 0.05), amp=0.25):
    out = np.zeros(n)
    for _ in range(int(n / SR * per_s)):
        s = int(rng.integers(0, n - SR // 5)); d = rng.uniform(*dur); m = int(d * SR)
        t = np.arange(m) / SR; f0 = rng.uniform(lo, hi); f1 = f0 * rng.uniform(1.3, 2.2)   # rising "bloop"
        ph = 2 * np.pi * (f0 * t + (f1 - f0) * t * t / (2 * d))
        out[s:s + m] += np.sin(ph) * np.exp(-t / (d / 3)) * amp * rng.uniform(0.3, 1)
    return out


def stream_loop(sec=14):
    n = int((sec + 1.5) * SR); w = rng.standard_normal(n)
    rumble = band(tilt(w, -6), 40, 400) * 0.6
    babble = band(tilt(rng.standard_normal(n), -3), 250, 3500) * (0.35 + 0.65 * smooth_noise(n, 3.0))
    hiss = band(rng.standard_normal(n), 3000, 9000) * 0.08 * (0.5 + 0.5 * smooth_noise(n, 1.0))
    x = norm(rumble) * 0.5 + norm(babble) * 0.6 + norm(hiss) * 0.15 + droplets(n, 9, 500, 1800)
    return norm(seamless(x), 0.55)


def pond_loop(sec=16):
    n = int((sec + 1.5) * SR)
    wind = band(tilt(rng.standard_normal(n), -6), 60, 900) * (0.3 + 0.7 * smooth_noise(n, 0.25))
    lap = band(rng.standard_normal(n), 150, 1200) * smooth_noise(n, 0.6) ** 3
    x = norm(wind) * 0.5 + norm(lap) * 0.35 + droplets(n, 1.2, 400, 1000, amp=0.15)
    return norm(seamless(x), 0.4)


def cast_whoosh():
    n = int(0.45 * SR); t = np.arange(n) / SR; w = rng.standard_normal(n)
    sweep = np.zeros(n)
    for i, c in enumerate(np.linspace(600, 2600, 12)):                  # band sweeping upward = rod moving through air
        seg = slice(i * n // 12, (i + 1) * n // 12 + 400)
        sweep[seg] += band(w, c * 0.7, c * 1.3)[seg]
    return norm(sweep * np.sin(np.pi * t / t[-1]) ** 2, 0.6)


def fly_plop():
    n = int(0.25 * SR); t = np.arange(n) / SR
    f = 900 * np.exp(-t * 18) + 250                                     # quick falling pitch = small object into water
    tone = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 28)
    nz = band(rng.standard_normal(n), 800, 5000) * np.exp(-t * 60) * 0.4
    return norm(tone + nz, 0.55)


def splash(size=1.0, sec=0.6):
    n = int(sec * SR); t = np.arange(n) / SR
    body = band(tilt(rng.standard_normal(n), -2), 200, 6000) * env(n, 0.005, 0.12 * size, 3)
    drops = droplets(n, 30 * size, 700, 2500, amp=0.3) * np.exp(-t * 4 / size)
    return norm(body + drops, 0.5 + 0.25 * min(size, 1.2))


def line_snap():
    n = int(0.3 * SR); t = np.arange(n) / SR
    click = band(rng.standard_normal(n), 2000, 9000) * np.exp(-t * 300)
    twang = np.sin(2 * np.pi * 180 * t) * np.exp(-t * 18) * 0.5
    return norm(click + twang, 0.6)


def footstep(i):
    n = int(0.16 * SR); t = np.arange(n) / SR
    crunch = band(rng.standard_normal(n), 400 + 120 * i, 4500) * env(n, 0.004, 0.05, 3)
    thud = np.sin(2 * np.pi * (90 + 10 * i) * t) * np.exp(-t * 40) * 0.6
    return norm(crunch * 0.7 + thud, 0.35)


def coin():
    n = int(0.5 * SR); t = np.arange(n) / SR
    x = sum(np.sin(2 * np.pi * f * t) * np.exp(-t * k) for f, k in ((1568, 9), (2093, 11), (3136, 14)))
    x[int(0.07 * SR):] += (np.sin(2 * np.pi * 2637 * t) * np.exp(-t * 10))[: n - int(0.07 * SR)] * 0.7
    return norm(x * env(n, 0.002, 0.3, 2), 0.45)


def write(path, x, loop=False):
    x = np.clip(x, -1, 1); pcm = (x * 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
    if loop:
        set_import_loop(path, len(x))
    print(json.dumps({"file": os.path.basename(path), "seconds": round(len(x) / SR, 2), "peak": round(float(np.max(np.abs(x))), 3), "rms": round(float(np.sqrt(np.mean(x * x))), 4), "loop": loop}))


def set_import_loop(wav_path, nframes):
    """Edit the sibling <wav>.import so the file loops seamlessly in Godot
    (edit/loop_mode=1, loop_end = sample count). Idempotent; safe before/after --import."""
    imp = wav_path + ".import"
    if not os.path.exists(imp):
        print(json.dumps({"warn": "no .import yet for %s; run --import then re-run to set loop" % os.path.basename(wav_path)}))
        return
    with open(imp, "r", encoding="utf-8") as fh: txt = fh.read()
    import re
    txt = re.sub(r"^edit/loop_mode=.*$", "edit/loop_mode=1", txt, flags=re.M)
    txt = re.sub(r"^edit/loop_end=.*$", "edit/loop_end=%d" % nframes, txt, flags=re.M)
    with open(imp, "w", encoding="utf-8") as fh: fh.write(txt)


def line_hum():
    """Seamless 2 s loop (docs/design/2026-12-16-fight-cues-fish-loss.md): low tonal hum ~110 Hz with a soft octave and a little air."""
    n = int(2.5 * SR)
    wobble = 1.0 + 0.015 * smooth_noise(n, 1.5)                       # gentle pitch drift
    tone = np.sin(2 * np.pi * 110 * np.cumsum(wobble) / SR)
    tone += 0.4 * np.sin(2 * np.pi * 220 * np.cumsum(wobble) / SR + 0.7)
    air = band(tilt(rng.standard_normal(n), -4), 90, 700) * (0.5 + 0.5 * smooth_noise(n, 2.0))
    x = norm(tone) * 0.7 + norm(air) * 0.25
    return norm(seamless(x, 0.5), 0.6)                                # 2.5 s in, 0.5 s crossfade -> exactly 2.0 s


def line_creak():
    """Seamless 2 s loop: taut creak/squeal, ~900 Hz band with slow wobble."""
    n = int(2.5 * SR)
    wobble = smooth_noise(n, 2.0)                                     # slow 0..1 modulation
    f = 900 * (0.92 + 0.16 * wobble)
    squeal = np.sin(2 * np.pi * np.cumsum(f) / SR)
    scr = band(rng.standard_normal(n), 600, 1600) * (0.3 + 0.7 * wobble)
    grit = band(rng.standard_normal(n), 2000, 5000) * wobble
    x = norm(squeal) * 0.5 + norm(scr) * 0.4 + norm(grit) * 0.15
    return norm(seamless(x, 0.5), 0.55)


def main():
    args = sys.argv[1:]
    only = None
    for a in args:
        if a.startswith("--only"):
            only = a.split("=", 1)[1] if "=" in a else None
            if only is None:
                i = args.index(a); only = args[i + 1]; args = args[:i] + args[i + 2:]
            else:
                args = [x for x in args if x != a]
    out = args[0] if args else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "assets", "audio")
    os.makedirs(out, exist_ok=True)
    sounds = {"amb_stream": stream_loop(), "amb_pond": pond_loop(), "cast_whoosh": cast_whoosh(), "fly_plop": fly_plop(),
              "rise_splash": splash(0.5, 0.45), "fish_splash": splash(1.2, 0.9), "line_snap": line_snap(), "coin": coin()}
    for i in range(3): sounds[f"step_grass_{i}"] = footstep(i)
    # fight-cue loops generated AFTER footsteps so the shared rng never shifts committed step_grass bytes
    sounds["line_hum"] = line_hum(); sounds["line_creak"] = line_creak()
    if only:
        wanted = set(only.split(","))
        sounds = {k: v for k, v in sounds.items() if k in wanted}
    for k, v in sounds.items(): write(os.path.join(out, k + ".wav"), v, loop=(k in ("line_hum", "line_creak")))


main()
