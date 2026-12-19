"""Dükkândaki sesler (4. aşama): ortam sesleri ve ses paketleri. Hepsi burada sentezlenir.

Ortam sesleri (kronometre çalışırken döngüyle çalar; başı ve sonu birbirine bağlanır):
  ortam_yagmur, ortam_kafe, ortam_kutuphane, ortam_somine, ortam_uzay (24 sn, 22.050 Hz)
Ses paketleri (kronometre olaylarının sesleri; Feedback.Sound adlarıyla):
  daktilo_*, piyano_*, telsiz_* x baslat, mola, stop, rekor, rozet, devam (44.100 Hz)

Çıktı: Resources/Sounds/*.wav
Kullanım: python3 tools/make_shop_sounds.py
"""
import os
import wave

import numpy as np
from scipy import signal

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Resources", "Sounds")
rng = np.random.default_rng(7)


def save(name, x, sr, peak=0.7):
    x = np.asarray(x, dtype=np.float64)
    m = np.max(np.abs(x)) or 1.0
    x = x / m * peak
    pcm = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(pcm.tobytes())


def filt(x, sr, lo=None, hi=None, order=2):
    if lo and hi:
        sos = signal.butter(order, [lo, hi], btype="band", fs=sr, output="sos")
    elif lo:
        sos = signal.butter(order, lo, btype="high", fs=sr, output="sos")
    else:
        sos = signal.butter(order, hi, btype="low", fs=sr, output="sos")
    return signal.sosfilt(sos, x)


def noise(n):
    return rng.standard_normal(n)


def brown(n, sr, hi=300):
    return filt(np.cumsum(noise(n)) * 0.02 + noise(n) * 0.05, sr, hi=hi)


def smooth_env(n, sr, rate, lo=0.6, hi=1.0):
    """Yavaşça dalgalanan zarf (rate Hz civarında)"""
    k = max(2, int(n / sr * rate) + 2)
    pts = rng.uniform(lo, hi, k)
    return np.interp(np.linspace(0, k - 1, n), np.arange(k), pts)


def add(x, ev, at):
    a = int(at)
    if a >= len(x):
        return
    b = min(len(x), a + len(ev))
    x[a:b] += ev[:b - a]


def loop(x, sr, fade=2.0):
    """Sonun son `fade` saniyesi başa karışır: döngü dikişsiz olur."""
    f = int(fade * sr)
    body = x[:-f].copy()
    t = np.linspace(0, 1, f)
    body[:f] = body[:f] * np.sqrt(t) + x[-f:] * np.sqrt(1 - t)
    return body


# MARK: Ortam sesleri

def ambient(name, fn, secs=24.0, sr=22050, peak=0.5):
    n = int((secs + 2.0) * sr)
    save(name, loop(fn(n, sr), sr), sr, peak)


def yagmur(n, sr):
    base = filt(noise(n), sr, lo=400, hi=7000) * smooth_env(n, sr, 0.3, 0.75, 1.0)
    rumble = brown(n, sr, 250) * 3
    drops = np.zeros(n)
    d = int(0.004 * sr)
    for at in rng.uniform(0, n, int(n / sr * 40)):
        ev = filt(noise(d), sr, lo=1800, hi=6500) * np.exp(-np.linspace(0, 6, d)) * rng.uniform(0.3, 1.6)
        add(drops, ev, at)
    return base * 0.6 + rumble + drops * 0.9


def kafe(n, sr):
    room = brown(n, sr, 500) * 2
    murmur = np.zeros(n)
    for lo, hi in ((250, 700), (350, 1100), (500, 1600), (300, 900), (700, 2200)):
        v = filt(noise(n), sr, lo=lo, hi=hi)
        syll = np.clip(smooth_env(n, sr, rng.uniform(3, 6), -0.6, 1.0), 0, None)
        talk = np.clip(smooth_env(n, sr, 0.25, -0.5, 1.0), 0, None)
        murmur += v * syll * talk
    clinks = np.zeros(n)
    for at in rng.uniform(0, n - sr, int(n / sr / 3.5)):
        m = int(0.5 * sr)
        t = np.arange(m) / sr
        f0 = rng.uniform(2200, 3200)
        ev = sum(np.sin(2 * np.pi * f0 * r * t) * w for r, w in ((1, 1), (1.53, 0.6), (2.41, 0.35)))
        add(clinks, ev * np.exp(-t * 14) * rng.uniform(0.15, 0.35), at)
    return room + murmur * 0.9 + clinks


def kutuphane(n, sr):
    room = brown(n, sr, 300) * 1.2 + filt(noise(n), sr, lo=200, hi=2500) * 0.02
    t_all = np.arange(n) / sr
    hum = np.sin(2 * np.pi * 100 * t_all) * 0.01
    ev_all = np.zeros(n)
    for at in rng.uniform(0, n - sr, int(n / sr / 7)):        # sayfa çevirme
        m = int(0.45 * sr)
        env = np.sin(np.linspace(0, np.pi, m)) ** 2
        add(ev_all, filt(noise(m), sr, lo=1200, hi=6000) * env * rng.uniform(0.12, 0.22), at)
    for at in rng.uniform(0, n - 2 * sr, int(n / sr / 5)):    # kalem
        for k in range(rng.integers(4, 10)):
            m = int(0.05 * sr)
            env = np.exp(-np.linspace(0, 5, m))
            add(ev_all, filt(noise(m), sr, lo=2500, hi=8000) * env * 0.05, at + k * rng.uniform(0.07, 0.13) * sr)
    return room + hum + ev_all


def somine(n, sr):
    roar = brown(n, sr, 350) * 3 * smooth_env(n, sr, 1.5, 0.5, 1.0)
    hiss = filt(noise(n), sr, lo=800, hi=5000) * 0.05 * smooth_env(n, sr, 2, 0.3, 1.0)
    crack = np.zeros(n)
    for at in rng.uniform(0, n, int(n / sr * 9)):
        m = int(rng.uniform(0.002, 0.006) * sr)
        add(crack, filt(noise(m), sr, lo=1500) * np.exp(-np.linspace(0, 4, m)) * rng.uniform(0.2, 1.0), at)
    for at in rng.uniform(0, n, int(n / sr * 0.6)):
        m = int(0.03 * sr)
        add(crack, filt(noise(m), sr, lo=300, hi=3000) * np.exp(-np.linspace(0, 6, m)) * 1.4, at)
    return roar + hiss + crack * 0.7


def uzay(n, sr):
    t = np.arange(n) / sr
    hum = (np.sin(2 * np.pi * 55 * t) + 0.6 * np.sin(2 * np.pi * 110.4 * t) + 0.3 * np.sin(2 * np.pi * 165.2 * t)) * 0.12
    hum *= smooth_env(n, sr, 0.2, 0.8, 1.0)
    air = filt(noise(n), sr, lo=80, hi=900) * 0.25 * smooth_env(n, sr, 0.15, 0.6, 1.0)
    beeps = np.zeros(n)
    for at in rng.uniform(0, n - sr, int(n / sr / 6)):
        f = rng.choice([880, 1175, 1320])
        for k in range(rng.integers(1, 3)):
            m = int(0.08 * sr)
            tt = np.arange(m) / sr
            ev = np.sin(2 * np.pi * f * tt) * np.minimum(1, np.minimum(tt, tt[::-1]) * 200) * 0.05
            add(beeps, ev, at + k * 0.14 * sr)
    return hum + air + beeps


# MARK: Ses paketleri

SR = 44100


def tone(f, dur, decay=4.0, parts=((1, 1.0),), attack=0.004):
    t = np.arange(int(dur * SR)) / SR
    x = sum(w * np.sin(2 * np.pi * f * r * t) for r, w in parts)
    env = np.minimum(1, t / attack) * np.exp(-t * decay)
    return x * env


def seq(events, total=None):
    """(saniye, ses) listesi"""
    end = max(at + len(x) / SR for at, x in events)
    out = np.zeros(int((total or end) * SR) + 1)
    for at, x in events:
        add(out, x, at * SR)
    return out


def key():
    m = int(0.05 * SR)
    t = np.arange(m) / SR
    click = filt(noise(m), SR, lo=1500, hi=6000) * np.exp(-t * 180)
    thump = np.sin(2 * np.pi * 140 * t) * np.exp(-t * 60) * 0.6
    return click + thump


def bell():
    return tone(2637, 1.2, 3.5, ((1, 1), (2.76, 0.4), (5.4, 0.15)))


def ratchet(n=8):
    return seq([(i * 0.025, key() * 0.35) for i in range(n)])


DAKTILO = {
    "baslat": seq([(0, key()), (0.11, key()), (0.2, key() * 0.8)]),
    "mola": seq([(0, key() * 0.9), (0.15, key() * 0.5)]),
    "stop": seq([(0, ratchet()), (0.25, bell() * 0.7)]),
    "rekor": seq([(i * 0.07, key()) for i in range(6)] + [(0.5, bell())]),
    "rozet": seq([(0, key()), (0.08, key()), (0.16, key()), (0.3, bell() * 0.8)]),
    "devam": seq([(0, bell() * 0.6), (0.35, bell() * 0.6)]),
}

NOTE = {n: 440 * 2 ** (i / 12) for n, i in (("A4", 0), ("C5", 3), ("D5", 5), ("E5", 7), ("G5", 10), ("A5", 12),
                                             ("C6", 15), ("C4", -9), ("G4", -2), ("E4", -5))}


def piano(n, dur=1.4, vel=1.0):
    f = NOTE[n]
    return tone(f, dur, 3.2, ((1, 1), (2.003, 0.45), (3.01, 0.22), (4.02, 0.1), (5.04, 0.05)), 0.003) * vel


PIYANO = {
    "baslat": seq([(0, piano("C5")), (0.12, piano("E5")), (0.24, piano("G5"))]),
    "mola": seq([(0, piano("G5", vel=0.8)), (0.16, piano("E5", vel=0.8))]),
    "stop": seq([(0, piano("G4") + piano("C5") + piano("E5")), (0.35, piano("C4", 1.8) + piano("G4", 1.8) * 0.7)]),
    "rekor": seq([(0, piano("C5")), (0.11, piano("E5")), (0.22, piano("G5")), (0.33, piano("C6", 1.8)),
                  (0.33, piano("E5", 1.8) * 0.6)]),
    "rozet": seq([(0, piano("E5")), (0.1, piano("G5")), (0.2, piano("C6", 1.6))]),
    "devam": seq([(0, piano("A4", 1.0, 0.8)), (0.3, piano("C5", 1.2, 0.8))]),
}


def static(dur, vol=0.5):
    m = int(dur * SR)
    t = np.arange(m) / SR
    x = filt(noise(m), SR, lo=400, hi=3500) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 37 * t)))
    env = np.minimum(1, t / 0.01) * np.minimum(1, (t[::-1]) / 0.03)
    return x * env * vol


def beep(f, dur=0.09, vol=0.6):
    m = int(dur * SR)
    t = np.arange(m) / SR
    return np.sin(2 * np.pi * f * t) * np.minimum(1, np.minimum(t, t[::-1]) * 300) * vol


def whoosh(dur=1.2):
    m = int(dur * SR)
    x = noise(m)
    out = np.zeros(m)
    step = int(0.05 * SR)
    for i in range(0, m, step):
        f = 200 + (i / m) ** 1.5 * 3000
        out[i:i + step] = filt(x[i:i + step], SR, lo=f * 0.7, hi=f * 1.4)
    t = np.arange(m) / SR
    return out * np.sin(np.pi * t / dur) ** 1.5 * 0.9


TELSIZ = {
    "baslat": seq([(0, static(0.15)), (0.18, beep(1000)), (0.3, beep(1500)), (0.45, whoosh())]),
    "mola": seq([(0, static(0.25)), (0.3, beep(620, 0.16))]),
    "stop": seq([(0, beep(1500)), (0.14, beep(1000)), (0.3, static(0.35, 0.4))]),
    "rekor": seq([(0, beep(1000)), (0.12, beep(1250)), (0.24, beep(1500)), (0.36, beep(2000, 0.2)),
                  (0.62, static(0.2, 0.35))]),
    "rozet": seq([(0, beep(1800)), (0.11, beep(1800)), (0.26, static(0.2, 0.35))]),
    "devam": seq([(0, static(0.2)), (0.25, beep(900)), (0.38, beep(1350))]),
}


def main():
    ambient("ortam_yagmur", yagmur)
    ambient("ortam_kafe", kafe)
    ambient("ortam_kutuphane", kutuphane, peak=0.35)
    ambient("ortam_somine", somine)
    ambient("ortam_uzay", uzay, peak=0.45)
    for prefix, pack in (("daktilo_", DAKTILO), ("piyano_", PIYANO), ("telsiz_", TELSIZ)):
        for name, x in pack.items():
            save(prefix + name, x, SR, 0.75)
    print("tamam")


if __name__ == "__main__":
    main()
