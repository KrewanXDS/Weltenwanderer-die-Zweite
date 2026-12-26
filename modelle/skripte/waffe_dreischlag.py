"""BR-7 Battle Rifle (dreischlag). Aufruf: python3 modelle/skripte/waffe_dreischlag.py [--textur=2048]
Maße nach buildDreischlag in src/weapons/waffen.js des alten Spiels (MIT). Teile wie in waffen.py."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from baukasten import Werkbank, achteck, eck, spiegel  # noqa: E402
from waffen import abzug, buegel, gehaeuse, klappvisier, magazin, pistolengriff, schlitze, stifte, taste, wahlhebel  # noqa: E402
from waffenteile import FDE, bauen, farbring, gefaerbt, muendungsbremse, raendel  # noqa: E402

HAND = dict(neig=0.38, abzug=(0.002, -0.015, -0.048), vorn=(-0.016, -0.008, -0.318), magazin=(-0.005, -0.085, -0.115), verschluss=(-0.033, 0.048, -0.118))


def dreischlag():
    K, y, A, F = Werkbank(), 42, "alu", dict(farbe=FDE)
    gefaerbt(K, FDE, lambda: pistolengriff(K, v0=-3, y0=1, l=100, w=21, b=29, t=46))
    K.platte(A, [(-98, 27.6, 1), (-98, 6, 5), (-84, 0, 4), (-24, -1, 3), (-18, -5, 1), (15, -5, 1), (20, 0, 2), (62, 0, 1), (64, -24, 2.5), (148, -20, 2.5), (150, 6, 4), (170, 14, 3), (170, 27.6, 1)], 25, fase=1)
    K.platte(A, [(64, 20, 3), (66, -22.5, 2), (146, -18.5, 2), (147, 20, 3)], 32.5, fase=2.2)
    for i in range(4):
        K.beid(lambda s: K.kasten(A, s * 16.4, 0, 78 + i * 18, 1.4, 26, 6, fase=0.5, r=2.5))
    buegel(K, [(66, -3, 4), (62, -20, 3.4), (52, -28, 3), (32, -28, 3), (18, -21, 3), (12, -8, 4)], 13, 3.2)
    abzug(K, 42, -1, 24)
    stifte(K, [(-82, 15, 3.4), (160, 21, 3.4), (40, 9, 2.4), (16, 13, 2.4)], 25)
    wahlhebel(K, -8, 14, 12.5, w=32)
    wahlhebel(K, -8, 14, 12.5, l=13, w=32, seite=1)
    taste(K, 1, 16, 12, 64, 12, 10)
    taste(K, -1, 12, 14, 56, 18, 9, rillen=5)
    gehaeuse(K, A, [(12.5, 28, 1), (18, 34, 2), (18, 57, 2.5), (12, 66, 2), (9, 67.5)], -98, 170, (58, 132, 36, 54, 7))
    K.schiene(-96, 170, 75, fuss=9)
    K.beid(lambda s: K.platte(A, [(-88, 38, 2), (44, 38, 2), (36, 53, 2), (-88, 53, 2)], 1.6, x=s * 18, fase=0.6))
    K.schrift("BR-7", -1, 18.9, 42.6, 20, 7)
    K.schrift("7.62 × 51", -1, 18.9, 43.6, -10, 3.4)
    K.schrift("S-E-3", 1, 12.7, 3, -4, 2.6)

    def verschluss():
        K.bolzen("blank", 0, y + 2, 92, 11.6, 88, "v", fase=1.4, hell=0.6)
        K.kasten("stahl", 10.4, y + 7, 112, 3, 5, 26, fase=0.6)
        K.dreh("stahl", [(0, 0), (0, 4.6), (16, 4.6), (17, 6.6), (18, 7.4), (30, 7.4), (31, 6.4), (31, 0)], x=-16, y=48, v=118, achse="-x", seg=22)
    K.gruppe("verschluss", (0, y, 95), verschluss)
    K.kasten("loch", -18.2, 48, 92, 0.6, 5, 60, fase=0)
    K.platte(A, [(40, 34, 1), (57, 35, 1), (57, 54, 1), (44, 56, 3)], 9, x=17, fase=2)
    # Fester Schaft mit Wangenauflage
    K.strang("poly", spiegel([(11, 8, 4), (18, 18, 5), (18.5, 46, 8), (11, 57, 5)]), -200, -97, fase=2, **F)
    K.platte("poly", [(-120, 53, 6), (-306, 56, 3), (-306, -66, 7), (-286, -66, 7), (-262, -46, 10), (-205, -24, 10), (-190, 2, 12), (-120, 8, 6)], 33, fase=4,
             loecher=[[(-280, 14, 5), (-280, -28, 6), (-258, -26, 6), (-216, -8, 6), (-208, 14, 6)]], **F)
    K.platte("poly", [(-292, 52, 2), (-290, 66, 5), (-190, 66, 6), (-172, 56, 3), (-172, 50, 1)], 37, fase=4, **F)
    for v in (-262, -206):
        K.beid(lambda s: K.schraube(s * 18.4, 57, v, 4.4, "x" if s > 0 else "-x"))
    K.platte("gummi", [(-326, 56, 5), (-330, 0, 25), (-326, -68, 6), (-314, -68, 1), (-314, 58, 1)], 39, fase=3)
    K.platte(A, eck(-314.5, -305.5, -62, 52, 2), 30, fase=0.8)
    for i in range(6):
        K.beid(lambda s: K.kasten("gummi", s * 18.6, 46 - i * 19, -320, 3, 6, 8, fase=1))
    # Handschutz, Lauf, Gasblock
    seite = schlitze(182, 470, 4, 58, 0.12, 0.42) + schlitze(218, 434, 3, 58, 0.58, 0.88)
    loch = {2: seite, 6: seite, 0: schlitze(182, 470, 6, 33)}
    K.mantel(A, achteck(23.5, 12, 67, 9, 7), 172, 478, 3, lambda i: loch.get(i, []), **F)
    K.strang(A, spiegel([(15, 9, 1), (26, 20, 1), (26, 60, 1), (16, 69, 1)]), 170, 178, fase=1)
    K.schiene(171, 478, 75, fuss=8)
    K.dreh("stahl", [(170, 0), (170, 16), (200, 16), (202, 12), (360, 11), (361, 10), (570, 9.6), (571, 8), (571, 0)], y=y)
    K.kasten("stahl", 0, 47, 400, 24, 30, 28, fase=1.5)
    K.bolzen("stahl", 0, 60, 300, 3.4, 200, "v")
    muendungsbremse(K, y, 570, 640, 25, 25, 5)
    farbring(K, 562, y, 9.7, 0x4AA8FF)
    magazin(K, 69, 143, 14, -128, 26, kruemm=7, neig=3, rippen=4, schacht=-22)
    klappvisier(K, -76, 75)
    klappvisier(K, 458, 75, vorn=True)
    # Röhrenvisier mit freier Durchsicht
    a, vz, R, ri = 113, 60, 18.6, 15.6
    K.dreh(A, [(vz - 36, ri + 0.5), (vz - 36, R), (vz - 35, R + 1), (vz - 25, R + 1), (vz - 24, R - 0.6), (vz + 22, R - 0.6), (vz + 23, R + 1.4), (vz + 41, R + 1.4), (vz + 42, R + 0.4), (vz + 42, ri), (vz + 3, ri - 0.6)], y=a, seg=44, zu=True)
    for i in range(6):
        K.rohr(A, vz - 34 + i * 1.5, vz - 33.2 + i * 1.5, R + 1.6, R, y=a, seg=44, fase=0.2)
    K.strang(A, spiegel([(13, 70, 0.8), (13.6, 77, 0.8), (9, 84, 2), (9, a - R + 3)]), vz - 20, vz + 20, fase=0.8)
    for q in (-14, 14):
        K.rohr(A, vz + q - 5, vz + q + 5, R + 2.2, R - 1, y=a, seg=40)

        def ohr(s):
            K.kasten(A, s * (R + 2), a, vz + q, 5, 9, 9, fase=0.8)
            K.schraube(s * (R + 1), a + 4.4, vz + q, 2.2, "y")
        K.beid(ohr)
        K.schraube(13.6, 74, vz + q, 4.2, "x", "schlitz", h=3)
    for achse, h in (("y", 10), ("x", 12)):
        K.dreh(A, [(R - 2, 0), (R - 2, 8), (R + 3, 8), (R + 4, 9), (R + h, 9), (R + h + 1, 8), (R + h + 1, 0)], y=a, v=vz, achse=achse, rf=raendel(12, 0.5, 8.5), seg=48)
    K.bolzen("gummi", -R - 1.5, a, vz, 6, 6, fase=1)
    K.glas(0, a, vz + 34, ri * 2, ri * 2, 0xC09060, 0.10, rund=True)
    K.glas(0, a, vz - 30, ri * 2, ri * 2, 0x90B0C8, 0.05, rund=True)
    K.punkt("rotpunkt", 0, a, vz + 30)
    K.punkt("muendung", 0, y, 642)
    K.punkt("visier", 0, a, vz - 36)
    K.punkt("auswurf", 18, 45, 95)
    return K


if __name__ == "__main__":
    bauen("dreischlag", dreischlag)
