"""Der Calvarienberg: setzt die ausgelesene Karte des alten Spiels zu Modellen für Godot zusammen.

Aufruf:  python3 modelle/skripte/calvarienberg.py <Ordner aus werkzeuge/alte_karte/auslesen.mjs>
Maße, Räume, Möbel und Orte kommen unverändert aus DerSigi/weltenwanderer-spiel (MIT). Neu sind
gebrochene Kanten an allen Quadern, die Aufteilung in Abschnitte und das Format der Eckpunkte.

Alles bleibt in den Achsen des Spiels (x, y = oben, z). Erst `_netz` dreht für Blender.
Eckpunkte tragen:  UV = Meter auf der Fläche
                   Farbe = Wurzel der Grundfarbe (so reichen 8 Bit auch in dunklen Tönen)
                   Deckkraft = 128 innen + 64 Bretter/Mauerwerk + 32 Hirnholz + 0..31 Zufall je Bauteil
Diese Werte liest spiel/karten/calvarienberg/stoffe/bau.gdshaderinc.

Ergebnis in spiel/karten/calvarienberg/:
  haus.glb      das Kloster, in Abschnitte geteilt, damit nur Sichtbares gezeichnet wird
  tuerblatt.glb ein Türflügel, Scharnier im Ursprung
  dinge.glb     Mauern, Kreuzweg, Deckungen, Häuser im Tal
  gelaende.glb  Boden im Spielfeld fein, außen gröber
  kollision.glb unsichtbare Formen, nach Bodenart getrennt
  pflanzen.glb  je Pflanze ein Netz; die Orte stehen in pflanzen_orte.tres
  bilder.webp   Gemälde und Aushänge auf einem Bogen
  boden_*.webp  Farbe, Bodenarten und Höhe des Geländes
"""
import json
import math
import os
import pathlib
import sys

import bpy  # muss zuerst geladen werden
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from alte_karte import AlteKarte  # noqa: E402
from baukasten import leeren  # noqa: E402

ZIEL = pathlib.Path(__file__).resolve().parents[2] / "spiel" / "karten" / "calvarienberg"
FELD = 72.0  # bis hierher wird das Gelände fein gezeichnet (Spielfeld: 66)
KANTE = 0.012
# Wände, Böden und dünnes Blech bleiben scharf: Dort stoßen Quader bündig aneinander.
GEBROCHEN = {"quader", "moebel", "holz", "beton", "stein", "marmor", "klinker"}
KLEIN = {"moebel", "blank", "gold", "leuchte", "tuch", "hecke", "holz", "glatt", "bild"}
GESCHOSSE = (3.6, 7.6, 11.4)
ABSCHNITT = 64 / 3
PFLANZEN = {"reben", "eiche", "birke", "busch", "obstbaum"}
BOGEN = (3104, 3104)


class Netz:
    """Dreiecke je Stoff: Orte, Normalen, UV, Farbe mit Kennungen."""

    def __init__(self):
        self.stoffe = {}

    def dazu(self, stoff, p, n, uv, c, f):
        if len(f):
            self.stoffe.setdefault(stoff, []).append((p, n, uv, c, f))

    def leer(self):
        return not self.stoffe


def _netz(name, netz):
    P, N, U, C, F, M, ab = [], [], [], [], [], [], 0
    mesh = bpy.data.meshes.new(name)
    for k, (stoff, stuecke) in enumerate(sorted(netz.stoffe.items())):
        mesh.materials.append(bpy.data.materials.get(stoff) or bpy.data.materials.new(stoff))
        for p, n, uv, c, f in stuecke:
            P.append(p), N.append(n), U.append(uv), C.append(c), F.append(f + ab)
            M.append(np.full(len(f), k, np.int32))
            ab += len(p)
    p, n, uv, c, f = (np.concatenate(x) for x in (P, N, U, C, F))
    mesh.from_pydata(np.c_[p[:, 0], -p[:, 2], p[:, 1]].astype(np.float32), [], f.astype(np.int32), shade_flat=False)
    mesh.polygons.foreach_set("material_index", np.concatenate(M))
    u = mesh.uv_layers.new(name="UVMap")
    w = uv[f.ravel()].astype(np.float32)
    w[:, 1] = 1 - w[:, 1]  # der Export spiegelt v
    u.data.foreach_set("uv", w.ravel())
    a = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    a.data.foreach_set("color", c.astype(np.float32).ravel())
    n = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    a = mesh.attributes.new("custom_normal", "FLOAT_VECTOR", "POINT")
    a.data.foreach_set("vector", np.c_[n[:, 0], -n[:, 2], n[:, 1]].astype(np.float32).ravel())
    mesh.update()
    return mesh


def stelle(name, mesh, ort=(0, 0, 0), dreh=0.0, eltern=None):
    o = bpy.data.objects.new(name, mesh)
    o.location = (ort[0], -ort[2], ort[1])
    o.rotation_euler = (0, 0, dreh)
    bpy.context.scene.collection.objects.link(o)
    return o


def ausgeben(name):
    pfad = ZIEL / name
    bpy.ops.export_scene.gltf(
        filepath=str(pfad), export_format="GLB", export_yup=True, export_apply=False, export_animations=False,
        export_materials="EXPORT", export_normals=True, export_tangents=False, export_texcoords=True,
        export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_extras=False)
    print(f"{name:14s} {pfad.stat().st_size / 1e6:.1f} MB")
    leeren()


# ---------- Eckpunkte ----------
def zusammenlegen(p, n, uv, c):
    """Gleiche Eckpunkte nur einmal."""
    schluessel = np.concatenate([np.round(p * 5000), np.round(n * 500), np.round(uv * 5000), np.round(c * 255)], 1).astype(np.int64)
    _, erste, wo = np.unique(schluessel, axis=0, return_index=True, return_inverse=True)
    f = wo.reshape(-1, 3)
    f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]
    _, einmal = np.unique(np.sort(f, 1), axis=0, return_index=True)
    return p[erste], n[erste], uv[erste], c[erste], f[np.sort(einmal)]


def farbe_und_kennung(m, karte):
    c = np.sqrt(np.clip(karte.feld(m["color"])[:, :3] if "color" in m else np.ones((m["position"]["zahl"] // 3, 3)), 0, 1))
    if "zusatz" not in m:
        return np.c_[c, np.full(len(c), 16 / 255)]
    z = karte.feld(m["zusatz"])
    k = 128 * (z[:, 0] > 0.5) + 64 * (z[:, 2] > 0.5) + 32 * (z[:, 3] > 0.5) + np.floor(np.clip(z[:, 1], 0, 0.999) * 32)
    return np.c_[c, k / 255]


def brich_kanten(p, n, uv, c, kante):
    """Quader (36 Eckpunkte) mit schrägen Kanten: 24 Eckpunkte, 44 Dreiecke. Die Normalen bleiben die der
    Flächen, dadurch wirken die schmalen Streifen rund. Gibt None, wenn es kein einfacher Quader ist."""
    mitte = (p.min(0) + p.max(0)) / 2
    seiten = {}
    for d in range(12):
        nn = n[d * 3]
        k = tuple(np.round(nn, 2))
        seiten.setdefault(k, []).extend(range(d * 3, d * 3 + 3))
    if len(seiten) != 6 or any(len(s) != 6 for s in seiten.values()):
        return None
    ecken, nummer = {}, np.empty(36, int)
    for i in range(36):
        nummer[i] = ecken.setdefault(tuple(np.round(p[i], 4)), len(ecken))
    if len(ecken) != 8:
        return None
    P, N, U, C, F, je_ecke, je_seite = [], [], [], [], [], [[] for _ in range(8)], []
    for s in seiten.values():
        von = {}
        flaechen_mitte = p[s].mean(0)
        for i in s:
            if nummer[i] not in von:
                von[nummer[i]] = len(P)
                je_ecke[nummer[i]].append(len(P))
                P.append(p[i]), N.append(n[i]), U.append(uv[i]), C.append(c[i])
        if len(von) != 4:
            return None
        # jede Ecke auf der Fläche um `kante` nach innen
        ids = list(von)
        orte = np.array([p[np.flatnonzero(nummer == e)[0]] for e in ids])
        werte = np.array([U[von[e]] for e in ids])
        for j, e in enumerate(ids):
            d = orte - orte[j]
            l = np.linalg.norm(d, axis=1)
            nachbarn = np.argsort(l)[1:3]
            verschoben, uv_neu = orte[j].copy(), werte[j].copy()
            for q in nachbarn:
                verschoben = verschoben + d[q] / l[q] * kante
                uv_neu = uv_neu + (werte[q] - werte[j]) / l[q] * kante
            P[von[e]], U[von[e]] = verschoben, uv_neu
        F += [tuple(von[nummer[i]] for i in s[a:a + 3]) for a in (0, 3)]
        je_seite.append(von)
    P = np.array(P)

    def richtig(d, aussen):
        a, b, e = P[list(d)]
        return d if np.dot(np.cross(b - a, e - a), aussen) > 0 else (d[0], d[2], d[1])
    for a in range(6):
        for b in range(a + 1, 6):
            e = [k for k in je_seite[a] if k in je_seite[b]]
            if len(e) != 2:
                continue
            i, j, k, l = je_seite[a][e[0]], je_seite[a][e[1]], je_seite[b][e[1]], je_seite[b][e[0]]
            aussen = N[i] + N[k]
            F += [richtig((i, j, k), aussen), richtig((i, k, l), aussen)]
    for e in je_ecke:
        F.append(richtig(tuple(e), P[e].mean(0) - mitte))
    return P, np.array(N), np.array(U), np.array(C), np.array(F)


def nimm(karte, m, ziel, waehle=None, bild=None):
    """Ein altes Netz in `ziel` übertragen. `waehle(mitte)` nennt je Bauteil den Abschnitt."""
    p, n = karte.feld(m["position"]), karte.feld(m["normal"])[:, :3]
    uv = karte.feld(m["uv"]) if "uv" in m else np.zeros((len(p), 2))
    stoff = karte.stoffname(m)
    if stoff == "bild":
        uv = bild(m["bild"], uv)
    elif not stoff.startswith("laub"):
        uv = uv / 1000
    else:
        uv = np.c_[uv[:, 0], 1 - uv[:, 1]]  # im alten Spiel zählt v von unten
    c = farbe_und_kennung(m, karte)
    teile = karte.feld(m["teile"]).astype(int) if "teile" in m else [len(p)]
    haufen, ab = {}, 0
    for zahl in teile:
        s = slice(ab, ab + zahl)
        ab += zahl
        wohin = waehle(p[s], stoff) if waehle else 0
        if zahl == 36 and stoff.split("-")[0] in GEBROCHEN:
            schmal = np.min(np.ptp(p[s], axis=0))
            if schmal > 0.03:
                q = brich_kanten(p[s], n[s], uv[s], c[s], min(KANTE, schmal * 0.15))
                if q is not None:
                    (ziel if waehle is None else ziel.setdefault(wohin, Netz())).dazu(stoff, *q)
                    continue
        haufen.setdefault(wohin, []).append(np.arange(s.start, s.stop))
    for wohin, w in haufen.items():
        w = np.concatenate(w)
        (ziel if waehle is None else ziel.setdefault(wohin, Netz())).dazu(stoff, *zusammenlegen(p[w], n[w], uv[w], c[w]))


# ---------- Bilder ----------
def lege_bilder(karte):
    """Alle Bilder auf einen Bogen. Gibt die Umrechnung der UV zurück."""
    bilder = {n: Image.open(karte.ordner / f"{n}.jpg").convert("RGB") for n in karte.bildnamen()}
    bogen, orte = Image.new("RGB", BOGEN, (90, 80, 70)), {}
    regale, oben = [], 0  # [y, Höhe, belegte Breite]
    for n, b in sorted(bilder.items(), key=lambda e: (-e[1].height, e[0])):
        r = next((r for r in regale if r[2] + b.width + 4 <= BOGEN[0]), None)
        if r is None:
            r = [oben, b.height + 4, 0]
            oben += r[1]
            regale.append(r)
        assert oben <= BOGEN[1], "Der Bogen für die Bilder ist zu klein"
        x, y = r[2], r[0]
        bogen.paste(b.resize((b.width + 4, b.height + 4)), (x, y))  # Rand gegen Übersprechen
        bogen.paste(b, (x + 2, y + 2))
        orte[n] = (x + 2.5, y + 2.5, b.width - 1, b.height - 1)
        r[2] += b.width + 4
    bogen.save(ZIEL / "bilder.webp", quality=88)

    def um(name, uv):
        a, b, w, h = orte[name]
        return np.c_[(a + uv[:, 0] * w) / BOGEN[0], (b + (1 - uv[:, 1]) * h) / BOGEN[1]]
    return um


# ---------- Bauen ----------
def baue_haus(karte, bild):
    netze = {}

    def abschnitt(p, stoff):
        m = (p.min(0) + p.max(0)) / 2
        art = "klein" if stoff.split("-")[0] in KLEIN else "bau"
        return art, int(np.searchsorted(GESCHOSSE, m[1])), int(np.clip((m[0] + 32) // ABSCHNITT, 0, 2)), int(np.clip((m[2] + 32) // ABSCHNITT, 0, 2))
    for m in karte.typen["calvarienberg"]["stufen"][0]:
        nimm(karte, m, netze, abschnitt, bild)
    ort = next(o for o in karte.objekte if o["typ"] == "calvarienberg")
    for (art, *zelle), n in sorted(netze.items()):
        name = f"{art}_{zelle[0]}_{zelle[1]}_{zelle[2]}"
        stelle(name, _netz(name, n), (ort["x"], ort["y"], ort["z"]))
    ausgeben("haus.glb")
    blatt = Netz()
    for m in karte.blatt["netze"]:
        nimm(karte, m, blatt, None, bild)
    stelle("tuerblatt", _netz("tuerblatt", blatt))
    ausgeben("tuerblatt.glb")


def stufen_von(karte, typ, bild):
    """Netze je Detailstufe, gleiche Stufen nur einmal: [(Netz, erste Stufe, letzte Stufe)]"""
    liste = []
    for k, stufe in enumerate(karte.typen[typ]["stufen"]):
        zahl = tuple((m.get("art"), m["position"]["zahl"]) for m in stufe)
        if liste and liste[-1][3] == zahl:
            liste[-1][2] = k
            continue
        n = Netz()
        for m in stufe:
            nimm(karte, m, n, None, bild)
        liste.append([n, k, k, zahl])
    return [(n, a, b) for n, a, b, _ in liste if not n.leer()]


def baue_dinge(karte, bild):
    vorlagen = {}
    for i, o in enumerate(karte.objekte):
        typ = o["typ"]
        if typ == "calvarienberg" or typ in PFLANZEN:
            continue
        if typ not in vorlagen:
            vorlagen[typ] = [(_netz(f"{typ}_{a}{b}", n), a, b) for n, a, b in stufen_von(karte, typ, bild)]
        for mesh, a, b in vorlagen[typ]:
            stelle(f"{typ}_{i}_stufe{a}{b}", mesh, (o["x"], o["y"], o["z"]), o["rot"] * math.pi / 2)
    ausgeben("dinge.glb")


def baue_pflanzen(karte, bild):
    orte = {}
    for typ in sorted(PFLANZEN):
        lagen = [[o["x"], o["y"], o["z"], o["rot"] * math.pi / 2, 1.0] for o in karte.objekte if o["typ"] == typ]
        for n, a, b in stufen_von(karte, typ, bild):
            stelle(f"{typ}_stufe{a}{b}", _netz(f"{typ}_stufe{a}{b}", n))
        orte[typ] = lagen
    # Bäume und Steine außerhalb des Spielfelds: je Art abwechselnd nahes und fernes Netz
    gruppen = []
    for b in karte.bewuchs:
        l = karte.feld(b["lagen"]).reshape(-1, 16)
        if not gruppen or gruppen[-1][0].shape != l.shape or not np.allclose(gruppen[-1][0], l):
            gruppen.append((l, []))
        gruppen[-1][1].append(b)
    for k, (l, netze) in enumerate(gruppen):
        halb = len(netze) // 2
        for s, teil in enumerate((netze[:halb], netze[halb:]) if halb else (netze,)):
            n = Netz()
            for m in teil:
                nimm(karte, m, n, None, bild)
            stelle(f"wild{k}_stufe{s}{s if s == 0 else 2}", _netz(f"wild{k}_stufe{s}", n))
        groesse = np.linalg.norm(l[:, :3], axis=1)
        orte[f"wild{k}"] = np.c_[l[:, 12:15], np.arctan2(-l[:, 2], l[:, 0]), groesse].round(4).tolist()
    ausgeben("pflanzen.glb")
    return orte


def raster(h, n, schritt, x0, x1, z0, z1, meter):
    """Geländestück über Rasterpunkte, mit Schürze gegen Spalten zum gröberen Nachbarn."""
    ix, iz = np.arange(x0, x1 + 1, schritt), np.arange(z0, z1 + 1, schritt)
    X, Z = np.meshgrid(ix, iz)
    gx = (h[np.clip(Z, 0, n - 1), np.clip(X + 1, 0, n - 1)] - h[Z, np.clip(X - 1, 0, n - 1)]) / (2 * meter)
    gz = (h[np.clip(Z + 1, 0, n - 1), X] - h[np.clip(Z - 1, 0, n - 1), X]) / (2 * meter)
    p = np.stack([X * meter - 200, h[Z, X], Z * meter - 200], -1).reshape(-1, 3)
    nn = np.stack([-gx, np.ones_like(gx), -gz], -1).reshape(-1, 3)
    a = (np.arange(len(iz) - 1)[:, None] * len(ix) + np.arange(len(ix) - 1)).ravel()
    b = a + len(ix)
    f = np.concatenate([np.c_[a, b, a + 1], np.c_[b, b + 1, a + 1]])
    rand = np.concatenate([np.arange(len(ix)), np.arange(1, len(iz)) * len(ix) + len(ix) - 1, (len(iz) - 1) * len(ix) + np.arange(len(ix) - 2, -1, -1), np.arange(len(iz) - 2, 0, -1) * len(ix)])
    unten = p[rand] - [0, 0.6, 0]
    ab, r = len(p), len(rand)
    i, j = np.arange(r), (np.arange(r) + 1) % r
    f = np.concatenate([f, np.c_[rand[i], rand[j], ab + i], np.c_[rand[j], ab + j, ab + i]])
    p, nn = np.concatenate([p, unten]), np.concatenate([nn, nn[rand]])
    return p, nn, np.c_[p[:, 0] / 400 + 0.5, p[:, 2] / 400 + 0.5], np.ones((len(p), 4)), f


def baue_gelaende(karte):
    n, h, farbe, boden = karte.gelaende()
    meter = 400 / (n - 1)
    fein = int(round((200 - FELD) / meter / 64) * 64)
    for j in range(0, n - 1, 64):
        for i in range(0, n - 1, 64):
            innen = fein <= i < n - 1 - fein and fein <= j < n - 1 - fein
            netz = Netz()
            netz.dazu("boden", *raster(h, n, 1 if innen else 4, i, i + 64, j, j + 64, meter))
            stelle(f"boden_{i // 64}_{j // 64}", _netz(f"boden_{i // 64}_{j // 64}", netz))
    ausgeben("gelaende.glb")
    Image.fromarray((np.sqrt(np.clip(farbe, 0, 1)) * 255).round().astype(np.uint8)).save(ZIEL / "boden_farbe.webp", quality=92)
    gras = karte.graswuchs()
    Image.fromarray((np.clip(np.dstack([boden[..., 0], boden[..., 1], boden[..., 2], gras]), 0, 1) * 255).round().astype(np.uint8)).save(ZIEL / "boden_arten.webp", lossless=True, exact=True)
    stufen = np.clip((h + 10) * 800, 0, 65535).round().astype(np.uint16)  # Höhe in 1,25-mm-Stufen, siehe hoehe.gdshaderinc
    Image.fromarray(np.dstack([stufen >> 8, stufen & 255, stufen * 0]).astype(np.uint8)).save(ZIEL / "boden_hoehe.webp", lossless=True)
    return n, h, boden


def baue_kollision(karte, n, h, boden):
    """Eine Form je Bodenart. Namen: <bodenart>_<stoff>-colonly"""
    formen = {}
    for o in karte.objekte:
        k = karte.typen[o["typ"]].get("kollision")
        if not k or max(abs(o["x"]), abs(o["z"])) > FELD + 4:
            continue
        w = o["rot"] * math.pi / 2
        dreh = np.array([[math.cos(w), 0, -math.sin(w)], [0, 1, 0], [math.sin(w), 0, math.cos(w)]])
        p = karte.feld(k["pos"]).reshape(-1, 3) @ dreh + [o["x"], o["y"], o["z"]]
        name = "boden_holz" if "rinde" in k["teile"] or o["typ"] in ("fass", "fassstapel", "kistenstapel", "karren", "bank", "reben") else "boden_stein"
        if o["typ"] == "calvarienberg":
            name = "boden_haus"
        elif o["typ"] in ("transporter",):
            name = "boden_metall"
        elif o["typ"] in ("sandsack", "hecke"):
            name = "boden_erde"
        formen.setdefault(name, []).append(p)
    meter = 400 / (n - 1)
    a, b = int((200 - FELD) / meter), int((200 + FELD) / meter) + 1
    I, J = np.meshgrid(np.arange(a, b), np.arange(a, b))
    I, J = I.ravel(), J.ravel()
    ort = lambda i, j: np.stack([i * meter - 200, h[j, i], j * meter - 200], -1)  # noqa: E731
    dreiecke = np.concatenate([np.stack([ort(I, J), ort(I, J + 1), ort(I + 1, J)], 1), np.stack([ort(I, J + 1), ort(I + 1, J + 1), ort(I + 1, J)], 1)])
    mitte = boden[J, I]
    art = np.where(mitte[:, 2] > 0.6, 2, np.where(mitte[:, 0] > 0.45, 1, 0))
    art = np.where(h[J, I] < -0.15, 3, art)
    for k, name in enumerate(("wiese_erde", "weg_erde", "fels_stein", "seicht_wasser")):
        formen[name] = [dreiecke[np.concatenate([art, art]) == k].reshape(-1, 3)]
    for name, stuecke in formen.items():
        p = np.concatenate(stuecke)
        d = p.reshape(-1, 3, 3)
        gut = np.linalg.norm(np.cross(d[:, 1] - d[:, 0], d[:, 2] - d[:, 0]), axis=1) > 1e-7
        p = d[gut].reshape(-1, 3)
        _, erste, wo = np.unique(np.round(p * 2000).astype(np.int64), axis=0, return_index=True, return_inverse=True)
        mesh = bpy.data.meshes.new(name)
        q = p[erste]
        mesh.from_pydata(np.c_[q[:, 0], -q[:, 2], q[:, 1]].tolist(), [], wo.reshape(-1, 3).tolist())
        stelle(f"{name}-colonly", mesh)
        print(f"{name:14s} {len(p) // 3} Dreiecke")
    ausgeben("kollision.glb")


if __name__ == "__main__":
    ZIEL.mkdir(parents=True, exist_ok=True)
    alt = AlteKarte(sys.argv[1])
    nur = sys.argv[2:]
    leeren()
    um = lege_bilder(alt)
    if not nur or "haus" in nur:
        baue_haus(alt, um)
    if not nur or "dinge" in nur:
        baue_dinge(alt, um)
    if not nur or "pflanzen" in nur:
        pflanzen = baue_pflanzen(alt, um)
        listen = ",\n".join(f'"{n}": PackedFloat32Array({", ".join(f"{x:.5g}" for o in l for x in o)})' for n, l in pflanzen.items())
        (ZIEL / "pflanzen_orte.tres").write_text('[gd_resource type="Resource" load_steps=2 format=3]\n\n[ext_resource type="Script" path="res://karten/pflanzenorte.gd" id="1"]\n\n[resource]\nscript = ExtResource("1")\norte = {\n' + listen + "\n}\n")
    if not nur or "gelaende" in nur:
        baue_kollision(alt, *baue_gelaende(alt))
    if not nur:
        (alt.ordner / "stoffe.json").write_text(json.dumps(alt.stoffe, indent=1))
