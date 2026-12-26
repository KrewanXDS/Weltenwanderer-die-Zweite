"""MPK-9 (wespe). Aufruf: python3 modelle/skripte/waffen.py wespe

Maße und Formen aus src/weapons/waffen.js des alten Spiels (MIT).
"""
from baukasten import Werkbank, eck
from waffen import abzug, buegel, feuerdaempfer, gehaeuse, klappvisier, magazin, pistolengriff, rotpunkt, stifte, wahlhebel


# Maße der Hände, Erklärung in haende.py
HAND = dict(neig=0.42, kn=0.010, hoch=-0.040, abzug=(0.002, -0.012, -0.046), vorn=(-0.016, -0.018, -0.205),
            ellbogen=((0.20, -0.26, 0.33), (-0.17, -0.34, 0.08)), bogen=0.35)


def wespe():
    K, y, P, S = Werkbank(), 36, "poly", "stahl"
    pistolengriff(K, v0=-2, y0=0, l=92, w=14, b=28, t=46, kappe=False)
    # Griffgehäuse aus Kunststoff mit Magazinschacht
    K.platte(P, [(-64, 19, 1), (-64, 8, 5), (-40, -1, 8), (-20, -3, 4), (16, -5, 2), (22, 2, 3), (66, 2, 3), (70, -30, 3), (114, -26, 3), (118, 4, 6), (150, 8, 4), (150, 19, 1)], 27, fase=1.6)
    K.platte(P, [(68.5, 10, 3), (71, -31, 2.5), (113, -27, 2.5), (115, 10, 3)], 31, fase=2)
    for i in range(5):
        K.beid(lambda s: K.kasten(P, s * 15.6, -20 + i * 5, 92, 1.4, 2.4, 32, fase=0.6))
    buegel(K, [(72, -2, 7), (68, -18, 5), (58, -28, 4), (36, -30, 4), (20, -24, 5), (14, -12, 8)], 15, 4, stoff=P)
    abzug(K, 44, 1, 25, b=8, stoff=P)
    stifte(K, [(-54, 11, 3), (142, 13.5, 3), (40, 11, 2.2), (14, 12, 2.2)], 27)
    K.beid(lambda s: wahlhebel(K, -4, 9, 13.5, seite=s, l=16, w=24))
    K.platte(S, [(62, -4, 1), (68, -8, 1), (69, -24, 2), (62, -20, 2)], 12, fase=1)
    # Gehäuse aus Stahlblech mit Sicken
    gehaeuse(K, S, [(13, 19.4, 0.8), (15.6, 23, 2), (15.6, 44, 5), (9, 53, 3)], -64, 158, (64, 106, 32, 45, 6))
    for v0, v1 in ((-52, 50), (112, 150)):
        K.beid(lambda s: K.platte(S, eck(v0, v1, 26, 30, 1.9), 1.6, x=s * 15.6, fase=0.6))

    def verschluss():
        K.bolzen("blank", 0, y + 1, 84, 9.6, 58, "v", fase=1, hell=0.62)
        K.kasten(S, 9, y + 4, 92, 2, 3.4, 14, fase=0.4)
        K.dreh(S, [(0, 0), (0, 3.6), (13, 3.6), (14, 5), (15, 5.8), (25, 5.8), (26, 4.8), (26, 0)], x=-12, y=41, v=128, achse="-x", seg=18)
    K.gruppe("verschluss", (0, y, 85), verschluss)
    K.kasten("loch", -15.7, 41, 100, 0.6, 4.4, 66, fase=0)
    K.schiene(-40, 160, 61, fuss=9)
    K.schrift("MPK-9", -1, 15.75, 33, 50, 5)
    K.schrift("9×19 NR 11862", -1, 15.75, 34, 18, 2.6)
    K.platte(S, [(-70, 17, 2), (-63, 17), (-63, 52), (-70, 50, 3)], 30, fase=1.2)
    # Kompakter Handschutz mit Handstopp
    K.huelle(P, [dict(v=v, y=26.5, b=t + 2, t=t, w=90, e=3.6) for v, t in ((156, 38), (162, 43), (190, 43), (240, 40), (262, 36))], fase=1.6)
    K.huelle("griff", [dict(v=v, y=25.4, b=t + 2.2, t=t - 1.8, w=90, e=3.6) for v, t in ((172, 43.6), (205, 43.6), (240, 41))], fase=0.6)
    K.platte(P, [(244, 12, 2), (262, 12, 2), (266, -12, 4), (257, -14, 4), (248, -2, 8)], 20, fase=3)
    for i in range(4):
        K.beid(lambda s: K.platte("loch", eck(170 + i * 20, 183 + i * 20, 38.4, 42.4, 1.9), 0.8, x=s * 20.6, fase=0))
    K.schiene(160, 262, 61, fuss=13)
    K.dreh(S, [(258, 0), (258, 13), (264, 13), (265, 9.6), (288, 9.2), (289, 7), (289, 0)], y=y)
    for i in range(3):
        K.lage(lambda: K.kasten(S, 0, 10.4, 276, 5, 4, 7, fase=0.6), y=y, rz=i * 2.094)
    feuerdaempfer(K, y, 289, 322, 10.6, 4.8, schlitze=3)
    # Seitlich klappbare Schulterstütze
    K.bolzen(S, -13, 34, -70, 5, 34, "y")
    K.kasten(S, 0, 34, -73, 26, 26, 8, fase=1.2)
    K.beid(lambda s: K.draht(S, [(s * 9, 44, -74), (s * 9.5, 44, -120), (s * 9.5, 42, -200), (s * 9.5, 38, -238)], 4))
    K.draht(S, [(0, 24, -74), (0, 14, -130), (0, -18, -200), (0, -34, -238)], 4)
    K.kasten(P, 0, 43, -160, 27, 13, 96, fase=3, r=4)
    K.platte(P, [(-236, 54, 3), (-236, -46, 4), (-246, -48, 4), (-250, 0, 30), (-246, 56, 4)], 32, fase=2.4)
    K.platte("gummi", [(-246, 54, 3), (-250, 0, 30), (-246, -47, 4), (-252, -46, 3), (-256, 0, 30), (-252, 54, 3)], 30, fase=1.6)
    magazin(K, 74, 109, 14, -172, 21.5, kruemm=11, neig=3, rippen=0, schacht=-28, stoff=S)
    a = rotpunkt(K, 40, 61, h=31, b=27, hoch=23, l=38, haube=13)
    klappvisier(K, 246, 61, vorn=True)
    K.punkt("muendung", 0, y, 324)
    K.punkt("visier", 0, a, 22)
    K.punkt("auswurf", 16, 39, 85)
    return K
