#!/usr/bin/env python3
"""Rechnet die Töne nach, die das alte Weltenwanderer beim Nachladen und für das Energiegewehr live erzeugt.
Die Schüsse der anderen Waffen liegen dort als Dateien, siehe werkzeuge/alte_klaenge.py.
Vorlage: src/game/sound.js, Funktionen click, beep, reloadStep und shot (Profil energy), mit denselben Zahlen.
Aufruf: python3 werkzeuge/ladeklaenge_erzeugen.py     Schreibt nach spiel/assets/klaenge. Braucht numpy und scipy."""
import os
import wave

import numpy as np
from scipy.signal import lfilter, resample_poly

SR = 44100
UEBER = 8  # Oszillatoren feiner rechnen, sonst klirren Rechteck und Säge
ZIEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "spiel", "assets", "klaenge")
# Ladetöne behalten die rohe Lautstärke aus reloadStep. Schüsse sind auf Lautstärke 1 gerechnet, je Waffe dämpft kern/klang.gd.


def huelle(n, sr, a, dauer, v):
    """env(): in a Sekunden auf v, bis dauer zurück auf fast null, beides exponentiell"""
    t = np.arange(n) / sr
    steigt = 0.0001 * (v / 0.0001) ** np.minimum(t / a, 1)
    faellt = v * (0.0001 / v) ** ((t - a) / (dauer - a))
    return np.where(t < a, steigt, np.where(t < dauer, faellt, 0.0001))


def tiefpass(x, f, q):
    """BiquadFilterNode vom Typ lowpass, dort zählt q in Dezibel"""
    w = 2 * np.pi * f / SR
    alpha = np.sin(w) / (2 * 10 ** (q / 20))
    b = (1 - np.cos(w)) / 2
    return lfilter([b, 2 * b, b], [1 + alpha, -2 * np.cos(w), 1 - alpha], x)


def bandpass(x, f, q):
    """BiquadFilterNode vom Typ bandpass"""
    w = 2 * np.pi * f / SR
    alpha = np.sin(w) / (2 * q)
    return lfilter([alpha, 0, -alpha], [1 + alpha, -2 * np.cos(w), 1 - alpha], x)


def click(rausch, f, dauer, v, q=1.2, spaeter=0.0, a=0.002, filter=bandpass):
    n = int((dauer + 0.05) * SR)
    return spaeter, filter(rausch[:n], f, q) * huelle(n, SR, a, dauer, v)


def beep(f, dauer, art, v, gleit, a=0.005, ende=None):
    """ende = Tonhöhe am Schluss, sonst f * gleit"""
    sr = SR * UEBER
    n = int((dauer + 0.05) * sr)
    t = np.arange(n) / sr
    ziel = ende or f * gleit
    hoehe = f * (ziel / f) ** np.minimum(t / dauer, 1)
    phase = np.cumsum(hoehe) / sr % 1
    welle = {
        "sine": np.sin(2 * np.pi * phase),
        "square": np.where(phase < 0.5, 1.0, -1.0),
        "triangle": 1 - 4 * np.abs((phase + 0.25) % 1 - 0.5),
        "sawtooth": 2 * ((phase + 0.5) % 1) - 1,
    }[art]
    return 0.0, resample_poly(welle * huelle(n, sr, a, dauer, v), 1, UEBER)


def mische(*teile):
    lang = max(int(s * SR) + len(y) for s, y in teile)
    summe = np.zeros(lang)
    for s, y in teile:
        i = int(s * SR)
        summe[i:i + len(y)] += y
    return summe


def schreibe(name, y):
    spitze = np.abs(y).max()
    assert spitze < 1, f"{name} übersteuert: {spitze:.2f}"
    with wave.open(os.path.join(ZIEL, name + ".wav"), "wb") as datei:
        datei.setnchannels(1)
        datei.setsampwidth(2)
        datei.setframerate(SR)
        datei.writeframes((y * 32767).astype("<i2").tobytes())
    print(f"{name}: {len(y) / SR:.2f} s, Spitze {spitze:.2f}")


def rauschen(saat):
    return np.random.default_rng(saat).uniform(-1, 1, int(0.8 * SR))


def main():
    r = rauschen(1)
    laden = {
        "raus": (click(r, 1100, 0.07, 0.35), beep(180, 0.06, "triangle", 0.08, 0.8)),
        "rein": (click(r, 2600, 0.05, 0.45), click(r, 900, 0.08, 0.3, spaeter=0.03), beep(320, 0.05, "square", 0.05, 0.7)),
        "durchladen": (click(r, 2000, 0.07, 0.4), click(r, 1400, 0.09, 0.45, spaeter=0.12)),
        "schlitten": (click(r, 2400, 0.05, 0.35), click(r, 1700, 0.06, 0.35, spaeter=0.08)),
        "auf": (click(r, 1500, 0.08, 0.3), beep(260, 0.07, "triangle", 0.06, 1.2)),
        "zu": (click(r, 1800, 0.05, 0.45), beep(220, 0.06, "square", 0.05, 0.8)),
        "patrone": (click(r, 3200, 0.035, 0.3), click(r, 1200, 0.05, 0.22, spaeter=0.04)),
        "energie": (beep(260, 0.32, "sine", 0.1, 1, a=0.02, ende=1500),),
    }
    for name, teile in laden.items():
        schreibe("laden_" + name, mische(*teile))
    # Töne beim Ansehen der Waffe: ansehenTon() in src/game/ansehen.js. Dort schwankt die Tonhöhe um 6 Prozent.
    ansehen = {
        "wirbel": lambda h: (click(r, 900 * h, 0.12, 0.16, q=1.4), click(r, 1500 * h, 0.1, 0.12, q=1.6, spaeter=0.05)),
        "fang": lambda h: (click(r, 700 * h, 0.07, 0.32, filter=tiefpass), click(r, 2200 * h, 0.035, 0.12, q=1.4, spaeter=0.012)),
        "ratsche": lambda h: [click(r, 3000 * h, 0.014, 0.16, q=4, spaeter=i * i * 0.0032 + i * 0.012) for i in range(16)],
        "surren": lambda h: (beep(180 * h, 0.8, "sawtooth", 0.02, 2.6), beep(362 * h, 0.8, "sine", 0.03, 2.6)),
    }
    for name, teile in ansehen.items():
        for i, hoehe in enumerate((0.95, 1.0, 1.05) if name == "wirbel" else (1.0,), 1):
            schreibe(f"ansehen_{name}" + (f"_{i}" if name == "wirbel" else ""), mische(*teile(hoehe)))
    for i in (1, 2, 3):
        schuss = mische(click(rauschen(i), 600, 0.16, 1.0, q=6, a=0.003), beep(1400, 0.16, "sawtooth", 0.7, 1, a=0.002, ende=180))
        schreibe(f"sternbrecher_{i}", schuss)


if __name__ == "__main__":
    main()
