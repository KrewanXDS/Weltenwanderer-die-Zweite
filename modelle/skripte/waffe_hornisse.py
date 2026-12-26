"""LMG-249 (hornisse). Aufruf: python3 modelle/skripte/waffe_hornisse.py [--textur=2048]
Maße nach buildHornisse in src/weapons/waffen.js des alten Spiels (MIT). Gruppe `deckel` ist der Zuführungsdeckel mit
Drehpunkt vorn, `magazin` der Gurtkasten samt Gurt."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from baukasten import Werkbank, eck, kreis, linie, spiegel  # noqa: E402
from waffen import abzug, buegel, feuerdaempfer, gehaeuse, pistolengriff, schlitze, stifte, taste  # noqa: E402
from waffenteile import OLIV, bauen, draht, farbring, mantel_ohne, raendel, zweibein  # noqa: E402

HAND = dict(neig=0.36, abzug=(0.002, -0.013, -0.048), vorn=(-0.016, -0.028, -0.275), magazin=(-0.03, -0.085, -0.125), verschluss=(0.040, 0.030, -0.116), deckel=(-0.005, 0.088, -0.05))


def hornisse():
    K, y, S, P, O = Werkbank(), 50, "stahl", "poly", dict(farbe=OLIV)
    pistolengriff(K, v0=-4, y0=5, l=102, w=20, b=29, t=45)
    K.platte(S, [(-60, 12, 2), (-54, 3, 3), (-20, 0, 2), (66, 0, 2), (70, 12, 2)], 25, fase=1.2)
    buegel(K, [(68, 1, 4), (64, -16, 3.4), (54, -25, 3), (32, -26, 3), (18, -18, 3), (12, -4, 4)], 14, 3.2, stoff=S)
    abzug(K, 42, 2, 25)
    stifte(K, [(-46, 7, 3), (58, 7, 3), (38, 6, 2.2)], 25)
    K.bolzen(S, 0, 8, 14, 4, 34)
    K.bolzen("lack", 17.1, 8, 14, 2.6, 0.4, farbe=0xB03020)
    # Gehäuse aus Stahlblech mit Führungsschienen und Nieten
    gehaeuse(K, S, [(17, 10, 1), (20.5, 14, 1.5), (20.5, 58, 1.5)], -128, 200, (104, 176, 32, 47, 9))

    def seite(s):
        K.platte(S, eck(-118, 96, 24, 31, 2), 2.2, x=s * 20.6, fase=0.7)
        K.platte(S, [(-118, 38, 2), (60, 38, 2), (50, 52, 2), (-118, 52, 2)], 1.6, x=s * 20.6, fase=0.6)
        for i in range(9):
            K.dreh(S, [(-0.5, 0), (-0.5, 2.7), (0, 2.7), (0.8, 2.5), (1.5, 1.5), (1.7, 0)], x=s * 20.4, y=18, v=-112 + i * 25 + (60 if i > 7 else 0), achse="x" if s > 0 else "-x", seg=14)
    K.beid(seite)
    K.schrift("LMG-249", -1, 21.5, 41.5, 34, 6.6)
    K.schrift("5.56 - NR 03317", -1, 21.5, 42.4, -12, 3.4)

    def verschluss():
        K.kasten("blank", 8, 40, 138, 12, 13, 76, fase=1.2, hell=0.6)
        K.dreh(S, [(0, 0), (0, 4), (15, 4), (16, 6), (17, 7), (31, 7), (32, 6), (32, 0)], x=19, y=30, v=116, achse="x", seg=22)
        K.kasten(S, 20, 30, 116, 5, 10, 22, fase=1)
    K.gruppe("verschluss", (0, y, 140), verschluss)
    K.strang(S, spiegel([(19.5, 57, 1), (19.5, 63, 2), (15, 69, 2)]), -126, 38, fase=1.2)
    K.strang(S, spiegel([(10, 68), (8.6, 70.4, 0.8)]), -112, 20, fase=1)
    for i in range(7):
        K.kasten(S, 0, 70.6, -100 + i * 9, 14, 0.9, 3, fase=0.3)
    K.deckel(S, [(-9, -122, 2), (9, -122, 2), (7, -113, 2), (-7, -113, 2)], 66, 72.5, fase=0.8)
    for v in (-20, 8):
        K.beid(lambda s: K.schraube(s * 12.4, 69, v, 2.4, "y", h=0.6))
    K.strang(S, [(-21, 57, 1), (-6, 57, 0.5), (-6, 60, 0.5), (-24, 60, 1)], 96, 170, fase=0.6)
    K.strang(S, eck(-20, 20, 52, 57.5, 0.8), 38, 196, fase=0.6)
    K.bolzen(S, 0, 63, 197, 5, 44)

    def deckel():
        K.strang(S, spiegel([(21, 66, 1), (21.5, 74, 2.5), (14, 83, 3)]), 34, 196, fase=1.6)
        K.strang(S, [(4, 58, 0.5), (21, 58, 1), (21, 67, 0.5), (4, 67, 0.5)], 40, 194, fase=0.6)
        for a, b in ((40, 98), (168, 194)):
            K.strang(S, eck(-21, 5, 58, 67, 0.8), a, b, fase=0.6)
        for i in range(3):
            K.platte(S, eck(50 + i * 48, 82 + i * 48, 70, 75, 2.4), 1.4, x=21.3, fase=0.6)
        K.beid(lambda s: taste(K, s, 20.5, 70, 40, 7, 10))
        K.schiene(66, 186, 91, fuss=9, s=S)
        # Kimme: Lochvisier auf Stellschiene
        K.kasten(S, 0, 85, 48, 26, 5, 24, fase=0.8)
        K.beid(lambda s: K.platte(S, [(40, 86, 1), (58, 86, 1), (55, 104, 2), (44, 106, 2)], 2.6, x=s * 10.6, fase=0.7))
        K.strang(S, spiegel([(4, 87, 0.5), (4, 92, 1.5), (7.4, 97, 2.5), (7.4, 107, 3.5), (3.4, 109.6, 2)]), 47, 50, fase=0.6, loecher=[kreis(0, 102, 5, 28)])
        K.dreh(S, [(0, 0), (0, 5.4), (5, 5.4), (6, 4.6), (6, 0)], x=10.6, y=93, v=48, achse="x", seg=48, rf=raendel(12, 0.5, 5))
    K.gruppe("deckel", (0, 63, 197), deckel)
    # Lauf, Gasrohr, Korn
    K.dreh(S, [(196, 0), (196, 17), (216, 17), (217, 13), (300, 12.4), (301, 11), (560, 9.6), (561, 8), (561, 0)], y=y)
    K.dreh(S, [(196, 0), (196, 11), (432, 11), (433, 12.6), (446, 12.6), (447, 11), (452, 0)], y=24, seg=26)
    K.platte(S, [(404, 14, 3), (438, 14, 3), (438, 62, 3), (430, 66, 2), (412, 66, 2), (404, 60, 3)], 24, fase=2)
    K.platte(S, [(410, 64), (432, 64), (428, 92, 2), (416, 92, 2)], 9, fase=1)
    K.bolzen(S, 0, 97, 422, 1.05, 11, "y", fase=0.2)
    K.beid(lambda s: K.platte(S, [(414, 88, 0.5), (430, 88, 0.5), (428, 110, 2.5), (418, 110, 2.5)], 1.8, x=s * 6.4, fase=0.5))
    K.kasten(S, 0, 90, 422, 14.4, 4, 15, fase=0.6)
    feuerdaempfer(K, y, 563, 612, 11.6, 4.6, schlitze=6)
    farbring(K, 552, y, 9.7, 0xB15EF0)

    def tragegriff():
        K.rohr(S, -8, 8, 17, 12, seg=30)
        draht(K, S, [(0, 15, 0), (0, 30, 0), (0, 42, 6), (0, 44, 22)], 3.6)
        K.huelle("gummi", [dict(v=v, y=44, b=t, t=t + 3, w=90, e=2.6) for v, t in ((16, 13), (22, 17), (60, 18), (98, 17), (104, 13))], n=20, fase=1.6)
        for i in range(6):
            K.kasten("gummi", 0, 34.6, 34 + i * 10, 13, 2, 4, fase=0.6)
    K.lage(tragegriff, y=y, v=226, rz=1.05)
    # Handschutz unten, Hitzeblech oben
    K.huelle(P, [dict(v=v, y=17, b=t + 2, t=t - 5, w=90, e=4) for v, t in ((199, 44), (206, 50), (330, 50), (352, 45), (358, 40))], n=28, fase=2)
    for i in range(9):
        K.huelle(P, [dict(v=220 + i * 13 + d, y=15.5, b=54.4, t=44.5, w=90, e=4) for d in (0, 6)], n=28, fase=1.4)
    loch = {0: schlitze(246, 392, 6, 15, 0.3, 0.75, 3), 4: schlitze(246, 392, 6, 15, 0.3, 0.75, 3), 2: schlitze(246, 392, 6, 15, 0.25, 0.75, 4), 1: schlitze(246, 392, 6, 15, 0.3, 0.7, 2), 3: schlitze(246, 392, 6, 15, 0.3, 0.7, 2)}
    mantel_ohne(K, S, [(17, 40), (17, 56), (9, 66), (-9, 66), (-17, 56), (-17, 40)], 240, 396, 1.6, lambda i: loch.get(i, []), (5,))
    # Schulterstütze
    K.platte(P, [(-128, 60, 4), (-330, 66, 4), (-340, -52, 6), (-318, -56, 6), (-292, -40, 10), (-232, 6, 16), (-128, 12, 6)], 34, fase=4,
             loecher=[[(-308, 34, 7), (-312, -18, 6), (-292, -14, 6), (-240, 26, 8), (-240, 36, 4)]])
    K.platte("gummi", [(-346, 66, 5), (-356, -54, 6), (-340, -56, 1), (-329, 67, 1)], 37, fase=3)
    K.platte(P, [(-318, 62, 3), (-310, 71, 5), (-196, 68, 6), (-180, 60, 3)], 30, fase=4)
    K.kasten(S, 0, 36, -131, 42, 48, 10, fase=1.6)
    for h in (24, 50):
        K.beid(lambda s: K.schraube(s * 21, h, -131, 3, "x" if s > 0 else "-x"))
    draht(K, S, [(-17, 40, -300), (-23, 42, -303), (-23, 42, -325), (-17, 40, -328)], 1.8)
    zweibein(K, 372, 0, l=215, b=30, spreiz=3)

    def kasten():
        K.platte(P, [(76, -100, 6), (172, -100, 6), (174, -14, 5), (168, -4, 2), (80, -4, 2), (74, -14, 5)], 74, x=-4, fase=3.5, **O)
        for i in range(4):
            K.beid(lambda s: K.platte(P, eck(84 + i * 22, 97 + i * 22, -90, -22, 3), 3, x=-4 + s * 37.4, fase=1.2, **O))
        K.platte(P, [(72, -22, 1.5), (176, -22, 1.5), (175, -12, 1.5), (73, -12, 1.5)], 78, x=-4, fase=1.4, **O)
        K.kasten(S, 0, -1, 122, 30, 9, 60, fase=1.2)
        K.kasten(S, -4, -52, 176, 18, 26, 4, fase=1)
        K.kasten(P, -27, 2, 131, 26, 14, 72, fase=1.5, **O)
        K.schrift("100 PATR. 5.56", -1, 43, -18.6, 158, 5, hell=0.6)
        # Gurt: Patronen quer zur Laufrichtung gestapelt, durch Glieder verbunden
        weg, l, naechst = linie([(-29, 4), (-31.5, 16), (-34, 30), (-36, 44), (-34, 54), (-25, 61.4), (-13, 62), (-1, 62)], 12), 0.0, 2.0
        for (ax, ay), (bx, by) in zip(weg, weg[1:]):
            d = math.hypot(bx - ax, by - ay)
            while naechst < l + d:
                t = (naechst - l) / d
                px, py, w = ax + (bx - ax) * t, ay + (by - ay) * t, math.atan2(by - ay, bx - ax)
                K.dreh("messing", [(104, 0), (104, 4.2), (104.6, 4.7), (105.4, 4.7), (106.4, 4), (107.2, 4.7), (139, 4.5), (142, 3), (146, 2.9), (146, 0)], x=px, y=py, seg=16)
                K.dreh("kupfer", [(146, 0), (146, 2.75), (152, 2.5), (158, 1.5), (161, 0)], x=px, y=py, seg=14)

                def glied():
                    for v in (114, 128):
                        K.dreh(S, [(v, 5), (v, 5.6), (v + 7, 5.6), (v + 7, 5)], seg=16, zu=True, hell=1.5)
                    K.kasten(S, 5.4, 4.2, 124, 7, 1.2, 6, fase=0.3, hell=1.5)
                K.lage(glied, x=px, y=py, rz=w)
                naechst += 10.6
            l += d
    K.gruppe("magazin", (0, 4, 122), kasten)
    K.punkt("muendung", 0, y, 614)
    K.punkt("visier", 0, 102, 48)
    K.punkt("auswurf", 21, 38, 140)
    return K


if __name__ == "__main__":
    bauen("hornisse", hornisse)
