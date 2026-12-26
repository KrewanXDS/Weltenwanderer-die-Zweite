"""Waffenmodelle P9 (stechling) und AR-556 (grenzer), dazu gemeinsame Baugruppen. Die übrigen stehen je in waffe_<kennung>.py.

Aufruf:  python3 modelle/skripte/waffen.py [Kennung …] [--textur=2048]
Maße und Formen stammen aus src/weapons/waffen.js des alten Spiels (eigener Entwurf, MIT).
Ursprung = oberes Griffende, Lauf nach -Z. Untergruppen: magazin, schlitten, verschluss, abzug.
Marker: muendung, visier, auswurf.
"""
import importlib
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from baukasten import Werkbank, achteck, eck, kreis, leeren, spiegel  # noqa: E402

ZIEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../spiel/assets/modelle/waffen")


# ---------- Gemeinsame Baugruppen ----------
def pistolengriff(K, v0=0, y0=2, l=98, w=24, b=27, t=44, mulden=True, kappe=True, wurzel=True):
    s = math.tan(math.radians(w))
    an = lambda k: dict(v=v0 - l * k * s, y=y0 - l * k, w=-w)
    T = lambda k: t * (1.06 - 0.16 * math.sin(min(1, k * 1.5) * math.pi) + 0.06 * k)
    B = lambda k: b * (0.92 + 0.12 * math.sin(k * math.pi))
    sch = lambda ks, dz: [dict(**an(k), b=B(k) + dz, t=T(k) + dz, e=2.9) for k in ks]
    K.huelle("poly", sch([0, 0.08, 0.2, 0.35, 0.5, 0.65, 0.8, 0.93, 1], 0), fase=1.4)
    K.huelle("griff", sch([0.17, 0.3, 0.42, 0.55, 0.68, 0.8, 0.88], 1.1), fase=0.6)
    if mulden:
        for k in (0.3, 0.56):
            p, h = an(k), T(k) / 2
            K.huelle("poly", [dict(v=p["v"] + math.cos(math.radians(w)) * h - 2 - d * s, y=p["y"] - math.sin(math.radians(w)) * h - d, w=-w,
                                   b=17 if i % 3 else 13, t=7.5 if i % 3 else 4, e=2.2) for i, d in enumerate((-5, -2, 2, 5))], n=16, fase=0.4)
    if wurzel:
        K.platte("poly", [(v0 - t * 0.5 - 13, y0 - 1.5, 1), (v0 - t * 0.5 - 14, y0 - 6, 2), (v0 - t * 0.5 - 5 - 10 * s, y0 - 20, 12),
                          (v0 + t * 0.4, y0 - 19, 4), (v0 + t * 0.52, y0 - 6, 3), (v0 + t * 0.52, y0 - 1.5, 1)], b * 0.86, fase=3)
    if kappe:
        p = an(1)
        K.huelle("gummi", [dict(v=p["v"] - d * s, y=p["y"] - d, w=-w, b=b * 0.94, t=T(1) + 0.6, e=3.2) for d in (0, 3.4)], fase=1)


def abzug(K, v, y, l=24, b=7, stoff="stahl", sicherung=False):
    def bau():
        K.band(stoff, [(v - 1, y + 4, 7), (v, y - l * 0.25, 6), (v - 2.2, y - l * 0.6, 4.4), (v + 0.6, y - l * 0.88, 3.4), (v + 4, y - l, 2.4)], b, 5, fase=1, k=5)
        if sicherung:
            K.band("poly", [(v + 2, y - l * 0.2, 3), (v + 0.9, y - l * 0.6, 3), (v + 3, y - l * 0.88, 2)], 2.4, 3, fase=0.4)
    K.gruppe("abzug", (0, y + 3, v), bau)


def buegel(K, p, b=12, d=3, stoff="alu"):
    K.band(stoff, p, b, d, fase=0.8, k=5)


def stifte(K, liste, b, h=0.9):
    for q in liste:
        v, y, r = q[0], q[1], q[2]
        K.beid(lambda s: K.schraube(s * b / 2, y, v, r, "x" if s > 0 else "-x", "stift", h=h))


def taste(K, s, x, y, v, h, l, stoff="stahl", rillen=3, d=2.4):
    K.kasten(stoff, s * (x + d / 2 - 0.4), y, v, d, h, l, fase=0.6, r=1)
    for i in range(rillen):
        K.kasten(stoff, s * (x + d - 0.1), y - h / 2 + h * (i + 1) / (rillen + 1), v, 0.8, 0.8, l * 0.76, fase=0.2)


def wahlhebel(K, v, y, x, l=19, w=-20, seite=-1):
    K.schraube(seite * x, y, v, 5.4, "x" if seite > 0 else "-x", "stift", h=2)
    K.lage(lambda: K.platte("stahl", [(-l, -2.6, 1.5), (2, -4.6, 2), (4.6, 0, 2), (2, 4.6, 2), (-l, 2.4, 1.5)], 3, fase=0.8), x=seite * (x + 2.6), y=y, v=v, rx=math.radians(w))
    K.bolzen("lack", seite * x, y + 11, v, 1.1, 0.5)
    K.bolzen("lack", seite * x, y + 1, v + 12, 1.1, 0.5, farbe=0xB03020)


def rotpunkt(K, v, y, h=36, b=31, hoch=27, l=42, haube=20):
    """Offenes Rotpunktvisier, y = Schienenoberkante. Gibt die Höhe der Visierlinie zurück."""
    a, fuss = y + h, y + 9
    u, vh = a - hoch / 2, v + l / 2 - haube
    K.strang("alu", spiegel([(13, y - 5.4, 0.6), (13.4, y + 2, 0.6), (11, fuss, 1)]), v - l / 2 + 3, v + l / 2 - 3, fase=0.6)
    for q in (9, -9):
        K.beid(lambda s: K.schraube(s * 13.2, y - 1.2, v + q, 3.6, "x" if s > 0 else "-x", "schlitz" if s > 0 else "stift", h=2.4))
    K.strang("alu", spiegel([(9.5, fuss - 1, 0), (9.5, u - 6, 1), (b / 2 - 1, u - 5, 1.5), (b / 2 + 1.2, u - 1, 1), (b / 2 + 1.2, u + 2.5, 1)]), v - l / 2, v + l / 2, fase=0.8)
    K.strang("alu", spiegel([(b / 2 + 2, u + 1, 0.8), (b / 2 + 2, a + hoch / 2 - 5, 1.5), (b / 2 - 5, a + hoch / 2 + 3, 2)]), vh, vh + haube, fase=0.7,
             loecher=[spiegel([(b / 2 - 1.2, u + 3.2, 1.5), (b / 2 - 1.2, a + hoch / 2 - 6, 1.5), (b / 2 - 6.6, a + hoch / 2, 1.5)])])
    K.beid(lambda s: K.platte("alu", [(vh - 13, u + 2, 0.5), (vh + 2, u + 2, 0), (vh + 2, a + 3, 0), (vh - 1, a + 2, 1)], 2.6, x=s * (b / 2 + 0.7), fase=0.5))
    m = (u + a + hoch / 2 + 3) / 2
    K.glas(0, m, vh + haube - 3, b - 2.6, hoch - 3.4, 0xC8A070, 0.10)
    K.glas(0, m, vh + 4, b - 2.6, hoch - 3.4, 0x9FC0CC, 0.05)
    K.huelle("alu", [dict(v=q, y=u + 1.6, b=9, t=k, w=90, e=3) for q, k in ((v - l / 2 + 3, 6), (v - l / 2 + 5, 8), (v - l / 2 + 10, 8), (v - l / 2 + 14, 5))], n=16, fase=0.6)
    K.schraube(b / 2 + 1, u - 1.4, v - 4, 5.6, "x", "schlitz", h=3, stoff="alu")
    for q in (-13, -5):
        K.schraube(-b / 2 - 1.1, u - 1.2, v + q, 2.9, "-x", "stift", h=1.3, stoff="gummi")
    K.punkt("rotpunkt", 0, a, vh + haube - 3)
    return a


def klappvisier(K, v, y, vorn=False):
    K.strang("poly", spiegel([(12.6, y - 5, 0.8), (13, y + 1, 1), (11, y + 4.4, 1)]), v - 14, v + 14, fase=0.8)
    K.platte("stahl", [(v - 11, y + 4, 0.5), (v + 12, y + 4, 0.5), (v + 12, y + 7.4, 1.5), (v - 8, y + 8.2, 2)], 14, fase=0.8)
    K.bolzen("stahl", 0, y + 5.4, v + (-9 if vorn else 9), 2.6, 21)
    K.schraube(13, y - 1.5, v, 3, "x")
    for i in range(4):
        K.kasten("stahl", 0, y + 8.1, v - 4 + i * 3, 12, 0.8, 1.2, fase=0.2)


def magazin(K, v0, v1, y0, y1, b, kruemm=0.0, rippen=5, schacht=-30, neig=0.0, stoff="poly"):
    """Stangenmagazin mit Rippen als eigene Gruppe."""
    n, vm, h, W = 12, (v0 + v1) / 2, (v1 - v0) / 2, math.radians

    def an(k):
        w = W(neig + kruemm * k)
        return vm + (math.cos(W(neig)) - math.cos(w)) / W(kruemm) * (y0 - y1), y0 - (y0 - y1) * k, w

    def rand(e, k0=0.0, k1=1.0):
        a, c = [], []
        for i in range(n + 1):
            v, y, w = an(k0 + (k1 - k0) * i / n)
            a.append((v + math.cos(w) * (h + e), y + math.sin(w) * (h + e)))
            c.append((v - math.cos(w) * (h + e), y - math.sin(w) * (h + e)))
        return a + c[::-1]

    def bau():
        K.platte(stoff, rand(0), b, fase=1.6)
        ks = min(0.42, (y0 - schacht + 9) / (y0 - y1))
        for i in range(rippen):
            k0 = ks + 0.06 + (0.86 - ks) * i / rippen
            K.platte("poly", rand(0.9, k0, k0 + (0.86 - ks) / rippen * 0.52), b + 1.7, fase=0.8)
        K.platte(stoff, rand(-h * 0.62, ks, 0.93), b + 2.4, fase=0.8)
        ve, ye, we = an(1)

        def boden():
            K.platte(stoff, [(-h - 3, -4, 2), (h + 4, -4, 3), (h + 4, 4, 1.5), (-h - 3, 4, 1.5)], b + 5, fase=1.4)
            K.kasten("stahl", 0, -4, -2, 7, 1.2, 12, fase=0.3)
        K.lage(boden, y=ye, v=ve, rx=we)
        va, ya, wa = an(0)

        def lippen():
            K.beid(lambda s: K.kasten("stahl", s * (b / 2 - 2.6), 2.4, -4, 3, 6, h * 1.5, fase=0.6))
            K.dreh("messing", [(-h + 5, 0), (-h + 5, 4.4), (-h + 6, 4.8), (h * 0.3, 4.6), (h * 0.42, 3), (h * 0.55, 2.9), (h * 0.8, 1.6), (h * 0.92, 0)], y=4, seg=16)
        K.lage(lippen, y=ya, v=va, rx=wa)
    K.gruppe("magazin", (0, schacht, vm), bau)


def feuerdaempfer(K, y, v0, v1, r, ri, schlitze=5):
    a, e = v0 + (v1 - v0) * 0.38, v1 - 5
    K.rohr("stahl", v0, a, r, ri, y=y)
    K.rohr("stahl", e, v1, r, ri, y=y)
    K.rohr("loch", a - 1, e + 1, ri + 0.7, ri, y=y, fase=0.1)
    w = 1.95 / schlitze
    for i in range(schlitze):
        K.lage(lambda: K.strang("stahl", [(-r * math.sin(w), ri), (r * math.sin(w), ri), (r * math.sin(w), r * math.cos(w), 0.6), (0, r + 0.2), (-r * math.sin(w), r * math.cos(w), 0.6)],
                                a - 0.5, e + 0.5, fase=0), y=y, rz=(i + 0.5) / schlitze * math.tau + math.pi / 2)
    K.dreh("stahl", [(v0 - 3, 0), (v0 - 3, r - 0.8), (v0 - 2.2, r), (v0 - 0.8, r), (v0, r - 0.8), (v0, 0)], y=y, seg=28)


# ---------- P9 Dienstpistole ----------
def stechling():
    K, y, S = Werkbank(), 22, "stahl"
    pistolengriff(K, v0=2, y0=-5, l=94, w=17, b=29.5, t=50, kappe=False, wurzel=False)
    K.platte("poly", [(-44, 6.5, 3), (-38, 1, 3), (-28, -4, 6), (-20, -14, 8), (18, -14, 3), (27, -8, 4), (88, -6, 3), (96, -4.5, 1), (128, -4.5, 2), (132, 0, 1.5), (132, 9.2, 0.8), (-41, 9.2, 1)], 25.6, fase=1.2)

    def seiten(s):
        K.platte("poly", [(30, -2, 2), (92, -1, 2), (92, 6, 1), (30, 6, 1)], 1.4, x=s * 13, fase=0.6)
        K.strang("poly", eck(s * 9.4 - 3.2, s * 9.4 + 3.2, -7.5, -4, 0.8), 97, 127, fase=0.5)
        taste(K, s, 13, -13, 24, 7, 8, stoff="poly", d=2)
    K.beid(seiten)
    for v in (103, 112, 121):
        K.kasten("loch", 0, -4.6, v, 22.6, 0.9, 4, fase=0)
    buegel(K, [(24, -9, 6), (27, -20, 5), (35, -31, 4), (50, -35.5, 3.6), (68, -35.5, 3.6), (80, -32, 3.8), (85, -22, 4.4), (87, -8, 7)], 13, 4, stoff="poly")
    for i in range(6):
        K.kasten("poly", 0, -29 + i * 3.4, 85.1 + i * 0.35, 11, 1.4, 1.6, fase=0.4)
    abzug(K, 47, -7, 23, b=7.4, stoff="poly", sicherung=True)
    K.platte(S, [(8, 4.6, 1), (40, 3.4, 1.5), (44, 7, 1.5), (40, 10.4, 1), (22, 9.4, 1), (8, 9.8, 1)], 2.2, x=-13.6, fase=0.6)
    for i in range(5):
        K.kasten(S, -14.9, 7.1, 10.5 + i * 2.2, 0.8, 4.4, 1, fase=0.2)
    K.beid(lambda s: K.kasten(S, s * 13.4, 4, 66, 1.8, 4, 12, fase=0.6, r=1.4))
    stifte(K, [(36, 1.5, 1.9), (2, 2.5, 1.9), (-22, 0, 1.7)], 25.6, h=0.3)
    K.kasten("blank", 0, -4.6, 74, 8, 0.7, 14, fase=0.2)
    K.schrift("A07-4419", 1, 13.7, 0.8, 74, 2)
    # Lauf und Federführung
    K.rohr("blank", 74, 150, 6.8, 4.5, y=y, fase=0.8)
    K.strang("blank", spiegel([(8.6, y - 8, 0.5), (8.6, y + 9.8, 1.6)]), 33, 73, fase=0.6)
    K.bolzen("loch", 0, y, 140, 4.45, 14, "v", fase=0)
    K.bolzen("blank", 0, 11.6, 143, 2.6, 9, "v")

    def mag():
        def innen():
            K.kasten(S, 0, 2, 0, 21, 104, 32, fase=1.5, r=3)
            K.dreh("messing", [(-12, 0), (-12, 4.5), (-11, 4.9), (6, 4.8), (7, 4.4), (11, 3.6), (15, 0)], y=57, seg=16)
            K.platte("poly", [(-22, -60, 2), (27, -60, 3), (28, -51.5, 1.5), (-23, -51.5, 1.5)], 29, fase=1.6)
            K.kasten("poly", 0, -56, 28, 20, 3, 2, fase=0.6)
        K.lage(innen, rx=-math.radians(17), y=-48, v=-17)
    K.gruppe("magazin", (0, -100, -32), mag)

    def schlitten():
        quer = spiegel([(12.2, 9.4, 0.6), (12.2, 27, 1.5), (8.4, 34.4, 2.4)])
        K.strang(S, quer, -40, 33, enden=(1.2, 0))
        K.strang(S, quer, 76, 141, enden=(0, 0))
        K.strang(S, quer, 141, 147, enden=(0, 1.2), loecher=[kreis(0, y, 7.4), kreis(0, 11.6, 3.2, 12)])
        K.strang(S, [(-12.2, 9.4, 0.6), (12.2, 9.4, 0.6), (12.2, 19.5, 0.6), (9.2, 19.5, 0.3), (9.2, 12), (-9.2, 12), (-9.2, 31.6, 0.3), (-6.8, 34.4, 1), (-8.4, 34.4, 1), (-12.2, 27, 1.5)], 32.9, 76.1, enden=(0, 0))
        K.kasten("loch", 0, 13.5, 55, 17, 2, 42, fase=0)

        def flanke(s):
            K.platte(S, [(-9, 10, 0.4), (144, 10, 0.6), (144, 13, 0.4), (112, 13, 0.4), (119, 26, 0.4), (76, 26, 0.4), (76, 19, 0.4), (33, 19, 0.4), (33, 26, 0.4), (-2, 26, 0.4)] if s > 0
                     else [(-9, 10, 0.4), (144, 10, 0.6), (144, 13, 0.4), (112, 13, 0.4), (119, 26, 0.4), (-2, 26, 0.4)], 1, x=s * 12.4, fase=0.45)
            for i in range(8):
                K.platte(S, [(-38 + i * 4, 11, 0.3), (-36 + i * 4, 11, 0.3), (-29.4 + i * 4, 26.4, 0.3), (-31.4 + i * 4, 26.4, 0.3)], 1.1, x=s * 12.4, fase=0.4)
            for i in range(5):
                K.platte(S, [(117 + i * 4, 14.5, 0.3), (119 + i * 4, 14.5, 0.3), (124.5 + i * 4, 26.4, 0.3), (122.5 + i * 4, 26.4, 0.3)], 1.1, x=s * 12.4, fase=0.4)
        K.beid(flanke)
        K.kasten(S, 12.7, 22.5, 25, 1.6, 4.4, 14, fase=0.4, hell=1.6)
        K.dreh(S, [(-41.4, 0), (-41.4, 3.4), (-40.8, 4), (-39, 4), (-39, 0)], y=17, seg=18, hell=1.7)
        K.schrift("P9", -1, 12.95, 16, 86, 5)
        K.schrift("9×19 - DIENST", -1, 12.95, 16.4, 72, 2.4)
        # Kimme und Korn mit Tritiumpunkten
        K.strang(S, [(-9.4, 33.8), (9.4, 33.8), (8.6, 40, 0.7), (1.9, 40, 0.2), (1.9, 36.6, 0.2), (-1.9, 36.6, 0.2), (-1.9, 40, 0.2), (-8.6, 40, 0.7)], -33, -23, fase=0.5, hell=0.6)
        K.strang(S, spiegel([(2.4, 33.6), (1.75, 40, 0.3)]), 131, 139, fase=0.4, hell=0.6)
        for x, v in ((-5.1, -33), (5.1, -33), (0, 131)):
            K.bolzen("lack", x, 37.6, v, 1.35, 0.3, "v", fase=0, hell=0.9)
            K.bolzen("glut", x, 37.6, v - 0.1, 0.85, 0.4, "v", fase=0)
    K.gruppe("schlitten", (0, y, 0), schlitten)
    K.punkt("muendung", 0, y, 152)
    K.punkt("visier", 0, 39.6, -28)
    K.punkt("auswurf", 12, 28, 52)
    return K


# ---------- AR-556 Sturmgewehr ----------
def gehaeuse(K, s, halb, v0, v1, fenster):
    """Oberes Gehäuse mit offenem Auswurffenster rechts, fenster = (v0, v1, y0, y1, Tiefe x)."""
    f0, f1, y0, y1, xi = fenster

    def bei(y):
        for a, b in zip(halb, halb[1:]):
            if (a[1] - y) * (b[1] - y) <= 0 and a[1] != b[1]:
                return a[0] + (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1])
        return halb[-1][0]
    links = [(-q[0], *q[1:]) for q in reversed(halb)]
    K.strang(s, spiegel(halb), v0, f0, enden=(0.8, 0))
    K.strang(s, spiegel(halb), f1, v1, enden=(0, 0.8))
    K.strang(s, [q for q in halb if q[1] < y0 - 0.5] + [(bei(y0), y0, 0.6), (xi, y0, 0.3), (xi, y1, 0.3), (bei(y1), y1, 0.6)] + [q for q in halb if q[1] > y1 + 0.5] + links, f0, f1, enden=(0, 0))


def schlitze(v0, v1, n, l, s0=0.22, s1=0.78, r=3):
    return [(c - l / 2, c + l / 2, s0, s1, r) for c in (v0 + (v1 - v0) * (i + 0.5) / n for i in range(n))]


def grenzer():
    K, y, A = Werkbank(), 40, "alu"
    pistolengriff(K, v0=-3, y0=1, l=96, w=24, b=28, t=43)
    # Unteres Gehäuse mit Magazinschacht
    K.platte(A, [(-76, 26.6, 0.8), (-76, 8, 4), (-64, 1, 5), (-24, -1, 3), (-18, -5, 1), (15, -5, 1), (20, 0, 2), (60, 0, 2), (60, 26.6, 0.5)], 23, fase=0.9)
    K.platte(A, [(59, 26.6, 0.5), (59, 0, 1), (61, -31, 2), (66, -34, 2), (131, -29, 2.5), (133, 8, 4), (150, 13, 3), (150, 26.6, 0.8)], 23, fase=0.9)
    K.platte(A, [(61, 18, 3), (62.5, -32, 2), (129.5, -27, 2), (130, 18, 3)], 28.5, fase=1.8)
    K.platte(A, [(70, 11, 2), (71, -19, 2), (121, -15, 2), (122, 11, 2)], 29.4, fase=0.45)
    K.schrift("AR-556", 1, 14.75, -4, 80, 6)
    K.schrift("WELTENWANDERER", -1, 14.75, 2, 117, 3)
    K.schrift("KAL. 5.56 - NR 204817", -1, 14.75, -4, 117, 2.6)
    buegel(K, [(62, -3, 4), (58, -18, 3.4), (50, -25, 3), (32, -26, 3), (18, -20, 3), (12, -8, 4)])
    abzug(K, 40, -1, 23)
    stifte(K, [(-60, 17, 3.2), (143, 19.5, 3.2), (38, 8, 2.4), (16, 12, 2.4), (62, -5, 1.6)], 23)
    wahlhebel(K, -6, 13, 11.5)
    K.schraube(11.5, 13, -6, 4.6, "x", "schlitz", h=1)
    taste(K, 1, 14.2, 9, 63, 11, 9)
    K.schraube(-11.5, 14, 63, 3.4, "-x", "stift")
    K.platte("stahl", [(47, 5, 1), (57, 5, 1), (57, 25, 1.5), (50, 25, 1.5)], 2.6, x=-12.4, fase=0.6)
    for i in range(4):
        K.kasten("stahl", -13.9, 17 + i * 2.2, 53, 0.7, 0.9, 6, fase=0.2)
    # Oberes Gehäuse
    gehaeuse(K, A, [(11.5, 27, 0.8), (15, 31, 1.5), (16.6, 36, 1.5), (16.6, 52, 1.5), (12.5, 61, 2), (8.5, 64)], -76, 150, (56, 112, 35.5, 51, 6.5))
    K.schiene(-74, 150, 71, fuss=8)

    def verschluss():
        K.bolzen("blank", 0, y + 1, 78, 10.4, 72, "v", fase=1.2, hell=0.62)
        for i in range(6):
            K.kasten("loch", 9.7, y + 1, 58 + i * 4, 1.6, 8, 1.3, fase=0)
        K.kasten("stahl", 9.4, y + 5, 96, 2.4, 4, 20, fase=0.5)
    K.gruppe("verschluss", (0, y, 84), verschluss)

    def klappe():
        K.platte("stahl", eck(-28, 28, -15.5, 0, 1.5), 1.4, fase=0.4)
        K.kasten("stahl", 0.9, -8, 0, 1, 6, 26, fase=0.4)
        K.bolzen("stahl", 0, 0.6, 0, 1.6, 58, "v")
    K.lage(klappe, x=17.4, y=35, v=84, rz=-0.2)
    K.platte(A, [(42, 34, 1), (55, 35, 1), (55, 52, 1), (46, 53, 3)], 8, x=15.6, fase=1.8)
    K.bolzen(A, 17, 43, 24, 7.6, 22, "v", fase=1)
    K.bolzen("stahl", 17.4, 43, 9, 5.6, 14, "v", fase=1)
    K.kasten(A, 13, 43, 24, 8, 13, 20, fase=1)

    def ladehebel():
        K.platte(A, [(-86, 57, 1.5), (-76, 57), (-76, 63.5), (-86, 63.5, 1.5)], 44, fase=1.2)

        def fluegel(s):
            K.kasten(A, s * 21, 60, -80, 9, 6, 13, fase=1.3)
            for i in range(3):
                K.kasten(A, s * 25.4, 60, -83 + i * 3.2, 0.9, 5, 1.4, fase=0.3)
        K.beid(fluegel)
    K.gruppe("ladehebel", (0, 60, -80), ladehebel)
    # Schulterstütze
    K.dreh(A, [(-236, 0), (-236, 13.6), (-235, 14.6), (-77, 14.6), (-76, 13.6), (-76, 0)], y=y)
    K.strang(A, spiegel([(4.5, y - 18.6, 0.6), (4.5, y - 11.6)]), -234, -84, fase=0.5)
    K.dreh("stahl", [(-85, 0), (-85, 18.6), (-84.2, 19.2), (-78, 19.2), (-77.2, 18.6), (-77.2, 0)], y=y, seg=36, rf=lambda a, w, q: q - 2 if q > 15 and (w % (math.pi / 3)) < 0.32 else q)
    K.strang("poly", spiegel([(12, 18, 5), (19, 26, 5), (19.5, 48, 7), (11, 58.5, 5)]), -290, -140, fase=1.8)
    K.platte("poly", [(-288, 24, 1), (-288, -58, 5), (-270, -58, 5), (-252, -46, 9), (-214, -1, 14), (-150, 12, 6), (-141, 18, 3), (-146, 26, 1)], 25, fase=2,
             loecher=[[(-276, 9, 5), (-276, -34, 5), (-262, -34, 6), (-226, 9, 5)]])
    K.platte("gummi", [(-298, 57, 4), (-300, 0, 20), (-298, -60, 5), (-288, -60, 1), (-288, 58, 1)], 35, fase=2.5)
    for i in range(11):
        K.kasten("gummi", 0, 50 - i * 10, -299.4, 30, 3.6, 2.6, fase=0.8)
    K.platte("poly", [(-205, 18, 2), (-205, 9, 3), (-172, 12, 3), (-166, 18, 2)], 12, fase=1)
    # Handschutz, Lauf, Gasblock
    loch = {0: schlitze(160, 430, 6, 33), 2: schlitze(160, 430, 6, 33), 6: schlitze(160, 430, 6, 33), 1: schlitze(160, 430, 6, 33, 0.28, 0.72), 7: schlitze(160, 430, 6, 33, 0.28, 0.72),
            3: schlitze(182, 408, 5, 26, 0.24, 0.62, 2), 5: schlitze(182, 408, 5, 26, 0.24, 0.62, 2)}
    K.mantel(A, achteck(21.5, 16, 63.5, 10, 9), 152, 436, 2.6, lambda i: loch.get(i, []))
    K.strang(A, spiegel([(13, 13, 1), (24, 26, 1), (24, 53, 1), (13, 65, 1)]), 150, 158, fase=1)
    K.schiene(151, 436, 71, fuss=7.4)
    for v in (175, 166):
        K.beid(lambda s: K.schraube(s * 21.4, 24, v, 2.6, "x" if s > 0 else "-x"))
    K.dreh("stahl", [(150, 0), (150, 14), (180, 14), (181, 10.4), (330, 9.6), (331, 8.8), (509, 8.8), (510, 7), (510, 0)], y=y)
    K.kasten("stahl", 0, 44, 345, 21, 27, 24, fase=1.5)
    K.bolzen("stahl", 0, 56, 250, 2.6, 190, "v")
    feuerdaempfer(K, y, 512, 562, 11, 4.4)
    magazin(K, 66, 125, 12, -152, 23.5, kruemm=17, neig=4, rippen=6, schacht=-32)
    klappvisier(K, -54, 71)
    klappvisier(K, 418, 71, vorn=True)
    a = rotpunkt(K, 62, 71, h=36)
    K.punkt("muendung", 0, y, 564)
    K.punkt("visier", 0, a, 42)
    K.punkt("auswurf", 17, 43, 84)
    return K


def modell(kennung):
    """Baut die Werkbank einer Waffe, egal in welcher Datei sie steht."""
    if kennung in globals():
        return globals()[kennung]()
    return getattr(importlib.import_module(f"waffe_{kennung}"), kennung)()


if __name__ == "__main__":
    textur = next((int(a.split("=")[1]) for a in sys.argv if a.startswith("--textur=")), 2048)
    proben = next((int(a.split("=")[1]) for a in sys.argv if a.startswith("--proben=")), 6)
    ziel = next((a.split("=")[1] for a in sys.argv if a.startswith("--ziel=")), ZIEL)
    namen = [a for a in sys.argv[1:] if not a.startswith("--")] or ["stechling", "grenzer"]
    for name in namen:
        leeren()
        modell(name).fertig(name, os.path.abspath(f"{ziel}/{name}.glb"), textur=textur, proben=proben)
