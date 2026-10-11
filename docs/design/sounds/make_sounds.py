"""İlham bildirim seslerini sentezler (telifsiz, tamamen kodla üretilir).

Çıktı: Packages/IlhamUI/Sources/IlhamUI/Resources/Sounds/*.caf (iOS bildirim sesi: ≤ 30 sn, linear PCM).
Çalıştırma: python3 docs/design/sounds/make_sounds.py   (numpy + macOS afconvert gerekir)
"""
import pathlib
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
    # Zil: iki vuruşlu yumuşak çan (Mi5 → Si4).
    write("ilham-zil", mix([(0, bell(659.25, 3.2)), (0.55, bell(493.88, 3.0))], 3.8))
    # Esinti: hicaz dizisinden (Re–Mi♭–Fa#–Sol–La) yükselen arp.
    notes = [293.66, 311.13, 369.99, 392.0, 440.0, 587.33]
    write("ilham-esinti", mix([(i * 0.17, pluck(f, 2.4)) for i, f in enumerate(notes)], 3.4))
    # Damla: üç su damlası.
    write("ilham-damla", mix([(0, drop(900)), (0.32, drop(1150)), (0.62, drop(760))], 1.3))
    # Kristal: tek, berrak ve uzun bir çan.
    write("ilham-kristal", mix([(0, bell(1046.5, 4.0, decay=1.1, partials=((1, 1), (2.0, 0.3), (3.0, 0.12))))], 4.0))
    # Sessiz: duyulmayan kısa dosya. Ses atanmış bildirimde iOS titreşir; böylece "yalnızca titreşim" olur.
    write("ilham-titresim", np.zeros(int(RATE * 0.5)))


if __name__ == "__main__":
    main()
