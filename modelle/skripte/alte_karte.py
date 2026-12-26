"""Liest, was werkzeuge/alte_karte/auslesen.mjs aus dem alten Spiel geschrieben hat. Braucht nur numpy."""
import json
import math
import pathlib

import numpy as np

TYPEN = {"Float32Array": "<f4", "Uint32Array": "<u4", "Uint8Array": "u1", "Uint16Array": "<u2"}


class AlteKarte:
    def __init__(self, ordner):
        self.ordner = pathlib.Path(ordner)
        self._v = json.loads((self.ordner / "verzeichnis.json").read_text())
        self._roh = b"".join(f.read_bytes() for f in sorted(self.ordner.glob("felder_*.bin")))
        self.typen, self.objekte, self.bewuchs = self._v["typen"], self._v["objekte"], self._v["bewuchs"]
        self.tueren, self.arena, self.pois = self._v["tueren"], self._v["arena"], self._v["pois"]
        self.blatt = self._v["blaetter"]["edeldunkel"]
        self.sonne = self._v["sonne"]
        self.stoffe = {}

    def feld(self, f):
        a = np.frombuffer(self._roh, TYPEN[f["typ"]], f["zahl"], f["ab"])
        return a.reshape(-1, f["je"]) if f.get("je", 1) > 1 else a

    def bildnamen(self):
        return {m["bild"] for t in self.typen.values() for s in t["stufen"] for m in s if m.get("bild") and not m.get("laub")}

    def stoffname(self, m):
        """Name des Materials in Godot. Merkt sich dessen Werte für die Stoffdateien."""
        if m.get("bild"):
            return "bild"
        if m.get("laub"):
            return m["laub"].replace("bluete", "laub-bluete")
        w = m.get("stoff") or m.get("werte")
        if not w:
            return "scheibe"
        if "surf" not in w:
            w = {"surf": "polymer", "kachel": 1.6, "staerke": 0.35, **w}  # Standard in src/world/materials.js
        name = m.get("art") or w["surf"]
        self.stoffe.setdefault(name, w)
        if self.stoffe[name] != w:
            name = f"{name}-{int(w['kachel'] * 100)}"
            self.stoffe.setdefault(name, w)
        return name

    def gelaende(self):
        g = self._v["gelaende"]
        n = g["n"]
        return n, self.feld(g["hoehe"]).reshape(n, n), self.feld(g["farbe"]).reshape(n, n, 3), self.feld(g["boden"]).reshape(n, n, 4)

    def lage(self, o):
        """Drehmatrix (für Zeilenvektoren) und Ort eines Objekts."""
        w = o["rot"] * math.pi / 2
        return np.array([[math.cos(w), 0, -math.sin(w)], [0, 1, 0], [math.sin(w), 0, math.cos(w)]]), np.array([o["x"], o["y"], o["z"]])

    def graswuchs(self):
        """Wie dicht das Gras steht (0..1), nach bodenTextur() in src/world/gras.js."""
        n, h, _, b = self.gelaende()
        meter = 400 / (n - 1)
        def glatt(a, e, x):
            t = np.clip((x - a) / (e - a), 0, 1)
            return t * t * (3 - 2 * t)
        gz, gx = np.gradient(h, meter)
        ny = 1 / np.sqrt(1 + gx * gx + gz * gz)
        w = np.clip(1 - b[..., 0] * 1.35, 0, None) * (1 - b[..., 1]) * glatt(0.45, 0.1, b[..., 2]) * glatt(1.3, 2.4, h) * glatt(0.62, 0.86, ny)
        achse = np.arange(n) * meter - 200
        X, Z = np.meshgrid(achse, achse)
        # unter Gebäuden und Dingen wächst nichts
        for o in self.objekte:
            if o["typ"] in ("eiche", "birke", "obstbaum", "busch", "reben", "calvarienberg"):
                continue
            netze = self.typen[o["typ"]]["stufen"][0]
            p = np.concatenate([self.feld(m["position"]) for m in netze])
            dreh, ort = self.lage(o)
            q = p @ dreh + ort
            a, e = q.min(0) - 0.2, q.max(0) + 0.2
            w = np.where((X > a[0]) & (X < e[0]) & (Z > a[2]) & (Z < e[2]), 0, w)
        for f in self.haus_flaechen():
            w = np.where((X > f[0]) & (X < f[2]) & (Z > f[1]) & (Z < f[3]), 0, w)
        return w

    @staticmethod
    def haus_flaechen():
        """Grundriss des Klosters (HAUS in extra-maps/calvarienberg.mjs), der Innenhof bleibt frei."""
        return [(-33, -30, -13, -13), (-27, -20, -14, 21), (-33, 19, 5, 33), (-14, -26, 21, -13), (20, -33, 32, 21), (-27, 9, 21, 21), (-33, -33, -13, -13)]
