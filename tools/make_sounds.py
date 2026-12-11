"""Chronie'nin 8-bit seslerini üretir: Resources/Sounds/*.wav

Hepsi bu dosyada sentezlenir (kare ve üçgen dalga), dışarıdan ses kullanılmaz.
Çalıştırma: python3 tools/make_sounds.py
"""
import os
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "Resources", "Sounds")
NAMES = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}


def hz(note):
    name, octave = note[:-1], int(note[-1])
    n = NAMES[name] + 12 * (octave + 1)          # MIDI numarası
    return 440.0 * 2 ** ((n - 69) / 12)


def tone(note, dur, wave_kind="square", duty=0.5, vol=1.0, decay=None, vibrato=0.0, slide_to=None):
    """Tek nota. decay: saniye cinsinden sönüm süresi (None = düz)."""
    n = int(SR * dur)
    t = np.arange(n) / SR
    f0 = hz(note) if isinstance(note, str) else float(note)
    f1 = (hz(slide_to) if isinstance(slide_to, str) else float(slide_to)) if slide_to else f0
    freq = f0 + (f1 - f0) * (t / max(dur, 1e-9))
    if vibrato:
        freq = freq * (1 + vibrato * np.sin(2 * np.pi * 7.0 * t))
    phase = np.cumsum(freq) / SR % 1.0
    if wave_kind == "square":
        s = np.where(phase < duty, 1.0, -1.0)
    else:  # üçgen
        s = 4 * np.abs(phase - 0.5) - 1
    env = np.ones(n)
    a = min(int(0.003 * SR), n)                   # tık sesi olmasın diye kısa giriş
    env[:a] = np.linspace(0, 1, a)
    if decay:
        env *= np.exp(-t / decay)
    r = min(int(0.012 * SR), n)                   # kısa çıkış
    env[n - r:] *= np.linspace(1, 0, r)
    return s * env * vol


def seq(*parts):
    return np.concatenate(parts)


def silence(dur):
    return np.zeros(int(SR * dur))


def mix(*tracks):
    n = max(len(x) for x in tracks)
    out = np.zeros(n)
    for x in tracks:
        out[: len(x)] += x
    return out


def soften(x, cutoff=7000.0):
    """Tek kutuplu alçak geçiren süzgeç: kare dalganın keskinliğini biraz alır."""
    a = 1 - np.exp(-2 * np.pi * cutoff / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc += a * (v - acc)
        y[i] = acc
    return y


def save(name, x, peak=0.42):
    x = soften(x)
    x = x / max(1e-9, np.max(np.abs(x))) * peak
    pcm = (np.clip(x, -1, 1) * 32767).astype("<i2")
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print(f"{path}  {len(x) / SR:.2f} sn")


# BAŞLAT: jeton atma sesi
save("baslat", seq(tone("B5", 0.07), tone("E6", 0.38, decay=0.13)))

# MOLA: inen iki kısa nota
save("mola", seq(tone("A5", 0.07, duty=0.25), tone("E5", 0.22, duty=0.25, decay=0.09)))

# STOP: "kaydedildi" — yükselen kısa arpej
save("stop", seq(tone("C5", 0.06), tone("E5", 0.06), tone("G5", 0.06), tone("C6", 0.32, decay=0.12)))

# NEW HIGH SCORE: kısa zafer müziği, altta üçgen dalga bas
melody = seq(
    tone("G4", 0.09), tone("C5", 0.09), tone("E5", 0.09), tone("G5", 0.12),
    silence(0.03), tone("E5", 0.08), tone("G5", 0.55, vibrato=0.006, decay=0.4),
)
bass = seq(
    tone("C3", 0.36, "tri", vol=0.8), silence(0.03), tone("C3", 0.08, "tri", vol=0.8),
    tone("G3", 0.55, "tri", vol=0.8, decay=0.4),
)
save("rekor", mix(melody, bass))

# YENİ ROZET: hızlı yükselen arpej ve parıltı
arp = []
for i, n in enumerate(["C5", "E5", "G5", "C6", "E6", "G6", "C7"]):
    arp.append(tone(n, 0.045, duty=0.5 if i % 2 == 0 else 0.25))
sparkle = seq(*[tone(n, 0.05, duty=0.125, vol=0.7) for n in ["G6", "C7", "E7", "C7", "E7", "G7"]])
tail = tone("C7", 0.3, duty=0.125, vol=0.6, decay=0.12, vibrato=0.01)
save("rozet", seq(*arp, sparkle, tail))

# CONTINUE?: dikkat çeken iki bip ve yüksek bir nota
save("devam", seq(tone("A5", 0.11, duty=0.25), silence(0.06), tone("A5", 0.11, duty=0.25), silence(0.06),
                  tone("E6", 0.22, duty=0.25, decay=0.12)))
