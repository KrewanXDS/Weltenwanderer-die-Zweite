"""Weitere Baugruppen für lange Waffen, ergänzt waffen.py. Maße nach src/weapons/waffen.js des alten Spiels (MIT)."""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from baukasten import _linear, eck, kreis, leeren, spiegel  # noqa: E402

ZIEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../spiel/assets/modelle/waffen")
FDE, OLIV = 0x6B5A43, 0x44462F


def gefaerbt(K, farbe, fn, hell=1.0):
    """Alles, was fn baut, bekommt diese Farbe."""
    n = len(K.fl_farbe)
    fn()
    c = tuple(np.clip(_linear(farbe) * hell, 0, 1))
    K.fl_farbe[n:] = [c] * (len(K.fl_farbe) - n)


def draht(K, s, punkte, r, k=6, seg=10, **o):
    """Runder Draht durch Punkte (x, y, v), k Zwischenschritte je Abschnitt."""
    from baukasten import linie
    q = np.array(linie(punkte, k))
    t = np.gradient(q, axis=0)
    t /= np.linalg.norm(t, axis=1)[:, None]
    u = np.cross(t[0], (0.0, 1.0, 0.0) if abs(t[0][1]) < 0.9 else (1.0, 0.0, 0.0))
    P, F = [], []
    for i, (p, d) in enumerate(zip(q, t)):
        u = u - d * (u @ d)
        u /= np.linalg.norm(u)
        w = np.cross(d, u)
        P += [tuple(p + (u * math.cos(a) + w * math.sin(a)) * r) for a in np.arange(seg) / seg * math.tau]
    n = len(q)
    for i in range(n - 1):
        F += [(i * seg + j, i * seg + (j + 1) % seg, (i + 1) * seg + (j + 1) % seg, (i + 1) * seg + j) for j in range(seg)]
    F += [tuple(reversed(range(seg))), tuple(range((n - 1) * seg, n * seg))]
    K.teil(s, P, F, **o)


def farbring(K, v, y, r, farbe, b=3):
    """Schmaler Ring am Lauf in der Farbe der Seltenheit."""
    K.dreh("lack", [(v, r - 0.5), (v, r), (v + 0.3, r + 0.35), (v + b - 0.3, r + 0.35), (v + b, r), (v + b, r - 0.5)], y=y, farbe=farbe, seg=32, zu=True, hell=0.5)


def muendungsbremse(K, y, v0, v1, b, h, ri, kammern=3):
    """Mündungsbremse mit seitlichen Kammern."""
    quer = spiegel([(b / 2 - 4, y - h / 2, 1), (b / 2, y - h / 2 + 4, 1), (b / 2, y + h / 2 - 4, 1), (b / 2 - 4, y + h / 2, 1)])
    loch, w, v = kreis(0, y, ri, 20), (v1 - v0) / (kammern * 1.9 + 1.2), v0
    K.strang("stahl", quer, v, v + w * 1.6, loecher=[loch], fase=0.7)
    v += w * 1.6
    for i in range(kammern):
        K.strang("stahl", spiegel([(b / 2 - 4, y - h / 2, 1), (b / 2 - 2, y - h / 2 + 2), (ri + 1, y - h / 2 + 3)]), v - 0.5, v + w + 0.5, fase=0)
        K.strang("stahl", spiegel([(ri + 1, y + h / 2 - 3), (b / 2 - 2, y + h / 2 - 2), (b / 2 - 4, y + h / 2, 1)]), v - 0.5, v + w + 0.5, fase=0)
        v += w
        d = w * (1.1 if i == kammern - 1 else 0.9)
        K.strang("stahl", quer, v, v + d, loecher=[loch], fase=0.7)
        v += d
    K.bolzen("loch", 0, y, v0 + 6, ri - 0.05, 8, "v", fase=0)


def zweibein(K, v, y, l=190, b=22, spreiz=5):
    """Zweibein, nach vorn an den Vorderschaft geklappt."""
    K.strang("alu", spiegel([(b / 2 - 3, y - 13, 2), (b / 2, y - 8, 1), (b / 2, y, 0.8)]), v - 16, v + 16, fase=0.9)
    K.bolzen("stahl", 0, y - 9, v + 9, 4.4, b + 9)
    K.schraube(b / 2, y - 4, v - 7, 3.6, "x")
    K.schraube(-b / 2, y - 4, v - 7, 5, "-x", "schlitz", h=5)

    def bein(s):
        K.kasten("alu", 0, 0, 5, 9, 13, 24, fase=1, r=2)
        K.dreh("alu", [(14, 0), (14, 5.6), (15, 6.4), (l * 0.5, 6.4), (l * 0.5, 7.8), (l * 0.5 + 1, 8.4), (l * 0.55, 8.4), (l * 0.55 + 1, 7.6), (l * 0.55 + 1, 4.4), (l - 14, 4.4), (l - 14, 0)], seg=18)
        for i in range(5):
            K.rohr("stahl", l * 0.6 + i * 8, l * 0.6 + i * 8 + 4.4, 5.1, 4.2, seg=16, fase=0.4)
        K.huelle("gummi", [dict(v=q, y=-1, b=k, t=k + 2, w=90, e=3) for q, k in ((l - 16, 9), (l - 12, 13), (l - 4, 14), (l, 11))], n=16, fase=1.2)
        draht(K, "blank", [(s * 5, 5, 14), (s * 5.4, 6, 40), (s * 5, 5, 62)], 1, seg=6)
    K.beid(lambda s: K.lage(lambda: bein(s), x=s * (b / 2 + 1), y=y - 10, v=v + 9, ry=-s * math.radians(spreiz), rx=-0.03))


def mantel_ohne(K, s, q, v0, v1, d, loecher, ohne, **o):
    """Rohrmantel wie Werkbank.mantel, aber ohne die Seiten in `ohne`. Der Umriss läuft gegen den Uhrzeigersinn."""
    for i, a in enumerate(q):
        if i in ohne:
            continue
        b = q[(i + 1) % len(q)]
        l = math.hypot(b[0] - a[0], b[1] - a[1])
        dx, dy = (b[0] - a[0]) / l, (b[1] - a[1]) / l
        L = [eck(s0 * l, s1 * l, a0, a1, r) for a0, a1, s0, s1, r in loecher(i)]
        K._auszug(s, eck(-0.4, l + 0.4, v0, v1), -d, 0, lambda m, z, t: (a[0] + dx * m + dy * t, a[1] + dy * m - dx * t, z), fase=0.45, loecher=L, **o)


def raendel(teile, tiefe, ab):
    """Radiusfunktion für gerändelte Räder: ab dem Radius `ab` wechseln Rillen und Stege."""
    return lambda a, w, r: r - (int(w / math.pi * teile) % 2) * tiefe if r > ab else r


def bauen(name, funktion):
    """Gemeinsamer Aufruf der Dateien waffe_<kennung>.py: [--textur=2048] [--proben=6] [--ziel=Ordner]"""
    wert = lambda n, v: next((a.split("=")[1] for a in sys.argv if a.startswith(f"--{n}=")), v)
    leeren()
    funktion().fertig(name, os.path.abspath(f"{wert('ziel', ZIEL)}/{name}.glb"), textur=int(wert("textur", 2048)), proben=int(wert("proben", 6)))
