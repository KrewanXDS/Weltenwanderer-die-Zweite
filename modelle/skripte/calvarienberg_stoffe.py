"""Schreibt die Stoffdateien (Material und Shader-Variante) des Calvarienbergs und holt die Kacheltexturen.

Aufruf:  python3 modelle/skripte/calvarienberg_stoffe.py <Ordner aus auslesen.mjs> <altes Repo>/texturen
Welche Stoffe es gibt und ihre Werte stehen in stoffe.json, das calvarienberg.py geschrieben hat.
Die Texturen sind die des alten Spiels: <name>_c.webp = Farbe, <name>_n.webp = Normale (xy) und Rauheit (z).
"""
import json
import pathlib
import shutil
import sys

import numpy as np
from PIL import Image

SPIEL = pathlib.Path(__file__).resolve().parents[2] / "spiel"
ORDNER = SPIEL / "karten" / "calvarienberg" / "stoffe"
KACHELN = SPIEL / "assets" / "texturen" / "kacheln"
RES = "res://karten/calvarienberg/stoffe"
LICHT = {n: f"res://karten/calvarienberg/licht/{n}.webp" for n in ("aussen_hell", "aussen_richtung", "innen_hell", "innen_richtung")}
# name: (Farbe, Gegenlicht) aus src/nature/laub.js
BLUETEN = {"laub-bluete": (0xF2BCCB, (1.25, 1.0, 1.02)), "laub-bluete-rot": (0xB23A34, (1.3, 0.8, 0.7)), "laub-bluete-weiss": (0xE9E2D0, (1.1, 1.05, 0.9)), "laub-bluete-gelb": (0xDCA63A, (1.3, 1.1, 0.5))}


def zahl(w):
    if isinstance(w, bool):
        return str(w).lower()
    if isinstance(w, (tuple, list)):
        return f"Vector{len(w)}({', '.join(f'{x:.5g}' for x in w)})"
    return f"{float(w):.5g}"


def schreibe(name, shader, werte, bilder):
    ext = [f'[ext_resource type="Shader" path="{RES}/{shader}.gdshader" id="shader"]']
    ext += [f'[ext_resource type="{"Texture3D" if p in LICHT.values() else "Texture2D"}" path="{p}" id="{n}"]' for n, p in bilder.items()]
    zeilen = [f'shader_parameter/{n} = ExtResource("{n}")' for n in bilder] + [f"shader_parameter/{n} = {w if isinstance(w, str) else zahl(w)}" for n, w in werte.items()]
    (ORDNER / f"{name}.tres").write_text(f'[gd_resource type="ShaderMaterial" load_steps={len(ext) + 1} format=3]\n\n' + "\n".join(ext) + '\n\n[resource]\nrender_priority = 0\nshader = ExtResource("shader")\n' + "\n".join(zeilen) + "\n")


def kachel(quelle, name):
    KACHELN.mkdir(parents=True, exist_ok=True)
    for alt, neu in (("c", "bild"), ("n", "relief")):
        shutil.copy(quelle / f"{name}_{alt}.webp", KACHELN / f"{name}_{neu}.webp")
    c = np.asarray(Image.open(quelle / f"{name}_c.webp").convert("RGB"), np.float32) / 255
    c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    n = np.asarray(Image.open(quelle / f"{name}_n.webp").convert("RGB"), np.float32) / 255
    return {"bild": f"res://assets/texturen/kacheln/{name}_bild.webp", "relief": f"res://assets/texturen/kacheln/{name}_relief.webp"}, (*c.reshape(-1, 3).mean(0).tolist(), float(n[..., 2].mean()))


def farbe(h):
    return f"Color({(h >> 16) / 255:.4g}, {(h >> 8 & 255) / 255:.4g}, {(h & 255) / 255:.4g}, 1)"


if __name__ == "__main__":
    aus, quelle = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    ORDNER.mkdir(parents=True, exist_ok=True)
    for name, w in json.loads((aus / "stoffe.json").read_text()).items():
        if name == "leuchte":
            continue
        bilder, mittel = kachel(quelle, w["surf"])
        art = f"wetter_{w['wetter']}" if w.get("wetter") else "dreiachsig"
        datei = f"bau_{w.get('wetter', 'dreiachsig')}"
        (ORDNER / f"{datei}.gdshader").write_text(f'shader_type spatial;\n#define {art.upper()}\n#include "bau.gdshaderinc"\n')
        k = w["kachel"] if isinstance(w["kachel"], list) else [w["kachel"]] * 2
        schreibe(name, datei, {"mittel": mittel, "kachel": k, "staerke": w["staerke"], "bildanteil": w.get("farbe", 1), "rauheit": w["roughness"], "metall": w.get("metalness", 0), "kanten": w.get("kanten", 0)}, bilder | LICHT)
    schreibe("leuchte", "leuchte", {}, {})
    schreibe("bild", "bild", {}, {"bogen": "res://karten/calvarienberg/bilder.webp"} | LICHT)
    shutil.copy(quelle / "laub.webp", KACHELN / "laub.webp")
    blatt = {"bild": "res://assets/texturen/kacheln/laub.webp"} | LICHT
    schreibe("laub", "laub", {}, blatt)
    for name, (f, g) in BLUETEN.items():
        schreibe(name, "laub", {"bluete": True, "farbe": farbe(f), "gegenlicht": g}, blatt)
    bilder, werte = {n: f"res://karten/calvarienberg/boden_{n}.webp" for n in ("farbe", "arten")}, {}
    for art in ("gras", "erde", "sand", "fels"):
        b, mittel = kachel(quelle, art)
        bilder |= {f"{art}_bild": b["bild"], f"{art}_relief": b["relief"]}
        werte[f"{art}_mittel"] = mittel
    schreibe("boden", "boden", werte, bilder | LICHT)
    karte = {n: f"res://karten/calvarienberg/boden_{n}.webp" for n in ("hoehe", "farbe", "arten")}
    schreibe("gras", "gras", {}, karte | LICHT)
    schreibe("wasser", "wasser", {}, {"hoehe": karte["hoehe"]})
    (ORDNER / "scheibe.tres").write_text('[gd_resource type="StandardMaterial3D" format=3]\n\n[resource]\ntransparency = 1\ncull_mode = 2\nalbedo_color = Color(0.56, 0.64, 0.62, 0.26)\nmetallic = 0.1\nroughness = 0.05\n')
    Image.open(aus / "himmel.png").convert("RGB").save(SPIEL / "karten" / "calvarienberg" / "himmel.webp", quality=93, method=6)
