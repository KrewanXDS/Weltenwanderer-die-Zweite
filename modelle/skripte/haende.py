"""Behandschuhte Hände, passend um P9 (stechling) und AR-556 (grenzer) gelegt.

Aufruf:  python3 modelle/skripte/haende.py [stechling] [grenzer] [dreischlag …] [--textur=2048]
Waffen mit eigener Datei waffe_<kennung>.py bringen ihre Maße dort als HAND mit.
Die Form entsteht aus einer Abstandsfunktion (Maße nach src/game/haende.js des alten Spiels, MIT).
Die Finger schließen sich so weit, bis sie die Waffe berühren. Ergebnis je Waffe: haende_<kennung>.glb
mit den Objekten `rechts` und `links` im Raum der Waffe (Lauf nach -Z). Mit patrone=True in HAND kommt `links_patrone`
dazu: dieselbe Hand am selben Ort, die Finger halten aber eine lose Patrone. Mit offen=(…) kommt `rechts_offen` dazu:
Die rechte Hand lässt los, nur die genannten Finger (0 Zeigefinger bis 4 Daumen) bleiben, wie sie sind.
Mit --figur entstehen dieselben Hände gröber und ohne Ärmel für die Spielfigur: figurhaende_<kennung>.glb,
dazu die Marken `gelenk_rechts` und `gelenk_links` (Handgelenk, -Z zeigt zu den Fingern).
Gerechnet wird in Metern mit y oben und z nach hinten, wie in Godot.
"""
import importlib
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import waffen  # noqa: E402
from baukasten import NAMEN, _linear, attribute_setzen, auspacken, ausgeben, backen, leeren  # noqa: E402

ZIEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../spiel/assets/modelle/waffen")

# Rechte Hand: Handgelenk im Ursprung, Finger nach -Z, Handrücken +Y, Daumen -X. Links ist gespiegelt.
FINGER = [
    dict(o=(-0.0315, 0.001, -0.0905), l=(0.045, 0.027, 0.0205), r=(0.0112, 0.0106, 0.0099, 0.0086)),
    dict(o=(-0.0095, 0.003, -0.0955), l=(0.049, 0.031, 0.0215), r=(0.0115, 0.0108, 0.0100, 0.0087)),
    dict(o=(0.0125, 0.001, -0.0905), l=(0.045, 0.029, 0.0215), r=(0.0110, 0.0103, 0.0096, 0.0084)),
    dict(o=(0.0325, -0.003, -0.0815), l=(0.036, 0.0215, 0.0195), r=(0.0100, 0.0093, 0.0087, 0.0077)),
]
DAUMEN = dict(o=(-0.021, -0.007, -0.018), l=(0.046, 0.034, 0.0255), r=(0.0155, 0.0128, 0.0114, 0.0092))
RASTER = 0.0015
ABSEITS = 3.0
MIT_PATRONE = "links_patrone"
OFFEN = "rechts_offen"
# Zum Backen liegen die Zweithände abseits, sonst verschatten sie sich mit den ersten
VERSATZ = {MIT_PATRONE: ABSEITS, OFFEN: 2 * ABSEITS}
# Fingerspitzen und Daumen treffen sich, wie beim Halten einer Patrone
ZANGE = [[0.0, 0.55, 0.75, 0.3], [0, 0.62, 0.8, 0.35], [-0.02, 0.75, 0.9, 0.4], [-0.05, 0.85, 1.0, 0.5], [0, 0.45, 0.35, 0.4]]

# Lose geöffnete Hand, während die Waffe um den Abzugsfinger wirbelt
LOCKER = [[0.05, 0.05, 0.12, 0.1], [0.01, 0.12, 0.2, 0.15], [-0.03, 0.2, 0.28, 0.2], [-0.09, 0.28, 0.35, 0.25], [0.12, -0.05, 0.05, 0.05]]


def richtung(finger, flaeche):
    """Drehung aus Fingerrichtung (-Z) und Richtung der Handfläche (-Y)."""
    z = -Vector(finger).normalized()
    y = -Vector(flaeche)
    y = (y - z * y.dot(z)).normalized()
    x = y.cross(z)
    return Matrix((x, y, z)).transposed()


DAUMEN_Q = richtung((-0.66, -0.27, -0.70), (0.62, -0.74, -0.2))


def kette(i, w, s=1):
    """Gelenkpunkte eines Fingers (4 = Daumen) im Handraum. w = Spreizung, Grund-, Mittel-, Endgelenk."""
    f = DAUMEN if i == 4 else FINGER[i]
    M = (DAUMEN_Q if i == 4 else Matrix.Identity(3)) @ Euler((0, w[0], 0)).to_matrix() @ Euler((-w[1], 0, 0)).to_matrix()
    p = Vector(f["o"])
    P = [p]
    for j in range(3):
        laenge = f["l"][j] - (f["r"][3] if j == 2 else 0)
        p = p + M @ Vector((0, 0, -laenge))
        P.append(p)
        if j < 2:
            M = M @ Euler((-w[j + 2], 0, 0)).to_matrix()
    return [Vector((q.x * s, q.y, q.z)) for q in P], f["r"]


class Haltung:
    """Lage der Hand im Raum der Waffe und Fingerwinkel."""

    def __init__(self, seite, dreh, ort, winkel):
        self.s, self.R, self.ort = seite, dreh, Vector(ort)
        self.w = [list(w) for w in winkel]

    def welt(self, p):
        return self.R @ p + self.ort

    def kapseln(self, i):
        P, r = kette(i, self.w[i], self.s)
        return [(self.welt(P[j]), self.welt(P[j + 1]), r[j], r[j + 1]) for j in range(3)]


def abstand(baum, a, b, ra, rb, n=5):
    d = 1.0
    for k in range(n + 1):
        t = k / n
        p = a.lerp(b, t)
        q = baum.find_nearest(p)
        d = min(d, q[3] - (ra + (rb - ra) * t))
    return d


def greife(h, baum, finger=(0, 1, 2, 3, 4)):
    """Finger so beugen, dass alle Glieder möglichst satt anliegen, ohne in die Waffe zu dringen."""
    for i in finger:
        bester = 1e9
        spreiz = h.w[i][0]
        grund = np.linspace(-0.15, 1.5, 23) if i < 4 else np.linspace(-0.5, 0.8, 16)
        mittel = np.linspace(0.1, 1.7, 17) if i < 4 else np.linspace(0.0, 0.8, 8)
        seiten = (spreiz,) if i < 4 else (-0.35, -0.2, -0.05, 0.1, 0.25)
        for s in seiten:
            for g in grund:
                for m in mittel:
                    h.w[i] = [s, float(g), float(m), float(m) * 0.62]
                    note = 0.0
                    for j, k in enumerate(h.kapseln(i)):
                        d = abstand(baum, *k, n=3)
                        note += abs(d) * (0.6, 1.0, 1.4)[j] + max(0.0, -d - 0.0012) * 14
                        if note > bester:
                            break
                    if note < bester:
                        bester, wahl = note, h.w[i]
        h.w[i] = wahl


def zeige(h, i, ziel):
    """Finger so beugen, dass die Spitze möglichst nah an `ziel` liegt."""
    from itertools import product
    best = min(product(np.linspace(-0.2, 0.25, 7), np.linspace(-0.1, 1.1, 13), np.linspace(0.05, 1.2, 12), (0.2, 0.4)),
               key=lambda w: (h.welt(kette(i, w, h.s)[0][3]) - Vector(ziel)).length)
    h.w[i] = [float(a) for a in best]


def umfasse(h, i, baum, start, spitze=None, luft=0.0006):
    """Finger von der Haltung `start` aus (Spreizung und drei Gelenke) satt um die Form legen.

    Anders als greife() sucht es nur in der Nähe: So bleibt der Finger auf der Seite, auf der er beginnt.
    spitze = Ort, zu dem die Fingerspitze außerdem zeigen soll.
    """
    def note(w):
        h.w[i] = w
        n = 0.0
        teile = h.kapseln(i)
        for j, (a, b, ra, rb) in enumerate(teile):
            for k in range(1, 6):
                t = k / 5
                d = baum.find_nearest(a.lerp(b, t))[3] - (ra + (rb - ra) * t) - luft
                n += (d * d if d > 0 else 25 * d * d) * (0.5, 1.0, 1.3)[j]
        if spitze is not None:
            n += (teile[2][1] - Vector(spitze)).length_squared * 4
        # Mittel- und Endgelenk beugen sich beim Menschen gemeinsam
        return n + 2e-5 * (w[3] - 0.7 * w[2]) ** 2 + 4e-5 * (w[0] - start[0]) ** 2

    grenzen = ((-0.15, 0.15), (-0.4, 1.6), (0.0, 1.9), (0.0, 1.3)) if i < 4 else ((-0.9, 0.9), (-0.9, 0.9), (-0.15, 0.9), (-0.25, 0.9))
    w, weite = list(start), 0.25
    best = note(w)
    while weite > 0.004:
        besser = False
        for a in range(4):
            for v in (weite, -weite):
                q = list(w)
                q[a] = min(max(q[a] + v, grenzen[a][0]), grenzen[a][1])
                n = note(q)
                if n < best:
                    best, w, besser = n, q, True
        if not besser:
            weite *= 0.6
    h.w[i] = w
    return best


def beidhaendig(m, K, baum, ohne_abzug):
    """Faustfeuerwaffe mit beiden Händen: Die rechte sitzt hoch am Griffrücken, ihre Finger liegen um den Griff.
    Die linke füllt die freie Seite des Griffs, ihre Finger liegen über denen der rechten, beide Daumen zeigen nach vorn."""
    R = richtung(*m["rechts"][:2])
    r = Haltung(1, R, Vector(m["rechts"][2]) - R @ Vector((-0.0095, 0.003, -0.0955)), [[0, 0, 0, 0]] * 5)
    for i in (1, 2, 3):
        umfasse(r, i, ohne_abzug, (-0.03 * (i - 1), 0.35, 1.45, 0.9))
    zeige(r, 0, m["abzug"])
    umfasse(r, 4, baum, (0.2, -0.3, 0.1, 0.1), m["daumen"][0])
    P, Q, _, _ = baue_hand(r)
    V = [Vector(p) for p in P] + [Vector((x, z, -y)) for x, y, z in K.ecken]
    beide = BVHTree.FromPolygons(V, [tuple(map(int, q)) for q in Q] + [tuple(i + len(P) for i in f) for f in K.flaechen])
    L = richtung(*m["links"][:2])
    l = Haltung(-1, L, Vector(m["links"][2]) - L @ Vector((0.0095, 0.003, -0.0955)), [[0, 0, 0, 0]] * 5)
    for i in range(4):
        umfasse(l, i, beide, (-0.03 * (i - 1), 0.5, 1.0, 0.7), m["spitzen"][i])
    umfasse(l, 4, beide, (0.2, -0.3, 0.1, 0.1), m["daumen"][1])
    return r, l


# ---------- Abstandsfunktion ----------
def weich(a, b, r):
    k = np.maximum(r - np.abs(a - b), 0) / r
    return np.minimum(a, b) - k * k * r * 0.25


def kaps(P, a, b, ra, rb):
    a, b = np.array(a, np.float32), np.array(b, np.float32)
    d = b - a
    t = np.clip(((P - a) @ d) / (d @ d), 0, 1)
    return np.linalg.norm(P - a - t[..., None] * d, axis=-1) - (ra + (rb - ra) * t)


def ell(P, c, r):
    l = np.linalg.norm((P - np.array(c, np.float32)) / np.array(r, np.float32), axis=-1)
    return (l - 1) * min(r) * np.where(l < 1, 1, 0.55 + 0.45 / np.maximum(l, 1e-3))


def stufe(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def schutz(P):
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    d = np.full(x.shape, 1.0, np.float32)
    for i, f in enumerate(FINGER):
        o = f["o"]
        l = ((np.abs(x - o[0]) / (0.0118 - i * 0.0006)) ** 3.4 + np.abs((y - o[1] - 0.0066 - 0.1 * (z - o[2])) / 0.0082) ** 2.6
             + (np.abs(z - o[2] - 0.004) / 0.0165) ** 3.4) ** 0.3
        d = weich(d, (l - 1) * 0.0082 * np.where(l < 1, 1, 0.6 + 0.4 / np.maximum(l, 1e-3)), 0.0035)
    steg = np.maximum(np.maximum(np.abs(z + 0.0785 + np.abs(x) * 0.12) - 0.0035, np.abs(y - 0.0118 + x * x * 6) - 0.0022), np.abs(x) - 0.034)
    return weich(d, steg, 0.003)


def hand_sdf(P, ketten):
    """P in Metern im Handraum der rechten Hand."""
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    d = np.full(x.shape, 1.0, np.float32)
    for i, f in enumerate(FINGER):
        o = f["o"]
        d = weich(d, kaps(P, (-0.013 + i * 0.0087, 0, -0.008), (o[0] * 0.98, o[1] - 0.0005, o[2] + 0.004), 0.0165, 0.0128 - i * 0.0006), 0.014)
    d = weich(d, kaps(P, (0.021, -0.005, -0.012), (0.030, -0.005, -0.066), 0.0155, 0.0125), 0.014)
    d = weich(d, kaps(P, (-0.017, -0.008, -0.018), (-0.037, -0.0135, -0.056), 0.0165, 0.0135), 0.018)
    # Bund mit Klettriegel
    a = np.arctan2(y, x)
    e = 1 / np.sqrt((np.cos(a) / 0.0315) ** 2 + (np.sin(a) / 0.0245) ** 2)
    riegel = 0.0024 * stufe(0.012, 0.0135, z) * stufe(0.034, 0.0325, z)
    falten = 0.0012 * np.sin(z * 520 + np.sin(a * 3) * 1.2) * stufe(0.03, 0.04, z)
    bund = np.maximum(np.maximum((np.hypot(x, y) - e - stufe(0, 0.06, z) * 0.005 - riegel - falten) * 0.85, z - 0.06), -0.012 - z)
    d = weich(d, bund, 0.008)
    # Finger: untereinander hart getrennt, zur Hand weich
    r = np.full(x.shape, 1.0, np.float32)
    for i, k in enumerate(ketten):
        f = 1.0
        for j in range(3):
            c = kaps(P, k[0][j], k[0][j + 1], k[1][j], k[1][j + 1])
            f = c if j == 0 else weich(f, c, 0.004)
        # Nahtwulst an den Gelenken
        for j in (1, 2):
            g = k[0][j]
            q = np.linalg.norm(P - np.array(g, np.float32), axis=-1)
            f = f + 0.0006 * np.exp(-((q - k[1][j]) / 0.0022) ** 2)
        r = np.minimum(r, weich(d, f, 0.016 if i == 4 else 0.007))
    d = np.minimum(d, r)
    return np.minimum(d, np.where((y > 0) & (z < -0.05), schutz(P), 1.0))


def oberflaeche(F, lo, h):
    """Surface Nets: glattes Vierecksnetz der Nullfläche von F."""
    innen = F < 0
    n = np.array(F.shape) - 1
    ecken = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    sl = lambda c: tuple(slice(c[a], c[a] + n[a]) for a in range(3))
    summe = sum(innen[sl(c)].astype(np.int8) for c in ecken)
    aktiv = (summe > 0) & (summe < 8)
    idx = np.argwhere(aktiv)
    nr = np.full(aktiv.shape, -1, np.int64)
    nr[aktiv] = np.arange(len(idx))
    P, z = np.zeros((len(idx), 3)), np.zeros(len(idx))
    for c in ecken:
        for a in range(3):
            if c[a]:
                continue
            e = list(c)
            e[a] = 1
            fa, fb = F[tuple((idx + c).T)], F[tuple((idx + e).T)]
            m = (fa < 0) != (fb < 0)
            t = np.where(m, fa / np.where(m, fa - fb, 1), 0)
            q = np.array(c, float) + 0
            P[m] += q
            P[m, a] += t[m]
            z += m
    P = (idx + P / z[:, None]) * h + lo
    Q = []
    for a in range(3):
        b, c = (a + 1) % 3, (a + 2) % 3
        s0 = [slice(None)] * 3
        s1 = [slice(None)] * 3
        s0[a], s1[a] = slice(0, -1), slice(1, None)
        w = np.argwhere(innen[tuple(s0)] != innen[tuple(s1)])
        w = w[(w[:, b] > 0) & (w[:, c] > 0) & (w[:, b] < n[b]) & (w[:, c] < n[c])]
        vor = innen[tuple(w.T)]
        eb, ec = np.eye(3, dtype=int)[b], np.eye(3, dtype=int)[c]
        q = np.stack([nr[tuple((w - eb - ec).T)], nr[tuple((w - ec).T)], nr[tuple(w.T)], nr[tuple((w - eb).T)]], 1)
        q[~vor] = q[~vor][:, ::-1]
        Q.append(q)
    return P, np.concatenate(Q)


def baue_hand(h):
    """Netz der Hand im Raum der Waffe, dazu Farbe und Stoff je Fläche."""
    ketten = [kette(i, h.w[i]) for i in range(5)]
    alle = np.array([p for k in ketten for p in k[0]])
    lo = np.minimum(alle.min(0) - 0.022, (-0.052, -0.045, -0.12))
    hi = np.maximum(alle.max(0) + 0.022, (0.052, 0.034, 0.064))
    achsen = [np.arange(lo[a], hi[a] + RASTER, RASTER, dtype=np.float32) for a in range(3)]
    G = np.stack(np.meshgrid(*achsen, indexing="ij"), -1)
    F = hand_sdf(G, ketten)
    P, Q = oberflaeche(F, lo, RASTER)
    m = P[Q].mean(1).astype(np.float32)
    kappe = schutz(m) < 0.0008
    # Innenseite: Handfläche und Beugeseite der Finger aus Leder
    a, b, c = P[Q[:, 0]], P[Q[:, 1]], P[Q[:, 2]]
    n = np.cross(b - a, c - a)
    n /= np.linalg.norm(n, axis=1)[:, None] + 1e-12
    leder = (n[:, 1] < -0.2) & (m[:, 2] < 0.005)
    for i, k in enumerate(ketten):
        for j in range(3):
            nah = kaps(m, k[0][j], k[0][j + 1], k[1][j], k[1][j + 1]) < 0.0015
            d = np.array(k[0][j + 1] - k[0][j])
            oben = np.cross(np.array((1.0, 0, 0)), d)
            oben *= np.sign(oben[1]) if j == 0 and abs(oben[1]) > 1e-6 else 1
            oben /= np.linalg.norm(oben) + 1e-9
            leder = np.where(nah, (n @ oben) < -0.1, leder) if i < 4 else np.where(nah, n[:, 1] < 0.1, leder)
    stoff = np.where(kappe, NAMEN.index("poly"), np.where(leder, NAMEN.index("leder"), NAMEN.index("stoff")))
    farben = np.empty((len(Q), 3))
    farben[:] = _linear(0x3B3D38)
    farben[leder] = _linear(0x2B2521)
    farben[kappe] = _linear(0x1F2022)
    riegel = (m[:, 2] > 0.0125) & (m[:, 2] < 0.034)
    farben[riegel] = _linear(0x232423)
    if h.s < 0:
        P = P * (-1, 1, 1)
        Q = Q[:, ::-1]
    W = np.array(h.R)
    return P @ W.T + np.array(h.ort), Q, farben, stoff


def baue_aermel(h, ellbogen, bogen, farbe=0x4B4E3E, weiter=0.012):
    """Ärmel vom Bund zum Ellbogen mit Falten. weiter = so viel dicker ist er am Ellbogen."""
    start = np.array(h.welt(Vector((0, 0, 0.040))))
    weg = np.array(h.R @ Vector((0, 0, 1)))
    ende = np.array(ellbogen)
    n, m, L = 72, 64, np.linalg.norm(ende - start)
    P = []
    seite0 = np.array(h.R @ Vector((1, 0, 0)))
    for i in range(m):
        t = i / (m - 1)
        # Bogen: erst in Verlängerung der Hand, dann zum Ellbogen
        p0, p1, p2 = start, start + weg * L * bogen, ende
        mitte = (1 - t) ** 2 * p0 + 2 * t * (1 - t) * p1 + t * t * p2
        tang = 2 * (1 - t) * (p1 - p0) + 2 * t * (p2 - p1)
        tang /= np.linalg.norm(tang)
        u = seite0 - tang * (seite0 @ tang)
        u /= np.linalg.norm(u)
        v = np.cross(tang, u)
        s = t * L
        saum = 0.0025 * float(stufe(0.0, 0.002, s) * stufe(0.016, 0.014, s))
        for k in range(n):
            a = k / n * math.tau
            grund = 0.0385 + weiter * t + saum
            # Stauchfalten vor allem innen am Bogen, sonst ruhiger Stoff
            innen_bogen = 0.35 + 0.65 * max(0.0, math.cos(a - 1.2))
            f = (0.0020 * math.sin(s * 150 + 2.6 * math.sin(a * 2 + 1.0) + 1.7 * math.sin(a * 3 + s * 20)) * innen_bogen
                 + 0.0018 * math.sin(s * 61 + a * 2 + 1.9 * math.sin(a + s * 9)) + 0.0011 * math.sin(s * 330 + 5 * math.sin(a + 0.6))) * float(stufe(0.014, 0.06, s))
            innen = -0.004 * (1 - min(1, s / 0.003)) if i == 0 else 0
            r = grund + f + innen
            P.append(mitte + (u * math.cos(a) * r + v * math.sin(a) * r * 0.9))
    Q = [(i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k) for i in range(m - 1) for k in range(n)]
    P, Q = np.array(P), np.array(Q)
    # Außenseite prüfen
    a, b, c = P[Q[n * 5, 0]], P[Q[n * 5, 1]], P[Q[n * 5, 2]]
    ring = P[5 * n:6 * n].mean(0)
    if np.cross(b - a, c - a) @ (a - ring) < 0:
        Q = Q[:, ::-1]
    return P, Q, np.tile(_linear(farbe), (len(Q), 1)), np.full(len(Q), NAMEN.index("stoff"))


def objekt(name, teile, anteil=0.16):
    P, Q, C, S, n = [], [], [], [], 0
    for p, q, c, s in teile:
        P.append(p)
        Q.append(q + n)
        C.append(c)
        S.append(s)
        n += len(p)
    P, Q = np.concatenate(P), np.concatenate(Q)
    netz = bpy.data.meshes.new(name)
    netz.from_pydata(np.stack([P[:, 0], -P[:, 2], P[:, 1]], 1).tolist(), [], Q.tolist())
    attribute_setzen(netz, np.concatenate(C), np.concatenate(S))
    netz.polygons.foreach_set("use_smooth", [True] * len(netz.polygons))
    o = bpy.data.objects.new(name, netz)
    bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    d = o.modifiers.new("d", "DECIMATE")
    d.ratio = anteil
    bpy.ops.object.modifier_apply(modifier="d")
    return o


def netzbaum(K, ohne=()):
    """Suchbaum über die Waffe in Godot-Koordinaten."""
    P = [Vector((x, z, -y)) for x, y, z in K.ecken]
    F = [f for f, g in zip(K.flaechen, K.fl_gruppe) if K.gruppen[g][0] not in ohne]
    return BVHTree.FromPolygons(P, F)


def eigene(name):
    """Datei waffe_<kennung>.py, wenn die Waffe eine hat."""
    datei = os.path.join(os.path.dirname(os.path.abspath(__file__)), f"waffe_{name}.py")
    return importlib.import_module(f"waffe_{name}") if os.path.exists(datei) else None


def handmasse(name):
    """Lage der Hände: Neigung des Griffs, Fingergrundgelenk, Abzug, linke Hand am Vorderschaft.
    kurz = Faustfeuerwaffe, siehe beidhaendig(). Dort je Hand Fingerrichtung, Richtung der Handfläche und Grundgelenk
    des Mittelfingers, dazu die Ziele der linken Fingerspitzen und beider Daumen."""
    masse = {
        "stechling": dict(kurz=True, rechts=((0.40, -0.12, -0.91), (-0.91, -0.02, -0.40), (0.034, -0.041, 0.008)), links=((0.48, -0.36, -0.80), (0.86, 0.0, 0.51), (-0.050, -0.062, -0.026)),
                          spitzen=[(0.040, y, -0.046 + k * 0.007) for k, y in enumerate((-0.054, -0.073, -0.091, -0.106))],
                          daumen=((-0.028, 0.006, -0.026), (-0.030, -0.011, -0.058)), abzug=(0.002, -0.021, -0.053), ellbogen=((0.17, -0.44, 0.38), (-0.28, -0.44, 0.36)), bogen=0.12),
        "grenzer": dict(neig=0.42),
    }
    lang = dict(kurz=False, patrone=False, offen=None, kn=0.010, hoch=-0.043, abzug=(0.002, -0.014, -0.046), vorn=(-0.016, -0.004, -0.295),
                ellbogen=((0.20, -0.26, 0.33), (-0.17, -0.34, 0.02)), bogen=0.35)
    return lang | (masse[name] if name in masse else eigene(name).HAND)


def haltungen(name, K):
    m = handmasse(name)
    baum = netzbaum(K)
    ohne_abzug = netzbaum(K, ("abzug",))
    if m["kurz"]:
        return beidhaendig(m, K, baum, ohne_abzug)
    # Rechte Hand am Griff: Grundgelenk des Mittelfingers rechts vorn am Griff
    neig, kn = m["neig"], m["kn"]
    R = richtung((0.36, -neig * 0.55 - 0.02, -0.93), (-0.93, 0.05, -0.36))
    ort = Vector((0.038, m["hoch"], kn)) - R @ Vector((-0.0095, 0.003, -0.0955))
    r = Haltung(1, R, ort, [[0.06, 0.1, 0.1, 0.1], [0, 0.3, 0.3, 0.15], [-0.03, 0.3, 0.3, 0.15], [-0.07, 0.3, 0.3, 0.15], [-0.1, 0.0, 0.05, 0.05]])
    # So weit zur Waffe schieben, bis die Handfläche anliegt
    for _ in range(40):
        ballen = min(baum.find_nearest(r.welt(Vector(p)))[3] for p in ((-0.02, 0, -0.06), (0.0, 0, -0.06), (0.02, 0, -0.05), (-0.03, -0.004, -0.04)))
        if ballen < 0.0155:
            break
        r.ort += R @ Vector((0, -0.001, 0))
    greife(r, ohne_abzug, (1, 2, 3, 4))
    zeige(r, 0, m["abzug"])
    # Linke Hand unter den Handschutz
    R = richtung((0.46, 0.20, -0.86), (0.55, 0.83, 0.05))
    l = Haltung(-1, R, Vector(m["vorn"]) - R @ Vector((0, 0, -0.055)), [[0.03, 0.25, 0.3, 0.15], [0, 0.25, 0.3, 0.15], [-0.03, 0.25, 0.3, 0.15], [-0.07, 0.25, 0.3, 0.15], [0.15, 0, 0.05, 0.05]])
    schub = Vector((0.25, 1, 0)).normalized()
    for _ in range(60):
        nah = min(baum.find_nearest(l.welt(Vector((-p[0], p[1], p[2]))))[3] for p in ((-0.02, 0, -0.07), (0.0, 0, -0.06), (0.02, 0, -0.05), (-0.025, -0.006, -0.04), (0, 0, -0.03)))
        if nah < 0.0155:
            break
        l.ort += schub * 0.001
    greife(l, baum)
    return r, l


def marke(name, h, ort=None):
    """Leeres Objekt am Handgelenk oder an ort, umgerechnet aus den Achsen von Godot."""
    A = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))
    o = bpy.data.objects.new(name, None)
    o.matrix_world = Matrix.Translation(A @ Vector(ort or h.ort)) @ (A @ h.R @ A.transposed()).to_4x4()
    bpy.context.scene.collection.objects.link(o)


def baue(name, textur, proben, ziel, figur=False):
    leeren()
    K = getattr(eigene(name) or waffen, name)()
    r, l = haltungen(name, K)
    ellbogen, bogen = (handmasse(name)[k] for k in ("ellbogen", "bogen"))
    # Zu starker Bogen hebt den Ärmel beim Zielen ins Bild
    haende = {"rechts": (r, ellbogen[0]), "links": (l, ellbogen[1])}
    if handmasse(name)["patrone"] and not figur:
        haende[MIT_PATRONE] = (Haltung(-1, l.R, l.ort, ZANGE), ellbogen[1])
    haelt = handmasse(name)["offen"]
    if haelt is not None and not figur:
        haende[OFFEN] = (Haltung(1, r.R, r.ort, [r.w[i] if i in haelt else LOCKER[i] for i in range(5)]), ellbogen[0])
    kurz = handmasse(name)["kurz"]
    schreibe(name, haende, bogen, textur, proben, ziel, figur, lose=kurz and not figur, weiter=0.0 if kurz else 0.012)


def schreibe(name, haende, bogen, textur, proben, ziel, figur=False, lose=False, weiter=0.012):
    """Hände formen, backen und ausgeben. haende: Name -> (Haltung, Ort des Ellbogens)

    Mit lose werden die Ärmel eigene Teile „aermel_rechts“ und „aermel_links“ mit den Marken gelenk_… und ellbogen_…,
    damit sich die Handgelenke bewegen können. Die Zweithände teilen sich den Ärmel mit den ersten.
    """
    objekte = []
    for n, (h, ellbogen) in haende.items():
        if lose:
            objekte.append(objekt(n, [baue_hand(h)]))
            if n not in VERSATZ:
                objekte.append(objekt("aermel_" + n, [baue_aermel(h, ellbogen, bogen, weiter=weiter)], 0.4))
        else:
            objekte.append(objekt(n, [baue_hand(h)], 0.045) if figur else objekt(n, [baue_hand(h), baue_aermel(h, ellbogen, bogen, weiter=weiter)]))
        if n in VERSATZ:
            objekte[-1].data.transform(Matrix.Translation((VERSATZ[n], 0, 0)))
    namen = [o.name for o in objekte]
    # Alle zusammen auf eine UV-Karte backen und danach wieder trennen
    for w, o in enumerate(objekte):
        a = o.data.attributes.new("seite", "INT", "FACE")
        a.data.foreach_set("value", [w] * len(o.data.polygons))
    bpy.ops.object.select_all(action="DESELECT")
    for o in objekte:
        o.select_set(True)
    ganz = objekte[0]
    bpy.context.view_layer.objects.active = ganz
    if len(objekte) > 1:
        bpy.ops.object.join()
    auspacken(ganz, winkel=60, rand=0.003)
    datei = f"figurhaende_{name}" if figur else f"haende_{name}"
    backen(ganz, datei, textur, proben)
    import bmesh
    seite = np.empty(len(ganz.data.polygons), np.int32)
    ganz.data.attributes["seite"].data.foreach_get("value", seite)
    teile = [ganz]
    for n in namen[1:]:
        o = ganz.copy()
        o.data = ganz.data.copy()
        o.name = n
        bpy.context.scene.collection.objects.link(o)
        teile.append(o)
    for w, o in enumerate(teile):
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.faces[j] for j in np.nonzero(seite != w)[0]], context="FACES")
        bmesh.ops.triangulate(bm, faces=bm.faces)
        bm.to_mesh(o.data)
        bm.free()
        for a in ("farbe", "werte", "mehr", "seite"):
            o.data.attributes.remove(o.data.attributes[a])
        if o.name in VERSATZ:
            o.data.transform(Matrix.Translation((-VERSATZ[o.name], 0, 0)))
        print(o.name, len(o.data.polygons), "Dreiecke")
    if figur:
        for n, (h, _) in haende.items():
            marke("gelenk_" + n, h)
    if lose:
        for n, (h, ellbogen) in haende.items():
            if n not in VERSATZ:
                marke("gelenk_" + n, h)
                marke("ellbogen_" + n, h, ellbogen)
    ausgeben(os.path.abspath(f"{ziel}/{datei}.glb"))


if __name__ == "__main__":
    wert = lambda n, v: next((a.split("=")[1] for a in sys.argv if a.startswith(f"--{n}=")), v)
    for name in [a for a in sys.argv[1:] if not a.startswith("--")] or ["stechling", "grenzer"]:
        figur = "--figur" in sys.argv
        baue(name, int(wert("textur", 512 if figur else 2048)), int(wert("proben", 16)), wert("ziel", os.path.join(ZIEL, "../figur") if figur else ZIEL), figur)
