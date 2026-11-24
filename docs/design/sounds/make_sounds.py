"""İlham bildirim seslerini sentezler (telifsiz, tamamen kodla üretilir).

Çıktı: Packages/IlhamUI/Sources/IlhamUI/Resources/Sounds/*.caf (iOS bildirim sesi: ≤ 30 sn, linear PCM).
Çalıştırma: python3 docs/design/sounds/make_sounds.py   (numpy + macOS afconvert gerekir)
Yalnızca bazıları: python3 docs/design/sounds/make_sounds.py ilham-ezan
"""
import pathlib
import sys
import subprocess
import tempfile
import wave

import numpy as np

RATE = 44100
OUT = pathlib.Path(__file__).resolve().parents[3] / "Packages/IlhamUI/Sources/IlhamUI/Resources/Sounds"


def bell(freq, dur, decay=1.6, partials=((1, 1.0), (2.0, 0.45), (2.76, 0.25), (5.4, 0.08))):
    t = np.arange(int(RATE * dur)) / RATE
    tone = sum(a * np.sin(2 * np.pi * freq * m * t) * np.exp(-t * decay * m ** 0.5) for m, a in partials)
    attack = np.minimum(1, t / 0.004)
    return tone * attack


def pluck(freq, dur, decay=3.0):
    t = np.arange(int(RATE * dur)) / RATE
    tone = sum((0.6 ** k) * np.sin(2 * np.pi * freq * (k + 1) * t) for k in range(5))
    return tone * np.exp(-t * decay) * np.minimum(1, t / 0.003)


def drop(freq, dur=0.35):
    t = np.arange(int(RATE * dur)) / RATE
    sweep = freq * (1 + 0.9 * np.exp(-t * 28))  # yukarıdan hızla inen perde: su damlası
    phase = 2 * np.pi * np.cumsum(sweep) / RATE
    return np.sin(phase) * np.exp(-t * 9) * np.minimum(1, t / 0.002)


# --- Ezan: ney tınısında, Hicaz makamında "Allâhu ekber" açılış motifi -------------------------------------
# Gerçek bir ses kaydı değildir; ezanın Türk okuyuşundaki seyri (alçaktan başlayıp tiz bölgede melizmayla
# açılan, karara inen iki cümle) üflemeli bir çalgıyla taklit edilir. Cami içi yankısı eklenir.

HICAZ = {  # Re (dügâh) kararlı Hicaz; 2. derece 12-TET'ten biraz tiz, 3. derece biraz pes (koma yaklaşımı)
    "D": 293.66, "Eb": 312.0, "F#": 367.0, "G": 392.0, "A": 440.0, "Bb": 466.16, "C": 523.25, "D5": 587.33,
}

EZAN_PHRASES = [
    # 1. "Allâhu ekber": dügâhtan çıkış, nevada durak, karara iniş
    [("D", 0.60), ("Eb", 0.25), ("F#", 0.35), ("G", 1.60), ("F#", 0.20), ("G", 0.25), ("A", 0.30), ("G", 0.90),
     ("F#", 0.30), ("Eb", 0.30), ("D", 1.40)],
    # 2. "Allâhu ekber": tiz bölgeye açılış, muhayyerde uzun durak, melizmayla karar
    [("G", 0.50), ("A", 0.40), ("Bb", 0.30), ("C", 0.35), ("D5", 1.80), ("C", 0.25), ("Bb", 0.25), ("A", 0.40),
     ("Bb", 0.20), ("A", 0.25), ("G", 0.60), ("F#", 0.30), ("G", 0.90), ("F#", 0.25), ("Eb", 0.30), ("D", 2.20)],
]


def ney_phrase(notes, glide=0.07):
    """Kesintisiz (legato) bir cümle: perdeler arası yumuşak kayış, uzun seslerde artan vibrato, nefes gürültüsü."""
    durations = [d for _, d in notes]
    total = sum(durations)
    n = int(RATE * total)
    t = np.arange(n) / RATE
    freq = np.zeros(n)
    vib_depth = np.zeros(n)
    starts = np.cumsum([0] + durations[:-1])
    for (name, dur), start in zip(notes, starts):
        i0, i1 = int(RATE * start), min(n, int(RATE * (start + dur)))
        freq[i0:i1] = HICAZ[name]
        local = (np.arange(i1 - i0) / RATE)
        # Vibrato sesin başında yok, uzun seslerde yavaşça gelir (ney üflemesi gibi).
        vib_depth[i0:i1] = np.clip((local - 0.25) / 0.8, 0, 1) * (0.011 if dur >= 0.8 else 0.004)
    # Perde geçişlerini yumuşat (portamento): hareketli ortalama.
    k = max(1, int(RATE * glide))
    freq = np.convolve(np.pad(freq, (k, k), mode="edge"), np.ones(k) / k, mode="same")[k:-k]
    vibrato = 1 + vib_depth * np.sin(2 * np.pi * 5.2 * t)
    phase = 2 * np.pi * np.cumsum(freq * vibrato) / RATE
    tone = (np.sin(phase) + 0.32 * np.sin(2 * phase + 0.3) + 0.16 * np.sin(3 * phase + 0.7)
            + 0.05 * np.sin(4 * phase))
    rng = np.random.default_rng(7)
    breath = np.convolve(rng.standard_normal(n), np.ones(24) / 24, mode="same")  # yumuşatılmış hava sesi
    signal = tone * (1 + 0.05 * breath) + 0.10 * breath
    # Cümle zarfı: yavaş giriş, hafif crescendo, yumuşak bitiş.
    env = np.minimum(1, t / 0.18) * np.minimum(1, (total - t) / 0.45) * (0.85 + 0.15 * t / total)
    return signal * np.clip(env, 0, 1)


def reverb(signal, seconds=2.8, wet=0.38):
    """Kubbe yankısı: üstel sönen, yüksek frekansları yutulmuş gürültü dürtüsüyle evrişim (FFT)."""
    rng = np.random.default_rng(11)
    t = np.arange(int(RATE * seconds)) / RATE
    impulse = rng.standard_normal(len(t)) * np.exp(-t * 2.6)
    impulse = np.convolve(impulse, np.ones(12) / 12, mode="same")
    impulse /= np.sqrt(np.sum(impulse ** 2))
    size = len(signal) + len(impulse) - 1
    fft_size = 1 << (size - 1).bit_length()
    tail = np.fft.irfft(np.fft.rfft(signal, fft_size) * np.fft.rfft(impulse, fft_size), fft_size)[:size]
    dry = np.pad(signal, (0, size - len(signal)))
    return (1 - wet) * dry + wet * tail / (np.max(np.abs(tail)) or 1) * np.max(np.abs(signal))


def ezan():
    gap = 0.65  # cümleler arası nefes
    parts, start = [], 0.0
    for phrase in EZAN_PHRASES:
        sig = ney_phrase(phrase)
        parts.append((start, sig))
        start += len(sig) / RATE + gap
    return reverb(mix(parts, start))


def mix(parts, total):
    out = np.zeros(int(RATE * total))
    for start, sig in parts:
        i = int(RATE * start)
        n = min(len(sig), len(out) - i)
        out[i:i + n] += sig[:n]
    return out


def write(name, signal):
    peak = np.max(np.abs(signal))
    pcm = (signal / peak * 0.8 * 32767 if peak > 0 else signal).astype("<i2")
    with tempfile.TemporaryDirectory() as tmp:
        wav = pathlib.Path(tmp) / f"{name}.wav"
        with wave.open(str(wav), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes(pcm.tobytes())
        subprocess.run(["afconvert", "-f", "caff", "-d", "LEI16@44100", "-c", "1", str(wav),
                        str(OUT / f"{name}.caf")], check=True)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    only = set(sys.argv[1:])
    if only:
        global write
        full_write = write
        write = lambda name, signal: full_write(name, signal) if name in only else None  # noqa: E731
    # Zil: iki vuruşlu yumuşak çan (Mi5 → Si4).
    write("ilham-zil", mix([(0, bell(659.25, 3.2)), (0.55, bell(493.88, 3.0))], 3.8))
    # Esinti: hicaz dizisinden (Re–Mi♭–Fa#–Sol–La) yükselen arp.
    notes = [293.66, 311.13, 369.99, 392.0, 440.0, 587.33]
    write("ilham-esinti", mix([(i * 0.17, pluck(f, 2.4)) for i, f in enumerate(notes)], 3.4))
    # Damla: üç su damlası.
    write("ilham-damla", mix([(0, drop(900)), (0.32, drop(1150)), (0.62, drop(760))], 1.3))
    # Kristal: tek, berrak ve uzun bir çan.
    write("ilham-kristal", mix([(0, bell(1046.5, 4.0, decay=1.1, partials=((1, 1), (2.0, 0.3), (3.0, 0.12))))], 4.0))
    # Ezan: ney ile Hicaz'da "Allâhu ekber" motifi (≈ 19 sn; iOS sınırı 30 sn).
    write("ilham-ezan", ezan())
    # Sessiz: duyulmayan kısa dosya. Ses atanmış bildirimde iOS titreşir; böylece "yalnızca titreşim" olur.
    write("ilham-titresim", np.zeros(int(RATE * 0.5)))


if __name__ == "__main__":
    main()
