"""Rechnet das indirekte Licht des Calvarienbergs vor: Himmel, zurückgeworfene Sonne und Lampen.

Aufruf:  python3 modelle/skripte/calvarienberg_licht.py <Ordner aus auslesen.mjs>
Braucht numpy, scipy, Pillow und embreex (Strahlverfolgung auf der CPU). Dauert etwa zwei Minuten.

Das Ergebnis in spiel/karten/calvarienberg/licht/ sind zwei Raumgitter, eins für draußen (1 m) und eins für die Räume (0,5 m). Jeder Punkt kennt
die mittlere Helligkeit und die Richtung, aus der das meiste Licht kommt. Die Oberflächen lesen daraus ihr
Umgebungslicht (bau.gdshaderinc, licht_im_raum). Direkte Sonne und ihre Schatten rechnet weiterhin das Spiel.
Getrennte Gitter verhindern, dass Tageslicht durch Wände in dunkle Räume sickert.
"""
import json
import multiprocessing
import os
import pathlib
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from alte_karte import AlteKarte  # noqa: E402

ZIEL = pathlib.Path(__file__).resolve().parents[2] / "spiel" / "karten" / "calvarienberg" / "licht"
SONNE = np.array([1.0, 0.708, 0.392]) * 1.88  # licht aus stimmung.js, geteilt durch pi
HIMMEL = 1.75
LAMPE = np.array([1.0, 0.72, 0.46]) * 3.8
STRAHLEN = int(os.environ.get("STRAHLEN", 96))
RUNDEN = 3
HOECHSTENS = 2.5  # hellster speicherbarer Wert
AUSSEN = dict(von=(-72, 1.0, -72), zelle=1.0, zahl=(144, 32, 144))
INNEN = dict(von=(-33, 5.0, -33.5), zelle=0.5, zahl=(132, 44, 140))
BOGEN = ((12, 12), (14, 10))  # Schichten nebeneinander und untereinander, steht auch in den .import-Dateien


def sammle(karte):
    """Alle Dreiecke mit mittlerer Farbe und ob sie zu einem Innenraum gehören."""
    P, C, I = [], [], []

    def dazu(m, dreh=np.eye(3), ort=np.zeros(3)):
        if m.get("laub") or karte.stoffname(m) in ("leuchte", "scheibe"):
            return
        p = karte.feld(m["position"]) @ dreh + ort
        c = karte.feld(m["color"])[:, :3] if "color" in m else np.full((len(p), 3), 0.25)
        P.append(p.reshape(-1, 3, 3)), C.append(c.reshape(-1, 3, 3).mean(1))
        I.append(karte.feld(m["zusatz"]).reshape(-1, 3, 4)[:, 0, 0] > 0.5 if "zusatz" in m else np.zeros(len(p) // 3, bool))
    for o in karte.objekte:
        if max(abs(o["x"]), abs(o["z"])) > 110:
            continue
        stufen = karte.typen[o["typ"]]["stufen"]
        for m in stufen[min(1, len(stufen) - 1)]:
            dazu(m, *karte.lage(o))
    n, h, farbe, _ = karte.gelaende()
    k = 4
    h, farbe, a = h[::k, ::k] - 0.03, farbe[::k, ::k], np.arange(0, n, k) * 400 / (n - 1) - 200
    X, Z = np.meshgrid(a, a)
    p = np.stack([X, h, Z], -1)
    q = [p[:-1, :-1], p[1:, :-1], p[:-1, 1:], p[1:, 1:]]
    c = farbe[:-1, :-1].reshape(-1, 3)
    for e in ((0, 1, 2), (1, 3, 2)):
        P.append(np.stack([q[i] for i in e], 2).reshape(-1, 3, 3)), C.append(c), I.append(np.zeros(len(c), bool))
    return np.concatenate(P).astype(np.float32), np.concatenate(C).astype(np.float32), np.concatenate(I)


def lampen(karte):
    """Schwerpunkte der leuchtenden Teile. Kerzen eines Leuchters zählen zusammen."""
    orte = []
    for o in karte.objekte:
        if max(abs(o["x"]), abs(o["z"])) > 72:
            continue
        for m in karte.typen[o["typ"]]["stufen"][0]:
            if karte.stoffname(m) == "leuchte":
                p = karte.feld(m["position"]) @ karte.lage(o)[0] + karte.lage(o)[1]
                ab = np.r_[0, np.cumsum(karte.feld(m["teile"]).astype(int))]
                orte += [((p[a:b].min(0) + p[a:b].max(0)) / 2, float(np.prod(np.sort(np.ptp(p[a:b], axis=0))[1:])), o["typ"]) for a, b in zip(ab, ab[1:])]
    gruppen = []
    for p, flaeche, typ in orte:
        for g in gruppen:
            if np.linalg.norm(np.mean(g[0], 0) - p) < 1.3:
                g[0].append(p), g[1].append(flaeche)
                break
        else:
            gruppen.append(([p], [flaeche], typ))
    aus = []
    for p, f, typ in gruppen:
        ort = np.mean(p, 0)
        staerke = 0.12 if sum(f) < 0.004 else 0.45 if typ == "calvarienberg" and len(p) == 1 and sum(f) < 0.03 else 1.0
        aus.append((*ort.round(3).tolist(), staerke))
    return aus


def kugel(n, dreh):
    i = np.arange(n) + 0.5
    y, w = 1 - 2 * i / n, i * 2.399963 + dreh
    r = np.sqrt(1 - y * y)
    return np.c_[np.cos(w) * r, y, np.sin(w) * r]


class Welt:
    def __init__(self, karte):
        self.p, self.farbe, self.innen = sammle(karte)
        n = np.cross(self.p[:, 1] - self.p[:, 0], self.p[:, 2] - self.p[:, 0])
        self.n = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        self.sonne = np.array(karte.sonne, np.float32)
        self.lampen = np.array(lampen(karte))
        b = np.asarray(Image.open(karte.ordner / "himmel.png").convert("RGB").resize((512, 128), Image.BOX), np.float32) / 255
        self.bild = b * b * 4 * HIMMEL
        self.grund = np.array([0.075, 0.09, 0.045])
        self.szene = None

    def bereite_vor(self):
        from embreex import rtcore_scene
        from embreex.mesh_construction import TriangleMesh
        self.szene = rtcore_scene.EmbreeScene()
        TriangleMesh(self.szene, self.p)

    def himmel(self, d):
        x = ((np.arctan2(d[:, 2], d[:, 0]) / (2 * np.pi) + 0.5) * 512).astype(int) % 512
        y = ((1 - np.sqrt(np.arcsin(np.clip(d[:, 1], 0, 1)) / (np.pi / 2))) * 127.9).astype(int)
        return np.where(d[:, 1:2] > 0, self.bild[y, x], self.grund)

    def frei(self, von, nach):
        d = nach - von
        w = self.szene.run((von).astype(np.float32), d.astype(np.float32), query="OCCLUDED", dists=np.full(len(d), 0.98, np.float32))
        return np.asarray(w) < 0


class Gitter:
    def __init__(self, von, zelle, zahl):
        self.von, self.zelle, self.zahl = np.array(von, float), zelle, zahl
        i = np.stack(np.meshgrid(*(np.arange(n) for n in zahl), indexing="ij"), -1).reshape(-1, 3)
        self.orte = (self.von + (i + 0.5) * zelle).astype(np.float32)
        self.l0 = np.zeros((*zahl, 3), np.float32)
        self.l1 = np.zeros((*zahl, 3), np.float32)

    def lies(self, p, n):
        """Licht, das eine Fläche an p mit Normale n empfängt (nächster Gitterpunkt eine Zelle davor)."""
        i = np.floor((p + n * self.zelle * 0.9 - self.von) / self.zelle).astype(int)
        i = np.clip(i, 0, np.array(self.zahl) - 1)
        t = tuple(i.T)
        return self.l0[t] * np.clip(1 + (self.l1[t] * n).sum(1, keepdims=True), 0, 2)


def rechne(auftrag):
    """Ein Stück eines Gitters: mittleres Licht, Vorzugsrichtung, Anteil Rückseiten, Anteil Innenflächen."""
    g, a, b, erst, saat = auftrag
    orte = GITTER[g].orte[a:b]
    n = len(orte)
    d = kugel(STRAHLEN, saat * 2.1).astype(np.float32)
    D = np.tile(d, (n, 1))
    O = np.repeat(orte, STRAHLEN, 0)
    r = WELT.szene.run(O, D, query="INTERSECT", output=1)
    tri, weit = r["primID"], r["tfar"]
    traf = tri >= 0
    L = np.zeros((len(D), 3), np.float32)
    L[~traf] = WELT.himmel(D[~traf])
    t = tri[traf]
    nn, dd = WELT.n[t], D[traf]
    hinten = (nn * dd).sum(1) > 0
    p = O[traf] + dd * (weit[traf][:, None]) + nn * 0.02
    innen = WELT.innen[t]
    licht = np.zeros((len(t), 3), np.float32)
    schraeg = nn @ WELT.sonne
    s = np.flatnonzero((schraeg > 0) & ~hinten)
    frei = WELT.frei(p[s], p[s] + WELT.sonne * 200)
    licht[s[frei]] += SONNE * schraeg[s[frei]][:, None]
    if not erst:
        licht[innen] += GITTER[1].lies(p[innen], nn[innen])
        licht[~innen] += GITTER[0].lies(p[~innen], nn[~innen])
    licht *= WELT.farbe[t]
    licht[hinten] = 0
    L[traf] = licht
    L = L.reshape(n, STRAHLEN, 3)
    l0 = L.mean(1)
    grau = L @ np.array([0.3, 0.6, 0.1])
    richtung = grau @ d / STRAHLEN * 2  # Cosinus-Gewicht: E(n) = l0 + 2 * l1.n
    rueck, drin = np.zeros((n * STRAHLEN), np.float32), np.zeros((n * STRAHLEN), np.float32)
    rueck[traf], drin[traf] = hinten, innen
    # Lampen direkt
    for x, y, z, st in WELT.lampen:
        v = np.array([x, y, z]) - orte
        q = (v * v).sum(1)
        nah = np.flatnonzero(q < 81)
        if not len(nah):
            continue
        frei = nah[WELT.frei(orte[nah], orte[nah] + v[nah] * 0.9)]
        e = st * np.maximum(0, 1 - q[frei] / 81) ** 2 / (q[frei] + 0.6)
        l0[frei] += LAMPE * e[:, None] * 0.5  # Mittel über alle Normalen, dazu die Richtung
        richtung[frei] += v[frei] / np.sqrt(q[frei])[:, None] * (e * 0.6 * 0.5)[:, None]
    return a, l0, richtung, rueck.reshape(n, -1).mean(1), drin.reshape(n, -1).mean(1)


def fuelle(feld, gut):
    """Ungültige Punkte bekommen den Wert des nächsten gültigen."""
    _, i = ndimage.distance_transform_edt(~gut, return_indices=True)
    return feld[tuple(i)]


def glaette(feld, gut):
    w = ndimage.uniform_filter(gut.astype(np.float32), 3)
    aus = np.stack([ndimage.uniform_filter(np.where(gut, feld[..., k], 0), 3) for k in range(3)], -1) / np.maximum(w, 1e-6)[..., None]
    return np.where(gut[..., None], feld * 0.4 + aus * 0.6, feld)


if __name__ == "__main__":
    alt = AlteKarte(sys.argv[1])
    ZIEL.mkdir(parents=True, exist_ok=True)
    WELT, GITTER = Welt(alt), [Gitter(**AUSSEN), Gitter(**INNEN)]
    print(len(WELT.p), "Dreiecke,", len(WELT.lampen), "Lampen")
    for runde in range(RUNDEN):
        auftraege = [(g, a, min(a + 6000, len(G.orte)), runde == 0, runde) for g, G in enumerate(GITTER) for a in range(0, len(G.orte), 6000)]
        with multiprocessing.get_context("fork").Pool(os.cpu_count(), initializer=WELT.bereite_vor) as pool:
            ergebnis = pool.map(rechne, auftraege, chunksize=2)
        for g, G in enumerate(GITTER):
            l0, l1 = np.zeros((len(G.orte), 3), np.float32), np.zeros((len(G.orte), 3), np.float32)
            rueck, drin = np.zeros(len(G.orte), np.float32), np.zeros(len(G.orte), np.float32)
            for (k, *_), (a, x, y, r, i) in zip(auftraege, ergebnis):
                if k == g:
                    s = slice(a, a + len(x))
                    l0[s], l1[s], rueck[s], drin[s] = x, y, r, i
            gut = ((rueck < 0.12) & ((drin > 0.35) if g else (drin < 0.6))).reshape(G.zahl)
            l0, l1 = l0.reshape(*G.zahl, 3), l1.reshape(*G.zahl, 3)
            l1 = l1 / np.maximum(l0 @ np.array([0.3, 0.6, 0.1]), 1e-4)[..., None]
            G.l0, G.l1 = fuelle(glaette(l0, gut), gut), fuelle(glaette(l1, gut), gut)
            print("Runde", runde + 1, "innen" if g else "außen", f"gültig {gut.mean():.2f}, Mittel {G.l0[gut].mean():.3f}, Spitze {G.l0[gut].max():.2f}", flush=True)
    for name, G in zip(("aussen", "innen"), GITTER):
        a = np.sqrt(np.clip(G.l0 / HOECHSTENS, 0, 1))
        b = np.clip(G.l1 * 0.5, -1, 1) * 0.5 + 0.5
        # Texture3D aus Schichten entlang z, in jeder Schicht x nach rechts und y nach unten
        w, h = BOGEN[name == "innen"]
        for art, f in (("hell", a), ("richtung", b)):
            schichten = (f.transpose(2, 1, 0, 3) * 255).round().astype(np.uint8)
            reihen = [np.concatenate(list(schichten[i * w:(i + 1) * w]), 1) for i in range(h)]
            Image.fromarray(np.concatenate(reihen)).save(ZIEL / f"{name}_{art}.webp", lossless=True)
    (alt.ordner / "licht.json").write_text(json.dumps({"aussen": AUSSEN, "innen": INNEN, "hoechstens": HOECHSTENS, "lampen": WELT.lampen.round(3).tolist()}))
