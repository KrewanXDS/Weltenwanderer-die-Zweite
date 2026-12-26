#!/usr/bin/env python3
"""Erzeugt die kleinen Geräusche (Schritte, Nachladen, Einschläge) aus Rauschen und Schwingungen.

Aufruf: python werkzeuge/klaenge_erzeugen.py   (braucht numpy)
Die Schüsse sind echte Aufnahmen und kommen nicht von hier, siehe QUELLEN.md.
"""
import wave
from pathlib import Path

import numpy as np

RATE = 44100
ZIEL = Path(__file__).resolve().parent.parent / "spiel/assets/klaenge"
zufall = np.random.default_rng(7)


def zeit(dauer):
    return np.arange(int(RATE * dauer)) / RATE


def rauschen(dauer, tief, hoch):
    """Rauschen zwischen zwei Frequenzen mit weichen Flanken."""
    n = int(RATE * dauer)
    f = np.fft.rfftfreq(n, 1 / RATE)
    spektrum = np.fft.rfft(zufall.standard_normal(n))
    spektrum *= 1 / (1 + (tief / np.maximum(f, 1)) ** 4) / (1 + (f / hoch) ** 4)
    s = np.fft.irfft(spektrum, n)
    return s / np.abs(s).max()


def abklingen(s, dauer, anstieg=0.001):
    t = np.arange(len(s)) / RATE
    return s * np.exp(-t / dauer) * np.minimum(1, t / anstieg)


def klang(dauer, toene):
    """Summe gedämpfter Schwingungen: (Frequenz, Stärke, Abklingzeit)."""
    t = zeit(dauer)
    return sum(a * np.sin(2 * np.pi * f * t + zufall.uniform(0, 6)) * np.exp(-t / ab) for f, a, ab in toene)


def lege(dauer, *teile):
    """Mischt Teile (Startzeit, Stärke, Signal) in ein Stück."""
    ganz = np.zeros(int(RATE * dauer))
    for start, staerke, s in teile:
        i = int(start * RATE)
        s = s[: len(ganz) - i]
        ganz[i : i + len(s)] += staerke * s
    return ganz


def klick(hell=1.0, laenge=0.012):
    koerper = klang(0.09, [(f * hell, a, laenge * b) for f, a, b in
                           [(1850, 0.5, 1.2), (3120, 0.6, 0.8), (4730, 0.45, 0.6), (7150, 0.3, 0.4)]])
    return koerper + 0.8 * abklingen(rauschen(0.09, 1500, 9000), laenge * 0.5, 0.0003)


def dumpf(f, dauer=0.03):
    return klang(0.2, [(f, 1, dauer), (f * 1.7, 0.4, dauer * 0.6)]) + 0.5 * abklingen(rauschen(0.2, 80, 900), dauer * 0.6)


def reiben(dauer, tief, hoch):
    t = np.linspace(0, np.pi, int(RATE * dauer))
    return rauschen(dauer, tief, hoch) * np.sin(t) ** 0.7


def speichere(name, s, spitze):
    s = s / np.abs(s).max() * spitze
    ende = min(len(s), int(0.01 * RATE))
    s[-ende:] *= np.linspace(1, 0, ende)
    with wave.open(str(ZIEL / f"{name}.wav"), "wb") as datei:
        datei.setnchannels(1)
        datei.setsampwidth(2)
        datei.setframerate(RATE)
        datei.writeframes((s * 32767).astype("<i2").tobytes())


def main():
    for i in range(1, 6):
        ferse = dumpf(zufall.uniform(75, 100), 0.022) + 0.35 * abklingen(rauschen(0.2, 400, 2600), 0.02)
        sohle = 0.5 * abklingen(rauschen(0.12, 700, 4200), 0.028, 0.008)
        speichere(f"schritt_{i}", lege(0.26, (0, 1, ferse), (zufall.uniform(0.045, 0.07), 0.6, sohle)), 0.5)
    speichere("landung", lege(0.35, (0, 1.2, dumpf(62, 0.05)), (0.01, 0.5, abklingen(rauschen(0.3, 300, 2500), 0.05)),
                              (0.05, 0.25, klick(0.6))), 0.7)
    speichere("magazin_raus", lege(0.32, (0, 0.8, klick(0.9)), (0.03, 0.35, reiben(0.2, 900, 5000)), (0.21, 0.3, dumpf(210))), 0.5)
    speichere("magazin_rein", lege(0.36, (0, 0.25, reiben(0.13, 800, 4500)), (0.12, 1, dumpf(160, 0.022)), (0.125, 1, klick(0.75, 0.018))), 0.65)
    speichere("schlitten", lege(0.25, (0, 0.25, reiben(0.03, 1500, 7000)), (0.025, 1, klick(0.85, 0.018)), (0.025, 0.5, dumpf(260, 0.014))), 0.65)
    speichere("leer", lege(0.12, (0, 1, klick(1.15, 0.008))), 0.4)
    for i in (1, 2, 3):
        g = zufall.uniform(620, 760)
        platte = klang(1.6, [(g, 0.8, 0.5), (g * 2.32, 0.7, 0.36), (g * 3.87, 0.5, 0.22), (g * 5.71, 0.4, 0.13), (g * 8.1, 0.25, 0.07), (g * 1.006, 0.5, 0.6)])
        speichere(f"stahl_{i}", lege(1.6, (0, 0.7, platte), (0, 1.0, abklingen(rauschen(0.2, 1800, 11000), 0.012, 0.0003))), 0.7)
        speichere(f"beton_{i}", lege(0.45, (0, 1, abklingen(rauschen(0.3, 500, 6500), 0.022, 0.0003)), (0, 0.6, dumpf(150, 0.02)),
                                     (0.06, 0.12, abklingen(rauschen(0.38, 2500, 9000), 0.09, 0.02))), 0.6)
        speichere(f"papier_{i}", lege(0.14, (0, 1, abklingen(rauschen(0.14, 900, 7000), 0.012, 0.0003)), (0, 0.25, dumpf(320, 0.008))), 0.45)
        n = zufall.uniform(4300, 5600)
        ping = klang(0.2, [(n, 1, 0.05), (n * 1.53, 0.7, 0.035), (n * 2.21, 0.3, 0.02)])
        speichere(f"huelse_{i}", lege(0.55, (0, 1, ping), (0.13, 0.5, ping), (0.21, 0.28, ping), (0.26, 0.15, ping)), 0.35)
    speichere("klapp_faellt", lege(0.8, (0, 0.3, reiben(0.28, 500, 2500)), (0.3, 1, dumpf(115, 0.05)), (0.3, 0.8, klang(0.5, [(430, 0.6, 0.12), (1010, 0.4, 0.07), (1730, 0.3, 0.04)])),
                                   (0.41, 0.4, dumpf(130, 0.03))), 0.75)
    speichere("klapp_steht", lege(0.7, (0, 0.35, reiben(0.42, 700, 3000)), (0.44, 1, klick(0.55, 0.03)), (0.44, 0.7, dumpf(150, 0.03))), 0.5)
    speichere("treffer", klang(0.09, [(2100, 1, 0.012), (3300, 0.5, 0.008)]), 0.4)


if __name__ == "__main__":
    main()
