"""CHRONIE OS'un yumuşak masaüstü seslerini Resources/Sounds/os_*.wav olarak üretir.

Hepsi burada sentezlenir: tokmak (marimba benzeri), FM çan ve yumuşak elektrikli piyano.
Dışarıdan hiçbir ses kullanılmaz. Melodiler arcade seslerinin (make_sounds.py) aynısı ya da yakını;
yalnızca tını yumuşak. 44.1 kHz, tek kanal, 16 bit.

Kullanım: python3 tools/make_os_sounds.py
"""
import os
import wave

import numpy as np
from scipy.signal import fftconvolve, lfilter

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "Resources", "Sounds")
NAMES = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}
RNG = np.random.default_rng(7)


def hz(note):
    name, octave = note[:-1], int(note[-1])
    return 440.0 * 2 ** ((NAMES[name] + 12 * (octave + 1) - 69) / 12)


def tt(dur):
    return np.arange(int(SR * dur)) / SR


def envelope(t, attack, decay):
    """Yumuşak giriş, üstel sönüm ve tık olmasın diye en sonda 25 ms kapanış."""
    e = (1 - np.exp(-t / attack)) * np.exp(-t / decay)
    r = min(int(0.025 * SR), len(t))
    e[len(t) - r:] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, r))
    return e


def length(dur, decay):
    """Nota en az 7 sönüm boyu sürsün: kesildiği yerde ses kalmasın."""
    return max(dur, 7 * decay)


def mallet(note, dur=0.6, decay=0.22, vol=1.0):
    """Tahta tokmak: temel ses + hızla sönen iki üst ses."""
    f, t = hz(note), tt(length(dur, decay))
    s = np.sin(2 * np.pi * f * t) * envelope(t, 0.002, decay)
    s += 0.30 * np.sin(2 * np.pi * f * 3.99 * t) * envelope(t, 0.001, decay * 0.22)
    s += 0.06 * np.sin(2 * np.pi * f * 9.8 * t) * envelope(t, 0.001, decay * 0.08)
    return s * vol


def bell(note, dur=1.0, decay=0.4, ratio=3.5, index=1.4, vol=1.0):
    """FM çan: parlak ama yumuşak; parlaklık hızla söner."""
    f, t = hz(note), tt(length(dur, decay))
    idx = index * np.exp(-t / 0.10)
    s = np.sin(2 * np.pi * f * t + idx * np.sin(2 * np.pi * f * ratio * t))
    return s * envelope(t, 0.003, decay) * vol


def epiano(note, dur=0.8, decay=0.35, vol=1.0):
    """Yumuşak elektrikli piyano (FM, oran 1) ve hafif koro."""
    f, t = hz(note), tt(length(dur, decay))
    idx = 1.6 * np.exp(-t / 0.07)
    a = np.sin(2 * np.pi * f * t + idx * np.sin(2 * np.pi * f * t))
    b = np.sin(2 * np.pi * f * 1.003 * t + idx * 0.8 * np.sin(2 * np.pi * f * 1.003 * t))
    return (0.6 * a + 0.4 * b) * envelope(t, 0.004, decay) * vol


def bass(note, dur=1.0, decay=0.5, vol=1.0):
    f, t = hz(note), tt(length(dur, decay))
    return np.sin(2 * np.pi * f * t) * envelope(t, 0.01, decay) * vol


def place(events, _length=None):
    """Notaları zamanlarına yerleştirir; hiçbir nota yarıda kesilmez."""
    out = np.zeros(max(int(SR * at) + len(sig) for at, sig in events))
    for at, sig in events:
        i = int(SR * at)
        out[i:i + len(sig)] += sig
    return out


def room(x, wet=0.14):
    t = tt(0.7)
    ir = RNG.standard_normal(len(t)) * np.exp(-t / 0.16)
    ir = lfilter([0.08], [1, -0.92], ir)          # karanlık, yumuşak kuyruk
    ir /= np.sqrt(np.sum(ir ** 2))
    y = fftconvolve(x, ir)[: len(x)]
    return x + wet * y


def finish(x, peak):
    a = 1 - np.exp(-2 * np.pi * 5200 / SR)
    x = lfilter([a], [1, -(1 - a)], x)               # tek kutuplu alçak geçiren
    x = room(x)
    x = x / max(1e-9, np.max(np.abs(x))) * peak
    k = np.nonzero(np.abs(x) > 0.01)[0]          # -40 dB altında kalan kuyruk atılır
    x = x[: k[-1] + 1] if len(k) else x
    r = min(int(0.12 * SR), len(x))
    x[-r:] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, r))
    return x


def save(name, x):
    pcm = (np.clip(x, -1, 1) * 32767).astype("<i2")
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    return path, len(x) / SR


def make():
    out = {}
    # BAŞLAT / DEVAM: yükselen beşli, yumuşak tokmak; ikinci notada ince bir çan
    out["os_baslat"] = finish(place([
        (0.00, mallet("E5", decay=0.12, vol=0.8)),
        (0.09, mallet("B5", decay=0.30)),
        (0.09, bell("B5", decay=0.30, ratio=4.0, index=0.8, vol=0.18)),
    ], 0.9), 0.7)
    # DURAKLAT (mola): inen beşli, daha kısık
    out["os_mola"] = finish(place([
        (0.00, mallet("B5", decay=0.10, vol=0.75)),
        (0.09, mallet("E5", decay=0.26)),
    ], 0.8), 0.62)
    # BİTİR (kaydedildi): yükselen arpej, sonda çan
    out["os_stop"] = finish(place([
        (0.00, mallet("C5", decay=0.10, vol=0.7)),
        (0.07, mallet("E5", decay=0.10, vol=0.75)),
        (0.14, mallet("G5", decay=0.12, vol=0.8)),
        (0.21, bell("C6", decay=0.36, ratio=3.0, index=1.0, vol=0.8)),
        (0.21, mallet("C6", decay=0.30, vol=0.5)),
    ], 1.3), 0.7)
    # YENİ REKOR: arcade'deki kısa zafer melodisi, elektrikli piyano ve yumuşak bas
    mel = [("G4", 0.00), ("C5", 0.10), ("E5", 0.20), ("G5", 0.30), ("E5", 0.47), ("G5", 0.57)]
    ev = [(at, epiano(n, decay=0.16 if i < 5 else 0.42, dur=1.2)) for i, (n, at) in enumerate(mel)]
    ev += [(0.57, bell("G6", decay=0.4, ratio=3.5, index=0.7, vol=0.16))]
    ev += [(0.00, bass("C3", decay=0.30, vol=0.55)), (0.47, bass("C3", decay=0.10, vol=0.45)),
           (0.57, bass("G3", decay=0.40, vol=0.5))]
    out["os_rekor"] = finish(place(ev, 1.9), 0.72)
    # YENİ ROZET: camsı hızlı arpej ve parıltı
    ev = [(0.00, mallet("C5", decay=0.25, vol=0.5))]
    for i, n in enumerate(["C6", "E6", "G6", "C7"]):
        ev.append((0.05 * i, bell(n, decay=0.26 if i < 3 else 0.42, ratio=3.5, index=1.1, vol=0.55)))
    for i, n in enumerate(["E7", "G7", "E7"]):
        ev.append((0.26 + 0.07 * i, bell(n, decay=0.18, ratio=5.0, index=0.6, vol=0.16)))
    out["os_rozet"] = finish(place(ev, 1.5), 0.72)
    # DEVAM EDİYOR MUSUN?: iki yumuşak çan ve yükselen bir üçüncüsü (soru gibi)
    out["os_devam"] = finish(place([
        (0.00, bell("A5", decay=0.16, ratio=2.0, index=1.0, vol=0.75)),
        (0.19, bell("A5", decay=0.16, ratio=2.0, index=1.0, vol=0.75)),
        (0.38, bell("E6", decay=0.32, ratio=2.0, index=1.0, vol=0.85)),
        (0.38, mallet("E5", decay=0.25, vol=0.35)),
    ], 1.3), 0.7)
    return out


if __name__ == "__main__":
    for name, x in make().items():
        path, sec = save(name, x)
        rms = np.sqrt(np.mean(x ** 2))
        print(f"{name:10s} {sec:.2f} sn  rms {rms:.3f}")
