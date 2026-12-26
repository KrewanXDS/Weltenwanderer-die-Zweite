"""Feldmesser samt Händen.

Aufruf:  python3 modelle/skripte/messer.py [messer] [haende] [figur] [--proben=16]
Maße und Form stammen vom "Feldmesser" aus src/weapons/messer.js des alten Spiels (eigener Entwurf, MIT).
Gebaut wird mit der Klinge nach vorn (v) und der Schneide nach unten, danach richtet NEIGUNG alles auf:
Das Messer steht in der Faust, Ursprung = oberes Griffende, Klinge nach oben und leicht nach vorn.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import haende  # noqa: E402
from baukasten import Werkbank, leeren, linie  # noqa: E402
from mathutils import Vector  # noqa: E402

NEIGUNG = math.radians(68)
GRIFF, METALL, KLINGE = 0x3A3F30, 0x55585C, 0x8D9196
# Querschnitt vom Rücken (0) zur Schneide (1) mit Hohlkehle: Lage, Anteil der halben Dicke
KEHLE = [(0, 0.86), (0.05, 1), (0.13, 1), (0.18, 0.55), (0.32, 0.55), (0.37, 1), (0.46, 1), (0.94, 0.13), (1, 0)]


def klinge(K, ruecken, schneide, dick, fein=6):
    """ruecken und schneide = gleich viele Stützpunkte (v, y) vom Griff zur Spitze."""
    S, E = linie(ruecken, fein), linie(schneide, fein)
    breiten = [math.dist(s, e) for s, e in zip(S, E)]

    def ring(s, e, b):
        t = dick / 2 * min(1, 0.25 + 1.5 * b / max(breiten))
        rechts = [(d * t, s[1] + (e[1] - s[1]) * f, s[0] + (e[0] - s[0]) * f) for f, d in KEHLE]
        return rechts + [(-x, y, v) for x, y, v in rechts[-2::-1]]
    P = [p for s, e, b in zip(S, E, breiten) for p in ring(s, e, b)]
    n = 2 * len(KEHLE) - 1
    # Die letzten beiden Streifen links und rechts sind die geschliffene Schneide
    schliff = {len(KEHLE) - 2, len(KEHLE) - 1}
    for stoff_hell, wahl in ((1.0, lambda k: k not in schliff), (1.9, lambda k: k in schliff)):
        F = [(i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k) for i in range(len(S) - 1) for k in range(n) if wahl(k)]
        if stoff_hell == 1.0:
            F += [tuple(reversed(range(n))), tuple(range((len(S) - 1) * n, len(S) * n))]
        K.teil("blank", P, F, farbe=KLINGE, hell=stoff_hell)


def oval(K, stoff, l, **o):
    K.huelle(stoff, [dict(v=v, y=y, b=b, t=t, w=90, e=2.6) for v, y, b, t in l], **{"n": 24, "weich": 4, "fase": 1.2, **o})


def messer():
    K = Werkbank()
    oval(K, "griff", [(-112, 0, 25, 30), (-100, 0, 24, 30), (-80, -0.6, 23, 27), (-55, 0.5, 24, 31), (-30, -0.4, 23, 27), (-8, 0, 24, 29)], farbe=GRIFF)
    for v in (-92, -76, -60, -44, -28):
        oval(K, "gummi", [(v - 2.4, 0, 24.6, 30), (v, 0, 26, 32), (v + 2.4, 0, 24.6, 30)], farbe=GRIFF, weich=0, hell=0.7)
    K.platte("stahl", [(-7, 27, 3), (1, 25, 2), (1, -21, 2), (-7, -23, 3)], 15, fase=1.6, farbe=METALL)
    K.platte("stahl", [(-121, 13, 2), (-110, 15, 2), (-110, -15, 2), (-121, -13, 2)], 22, fase=2, farbe=METALL)
    K.bolzen("loch", 0, 0, -116, 3.4, 22.6)
    K.gruppe("klinge", (0, 0, 0), lambda: klinge(
        K, [(-3, 14), (35, 14.5), (75, 14.5), (105, 12), (124, 5.5), (136, -3)], [(-3, -13), (35, -14), (75, -14.5), (105, -13.5), (124, -9.5), (136, -3.4)], 5))
    # Aufrichten. Ecken liegen in Metern als (x, vorn, oben)
    c, s = math.cos(NEIGUNG), math.sin(NEIGUNG)
    K.ecken = [(x, v * c - y * s, v * s + y * c) for x, v, y in K.ecken]
    K.punkt("visier", 0, 0, 0)
    return K


def haltungen(K):
    """Rechte Faust um den Griff, die linke gespiegelt daneben als Deckung."""
    baum = haende.netzbaum(K, ("klinge",))
    R = haende.richtung((0.36, -0.24, -0.93), (-0.93, 0.05, -0.36))
    ort = Vector((0.034, -0.034, 0.006)) - R @ Vector((-0.0095, 0.003, -0.0955))
    r = haende.Haltung(1, R, ort, [[0.04, 0.3, 0.3, 0.15], [0, 0.3, 0.3, 0.15], [-0.03, 0.3, 0.3, 0.15], [-0.07, 0.3, 0.3, 0.15], [-0.12, 0.25, 0.2, 0.15]])
    for _ in range(40):
        if min(baum.find_nearest(r.welt(Vector(p)))[3] for p in ((-0.02, 0, -0.06), (0, 0, -0.06), (0.02, 0, -0.05))) < 0.0155:
            break
        r.ort += R @ Vector((0, -0.001, 0))
    haende.greife(r, baum)
    S = haende.Matrix.Diagonal((-1, 1, 1))
    l = haende.Haltung(-1, S @ R @ S, (-r.ort.x - 0.19, r.ort.y + 0.03, r.ort.z + 0.05), r.w)
    return r, l


if __name__ == "__main__":
    wert = lambda n, v: int(next((a.split("=")[1] for a in sys.argv if a.startswith(f"--{n}=")), v))
    was = [a for a in sys.argv[1:] if not a.startswith("--")] or ["messer", "haende", "figur"]
    ziel = haende.ZIEL
    if "messer" in was:
        leeren()
        messer().fertig("messer", os.path.abspath(f"{ziel}/messer.glb"), textur=wert("textur", 1024), proben=wert("proben", 16))
    for figur in [f for f in (False, True) if ("figur" if f else "haende") in was]:
        leeren()
        r, l = haltungen(messer())
        liste = {"rechts": (r, (0.18, -0.42, 0.22))}
        if figur:
            liste["links"] = (l, None)
        haende.schreibe("messer", liste, 0.2, wert("textur", 512 if figur else 2048), wert("proben", 16), os.path.join(ziel, "../figur") if figur else ziel, figur, lose=not figur)
