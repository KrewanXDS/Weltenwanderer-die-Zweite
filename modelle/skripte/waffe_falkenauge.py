"""AWR .300 (falkenauge). Aufruf: python3 modelle/skripte/waffe_falkenauge.py [--textur=2048]
Maße nach buildFalkenauge in src/weapons/waffen.js des alten Spiels (MIT). Der Verschluss dreht um den Lauf (y = 36 mm)."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from baukasten import Werkbank, eck, spiegel  # noqa: E402
from waffen import abzug, buegel, gehaeuse, pistolengriff, schlitze, stifte  # noqa: E402
from waffenteile import OLIV, bauen, draht, farbring, mantel_ohne, muendungsbremse, raendel, zweibein  # noqa: E402

HAND = dict(neig=0.21, abzug=(0.002, -0.015, -0.052), vorn=(-0.016, -0.026, -0.300), magazin=(-0.005, -0.055, -0.124), verschluss=(0.049, 0.004, 0.015))


def falkenauge():
    K, y, A, S, O = Werkbank(), 36, "alu", "stahl", dict(farbe=OLIV)
    pistolengriff(K, v0=-6, y0=2, l=102, w=12, b=30, t=46)
    # Systemhülse
    rund = [(math.cos(-math.pi / 2 + math.pi * (i + 0.5) / 11) * 17.6, y + math.sin(-math.pi / 2 + math.pi * (i + 0.5) / 11) * 17.6) for i in range(11)]
    gehaeuse(K, S, rund, 14, 216, (74, 156, 27, 47, 1))
    for v0, v1 in ((16, 72), (158, 214)):
        K.strang(S, spiegel([(10, 50), (10, 55, 0.5)]), v0, v1, fase=0.6)
    K.schiene(16, 212, 61, fuss=7, s=S)

    def verschluss():
        K.dreh("blank", [(-46, 0), (-46, 6), (-44.6, 7.4), (-20, 9.4), (-19, 9.4), (150, 9.4), (150, 0)], y=y, seg=48, hell=0.75,
               rf=lambda a, w, r: r - 1.1 if a > -10 and r > 5 and math.sin(w * 6) > 0.72 else r)
        K.dreh(S, [(-58, 0), (-58, 8), (-56, 10.4), (-16, 11.4), (-15, 10.4), (-15, 0)], y=y, seg=32)
        K.kasten("lack", 0, y + 10.6, -40, 2, 0.6, 5, fase=0.1, farbe=0xB03020)
        K.dreh(S, [(-13, 0), (-13, 11.6), (-12, 12.4), (8, 12.4), (9, 11.4), (9, 0)], y=y, seg=32)
        draht(K, S, [(9, 35, -2), (20, 31, -3), (33, 22, -8), (43, 11, -13)], 4.2, seg=14)
        K.lage(lambda: K.dreh("griff", [(-12, 0), (-12, 5.4), (-9, 7.6), (0, 9.2), (9, 9.8), (14, 8), (16, 4.4), (16, 0)], achse="-y", seg=26), x=47.5, y=5.6, v=-15, rz=0.88)
    K.gruppe("verschluss", (0, y, 0), verschluss)
    # Aluminiumschaft
    K.platte(A, [(-70, 30, 2), (-70, 10, 4), (-44, -2, 6), (-22, -3, 2), (18, -4, 2), (22, 2, 2), (78, 2, 1), (78, -14, 2.5), (170, -12, 2.5), (172, 4, 4), (230, 4, 1), (230, 30, 1.5)], 42, fase=2, **O)
    K.beid(lambda s: K.platte(A, [(-60, 14, 3), (70, 10, 3), (70, 26, 3), (-60, 26, 3)], 1.6, x=s * 21, fase=0.7, **O))
    K.schrift("AWR .300", -1, 21.9, 14.4, 60, 6)
    K.schrift("NR 0098", -1, 21.9, 15, 8, 3.4)
    K.band(A, [(78, -4, 4), (74, -20, 3.4), (64, -28, 3), (36, -29, 3), (22, -22, 3), (15, -8, 4)], 14, 3.2, fase=0.8, **O)
    abzug(K, 46, -1, 25, b=8, stoff="blank")
    K.platte(S, [(74, -2, 1), (79, -6, 1), (80, -24, 2), (73, -20, 2)], 12, fase=1)
    stifte(K, [(60, 7, 2.6), (36, 7, 2.6)], 42)
    for v, h in ((-34, 8), (176, 14)):
        K.beid(lambda s: K.schraube(s * 21, h, v, 3.4, "x" if s > 0 else "-x"))
    K.lage(lambda: K.platte(S, [(-4, -3, 1.5), (15, -2.4, 2), (15, 2.4, 2), (-4, 3, 1.5)], 4, fase=0.8), x=20, y=38, v=4, rx=0.5)
    loch = {2: schlitze(240, 460, 5, 33, 0.3, 0.65), 6: schlitze(240, 460, 5, 33, 0.3, 0.65), 1: schlitze(240, 460, 5, 33, 0.3, 0.7), 7: schlitze(240, 460, 5, 33, 0.3, 0.7), 0: schlitze(240, 390, 3, 33, 0.35, 0.65)}
    mantel_ohne(K, A, [(-13, -6), (13, -6), (22.5, 4), (22.5, 27), (18, 32), (-18, 32), (-22.5, 27), (-22.5, 4)], 228, 470, 3.2, lambda i: loch.get(i, []), (4,), **O)
    K.strang(A, [(-14, -7, 1), (14, -7, 1), (23, 3, 1), (23, 28, 1), (18, 32, 1), (14, 30, 0.5), (14, 12, 6), (-14, 12, 6), (-14, 30, 0.5), (-18, 32, 1), (-23, 28, 1), (-23, 3, 1)], 466, 474, fase=1, **O)
    # Kannelierter Lauf mit Mündungsbremse
    K.dreh(S, [(214, 0), (214, 15), (262, 15), (280, 12.6), (300, 12.3), (309, 12.3), (314, 12.25), (740, 10.9), (748, 10.8), (752, 10.8), (784, 10.6), (785, 9), (785, 0)], y=y, seg=60,
           rf=lambda a, w, r: r - 1.9 * min(1, (math.cos(w * 6) - 0.35) * 2.4) if 310 < a < 750 and math.cos(w * 6) > 0.35 else r)
    muendungsbremse(K, y, 785, 862, 27, 25, 5.6)
    farbring(K, 772, y, 10.7, 0xB15EF0)
    # Schaft hinten: Rückgrat, Wangenauflage, verstellbare Kappe
    K.strang(A, spiegel([(12, 6, 2), (18, 12, 2), (18, 32, 3), (12, 38, 3)]), -300, -68, fase=1.6, **O)
    K.platte(A, [(-190, 12, 2), (-316, 12, 1), (-316, -72, 6), (-296, -76, 6), (-268, -58, 8), (-226, -20, 14), (-186, 2, 8)], 27, fase=2.4,
             loecher=[[(-304, 0, 5), (-304, -50, 5), (-286, -52, 5), (-240, -10, 6), (-240, 0, 4)]], **O)
    K.platte("poly", [(-262, 44, 4), (-262, 62, 7), (-132, 62, 8), (-118, 50, 4), (-118, 44, 3)], 36, fase=6, **O)
    for v in (-232, -154):
        K.beid(lambda s: K.bolzen("blank", s * 7, 40, v, 3.6, 20, "y", hell=0.7))
    K.dreh(S, [(0, 0), (0, 8), (7, 8), (8, 7), (8, 0)], x=18, y=24, v=-190, achse="x", seg=48, rf=raendel(12, 0.7, 7.5))
    for q in (22, -38):
        K.bolzen("blank", 0, q, -322, 4.4, 24, "v", hell=0.7)
    K.platte(A, eck(-334, -328, -74, 44, 3), 30, fase=1, **O)
    K.platte("gummi", [(-352, 46, 6), (-356, -14, 30), (-352, -78, 6), (-334, -78, 1), (-334, 48, 1)], 38, fase=3.4)
    for i in range(9):
        K.kasten("gummi", 0, 34 - i * 12, -353.6, 30, 4, 4, fase=1)

    def magazin():
        K.platte(S, [(84, 16, 2), (84, -58, 3), (164, -52, 3), (164, 16, 2)], 25, fase=1.4)
        for i in range(3):
            q = i * 24
            K.beid(lambda s: K.platte(S, [(94 + q, -46, 2), (104 + q, -45, 2), (104 + q, -18, 2), (94 + q, -18, 2)], 1.4, x=s * 12.6, fase=0.6))
        K.platte("poly", [(80, -56, 3), (168, -50, 3), (168, -60, 4), (80, -67, 4)], 30, fase=1.8)
        K.dreh("messing", [(88, 0), (88, 6), (89, 6.6), (136, 6.2), (142, 4.2), (148, 4.1), (156, 2.6), (162, 0)], y=17, seg=18)
    K.gruppe("magazin", (0, -12, 124), magazin)
    zweibein(K, 428, -6, l=215, b=26, spreiz=4)
    # Zielfernrohr: Mittelrohr 34 mm, Okular hinten, Objektiv vorn
    a = 87
    T = dict(y=a, seg=48)
    K.dreh(A, [(-92, 19.5), (-92, 21.6), (-90.5, 22.8), (-58, 22.8), (-57, 21.8), (-55, 21.8), (-54, 22.6), (-34, 22.6), (-20, 17), (26, 17), (200, 17), (226, 27), (228, 28.6), (296, 28.6), (297.5, 27.6),
               (297.5, 25.6), (240, 25), (200, 15), (-34, 15), (-70, 18.4)], zu=True, rf=lambda q, w, r: r - (int(w / math.pi * 11) % 2) * 0.9 if -54.5 < q < -33 and r > 22.5 else r, **T)
    K.dreh("gummi", [(-99, 20.4), (-99, 23), (-97, 24.2), (-84, 23.6), (-83, 22)], zu=True, **T)
    K.kasten("lack", 0, a + 22.8, -44, 1.6, 0.5, 8, fase=0.1)
    K.rohr(A, 64, 118, 19.6, 16, **T)
    for achse, h, r in (("y", 42, 14), ("x", 38, 13), ("-x", 34, 14.5)):
        K.dreh(A, [(15, 0), (15, r - 3), (21, r - 3), (21.4, r - 1), (23, r - 1), (23.6, r), (h, r), (h + 1, r - 1), (h + 1, 0)], y=a, v=91, achse=achse, seg=60, rf=raendel(15, 0.7, r - 0.5))
    for i in range(9):
        K.lage(lambda: K.kasten("lack", 0, 0, -13.05, 0.6, 1.2 if i % 4 else 2, 0.4, fase=0), y=a + 22.3, v=91, ry=(i - 4) * 0.3)
    for v in (38, 160):
        K.strang(A, spiegel([(13, 55.6, 0.8), (13.6, 62, 0.8), (9.6, 67, 1.5), (9.6, a - 14)]), v - 10, v + 10, fase=0.8)
        K.rohr(A, v - 10, v + 10, 21.6, 16.5, fase=0.8, **T)

        def ohr(s):
            K.kasten(A, s * 21.6, a, v, 7, 11, 20, fase=0.9)
            for q in (-5.5, 5.5):
                K.schraube(s * 21.8, a + 5.4, v + q, 2.3, "y", h=1.4)
        K.beid(ohr)
        K.schraube(13.4, 59, v, 5, "x", h=4)
    K.glas(0, a, -72, 37, 37, 0x141A24, 0.93, rund=True)
    K.glas(0, a, 286, 50.8, 50.8, 0x2A1C3A, 0.9, rund=True)
    K.punkt("muendung", 0, y, 864)
    K.punkt("visier", 0, a, -92)
    K.punkt("auswurf", 18, 38, 112)
    return K


if __name__ == "__main__":
    bauen("falkenauge", falkenauge)
