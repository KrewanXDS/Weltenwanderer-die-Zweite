"""Ziele der Testhalle: Papierscheibe, Stahlplatte, Klappscheibe.

Aufruf:  python3 modelle/skripte/ziele.py
Ursprung am Boden unter der Mitte, die Vorderseite schaut nach +Z (zum Schützen).
Bewegliche Gruppen: papier.glb `scheibe`, stahl.glb `platte` (pendelt), klapp.glb `figur` (klappt nach hinten).
"""
import math
import os
import sys

import bpy
import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from baukasten import Werkbank, ZEICHEN, ausgeben, eck, kreis, leeren  # noqa: E402

ZIEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../spiel/karten/testhalle/ziele")
# Zehn Ringe, Ring 10 hat 2,5 cm Radius, jeder weitere 2,5 cm mehr. Dieselbe Zahl steht in ziel.gd.
RINGBREITE = 0.025
SCHEIBE = 0.56


def fuss(K, hoch, breite, v):
    """Standfuß aus Stahl mit zwei Pfosten aus Holz."""
    for s in (-1, 1):
        x = s * breite / 2
        K.kasten("stahl", x, 20, v, 60, 40, 520, fase=3, r=4)
        K.kasten("stahl", x, 100, v, 56, 140, 56, fase=2, r=3)
        K.kasten("holz", x, hoch / 2 + 40, v, 42, hoch - 60, 42, fase=2, r=2)
        K.schraube(x + s * 28, 120, v, 9, "x" if s > 0 else "-x", h=4)
    K.kasten("stahl", 0, 20, v + 180, breite, 30, 50, fase=2)


def scheibenbild(pfad):
    n = 1024
    b = Image.new("RGB", (n * 2, n * 2), (222, 214, 194))
    z = ImageDraw.Draw(b)
    m, je = n, RINGBREITE / SCHEIBE * n * 2
    for ring in range(1, 11):
        r = (11 - ring) * je
        schwarz = ring >= 7
        z.ellipse((m - r, m - r, m + r, m + r), fill=(28, 27, 26) if schwarz else (222, 214, 194), outline=(222, 214, 194) if schwarz else (40, 38, 36), width=5)
    for ring in range(1, 10):
        r = (10.5 - ring) * je
        for dx, dy in ((0, -1), (0, 1), (-1, 0), (1, 0)):
            e = je * 0.085
            for zug in ZEICHEN[str(ring)].split("|"):
                p = [(m + dx * r + (int(a[0]) - 2) * e, m + dy * r - (int(a[1]) - 3) * e) for a in zug.split()]
                z.line(p, fill=(222, 214, 194) if ring >= 7 else (40, 38, 36), width=6, joint="curve")
    z.rectangle((6, 6, 2 * n - 7, 2 * n - 7), outline=(120, 112, 98), width=4)
    a = np.asarray(b.resize((n, n), Image.LANCZOS), np.float32)
    rng = np.random.default_rng(3)
    grob = np.asarray(Image.fromarray((rng.random((24, 24)) * 255).astype(np.uint8)).resize((n, n), Image.BICUBIC), np.float32) / 255 - 0.5
    a = a * (1 + grob[..., None] * 0.10 + (rng.random((n, n, 1)) - 0.5) * 0.05)
    Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(pfad, quality=92)


def papier():
    K = Werkbank()
    fuss(K, 1780, 640, 0)
    K.kasten("holz", 0, 1790, 0, 700, 40, 42, fase=2)
    K.kasten("holz", 0, 1130, 0, 640, 40, 42, fase=2)
    K.kasten("holz", 0, 1460, 14, 610, 610, 8, fase=1)  # Rückwand
    for x in (-260, 260):
        for y in (1200, 1720):
            K.schraube(x, y, 8, 4, "-y") if False else K.bolzen("blank", x, y, 8.6, 5, 3, "v")
    return K


def papier_nachher(wurzel):
    pfad = "/tmp/scheibe.jpg"
    scheibenbild(pfad)
    h = SCHEIBE / 2
    netz = bpy.data.meshes.new("scheibe")
    netz.from_pydata([(-h, 0, -h), (h, 0, -h), (h, 0, h), (-h, 0, h)], [], [(0, 1, 2, 3)])
    uv = netz.uv_layers.new(name="UVMap").data
    for i, q in enumerate(((0, 0), (1, 0), (1, 1), (0, 1))):
        uv[i].uv = q
    m = bpy.data.materials.new("papier")
    m.use_nodes = True
    b = next(k for k in m.node_tree.nodes if k.type == "BSDF_PRINCIPLED")
    t = m.node_tree.nodes.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(pfad)
    t.image.pack()
    m.node_tree.links.new(t.outputs[0], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.92
    netz.materials.append(m)
    o = bpy.data.objects.new("scheibe", netz)
    o.location = (0, 0.006, 1.46)
    o.parent = wurzel
    bpy.context.scene.collection.objects.link(o)


def stahl():
    """Runde Platte, 40 cm, an zwei Ketten."""
    K = Werkbank()
    for s in (-1, 1):
        x = s * 420
        K.lage(lambda: K.kasten("stahl", 0, 900, 0, 50, 1840, 50, fase=3, r=4), x=x, v=260, rx=0.14)
        K.lage(lambda: K.kasten("stahl", 0, 900, 0, 50, 1840, 50, fase=3, r=4), x=x, v=-260, rx=-0.14)
        K.kasten("stahl", x, 24, 0, 60, 48, 640, fase=3, r=4)
    K.bolzen("stahl", 0, 1800, 0, 26, 940, "x", fase=3, seg=24)

    def platte():
        K.lage(lambda: K.strang("farbe", kreis(0, 0, 200, 48), -6, 6, fase=1.5, farbe=0xD9D6CC), y=1350)
        K.strang("farbe", [(x, y + 1350) for x, y in kreis(0, 0, 62, 32)], -7.2, -6, fase=0.3)
        for s in (-1, 1):
            x = s * 130
            K.bolzen("stahl", x, 1470, 0, 11, 26, "v", fase=1.5)
            for i in range(8):
                y = 1496 + i * 38
                g = kreis(0, 0, 1, 14)
                ring = [(math.cos(a) * 11, math.sin(a) * 23) for a in np.linspace(0, math.tau, 15)[:-1]]
                P, F = [], []
                for j, (a, b) in enumerate(ring):
                    n = math.hypot(a / 11, b / 23)
                    na, nb = a / 11 / n, b / 23 / n
                    for c, d in kreis(0, 0, 3.6, 6):
                        q = (a + na * c, b + nb * c, d)
                        P.append((x + (q[0] if i % 2 else q[2]), y + q[1], q[2] if i % 2 else q[0]))
                for j in range(len(g)):
                    for c in range(6):
                        F.append((j * 6 + c, j * 6 + (c + 1) % 6, ((j + 1) % 14) * 6 + (c + 1) % 6, ((j + 1) % 14) * 6 + c))
                K.teil("stahl", P, F)
    K.gruppe("platte", (0, 1800, 0), platte)
    return K


def klapp():
    """Mannscheibe aus Sperrholz: Kopf und Rumpf, klappt am Fuß nach hinten."""
    K = Werkbank()
    K.kasten("stahl", 0, 30, 0, 560, 60, 420, fase=4, r=5)
    K.kasten("stahl", 0, 82, 40, 400, 44, 150, fase=4, r=5)
    K.kasten("farbe", 0, 95, -150, 540, 110, 14, fase=2, farbe=0xE0A81E)

    def figur():
        K.bolzen("stahl", 0, 130, 0, 14, 480, "x", fase=2)
        rumpf = [(-120, 110, 4), (120, 110, 4), (190, 420, 30), (235, 900, 60), (225, 1330, 70), (150, 1420, 40), (62, 1440, 12),
                 (-62, 1440, 12), (-150, 1420, 40), (-225, 1330, 70), (-235, 900, 60), (-190, 420, 30)]
        K.strang("holz", rumpf, -9, 9, fase=1.2, farbe=0x4A5140)
        kopf = [(math.sin(a) * 100, 1550 - math.cos(a) * 125) for a in np.linspace(0, math.tau, 41)[:-1]]
        K.strang("holz", kopf, -9, 9, fase=1.2, farbe=0x4A5140)
        # Trefferzonen: weißer Rand um Kopf und Brust
        for m, r in ((1550, 62), (1130, 110)):
            K.strang("lack", [(x, y + m) for x, y in kreis(0, 0, r, 40)], -9.7, -8.9, fase=0.1, loecher=[[(x, y + m) for x, y in kreis(0, 0, r - 9, 40)]])
        K.kasten("holz", 0, 780, 24, 60, 1240, 30, fase=2)
        K.kasten("stahl", 0, 250, 12, 200, 240, 6, fase=1)
    K.gruppe("figur", (0, 130, 0), figur)
    return K


if __name__ == "__main__":
    for name in [a for a in sys.argv[1:] if not a.startswith("--")] or ["papier", "stahl", "klapp"]:
        leeren()
        w = globals()[name]().fertig(name, os.path.abspath(f"{ZIEL}/{name}.glb"), textur=1024, proben=4)
        if name == "papier":
            papier_nachher(w)
            ausgeben(os.path.abspath(f"{ZIEL}/{name}.glb"))
