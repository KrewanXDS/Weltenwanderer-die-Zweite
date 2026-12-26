"""Baukasten für Modelle in Blender (als Python-Modul `bpy`).

Gebaut wird in Millimetern mit den Achsen x = rechts, y = oben, v = nach vorn (Mündung).
Im fertigen glTF zeigt der Lauf nach -Z, so wie Godot "vorn" versteht. Maße dort in Metern.

Jedes Bauteil trägt Farbe und Werkstoff als Attribute am Netz. `fertig()` packt alles auf eine
gemeinsame UV-Karte, backt daraus mit Cycles drei PBR-Texturen (Farbe, Rauheit/Metall, Normale)
und schreibt eine .glb. Bewegliche Teile (Magazin, Schlitten ...) bleiben eigene Objekte mit Drehpunkt.

Umrisse und Bauteile folgen dem Waffen-Baukasten aus DerSigi/weltenwanderer-spiel (MIT).
"""
import math
import os

import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector
from mathutils.geometry import tessellate_polygon

# Farbe (sRGB), Rauheit, Metall, Griffmuster in mm (0 = glatt), Kantenabrieb 0..1, Körnung 0..1
STOFFE = {
    "stahl": (0x3C3D41, 0.44, 0.85, 0, 0.75, 0.5),
    "alu": (0x313336, 0.46, 0.55, 0, 0.6, 0.4),
    "blank": (0x9B9A96, 0.27, 1.0, 0, 0.2, 0.5),
    "poly": (0x2B2C2F, 0.60, 0.0, 0, 0.25, 0.8),
    "griff": (0x27282B, 0.70, 0.0, 2.3, 0.15, 0.6),
    "gummi": (0x1D1D1E, 0.86, 0.0, 0, 0.05, 0.9),
    "messing": (0xB98A3C, 0.27, 1.0, 0, 0.1, 0.4),
    "lack": (0xC8C8C4, 0.55, 0.0, 0, 0.0, 0.2),
    "loch": (0x050506, 0.95, 0.0, 0, 0.0, 0.0),
    "glut": (0x35D070, 0.40, 0.0, 0, 0.0, 0.0),
    "stoff": (0x4A4C42, 0.92, 0.0, 1.5, 0.1, 1.0),
    "leder": (0x2A2623, 0.72, 0.0, 0, 0.35, 1.0),
    "holz": (0x8A6A45, 0.70, 0.0, 0, 0.3, 1.0),
    "papier": (0xD9D3C2, 0.95, 0.0, 0, 0.0, 0.3),
    "visier": (0x1A2024, 0.10, 0.0, 0, 0.0, 0.1),
    "gewebe": (0x55543F, 0.95, 0.0, 0, 0.15, 1.0),
    "farbe": (0xB8372A, 0.50, 0.0, 0, 0.8, 0.8),
    "brueniert": (0x33363E, 0.27, 0.9, 0, 0.7, 0.4),
    "edel": (0x8F8D88, 0.30, 1.0, 0, 0.35, 0.5),
    "kupfer": (0xA85C34, 0.33, 1.0, 0, 0.1, 0.4),
    "nuss": (0x573520, 0.36, 0.0, 0, 0.12, 0.7),
    "fisch": (0x40271A, 0.55, 0.0, 1.7, 0.1, 0.5),
}
NAMEN = list(STOFFE)


def _linear(hexfarbe):
    c = np.array([(hexfarbe >> 16) & 255, (hexfarbe >> 8) & 255, hexfarbe & 255]) / 255
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


# ---------- Umrisse ----------
def eck(a0, a1, b0, b1, r=0):
    """Rechteck als Umriss [a, b, Rundung]."""
    return [(a0, b0, r), (a1, b0, r), (a1, b1, r), (a0, b1, r)]


def spiegel(p):
    """Rechte Hälfte (von unten nach oben) zu einem geschlossenen Querschnitt ergänzen."""
    return list(p) + [(-q[0], *q[1:]) for q in reversed(p) if abs(q[0]) > 1e-6]


def kreis(x, y, r, n=18):
    return [(x + math.cos(i / n * math.tau) * r, y + math.sin(i / n * math.tau) * r) for i in range(n)]


def achteck(b, u, o, f=10, g=None):
    g = f if g is None else g
    return [(-(b - f), u), (b - f, u), (b, u + f), (b, o - g), (b - g, o), (-(b - g), o), (-b, o - g), (-b, u + f)]


def flaeche(p):
    return sum(p[i][0] * p[(i + 1) % len(p)][1] - p[(i + 1) % len(p)][0] * p[i][1] for i in range(len(p))) / 2


def runden(p):
    """Ecken mit Rundung r ausrunden, Ergebnis sind reine 2D-Punkte."""
    out, n = [], len(p)
    for i, q in enumerate(p):
        x, y = q[0], q[1]
        r = q[2] if len(q) > 2 else 0
        a, b = p[i - 1], p[(i + 1) % n]
        if not r:
            out.append((x, y))
            continue
        ax, ay, bx, by = a[0] - x, a[1] - y, b[0] - x, b[1] - y
        la, lb = math.hypot(ax, ay), math.hypot(bx, by)
        ax, ay, bx, by = ax / la, ay / la, bx / lb, by / lb
        dreh = math.pi - math.acos(max(-1, min(1, ax * bx + ay * by)))
        if dreh < 0.05:
            out.append((x, y))
            continue
        t = min(r * math.tan(dreh / 2), la * 0.49, lb * 0.49)
        rr = t / math.tan(dreh / 2)
        mx, my = ax + bx, ay + by
        ml = math.hypot(mx, my) or 1
        d = math.hypot(t, rr)
        cx, cy = x + mx / ml * d, y + my / ml * d
        w0 = math.atan2(y + ay * t - cy, x + ax * t - cx)
        w1 = math.atan2(y + by * t - cy, x + bx * t - cx) - w0
        w1 = (w1 + math.pi) % math.tau - math.pi
        k = max(1, math.ceil(dreh / (0.8 if rr <= 1.6 else 0.3)))
        out += [(cx + math.cos(w0 + w1 * j / k) * rr, cy + math.sin(w0 + w1 * j / k) * rr) for j in range(k + 1)]
    return out


def einruecken(p, f):
    out, n = [], len(p)
    for i, (x, y) in enumerate(p):
        a, b = p[i - 1], p[(i + 1) % n]
        ux, uy, vx, vy = x - a[0], y - a[1], b[0] - x, b[1] - y
        lu, lv = math.hypot(ux, uy) or 1, math.hypot(vx, vy) or 1
        ux, uy, vx, vy = ux / lu, uy / lu, vx / lv, vy / lv
        s = f / max(0.35, 1 + ux * vx + uy * vy)
        out.append((x - (uy + vy) * s, y + (ux + vx) * s))
    return out


def linie(p, k=5):
    """Weiche Linie durch Stützpunkte (Catmull-Rom) mit k Zwischenschritten."""
    q = [np.array(a, float) for a in p]
    out = []
    for i in range(len(q) - 1):
        a, b, c, d = q[max(0, i - 1)], q[i], q[i + 1], q[min(len(q) - 1, i + 2)]
        for j in range(k):
            t = j / k
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t**2 + (3 * b - a - 3 * c + d) * t**3))
    return [tuple(a) for a in out] + [tuple(q[-1])]


# Strichschrift (Raster 4 x 6)
ZEICHEN = {
    "A": "00 26 40|12 32", "B": "00 06 36 45 44 33 03|33 42 41 30 00", "C": "45 36 16 05 01 10 30 41",
    "D": "00 06 26 44 42 20 00", "E": "40 00 06 46|03 33", "F": "00 06 46|03 33", "G": "45 36 16 05 01 10 30 41 43 23",
    "H": "00 06|40 46|03 43", "I": "20 26", "J": "01 10 20 31 36", "K": "00 06|46 03 40", "L": "06 00 40",
    "M": "00 06 23 46 40", "N": "00 06 40 46", "O": "10 01 05 16 36 45 41 30 10", "P": "00 06 36 45 44 33 03",
    "R": "00 06 36 45 44 33 03|23 40", "S": "01 10 30 41 42 33 13 04 05 16 36 45", "T": "20 26|06 46",
    "U": "06 01 10 30 41 46", "V": "06 20 46", "W": "06 10 24 30 46", "X": "00 46|06 40", "Y": "06 23 46|23 20",
    "Z": "06 46 00 40", "0": "10 01 05 16 36 45 41 30 10|01 45", "1": "05 16 10|00 20", "2": "05 16 36 45 44 00 40",
    "3": "05 16 36 45 44 33 13|33 42 41 30 10 01", "4": "30 36 02 42", "5": "46 06 03 33 42 41 30 10 01",
    "6": "45 36 16 05 01 10 30 41 42 33 03", "7": "06 46 10", "8": "13 04 05 16 36 45 44 33 13 02 01 10 30 41 42 33",
    "9": "01 10 30 41 45 36 16 05 04 13 43", "-": "13 33", ".": "20 21", "/": "00 46", "×": "11 35|15 31",
}


class Werkbank:
    """Sammelt Bauteile. Koordinaten im Aufruf immer (x, y, v) in mm."""

    def __init__(self):
        self.ecken, self.flaechen, self.fl_stoff, self.fl_farbe, self.fl_gruppe = [], [], [], [], []
        self.gruppen = [("", (0, 0, 0))]
        self._g = 0
        self._stapel = [Matrix()]
        self.glaeser, self.punkte = [], []

    # ----- Grundlage -----
    def teil(self, stoff, P, F, farbe=None, hell=1.0, offen=False, um=False, **_):
        """P = Ecken (x, y, v), F = Flächen als Indexlisten. Dreht die Flächen nach außen."""
        M = self._stapel[-1]
        X = [M @ Vector(p) for p in P]
        F = [f for f in F if len(set(f)) > 2]
        vol = 0.0
        for f in F:
            for i in range(1, len(f) - 1):
                vol += X[f[0]].dot(X[f[i]].cross(X[f[i + 1]]))
        # (x, y, v) ist ein linkshändiges System, deshalb ist "außen" hier negatives Volumen
        if (um if offen else vol > 0):
            F = [tuple(reversed(f)) for f in F]
        n0 = len(self.ecken)
        self.ecken += [(p.x / 1000, p.z / 1000, p.y / 1000) for p in X]  # Blender: y = vorn, z = oben
        c = _linear(STOFFE[stoff][0] if farbe is None else farbe) * hell
        for f in F:
            self.flaechen.append(tuple(i + n0 for i in f))
            self.fl_stoff.append(NAMEN.index(stoff))
            self.fl_farbe.append(tuple(np.clip(c, 0, 1)))
            self.fl_gruppe.append(self._g)

    def _auszug(self, stoff, umriss, t0, t1, abb, fase=0.5, enden=None, loecher=(), **o):
        f0, f1 = enden if enden else (fase, fase)
        P, F, kappen = [], [], ([], [])
        for i, p in enumerate([umriss, *loecher]):
            if (flaeche(p) > 0) != (i == 0):
                p = list(reversed(p))
            r = runden(p)
            n = len(r)
            lagen = ([(einruecken(r, f0), t0)] if f0 else []) + [(r, t0 + f0), (r, t1 - f1)] + ([(einruecken(r, f1), t1)] if f1 else [])
            start = len(P)
            for q, t in lagen:
                P += [abb(a, b, t) for a, b in q]
            for l in range(len(lagen) - 1):
                for k in range(n):
                    a, b = start + l * n + k, start + l * n + (k + 1) % n
                    F.append((a, b, b + n, a + n))
            kappen[0].append((lagen[0][0], start))
            kappen[1].append((lagen[-1][0], start + (len(lagen) - 1) * n))
        for s, kappe in enumerate(kappen):
            idx = [st + k for q, st in kappe for k in range(len(q))]
            pts = [pt for q, _ in kappe for pt in q]
            for d in tessellate_polygon([[Vector((a, b, 0)) for a, b in q] for q, _ in kappe]):
                fl = sum(pts[d[i]][0] * pts[d[(i + 1) % 3]][1] - pts[d[(i + 1) % 3]][0] * pts[d[i]][1] for i in range(3))
                d = d if (fl > 0) == (s == 1) else tuple(reversed(d))
                F.append(tuple(idx[i] for i in d))
        self.teil(stoff, P, F, **o)

    # ----- Bauteile -----
    def platte(self, s, p, b, x=0, **o):
        """Seitenprofil [(v, y, r)], Breite b um x."""
        self._auszug(s, p, x - b / 2, x + b / 2, lambda a, c, t: (t, c, a), **o)

    def strang(self, s, p, v0, v1, **o):
        """Querschnitt [(x, y, r)] von v0 bis v1."""
        self._auszug(s, p, v0, v1, lambda a, c, t: (a, c, t), **o)

    def deckel(self, s, p, y0, y1, **o):
        """Draufsicht [(x, v, r)] von y0 bis y1."""
        self._auszug(s, p, y0, y1, lambda a, c, t: (a, t, c), **o)

    def kasten(self, s, x, y, v, b, h, l, fase=0.5, r=None, **o):
        self.platte(s, eck(v - l / 2, v + l / 2, y - h / 2, y + h / 2, min(fase, h * 0.3, l * 0.3) if r is None else r), b, x=x, fase=min(fase, b * 0.3), **o)

    def dreh(self, s, profil, x=0, y=0, v=0, achse="v", seg=28, zu=False, rf=None, **o):
        """Drehteil aus [(Lage, Radius)] entlang achse ('v', '-v', 'x', '-x', 'y', '-y')."""
        vz, ax, n = (-1 if achse[0] == "-" else 1), achse[-1], len(profil)
        P, F = [], []
        for a, r0 in profil:
            for k in range(seg):
                w = k / seg * math.tau
                r = rf(a, w, r0) if rf else r0
                c, d, q = math.cos(w) * r, math.sin(w) * r, a * vz
                P.append((x + c, y + d, v + q) if ax == "v" else (x + q, y + d, v + c) if ax == "x" else (x + c, y + q, v + d))
        for i in range(n if zu else n - 1):
            j = (i + 1) % n
            for k in range(seg):
                m = (k + 1) % seg
                f = [i * seg + k] + ([i * seg + m] if profil[i][1] > 1e-6 else []) + [j * seg + m] + ([j * seg + k] if profil[j][1] > 1e-6 else [])
                if profil[i][1] > 1e-6 or profil[j][1] > 1e-6:
                    F.append(tuple(f))
        # Mittelpunkte zusammenlegen, damit offene Fächer geschlossen sind
        for i, (_, r0) in enumerate(profil):
            if r0 <= 1e-6:
                F = [tuple(i * seg if i * seg <= q < (i + 1) * seg else q for q in f) for f in F]
        self.teil(s, P, F, **o)

    def bolzen(self, s, x, y, v, r, l, achse="x", fase=None, **o):
        f, h = min(0.5, r * 0.25) if fase is None else fase, l / 2
        self.dreh(s, [(-h, 0), (-h, r - f), (-h + f, r), (h - f, r), (h, r - f), (h, 0)], x=x, y=y, v=v, achse=achse, **{"seg": 12 if r < 3 else 20 if r < 7 else 32, **o})

    def rohr(self, s, v0, v1, ra, ri, fase=0.5, **o):
        self.dreh(s, [(v0, ri), (v0, ra - fase), (v0 + fase, ra), (v1 - fase, ra), (v1, ra - fase), (v1, ri)], zu=True, **o)

    def schraube(self, x, y, v, r, achse, art="inbus", h=0.9, stoff="stahl", w=0.5, **o):
        if art == "inbus":
            ri = r * 0.5
            self.dreh(stoff, [(-1, 0), (-1, r), (h - 0.4, r), (h, r - 0.4), (h, ri), (h - 1.3, ri), (h - 1.3, 0)], x=x, y=y, v=v, achse=achse, seg=18, **o)
            self.bolzen("loch", x + (h - 1.2) * ((achse == "x") - (achse == "-x")), y + (h - 1.2) * ((achse == "y") - (achse == "-y")), v, ri * 0.93, 0.3, achse[-1], seg=6, fase=0)
            return
        self.dreh(stoff, [(-1, 0), (-1, r), (h - 0.35, r), (h, r - 0.45), (h, 0)], x=x, y=y, v=v, achse=achse, seg=18, **o)
        if art == "schlitz":
            d = (h - 0.05) * (-1 if achse[0] == "-" else 1)
            if achse[-1] == "x":
                self.lage(lambda: self.kasten("loch", 0, 0, 0, 0.3, r * 0.3, r * 1.5, fase=0), x=x + d, y=y, v=v, rx=w)
            else:
                self.lage(lambda: self.kasten("loch", 0, 0, 0, r * 0.3, 0.3, r * 1.5, fase=0), x=x, y=y + d, v=v, ry=w)

    def huelle(self, s, schnitte, n=28, fase=0.8, weich=0, form=None, **o):
        """Körper aus Querschnitten: dict(v, y, x, b Breite, t Tiefe, w Neigung in Grad, e Rundung 2 Ellipse .. 8 Kasten).

        form = Funktion (x, y, v) -> (x, y, v), die jede Ecke noch verschiebt."""
        q = [(c["v"], c["y"], c.get("x", 0), c["b"], c["t"], c.get("w", 0), c.get("e", 3)) for c in schnitte]
        q = linie(q, weich) if weich else q

        def ring(c, m=0, dv=0, dy=0):
            r, w, e = [], math.radians(c[5]), 2 / c[6]
            for i in range(n):
                ca, sa = math.cos(i / n * math.tau), math.sin(i / n * math.tau)
                px = math.copysign(abs(sa) ** e, sa) * (c[3] / 2 - m)
                pt = math.copysign(abs(ca) ** e, ca) * (c[4] / 2 - m)
                r.append((c[2] + px, c[1] + pt * math.sin(w) + dy, c[0] + pt * math.cos(w) + dv))
            return r

        def rand(c, d):
            dv, dy = c[0] - d[0], c[1] - d[1]
            l = math.hypot(dv, dy) or 1
            return ring(c, fase, dv / l * fase, dy / l * fase)

        R = [rand(q[0], q[1])] + [ring(c) for c in q] + [rand(q[-1], q[-2])]
        P = [form(*p) if form else p for r in R for p in r]
        F = [(l * n + i, l * n + (i + 1) % n, (l + 1) * n + (i + 1) % n, (l + 1) * n + i) for l in range(len(R) - 1) for i in range(n)]
        F += [tuple(reversed(range(n))), tuple(range((len(R) - 1) * n, len(R) * n))]
        self.teil(s, P, F, **o)

    def band(self, s, p, b, d, k=5, **o):
        """Blechstreifen entlang einer Linie in der Seitenansicht."""
        q = linie(p, k) if k else p
        l, r = [], []
        for i, c in enumerate(q):
            a, e = q[max(0, i - 1)], q[min(len(q) - 1, i + 1)]
            x, y = e[0] - a[0], e[1] - a[1]
            m, h = math.hypot(x, y), (c[2] if len(c) > 2 else d) / 2
            l.append((c[0] - y / m * h, c[1] + x / m * h))
            r.append((c[0] + y / m * h, c[1] - x / m * h))
        self.platte(s, l + r[::-1], b, **{"fase": min(0.6, d * 0.3), **o})

    def draht(self, s, p, r, k=6, seg=12, **o):
        """Rundstab mit Halbmesser r entlang der Punkte (x, y, v)."""
        q = [Vector(a) for a in linie(p, k)]
        P, u = [], None
        for i, c in enumerate(q):
            t = (q[min(len(q) - 1, i + 1)] - q[max(0, i - 1)]).normalized()
            u = (t.orthogonal() if u is None else u - t * u.dot(t)).normalized()
            w = t.cross(u)
            P += [tuple(c + (u * math.cos(j / seg * math.tau) + w * math.sin(j / seg * math.tau)) * r) for j in range(seg)]
        F = [(i * seg + j, i * seg + (j + 1) % seg, (i + 1) * seg + (j + 1) % seg, (i + 1) * seg + j) for i in range(len(q) - 1) for j in range(seg)]
        F += [tuple(reversed(range(seg))), tuple(range((len(q) - 1) * seg, len(q) * seg))]
        self.teil(s, P, F, **o)

    def mantel(self, s, q, v0, v1, d, loecher=None, fase=0.45, **o):
        """Rohrmantel aus einem Querschnitt, je Seite eine Platte mit Löchern [(v0, v1, s0, s1, r)]."""
        p = q if flaeche(q) > 0 else q[::-1]
        for i, a in enumerate(p):
            b = p[(i + 1) % len(p)]
            l = math.hypot(b[0] - a[0], b[1] - a[1])
            dx, dy = (b[0] - a[0]) / l, (b[1] - a[1]) / l
            nx, ny = dy, -dx
            L = [eck(s0 * l, s1 * l, a0, a1, r) for a0, a1, s0, s1, r in (loecher(i) if loecher else [])]
            self._auszug(s, eck(-fase * 0.85, l + fase * 0.85, v0, v1), -d, 0,
                         lambda m, z, t, a=a, dx=dx, dy=dy, nx=nx, ny=ny: (a[0] + dx * m + nx * t, a[1] + dy * m + ny * t, z), fase=fase, loecher=L, **o)

    def schiene(self, v0, v1, y, fuss=7, s="alu"):
        """Schiene mit Quernuten im 10-mm-Takt, y = Oberkante."""
        self.strang(s, [(-6.6, y - fuss), (6.6, y - fuss), (7.6, y - 3), (-7.6, y - 3)], v0, v1, fase=0.3)
        n = int((v1 - v0 + 5.2) // 10)
        rest = (v1 - v0 - (n * 10 - 5.2)) / 2
        quer = [(-6.2, y - 5), (6.2, y - 5), (7.8, y - 4.4), (10.4, y - 2.2), (8.2, y), (-8.2, y), (-10.4, y - 2.2), (-7.8, y - 4.4)]
        for i in range(n):
            self.strang(s, quer, v0 + rest + i * 10, v0 + rest + i * 10 + 4.8, fase=0.4)

    def schrift(self, text, seite, x, y, v, h, stoff="lack", hell=0.4, dick=0.13):
        """Beschriftung auf einer Seitenfläche, seite 1 = rechts, -1 = links."""
        e, d, X, v0, P, F = h / 6, dick * h / 2, seite * (x + 0.12), 0.0, [], []
        for z in text.upper():
            for zug in ZEICHEN.get(z, "").split("|"):
                p = [(v0 + int(a[0]) * e * 0.9, int(a[1]) * e) for a in zug.split()]
                for a, b in zip(p, p[1:]):
                    dx, dy = b[0] - a[0], b[1] - a[1]
                    l = math.hypot(dx, dy)
                    dx, dy = dx * d / l, dy * d / l
                    n = len(P)
                    # Betrachter rechts der Waffe hat "vorn" auf seiner rechten Seite
                    P += [(X, y + c[1], v + seite * c[0]) for c in
                          [(a[0] - dx - dy, a[1] - dy + dx), (a[0] - dx + dy, a[1] - dy - dx), (b[0] + dx + dy, b[1] + dy - dx), (b[0] + dx - dy, b[1] + dy + dx)]]
                    F.append((n, n + 1, n + 2, n + 3))
            v0 += e * (3.6 if z in "I.1" else 5)
        if F:
            self.teil(stoff, P, F, hell=hell, offen=True, um=False)

    # ----- Lage und Gruppen -----
    def lage(self, fn, x=0, y=0, v=0, rx=0, ry=0, rz=0):
        """Teile innerhalb von fn verschieben und drehen. rx > 0 hebt die Mündung."""
        M = Matrix.Translation((x, y, v)) @ Euler((-rx, -ry, rz)).to_matrix().to_4x4()
        self._stapel.append(self._stapel[-1] @ M)
        fn()
        self._stapel.pop()

    def beid(self, fn):
        fn(1)
        fn(-1)

    def gruppe(self, name, drehpunkt, fn):
        """Bewegliches Teil mit Drehpunkt (x, y, v). Maße in fn bleiben im Raum des ganzen Modells."""
        alt = self._g
        self.gruppen.append((name, drehpunkt))
        self._g = len(self.gruppen) - 1
        fn()
        self._g = alt

    def glas(self, x, y, v, b, h, farbe=0x8FB0C4, dicht=0.1, rund=False):
        self.glaeser.append((x, y, v, b, h, farbe, dicht, rund))

    def punkt(self, name, x, y, v):
        """Leerer Marker (Mündung, Visier, Auswurf) für das Spiel."""
        self.punkte.append((name, x, y, v))

    # ----- Fertigstellen -----
    def fertig(self, name, ziel, textur=2048, proben=24, kantenwinkel=50):
        return _fertigstellen(self, name, ziel, textur, proben, kantenwinkel)


def leeren():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.use_denoising = False
    s.render.bake.margin = 6
    return s


def _knoten(baum, art, *ein, **eig):
    """Knoten anlegen; ein = Werte oder Ausgänge für die Eingänge der Reihe nach."""
    k = baum.nodes.new(art)
    for n, w in eig.items():
        setattr(k, n, w)
    for i, w in enumerate(ein):
        if w is None:
            continue
        if isinstance(w, bpy.types.NodeSocket):
            baum.links.new(w, k.inputs[i])
        else:
            k.inputs[i].default_value = w
    return k


def _tarnmuster(t, ort, farbknoten):
    """Fleckmuster aus vier Tönen, wo das Attribut "farbe" Alpha 0 hat. Sonst bleibt die Farbe."""
    ton = farbknoten.outputs["Color"]
    for i, (faktor, grenze) in enumerate((((0.50, 0.55, 0.50), 0.53), ((1.75, 1.55, 1.30), 0.585), ((0.22, 0.23, 0.22), 0.625))):
        lage = _knoten(t, "ShaderNodeMapping", ort, (3.7 * i, 1.9 * i, 5.3 * i), None, (1.0, 1.0, 1.7)).outputs[0]
        fleck = _knoten(t, "ShaderNodeTexNoise", lage, None, 11 + 3 * i, 3).outputs[0]
        kante = _knoten(t, "ShaderNodeMapRange", fleck, grenze, grenze + 0.012, 0.0, 1.0).outputs[0]
        neu = _knoten(t, "ShaderNodeVectorMath", farbknoten.outputs["Color"], faktor, operation="MULTIPLY").outputs[0]
        misch = _knoten(t, "ShaderNodeMix", kante, data_type="RGBA")
        t.links.new(ton, misch.inputs[6])
        t.links.new(neu, misch.inputs[7])
        ton = misch.outputs[2]
    wahl = _knoten(t, "ShaderNodeMix", farbknoten.outputs["Alpha"], data_type="RGBA")
    t.links.new(ton, wahl.inputs[6])
    t.links.new(farbknoten.outputs["Color"], wahl.inputs[7])
    return wahl.outputs[2]


def _backmaterial():
    """Material, das aus den Attributen Farbe, Rauheit, Metall und Normale mit Abnutzung rechnet."""
    mat = bpy.data.materials.new("backen")
    mat.use_nodes = True
    t = mat.node_tree
    t.nodes.clear()
    rechne = lambda op, *a: _knoten(t, "ShaderNodeMath", *a, operation=op).outputs[0]
    attr = lambda n: _knoten(t, "ShaderNodeAttribute", attribute_name=n)
    farbknoten, werte, mehr = attr("farbe"), attr("werte"), attr("mehr")
    w = _knoten(t, "ShaderNodeSeparateColor", werte.outputs["Color"]).outputs  # Rauheit, Metall, Abrieb
    m = _knoten(t, "ShaderNodeSeparateColor", mehr.outputs["Color"]).outputs  # Körnung, Muster, Leuchten
    ort = _knoten(t, "ShaderNodeTexCoord").outputs["Object"]
    rausch = lambda sk, det=4: _knoten(t, "ShaderNodeTexNoise", ort, None, sk, det).outputs[0]
    fein, mittel, grob = rausch(900, 2), rausch(120), rausch(22)
    farbe = _tarnmuster(t, ort, farbknoten)
    ao = _knoten(t, "ShaderNodeAmbientOcclusion", None, 0.03, samples=8).outputs["AO"]
    eng = _knoten(t, "ShaderNodeAmbientOcclusion", None, 0.006, samples=8).outputs["AO"]
    # Kanten: Abweichung zwischen echter und abgerundeter Normale, nur außen (enge Verdeckung schließt Fugen aus)
    nrm = _knoten(t, "ShaderNodeNewGeometry").outputs["Normal"]
    rund = _knoten(t, "ShaderNodeBevel", 0.0011, samples=8).outputs[0]
    gleich = _knoten(t, "ShaderNodeVectorMath", nrm, rund, operation="DOT_PRODUCT").outputs["Value"]
    kante = rechne("SUBTRACT", 1.0, gleich)
    kante = _knoten(t, "ShaderNodeMapRange", kante, 0.02, 0.22, 0.0, 1.0).outputs[0]
    offen = _knoten(t, "ShaderNodeMapRange", eng, 0.55, 0.85, 0.0, 1.0).outputs[0]
    koernig = _knoten(t, "ShaderNodeMapRange", rechne("ADD", rechne("MULTIPLY", grob, 0.55), rechne("MULTIPLY", mittel, 0.55)), 0.46, 0.68, 0.0, 1.0).outputs[0]
    abrieb = rechne("MULTIPLY", rechne("MULTIPLY", kante, offen), rechne("MULTIPLY", koernig, w[2]))
    # Farbe: Grundton mit Schwankung, Staub in Fugen, blanke Kanten
    schwank = rechne("ADD", 0.72, rechne("MULTIPLY", rechne("ADD", grob, rechne("MULTIPLY", fein, m[0])), 0.36))
    ton = _knoten(t, "ShaderNodeVectorMath", farbe, operation="SCALE")
    t.links.new(schwank, ton.inputs["Scale"])
    blank = _knoten(t, "ShaderNodeMix", w[1], data_type="RGBA")
    heller = _knoten(t, "ShaderNodeVectorMath", farbe, (2.2, 2.2, 2.2), operation="MULTIPLY").outputs[0]
    t.links.new(heller, blank.inputs[6])
    blank.inputs[7].default_value = (0.36, 0.35, 0.33, 1)
    misch = _knoten(t, "ShaderNodeMix", abrieb, data_type="RGBA")
    t.links.new(ton.outputs[0], misch.inputs[6])
    t.links.new(blank.outputs[2], misch.inputs[7])
    # Rauheit und Metall
    rau = rechne("ADD", w[0], rechne("MULTIPLY", rechne("SUBTRACT", mittel, 0.5), 0.35))
    rau = rechne("MAXIMUM", 0.08, rechne("SUBTRACT", rau, rechne("MULTIPLY", abrieb, 0.14)))
    orm = _knoten(t, "ShaderNodeCombineColor", ao, rau, rechne("MAXIMUM", w[1], rechne("MULTIPLY", abrieb, w[1]))).outputs[0]
    # Relief: Körnung und Rautenmuster der Griffe
    teil = _knoten(t, "ShaderNodeSeparateXYZ", ort).outputs
    teilung = rechne("DIVIDE", 4.4429 / 0.001, rechne("MAXIMUM", rechne("MULTIPLY", m[1], 10.0), 0.1))
    welle = lambda a: rechne("COSINE", rechne("MULTIPLY", a, teilung))
    rauten = rechne("MULTIPLY", welle(teil[1]), welle(teil[2]))
    rauten = rechne("MULTIPLY", rauten, rechne("GREATER_THAN", m[1], 0.01))
    hoehe = rechne("ADD", rechne("MULTIPLY", rechne("MULTIPLY", fein, m[0]), 0.00006), rechne("MULTIPLY", rauten, 0.00022))
    relief = _knoten(t, "ShaderNodeBump", 1.0, 1.0)
    t.links.new(hoehe, relief.inputs["Height"])
    aus = t.nodes.new("ShaderNodeOutputMaterial")
    leucht = lambda f: _knoten(t, "ShaderNodeEmission", f).outputs[0]
    diffus = t.nodes.new("ShaderNodeBsdfDiffuse")
    t.links.new(relief.outputs[0], diffus.inputs["Normal"])
    glut = _knoten(t, "ShaderNodeVectorMath", farbe, operation="SCALE")
    t.links.new(m[2], glut.inputs["Scale"])
    wege = {"farbe": leucht(misch.outputs[2]), "orm": leucht(orm), "normal": diffus.outputs[0], "glut": leucht(glut.outputs[0])}
    return mat, t, aus, wege


def backen(obj, name, textur, proben, mit_glut=False, fein=None):
    """Backt die Texturen für obj (UVs vorhanden) und gibt das fertige glTF-Material zurück.

    fein = feineres Netz mit den Attributen. Seine Form landet dann als Normalen auf obj."""
    s = bpy.context.scene
    s.cycles.samples = proben
    mat, t, aus, wege = _backmaterial()
    ziel = t
    bpy.ops.object.select_all(action="DESELECT")
    if fein is not None:
        leer = bpy.data.materials.new("ziel")
        leer.use_nodes = True
        ziel = leer.node_tree
        fein.data.materials.clear()
        fein.data.materials.append(mat)
        fein.select_set(True)
    obj.data.materials.clear()
    obj.data.materials.append(mat if fein is None else leer)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    auswahl = {} if fein is None else {"use_selected_to_active": True, "cage_extrusion": 0.012, "max_ray_distance": 0.03}
    bilder = {}
    for art, quelle in wege.items():
        if art == "glut" and not mit_glut:
            continue
        g = textur if art != "glut" else textur // 4
        bild = bpy.data.images.new(f"{name}_{art}", g, g, alpha=False)
        bild.colorspace_settings.name = "sRGB" if art in ("farbe", "glut") else "Non-Color"
        k = ziel.nodes.new("ShaderNodeTexImage")
        k.image = bild
        ziel.nodes.active = k
        t.links.new(quelle, aus.inputs[0])
        s.cycles.samples = proben if art != "glut" else 1
        bpy.ops.object.bake(type="NORMAL" if art == "normal" else "EMIT", **auswahl)
        bilder[art] = bild
    fertig = bpy.data.materials.new(name)
    fertig.use_nodes = True
    t = fertig.node_tree
    b = next(k for k in t.nodes if k.type == "BSDF_PRINCIPLED")
    bk = {}
    for art, bild in bilder.items():
        bild.pack()
        bk[art] = t.nodes.new("ShaderNodeTexImage")
        bk[art].image = bild
    t.links.new(bk["farbe"].outputs[0], b.inputs["Base Color"])
    teile = _knoten(t, "ShaderNodeSeparateColor", bk["orm"].outputs[0]).outputs
    t.links.new(teile[1], b.inputs["Roughness"])
    t.links.new(teile[2], b.inputs["Metallic"])
    nk = _knoten(t, "ShaderNodeNormalMap", None, bk["normal"].outputs[0])
    t.links.new(nk.outputs[0], b.inputs["Normal"])
    if mit_glut:
        t.links.new(bk["glut"].outputs[0], b.inputs["Emission Color"])
        b.inputs["Emission Strength"].default_value = 1.5
    # Verdeckung: eigener Knoten, den der glTF-Export als occlusionTexture liest
    gruppe = bpy.data.node_groups.get("glTF Material Output")
    if gruppe is None:
        gruppe = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        gruppe.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    gk = t.nodes.new("ShaderNodeGroup")
    gk.node_tree = gruppe
    t.links.new(teile[0], gk.inputs[0])
    obj.data.materials.clear()
    obj.data.materials.append(fertig)
    bpy.data.materials.remove(mat)
    return fertig


def attribute_setzen(netz, farben, stoffe, tarn=None):
    """Farbe und Werkstoffwerte je Fläche ans Netz hängen. tarn = Flächen mit Tarnmuster (wahr/falsch)."""
    tab = np.array([[s[1], s[2], s[4], s[5], s[3] / 10, 1.0 if n == "glut" else 0.0] for n, s in STOFFE.items()])[np.array(stoffe)]
    n = len(netz.polygons)
    for name, werte in (("farbe", np.asarray(farben)), ("werte", tab[:, 0:3]), ("mehr", tab[:, 3:6])):
        a = netz.attributes.new(name, "FLOAT_COLOR", "CORNER")
        lae = np.empty(n, int)
        netz.polygons.foreach_get("loop_total", lae)
        voll = np.concatenate([werte, np.ones((n, 1))], axis=1)
        if name == "farbe" and tarn is not None:
            voll[np.asarray(tarn), 3] = 0.0
        a.data.foreach_set("color", np.repeat(voll, lae, axis=0).astype(np.float32).ravel())


def auspacken(obj, winkel=66, rand=0.0015):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(winkel), island_margin=rand, area_weight=0.6)
    bpy.ops.object.mode_set(mode="OBJECT")


def glasmaterial(farbe, dicht):
    m = bpy.data.materials.new("glas")
    m.use_nodes = True
    b = next(k for k in m.node_tree.nodes if k.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*_linear(farbe), 1)
    b.inputs["Roughness"].default_value = 0.05
    b.inputs["Alpha"].default_value = dicht
    m.surface_render_method = "BLENDED"
    return m


def _fertigstellen(k, name, ziel, textur, proben, kantenwinkel):
    netz = bpy.data.meshes.new(name)
    netz.from_pydata(k.ecken, [], k.flaechen)
    assert len(netz.polygons) == len(k.flaechen)
    attribute_setzen(netz, k.fl_farbe, k.fl_stoff)
    gr = netz.attributes.new("gruppe", "INT", "FACE")
    gr.data.foreach_set("value", k.fl_gruppe)
    netz.polygons.foreach_set("use_smooth", [True] * len(netz.polygons))
    netz.set_sharp_from_angle(angle=math.radians(kantenwinkel))
    obj = bpy.data.objects.new(name, netz)
    bpy.context.scene.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    mod = obj.modifiers.new("n", "WEIGHTED_NORMAL")
    mod.keep_sharp = True
    mod.weight = 100
    obj.modifiers.new("d", "TRIANGULATE").keep_custom_normals = True
    bpy.ops.object.modifier_apply(modifier="n")
    bpy.ops.object.modifier_apply(modifier="d")
    auspacken(obj)
    backen(obj, name, textur, proben, mit_glut=NAMEN.index("glut") in k.fl_stoff)
    # In bewegliche Teile zerlegen
    wurzel = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(wurzel)
    obj.name = "koerper"
    obj.parent = wurzel
    werte = np.empty(len(netz.polygons), np.int32)
    netz.attributes["gruppe"].data.foreach_get("value", werte)
    import bmesh
    teile = []
    for i, (gname, (px, py, pv)) in enumerate(k.gruppen):
        if i == 0:
            continue
        teil = obj.copy()
        teil.data = netz.copy()
        teil.name = gname
        bpy.context.scene.collection.objects.link(teil)
        teile.append((teil, i, Vector((px, pv, py)) / 1000))
    for teil, i, ort in [(obj, 0, Vector())] + teile:
        bm = bmesh.new()
        bm.from_mesh(teil.data)
        bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.faces[j] for j in np.nonzero(werte != i)[0]], context="FACES")
        bm.to_mesh(teil.data)
        bm.free()
        teil.data.transform(Matrix.Translation(-ort))
        teil.location = ort
        teil.parent = wurzel
        for a in ("farbe", "werte", "mehr", "gruppe"):
            teil.data.attributes.remove(teil.data.attributes[a])
    for i, (x, y, v, b, h, farbe, dicht, rund) in enumerate(k.glaeser):
        g = bpy.data.meshes.new("glas")
        rand = kreis(0, 0, 1, 32) if rund else ((-1, -1), (1, -1), (1, 1), (-1, 1))
        g.from_pydata([((x + sx * b / 2) / 1000, v / 1000, (y + sy * h / 2) / 1000) for sx, sy in rand], [], [tuple(range(len(rand)))])
        g.materials.append(glasmaterial(farbe, dicht))
        o = bpy.data.objects.new(f"glas_{i + 1}", g)
        o.parent = wurzel
        bpy.context.scene.collection.objects.link(o)
    for pname, x, y, v in k.punkte:
        o = bpy.data.objects.new(pname, None)
        o.location = (x / 1000, v / 1000, y / 1000)
        o.parent = wurzel
        bpy.context.scene.collection.objects.link(o)
    ausgeben(ziel)
    return wurzel


def ausgeben(ziel, **mehr):
    os.makedirs(os.path.dirname(ziel), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=ziel, export_format="GLB", export_image_format="JPEG", export_jpeg_quality=92,
                              export_apply=True, export_yup=True, export_animations=False, export_tangents=True, **mehr)
    print("geschrieben:", ziel, os.path.getsize(ziel) // 1024, "KB")
