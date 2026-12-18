"""UZAY temasının seslerini Resources/Sounds/uzay_*.wav olarak üretir.

Hepsi burada sentezlenir (dışarıdan ses yok): kol ve düğme tokmakları, motor uğultusu, telsiz bipleri, zil.
uzay_acilis: temanın ilk açılışındaki 4,5 saniyelik kalkış gösterisi.
44.1 kHz, tek kanal, 16 bit.

Kullanım: python3 tools/make_uzay_sounds.py
"""
import os
import wave

import numpy as np
from scipy.signal import butter, lfilter

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "Resources", "Sounds")
RNG = np.random.default_rng(11)


def secs(d):
    return np.arange(int(d * SR)) / SR


def env(n, attack, release):
    e = np.ones(n)
    a, r = int(attack * SR), int(release * SR)
    if a:
        e[:a] = np.linspace(0, 1, a)
    if r:
        e[-r:] *= np.linspace(1, 0, r)
    return e


def lp(x, fc, order=2):
    b, a = butter(order, fc / (SR / 2), "low")
    return lfilter(b, a, x)


def bp(x, f1, f2, order=2):
    b, a = butter(order, [f1 / (SR / 2), f2 / (SR / 2)], "band")
    return lfilter(b, a, x)


def beep(freq, dur, square=True):
    t = secs(dur)
    s = np.sign(np.sin(2 * np.pi * freq * t)) * 0.6 if square else np.sin(2 * np.pi * freq * t)
    return lp(s * env(len(t), 0.003, 0.02), 4500)


def clunk(freq=90, dur=0.18, noise=0.5):
    """Metal kol ya da ağır düğme: alçak darbe + kısa metal tıkırtı"""
    t = secs(dur)
    s = np.sin(2 * np.pi * freq * t) * np.exp(-t * 22)
    n = len(t)
    s += noise * lp(RNG.standard_normal(n), 2800) * np.exp(-t * 60)
    s += 0.25 * np.sin(2 * np.pi * 1850 * t) * np.exp(-t * 70)
    return s


def chime(freqs, dur=1.0, decay=3.0):
    t = secs(dur)
    s = sum(a * np.sin(2 * np.pi * f * t) for f, a in freqs)
    return s * np.exp(-t * decay) * env(len(t), 0.004, 0.06)


class Track:
    def __init__(self, dur):
        self.out = np.zeros(int(SR * dur))

    def add(self, sig, at, gain=1.0):
        i = int(at * SR)
        j = min(len(self.out), i + len(sig))
        if j > i:
            self.out[i:j] += sig[: j - i] * gain

    def save(self, name, peak=0.8):
        o = self.out / max(1e-9, np.max(np.abs(self.out))) * peak
        fade = min(int(0.03 * SR), len(o))
        o[-fade:] *= np.linspace(1, 0, fade)
        data = (o * 32767).astype(np.int16)
        with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(data.tobytes())


def engine(dur, f0, f1, up=True):
    """Motor uğultusu: frekansı f0'dan f1'e kayan alçak ses ve süzülmüş gürültü"""
    t = secs(dur)
    f = f0 + (f1 - f0) * (t / dur)
    ph = 2 * np.pi * np.cumsum(f) / SR
    s = np.sin(ph) + 0.4 * np.sin(2 * ph)
    s += 3.0 * lp(RNG.standard_normal(len(t)), 220, 3)
    shape = np.clip(t / 0.08, 0, 1) * (np.clip(1 - (t - dur * 0.55) / (dur * 0.45), 0, 1) if up else np.exp(-t * 3.5))
    return s * shape


def whoosh(dur, lo=300, hi=2600):
    n = int(dur * SR)
    noise = RNG.standard_normal(n)
    out = np.zeros(n)
    seg = 1024
    for i in range(0, n, seg):
        x = i / n
        fc = lo + (hi - lo) * (np.sin(np.pi * x) ** 1.5)
        chunk = bp(noise[max(0, i - 512):i + seg], fc * 0.7, min(fc * 1.4, 18000))[-min(seg, n - i):]
        out[i:i + len(chunk)] = chunk
    return out * env(n, 0.04, dur * 0.4) * 2.0


def baslat():
    tr = Track(1.0)
    tr.add(clunk(85), 0.0, 0.9)
    tr.add(engine(0.95, 40, 70), 0.05, 0.6)
    tr.add(whoosh(0.7), 0.12, 0.35)
    tr.add(beep(880, 0.05), 0.18, 0.18)
    tr.add(beep(1320, 0.07), 0.27, 0.18)
    tr.save("uzay_baslat")


def mola():
    tr = Track(0.8)
    tr.add(clunk(80), 0.0, 0.9)
    tr.add(engine(0.75, 70, 35, up=False), 0.04, 0.55)
    tr.add(beep(1100, 0.06), 0.16, 0.16)
    tr.add(beep(740, 0.09), 0.27, 0.16)
    tr.save("uzay_mola")


def devam():
    tr = Track(0.8)
    tr.add(clunk(85), 0.0, 0.9)
    tr.add(engine(0.7, 45, 70), 0.05, 0.5)
    tr.add(beep(740, 0.06), 0.15, 0.16)
    tr.add(beep(1100, 0.08), 0.25, 0.16)
    tr.save("uzay_devam")


def stop():
    tr = Track(1.1)
    tr.add(clunk(60, 0.3, 0.7), 0.0, 1.0)
    t = secs(0.9)
    f = 520 * np.exp(-t * 2.6) + 60
    ph = 2 * np.pi * np.cumsum(f) / SR
    tr.add(np.sin(ph) * np.exp(-t * 2.2) * env(len(t), 0.01, 0.1), 0.08, 0.35)
    tr.add(lp(RNG.standard_normal(int(0.02 * SR)), 3500) * env(int(0.02 * SR), 0.0005, 0.012), 0.75, 0.5)
    tr.save("uzay_stop")


def rekor():
    tr = Track(1.6)
    for k, f in enumerate((523.25, 659.25, 783.99, 1046.5)):
        tr.add(chime([(f, 1.0), (f * 2, 0.25), (f * 3, 0.08)], dur=1.0, decay=3.4), 0.1 * k, 0.35)
    for k in range(6):
        tr.add(beep(1600 + 180 * k, 0.03, square=False), 0.45 + 0.07 * k, 0.12)
    tr.save("uzay_rekor")


def rozet():
    tr = Track(1.2)
    for k, f in enumerate((1200, 1500, 1800)):
        tr.add(beep(f, 0.04), 0.06 * k, 0.14)
    tr.add(chime([(988, 1.0), (1480, 0.5), (1976, 0.2)], dur=1.0, decay=3.0), 0.2, 0.4)
    tr.save("uzay_rozet")


def acilis():
    """İlk açılış (4,5 sn): açılış bipleri, sekme röleleri, kalkış gürültüsü, yörünge zili"""
    tr = Track(4.5)
    t = secs(0.25)
    tr.add(np.sin(2 * np.pi * 70 * t) * np.exp(-t * 18), 0.0, 0.7)
    n = int(0.22 * SR)
    tr.add(bp(RNG.standard_normal(n), 2500, 7000) * env(n, 0.01, 0.15), 0.02, 0.10)
    for tt in (0.15, 0.33, 0.52, 0.68):
        tr.add(beep(1400, 0.05), tt, 0.16)
    t = secs(1.0)
    hum = (np.sin(2 * np.pi * 55 * t) + 0.5 * np.sin(2 * np.pi * 110 * t)) * np.clip(t / 0.9, 0, 1) * 0.5
    tr.add(hum * env(len(t), 0.05, 0.1), 0.9, 0.35)
    for k in range(5):
        tt = 1.0 + 0.14 * k
        n = int(0.018 * SR)
        tr.add(lp(RNG.standard_normal(n), 3500) * env(n, 0.0005, 0.012), tt, 0.55)
        t2 = secs(0.08)
        tr.add(np.sin(2 * np.pi * 120 * t2) * np.exp(-t2 * 45), tt, 0.35)
    for tt in (1.00, 1.14, 1.36, 1.50):
        tr.add(beep(900, 0.04), tt + 0.03, 0.10)
    L = int(1.8 * SR)
    t = np.arange(L) / SR
    rumble = lp(RNG.standard_normal(L), 180, 3) * 6 + 0.6 * np.sin(2 * np.pi * (38 + 6 * t) * t)
    e = np.clip(t / 0.12, 0, 1) * np.where(t < 0.9, 1.0, np.clip(1 - (t - 0.9) / 0.9, 0, 1))
    tr.add(rumble * e, 1.8, 0.75)
    tr.add(whoosh(1.05, 300, 2700) * 1.1, 1.85, 0.45)
    tr.add(chime([(880, 1.0), (1318.5, 0.6), (1760, 0.25)], dur=1.2, decay=3.2), 3.15, 0.32)
    for k, f in enumerate((660, 990)):
        t = secs(0.35)
        tr.add(np.sin(2 * np.pi * f * t) * np.exp(-t * 7) * env(len(t), 0.004, 0.05), 3.55 + 0.11 * k, 0.16)
    tr.save("uzay_acilis", peak=0.85)


if __name__ == "__main__":
    for f in (baslat, mola, devam, stop, rekor, rozet, acilis):
        f()
    print("tamam")
