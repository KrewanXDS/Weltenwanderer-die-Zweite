"""XM-E1 Energiegewehr (sternbrecher). Aufruf: python3 modelle/skripte/waffe_sternbrecher.py [--textur=2048]
Maße nach buildSternbrecher in src/weapons/waffen.js des alten Spiels (MIT). Spulen, Anzeige und Zelle leuchten."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from baukasten import Werkbank, achteck, kreis, spiegel  # noqa: E402
from waffen import abzug, buegel, klappvisier, pistolengriff, rotpunkt, schlitze, stifte, taste, wahlhebel  # noqa: E402
from waffenteile import bauen, gefaerbt  # noqa: E402

LICHT = 0x3FC6E8
HAND = dict(offen=(), neig=0.34, abzug=(0.002, -0.014, -0.049), vorn=(-0.016, -0.018, -0.300), magazin=(-0.005, -0.065, -0.108))


def sternbrecher():
    K, y, A, P, S, C = Werkbank(), 46, "alu", "poly", "stahl", dict(farbe=0x5C6063)
    pistolengriff(K, v0=-3, y0=2, l=100, w=19, b=29, t=45)
    K.platte(A, [(-120, 26, 1), (-120, 10, 5), (-92, 0, 6), (-24, 0, 3), (-18, -4, 1), (15, -4, 1), (20, 1, 2), (66, 1, 1), (68, -24, 3), (142, -20, 3), (146, 4, 5), (176, 12, 4), (176, 26, 1)], 29, fase=1.6)
    buegel(K, [(70, -2, 4), (66, -20, 3.4), (56, -28, 3), (32, -28, 3), (18, -20, 3), (12, -6, 4)], 14, 3.4)
    abzug(K, 43, 0, 25, b=8)
    stifte(K, [(38, 9, 2.4), (16, 12, 2.4)], 29)
    for v, h in ((-104, 17), (164, 19)):
        K.beid(lambda s: K.schraube(s * 14.5, h, v, 3.4, "x" if s > 0 else "-x"))
    wahlhebel(K, -8, 13, 14.5, w=24)
    taste(K, 1, 14.4, 12, 60, 12, 10)
    # Oberteil: gefräster Block mit Wartungsklappen
    K.strang(A, spiegel([(14.5, 26.6, 1), (22, 33, 2), (22, 58, 3), (13, 69, 2), (9, 70)]), -122, 178, fase=1.6, **C)
    K.schiene(-118, 176, 78, fuss=9)

    def seite(s):
        K.platte(A, [(-108, 34, 2), (-8, 34, 2), (2, 44, 2), (2, 57, 2), (-108, 57, 2)], 2, x=s * 22, fase=0.8, **C)
        K.platte(A, [(16, 34, 2), (166, 34, 2), (166, 57, 2), (26, 57, 2), (16, 47, 2)], 2, x=s * 22, fase=0.8, hell=0.8, **C)
        for v, h in ((-103, 38), (-103, 53), (-3, 53), (-14, 38), (161, 38), (161, 53), (31, 53), (21, 38)):
            K.schraube(s * 23, h, v, 2, "x" if s > 0 else "-x", h=0.5)
        for i in range(9):
            K.platte("loch", [(52 + i * 11, 37.5, 1.5), (56 + i * 11, 37.5, 1.5), (62 + i * 11, 53.5, 1.5), (58 + i * 11, 53.5, 1.5)], 0.6, x=s * 22.95, fase=0)
    K.beid(seite)
    K.schrift("XM-E1", 1, 23.1, 44.5, -96, 7.4)
    K.schrift("PROTOTYP 04", 1, 23.1, 38, -96, 3.4)
    gefaerbt(K, 0xD8A020, lambda: K.schrift("ACHTUNG HOCHSPANNUNG", -1, 23.1, 37.6, -8, 3), hell=0.6)

    def ladestand():
        """Links oben, zum Schützen geneigt"""
        K.kasten(P, 0, 1.4, 0, 15, 5, 40, fase=1.2)
        K.kasten("loch", 0, 4, 0, 11, 0.4, 34, fase=0)
        for i in range(6):
            K.kasten("glut", 1.6, 4.3, -13 + i * 5, 5, 0.3, 3, fase=0, farbe=LICHT, hell=0.7 if i < 5 else 0.1)
        K.kasten("glut", -3.4, 4.3, -1, 1.2, 0.3, 28, fase=0, farbe=LICHT, hell=0.3)
    K.lage(ladestand, x=-20.5, y=63, v=-66, rz=0.62)
    # Beschleuniger: Keramikrohr mit Kupferspulen, sichtbar hinter offenem Rahmen
    K.dreh("lack", [(176, 0), (176, 9), (470, 9), (470, 0)], y=y, farbe=0x8D887B, hell=0.4)
    for i in range(6):
        v = 200 + i * 40
        K.dreh("kupfer", [(v - 11, 0)] + [(v - 11 + k * 1.571, 16.2 + (1.1 if k % 2 else 0)) for k in range(15)] + [(v + 11, 0)], y=y, seg=28)
        for q in (-13.4, 11.2):
            K.dreh(P, [(v + q, 0), (v + q, 18.2), (v + q + 0.6, 18.8), (v + q + 1.8, 18.8), (v + q + 2.4, 18.2), (v + q + 2.4, 0)], y=y, seg=28, farbe=0x1B1B1D)
        K.rohr("glut", v + 18.4, v + 21, 11, 9, y=y, fase=0.3, farbe=LICHT, hell=0.9)
    loch = {2: schlitze(182, 440, 6, 32, 0.12, 0.88, 4), 6: schlitze(182, 440, 6, 32, 0.12, 0.88, 4)}
    K.mantel(A, achteck(26, 16, 71, 11, 11), 182, 440, 3.2, lambda i: loch.get(i, schlitze(182, 440, 6, 30, 0.25, 0.75, 3) if i % 2 else []), **C)
    rahmen = spiegel([(16, 13, 1.5), (29, 26, 1.5), (29, 61, 1.5), (16, 74, 1.5)])
    K.strang(A, rahmen, 176, 186, fase=1.4)
    K.schiene(178, 440, 78, fuss=8)
    K.huelle(P, [dict(v=v, y=13, b=t + 12, t=t - 8, w=90, e=4) for v, t in ((190, 30), (200, 34), (400, 34), (424, 28))], n=28, fase=2)
    K.huelle("griff", [dict(v=v, y=12.4, b=t + 13, t=t - 7.6, w=90, e=4) for v, t in ((214, 34), (390, 34))], n=28, fase=0.6)
    # Kühlrippen und Mündung mit vier Elektroden
    K.strang(A, rahmen, 436, 446, fase=1.4, loecher=[kreis(0, y, 12, 24)])
    K.dreh(S, [(444, 0), (444, 13), (556, 12), (556, 0)], y=y)
    for i in range(13):
        K.strang(A, achteck(23 - i * 0.35, y - 23 + i * 0.35, y + 23 - i * 0.35, 10), 451 + i * 7, 453.6 + i * 7, fase=0.6, hell=1.5, **C)
    for x, q in ((17, 14), (-17, 14), (17, -14), (-17, -14)):
        K.bolzen("blank", x * 0.85, y + q * 0.85, 495, 1.8, 100, "v", hell=0.7)
    K.strang(S, [(*q, 1.4) for q in achteck(19, y - 19, y + 19, 8)], 546, 556, fase=1.2)
    for i in range(4):
        K.lage(lambda: K.platte(S, [(552, 11), (552, 19, 1), (590, 17, 2), (604, 12, 2), (604, 9, 1), (590, 10.4, 1)], 8, fase=1.2), y=y, rz=math.pi / 4 + i * math.pi / 2)
    K.rohr("glut", 556, 560, 9.6, 7.2, y=y, fase=0.4, farbe=LICHT, hell=1.0)
    K.bolzen("loch", 0, y, 556, 7.2, 2, "v", fase=0)
    K.dreh("lack", [(540, 12), (540, 14.2), (543, 14.2), (543, 12)], y=y, farbe=0xF5A623, hell=0.5, zu=True)
    # Kabel und Kondensatoren
    K.draht("gummi", [(-20, 30, 150), (-29, 26, 172), (-31, 22, 210), (-29, 20, 260), (-24, 20, 290)], 3.2)
    K.draht("gummi", [(-18, 24, 156), (-26, 18, 178), (-28, 14, 214), (-26, 13, 250), (-22, 14, 276)], 2.6, farbe=0x5A2015)
    K.beid(lambda s: K.rohr(S, 0, 7, 5, 3, x=s * 23, y=30, v=146, seg=18))
    # Schulterstütze
    K.dreh(A, [(-250, 0), (-250, 14), (-249, 15), (-121, 15), (-120, 14), (-120, 0)], y=44)
    K.dreh(S, [(-129, 0), (-129, 19), (-128.2, 19.6), (-122, 19.6), (-121.2, 19), (-121.2, 0)], y=44, seg=36, rf=lambda a, w, q: q - 2 if q > 15 and (w % (math.pi / 3)) < 0.32 else q)
    K.strang(P, spiegel([(13, 22, 5), (20, 30, 5), (20, 54, 7), (12, 64, 5)]), -306, -170, fase=2)
    K.platte(P, [(-304, 28, 1), (-304, -56, 6), (-284, -58, 6), (-262, -42, 8), (-236, -10, 10), (-180, 16, 8), (-172, 28, 1)], 27, fase=2.4,
             loecher=[[(-290, 14, 5), (-290, -34, 5), (-274, -34, 6), (-246, 2, 6), (-222, 14, 5)]])
    K.platte("gummi", [(-318, 63, 5), (-322, 0, 25), (-318, -60, 6), (-303, -60, 1), (-303, 64, 1)], 38, fase=3)
    for i in range(9):
        K.kasten("gummi", 0, 50 - i * 12, -319, 32, 4, 4, fase=1)
    for i in range(3):
        K.beid(lambda s: K.bolzen("loch", s * 20.1, 42, -206 - i * 26, 4, 0.8, fase=0))

    def zelle():
        K.platte(P, [(76, 16, 2), (78, -96, 4), (140, -92, 4), (138, 16, 2)], 27, fase=2)

        def flanke(s):
            K.platte(A, [(84, -84, 3), (133, -81, 3), (131, -30, 3), (84, -30, 3)], 2, x=s * 14, fase=0.8, **C)
            K.platte("glut", [(90, -76, 1.4), (93, -76, 1.4), (93, -36, 1.4), (90, -36, 1.4)], 0.6, x=s * 15, fase=0.1, farbe=LICHT, hell=0.9)
            for i in range(5):
                K.kasten("loch", s * 15, -40 - i * 8, 113, 0.5, 3, 28, fase=0)
            K.kasten("kupfer", s * 6, 16.4, 106, 4, 1.4, 34, fase=0.4)
        K.beid(flanke)
        K.platte("gummi", [(73, -94, 3), (145, -89.6, 3), (145, -100, 4), (73, -105, 4)], 31, fase=2)
        K.schrift("ZELLE 40", 1, 14.1, -25, 88, 4.4, hell=0.5)
    K.gruppe("magazin", (0, -22, 106), zelle)
    klappvisier(K, 424, 78, vorn=True)
    a = rotpunkt(K, 56, 78, h=38, b=35, hoch=28, l=60, haube=26)
    K.punkt("muendung", 0, y, 606)
    K.punkt("visier", 0, a, 28)
    K.punkt("auswurf", 23, 44, 100)
    return K


if __name__ == "__main__":
    bauen("sternbrecher", sternbrecher)
