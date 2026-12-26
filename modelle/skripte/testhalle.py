"""Testhalle: links fünf Schießbahnen bis 50 m, rechts ein Bewegungsparcours.

Aufruf:  python3 modelle/skripte/testhalle.py
Angaben in Metern: x = rechts, y = oben, v = nach vorn (in Godot -Z). Die Schützen stehen bei v = 0.
Sichtbare Teile werden je Werkstoff zu einem Netz zusammengefasst, Kollision sind eigene einfache
Körper mit der Endung -convcolonly, die Godot beim Import übernimmt.
"""
import math
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from baukasten import ZEICHEN, _knoten, _linear, ausgeben, eck, leeren, runden, einruecken, flaeche  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.geometry import tessellate_polygon  # noqa: E402

HIER = os.path.dirname(os.path.abspath(__file__))
TEX = os.path.join(HIER, "../texturen")
ZIEL = os.path.join(HIER, "../../spiel/karten/testhalle/testhalle.glb")

# Name: (Textur, Farbe, Kachelgröße in m, Rauheit-Faktor)
STOFFE = {
    "boden": ("beton", 0xB9B9B4, 3.0),
    "wand": ("beton", 0xF2F2EC, 3.2),
    "sperrholz": ("holz", 0xFFE2B8, 1.3),
    "kantholz": ("holz", 0xE0C49C, 0.7),
    "stahl": ("metall", 0x6C7075, 1.2),
    "stahl_blau": ("metall", 0x34506B, 1.2),
    "gummi": ("polymer", 0x3A3B3D, 0.8),
    "akustik": ("polymer", 0x55585C, 0.6),
    "gelb": ("polymer", 0xF0B428, 1.0),
    "weiss": ("polymer", 0xFFFFFF, 1.0),
    "leuchte": (None, 0xFFF4E2, 1.0),
}
X0, X1, V0, V1, HOCH = -11.0, 11.0, -9.0, 53.0, 5.5
TRENNWAND = 3.2
BAHNEN = [-9.5, -6.8, -4.1, -1.4, 1.3]
ENTFERNUNGEN = [10, 15, 25, 35, 50]


class Halle:
    def __init__(self):
        self.netze = {n: ([], []) for n in STOFFE}
        self.kollision = []

    def _teil(self, stoff, P, F):
        """P in (x, y, v). Flächen nach außen drehen und ablegen."""
        vol = 0.0
        for f in F:
            a = Vector(P[f[0]])
            for i in range(1, len(f) - 1):
                vol += a.dot(Vector(P[f[i]]).cross(Vector(P[f[i + 1]])))
        if vol > 0:
            F = [tuple(reversed(f)) for f in F]
        ecken, flaechen = self.netze[stoff]
        n = len(ecken)
        ecken += [(p[0], p[2], p[1]) for p in P]
        flaechen += [tuple(i + n for i in f) for f in F]

    def _auszug(self, stoff, umriss, t0, t1, abb, fase):
        p = umriss if flaeche(umriss) > 0 else umriss[::-1]
        r = runden(p)
        n = len(r)
        lagen = [(einruecken(r, fase), t0), (r, t0 + fase), (r, t1 - fase), (einruecken(r, fase), t1)] if fase else [(r, t0), (r, t1)]
        P = [abb(a, b, t) for q, t in lagen for a, b in q]
        F = [(l * n + i, l * n + (i + 1) % n, (l + 1) * n + (i + 1) % n, (l + 1) * n + i) for l in range(len(lagen) - 1) for i in range(n)]
        for s, l in ((0, 0), (1, len(lagen) - 1)):
            for d in tessellate_polygon([[Vector((a, b, 0)) for a, b in lagen[l][0]]]):
                q = lagen[l][0]
                fl = sum(q[d[i]][0] * q[d[(i + 1) % 3]][1] - q[d[(i + 1) % 3]][0] * q[d[i]][1] for i in range(3))
                d = d if (fl > 0) == (s == 1) else tuple(reversed(d))
                F.append(tuple(l * n + i for i in d))
        self._teil(stoff, P, F)

    def kiste(self, stoff, x0, x1, y0, y1, v0, v1, fase=0.01, fest=True):
        f = min(fase, (x1 - x0) * 0.3, (y1 - y0) * 0.3, (v1 - v0) * 0.3)
        self._auszug(stoff, eck(v0, v1, y0, y1), x0, x1, lambda a, b, t: (t, b, a), f)
        if fest:
            self.koll([(x, y, v) for x in (x0, x1) for y in (y0, y1) for v in (v0, v1)])

    def profil(self, stoff, p, x0, x1, fase=0.01, fest=True):
        """Seitenansicht [(v, y)] über die Breite x0..x1, muss konvex sein, wenn fest."""
        self._auszug(stoff, p, x0, x1, lambda a, b, t: (t, b, a), fase)
        if fest:
            self.koll([(x, q[1], q[0]) for x in (x0, x1) for q in p])

    def rohr(self, stoff, a, b, r, seg=12):
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        u = d.orthogonal().normalized()
        w = d.cross(u)
        ring = lambda m, q: [tuple(m + (u * math.cos(i / seg * math.tau) + w * math.sin(i / seg * math.tau)) * q) for i in range(seg)]
        P = ring(a, r) + ring(b, r)
        F = [(i, (i + 1) % seg, seg + (i + 1) % seg, seg + i) for i in range(seg)] + [tuple(reversed(range(seg))), tuple(range(seg, 2 * seg))]
        self._teil(stoff, P, F)

    def koll(self, punkte):
        self.kollision.append([(x, v, y) for x, y, v in punkte])

    def flaeche(self, stoff, p, n):
        """Einzelne Fläche mit Blickrichtung n (x, y, v)."""
        a, b, c = (Vector((q[0], q[2], q[1])) for q in p[:3])
        if (b - a).cross(c - a).dot(Vector((n[0], n[2], n[1]))) < 0:
            p = p[::-1]
        ecken, flaechen = self.netze[stoff]
        k = len(ecken)
        ecken += [(q[0], q[2], q[1]) for q in p]
        flaechen.append(tuple(range(k, k + len(p))))

    def schrift(self, stoff, text, x, y, v, h, liegend=False):
        """Mittig gesetzt, lesbar für jemanden, der nach vorn schaut. Liegend = auf dem Boden."""
        e, d = h / 6, h * 0.055
        breite = sum(3.6 if z in "I.1" else 5 for z in text) * e - e
        x0 = x - breite / 2
        for z in text.upper():
            for zug in ZEICHEN.get(z, "").split("|"):
                p = [(int(a[0]) * e * 0.9, int(a[1]) * e) for a in zug.split()]
                for a, b in zip(p, p[1:]):
                    dx, dy = b[0] - a[0], b[1] - a[1]
                    l = math.hypot(dx, dy)
                    dx, dy = dx * d / l, dy * d / l
                    q = [(a[0] - dx - dy, a[1] - dy + dx), (a[0] - dx + dy, a[1] - dy - dx), (b[0] + dx + dy, b[1] + dy - dx), (b[0] + dx - dy, b[1] + dy + dx)]
                    if liegend:
                        self.flaeche(stoff, [(x0 + s, y, v + t) for s, t in q], (0, 1, 0))
                    else:
                        self.flaeche(stoff, [(x0 + s, y + t, v) for s, t in q], (0, 0, -1))
            x0 += e * (3.6 if z in "I.1" else 5)


def baue():
    H = Halle()
    k = H.kiste
    # ----- Hülle -----
    for i, v in enumerate(np.arange(V0, V1, 6.2)):  # Bodenplatten mit Fugen
        for x0, x1 in ((X0, -3.9), (-3.9, TRENNWAND), (TRENNWAND, X1)):
            k("boden", x0 + 0.004, x1 - 0.004, -0.2, 0, v + 0.004, min(v + 6.2, V1) - 0.004, fase=0.006, fest=False)
    H.koll([(x, y, v) for x in (X0 - 1, X1 + 1) for y in (-1, 0) for v in (V0 - 1, V1 + 1)])
    k("wand", X0 - 0.3, X0, 0, HOCH, V0 - 0.3, V1 + 0.3)
    k("wand", X1, X1 + 0.3, 0, HOCH, V0 - 0.3, V1 + 0.3)
    k("wand", X0, X1, 0, HOCH, V0 - 0.3, V0)
    k("wand", X0, X1, 0, HOCH, V1, V1 + 0.3)
    k("wand", X0 - 0.3, X1 + 0.3, HOCH, HOCH + 0.3, V0 - 0.3, V1 + 0.3)
    k("wand", TRENNWAND - 0.12, TRENNWAND + 0.12, 0, HOCH, 2.0, V1)
    for v in np.arange(V0 + 3.1, V1, 6.2):  # Stützen und Deckenträger
        for x in (X0 + 0.14, X1 - 0.14):
            k("wand", x - 0.14, x + 0.14, 0, HOCH, v - 0.2, v + 0.2)
        k("stahl", X0, X1, HOCH - 0.34, HOCH - 0.31, v - 0.13, v + 0.13, fase=0.004, fest=False)
        k("stahl", X0, X1, HOCH - 0.31, HOCH - 0.02, v - 0.012, v + 0.012, fase=0.004, fest=False)
        k("stahl", X0, X1, HOCH - 0.03, HOCH, v - 0.13, v + 0.13, fase=0.004, fest=False)
    for x0, x1, v0, v1 in ((X0, X0 + 0.02, V0, V1), (X1 - 0.02, X1, V0, V1), (X0, X1, V0, V0 + 0.02)):  # Sockelstreifen
        k("stahl_blau", x0, x1, 0, 1.1, v0, v1, fase=0.003, fest=False)
    for x in (-8.5, 7.4):  # Rohre unter der Decke
        H.rohr("stahl", (x, HOCH - 0.5, V0), (x, HOCH - 0.5, V1), 0.07, 16)
        H.rohr("stahl", (x + 0.22, HOCH - 0.47, V0), (x + 0.22, HOCH - 0.47, V1), 0.035)

    # ----- Schützenstände -----
    grenzen = [X0] + [(a + b) / 2 for a, b in zip(BAHNEN, BAHNEN[1:])] + [2.65]
    for x in grenzen[1:]:
        k("akustik", x - 0.045, x + 0.045, 0.12, 2.2, -0.9, 1.0, fase=0.008)
        for v in (-0.9, 1.0):
            k("stahl", x - 0.055, x + 0.055, 0, 2.26, v - 0.05, v + 0.05, fase=0.006, fest=False)
        k("stahl", x - 0.055, x + 0.055, 2.2, 2.26, -0.9, 1.0, fase=0.006, fest=False)
    for i, (x0, x1) in enumerate(zip(grenzen, grenzen[1:])):
        k("sperrholz", x0 + 0.05, x1 - 0.05, 0.96, 1.0, 0.35, 0.95, fase=0.006)
        k("gummi", x0 + 0.35, x1 - 0.35, 1.0, 1.006, 0.42, 0.9, fase=0.002, fest=False)
        k("stahl", x0 + 0.05, x1 - 0.05, 0.86, 0.96, 0.86, 0.92, fase=0.004, fest=False)
        k("akustik", x0 + 0.05, x1 - 0.05, 0.0, 0.86, 0.87, 0.91, fase=0.006)
        k("stahl_blau", x0 + 0.05, x1 - 0.05, 2.62, 3.12, 0.95, 0.99, fase=0.006)
        H.schrift("weiss", str(i + 1), BAHNEN[i], 2.71, 0.948, 0.32)
        for q in (x0 + 0.05, x1 - 0.05):
            k("stahl", q - 0.03, q + 0.03, 2.2, HOCH, 0.94, 1.0, fase=0.004, fest=False)
        k("gelb", x0 + 0.05, x1 - 0.05, 0.0, 0.004, -0.95, -0.85, fase=0, fest=False)
    # Entfernungen: Linie am Boden, Schild an der Trennwand und an der Außenwand
    for m in ENTFERNUNGEN:
        k("gelb", X0 + 0.05, TRENNWAND - 0.15, 0, 0.004, m - 0.05, m + 0.05, fase=0, fest=False)
        H.schrift("gelb", f"{m} M", -0.05, 0.005, m - 0.75, 0.55, liegend=True)
        H.schrift("gelb", f"{m} M", -8.15, 0.005, m - 0.75, 0.55, liegend=True)
    # Deckenblenden gegen hohe Schüsse
    for v in (8, 18, 29, 40):
        k("sperrholz", X0 + 0.3, TRENNWAND - 0.15, 4.15, HOCH - 0.36, v - 0.04, v + 0.04, fase=0.006)
        k("stahl", X0 + 0.3, TRENNWAND - 0.15, 4.09, 4.15, v - 0.06, v + 0.06, fase=0.006, fest=False)
    # Kugelfang: Gummiblöcke in Stahlrahmen, davor ein Granulathang
    for r in range(9):
        for c in range(24):
            x0 = X0 + 0.1 + c * 0.583 + (0.29 if r % 2 else 0)
            x1 = min(x0 + 0.575, TRENNWAND - 0.14)
            if x1 - x0 > 0.08:
                k("gummi", x0, x1, 0.5 + r * 0.4, 0.893 + r * 0.4, 51.6, 52.0, fase=0.012, fest=False)
    H.koll([(x, y, v) for x in (X0, TRENNWAND) for y in (0, 4.1) for v in (51.6, V1)])
    H.profil("gummi", [(50.8, 0), (52, 0), (52, 0.9)], X0 + 0.02, TRENNWAND - 0.13, fase=0.004)
    k("stahl", X0, TRENNWAND - 0.12, 4.1, 4.25, 51.5, 52.1, fase=0.01)
    for x in np.linspace(X0 + 0.08, TRENNWAND - 0.2, 6):
        k("stahl", x - 0.06, x + 0.06, 0, 4.1, 51.5, 51.58, fase=0.006)

    # ----- Wartebereich hinten -----
    for x in (-8.5, -5.0, -1.5):
        k("sperrholz", x - 1.0, x + 1.0, 0.42, 0.47, -8.6, -8.2, fase=0.008)
        for q in (x - 0.8, x + 0.8):
            k("stahl", q - 0.03, q + 0.03, 0, 0.42, -8.55, -8.25, fase=0.005)
    for i, x in enumerate((8.2, 9.0, 9.8, 10.6)):  # Spinde
        k("stahl_blau", x - 0.39, x + 0.39, 0.05, 1.95, -8.95, -8.4, fase=0.01)
        k("stahl", x + 0.24, x + 0.27, 0.95, 1.1, -8.4, -8.37, fase=0.004, fest=False)
        for s in range(4):
            k("stahl", x - 0.16, x + 0.16, 1.62 + s * 0.05, 1.632 + s * 0.05, -8.405, -8.395, fase=0, fest=False)

    # ----- Parcours -----
    p0, p1 = TRENNWAND + 0.12, X1 - 0.28
    m = (p0 + p1) / 2
    k("gelb", p0, p1, 0, 0.004, 1.95, 2.05, fase=0, fest=False)
    H.schrift("gelb", "PARCOURS", m, 0.005, 0.7, 0.7, liegend=True)
    # Treppe hinauf, Podest, Rampe hinunter
    for s in range(10):
        k("sperrholz", p0, m + 0.6, s * 0.18, (s + 1) * 0.18 - 0.002, 4.0 + s * 0.29, 6.9, fase=0.006)
    k("sperrholz", p0, m + 0.6, 0, 1.8, 6.9, 9.4, fase=0.008)
    H.profil("sperrholz", [(9.4, 0), (15.4, 0), (9.4, 1.8)], p0, m + 0.6, fase=0.002)
    for v in (4.1, 6.9, 9.4):
        y = 0 if v < 5 else 1.8
        H.rohr("stahl", (m + 0.55, y, v), (m + 0.55, y + 1.0, v), 0.022)
    H.rohr("stahl", (m + 0.55, 1.0, 4.1), (m + 0.55, 2.8, 6.9), 0.022)
    H.rohr("stahl", (m + 0.55, 2.8, 6.9), (m + 0.55, 2.8, 9.4), 0.022)
    # Daneben: Kanten in vier Höhen zum Klettern
    for y, v in ((0.6, 4.6), (1.0, 7.2), (1.4, 9.8), (1.9, 12.4)):
        k("kantholz", m + 0.95, p1, 0, y - 0.05, v + 0.03, v + 1.17, fase=0.01, fest=False)
        k("sperrholz", m + 0.9, p1, y - 0.05, y, v, v + 1.2, fase=0.008, fest=False)
        H.koll([(q, h, t) for q in (m + 0.9, p1) for h in (0, y) for t in (v, v + 1.2)])
        k("gelb", m + 0.95, p1 - 0.05, y - 0.04, y - 0.01, v - 0.004, v, fase=0, fest=False)
        H.schrift("weiss", f"{y:.1f}", (m + p1) / 2 + 0.4, y - 0.42, v + 0.028, 0.26)
    # Durchgänge: links geduckt (1,3 m), rechts liegend (0,75 m)
    for x0, x1, frei, text in ((p0, m - 0.1, 1.3, "DUCKEN"), (m + 0.1, p1, 0.75, "LIEGEN")):
        k("sperrholz", x0, x1, frei, frei + 0.12, 18.6, 21.6, fase=0.008)
        k("kantholz", x0, x0 + 0.12, 0, frei, 18.6, 21.6, fase=0.008)
        k("kantholz", x1 - 0.12, x1, 0, frei, 18.6, 21.6, fase=0.008)
        k("sperrholz", x0, x1, frei + 0.12, 2.6, 18.6, 18.66, fase=0.006)
        k("sperrholz", x0, x1, frei + 0.12, 2.6, 21.54, 21.6, fase=0.006)
        H.schrift("weiss", text, (x0 + x1) / 2, 1.75, 18.596, 0.34)
        k("gelb", x0, x1, frei, frei + 0.06, 18.59, 18.6, fase=0, fest=False)
    k("sperrholz", m - 0.1, m + 0.1, 0, 2.6, 18.6, 21.6, fase=0.006)
    # Sprungblöcke mit wachsendem Abstand
    v = 25.0
    for luecke in (1.6, 2.4, 3.2, 0):
        k("sperrholz", m - 1.5, m + 1.5, 0.95, 1.0, v, v + 1.6, fase=0.008, fest=False)
        k("kantholz", m - 1.42, m + 1.42, 0, 0.95, v + 0.06, v + 1.54, fase=0.01, fest=False)
        H.koll([(x, y, t) for x in (m - 1.5, m + 1.5) for y in (0, 1.0) for t in (v, v + 1.6)])
        k("gelb", m - 1.5, m + 1.5, 1.0, 1.003, v + 1.5, v + 1.58, fase=0, fest=False)
        v += 1.6 + luecke
    # Kisten als Deckung und Rutschbahn am Ende
    for x, y, t in ((p0 + 0.7, 0, 41.2), (p1 - 0.8, 0, 42.6), (p1 - 0.8, 1.0, 42.6), (m, 0, 43.8)):
        k("kantholz", x - 0.5, x + 0.5, y + 0.04, y + 0.98, t - 0.5, t + 0.5, fase=0.01, fest=False)
        for a in (-0.46, 0.46):
            for b in (0.04, 0.96):
                k("sperrholz", x - 0.52, x + 0.52, y + b - 0.04, y + b + 0.04, t + a - 0.06, t + a + 0.06, fase=0.006, fest=False)
            k("sperrholz", x + a - 0.06, x + a + 0.06, y, y + 1.0, t - 0.525, t + 0.525, fase=0.006, fest=False)
        H.koll([(q, h, s) for q in (x - 0.52, x + 0.52) for h in (y, y + 1.0) for s in (t - 0.52, t + 0.52)])

    # ----- Leuchten (die Lichter dazu stehen in testhalle.tscn) -----
    for x, v in LEUCHTEN:
        k("stahl", x - 0.75, x + 0.75, HOCH - 0.52, HOCH - 0.44, v - 0.16, v + 0.16, fase=0.01, fest=False)
        k("leuchte", x - 0.7, x + 0.7, HOCH - 0.535, HOCH - 0.515, v - 0.12, v + 0.12, fase=0.004, fest=False)
        for q in (x - 0.6, x + 0.6):
            H.rohr("stahl", (q, HOCH - 0.45, v), (q, HOCH, v), 0.008, 6)
    return H


LEUCHTEN = [(x, v) for v in (-5.5, 4.5, 13.5, 23.5, 34.5, 45.5) for x in (-7.2, -0.6)] + [(7.1, v) for v in (-5.5, 5.5, 16.5, 27.5, 38.5, 48.5)]


def stoff(name):
    textur, farbe, _ = STOFFE[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t = m.node_tree
    b = next(k for k in t.nodes if k.type == "BSDF_PRINCIPLED")
    ton = (*_linear(farbe), 1)
    if textur is None:
        b.inputs["Base Color"].default_value = ton
        b.inputs["Emission Color"].default_value = ton
        b.inputs["Emission Strength"].default_value = 6.0
        return m
    bild = {}
    for art in ("farbe", "normal", "orm"):
        k = t.nodes.new("ShaderNodeTexImage")
        k.image = bpy.data.images.load(os.path.abspath(f"{TEX}/{textur}_{art}.jpg"), check_existing=True)
        k.image.colorspace_settings.name = "sRGB" if art == "farbe" else "Non-Color"
        bild[art] = k.outputs[0]
    mal = _knoten(t, "ShaderNodeMix", 1.0, data_type="RGBA", blend_type="MULTIPLY")
    t.links.new(bild["farbe"], mal.inputs[6])
    mal.inputs[7].default_value = ton
    t.links.new(mal.outputs[2], b.inputs["Base Color"])
    teile = _knoten(t, "ShaderNodeSeparateColor", bild["orm"]).outputs
    t.links.new(teile[1], b.inputs["Roughness"])
    t.links.new(teile[2], b.inputs["Metallic"])
    t.links.new(_knoten(t, "ShaderNodeNormalMap", None, bild["normal"]).outputs[0], b.inputs["Normal"])
    return m


def ausrollen(netz, kachel):
    """UV aus der Hauptrichtung jeder Fläche, 1 Einheit = eine Kachel. Holz läuft längs der langen Seite."""
    uv = netz.uv_layers.new(name="UVMap").data
    for p in netz.polygons:
        n = np.abs(p.normal)
        a = int(np.argmax(n))
        for li in p.loop_indices:
            q = netz.vertices[netz.loops[li].vertex_index].co
            u = (q.y, q.z) if a == 0 else (q.x, q.z) if a == 1 else (q.x, q.y)
            uv[li].uv = (u[0] / kachel, u[1] / kachel)


if __name__ == "__main__":
    leeren()
    H = baue()
    szene = bpy.context.scene.collection
    for name, (P, F) in H.netze.items():
        netz = bpy.data.meshes.new(name)
        netz.from_pydata(P, [], F)
        ausrollen(netz, STOFFE[name][2])
        netz.materials.append(stoff(name))
        netz.polygons.foreach_set("use_smooth", [False] * len(F))
        o = bpy.data.objects.new(name, netz)
        o.modifiers.new("d", "TRIANGULATE")
        szene.objects.link(o)
        print(name, len(F))
    for i, punkte in enumerate(H.kollision):
        netz = bpy.data.meshes.new("k")
        import bmesh
        bm = bmesh.new()
        for q in punkte:
            bm.verts.new(q)
        bmesh.ops.convex_hull(bm, input=bm.verts)
        bm.to_mesh(netz)
        bm.free()
        szene.objects.link(bpy.data.objects.new(f"fest_{i:03d}-convcolonly", netz))
    print(len(H.kollision), "Kollisionskörper")
    ausgeben(os.path.abspath(ZIEL))
