#!/usr/bin/env python3
"""Wandelt die Kacheltexturen des alten Spiels in das übliche PBR-Format um.

Aufruf:  python3 werkzeuge/texturen_umwandeln.py <altes Repo>/texturen beton holz metall ...
Alt: <name>_c.webp (Farbe) und <name>_n.webp (Normale x, y und Rauheit im blauen Kanal).
Neu: modelle/texturen/<name>_farbe.jpg, _normal.jpg und _orm.jpg (Verdeckung, Rauheit, Metall).
Braucht numpy und Pillow.
"""
import pathlib
import sys

import numpy as np
from PIL import Image

ZIEL = pathlib.Path(__file__).parent.parent / "modelle" / "texturen"
METALL = {"metall"}

quelle = pathlib.Path(sys.argv[1])
ZIEL.mkdir(parents=True, exist_ok=True)
for name in sys.argv[2:]:
    Image.open(quelle / f"{name}_c.webp").convert("RGB").save(ZIEL / f"{name}_farbe.jpg", quality=90)
    n = np.asarray(Image.open(quelle / f"{name}_n.webp").convert("RGB"), np.float32) / 255
    xy = n[..., :2] * 2 - 1
    z = np.sqrt(np.clip(1 - (xy**2).sum(-1), 0.05, 1))
    normal = np.dstack([xy, z]) * 0.5 + 0.5
    Image.fromarray((normal * 255).round().astype(np.uint8)).save(ZIEL / f"{name}_normal.jpg", quality=93)
    orm = np.dstack([np.ones_like(z), n[..., 2], np.full_like(z, 1.0 if name in METALL else 0.0)])
    Image.fromarray((orm * 255).round().astype(np.uint8)).save(ZIEL / f"{name}_orm.jpg", quality=90)
    print(name)
