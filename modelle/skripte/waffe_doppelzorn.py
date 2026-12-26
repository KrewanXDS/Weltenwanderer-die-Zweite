"""SxS 12 Doppelflinte (doppelzorn). Aufruf: python3 modelle/skripte/waffen.py doppelzorn

Maße und Formen aus src/weapons/waffen.js des alten Spiels (MIT).
"""
from baukasten import Werkbank, eck, spiegel
from waffe_flintbuechse import holzschaft, schrotpatrone
from waffen import abzug, buegel


# Maße der Hände, Erklärung in haende.py
HAND = dict(patrone=True, offen=(0,), neig=0.25, kn=0.012, hoch=-0.024, abzug=(0.003, -0.028, -0.036), vorn=(-0.016, -0.036, -0.215),
            ellbogen=((0.34, -0.30, 0.28), (-0.17, -0.34, 0.06)), bogen=0.2)


def doppelzorn():
    K, y, B, G, g = Werkbank(), 26, "brueniert", "edel", dict(hell=0.62)
    holzschaft(K, kopf=44, h0=48, y0=5, senkung=8)
    # Baskül mit Stoßboden, Gravurlinien und Verschlusshebel
    K.platte(G, [(36, 28, 2), (36, -16, 4), (60, -20, 4), (104, -18, 6), (118, -8, 7), (118, 4, 3), (112, 11, 1), (62, 11, 0.5), (62, 26, 1)], 45, fase=3.4, **g)
    K.strang(G, spiegel([(20, -2, 4), (27, 8, 5), (27, 30, 9), (14, 41, 8), (3, 40, 3)]), 44, 61.5, enden=(4, 0.6), **g)

    def seite(s):
        a = "x" if s > 0 else "-x"
        K.dreh(G, [(0, 0), (0, 11.4), (0.8, 11.2), (1, 0)], x=s * 13.4, y=y, v=61, seg=26, hell=0.8)
        K.bolzen("loch", s * 13.4, y, 61.9, 1.4, 0.5, "v")

        def linie(p):
            K.draht(B, [(s * 22.5, h, v) for v, h in p], 0.35, k=5, seg=5, hell=0.5)
        linie([(42, -11), (60, -15), (100, -13), (111, -5), (110, 5), (62, 7), (42, 18), (42, -11)])
        for i in range(4):
            v = i * 13
            linie([(52 + v, -8), (58 + v, -2), (54 + v, 3), (50 + v, -1), (54 + v, -4), (60 + v, 2), (66 + v, -6)])
        K.dreh(G, [(0, 0), (0, 6.4), (1, 5.8), (1, 0)], x=s * 22.4, y=-3, v=104, achse=a, seg=24, **g)
        K.schraube(s * 23.2, -3, 104, 3.6, a, "schlitz", h=0.6)
        K.schraube(s * 22.4, 8, 50, 2.6, a, "schlitz", h=0.5)
    K.beid(seite)
    K.platte(B, [(-26, 11, 2), (46, 27, 1), (46, 31, 2), (-26, 14, 2)], 12, fase=1.4)

    def hebel():
        def bau():
            K.bolzen(B, 0, 0, 4, 8, 9, "y", fase=1.6)
            K.platte(B, [(-38, 0, 2), (-30, 5, 2), (4, 3, 1), (4, -2, 1), (-26, -1, 2)], 9, fase=1.8)
        K.lage(bau, y=31.5, v=40, rx=0.2)
    K.gruppe("hebel", (0, 31.5, 44), hebel)
    K.kasten(B, 0, 18, -5, 8, 5, 15, fase=1.4)
    for i in range(4):
        K.kasten(B, 0, 20.8, -9 + i * 2.6, 7, 0.9, 1.2, fase=0.2)
    buegel(K, [(78, -17, 5), (74, -32, 3.6), (62, -42, 3), (34, -43, 3), (14, -37, 3), (4, -26, 3), (-26, -30, 2.6), (-44, -38, 2.4)], 12, 3, stoff=B)
    abzug(K, 34, -17, 21, b=6, stoff="blank")
    # Der vordere Abzug bleibt fest, gebraucht wird der hintere
    K.band("blank", [(55, -14, 7), (56, -23.2, 6), (53.8, -30.6, 4.4), (56.6, -36.5, 3.4), (60, -39, 2.4)], 6, 5, fase=1)

    def laeufe():
        def lauf(s):
            K.dreh(B, [(0, 9.6), (0, 13), (0.6, 13.6), (60, 13.4), (120, 12), (300, 11), (676, 10.6), (677.4, 9.8), (677.4, 9.2), (660, 9.2), (70, 9.6)], y=y, seg=36, zu=True)
            K.bolzen("loch", 0, y, 663, 9.4, 1, "v", fase=0)
            K.bolzen("loch", 0, y, 75, 9.8, 1, "v", fase=0)
        K.beid(lambda s: K.lage(lambda: lauf(s), x=s * 13.4, v=62, ry=s * 0.0036))
        K.platte(B, [(62, 4, 1), (116, 4, 2), (120, 14, 2), (120, 22, 1), (62, 22, 1)], 34, fase=2)
        K.platte(G, [(72, 6, 1), (92, 6, 1), (90, -9, 3), (76, -9, 3)], 9, fase=0.8, **g)
        K.platte(B, [(62, 28), (738, 30), (738, 40.6, 0.6), (62, 42, 0.6)], 8, fase=0.6)
        for i in range(66):
            K.kasten(B, 0, 42 - i * 10 * 0.00207 + 0.1, 68 + i * 10, 6.4, 0.7, 1.1, fase=0.2)
        K.platte(B, [(110, 13), (738, 17), (738, 23), (110, 23)], 9, fase=0.5)
        K.dreh("messing", [(-2, 0), (-2, 1.2), (0.4, 1.3), (1.6, 2), (2.8, 1.9), (4, 1), (4.3, 0)], y=40.6, v=733, achse="y", seg=16)

        # Vorderschaft aus Nussholz
        def p(v, u, b, o=20):
            return dict(v=v, y=(o + u) / 2, b=b, t=o - u, w=90, e=2.7)
        K.huelle("nuss", [p(119, -14, 46), p(150, -15, 48), p(230, -13, 47), p(300, -7, 44), p(326, 2, 38), p(334, 9, 28)], n=32, weich=3,
                 form=lambda x, h, v: (x, 15 + (h - 15) * 0.4 if h > 15 else h, v))
        K.huelle("fisch", [p(150, -15.4, 48.8), p(230, -13.4, 47.8), p(284, -9, 45.6)], n=32, weich=3, fase=0.3,
                 form=lambda x, h, v: (x * 0.96, 8 + (h - 8) * 0.1, v) if h > 8 else (x, h, v))
        K.dreh(B, [(0, 0), (0, 6), (1.2, 5.4), (1.4, 0)], y=-14.6, v=190, achse="-y", seg=20)
        K.platte(B, eck(118, 124, -13, 14, 3), 44, fase=2)
    K.gruppe("laeufe", (0, -3, 104), laeufe)
    # Eine Patrone je Lauf, sie sitzen beim Kippen in den Läufen. "patrone" ist die lose in der Hand.
    for name, s in (("patrone_r", 1), ("patrone_l", -1), ("patrone", 1)):
        K.gruppe(name, (0, -3, 104), lambda: schrotpatrone(K, s * 13.4, y, 62.8 + 29))
    K.punkt("muendung", 0, y, 741)
    K.punkt("visier", 0, 45.4, 64)
    K.punkt("auswurf", 0, 30, 58)
    return K
