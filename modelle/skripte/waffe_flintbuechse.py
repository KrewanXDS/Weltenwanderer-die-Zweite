"""Model 87 Pumpgun (flintbuechse), dazu der Holzschaft beider Flinten. Aufruf: python3 modelle/skripte/waffen.py flintbuechse

Maße und Formen aus src/weapons/waffen.js des alten Spiels (MIT).
"""
import math

from baukasten import Werkbank, eck, kreis, linie, spiegel
from waffen import abzug, buegel, gehaeuse, stifte

ROT = 0x7D1F18


def holzschaft(K, fisch=(-46, 26), kopf=46, h0=46, y0=6, senkung=0, hals=15, farbe=None):
    def S(v, oben, unten, b, w=90):
        return dict(v=v, y=(oben + unten) / 2, b=b, t=oben - unten, w=w, e=2.5)
    sch = [S(kopf, y0 + h0 / 2, y0 - h0 / 2, 40), S(kopf - 14, y0 + h0 / 2 - 2, y0 - h0 / 2 + 1, 40), S(20, hals, -25, 36, 86),
           S(-6, 11 + (hals - 15) * 0.35, -27, 33.5, 80), S(-30, 9.5, -31, 33.5, 77), S(-56, 10.5, -39, 36, 79), S(-84, 13 - senkung * 0.2, -48, 39, 83),
           S(-130, 13 - senkung * 0.4, -62, 42, 86), S(-210, 8 - senkung * 0.7, -84, 43, 88), S(-300, 2 - senkung, -109, 41, 90), S(-318, 1 - senkung, -114, 40, 90)]
    K.huelle("nuss", sch, n=32, weich=4, fase=0.6, farbe=farbe)
    fein = [dict(v=c[0], y=c[1], b=c[2] + 0.7, t=c[3] + 0.7, w=c[4], e=2.5) for c in linie([(q["v"], q["y"], q["b"], q["t"], q["w"]) for q in sch], 8) if fisch[0] < c[0] < fisch[1]]

    def form(x, y, v):
        g = 7 - (v - fisch[0]) * 0.03
        return (x * 0.93, min(y, g + 1.4), v) if y > g else (x, y, v)
    K.huelle("fisch", fein, n=32, fase=0.3, form=form)
    K.huelle("gummi", [dict(v=v, y=-56.5 - senkung, b=40 + d, t=115 + d, w=90, e=2.6) for v, d in ((-318, 0), (-322, 0), (-336, -1.4), (-340, -4))], n=32, fase=1.4)
    K.huelle("lack", [dict(v=v, y=-56.4 - senkung, b=40 + d, t=115 + d, w=90, e=2.5) for v, d in ((-316.6, 0.6), (-318.4, 0.6))], n=32, fase=0.2, farbe=0x15130F)


def schrotpatrone(K, x, y, v, achse="v"):
    """Volle Patrone, 58 mm lang. (x, y, v) = Mitte, der Messingboden liegt hinten (bei "y" unten)."""
    K.dreh("lack", [(-14, 0), (-14, 9.4), (-13, 10.1), (27, 10.1), (29, 9), (29, 0)], x=x, y=y, v=v, achse=achse, seg=24, farbe=ROT, hell=0.7)
    K.dreh("messing", [(-29, 0), (-29, 10.4), (-28.4, 11.2), (-27, 11.2), (-26.6, 10.3), (-12, 10.3), (-11.6, 9.8), (-11.6, 0)], x=x, y=y, v=v, achse=achse, seg=24)
    d = -29.1
    K.bolzen("kupfer", x, y + (d if achse == "y" else 0), v + (d if achse == "v" else 0), 3, 0.8, achse, fase=0.2)


# Maße der Hände, Erklärung in haende.py
HAND = dict(patrone=True, neig=0.25, kn=-0.020, hoch=-0.020, abzug=(0.003, -0.024, -0.074), vorn=(-0.016, -0.042, -0.375),
            ellbogen=((0.34, -0.30, 0.26), (-0.17, -0.36, -0.03)), bogen=0.2)


def flintbuechse():
    K, y, S, farbe = Werkbank(), 36, "stahl", 0x47301F
    holzschaft(K, kopf=47, h0=50, y0=13, senkung=4, hals=25, fisch=(-46, 12), farbe=farbe)
    # Gehäuse
    gehaeuse(K, S, [(12, -10, 3), (17.5, -5, 4), (17.5, 42, 6), (9.5, 55, 6)], 44, 238, (112, 188, 24, 43, 4))

    def verschluss():
        K.kasten("blank", 3, 34, 150, 14, 19.5, 84, fase=1.2, hell=0.66)
        K.kasten(S, 10, 40, 174, 1.6, 4, 22, fase=0.4)
    K.gruppe("verschluss", (0, y, 150), verschluss)
    # Ladeöffnung unten mit Zubringer
    K.platte("loch", eck(120, 214, -10.5, -9.8), 19, fase=0)
    K.platte("blank", [(122, -9.6), (205, -9.6), (212, -8), (205, -11, 0.4), (122, -11, 0.4)], 15, fase=0.3, hell=0.6)
    K.platte(S, [(44, -4, 2), (44, -14, 3), (58, -17, 3), (112, -16, 3), (118, -10, 1), (118, -4, 1)], 20, fase=1.4)
    buegel(K, [(108, -13, 5), (105, -28, 4), (92, -38, 3.6), (72, -39, 3.6), (56, -32, 4), (50, -14, 6)], 13, 3.6, stoff=S)
    abzug(K, 74, -14, 23, b=8, stoff="blank")
    K.bolzen(S, 0, -11, 100, 3.4, 25)
    K.bolzen("lack", 11.6, -11, 100, 3.5, 1.2, "x", farbe=0xB03020, fase=0)
    stifte(K, [(60, 0, 3), (104, 0, 3)], 35)
    K.schrift("MODEL 87", 1, 17.7, 2, 116, 6)
    K.schrift("KAL. 12/70", 1, 17.7, 2.6, 160, 3.4)
    # Lauf, Magazinrohr, Klemme
    K.dreh(S, [(236, 0), (236, 14.6), (252, 14.6), (262, 11.6), (701, 10.6), (701, 0)], y=y, seg=32)
    K.rohr(S, 700, 716, 10.7, 9.2, y=y, seg=32, fase=0.6)
    K.bolzen("loch", 0, y, 701.5, 9.3, 1, "v", fase=0)
    K.dreh(S, [(236, 0), (236, 13), (640, 13), (640, 14.4), (641, 15), (662, 15), (663.5, 13.6), (664, 6), (664, 0)], y=8, seg=72,
           rf=lambda a, w, r: r - (int(w / math.pi * 18 + 0.01) % 2) * 0.7 if 640 < a < 663 and r > 14 else r)
    K.strang(S, spiegel([(6, -9, 3), (15, -2, 6), (15, 14, 5), (8, 22, 3), (12.6, 30, 4), (12.6, 42, 5), (6, 49, 3)]), 612, 630, fase=1.2)
    K.beid(lambda s: K.schraube(s * 8.6, 22, 621, 3.6, "x" if s > 0 else "-x", h=2))

    # Vorderschaft zum Durchladen
    def pumpe():
        def p(v, t):
            return dict(v=v, y=5, b=t + 1, t=t, w=90, e=3)

        def form(x, h, v):
            return x, 24 + (h - 24) * 0.12 if h > 24 else h, v
        K.huelle("nuss", [p(338, 40), p(346, 47), p(500, 47), p(510, 41)], n=32, fase=2, form=form, farbe=farbe)
        for i in range(9):
            K.huelle("nuss", [p(359 + i * 15.4, 48.5), p(361 + i * 15.4, 50.4), p(366 + i * 15.4, 50.4), p(368 + i * 15.4, 48.5)], n=32, fase=0.8, form=form, farbe=farbe)
        K.rohr(S, 330, 338, 17, 13.3, y=8, seg=32)
        K.rohr(S, 510, 516, 17, 13.3, y=8, seg=32)
        K.beid(lambda s: K.kasten(S, s * 14.6, 12, 285, 2.2, 8, 110, fase=0.5, hell=1.4))
    K.gruppe("pumpe", (0, 8, 420), pumpe)
    # Lochkimme und Kornsattel mit Tritiumpunkt
    K.schiene(50, 108, 61, fuss=7, s=S)
    K.kasten(S, 0, 63, 66, 22, 5, 20, fase=0.8)
    K.beid(lambda s: K.platte(S, [(57, 64, 1), (76, 64, 1), (72, 80, 2), (61, 82, 2)], 2.6, x=s * 10.4, fase=0.7))
    K.strang(S, spiegel([(4, 65, 0.5), (4, 67, 1), (7.4, 71, 2.5), (7.4, 81, 3.5), (3.4, 83.6, 2)]), 64.5, 67.5, fase=0.6, loecher=[kreis(0, 76, 5.2, 26)])
    K.strang(S, spiegel([(12.8, 34, 4), (12.8, 42, 4), (7, 49, 3)]), 672, 694, fase=1)
    K.platte(S, [(673, 46, 1), (693, 46, 1), (690, 66, 1), (684, 76, 0.4), (681.5, 76, 0.4)], 2.4, fase=0.4)
    K.beid(lambda s: K.platte(S, [(674, 47, 1), (692, 47, 1), (690, 80, 3), (680, 80, 3)], 1.8, x=s * 6.6, fase=0.5))
    K.bolzen("glut", 0, 73.6, 681.4, 0.8, 0.5, "v", fase=0)
    # Patronenhalter links
    K.platte("poly", eck(76, 226, 4, 34, 3), 4, x=-19.6, fase=1.2)
    for i in range(6):
        v = 88 + i * 25
        schrotpatrone(K, -32, 10, v, "y")
        for h in (10, 28):
            K.rohr("gummi", h - 4, h + 4, 11.8, 9.9, x=-32, v=v, achse="y", seg=24, fase=0.4)
    # Lose Patrone für die Hand beim Nachladen, sitzt in der Ladeöffnung
    K.gruppe("patrone", (0, -2, 165), lambda: schrotpatrone(K, 0, -2, 165))
    K.punkt("muendung", 0, y, 718)
    K.punkt("visier", 0, 76, 66)
    K.punkt("auswurf", 18, 34, 150)
    return K
