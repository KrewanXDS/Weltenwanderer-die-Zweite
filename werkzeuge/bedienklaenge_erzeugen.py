#!/usr/bin/env python3
"""Rechnet die leisen Klicks der Knöpfe → spiel/assets/klaenge/knopf*.wav. Aufruf ohne Argumente, braucht numpy.

Werte und Rechenweg aus dem alten Weltenwanderer (src/main.js, Sound.click in src/game/sound.js): kurzes Rauschen
durch einen Bandpass, das schnell ausklingt.
"""
import wave
from pathlib import Path

import numpy as np

RATE = 44100
ZIEL = Path(__file__).resolve().parent.parent / "spiel/assets/klaenge"
# Name: Tonhöhe in Hz, Dauer in s, Lautstärke
KLICKS = {"knopf": (1500, 0.06, 0.16), "knopf_gross": (700, 0.06, 0.16), "knopf_drauf": (3200, 0.02, 0.05)}
GUETE = 1.2
# Gesamtregler und Gruppe standen dort auf 80 %, beide wirken im Quadrat. Unser Gesamtregler wirkt einfach.
MAL = 0.4


def main() -> None:
    zufall = np.random.default_rng(3)
    for name, (hoehe, dauer, laut) in KLICKS.items():
        n = int((dauer + 0.05) * RATE)
        x = zufall.uniform(-1, 1, n)
        w = 2 * np.pi * hoehe / RATE
        alpha = np.sin(w) / (2 * GUETE)
        y = np.zeros(n)
        for i in range(2, n):
            y[i] = (alpha * (x[i] - x[i - 2]) + 2 * np.cos(w) * y[i - 1] - (1 - alpha) * y[i - 2]) / (1 + alpha)
        t = np.arange(n) / RATE
        huelle = np.where(t < 0.002, t / 0.002, (0.0001 / laut) ** ((t - 0.002) / (dauer - 0.002)))
        y *= huelle * laut * MAL
        with wave.open(str(ZIEL / f"{name}.wav"), "wb") as datei:
            datei.setnchannels(1)
            datei.setsampwidth(2)
            datei.setframerate(RATE)
            datei.writeframes((y * 32767).astype("<i2").tobytes())


if __name__ == "__main__":
    main()
