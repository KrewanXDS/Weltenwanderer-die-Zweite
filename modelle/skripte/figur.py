"""Spielfigur: Soldat mit Helm, Brille, Plattenträger und Rucksack, dazu das Skelett.

Aufruf:  python3 modelle/skripte/figur.py [--textur=2048] [--proben=12] [--ziel=Ordner]
Jedes Kleidungsstück ist eine Abstandsfunktion. Daraus entsteht ein feines Netz, dessen Falten als Normalen
auf das grobe Netz gebacken werden. Gerechnet wird in Metern wie in Godot: x rechts, y oben, vorn ist -Z.
Die Arme hängen in der Ruhelage schräg nach unten. Die Hände fehlen, sie gehören zur Waffe (haende.py).
Der Kopf ist nach src/characters/koerper.js des alten Spiels geformt (MIT).
"""
import math
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from baukasten import NAMEN, _linear, attribute_setzen, auspacken, ausgeben, backen, leeren  # noqa: E402
from haende import ell, kaps, oberflaeche, stufe, weich  # noqa: E402

ZIEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../spiel/assets/modelle/figur")
KOPF = 1.50  # Höhe des Kopfgelenks

SCHULTER, ELLBOGEN, HANDGELENK = (0.180, 1.435, 0.005), (0.3825, 1.2325, -0.005), (0.569, 1.046, -0.030)
HUEFTE, KNIE, KNOECHEL, BALLEN = (0.095, 0.930, 0.005), (0.103, 0.500, -0.010), (0.110, 0.090, 0.022), (0.113, 0.028, -0.115)

# Name: (Anfang, Ende, Elternteil). Seiten: rechts wie angegeben, links gespiegelt.
MITTE = {
    "becken": ((0, 0.960, 0.010), (0, 1.080, 0.008), None),
    "bauch": ((0, 1.080, 0.008), (0, 1.250, 0.004), "becken"),
    "brust": ((0, 1.250, 0.004), (0, 1.460, 0.012), "bauch"),
    "hals": ((0, 1.460, 0.012), (0, KOPF + 0.05, 0.010), "brust"),
    "kopf": ((0, KOPF + 0.05, 0.010), (0, 1.80, 0.010), "hals"),
}
SEITE = {
    "schulter": ((0.030, 1.425, 0.005), SCHULTER, "brust"),
    "oberarm": (SCHULTER, ELLBOGEN, "schulter_"),
    "unterarm": (ELLBOGEN, HANDGELENK, "oberarm_"),
    "oberschenkel": (HUEFTE, KNIE, "becken"),
    "unterschenkel": (KNIE, KNOECHEL, "oberschenkel_"),
    "fuss": (KNOECHEL, BALLEN, "unterschenkel_"),
    "zehen": (BALLEN, (0.114, 0.026, -0.185), "fuss_"),
}


def knochen():
    k = dict(MITTE)
    for name, (a, b, eltern) in SEITE.items():
        for s, n in ((1, "r"), (-1, "l")):
            sp = lambda p: (p[0] * s, p[1], p[2])
            k[f"{name}_{n}"] = (sp(a), sp(b), eltern + n if eltern.endswith("_") else eltern)
    return k


KNOCHEN = knochen()
# Linien, deren Nähe das Gewicht bestimmt. Breite Teile bekommen eine Querlinie.
LINIEN = {n: (a, b) for n, (a, b, _) in KNOCHEN.items()}
LINIEN["becken"] = ((-0.075, 0.985, 0.01), (0.075, 0.985, 0.01))
LINIEN["brust"] = ((-0.075, 1.345, 0.005), (0.075, 1.345, 0.005))
LINIEN["kopf"] = ((0, KOPF + 0.09, 0), (0, 1.75, 0))
for _s, _n in ((1, "r"), (-1, "l")):
    LINIEN[f"schulter_{_n}"] = ((_s * 0.105, 1.42, 0.005), (_s * 0.155, 1.43, 0.005))
    LINIEN[f"oberarm_{_n}"] = ((_s * 0.215, 1.40, 0.004), (_s * ELLBOGEN[0], *ELLBOGEN[1:]))
    LINIEN[f"oberschenkel_{_n}"] = ((_s * 0.098, 0.84, 0.002), (_s * KNIE[0], *KNIE[1:]))


# ---------- Formen ----------
def kasten(P, mitte, halb, r=0.008):
    q = np.abs(P - np.array(mitte, np.float32)) - (np.array(halb, np.float32) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r


def dreh(P, um, w, achse):
    """Koordinaten so drehen, dass ein Teil um `um` gekippt erscheint."""
    c, s = math.cos(w), math.sin(w)
    a, b = {"x": (1, 2), "y": (2, 0), "z": (0, 1)}[achse]
    Q = P - np.array(um, np.float32)
    R = Q.copy()
    R[..., a] = c * Q[..., a] + s * Q[..., b]
    R[..., b] = -s * Q[..., a] + c * Q[..., b]
    return R + np.array(um, np.float32)


def sp(P):
    """Beide Seiten auf die rechte falten."""
    Q = P.copy()
    Q[..., 0] = np.abs(Q[..., 0])
    return Q


def rumpf(P, tab, dick=0.0, e=2.35):
    """Körper aus Querschnitten (y, halbe Breite, halbe Tiefe, Mitte z)."""
    t = np.array(tab, np.float32)
    y = P[..., 1]
    a, b, c = (np.interp(y, t[:, 0], t[:, i]) + (dick if i < 3 else 0) for i in (1, 2, 3))
    k = ((np.abs(P[..., 0]) / a) ** e + (np.abs(P[..., 2] - c) / b) ** e) ** (1 / e)
    d = (k - 1) * np.minimum(a, b) * 0.9
    return np.maximum(d, np.maximum(y - t[-1, 0], t[0, 0] - y))


RUMPF = [(0.80, .150, .105, .010), (0.86, .170, .118, .016), (0.94, .174, .124, .018), (1.02, .160, .114, .012), (1.10, .152, .110, .004),
         (1.20, .160, .117, -.002), (1.30, .174, .125, -.003), (1.38, .172, .122, .002), (1.44, .135, .098, .010), (1.49, .080, .070, .014)]


def rausch(P, k, saat=0.0):
    """Weiches Rauschen aus gegeneinander verzogenen Wellen, etwa -1 bis 1."""
    x, y, z = (P[..., i] * k for i in range(3))
    u = x + 1.3 * np.sin(y * 0.71 + saat) + 0.7 * np.sin(z * 1.31 + saat * 2)
    v = y + 1.1 * np.sin(z * 0.83 + saat * 3) + 0.8 * np.sin(x * 1.17 + saat)
    w = z + 1.2 * np.sin(x * 0.77 + saat * 5) + 0.6 * np.sin(y * 1.23 - saat)
    return (np.sin(u + 0.5 * v) + np.sin(v - 0.6 * w) + np.sin(w + 0.4 * u)) / 3


def falten(P, laengs, saat=0.0, k=62):
    """Stofffalten: scharfe Grate quer zur Richtung `laengs`, unregelmäßig gestaucht."""
    r = np.array(laengs, np.float32)
    s = (P @ (r / np.linalg.norm(r))).astype(np.float32)
    w = s * k * 1.2 + 4.2 * rausch(P, 13, saat) + 1.8 * rausch(P, 37, saat + 2)
    grat = 1 - np.abs(np.sin(w)) * 1.4
    return grat * (0.45 + 0.45 * rausch(P, 11, saat + 4)) + rausch(P, 48, saat + 1) * 0.6


def nah(P, p, r):
    return np.exp(-(np.linalg.norm(P - np.array(p, np.float32), axis=-1) / r) ** 2)


# ---------- Kleidung ----------
def jacke(P):
    Q = sp(P)
    d = rumpf(P, RUMPF)
    d = np.maximum(d, 0.90 - P[..., 1])
    d = weich(d, ell(Q, (0.150, 1.418, 0.006), (0.078, 0.062, 0.076)), 0.05)
    arm = kaps(Q, SCHULTER, ELLBOGEN, 0.066, 0.053)
    arm = weich(arm, ell(Q, (0.235, 1.385, 0.004), (0.070, 0.070, 0.062)), 0.03)
    arm = weich(arm, kaps(Q, ELLBOGEN, HANDGELENK, 0.053, 0.0385), 0.025)
    ende = np.array(HANDGELENK) - np.array(ELLBOGEN)
    ende = ende / np.linalg.norm(ende)
    lage = ((Q - np.array(HANDGELENK, np.float32)) @ ende).astype(np.float32)
    arm = np.maximum(arm, lage - 0.012)
    d = weich(d, arm, 0.045)
    am_arm = stufe(0.17, 0.24, Q[..., 0])
    staerke = 0.0016 + 0.0042 * nah(Q, ELLBOGEN, 0.085) + 0.0030 * nah(Q, (0.17, 1.35, 0), 0.075) + 0.0022 * am_arm
    f = np.where(Q[..., 0] > 0.2, falten(Q, (1, -1, 0), 1.3), falten(P, (0.25, 1, 0.1), 0.4, 48))
    bund = 0.0025 * stufe(-0.034, -0.031, lage) * am_arm
    return d - f * staerke * stufe(0.012, -0.01, lage) - bund


def hose(P):
    Q = sp(P)
    d = np.maximum(rumpf(P, RUMPF), P[..., 1] - 1.0)
    d = np.maximum(d, 0.83 - P[..., 1])
    bein = kaps(Q, (0.092, 0.90, 0.012), (0.101, 0.53, -0.006), 0.097, 0.071)
    bein = weich(bein, kaps(Q, (0.101, 0.52, -0.004), (0.107, 0.36, 0.018), 0.069, 0.071), 0.03)
    bein = weich(bein, kaps(Q, (0.107, 0.36, 0.018), (0.110, 0.225, 0.020), 0.071, 0.067), 0.03)
    # Spalt zwischen den Beinen
    bein = np.maximum(bein, 0.0035 - Q[..., 0] - 1.0 * (P[..., 1] > 0.80))
    d = weich(d, bein, 0.05)
    d = weich(d, ell(Q, (0.075, 0.905, 0.075), (0.085, 0.085, 0.065)), 0.03)  # Gesäß
    d = np.maximum(d, 0.185 - P[..., 1])
    tasche = kasten(dreh(Q, (0.185, 0.70, 0.0), -0.03, "z"), (0.183, 0.700, 0.005), (0.017, 0.085, 0.062), 0.012)
    klappe = kasten(Q, (0.189, 0.768, 0.005), (0.017, 0.022, 0.065), 0.007)
    d = weich(d, np.minimum(tasche, klappe), 0.008)
    staerke = 0.0020 + 0.0045 * nah(Q, (0.10, 0.50, 0.03), 0.10) + 0.0042 * nah(Q, (0.108, 0.25, 0.02), 0.09) + 0.0030 * nah(Q, (0.05, 0.86, -0.08), 0.09)
    return d - falten(Q, (0.2, 1, 0.15), 2.1, 50) * staerke


def stiefel(P):
    Q = sp(P)
    x, y, z = Q[..., 0], Q[..., 1], Q[..., 2]
    d = kaps(Q, (0.110, 0.235, 0.024), (0.110, 0.115, 0.026), 0.0585, 0.049)
    d = np.maximum(d, y - 0.25)
    d = weich(d, kaps(Q, (0.110, 0.066, 0.040), (0.112, 0.050, -0.100), 0.044, 0.041), 0.05)
    d = weich(d, ell(Q, (0.113, 0.046, -0.125), (0.049, 0.043, 0.068)), 0.03)
    d = np.maximum(d, 0.020 - y)
    # Schnürung: Zunge und Riegel vorn
    vorn = stufe(-0.005, -0.03, z) * stufe(0.055, 0.08, y) * np.exp(-((x - 0.111) / 0.021) ** 4)
    d = d - 0.0030 * vorn * (0.5 + 0.5 * np.sign(np.sin(y * 330 - z * 160)))
    d = d - 0.0022 * np.exp(-((y - 0.232) / 0.012) ** 2) - 0.0016 * falten(Q, (0.1, 1, 0.5), 3.0, 60) * nah(Q, (0.11, 0.115, -0.01), 0.055)
    return d


def sohle(P):
    Q = sp(P)
    x, y, z = Q[..., 0], Q[..., 1], Q[..., 2]
    b = np.interp(z, [-0.197, -0.185, -0.15, -0.09, -0.02, 0.05, 0.078, 0.09], [0.006, 0.026, 0.044, 0.052, 0.041, 0.040, 0.030, 0.006])
    d = np.maximum(np.abs(x - 0.112 - 0.004 * np.sin(z * 14)) - b, np.maximum(-0.196 - z, z - 0.089)) * 0.8
    profil = 0.004 * (np.sin(z * 260) > 0) * (y < 0.012)
    steg = (z > -0.035) & (z < 0.018)
    return np.maximum(d, np.maximum(y - 0.028, np.where(steg, 0.010, 0.0) + profil - y))


def kopf_sdf(P):
    Q = sp(P) - np.array((0, KOPF, 0), np.float32)
    d = ell(Q, (0, 0.200, 0.014), (0.0765, 0.088, 0.099))
    d = weich(d, ell(Q, (0, 0.138, -0.028), (0.061, 0.082, 0.058)), 0.03)
    d = weich(d, ell(Q, (0, 0.088, -0.032), (0.049, 0.036, 0.050)), 0.026)
    d = weich(d, ell(Q, (0.012, 0.062, -0.071), (0.0145, 0.0145, 0.0145)), 0.022)
    d = weich(d, kaps(Q, (0.055, 0.125, 0.008), (0.030, 0.068, -0.050), 0.014, 0.013), 0.024)
    d = weich(d, kaps(Q, (0, 0.176, -0.0835), (0, 0.135, -0.1025), 0.0075, 0.0105), 0.014)
    d = weich(d, ell(Q, (0, 0.102, -0.080), (0.030, 0.018, 0.0150)), 0.014)
    d = weich(d, kaps(Q, (0, -0.060, 0.012), (0, 0.110, 0.020), 0.058, 0.050), 0.022)
    # Halstuch: Wulst unter dem Kinn
    ring = np.hypot(np.hypot(Q[..., 0] / 1.05, Q[..., 2] - 0.010) - 0.062, (Q[..., 1] - 0.008 + Q[..., 2] * 0.35) * 0.55) - 0.024
    d = weich(d, ring, 0.02)
    tuch = stufe(0.075, 0.03, Q[..., 1])
    return d - 0.002 - falten(P, (0.1, 1, -0.3), 4.2, 70) * (0.0008 + 0.0036 * tuch)


def _helmform(P, dick):
    y0 = 1.688
    R = np.array((0.1085, 0.132, 0.1300), np.float32) + dick
    return ell(P, (0, y0, 0.012), tuple(R))


def helm(P):
    Q = sp(P)
    x, y, z = Q[..., 0], Q[..., 1], P[..., 2]
    aussen, innen = _helmform(P, 0.0), _helmform(P, -0.011)
    # Unterkante: vorn über der Brille, an den Ohren ausgeschnitten, hinten tief
    rand = np.interp(z, [-0.12, -0.075, -0.045, 0.045, 0.075, 0.14], [1.702, 1.702, 1.714, 1.714, 1.640, 1.632])
    d = np.maximum(np.maximum(aussen, -innen), rand - y)
    d = np.minimum(d, np.maximum(np.maximum(aussen - 0.0022, -innen), np.abs(rand + 0.0035 - y) - 0.0045))  # Gummikante
    naht = 0.0010 * (np.exp(-((x - 0.036) / 0.0022) ** 2) + np.exp(-((z - 0.02) / 0.0022) ** 2) * (y > 1.76))
    return d + naht


def helmteile(P):
    Q = sp(P)
    d = kasten(dreh(Q, (0.108, 1.735, 0.01), 0.24, "z"), (0.1065, 1.735, 0.015), (0.0065, 0.013, 0.062), 0.003)
    d = np.maximum(d, -kasten(dreh(Q, (0.108, 1.735, 0.01), 0.24, "z"), (0.1135, 1.735, 0.015), (0.003, 0.0045, 0.055), 0.001))
    d = np.minimum(d, kasten(dreh(P, (0, 1.765, -0.105), 0.42, "x"), (0, 1.765, -0.1065), (0.021, 0.025, 0.0085), 0.003))
    d = np.minimum(d, kasten(dreh(P, (0, 1.765, -0.105), 0.42, "x"), (0, 1.763, -0.1150), (0.012, 0.015, 0.0075), 0.002))
    d = np.minimum(d, kasten(P, (0, 1.700, 0.142), (0.030, 0.018, 0.012), 0.005))
    return d


def hoerer(P):
    Q = sp(P)
    d = kasten(Q, (0.0885, 1.655, 0.020), (0.0215, 0.044, 0.034), 0.018)
    d = np.minimum(d, kasten(Q, (0.108, 1.655, 0.020), (0.0045, 0.029, 0.021), 0.004))
    arm = kaps(P, (-0.100, 1.625, 0.000), (-0.062, 1.590, -0.088), 0.0035, 0.0032)
    d = np.minimum(d, np.minimum(arm, ell(P, (-0.052, 1.589, -0.095), (0.012, 0.0085, 0.0085))))
    return np.minimum(d, kaps(Q, (0.095, 1.69, 0.02), (0.107, 1.735, 0.02), 0.006, 0.005))


def _brille(P, dick):
    x, y, z = np.abs(P[..., 0]), P[..., 1], P[..., 2]
    zz = z + 0.092 - 5.2 * x * x  # Wölbung um das Gesicht
    unten = 1.6305 + 0.018 * np.exp(-(x / 0.017) ** 2)  # Aussparung für die Nase
    q = np.stack([x - (0.078 + dick), np.maximum(y - (1.699 + dick), unten - dick - y), np.abs(zz) - 0.019], -1)
    return np.linalg.norm(np.maximum(q + 0.008, 0), axis=-1) + np.minimum((q + 0.008).max(-1), 0) - 0.008


def brille(P):
    d = np.maximum(_brille(P, 0.0), -_brille(P + np.array((0, 0, 0.026), np.float32), -0.007))
    k = np.sqrt(np.square(P[..., 0] / 0.098) + np.square((P[..., 2] - 0.012) / 0.120))
    band = np.maximum(np.abs(k - 1) * 0.1 - 0.0035, np.maximum(np.abs(P[..., 1] - 1.668) - 0.0145, -0.045 - P[..., 2]))
    return np.minimum(d, band)


def glas(P):
    return np.maximum(_brille(P, -0.0065), -0.0165 - (P[..., 2] + 0.092 - 5.2 * np.square(P[..., 0])))


def _biegen(P, k):
    Q = P.copy()
    Q[..., 2] = Q[..., 2] - k * np.square(P[..., 0])
    return Q


def weste(P):
    Q = sp(P)
    x, y = Q[..., 0], P[..., 1]
    schraeg = lambda d, oben: np.maximum(d, (x * 0.62 + y * 0.78) - (oben * 0.78 + 0.062))
    vorn = schraeg(kasten(_biegen(P, 2.4), (0, 1.262, -0.146), (0.142, 0.158, 0.019), 0.012), 1.42)
    hinten = schraeg(kasten(_biegen(P, -2.4), (0, 1.262, 0.142), (0.145, 0.165, 0.019), 0.012), 1.42)
    gurt = np.maximum(rumpf(P, RUMPF, 0.017), np.abs(y - 1.165) - 0.062)
    d = np.minimum(np.minimum(vorn, hinten), gurt)
    # Schulterriemen über die Schulter
    r = np.hypot((y - 1.350) / 1.02, P[..., 2] - 0.002) - 0.136
    riemen = np.maximum(np.maximum(np.abs(r + 0.12 * (x - 0.09)) - 0.0085, np.abs(x - 0.088) - 0.030), 1.345 - y)
    d = weich(d, riemen, 0.006)
    # Webstreifen (MOLLE) quer
    streifen = 0.0022 * (np.sin((y - 1.10) * 2 * math.pi / 0.038) > 0.15) * (x < 0.135) * (np.abs(P[..., 2]) > 0.11)
    return d - streifen - 0.0006 * rausch(P, 90)


def taschen(P):
    Q = sp(P)
    B = _biegen(P, 2.4)
    d = np.full(P.shape[:-1], 1.0, np.float32)
    for x in (-0.086, 0.0, 0.086):  # Magazine
        d = np.minimum(d, kasten(B, (x, 1.155, -0.180), (0.037, 0.082, 0.0165), 0.008))
        d = np.minimum(d, kasten(B, (x, 1.222, -0.183), (0.0385, 0.022, 0.0195), 0.006))
        d = np.minimum(d, kasten(B, (x, 1.196, -0.204), (0.008, 0.024, 0.003), 0.002))
    d = np.minimum(d, kasten(P, (-0.060, 1.335, -0.166), (0.045, 0.034, 0.014), 0.008))  # Verwaltertasche
    d = np.minimum(d, kasten(Q, (0.182, 1.150, 0.045), (0.022, 0.062, 0.042), 0.012))
    d = np.minimum(d, kasten(Q, (0.184, 1.200, 0.045), (0.024, 0.016, 0.044), 0.007))
    # am Gürtel
    d = np.minimum(d, kasten(P, (-0.192, 0.945, -0.030), (0.026, 0.060, 0.045), 0.012))
    d = np.minimum(d, kasten(P, (-0.196, 0.985, -0.030), (0.026, 0.018, 0.047), 0.007))
    d = np.minimum(d, kasten(P, (-0.070, 0.965, 0.158), (0.070, 0.050, 0.030), 0.014))
    d = np.minimum(d, kasten(P, (0.105, 0.965, 0.142), (0.045, 0.050, 0.030), 0.014))
    return d - 0.0012 * rausch(P, 75, 1.0)


def funk(P):
    d = kasten(P, (0.082, 1.350, -0.170), (0.021, 0.034, 0.013), 0.004)
    d = np.minimum(d, kaps(P, (0.128, 1.26, 0.155), (0.150, 1.62, 0.165), 0.0042, 0.0030))
    return np.minimum(d, kasten(P, (0.130, 1.24, 0.155), (0.022, 0.060, 0.018), 0.005))


def guertel(P):
    y = P[..., 1]
    d = np.maximum(rumpf(P, RUMPF, 0.013), np.abs(y - 0.985) - 0.024)
    d = np.minimum(d, kasten(P, (0, 0.985, -0.127), (0.030, 0.022, 0.010), 0.004))
    # Holster am rechten Oberschenkel mit Beinriemen
    h = dreh(P, (0.2, 0.84, 0), 0.05, "z")
    d = np.minimum(d, kasten(h, (0.203, 0.830, -0.005), (0.019, 0.085, 0.036), 0.010))
    d = np.minimum(d, kasten(h, (0.203, 0.905, 0.012), (0.017, 0.040, 0.030), 0.008))
    d = np.minimum(d, kasten(h, (0.198, 0.950, 0.005), (0.006, 0.050, 0.020), 0.004))
    bein = np.abs(np.hypot(P[..., 0] - 0.096, (P[..., 2] - 0.006)) - 0.101) - 0.0035
    return np.minimum(d, np.maximum(bein, np.abs(y - 0.800) - 0.016))


def rucksack(P):
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    d = kasten(P, (0, 1.250, 0.232), (0.138, 0.190, 0.072), 0.045)
    d = weich(d, kasten(P, (0, 1.170, 0.305), (0.105, 0.098, 0.030), 0.024), 0.010)
    d = weich(d, kasten(P, (0, 1.362, 0.298), (0.092, 0.050, 0.020), 0.018), 0.010)
    Q = sp(P)
    d = np.minimum(d, kasten(Q, (0.142, 1.18, 0.235), (0.024, 0.085, 0.042), 0.020))
    for h in (1.275, 1.115):  # Packriemen
        d = np.minimum(d, np.maximum(np.minimum(kasten(P, (0, 1.250, 0.232), (0.1415, 0.194, 0.0755), 0.045),
                                                kasten(P, (0, 1.170, 0.305), (0.1085, 0.102, 0.0335), 0.024)), np.abs(y - h) - 0.010))
    naht = 0.0016 * np.exp(-((np.abs(x) - 0.088) / 0.003) ** 2) * (z > 0.27)
    return d + naht - 0.0030 * rausch(P, 32, 2.0) - 0.0014 * falten(P, (0.2, 1, 0), 5.0, 40)


def knieschoner(P):
    Q = sp(P)
    r = np.hypot(Q[..., 0] - 0.102, Q[..., 2] - 0.000)
    vorn = np.arctan2(Q[..., 0] - 0.102, -(Q[..., 2] - 0.0))
    y = P[..., 1] - 0.510
    schale = np.maximum(np.abs(r - 0.079 - 0.010 * np.exp(-(y / 0.04) ** 2)) - 0.0065,
                        (np.sqrt((vorn / 0.95) ** 2 + (y / 0.082) ** 2) - 1) * 0.05)
    schale = schale - 0.0018 * (np.sin(P[..., 1] * 210) > 0.4) * (np.abs(vorn) < 0.5)
    band = np.maximum(np.abs(r - 0.076) - 0.003, np.minimum(np.abs(y - 0.050), np.abs(y + 0.050)) - 0.012)
    return np.minimum(schale, np.maximum(band, 0.6 - np.abs(vorn)))


OLIV, SAND, DUNKEL = 0x5A5B45, 0x6E6650, 0x2A2B28


class Stueck:
    """Ein Teil der Figur. gewicht: Name eines Knochens, "nah" oder {Knochen: Anteil}. Mit "*" am Ende je Seite."""

    def __init__(self, sdf, lo, hi, stoff, farbe, gewicht, dreiecke, tarn=False, h=0.004):
        self.sdf, self.lo, self.hi, self.stoff, self.farbe = sdf, lo, hi, stoff, farbe
        self.gewicht, self.dreiecke, self.tarn, self.h = gewicht, dreiecke, tarn, h


STUECKE = [
    Stueck(jacke, (-0.63, 0.88, -0.17), (0.63, 1.54, 0.17), "stoff", OLIV, "nah", 3600, True),
    Stueck(hose, (-0.24, 0.17, -0.17), (0.24, 1.02, 0.20), "stoff", OLIV, "nah", 3400, True),
    Stueck(stiefel, (-0.19, 0.0, -0.21), (0.19, 0.27, 0.12), "leder", 0x4A3D2E, "nah", 1500, h=0.003),
    Stueck(sohle, (-0.19, -0.01, -0.21), (0.19, 0.04, 0.11), "gummi", 0x1E1D1B, "nah", 700, h=0.003),
    Stueck(kopf_sdf, (-0.12, 1.41, -0.14), (0.12, 1.81, 0.14), "stoff", DUNKEL, "nah", 1500, h=0.003),
    Stueck(helm, (-0.13, 1.61, -0.15), (0.13, 1.84, 0.17), "stoff", OLIV, "kopf", 1300, True, h=0.003),
    Stueck(helmteile, (-0.14, 1.66, -0.15), (0.14, 1.81, 0.17), "poly", 0x232426, "kopf", 700, h=0.002),
    Stueck(hoerer, (-0.13, 1.57, -0.12), (0.13, 1.76, 0.07), "poly", 0x33352B, "kopf", 700, h=0.0025),
    Stueck(brille, (-0.12, 1.60, -0.14), (0.12, 1.73, 0.15), "gummi", 0x1C1D1F, "kopf", 900, h=0.0025),
    Stueck(glas, (-0.10, 1.61, -0.14), (0.10, 1.71, -0.02), "visier", 0x1A2024, "kopf", 300, h=0.0025),
    Stueck(weste, (-0.21, 1.07, -0.20), (0.21, 1.51, 0.19), "gewebe", SAND, "brust", 1800, h=0.003),
    Stueck(taschen, (-0.24, 0.86, -0.23), (0.24, 1.40, 0.21), "gewebe", 0x66604A, "guerteltasche", 1900, h=0.003),
    Stueck(funk, (0.04, 1.16, -0.20), (0.18, 1.64, 0.19), "poly", 0x1F2021, "brust", 300, h=0.0025),
    Stueck(guertel, (-0.21, 0.72, -0.16), (0.25, 1.03, 0.16), "gewebe", 0x3A392F, "becken", 1300, h=0.003),
    Stueck(rucksack, (-0.19, 1.03, 0.13), (0.19, 1.47, 0.36), "gewebe", 0x5E5A45, "brust", 1300),
    Stueck(knieschoner, (-0.21, 0.40, -0.12), (0.21, 0.62, 0.11), "poly", 0x2C2D2A, "knie", 900, h=0.003),
]


def netz_von(st):
    achsen = [np.arange(st.lo[a], st.hi[a] + st.h, st.h, dtype=np.float32) for a in range(3)]
    G = np.stack(np.meshgrid(*achsen, indexing="ij"), -1)
    F = np.concatenate([st.sdf(t) for t in np.array_split(G, max(1, G.size // 9_000_000))]).astype(np.float32)
    P, Q = oberflaeche(F, np.array(st.lo, np.float32), st.h)
    # Verdecktes weglassen: Was tief unter einem anderen Teil liegt, sieht niemand
    if st.gewicht == "nah":
        m = P[Q].mean(1).astype(np.float32)
        weg = np.zeros(len(Q), bool)
        for a in STUECKE:
            if a is not st and a.gewicht != "nah":
                innen = ((m > np.array(a.lo)) & (m < np.array(a.hi))).all(1)
                if innen.any():
                    weg[innen] |= a.sdf(m[innen]) < -0.009
        Q = Q[~weg]
        da, Q = np.unique(Q, return_inverse=True)
        P, Q = P[da], Q.reshape(-1, 4)
    return P, Q


def objekt(name, P, Q, st):
    netz = bpy.data.meshes.new(name)
    netz.from_pydata(np.stack([P[:, 0], -P[:, 2], P[:, 1]], 1).tolist(), [], Q.tolist())
    n = len(Q)
    attribute_setzen(netz, np.tile(_linear(st.farbe), (n, 1)), np.full(n, NAMEN.index(st.stoff)), np.full(n, st.tarn))
    netz.polygons.foreach_set("use_smooth", [True] * n)
    o = bpy.data.objects.new(name, netz)
    bpy.context.scene.collection.objects.link(o)
    return o


def gewichte(P, regel):
    """Je Ecke höchstens vier Knochen, Summe 1."""
    n = len(P)
    namen = list(KNOCHEN)
    W = np.zeros((n, len(namen)))
    rechts = P[:, 0] >= 0
    if regel == "nah":
        for i, k in enumerate(namen):
            a, b = LINIEN[k]
            d = np.maximum(kaps(P.astype(np.float32), a, b, 0.0, 0.0), 0.004)
            W[:, i] = d ** -7.0
            if k.endswith(("_r", "_l")):  # Seiten nur an der Mittellinie mischen
                W[:, i] *= stufe(-0.03, 0.03, P[:, 0] * (1 if k.endswith("_r") else -1))
    elif regel == "knie":
        for s, maske in (("r", rechts), ("l", ~rechts)):
            W[maske, namen.index(f"unterschenkel_{s}")] = 0.62
            W[maske, namen.index(f"oberschenkel_{s}")] = 0.38
    elif regel == "guerteltasche":
        W[:, namen.index("brust")] = P[:, 1] > 1.04
        W[:, namen.index("becken")] = P[:, 1] <= 1.04
    else:
        W[:, namen.index(regel)] = 1
    klein = np.sort(W, 1)[:, -4][:, None]
    W = np.where(W >= np.maximum(klein, 1e-30), W, 0)
    W /= W.sum(1)[:, None]
    W[W < 0.01] = 0
    return W / W.sum(1)[:, None], namen


def skelett():
    arm = bpy.data.armatures.new("skelett")
    o = bpy.data.objects.new("skelett", arm)
    bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (a, b, eltern) in KNOCHEN.items():
        k = arm.edit_bones.new(name)
        k.head, k.tail = (a[0], -a[2], a[1]), (b[0], -b[2], b[1])
        if eltern:
            k.parent = arm.edit_bones[eltern]
    bpy.ops.object.mode_set(mode="OBJECT")
    return o


def verbinde(liste, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in liste:
        o.select_set(True)
    bpy.context.view_layer.objects.active = liste[0]
    bpy.ops.object.join()
    liste[0].name = name
    return liste[0]


def baue(textur, proben, ziel):
    leeren()
    fein, grob = [], []
    for st in STUECKE:
        name = st.sdf.__name__
        P, Q = netz_von(st)
        fein.append(objekt(name + "_fein", P, Q, st))
        g = objekt(name, P, Q, st)
        d = g.modifiers.new("d", "DECIMATE")
        d.ratio = st.dreiecke / (2 * len(Q))
        bpy.context.view_layer.objects.active = g
        bpy.ops.object.modifier_apply(modifier="d")
        E = np.empty(len(g.data.vertices) * 3)
        g.data.vertices.foreach_get("co", E)
        E = E.reshape(-1, 3)
        W, namen = gewichte(np.stack([E[:, 0], E[:, 2], -E[:, 1]], 1), st.gewicht)
        for i, k in enumerate(namen):
            gruppe = g.vertex_groups.new(name=k)
            for v in np.nonzero(W[:, i])[0]:
                gruppe.add([int(v)], float(W[v, i]), "REPLACE")
        grob.append(g)
        print(f"{name}: {len(Q)} fein, {len(g.data.polygons)} grob")
    hoch = verbinde(fein, "fein")
    figur = verbinde(grob, "figur")
    auspacken(figur, winkel=60, rand=0.002)
    if textur:
        backen(figur, "figur", textur, proben, fein=hoch)
    bpy.data.objects.remove(hoch)
    for a in ("farbe", "werte", "mehr"):
        figur.data.attributes.remove(figur.data.attributes[a])
    sk = skelett()
    figur.parent = sk
    figur.modifiers.new("skelett", "ARMATURE").object = sk
    ausgeben(os.path.abspath(f"{ziel}/figur.glb"), export_skins=True)


if __name__ == "__main__":
    wert = lambda n, v: next((a.split("=")[1] for a in sys.argv if a.startswith(f"--{n}=")), v)
    baue(int(wert("textur", 2048)), int(wert("proben", 12)), wert("ziel", ZIEL))
