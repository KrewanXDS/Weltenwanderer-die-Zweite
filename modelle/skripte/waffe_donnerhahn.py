""".44 Magnum (donnerhahn). Aufruf: python3 modelle/skripte/waffen.py donnerhahn

Maße und Formen aus src/weapons/waffen.js des alten Spiels (MIT).
"""
import math

from baukasten import Werkbank, eck, kreis, spiegel
from waffen import abzug, buegel, taste

KAMMERN = 14.4


def patrone(K, x, y):
    """Patrone in Kammerlage: Boden bei v = 28,4."""
    K.dreh("messing", [(28.4, 0), (28.4, 5.6), (29, 6.4), (30, 6.4), (30.6, 5.6), (56, 5.45), (56, 0)], x=x, y=y, seg=20)
    K.bolzen("kupfer", x, y, 28.3, 2.2, 0.5, "v", fase=0.1)
    K.dreh("kupfer", [(55, 0), (55, 5.3), (64, 5.1), (69, 3.4), (69, 0)], x=x, y=y, seg=20, hell=0.8)


# Maße der Hände, Erklärung in haende.py
HAND = dict(patrone=True, offen=(0,), kurz=True, rechts=((0.40, -0.12, -0.91), (-0.91, -0.02, -0.40), (0.034, -0.043, 0.004)), links=((0.48, -0.36, -0.80), (0.86, 0.0, 0.51), (-0.050, -0.064, -0.030)),
            spitzen=[(0.038, y, -0.048 + k * 0.007) for k, y in enumerate((-0.056, -0.075, -0.093, -0.108))],
            daumen=((-0.027, 0.004, -0.030), (-0.029, -0.014, -0.060)), abzug=(0.002, -0.022, -0.050),
            ellbogen=((0.17, -0.44, 0.38), (-0.28, -0.44, 0.36)), bogen=0.12)


def donnerhahn():
    K, y, E, ym = Werkbank(), 36, "edel", 21.6
    # Griff aus Gummi mit Fingermulden
    gr = [dict(v=v, y=h, b=b, t=t, w=w, e=2.6) for v, h, b, t, w in ((3, 6, 19.5, 36, -8), (0, -8, 25, 40, -14), (-6, -24, 30, 38, -20), (-13, -42, 32, 41, -22), (-21, -58, 32, 40, -22), (-29, -74, 33, 44, -20), (-35, -90, 34, 47, -16), (-38, -100, 33, 46, -12))]
    K.huelle("gummi", gr, weich=4, fase=2)
    K.huelle("griff", [dict(c, b=c["b"] + 0.8, t=c["t"] - 7) for c in gr[1:7]], weich=4, fase=0.4)
    K.beid(lambda s: K.dreh("messing", [(-1, 0), (-1, 5.4), (0.6, 5.4), (1.2, 4.8), (1.2, 0)], x=s * 15.4, y=-30, v=-8, achse="x" if s > 0 else "-x", seg=24, hell=0.8))
    K.schraube(16.6, -84, -32, 3, "x", "schlitz", stoff=E)
    # Rahmen mit Trommelfenster
    K.platte(E, [(-20, 27, 5), (-10, 44, 7), (4, 50.6, 3), (90, 50.6, 1), (90, 10, 2), (84, -8, 6), (60, -13, 6), (22, -12, 5), (6, -14, 6), (-16, -2, 8), (-26, 12, 6)], 17, fase=2, loecher=[eck(27.5, 75.5, -2.6, 45, 2.4)])
    bogen = [(math.cos(a) * 21.5, ym + math.sin(a) * 21.5) for a in (-1.2 + i / 14 * (math.pi + 1.6) for i in range(15))]
    K.strang(E, bogen + [(-17, ym - 10)], 14, 27.5, fase=1.6)
    K.platte(E, [(-14, 28, 4), (-4, 38, 4), (22, 38, 2), (24, 0, 3), (4, -8, 5), (-12, 0, 5)], 18.4, fase=0.5)
    for v, h in ((-6, 6), (14, -6), (4, 32)):
        K.beid(lambda s: K.schraube(s * 9, h, v, 2.6, "x" if s > 0 else "-x", "schlitz", h=0.6, stoff=E))
    taste(K, -1, 9.6, 26, 8, 9, 14, stoff=E, d=3.6, rillen=4)
    buegel(K, [(80, -8, 6), (79, -24, 4), (70, -36, 3.4), (48, -39, 3.2), (28, -34, 3.4), (17, -20, 5), (14, -10, 7)], 12, 3.4, stoff=E)
    abzug(K, 46, -8, 25, b=9, stoff=E)

    # Hahn mit geriffeltem Sporn, dreht sich um seinen Stift im Rahmen
    def hahn():
        K.platte("stahl", [(-22, 24, 3), (-6, 22, 3), (2, 44, 2), (-6, 47, 2), (-16, 46, 3), (-32, 53, 2.5), (-35, 49, 2.5), (-20, 38, 5)], 8, fase=1)
        for i in range(4):
            K.kasten("stahl", 0, 52.6 - i * 1.5, -31 + i * 3.4, 9.6, 1.2, 1.3, fase=0.3)
    K.gruppe("hahn", (0, 24, -10), hahn)
    # Lauf mit Laufschiene und Ausstoßergehäuse
    lk = [(math.cos(a) * 11.8, y + math.sin(a) * 11.8) for a in (-0.75 + i * 0.3 for i in range(6))]
    K.strang(E, spiegel([(5, 11, 3), (8.4, 15, 3), (8.4, 24, 2), *lk, (5.2, 48, 1), (5.2, 53, 0.8)]), 88, 246, fase=1.4, loecher=[kreis(0, y, 5.6, 22)])
    K.bolzen("loch", 0, y, 236, 5.7, 1, "v", fase=0)
    K.rohr(E, 84, 247, 7.6, 5.55, y=y, fase=0.6)
    for i in range(5):
        K.beid(lambda s: K.platte("loch", eck(112 + i * 25, 130 + i * 25, 48.4, 51, 1.2), 0.5, x=s * 5.1, fase=0))
    K.bolzen("stahl", 0, 18, 88, 3.4, 8, "v")
    K.beid(lambda s: K.strang("loch", eck(s * 8.3 - 0.4, s * 8.3 + 0.4, 17, 22, 1), 104, 200, fase=0))
    K.schrift(".44 MAGNUM", -1, 12.05, y - 2.6, 206, 5.4, hell=0.03)
    K.schrift("LANDWEHR - NR 7731", 1, 11.95, y - 2, 118, 4, hell=0.03)
    # Visierung: rotes Korn, Kimme mit weißem Rand
    K.platte("stahl", [(232, 52), (244, 52), (243, 60, 0.5), (240, 62, 0.4)], 3.2, fase=0.5)
    K.platte("lack", [(231.6, 54), (241.6, 54), (240.4, 61.2), (238.6, 61.2)], 2.4, fase=0.1, farbe=0xC03A18)
    K.platte("stahl", [(-4, 50, 0.5), (26, 50, 0.5), (24, 54, 1), (4, 55, 1)], 10, fase=0.7)
    K.strang("stahl", [(-8, 52, 0.5), (8, 52, 0.5), (7.4, 62, 0.6), (2, 62, 0.2), (2, 58, 0.2), (-2, 58, 0.2), (-2, 62, 0.2), (-7.4, 62, 0.6)], -4, 1, fase=0.5)
    for p in (eck(2.05, 3, 57.4, 61.4), eck(-3, -2.05, 57.4, 61.4), eck(-3, 3, 56.6, 57.5)):
        K.strang("lack", p, -4.12, -3.9, fase=0)

    # Trommel mit sechs Kammern
    kammern = [(math.cos(a) * KAMMERN, ym + math.sin(a) * KAMMERN) for a in (math.pi / 2 + i * math.pi / 3 for i in range(6))]

    def trommel():
        R = 22
        loch = [kreis(a, b, 5.7, 16) for a, b in kammern]

        def nut(w):
            d = math.cos((w - math.pi / 2 - math.pi / 6) * 6)
            r = R - 3.4 * math.sqrt((d - 0.2) / 0.8) if d > 0.2 else R
            return math.cos(w) * r, ym + math.sin(w) * r
        K.strang(E, kreis(0, ym, R, 64), 30.5, 44, fase=0.8, loecher=loch)
        K.strang(E, [nut(i / 96 * math.tau) for i in range(96)], 44, 73.5, enden=(0, 1.2), loecher=loch)
        K.dreh(E, [(73, 0), (73, 6), (75, 6), (75, 0)], y=ym, seg=20)
        for i in range(6):
            w = i * math.pi / 3 + 0.2
            K.lage(lambda: K.kasten("loch", 0, 0, 0, 0.5, 3.4, 5, fase=0), x=math.cos(w) * R, y=ym + math.sin(w) * R, v=36, rz=w)
        K.bolzen("stahl", 0, ym, 29, 4.4, 3, "v")
    K.gruppe("trommel", (0, ym, 52), trommel)
    # Je zwei benachbarte Patronen, so wie die Hand sie einsteckt. "patrone" ist das lose Paar in der Hand.
    for name, i in (("patronen_1", 0), ("patronen_2", 2), ("patronen_3", 4), ("patrone", 0)):
        K.gruppe(name, (0, ym, 52), lambda: [patrone(K, *k) for k in kammern[i:i + 2]])
    K.punkt("muendung", 0, y, 249)
    K.punkt("visier", 0, 62, -2)
    K.punkt("auswurf", 0, ym, 24)
    return K
