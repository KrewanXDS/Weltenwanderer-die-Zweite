"""Das Lager hinter dem Hauptmenü: Lichtung bei Nacht mit Torbogen, Werkbank, Tisch am Feuer und Wegweiser.

Aufruf:  python3 modelle/skripte/lager.py
Angaben in Metern: x = rechts, y = nach vorn (in Godot -Z), z = oben. In der Mitte steht die Figur.
Die Orte liegen im Kreis um sie herum, Winkel im Uhrzeigersinn ab vorn. Dieselben Werte stehen in
spiel/lager/lager.gd. Aufbau und Maße folgen dem Basislager aus DerSigi/weltenwanderer-spiel (MIT).

Portal, Feuer, Himmel und Boden entstehen im Spiel (spiel/lager/), ebenso das Material von Gras und Laub.
"""
import math
import os
import random
import sys

import bpy  # muss zuerst geladen werden, bringt bmesh und mathutils mit
import bmesh
import numpy as np
from mathutils import Euler, Matrix, Vector, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from baukasten import _knoten, _linear, ausgeben, leeren  # noqa: E402

HIER = os.path.dirname(os.path.abspath(__file__))
TEX = os.path.join(HIER, "../texturen")
ZIEL = os.path.join(HIER, "../../spiel/lager/lager.glb")
G = math.pi / 180

# Name: (Textur, Farbe, Kachel in m, Rauheit, Metall)
STOFFE = {
    "stein": ("stein", 0xC4C6BE, 1.7, 0.85, 0),
    "stein_dunkel": ("stein", 0x8C918A, 1.7, 0.9, 0),
    "fels": ("fels", 0xB4B8B4, 2.4, 0.9, 0),
    "holz": ("holz", 0xCFC4B4, 0.8, 0.75, 0),
    "holz_dunkel": ("holz", 0x8C8073, 0.8, 0.8, 0),
    "rinde": ("rinde", 0xB0A294, 0.9, 0.95, 0),
    "schnitt": ("holz", 0xF0E0C4, 0.35, 0.85, 0),
    "kohle": ("rinde", 0x2A2624, 0.5, 1.0, 0),
    "stahl": ("metall", 0x6E767C, 0.7, 0.42, 1),
    "messing": ("metall", 0xC9A050, 0.7, 0.35, 1),
    "stoff_blau": ("stoff", 0x3F7280, 0.4, 0.95, 0),
    "stoff_rot": ("stoff", 0x94503C, 0.4, 0.95, 0),
    "papier": ("stoff", 0xE6DFC2, 0.9, 0.95, 0),
    "leder": ("leder", 0x8A5A3C, 0.5, 0.65, 0),
    "oliv": ("polymer", 0x6A7250, 0.6, 0.6, 0),
    "gummi": ("polymer", 0x2C2F31, 0.6, 0.8, 0),
    "nadeln": (None, 0xFFFFFF, 1, 0.8, 0),
    "gras": (None, 0xFFFFFF, 1, 0.8, 0),
    "lampe": (None, 0xFFC27A, 1, 0.5, 0),
    "glut": (None, 0xFF5A1C, 1, 0.9, 0),
    "berg": (None, 0xFFFFFF, 1, 1.0, 0),
    "linie": (None, 0x4A5B52, 1, 0.9, 0),
}
LEUCHTEN = {"lampe": 9.0, "glut": 5.0}

PORTAL, WERKBANK, TISCH = (0.0, 9.4), (-72 * G, 6.6), (144 * G, 6.6)
ORTE = (PORTAL, WERKBANK, TISCH)
Z = random.Random(7)


def punkt(ort, a=None, s=0.0):
    w, weit = ort
    a = weit if a is None else a
    return math.sin(w) * a + math.cos(w) * s, math.cos(w) * a - math.sin(w) * s


class Bau:
    def __init__(self):
        self.netze = {n: {"P": [], "F": [], "UV": [], "N": [], "C": []} for n in STOFFE}
        self._stapel = [Matrix()]

    def lage(self, fn, x=0.0, y=0.0, z=0.0, rx=0.0, ry=0.0, rz=0.0, k=1.0):
        self._stapel.append(self._stapel[-1] @ Matrix.Translation((x, y, z)) @ Euler((rx, ry, rz)).to_matrix().to_4x4() @ Matrix.Scale(k, 4))
        fn()
        self._stapel.pop()

    def am(self, ort, fn, a=None, s=0.0, dreh=0.0, k=1.0):
        """Bei einem Ort bauen: x nach rechts, y von der Mitte weg."""
        x, y = punkt(ort, a, s)
        self.lage(fn, x, y, rz=-ort[0] + dreh, k=k)

    def roh(self, stoff, P, F, UV, N=None, C=None):
        """F = Flächen, UV = je Flächenecke, N = eigene Normalen je Ecke, C = Farbe je Ecke"""
        M = self._stapel[-1]
        d = self.netze[stoff]
        n = len(d["P"])
        d["P"] += [tuple(M @ Vector(p)) for p in P]
        d["F"] += [tuple(i + n for i in f) for f in F]
        d["UV"] += UV
        R = M.to_3x3().normalized()
        d["N"] += [tuple(R @ Vector(q)) for q in N] if N else [None] * len(P)
        d["C"] += C if C else [(1, 1, 1)] * len(P)

    def netz(self, stoff, bm, laengs=None, k=1.0):
        """bmesh ablegen. UV aus der Hauptrichtung jeder Fläche, die Maserung läuft längs der längsten Seite."""
        bm.verts.ensure_lookup_table()
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        P = [v.co.copy() for v in bm.verts]
        lo, hi = [min(p[i] for p in P) for i in range(3)], [max(p[i] for p in P) for i in range(3)]
        l = laengs if laengs is not None else max(range(3), key=lambda i: hi[i] - lo[i])
        kachel = STOFFE[stoff][2] * k
        ox, oy = Z.random() * 7, Z.random() * 7
        F, UV = [], []
        for f in bm.faces:
            n = [abs(q) for q in f.normal]
            a = max(range(3), key=lambda i: n[i])
            rest = [i for i in range(3) if i != a]
            v = l if l in rest else rest[1]
            u = rest[0] if rest[1] == v else rest[1]
            F.append(tuple(q.index for q in f.verts))
            UV += [(q.co[u] / kachel + ox, q.co[v] / kachel + oy) for q in f.verts]
        self.roh(stoff, P, F, UV)
        bm.free()

    # ----- Bauteile, x y z = Mitte -----
    def kasten(self, stoff, b, t, h, x=0.0, y=0.0, z=0.0, rx=0.0, ry=0.0, rz=0.0, r=0.008):
        """b = x, t = y (Tiefe), h = z (Höhe)"""
        def fn():
            bm = bmesh.new()
            bmesh.ops.create_cube(bm, size=1)
            bmesh.ops.scale(bm, vec=(b, t, h), verts=bm.verts)
            f = min(r, b * 0.3, t * 0.3, h * 0.3)
            bmesh.ops.bevel(bm, geom=bm.edges[:], offset=f, segments=1, affect="EDGES")
            self.netz(stoff, bm)
        self.lage(fn, x, y, z, rx, ry, rz)

    def block(self, stoff, b, t, h, x=0.0, y=0.0, z=0.0, rx=0.0, ry=0.0, rz=0.0, rau=0.03):
        """Verwitterter Steinquader: runde Kanten, ausgebrochene Ecken."""
        def fn():
            bm = bmesh.new()
            bmesh.ops.create_cube(bm, size=1)
            bmesh.ops.scale(bm, vec=(b, t, h), verts=bm.verts)
            bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(0.05, h * 0.16), segments=2, affect="EDGES")
            lang = [e for e in bm.edges if e.calc_length() > 0.22]
            bmesh.ops.subdivide_edges(bm, edges=lang, cuts=max(1, int(max(b, t) / 0.24)), use_grid_fill=True)
            o = Vector((Z.random() * 50, Z.random() * 50, Z.random() * 50))
            for v in bm.verts:
                q = v.co
                rand = sum(abs(q[i]) > s / 2 - 0.09 for i, s in enumerate((b, t, h)))
                tief = noise.noise(q * 2.6 + o) * rau + noise.noise(q * 9 + o) * rau * 0.35
                if rand >= 2:
                    tief -= max(0.0, noise.noise(q * 3.7 + o * 1.7)) * rau * 3.2
                v.co += q.normalized() * tief
            self.netz(stoff, bm, laengs=2)
        self.lage(fn, x, y, z, rx, ry, rz)

    def walze(self, stoff, r0, r1, l, x=0.0, y=0.0, z=0.0, rx=0.0, ry=0.0, rz=0.0, seg=12, deckel=None, rau=0.0):
        """Zylinder oder Kegel entlang z, r0 unten, r1 oben"""
        kachel = STOFFE[stoff][2]
        n = 1 if rau == 0 else max(2, int(l / 0.25))
        o = Vector((Z.random() * 50, 0, Z.random() * 50))
        P, F, UV = [], [], []
        um = max(1, round(max(r0, r1) * math.tau / kachel))
        for j in range(n + 1):
            for i in range(seg):
                w = i / seg * math.tau
                r = r0 + (r1 - r0) * j / n
                q = Vector((math.cos(w), math.sin(w), 0))
                r *= 1 + rau * noise.noise(q * 1.3 + o + Vector((0, 0, j / n * l * 2)))
                P.append((q.x * r, q.y * r, (j / n - 0.5) * l))
        for j in range(n):
            for i in range(seg):
                m = (i + 1) % seg
                F.append((j * seg + i, j * seg + m, (j + 1) * seg + m, (j + 1) * seg + i))
                u0, u1, v0, v1 = i / seg * um, (i + 1) / seg * um, j / n * l / kachel, (j + 1) / n * l / kachel
                UV += [(u0, v0 + o.x), (u1, v0 + o.x), (u1, v1 + o.x), (u0, v1 + o.x)]
        self.lage(lambda: self.roh(stoff, P, F, UV), x, y, z, rx, ry, rz)
        for j, r in ((0, r0), (n, r1)):
            if r < 0.002:
                continue
            Q = P[j * seg:(j + 1) * seg]
            ring = tuple(range(seg)) if j else tuple(reversed(range(seg)))
            s = deckel or stoff
            kd = STOFFE[s][2]
            self.lage(lambda: self.roh(s, Q, [ring], [(Q[i][0] / kd + o.x, Q[i][1] / kd) for i in ring]), x, y, z, rx, ry, rz)

    def stab(self, stoff, a, b, r, r1=None, seg=8, **mehr):
        a, b = Vector(a), Vector(b)
        e = (b - a).to_track_quat("Z", "Y").to_euler()
        m = (a + b) / 2
        self.walze(stoff, r, r if r1 is None else r1, (b - a).length, m.x, m.y, m.z, e.x, e.y, e.z, seg=seg, **mehr)

    def ring(self, stoff, r, d, x=0.0, y=0.0, z=0.0, rx=0.0, ry=0.0, rz=0.0, seg=20):
        q = [(math.cos(i / seg * math.tau) * r, math.sin(i / seg * math.tau) * r, 0) for i in range(seg)]
        self.lage(lambda: [self.stab(stoff, q[i], q[(i + 1) % seg], d, seg=6) for i in range(seg)], x, y, z, rx, ry, rz)

    def kugel(self, stoff, r, x, y, z):
        def fn():
            bm = bmesh.new()
            bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r)
            self.netz(stoff, bm)
        self.lage(fn, x, y, z)

    def fels(self, x, y, k, saat, flach=0.75, tief=0.18):
        """Felsbrocken: Kugel, von zufälligen Ebenen beschnitten und aufgeraut"""
        def fn():
            r = random.Random(saat)
            bm = bmesh.new()
            bmesh.ops.create_icosphere(bm, subdivisions=5 if k > 0.8 else 3 if k < 0.3 else 4, radius=1)
            ebenen = [(Vector((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 0.8))).normalized(), r.uniform(0.55, 0.85)) for _ in range(13)]
            o = Vector((saat * 3.1, saat * 1.7, 0))
            for v in bm.verts:
                q = v.co.copy()
                for n, d in ebenen:
                    weit = q.dot(n) - d
                    if weit > 0:
                        q -= n * weit * 0.93
                grob = noise.fractal(q * 1.6 + o, 0.9, 2.1, 5)
                q *= 1 + 0.16 * grob
                v.co = Vector((q.x * 1.15, q.y, q.z * flach)) * k
            self.netz("fels", bm, laengs=2)
        self.lage(fn, x, y, k * (flach * 0.7 - tief), rz=saat * 1.9)

    # ----- Pflanzen -----
    def karte(self, stoff, ort, hoch, quer, b, h, bild, nach, hell):
        """Blattfläche ab ort in Richtung hoch. bild = Ausschnitt (u0, v0, u1, v1), nach = Normale"""
        q = quer.normalized() * b / 2
        P = [ort - q, ort + q, ort + q + hoch * h, ort - q + hoch * h]
        u0, v0, u1, v1 = bild
        self.roh(stoff, P, [(0, 1, 2, 3)], [(u0, v0), (u1, v0), (u1, v1), (u0, v1)], [nach] * 4, [hell] * 4)

    def kiefer(self, x, y, h, saat, dicht=1.0):
        """Nadelbaum: Stamm und Äste mit Zweigbildern. Die Normalen zeigen vom Stamm weg, das wirkt weicher."""
        r = random.Random(saat)
        nadel = (0.0, 0.0, 0.5, 0.5)

        def fn():
            self.walze("rinde", h * 0.026, h * 0.004, h * 0.98, z=h * 0.49, seg=9, rau=0.12)
            z = h * r.uniform(0.07, 0.17)
            while z < h * 0.97:
                rest = 1 - z / h
                lang = h * 0.25 * (rest ** 0.75) + 0.2
                n = round(5 + 4 * rest)
                w0 = r.random() * math.tau
                for i in range(n):
                    w = w0 + (i + r.uniform(-0.3, 0.3)) / n * math.tau
                    l = lang * r.uniform(0.75, 1.15)
                    aus = Vector((math.cos(w), math.sin(w), -0.32 + 0.45 * (1 - rest) + r.uniform(-0.1, 0.1)))
                    aus.normalize()
                    quer = Vector((-math.sin(w), math.cos(w), r.uniform(-0.35, 0.35)))
                    norm = (Vector((math.cos(w), math.sin(w), 0.75))).normalized()
                    hell = r.uniform(0.7, 1.1) * (0.75 + 0.35 * (1 - rest))
                    self.karte("nadeln", Vector((0, 0, z)) + aus * l * 0.02, aus, quer, l * 1.05, l * 1.05, nadel, norm, (hell * 0.92, hell, hell * 0.95))
                    if dicht >= 1:
                        haengt = Vector((aus.x * 0.75, aus.y * 0.75, -0.55)).normalized()
                        self.karte("nadeln", Vector((0, 0, z)) + aus * l * 0.35, haengt, quer, l * 0.8, l * 0.6, nadel, norm, (hell * 0.75, hell * 0.82, hell * 0.78))
                z += h * 0.047 * (0.75 + rest * 0.6)
        self.lage(fn, x, y, -0.05, rx=r.uniform(-0.03, 0.03), ry=r.uniform(-0.03, 0.03))

    def busch(self, x, y, k, saat):
        r = random.Random(saat)
        bilder = [(0.5, 0.0, 1.0, 0.5), (0.0, 0.5, 0.5, 1.0)]

        def fn():
            for _ in range(46):
                w, hoch = r.random() * math.tau, r.random()
                weit = math.sqrt(r.random()) * 0.62 * (1 - 0.35 * hoch)
                ort = Vector((math.cos(w) * weit, math.sin(w) * weit, hoch * 0.75 - 0.05))
                norm = (ort - Vector((0, 0, 0.1)) + Vector((0, 0, 0.35))).normalized()
                auf = (norm + Vector((r.uniform(-0.6, 0.6), r.uniform(-0.6, 0.6), 0.6))).normalized()
                quer = auf.cross(Vector((r.uniform(-1, 1), r.uniform(-1, 1), 0.2)))
                hell = 0.45 + 0.6 * hoch + r.uniform(-0.1, 0.1)
                g = r.uniform(0.5, 0.72)
                self.karte("nadeln", ort - auf * g * 0.4, auf, quer, g, g, r.choice(bilder), norm, (hell, hell, hell))
        self.lage(fn, x, y, 0, k=k)

    def grasbueschel(self, x, y, k, saat):
        r = random.Random(saat)
        P, F, UV, N, C = [], [], [], [], []
        for _ in range(r.randint(12, 20)):
            w, l = r.random() * math.tau, k * r.uniform(0.45, 1.0) * 0.5
            aus = Vector((math.cos(w), math.sin(w), 0))
            quer = Vector((-aus.y, aus.x, 0))
            fuss = aus * r.uniform(0.0, 0.07) * k + Vector((r.uniform(-1, 1), r.uniform(-1, 1), 0)) * 0.04 * k
            bieg, b = r.uniform(0.15, 0.75), r.uniform(0.006, 0.011) * (0.6 + 0.4 * k)
            gelb = r.random() ** 2
            ton = np.array((0.20, 0.33, 0.10)) * (1 - gelb) + np.array((0.42, 0.40, 0.17)) * gelb
            n0 = len(P)
            for j in range(4):
                t = j / 3
                m = fuss + aus * bieg * l * t * t + Vector((0, 0, l * (t - 0.28 * bieg * t * t)))
                d = b * (1 - t) ** 0.7
                for s in (-1, 1) if j < 3 else (0,):
                    P.append(m + quer * s * d)
                    N.append((aus * -0.5 + Vector((0, 0, 1))).normalized())
                    C.append(tuple(ton * (0.35 + 0.75 * t)))
            for j in range(3):
                q = (n0 + j * 2, n0 + j * 2 + 1, n0 + j * 2 + 3, n0 + j * 2 + 2) if j < 2 else (n0 + 4, n0 + 5, n0 + 6)
                F.append(q)
                UV += [(0.5, (i - n0) // 2 / 3) for i in q]
        self.lage(lambda: self.roh("gras", P, F, UV, N, C), x, y, 0)


# ---------- Orte ----------
def torbogen(B):
    """Gesprengter Bogen: zwei Pfeiler aus Quadern, darüber Keilsteine, rechts oben fehlt ein Stück."""
    spann, pfeiler, tief, kaempfer = 2.45, 1.25, 1.35, 4.5
    B.block("stein_dunkel", 9.0, 2.9, 0.5, 0, 0, -0.12, rau=0.05)
    B.block("stein", 4.4, 0.7, 0.16, 0, -1.55, 0.02, rau=0.03)
    for s in (-1, 1):
        x = s * (spann + pfeiler / 2)
        B.block("stein", pfeiler + 0.45, tief + 0.45, 0.42, x, 0, 0.36)
        B.block("stein_dunkel", pfeiler + 0.2, tief + 0.2, 0.14, x, 0, 0.64, rau=0.015)
        n = 6
        h = (kaempfer - 0.71) / n
        for i in range(n):
            z = 0.71 + (i + 0.5) * h
            versatz = Z.uniform(-0.03, 0.03)
            if i % 2:
                teil = pfeiler * Z.uniform(0.42, 0.58)
                B.block("stein", teil - 0.02, tief, h - 0.02, x - pfeiler / 2 + teil / 2 + versatz, 0, z, rz=Z.uniform(-0.012, 0.012))
                B.block("stein", pfeiler - teil - 0.02, tief, h - 0.02, x + pfeiler / 2 - (pfeiler - teil) / 2 + versatz, Z.uniform(-0.03, 0.03), z)
            else:
                B.block("stein", pfeiler + 0.02, tief + 0.02, h - 0.02, x + versatz, 0, z, rz=Z.uniform(-0.012, 0.012))
        B.block("stein_dunkel", pfeiler + 0.36, tief + 0.36, 0.24, x, 0, kaempfer + 0.12, rau=0.025)
    n = 13
    r = spann + 0.52
    for i in range(n):
        w = (i + 0.5) / n * math.pi
        if i in (2, 3):  # herausgebrochen
            continue
        B.block("stein", 1.02, tief - 0.1, r * math.pi / n - 0.03, math.cos(w) * r, 0, kaempfer + 0.24 + math.sin(w) * r * 0.98, ry=-w, rau=0.035)
    for x, y, k, dreh in ((3.0, -2.0, 0.55, 0.5), (3.9, -2.5, 0.42, 1.2), (2.3, -2.35, 0.3, 0.2), (-3.5, -2.1, 0.36, 0.8), (4.6, -1.5, 0.62, 2.0)):
        B.block("stein", k * 1.7, k * 1.15, k, x, y, k * 0.36, rx=Z.uniform(-0.3, 0.3), ry=Z.uniform(-0.35, 0.35), rz=dreh, rau=0.045)


def laterne(B, x, y, z):
    def fn():
        B.walze("messing", 0.075, 0.075, 0.03, z=0.015, seg=16)
        B.walze("lampe", 0.026, 0.02, 0.09, z=0.1, seg=10)
        for i in range(4):
            w = (i + 0.5) * math.pi / 2
            B.walze("messing", 0.005, 0.005, 0.17, math.cos(w) * 0.06, math.sin(w) * 0.06, 0.112, seg=6)
        B.walze("messing", 0.088, 0.03, 0.055, z=0.222, seg=16)
        B.walze("messing", 0.03, 0.02, 0.03, z=0.263, seg=12)
        B.ring("messing", 0.04, 0.004, z=0.31, rx=math.pi / 2, seg=14)
    B.lage(fn, x, y, z)


def holzkiste(B, b, t, h, x=0.0, y=0.0, z=0.0, rz=0.0):
    def fn():
        n = max(2, round(h / 0.15))
        for i in range(n):
            q = (i + 0.5) / n * h
            for s in (-1, 1):
                B.kasten("holz", b, 0.022, h / n - 0.01, 0, s * t / 2, q, r=0.004)
                B.kasten("holz", 0.022, t - 0.02, h / n - 0.01, s * b / 2, 0, q, r=0.004)
        for sx in (-1, 1):
            for sy in (-1, 1):
                B.kasten("holz_dunkel", 0.07, 0.025, h, sx * (b / 2 - 0.04), sy * (t / 2 + 0.022), h / 2, r=0.004)
        for i in range(4):
            B.kasten("holz", b + 0.03, (t + 0.05) / 4 - 0.008, 0.022, 0, (i - 1.5) * (t + 0.05) / 4, h + 0.011, r=0.004)
    B.lage(fn, x, y, z, rz=rz)


def werkbank(B):
    k, w = B.kasten, B.walze
    for i in range(4):  # Platte aus Bohlen
        k("holz", 2.7, 0.232, 0.08, 0, -0.355 + i * 0.237, 0.93, r=0.01)
    for x in (-1.2, 1.2):
        for y in (-0.36, 0.36):
            k("holz_dunkel", 0.12, 0.12, 0.89, x, y, 0.445, r=0.012)
        k("holz_dunkel", 0.08, 0.62, 0.1, x, 0, 0.18)
    for y in (-0.2, 0.05, 0.3):
        k("holz_dunkel", 2.5, 0.22, 0.03, 0, y, 0.3)
    k("holz_dunkel", 2.36, 0.05, 0.13, 0, -0.38, 0.82)
    for x in (-1.3, 1.3):
        k("holz_dunkel", 0.11, 0.09, 2.5, x, 0.52, 1.25, r=0.012)
    for i in range(6):  # Rückwand
        k("holz" if i % 2 else "holz_dunkel", 2.62, 0.028, 0.192, 0, 0.5, 1.12 + i * 0.2)
    for i in range(6):  # Dach
        k("holz_dunkel", 0.485, 1.08, 0.03, -1.25 + i * 0.5, 0.16, 2.53 + (i % 2) * 0.012, rx=0.16)
    for x, l, s in ((-1.05, 0.34, "stoff_rot"), (-0.93, 0.27, "stoff_blau"), (-0.81, 0.39, "stoff_rot"), (-0.69, 0.23, "oliv")):  # Schraubendreher
        w("stahl", 0.007, 0.007, l - 0.1, x, 0.46, 1.66 - l / 2, seg=8)
        w(s, 0.015, 0.02, 0.12, x, 0.46, 1.72, seg=10)
        w("stahl", 0.004, 0.004, 0.05, x, 0.475, 1.79, rx=math.pi / 2, seg=6)
    w("holz", 0.016, 0.02, 0.36, -0.42, 0.455, 1.6, ry=0.1, seg=10)  # Hammer
    k("stahl", 0.15, 0.045, 0.045, -0.44, 0.455, 1.8, ry=0.1, r=0.01)
    B.ring("stahl", 0.1, 0.012, 0.85, 0.46, 1.68, rx=math.pi / 2, seg=24)
    B.ring("gummi", 0.13, 0.02, 1.1, 0.455, 1.58, rx=math.pi / 2, seg=26)
    B.ring("gummi", 0.115, 0.02, 1.1, 0.42, 1.585, rx=math.pi / 2 + 0.1, seg=26)
    k("papier", 0.44, 0.004, 0.31, 0.38, 0.482, 1.69, ry=0.04, r=0.001)
    k("papier", 0.21, 0.004, 0.28, 0.0, 0.482, 1.66, ry=-0.05, r=0.001)
    for i in range(5):  # Zeichnung einer Waffe
        k("linie", (0.3, 0.12, 0.05, 0.05, 0.2)[i], 0.002, (0.012, 0.02, 0.07, 0.05, 0.008)[i], 0.38 + (0, -0.07, -0.03, 0.05, 0.02)[i], 0.479, 1.7 + (0, 0, -0.045, -0.035, 0.07)[i], ry=0.04, r=0.0005)
    k("stoff_blau", 1.35, 0.62, 0.012, 0.08, -0.06, 0.977, r=0.004)  # Matte
    # Schraubstock
    k("stahl", 0.2, 0.26, 0.05, -1.05, -0.2, 0.995, r=0.012)
    k("stahl", 0.11, 0.2, 0.1, -1.05, -0.18, 1.06, r=0.015)
    for y in (-0.18, -0.3):
        k("stahl", 0.2, 0.05, 0.12, -1.05, y, 1.14, r=0.012)
    w("stahl", 0.016, 0.016, 0.2, -1.05, -0.4, 1.1, rx=math.pi / 2, seg=12)
    w("messing", 0.009, 0.009, 0.26, -1.05, -0.49, 1.1, ry=math.pi / 2, seg=10)
    # Munitionskiste, Koffer, Patronen, Öldose
    k("oliv", 0.34, 0.17, 0.2, 1.08, 0.2, 1.07, r=0.015)
    k("oliv", 0.355, 0.185, 0.045, 1.08, 0.2, 1.17, r=0.012)
    k("stahl", 0.2, 0.02, 0.012, 1.08, 0.2, 1.215)
    k("oliv", 0.78, 0.44, 0.3, -0.55, 0.0, 0.47, r=0.03)
    k("oliv", 0.79, 0.45, 0.05, -0.55, 0.0, 0.52, r=0.012)
    holzkiste(B, 0.62, 0.48, 0.33, 0.6, 0.02, 0.315)
    for i in range(7):
        w("messing", 0.0055, 0.0055, 0.045, 0.92 + (i % 4) * 0.024, -0.24 + (i // 4) * 0.028, 0.994, seg=8)
        w("messing", 0.0055, 0.001, 0.014, 0.92 + (i % 4) * 0.024, -0.24 + (i // 4) * 0.028, 1.023, seg=8)
    w("stoff_rot", 0.032, 0.032, 0.11, -0.78, 0.18, 1.03, seg=16)
    w("stahl", 0.03, 0.004, 0.05, -0.78, 0.18, 1.11, seg=12)
    k("papier", 0.2, 0.15, 0.014, 0.98, 0.02, 0.98, rz=0.3, r=0.002)
    # Lampe unter dem Dach
    B.stab("gummi", (0, -0.02, 2.2), (0, -0.02, 2.5), 0.006, seg=6)
    w("stahl", 0.18, 0.05, 0.12, 0, -0.02, 2.16, seg=20)
    B.kugel("lampe", 0.045, 0, -0.02, 2.085)


def tisch(B):
    k = B.kasten
    for i in range(5):
        k("holz", 1.5, 0.165, 0.045, 0, (i - 2) * 0.17, 0.78, rz=0.004 * (i - 2), r=0.007)
    for s in (-1, 1):
        for d in (-1, 1):
            B.stab("holz_dunkel", (s * 0.52, -d * 0.34, 0), (s * 0.52, d * 0.34, 0.76), 0.032, seg=8)
        k("holz_dunkel", 0.06, 0.74, 0.05, s * 0.52, 0, 0.735)
    B.stab("holz_dunkel", (-0.52, 0, 0.39), (0.52, 0, 0.39), 0.022)
    # Karte mit Höhenlinien, Reisepass, Kompass, Becher
    k("papier", 0.78, 0.56, 0.004, -0.18, -0.02, 0.806, rz=-0.12, r=0.001)

    def linien():
        r = random.Random(3)
        for mx, my, n in ((-0.16, 0.06, 5), (0.17, -0.08, 4)):
            for j in range(1, n + 1):
                q = []
                for i in range(22):
                    w = i / 22 * math.tau
                    weit = j * 0.028 * (1 + 0.35 * noise.noise(Vector((math.cos(w), math.sin(w), mx * 9))))
                    q.append((mx + math.cos(w) * weit * 1.3, my + math.sin(w) * weit, 0.0005))
                for i in range(22):
                    a, b = Vector(q[i]), Vector(q[(i + 1) % 22])
                    d = (b - a).normalized().cross(Vector((0, 0, 1))) * 0.0009
                    B.roh("linie", [a - d, b - d, b + d, a + d], [(3, 2, 1, 0)], [(0, 0)] * 4)
        for i in range(8):  # gestrichelter Weg
            a = Vector((-0.3 + i * 0.075, -0.17 + 0.07 * math.sin(i * 0.9) + i * 0.02, 0.0007))
            B.roh("stoff_rot", [a, a + Vector((0.04, 0.008, 0)), a + Vector((0.039, 0.013, 0)), a + Vector((-0.001, 0.005, 0))], [(0, 1, 2, 3)], [(r.random(), r.random())] * 4)
    B.lage(linien, -0.18, -0.02, 0.8085, rz=-0.12)
    k("leder", 0.135, 0.19, 0.018, 0.42, -0.14, 0.812, rz=0.35, r=0.004)
    k("messing", 0.05, 0.05, 0.001, 0.42, -0.13, 0.822, rz=0.35, r=0.0003)
    B.walze("messing", 0.045, 0.045, 0.014, 0.05, -0.24, 0.815, seg=24)
    B.walze("papier", 0.038, 0.038, 0.002, 0.05, -0.24, 0.8225, seg=24)
    k("stoff_rot", 0.006, 0.056, 0.002, 0.05, -0.24, 0.8245, rz=0.6, r=0.0005)
    laterne(B, -0.58, 0.24, 0.803)
    B.walze("oliv", 0.036, 0.042, 0.09, 0.6, 0.2, 0.848, seg=18)
    B.ring("oliv", 0.024, 0.005, 0.65, 0.2, 0.85, rx=math.pi / 2, seg=12)
    B.stab("messing", (0.2, 0.2, 0.806), (0.33, 0.27, 0.806), 0.004, 0.004, seg=6)


def hocker(B, x, y, rz):
    def fn():
        B.walze("rinde", 0.21, 0.2, 0.42, z=0.21, seg=16, deckel="schnitt", rau=0.08)
    B.lage(fn, x, y, rz=rz)


def feuerstelle(B):
    for i in range(11):
        w = i / 11 * math.tau + Z.uniform(-0.1, 0.1)
        B.fels(math.cos(w) * 0.56, math.sin(w) * 0.56, Z.uniform(0.13, 0.19), 60 + i, 0.8, 0.1)
    for i in range(6):
        w = i / 6 * math.tau + 0.3
        a = Vector((math.cos(w) * 0.4, math.sin(w) * 0.4, 0.06))
        B.stab("kohle" if i % 2 else "rinde", a, a * -0.12 + Vector((0, 0, 0.44)), 0.05, 0.038, seg=9, deckel="kohle", rau=0.12)
    for i in range(16):
        w, r = Z.random() * math.tau, math.sqrt(Z.random()) * 0.34
        B.fels(math.cos(w) * r, math.sin(w) * r, Z.uniform(0.035, 0.07), 80 + i, 0.7, 0.05)
    for i in range(14):
        w, r = Z.random() * math.tau, math.sqrt(Z.random()) * 0.26
        B.kasten("glut", 0.06, 0.045, 0.04, math.cos(w) * r, math.sin(w) * r, 0.055, rz=Z.random() * 3, rx=0.3, r=0.012)


def holzstoss(B, n=4, l=1.3):
    r, z, lage = 0.11, 0.0, 0
    while n > 0:
        for i in range(n):
            k = r * Z.uniform(0.86, 1.02)
            B.walze("rinde", k, k, l * Z.uniform(0.93, 1.03), (i - (n - 1) / 2) * r * 2.03, Z.uniform(-0.05, 0.05), r + z, rx=math.pi / 2, rz=Z.uniform(-0.03, 0.03), seg=12, deckel="schnitt", rau=0.07)
        z += r * 1.74
        n -= 1


def wegweiser(B):
    B.walze("holz_dunkel", 0.085, 0.065, 3.1, z=1.55, seg=10, rau=0.05)
    B.walze("holz_dunkel", 0.1, 0.0, 0.16, z=3.17, seg=10)
    for z, ry, l, s, st in ((2.85, 0.18, 1.0, 1, "holz"), (2.55, -0.15, 0.86, -1, "holz_dunkel"), (2.25, 0.08, 1.1, 1, "holz"), (1.97, 0.25, 0.8, -1, "holz")):
        def fn(l=l, s=s, st=st):
            bm = bmesh.new()
            q = [(0.02, -0.095), (l - 0.13, -0.095), (l, 0), (l - 0.13, 0.095), (0.02, 0.095)]
            vorn = [bm.verts.new((a * s, -0.018, c)) for a, c in q]
            hint = [bm.verts.new((a * s, 0.018, c)) for a, c in q]
            bm.faces.new(vorn)
            bm.faces.new(hint[::-1])
            for i in range(5):
                bm.faces.new((vorn[i], vorn[(i + 1) % 5], hint[(i + 1) % 5], hint[i]))
            bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.006, segments=1, affect="EDGES")
            B.netz(st, bm, laengs=0)
            for i in range(3):
                B.kasten("linie", l * 0.5 - i * 0.12, 0.002, 0.012, s * l * 0.42, -0.0195, 0.035 - i * 0.032, r=0.0005)
        B.lage(fn, 0, -0.09, z, ry=0.03 * s, rz=-ry * 0.5)
        B.walze("stahl", 0.012, 0.012, 0.01, 0, -0.112, z, rx=math.pi / 2, seg=8)


# ---------- Umgebung ----------
def nah_am_ort(x, y, weit):
    return any(math.hypot(x - q[0], y - q[1]) < weit for q in map(punkt, ORTE))


def in_der_sicht(x, y, breit=0.985):
    """Zwischen Kamera und Ort darf nichts stehen. Die Kamera fährt auf die Gegenseite."""
    r = math.hypot(x, y)
    for w, _ in ORTE:
        q = (x * math.sin(w) + y * math.cos(w)) / max(r, 0.01)
        if q < -breit or (q > breit and r < 15):
            return True
    return False


def umgebung(B):
    for x, y, k, s in ((-5.6, 9.9, 1.0, 2), (5.9, 10.4, 1.3, 3), (-7.2, 12.0, 1.8, 11), (8.2, 13.0, 2.1, 12), (-9.8, 7.8, 1.1, 5), (9.6, 8.0, 1.2, 14)):
        B.fels(x, y, k, s)
    r = random.Random(21)
    kiefern = 0
    while kiefern < 74:
        x, y = r.uniform(-44, 44), r.uniform(-44, 44)
        weit = math.hypot(x, y)
        if weit < 12.0 or weit > 44 or (in_der_sicht(x, y) and weit < 22):
            continue
        kiefern += 1
        B.kiefer(x, y, r.uniform(7.5, 13.5), 100 + kiefern, 1.0 if weit < 26 else 0.7)
    n = 0
    while n < 13:
        x, y = r.uniform(-24, 24), r.uniform(-24, 24)
        if math.hypot(x, y) < 11.5 or in_der_sicht(x, y):
            continue
        n += 1
        B.fels(x, y, r.uniform(0.6, 1.5), 200 + n)
    n = 0
    while n < 16:
        x, y = r.uniform(-14, 14), r.uniform(-14, 14)
        if math.hypot(x, y) < 7.6 or nah_am_ort(x, y, 3.2) or in_der_sicht(x, y, 0.96):
            continue
        n += 1
        B.busch(x, y, r.uniform(0.8, 1.5), 300 + n)
    n = 0
    while n < 34:
        x, y = r.uniform(-12, 12), r.uniform(-12, 12)
        if math.hypot(x, y) < 5.2 or nah_am_ort(x, y, 1.9):
            continue
        n += 1
        B.fels(x, y, r.uniform(0.06, 0.24), 400 + n, 0.6, 0.12)
    n = 0
    while n < 420:
        x, y = r.gauss(0, 9), r.gauss(0, 9)
        if math.hypot(x, y) < 3.9 or nah_am_ort(x, y, 1.75) or math.hypot(x, y) > 24:
            continue
        # Gras wächst in Gruppen
        if noise.noise(Vector((x * 0.35, y * 0.35, 4))) < -0.02 and r.random() < 0.85:
            continue
        n += 1
        B.grasbueschel(x, y, r.uniform(0.35, 1.0), 500 + n)


def bergring(B):
    def stufe(x, per, saat):
        i, f = math.floor(x), x - math.floor(x)
        w = lambda q: random.Random((q % per) * 7919 + per * 31 + saat).random()
        return w(i) + (w(i + 1) - w(i)) * f * f * (3 - 2 * f)

    for r, hoch, fuss, spitze, saat in ((125, 30, 0x0B1A20, 0x16303A, 0), (230, 78, 0x0D222A, 0x37606C, 3)):
        n, P, F, C = 360, [], [], []
        a, b = _linear(fuss), _linear(spitze)
        for i in range(n):
            u = i / n
            w = u * math.tau
            y = hoch * (0.22 + 0.42 * (1 - abs(2 * stufe(u * 17, 17, saat) - 1)) + 0.24 * (1 - abs(2 * stufe(u * 47, 47, saat) - 1)) + 0.08 * stufe(u * 180, 180, saat))
            for k, dz in ((0, -3), (0.55, y * 0.55), (1, y)):
                P.append((math.sin(w) * (r + k * hoch * 0.7), math.cos(w) * (r + k * hoch * 0.7), dz))
                C.append(tuple(a + (b - a) * k * k * (0.5 + 0.5 * stufe(u * 90, 90, saat))))
            for k in range(2):
                p, q = i * 3 + k, ((i + 1) % n) * 3 + k
                F.append((p, q, q + 1, p + 1))
        B.roh("berg", P, F, [(0, 0)] * (4 * len(F)), None, C)


def baue():
    B = Bau()
    B.lage(lambda: torbogen(B), 0, PORTAL[1] + 0.35)
    B.am(WERKBANK, lambda: werkbank(B))
    B.am(WERKBANK, lambda: (holzkiste(B, 0.8, 0.6, 0.5), holzkiste(B, 0.6, 0.45, 0.35, 0.05, 0.02, 0.525, 0.3), holzkiste(B, 0.55, 0.5, 0.4, 0.75, -0.2, 0, -0.25)), 6.9, 2.35, -0.25)
    B.am(WERKBANK, lambda: holzstoss(B, 4, 1.1), 7.3, -2.6, 0.2)
    B.am(TISCH, lambda: tisch(B), 4.7, -1.05, -0.2)
    B.am(TISCH, lambda: (hocker(B, 0, 0, 0), hocker(B, 1.35, 0.9, 1)), 5.65, -1.25)
    B.am(TISCH, lambda: feuerstelle(B), 7.6, 1.05, 0, 0.95)
    B.am(TISCH, lambda: wegweiser(B), 7.7, -1.35, 0.15)
    B.am(TISCH, lambda: holzstoss(B, 3, 1.2), 7.4, 3.3, -0.8)
    B.am(TISCH, lambda: holzstoss(B, 5, 1.3), 9.6, -0.3, 0.3)
    umgebung(B)
    bergring(B)
    return B


def stoff(name):
    textur, farbe, _, rau, metall = STOFFE[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t = m.node_tree
    b = next(k for k in t.nodes if k.type == "BSDF_PRINCIPLED")
    ton = (*_linear(farbe), 1)
    b.inputs["Roughness"].default_value = rau
    b.inputs["Metallic"].default_value = metall
    if textur is None:
        b.inputs["Base Color"].default_value = ton
        if name in LEUCHTEN:
            b.inputs["Emission Color"].default_value = ton
            b.inputs["Emission Strength"].default_value = LEUCHTEN[name]
        return m
    bild = {}
    for art in ("farbe", "normal"):
        k = t.nodes.new("ShaderNodeTexImage")
        k.image = bpy.data.images.load(os.path.abspath(f"{TEX}/{textur}_{art}.jpg"), check_existing=True)
        k.image.colorspace_settings.name = "sRGB" if art == "farbe" else "Non-Color"
        bild[art] = k.outputs
    mal = _knoten(t, "ShaderNodeMix", 1.0, data_type="RGBA", blend_type="MULTIPLY")
    t.links.new(bild["farbe"][0], mal.inputs[6])
    mal.inputs[7].default_value = ton
    t.links.new(mal.outputs[2], b.inputs["Base Color"])
    t.links.new(_knoten(t, "ShaderNodeNormalMap", None, bild["normal"][0]).outputs[0], b.inputs["Normal"])
    return m


if __name__ == "__main__":
    leeren()
    B = baue()
    for name, d in B.netze.items():
        if not d["F"]:
            continue
        netz = bpy.data.meshes.new(name)
        netz.from_pydata(d["P"], [], d["F"])
        netz.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array(d["UV"], np.float32).ravel())
        netz.materials.append(stoff(name))
        netz.polygons.foreach_set("use_smooth", [True] * len(d["F"]))
        if name in ("nadeln", "gras", "berg"):
            f = netz.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
            f.data.foreach_set("color", np.c_[np.array(d["C"], np.float32), np.ones(len(d["C"]), np.float32)].ravel())
        if name in ("nadeln", "gras"):
            netz.normals_split_custom_set_from_vertices(d["N"])
        elif name != "berg":
            netz.set_sharp_from_angle(angle=math.radians(38 if name != "fels" else 60))
        o = bpy.data.objects.new(name, netz)
        bpy.context.scene.collection.objects.link(o)
        if name not in ("nadeln", "gras", "berg", "fels"):
            o.modifiers.new("n", "WEIGHTED_NORMAL").keep_sharp = True
        o.modifiers.new("d", "TRIANGULATE").keep_custom_normals = True
        print(f"{name:14s} {sum(len(f) - 2 for f in d['F'])} Dreiecke")
    ausgeben(os.path.abspath(ZIEL), export_vertex_color="ACTIVE")
