#!/usr/bin/env python3
"""Zeichnet Mündungsfeuer, Rauch und Einschusslöcher nach spiel/assets/texturen.

Aufruf: python werkzeuge/wirkungsbilder_erzeugen.py   (braucht numpy und Pillow)
"""
from pathlib import Path

import numpy as np
from PIL import Image

ZIEL = Path(__file__).resolve().parent.parent / "spiel/assets/texturen"
zufall = np.random.default_rng(11)


def raster(n):
    y, x = np.mgrid[0:n, 0:n]
    x, y = (x + 0.5) / n * 2 - 1, (y + 0.5) / n * 2 - 1
    return np.hypot(x, y), np.arctan2(y, x), x, y


def wolken(n, grob):
    """Weiches Rauschen aus mehreren Größen, 0 bis 1."""
    summe, staerke = np.zeros((n, n)), 1.0
    while grob <= n // 2:
        klein = Image.fromarray((zufall.random((grob, grob)) * 255).astype("uint8"))
        summe += staerke * np.asarray(klein.resize((n, n), Image.BICUBIC), float) / 255
        grob, staerke = grob * 2, staerke * 0.55
    return (summe - summe.min()) / (summe.max() - summe.min())


def welle(winkel, grade):
    """Unregelmäßiger Rand rundherum."""
    return sum(zufall.uniform(0.4, 1) / g ** 0.6 * np.sin(g * winkel + zufall.uniform(0, 6.3)) for g in grade)


def stufe(a, b, x):
    x = np.clip((x - a) / (b - a), 0, 1)
    return x * x * (3 - 2 * x)


def speichere(name, rgb, alpha):
    n = alpha.shape[0]
    bild = np.zeros((n, n, 4), "uint8")
    bild[..., :3] = np.clip(np.broadcast_to(rgb, (n, n, 3)) * 255, 0, 255)
    bild[..., 3] = np.clip(alpha * 255, 0, 255)
    Image.fromarray(bild).save(ZIEL / f"{name}.png")


def normale(name, hoehe, staerke, alpha):
    gy, gx = np.gradient(hoehe)
    n = hoehe.shape[0]
    v = np.stack([-gx * staerke * n / 128, gy * staerke * n / 128, np.ones_like(gx)], -1)
    v /= np.linalg.norm(v, axis=-1, keepdims=True)
    speichere(name, v * 0.5 + 0.5, alpha)


def main():
    r, w, x, y = raster(256)
    for i in (1, 2, 3):
        zacken = 0.42 + 0.17 * welle(w, [3, 5, 7, 11])
        hell = np.clip(1 - r / np.clip(zacken, 0.12, 0.95), 0, 1) ** 1.3 * (0.65 + 0.5 * wolken(256, 6))
        kern = np.exp(-((r / 0.16) ** 2))
        s = np.clip(hell + kern, 0, 1)[..., None]
        farbe = np.array([1.0, 0.42, 0.12]) * (1 - s) + np.array([1.0, 0.93, 0.74]) * s
        speichere(f"muendungsfeuer_{i}", farbe, np.clip((hell * 1.5 + kern) * stufe(1, 0.8, r), 0, 1))
    n = wolken(256, 4)
    speichere("rauch", np.full((256, 256, 3), 0.86), np.clip(stufe(0.95, 0.1, r + (n - 0.5) * 0.7) * (0.35 + 0.65 * n), 0, 1) * stufe(1, 0.75, r))

    # Beton: dunkles Loch, heller ausgebrochener Trichter, Staub darum
    r, w, x, y = raster(128)
    n = wolken(128, 8)
    rand = 0.42 + 0.07 * welle(w, [2, 3, 5, 9])
    loch = stufe(0.2, 0.13, r + (n - 0.5) * 0.08)
    trichter = stufe(rand, rand - 0.06, r)
    grau = 0.5 + 0.35 * n - 0.3 * stufe(0.38, 0.14, r) + 0.18 * stufe(rand - 0.12, rand - 0.03, r)
    farbe = grau[..., None] * np.array([1.0, 0.98, 0.94]) * (1 - loch[..., None]) + 0.03 * loch[..., None]
    alpha = np.clip(np.maximum(trichter, 0.5 * stufe(0.95, 0.3, r) * n), 0, 1)
    speichere("einschuss_beton", farbe, alpha)
    normale("einschuss_beton_normal", -trichter * stufe(rand, 0, r) * 14 - loch * 6 + trichter * n * 5, 1.0, alpha)

    # Papier: Loch mit hellem, eingerissenem Rand, damit man es auch im schwarzen Spiegel sieht
    rand = 0.42 + 0.035 * welle(w, [4, 7, 11])
    loch = stufe(rand, rand - 0.05, r)
    riss = 0.6 + 0.12 * welle(w, [5, 8, 13])
    abrieb = stufe(riss, riss - 0.08, r) * (1 - loch)
    farbe = np.where(loch[..., None] > 0.5, 0.01, 0.5 + 0.25 * n[..., None])
    speichere("einschuss_papier", farbe, np.clip(loch + 0.9 * abrieb, 0, 1))

    # Stahl: blanker Spritzer auf der Farbe
    strahlen = 0.4 + 0.2 * welle(w, [5, 9, 13, 21])
    blank = stufe(strahlen, strahlen - 0.15, r)
    grau = 0.5 + 0.22 * n - 0.3 * stufe(0.22, 0.05, r)
    speichere("einschuss_stahl", grau[..., None] * np.array([0.97, 1.0, 1.04]), np.clip(blank * (0.75 + 0.4 * n), 0, 1))
    normale("einschuss_stahl_normal", -stufe(0.3, 0.0, r) * 8, 1.0, stufe(0.4, 0.25, r))


if __name__ == "__main__":
    ZIEL.mkdir(parents=True, exist_ok=True)
    main()
