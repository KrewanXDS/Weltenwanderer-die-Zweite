#!/usr/bin/env python3
"""Rechnet die Klänge des Messers → spiel/assets/klaenge/messer_*.wav. Aufruf ohne Argumente, braucht numpy.

Das alte Weltenwanderer hat dafür keine Dateien, es rechnet sie beim Abspielen (Sound.messer in src/game/sound.js).
Hier stehen dieselben Werte und derselbe Rechenweg: Rauschen durch einen Filter und kurze Töne. Weil das Rauschen
dort jedes Mal an anderer Stelle beginnt, gibt es je Klang mehrere Fassungen.
"""
import wave
from pathlib import Path

import numpy as np

RATE = 44100
ZIEL = Path(__file__).resolve().parent.parent / "spiel/assets/klaenge"
FASSUNGEN = 3
# Regler im alten Spiel ab Werk (Gesamt 0,78 · 0,8², Waffen 1, eigene Geräusche 0,8²), geteilt durch unseren Gesamtregler
WAFFEN = 0.62
EIGENE = 0.40
# Unser Spiel gibt Klänge der eigenen Waffe 6 dB leiser aus
ZIEHEN = 2.0


def filtere(x, art, f, guete):
    """Filter wie BiquadFilterNode. f ist eine Zahl oder ein Verlauf."""
    w = 2 * np.pi * np.broadcast_to(np.asarray(f, float), x.shape) / RATE
    cos = np.cos(w)
    # Beim Tiefpass zählt die Güte in Dezibel
    alpha = np.sin(w) / (2 * (10 ** (guete / 20) if art == "lowpass" else guete))
    if art == "lowpass":
        b0, b1, b2 = (1 - cos) / 2, 1 - cos, (1 - cos) / 2
    else:
        b0, b1, b2 = alpha, 0 * alpha, -alpha
    y = np.zeros(len(x))
    for i in range(2, len(x)):
        y[i] = (b0[i] * x[i] + b1[i] * x[i - 1] + b2[i] * x[i - 2] + 2 * cos[i] * y[i - 1] - (1 - alpha[i]) * y[i - 2]) / (1 + alpha[i])
    return y


def verlauf(t, punkte):
    """Exponentiell von Punkt zu Punkt (Zeit, Wert), danach bleibt der letzte Wert"""
    zeiten, werte = zip(*punkte)
    return np.exp(np.interp(t, zeiten, np.log(werte)))


def zeit(dauer):
    return np.arange(int(dauer * RATE)) / RATE


def ab(y, sekunden):
    return np.concatenate([np.zeros(int(sekunden * RATE)), y])


def klick(zufall, f, dauer, laut, art="bandpass", guete=1.2, spaeter=0.0):
    t = zeit(dauer)
    y = filtere(zufall.uniform(-1, 1, len(t)), art, f, guete)
    return ab(y * verlauf(t, [(0, 0.0001), (0.002, laut), (dauer, 0.0001)]), spaeter)


def ton(f, dauer, form, laut, ende):
    t = zeit(dauer)
    lauf = np.cumsum(verlauf(t, [(0, f), (dauer, f * ende)])) / RATE
    y = np.sin(2 * np.pi * lauf) if form == "sine" else 2 / np.pi * np.arcsin(np.sin(2 * np.pi * lauf))
    return y * verlauf(t, [(0, 0.0001), (0.005, laut), (dauer, 0.0001)])


def luftzug(zufall, dauer, spitze):
    t = zeit(dauer)
    f = verlauf(t, [(0, 500), (dauer * 0.45, spitze), (dauer, 600)])
    return filtere(zufall.uniform(-1, 1, len(t)), "bandpass", f, 1.6) * verlauf(t, [(0, 0.0001), (dauer * 0.45, 0.5), (dauer, 0.0001)])


def mische(*teile):
    y = np.zeros(max(map(len, teile)))
    for teil in teile:
        y[:len(teil)] += teil
    return y


KLAENGE = {
    "messer_hieb": lambda z: WAFFEN * luftzug(z, 0.2, 2600),
    "messer_stich": lambda z: WAFFEN * luftzug(z, 0.3, 1700),
    "messer_treffer": lambda z: EIGENE * mische(klick(z, 420, 0.12, 0.9, "lowpass"), klick(z, 2400, 0.06, 0.3, guete=1, spaeter=0.01)),
    "messer_wand": lambda z: EIGENE * mische(klick(z, 3400, 0.05, 0.5, guete=4), ton(2100, 0.16, "triangle", 0.05, 0.92)),
    "messer_ziehen": lambda z: ZIEHEN * EIGENE * mische(
        klick(z, 5200, 0.09, 0.16, guete=3), ton(3300, 0.14, "sine", 0.018, 1.15), klick(z, 1800, 0.04, 0.2, guete=1.5, spaeter=0.16)),
}


def main() -> None:
    zufall = np.random.default_rng(3)
    for name, baue in KLAENGE.items():
        for i in range(1, FASSUNGEN + 1):
            y = np.clip(baue(zufall), -1, 1)
            with wave.open(str(ZIEL / f"{name}_{i}.wav"), "wb") as datei:
                datei.setnchannels(1)
                datei.setsampwidth(2)
                datei.setframerate(RATE)
                datei.writeframes((y * 32767).astype("<i2").tobytes())
            print(f"{name}_{i}  {len(y) / RATE:.2f} s  Spitze {np.abs(y).max():.2f}")


if __name__ == "__main__":
    main()
